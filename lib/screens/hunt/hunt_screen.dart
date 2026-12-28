import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../services/hunt_location.dart';
import '../../services/hunt_countries.dart';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/models/creature_model.dart';
import '../../core/theme/app_colors.dart';
import '../../viewmodels/app_data.dart';

class HuntScreen extends StatefulWidget {
  final Function(int)? onNavigateTab;

  final bool active;

  const HuntScreen({super.key, this.active = true, this.onNavigateTab});

  @override
  State<HuntScreen> createState() => _HuntScreenState();
}

class _HuntScreenState extends State<HuntScreen> with AppDataListener {
  // 0: Collected, 1: Locked, 2: All
  int _activeFilterIndex = 2;
  static const _automatic = 'auto';
  static const _world = 'world';
  String _choice = _automatic;
  String? _liveCountry;
  bool _checkedLocation = false;
  String? get _country => _choice == _automatic
      ? _liveCountry
      : _choice == _world
      ? null
      : _choice;
  final _countries =
      CulturalCreature.curatedGlobalCreatures
          .map((c) => c.country)
          .toSet()
          .toList()
        ..sort();

  Position? _fix;
  Timer? _timer;
  int _generation = 0;

  bool _revealed(CulturalCreature creature) =>
      creature.isCollected ||
      HuntLocation.nearest(_fix, appData.collection.isCollected)?.id ==
          creature.id;

  @override
  void initState() {
    super.initState();
    if (widget.active) _refreshHunt();
  }

  @override
  void didUpdateWidget(HuntScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    _generation++;
    _timer?.cancel();
    _timer = null;
    _fix = null;
    if (widget.active) {
      _choice = _automatic;
      _activeFilterIndex = 2;
      _checkedLocation = false;
      _liveCountry = null;
      _refreshHunt();
    }
  }

