import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:nexora/services/place_photos.dart';
import 'package:nexora/core/models/discovery_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const place = Discovery(
    id: 'a',
    title: 'Brighton Waterfront',
    location: 'Johor',
    description: '',
    category: CulturalCategory.other,
  );
  test('Johor photos are bundled with source links', () async {
    for (final title in PlacePhotos.examples.keys) {
      final photo = await PlacePhotos.shared.lookup(
        place.copyWith(title: title),
      );
      expect(photo!.source.scheme, 'https');
      expect(photo.webSource, isNotNull);
      expect(
        (await rootBundle.load(photo.path)).lengthInBytes,
        greaterThan(1000),
      );
    }
  });
  test(
    'search only sends public title, uses licensed match and reuses results',
    () async {
      var calls = 0;
      final service = PlacePhotos(
        client: MockClient((request) async {
          calls++;
          expect(
            request.url.queryParameters['gsrsearch'],
            contains('Brighton'),
          );
          expect(request.url.toString(), isNot(contains('Johor')));
          return Response(
            jsonEncode({
              'query': {
                'pages': [
                  for (final license in ['Unknown', 'CC BY-SA 4.0'])
                    {
                      'index': license == 'Unknown' ? 1 : 2,
                      'title': 'File:Brighton.jpg',
                      'imageinfo': [
                        {
                          'thumburl': 'https://thumb.wikimedia.org/test.jpg',
                          'extmetadata': {
                            'Artist': {'value': '<a>Example</a>'},
                            'LicenseShortName': {'value': license},
                          },
                        },
                      ],
                    },
                ],
              },
            }),
            200,
          );
        }),
      );
      expect(await service.lookup(place.copyWith(isApproved: false)), isNull);
      final photo = await service.lookup(place);
      expect(photo!.author, 'Example');
      expect(photo.license, 'CC BY-SA 4.0');
      expect(await service.lookup(place), same(photo));
      expect(calls, 1);
    },
  );
  test('empty and unavailable searches retain illustration', () async {
    for (final status in [200, 429, 503]) {
      final service = PlacePhotos(
        client: MockClient((_) async => Response('{}', status)),
      );
      expect(await service.lookup(place), isNull);
    }
  });
}
