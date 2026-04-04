import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../data/providers/providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';

class AdminDashboard extends ConsumerStatefulWidget {
  const AdminDashboard({super.key});

  @override
  ConsumerState<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends ConsumerState<AdminDashboard> {
  // Mock Announcements
  final TextEditingController _announcementController = TextEditingController();
  
  // Local state to hide processed leaves instantly
  final Set<String> _processedLeaves = {};
  
  // Local state to hide notified subscription alerts instantly
  final Set<String> _notifiedAlerts = {};

  @override
  void initState() {
    super.initState();
    // smart-check: Automatically check if tomorrow's orders are missing
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndPromptOrderGeneration();
    });
  }

  Future<void> _checkAndPromptOrderGeneration() async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final orders = await ref
        .read(orderRepositoryProvider)
        .getOrdersByDate(tomorrow);

    if (orders.isEmpty && mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Kitchen Alert"),
          content: const Text(
            "Orders for tomorrow haven't been generated yet.\n\nGenerate them now?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Later"),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(context);
                await _generateOrders(tomorrow);
              },
              child: const Text("Generate Now"),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _generateOrders(DateTime date) async {
    try {
      final count = await ref
          .read(orderRepositoryProvider)
          .generateDailyOrders(date);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(count == 0 
                ? "No new orders created (they may already exist)." 
                : "Success! Created $count new orders for tomorrow."),
            backgroundColor: count == 0 ? Colors.orange : Colors.green,
          ),
        );
        setState(() {}); // Refresh UI
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  DateTime _selectedDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    bool isToday =
        _selectedDate.day == DateTime.now().day &&
        _selectedDate.month == DateTime.now().month;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.logout),
          onPressed: () async {
            await ref.read(authControllerProvider.notifier).signOut();
            if (context.mounted) {
              context.go('/login');
            }
          },
        ),
        actions: [
          IconButton(
            tooltip: "Refresh Dashboard",
            onPressed: () {
              setState(() {}); // Rebuilds the page, re-running FutureBuilders
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Refreshing dashboard...")),
              );
            },
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: "Manage Users",
            onPressed: () => context.push('/admin/users'),
            icon: const Icon(Icons.people_outline),
          ),
          IconButton(
            tooltip: "Delivery List",
            onPressed: () => context.push('/admin/delivery'),
            icon: const Icon(Icons.local_shipping_outlined),
          ),
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("No new system alerts")),
              );
            },
            icon: const Icon(Icons.notifications_none),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kitchen Status Header with Toggle
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Kitchen Status",
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      _buildToggleBtn("Today", isToday, () {
                        setState(() {
                          _selectedDate = DateTime.now();
                        });
                      }),
                      _buildToggleBtn("Tomorrow", !isToday, () {
                        setState(() {
                          _selectedDate = DateTime.now().add(
                            const Duration(days: 1),
                          );
                        });
                      }),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: ref
                  .read(orderRepositoryProvider)
                  .getDailyOrdersStream(_selectedDate),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  // Fallback or error view
                  return Text("Error loading live orders: ${snapshot.error}");
                }

                final orders = snapshot.data ?? [];

                // Live Breakdown
                final morningOrders = orders.where((o) => o['session'] == 'morning').toList();
                final eveningOrders = orders.where((o) => o['session'] == 'evening').toList();

                return Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.orange.shade800, Colors.orange.shade600],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.orange.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildSessionStatus("Morning Session", morningOrders),
                      const Divider(color: Colors.white24, height: 32),
                      _buildSessionStatus("Evening Session", eveningOrders),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 32),

            // Pending Leave Requests
            Text(
              "Pending Leave Requests",
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: ref
                  .read(leaveRepositoryProvider)
                  .getPendingLeavesStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: LinearProgressIndicator());
                }
                
                // Filter out locally processed leaves so they vanish instantly
                final requests = (snapshot.data ?? []).where((req) => 
                  !_processedLeaves.contains(req['id'])
                ).toList();

                if (requests.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.green.withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green),
                        SizedBox(width: 12),
                        Text("No pending leave requests."),
                      ],
                    ),
                  );
                }

                return Column(
                  children: requests.map((req) {
                    final profile = req['profiles'] ?? {};
                    final name = profile['full_name'] ?? 'User';
                    final dateStr = req['date'] as String;
                    final session = req['session'] as String? ?? 'full';
                    final date = DateTime.parse(dateStr);
                    final formattedDate = "${date.day}/${date.month}/${date.year}";

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                             mainAxisAlignment: MainAxisAlignment.spaceBetween,
                             children: [
                                Text(
                                  name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                                Container(
                                   padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                   decoration: BoxDecoration(
                                      color: Colors.orange,
                                      borderRadius: BorderRadius.circular(8)
                                   ),
                                   child: const Text("Pending", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                                )
                             ],
                          ),
                          const SizedBox(height: 4),
                          Text("Requested $session leave for $formattedDate", style: TextStyle(color: Colors.grey.shade700)),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                     setState(() { _processedLeaves.add(req['id']); });
                                     await ref.read(leaveRepositoryProvider).adminUpdateLeaveStatus(
                                        req['id'], req['user_id'], date, session, 'rejected'
                                     );
                                     messenger.showSnackBar(const SnackBar(content: Text("Leave Rejected")));
                                  } catch (e) {
                                     if(mounted) setState(() { _processedLeaves.remove(req['id']); });
                                     messenger.showSnackBar(SnackBar(content: Text("Error: $e")));
                                  }
                                },
                                child: const Text("Reject", style: TextStyle(color: Colors.red)),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                     setState(() { _processedLeaves.add(req['id']); });
                                     await ref.read(leaveRepositoryProvider).adminUpdateLeaveStatus(
                                        req['id'], req['user_id'], date, session, 'approved'
                                     );
                                     messenger.showSnackBar(const SnackBar(content: Text("Leave Approved")));
                                  } catch (e) {
                                     if(mounted) setState(() { _processedLeaves.remove(req['id']); });
                                     messenger.showSnackBar(SnackBar(content: Text("Error: $e")));
                                  }
                                },
                                style: FilledButton.styleFrom(backgroundColor: Colors.green),
                                child: const Text("Approve"),
                              ),
                            ],
                          )
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            // Expiry Alerts
            Text(
              "Subscription Alerts",
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: ref
                  .read(subscriptionRepositoryProvider)
                  .getExpiringSubscriptionsStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: LinearProgressIndicator());
                }
                // Filter out already-notified alerts
                final alerts = (snapshot.data ?? []).where((a) =>
                  !_notifiedAlerts.contains(a['id'])
                ).toList();

                if (alerts.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.green.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green),
                        const SizedBox(width: 12),
                        const Text("No subscriptions expiring soon (Live)."),
                      ],
                    ),
                  );
                }

                return Column(
                  children: alerts.map((alert) {
                    final profile = alert['profiles'] ?? {};
                    final name = profile['full_name'] ?? 'User';
                    final endDateStr = alert['end_date'] as String;
                    final endDate = DateTime.parse(endDateStr);
                    final daysLeft =
                        endDate.difference(DateTime.now()).inDays + 1;

                    return _buildAlertCard(
                      "$name's Plan Expiring",
                      "Ends in ${daysLeft < 0 ? 0 : daysLeft} days.",
                      Icons.warning_amber_rounded,
                      Colors.red,
                      onNotify: () => _notifyUserExpiry(alert),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 32),

            // Announcement Creator
            Text(
              "Post Announcement",
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _announcementController,
                    decoration: const InputDecoration(
                      hintText: "Enter message for all customers...",
                      border: InputBorder.none,
                      icon: Icon(Icons.campaign),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final message = _announcementController.text.trim();
                        if (message.isEmpty) return;

                        // Identify User
                        final user = ref
                            .read(authStateChangesProvider)
                            .value
                            ?.session
                            ?.user;
                        if (user == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("Error: User not found"),
                            ),
                          );
                          return;
                        }

                        // Post via Repo
                        try {
                          await ref
                              .read(announcementRepositoryProvider)
                              .createAnnouncement(
                                "Announcement",
                                message,
                                user.id,
                              );

                          if (mounted) {
                            // ignore: use_build_context_synchronously
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "Announcement sent to all customers!",
                                ),
                              ),
                            );
                            _announcementController.clear();
                            // Refresh announcements provider
                            ref.invalidate(activeAnnouncementsProvider);
                          }
                        } catch (e) {
                          if (mounted) {
                            // ignore: use_build_context_synchronously
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text("Error posting: $e")),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.send, size: 16),
                      label: const Text("Post"),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Order Generation
            Text(
              "Kitchen Management",
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.auto_awesome_motion,
                    size: 48,
                    color: Colors.indigo,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Generate Orders for Tomorrow",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "This will create order entries for all active subscriptions, skipping users on leave.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () async {
                      final tomorrow = DateTime.now().add(
                        const Duration(days: 1),
                      );
                      await _generateOrders(tomorrow);
                    },
                    icon: const Icon(Icons.play_circle_fill),
                    label: const Text("Generate Orders Now"),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionStatus(String title, List<dynamic> sessionOrders) {
    final vegCount = sessionOrders.where((o) => o['real_type'] == 'veg').length;
    final nonVegCount = sessionOrders.where((o) => o['real_type'] == 'non_veg').length;
    final customCount = sessionOrders.where((o) => o['real_type'] == 'custom').length;
    final total = sessionOrders.length;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
             Text(
              title,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 16,
                fontWeight: FontWeight.bold
              ),
            ),
             Text(
              "$total",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildSummaryItem("Veg", "$vegCount", Icons.grass),
            _buildSummaryItem("Non-Veg", "$nonVegCount", Icons.kebab_dining),
            _buildSummaryItem("Custom", "$customCount", Icons.tune),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryItem(String label, String count, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 20),
        const SizedBox(height: 4),
        Text(
          count,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildAlertCard(
    String title,
    String subtitle,
    IconData icon,
    Color color, {
    VoidCallback? onNotify,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  subtitle,
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onNotify,
            child: const Text("Notify"),
          ),
        ],
      ),
    );
  }

  Future<void> _notifyUserExpiry(Map<String, dynamic> alert) async {
    final messenger = ScaffoldMessenger.of(context);
    final userId = alert['user_id'] as String?;
    final subId = alert['id'] as String?;
    final profile = alert['profiles'] ?? {};
    final name = profile['full_name'] ?? 'User';
    final endDateStr = alert['end_date'] as String;
    final endDate = DateTime.parse(endDateStr);
    final daysLeft = endDate.difference(DateTime.now()).inDays + 1;

    if (userId == null || subId == null) return;

    // Immediately hide the card from UI
    setState(() { _notifiedAlerts.add(subId); });

    try {
      // Send notification to the user
      await ref.read(supabaseClientProvider).from('app_notifications').insert({
        'user_id': userId,
        'title': 'Subscription Expiring Soon',
        'message': 'Hi $name, your plan expires in ${daysLeft < 0 ? 0 : daysLeft} day${daysLeft == 1 ? '' : 's'}. Please renew to continue uninterrupted service.',
        'is_read': false,
        'type': 'system',
      });

      messenger.showSnackBar(
        SnackBar(
          content: Text("Notification sent to $name!"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      // Revert the UI dismissal on error
      if (mounted) setState(() { _notifiedAlerts.remove(subId); });
      messenger.showSnackBar(
        SnackBar(content: Text("Error sending notification: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildToggleBtn(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.orange : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.black54,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
