import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/subscription.dart';

class SubscriptionRepository {
  final SupabaseClient _client;

  SubscriptionRepository(this._client);

  Future<Subscription?> getActiveSubscription(String userId) async {
    final response = await _client
        .from('subscriptions')
        .select('*, tiffin_packages(name, type)')
        .eq('user_id', userId)
        .eq('status', 'active')
        .maybeSingle();

    if (response == null) return null;

    // [LAZY EXPIRY CHECK]
    if (response['end_date'] != null) {
      final endDate = DateTime.tryParse(response['end_date'].toString());
      if (endDate != null && DateTime.now().isAfter(endDate.add(const Duration(days: 1)))) {
        // Automatically expire the plan in the database
        await _client
            .from('subscriptions')
            .update({'status': 'expired'})
            .eq('id', response['id']);
        
        return null; // Don't return it as active
      }
    }

    // Inject package name into response map for model parsing if needed,
    // or just rely on the new model field we will add.
    return Subscription.fromJson(response);
  }

  Future<void> createSubscription({
    required String userId,
    required String tiffinPackageId,
    required String type, // 'veg' or 'non_veg' or 'custom'
  }) async {
    // 1. Fetch Package Details (Price)
    final packageRes = await _client
        .from('tiffin_packages')
        .select()
        .eq('id', tiffinPackageId)
        .single();

    final price = (packageRes['price_full'] as num).toDouble();
    final packageName = packageRes['name'] as String;

    // 2. Fetch Wallet
    final walletRes = await _client
        .from('wallets')
        .select()
        .eq('user_id', userId)
        .single();

    final walletId = walletRes['id'] as String;
    final balance = (walletRes['balance'] as num).toDouble();

    // 3. Check Balance
    if (balance < price) {
      throw Exception(
        "Insufficient Wallet Balance. Required: ₹$price, Available: ₹$balance",
      );
    }

    // 4. End any existing active subscription first
    await _client
        .from('subscriptions')
        .update({
          'status': 'cancelled',
          'end_date': DateTime.now().toIso8601String(),
        })
        .eq('user_id', userId)
        .eq('status', 'active');

    // 5. Deduct Balance
    final newBalance = balance - price;
    await _client
        .from('wallets')
        .update({'balance': newBalance})
        .eq('id', walletId);

    // 6. Create new Subscription (CRITICAL STEP)
    final startDate = DateTime.now();
    final endDate = startDate.add(const Duration(days: 30)); // Monthly Plan

    final subResponse = await _client
        .from('subscriptions')
        .insert({
          'user_id': userId,
          'tiffin_package_id': tiffinPackageId,
          'status': 'active',
          'start_date': startDate.toIso8601String(),
          'end_date': endDate.toIso8601String(),
        })
        .select()
        .single();

    final subscriptionId = subResponse['id'];

    // 7. Secondary Operations (Wrapped in try-catch to prevent flow breakage)

    // A. Record Transaction
    try {
      await _client.from('transactions').insert({
        'wallet_id': walletId,
        'amount': price,
        'type': 'deduction',
        'description': 'Subscription to $packageName',
      });
    } catch (e) {
      // debugPrint("Warning: Failed to record transaction: $e");
    }

    // B. Create Immediate Daily Order
    try {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final tomorrowStr = tomorrow.toIso8601String().split('T')[0];

      // Check if user is on leave for tomorrow
      final leaveCheck = await _client
          .from('leaves')
          .select('session, status')
          .eq('user_id', userId)
          .eq('date', tomorrowStr)
          .neq('status', 'rejected')
          .maybeSingle();

      String leaveSession = leaveCheck != null ? (leaveCheck['session'] ?? 'full').toString() : 'none';
      bool skipMorning = leaveSession == 'full' || leaveSession == 'morning';
      bool skipEvening = leaveSession == 'full' || leaveSession == 'evening';

      if (!skipMorning) {
        await _client.from('orders').insert({
          'user_id': userId,
          'subscription_id': subscriptionId,
          'tiffin_package_id': tiffinPackageId,
          'status': 'pending',
          'date': tomorrowStr,
          'session': 'morning',
          'quantity': 'full',
          'item_type': type == 'veg' ? 'veg' : 'non_veg',
          'cost': 0,
        });
      }

      if (!skipEvening) {
        await _client.from('orders').insert({
          'user_id': userId,
          'subscription_id': subscriptionId,
          'tiffin_package_id': tiffinPackageId,
          'status': 'pending',
          'date': tomorrowStr,
          'session': 'evening',
          'quantity': 'full',
          'item_type': type == 'veg' ? 'veg' : 'non_veg',
          'cost': 0,
        });
      }
    } catch (e) {
      // debugPrint("Warning: Failed to create initial order: $e");
    }

    // C. Notify Admin & User
    try {
      await _client.from('app_notifications').insert({
        'user_id': userId,
        'title': 'Subscription Started',
        'message': 'You have successfully subscribed to $packageName ($type).',
        'is_read': false,
      });
    } catch (e) {
      // debugPrint("Warning: Failed to send notification: $e");
    }
  }

