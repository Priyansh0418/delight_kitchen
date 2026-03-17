import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/signup_page.dart';
import '../../features/auth/presentation/pages/admin_login_page.dart';
import '../../features/auth/presentation/pages/splash_screen.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/customer/presentation/pages/customer_home_page.dart';
import '../../features/customer/presentation/pages/booking_page.dart';
import '../../features/customer/presentation/pages/profile_page.dart';
import '../../features/wallet/presentation/pages/wallet_page.dart';
import '../../features/admin/presentation/pages/admin_dashboard.dart';
import '../../features/admin/presentation/pages/user_management_page.dart';
import '../../features/admin/presentation/pages/reports_page.dart';
import '../../features/admin/presentation/pages/delivery_list_page.dart';
import '../../features/customer/presentation/pages/notifications_page.dart';
import '../../features/customer/presentation/pages/order_history_page.dart';
import '../../features/customer/presentation/pages/help_support_page.dart';
import '../../features/customer/presentation/pages/legal_page.dart';

part 'router.g.dart';

@riverpod
GoRouter router(Ref ref) {
  ref.watch(authStateChangesProvider);

  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(path: '/signup', builder: (context, state) => const SignupPage()),
      GoRoute(
        path: '/admin/login',
        builder: (context, state) => const AdminLoginPage(),
      ),

      // Customer Routes
      GoRoute(
        path: '/customer/home',
        builder: (context, state) => const CustomerHomePage(),
      ),
      GoRoute(path: '/wallet', builder: (context, state) => const WalletPage()),
      GoRoute(
        path: '/booking',
        builder: (context, state) => const BookingPage(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfilePage(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsPage(),
      ),
      GoRoute(
        path: '/order-history',
        builder: (context, state) => const OrderHistoryPage(),
      ),
      GoRoute(
        path: '/help-support',
        builder: (context, state) => const HelpSupportPage(),
      ),

      // Admin Routes
      GoRoute(
        path: '/admin/dashboard',
        builder: (context, state) => const AdminDashboard(),
      ),
      GoRoute(
        path: '/admin/users',
        builder: (context, state) => const UserManagementPage(),
      ),
      GoRoute(
        path: '/admin/reports',
        builder: (context, state) => const ReportsPage(),
      ),
      GoRoute(
        path: '/admin/delivery',
        builder: (context, state) => const DeliveryListPage(),
      ),
      GoRoute(
        path: '/privacy-policy',
        builder: (context, state) => const PrivacyPolicyPage(),
      ),
      GoRoute(
        path: '/terms-of-service',
        builder: (context, state) => const TermsOfServicePage(),
      ),
    ],
    redirect: (context, state) {
      final session = Supabase.instance.client.auth.currentSession;
      final isStandardLogin =
          state.uri.path == '/login' || state.uri.path == '/signup';
      final isAdminLogin = state.uri.path.startsWith('/admin/login');
      final isAnyLogin = isStandardLogin || isAdminLogin;

      if (session != null) {
        // User is logged in
        if (isAnyLogin || state.uri.path == '/') {
          // Check Role
          final role = session.user.userMetadata?['role'] ?? 'customer';
          if (role == 'admin') {
            return '/admin/dashboard';
          }
          // Customer Logic
          if (isAdminLogin) {
            // Allow customer to stay on Admin Login page to see "Access Denied"
            return null;
          }
          return '/customer/home';
        }
      } else {
        // User is not logged in
        if (!isAnyLogin && state.uri.path != '/') {
          // Default to customer login if trying to access protected route directly
          // But if they were trying to access /admin/dashboard, maybe send to admin/login?
          if (state.uri.path.startsWith('/admin')) {
            return '/admin/login';
          }
          return '/login';
        }
      }
      return null;
    },
  );
}
