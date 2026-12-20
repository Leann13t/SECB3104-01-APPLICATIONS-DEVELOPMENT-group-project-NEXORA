import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nexora/core/models/creature_model.dart';
import 'package:nexora/core/models/discovery_model.dart';
import 'package:nexora/core/models/progress_model.dart';
import 'package:nexora/services/storage_service.dart';
import 'package:nexora/services/hunt_location.dart';
import 'package:nexora/viewmodels/collection_viewmodel.dart';
import 'package:nexora/viewmodels/discovery_viewmodel.dart';

import 'fakes.dart';

Discovery draft({String title = 'Kampua Stall'}) => Discovery(
  id: '',
  title: title,
  category: CulturalCategory.food,
  location: 'Sibu',
  description: 'Noodles',
  latitude: 2.28,
  longitude: 111.83,
  contributor: 'explorer',
);

Position huntFix({
  double? lat,
  double? lng,
  double offset = 0,
  double accuracy = 5,
  int age = 0,
  bool mocked = false,
  int index = 0,
}) {
  final site = CulturalCreature.curatedGlobalCreatures[index];
  return Position(
    latitude: lat ?? site.latitude + offset,
    longitude: lng ?? site.longitude,
    timestamp: DateTime.now().subtract(Duration(seconds: age)),
    accuracy: accuracy,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
    isMocked: mocked,
  );
}