  // [NEW] Admin Create Subscription (Bypasses Wallet)
  Future<void> adminCreateSubscription({
    required String userId,
    required String tiffinPackageId,
    required String type,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    // 1. End any existing active subscription
    await _client
        .from('subscriptions')
        .update({
          'status': 'cancelled',
          'end_date': DateTime.now().toIso8601String(),
        })
        .eq('user_id', userId)
        .eq('status', 'active');

    // 2. Insert new subscription
    final subResponse = await _client
        .from('subscriptions')
        .insert({
          'user_id': userId,
          'tiffin_package_id': tiffinPackageId,
          'status': 'active',
          'start_date': startDate.toIso8601String(),
          'end_date': endDate.toIso8601String(),
        })
        .select()
        .single();
        
    final subscriptionId = subResponse['id'];

    // 3. Create Immediate Daily Order
    try {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final tomorrowStr = tomorrow.toIso8601String().split('T')[0];

      final leaveCheck = await _client
          .from('leaves')
          .select('session, status')
          .eq('user_id', userId)
          .eq('date', tomorrowStr)
          .neq('status', 'rejected')
          .maybeSingle();

      String leaveSession = leaveCheck != null ? (leaveCheck['session'] ?? 'full').toString() : 'none';
      bool skipMorning = leaveSession == 'full' || leaveSession == 'morning';
      bool skipEvening = leaveSession == 'full' || leaveSession == 'evening';

      if (!skipMorning) {
        await _client.from('orders').insert({
          'user_id': userId,
          'subscription_id': subscriptionId,
          'tiffin_package_id': tiffinPackageId,
          'status': 'pending',
          'date': tomorrowStr,
          'session': 'morning',
          'quantity': 'full',
          'item_type': type == 'veg' ? 'veg' : 'non_veg',
          'cost': 0,
        });
      }
      
      if (!skipEvening) {
        await _client.from('orders').insert({
          'user_id': userId,
          'subscription_id': subscriptionId,
          'tiffin_package_id': tiffinPackageId,
          'status': 'pending',
          'date': tomorrowStr,
          'session': 'evening',
          'quantity': 'full',
          'item_type': type == 'veg' ? 'veg' : 'non_veg',
          'cost': 0,
        });
      }
    } catch (e) {
      // Ignore initial order creation errors
    }
    
    // 4. Send Notification
    try {
      // Fetch package name
      final pkg = await _client.from('tiffin_packages').select('name').eq('id', tiffinPackageId).maybeSingle();
      final packageName = pkg?['name'] ?? 'Plan';
      
      await _client.from('app_notifications').insert({
        'user_id': userId,
        'title': 'Subscription Activated',
        'message': 'Admin has activated your $packageName ($type) subscription. It is valid until ${endDate.toString().split(' ')[0]}.',
        'is_read': false,
      });
    } catch (e) {
      // Ignore notification errors
    }
  }

  // [NEW] Admin Update Subscription Status (Pause/Resume/Cancel)
  Future<void> adminUpdateSubscriptionStatus(String subscriptionId, String newStatus) async {
    await _client
        .from('subscriptions')
        .update({'status': newStatus})
        .eq('id', subscriptionId);
  }

  // [NEW] Get Expiring Subscriptions (Real-time Stream)
  Stream<List<Map<String, dynamic>>> getExpiringSubscriptionsStream() {
    final today = DateTime.now();
    final threeDaysLater = today.add(const Duration(days: 3));

    // 1. Listen to Subscriptions Table
    return _client
        .from('subscriptions')
        .stream(primaryKey: ['id'])
        .eq('status', 'active')
        .asyncMap((data) async {
          // 2. Filter Client-Side for dates (Stream eq/filter limitations)
          final filtered = data.where((sub) {
            final endDate = DateTime.tryParse(sub['end_date'].toString());
            if (endDate == null) return false;
            return endDate.isAfter(today.subtract(const Duration(days: 1))) &&
                endDate.isBefore(threeDaysLater);
          }).toList();

          if (filtered.isEmpty) return [];

          // 3. "Join" Verification: Fetch related names manually since streams don't support joins
          final enriched = <Map<String, dynamic>>[];

          for (var sub in filtered) {
            final userId = sub['user_id'];
            final packageId = sub['tiffin_package_id'];

            // Allow failing gracefully
            String userName = 'Unknown';
            String packageName = 'Unknown';

            try {
              if (userId != null) {
                final u = await _client
                    .from('profiles')
                    .select('full_name')
                    .eq('id', userId)
                    .maybeSingle();
                if (u != null) userName = u['full_name'] ?? 'User';
              }
              if (packageId != null) {
                final p = await _client
                    .from('tiffin_packages')
                    .select('name')
                    .eq('id', packageId)
                    .maybeSingle();
                if (p != null) packageName = p['name'] ?? 'Plan';
              }
            } catch (e) {
              // ignore errors during enrichment
            }

            enriched.add({
              ...sub,
              'profiles': {'full_name': userName},
              'tiffin_packages': {'name': packageName},
            });
          }
          return enriched;
        });
  }

  // [Keep existing Future version for other uses if needed]
  Future<List<Map<String, dynamic>>> getExpiringSubscriptions() async {
    // ... (logic remains same)
    final today = DateTime.now();
    final threeDaysLater = today.add(const Duration(days: 3));

    final response = await _client
        .from('subscriptions')
        .select('''
      *,
      profiles(full_name),
      tiffin_packages(name)
    ''')
        .eq('status', 'active')
        .lte('end_date', threeDaysLater.toIso8601String())
        .gte('end_date', today.toIso8601String());

    return List<Map<String, dynamic>>.from(response);
  }

  /// Extend a single user's active subscription by [days] (can be fractional, e.g. 0.5).
  /// Max total leave-based extension = 5 days. Returns the actual days added.
  Future<double> extendSubscriptionByDays({
    required String userId,
    required double days,          // 1.0 for full-day, 0.5 for half-day
    bool isLeaveExtension = true,  // false = admin manual (no cap)
  }) async {
    // 1. Fetch active subscription
    final sub = await _client
        .from('subscriptions')
        .select('id, end_date, leave_days_extended')
        .eq('user_id', userId)
        .eq('status', 'active')
        .maybeSingle();

    if (sub == null) return 0;

    final subId = sub['id'] as String;
    final currentEnd = DateTime.parse(sub['end_date'].toString());
    final usedDays = (sub['leave_days_extended'] as num?)?.toDouble() ?? 0.0;

    // 2. Apply cap for leave-based extensions (max 5 days total)
    double actualDays = days;
    if (isLeaveExtension) {
      final remaining = 5.0 - usedDays;
      if (remaining <= 0) return 0; // cap reached
      actualDays = days > remaining ? remaining : days;
    }

    // 3. Extend end_date
    // 0.5 day = 12 hours; 1 day = 24 hours
    final newEnd = currentEnd.add(Duration(hours: (actualDays * 24).round()));

    // 4. Update DB
    await _client.from('subscriptions').update({
      'end_date': newEnd.toIso8601String().split('T')[0],
      if (isLeaveExtension)
        'leave_days_extended': usedDays + actualDays,
    }).eq('id', subId);

    return actualDays;
  }

  /// Admin manually extends ALL active subscriptions by [days] (no cap).
  /// Used when admin didn't provide tiffins on certain days.
  Future<int> extendAllActiveSubscriptions(int days) async {
    final subs = await _client
        .from('subscriptions')
        .select('id, user_id, end_date')
        .eq('status', 'active');

    int count = 0;
    for (final sub in subs as List) {
      try {
        final currentEnd = DateTime.parse(sub['end_date'].toString());
        final newEnd = currentEnd.add(Duration(days: days));
        await _client.from('subscriptions').update({
          'end_date': newEnd.toIso8601String().split('T')[0],
        }).eq('id', sub['id']);
        count++;
      } catch (_) {}
    }
    return count;
  }
}
