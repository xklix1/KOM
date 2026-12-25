import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_rallies_panel.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/presentation/march_dispatch_screen.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ============================================================================
// Domain Models for Simplified Classic SLG Alliance Hub
// ============================================================================

class AllianceTechItem {
  const AllianceTechItem({
    required this.techKey,
    required this.nameAr,
    required this.nameEn,
    required this.level,
    required this.maxLevel,
    required this.currentXp,
    required this.xpRequired,
    required this.bonusPerLevel,
    required this.currentBonus,
    required this.nextBonus,
    required this.unitAr,
    required this.unitEn,
    required this.canUpgrade,
  });

  factory AllianceTechItem.fromJson(Map<String, dynamic> j) {
    return AllianceTechItem(
      techKey: (j['tech_key'] ?? '').toString(),
      nameAr: (j['name_ar'] ?? '').toString(),
      nameEn: (j['name_en'] ?? '').toString(),
      level: (j['level'] as num?)?.toInt() ?? 0,
      maxLevel: (j['max_level'] as num?)?.toInt() ?? 10,
      currentXp: (j['current_xp'] as num?)?.toInt() ?? 0,
      xpRequired: (j['xp_required'] as num?)?.toInt() ?? 500,
      bonusPerLevel: (j['bonus_per_level'] as num?)?.toInt() ?? 2,
      currentBonus: (j['current_bonus'] as num?)?.toInt() ?? 0,
      nextBonus: (j['next_bonus'] as num?)?.toInt() ?? 2,
      unitAr: (j['unit_ar'] ?? '%').toString(),
      unitEn: (j['unit_en'] ?? '%').toString(),
      canUpgrade: j['can_upgrade'] == true,
    );
  }

  final String techKey;
  final String nameAr;
  final String nameEn;
  final int level;
  final int maxLevel;
  final int currentXp;
  final int xpRequired;
  final int bonusPerLevel;
  final int currentBonus;
  final int nextBonus;
  final String unitAr;
  final String unitEn;
  final bool canUpgrade;

  bool get isMaxed => level >= maxLevel;
  bool get isXpFull => !isMaxed && xpRequired > 0 && currentXp >= xpRequired;
  double get progress =>
      isMaxed ? 1.0 : (xpRequired <= 0 ? 0.0 : (currentXp / xpRequired).clamp(0.0, 1.0));
}

class AllianceTerritoryItem {
  const AllianceTerritoryItem({
    required this.siteKey,
    required this.tileX,
    required this.tileY,
    required this.tileType,
    required this.nameAr,
    required this.nameEn,
    required this.buffAr,
    required this.buffEn,
    required this.status,
    required this.isControlledByUs,
    required this.isOccupiedByUs,
    this.rulerAllianceTag,
    this.rulerAllianceName,
    this.occupyingAllianceTag,
  });

  factory AllianceTerritoryItem.fromJson(Map<String, dynamic> j) {
    return AllianceTerritoryItem(
      siteKey: (j['site_key'] ?? '').toString(),
      tileX: (j['tile_x'] as num?)?.toInt() ?? 300,
      tileY: (j['tile_y'] as num?)?.toInt() ?? 300,
      tileType: (j['tile_type'] ?? 'regional_city').toString(),
      nameAr: (j['name_ar'] ?? '').toString(),
      nameEn: (j['name_en'] ?? '').toString(),
      buffAr: (j['buff_ar'] ?? '').toString(),
      buffEn: (j['buff_en'] ?? '').toString(),
      status: (j['status'] ?? 'peace').toString(),
      isControlledByUs: j['is_controlled_by_us'] == true,
      isOccupiedByUs: j['is_occupied_by_us'] == true,
      rulerAllianceTag: j['ruler_alliance_tag']?.toString(),
      rulerAllianceName: j['ruler_alliance_name']?.toString(),
      occupyingAllianceTag: j['occupying_alliance_tag']?.toString(),
    );
  }

  final String siteKey;
  final int tileX;
  final int tileY;
  final String tileType;
  final String nameAr;
  final String nameEn;
  final String buffAr;
  final String buffEn;
  final String status;
  final bool isControlledByUs;
  final bool isOccupiedByUs;
  final String? rulerAllianceTag;
  final String? rulerAllianceName;
  final String? occupyingAllianceTag;