void main() {
  test('live position selects a local hunt without unlocking remote collection', () {
    final johor = huntFix(lat: 1.5671, lng: 103.6353);
    final tokyo = huntFix(lat: 35.68, lng: 139.76);
    expect(HuntLocation.preview(johor, (_) => false)?.huntArea, 'Johor');
    expect(HuntLocation.nearest(johor, (_) => false), isNull);
    expect(HuntLocation.preview(tokyo, (_) => false)?.huntArea, 'Tokyo');
    expect(HuntLocation.preview(johor, (id) => id == 'c_johor'), isNull);
    expect(HuntLocation.preview(huntFix(lat: 0, lng: 0), (_) => false), isNull);
    expect(HuntLocation.preview(null, (_) => false), isNull);
  });
  group('DiscoveryViewModel', () {
    late FakeDiscoveryService service;
    late DiscoveryViewModel vm;

    setUp(() {
      service = FakeDiscoveryService(rows: sampleRows());
      vm = DiscoveryViewModel(service: service);
    });

    test('guest sees the approved feed but cannot create', () async {
      await vm.load();
      expect(vm.feed, isNotEmpty);
      expect(vm.mine, isEmpty);
      expect(await vm.create(draft()), isNull);
      expect(vm.lastError, contains('log in'));
    });

    test('create runs the AI review; approved posts join the feed', () async {
      await vm.load(userId: 'u1');
      final before = vm.feed.length;
      final created = await vm.create(draft(), photo: Uint8List(3));

      expect(service.reviewCalls, 1);
      expect(created, isNotNull);
      expect(created!.isApproved, isTrue);
      expect(created.userId, 'u1');
      expect(created.hasCustomImage, isTrue);
      expect(vm.mine.first.id, created.id);
      expect(vm.mine.first.isApproved, isTrue);
      expect(vm.feed.length, before + 1);
      expect(vm.reviewError, isNull);
      expect(vm.photoRemoved, isFalse);
    });

    test(
      'an unrelated photo is removed but the place is still shared',
      () async {
        service.reviewer = (d) => d.copyWith(
          isApproved: true,
          imageUrl: '',
          reviewNote: 'The photo shows a cat, not this market.',
        );
        await vm.load(userId: 'u1');
        final created = (await vm.create(draft(), photo: Uint8List(3)))!;

        expect(vm.photoRemoved, isTrue);
        expect(created.isApproved, isTrue);
        expect(created.hasCustomImage, isFalse);
        expect(created.reviewNote, contains('cat'));
        expect(vm.feed.any((d) => d.id == created.id), isTrue);

        // The next review starts with a clean flag.
        service.reviewer = (d) => d.copyWith(isApproved: true);
        await vm.create(draft(), photo: Uint8List(3));
        expect(vm.photoRemoved, isFalse);
      },
    );

    test(
      'a post rejected by the AI stays out of the feed with a reason',
      () async {
        service.reviewer = (d) =>
            d.copyWith(isRejected: true, reviewNote: 'This is a selfie.');
        await vm.load(userId: 'u1');
        final before = vm.feed.length;
        final created = (await vm.create(draft()))!;

        expect(created.isRejected, isTrue);
        expect(created.isPending, isFalse);
        expect(created.reviewNote, 'This is a selfie.');
        expect(vm.mine.first.isRejected, isTrue);
        expect(vm.feed.length, before);
      },
    );

    test(
      'if the AI review fails the post is saved and stays in review',
      () async {
        service.reviewer = (_) => throw Exception('function down');
        await vm.load(userId: 'u1');
        final created = await vm.create(draft());

        expect(created, isNotNull);
        expect(created!.isPending, isTrue);
        expect(vm.lastError, isNull);
        expect(vm.reviewError, contains('AI review could not run'));
        expect(vm.mine.first.id, created.id);

        // Retrying once the review works approves it.
        service.reviewer = (d) => d.copyWith(isApproved: true);
        final retried = await vm.review(created);
        expect(retried.isApproved, isTrue);
        expect(vm.reviewError, isNull);
        expect(vm.feed.any((d) => d.id == created.id), isTrue);
      },
    );

    test('a user only loads their own posts', () async {
      service.rows.add(
        draft(title: 'Other user').copyWith(id: 'x', userId: 'u2'),
      );
      await vm.load(userId: 'u1');
      expect(vm.mine.where((d) => d.userId == 'u2'), isEmpty);
    });

    test('an edit is reviewed again and leaves the feed if rejected', () async {
      await vm.load(userId: 'u1');
      final created = (await vm.create(draft()))!;
      expect(vm.feed.any((d) => d.id == created.id), isTrue);

      service.reviewer = (d) =>
          d.copyWith(isRejected: true, reviewNote: 'Not a cultural place.');
      final updated = await vm.update(
        created,
        created.copyWith(title: 'Renamed'),
      );
      expect(service.reviewCalls, 2);
      expect(updated!.title, 'Renamed');
      expect(updated.isRejected, isTrue);
      expect(vm.mine.single.title, 'Renamed');
      expect(vm.feed.any((d) => d.id == created.id), isFalse);
    });

    test('delete removes the post everywhere, including bookmarks', () async {
      await vm.load(userId: 'u1');
      final created = (await vm.create(draft()))!;
      await vm.toggleSaved(created);
      expect(vm.isSaved(created.id), isTrue);

      expect(await vm.delete(created), isTrue);
      expect(vm.mine, isEmpty);
      expect(vm.isSaved(created.id), isFalse);
    });

    test('bookmark toggles and persists', () async {
      await vm.load(userId: 'u1');
      final gem = vm.feed.first;
      expect(await vm.toggleSaved(gem), isTrue);
      expect(service.saved, contains(gem.id));
      expect(vm.saved.single.id, gem.id);
      expect(await vm.toggleSaved(gem), isFalse);
      expect(service.saved, isEmpty);
    });

    test('bookmark rolls back and explains when saving fails', () async {
      await vm.load(userId: 'u1');
      service.failWith = postgrestMissingTable;
      expect(await vm.toggleSaved(vm.feed.first), isNull);
      expect(vm.isSaved(vm.feed.first.id), isFalse);
      expect(vm.lastError, contains('migration'));
    });

    test('load failure is reported, not thrown', () async {
      service.failWith = postgrestMissingTable;
      await vm.load(userId: 'u1');
      expect(vm.loadError, contains('migration'));
      expect(vm.isLoading, isFalse);
    });

    test('clearUser forgets personal data on logout', () async {
      await vm.load(userId: 'u1');
      await vm.create(draft());
      vm.clearUser();
      expect(vm.isSignedIn, isFalse);
      expect(vm.mine, isEmpty);
      expect(vm.savedIds, isEmpty);
    });
  });

  test(
    'Hunt matches the local site within 50 m and excludes collected sites',
    () {
      final site = CulturalCreature.curatedGlobalCreatures[8];
      expect(
        HuntLocation.nearest(
          huntFix(index: 8, offset: .00044),
          (_) => false,
        )?.id,
        site.id,
      );
      expect(
        HuntLocation.nearest(huntFix(index: 8), (id) => id == site.id),
        isNull,
      );
    },
  );
  test('Hunt rejects distant, stale, imprecise or mocked positions', () {
    for (final fix in [
      huntFix(offset: .00046),
      huntFix(age: 31),
      huntFix(accuracy: 51),
      huntFix(mocked: true),
    ]) {
      expect(HuntLocation.nearest(fix, (_) => false), isNull);
    }
  });
  group('CollectionViewModel', () {
    test('leaving the site before collection prevents saving', () async {
      final service = FakeCollectionService();
      final vm = CollectionViewModel(
        service: service,
        readPosition: () async => huntFix(offset: .001),
      );
      await vm.load(userId: 'u1');
      expect(await vm.collect(vm.creatures.first), isFalse);
      expect(service.collected, isEmpty);
    });
    test('new users start with nothing collected', () async {
      final vm = CollectionViewModel(service: FakeCollectionService());
      await vm.load(userId: 'u1');
      expect(vm.collectedCount, 0);
      expect(vm.creatures.where((c) => c.isCollected), isEmpty);
    });

    test('collect saves and marks the creature collected', () async {
      final service = FakeCollectionService();
      final vm = CollectionViewModel(
        service: service,
        readPosition: () async => huntFix(),
      );
      await vm.load(userId: 'u1');
      final creature = CulturalCreature.curatedGlobalCreatures.first;

      expect(await vm.collect(creature), isTrue);
      expect(service.collected, contains(creature.id));
      expect(vm.isCollected(creature.id), isTrue);
      expect(
        vm.creatures.firstWhere((c) => c.id == creature.id).isCollected,
        isTrue,
      );
    });

    test('guests cannot collect', () async {
      final vm = CollectionViewModel(service: FakeCollectionService());
      await vm.load();
      expect(
        await vm.collect(CulturalCreature.curatedGlobalCreatures.first),
        isFalse,
      );
      expect(vm.lastError, contains('log in'));
    });
  });

  group('ExplorerProgress', () {
    Discovery post(CulturalCategory c, {bool approved = true}) =>
        draft().copyWith(category: c, isApproved: approved);

    test('only approved posts and creatures earn XP', () {
      final p = ExplorerProgress(
        myDiscoveries: [
          post(CulturalCategory.food),
          post(CulturalCategory.food, approved: false),
        ],
        creaturesCollected: 2,
        savedCount: 0,
      );
      expect(p.totalXp, 50 + 2 * 20);
      expect(p.level, 1);
      expect(p.sharedCount, 2);
      expect(p.pendingCount, 1);
    });

    test('level and progress follow XP', () {
      final p = ExplorerProgress(
        myDiscoveries: List.generate(5, (_) => post(CulturalCategory.heritage)),
        creaturesCollected: 0,
        savedCount: 0,
      );
      expect(p.totalXp, 250);
      expect(p.level, 2);
      expect(p.xpIntoLevel, 50);
      expect(p.rankTitle, 'Cultural Scout');
    });

    test('badges unlock from real counts', () {
      final p = ExplorerProgress(
        myDiscoveries: [
          ...List.generate(3, (_) => post(CulturalCategory.heritage)),
          post(CulturalCategory.murals),
        ],
        creaturesCollected: 0,
        savedCount: 0,
      );
      String status(String name) =>
          p.badges.firstWhere((b) => b['name'] == name)['status'] as String;
      expect(status('Heritage Scout'), 'Unlocked');
      expect(status('Mural Hunter'), 'In Progress (1/2)');
      expect(status('Creature Collector'), 'Locked');
      expect(p.unlockedBadgeCount, 1);
    });
  });

  test('StorageService reads the file path from a public URL', () {
    expect(
      StorageService.pathFromPublicUrl(
        'discoveries',
        'https://abc.supabase.co/storage/v1/object/public/discoveries/u1/123.jpg',
      ),
      'u1/123.jpg',
    );
    expect(
      StorageService.pathFromPublicUrl('avatars', 'https://other/x.jpg'),
      isNull,
    );
  });
}
