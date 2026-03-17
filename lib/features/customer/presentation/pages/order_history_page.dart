import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import 'package:intl/intl.dart';

class OrderHistoryPage extends ConsumerWidget {
  const OrderHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateChangesProvider).value?.session?.user;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Order History'),
        backgroundColor: Colors.transparent,
      ),
      body: user == null
          ? const Center(child: Text("Please login"))
          : FutureBuilder<dynamic>(
              // Fetching data manually for now as we don't have a getOrders(userId) in OrderRepo yet exposed nicely
              // Actually I'll check OrderRepository method. If not I'll just use client.
              // Assuming OrderRepository needs update or use client directly for speed.
              future: Supabase.instance.client
                  .from('orders')
                  .select('*, tiffin_packages(name)')
                  .eq('user_id', user.id)
                  .order('date', ascending: false),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final orders = snapshot.data as List<dynamic>? ?? [];

                if (orders.isEmpty) {
                  return const Center(child: Text("No orders found"));
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final date = DateTime.parse(order['date']);
                    final status = order['status'] ?? 'pending';
                    final packageName =
                        order['tiffin_packages']?['name'] ?? 'Meal';

                    Color statusColor = Colors.orange;
                    if (status == 'delivered') statusColor = Colors.green;
                    if (status == 'cancelled') statusColor = Colors.red;

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.grey.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                packageName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('EEE, MMM d').format(date),
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              status.toString().toUpperCase(),
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
