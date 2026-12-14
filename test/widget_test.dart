import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';

import 'package:nexora/core/models/discovery_model.dart';
import 'package:nexora/main.dart';
import 'package:nexora/screens/map/map_screen.dart';
import 'package:nexora/viewmodels/app_data.dart';

import 'fakes.dart';

void main() {
  testWidgets('App smoke test - verifies SplashPage renders', (
    WidgetTester tester,
  ) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    // Verify that the LoraGuide brand title and Get Started button render
    expect(find.text('LoraGuide'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('Mouse drags pan the map without changing zoom', (tester) async {
    final data = await tester.runAsync(loadedGuestAppData);
    await tester.pumpWidget(
      AppScope(data: data!, child: const MaterialApp(home: MapScreen())),
    );
    await tester.pump();
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    final controller = map.mapController!;
    final zoom = controller.camera.zoom;
    const start = Offset(200, 340);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: start);
    await mouse.down(start);
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 60));
    for (final delta in const [
      Offset(60, 0), Offset(-60, 0), Offset(0, 60), Offset(0, -60),
    ]) {
      final before = controller.camera.center;
      await mouse.down(start);
      await mouse.moveBy(delta);
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.moveBy(delta);
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.up();
      final after = controller.camera.center;
      expect(controller.camera.zoom, zoom);
      if (delta.dx != 0) {
        expect((before.longitude - after.longitude) * delta.dx, greaterThan(0));
      } else {
        expect((after.latitude - before.latitude) * delta.dy, greaterThan(0));
      }
    }
    await mouse.removePointer();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Map screen hides preview card by default and opens on marker tap', (
    WidgetTester tester,
  ) async {
    // Discoveries now come from Supabase; give the map sample data through
    // a fake service.
    final data = await tester.runAsync(loadedGuestAppData);
    await tester.pumpWidget(
      AppScope(data: data!, child: const MaterialApp(home: MapScreen())),
    );
    await tester.pump();

    final mapFinder = find.byType(FlutterMap);
    expect(mapFinder, findsOneWidget);
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);

    final Size screenSize = tester.getSize(find.byType(MaterialApp));
    final Size mapSize = tester.getSize(mapFinder);
    expect(mapSize.width, equals(screenSize.width));
    expect(mapSize.height, equals(screenSize.height));

    // No discovery preview card on default open
    expect(find.text('View Details ->'), findsNothing);
    expect(find.text('Directions'), findsNothing);

    // Tap a discovery marker to show preview card
    final markerFinder = find.byIcon(Icons.location_on_rounded);
    expect(markerFinder, findsWidgets);
    await tester.tap(markerFinder.first);
    await tester.pump();

    expect(find.text('View Details ->'), findsOneWidget);
    expect(find.text('Directions'), findsOneWidget);

    // Close button dismisses preview card
    await tester.tap(find.byKey(const Key('close_discovery_preview_button')));
    await tester.pump();

    expect(find.text('View Details ->'), findsNothing);

    // Dragging the map in multiple directions works smoothly without exceptions
    await tester.drag(mapFinder, const Offset(120, 0));
    await tester.pump();
    await tester.drag(mapFinder, const Offset(-120, 80));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Map screen shows preview card when initialSelectedDiscovery is set', (
    WidgetTester tester,
  ) async {
    final sample = Discovery.placeholderDiscoveries.first;
    await tester.pumpWidget(
      MaterialApp(home: MapScreen(initialSelectedDiscovery: sample)),
    );
    await tester.pump();

    expect(find.text(sample.title), findsOneWidget);
    expect(find.text('View Details ->'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
