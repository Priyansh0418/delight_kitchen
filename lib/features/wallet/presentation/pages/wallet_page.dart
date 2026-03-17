import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/providers/providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';

class WalletPage extends ConsumerStatefulWidget {
  const WalletPage({super.key});

  @override
  ConsumerState<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends ConsumerState<WalletPage> {
  final TextEditingController _amountController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Initialize SDK
    Future.microtask(() => ref.read(paymentRepositoryProvider).initSDK());
  }

  @override
  Widget build(BuildContext context) {
    final balanceAsync = ref.watch(walletBalanceProvider);
    final balance = balanceAsync.asData?.value ?? 0.0;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('My Wallet'),
        backgroundColor: Colors.transparent,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Balance Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'Available Balance',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '₹ ${balance.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Recharge Section
                Text(
                  'Top Up Wallet',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildAmountChip(context, 2700),
                    const SizedBox(width: 12),
                    _buildAmountChip(context, 3000),
                    const SizedBox(width: 12),
                    _buildAmountChip(context, 5000),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Enter Custom Amount',
                    prefixIcon: Icon(Icons.currency_rupee),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _isLoading ? null : _initiatePayment,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 56),
                    backgroundColor: Colors.indigo,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Pay with PhonePe'),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),

          // Fallback Global Loader if needed
          if (_isLoading)
            Container(
              color: Colors.black.withValues(alpha: 0.3),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildAmountChip(BuildContext context, int amount) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          _amountController.text = amount.toString();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.secondary.withValues(alpha: 0.2),
            ),
          ),
          child: Center(
            child: Text(
              '₹$amount',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _initiatePayment() async {
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Enter amount")));
      return;
    }
    final amount = double.tryParse(amountText);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Invalid amount")));
      return;
    }

    // Get User
    final user = ref.read(authStateChangesProvider).value?.session?.user;
    if (user == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please login first")));
      return;
    }

    setState(() => _isLoading = true);

    // Generate Transaction ID
    // Generate Transaction ID (using simple alphanumeric format)
    // Constraint: Max 35 chars, alphanumeric + special chars (-_)
    final txId = "MT${DateTime.now().millisecondsSinceEpoch}";
    debugPrint("Generated Transaction ID: $txId");

    try {
      final result = await ref
          .read(paymentRepositoryProvider)
          .startTransaction(
            transactionId: txId,
            amount:
                amount, // Checking with 1 rupee for test. Use 'amount' variable for real.
            userId: user.id,
            redirectUrl: "https://webhook.site/redirect-url",
          );

      if (result['status'] == 'SUCCESS') {
        if (result['message'] == "Redirecting to Payment Page") {
          // Web Flow: Show Dialog to Verify
          if (mounted) _showVerificationDialog(txId, amount);
        } else {
          // Native Flow (If we ever revert)
          _handleSuccess(amount, txId);
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Payment Failed: ${result['message'] ?? result['error'] ?? result.toString()}",
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Payment Exception: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showVerificationDialog(String txId, double amount) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text("Complete Payment"),
        content: const Text(
          "Please complete the payment in the browser.\n\nOnce done, click 'Verify Payment' below.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);
              await _verifyPayment(txId, amount);
            },
            child: const Text("Verify Payment"),
          ),
        ],
      ),
    );
  }

  Future<void> _verifyPayment(String txId, double amount) async {
    setState(() => _isLoading = true);
    try {
      final result = await ref
          .read(paymentRepositoryProvider)
          .checkTransactionStatus(txId);

      if (mounted) {
        // DEBUG: Popup to see what's happening
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text("Debug Status"),
            content: Text(result.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("OK"),
              ),
            ],
          ),
        );

        if (result['status'] == 'SUCCESS') {
          _handleSuccess(amount, txId);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Status: ${result['message']}"),
              backgroundColor: result['status'] == 'PENDING'
                  ? Colors.orange
                  : Colors.red,
            ),
          );
          // If pending, maybe show dialog again? For now just toast.
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSuccess(double amount, String txId) async {
    final user = ref.read(authStateChangesProvider).value?.session?.user;
    if (user == null) return;

    // Add Money to Wallet in Backend
    try {
      await ref
          .read(walletRepositoryProvider)
          .addFunds(user.id, amount, "Recharge (PhonePe $txId)");
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("₹$amount Added Successfully!")));
      _amountController.clear();
      ref.invalidate(walletBalanceProvider); // Refresh Balance
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Payment Success but Wallet failed: $e")),
      );
    }
  }
}
