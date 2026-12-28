import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../settings_screen.dart';

import '../../core/models/discovery_model.dart';
import '../../core/models/progress_model.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  final Function(int)? onNavigateTab;

  const ProfileScreen({super.key, this.onNavigateTab});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  bool _isGirlAvatar = true;
  String _username = '';
  bool _isSavingProfile = false;

  // User cultural place contributions (clearly marked placeholder data for demo)
  final List<Map<String, dynamic>> _mySubmissions = [
    {
      'title': 'Colosseum Ancient Arch',
      'category': CulturalCategory.heritage,
      'location': 'Piazza del Colosseo, Rome',
      'status': 'Approved',
      'xp': '+50 XP',
      'date': 'Yesterday',
    },
    {
      'title': 'Ah Huat Clay-Oven Kompia',
      'category': CulturalCategory.food,
      'location': 'Market Road, Sibu',
      'status': 'Approved',
      'xp': '+50 XP',
      'date': '3 days ago',
    },
    {
      'title': 'Shoreditch Brick Lane Murals',
      'category': CulturalCategory.murals,
      'location': 'Brick Lane, London',
      'status': 'Pending Review',
      'xp': 'Pending',
      'date': 'Just now',
    },
  ];

  // Contributor Badges
  final List<Map<String, dynamic>> _badges = [
    {
      'name': 'Heritage Scout',
      'icon': Icons.account_balance_rounded,
      'category': 'Heritage',
      'status': 'Unlocked',
      'desc': 'Discovered 3 historical landmarks in Sarawak.',
      'bg': Color(0xFFD4F6E6),
      'border': Color(0xFF2E856E),
    },
    {
      'name': 'Street Foodie',
      'icon': Icons.restaurant_rounded,
      'category': 'Food',
      'status': 'Unlocked',
      'desc': 'Explored 3 traditional Sarawak food spots.',
      'bg': Color(0xFFD8F2FF),
      'border': Color(0xFF78B9CB),
    },
    {
      'name': 'Mural Hunter',
      'icon': Icons.palette_rounded,
      'category': 'Murals',
      'status': 'Unlocked',
      'desc': 'Cataloged 2 vibrant community street murals.',
      'bg': Color(0xFFFFE0ED),
      'border': Color(0xFFD98BA8),
    },
    {
      'name': 'Craft Apprentice',
      'icon': Icons.shopping_basket_rounded,
      'category': 'Crafts',
      'status': 'In Progress (2/3)',
      'desc': 'Visit 3 indigenous craft and weaving workshops.',
      'bg': Color(0xFFFFF0D1),
      'border': Color(0xFFE2C46E),
    },
    {
      'name': 'Master Curator',
      'icon': Icons.workspace_premium_rounded,
      'category': 'Curator',
      'status': 'Locked',
      'desc': 'Submit 5 community-approved cultural gems.',
      'bg': Color(0xFFF3ECE0),
      'border': Color(0xFFB5ACA2),
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _authService.currentUser;
    if (user == null) return;

    final metadata = user.userMetadata ?? const <String, dynamic>{};
    if (mounted) {
      setState(() {
        _username =
            (metadata['username'] as String?) ??
            (user.email ?? 'explorer').split('@').first;
        _isGirlAvatar = metadata['avatar_key'] != 'boy';
      });
    }

    try {
      final profile = await _authService.getProfile();
      if (!mounted || profile == null) return;
      setState(() {
        _username = (profile['username'] as String?) ?? _username;
        _isGirlAvatar = profile['avatar_key'] != 'boy';
      });
    } catch (error) {
      debugPrint('Profile load note: $error');
    }
  }

  Future<void> _showEditProfileDialog() async {
    final controller = TextEditingController(text: _username);
    final formKey = GlobalKey<FormState>();
    var selectedAvatar = _isGirlAvatar;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: AppColors.darkBrown, width: 1.8),
          ),
          title: Text(
            'Edit your profile',
            style: GoogleFonts.fredoka(
              fontWeight: FontWeight.w700,
              color: AppColors.darkBrown,
            ),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Explorer name',
                  style: GoogleFonts.nunito(
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBrown,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: controller,
                  maxLength: 20,
                  decoration: InputDecoration(
                    hintText: '3–20 letters, numbers, _ or .',
                    filled: true,
                    fillColor: Colors.white,
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (value) {
                    final name = value?.trim() ?? '';
                    if (!RegExp(r'^[A-Za-z0-9_.]{3,20}$').hasMatch(name)) {
                      return 'Use 3–20 letters, numbers, _ or .';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  'Choose an avatar',
                  style: GoogleFonts.nunito(
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBrown,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildAvatarChoice(
                      selected: selectedAvatar,
                      assetPath: 'assets/icons/girl_avatar.png',
                      label: 'Hana',
                      onTap: () => setDialogState(() => selectedAvatar = true),
                    ),
                    const SizedBox(width: 18),
                    _buildAvatarChoice(
                      selected: !selectedAvatar,
                      assetPath: 'assets/icons/boy_avatar.png',
                      label: 'Alex',
                      onTap: () => setDialogState(() => selectedAvatar = false),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: _isSavingProfile
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: _isSavingProfile
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => _isSavingProfile = true);
                      try {
                        await _authService.updateProfile(
                          username: controller.text.trim(),
                          avatarKey: selectedAvatar ? 'girl' : 'boy',
                        );
                        if (!mounted || !dialogContext.mounted) return;
                        setState(() {
                          _username = controller.text.trim();
                          _isGirlAvatar = selectedAvatar;
                          _isSavingProfile = false;
                        });
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Profile updated.')),
                        );
                      } catch (error) {
                        if (!mounted) return;
                        if (dialogContext.mounted) {
                          setDialogState(() => _isSavingProfile = false);
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Could not update profile: $error'),
                          ),
                        );
                      }
                    },
              child: _isSavingProfile
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Widget _buildAvatarChoice({
    required bool selected,
    required String assetPath,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? AppColors.primary : const Color(0xFFD6CBC3),
                width: selected ? 3 : 1.5,
              ),
            ),
            child: ClipOval(
              child: Image.asset(
                assetPath,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(Icons.person_rounded),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: GoogleFonts.nunito(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Future<void> _handleSignOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (e) {
      debugPrint('Supabase sign out note: $e');
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Logged out of LoraGuide. See you again, Explorer!'),
        backgroundColor: AppColors.primary,
        duration: Duration(seconds: 1),
      ),
    );

    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  void _showBadgeDetails(Map<String, dynamic> badge) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF9F0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF5A4D47), width: 2),
        ),
        title: Row(
          children: [
            Icon(badge['icon'] as IconData, size: 24, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              badge['name'] as String,
              style: GoogleFonts.fredoka(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBrown,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badge['bg'] as Color,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: badge['border'] as Color, width: 1.2),
              ),
              child: Text(
                'Status: ${badge['status']}',
                style: GoogleFonts.fredoka(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkBrown,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              badge['desc'] as String,
              style: GoogleFonts.nunito(
                fontSize: 13,
                height: 1.4,
                color: const Color(0xFF5A4D47),
              ),
            ),
          ],
        ),
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFF336E67), width: 1.8),
                ),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 8,
                ),
              ),
              child: Text(
                'Got it!',
                style: GoogleFonts.fredoka(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userEmail =
        appData.profile.profile?.email ?? 'Log in to save your progress';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: appData.refresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.only(bottom: 110),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),

                  // 1. Top Header with Settings & Log out
                  _buildHeader(),

                  const SizedBox(height: 16),

                  // 2. Profile Card with Avatar Toggle
                  _buildProfileCard(userEmail),

                  const SizedBox(height: 18),

                  // 3. Quick Stats Metric Cards (3 Cards Row)
                  _buildStatsRow(),

                  const SizedBox(height: 22),

                  // 4. Contributor Badges Section
                  _buildContributorBadgesSection(),

                  const SizedBox(height: 22),

                  // 5. My Contributions Feed (Tabs & List)
                  _buildContributionsSection(),

                  const SizedBox(height: 22),

                  // 6. Saved (bookmarked) gems
                  _buildSavedSection(),

                  const SizedBox(height: 22),

                  // 7. Logout Button (or Log In for guests)
                  _buildLogoutButton(),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Header Section
  // ---------------------------------------------------------------------------
  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Explorer Profile',
              style: GoogleFonts.fredoka(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBrown,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Your cultural journey, badges & discoveries.',
              style: GoogleFonts.nunito(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ),
        GestureDetector(
          onTap: _showEditProfileDialog,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.darkBrown, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Color(0xFFD6CBC3),
                  offset: Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: const Icon(
              Icons.edit_rounded,
              color: AppColors.darkBrown,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Profile Card with Avatar Switcher
  // ---------------------------------------------------------------------------
  Widget _buildProfileCard(String userEmail) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE8F8F5), Color(0xFFFFF9F0)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.darkBrown, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            offset: Offset(0, 5),
            blurRadius: 10,
          ),
          BoxShadow(
            color: Color(0xFFD6CBC3),
            offset: Offset(0, 4),
            blurRadius: 0,
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              // Avatar with click-to-switch indicator
              GestureDetector(
                onTap: _showEditProfileDialog,
                child: Stack(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primary,
                          width: 2.5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x22000000),
                            offset: Offset(0, 4),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: appData.profile.isSaving
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.primary,
                                ),
                              )
                            : (appData.profile.profile?.hasAvatar ?? false)
                            ? Image.network(
                                appData.profile.profile!.avatarUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.person,
                                  size: 40,
                                  color: AppColors.primary,
                                ),
                              )
                            : Image.asset(
                                'assets/icons/girl_avatar.png',
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.person,
                                  size: 40,
                                  color: AppColors.primary,
                                ),
                              ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.coral,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.photo_camera_rounded,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 14),

              // User Info & Rank
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${_username.isEmpty ? (_isGirlAvatar ? 'Hana' : 'Alex') : _username} Explorer',
                          style: GoogleFonts.fredoka(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkBrown,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text('🌿', style: TextStyle(fontSize: 14)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      userEmail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.nunito(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.secondaryText,
                      ),
                    ),
                    if ((appData.profile.profile?.bio ?? '').isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        appData.profile.profile!.bio!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.nunito(
                          fontSize: 12,
                          color: AppColors.darkBrown,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.darkBrown,
                          width: 1.2,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '⭐ ${_progress.rankTitle} • Lv. ${_progress.level}',
                          style: GoogleFonts.fredoka(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkBrown,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Level XP Progress
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Level ${_progress.level} Progression',
                    style: GoogleFonts.fredoka(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkBrown,
                    ),
                  ),
                  Text(
                    '${_progress.xpIntoLevel} / ${ExplorerProgress.xpPerLevel} XP '
                    '(${(_progress.levelProgress * 100).round()}%)',
                    style: GoogleFonts.fredoka(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.darkBrown, width: 1.4),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _progress.levelProgress,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF4A9188), Color(0xFF67B5AA)],
                        ),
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
  // 3. Stats Row
  // ---------------------------------------------------------------------------
  Widget _buildStatsRow() {
    return Row(
      children: [
        _buildStatCard(
          icon: Icons.bookmark_rounded,
          count: '${_progress.savedCount}',
          label: 'Saved',
          bg: const Color(0xFFD8F2FF),
          border: const Color(0xFF78B9CB),
        ),
        const SizedBox(width: 8),
        _buildStatCard(
          icon: Icons.pets_rounded,
          count: '${_progress.creaturesCollected}',
          label: 'Creatures',
          bg: const Color(0xFFFFE0ED),
          border: const Color(0xFFD98BA8),
        ),
        const SizedBox(width: 8),
        _buildStatCard(
          icon: Icons.edit_note_rounded,
          count: '${_progress.sharedCount}',
          label: 'Shared',
          bg: const Color(0xFFFFF0D1),
          border: const Color(0xFFE2C46E),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String count,
    required String label,
    required Color bg,
    required Color border,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: 1.6),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFFD6CBC3),
              offset: Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(height: 2),
            Text(
              count,
              style: GoogleFonts.fredoka(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBrown,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.nunito(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF5A4D47),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Contributor Badges Section
  // ---------------------------------------------------------------------------
  
String? _badgeImagePath(String name) {
  switch (name) {
    case 'Heritage Scout':
      return 'assets/images/heritage_icon.png';
    case 'Street Foodie':
      return 'assets/images/food_icon.png';
    case 'Mural Hunter':
      return 'assets/images/artwork_icon.png';
    case 'Craft Apprentice':
      return 'assets/images/craft_icon.png';
    default:
      return null;
  }
}


Widget _buildBadgeIcon(Map<String, dynamic> badge) {
  final name = badge['name'] as String;
  final imagePath = _badgeImagePath(name);

  if (imagePath != null) {
    return Image.asset(
      imagePath,
      width: 42,
      height: 42,
      fit: BoxFit.contain,
    );
  }

  return Icon(
    badge['icon'] as IconData,
    size: 36,
    color: badge['status'] == 'Unlocked'
        ? AppColors.primary
        : const Color(0xFF9E9E9E),
  );
}

  Widget _buildContributorBadgesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'Contributor Badges',
                  style: GoogleFonts.fredoka(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBrown,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.military_tech_rounded, size: 16),
              ],
            ),
            Text(
              '${_progress.unlockedBadgeCount} / ${_badges.length} Unlocked',
              style: GoogleFonts.fredoka(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 252,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _badges.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final badge = _badges[index];
              final isUnlocked = badge['status'] == 'Unlocked';
              final status = badge['status'] as String;
              final inProgress = status.startsWith('In');
              final match = RegExp(r'\((\d+)/(\d+)\)').firstMatch(status);
              final current = int.tryParse(match?.group(1) ?? '') ?? 0;
              final goal = int.tryParse(match?.group(2) ?? '') ?? 1;
              final progress = (current / goal).clamp(0.0, 1.0);
              final accent = isUnlocked
                  ? const Color(0xFFC79D43)
                  : inProgress
                      ? const Color(0xFF4C9AC5)
                      : const Color(0xFF9B9188);

              return GestureDetector(
                onTap: () => _showBadgeDetails(badge),
                child: Container(
                  width: 166,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isUnlocked
                        ? const Color(0xFFFFF8E8)
                        : inProgress
                            ? const Color(0xFFF7FBFD)
                            : const Color(0xFFFAF9F6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isUnlocked
                          ? const Color(0xFFD6BD7B)
                          : const Color(0xFFD8D3CB),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isUnlocked
                            ? const Color(0xFFD6CBC3)
                            : const Color(0xFFE5DDD5),
                        offset: const Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? const Color(0xFFFFE9B0)
                              : inProgress
                                  ? const Color(0xFFDDF1FC)
                                  : const Color(0xFFEAE7E2),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: accent.withValues(alpha: .4),
                          ),
                        ),
                        child: Text(
                          isUnlocked
                              ? '✦ COMPLETED'
                              : inProgress
                                  ? '◴ IN PROGRESS'
                                  : '♙ HAVEN’T EXPLORED',
                          style: GoogleFonts.nunito(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        width: 104,
                        height: 104,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isUnlocked
                              ? const Color(0xFFFFF0C8)
                              : Colors.white.withValues(alpha: .8),
                          border: Border.all(
                            color: accent.withValues(alpha: .38),
                            width: 3,
                          ),
                        ),
                        child: Opacity(
                          opacity: isUnlocked ? 1 : inProgress ? .9 : .56,
                          child: _buildBadgeIcon(badge),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        badge['name'] as String,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.fredoka(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isUnlocked
                              ? AppColors.darkBrown
                              : const Color(0xFF8A7E76),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isUnlocked
                            ? 'Unlocked ✓'
                            : inProgress
                            ? 'In Progress'
                            : 'Haven’t Explored',
                        style: GoogleFonts.nunito(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isUnlocked
                              ? const Color(0xFF2E856E)
                              : accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: const Color(0xFFE5E1DB),
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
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
    );
  }

  // ---------------------------------------------------------------------------
  // 5. My Contributions Section
  // ---------------------------------------------------------------------------
  Widget _buildContributionsSection() {
    final mine = appData.discoveries.mine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'My Cultural Contributions',
              style: GoogleFonts.fredoka(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBrown,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFD4F6E6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${mine.length} Shared',
                style: GoogleFonts.fredoka(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2E856E),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        if (mine.isEmpty)
          _buildEmptyCard(
            icon: Icons.add_location_alt_rounded,
            message: _isSignedIn
                ? 'You have not shared any gems yet.'
                : 'Log in to share cultural gems.',
            actionLabel: _isSignedIn ? 'Add a discovery' : 'Log In',
            onAction: _isSignedIn
                ? () => widget.onNavigateTab?.call(3)
                : () => Navigator.pushNamed(context, '/login'),
          ),

        // Submissions List (tap for Edit / Delete)
        ...mine.map((discovery) {
          final isApproved = discovery.isApproved;
          final isRejected = discovery.isRejected;
          final category = discovery.category;

          return GestureDetector(
            onTap: () => _showContributionActions(discovery),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.darkBrown, width: 1.6),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xFFD6CBC3),
                    offset: Offset(0, 3),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: category.color,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.darkBrown,
                        width: 1.4,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        category.icon,
                        size: 22,
                        color: category.textColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          discovery.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.fredoka(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkBrown,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${discovery.location} • '
                          '${_timeAgo(discovery.createdAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.nunito(
                            fontSize: 11.5,
                            color: AppColors.secondaryText,
                          ),
                        ),
                        if (isApproved)
                          Text(
                            '+${ExplorerProgress.xpPerApprovedDiscovery} XP',
                            style: GoogleFonts.fredoka(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: isApproved
                          ? const Color(0xFFD4F6E6)
                          : isRejected
                          ? const Color(0xFFFBE3DF)
                          : const Color(0xFFFFF0D1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isApproved
                            ? const Color(0xFF2E856E)
                            : isRejected
                            ? const Color(0xFFB4483A)
                            : const Color(0xFFE2C46E),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      isApproved
                          ? 'Approved ✓'
                          : isRejected
                          ? 'Rejected ✕'
                          : 'In Review ⏳',
                      style: GoogleFonts.fredoka(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isApproved
                            ? const Color(0xFF2E856E)
                            : isRejected
                            ? const Color(0xFFB4483A)
                            : const Color(0xFF7A6014),
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: AppColors.secondaryText,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Saved (bookmarked) gems
  // ---------------------------------------------------------------------------
  Widget _buildSavedSection() {
    final saved = appData.discoveries.saved;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Saved Gems',
              style: GoogleFonts.fredoka(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBrown,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.bookmark_rounded,
              size: 16,
              color: AppColors.coral,
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (saved.isEmpty)
          _buildEmptyCard(
            icon: Icons.bookmark_border_rounded,
            message: 'Tap the bookmark on a gem in the Map to save it here.',
            actionLabel: 'Open Map',
            onAction: () => widget.onNavigateTab?.call(1),
          ),
        ...saved.map(
          (discovery) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD6CBC3), width: 1.4),
            ),
            child: ListTile(
              dense: true,
              leading: Icon(
                discovery.category.icon,
                color: discovery.category.textColor,
              ),
              title: Text(
                discovery.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.fredoka(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                discovery.location,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.nunito(fontSize: 11.5),
              ),
              trailing: IconButton(
                tooltip: 'Remove bookmark',
                icon: const Icon(Icons.bookmark_remove_rounded),
                color: AppColors.coral,
                onPressed: () => appData.discoveries.toggleSaved(discovery),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyCard({
    required IconData icon,
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6CBC3), width: 1.5),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 26),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.nunito(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.secondaryText,
            ),
          ),
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel,
              style: GoogleFonts.fredoka(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 7. Logout Button
  // ---------------------------------------------------------------------------
  Widget _buildLogoutButton() {
    if (!_isSignedIn) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton.icon(
          onPressed: () => Navigator.pushNamed(context, '/login'),
          icon: const Icon(Icons.login_rounded),
          label: Text(
            'Log In or Sign Up',
            style: GoogleFonts.fredoka(fontWeight: FontWeight.w700),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      );
    }
    return GestureDetector(
      onTap: _handleSignOut,
      child: Container(
        width: double.infinity,
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFAC5E52), width: 1.8),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFFD6CBC3),
              offset: Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.logout_rounded,
              color: Color(0xFFAC5E52),
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              'Sign Out from LoraGuide',
              style: GoogleFonts.fredoka(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFAC5E52),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
