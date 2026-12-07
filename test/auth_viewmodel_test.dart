import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nexora/services/auth_service.dart';
import 'package:nexora/viewmodels/auth_viewmodel.dart';

/// In-memory stand-in for [AuthService] so tests never hit Supabase.
class FakeAuthService implements AuthService {
  Object? signInError;
  Object? signUpError;
  SignUpOutcome signUpOutcome = SignUpOutcome.signedIn;
  int signInCalls = 0;
  int signUpCalls = 0;
  String? resetEmail;

  @override
  Stream<AuthState> get authStateChanges => const Stream.empty();

  @override
  User? get currentUser => null;

  @override
  Session? get currentSession => null;

  @override
  Future<User> signIn({required String email, required String password}) async {
    signInCalls++;
    if (signInError != null) throw signInError!;
    return User(
      id: 'user-1',
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      email: email,
      createdAt: DateTime(2026).toIso8601String(),
    );
  }

  @override
  Future<SignUpOutcome> signUp({
    required String username,
    required String email,
    required String password,
  }) async {
    signUpCalls++;
    if (signUpError != null) throw signUpError!;
    return signUpOutcome;
  }

  @override
  Future<void> ensureProfile(User user, {String? username}) async {}

  @override
  Future<void> sendPasswordReset(String email) async => resetEmail = email;

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signOut() async {}
}

void main() {
  late FakeAuthService service;
  late AuthViewModel vm;

  setUp(() {
    service = FakeAuthService();
    vm = AuthViewModel(service: service);
  });

  group('validation', () {
    test('email', () {
      expect(AuthViewModel.validateEmail(''), isNotNull);
      expect(AuthViewModel.validateEmail('not-an-email'), isNotNull);
      expect(AuthViewModel.validateEmail('a@b.co'), isNull);
    });

    test('password', () {
      expect(AuthViewModel.validatePassword(''), isNotNull);
      expect(AuthViewModel.validatePassword('12345'), isNotNull);
      expect(AuthViewModel.validatePassword('123456'), isNull);
    });

    test('username', () {
      expect(AuthViewModel.validateUsername('ab'), isNotNull);
      expect(AuthViewModel.validateUsername('has space'), isNotNull);
      expect(AuthViewModel.validateUsername('kuching_explorer'), isNull);
    });
  });

  group('login', () {
    test('rejects empty fields without calling Supabase', () async {
      expect(await vm.login(email: '', password: ''), isFalse);
      expect(vm.errorMessage, isNotNull);
      expect(service.signInCalls, 0);
    });

    test('succeeds with valid credentials', () async {
      expect(await vm.login(email: 'a@b.co', password: 'secret1'), isTrue);
      expect(vm.errorMessage, isNull);
      expect(vm.isLoading, isFalse);
    });

    test('shows a friendly message for wrong password', () async {
      service.signInError = const AuthException('Invalid login credentials');
      expect(await vm.login(email: 'a@b.co', password: 'wrong1'), isFalse);
      expect(vm.errorMessage, 'Incorrect email or password.');
      expect(vm.isLoading, isFalse);
    });

    test('shows a network message when offline', () async {
      service.signInError = AuthRetryableFetchException(message: 'offline');
      await vm.login(email: 'a@b.co', password: 'secret1');
      expect(vm.errorMessage, contains('internet'));
    });
  });

  group('register', () {
    Future<SignUpOutcome?> register({
      String username = 'explorer',
      String email = 'a@b.co',
      String password = 'secret1',
      String? confirm,
    }) => vm.register(
      username: username,
      email: email,
      password: password,
      confirmPassword: confirm ?? password,
    );

    test('rejects mismatched passwords without calling Supabase', () async {
      expect(await register(confirm: 'different'), isNull);
      expect(vm.errorMessage, 'Passwords do not match.');
      expect(service.signUpCalls, 0);
    });

    test('rejects a short password', () async {
      expect(await register(password: '123'), isNull);
      expect(service.signUpCalls, 0);
    });

    test('returns signedIn when no confirmation is needed', () async {
      expect(await register(), SignUpOutcome.signedIn);
    });

    test('returns needsEmailConfirmation when Supabase requires it', () async {
      service.signUpOutcome = SignUpOutcome.needsEmailConfirmation;
      expect(await register(), SignUpOutcome.needsEmailConfirmation);
    });

    test('surfaces Supabase errors', () async {
      service.signUpError = const AuthException('User already registered');
      expect(await register(), isNull);
      expect(vm.errorMessage, contains('already exists'));
    });
  });

  group('password reset', () {
    test('requires an email', () async {
      expect(await vm.sendPasswordReset(''), isFalse);
      expect(service.resetEmail, isNull);
    });

    test('sends the reset email', () async {
      expect(await vm.sendPasswordReset('a@b.co'), isTrue);
      expect(service.resetEmail, 'a@b.co');
    });
  });
}