  Future<void> _refreshHunt() async {
    final generation = _generation;
    Position? fix;
    try {
      if (await Geolocator.isLocationServiceEnabled()) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied &&
            _timer == null &&
            mounted &&
            generation == _generation) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse) {
          fix = await HuntLocation.read();
        }
      }
    } catch (_) {
      // Keep the global catalogue available without GPS.
    }
    if (!mounted || generation != _generation) return;
    String? country;
    if (fix != null) {
      try {
        country = await HuntCountries.at(fix.latitude, fix.longitude);
      } catch (error) {
        debugPrint('Country lookup unavailable: $error');
      }
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _fix = fix;
      _checkedLocation = true;
      if (fix != null) _liveCountry = country;
    });
    _timer = Timer(const Duration(seconds: 15), _refreshHunt);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<CulturalCreature> get _creatures {
    if (_choice == _automatic && !_checkedLocation) return const [];
    return appData.collection.creatures
        .where((c) => _country == null || c.country == _country)
        .toList();
  }

  Widget _countryMenu() {
    final autoLabel = _liveCountry != null
        ? 'Current country: $_liveCountry'
        : !_checkedLocation
        ? 'Finding your country...'
        : _fix == null
        ? 'GPS unavailable - Worldwide'
        : 'No local hunts - Worldwide';
    return DropdownButtonFormField<String>(
      key: ValueKey(_choice),
      initialValue: _choice,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Hunt country',
        prefixIcon: Icon(Icons.public, color: AppColors.primaryDark),
        filled: true,
        fillColor: Colors.white,
      ),
      items: [
        DropdownMenuItem(
          value: _automatic,
          child: Text(autoLabel, overflow: TextOverflow.ellipsis),
        ),
        const DropdownMenuItem(value: _world, child: Text('All countries')),
        for (final country in _countries)
          DropdownMenuItem(value: country, child: Text(country)),
      ],
      onChanged: (value) => setState(() {
        _choice = value ?? _automatic;
        _activeFilterIndex = 2;
      }),
    );
  }

  bool get _isLoadingFromSupabase => appData.collection.isLoading;

  List<CulturalCreature> get _filteredCreatures {
    switch (_activeFilterIndex) {
      case 0:
        return _creatures.where((c) => c.isCollected).toList();
      case 1:
        return _creatures.where((c) => !c.isCollected).toList();
      default:
        return _creatures;
    }
  }

  @override
  Widget build(BuildContext context) {
    final collectedCount = _creatures.where((c) => c.isCollected).length;
    final totalCount = _creatures.length;
    final progressPercent = totalCount > 0 ? collectedCount / totalCount : 0.0;

    final featuredCreature = HuntLocation.preview(
      _fix,
      appData.collection.isCollected,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F0),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 110),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),

                // 1. Chibi Adventurer Illustrated Header (matching Image 2)
                _buildChibiExplorerHeader(),

                const SizedBox(height: 14),

                _countryMenu(),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Country data: Natural Earth and \u00a9 OpenStreetMap contributors',
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Collect by visiting a Hunt site or sharing an approved discovery with a matching title.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 12),
                if (_choice != _automatic || _checkedLocation) ...[
                  _buildTrophyProgressCard(
                    collectedCount,
                    totalCount,
                    progressPercent,
                  ),

                  const SizedBox(height: 14),

                  // 3. Filter Toggle: "Collected" (cat icon) vs "Locked" (lock icon) (Image 2)
                  _buildFilterToggle(collectedCount, totalCount),
                ],

                const SizedBox(height: 16),

                // 4. Featured Legendary Banner Card (Image 2)
                if (featuredCreature != null &&
                    (_country == null ||
                        featuredCreature.country == _country) &&
                    _activeFilterIndex != 0)
                  _buildLocalHuntCard(featuredCreature),

                const SizedBox(height: 18),

                // 5. 2-Column Grid of Collectible Cards (matching Image 2)
                if (_choice == _automatic && !_checkedLocation)
                  const Center(child: Text('Finding nearby hunts...'))
                else
                  _buildCreatureGrid(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Chibi Adventurer Illustrated Header (matching Image 2)
  // ---------------------------------------------------------------------------
  Widget _buildChibiExplorerHeader() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE8F8F5), Color(0xFFFFF9F0)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Two Chibi Adventurers (Boy with safari hat, Girl with camera)
              Container(
                width: 90,
                height: 80,
                decoration: BoxDecoration(
                  color: const Color(0xFFDFF7F2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF5A4D47),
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
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      left: 6,
                      child: Image.asset(
                        'assets/icons/boy_avatar.png',
                        width: 44,
                        height: 44,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.face,
                          size: 32,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 6,
                      child: Image.asset(
                        'assets/icons/girl_avatar.png',
                        width: 44,
                        height: 44,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.face_3,
                          size: 32,
                          color: AppColors.coral,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 14),

              // Title & Subtitle Badge (Image 2)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.explore_rounded,
                          color: AppColors.primary,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.flight_takeoff_rounded,
                          color: Color(0xFF5A4D47),
                          size: 14,
                        ),
                        const Spacer(),
                        const Text(
                          '✦',
                          style: TextStyle(
                            color: Color(0xFFF2C66D),
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Cultural Hunt',
                      style: GoogleFonts.fredoka(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF493C35),
                        shadows: const [
                          Shadow(
                            color: Color(0xFFD6CBC3),
                            offset: Offset(0, 2),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4A9188),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF336E67),
                          width: 1.2,
                        ),
                      ),
                      child: Text(
                        'Explore the world',
                        style: GoogleFonts.fredoka(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Landmarks illustrated icons banner (Image 2)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: const [
              Icon(
                Icons.account_balance_rounded,
                size: 20,
                color: Color(0xFF5A4D47),
              ),
              Icon(Icons.landscape_rounded, size: 20, color: Color(0xFF4A9188)),
              Icon(
                Icons.temple_buddhist_rounded,
                size: 20,
                color: Color(0xFFE2B248),
              ),
              Icon(Icons.apartment_rounded, size: 20, color: Color(0xFF9F72D9)),
              Icon(
                Icons.location_city_rounded,
                size: 20,
                color: Color(0xFFFF7A66),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Trophy Progress Card: "<collected> / <total> Collected"
  // ---------------------------------------------------------------------------
  Widget _buildTrophyProgressCard(
    int collectedCount,
    int totalCount,
    double progressPercent,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF5A4D47), width: 1.8),
        boxShadow: const [
          BoxShadow(
            color: Color(0xFFD6CBC3),
            offset: Offset(0, 4),
            blurRadius: 0,
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          Row(
            children: [
              // Gold Trophy Icon (Image 2)
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0D1),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFE2C46E),
                    width: 1.4,
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.emoji_events_rounded,
                    color: Color(0xFFD68910),
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // "<collected> / <total> Collected" text
              Expanded(
                child: Text(
                  '$collectedCount / $totalCount Collected',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.fredoka(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2E2420),
                  ),
                ),
              ),
              if (_isLoadingFromSupabase)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                )
              else
                const Text(
                  '✦',
                  style: TextStyle(color: Color(0xFFF2C66D), fontSize: 16),
                ),
            ],
          ),

          const SizedBox(height: 10),

          // Rounded Mint-Teal Progress Bar (Image 2)
          Container(
            width: double.infinity,
            height: 16,
            decoration: BoxDecoration(
              color: const Color(0xFFE8E2DC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF5A4D47), width: 1.4),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progressPercent.clamp(0.0, 1.0),
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF4A9188), Color(0xFF5ABEA8)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Filter Toggle: "Collected" (cat icon) vs "Locked" (matching Image 2)
  // ---------------------------------------------------------------------------
  Widget _buildFilterToggle(int collected, int total) {
    return SegmentedButton<int>(
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      style: SegmentedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        selectedBackgroundColor: AppColors.primaryDark,
        selectedForegroundColor: Colors.white,
        backgroundColor: Colors.white,
        foregroundColor: AppColors.darkBrown,
      ),
      segments: [
        ButtonSegment(value: 2, label: Text('All ($total)')),
        ButtonSegment(value: 0, label: Text('Collected ($collected)')),
        ButtonSegment(value: 1, label: Text('Locked (${total - collected})')),
      ],
      selected: {_activeFilterIndex},
      onSelectionChanged: (selection) =>
          setState(() => _activeFilterIndex = selection.single),
    );
  }

  // 4. Featured Legendary Banner Card (matching Image 2)
  // ---------------------------------------------------------------------------
  Widget _buildLocalHuntCard(CulturalCreature creature) {
    return GestureDetector(
      onTap: () => _showCreatureDossier(creature),
      child: Container(
        height: 140,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF2D6), Color(0xFFFFE3E8)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFF5A4D47), width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFFD6CBC3),
              offset: Offset(0, 4),
              blurRadius: 0,
            ),
          ],
        ),
        child: Stack(
          children: [
            // Background Sakura, Mount Fuji & Pagoda silhouette (Image 2)
            Positioned(
              right: 12,
              bottom: 8,
              child: Opacity(
                opacity: 0.85,
                child: Row(
                  children: const [
                    Icon(
                      Icons.landscape_rounded,
                      size: 48,
                      color: Color(0xFFB8D8D8),
                    ),
                    SizedBox(width: 8),
                    Icon(
                      Icons.temple_buddhist_rounded,
                      size: 48,
                      color: Color(0xFFD6A46A),
                    ),
                  ],
                ),
              ),
            ),

            // Crown + "Legendary" Badge
            Positioned(
              top: 10,
              right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFA569BD), Color(0xFF8E44AD)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF5A4D47),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Colors.white,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${creature.huntArea} - ${creature.rarity.label}',
                      style: GoogleFonts.fredoka(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Crown Icon on top left
            Positioned(
              top: 10,
              left: 14,
              child: const Icon(
                Icons.military_tech_rounded,
                color: Color(0xFFF39C12),
                size: 26,
              ),
            ),

            // Center Lucky Maneki Cat Character: Replaced emoji with empty image link slot!
            Positioned(
              left: 36,
              bottom: 12,
              child: Row(
                children: [
                  if (_revealed(creature))
                    _buildCreatureImageSlot(creature, size: 76)
                  else
                    _buildLockedSilhouette(creature),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        creature.name,
                        style: GoogleFonts.fredoka(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF2E2420),
                        ),
                      ),
                      Text(
                        '${creature.country} • ${creature.title}',
                        style: GoogleFonts.nunito(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF6B5E57),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF5A4D47),
                            width: 1.0,
                          ),
                        ),
                        child: Text(
                          'Tap to view sacred lore →',
                          style: GoogleFonts.fredoka(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF4A9188),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. 2-Column Grid of Collectible Cards (matching Image 2)
  // Replaced emoji places with empty image link slots ready for user image insert!
  // ---------------------------------------------------------------------------
  Widget _buildCreatureGrid() {
    final list = _filteredCreatures;

    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              const Icon(
                Icons.search_off_rounded,
                size: 40,
                color: AppColors.secondaryText,
              ),
              const SizedBox(height: 10),
              Text(
                'No creatures in this filter yet.',
                style: GoogleFonts.fredoka(
                  fontSize: 16,
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: list.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.78,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemBuilder: (context, index) {
        final creature = list[index];
        return _buildCreatureCard(creature);
      },
    );
  }

  // Collectible Card Item (matching Image 2: Cowboy, Bao Bao, Elephant, Owl, Locked)
  Widget _buildCreatureCard(CulturalCreature creature) {
    final isLocked = !creature.isCollected;
    final revealed = _revealed(creature);

    return GestureDetector(
      onTap: () => _showCreatureDossier(creature),
      child: Container(
        decoration: BoxDecoration(
          color: isLocked ? const Color(0xFFFFECEE) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFF5A4D47), width: 1.8),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFFD6CBC3),
              offset: Offset(0, 4),
              blurRadius: 0,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Background themed scenery based on creature origin
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isLocked
                          ? [const Color(0xFFFFEDEC), const Color(0xFFFFDFDF)]
                          : [const Color(0xFFEAF9F5), Colors.white],
                    ),
                  ),
                ),
              ),
            ),

            // Center character: the creature's art, or its dark silhouette
            // with a lock badge until it is collected.
            Positioned(
              top: 14,
              child: !revealed
                  ? _buildLockedSilhouette(creature, size: 76)
                  : _buildCreatureImageSlot(creature, size: 76),
            ),

            // Name and title; kept a mystery until the creature is found.
            Positioned(
              top: 96,
              left: 8,
              right: 8,
              child: Column(
                children: [
                  Text(
                    creature.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.fredoka(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkBrown,
                    ),
                  ),
                  Text(
                    revealed ? creature.title : creature.huntArea,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.nunito(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),

            // Country Ribbon Tag (Image 2: "USA", "China", "Thailand", "Greece", etc.)
            Positioned(
              bottom: 30,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isLocked
                        ? [const Color(0xFFF1948A), const Color(0xFFE74C3C)]
                        : [const Color(0xFFFF9E8A), const Color(0xFFFF6E55)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF5A4D47),
                    width: 1.2,
                  ),
                ),
                child: Text(
                  creature.country,
                  style: GoogleFonts.fredoka(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),

            // Rarity Badge (Image 2: "★ Rare", "★ Common", or Lock text)
            Positioned(
              bottom: 8,
              child: Text(
                isLocked
                    ? (revealed ? 'In range' : 'Locked')
                    : creature.rarity.badgeText,
                style: GoogleFonts.fredoka(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isLocked
                      ? const Color(0xFF8A6A64)
                      : (creature.rarity == CreatureRarity.rare
                            ? const Color(0xFFD68910)
                            : const Color(0xFF2980B9)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Empty Image Link Slot Helper (replaces emoji with empty image link slot)
  // User can easily insert real images later via creature.imageUrl or creature.imageAsset
  // ---------------------------------------------------------------------------
  Widget _buildCreatureImageSlot(
    CulturalCreature creature, {
    double size = 76,
  }) {
    if (creature.imageUrl.trim().isNotEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF5A4D47), width: 1.8),
          boxShadow: const [
            BoxShadow(
              color: Color(0x18000000),
              offset: Offset(0, 3),
              blurRadius: 6,
            ),
          ],
        ),
        child: ClipOval(
          child: Image.network(
            creature.imageUrl,
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _buildEmptyImagePlaceholder(size: size),
          ),
        ),
      );
    } else if (creature.imageAsset.trim().isNotEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF5A4D47), width: 1.8),
          boxShadow: const [
            BoxShadow(
              color: Color(0x18000000),
              offset: Offset(0, 3),
              blurRadius: 6,
            ),
          ],
        ),
        child: ClipOval(
          child: Image.asset(
            creature.imageAsset,
            cacheWidth: 300,
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _buildEmptyImagePlaceholder(size: size),
          ),
        ),
      );
    } else {
      return _buildEmptyImagePlaceholder(size: size);
    }
  }

  /// Undiscovered creature: its outline filled in dark brown, so explorers
  /// can guess what they are hunting for, with a small lock badge.
  Widget _buildLockedSilhouette(CulturalCreature creature, {double size = 76}) {
    final hasArt = creature.imageAsset.trim().isNotEmpty;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: const Color(0xFFEDE3D8),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF6B5852), width: 1.8),
            ),
            child: hasArt
                ? ClipOval(
                    child: ColorFiltered(
                      colorFilter: const ColorFilter.mode(
                        Color(0xFF6B5852),
                        BlendMode.srcIn,
                      ),
                      child: Image.asset(
                        creature.imageAsset,
                        cacheWidth: 300,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                    ),
                  )
                : null,
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: size * 0.34,
              height: size * 0.34,
              decoration: BoxDecoration(
                color: const Color(0xFF6B5852),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Icon(
                Icons.lock_rounded,
                size: size * 0.18,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyImagePlaceholder({double size = 76}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF5A4D47), width: 1.8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            offset: Offset(0, 3),
            blurRadius: 6,
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: size * 0.38,
            color: const Color(0xFF8C7E75),
          ),
          const SizedBox(height: 2),
          Text(
            'Insert Image',
            style: GoogleFonts.fredoka(
              fontSize: size * 0.12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF8C7E75),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Detailed Creature Dossier Sheet
  // ---------------------------------------------------------------------------
  void _showCreatureDossier(CulturalCreature creature) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Color(0xFFFFFDF8),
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
            // Handle bar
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
                  children: [
                    // Character Avatar: Replaced emoji with empty image link slot!
                    _revealed(creature)
                        ? _buildCreatureImageSlot(creature, size: 90)
                        : _buildLockedSilhouette(creature, size: 90),
                    const SizedBox(height: 12),

                    // Name & Country
                    Text(
                      creature.name,
                      style: GoogleFonts.fredoka(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2E2420),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${creature.country} • ${creature.title}',
                      style: GoogleFonts.nunito(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Rarity & Status Chips
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF0D1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFE2C46E),
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            creature.rarity.badgeText,
                            style: GoogleFonts.fredoka(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF7A540E),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: creature.isCollected
                                ? const Color(0xFFD4F6E6)
                                : const Color(0xFFFFECEE),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: creature.isCollected
                                  ? const Color(0xFF2E856E)
                                  : const Color(0xFFE74C3C),
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            creature.isCollected
                                ? '✓ Cataloged in Collection'
                                : _revealed(creature)
                                ? 'Collect on Map'
                                : 'Locked',
                            style: GoogleFonts.fredoka(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: creature.isCollected
                                  ? const Color(0xFF1E5F57)
                                  : const Color(0xFFB03A2E),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Cultural Origin Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF5A4D47),
                          width: 1.4,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.auto_awesome,
                                size: 16,
                                color: Color(0xFFD68910),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Cultural Folklore & Meaning',
                                style: GoogleFonts.fredoka(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkBrown,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            creature.lore,
                            style: GoogleFonts.nunito(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF493C35),
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Eligible Real-World Location
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F6F4),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.primary,
                          width: 1.4,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Eligible Real-World Location',
                                style: GoogleFonts.fredoka(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${creature.eligibleLocation}\nCollect within 50 m, or earn this icon through an approved post about ${creature.name}.',
                            style: GoogleFonts.nunito(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1E5F57),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'GPS: ${creature.latitude.toStringAsFixed(4)}, ${creature.longitude.toStringAsFixed(4)}',
                            style: GoogleFonts.fredoka(
                              fontSize: 11,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Jump to Map Button
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        widget.onNavigateTab?.call(1); // Jump to Map tab!
                      },
                      child: Container(
                        height: 46,
                        width: double.infinity,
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
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.map_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Explore on Cultural Map →',
                                style: GoogleFonts.fredoka(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
