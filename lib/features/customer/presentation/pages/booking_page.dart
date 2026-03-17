import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/providers/providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';

class BookingPage extends ConsumerStatefulWidget {
  const BookingPage({super.key});

  @override
  ConsumerState<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends ConsumerState<BookingPage> {
  DateTime _focusedDay = DateTime.now();

  final List<String> _monthNames = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December",
  ];

  // Constraint
  final int _maxLeavesPerMonth = 5;

  @override
  Widget build(BuildContext context) {
    // Watch Leaves Provider
    final leavesAsync = ref.watch(myLeavesProvider);

    // Convert Async List<Leave> to List for Calendar
    final List<dynamic> currentLeaves = [];
    leavesAsync.whenData((leaves) {
      currentLeaves.addAll(leaves); 
    });

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Manage Leaves'),
        backgroundColor: Colors.transparent,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegendItem(Colors.green.shade100, "Delivery", Colors.green),
                const SizedBox(width: 12),
                _buildLegendItem(Colors.orange.shade100, "Pending", Colors.orange),
                const SizedBox(width: 12),
                _buildLegendItem(Colors.red.shade100, "On Leave", Colors.red),
              ],
            ),
          ),

          // Custom Calendar
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Month Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () {
                            setState(() {
                              _focusedDay = DateTime(
                                _focusedDay.year,
                                _focusedDay.month - 1,
                              );
                            });
                          },
                        ),
                        Text(
                          "${_monthNames[_focusedDay.month - 1]} ${_focusedDay.year}",
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () {
                            setState(() {
                              _focusedDay = DateTime(
                                _focusedDay.year,
                                _focusedDay.month + 1,
                              );
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Week Days Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children:
                          ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
                              .map(
                                (d) => Text(
                                  d,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey,
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                    const SizedBox(height: 8),
                    // Days Grid
                    _buildCalendarGrid(currentLeaves),
                  ],
                ),
              ),
            ),
          ),

          // Info Card
          // ... (keep existing info card below)
        ],
      ),
    );
  }

  // Helper properties
  // DateTime _focusedDay moved to top state
  // List<String> _monthNames moved to top state

  Widget _buildCalendarGrid(List<dynamic> leaves) {
    final daysInMonth = DateUtils.getDaysInMonth(
      _focusedDay.year,
      _focusedDay.month,
    );
    final firstDayOfMonth = DateTime(_focusedDay.year, _focusedDay.month, 1);
    // DateTime.weekday returns 1 (Mon) to 7 (Sun).
    // If standard calendar adds Sun at start:
    // If we want Sun to be 0 index.
    // Let's assume standard generic logic: Sun=0, Mon=1.
    // DateTime: 1=Mon, 7=Sun.
    // offset = (firstDay.weekday) % 7; // If Sun(7) -> 0. Mon(1) -> 1. Correct.
    final offset = firstDayOfMonth.weekday % 7;

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 1.0,
      ),
      itemCount: daysInMonth + offset,
      itemBuilder: (context, index) {
        if (index < offset) return const SizedBox.shrink();

        final day = index - offset + 1;
        final date = DateTime(_focusedDay.year, _focusedDay.month, day);
        final isToday = DateUtils.isSameDay(date, DateTime.now());
        final isPast = date.isBefore(DateTime.now()) && !isToday;

        // Optimize check
        final leaveObj = leaves.where((l) => DateUtils.isSameDay(l.date, date)).firstOrNull;
        final isLeave = leaveObj != null;
        final isPending = isLeave && leaveObj.status == 'pending';

        return GestureDetector(
          onTap: isPast ? null : () => _handleDateSelection(date, leaves),
          child: Container(
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isPending
                  ? Colors.orange.shade100
                  : isLeave
                  ? Colors.red.shade100 // Highlight LEAVE
                  : isToday
                  ? Colors.blue.shade100
                  : Colors.green.shade50, // Default Active/Available
              border: Border.all(
                color: isPending
                    ? Colors.orange
                    : isLeave
                    ? Colors.red
                    : isToday
                    ? Colors.blue
                    : Colors.transparent,
                width: isToday || isLeave ? 2 : 0,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                "$day",
                style: TextStyle(
                  color: isPast ? Colors.grey : Colors.black87,
                  fontWeight: isToday || isLeave
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _handleDateSelection(DateTime date, List<dynamic> currentLeaves) {
    // Normalize date to ignore time
    final selectedDate = DateTime(date.year, date.month, date.day);

    // Check if it's already a leave
    final leaveObj = currentLeaves.where(
      (d) => DateUtils.isSameDay(d.date, selectedDate),
    ).firstOrNull;
    final isLeave = leaveObj != null;
    
    if (isLeave) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Cancel Leave"),
          content: Text(
            "Do you want to restore delivery for ${date.day}/${date.month}?\n(Currently marked as ${leaveObj.session} leave - ${leaveObj.status})",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Back"),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                _removeLeaveDate(selectedDate);
              },
              style: FilledButton.styleFrom(
                backgroundColor: Colors.green,
              ),
              child: const Text("Restore Delivery"),
            ),
          ],
        ),
      );
    } else {
      // Show Session Selection Dialog
      showDialog(
        context: context,
        builder: (context) {
           String tempSession = 'full';
           return StatefulBuilder(
             builder: (context, setState) {
               return AlertDialog(
                  title: const Text("Mark as Leave"),
                  content: Column(
                     mainAxisSize: MainAxisSize.min,
                     children: [
                        Text("Select session for ${date.day}/${date.month}:"),
                        const SizedBox(height: 16),
                        RadioListTile<String>(
                           title: const Text('Full Day'),
                           value: 'full',
                           groupValue: tempSession,
                           onChanged: (v) => setState(() => tempSession = v!),
                        ),
                        RadioListTile<String>(
                           title: const Text('Morning Only'),
                           value: 'morning',
                           groupValue: tempSession,
                           onChanged: (v) => setState(() => tempSession = v!),
                        ),
                        RadioListTile<String>(
                           title: const Text('Evening Only'),
                           value: 'evening',
                           groupValue: tempSession,
                           onChanged: (v) => setState(() => tempSession = v!),
                        ),
                     ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text("Cancel"),
                    ),
                    FilledButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _addLeave(currentLeaves, selectedDate, tempSession);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                      ),
                      child: const Text("Request Leave"),
                    ),
                  ],
               );
             }
           );
        }
      );
    }
  }


  Future<void> _addLeave(List<dynamic> currentLeaves, DateTime date, String session) async {
    // Check constraint
    final leavesThisMonth = currentLeaves
        .where((d) => d.date.month == date.month && d.date.year == date.year)
        .length;

    if (leavesThisMonth >= _maxLeavesPerMonth) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Cannot mark more than $_maxLeavesPerMonth leaves in a month!",
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final user = ref.read(authStateChangesProvider).value?.session?.user;
    if (user == null) return;

    try {
      await ref.read(leaveRepositoryProvider).addLeave(user.id, date, session);
      ref.invalidate(myLeavesProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Leave marked successfully")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }

  Future<void> _removeLeaveDate(DateTime date) async {
    final user = ref.read(authStateChangesProvider).value?.session?.user;
    if (user == null) return;

    try {
      // 1. Remove Leave & Delete Alert
      await ref.read(leaveRepositoryProvider).removeLeave(user.id, date);

      // 2. Restore Order (Undo)
      await ref.read(orderRepositoryProvider).restoreDailyOrder(user.id, date);

      ref.invalidate(myLeavesProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Delivery restored for that day!")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }

  Widget _buildLegendItem(Color color, String label, Color dotColor) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: dotColor),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }
}
