import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../repositories/tiffin_repository.dart';
import '../repositories/announcement_repository.dart';
import '../repositories/subscription_repository.dart';
import '../repositories/leave_repository.dart';
import '../repositories/order_repository.dart';
import '../repositories/wallet_repository.dart';
import '../repositories/user_repository.dart';
import '../repositories/payment_repository.dart';

import '../models/models.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';

part 'providers.g.dart';

// --- Client Provider ---
@riverpod
SupabaseClient supabaseClient(Ref ref) {
  return Supabase.instance.client;
}

// --- Repositories ---
@riverpod
TiffinRepository tiffinRepository(Ref ref) {
  return TiffinRepository(ref.watch(supabaseClientProvider));
}

@riverpod
AnnouncementRepository announcementRepository(Ref ref) {
  return AnnouncementRepository(ref.watch(supabaseClientProvider));
}

@riverpod
SubscriptionRepository subscriptionRepository(Ref ref) {
  return SubscriptionRepository(ref.watch(supabaseClientProvider));
}

@riverpod
LeaveRepository leaveRepository(Ref ref) {
  return LeaveRepository(ref.watch(supabaseClientProvider));
}

@riverpod
OrderRepository orderRepository(Ref ref) {
  return OrderRepository(ref.watch(supabaseClientProvider));
}

// --- Data Streams/Futures ---

@riverpod
Future<List<TiffinPackage>> tiffinPackages(Ref ref) {
  return ref.watch(tiffinRepositoryProvider).getActiveTiffinPackages();
}

@riverpod
Future<List<Announcement>> activeAnnouncements(Ref ref) {
  return ref.watch(announcementRepositoryProvider).getActiveAnnouncements();
}

@riverpod
Future<Subscription?> activeSubscription(Ref ref) {
  final user = ref.watch(authStateChangesProvider).value?.session?.user;
  if (user == null) return Future.value(null);
  return ref
      .watch(subscriptionRepositoryProvider)
      .getActiveSubscription(user.id);
}

@riverpod
Future<List<Leave>> myLeaves(Ref ref) {
  final user = ref.watch(authStateChangesProvider).value?.session?.user;
  if (user == null) return Future.value([]);
  return ref.watch(leaveRepositoryProvider).getLeaves(user.id);
}

// --- Wallet ---
@riverpod
WalletRepository walletRepository(Ref ref) {
  return WalletRepository(ref.watch(supabaseClientProvider));
}

@riverpod
Future<double> walletBalance(Ref ref) {
  final user = ref.watch(authStateChangesProvider).value?.session?.user;
  if (user == null) return Future.value(0.0);
  return ref.watch(walletRepositoryProvider).getBalance(user.id);
}

// --- User Profile ---
@riverpod
UserRepository userRepository(Ref ref) {
  return UserRepository(ref.watch(supabaseClientProvider));
}

@riverpod
PaymentRepository paymentRepository(Ref ref) {
  return PaymentRepository();
}

@riverpod
Future<Map<String, dynamic>?> userProfile(Ref ref) {
  final user = ref.watch(authStateChangesProvider).value?.session?.user;
  if (user == null) return Future.value(null);
  return ref.watch(userRepositoryProvider).getProfile(user.id);
}

// --- Notifications Stream ---
// Use this with ref.watch so the badge updates reactively after mark-as-read
@riverpod
Stream<List<Map<String, dynamic>>> userNotificationsStream(Ref ref) {
  final user = ref.watch(authStateChangesProvider).value?.session?.user;
  if (user == null) return const Stream.empty();
  return ref.watch(supabaseClientProvider)
      .from('app_notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .order('created_at', ascending: false)
      .map((data) => List<Map<String, dynamic>>.from(data));
}