  bool get isRoyalCapital => siteKey == 'royal_capital';
}

class AllyUnderAttackItem {
  const AllyUnderAttackItem({
    required this.marchId,
    required this.marchType,
    required this.attackerName,
    required this.defenderUserId,
    required this.defenderName,
    required this.targetX,
    required this.targetY,
    this.arrivesAt,
  });

  factory AllyUnderAttackItem.fromJson(Map<String, dynamic> j) {
    return AllyUnderAttackItem(
      marchId: (j['march_id'] ?? '').toString(),
      marchType: (j['march_type'] ?? 'attack').toString(),
      attackerName: (j['attacker_name'] ?? '').toString(),
      defenderUserId: (j['defender_user_id'] ?? '').toString(),
      defenderName: (j['defender_name'] ?? '').toString(),
      targetX: (j['target_x'] as num?)?.toInt() ?? 0,
      targetY: (j['target_y'] as num?)?.toInt() ?? 0,
      arrivesAt: j['arrives_at'] != null
          ? DateTime.tryParse(j['arrives_at'].toString())
          : null,
    );
  }

  final String marchId;
  final String marchType;
  final String attackerName;
  final String defenderUserId;
  final String defenderName;
  final int targetX;
  final int targetY;
  final DateTime? arrivesAt;
}

class AllianceShopItem {
  const AllianceShopItem({
    required this.itemKey,
    required this.costPoints,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
  });

  factory AllianceShopItem.fromJson(Map<String, dynamic> j) {
    return AllianceShopItem(
      itemKey: (j['item_key'] ?? '').toString(),
      costPoints: (j['cost_points'] as num?)?.toInt() ?? 1000,
      nameAr: (j['name_ar'] ?? '').toString(),
      nameEn: (j['name_en'] ?? '').toString(),
      descAr: (j['desc_ar'] ?? '').toString(),
      descEn: (j['desc_en'] ?? '').toString(),
    );
  }

  final String itemKey;
  final int costPoints;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
}

class AllianceHubExtraSnapshot {
  const AllianceHubExtraSnapshot({
    this.inAlliance = false,
    this.canUpgradeTech = false,
    this.contributionPoints = 0,
    this.dailyDonationsUsed = 0,
    this.dailyDonationsMax = 20,
    this.donationCost = 10000,
    this.donationXpReward = 100,
    this.donationPointsReward = 100,
    this.techs = const <AllianceTechItem>[],
    this.territories = const <AllianceTerritoryItem>[],
    this.alliesUnderAttack = const <AllyUnderAttackItem>[],
    this.shopItems = const <AllianceShopItem>[],
  });

  factory AllianceHubExtraSnapshot.fromJson(Map<String, dynamic> j) {
    final List<dynamic> rawTechs = (j['techs'] as List<dynamic>?) ?? const <dynamic>[];
    final List<dynamic> rawTerrs =
        (j['territories'] as List<dynamic>?) ?? const <dynamic>[];
    final List<dynamic> rawAttacks =
        (j['allies_under_attack'] as List<dynamic>?) ?? const <dynamic>[];
    final List<dynamic> rawShop =
        (j['shop_items'] as List<dynamic>?) ?? const <dynamic>[];

    return AllianceHubExtraSnapshot(
      inAlliance: j['in_alliance'] == true,
      canUpgradeTech: j['can_upgrade_tech'] == true,
      contributionPoints: (j['contribution_points'] as num?)?.toInt() ?? 0,
      dailyDonationsUsed: (j['daily_donations_used'] as num?)?.toInt() ?? 0,
      dailyDonationsMax: (j['daily_donations_max'] as num?)?.toInt() ?? 20,
      donationCost: (j['donation_cost'] as num?)?.toInt() ?? 10000,
      donationXpReward: (j['donation_xp_reward'] as num?)?.toInt() ?? 100,
      donationPointsReward: (j['donation_points_reward'] as num?)?.toInt() ?? 100,
      techs: rawTechs
          .whereType<Map<String, dynamic>>()
          .map(AllianceTechItem.fromJson)
          .toList(growable: false),
      territories: rawTerrs
          .whereType<Map<String, dynamic>>()
          .map(AllianceTerritoryItem.fromJson)
          .toList(growable: false),
      alliesUnderAttack: rawAttacks
          .whereType<Map<String, dynamic>>()
          .map(AllyUnderAttackItem.fromJson)
          .toList(growable: false),
      shopItems: rawShop
          .whereType<Map<String, dynamic>>()
          .map(AllianceShopItem.fromJson)
          .toList(growable: false),
    );
  }

