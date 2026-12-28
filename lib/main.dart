import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/chat_overlay.dart';
import 'screens/main_navigation.dart';
import 'splash_page.dart';
import 'login_page.dart';
import 'register_page.dart';
import 'viewmodels/app_data.dart';

const String supabaseUrl = 'https://lpkbcvlylrboqczywcgc.supabase.co';

const String supabasePublishableKey =
    'sb_publishable_hN4EEp472DJeZxUoUPGeDg_PIlf8bJG';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  await testSupabaseConnection();

  runApp(
    MyApp(isLoggedIn: Supabase.instance.client.auth.currentSession != null),
  );
}

// Test Supabase initialization
Future<void> testSupabaseConnection() async {
  try {
    final supabase = Supabase.instance.client;

    debugPrint('Supabase connection initialized!');
    debugPrint('Project URL: ${supabase.rest.url}');
  } catch (e) {
    debugPrint('Supabase connection error: $e');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.isLoggedIn = false, this.appData});

  /// True when Supabase restored a saved session at startup.
  final bool isLoggedIn;

  /// Shared app data; created here unless injected (e.g. by tests).
  final AppData? appData;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppData _appData;
  final _routes = ChatRoutes();

  @override
  void initState() {
    super.initState();
    _appData = widget.appData ?? AppData();
    // Loads the user's data now and again on every login/logout.
    _appData.start();
  }

  @override
  void dispose() {
    if (widget.appData == null) _appData.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      data: _appData,
      child: MaterialApp(
        title: 'Nexora',
        navigatorObservers: [_routes],
        builder: (context, child) => ChatOverlay(
          routes: _routes, chat: _appData.chat, child: child!,
        ),
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        // Returning users skip the splash/login flow.
        home: widget.isLoggedIn ? const MainNavigation() : const SplashPage(),
        routes: {
          '/main': (context) => const MainNavigation(),
          '/home': (context) => const MainNavigation(),
          '/homepage': (context) => const MainNavigation(),
          '/login': (context) => const LoginPage(),
          '/register': (context) => const RegisterPage(),
          '/splash': (context) => const SplashPage(),
        },
      ),
    );
  }
}
