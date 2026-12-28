import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:nexora/services/place_search.dart';
import 'package:nexora/screens/map/map_screen.dart';
import 'package:nexora/screens/upload/venue_picker.dart';
import 'package:nexora/viewmodels/app_data.dart';

import 'fakes.dart';

void main() {
  test(
    'place lookup reads longitude first and distinguishes street matches',
    () async {
      final hits = await searchPlaces(
        'Jalan Keranji Sibu',
        client: MockClient((r) async {
          expect(r.url.queryParameters['q'], 'Jalan Keranji Sibu');
          return Response(
            '{"features":[{"properties":{"name":"Jalan Keranji","city":"Sibu","type":"street"},"geometry":{"coordinates":[111.83,2.29]}}]}',
            200,
          );
        }),
      );
      expect(hits.single.point, const LatLng(2.29, 111.83));
      expect(hits.single.area, isTrue);
    },
  );
  test(
    'venue name uses the provider label and never forces a local pin',
    () async {
      final results = await searchPlaces(
        'Aloha 93 Cafe',
        client: MockClient((r) async {
          expect(r.url.queryParameters['q'], 'Aloha 93 Cafe');
          return Response('{"features":[]}', 200);
        }),
      );
      expect(results, isEmpty);
    },
  );
  testWidgets(
    'main map moves to the searched coordinates and uses a single border',
    (tester) async {
      final data = await tester.runAsync(loadedGuestAppData);
      await tester.pumpWidget(
        AppScope(
          data: data!,
          child: const MaterialApp(home: MapScreen()),
        ),
      );
      await tester.pump();
      final field = find.byType(TextField).first;
      expect(
        tester.widget<TextField>(field).decoration!.focusedBorder,
        InputBorder.none,
      );
      await tester.enterText(field, '35.68, 139.76');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.pump();
      final camera = tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!
          .camera;
      expect(camera.center.latitude, closeTo(35.68, 0.00001));
      expect(camera.center.longitude, closeTo(139.76, 0.00001));
      await tester.pump(const Duration(seconds: 1));
    },
  );
  testWidgets(
    'a saved pin stays unchanged even if the address mentions another city',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: VenuePicker(
            initial: LatLng(1.56, 103.63),
            address: 'Aloha 93 Cafe, Ground Floor, 48-52, Jalan Keranji, Sibu',
            confirmLabel: 'Save pin and run review',
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('1.56000'), findsOneWidget);
      expect(find.text('Save pin and run review'), findsOneWidget);
    },
  );
}
