import 'package:flutter/foundation.dart';

import '../core/models/discovery_model.dart';
import '../services/discovery_service.dart';
import 'data_errors.dart';

/// Shared state for discoveries: the public feed (Home, Map), the signed-in
/// user's own posts (Profile) and their bookmarks.
class DiscoveryViewModel extends ChangeNotifier {
  DiscoveryViewModel({DiscoveryService? service})
    : _service = service ?? DiscoveryService();

  final DiscoveryService _service;

  String? _userId;
  List<Discovery> _feed = const [];
  List<Discovery> _mine = const [];
  Set<String> _savedIds = {};
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _loadError;
  String? _lastError;

  /// Approved discoveries everyone can see.
  List<Discovery> get feed => _feed;

  /// The signed-in user's posts, approved and in review.
  List<Discovery> get mine => _mine;

  Set<String> get savedIds => _savedIds;
  bool isSaved(String discoveryId) => _savedIds.contains(discoveryId);

  /// Bookmarked discoveries that are still visible to the user.
  List<Discovery> get saved {
    final all = {for (final d in [..._feed, ..._mine]) d.id: d};
    return _savedIds.map((id) => all[id]).whereType<Discovery>().toList();
  }

  bool get isSignedIn => _userId != null;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;

  /// Error from the last [load], shown as an error state on screens.
  String? get loadError => _loadError;

  /// Error from the last create/update/delete/bookmark action.
  String? get lastError => _lastError;

  bool isOwnedByMe(Discovery d) => d.isOwnedBy(_userId);

  // ---------------------------------------------------------------------------
  // Loading
  // ---------------------------------------------------------------------------

  /// Loads the feed, plus the user's own posts and bookmarks when signed in.
  Future<void> load({String? userId}) async {
    _userId = userId;
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _service.fetchApproved(),
        if (userId != null) _service.fetchByUser(userId),
        if (userId != null) _service.fetchSavedIds(userId),
      ]);
      _feed = results[0] as List<Discovery>;
      _mine = userId != null ? results[1] as List<Discovery> : const [];
      _savedIds = userId != null ? results[2] as Set<String> : {};
    } catch (e) {
      debugPrint('Discovery load error: $e');
      _loadError = friendlyDataError(e);
    } finally {
      _isLoading = false;
      _hasLoaded = true;
      notifyListeners();
    }
  }

  Future<void> refresh() => load(userId: _userId);

  /// Forgets the user's own data (after logout).
  void clearUser() {
    _userId = null;
    _mine = const [];
    _savedIds = {};
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Create / update / delete
  // ---------------------------------------------------------------------------

  /// Returns the saved discovery, or null on failure (see [lastError]).
  Future<Discovery?> create(Discovery draft, {Uint8List? photo}) async {
    final userId = _userId;
    if (userId == null) return _failNull(signInRequiredMessage);
    return _guard(() async {
      final created = await _service.create(
        userId: userId,
        draft: draft,
        photo: photo,
      );
      _mine = [created, ..._mine];
      return created;
    });
  }

  /// Returns the updated discovery, or null on failure (see [lastError]).
  Future<Discovery?> update(
    Discovery original,
    Discovery edited, {
    Uint8List? newPhoto,
    bool removePhoto = false,
  }) async {
    final userId = _userId;
    if (userId == null) return _failNull(signInRequiredMessage);
    return _guard(() async {
      final updated = await _service.update(
        userId: userId,
        original: original,
        edited: edited,
        newPhoto: newPhoto,
        removePhoto: removePhoto,
      );
      _mine = _replace(_mine, updated);
      // Edited content goes back to review, so it leaves the public feed.
      _feed = updated.isApproved
          ? _replace(_feed, updated)
          : _feed.where((d) => d.id != updated.id).toList();
      return updated;
    });
  }

  /// Returns true when deleted.
  Future<bool> delete(Discovery discovery) async {
    if (_userId == null) return _failNull(signInRequiredMessage) != null;
    final result = await _guard(() async {
      await _service.delete(discovery);
      _mine = _mine.where((d) => d.id != discovery.id).toList();
      _feed = _feed.where((d) => d.id != discovery.id).toList();
      _savedIds = {..._savedIds}..remove(discovery.id);
      return true;
    });
    return result ?? false;
  }

  /// Bookmarks or un-bookmarks [discovery]. Updates the UI immediately and
  /// rolls back if saving fails. Returns the new saved state, or null on
  /// failure.
  Future<bool?> toggleSaved(Discovery discovery) async {
    final userId = _userId;
    if (userId == null) return _failNull(signInRequiredMessage);
    final wasSaved = isSaved(discovery.id);
    _savedIds = {..._savedIds};
    wasSaved ? _savedIds.remove(discovery.id) : _savedIds.add(discovery.id);
    _lastError = null;
    notifyListeners();
    try {
      wasSaved
          ? await _service.unsave(userId, discovery.id)
          : await _service.save(userId, discovery.id);
      return !wasSaved;
    } catch (e) {
      debugPrint('Bookmark error: $e');
      _savedIds = {..._savedIds};
      wasSaved ? _savedIds.add(discovery.id) : _savedIds.remove(discovery.id);
      _lastError = friendlyDataError(e);
      notifyListeners();
      return null;
    }
  }

  /// Updates the contributor name on the user's posts after a username change.
  Future<void> renameContributor(String username) async {
    final userId = _userId;
    if (userId == null) return;
    try {
      await _service.renameContributor(userId, username);
      _mine = _mine.map((d) => d.copyWith(contributor: username)).toList();
      _feed = _feed
          .map((d) => d.isOwnedBy(userId) ? d.copyWith(contributor: username) : d)
          .toList();
      notifyListeners();
    } catch (e) {
      debugPrint('Contributor rename note: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static List<Discovery> _replace(List<Discovery> list, Discovery updated) =>
      list.map((d) => d.id == updated.id ? updated : d).toList();

  T? _failNull<T>(String message) {
    _lastError = message;
    notifyListeners();
    return null;
  }

  Future<T?> _guard<T>(Future<T> Function() action) async {
    _lastError = null;
    try {
      final result = await action();
      notifyListeners();
      return result;
    } catch (e) {
      debugPrint('Discovery action error: $e');
      _lastError = friendlyDataError(e);
      notifyListeners();
      return null;
    }
  }
}
