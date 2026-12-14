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
  // 4. Cultural Spotlight Banner
  // ---------------------------------------------------------------------------
  static const _spotlights = [
    (label: 'Italy', asset: 'italy'),
    (label: 'Japan', asset: 'japan'),
    (label: 'Morocco', asset: 'morocco'),
    (label: 'Great Wall of China', asset: 'great_wall_china'),
  ];
  final _spotlightController = PageController();
  int _spotlightIndex = 0;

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
                    const SizedBox(height: 12),
                    _buildCulturalHuntTeaser(count, total),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _buildQuickActionCard(hunt: false)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildQuickActionCard(hunt: true)),
                      ],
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

  BoxDecoration _panel(Color tint, Color border, double radius) =>
      BoxDecoration(
        gradient: LinearGradient(colors: [tint, const Color(0xFFFFFBF5), tint]),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 4,
            offset: Offset(0, 3),
          ),
        ],
      );

  void _selectSpotlight(int index) {
    _spotlightController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Widget _buildSpotlightBanner() {
    return Container(
      height: 138,
      clipBehavior: Clip.antiAlias,
      decoration: _panel(const Color(0xFFFFF6E5), Colors.white, 26),
      padding: const EdgeInsets.all(2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _spotlightController,
              itemCount: _spotlights.length,
              onPageChanged: (index) => setState(() => _spotlightIndex = index),
              itemBuilder: (context, index) => GestureDetector(
                onTap: () => _selectSpotlight((index + 1) % _spotlights.length),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Transform.scale(
                      scale: index == 2 ? 1.16 : 1.04,
                      child: Image.asset(
                        'assets/spotlight/${_spotlights[index].asset}_spotlight.png',
                        fit: BoxFit.cover,
                        alignment: index == 1
                            ? const Alignment(0, -0.48)
                            : Alignment.center,
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xAAFFF7E7),
                            Color(0xFFFFF7E7),
                            Color(0xF8FFF7E7),
                            Color(0x00FFF7E7),
                          ],
                          stops: [0, 0.12, 0.36, 0.58],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 36,
                      top: 14,
                      width: 174,
                      child: Transform.rotate(
                        angle: -0.065,
                        child: Column(
                          children: [
                            Text(
                              'Cultural\nSpotlight',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.fredoka(
                                fontSize: 29,
                                height: 0.94,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF683310),
                              ),
                            ),
                            const SizedBox(height: 7),
                            ClipPath(
                              clipper: const _RibbonClipper(),
                              child: Container(
                                width: 170,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xFF168961),
                                      Color(0xFF42B890),
                                      Color(0xFF168961),
                                    ],
                                  ),
                                ),
                                child: Text(
                                  _spotlights[index].label,
                                  style: GoogleFonts.nunito(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 184,
                      top: 12,
                      child: Icon(
                        Icons.auto_awesome,
                        size: 22,
                        color: Color(0xFFFFB300),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 74,
              bottom: 0,
              child: Row(
                children: List.generate(
                  _spotlights.length,
                  (index) => Semantics(
                    label: _spotlights[index].label,
                    button: true,
                    selected: index == _spotlightIndex,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _selectSpotlight(index),
                      child: SizedBox(
                        width: 24,
                        height: 26,
                        child: Center(
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: index == _spotlightIndex
                                  ? AppColors.primaryTeal
                                  : const Color(0xFFD8CFC2),
                            ),
                          ),
                        ),
                      ),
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

  Widget _buildCulturalHuntTeaser(int count, int total) {
    return GestureDetector(
      onTap: () => widget.onNavigateTab?.call(3),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: _panel(
          const Color(0xFFEEE1F7),
          const Color(0xFFB598D4),
          30,
        ),
        child: Row(
          children: [
            Transform.scale(
              scale: 1.25,
              child: Image.asset(
                'assets/icons/hunt_icon.png',
                width: 66,
                height: 46,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Cultural Hunt Progress',
                        style: GoogleFonts.fredoka(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkBrown,
                        ),
                      ),
                      Text(
                        '$count / $total Found',
                        style: GoogleFonts.nunito(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryTeal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : count / total,
                      minHeight: 9,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: const Color(0xFFE9E4EB),
                      color: const Color(0xFF32BE9B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Icon(Icons.chevron_right_rounded, color: AppColors.darkBrown),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionCard({required bool hunt}) {
    return GestureDetector(
      onTap: () => widget.onNavigateTab?.call(hunt ? 3 : 1),
      child: Container(
        height: 86,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: hunt
            ? _panel(const Color(0xFFFFF0CF), const Color(0xFFE4BF72), 21)
            : _panel(const Color(0xFFEBF6E6), const Color(0xFF98C995), 21),
        child: Row(
          children: [
            Transform.scale(
              scale: hunt ? 1.02 : 1.1,
              child: Image.asset(
                hunt
                    ? 'assets/icons/begin_hunt.png'
                    : 'assets/icons/explore_map.png',
                width: 78,
                height: 76,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      hunt ? 'Begin Your Hunt' : 'Explore Map',
                      style: GoogleFonts.fredoka(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: hunt
                            ? const Color(0xFF952E0E)
                            : AppColors.darkBrown,
                      ),
                    ),
                  ),
                  SizedBox(height: hunt ? 2 : 5),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            hunt
                                ? 'Collect unique\ncultural treasures.'
                                : 'Find cultural spots\naround you.',
                            style: GoogleFonts.nunito(
                              fontSize: 12,
                              height: 1.08,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.darkBrown),
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          size: 17,
                          color: AppColors.darkBrown,
                        ),
                      ),
                    ],
                  ),
                  if (hunt)
                    Center(
                      child: Container(
                        margin: const EdgeInsets.only(top: 3),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFF4BCBAB), AppColors.primaryTeal],
                          ),
                        ),
                        child: Text(
                          'Start →',
                          style: GoogleFonts.nunito(
                            fontSize: 12,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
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

class _RibbonClipper extends CustomClipper<Path> {
  const _RibbonClipper();
  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width - 6, size.height / 2)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..lineTo(6, size.height / 2)
    ..close();
  @override
  bool shouldReclip(_RibbonClipper oldClipper) => false;
}
