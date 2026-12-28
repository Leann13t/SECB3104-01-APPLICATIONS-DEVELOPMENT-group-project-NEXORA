import 'package:geolocator/geolocator.dart';

import '../core/models/creature_model.dart';

class HuntLocation {
  static const radius = 50.0;

  static Future<Position> read() => Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 10),
    ),
  );

  static CulturalCreature? nearest(
    Position? fix,
    bool Function(String) collected,
  ) => _match(fix, collected, radius, radius);

  // Previews never grant collection rights.
  static CulturalCreature? preview(
    Position? fix,
    bool Function(String) collected,
  ) => _match(fix, collected, 25000, 1000);

  static CulturalCreature? _match(
    Position? fix,
    bool Function(String) collected,
    double range,
    double maxAccuracy,
  ) {
    if (fix == null ||
        fix.isMocked ||
        !(fix.accuracy > 0 && fix.accuracy <= maxAccuracy) ||
        !(fix.latitude.abs() <= 90 && fix.longitude.abs() <= 180)) {
      return null;
    }
    final age = DateTime.now().difference(fix.timestamp);
    if (age.isNegative || age > const Duration(seconds: 30)) return null;

    CulturalCreature? match;
    var limit = range;
    for (final site in CulturalCreature.curatedGlobalCreatures) {
      if (collected(site.id)) continue;
      final distance = Geolocator.distanceBetween(
        fix.latitude,
        fix.longitude,
        site.latitude,
        site.longitude,
      );
      if (distance <= limit) {
        limit = distance;
        match = site;
      }
    }
    return match;
  }
}
