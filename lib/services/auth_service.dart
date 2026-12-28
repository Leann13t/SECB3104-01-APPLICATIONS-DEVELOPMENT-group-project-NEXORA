import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Result of a sign-up attempt.
enum SignUpOutcome {
  /// Account created and the user is already logged in.
  signedIn,

  /// Account created, but the user must confirm their email before logging in
  /// ("Confirm email" is enabled in Supabase Auth settings).
  needsEmailConfirmation,
}

/// Service layer: the only place that talks to Supabase Auth and the
/// `profiles` table. ViewModels call this; widgets never call Supabase
/// directly for auth.
class AuthService {
  AuthService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String _profilesTable = 'profiles';
  static const String _oauthRedirect = 'io.supabase.nexora://login-callback';

  /// Where Supabase sends the user back after Google login or an email
  /// confirmation link. On web it is the origin the app is served from; that
  /// URL must be in Supabase's allowed Redirect URLs, or Supabase falls back
  /// to the project's Site URL. On mobile it is the app's deep link.
  static String get _redirectUrl => kIsWeb ? Uri.base.origin : _oauthRedirect;

  User? get currentUser => _client.auth.currentUser;
  Session? get currentSession => _client.auth.currentSession;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// Logs in with email + password. Throws [AuthException] on failure.
  Future<User> signIn({required String email, required String password}) async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final user = response.user;
    if (user == null) {
      throw const AuthException('Login failed. Please try again.');
    }
    // Covers users who registered while email confirmation was on: their
    // profile row could not be created until they had a session.
    await ensureProfile(user);
    return user;
  }

  /// Creates an account. The username is stored in the user's metadata and
  /// in the `profiles` table. Throws [AuthException] on failure.
  Future<SignUpOutcome> signUp({
    required String username,
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
      // Where the "confirm your email" link sends the user afterwards.
      emailRedirectTo: _redirectUrl,
    );
    final user = response.user;
    if (user == null) {
      throw const AuthException('Registration failed. Please try again.');
    }

    // With email confirmation on, Supabase hides "email already registered"
    // by returning a user with no identities.
    if (user.identities != null && user.identities!.isEmpty) {
      throw const AuthException(
        'An account with this email already exists. Try logging in instead.',
      );
    }

    if (response.session == null) {
      return SignUpOutcome.needsEmailConfirmation;
    }

    await ensureProfile(user, username: username);
    return SignUpOutcome.signedIn;
  }

  /// Inserts a `profiles` row for [user] if one does not exist yet.
  /// Never overwrites an existing profile. Failures are logged, not thrown,
  /// so a profile issue never blocks login.
  Future<void> ensureProfile(User user, {String? username}) async {
    final name =
        username ??
        (user.userMetadata?['username'] as String?) ??
        (user.email ?? 'explorer').split('@').first;
    try {
      await _client.from(_profilesTable).upsert(
        {'id': user.id, 'username': name, 'email': user.email},
        onConflict: 'id',
        ignoreDuplicates: true,
      );
    } catch (e) {
      debugPrint('Profile sync note: $e');
    }
  }

  Future<void> sendPasswordReset(String email) {
    return _client.auth.resetPasswordForEmail(email);
  }

  /// Starts Google OAuth. On mobile the session arrives later through
  /// [authStateChanges] once the browser redirects back to the app.
  Future<void> signInWithGoogle() async {
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: _redirectUrl,
    );
  }

  Future<void> signOut() => _client.auth.signOut();
}
