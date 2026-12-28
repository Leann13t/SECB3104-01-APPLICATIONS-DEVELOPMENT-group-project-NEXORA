import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Public-domain Natural Earth 1:10m Admin 0 countries, simplified to 0.002
// degrees for the eight non-Malaysian countries. This is a browsing preference,
// never an eligibility check for a GPS collection.
// https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-countries/
// Malaysia: OpenStreetMap contributors via geoBoundaries gbOpen (ODbL 1.0).
// See HUNT_DATA.md for source, version and license.
class HuntCountries {
  static Future<Map<String, dynamic>>? _boundaries;

  static Future<Map<String, dynamic>> _load() async {
    final raw = await rootBundle.loadString('assets/hunt_countries.json');
    return compute(_decode, raw);
  }

  static Map<String, dynamic> _decode(String raw) =>
      jsonDecode(raw) as Map<String, dynamic>;

  static Future<String?> at(double lat, double lng) async {
    final countries = await (_boundaries ??= _load());
    for (final entry in countries.entries) {
      for (final polygon in entry.value as List) {
        final bounds = polygon[0] as List;
        if (lng < bounds[0] ||
            lat < bounds[1] ||
            lng > bounds[2] ||
            lat > bounds[3]) {
          continue;
        }
        final rings = polygon[1] as List;
        if (_inside(rings.first, lat, lng) &&
            !rings.skip(1).any((hole) => _inside(hole, lat, lng))) {
          return entry.key;
        }
      }
    }
    return null;
  }

  static bool _inside(List ring, double y, double x) {
    var inside = false;
    var previous = ring.last;
    for (final next in ring) {
      if ((next[1] > y) != (previous[1] > y) &&
          x <
              (previous[0] - next[0]) *
                      (y - next[1]) /
                      (previous[1] - next[1]) +
                  next[0]) {
        inside = !inside;
      }
      previous = next;
    }
    return inside;
  }
}
