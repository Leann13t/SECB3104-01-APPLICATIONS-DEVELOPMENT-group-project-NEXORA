import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';

/// ViewModel for the login and register screens.
///
/// Holds UI state (loading flags, error message), validates input and turns
/// Supabase errors into friendly messages. Screens listen to it with
/// [ListenableBuilder] and call its methods; they never call Supabase.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({AuthService? service}) : _service = service ?? AuthService();

  final AuthService _service;

  bool _isLoading = false;
  bool _isGoogleLoading = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isGoogleLoading => _isGoogleLoading;
  bool get isBusy => _isLoading || _isGoogleLoading;
  String? get errorMessage => _errorMessage;

  Stream<AuthState> get authStateChanges => _service.authStateChanges;

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _usernamePattern = RegExp(r'^[A-Za-z0-9_.]{3,20}$');
  static const int minPasswordLength = 6;

  // ---------------------------------------------------------------------------
  // Validation (pure functions, easy to unit test)
  // ---------------------------------------------------------------------------

  static String? validateEmail(String email) {
    if (email.isEmpty) return 'Please enter your email.';
    if (!_emailPattern.hasMatch(email)) return 'Please enter a valid email.';
    return null;
  }

  static String? validatePassword(String password) {
    if (password.isEmpty) return 'Please enter your password.';
    if (password.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters.';
    }
    return null;
  }

  static String? validateUsername(String username) {
    if (username.isEmpty) return 'Please choose a username.';
    if (!_usernamePattern.hasMatch(username)) {
      return 'Username must be 3-20 letters, numbers, _ or .';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  /// Returns true when the user is logged in.
  Future<bool> login({required String email, required String password}) async {
    final error =
        validateEmail(email) ??
        (password.isEmpty ? 'Please enter your password.' : null);
    if (error != null) return _fail(error);

    return _run(() async {
      await _service.signIn(email: email, password: password);
      return true;
    });
  }

  /// Returns the sign-up outcome, or null if it failed (see [errorMessage]).
  Future<SignUpOutcome?> register({
    required String username,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final error =
        validateUsername(username) ??
        validateEmail(email) ??
        validatePassword(password) ??
        (password != confirmPassword ? 'Passwords do not match.' : null);
    if (error != null) {
      _fail(error);
      return null;
    }

    SignUpOutcome? outcome;
    await _run(() async {
      outcome = await _service.signUp(
        username: username,
        email: email,
        password: password,
      );
      return true;
    });
    return outcome;
  }

  /// Returns true when the reset email was sent.
  Future<bool> sendPasswordReset(String email) async {
    final error = validateEmail(email);
    if (error != null) {
      return _fail('Enter your email above, then tap "Forgot password?".');
    }
    return _run(() async {
      await _service.sendPasswordReset(email);
      return true;
    });
  }

  /// Returns true when the Google flow started (or finished, on web).
  Future<bool> signInWithGoogle() async {
    _isGoogleLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _service.signInWithGoogle();
      return true;
    } catch (e) {
      _errorMessage = _friendlyMessage(e);
      return false;
    } finally {
      _isGoogleLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  bool _fail(String message) {
    _errorMessage = message;
    notifyListeners();
    return false;
  }

  Future<bool> _run(Future<bool> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      return await action();
    } catch (e) {
      debugPrint('Auth error: $e');
      _errorMessage = _friendlyMessage(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static String _friendlyMessage(Object error) {
    if (error is AuthRetryableFetchException) {
      return 'Cannot reach the server. Check your internet connection.';
    }
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return 'Incorrect email or password.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Please confirm your email first. Check your inbox.';
      }
      if (msg.contains('already registered')) {
        return 'An account with this email already exists. Try logging in.';
      }
      if (msg.contains('rate limit') || error.statusCode == '429') {
        return 'Too many attempts. Please wait a moment and try again.';
      }
      return error.message;
    }
    final text = error.toString();
    if (text.contains('SocketException') ||
        text.contains('Failed host lookup') ||
        text.contains('ClientException')) {
      return 'Cannot reach the server. Check your internet connection.';
    }
    return 'Something went wrong. Please try again.';
  }
}
