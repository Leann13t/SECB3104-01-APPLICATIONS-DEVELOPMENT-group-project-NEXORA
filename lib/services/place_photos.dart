import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models/discovery_model.dart';

class PlacePhoto {
  const PlacePhoto(
    this.path,
    this.file,
    this.author,
    this.license, {
    this.webSource,
  });
  final String? webSource;
  final String path;
  final String file;
  final String author;
  final String license;
  Uri get source => webSource != null
      ? Uri.parse(webSource!)
      : Uri.https(
          'commons.wikimedia.org',
          '/wiki/${file.replaceAll(' ', '_')}',
        );
}

class PlacePhotos {
  PlacePhotos({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  static final shared = PlacePhotos();
  final _cache = <String, ({DateTime until, Future<PlacePhoto?> request})>{};

  static const examples = {
    'Johor Art Gallery (Galeri Seni Johor)': PlacePhoto(
      'assets/recommendations/johor_gallery.jpg',
      'Johor Art Gallery (Galeri Seni Johor)',
      '',
      '',
      webSource: 'https://gyppotravelreviews.wordpress.com/2018/12/02/johor-art-gallery-johor-bahru/',
    ),
    'Johor Bahru Chinese Heritage Museum': PlacePhoto(
      'assets/recommendations/johor_museum.jpg',
      'Johor Bahru Chinese Heritage Museum',
      '',
      '',
      webSource: 'https://cdn.prod.website-files.com/64c4be5d67694090d91bc447/69a97dca995b391a3c31f20f_DSC00341%E3%80%821.jpg',
    ),
    'Kukup Floating Seafood Village': PlacePhoto(
      'assets/recommendations/johor_kukup.jpg',
      'Kukup Floating Seafood Village',
      '',
      '',
      webSource: 'https://in.pinterest.com/pin/kukup-fishing-village-johor--458030224577142605/',
    ),
    'Kota Johor Lama Fort': PlacePhoto(
      'assets/recommendations/johor_fort.jpg',
      'Kota Johor Lama Fort',
      '',
      '',
      webSource:
          'https://sg.trip.com/moments/detail/johor-lama-1453397-131514420/',
    ),
    'Tomb of Sultan Mahmud Mangkat Dijulang': PlacePhoto(
      'assets/recommendations/johor_tomb.jpg',
      'Tomb of Sultan Mahmud Mangkat Dijulang',
      '',
      '',
      webSource: 'https://artmelayu.blogspot.com/2012/02/masjid-sebelah-makam-sultan-mahmud.html',
    ),
    'Sultan Ibrahim Jamek Mosque, Muar': PlacePhoto(
      'assets/recommendations/johor_mosque.jpg',
      'Sultan Ibrahim Jamek Mosque, Muar',
      '',
      '',
      webSource: 'https://www.tripadvisor.it/Attraction_Review-g670112-d20200176-Reviews-Masjid_Jamek_Sultan_Ibrahim-Muar_Muar_District_Johor.html',
    ),
    'Batu Pahat Dataran Penggaram': PlacePhoto(
      'assets/recommendations/johor_penggaram.jpg',
      'Batu Pahat Dataran Penggaram',
      '',
      '',
      webSource: 'https://www.tripadvisor.com/Attractions-g670113-Activities-Batu_Pahat_Batu_Pahat_District_Johor.html',
    ),
    'Jalan Dhoby Heritage Murals': PlacePhoto(
      'assets/recommendations/johor_dhoby.jpg',
      'Jalan Dhoby Heritage Murals',
      '',
      '',
      webSource: 'https://x.com/ezadhfizy_/status/1651096285456236545',
    ),
    'Muar Old Town Murals': PlacePhoto(
      'assets/recommendations/johor_muar_murals.jpg',
      'Muar Old Town Murals',
      '',
      '',
      webSource: 'https://www.tripadvisor.at/Attraction_Review-g670112-d20010576-Reviews-Muar_Cultural_Walk-Muar_Muar_District_Johor.html',
    ),
    'Muar Furniture & Woodcraft Centres': PlacePhoto(
      'assets/recommendations/johor_furniture.jpg',
      'Muar Furniture & Woodcraft Centres',
      '',
      '',
      webSource: 'https://www.channelnewsasia.com/asia/malaysia-johor-furniture-exporters-united-states-tariffs-5061786',
    ),
    'Zoo Johor': PlacePhoto(
      'assets/recommendations/johor_zoo.jpg',
      'Zoo Johor',
      '',
      '',
      webSource:
          'https://kr.trip.com/moments/detail/johor-bahru-1377-135545594/',
    ),
    'Tanjung Piai National Park': PlacePhoto(
      'assets/recommendations/johor_piai.jpg',
      'Tanjung Piai National Park',
      '',
      '',
      webSource: 'https://www.libur.com.my/lokasi-wajib-dilawati-pencinta-alam-sekitar-negeri-johor-indahnya/',
    ),
    'Kota Tinggi Waterfalls': PlacePhoto(
      'assets/recommendations/johor_falls.jpg',
      'Kota Tinggi Waterfalls',
      '',
      '',
      webSource: 'https://travelingmanjoe.blogspot.com/2018/09/kota-tinggi-waterfalls.html',
    ),
    'Danga Bay Waterfront': PlacePhoto(
      'assets/recommendations/johor_danga.jpg',
      'Danga Bay Waterfront',
      '',
      '',
      webSource:
          'https://www.trip.com/moments/detail/johor-bahru-1377-124369099/',
    ),
    'Muar Mee Bandung & Otak-Otak': PlacePhoto(
      'assets/recommendations/johor_muar_mee.jpg',
      'Muar Mee Bandung & Otak-Otak',
      '',
      '',
      webSource: 'https://myresipi.com/resepi-mee-bandung-muar/',
    ),
    'Pontian Wantan Mee': PlacePhoto(
      'assets/recommendations/johor_pontian.jpg',
      'Pontian Wantan Mee',
      '',
      '',
      webSource: 'https://johorkaki.blogspot.com/2012/04/sin-kee-wanton-mee-in-pontian.html',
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
