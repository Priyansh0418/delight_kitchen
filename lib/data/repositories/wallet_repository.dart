import 'package:supabase_flutter/supabase_flutter.dart';

class WalletRepository {
  final SupabaseClient _client;

  WalletRepository(this._client);

  Future<double> getBalance(String userId) async {
    final response = await _client
        .from('wallets')
        .select('balance')
        .eq('user_id', userId)
        .maybeSingle();

    if (response == null) return 0.0;
    return (response['balance'] as num).toDouble();
  }

  // Method to create wallet if not exists (usually done on signup trigger but good to have)
  Future<void> createWallet(String userId) async {
    await _client.from('wallets').insert({'user_id': userId, 'balance': 0});
  }

  Future<void> addFunds(
    String userId,
    double amount,
    String description,
  ) async {
    // 1. Get current balance
    final balance = await getBalance(userId);
    final newBalance = balance + amount;

    // 2. Update Wallet
    // 2. Update Wallet (Avoid Upsert for better RLS compatibility)
    try {
      final existing = await _client
          .from('wallets')
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (existing != null) {
        final res = await _client
            .from('wallets')
            .update({
              'balance': newBalance,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('user_id', userId)
            .select(); // Verify update

        if (res.isEmpty) {
          throw "Wallet Update Failed (Silent RLS Block). Please run fix_wallet_permissions.sql";
        }
      } else {
        final res = await _client.from('wallets').insert({
          'user_id': userId,
          'balance': newBalance,
          'updated_at': DateTime.now().toIso8601String(),
        }).select();

        if (res.isEmpty) {
          throw "Wallet Creation Failed (RLS Block). Please run fix_wallet_permissions.sql";
        }
      }
    } catch (e) {
      // print("CRITICAL ERROR adding funds: $e");
      rethrow; // Rethrow to show in UI
    }

    // 3. Log Transaction (Optional: Create a transactions table later)
    // await _client.from('transactions').insert({...});
  }
}