  final bool inAlliance;
  final bool canUpgradeTech;
  final int contributionPoints;
  final int dailyDonationsUsed;
  final int dailyDonationsMax;
  final int donationCost;
  final int donationXpReward;
  final int donationPointsReward;
  final List<AllianceTechItem> techs;
  final List<AllianceTerritoryItem> territories;
  final List<AllyUnderAttackItem> alliesUnderAttack;
  final List<AllianceShopItem> shopItems;
}

// ============================================================================
// Riverpod Controller for Tech / Territory / Shop / Incoming Ally Attacks
// ============================================================================

class AllianceHubExtraState {
  const AllianceHubExtraState({
    this.snapshot = const AllianceHubExtraSnapshot(),
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final AllianceHubExtraSnapshot snapshot;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  AllianceHubExtraState copyWith({
    AllianceHubExtraSnapshot? snapshot,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return AllianceHubExtraState(
      snapshot: snapshot ?? this.snapshot,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearMessages ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

class AllianceHubExtraController extends Notifier<AllianceHubExtraState> {
  @override
  AllianceHubExtraState build() => const AllianceHubExtraState();

  SupabaseClient? _safeClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> refresh() async {
    final SupabaseClient? client = _safeClient();
    if (client == null || client.auth.currentUser == null) {
      return;
    }
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      final dynamic res = await client.rpc<dynamic>('get_alliance_tech_and_shop');
      if (res is Map<String, dynamic>) {
        state = state.copyWith(
          snapshot: AllianceHubExtraSnapshot.fromJson(res),
          isLoading: false,
        );
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _cleanError(e),
      );
    }
  }

  Future<bool> donateToTech({
    required String techKey,
    required String resourceType,
  }) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return false;
    state = state.copyWith(isSubmitting: true, clearMessages: true);
    try {
      await client.rpc<dynamic>(
        'donate_to_alliance_tech',
        params: <String, dynamic>{
          'p_tech_key': techKey,
          'p_resource_type': resourceType,
        },
      );
      await refresh();
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      state = state.copyWith(
        isSubmitting: false,
        feedbackMessage: 'تم التبرع بنجاح! (+100 خبرة للبحث و +100 نقطة تبرع)',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: _cleanError(e),
      );
      return false;
    }
  }

  Future<bool> upgradeTech(String techKey) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return false;
    state = state.copyWith(isSubmitting: true, clearMessages: true);
    try {
      final dynamic res = await client.rpc<dynamic>(
        'upgrade_alliance_tech',
        params: <String, dynamic>{'p_tech_key': techKey},
      );
      await refresh();
      unawaited(ref.read(allianceControllerProvider.notifier).refreshAlliance());
      final int newLv = res is Map<String, dynamic>
          ? ((res['new_level'] as num?)?.toInt() ?? 1)
          : 1;
      state = state.copyWith(
        isSubmitting: false,
        feedbackMessage: 'تمت ترقية بحث التحالف إلى المستوى $newLv بنجاح!',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: _cleanError(e),
      );
      return false;
    }
  }

  Future<bool> buyShopItem({
    required String itemKey,
    required String itemLabel,
    int quantity = 1,
  }) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return false;
    state = state.copyWith(isSubmitting: true, clearMessages: true);
    try {
      await client.rpc<dynamic>(
        'buy_alliance_shop_item',
        params: <String, dynamic>{
          'p_item_key': itemKey,
          'p_quantity': quantity,
        },
      );
      await refresh();
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      state = state.copyWith(
        isSubmitting: false,
        feedbackMessage: 'تم شراء «$itemLabel» وإضافته إلى الحقيبة!',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: _cleanError(e),
      );
      return false;
    }
  }

  String _cleanError(Object e) {
    if (e is PostgrestException) {
      return e.message;
    }
    final String raw = e.toString();
    return raw.replaceFirst('Exception: ', '');
  }
}

final NotifierProvider<AllianceHubExtraController, AllianceHubExtraState>
    allianceHubExtraProvider =
    NotifierProvider<AllianceHubExtraController, AllianceHubExtraState>(
  AllianceHubExtraController.new,
);

// ============================================================================
// TAB 1: Alliance Tech & Donate (الأبحاث والتبرع)
// ============================================================================

class AllianceTechDonateTab extends ConsumerStatefulWidget {
  const AllianceTechDonateTab({
    required this.isArabic,
    super.key,
  });

  final bool isArabic;

  @override
  ConsumerState<AllianceTechDonateTab> createState() =>
      _AllianceTechDonateTabState();
}

class _AllianceTechDonateTabState extends ConsumerState<AllianceTechDonateTab> {
  String _resourceType = 'cash';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(allianceHubExtraProvider.notifier).refresh());
      }
    });
  }

  IconData _techIcon(String key) {
    return switch (key) {
      'alliance_capacity' => LucideIcons.users,
      'alliance_attack' => LucideIcons.swords,
      'alliance_defense' => LucideIcons.shield,
      'alliance_dev_speed' => LucideIcons.hammer,
      'alliance_gather_speed' => LucideIcons.wheat,
      _ => LucideIcons.sparkles,
    };
  }

  Color _techColor(String key) {
    return switch (key) {
      'alliance_capacity' => const Color(0xFF4CC9F0),
      'alliance_attack' => const Color(0xFFFF6B6B),
      'alliance_defense' => const Color(0xFF56CFE1),
      'alliance_dev_speed' => AppColors.goldBright,
      'alliance_gather_speed' => const Color(0xFF52D17C),
      _ => AppColors.goldBright,
    };
  }

  @override
  Widget build(BuildContext context) {
    final AllianceHubExtraState extra = ref.watch(allianceHubExtraProvider);
    final AllianceHubExtraSnapshot snap = extra.snapshot;
    final bool isAr = widget.isArabic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _ExtraStatusBanner(state: extra),
        // Summary Bar: Contribution Points + Daily Cap + Resource Selector
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF1A2538), Color(0xFF0E1522)],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.goldPrimary.withValues(alpha: 0.45),
            ),
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: _StatPill(
                      icon: LucideIcons.award,
                      label: isAr ? 'نقاط التبرع' : 'Points',
                      value: NumberFormatter.full(snap.contributionPoints),
                      color: AppColors.goldBright,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatPill(
                      icon: LucideIcons.heartHandshake,
                      label: isAr ? 'التبرع اليومي' : 'Daily Cap',
                      value:
                          '${snap.dailyDonationsUsed} / ${snap.dailyDonationsMax}',
                      color: snap.dailyDonationsUsed >= snap.dailyDonationsMax
                          ? AppColors.statusDanger
                          : const Color(0xFF52D17C),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Text(
                    isAr ? 'مورد التبرع (10K):' : 'Donate (10K):',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ResourceChoiceChip(
                      label: isAr ? 'كاش' : 'Cash',
                      icon: LucideIcons.coins,
                      selected: _resourceType == 'cash',
                      onTap: () => setState(() => _resourceType = 'cash'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ResourceChoiceChip(
                      label: isAr ? 'غذاء' : 'Food',
                      icon: LucideIcons.wheat,
                      selected: _resourceType == 'food',
                      onTap: () => setState(() => _resourceType = 'food'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        if (extra.isLoading && snap.techs.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.goldBright),
            ),
          )
        else
          for (final AllianceTechItem tech in snap.techs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TechCard(
                tech: tech,
                icon: _techIcon(tech.techKey),
                accent: _techColor(tech.techKey),
                isArabic: isAr,
                isSubmitting: extra.isSubmitting,
                dailyCapReached:
                    snap.dailyDonationsUsed >= snap.dailyDonationsMax,
                onDonate: () => ref
                    .read(allianceHubExtraProvider.notifier)
                    .donateToTech(
                      techKey: tech.techKey,
                      resourceType: _resourceType,
                    ),
                onUpgrade: () => ref
                    .read(allianceHubExtraProvider.notifier)
                    .upgradeTech(tech.techKey),
              ),
            ),
      ],
    );
  }
}

class _TechCard extends StatelessWidget {
  const _TechCard({
    required this.tech,
    required this.icon,
    required this.accent,
    required this.isArabic,
    required this.isSubmitting,
    required this.dailyCapReached,
    required this.onDonate,
    required this.onUpgrade,
  });

  final AllianceTechItem tech;
  final IconData icon;
  final Color accent;
  final bool isArabic;
  final bool isSubmitting;
  final bool dailyCapReached;
  final VoidCallback onDonate;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final String unit = isArabic ? tech.unitAr : tech.unitEn;
    final String bonusText = tech.isMaxed
        ? '+${tech.currentBonus}$unit (${isArabic ? 'الحد الأقصى' : 'MAX'})'
        : '+${tech.currentBonus}$unit  ←  +${tech.nextBonus}$unit';

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF101827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: tech.canUpgrade
              ? AppColors.goldBright
              : accent.withValues(alpha: 0.35),
          width: tech.canUpgrade ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Icon(icon, color: accent, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            isArabic ? tech.nameAr : tech.nameEn,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Lv.${tech.level}/${tech.maxLevel}',
                            style: TextStyle(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      bonusText,
                      style: const TextStyle(
                        color: AppColors.goldBright,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: tech.progress,
              minHeight: 7,
              backgroundColor: const Color(0xFF1F2B3E),
              valueColor: AlwaysStoppedAnimation<Color>(
                tech.isXpFull ? AppColors.goldBright : accent,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Text(
                tech.isMaxed
                    ? (isArabic ? 'مكتمل بالكامل' : 'Max Level Reached')
                    : '${tech.currentXp} / ${tech.xpRequired} XP',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (tech.isMaxed)
                const SizedBox.shrink()
              else if (tech.canUpgrade)
                ElevatedButton.icon(
                  onPressed: isSubmitting ? null : onUpgrade,
                  icon: const Icon(LucideIcons.arrowUpCircle, size: 14),
                  label: Text(
                    isArabic ? 'ترقية (R4/R5)' : 'Upgrade',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.goldPrimary,
                    foregroundColor: const Color(0xFF120E06),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                )
              else if (tech.isXpFull)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.goldPrimary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isArabic ? 'بانتظار ترقية القائد' : 'Ready for R4/R5',
                    style: const TextStyle(
                      color: AppColors.goldBright,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: (isSubmitting || dailyCapReached) ? null : onDonate,
                  icon: const Icon(LucideIcons.plusCircle, size: 14),
                  label: Text(
                    isArabic ? 'تبرع (+100)' : 'Donate (+100)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A5F),
                    foregroundColor: const Color(0xFFE9F4FF),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 2: Alliance Wars & Rallies (المعارك والحشود)
// ============================================================================

class AllianceWarsAndRalliesTab extends ConsumerStatefulWidget {
  const AllianceWarsAndRalliesTab({
    required this.currentUserId,
    required this.isArabic,
    super.key,
  });

  final String currentUserId;
  final bool isArabic;

  @override
  ConsumerState<AllianceWarsAndRalliesTab> createState() =>
      _AllianceWarsAndRalliesTabState();
}

class _AllianceWarsAndRalliesTabState
    extends ConsumerState<AllianceWarsAndRalliesTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(allianceHubExtraProvider.notifier).refresh());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AllianceHubExtraState extra = ref.watch(allianceHubExtraProvider);
    final List<AllyUnderAttackItem> incoming = extra.snapshot.alliesUnderAttack;
    final bool isAr = widget.isArabic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Section 1: Allies Under Attack (1-tap Reinforce)
        Row(
          children: <Widget>[
            const Icon(
              LucideIcons.shieldAlert,
              size: 16,
              color: Color(0xFFFF6B6B),
            ),
            const SizedBox(width: 6),
            Text(
              isAr ? 'دفاع الحلف (هجمات واردة)' : 'Alliance Defense Alerts',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (incoming.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1D19),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF2E8B57).withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.shieldCheck,
                  color: Color(0xFF52D17C),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAr
                        ? 'جميع قلاع التحالف آمنة حالياً — لا توجد هجمات معادية واردة.'
                        : 'All alliance cities are safe — no incoming enemy attacks.',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          for (final AllyUnderAttackItem alert in incoming)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF2A1215),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.statusDanger.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          isAr
                              ? '⚔️ ${alert.attackerName} يهاجم ${alert.defenderName}'
                              : '⚔️ ${alert.attackerName} attacking ${alert.defenderName}',
                          style: const TextStyle(
                            color: Color(0xFFFFD6D6),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '(${alert.targetX}, ${alert.targetY}) • ${alert.marchType == 'rally' ? (isAr ? 'حشد معادي' : 'Enemy Rally') : (isAr ? 'هجوم مباشر' : 'Direct Attack')}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (alert.defenderUserId != widget.currentUserId)
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MarchDispatchScreen(
                              marchType: MarchType.reinforce,
                              targetCoord: MapCoord(
                                x: alert.targetX,
                                y: alert.targetY,
                              ),
                              targetLabel: alert.defenderName,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(LucideIcons.shieldPlus, size: 14),
                      label: Text(
                        isAr ? 'تعزيز' : 'Reinforce',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.statusDanger,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                      ),
                    ),
                ],
              ),
            ),

        const SizedBox(height: 12),
        // Section 2: Active Alliance Rallies (existing proven panel)
        Row(
          children: <Widget>[
            const Icon(
              LucideIcons.swords,
              size: 16,
              color: AppColors.goldBright,
            ),
            const SizedBox(width: 6),
            Text(
              isAr ? 'حشود التحالف النشطة' : 'Active Alliance Rallies',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AllianceRalliesPanel(
          currentUserId: widget.currentUserId,
          isArabic: isAr,
        ),
      ],
    );
  }
}

// ============================================================================
// TAB 3: Alliance Territory (الأراضي — العاصمة والمدن)
// ============================================================================

class AllianceTerritoryTab extends ConsumerStatefulWidget {
  const AllianceTerritoryTab({
    required this.isArabic,
    super.key,
  });

  final bool isArabic;

  @override
  ConsumerState<AllianceTerritoryTab> createState() =>
      _AllianceTerritoryTabState();
}

class _AllianceTerritoryTabState extends ConsumerState<AllianceTerritoryTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(allianceHubExtraProvider.notifier).refresh());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AllianceHubExtraState extra = ref.watch(allianceHubExtraProvider);
    final List<AllianceTerritoryItem> sites = extra.snapshot.territories;
    final int controlledCount =
        sites.where((AllianceTerritoryItem s) => s.isControlledByUs).length;
    final bool isAr = widget.isArabic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF151E30),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.goldPrimary.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: <Widget>[
              const Icon(
                LucideIcons.crown,
                color: AppColors.goldBright,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'المدن الخاضعة لسيطرة تحالفنا: $controlledCount / ${sites.length}'
                      : 'Territories Controlled by Alliance: $controlledCount / ${sites.length}',
                  style: const TextStyle(
                    color: AppColors.goldBright,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (extra.isLoading && sites.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.goldBright),
            ),
          )
        else
          for (final AllianceTerritoryItem site in sites)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: site.isControlledByUs
                    ? const Color(0xFF231D0F)
                    : const Color(0xFF101827),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: site.isControlledByUs
                      ? AppColors.goldBright
                      : const Color(0xFF26344B),
                  width: site.isControlledByUs ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        site.isRoyalCapital
                            ? LucideIcons.crown
                            : LucideIcons.castle,
                        color: site.isRoyalCapital
                            ? AppColors.goldBright
                            : const Color(0xFF56CFE1),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAr ? site.nameAr : site.nameEn,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: site.isControlledByUs
                              ? AppColors.goldPrimary.withValues(alpha: 0.25)
                              : const Color(0xFF1C273A),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          site.isControlledByUs
                              ? (isAr ? 'مسيطر عليها' : 'Controlled')
                              : (site.rulerAllianceTag != null &&
                                      site.rulerAllianceTag!.isNotEmpty
                                  ? '[${site.rulerAllianceTag}]'
                                  : (isAr ? 'متاحة' : 'Open')),
                          style: TextStyle(
                            color: site.isControlledByUs
                                ? AppColors.goldBright
                                : AppColors.textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    isAr ? site.buffAr : site.buffEn,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Text(
                        '(${site.tileX}, ${site.tileY})',
                        style: const TextStyle(
                          color: AppColors.neonTechAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          ref
                              .read(worldMapControllerProvider.notifier)
                              .selectTile(
                                MapCoord(x: site.tileX, y: site.tileY),
                              );
                          context.push('/world-map');
                        },
                        icon: const Icon(LucideIcons.mapPin, size: 13),
                        label: Text(
                          isAr ? 'عرض على الخريطة' : 'View on Map',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.goldBright,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

// ============================================================================
// TAB 4: Alliance Shop (متجر التحالف — مقابل نقاط التبرع)
// ============================================================================

class AllianceShopTab extends ConsumerStatefulWidget {
  const AllianceShopTab({
    required this.isArabic,
    super.key,
  });

  final bool isArabic;

  @override
  ConsumerState<AllianceShopTab> createState() => _AllianceShopTabState();
}

class _AllianceShopTabState extends ConsumerState<AllianceShopTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(allianceHubExtraProvider.notifier).refresh());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AllianceHubExtraState extra = ref.watch(allianceHubExtraProvider);
    final AllianceHubExtraSnapshot snap = extra.snapshot;
    final bool isAr = widget.isArabic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _ExtraStatusBanner(state: extra),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF281F0E), Color(0xFF121722)],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.goldPrimary.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: <Widget>[
              const Icon(
                LucideIcons.award,
                color: AppColors.goldBright,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isAr
                          ? 'نقاط التبرع المتاحة: ${NumberFormatter.full(snap.contributionPoints)}'
                          : 'Contribution Points: ${NumberFormatter.full(snap.contributionPoints)}',
                      style: const TextStyle(
                        color: AppColors.goldBright,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      isAr
                          ? 'تبرع يومياً في قسم الأبحاث لكسب نقاط التبرع'
                          : 'Donate daily in Alliance Tech to earn points',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (extra.isLoading && snap.shopItems.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.goldBright),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.86,
            ),
            itemCount: snap.shopItems.length,
            itemBuilder: (BuildContext context, int index) {
              final AllianceShopItem item = snap.shopItems[index];
              final bool canAfford = snap.contributionPoints >= item.costPoints;
              final String label = isAr ? item.nameAr : item.nameEn;

              return Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF101827),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: canAfford
                        ? AppColors.goldPrimary.withValues(alpha: 0.45)
                        : const Color(0xFF233046),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: GameAssets.bagItemAsset(item.itemKey) != null
                          ? Image.asset(
                              GameAssets.bagItemAsset(item.itemKey)!,
                              width: 46,
                              height: 46,
                              fit: BoxFit.contain,
                              errorBuilder:
                                  (BuildContext _, Object _, StackTrace? _) =>
                                      const Icon(
                                LucideIcons.package,
                                color: AppColors.goldBright,
                                size: 36,
                              ),
                            )
                          : const Icon(
                              LucideIcons.package,
                              color: AppColors.goldBright,
                              size: 36,
                            ),
                    ),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isAr ? item.descAr : item.descEn,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9.5,
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: (!canAfford || extra.isSubmitting)
                            ? null
                            : () => ref
                                .read(allianceHubExtraProvider.notifier)
                                .buyShopItem(
                                  itemKey: item.itemKey,
                                  itemLabel: label,
                                ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: canAfford
                              ? AppColors.goldPrimary
                              : const Color(0xFF1E293B),
                          foregroundColor: canAfford
                              ? const Color(0xFF120E06)
                              : AppColors.textSecondary,
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          '${NumberFormatter.full(item.costPoints)} ${isAr ? 'نقطة' : 'pts'}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

// ============================================================================
// Shared Compact UI Helpers
// ============================================================================

class _ExtraStatusBanner extends StatelessWidget {
  const _ExtraStatusBanner({required this.state});

  final AllianceHubExtraState state;

  @override
  Widget build(BuildContext context) {
    if (state.errorMessage == null && state.feedbackMessage == null) {
      return const SizedBox.shrink();
    }
    final bool isError = state.errorMessage != null;
    final Color color =
        isError ? AppColors.statusDanger : AppColors.statusSuccess;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color),
        ),
        child: Text(
          state.errorMessage ?? state.feedbackMessage!,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0A101B),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9.5,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResourceChoiceChip extends StatelessWidget {
  const _ResourceChoiceChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.goldPrimary.withValues(alpha: 0.22)
              : const Color(0xFF0B111C),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.goldBright : const Color(0xFF28354B),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              icon,
              size: 13,
              color: selected ? AppColors.goldBright : AppColors.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.goldBright : AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
