import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nexora/core/models/discovery_model.dart';
import 'package:nexora/services/collection_service.dart';
import 'package:nexora/services/discovery_service.dart';
import 'package:nexora/viewmodels/app_data.dart';
import 'package:nexora/viewmodels/collection_viewmodel.dart';
import 'package:nexora/viewmodels/discovery_viewmodel.dart';

/// In-memory stand-in for [DiscoveryService]; never touches Supabase.
class FakeDiscoveryService implements DiscoveryService {
  FakeDiscoveryService({List<Discovery>? rows}) : rows = [...?rows];

  final List<Discovery> rows;
  final Set<String> saved = {};
  Object? failWith;
  int _nextId = 1;

  void _maybeFail() {
    if (failWith != null) throw failWith!;
  }

  @override
  Future<List<Discovery>> fetchApproved() async {
    _maybeFail();
    return rows.where((d) => d.isApproved).toList();
  }

  @override
  Future<List<Discovery>> fetchByUser(String userId) async {
    _maybeFail();
    return rows.where((d) => d.userId == userId).toList();
  }

  @override
  Future<Discovery> create({
    required String userId,
    required Discovery draft,
    Uint8List? photo,
  }) async {
    _maybeFail();
    final created = draft.copyWith(
      id: 'new-${_nextId++}',
      userId: userId,
      isApproved: false,
      imageUrl: photo != null
          ? 'https://x/object/public/discoveries/p.jpg'
          : '',
      createdAt: DateTime.now(),
    );
    rows.add(created);
    return created;
  }

  @override
  Future<Discovery> update({
    required String userId,
    required Discovery original,
    required Discovery edited,
    Uint8List? newPhoto,
    bool removePhoto = false,
  }) async {
    _maybeFail();
    final updated = edited.copyWith(
      id: original.id,
      userId: userId,
      isApproved: false, // edits go back to review
      imageUrl: removePhoto ? '' : null,
    );
    rows[rows.indexWhere((d) => d.id == original.id)] = updated;
    return updated;
  }

  /// Stand-in for the AI verdict: approves by default. Set to reject a
  /// post, or to throw to simulate the review being unavailable.
  Discovery Function(Discovery pending) reviewer = (d) =>
      d.copyWith(isApproved: true, reviewNote: 'Looks like a cultural spot.');
  int reviewCalls = 0;

  @override
  Future<Discovery> requestAiReview(String discoveryId) async {
    reviewCalls++;
    final index = rows.indexWhere((d) => d.id == discoveryId);
    final reviewed = reviewer(rows[index]);
    rows[index] = reviewed;
    return reviewed;
  }

  @override
  Future<void> delete(Discovery discovery) async {
    _maybeFail();
    rows.removeWhere((d) => d.id == discovery.id);
  }

  @override
  Future<void> renameContributor(String userId, String username) async {}

  @override
  Future<Set<String>> fetchSavedIds(String userId) async => {...saved};

  @override
  Future<void> save(String userId, String discoveryId) async {
    _maybeFail();
    saved.add(discoveryId);
  }

  @override
  Future<void> unsave(String userId, String discoveryId) async {
    _maybeFail();
    saved.remove(discoveryId);
  }
}

/// In-memory stand-in for [CollectionService].
class FakeCollectionService implements CollectionService {
  final Map<String, DateTime> collected = {};
  Object? failWith;

  @override
  Future<Map<String, DateTime>> fetchCollected(String userId) async => {
    ...collected,
  };

  @override
  Future<DateTime> collect(
    String userId,
    String creatureId,
    Position fix,
  ) async {
    if (failWith != null) throw failWith!;
    final now = DateTime.now();
    collected[creatureId] = now;
    return now;
  }
}

/// Starter discoveries as the database would return them (approved, no
/// owner).
List<Discovery> sampleRows() => Discovery.placeholderDiscoveries
    .map((d) => d.copyWith(isApproved: true))
    .toList();

/// AppData loaded with [sampleRows] for a guest, for widget tests.
Future<AppData> loadedGuestAppData() async {
  final data = AppData(
    discoveries: DiscoveryViewModel(
      service: FakeDiscoveryService(rows: sampleRows()),
    ),
    collection: CollectionViewModel(service: FakeCollectionService()),
  );
  await data.discoveries.load();
  return data;
}

const postgrestMissingTable = PostgrestException(
  message: 'relation "public.saved_discoveries" does not exist',
  code: '42P01',
);
