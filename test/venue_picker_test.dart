import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:nexora/screens/upload/venue_picker.dart';

void main() {
  test('rejects invalid coordinate pairs', () {
    for (final input in ['NaN, 50', '91,0', '0,-181', 'one', '1,2,3']) {
      expect(parseVenueCoordinates(input), isNull);
    }
  });

  testWidgets('a past visit can replace a different pin without GPS', (
    tester,
  ) async {
    LatLng? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<LatLng>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const VenuePicker(initial: LatLng(1.49, 103.74)),
                  ),
                );
              },
              child: const Text('Edit'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2.28, 111.83');
    await tester.tap(find.byTooltip('Search for place or coordinates'));
    await tester.pump();
    await tester.tap(find.text('Use this pin'));
    await tester.pumpAndSettle();
    expect(result, const LatLng(2.28, 111.83));
  });
}
