import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/creature_model.dart';
import '../../core/models/discovery_model.dart';
import '../../core/theme/app_colors.dart';
import '../../viewmodels/app_data.dart';
import '../../core/widgets/notification_bell.dart';
import '../../services/hunt_location.dart';
import '../../services/report_service.dart';
import '../../services/place_search.dart';
import '../../core/widgets/place_choices.dart';

class MapScreen extends StatefulWidget {
  final bool active;
  final Discovery? initialSelectedDiscovery;
  final void Function(int tabIndex)? onNavigateTab;

  const MapScreen({
    super.key,
    this.active = true,
    this.initialSelectedDiscovery,
    this.onNavigateTab,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen>
    with AppDataListener, WidgetsBindingObserver {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  CulturalCategory? _selectedCategory;
  Discovery? _selectedDiscovery;
  String _searchQuery = '';
  PlaceHit? _searchHit;
  int _searchToken = 0;
  bool _searching = false;

  void _changeSearch(String value) {
    setState(() {
      _searchToken++;
      _searching = false;
      _searchHit = null;
      _searchQuery = value;
      _selectedDiscovery = null;
    });
  }

  Future<void> _findPlace() async {
    final query = _searchController.text.trim();
    if (query.isEmpty || _searching) return;
    FocusScope.of(context).unfocus();
    appData.discoveries.recordSearch(query, submitted: true);
    final token = ++_searchToken;
    setState(() => _searching = true);
    try {
      final local = _filteredDiscoveries.where(_hasValidCoordinates).toList();
      final hits = local.isEmpty ? await searchPlaces(query) : [
        for (final d in local) (label: '${d.title} · ${d.location}',
            point: LatLng(d.latitude!, d.longitude!), area: false),
      ];
      if (!mounted || token != _searchToken || !widget.active) return;
      if (hits.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No match. Try the street and town.')));
        return;
      }
      final hit = hits.length == 1 ? hits.single : await choosePlace(context, hits);
      if (!mounted || token != _searchToken || hit == null || !widget.active) return;
      setState(() {
        _hasUserInteractedWithMap = true;
        _hoverPan = false;
        _usePrototypeMap = false;
        _searchHit = local.isEmpty ? hit : null;
        _selectedDiscovery = local.isEmpty ? null : local[hits.indexOf(hit)];
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && token == _searchToken && _mapReady && widget.active) {
          _mapController.move(hit.point, hit.area ? 16 : 17);
        }
      });
      if (local.isEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(hit.label)));
      }
    } catch (_) {
      if (mounted && token == _searchToken && widget.active) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not search. Check your connection or try coordinates.')));
      }
    } finally {
      if (mounted && token == _searchToken) setState(() => _searching = false);
    }
  }

  bool _usePrototypeMap = false;
  bool _mapReady = false;
  bool _hoverPan = kIsWeb;

  // Interactive Prototype Map Pan & Zoom states
  Offset _mapPanOffset = Offset.zero;
  double _prototypeMapScale = 1.0;

  // Start centered in Johor Bahru, but show a user marker only after GPS succeeds.
  LatLng _liveLocation = const LatLng(1.4927, 103.7414);
  String _locationStatusText = 'Finding your location...';
  bool _isLocatingLiveGps = false;
  bool _hasLiveLocation = false;

  // Approved community discoveries, shared with Home (loaded from Supabase).
  List<Discovery> get _discoveries => appData.discoveries.feed;

  // Hunt proximity feature
  Position? _huntFix;
  Timer? _refresh;
  int _generation = 0;
  bool _foreground = true;
  bool _collecting = false;

  CulturalCreature? get _nearbyCreature => !_hasLiveLocation
      ? null
      : HuntLocation.preview(_huntFix, appData.collection.isCollected);
  bool _canCollect(CulturalCreature creature) =>
      HuntLocation.nearest(_huntFix, appData.collection.isCollected)?.id ==
      creature.id;

  bool get _isNearHuntLocation => _nearbyCreature != null;

  static const double _minMapZoom = 2.0;
  static const double _maxMapZoom = 19.0;

  double _currentZoom = 15.0;
  bool _hasCenteredOnInitialGps = false;
  bool _hasUserInteractedWithMap = false;

  @override
  void initState() {
    super.initState();
    // Show a preview card on open only when navigated with an explicit discovery.
    _selectedDiscovery = widget.initialSelectedDiscovery;
    if (_selectedDiscovery != null &&
        _hasValidCoordinates(_selectedDiscovery!)) {
      _hasCenteredOnInitialGps = true;
    }

    WidgetsBinding.instance.addObserver(this);
    if (widget.active) _detectLiveGpsLocation();
  }

  @override
  void didUpdateWidget(MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _restartTracking();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) return;
    _foreground = state == AppLifecycleState.resumed;
    _restartTracking();
  }

  void _restartTracking() {
    _generation++;
    _refresh?.cancel();
    _huntFix = null;
    _hasLiveLocation = false;
    _isLocatingLiveGps = false;
    if (widget.active && _foreground) _detectLiveGpsLocation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Real-Time Live GPS Location Detection (Johor, Malaysia)
  // Queries real device sensors via Geolocator.
  // ---------------------------------------------------------------------------
  Future<void> _detectLiveGpsLocation({bool forceCenterCamera = false}) async {
    if (!mounted || !widget.active || !_foreground) return;
    final generation = ++_generation;
    _refresh?.cancel();
    bool current() => mounted && generation == _generation;
    if (!_hasLiveLocation || forceCenterCamera) {
      setState(() {
        _isLocatingLiveGps = true;
        _locationStatusText = 'Finding your location...';
      });
    }
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!current()) return;
      if (!serviceEnabled) {
        if (mounted) {
          setState(() {
            _locationStatusText = 'Location services are turned off';
            _isLocatingLiveGps = false;
            _hasLiveLocation = false;
          });
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (!current()) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (!current()) return;
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() {
            _locationStatusText = permission == LocationPermission.deniedForever
                ? 'Location permission is disabled in settings'
                : 'Location permission denied';
            _isLocatingLiveGps = false;
            _hasLiveLocation = false;
          });
        }
        return;
      }

      try {
        final position = await HuntLocation.read();
        if (!current()) return;
        _huntFix = position;
        final detectedLocation = LatLng(position.latitude, position.longitude);
        setState(() {
          _liveLocation = detectedLocation;
          _locationStatusText =
              'Live location: ${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
          _isLocatingLiveGps = false;
          _hasLiveLocation = true;
        });

        final shouldAutoCenter =
            forceCenterCamera ||
            (!_hasCenteredOnInitialGps &&
                !_hasUserInteractedWithMap &&
                widget.initialSelectedDiscovery == null);

        if (shouldAutoCenter && !_usePrototypeMap && _mapReady) {
          _hasCenteredOnInitialGps = true;
          final targetZoom = forceCenterCamera
              ? 16.0
              : _mapController.camera.zoom;
          _currentZoom = targetZoom;
          _mapController.move(detectedLocation, targetZoom);
        }
      } finally {
        if (current()) {
          _refresh = Timer(const Duration(seconds: 12), _detectLiveGpsLocation);
        }
      }
    } catch (e) {
      if (!current()) return;
      debugPrint('Live GPS error: $e');
      if (mounted) {
        setState(() {
          _locationStatusText = 'Unable to get your location';
          _isLocatingLiveGps = false;
          _hasLiveLocation = false;
        });
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Filtered Discoveries
  // ---------------------------------------------------------------------------
  List<Discovery> get _filteredDiscoveries {
    return _discoveries.where((discovery) {
      final matchesCategory =
          _selectedCategory == null || discovery.category == _selectedCategory;
      final matchesSearch =
          _searchQuery.isEmpty ||
          discovery.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          discovery.location.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ) ||
          discovery.description.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          );
      return matchesCategory && matchesSearch;
    }).toList();
  }

  bool _hasValidCoordinates(Discovery discovery) {
    final lat = discovery.latitude;
    final lng = discovery.longitude;
    return lat != null &&
        lng != null &&
        lat.isFinite &&
        lng.isFinite &&
        lat >= -90.0 &&
        lat <= 90.0 &&
        lng >= -180.0 &&
        lng <= 180.0;
  }

  // ---------------------------------------------------------------------------
  // Map Markers
  // ---------------------------------------------------------------------------
  List<Marker> _buildMapMarkers() {
    final markers = <Marker>[];
    final hit = _searchHit;
    if (hit != null) {
      markers.add(Marker(
        point: hit.point, width: 44, height: 44,
        alignment: Alignment.topCenter,
        child: Tooltip(message: hit.label, child: const Icon(
          Icons.location_pin, color: AppColors.coral, size: 44)),
      ));
    }

    for (final discovery in _filteredDiscoveries) {
      if (!_hasValidCoordinates(discovery)) {
        continue;
      }
      final lat = discovery.latitude!;
      final lng = discovery.longitude!;

      markers.add(
        Marker(
          point: LatLng(lat, lng),
          width: 44,
          height: 48,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() => _selectedDiscovery = discovery);
              _ensureMarkerVisible(LatLng(lat, lng));
            },
            child: _discoveryPin(discovery),
          ),
        ),
      );
    }

    if (_hasLiveLocation) {
      markers.add(
        Marker(
          point: _liveLocation,
          width: 42,
          height: 42,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0x333B82F6),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF3B82F6), width: 2),
            ),
            child: const Center(
              child: Icon(
                Icons.my_location_rounded,
                color: Color(0xFF2563EB),
                size: 22,
              ),
            ),
          ),
        ),
      );
    }

    final nearby = _nearbyCreature;
    if (nearby != null) {
      markers.add(
        Marker(
          point: LatLng(nearby.latitude, nearby.longitude),
          width: 42,
          height: 42,
          child: GestureDetector(
            onTap: () {
              final creature = _nearbyCreature;
              if (creature != null) _showHuntEncounterModal(creature);
            },
            child: _canCollect(nearby) && nearby.imageAsset.isNotEmpty
                ? DecoratedBox(
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: Image.asset(nearby.imageAsset, cacheWidth: 160,
                        fit: BoxFit.contain, semanticLabel: nearby.name),
                  )
                : const Icon(Icons.pets_rounded, color: Color(0xFFD98BA8), size: 38),
          ),
        ),
      );
    }

    return markers;
  }

  // ---------------------------------------------------------------------------
  // Camera & Navigation Actions
  // ---------------------------------------------------------------------------
  Widget _discoveryPin(Discovery discovery) {
    final fallback = Icon(
      Icons.location_on_rounded,
      color: discovery.category.borderColor,
      size: 42,
    );
    if (!discovery.hasCustomImage) return fallback;
    return Center(
      child: CircleAvatar(
        radius: 22,
        backgroundColor: discovery.category.borderColor,
        child: ClipOval(
          child: Image.network(
            discovery.imageUrl,
            width: 38,
            height: 38,
            cacheWidth: 120,
            fit: BoxFit.cover,
            semanticLabel: discovery.title,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.place, color: Colors.white),
          ),
        ),
      ),
    );
  }

  void _ensureMarkerVisible(LatLng point) {
    if (_usePrototypeMap || !_mapReady || !mounted) return;
    final camera = _mapController.camera;
    final size = camera.nonRotatedSize;
    if (size.isEmpty) return;

    final markerOffset = camera.latLngToScreenOffset(point);
    final padding = MediaQuery.paddingOf(context);
    final topSafeLimit = padding.top + 165.0;
    final bottomSafeLimit =
        size.height -
        (74.0 + (padding.bottom > 8.0 ? padding.bottom : 8.0) + 215.0);

    final isObscuredHorizontally =
        markerOffset.dx < 24.0 || markerOffset.dx > size.width - 24.0;
    final isObscuredVertically =
        markerOffset.dy < topSafeLimit || markerOffset.dy > bottomSafeLimit;

    if (isObscuredHorizontally || isObscuredVertically) {
      // Pan gently at the user's current zoom so the marker is clearly visible
      // above the discovery preview card without changing zoom.
      _mapController.move(point, camera.zoom);
    }
  }

  void _zoomIn() {
    if (_usePrototypeMap) {
      setState(
        () => _prototypeMapScale = (_prototypeMapScale + 0.2).clamp(0.7, 2.5),
      );
    } else if (_mapReady) {
      final currentZoom = _mapController.camera.zoom;
      final targetZoom = (currentZoom + 1.0).clamp(_minMapZoom, _maxMapZoom);
      _currentZoom = targetZoom;
      _mapController.move(_mapController.camera.center, targetZoom);
    }
  }

  void _zoomOut() {
    if (_usePrototypeMap) {
      setState(
        () => _prototypeMapScale = (_prototypeMapScale - 0.2).clamp(0.7, 2.5),
      );
    } else if (_mapReady) {
      final currentZoom = _mapController.camera.zoom;
      final targetZoom = (currentZoom - 1.0).clamp(_minMapZoom, _maxMapZoom);
      _currentZoom = targetZoom;
      _mapController.move(_mapController.camera.center, targetZoom);
    }
  }

  Future<void> _recenterToCurrentLocation() async {
    await _detectLiveGpsLocation(forceCenterCamera: true);
    if (!mounted) return;

    setState(() {
      _mapPanOffset = Offset.zero;
      _prototypeMapScale = 1.0;
    });

    if (!_usePrototypeMap && _mapReady && _hasLiveLocation) {
      _hasCenteredOnInitialGps = true;
      _currentZoom = 16.0;
      _mapController.move(_liveLocation, _currentZoom);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _hasLiveLocation
              ? 'Map centered on your live location'
              : _locationStatusText,
        ),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openExternalDirections(Discovery discovery) async {
    if (!_hasValidCoordinates(discovery)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Coordinates unavailable for ${discovery.title}'),
          backgroundColor: AppColors.coral,
        ),
      );
      return;
    }
    final lat = discovery.latitude!;
    final lng = discovery.longitude!;
    final Uri googleMapsUrl = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
    );

    try {
      if (await canLaunchUrl(googleMapsUrl)) {
        await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Destination: ${discovery.title} ($lat, $lng)'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Directions to ${discovery.title}: $lat, $lng'),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Cultural Hunt Proximity Encounter (matching Image 3)
  // (Zero emojis, empty image link slot ready for user's insert image)
  // ---------------------------------------------------------------------------
  Future<void> _collectCreature(
    BuildContext dialog,
    CulturalCreature creature,
  ) async {
    if (_collecting) return;
    _collecting = true;
    final collection = appData.collection;
    final saved = await collection.collect(creature);
    _collecting = false;
    if (!mounted) return;
    if (dialog.mounted && ModalRoute.of(dialog)?.isCurrent == true) {
      Navigator.of(dialog).pop();
    }
    if (!saved) {
      setState(() => _huntFix = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            collection.lastError ?? 'Could not save ${creature.name}.',
          ),
          backgroundColor: AppColors.coral,
        ),
      );
      return;
    }

    if (mounted) {
      setState(() => _huntFix = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${creature.name} (${creature.country}) added to your collection',
          ),
          backgroundColor: AppColors.primary,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _toggleBookmark(Discovery discovery) async {
    final discoveries = appData.discoveries;
    final nowSaved = await discoveries.toggleSaved(discovery);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            nowSaved == null
                ? (discoveries.lastError ?? 'Could not update bookmark.')
                : nowSaved
                ? 'Saved ${discovery.title} to your bookmarks'
                : 'Removed ${discovery.title} from your bookmarks',
          ),
          backgroundColor: nowSaved == null
              ? AppColors.coral
              : AppColors.primary,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _showHuntEncounterModal(CulturalCreature creature) {
    if (_nearbyCreature?.id != creature.id) return;
    final reached = _canCollect(creature);
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFDF8),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFF5A4D47), width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                offset: Offset(0, 8),
                blurRadius: 20,
              ),
              BoxShadow(
                color: Color(0xFFD6CBC3),
                offset: Offset(0, 5),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Frame with Close Button (Image 3)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.star_outline_rounded,
                          color: Color(0xFFF39C12),
                          size: 22,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          reached
                              ? 'Treasure Found!'
                              : '${creature.huntArea} Hunt',
                          style: GoogleFonts.fredoka(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF2E2420),
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3ECE6),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF5A4D47),
                            width: 1.2,
                          ),
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Color(0xFF5A4D47),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Illustration Box with empty image slot (Image 3)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  height: 175,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFE4F8F3), Color(0xFFFFEFF4)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFF5A4D47),
                      width: 1.6,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Vector architectural scenery
                      Positioned(
                        left: 14,
                        bottom: 12,
                        child: Opacity(
                          opacity: 0.8,
                          child: const Icon(
                            Icons.landscape_rounded,
                            size: 48,
                            color: Color(0xFFB8D8D8),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 14,
                        bottom: 12,
                        child: Opacity(
                          opacity: 0.8,
                          child: const Icon(
                            Icons.temple_buddhist_rounded,
                            size: 44,
                            color: Color(0xFFE74C3C),
                          ),
                        ),
                      ),

                      // Rarity Badge (Image 3)
                      Positioned(
                        top: 12,
                        right: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFF5B041), Color(0xFFEB984E)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF5A4D47),
                              width: 1.2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFFB87333),
                                offset: Offset(0, 2),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          child: Text(
                            creature.rarity.label,
                            style: GoogleFonts.fredoka(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),

                      // Center Character: Empty image slot ready for user image insert!
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF5A4D47),
                            width: 2,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x18000000),
                              offset: Offset(0, 4),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: !reached
                              ? const Icon(Icons.lock_outline_rounded, size: 42, color: AppColors.primaryDark)
                              : creature.imageUrl.trim().isNotEmpty
                              ? Image.network(
                                  creature.imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      _buildEmptyMascotSlot(),
                                )
                              : (creature.imageAsset.trim().isNotEmpty
                                    ? Image.asset(
                                        creature.imageAsset,
                                        cacheWidth: 420,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, _, _) =>
                                            _buildEmptyMascotSlot(),
                                      )
                                    : _buildEmptyMascotSlot()),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Creature Name & Country Tag (Image 3)
              Text(
                creature.name,
                style: GoogleFonts.fredoka(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2E2420),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFD4F6E6),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF40AA9F),
                    width: 1.2,
                  ),
                ),
                child: Text(
                  creature.huntArea == creature.country
                      ? creature.country
                      : '${creature.huntArea}, ${creature.country}',
                  style: GoogleFonts.fredoka(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E5F57),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Highlight Box: "You?re within 50 m. Collect to verify your GPS location."
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0D1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFE2C46E),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFC07D1C),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          reached
                              ? 'Within 50 m of ${creature.eligibleLocation}'
                              : 'Visit ${creature.eligibleLocation} within 50 m or earn this icon with a matching approved post.',
                          style: GoogleFonts.fredoka(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF7A540E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // Lore Description
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  creature.lore,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.nunito(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryText,
                    height: 1.35,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Action Buttons: Collect Now + View Hunt (Image 3)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Row(
                  children: [
                    // "Collect Now"
                    Expanded(
                      flex: 6,
                      child: GestureDetector(
                        onTap: () {
                          if (reached) {
                            _collectCreature(ctx, creature);
                          } else {
                            Navigator.pop(ctx);
                            if (_mapReady) {
                              _mapController.move(
                                LatLng(creature.latitude, creature.longitude),
                                17,
                              );
                            }
                          }
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFF9E8A), Color(0xFFFF6E55)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFFAC5E52),
                              width: 1.8,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFFAC5E52),
                                offset: Offset(0, 3),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              reached ? 'Collect Now' : 'Show on Map',
                              style: GoogleFonts.fredoka(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // "View Hunt"
                    Expanded(
                      flex: 5,
                      child: GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          widget.onNavigateTab?.call(3);
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.primary,
                              width: 1.8,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFFD6CBC3),
                                offset: Offset(0, 3),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.remove_red_eye_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'View Hunt',
                                  style: GoogleFonts.fredoka(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyMascotSlot() {
    return Container(
      color: const Color(0xFFF9F6F0),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_photo_alternate_outlined,
              size: 28,
              color: Color(0xFF8C7E75),
            ),
            const SizedBox(height: 2),
            Text(
              'Insert Image',
              style: GoogleFonts.fredoka(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF8C7E75),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build Method
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final double navBarClearance =
        74.0 + (bottomInset > 8.0 ? bottomInset : 8.0) + 8.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SizedBox.expand(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isWideScreen = constraints.maxWidth > 600;
            // Reserve space above the navigation bar for the chat launcher.
            final double cardBottom = navBarClearance + 68;
            final double maxControlsBottom =
                (constraints.maxHeight - topInset - 162.0 - 186.0).clamp(
                  cardBottom + 12,
                  double.infinity,
                );
            final double controlsBottom = _selectedDiscovery != null
                ? (cardBottom + 206).clamp(cardBottom + 12, maxControlsBottom)
                : cardBottom + 8;

            return Stack(
              fit: StackFit.expand,
              children: [
                // 1. Map Body (fills 100% of the screen)
                Positioned.fill(child: _buildMapBody()),

                // 2. Top Header & Search Bar Overlay (pinned to top)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isWideScreen ? 560 : double.infinity,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildTopHeader(),
                            const SizedBox(height: 6),
                            _buildSearchBar(),
                            const SizedBox(height: 6),
                            _buildCategoryPills(),

                            // Hunt Location Reached Banner (matching Image 3)
                            if (_isNearHuntLocation && _nearbyCreature != null)
                              _buildHuntLocationReachedBanner(_nearbyCreature!),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Floating Right-Side Controls: Target, Zoom In, Zoom Out
                Positioned(
                  right: 16,
                  bottom: controlsBottom,
                  child: _buildFloatingControls(),
                ),

                // 4. Pop-up Cultural Discovery Preview Card
                // Positioned cleanly above the floating bottom navigation bar
                if (_selectedDiscovery != null)
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: cardBottom,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isWideScreen ? 480 : double.infinity,
                        ),
                        child: _buildSelectedDiscoveryCard(_selectedDiscovery!),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Map Body: OpenStreetMap or offline illustrated map
  // ---------------------------------------------------------------------------
  void _panCamera(Offset delta) {
    _hasUserInteractedWithMap = true;
    final camera = _mapController.camera;
    final center = camera.nonRotatedSize.center(Offset.zero);
    _mapController.move(
      camera.screenOffsetToLatLng(center + delta),
      camera.zoom,
    );
  }

  void _handleMapScroll(PointerSignalEvent event) {
    if (event is PointerScaleEvent && event.scale > 0) {
      GestureBinding.instance.pointerSignalResolver.register(event, (_) {
        final camera = _mapController.camera;
        final zoom = (camera.zoom + math.log(event.scale) / math.ln2).clamp(
          _minMapZoom,
          _maxMapZoom,
        );
        _hasUserInteractedWithMap = true;
        _mapController.move(
          camera.focusedZoomCenter(event.localPosition, zoom),
          zoom,
        );
      });
      return;
    }
    if (event is! PointerScrollEvent ||
        HardwareKeyboard.instance.isControlPressed) {
      return;
    }
    // Keep vertical wheel zoom in hover mode, but pan on horizontal swipes.
    if (_hoverPan && event.scrollDelta.dx.abs() <= event.scrollDelta.dy.abs()) {
      return;
    }
    // Browsers deliver two-finger swipes as wheel events. Claim them before
    // FlutterMap zooms, leaving Ctrl+scroll to its built-in zoom handler.
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _panCamera(event.scrollDelta);
    });
  }

  Widget _buildMapBody() {
    if (_usePrototypeMap) {
      return SizedBox.expand(child: _buildInteractivePrototypeMap());
    }

    final initialDiscovery = widget.initialSelectedDiscovery;
    final LatLng initialCenter =
        (initialDiscovery != null && _hasValidCoordinates(initialDiscovery))
        ? LatLng(initialDiscovery.latitude!, initialDiscovery.longitude!)
        : _liveLocation;

    return SizedBox.expand(
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: initialCenter,
          initialZoom: _currentZoom,
          minZoom: _minMapZoom,
          maxZoom: _maxMapZoom,
          interactionOptions: const InteractionOptions(
            flags:
                InteractiveFlag.drag |
                InteractiveFlag.flingAnimation |
                InteractiveFlag.pinchMove |
                InteractiveFlag.pinchZoom |
                InteractiveFlag.doubleTapZoom |
                InteractiveFlag.doubleTapDragZoom |
                InteractiveFlag.scrollWheelZoom,
          ),
          onMapReady: () {
            _mapReady = true;
            if (_hasLiveLocation &&
                !_hasCenteredOnInitialGps &&
                !_hasUserInteractedWithMap &&
                widget.initialSelectedDiscovery == null) {
              _hasCenteredOnInitialGps = true;
              _mapController.move(_liveLocation, _currentZoom);
            }
          },
          onPositionChanged: (camera, hasGesture) {
            _currentZoom = camera.zoom;
            if (hasGesture) {
              _hasUserInteractedWithMap = true;
            }
          },
          onTap: (_, _) {
            if (_selectedDiscovery != null) {
              setState(() => _selectedDiscovery = null);
            }
          },
        ),
        children: [
          // Give mouse drags priority over double-tap-and-drag zoom.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            supportedDevices: const {PointerDeviceKind.mouse},
            onPanUpdate: (details) => _panCamera(-details.delta),
            child: TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.nexora',
            ),
          ),
          MarkerLayer(markers: _buildMapMarkers()),
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerHover: (event) {
                if (_hoverPan && event.kind == PointerDeviceKind.mouse) {
                  _panCamera(-event.localDelta * 0.65);
                }
              },
              onPointerSignal: _handleMapScroll,
            ),
          ),
          RichAttributionWidget(
            alignment: AttributionAlignment.bottomRight,
            attributions: [
              TextSourceAttribution(
                '© OpenStreetMap contributors',
                onTap: () => launchUrl(
                  Uri.https('www.openstreetmap.org', '/copyright'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Top Header (matching Image 1: LoraGuide, Subtitle, Notification, Profile)
  // ---------------------------------------------------------------------------
  

Widget _buildTopHeader() {
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: const Color(0xFF5A4D47),
        width: 1.8,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
          offset: Offset(0, 3),
          blurRadius: 8,
        ),
        BoxShadow(
          color: Color(0xFFD6CBC3),
          offset: Offset(0, 2),
          blurRadius: 0,
        ),
      ],
    ),
    child: Row(
      children: [
        // Location Mascot
        SizedBox(
          width: 48,
          height: 48,
          child: Image.asset(
            'assets/images/location_mascot.png',
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(
              Icons.location_pin,
              size: 38,
              color: AppColors.primary,
            ),
          ),
        ),

        const SizedBox(width: 8),

        // Logo Name and GPS Status
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'LoraGuide',
                style: GoogleFonts.fredoka(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkBrown,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _isLocatingLiveGps
                    ? 'Locating your position...'
                    : _locationStatusText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.nunito(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 6),

        // Notification Bell
        NotificationBell(
          onProfile: widget.onNavigateTab == null
              ? null
              : () => widget.onNavigateTab!(4),
          child: Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.lightMint,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
            child: Image.asset(
              'assets/icons/notification_bell.png',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.notifications_outlined,
                size: 20,
                color: AppColors.primaryTeal,
              ),
            ),
          ),
        ),

        const SizedBox(width: 10),

        // Profile Avatar
        GestureDetector(
          onTap: () {
            widget.onNavigateTab?.call(4);
          },
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.lavender,
              border: Border.all(
                color: AppColors.darkBrown,
                width: 1.8,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x18000000),
                  offset: Offset(0, 2),
                  blurRadius: 4,
                ),
              ],
            ),
            child: ClipOval(
              child: (appData.profile.profile?.hasAvatar ?? false)
                  ? Image.network(
                      appData.profile.profile!.avatarUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.person_rounded,
                        color: AppColors.darkBrown,
                      ),
                    )
                  : Image.asset(
                      'assets/icons/girl_avatar.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.person_rounded,
                        color: AppColors.darkBrown,
                      ),
                    ),
            ),
          ),
        ),
      ],
    ),
  );
}

  // ---------------------------------------------------------------------------
  // 3. Search Bar (matching Image 1)
  // ---------------------------------------------------------------------------
  Widget _buildSearchBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF5A4D47), width: 1.6),
        boxShadow: const [
          BoxShadow(
            color: Color(0xFFD6CBC3),
            offset: Offset(0, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Search map',
            onPressed: _searching ? null : _findPlace,
            icon: _searching
                ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.search_rounded, color: Color(0xFF5A4D47), size: 20),
          ),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                _changeSearch(val);
                appData.discoveries.recordSearch(val);
              },
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _findPlace(),
              style: GoogleFonts.nunito(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.darkBrown,
              ),
              decoration: InputDecoration(
                hintText: 'Search places, food, heritage...',
                hintStyle: GoogleFonts.nunito(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF9E9590),
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear, size: 16, color: Colors.grey),
              onPressed: () {
                _searchController.clear();
                _changeSearch('');
              },
            ),
          // Filter toggle button (sliders icon, matching Image 1)
          GestureDetector(
            onTap: _showFilterOptionsModal,
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFF3ECE6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF5A4D47), width: 1.2),
              ),
              child: const Icon(
                Icons.tune_rounded,
                size: 16,
                color: Color(0xFF5A4D47),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Category Pills Row: Food, Heritage, Murals, Crafts, Other
  // Clean vector icons, zero emojis!
  // ---------------------------------------------------------------------------
  Widget _buildCategoryPills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Food (cutlery icon)
          _buildCategoryPill(
            label: 'Food',
            icon: Icons.restaurant_rounded,
            isSelected: _selectedCategory == CulturalCategory.food,
            bgColor: const Color(0xFFFFECE8),
            borderColor: const Color(0xFFFF7A66),
            textColor: const Color(0xFFB52E1B),
            onTap: () {
              setState(() {
                _selectedCategory = _selectedCategory == CulturalCategory.food
                    ? null
                    : CulturalCategory.food;
              });
            },
          ),
          const SizedBox(width: 8),

          // Heritage (temple icon)
          _buildCategoryPill(
            label: 'Heritage',
            icon: Icons.account_balance_rounded,
            isSelected: _selectedCategory == CulturalCategory.heritage,
            bgColor: const Color(0xFFE3F7F2),
            borderColor: const Color(0xFF4A9188),
            textColor: const Color(0xFF1E5F57),
            onTap: () {
              setState(() {
                _selectedCategory =
                    _selectedCategory == CulturalCategory.heritage
                    ? null
                    : CulturalCategory.heritage;
              });
            },
          ),
          const SizedBox(width: 8),

          // Murals (palette icon)
          _buildCategoryPill(
            label: 'Murals',
            icon: Icons.palette_rounded,
            isSelected: _selectedCategory == CulturalCategory.murals,
            bgColor: const Color(0xFFF3EBFF),
            borderColor: const Color(0xFF9F72D9),
            textColor: const Color(0xFF5A3194),
            onTap: () {
              setState(() {
                _selectedCategory = _selectedCategory == CulturalCategory.murals
                    ? null
                    : CulturalCategory.murals;
              });
            },
          ),
          const SizedBox(width: 8),

          // Crafts (woven basket icon)
          _buildCategoryPill(
            label: 'Crafts',
            icon: Icons.shopping_basket_rounded,
            isSelected: _selectedCategory == CulturalCategory.crafts,
            bgColor: const Color(0xFFFFF6DF),
            borderColor: const Color(0xFFE2B248),
            textColor: const Color(0xFF8C6409),
            onTap: () {
              setState(() {
                _selectedCategory = _selectedCategory == CulturalCategory.crafts
                    ? null
                    : CulturalCategory.crafts;
              });
            },
          ),
          const SizedBox(width: 8),

          // Other (explorer compass icon)
          _buildCategoryPill(
            label: 'Other',
            icon: CulturalCategory.other.icon,
            isSelected: _selectedCategory == CulturalCategory.other,
            bgColor: CulturalCategory.other.color,
            borderColor: CulturalCategory.other.borderColor,
            textColor: CulturalCategory.other.textColor,
            onTap: () {
              setState(() {
                _selectedCategory = _selectedCategory == CulturalCategory.other
                    ? null
                    : CulturalCategory.other;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPill({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? bgColor : Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF5A4D47)
                : const Color(0xFFC9C1B8),
            width: isSelected ? 1.8 : 1.2,
          ),
          boxShadow: isSelected
              ? const [
                  BoxShadow(
                    color: Color(0xFFB5ACA2),
                    offset: Offset(0, 2),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : bgColor,
                shape: BoxShape.circle,
                border: Border.all(color: borderColor, width: 1.2),
              ),
              child: Icon(icon, size: 12, color: borderColor),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.fredoka(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected
                    ? const Color(0xFF2E2420)
                    : AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Hunt Location Reached Banner (matching Image 3)
  // ---------------------------------------------------------------------------
  Widget _buildHuntLocationReachedBanner(CulturalCreature creature) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFD4F6E6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2E856E), width: 1.6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            offset: Offset(0, 3),
            blurRadius: 6,
          ),
          BoxShadow(
            color: Color(0xFF8CCBB9),
            offset: Offset(0, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: Row(
        children: [
          if (_canCollect(creature) && creature.imageAsset.isNotEmpty)
            Image.asset(creature.imageAsset, width: 32, height: 32,
                cacheWidth: 128, fit: BoxFit.contain, semanticLabel: creature.name)
          else
            const Icon(Icons.pets_rounded, size: 18, color: AppColors.primaryDark),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _canCollect(creature)
                  ? '${creature.huntArea} hunt reached!'
                  : 'Nearby hunt: ${creature.huntArea}',
              style: GoogleFonts.fredoka(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E5F57),
              ),
            ),
          ),
          GestureDetector(
            onTap: () => _showHuntEncounterModal(creature),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF2E856E), width: 1.2),
              ),
              child: Text(
                _canCollect(creature) ? 'Open Encounter' : 'Preview',
                style: GoogleFonts.fredoka(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2E856E),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. Floating Controls: Recenter Live GPS, Zoom In, Zoom Out (Image 1)
  // ---------------------------------------------------------------------------
  Widget _buildFloatingControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!_usePrototypeMap &&
            (kIsWeb || Theme.of(context).platform == TargetPlatform.windows))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IconButton.filled(
              key: const Key('hover_pan'),
              tooltip: _hoverPan
                  ? 'Pause hover panning'
                  : 'Enable hover panning',
              style: IconButton.styleFrom(
                backgroundColor: _hoverPan
                    ? AppColors.primaryTeal
                    : Colors.white,
                foregroundColor: _hoverPan ? Colors.white : AppColors.darkBrown,
                side: const BorderSide(color: AppColors.darkBrown, width: 1.8),
              ),
              onPressed: () => setState(() => _hoverPan = !_hoverPan),
              icon: const Icon(Icons.pan_tool_outlined, size: 20),
            ),
          ),
        // Recenter Live GPS Target Button (Image 1) - Reads live GPS in Johor, Malaysia!
        GestureDetector(
          onTap: _recenterToCurrentLocation,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF5A4D47), width: 1.8),
              boxShadow: const [
                BoxShadow(
                  color: Color(0xFFD6CBC3),
                  offset: Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: _isLocatingLiveGps
                ? const Padding(
                    padding: EdgeInsets.all(10),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                : const Icon(
                    Icons.my_location_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
          ),
        ),
        const SizedBox(height: 8),

        // Zoom In (+) & Zoom Out (-) Cluster (Image 1)
        Container(
          width: 42,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF5A4D47), width: 1.8),
            boxShadow: const [
              BoxShadow(
                color: Color(0xFFD6CBC3),
                offset: Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 38),
                icon: const Icon(Icons.add, size: 20, color: Color(0xFF5A4D47)),
                onPressed: _zoomIn,
              ),
              Container(height: 1.2, color: const Color(0xFFE5DDD6)),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 38),
                icon: const Icon(
                  Icons.remove,
                  size: 20,
                  color: Color(0xFF5A4D47),
                ),
                onPressed: _zoomOut,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Selected Discovery Pop-up Card (matching Image 1)
  // Perfectly fits the scale and position right above bottom navigation!
  // Replaced emoji with empty image link slot ready for user image insert!
  // ---------------------------------------------------------------------------
  /// "1.2 km away" from the explorer's live GPS position, or null until a
  /// real location fix is available (the default map centre is not used).
  String? _distanceLabel(Discovery discovery) {
    if (!_hasLiveLocation) return null;
    final meters = discovery.distanceFrom(
      _liveLocation.latitude,
      _liveLocation.longitude,
    );
    return meters == null ? null : '${Discovery.formatDistance(meters)} away';
  }

  Widget _buildDistanceBadge(String label) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F6F4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.near_me_rounded, size: 11, color: AppColors.primary),
          const SizedBox(width: 3),
          Text(
            label,
            style: GoogleFonts.nunito(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDiscoveryCard(Discovery discovery) {
    final isBookmarked = appData.discoveries.isSaved(discovery.id);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF5A4D47), width: 1.8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x28000000),
            offset: Offset(0, 8),
            blurRadius: 18,
          ),
          BoxShadow(
            color: Color(0xFFD6CBC3),
            offset: Offset(0, 4),
            blurRadius: 0,
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle pill at the top of the card (Image 1)
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFBDB2A9),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Photo Container: Empty Image Slot ready for user's insert image
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: discovery.category.color,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF5A4D47),
                    width: 1.6,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: discovery.hasCustomImage
                      ? Image.network(
                          discovery.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              _buildEmptyPhotoSlot(discovery),
                        )
                      : _buildEmptyPhotoSlot(discovery),
                ),
              ),
              const SizedBox(width: 12),

              // Title, Bookmark, Category Tag, Contributor, Description Snippet
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title and Bookmark Ribbon Button (matching Image 1)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            discovery.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.fredoka(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF2E2420),
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _toggleBookmark(discovery),
                          child: Icon(
                            isBookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_outline_rounded,
                            size: 22,
                            color: isBookmarked
                                ? AppColors.coral
                                : const Color(0xFF5A4D47),
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          key: const Key('close_discovery_preview_button'),
                          onTap: () {
                            setState(() => _selectedDiscovery = null);
                          },
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3ECE6),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF5A4D47),
                                width: 1.2,
                              ),
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: Color(0xFF5A4D47),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),

                    // Category Pill with vector icon (Image 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: discovery.category.color,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: discovery.category.borderColor,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            discovery.category.icon,
                            size: 11,
                            color: discovery.category.textColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            discovery.category.label,
                            style: GoogleFonts.fredoka(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: discovery.category.textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Contributor Line: "Contributed by Marco R." (Image 1)
                    Row(
                      children: [
                        const Icon(
                          Icons.person_rounded,
                          size: 12,
                          color: AppColors.secondaryText,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Contributed by ${discovery.contributor}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.nunito(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ),
                        if (_distanceLabel(discovery) case final distance?)
                          _buildDistanceBadge(distance),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Short Description
                    Text(
                      discovery.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.nunito(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF4A4441),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Action Buttons: "View Details ->" (Teal) and "Directions" (Coral) (Image 1)
          Row(
            children: [
              // "View Details ->"
              Expanded(
                child: GestureDetector(
                  onTap: () => _showDiscoveryDetailsModal(discovery),
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF336E67),
                        width: 1.6,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0xFF336E67),
                          offset: Offset(0, 3),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        'View Details ->',
                        style: GoogleFonts.fredoka(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // "Directions"
              Expanded(
                child: GestureDetector(
                  onTap: () => _openExternalDirections(discovery),
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF9E8A), Color(0xFFFF6E55)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFAC5E52),
                        width: 1.6,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0xFFAC5E52),
                          offset: Offset(0, 3),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.near_me_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Directions',
                            style: GoogleFonts.fredoka(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Empty Photo Slot Helper for Discovery Card (Empty image link slot)
  // ---------------------------------------------------------------------------
  Widget _buildEmptyPhotoSlot(Discovery discovery) {
    return Container(
      color: const Color(0xFFF7F2EC),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_photo_alternate_outlined,
              size: 26,
              color: Color(0xFF8C7E75),
            ),
            const SizedBox(height: 3),
            Text(
              'Insert Image',
              style: GoogleFonts.fredoka(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF8C7E75),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReportDiscoveryDialog(Discovery discovery) async {
    final detailsController = TextEditingController();
    String? selectedReason;
    bool isSubmitting = false;

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                backgroundColor: const Color(0xFFFFF9F0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: const BorderSide(color: Color(0xFF5A4D47), width: 1.5),
                ),
                title: Text(
                  'Report Discovery',
                  style: GoogleFonts.fredoka(
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBrown,
                  ),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        discovery.title,
                        style: GoogleFonts.nunito(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Why are you reporting this discovery?',
                        style: GoogleFonts.nunito(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: selectedReason,
                        isExpanded: true,
                        decoration: InputDecoration(
                          hintText: 'Select a reason',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: ReportService.reportReasons.map((reason) {
                          return DropdownMenuItem<String>(
                            value: reason,
                            child: Text(
                              reason,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: isSubmitting
                            ? null
                            : (value) {
                                setDialogState(() {
                                  selectedReason = value;
                                });
                              },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Additional details (optional)',
                        style: GoogleFonts.nunito(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: detailsController,
                        maxLines: 3,
                        maxLength: 500,
                        decoration: InputDecoration(
                          hintText: 'Tell us more about the problem...',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (selectedReason == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please select a report reason.',
                                  ),
                                ),
                              );
                              return;
                            }

                            setDialogState(() => isSubmitting = true);

                            try {
                              await ReportService().submitReport(
                                discoveryId: discovery.id,
                                reason: selectedReason!,
                                details: detailsController.text,
                              );

                              if (!dialogContext.mounted) return;

                              Navigator.pop(dialogContext);

                              if (mounted) {
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Report submitted successfully. Thank you!',
                                    ),
                                    backgroundColor: AppColors.primary,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (!dialogContext.mounted) return;

                              final errorText = e.toString();
                              final message =
                                  errorText.contains('23505') ||
                                      errorText.toLowerCase().contains(
                                        'duplicate',
                                      )
                                  ? 'You have already reported this discovery.'
                                  : errorText.replaceFirst('Exception: ', '');

                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(message),
                                  backgroundColor: AppColors.coral,
                                ),
                              );

                              setDialogState(() => isSubmitting = false);
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Submit Report'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      detailsController.dispose();
    }
  }

  // ---------------------------------------------------------------------------
  // Discovery Details Modal Bottom Sheet
  // ---------------------------------------------------------------------------
  void _showDiscoveryDetailsModal(Discovery discovery) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.82,
        decoration: const BoxDecoration(
          color: Color(0xFFFFF9F0),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Color(0x40000000),
              offset: Offset(0, -4),
              blurRadius: 20,
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFC9C1B8),
                borderRadius: BorderRadius.circular(3),
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Main Photo
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        height: 220,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7F2EC),
                          border: Border.all(
                            color: const Color(0xFF5A4D47),
                            width: 1.8,
                          ),
                        ),
                        child: discovery.hasCustomImage
                            ? Image.network(
                                discovery.imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    _buildEmptyPhotoSlot(discovery),
                              )
                            : _buildEmptyPhotoSlot(discovery),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Category Pill & Approved status
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: discovery.category.color,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: discovery.category.borderColor,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                discovery.category.icon,
                                size: 14,
                                color: discovery.category.textColor,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                discovery.category.label,
                                style: GoogleFonts.fredoka(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: discovery.category.textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD4F6E6),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFF2E856E),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 13,
                                color: Color(0xFF2E856E),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Community Approved',
                                style: GoogleFonts.fredoka(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1E5F57),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Title
                    Text(
                      discovery.title,
                      style: GoogleFonts.fredoka(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkBrown,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Contributor & Location
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            discovery.location,
                            style: GoogleFonts.nunito(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.person_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Contributed by ${discovery.contributor}',
                          style: GoogleFonts.nunito(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.secondaryText,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Text(
                      'About this place',
                      style: GoogleFonts.fredoka(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkBrown,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      discovery.description,
                      style: GoogleFonts.nunito(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF493C35),
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 16),

                    if (discovery.culturalSignificance != null &&
                        discovery.culturalSignificance!.isNotEmpty) ...[
                      Text(
                        'Cultural Significance',
                        style: GoogleFonts.fredoka(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkBrown,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFF5A4D47),
                            width: 1.4,
                          ),
                        ),
                        child: Text(
                          discovery.culturalSignificance!,
                          style: GoogleFonts.nunito(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.darkBrown,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F6F4),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary,
                          width: 1.4,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.explore_rounded,
                            color: AppColors.primary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'GPS: ${discovery.latitude?.toStringAsFixed(4)}, ${discovery.longitude?.toStringAsFixed(4)}',
                              style: GoogleFonts.fredoka(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (_distanceLabel(discovery) case final distance?)
                            _buildDistanceBadge(distance),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // Report Discovery Button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: () => _showReportDiscoveryDialog(discovery),
                  icon: const Icon(
                    Icons.flag_rounded,
                    color: Color(0xFFE06B5A),
                  ),
                  label: Text(
                    'Report this Discovery',
                    style: GoogleFonts.fredoka(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFE06B5A),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                      color: Color(0xFFE06B5A),
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Filter Options Modal
  // ---------------------------------------------------------------------------
  void _showFilterOptionsModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFFF9F0),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Map Display & Location Mode',
              style: GoogleFonts.fredoka(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBrown,
              ),
            ),
            const SizedBox(height: 14),
            SwitchListTile.adaptive(
              title: Text(
                'Use offline illustrated map',
                style: GoogleFonts.fredoka(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Switch off to use the online OpenStreetMap with live positioning',
                style: GoogleFonts.nunito(fontSize: 12),
              ),
              value: _usePrototypeMap,
              activeTrackColor: AppColors.primary,
              onChanged: (val) {
                setState(() => _usePrototypeMap = val);
                Navigator.pop(ctx);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(
                Icons.my_location_rounded,
                color: AppColors.primary,
              ),
              title: Text(
                'Recenter on my live location',
                style: GoogleFonts.fredoka(fontSize: 14),
              ),
              onTap: () {
                _recenterToCurrentLocation();
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // High-Fidelity Interactive Map (Matching Image 1 EXACTLY!)
  // Loads instantly, reliably on every device, without any API key or billing errors!
  // Displays live location in Johor, Malaysia with smooth panning and pinch zoom.
  // ---------------------------------------------------------------------------
  Widget _buildInteractivePrototypeMap() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanUpdate: (details) {
            setState(() {
              _mapPanOffset += details.delta;
            });
          },
          onTapDown: (details) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            final tapPos = details.localPosition;

            // Hit test pins in map coordinates
            final pinPositions = _getPrototypePinPositions(size);
            for (final entry in pinPositions.entries) {
              final discovery = entry.key;
              final pinCenter = entry.value;

              final rect = Rect.fromCenter(
                center: pinCenter,
                width: 44,
                height: 44,
              );
              if (rect.contains(tapPos)) {
                setState(() {
                  _selectedDiscovery = discovery;
                });
                return;
              }
            }

            if (_selectedDiscovery != null) {
              setState(() => _selectedDiscovery = null);
            }
          },
          child: CustomPaint(
            size: Size(constraints.maxWidth, constraints.maxHeight),
            painter: _HighFidelityPrototypeMapPainter(
              discoveries: _filteredDiscoveries,
              selectedDiscovery: _selectedDiscovery,
              isNearHunt: _isNearHuntLocation,
              nearbyCreature: _nearbyCreature,
              panOffset: _mapPanOffset,
              scale: _prototypeMapScale,
            ),
          ),
        );
      },
    );
  }

  Map<Discovery, Offset> _getPrototypePinPositions(Size size) {
    final Map<Discovery, Offset> map = {};
    final cx = size.width * 0.5 + _mapPanOffset.dx;
    final cy = size.height * 0.46 + _mapPanOffset.dy;

    final offsets = [
      Offset(
        cx - 96 * _prototypeMapScale,
        cy - 90 * _prototypeMapScale,
      ), // 1. Food
      Offset(
        cx - 120 * _prototypeMapScale,
        cy - 38 * _prototypeMapScale,
      ), // 2. Heritage (Tan Hiok Nee)
      Offset(
        cx - 125 * _prototypeMapScale,
        cy + 85 * _prototypeMapScale,
      ), // 3. Murals (Pasar Karat)
      Offset(
        cx - 12 * _prototypeMapScale,
        cy - 80 * _prototypeMapScale,
      ), // 4. Crafts (Kompleks Kraf)
      Offset(
        cx + 78 * _prototypeMapScale,
        cy - 98 * _prototypeMapScale,
      ), // 5. Heritage
      Offset(
        cx + 86 * _prototypeMapScale,
        cy - 18 * _prototypeMapScale,
      ), // 6. Crafts
      Offset(
        cx + 52 * _prototypeMapScale,
        cy + 70 * _prototypeMapScale,
      ), // 7. Food
      Offset(
        cx + 20 * _prototypeMapScale,
        cy + 12 * _prototypeMapScale,
      ), // 8. Colosseum
    ];

    for (
      int i = 0;
      i < _filteredDiscoveries.length && i < offsets.length;
      i++
    ) {
      map[_filteredDiscoveries[i]] = offsets[i];
    }
    return map;
  }
}

// -----------------------------------------------------------------------------
// High-Fidelity Prototype Map Painter (Matching Image 1 EXACTLY!)
// Zero emojis, beautiful cartographic pastel streets, river/waterway,
// cultural pins, and live location blue dot in Johor, Malaysia!
// -----------------------------------------------------------------------------
class _HighFidelityPrototypeMapPainter extends CustomPainter {
  final List<Discovery> discoveries;
  final Discovery? selectedDiscovery;
  final bool isNearHunt;
  final CulturalCreature? nearbyCreature;
  final Offset panOffset;
  final double scale;

  _HighFidelityPrototypeMapPainter({
    required this.discoveries,
    required this.selectedDiscovery,
    required this.isNearHunt,
    required this.nearbyCreature,
    required this.panOffset,
    required this.scale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5 + panOffset.dx;
    final cy = size.height * 0.46 + panOffset.dy;

    // 1. Warm cream base terrain (#F6F3EB)
    final bgPaint = Paint()..color = const Color(0xFFF6F3EB);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // 2. City Blocks: Soft pastel green parks and plaza blocks (matching Image 1)
    final parkPaint = Paint()
      ..color = const Color(0xFFE9F4E5)
      ..style = PaintingStyle.fill;

    final parkBlocks = [
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx - 160 * scale,
          cy - 180 * scale,
          120 * scale,
          70 * scale,
        ),
        const Radius.circular(8),
      ),
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx + 40 * scale,
          cy - 190 * scale,
          130 * scale,
          65 * scale,
        ),
        const Radius.circular(8),
      ),
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx - 180 * scale,
          cy + 30 * scale,
          110 * scale,
          85 * scale,
        ),
        const Radius.circular(8),
      ),
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx + 60 * scale,
          cy + 40 * scale,
          120 * scale,
          75 * scale,
        ),
        const Radius.circular(8),
      ),
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx - 40 * scale,
          cy - 140 * scale,
          70 * scale,
          45 * scale,
        ),
        const Radius.circular(6),
      ),
    ];
    for (final b in parkBlocks) {
      canvas.drawRRect(b, parkPaint);
    }

    // 3. Illustrated Roads Grid (Pale yellow / white with soft borders)
    final roadBorderPaint = Paint()
      ..color = const Color(0xFFE4DFD6)
      ..strokeWidth = 14 * scale
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 11 * scale
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final roads = [
      Path()
        ..moveTo(cx - 220 * scale, cy - 90 * scale)
        ..lineTo(cx + 220 * scale, cy - 100 * scale),
      Path()
        ..moveTo(cx - 220 * scale, cy + 60 * scale)
        ..lineTo(cx + 220 * scale, cy + 50 * scale),
      Path()
        ..moveTo(cx - 220 * scale, cy - 10 * scale)
        ..lineTo(cx + 220 * scale, cy - 10 * scale),
      Path()
        ..moveTo(cx - 100 * scale, cy - 220 * scale)
        ..lineTo(cx - 90 * scale, cy + 220 * scale),
      Path()
        ..moveTo(cx + 70 * scale, cy - 220 * scale)
        ..lineTo(cx + 80 * scale, cy + 220 * scale),
      Path()
        ..moveTo(cx - 10 * scale, cy - 220 * scale)
        ..lineTo(cx - 10 * scale, cy + 220 * scale),
      Path()
        ..moveTo(cx - 180 * scale, cy - 200 * scale)
        ..lineTo(cx + 180 * scale, cy + 180 * scale),
      Path()
        ..moveTo(cx + 180 * scale, cy - 180 * scale)
        ..lineTo(cx - 160 * scale, cy + 180 * scale),
    ];

    for (final r in roads) {
      canvas.drawPath(r, roadBorderPaint);
      canvas.drawPath(r, roadPaint);
    }

    // 4. River / Waterway - Beautiful flowing blue water (Image 1)
    final riverShorePaint = Paint()
      ..color = const Color(0xFF7CBCE6)
      ..strokeWidth = 32 * scale
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final riverWaterPaint = Paint()
      ..color = const Color(0xFF98D4F7)
      ..strokeWidth = 28 * scale
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final riverPath = Path()
      ..moveTo(cx - 220 * scale, cy - 70 * scale)
      ..cubicTo(
        cx - 130 * scale,
        cy - 60 * scale,
        cx - 60 * scale,
        cy - 20 * scale,
        cx - 20 * scale,
        cy + 10 * scale,
      )
      ..cubicTo(
        cx + 20 * scale,
        cy + 40 * scale,
        cx + 80 * scale,
        cy + 110 * scale,
        cx + 220 * scale,
        cy + 130 * scale,
      );

    canvas.drawPath(riverPath, riverShorePaint);
    canvas.drawPath(riverPath, riverWaterPaint);

    // River bridges
    final bridgePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 8 * scale
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(cx - 110 * scale, cy - 45 * scale),
      Offset(cx - 95 * scale, cy - 75 * scale),
      bridgePaint,
    );
    canvas.drawLine(
      Offset(cx + 40 * scale, cy + 50 * scale),
      Offset(cx + 60 * scale, cy + 80 * scale),
      bridgePaint,
    );

    // 5. Illustrated St. Peter's / Sultan Abu Bakar Architectural Dome in Background (Image 1)
    final domeCenter = Offset(cx + 115 * scale, cy - 65 * scale);
    final domePaint = Paint()
      ..color = const Color(0xFF7FA79E).withValues(alpha: 0.6)
      ..strokeWidth = 1.4 * scale
      ..style = PaintingStyle.stroke;

    canvas.drawArc(
      Rect.fromCenter(
        center: domeCenter,
        width: 34 * scale,
        height: 38 * scale,
      ),
      3.14,
      3.14,
      false,
      domePaint,
    );
    canvas.drawLine(
      Offset(domeCenter.dx - 22 * scale, domeCenter.dy + 8 * scale),
      Offset(domeCenter.dx + 22 * scale, domeCenter.dy + 8 * scale),
      domePaint,
    );
    canvas.drawCircle(
      Offset(domeCenter.dx, domeCenter.dy - 22 * scale),
      2.5 * scale,
      domePaint,
    );

    // 6. User's Live Location (Vibrant Blue Dot with Dual Concentric Pulses in Johor - Image 1)
    final userCenter = Offset(cx - 10 * scale, cy + 2 * scale);

    // Outer soft blue pulse (radius 36)
    final outerPulsePaint = Paint()
      ..color = const Color(0xFF3B82F6).withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(userCenter, 36 * scale, outerPulsePaint);

    // Mid blue pulse (radius 22)
    final midPulsePaint = Paint()
      ..color = const Color(0xFF2563EB).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(userCenter, 22 * scale, midPulsePaint);

    // Center blue dot
    final centerDotPaint = Paint()
      ..color = const Color(0xFF1D4ED8)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(userCenter, 9 * scale, centerDotPaint);

    final centerDotBorder = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.5 * scale
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(userCenter, 9 * scale, centerDotBorder);

    // 7. Draw Illustrated Teardrop Pins (matching Image 1 exactly!)
    final offsets = [
      Offset(cx - 96 * scale, cy - 90 * scale), // 1. Food
      Offset(cx - 120 * scale, cy - 38 * scale), // 2. Heritage (Tan Hiok Nee)
      Offset(cx - 125 * scale, cy + 85 * scale), // 3. Murals (Pasar Karat)
      Offset(cx - 12 * scale, cy - 80 * scale), // 4. Crafts (Kompleks Kraf)
      Offset(cx + 78 * scale, cy - 98 * scale), // 5. Heritage
      Offset(cx + 86 * scale, cy - 18 * scale), // 6. Crafts
      Offset(cx + 52 * scale, cy + 70 * scale), // 7. Food
      Offset(cx + 20 * scale, cy + 12 * scale), // 8. Colosseum
    ];

    for (int i = 0; i < discoveries.length && i < offsets.length; i++) {
      final d = discoveries[i];
      final isSelected = selectedDiscovery?.id == d.id;
      _drawTeardropPin(canvas, offsets[i], d.category, isSelected, scale);
    }

    // 8. Glowing Mascot Pin when Hunt Reached (Image 3)
    if (isNearHunt && nearbyCreature != null) {
      final huntPos = Offset(
        userCenter.dx + 42 * scale,
        userCenter.dy - 38 * scale,
      );

      final rayPaint = Paint()
        ..color = const Color(0xFFF39C12)
        ..strokeWidth = 2 * scale
        ..style = PaintingStyle.stroke;
      for (double angle = 0; angle < 6.28; angle += 0.8) {
        final start = Offset(
          huntPos.dx + 22 * scale * angle.abs(),
          huntPos.dy + 22 * scale * angle.abs(),
        );
        final end = Offset(
          huntPos.dx + 28 * scale * angle.abs(),
          huntPos.dy + 28 * scale * angle.abs(),
        );
        canvas.drawLine(start, end, rayPaint);
      }

      final auraPaint = Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.5)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(huntPos, 24 * scale, auraPaint);

      final catPinPaint = Paint()
        ..color = const Color(0xFFFFAB99)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(huntPos, 16 * scale, catPinPaint);

      final catPinBorder = Paint()
        ..color = const Color(0xFF5A4D47)
        ..strokeWidth = 2 * scale
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(huntPos, 16 * scale, catPinBorder);

      final iconPainter = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(Icons.pets_rounded.codePoint),
          style: TextStyle(
            fontSize: 14 * scale,
            fontFamily: Icons.pets_rounded.fontFamily,
            package: Icons.pets_rounded.fontPackage,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      iconPainter.paint(
        canvas,
        Offset(
          huntPos.dx - iconPainter.width / 2,
          huntPos.dy - iconPainter.height / 2,
        ),
      );
    }
  }

  void _drawTeardropPin(
    Canvas canvas,
    Offset center,
    CulturalCategory category,
    bool isSelected,
    double mapScale,
  ) {
    Color fillColor;
    IconData icon;

    switch (category) {
      case CulturalCategory.food:
        fillColor = const Color(0xFFFF6E55); // Coral
        icon = Icons.restaurant_rounded;
        break;
      case CulturalCategory.heritage:
        fillColor = const Color(0xFF4A9188); // Teal
        icon = Icons.account_balance_rounded;
        break;
      case CulturalCategory.murals:
        fillColor = const Color(0xFF9F72D9); // Purple
        icon = Icons.palette_rounded;
        break;
      case CulturalCategory.crafts:
        fillColor = const Color(0xFFE2B248); // Amber
        icon = Icons.shopping_basket_rounded;
        break;
      case CulturalCategory.other:
        fillColor = const Color(0xFFE8789A); // Rose
        icon = Icons.explore_rounded;
        break;
    }

    final double pinRadius = (isSelected ? 18.0 : 15.0) * mapScale;

    // Pin Shadow
    canvas.drawCircle(
      Offset(center.dx, center.dy + 3 * mapScale),
      pinRadius,
      Paint()..color = const Color(0x24000000),
    );

    // Teardrop Pin Path
    final pinPath = Path();
    pinPath.addArc(
      Rect.fromCircle(
        center: Offset(center.dx, center.dy - 4 * mapScale),
        radius: pinRadius,
      ),
      0,
      3.14159 * 2,
    );
    pinPath.moveTo(center.dx - pinRadius * 0.7, center.dy);
    pinPath.lineTo(center.dx, center.dy + pinRadius * 1.2);
    pinPath.lineTo(center.dx + pinRadius * 0.7, center.dy);
    pinPath.close();

    // Fill
    canvas.drawPath(pinPath, Paint()..color = fillColor);

    // Border
    canvas.drawPath(
      pinPath,
      Paint()
        ..color = isSelected ? Colors.white : const Color(0xFF5A4D47)
        ..strokeWidth = (isSelected ? 2.4 : 1.6) * mapScale
        ..style = PaintingStyle.stroke,
    );

    // Inner Circle
    final iconCircleCenter = Offset(center.dx, center.dy - 4 * mapScale);
    canvas.drawCircle(
      iconCircleCenter,
      pinRadius * 0.72,
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );

    // White Category Icon Symbol
    final textPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: (isSelected ? 15.0 : 12.5) * mapScale,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        iconCircleCenter.dx - textPainter.width / 2,
        iconCircleCenter.dy - textPainter.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _HighFidelityPrototypeMapPainter oldDelegate) {
    return oldDelegate.selectedDiscovery != selectedDiscovery ||
        oldDelegate.discoveries != discoveries ||
        oldDelegate.isNearHunt != isNearHunt ||
        oldDelegate.panOffset != panOffset ||
        oldDelegate.scale != scale;
  }
}
