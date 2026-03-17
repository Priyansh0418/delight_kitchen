import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/leave.dart';
import 'subscription_repository.dart';

class LeaveRepository {
  final SupabaseClient _client;

  LeaveRepository(this._client);

  Future<List<Leave>> getLeaves(String userId) async {
    final response = await _client
        .from('leaves')
        .select()
        .eq('user_id', userId)
        // Only fetch approved or pending (hide rejected)
        .neq('status', 'rejected')
        .gte(
          'date',
          "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}",
        ); // Future leaves + today

    return (response as List).map((data) => Leave.fromJson(data)).toList();
  }

  Future<void> addLeave(String userId, DateTime date, String session) async {
    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    // 1. Insert Leave as Pending
    // NOTE: DB enum 'meal_session' only has 'morning'/'evening'.
    // For full-day leave, we store NULL in the session column.
    final dbSession = (session == 'full') ? null : session;

    await _client.from('leaves').insert({
      'user_id': userId, 
      'date': dateStr,
      'session': dbSession,
      'status': 'pending'
    });

    // 2. We no longer automatically delete/modify the order here. 
    // That happens upon Admin Approval.

    // 3. Notify Admins for Approval Request
    try {
      final profile = await _client
          .from('profiles')
          .select('full_name')
          .eq('id', userId)
          .maybeSingle();

      final userName = profile?['full_name'] ?? 'A User';
      final formattedDate = "${date.day}/${date.month}/${date.year}";

      // Get all admins
      final admins = await _client
          .from('profiles')
          .select('id')
          .eq('role', 'admin');

      if ((admins as List).isNotEmpty) {
        final notifications = (admins as List)
            .map(
              (admin) => {
                'user_id': admin['id'],
                'title': 'Leave Request',
                'message': '$userName requested a leave for $formattedDate ($session).',
                'type': 'system', // 'system' or 'order'
                'created_at': DateTime.now().toIso8601String(),
              },
            )
            .toList();

        await _client.from('app_notifications').insert(notifications);
      }
    } catch (e) {
      // debugPrint("Error notifying admins: $e");
      // Don't block the UI if notification fails
    }
  }

  Future<void> removeLeave(String userId, DateTime date, [String session = 'full']) async {
    // FIX: Use explicit formatting to avoid UTC shift
    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    // For full-day, session was stored as NULL in the DB
    final dbSession = (session == 'full') ? null : session;

    // Delete the specific leave
    if (dbSession == null) {
      // Full day leave: delete all leaves for this user+date
      await _client
          .from('leaves')
          .delete()
          .eq('user_id', userId)
          .eq('date', dateStr);
    } else {
      await _client
          .from('leaves')
          .delete()
          .eq('user_id', userId)
          .eq('date', dateStr)
          .eq('session', dbSession);
    }

    // Undo admin notification if still pending
    final formattedDate = "${date.day}/${date.month}/${date.year}";
    await _client
        .from('app_notifications')
        .delete()
        .eq('title', 'Leave Request')
        .ilike('message', '%$formattedDate%')
        .eq('type', 'system');
  }

  // [NEW] Get Pending Leaves for Admin Dashboard
  Stream<List<Map<String, dynamic>>> getPendingLeavesStream() {
     return _client
        .from('leaves')
        .stream(primaryKey: ['id'])
        .eq('status', 'pending')
        .asyncMap((leaves) async {
           // Local safety filter: only truly pending (in case DB column is missing)
           final pendingLeaves = leaves.where((lv) {
             final status = lv['status']?.toString();
             // Show if status is 'pending' or null (column may not exist yet)
             // but NEVER show approved/rejected
             return status != 'approved' && status != 'rejected';
           }).toList();

           if (pendingLeaves.isEmpty) return [];

           final enriched = <Map<String, dynamic>>[];
           for (var lv in pendingLeaves) {
              String userName = 'Unknown';
              try {
                 final u = await _client.from('profiles').select('full_name').eq('id', lv['user_id']).maybeSingle();
                 if (u != null) {
                    userName = u['full_name'] ?? 'Unknown';
                 }
              } catch (_) {}
              
              enriched.add({
                 ...lv,
                 'profiles': { 'full_name': userName }
              });
           }
           return enriched;
        });
  }

  // [NEW] Admin Updates Leave Status
  Future<void> adminUpdateLeaveStatus(
    String leaveId, String userId, DateTime date, String session, String newStatus, {
    SupabaseClient? clientForExtension, // pass supabase client to extend subscription
  }) async {
     // Update and select back to verify it actually changed (RLS may silently block)
     final updated = await _client
        .from('leaves')
        .update({'status': newStatus})
        .eq('id', leaveId)
        .select();

     if (updated.isEmpty) {
       throw 'Could not update leave status. Check that the admin has permission '  
             'to update leaves in Supabase (missing RLS policy or status column).';
     }
        
     final dateStr = "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
     final formattedDate = "${date.day}/${date.month}/${date.year}";

     if (newStatus == 'approved') {
        // Delete the affected orders
        if (session == 'full') {
           await _client.from('orders').delete().eq('user_id', userId).eq('date', dateStr);
        } else {
           await _client.from('orders').delete().eq('user_id', userId).eq('date', dateStr).eq('session', session);
        }

        // Auto-extend subscription: full-day = +1, half-day = +0.5, max 5 days
        double extensionDays = 0;
        final subRepo = SubscriptionRepository(clientForExtension ?? _client);
        try {
          final daysToAdd = (session == 'full') ? 1.0 : 0.5;
          extensionDays = await subRepo.extendSubscriptionByDays(
            userId: userId,
            days: daysToAdd,
            isLeaveExtension: true,
          );
        } catch (_) {}

        final extMsg = extensionDays > 0
            ? ' Your subscription has been extended by ${extensionDays == 1.0 ? "1 day" : "${extensionDays} days"}.'
            : '';

        // Notify Customer Approved
        await _client.from('app_notifications').insert({
           'user_id': userId,
           'title': 'Leave Approved ✅',
           'message': 'Your $session leave for $formattedDate has been approved.$extMsg',
           'type': 'system',
           'is_read': false,
        });
     } else if (newStatus == 'rejected') {
        // Notify Customer Rejected
        await _client.from('app_notifications').insert({
           'user_id': userId,
           'title': 'Leave Rejected ❌',
           'message': 'Your $session leave request for $formattedDate was not approved.',
           'type': 'system',
           'is_read': false,
        });
     }
  }
}
