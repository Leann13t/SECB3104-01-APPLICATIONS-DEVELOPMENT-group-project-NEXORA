import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'screens/main_navigation.dart';
import 'splash_page.dart';
import 'login_page.dart';
import 'register_page.dart';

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

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.isLoggedIn = false});

  /// True when Supabase restored a saved session at startup.
  final bool isLoggedIn;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nexora',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // Returning users skip the splash/login flow.
      home: isLoggedIn ? const MainNavigation() : const SplashPage(),
      routes: {
        '/main': (context) => MainNavigation(
          isNewUser: ModalRoute.of(context)?.settings.arguments == true,
        ),
        '/home': (context) => const MainNavigation(),
        '/homepage': (context) => const MainNavigation(),
        '/login': (context) => const LoginPage(),
        '/register': (context) => const RegisterPage(),
        '/splash': (context) => const SplashPage(),
      },
    );
  }
}
