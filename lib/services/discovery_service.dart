import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/models/discovery_model.dart';
import 'storage_service.dart';

/// Reads and writes the `discoveries` and `saved_discoveries` tables.
///
/// Row Level Security on the database decides what each user may see and
/// change; this class only builds the requests.
class DiscoveryService {
  DiscoveryService({SupabaseClient? client, StorageService? storage})
    : _injected = client,
      _storage = storage ?? StorageService(client: client);

  final SupabaseClient? _injected;
  final StorageService _storage;
  SupabaseClient get _client => _injected ?? Supabase.instance.client;

  static const String _table = 'discoveries';
  static const String _savedTable = 'saved_discoveries';

  // ---------------------------------------------------------------------------
  // Read
  // ---------------------------------------------------------------------------

  /// Approved discoveries everyone can see, newest first.
  Future<List<Discovery>> fetchApproved() async {
    final rows = await _client
        .from(_table)
        .select()
        .eq('is_approved', true)
        .order('created_at', ascending: false);
    return rows.map(Discovery.fromMap).toList();
  }

  /// Everything [userId] has submitted (approved and in review), newest first.
  Future<List<Discovery>> fetchByUser(String userId) async {
    final rows = await _client
        .from(_table)
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return rows.map(Discovery.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Create / update / delete
  // ---------------------------------------------------------------------------

  /// Uploads the optional photo, then inserts the discovery. It starts
  /// "In Review" (the database forces `is_approved = false`).
  Future<Discovery> create({
    required String userId,
    required Discovery draft,
    Uint8List? photo,
  }) async {
    var data = draft;
    if (photo != null) {
      final url = await _storage.uploadPhoto(
        bucket: StorageService.discoveryBucket,
        userId: userId,
        bytes: photo,
      );
      data = data.copyWith(imageUrl: url);
    }
    final row = await _client
        .from(_table)
        .insert({...data.toWriteMap(), 'user_id': userId})
        .select()
        .single();
    return Discovery.fromMap(row);
  }

  /// Saves changes to one of the user's discoveries. Pass [newPhoto] to
  /// replace the photo, or [removePhoto] to clear it. Changing the content
  /// sends the post back to review.
  Future<Discovery> update({
    required String userId,
    required Discovery original,
    required Discovery edited,
    Uint8List? newPhoto,
    bool removePhoto = false,
  }) async {
    var data = edited;
    if (newPhoto != null) {
      final url = await _storage.uploadPhoto(
        bucket: StorageService.discoveryBucket,
        userId: userId,
        bytes: newPhoto,
      );
      data = data.copyWith(imageUrl: url);
    } else if (removePhoto) {
      data = data.copyWith(imageUrl: '');
    }

    final row = await _client
        .from(_table)
        .update(data.toWriteMap())
        .eq('id', original.id)
        .select()
        .single();

    if (original.imageUrl != data.imageUrl) {
      await _storage.deleteByPublicUrl(
        StorageService.discoveryBucket,
        original.imageUrl,
      );
    }
    return Discovery.fromMap(row);
  }

  /// Asks the `review-discovery` Edge Function to have the AI check a
  /// pending post, and returns the post with the verdict (approved or
  /// rejected). Throws if the review could not run; the post then stays
  /// "In Review".
  Future<Discovery> requestAiReview(String discoveryId) async {
    final response = await _client.functions.invoke(
      'review-discovery',
      body: {'id': discoveryId},
    );
    final data = response.data;
    if (data is! Map<String, dynamic> || data['id'] == null) {
      throw StateError('Unexpected AI review response: $data');
    }
    return Discovery.fromMap(data);
  }

  /// Deletes one of the user's discoveries and its photo.
  Future<void> delete(Discovery discovery) async {
    await _client.from(_table).delete().eq('id', discovery.id);
    await _storage.deleteByPublicUrl(
      StorageService.discoveryBucket,
      discovery.imageUrl,
    );
  }

  /// Updates the contributor name shown on all of a user's posts (after a
  /// username change). Does not affect their review status.
  Future<void> renameContributor(String userId, String username) async {
    await _client
        .from(_table)
        .update({'contributor': username})
        .eq('user_id', userId);
  }

  // ---------------------------------------------------------------------------
  // Bookmarks
  // ---------------------------------------------------------------------------

  Future<Set<String>> fetchSavedIds(String userId) async {
    final rows = await _client
        .from(_savedTable)
        .select('discovery_id')
        .eq('user_id', userId);
    return rows.map((r) => r['discovery_id'].toString()).toSet();
  }

  Future<void> save(String userId, String discoveryId) async {
    await _client.from(_savedTable).upsert(
      {'user_id': userId, 'discovery_id': discoveryId},
      onConflict: 'user_id,discovery_id',
      ignoreDuplicates: true,
    );
  }

  Future<void> unsave(String userId, String discoveryId) async {
    await _client
        .from(_savedTable)
        .delete()
        .eq('user_id', userId)
        .eq('discovery_id', discoveryId);
  }
}
