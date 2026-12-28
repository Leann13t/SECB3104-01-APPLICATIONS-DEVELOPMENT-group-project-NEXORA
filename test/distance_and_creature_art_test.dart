import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/models/creature_model.dart';
import 'package:nexora/core/models/discovery_model.dart';

Discovery place(double? lat, double? lng) => Discovery(
  id: 'p',
  title: 'Place',
  category: CulturalCategory.heritage,
  location: 'Johor Bahru',
  description: 'A place',
  latitude: lat,
  longitude: lng,
);

void main() {
  group('Discovery distance', () {
    test('is zero at the same point', () {
      expect(place(1.4586, 103.7618).distanceFrom(1.4586, 103.7618), 0);
    });

    test('matches a known distance within 1%', () {
      // Sultan Ibrahim Building, JB -> Kluang Rail Coffee is about 81 km.
      final meters = place(2.0323, 103.3189).distanceFrom(1.4586, 103.7618)!;
      expect(meters, closeTo(80700, 800));
    });

    test('is null without a GPS pin', () {
      expect(place(null, 103.76).distanceFrom(1.45, 103.76), isNull);
    });

    test('formats metres and kilometres for badges', () {
      expect(Discovery.formatDistance(42), '40 m');
      expect(Discovery.formatDistance(356), '360 m');
      expect(Discovery.formatDistance(1234), '1.2 km');
      expect(Discovery.formatDistance(18420), '18 km');
    });
  });

  test('every Hunt creature has bundled artwork', () {
    for (final creature in CulturalCreature.curatedGlobalCreatures) {
      expect(
        creature.imageAsset,
        startsWith(
          creature.country == 'Malaysia'
              ? 'assets/icons/hunt/malaysia/'
              : 'assets/creatures/',
        ),
        reason: creature.id,
      );
      expect(
        File(creature.imageAsset).existsSync(),
        isTrue,
        reason: '${creature.id} -> ${creature.imageAsset}',
      );
    }
  });
}
