import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Uploads and deletes user photos in Supabase Storage.
///
/// Every file goes into a folder named after the user's id
/// (`<userId>/<timestamp>.jpg`); the storage policies only let a user write
/// inside their own folder.
class StorageService {
  StorageService({SupabaseClient? client}) : _injected = client;

  final SupabaseClient? _injected;
  SupabaseClient get _client => _injected ?? Supabase.instance.client;

  static const String discoveryBucket = 'discoveries';
  static const String avatarBucket = 'avatars';

  /// Uploads [bytes] and returns the photo's public URL.
  Future<String> uploadPhoto({
    required String bucket,
    required String userId,
    required Uint8List bytes,
  }) async {
    final path = '$userId/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  /// Deletes a photo previously returned by [uploadPhoto]. Never throws:
  /// a leftover file must not block deleting or editing a post.
  Future<void> deleteByPublicUrl(String bucket, String? publicUrl) async {
    final path = pathFromPublicUrl(bucket, publicUrl);
    if (path == null) return;
    try {
      await _client.storage.from(bucket).remove([path]);
    } catch (e) {
      debugPrint('Photo cleanup note: $e');
    }
  }

  /// `.../object/public/<bucket>/<path>` -> `<path>`, or null if the URL is
  /// not one of this bucket's files.
  static String? pathFromPublicUrl(String bucket, String? publicUrl) {
    if (publicUrl == null || publicUrl.isEmpty) return null;
    final marker = '/object/public/$bucket/';
    final index = publicUrl.indexOf(marker);
    if (index < 0) return null;
    return Uri.decodeComponent(
      publicUrl.substring(index + marker.length).split('?').first,
    );
  }
}
