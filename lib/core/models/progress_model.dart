import 'package:flutter/material.dart';

import 'discovery_model.dart';

/// XP, level, rank and badges calculated from a user's real activity.
///
/// Pure calculation (no Supabase), so it is easy to test and always matches
/// the data on screen.
class ExplorerProgress {
  ExplorerProgress({
    required List<Discovery> myDiscoveries,
    required this.creaturesCollected,
    required this.savedCount,
  }) : approvedByCategory = {
         for (final c in CulturalCategory.values)
           c: myDiscoveries.where((d) => d.isApproved && d.category == c).length,
       },
       approvedCount = myDiscoveries.where((d) => d.isApproved).length,
       pendingCount = myDiscoveries.where((d) => !d.isApproved).length,
       sharedCount = myDiscoveries.length;

  static const int xpPerApprovedDiscovery = 50;
  static const int xpPerCreature = 20;
  static const int xpPerLevel = 200;

  final Map<CulturalCategory, int> approvedByCategory;
  final int approvedCount;
  final int pendingCount;
  final int sharedCount;
  final int creaturesCollected;
  final int savedCount;

  /// Only approved posts earn XP, so spam or rejected posts are not rewarded.
  int get totalXp =>
      approvedCount * xpPerApprovedDiscovery + creaturesCollected * xpPerCreature;

  int get level => totalXp ~/ xpPerLevel + 1;
  int get xpIntoLevel => totalXp % xpPerLevel;
  double get levelProgress => xpIntoLevel / xpPerLevel;

  String get rankTitle {
    switch (level) {
      case 1:
        return 'New Explorer';
      case 2:
        return 'Cultural Scout';
      case 3:
        return 'Heritage Ranger';
      case 4:
        return 'Culture Keeper';
      default:
        return 'Master Curator';
    }
  }

  /// Badges in the shape the Profile screen draws: name, icon, status,
  /// desc, bg, border.
  List<Map<String, dynamic>> get badges => [
    _badge(
      name: 'Heritage Scout',
      icon: Icons.account_balance_rounded,
      desc: 'Get 3 heritage places approved.',
      progress: approvedByCategory[CulturalCategory.heritage]!,
      goal: 3,
      bg: const Color(0xFFD4F6E6),
      border: const Color(0xFF2E856E),
    ),
    _badge(
      name: 'Street Foodie',
      icon: Icons.restaurant_rounded,
      desc: 'Get 3 food spots approved.',
      progress: approvedByCategory[CulturalCategory.food]!,
      goal: 3,
      bg: const Color(0xFFD8F2FF),
      border: const Color(0xFF78B9CB),
    ),
    _badge(
      name: 'Mural Hunter',
      icon: Icons.palette_rounded,
      desc: 'Get 2 community murals approved.',
      progress: approvedByCategory[CulturalCategory.murals]!,
      goal: 2,
      bg: const Color(0xFFFFE0ED),
      border: const Color(0xFFD98BA8),
    ),
    _badge(
      name: 'Craft Apprentice',
      icon: Icons.shopping_basket_rounded,
      desc: 'Get 3 craft workshops approved.',
      progress: approvedByCategory[CulturalCategory.crafts]!,
      goal: 3,
      bg: const Color(0xFFFFF0D1),
      border: const Color(0xFFE2C46E),
    ),
    _badge(
      name: 'Creature Collector',
      icon: Icons.pets_rounded,
      desc: 'Collect 5 cultural creatures in Hunt.',
      progress: creaturesCollected,
      goal: 5,
      bg: const Color(0xFFFFE0ED),
      border: const Color(0xFFD98BA8),
    ),
    _badge(
      name: 'Master Curator',
      icon: Icons.workspace_premium_rounded,
      desc: 'Get 5 cultural gems approved by the community.',
      progress: approvedCount,
      goal: 5,
      bg: const Color(0xFFF3ECE0),
      border: const Color(0xFFB5ACA2),
    ),
  ];

  int get unlockedBadgeCount =>
      badges.where((b) => b['status'] == 'Unlocked').length;

  static Map<String, dynamic> _badge({
    required String name,
    required IconData icon,
    required String desc,
    required int progress,
    required int goal,
    required Color bg,
    required Color border,
  }) {
    final String status;
    if (progress >= goal) {
      status = 'Unlocked';
    } else if (progress > 0) {
      status = 'In Progress ($progress/$goal)';
    } else {
      status = 'Locked';
    }
    return {
      'name': name,
      'icon': icon,
      'status': status,
      'desc': desc,
      'bg': bg,
      'border': border,
    };
  }
}
