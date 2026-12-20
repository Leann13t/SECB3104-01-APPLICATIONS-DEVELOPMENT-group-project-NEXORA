import 'package:geolocator/geolocator.dart';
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
  Future<DateTime> collect(
    String userId,
    String creatureId,
    Position fix,
  ) async {
    final at = await _client.rpc(
      'collect_hunt_creature',
      params: {
        'p_creature': creatureId,
        'p_lat': fix.latitude,
        'p_lon': fix.longitude,
        'p_accuracy': fix.accuracy,
        'p_time': fix.timestamp.toUtc().toIso8601String(),
      },
    );
    return DateTime.parse(at as String);
  }
}
