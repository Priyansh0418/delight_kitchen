import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart'; // For Clipboard
import '../../../../data/providers/providers.dart';
import '../../../../data/models/order.dart';

class DeliveryListPage extends ConsumerStatefulWidget {
  const DeliveryListPage({super.key});

  @override
  ConsumerState<DeliveryListPage> createState() => _DeliveryListPageState();
}

class _DeliveryListPageState extends ConsumerState<DeliveryListPage> {
  DateTime _selectedDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Delivery Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: "Copy List to Clipboard",
            onPressed: () => _copyToClipboard(ref),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2025),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                setState(() => _selectedDate = picked);
              }
            },
          ),
        ],
      ),
      body: FutureBuilder<List<Order>>(
        future: ref
            .read(orderRepositoryProvider)
            .getOrdersByDate(_selectedDate),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final orders = snapshot.data ?? [];

          if (orders.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.local_shipping_outlined,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "No deliveries for ${_formatDate(_selectedDate)}",
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              return _buildDeliveryCard(order);
            },
          );
        },
      ),
    );
  }

  Widget _buildDeliveryCard(Order order) {
    Color typeColor = Colors.green;
    if (order.type == 'non_veg') typeColor = Colors.red;
    if ((order.type ?? '').toLowerCase().contains('custom')) {
      typeColor = Colors.purple;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.location_on,
                  color: Theme.of(context).colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    order.userAddress ?? "Address Not Provided",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: typeColor.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    (order.type ?? 'Veg').toUpperCase(),
                    style: TextStyle(
                      color: typeColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (order.session != null && order.session != 'full') ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      order.session!.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.blue,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                Icon(Icons.person_outline, color: Colors.grey[600], size: 18),
                const SizedBox(width: 8),
                Text(order.userName ?? "Unknown User"),
                const SizedBox(width: 16),
                Icon(Icons.phone_outlined, color: Colors.grey[600], size: 18),
                const SizedBox(width: 8),
                Text(order.userPhone ?? "No Phone"),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (order.status == 'delivered')
                  const Chip(
                    label: Text("Delivered"),
                    backgroundColor: Colors.greenAccent,
                  ),
                if (order.status == 'pending')
                  const Chip(
                    label: Text("Pending"),
                    backgroundColor: Colors.orangeAccent,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    return "${d.day}/${d.month}/${d.year}";
  }

  Future<void> _copyToClipboard(WidgetRef ref) async {
    try {
      final orders = await ref
          .read(orderRepositoryProvider)
          .getOrdersByDate(_selectedDate);
      if (orders.isEmpty) return;

      StringBuffer sb = StringBuffer();
      sb.writeln("📅 Delivery List for ${_formatDate(_selectedDate)}");
      sb.writeln("-----------------------------------");

      for (var o in orders) {
        sb.writeln("📍 ${o.userAddress ?? 'No Address'}");
        sb.writeln("👤 ${o.userName} (${o.userPhone})");
        final sessionStr = (o.session != null && o.session != 'full') ? " [${o.session?.toUpperCase()}]" : "";
        sb.writeln("🍱 ${o.type?.toUpperCase()}$sessionStr");
        sb.writeln("-----------------------------------");
      }

      await Clipboard.setData(ClipboardData(text: sb.toString()));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("List copied to clipboard!")),
        );
      }
    } catch (e) {
      // handle error
    }
  }
}
