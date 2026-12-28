import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

import '../core/models/discovery_model.dart';
import '../services/discovery_service.dart';
import 'data_errors.dart';
import 'contribution_inbox.dart';

/// Shared state for discoveries: the public feed (Home, Map), the signed-in
/// user's own posts (Profile) and their bookmarks.
class DiscoveryViewModel extends ChangeNotifier {
  DiscoveryViewModel({DiscoveryService? service})
    : _service = service ?? DiscoveryService();

  final DiscoveryService _service;
  Future<void> Function(String userId)? onApproved;

  String? _userId;
  final notices = ContributionInbox();
  Timer? _searchTimer;
  List<String> _recentIds = const [];

  List<Discovery> get recentSearches {
    final byId = {for (final place in _feed) place.id: place};
    return _recentIds.map((id) => byId[id]).whereType<Discovery>().toList();
  }

  // Feed order is newest first. Keep each place in just one row.
  List<Discovery> get recentUploads {
    final shown = _recentIds.toSet();
    return _feed
        .where((d) => d.userId != null && !shown.contains(d.id))
        .take(6)
        .toList();
  }

  List<Discovery> get recommendations {
    final history = recentSearches;
    final shown = {..._recentIds, ...recentUploads.map((d) => d.id)};
    final interests = {
      ...history.map((d) => d.category),
      ...saved.map((d) => d.category),
      ..._feed.where(isOwnedByMe).take(5).map((d) => d.category),
    };
    final candidates = _feed.where((d) => !shown.contains(d.id)).toList();
    // Retain feed order within each group.
    return [
      ...candidates.where((d) => interests.contains(d.category)),
      ...candidates.where((d) => !interests.contains(d.category)),
    ].take(8).toList();
  }

  // Keep place IDs on this device, never the search text.
  void recordSearch(String text, {bool submitted = false}) {
    _searchTimer?.cancel();
    final query = text.trim().toLowerCase();
    if (query.length < 2) return;

    void remember() {
      final matches = _feed.where((d) => d.matchesSearch(query)).take(4);
      if (matches.isEmpty) return;
      _recentIds = {
        ...matches.map((d) => d.id),
        ..._recentIds,
      }.take(8).toList();
      final user = _userId;
      if (user != null) unawaited(_saveHistory(user, _recentIds));
      notifyListeners();
    }

    if (submitted) {
      remember();
    } else {
      _searchTimer = Timer(const Duration(milliseconds: 700), remember);
    }
  }

