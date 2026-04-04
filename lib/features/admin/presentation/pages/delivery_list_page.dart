import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart'; // For Clipboard
import '../../../../data/providers/providers.dart';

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
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: ref
            .read(orderRepositoryProvider)
            .getDeliveryListStream(_selectedDate),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final deliveries = snapshot.data ?? [];

          if (deliveries.isEmpty) {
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
            itemCount: deliveries.length,
            itemBuilder: (context, index) {
              final delivery = deliveries[index];
              return _buildDeliveryCard(delivery);
            },
          );
        },
      ),
    );
  }

  Widget _buildDeliveryCard(Map<String, dynamic> delivery) {
    final type = delivery['item_type'] as String? ?? 'veg';
    final session = delivery['session'] as String?;
    final userName = delivery['user_name'] as String? ?? 'Unknown User';
    final userAddress = delivery['user_address'] as String? ?? 'Address Not Provided';
    final userPhone = delivery['user_phone'] as String? ?? 'No Phone';
    final status = delivery['status'] as String? ?? 'pending';

    Color typeColor = Colors.green;
    if (type == 'non_veg') typeColor = Colors.red;
    if (type.toLowerCase().contains('custom')) {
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
                    userAddress,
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
                    type.toUpperCase(),
                    style: TextStyle(
                      color: typeColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (session != null && session != 'full') ...[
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
                      session.toUpperCase(),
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
                Text(userName),
                const SizedBox(width: 16),
                Icon(Icons.phone_outlined, color: Colors.grey[600], size: 18),
                const SizedBox(width: 8),
                Text(userPhone),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (status == 'delivered')
                  const Chip(
                    label: Text("Delivered"),
                    backgroundColor: Colors.greenAccent,
                  ),
                if (status == 'pending')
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
      // Use stream's current data by fetching once
      final dateStr =
          "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";
      
      final response = await ref
          .read(supabaseClientProvider)
          .from('orders')
          .select('*, profiles(full_name, address, phone), subscriptions(status)')
          .eq('date', dateStr)
          .eq('status', 'pending');

      if (response.isEmpty) return;

      // Filter to only active subscription orders
      final orders = (response as List).where((o) {
        final sub = o['subscriptions'];
        return sub == null || sub['status'] == 'active';
      }).toList();

      // Deduplicate: group by user_id, keep the latest per user per session
      final Map<String, Map<String, dynamic>> userSessionMap = {};
      for (var o in orders) {
        final key = '${o['user_id']}_${o['session']}';
        userSessionMap[key] = o;
      }

      StringBuffer sb = StringBuffer();
      sb.writeln("📅 Delivery List for ${_formatDate(_selectedDate)}");
      sb.writeln("-----------------------------------");

      for (var o in userSessionMap.values) {
        final profile = o['profiles'];
        final name = profile?['full_name'] ?? 'Unknown';
        final address = profile?['address'] ?? 'No Address';
        final phone = profile?['phone'] ?? 'No Phone';
        final sessionStr = (o['session'] != null && o['session'] != 'full') ? " [${(o['session'] as String).toUpperCase()}]" : "";
        sb.writeln("📍 $address");
        sb.writeln("👤 $name ($phone)");
        sb.writeln("🍱 ${(o['item_type'] as String?)?.toUpperCase() ?? 'VEG'}$sessionStr");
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
