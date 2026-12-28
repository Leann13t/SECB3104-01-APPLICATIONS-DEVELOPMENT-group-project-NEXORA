import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models/discovery_model.dart';

class PlacePhoto {
  const PlacePhoto(this.path, this.file, this.author, this.license);
  final String path;
  final String file;
  final String author;
  final String license;
  Uri get source =>
      Uri.https('commons.wikimedia.org', '/wiki/${file.replaceAll(' ', '_')}');
}

class PlacePhotos {
  PlacePhotos({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  static final shared = PlacePhotos();
  final _cache = <String, ({DateTime until, Future<PlacePhoto?> request})>{};

  // Licensed examples for dishes whose card titles combine several subjects.
  static const examples = {
    'Muar Mee Bandung & Otak-Otak': PlacePhoto(
      'assets/recommendations/mee_bandung.jpg',
      'File:Mee bandung in Muar.jpg',
      'Gavinsaw',
      'CC BY-SA 4.0',
    ),
    'Pontian Wantan Mee': PlacePhoto(
      'assets/recommendations/wantan_mee.jpg',
      'File:Char siew wan tan noodle.JPG',
      'Brownc',
      'CC BY-SA 3.0',
    ),
  };

  Future<PlacePhoto?> lookup(Discovery item) {
    if (!item.isApproved) return Future.value(null);
    final title = item.title.trim();
    final example = examples[title];
    if (example != null && item.userId == null) return Future.value(example);
    final query = title
        .split(RegExp(r'[(,]| & '))
        .first
        .replaceFirst(
          RegExp(
            r'\s+(Waterfront|Heritage Murals|Floating Seafood Village)$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r"[^\p{L}\p{M}\p{N} '-]", unicode: true), ' ')
        .trim();
    if (query.length < 3 || query.length > 120) return Future.value(null);
    final key = '${item.id}|$query|${item.latitude}|${item.longitude}';
    final now = DateTime.now();
    final cached = _cache[key];
    if (cached != null && cached.until.isAfter(now)) return cached.request;
    if (_cache.length >= 80) _cache.remove(_cache.keys.first);
    final request = _search(query, item);
    _cache[key] = (
      until: now.add(const Duration(minutes: 15)),
      request: request,
    );
    return request;
  }

  Future<PlacePhoto?> _search(String query, Discovery item) async {
    try {
      final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
        'action': 'query',
        'format': 'json',
        'formatversion': '2',
        'origin': '*',
        'generator': 'search',
        'gsrnamespace': '6',
        'gsrlimit': '5',
        'gsrsearch': 'intitle:"$query" filetype:bitmap',
        'prop': 'imageinfo',
        'iiprop': 'url|extmetadata',
        'iiurlwidth': '500',
        'iiextmetadatafilter':
            'Artist|LicenseShortName|GPSLatitude|GPSLongitude',
      });
      final response = await _client
          .get(
            uri,
            headers: {
              'Api-User-Agent': 'LoraGuide/1.0 (Nexora cultural discovery)',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final pages = data['query']?['pages'];
      if (pages is! List) return null;
      pages.sort((a, b) => (a['index'] as int).compareTo(b['index'] as int));
      for (final page in pages) {
        final file = page['title'] as String;
        final title = file.toLowerCase().replaceAll('_', ' ');
        if (!title.contains(query.toLowerCase()) ||
            RegExp(r'\b(logo|map|flag|poster|icon|diagram|plan|stamp)\b')
                .hasMatch(title)) {
          continue;
        }
        final info = page['imageinfo']?[0];
        final url = Uri.tryParse(info?['thumburl'] ?? '');
        if (url == null ||
            url.scheme != 'https' ||
            !const {
              'upload.wikimedia.org',
              'thumb.wikimedia.org',
            }.contains(url.host)) {
          continue;
        }
        String meta(String key) =>
            (info['extmetadata']?[key]?['value'] ?? '').toString().trim();
        final license = meta('LicenseShortName');
        if (!RegExp(r'^(CC BY(-SA)? [234]\.0|CC0|Public domain)$')
            .hasMatch(license)) {
          continue;
        }
        final author = meta('Artist')
            .replaceAll(RegExp('<[^>]+>'), '')
            .replaceAll('&amp;', '&')
            .trim();
        if (author.isEmpty || author.length > 120) continue;
        final lat = double.tryParse(meta('GPSLatitude'));
        final lon = double.tryParse(meta('GPSLongitude'));
        if (lat != null &&
            lon != null &&
            (item.distanceFrom(lat, lon) ?? 0) > 20000) {
          continue;
        }
        return PlacePhoto(url.toString(), file, author, license);
      }
    } catch (_) {
      // The category illustration remains usable offline or during rate limits.
    }
    return null;
  }
}
