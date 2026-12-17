import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import '../../core/models/discovery_model.dart';
import '../../core/models/creature_model.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../viewmodels/app_data.dart';

class HomeScreen extends StatefulWidget {
  final Function(int)? onNavigateTab;
  final bool isNewUser;

  const HomeScreen({super.key, this.onNavigateTab, this.isNewUser = false});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with AppDataListener {
  final TextEditingController _searchController = TextEditingController();
  CulturalCategory? _selectedCategory;

  // Approved community discoveries and this user's Hunt collection,
  // loaded from Supabase and shared with the other tabs.
  List<Discovery> get _allDiscoveries => appData.discoveries.feed;
  List<CulturalCreature> get _creatures => appData.collection.creatures;

  @override
  void dispose() {
    _spotlightController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<Discovery> get _filteredDiscoveries {
    final query = _searchController.text.trim().toLowerCase();
    return _allDiscoveries.where((d) {
      final matchesCategory =
          _selectedCategory == null || d.category == _selectedCategory;
      final matchesSearch =
          query.isEmpty ||
          d.title.toLowerCase().contains(query) ||
          d.location.toLowerCase().contains(query) ||
          d.description.toLowerCase().contains(query);
      return matchesCategory && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final int collectedCount = _creatures.where((c) => c.isCollected).length;
    final int totalCreatures = _creatures.length;
    final user = AuthService().currentUser;
    final userName = _getDisplayName(user);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primaryTeal,
          onRefresh: appData.refresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.only(
              bottom: 100,
            ), // Space for floating bottom nav
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                _buildHeader(context),
                const SizedBox(height: 14),
                if (user != null)
                  _buildGreetingCard(userName)
                else
                  _buildGuestGreeting(userName),
                const SizedBox(height: 16),
                _buildSearchBar(),
                const SizedBox(height: 18),
                _buildCategoryShortcuts(),
                const SizedBox(height: 18),
                _buildSpotlightSection(collectedCount, totalCreatures),
                const SizedBox(height: 24),
                _buildFeaturedSection(context),
                const SizedBox(height: 24),
                _buildRecentlyAddedSection(context),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Header Section
  // ---------------------------------------------------------------------------
  String _getDisplayName(User? user) {
    for (final key in ['username', 'full_name', 'name']) {
      final value = user?.userMetadata?[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }

    final emailName = user?.email?.split('@').first.trim();
    return emailName == null || emailName.isEmpty ? 'Explorer' : emailName;
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LoraGuide',
                  style: GoogleFonts.fredoka(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBrown,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Discover culture. Explore the world.',
                  style: GoogleFonts.nunito(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              GestureDetector(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Notifications: 2 new Sarawak cultural spots verified!',
                      ),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.lightMint,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primaryTeal,
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x15000000),
                        offset: Offset(0, 2),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(8),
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
                  if (widget.onNavigateTab != null) {
                    widget.onNavigateTab!(4); // Switch to Profile tab
                  }
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.darkBrown, width: 1.8),
                    color: AppColors.lavender,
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
        ],
      ),
    );
  }

  Widget _buildGreetingCard(String userName) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 150,
        decoration: BoxDecoration(
          image: const DecorationImage(
            image: AssetImage('assets/images/homepage_welcome.jpeg'),
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppColors.border, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40532D17),
              offset: Offset(0, 6),
              blurRadius: 12,
            ),
            BoxShadow(
              color: Color(0x38784C2B),
              offset: Offset(0, 3),
              blurRadius: 2,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0x00FFF7E8),
                      Color(0x33FFF7E8),
                      Color(0xD9FFF7E8),
                      Color(0xF2FFF7E8),
                    ],
                    stops: [0.23, 0.31, 0.41, 1],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.64,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.isNewUser ? 'Hello,' : 'Welcome back,',
                        style: GoogleFonts.fredoka(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkBrown,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.fredoka(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Discover culture. Explore the world.',
                        maxLines: 2,
                        style: GoogleFonts.nunito(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF563F34),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuestGreeting(String userName) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        'Hello, $userName',
        style: GoogleFonts.fredoka(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.darkBrown,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Search Bar
  // ---------------------------------------------------------------------------
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.primaryTeal, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFFE4DAD0),
              offset: Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              color: AppColors.primaryTeal,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: GoogleFonts.nunito(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkBrown,
                ),
                decoration: InputDecoration(
                  hintText: 'Search hidden gems, food, murals...',
                  hintStyle: GoogleFonts.nunito(
                    color: AppColors.secondaryText,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
            if (_searchController.text.isNotEmpty)
              GestureDetector(
                onTap: () {
                  setState(() {
                    _searchController.clear();
                  });
                },
                child: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.secondaryText,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Category Shortcuts
  // ---------------------------------------------------------------------------
  Widget _buildCategoryShortcuts() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Explore categories',
                style: GoogleFonts.fredoka(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkBrown,
                ),
              ),
              if (_selectedCategory != null)
                GestureDetector(
                  onTap: () => setState(() => _selectedCategory = null),
                  child: Text(
                    'Clear Filter',
                    style: GoogleFonts.nunito(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryTeal,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: CulturalCategory.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final category = CulturalCategory.values[index];
                final isSelected = _selectedCategory == category;
                final imagePath = _categoryImagePath(category);
                return SizedBox(
                  width: 82,
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedCategory = isSelected ? null : category;
                      });
                    },
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 78,
                          width: 82,
                          decoration: BoxDecoration(
                            color: category.color,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primaryTeal
                                  : category.borderColor,
                              width: isSelected ? 2.2 : 1.3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: isSelected
                                    ? AppColors.primaryTeal
                                    : AppColors.cardShadow.withValues(
                                        alpha: 0.7,
                                      ),
                                offset: const Offset(0, 3),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          child: imagePath == null
                              ? const SizedBox.expand()
                              : Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Image.asset(
                                    imagePath,
                                    fit: BoxFit.contain,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          category.label,
                          style: GoogleFonts.fredoka(
                            fontSize: 13.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? AppColors.primaryTeal
                                : AppColors.darkBrown,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String? _categoryImagePath(CulturalCategory category) {
    switch (category) {
      case CulturalCategory.food:
        return 'assets/images/food_icon.png';
      case CulturalCategory.heritage:
        return 'assets/images/heritage_icon.png';
      case CulturalCategory.murals:
        return 'assets/images/artwork_icon.png';
      case CulturalCategory.crafts:
        return 'assets/images/craft_icon.png';
      case CulturalCategory.other:
        return null;
    }
  }

  // ---------------------------------------------------------------------------
  // 4. Destination Spotlight & Journey Cards
  // ---------------------------------------------------------------------------
  // Each slide: English name, name in the local script, a region label,
  // a short tagline, and how to crop the illustration (some have white
  // margins baked in, so they are zoomed slightly).
  static const _spotlights = [
    (
      label: 'Italy',
      native: 'Italia',
      region: 'Southern Europe',
      tagline: 'Piazzas · Frescoes · Old bridges',
      asset: 'italy',
      scale: 1.02,
      align: Alignment.center,
    ),
    (
      label: 'Japan',
      native: '日本',
      region: 'East Asia',
      tagline: 'Temples · Sakura · Mount Fuji',
      asset: 'japan',
      scale: 1.04,
      align: Alignment(0, -0.48),
    ),
    (
      label: 'Morocco',
      native: 'المغرب',
      region: 'North Africa',
      tagline: 'Zellige · Riads · Medina gates',
      asset: 'morocco',
      scale: 1.16,
      align: Alignment.center,
    ),
    (
      label: 'Great Wall',
      native: '长城',
      region: 'China',
      tagline: 'Watchtowers · Lanterns · Ramparts',
      asset: 'great_wall_china',
      scale: 1.14,
      align: Alignment.center,
    ),
  ];
  final _spotlightController = PageController();
  int _spotlightIndex = 0;

  // The spotlight block reads like a travel journal: a serif display face
  // for names and titles, and small, spaced-out mono capitals for labels.
  static const Color _ink = Color(0xFF2B211C);
  static const List<Shadow> _softTextShadow = [
    Shadow(color: Color(0x73000000), blurRadius: 10, offset: Offset(0, 1)),
  ];

  static TextStyle _display(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w600,
  }) => GoogleFonts.playfairDisplay(
    fontSize: size,
    height: 1.05,
    fontWeight: weight,
    color: color,
  );

  static TextStyle _label(double size, Color color) => GoogleFonts.ibmPlexMono(
    fontSize: size,
    height: 1.1,
    fontWeight: FontWeight.w500,
    letterSpacing: size * 0.18,
    color: color,
  );

  /// White-framed, softly shadowed card shared by the banner and the
  /// journey cards below it.
  BoxDecoration _postcard({Color? color, Gradient? gradient}) => BoxDecoration(
    color: color,
    gradient: gradient,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: Colors.white, width: 2),
    boxShadow: const [
      BoxShadow(color: Color(0x2E5A4033), blurRadius: 14, offset: Offset(0, 6)),
    ],
  );

  Widget _buildSpotlightSection(int count, int total) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: AspectRatio(
            aspectRatio: 470 / 304,
            child: FittedBox(
              child: SizedBox(
                width: 470,
                height: 304,
                child: Column(
                  children: [
                    _buildSpotlightBanner(),
                    const SizedBox(height: 10),
                    _buildCulturalHuntTeaser(count, total),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 78,
                      child: Row(
                        children: [
                          Expanded(child: _buildQuickActionCard(hunt: false)),
                          const SizedBox(width: 10),
                          Expanded(child: _buildQuickActionCard(hunt: true)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _selectSpotlight(int index) {
    _spotlightController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Widget _buildSpotlightBanner() {
    return Container(
      height: 148,
      clipBehavior: Clip.antiAlias,
      decoration: _postcard(color: const Color(0xFFF3E9DC)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _spotlightController,
            itemCount: _spotlights.length,
            onPageChanged: (index) => setState(() => _spotlightIndex = index),
            itemBuilder: (context, index) {
              final spot = _spotlights[index];
              return GestureDetector(
                onTap: () => _selectSpotlight((index + 1) % _spotlights.length),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Transform.scale(
                      scale: spot.scale,
                      child: Image.asset(
                        'assets/spotlight/${spot.asset}_spotlight.png',
                        fit: BoxFit.cover,
                        alignment: spot.align,
                      ),
                    ),
                    // Dark wash towards the bottom left so the white type
                    // stays readable on the bright watercolours.
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            Color(0x00160E09),
                            Color(0x12160E09),
                            Color(0x8C160E09),
                            Color(0xD1160E09),
                          ],
                          stops: [0, 0.38, 0.72, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      top: 13,
                      child: _glassTag(spot.region.toUpperCase()),
                    ),
                    Positioned(
                      left: 20,
                      right: 110,
                      bottom: 18,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: Text(
                                  spot.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _display(
                                    34,
                                    Colors.white,
                                  ).copyWith(shadows: _softTextShadow),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                spot.native,
                                style: _display(
                                  17,
                                  const Color(0xE6FFFFFF),
                                  weight: FontWeight.w400,
                                ).copyWith(shadows: _softTextShadow),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Text(
                            spot.tagline.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _label(
                              10.5,
                              const Color(0xEBFFFFFF),
                            ).copyWith(shadows: _softTextShadow),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          // Page indicator: the current slide is a longer white pill.
          Positioned(
            right: 12,
            bottom: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x8C160E09),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: const Color(0x66FFFFFF)),
              ),
              child: Row(
                children: List.generate(_spotlights.length, (index) {
                  final selected = index == _spotlightIndex;
                  return Semantics(
                    label: _spotlights[index].label,
                    button: true,
                    selected: selected,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _selectSpotlight(index),
                      child: SizedBox(
                        width: selected ? 30 : 16,
                        height: 22,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            width: selected ? 20 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: selected
                                  ? Colors.white
                                  : const Color(0xA6FFFFFF),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Small smoked-glass label, e.g. the region on the banner.
  Widget _glassTag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x4D160E09),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x80FFFFFF)),
      ),
      child: Text(text, style: _label(9.5, Colors.white)),
    );
  }

  /// Illustration in a white round frame (the art has a white background).
  Widget _medallion(String asset, double size, {double zoom = 1}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFF3E6D3), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: Transform.scale(
          scale: zoom,
          child: Image.asset(asset, fit: BoxFit.contain),
        ),
      ),
    );
  }

  Widget _buildCulturalHuntTeaser(int count, int total) {
    final progress = total == 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    return Semantics(
      button: true,
      label: 'Cultural Hunt Progress, $count of $total found',
      child: GestureDetector(
        onTap: () => widget.onNavigateTab?.call(3),
        child: Container(
          height: 58,
          padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
          decoration: _postcard(
            gradient: const LinearGradient(
              colors: [Color(0xFF243247), Color(0xFF1F5B57)],
            ),
          ),
          child: Row(
            children: [
              _medallion('assets/icons/hunt_icon.png', 40, zoom: 0.9),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR JOURNEY',
                      style: _label(9, const Color(0xFFF5C77E)),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            'Cultural Hunt Progress',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _display(16, Colors.white),
                          ),
                        ),
                        Text(
                          '$count / $total found',
                          style: _label(10, const Color(0xE6FFFFFF)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 6,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const ColoredBox(color: Color(0x33FFFFFF)),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: progress,
                                heightFactor: 1,
                                child: const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFFF5C77E),
                                        Color(0xFFF08A5D),
                                      ],
                                    ),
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
              ),
              const SizedBox(width: 10),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0x26FFFFFF),
                  border: Border.all(color: const Color(0x66FFFFFF)),
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionCard({required bool hunt}) {
    final title = hunt ? 'Begin Your Hunt' : 'Explore Map';
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        onTap: () => widget.onNavigateTab?.call(hunt ? 3 : 1),
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 6, 10, 6),
          decoration: _postcard(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: hunt
                  // Warm apricot, like the Morocco courtyard.
                  ? const [Color(0xFFFCE7CF), Color(0xFFF7D6CC)]
                  // Sky to sage, like the Italian riverside.
                  : const [Color(0xFFDCEEF6), Color(0xFFE3F1DE)],
            ),
          ),
          child: Row(
            children: [
              _medallion(
                hunt
                    ? 'assets/icons/begin_hunt.png'
                    : 'assets/icons/explore_map.png',
                56,
                zoom: hunt ? 1.12 : 1.3,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hunt ? 'ADVENTURE' : 'NEARBY',
                      style: _label(
                        9,
                        hunt
                            ? const Color(0xFFB0532C)
                            : const Color(0xFF2E7D73),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Text(title, style: _display(16, _ink)),
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: _ink,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hunt
                          ? 'Collect unique cultural treasures.'
                          : 'Find cultural spots around you.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.nunito(
                        fontSize: 11,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF5E514A),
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

  Widget _buildFeaturedSection(BuildContext context) {
    // Gems with photos first, then the rest.
    final gems =
        ([..._filteredDiscoveries]..sort(
              (a, b) => (b.hasCustomImage ? 1 : 0).compareTo(
                a.hasCustomImage ? 1 : 0,
              ),
            ))
            .take(4)
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                'Featured Hidden Gems',
                style: GoogleFonts.fredoka(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkBrown,
                ),
              ),
              const SizedBox(width: 6),
              const Text('✨', style: TextStyle(fontSize: 16)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (gems.isEmpty)
          _buildFeedPlaceholder()
        else
          SizedBox(
            height: 232,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: gems.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, index) {
                final gem = gems[index];
                return _buildDiscoveryCard(context, gem);
              },
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 7. Recently Added Discoveries
  // ---------------------------------------------------------------------------
  Widget _buildRecentlyAddedSection(BuildContext context) {
    // The feed is already sorted newest first.
    final recent = _filteredDiscoveries.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recently Added',
                style: GoogleFonts.fredoka(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkBrown,
                ),
              ),
              GestureDetector(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Showing all community discoveries'),
                    ),
                  );
                },
                child: Text(
                  'View All',
                  style: GoogleFonts.fredoka(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryTeal,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (recent.isEmpty)
          _buildFeedPlaceholder()
        else
          SizedBox(
            height: 232,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: recent.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, index) {
                final gem = recent[index];
                return _buildDiscoveryCard(context, gem);
              },
            ),
          ),
      ],
    );
  }

  /// Shown instead of a card row while loading, on error, or when there is
  /// nothing to show yet.
  Widget _buildFeedPlaceholder() {
    final discoveries = appData.discoveries;
    final bool filtering =
        _selectedCategory != null || _searchController.text.trim().isNotEmpty;

    final Widget content;
    if (discoveries.isLoading && discoveries.feed.isEmpty) {
      content = const Center(
        child: CircularProgressIndicator(color: AppColors.primaryTeal),
      );
    } else {
      final String message = discoveries.loadError != null
          ? discoveries.loadError!
          : filtering
          ? 'No gems match your search or filter.'
          : 'No hidden gems yet. Be the first to share one!';
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            discoveries.loadError != null
                ? Icons.cloud_off_rounded
                : Icons.travel_explore_rounded,
            size: 30,
            color: AppColors.primaryTeal,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.nunito(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: discoveries.loadError != null
                ? appData.refresh
                : filtering
                ? () => setState(() {
                    _selectedCategory = null;
                    _searchController.clear();
                  })
                : () => widget.onNavigateTab?.call(3),
            child: Text(
              discoveries.loadError != null
                  ? 'Try again'
                  : filtering
                  ? 'Clear search'
                  : 'Add a discovery',
              style: GoogleFonts.fredoka(
                fontWeight: FontWeight.w700,
                color: AppColors.primaryTeal,
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      height: 150,
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardOutline, width: 1.6),
      ),
      child: content,
    );
  }

  // Discovery Card component
  Widget _buildDiscoveryCard(BuildContext context, Discovery item) {
    return GestureDetector(
      onTap: () {
        _showDiscoveryDetailSheet(context, item);
      },
      child: Container(
        width: 175,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.cardOutline, width: 1.6),
          boxShadow: const [
            BoxShadow(
              color: AppColors.cardShadow,
              offset: Offset(0, 4),
              blurRadius: 0,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail / Cultural Photo Header
            Container(
              height: 104,
              width: double.infinity,
              decoration: BoxDecoration(
                color: item.category.color,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: item.hasCustomImage
                    ? Image.network(
                        item.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.expand(),
                      )
                    : const SizedBox.expand(),
              ),
            ),

            // Card Body
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.fredoka(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkBrown,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        size: 12,
                        color: AppColors.secondaryText,
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          item.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.nunito(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.secondaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Bottom Row: Approved tag + arrow
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.approvedBadgeBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.primaryTeal,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          'Approved',
                          style: GoogleFonts.nunito(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.approvedGreen,
                          ),
                        ),
                      ),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.cardOutline,
                            width: 1.2,
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          size: 13,
                          color: AppColors.darkBrown,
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

  void _showDiscoveryDetailSheet(BuildContext context, Discovery item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.cardOutline.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: item.category.color,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.cardOutline,
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        item.category.icon,
                        size: 26,
                        color: item.category.textColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: GoogleFonts.fredoka(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkBrown,
                          ),
                        ),
                        Text(
                          '${item.category.label} • ${item.location}',
                          style: GoogleFonts.nunito(
                            fontSize: 13,
                            color: AppColors.secondaryText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                item.description,
                style: GoogleFonts.nunito(
                  fontSize: 14,
                  color: AppColors.darkBrown,
                  height: 1.45,
                ),
              ),
              if (item.culturalSignificance != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.lightMint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primaryTeal,
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text('💡', style: TextStyle(fontSize: 18)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.culturalSignificance!,
                          style: GoogleFonts.nunito(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkBrown,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }
}
