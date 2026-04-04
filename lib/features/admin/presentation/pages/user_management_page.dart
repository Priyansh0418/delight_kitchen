import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/providers/providers.dart';
import '../../../../data/models/tiffin_package.dart';

class UserManagementPage extends ConsumerStatefulWidget {
  const UserManagementPage({super.key});

  @override
  ConsumerState<UserManagementPage> createState() => _UserManagementPageState();
}

class _UserManagementPageState extends ConsumerState<UserManagementPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<Map<String, dynamic>> _allUsers = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text.toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final users = await ref.read(userRepositoryProvider).getAllUsersWithSubscriptions();
      setState(() { _allUsers = users; _isLoading = false; });
    } catch (e) {
      setState(() { _error = e.toString(); _isLoading = false; });
    }
  }

  List<Map<String, dynamic>> get _filteredUsers {
    if (_searchQuery.isEmpty) return _allUsers;
    return _allUsers.where((u) {
      final name = (u['full_name'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();
      return name.contains(_searchQuery) || email.contains(_searchQuery);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Manage Users'),
        backgroundColor: Colors.transparent,
        actions: [
          // Admin Bulk Extend All Subscriptions
          IconButton(
            tooltip: 'Extend All Subscriptions',
            onPressed: _showBulkExtendDialog,
            icon: const Icon(Icons.calendar_month_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadUsers,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by name or email...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // User List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Error: $_error', style: const TextStyle(color: Colors.red)),
                            const SizedBox(height: 12),
                            ElevatedButton(onPressed: _loadUsers, child: const Text('Retry')),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadUsers,
                        child: _filteredUsers.isEmpty
                            ? ListView(
                                children: [
                                  Center(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 60),
                                      child: Text(
                                        _searchQuery.isEmpty ? 'No users found' : 'No results for "$_searchQuery"',
                                        style: const TextStyle(color: Colors.grey),
                                      ),
                                    ),
                                  )
                                ],
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: _filteredUsers.length,
                                itemBuilder: (context, index) {
                                  return _buildUserCard(_filteredUsers[index]);
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final fullName = user['full_name'] ?? 'No Name';
    final email = user['email'] ?? 'No Email';
    final role = user['role'] ?? 'customer';
    final subs = user['subscriptions'];

    String planName = "No Active Plan";
    bool isActive = false;

    if (subs != null && (subs as List).isNotEmpty) {
      final activeSub = subs.firstWhere(
        (s) => s['status'] == 'active',
        orElse: () => null,
      );
      if (activeSub != null) {
        isActive = true;
        final pkg = activeSub['tiffin_packages'];
        planName = pkg != null ? "${pkg['name']} (${pkg['type']})" : "Active Subscription";
      }
    }

    final avatarUrl = user['avatar_url'] as String?;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isActive
              ? Colors.green.withValues(alpha: 0.1)
              : Colors.grey.withValues(alpha: 0.1),
          backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
              ? NetworkImage(avatarUrl)
              : null,
          child: avatarUrl == null || avatarUrl.isEmpty
              ? Icon(Icons.person, color: isActive ? Colors.green : Colors.grey)
              : null,
        ),
        title: Text(fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(email),
            const SizedBox(height: 2),
            Text(
              planName,
              style: TextStyle(
                color: isActive ? Colors.deepOrange : Colors.grey,
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ],
        ),
        trailing: Chip(
          label: Text(role.toUpperCase()),
          labelStyle: const TextStyle(fontSize: 10),
          visualDensity: VisualDensity.compact,
        ),
        onTap: () => _showUserManagementDialog(user, subs),
      ),
    );
  }

  void _showUserManagementDialog(Map<String, dynamic> user, dynamic subs) {
    final fullName = user['full_name'] ?? 'No Name';
    final userId = user['id'];

    Map<String, dynamic>? currentSub;
    if (subs != null && (subs as List).isNotEmpty) {
      currentSub = subs.firstWhere(
        (s) => s['status'] == 'active' || s['status'] == 'paused',
        orElse: () => null,
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Manage $fullName"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Email: ${user['email']}"),
            const SizedBox(height: 16),
            const Divider(),
            const Text("Subscription", style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (currentSub != null) ...[
              Text("Plan: ${currentSub['tiffin_packages']?['name'] ?? 'Custom Plan'}"),
              Text(
                "Status: ${currentSub['status'].toString().toUpperCase()}",
                style: TextStyle(
                  color: currentSub['status'] == 'active'
                      ? Colors.green
                      : currentSub['status'] == 'paused'
                          ? Colors.orange
                          : Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (currentSub['end_date'] != null)
                Text("Ends: ${currentSub['end_date'].toString().split(' ')[0]}"),
              const SizedBox(height: 4),
              Builder(builder: (_) {
                final used = (currentSub?['leave_days_extended'] as num?)?.toDouble() ?? 0.0;
                return Text(
                  "Leave days extended: $used / 5",
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                );
              }),
              const SizedBox(height: 12),

              // Pause / Resume
              if (currentSub['status'] == 'active') ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.orange),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _updateSubStatus(currentSub!['id'], 'paused');
                    },
                    icon: const Icon(Icons.pause),
                    label: const Text("Pause Subscription"),
                  ),
                ),
                const SizedBox(height: 8),
                // Cancel
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showCancelConfirmation(currentSub!['id'], fullName);
                    },
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text("Cancel Subscription"),
                  ),
                ),
              ] else if (currentSub['status'] == 'paused') ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.green),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _updateSubStatus(currentSub!['id'], 'active');
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text("Resume Subscription"),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showCancelConfirmation(currentSub!['id'], fullName);
                    },
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text("Cancel Subscription"),
                  ),
                ),
              ],
            ] else ...[
              const Text("No active subscription.", style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showStartSubscriptionDialog(userId, fullName);
                  },
                  icon: const Icon(Icons.add_task),
                  label: const Text("Start Subscription Manually"),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Close")),
        ],
      ),
    );
  }

  void _showCancelConfirmation(String subId, String userName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Cancel Subscription?"),
        content: Text(
          "Are you sure you want to cancel $userName's subscription?\n\n"
          "This action cannot be undone. You can start a new subscription later if needed.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("No, Keep It"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await _updateSubStatus(subId, 'cancelled');
            },
            child: const Text("Yes, Cancel"),
          ),
        ],
      ),
    );
  }


  Future<void> _updateSubStatus(String subId, String status) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(subscriptionRepositoryProvider).adminUpdateSubscriptionStatus(subId, status);
      messenger.showSnackBar(SnackBar(content: Text("Subscription ${status}d successfully!")));
      await _loadUsers(); // refresh list
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    }
  }

  // Admin bulk extend all subscriptions (for missed delivery days)
  void _showBulkExtendDialog() {
    int days = 1;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text("Extend All Subscriptions"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Use this when tiffins were not delivered on certain days.\n"
                "This will extend ALL active subscriptions by the selected number of days.",
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 20),
              const Text("Days to extend:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    onPressed: () => setS(() => days = (days - 1).clamp(1, 30)),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Expanded(
                    child: Text(
                      '$days day${days > 1 ? 's' : ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setS(() => days = (days + 1).clamp(1, 30)),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            FilledButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                try {
                  final count = await ref
                      .read(subscriptionRepositoryProvider)
                      .extendAllActiveSubscriptions(days);
                  messenger.showSnackBar(SnackBar(
                    content: Text("Extended $count subscriptions by $days day${days > 1 ? 's' : ''}!"),
                    backgroundColor: Colors.green,
                  ));
                  await _loadUsers();
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
                }
              },
              child: const Text("Confirm & Extend"),
            ),
          ],
        ),
      ),
    );
  }

  void _showStartSubscriptionDialog(String userId, String userName) {
    // Plan category: 'veg', 'non_veg', 'customised'
    String selectedCategory = 'veg';
    // Quantity: 'full' or 'half'
    String selectedQuantity = 'full';
    // Price (will be set by slider)
    double selectedPrice = 2500;
    
    DateTime startDate = DateTime.now();
    DateTime endDate = DateTime.now().add(const Duration(days: 30));

    // Price ranges
    double getMinPrice(String qty) => qty == 'half' ? 2000 : 2500;
    double getMaxPrice(String qty) => qty == 'half' ? 2500 : 3200;
    
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final isCustomised = selectedCategory == 'customised';
          final minPrice = getMinPrice(selectedQuantity);
          final maxPrice = getMaxPrice(selectedQuantity);
          
          // Clamp price when switching quantity
          if (!isCustomised && selectedPrice < minPrice) selectedPrice = minPrice;
          if (!isCustomised && selectedPrice > maxPrice) selectedPrice = maxPrice;
          
          // For customised, price is fixed at 6000
          final displayPrice = isCustomised ? 6000.0 : selectedPrice;
          
          return AlertDialog(
            title: Text("Start Plan for $userName"),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // === Category Selection ===
                    const Text("Select Plan:", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text("🥬 Veg"),
                          selected: selectedCategory == 'veg',
                          selectedColor: Colors.green.shade100,
                          onSelected: (_) => setS(() {
                            selectedCategory = 'veg';
                            selectedPrice = getMinPrice(selectedQuantity);
                          }),
                        ),
                        ChoiceChip(
                          label: const Text("🍗 Non-Veg"),
                          selected: selectedCategory == 'non_veg',
                          selectedColor: Colors.red.shade100,
                          onSelected: (_) => setS(() {
                            selectedCategory = 'non_veg';
                            selectedPrice = getMinPrice(selectedQuantity);
                          }),
                        ),
                        ChoiceChip(
                          label: const Text("⭐ Customised"),
                          selected: selectedCategory == 'customised',
                          selectedColor: Colors.purple.shade100,
                          onSelected: (_) => setS(() {
                            selectedCategory = 'customised';
                            selectedPrice = 6000;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // === Full/Half Selection (only for veg/non-veg) ===
                    if (!isCustomised) ...[
                      const Text("Select Quantity:", style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: RadioListTile<String>(
                              title: const Text("Full", style: TextStyle(fontSize: 14)),
                              subtitle: const Text("₹2500-3200", style: TextStyle(fontSize: 11)),
                              value: 'full',
                              groupValue: selectedQuantity,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (val) => setS(() {
                                selectedQuantity = val!;
                                selectedPrice = getMinPrice(val);
                              }),
                            ),
                          ),
                          Expanded(
                            child: RadioListTile<String>(
                              title: const Text("Half", style: TextStyle(fontSize: 14)),
                              subtitle: const Text("₹2000-2500", style: TextStyle(fontSize: 11)),
                              value: 'half',
                              groupValue: selectedQuantity,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (val) => setS(() {
                                selectedQuantity = val!;
                                selectedPrice = getMinPrice(val);
                              }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // === Price Slider ===
                      const Text("Set Price:", style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("₹${minPrice.toInt()}", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                          Text(
                            "₹${selectedPrice.toInt()}",
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepOrange,
                            ),
                          ),
                          Text("₹${maxPrice.toInt()}", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                        ],
                      ),
                      Slider(
                        value: selectedPrice,
                        min: minPrice,
                        max: maxPrice,
                        divisions: ((maxPrice - minPrice) / 100).round(),
                        label: "₹${selectedPrice.toInt()}",
                        onChanged: (val) => setS(() => selectedPrice = val),
                      ),
                    ] else ...[
                      // Customised plan price display
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.stars, color: Colors.purple),
                            SizedBox(width: 8),
                            Text("Premium Plan - ₹6000/month", style: TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // === Duration ===
                    const Text("Duration (Days):", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    TextFormField(
                      initialValue: "30",
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(border: OutlineInputBorder()),
                      onChanged: (val) {
                        final d = int.tryParse(val) ?? 30;
                        setS(() => endDate = startDate.add(Duration(days: d)));
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "End Date: ${endDate.toString().split(' ')[0]}",
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    
                    // Summary
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Summary", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 4),
                          Text("Plan: ${selectedCategory == 'veg' ? 'Veg' : selectedCategory == 'non_veg' ? 'Non-Veg' : 'Customised Premium'}", style: const TextStyle(fontSize: 12)),
                          if (!isCustomised)
                            Text("Quantity: ${selectedQuantity == 'full' ? 'Full' : 'Half'}", style: const TextStyle(fontSize: 12)),
                          Text("Price: ₹${displayPrice.toInt()}/month", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
              FilledButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(ctx);
                  try {
                    // Find matching tiffin package from DB to link, or use the first matching type
                    final pkgs = await ref.read(tiffinRepositoryProvider).getActiveTiffinPackages();
                    
                    TiffinPackage? matchingPkg;
                    if (isCustomised) {
                      matchingPkg = pkgs.firstWhere(
                        (p) => p.name.toLowerCase().contains('custom') || p.name.toLowerCase().contains('premium'),
                        orElse: () => pkgs.first,
                      );
                    } else {
                      matchingPkg = pkgs.firstWhere(
                        (p) => p.type == selectedCategory && !p.name.toLowerCase().contains('custom'),
                        orElse: () => pkgs.first,
                      );
                    }

                    await ref.read(subscriptionRepositoryProvider).adminCreateSubscription(
                      userId: userId,
                      tiffinPackageId: matchingPkg.id,
                      type: isCustomised ? 'veg' : selectedCategory,
                      startDate: startDate,
                      endDate: endDate,
                    );
                    messenger.showSnackBar(const SnackBar(content: Text("Subscription created!")));
                    await _loadUsers();
                  } catch (e) {
                    messenger.showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
                  }
                },
                child: const Text("Confirm & Start"),
              ),
            ],
          );
        },
      ),
    );
  }
}
