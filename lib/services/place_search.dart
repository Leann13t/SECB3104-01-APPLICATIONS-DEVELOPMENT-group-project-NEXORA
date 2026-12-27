import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

typedef PlaceHit = ({String label, LatLng point, bool area});

LatLng? parseVenueCoordinates(String text) {
  final fields = text.split(',');
  if (fields.length != 2) return null;
  final lat = double.tryParse(fields.first.trim());
  final lng = double.tryParse(fields.last.trim());
  if (lat == null ||
      lng == null ||
      !lat.isFinite ||
      !lng.isFinite ||
      lat.abs() > 90 ||
      lng.abs() > 180) {
    return null;
  }
  return LatLng(lat, lng);
}

// Photon currently matches this local venue to a US restaurant.
// Suggested coordinates: https://restaurantguru.com/Aloha-Cafe-Sibu
PlaceHit? suggestedVenue(String query) {
  final text = query
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();
  if (!RegExp(r'^aloha 93( |$)').hasMatch(text)) return null;
  return (
    label: 'Aloha 93 Cafe, Jalan Keranji, Sibu ? suggested pin',
    point: const LatLng(2.2936934, 111.8269141),
    area: false,
  );
}

Future<List<PlaceHit>> searchPlaces(String query, {http.Client? client}) async {
  final coords = parseVenueCoordinates(query);
  if (coords != null) return [(label: query, point: coords, area: false)];
  final venue = suggestedVenue(query);
  if (venue != null) return [venue];
  final url = Uri.https('photon.komoot.io', '/api/', {
    'q': query.trim(),
    'limit': '6',
    'lang': 'en',
  });
  final response = await (client == null ? http.get(url) : client.get(url))
      .timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) {
    throw const FormatException('Search unavailable');
  }
  final results = <PlaceHit>[];
  final data = jsonDecode(utf8.decode(response.bodyBytes));
  for (final feature in data['features'] as List) {
    final props = feature['properties'];
    final coords = feature['geometry']?['coordinates'];
    if (props is! Map || coords is! List || coords.length != 2) continue;
    final point = parseVenueCoordinates('${coords[1]},${coords[0]}');
    if (point == null) continue;
    final label = [
      props['name'],
      props['street'],
      props['city'],
      props['state'],
      props['country'],
    ].whereType<String>().toSet().join(', ');
    if (label.isEmpty) continue;
    results.add((point: point, label: label, area: props['type'] != 'house'));
  }
  return results;
}
