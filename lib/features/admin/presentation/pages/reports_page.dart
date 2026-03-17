import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Reports & Analytics'),
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _buildReportCard(
              context,
              'Sales Report',
              'Monthly revenue breakdown',
              Icons.bar_chart,
              Colors.blue,
            ),
            const SizedBox(height: 16),
            _buildReportCard(
              context,
              'Order Volume',
              'Daily order analysis',
              Icons.show_chart,
              Colors.purple,
            ),
            const SizedBox(height: 16),
            _buildReportCard(
              context,
              'User Growth',
              'New registrations vs churn',
              Icons.people_outline,
              Colors.orange,
            ),
            const SizedBox(height: 16),
            _buildReportCard(
              context,
              'Delivery Performance',
              'Average delivery time & ratings',
              Icons.motorcycle,
              Colors.green,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportCard(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: color, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              // Trigger download
            },
            icon: const Icon(Icons.download_rounded),
            color: Theme.of(context).colorScheme.secondary,
          ),
        ],
      ),
    );
  }
}
