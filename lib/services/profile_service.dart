import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/models/profile_model.dart';
import 'storage_service.dart';

/// Reads and updates the signed-in user's row in the `profiles` table.
class ProfileService {
  ProfileService({SupabaseClient? client, StorageService? storage})
    : _injected = client,
      _storage = storage ?? StorageService(client: client);

  final SupabaseClient? _injected;
  final StorageService _storage;
  SupabaseClient get _client => _injected ?? Supabase.instance.client;

  static const String _table = 'profiles';

  /// Returns the user's profile, creating it first if it is missing.
  Future<UserProfile> fetchOrCreate(User user) async {
    final existing = await _client
        .from(_table)
        .select()
        .eq('id', user.id)
        .maybeSingle();
    if (existing != null) return UserProfile.fromMap(existing);

    final username =
        (user.userMetadata?['username'] as String?) ??
        (user.email ?? 'explorer').split('@').first;
    final created = await _client
        .from(_table)
        .upsert({'id': user.id, 'username': username, 'email': user.email})
        .select()
        .single();
    return UserProfile.fromMap(created);
  }

  Future<UserProfile> update({
    required String userId,
    required String username,
    required String bio,
  }) async {
    final row = await _client
        .from(_table)
        .update({
          'username': username,
          'bio': bio.isEmpty ? null : bio,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', userId)
        .select()
        .single();
    return UserProfile.fromMap(row);
  }

  /// Uploads a new profile photo, saves its URL and removes the old photo.
  Future<UserProfile> updateAvatar({
    required UserProfile profile,
    required Uint8List bytes,
  }) async {
    final url = await _storage.uploadPhoto(
      bucket: StorageService.avatarBucket,
      userId: profile.id,
      bytes: bytes,
    );
    final row = await _client
        .from(_table)
        .update({'avatar_url': url})
        .eq('id', profile.id)
        .select()
        .single();
    await _storage.deleteByPublicUrl(
      StorageService.avatarBucket,
      profile.avatarUrl,
    );
    return UserProfile.fromMap(row);
  }
}
