import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/models/discovery_model.dart';
import 'package:nexora/screens/hunt/hunt_screen.dart';
import 'package:nexora/services/hunt_countries.dart';
import 'package:nexora/viewmodels/app_data.dart';
import 'package:nexora/viewmodels/collection_viewmodel.dart';
import 'package:nexora/viewmodels/discovery_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('offline country lookup covers both parts of Malaysia and international borders', () async {
    expect(await HuntCountries.at(1.5634, 103.6379), 'Malaysia');
    expect(await HuntCountries.at(2.29369, 111.82691), 'Malaysia');
    expect(await HuntCountries.at(5.98, 116.07), 'Malaysia');
    expect(await HuntCountries.at(1.29, 103.85), isNull);
    expect(await HuntCountries.at(35.68, 139.76), 'Japan');
    expect(await HuntCountries.at(48.86, 2.35), 'France');
    expect(await HuntCountries.at(0, 0), isNull);
  });
  test(
    'approval reloads awarded icons without a GPS visit or double count',
    () async {
      SharedPreferences.setMockInitialValues({});
      final posts = FakeDiscoveryService();
      final awards = FakeCollectionService();
      final data = AppData(
        discoveries: DiscoveryViewModel(service: posts),
        collection: CollectionViewModel(service: awards),
      );
      await data.discoveries.load(userId: 'user');
      await data.collection.load(userId: 'user');
      posts.reviewer = (d) {
        awards.collected['c_laksa'] = DateTime.now();
        return d.copyWith(isApproved: true);
      };
      const post = Discovery(
        id: '',
        title: 'Sarawak Laksa',
        category: CulturalCategory.food,
        location: 'Sibu',
        description: 'Noodles',
      );
      await data.discoveries.create(post);
      expect(data.collection.isCollected('c_laksa'), isTrue);
      await data.discoveries.create(post);
      expect(data.collection.collectedCount, 1);
      data.dispose();
    },
  );
  testWidgets('manual browsing switches the catalogue and counts', (
    tester,
  ) async {
    final data = await tester.runAsync(loadedGuestAppData);
    await tester.pumpWidget(
      AppScope(
        data: data!,
        child: const MaterialApp(home: HuntScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Malaysia').last);
    await tester.tap(find.text('Malaysia').last);
    await tester.pumpAndSettle();
    expect(find.text('All (14)'), findsOneWidget);
    expect(find.text('Sarawak Laksa'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Japan').last);
    await tester.pumpAndSettle();
    expect(find.text('All (2)'), findsOneWidget);
    expect(find.text('Sarawak Laksa'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
