import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_links/app_links.dart';
import 'core/router/router.dart';
import 'core/theme/app_theme.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/constants/supabase_constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Supabase.initialize(
    url: SupabaseConstants.url,
    anonKey: SupabaseConstants.anonKey,
  );

  // Handle deep link on cold start (app was closed)
  final appLinks = AppLinks();
  try {
    final initialLink = await appLinks.getInitialLink();
    if (initialLink != null) {
      await Supabase.instance.client.auth.getSessionFromUrl(initialLink);
    }
  } catch (_) {
    // No initial link or session processing failed - continue normally
  }

  // Listen for deep links while app is running (warm start)
  appLinks.uriLinkStream.listen((uri) async {
    try {
      await Supabase.instance.client.auth.getSessionFromUrl(uri);
    } catch (_) {
      // Ignore errors from non-auth links
    }
  });

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Delight Kitchen',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
