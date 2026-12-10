import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads and writes the `user_collectibles` table (Hunt creatures a user has
/// collected).
class CollectionService {
  CollectionService({SupabaseClient? client}) : _injected = client;

  final SupabaseClient? _injected;
  SupabaseClient get _client => _injected ?? Supabase.instance.client;

  static const String _table = 'user_collectibles';

  /// creature id -> when it was collected.
  Future<Map<String, DateTime>> fetchCollected(String userId) async {
    final rows = await _client
        .from(_table)
        .select('collectible_id, collected_at')
        .eq('user_id', userId);
    return {
      for (final r in rows)
        r['collectible_id'].toString():
            DateTime.tryParse(r['collected_at']?.toString() ?? '') ??
            DateTime.now(),
    };
  }

  /// Saves a collected creature. Collecting the same creature twice is
  /// ignored by the database.
  Future<DateTime> collect(String userId, String creatureId) async {
    final now = DateTime.now();
    await _client.from(_table).upsert(
      {
        'user_id': userId,
        'collectible_id': creatureId,
        'collected_at': now.toUtc().toIso8601String(),
      },
      onConflict: 'user_id,collectible_id',
      ignoreDuplicates: true,
    );
    return now;
  }
}
