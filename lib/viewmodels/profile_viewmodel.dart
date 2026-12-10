import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/models/profile_model.dart';
import '../services/profile_service.dart';
import 'auth_viewmodel.dart';
import 'data_errors.dart';

/// The signed-in user's profile (username, bio, photo).
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({ProfileService? service})
    : _service = service ?? ProfileService();

  final ProfileService _service;

  UserProfile? _profile;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _lastError;

  UserProfile? get profile => _profile;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get lastError => _lastError;

  Future<void> load(User? user) async {
    if (user == null) {
      clear();
      return;
    }
    _isLoading = true;
    notifyListeners();
    try {
      _profile = await _service.fetchOrCreate(user);
      _lastError = null;
    } catch (e) {
      debugPrint('Profile load error: $e');
      _lastError = friendlyDataError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clear() {
    _profile = null;
    _lastError = null;
    notifyListeners();
  }

  /// Returns true when saved. Validates the username first.
  Future<bool> updateDetails({
    required String username,
    required String bio,
  }) async {
    final current = _profile;
    if (current == null) return _fail(signInRequiredMessage);
    final nameError = AuthViewModel.validateUsername(username);
    if (nameError != null) return _fail(nameError);
    if (bio.length > 160) return _fail('Bio must be 160 characters or fewer.');

    return _save(() async {
      _profile = await _service.update(
        userId: current.id,
        username: username,
        bio: bio,
      );
    });
  }

  /// Returns true when the new photo is saved.
  Future<bool> updateAvatar(Uint8List bytes) async {
    final current = _profile;
    if (current == null) return _fail(signInRequiredMessage);
    return _save(() async {
      _profile = await _service.updateAvatar(profile: current, bytes: bytes);
    });
  }

  bool _fail(String message) {
    _lastError = message;
    notifyListeners();
    return false;
  }

  Future<bool> _save(Future<void> Function() action) async {
    _isSaving = true;
    _lastError = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      debugPrint('Profile save error: $e');
      _lastError = friendlyDataError(e);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