  Future<void> _saveHistory(String user, List<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('recentPlaces.$user', ids);
    } catch (e) {
      debugPrint('Could not save recent places: $e');
    }
  }

  Future<void> _restoreHistory(String user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_userId == user && _recentIds.isEmpty) {
        _recentIds = prefs.getStringList('recentPlaces.$user') ?? const [];
      }
    } catch (e) {
      debugPrint('Could not load recent places: $e');
    }
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    notices.dispose();
    super.dispose();
  }

  List<Discovery> _feed = const [];
  List<Discovery> _posts = const [];
  List<Discovery> get _mine => _posts;
  set _mine(List<Discovery> posts) {
    _posts = posts;
    notices.sync(posts);
  }
  Set<String> _savedIds = {};
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _loadError;
  String? _lastError;
  String? _reviewError;
  bool _photoRemoved = false;

  /// Approved discoveries everyone can see.
  List<Discovery> get feed => _feed;

  /// The signed-in user's posts, approved and in review.
  List<Discovery> get mine => _mine;

  Set<String> get savedIds => _savedIds;
  bool isSaved(String discoveryId) => _savedIds.contains(discoveryId);

  /// Bookmarked discoveries that are still visible to the user.
  List<Discovery> get saved {
    final all = {
      for (final d in [..._feed, ..._mine]) d.id: d,
    };
    return _savedIds.map((id) => all[id]).whereType<Discovery>().toList();
  }

  bool get isSignedIn => _userId != null;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;

  /// Error from the last [load], shown as an error state on screens.
  String? get loadError => _loadError;

  /// Error from the last create/update/delete/bookmark action.
  String? get lastError => _lastError;

  /// Set when the last save worked but the AI review could not run, so the
  /// post is still "In Review". Cleared by the next save or review.
  String? get reviewError => _reviewError;

  /// True when the last AI review accepted the place but removed its photo
  /// because the photo did not show that place. The post's `reviewNote`
  /// says what was wrong. Cleared by the next review.
  bool get photoRemoved => _photoRemoved;

  bool isOwnedByMe(Discovery d) => d.isOwnedBy(_userId);

  // ---------------------------------------------------------------------------
  // Loading
  // ---------------------------------------------------------------------------

  /// Loads the feed, plus the user's own posts and bookmarks when signed in.
  Future<void> load({String? userId}) async {
    final changedUser = userId != _userId;
    if (changedUser) {
      _searchTimer?.cancel();
      _recentIds = const [];
      _mine = const [];
      _savedIds = {};
    }
    _userId = userId;
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _service.fetchApproved(),
        if (userId != null) _service.fetchByUser(userId),
        if (userId != null) _service.fetchSavedIds(userId),
        if (changedUser && userId != null) _restoreHistory(userId),
        if (changedUser) notices.switchAccount(userId),
      ]);
      if (_userId != userId) return;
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
    _searchTimer?.cancel();
    _recentIds = const [];
    _userId = null;
    notices.switchAccount(null);
    _mine = const [];
    _savedIds = {};
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Create / update / delete
  // ---------------------------------------------------------------------------

  /// Saves a new post, then has the AI review it. Returns the post with
  /// its review result, or null if saving failed (see [lastError]).
  Future<Discovery?> create(Discovery draft, {Uint8List? photo}) async {
    final userId = _userId;
    if (userId == null) return _failNull(signInRequiredMessage);
    final created = await _guard(() async {
      final created = await _service.create(
        userId: userId,
        draft: draft,
        photo: photo,
      );
      if (_userId != userId) return created;
      _mine = [created, ..._mine];
      return created;
    });
    return created == null || _userId != userId ? null : review(created);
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
    final updated = await _guard(() async {
      final updated = await _service.update(
        userId: userId,
        original: original,
        edited: edited,
        newPhoto: newPhoto,
        removePhoto: removePhoto,
      );
      if (_userId == userId) _applyReviewState(updated);
      return updated;
    });
    if (_userId != userId) return null;
    if (updated == null || !updated.isPending) return updated;
    return review(updated);
  }

  /// Has the AI review a pending post (also used to retry a review that
  /// could not run). Always returns the post: with the verdict, or still
  /// pending if the review failed (see [reviewError]).
  Future<Discovery> review(Discovery discovery) async {
    _reviewError = null;
    _photoRemoved = false;
    if (!discovery.isPending) return discovery;
    try {
      final owner = _userId;
      final reviewed = await _service.requestAiReview(discovery.id);
      if (owner != _userId) return discovery;
      _photoRemoved = discovery.hasCustomImage && !reviewed.hasCustomImage;
      _applyReviewState(reviewed);
      if (reviewed.isApproved && owner != null) {
        await onApproved?.call(owner);
      }
      notifyListeners();
      return reviewed;
    } catch (e) {
      debugPrint('AI review error: $e');
      _reviewError =
          'Saved, but the AI review could not run. Your post stays In Review; '
          'you can retry it from your profile.';
      notifyListeners();
      return discovery;
    }
  }

  /// Puts [d] into "mine", and into the public feed only if approved.
  void _applyReviewState(Discovery d) {
    _mine = _replace(_mine, d);
    final inFeed = _feed.any((f) => f.id == d.id);
    if (d.isApproved) {
      _feed = inFeed ? _replace(_feed, d) : [d, ..._feed];
    } else if (inFeed) {
      _feed = _feed.where((f) => f.id != d.id).toList();
    }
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
          .map(
            (d) => d.isOwnedBy(userId) ? d.copyWith(contributor: username) : d,
          )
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
