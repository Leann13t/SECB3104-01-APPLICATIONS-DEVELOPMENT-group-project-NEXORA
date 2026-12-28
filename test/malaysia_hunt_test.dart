import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:nexora/core/models/creature_model.dart';
import 'package:nexora/services/hunt_location.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final all = CulturalCreature.curatedGlobalCreatures;
  final sites = all.where((c) => c.country == 'Malaysia').toList();
  test(
    'all Malaysian artwork is bundled once and site IDs match Supabase',
    () async {
      final sql = File('supabase/migrations/20261228_malaysia_hunt.sql')
          .readAsStringSync();
      final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
          .listAssets();
      expect(sites.length, 14);
      expect(sites.map((c) => c.imageAsset).toSet(), hasLength(14));
      expect(all.map((c) => c.id).toSet(), hasLength(all.length));
      for (final c in sites) {
        expect(assets, contains(c.imageAsset));
        expect(sql, contains("('${c.id}', ${c.latitude}, ${c.longitude})"));
      }
    },
  );
  for (final c in sites) {
    test('${c.name} reveals within 50 m and stays locked outside', () {
      Position at(double offset) => Position(
        latitude: c.latitude + offset,
        longitude: c.longitude,
        timestamp: DateTime.now(),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
      expect(HuntLocation.nearest(at(0), (_) => false)?.id, c.id);
      expect(HuntLocation.nearest(at(.00044), (_) => false)?.id, c.id);
      expect(HuntLocation.nearest(at(.00046), (_) => false), isNull);
      expect(HuntLocation.nearest(at(0), (id) => id == c.id), isNull);
    });
  }
}
