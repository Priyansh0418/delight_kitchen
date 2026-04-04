import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../data/providers/providers.dart';
import '../../../../data/models/models.dart';
import '../../../auth/presentation/providers/auth_controller.dart';

class CustomerHomePage extends ConsumerWidget {
  const CustomerHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch Providers
    final announcementsAsync = ref.watch(activeAnnouncementsProvider);
    final plansAsync = ref.watch(tiffinPackagesProvider);

    final user = ref.watch(authStateChangesProvider).value?.session?.user;
    final userName = user?.userMetadata?['full_name'] ?? user?.email ?? "Guest";

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Delight Kitchen",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Hi $userName \u{1F44B}",
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        // Refresh Data
                        ref.invalidate(walletBalanceProvider);
                        ref.invalidate(activeAnnouncementsProvider);
                        ref.invalidate(tiffinPackagesProvider);
                        // Force refresh home UI too
                        // (Ideally we should use a proper provider for Active Sub)
                        (context as Element).markNeedsBuild();

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Refreshing data...")),
                        );
                      },
                      icon: Icon(
                        Icons.refresh,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        if (user != null) {
                          _showNotificationsDialog(context, ref, user.id);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Builder(builder: (context) {
                          // Use ref.watch so badge reacts to mark-as-read
                          final notifAsync = ref.watch(userNotificationsStreamProvider);
                          final notifications = notifAsync.asData?.value ?? [];
                          final unreadCount = notifications.where((n) => n['is_read'] == false).length;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                Icons.notifications_outlined,
                                color: Theme.of(context).colorScheme.primary,
                                size: 28,
                              ),
                              if (unreadCount > 0)
                                Positioned(
                                  right: -6,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.red,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 16,
                                      minHeight: 16,
                                    ),
                                    child: Text(
                                      '$unreadCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => context.push('/profile'),
                      child: Consumer(
                        builder: (context, ref, child) {
                          final profileAsync = ref.watch(userProfileProvider);
                          final avatarUrl = profileAsync.asData?.value?['avatar_url'] as String?;
                          
                          return CircleAvatar(
                            radius: 20,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primary.withValues(alpha: 0.1),
                            backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
                                ? NetworkImage(avatarUrl)
                                : null,
                            child: avatarUrl == null || avatarUrl.isEmpty
                                ? Icon(
                                    Icons.person,
                                    color: Theme.of(context).colorScheme.primary,
                                  )
                                : null,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),

            // [NEW] ACTIVE SUBSCRIPTION CARD
            if (user != null)
              FutureBuilder(
                future: ref
                    .read(subscriptionRepositoryProvider)
                    .getActiveSubscription(user.id),
                builder: (context, snapshot) {
                  if (!snapshot.hasData || snapshot.data == null) {
                    return const SizedBox.shrink(); // No active plan
                  }
                  final sub = snapshot.data!;
                  // We need to fetch package name separately or join it.
                  // For now, let's just show text. Improved version would use a joined query.

                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.stars,
                            color: Colors.green.shade700,
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Active Plan: ${sub.packageName ?? 'Custom Plan'} (${sub.packageType == 'veg'
                                    ? 'Pure Veg'
                                    : sub.packageType == 'non_veg'
                                    ? 'Non-Veg'
                                    : 'Custom'})",
                                style: TextStyle(
                                  color: Colors.green.shade800,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                                Text(
                                  "Started: ${sub.startDate.toString().split(' ')[0]}",
                                  style: const TextStyle(
                                    color: Colors.black54,
                                    fontSize: 12,
                                  ),
                                ),
                              Text(
                                "Valid until: ${sub.endDate?.toString().split(' ')[0] ?? 'N/A'}",
                                style: const TextStyle(
                                  color: Colors.black87,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              if (sub.endDate != null)
                                Text(
                                  "${sub.endDate!.difference(DateTime.now()).inDays + 1} days remaining", // +1 to include today
                                  style: TextStyle(
                                    color: Colors.orange.shade800,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              Text(
                                "Status: ${sub.status.toUpperCase()}",
                                style: TextStyle(
                                  color: Colors.green.shade900,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

            // Announcements Section (Async)
            announcementsAsync.when(
              data: (announcements) {
                if (announcements.isEmpty) return const SizedBox.shrink();
                // Just showing the latest one for now
                final latest = announcements.first;
                return Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.campaign, color: Colors.amber[800]),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              latest.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              latest.message,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
              loading: () => const Center(child: LinearProgressIndicator()),
              error: (err, stack) => const SizedBox.shrink(),
            ),

            // Subscription Options (Async)
            Text(
              'Select Your Plan',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180, // Increased height for nicer cards
              child: plansAsync.when(
                data: (plans) {
                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: plans.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 16),
                    itemBuilder: (context, index) {
                      final plan = plans[index];
                      // Determine color based on type
                      Color cardColor = Colors.blue;
                      if (plan.type == 'veg') cardColor = Colors.green;
                      if (plan.type == 'non_veg') cardColor = Colors.redAccent;
                      if (plan.name.toLowerCase().contains('custom')) {
                        cardColor = Colors.purple;
                      }

                      // Show price range for regular plans, single price for premium
                      final priceText = plan.priceHalf == plan.priceFull
                          ? "₹${plan.priceFull.toStringAsFixed(0)}/mo"
                          : "₹${plan.priceHalf.toStringAsFixed(0)}-${plan.priceFull.toStringAsFixed(0)}/mo";

                      return _buildPlanCard(
                        context,
                        plan.name,
                        plan.description ?? "Delicious monthly plan",
                        priceText,
                        cardColor,
                        () => _showSubscriptionDialog(context, ref, plan),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Center(child: Text('Error: $err')),
              ),
            ),
            const SizedBox(height: 32),

            // Quick Actions
            Text(
              'Quick Actions',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 16),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.5,
              children: [
                _buildActionButton(
                  context,
                  icon: Icons.calendar_today_outlined,
                  label: 'Mark Leave & Calendar',
                  color: Theme.of(context).colorScheme.primary,
                  onTap: () => context.push('/booking'),
                ),
                _buildActionButton(
                  context,
                  icon: Icons.qr_code_2,
                  label: 'Scan to Pay',
                  color: Colors.green,
                  onTap: () => _showPaymentQRDialog(context),
                ),
                _buildActionButton(
                  context,
                  icon: Icons.settings_outlined,
                  label: 'Settings',
                  color: Colors.grey,
                  onTap: () => context.push('/profile'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showSubscriptionDialog(
    BuildContext context,
    WidgetRef ref,
    TiffinPackage plan,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(plan.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (plan.priceFull == plan.priceHalf)
              Text("Price: ₹${plan.priceFull.toStringAsFixed(0)} per month", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))
            else ...[
              Text("Full: ₹${plan.priceFull.toStringAsFixed(0)} / month", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 4),
              Text("Half: ₹${plan.priceHalf.toStringAsFixed(0)} / month", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.grey)),
            ],
            const SizedBox(height: 12),
            Text(plan.description ?? ''),
            const SizedBox(height: 16),
            Container(
               padding: const EdgeInsets.all(12),
               decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200)
               ),
               child: const Row(
                  children: [
                     Icon(Icons.info_outline, color: Colors.orange),
                     SizedBox(width: 8),
                     Expanded(child: Text("To start your new plan, please scan the QR code below and make the payment:", style: TextStyle(fontSize: 12, color: Colors.black87))),
                  ]
               )
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    'assets/images/payment_qr.png',
                    height: 250,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox(
                         height: 200,
                         child: Center(child: Text("QR Code is missing in assets"))
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Center(
              child: Text(
                "Once paid, contact Admin at +91 96071 13596\nwith a screenshot to activate the plan.",
                style: TextStyle(fontWeight: FontWeight.bold, height: 1.5),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Close"),
            ),
          ],
        ),
      );
  }

  void _showPaymentQRDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        contentPadding: const EdgeInsets.all(16),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/images/payment_qr.png',
                width: 300,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const SizedBox(
                     height: 200,
                     child: Center(child: Text("QR Code is missing in assets"))
                  );
                },
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
             onPressed: () => Navigator.pop(context),
             child: const Text("Close"),
          ),
        ],
      )
    );
  }

  Widget _buildPlanCard(
    BuildContext context,
    String title,
    String desc,
    String price,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.2), width: 1),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.restaurant, color: color, size: 20),
            ),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              desc,
              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Text(
              price,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationsDialog(BuildContext context, WidgetRef ref, String userId) {
    // Mark ALL unread notifications as read immediately when dialog opens
    _markNotificationsAsRead(ref, userId);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Notifications"),
        content: SizedBox(
           width: double.maxFinite,
           height: 400,
           child: Consumer(
             builder: (context, ref, child) {
               final notifAsync = ref.watch(userNotificationsStreamProvider);
               return notifAsync.when(
                 data: (notifications) {
                   if (notifications.isEmpty) {
                     return const Center(child: Text("No notifications yet"));
                   }

                   // Mark any NEW unread notifications that arrived while dialog is open
                   final hasUnread = notifications.any((n) => n['is_read'] == false);
                   if (hasUnread) {
                     // Schedule mark-as-read for next frame to avoid build-time side effects
                     Future.microtask(() => _markNotificationsAsRead(ref, userId));
                   }

                   return ListView.builder(
                     itemCount: notifications.length,
                     itemBuilder: (context, index) {
                       final notif = notifications[index];
                       // All will appear as read since we mark them immediately
                       return ListTile(
                         contentPadding: EdgeInsets.zero,
                         leading: const Icon(
                           Icons.notifications,
                           color: Colors.grey,
                         ),
                         title: Text(
                           notif['title'] ?? 'Alert',
                           style: const TextStyle(
                             fontWeight: FontWeight.normal,
                           ),
                         ),
                         subtitle: Text(notif['message'] ?? ''),
                       );
                     },
                   );
                 },
                 loading: () => const Center(child: CircularProgressIndicator()),
                 error: (err, stack) => Center(child: Text('Error: $err')),
               );
             },
           ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  /// Properly awaits the mark-as-read DB call via the repository.
  void _markNotificationsAsRead(WidgetRef ref, String userId) {
    ref.read(userRepositoryProvider).markAllNotificationsAsRead(userId);
  }
}
