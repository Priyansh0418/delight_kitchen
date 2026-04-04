import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/order.dart';

class OrderRepository {
  final SupabaseClient _client;

  OrderRepository(this._client);

  // Fetch orders for a specific date (for Admin Dashboard)
  Future<List<Order>> getOrdersByDate(DateTime date) async {
    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
    final response = await _client
        .from('orders')
        .select('*, profiles(full_name, address, phone)')
        .eq('date', dateStr);

    return (response as List).map((data) => Order.fromJson(data)).toList();
  }

  // [NEW] Live Stream for Daily Orders with Custom Detection
  Stream<List<Map<String, dynamic>>> getDailyOrdersStream(DateTime date) {
    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    return _client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('date', dateStr)
        .asyncMap((orders) async {
          final enriched = <Map<String, dynamic>>[];

          for (var order in orders) {
            bool isCustom = false;
            // Check subscription if available
            if (order['subscription_id'] != null) {
              try {
                final sub = await _client
                    .from('subscriptions')
                    .select('is_custom, status')
                    .eq('id', order['subscription_id'])
                    .maybeSingle();
                if (sub != null) {
                  // Skip this order if the subscription is not active anymore!
                  if (sub['status'] != 'active') {
                    continue; 
                  }
                  if (sub['is_custom'] == true) {
                    isCustom = true;
                  }
                }
              } catch (_) {}
            }

            enriched.add({
              ...order,
              'real_type': isCustom ? 'custom' : order['item_type'],
            });
          }
          return enriched;
        });
  }

  // [NEW] Real-time delivery list stream with profile data & deduplication
  Stream<List<Map<String, dynamic>>> getDeliveryListStream(DateTime date) {
    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    return _client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('date', dateStr)
        .asyncMap((orders) async {
          final enriched = <Map<String, dynamic>>[];

          // Deduplicate: track user_id + session to avoid duplicates from multiple subscriptions
          final seen = <String>{};

          for (var order in orders) {
            final userId = order['user_id'] as String?;
            final session = order['session'] as String? ?? 'morning';
            if (userId == null) continue;

            final key = '${userId}_$session';

            // Skip if we already have an order for this user+session
            if (seen.contains(key)) continue;

            // Check subscription status
            if (order['subscription_id'] != null) {
              try {
                final sub = await _client
                    .from('subscriptions')
                    .select('status')
                    .eq('id', order['subscription_id'])
                    .maybeSingle();
                if (sub != null && sub['status'] != 'active') {
                  continue; // Skip orders from non-active subscriptions
                }
              } catch (_) {}
            }

            // Fetch profile data
            String? userName;
            String? userAddress;
            String? userPhone;
            try {
              final profile = await _client
                  .from('profiles')
                  .select('full_name, address, phone')
                  .eq('id', userId)
                  .maybeSingle();
              if (profile != null) {
                userName = profile['full_name'];
                userAddress = profile['address'];
                userPhone = profile['phone'];
              }
            } catch (_) {}

            seen.add(key);
            enriched.add({
              ...order,
              'user_name': userName ?? 'Unknown',
              'user_address': userAddress ?? 'No Address',
              'user_phone': userPhone ?? 'No Phone',
            });
          }
          return enriched;
        });
  }

