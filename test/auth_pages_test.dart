import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nexora/login_page.dart';
import 'package:nexora/register_page.dart';
import 'package:nexora/services/auth_service.dart';
import 'package:nexora/viewmodels/auth_viewmodel.dart';

import 'auth_viewmodel_test.dart' show FakeAuthService;

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late FakeAuthService service;

  Widget app(Widget home) => MaterialApp(
    home: home,
    routes: {
      '/main': (_) => const Scaffold(body: Text('MAIN SCREEN')),
      '/register': (_) =>
          RegisterPage(viewModel: AuthViewModel(service: service)),
    },
  );

  setUp(() => service = FakeAuthService());

  testWidgets('login with empty fields shows an error, stays on page', (
    t,
  ) async {
    await t.pumpWidget(
      app(LoginPage(viewModel: AuthViewModel(service: service))),
    );
    await t.tap(find.text('Log In'));
    await t.pumpAndSettle();

    expect(find.text('Please enter your email.'), findsOneWidget);
    expect(find.text('MAIN SCREEN'), findsNothing);
    expect(service.signInCalls, 0);
  });

  testWidgets('successful login navigates to the main screen', (t) async {
    await t.pumpWidget(
      app(LoginPage(viewModel: AuthViewModel(service: service))),
    );
    await t.enterText(find.byType(TextField).at(0), 'a@b.co');
    await t.enterText(find.byType(TextField).at(1), 'secret1');
    await t.tap(find.text('Log In'));
    await t.pumpAndSettle();

    expect(service.signInCalls, 1);
    expect(find.text('MAIN SCREEN'), findsOneWidget);
  });

  testWidgets('Sign Up link opens register; confirm-email returns to login '
      'with email prefilled', (t) async {
    service.signUpOutcome = SignUpOutcome.needsEmailConfirmation;
    await t.pumpWidget(
      app(LoginPage(viewModel: AuthViewModel(service: service))),
    );

    await t.ensureVisible(find.text('Sign Up'));
    await t.tap(find.text('Sign Up'));
    await t.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);

    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'explorer');
    await t.enterText(fields.at(1), 'new@b.co');
    await t.enterText(fields.at(2), 'secret1');
    await t.enterText(fields.at(3), 'secret1');
    await t.ensureVisible(find.text('Sign Up'));
    await t.tap(find.text('Sign Up'));
    await t.pumpAndSettle();

    expect(find.text('Check your email'), findsOneWidget);
    await t.tap(find.text('Go to Log In'));
    await t.pumpAndSettle();

    expect(find.text('Welcome to LoraGuide'), findsOneWidget);
    expect(find.text('new@b.co'), findsOneWidget);
  });
}