  // Core Logic: Generate Orders for "Tomorrow" based on active subscriptions
  Future<int> generateDailyOrders(DateTime targetDate) async {
    final targetDateStr =
        "${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}";

    // 1. Get all active subscriptions with package details
    final subsResponseRaw = await _client
        .from('subscriptions')
        .select('*, tiffin_packages(type)')
        .eq('status', 'active');

    final subsResponse = <dynamic>[];
    
    // [LAZY EXPIRY CHECK FOR ALL SUBSCRIPTIONS]
    for (final sub in subsResponseRaw) {
      if (sub['end_date'] != null) {
        final endDate = DateTime.tryParse(sub['end_date'].toString());
        if (endDate != null && DateTime.now().isAfter(endDate.add(const Duration(days: 1)))) {
           // Expire and skip
           await _client
               .from('subscriptions')
               .update({'status': 'expired'})
               .eq('id', sub['id']);
           continue;
        }
      }
      subsResponse.add(sub);
    }

    // 2. Get all leaves for target date
    final leavesResponse = await _client
        .from('leaves')
        .select('user_id, session, status')
        .eq('date', targetDateStr)
        .neq('status', 'rejected'); // Don't skip if rejected

    final userLeaves = <String, String>{};
    for(var l in leavesResponse) {
       userLeaves[l['user_id']] = (l['session'] ?? 'full').toString();
    }

    int ordersCreated = 0;

    for (final sub in subsResponse) {
      final userId = sub['user_id'];
      final leaveSession = userLeaves[userId];

      bool skipMorning = leaveSession == 'full' || leaveSession == 'morning';
      bool skipEvening = leaveSession == 'full' || leaveSession == 'evening';

      String itemType = 'veg'; // Default
      if (sub['tiffin_packages'] != null &&
          sub['tiffin_packages']['type'] != null) {
        itemType = sub['tiffin_packages']['type'];
      }

      // Check existing orders for this subscription on this date
      final existingOrders = await _client
          .from('orders')
          .select('session')
          .eq('subscription_id', sub['id'])
          .eq('date', targetDateStr);
          
      final existingSessions = (existingOrders as List).map((o) => o['session'] as String).toSet();

      // Create Morning Order
      if (!skipMorning && !existingSessions.contains('morning')) {
        try {
          await _client.from('orders').insert({
            'user_id': userId,
            'subscription_id': sub['id'],
            'status': 'pending',
            'date': targetDateStr,
            'session': 'morning',
            'quantity': sub['quantity'] ?? 'full',
            'item_type': itemType,
            'tiffin_package_id': sub['tiffin_package_id'],
            'cost': 0,
          });
          ordersCreated++;
        } catch (e) {
          print("Error creating morning order: $e");
        }
      }

      // Create Evening Order
      if (!skipEvening && !existingSessions.contains('evening')) {
        try {
          await _client.from('orders').insert({
            'user_id': userId,
            'subscription_id': sub['id'],
            'status': 'pending',
            'date': targetDateStr,
            'session': 'evening',
            'quantity': sub['quantity'] ?? 'full',
            'item_type': itemType,
            'tiffin_package_id': sub['tiffin_package_id'],
            'cost': 0,
          });
          ordersCreated++;
        } catch (_) {
          // Already exists or skipping silently
        }
      }
    }
    return ordersCreated;
  }

  // [NEW] Restore Order (Undo Leave)
  Future<void> restoreDailyOrder(String userId, DateTime date) async {
    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    // 1. Get Active Subscription
    final sub = await _client
        .from('subscriptions')
        .select('*, tiffin_packages(type)')
        .eq('user_id', userId)
        .eq('status', 'active')
        .maybeSingle();

    if (sub == null) {
      throw "No active subscription found to restore order.";
    }

    // [LAZY EXPIRY CHECK]
    if (sub['end_date'] != null) {
      final endDate = DateTime.tryParse(sub['end_date'].toString());
      if (endDate != null && DateTime.now().isAfter(endDate.add(const Duration(days: 1)))) {
         await _client
             .from('subscriptions')
             .update({'status': 'expired'})
             .eq('id', sub['id']);
         throw "Subscription has already expired.";
      }
    }

    // 2. Check existing orders
    final existingOrders = await _client
        .from('orders')
        .select('session')
        .eq('user_id', userId)
        .eq('date', dateStr);
        
    final existingSessions = (existingOrders as List).map((o) => o['session'] as String).toSet();

    // 3. Re-create Orders if missing
    String itemType = 'veg';
    if (sub['tiffin_packages'] != null &&
        sub['tiffin_packages']['type'] != null) {
      itemType = sub['tiffin_packages']['type'];
    }

    if (!existingSessions.contains('morning')) {
      try {
        await _client.from('orders').insert({
          'user_id': userId,
          'subscription_id': sub['id'],
          'status': 'pending',
          'date': dateStr,
          'session': 'morning',
          'quantity': sub['quantity'] ?? 'full',
          'item_type': itemType,
          'tiffin_package_id': sub['tiffin_package_id'],
          'cost': 0,
        });
      } catch (_) { /* Already exists - skip */ }
    }

    if (!existingSessions.contains('evening')) {
      try {
        await _client.from('orders').insert({
          'user_id': userId,
          'subscription_id': sub['id'],
          'status': 'pending',
          'date': dateStr,
          'session': 'evening',
          'quantity': sub['quantity'] ?? 'full',
          'item_type': itemType,
          'tiffin_package_id': sub['tiffin_package_id'],
          'cost': 0,
        });
      } catch (_) { /* Already exists - skip */ }
    }
  }
}
