import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum ScienceBranch {
  military('military', LucideIcons.swords, Color(0xFFE05252)),
  defense('defense', LucideIcons.shield, AppColors.neonTechAccent),
  artOfWar('art_of_war', LucideIcons.flame, Color(0xFFFF8C42)),
  support('support', LucideIcons.heartPulse, AppColors.statusSuccess),
  economy('economy', LucideIcons.trendingUp, AppColors.goldBright);

  const ScienceBranch(this.key, this.icon, this.accentColor);

  final String key;
  final IconData icon;
  final Color accentColor;

  String localizedTitle({required bool isArabic}) {
    switch (this) {
      case ScienceBranch.military:
        return isArabic ? 'شؤون عسكرية' : 'Military';
      case ScienceBranch.defense:
        return isArabic ? 'تقنيات الدفاع' : 'Defense Tech';
      case ScienceBranch.artOfWar:
        return isArabic ? 'فن الحرب' : 'Art of War';
      case ScienceBranch.support:
        return isArabic ? 'الدعم' : 'Support';
      case ScienceBranch.economy:
        return isArabic ? 'الموارد والتطوير' : 'Economy & Dev';
    }
  }

  String localizedSubtitle({required bool isArabic}) {
    switch (this) {
      case ScienceBranch.military:
        return isArabic
            ? 'قوة الفئات الـ5 وقيادة المسيرات'
            : '5 Troop Stats & March Leadership';
      case ScienceBranch.defense:
        return isArabic
            ? 'الأسوار والفخاخ ودفاع الحامية'
            : 'Perimeter Wall, Traps & Garrison';
      case ScienceBranch.artOfWar:
        return isArabic
            ? 'تقليص قدرات ودفاعات الخصم'
            : 'Enemy Stat Debuffs & Sabotage';
      case ScienceBranch.support:
        return isArabic
            ? 'سرعة الجمع والمستشفى والمسير'
            : 'Gathering Speed, Hospital & Marches';
      case ScienceBranch.economy:
        return isArabic
            ? 'سرعة البناء والبحث وعوائد المدينة'
            : 'Construction, Research & City Yields';
    }
  }

  static ScienceBranch fromKey(String? raw) {
    final String normalized = (raw ?? '').trim().toLowerCase();
    if (normalized == 'development') {
      return ScienceBranch.economy;
    }
    for (final ScienceBranch branch in ScienceBranch.values) {
      if (branch.key == normalized) {
        return branch;
      }
    }
    return ScienceBranch.military;
  }
}

class ScienceTechNode {
  const ScienceTechNode({
    required this.techKey,
    required this.branch,
    required this.tierRow,
    required this.colSlot,
    this.colPos,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
    this.maxLevel = 10,
    required this.requiredCenterLevel,
    this.prereqTechKey,
    this.prereqMinLevel = 0,
    this.visualParents = const <String>[],
    required this.baseCostCash,
    required this.baseDurationSecs,
    required this.bonusBpsPerLevel,
    this.powerPerLevel = 250,
    this.unitScope,
    this.isGateCapstone = false,
    this.statTag = 'eco',
  });

  final String techKey;
  final ScienceBranch branch;
  final int tierRow;
  final int colSlot;
  final double? colPos;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final int maxLevel;
  final int requiredCenterLevel;
  final String? prereqTechKey;
  final int prereqMinLevel;
  final List<String> visualParents;
  final int baseCostCash;
  final int baseDurationSecs;
  final int bonusBpsPerLevel;
  final int powerPerLevel;
  final String? unitScope;
  final bool isGateCapstone;
  final String statTag;

  double get visualCol => colPos ?? colSlot.toDouble();

  String localizedName({required bool isArabic}) => isArabic ? nameAr : nameEn;
  String localizedDesc({required bool isArabic}) => isArabic ? descAr : descEn;

  IconData get icon {
    if (isGateCapstone) return LucideIcons.crown;
    if (unitScope == 'infantry' || unitScope == 'guards') {
      return LucideIcons.shield;
    }
    if (unitScope == 'snipers' || unitScope == 'hackers') {
      return LucideIcons.crosshair;
    }
    if (unitScope == 'war_machines' || unitScope == 'media') {
      return LucideIcons.rocket;
    }
    if (unitScope == 'cargo') return LucideIcons.truck;
    return branch.icon;
  }

  IconData get statBadgeIcon => switch (statTag) {
        'atk' => LucideIcons.swords,
        'def' => LucideIcons.shield,
        'hp' => LucideIcons.heartPulse,
        'spd' => LucideIcons.zap,
        'eva' => LucideIcons.wind,
        'debuff' => LucideIcons.skull,
        'gather' => LucideIcons.pickaxe,
        'march' => LucideIcons.flag,
        'trn' => LucideIcons.timer,
        _ => LucideIcons.coins,
      };
}

class PlayerScienceProgress {
  const PlayerScienceProgress({
    required this.techKey,
    this.level = 0,
    this.upgradingEndsAt,
    this.upgradingCostCash = 0,
    this.upgradingCostFood = 0,
    this.upgradingCostIron = 0,
    this.upgradingCostOil = 0,
  });

  final String techKey;
  final int level;
  final DateTime? upgradingEndsAt;
  final int upgradingCostCash;
  final int upgradingCostFood;
  final int upgradingCostIron;
  final int upgradingCostOil;

  bool isUpgradingAt(DateTime nowUtc) =>
      upgradingEndsAt != null && upgradingEndsAt!.isAfter(nowUtc);

  bool get hasPendingTimer => upgradingEndsAt != null;

  ResourceBundle get upgradingCostBundle => ResourceBundle(
        cash: upgradingCostCash,
        food: upgradingCostFood,
        iron: upgradingCostIron,
        oil: upgradingCostOil,
      );

  factory PlayerScienceProgress.fromJson(Map<String, Object?> json) {
    return PlayerScienceProgress(
      techKey: ScienceCatalog.normalizeTechKey((json['tech_key'] as String?) ?? ''),
      level: _readInt(json['level']).clamp(0, 10),
      upgradingEndsAt: _readDateTime(json['upgrading_ends_at']),
      upgradingCostCash: _readInt(json['upgrading_cost_cash']),
      upgradingCostFood: _readInt(json['upgrading_cost_food']),
      upgradingCostIron: _readInt(json['upgrading_cost_iron']),
      upgradingCostOil: _readInt(json['upgrading_cost_oil']),
    );
  }
}

class ScienceBonusesSummary {
  const ScienceBonusesSummary({
    this.valuesBps = const <String, int>{},
    this.totalSciencePower = 0,
  });

  final Map<String, int> valuesBps;
  final int totalSciencePower;

  int bps(String key) => valuesBps[key] ?? 0;

  double pct(String key) => bps(key) / 100.0;

  int get maxConcurrentMarches => 2 + bps('mil_extra_marches');

  factory ScienceBonusesSummary.fromJson(Map<String, Object?> json) {
    final Map<String, int> map = <String, int>{};
    int power = 0;
    for (final MapEntry<String, Object?> e in json.entries) {
      if (e.key == 'total_science_power') {
        power = _readInt(e.value);
      } else {
        final String normalizedKey = ScienceCatalog.normalizeBonusStatKey(e.key);
        map[normalizedKey] = (map[normalizedKey] ?? 0) + _readInt(e.value);
      }
    }
    return ScienceBonusesSummary(
      valuesBps: map,
      totalSciencePower: power,
    );
  }
}

class ScienceHubSnapshot {
  const ScienceHubSnapshot({
    required this.researchCenterLevel,
    required this.progressByKey,
    required this.bonuses,
    required this.profile,
    required this.serverNowUtc,
    this.serverNextDurations = const <String, int>{},
  });

  final int researchCenterLevel;
  final Map<String, PlayerScienceProgress> progressByKey;
  final ScienceBonusesSummary bonuses;
  final PlayerProfile? profile;
  final DateTime serverNowUtc;
  final Map<String, int> serverNextDurations;
}

class ScienceCatalog {
  const ScienceCatalog._();

  static const List<ScienceTechNode> nodes = <ScienceTechNode>[
    // =========================================================================
    // BRANCH 1: MILITARY (25 Nodes)
    // =========================================================================
    ScienceTechNode(
      techKey: 'mil_combat_doctrine',
      branch: ScienceBranch.military,
      tierRow: 1,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'العقيدة القتالية',
      nameEn: 'Combat Doctrine',
      descAr: 'يرفع الهجوم والدفاع العام لجميع القوات +5% لكل مستوى (حتى +50%)',
      descEn: 'Boosts all troops attack & defense +5% per level (up to +50%)',
      requiredCenterLevel: 1,
      baseCostCash: 8000,
      baseDurationSecs: 180,
      bonusBpsPerLevel: 500,
      powerPerLevel: 420,
      statTag: 'atk',
    ),
    ScienceTechNode(
      techKey: 'mil_infantry_attack',
      branch: ScienceBranch.military,
      tierRow: 2,
      colSlot: 0,
      maxLevel: 10,
      nameAr: 'تسليح المشاة',
      nameEn: 'Infantry Firepower',
      descAr: 'يزيد قوة هجوم المشاة +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Infantry attack +10% per level (up to +100%)',
      requiredCenterLevel: 1,
      prereqTechKey: 'mil_combat_doctrine',
      prereqMinLevel: 1,
      baseCostCash: 10000,
      baseDurationSecs: 240,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 450,
      unitScope: 'infantry',
      statTag: 'atk',
    ),
    ScienceTechNode(
      techKey: 'mil_snipers_attack',
      branch: ScienceBranch.military,
      tierRow: 2,
      colSlot: 1,
      maxLevel: 10,
      nameAr: 'ذخيرة القناصة الدقيقة',
      nameEn: 'Sniper Precision Fire',
      descAr: 'يزيد قوة هجوم القناصة +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Snipers attack +10% per level (up to +100%)',
      requiredCenterLevel: 1,
      prereqTechKey: 'mil_combat_doctrine',
      prereqMinLevel: 1,
      baseCostCash: 10000,
      baseDurationSecs: 240,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 450,
      unitScope: 'snipers',
      statTag: 'atk',
    ),
    ScienceTechNode(
      techKey: 'mil_war_machines_attack',
      branch: ScienceBranch.military,
      tierRow: 2,
      colSlot: 2,
      maxLevel: 10,
      nameAr: 'تسليح آلات الحرب',
      nameEn: 'Heavy Ordnance Blitz',
      descAr: 'يزيد قوة هجوم آلات الحرب +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases War Machines attack +10% per level (up to +100%)',
      requiredCenterLevel: 1,
      prereqTechKey: 'mil_combat_doctrine',
      prereqMinLevel: 1,
      baseCostCash: 10000,
      baseDurationSecs: 240,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 450,
      unitScope: 'war_machines',
      statTag: 'atk',
    ),
    ScienceTechNode(
      techKey: 'mil_cargo_attack',
      branch: ScienceBranch.military,
      tierRow: 2,
      colSlot: 3,
      maxLevel: 10,
      nameAr: 'تسليح قوافل الشحن',
      nameEn: 'Armed Convoys',
      descAr: 'يزيد قوة هجوم فرق الشحن +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Cargo Teams attack +10% per level (up to +100%)',
      requiredCenterLevel: 1,
      prereqTechKey: 'mil_combat_doctrine',
      prereqMinLevel: 1,
      baseCostCash: 10000,
      baseDurationSecs: 240,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 450,
      unitScope: 'cargo',
      statTag: 'atk',
    ),
    ScienceTechNode(
      techKey: 'mil_leadership_1',
      branch: ScienceBranch.military,
      tierRow: 3,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 1,
      isGateCapstone: true,
      nameAr: 'قيادة المسيرة I',
      nameEn: 'March Leadership I',
      descAr: 'بوابة مركزية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)',
      descEn: 'Central gate unlocking +1 concurrent march slot',
      requiredCenterLevel: 2,
      prereqTechKey: 'mil_infantry_attack',
      prereqMinLevel: 2,
      visualParents: <String>[
        'mil_infantry_attack',
        'mil_snipers_attack',
        'mil_war_machines_attack',
        'mil_cargo_attack',
      ],
      baseCostCash: 18000,
      baseDurationSecs: 360,
      bonusBpsPerLevel: 100,
      powerPerLevel: 600,
      statTag: 'march',
    ),
    ScienceTechNode(
      techKey: 'mil_infantry_defense',
      branch: ScienceBranch.military,
      tierRow: 4,
      colSlot: 0,
      maxLevel: 10,
      nameAr: 'تدريع المشاة',
      nameEn: 'Infantry Armor',
      descAr: 'يزيد دفاع المشاة +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Infantry defense +10% per level (up to +100%)',
      requiredCenterLevel: 3,
      prereqTechKey: 'mil_leadership_1',
      prereqMinLevel: 1,
      baseCostCash: 14000,
      baseDurationSecs: 300,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 470,
      unitScope: 'infantry',
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'mil_snipers_defense',
      branch: ScienceBranch.military,
      tierRow: 4,
      colSlot: 1,
      maxLevel: 10,
      nameAr: 'سواتر القناصة',
      nameEn: 'Sniper Field Cover',
      descAr: 'يزيد دفاع القناصة +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Snipers defense +10% per level (up to +100%)',
      requiredCenterLevel: 3,
      prereqTechKey: 'mil_leadership_1',
      prereqMinLevel: 1,
      baseCostCash: 14000,
      baseDurationSecs: 300,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 470,
      unitScope: 'snipers',
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'mil_war_machines_defense',
      branch: ScienceBranch.military,
      tierRow: 4,
      colSlot: 2,
      maxLevel: 10,
      nameAr: 'تصفيح آلات الحرب',
      nameEn: 'Composite Tank Plating',
      descAr: 'يزيد دفاع آلات الحرب +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases War Machines defense +10% per level (up to +100%)',
      requiredCenterLevel: 3,
      prereqTechKey: 'mil_leadership_1',
      prereqMinLevel: 1,
      baseCostCash: 14000,
      baseDurationSecs: 300,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 470,
      unitScope: 'war_machines',
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'mil_cargo_defense',
      branch: ScienceBranch.military,
      tierRow: 4,
      colSlot: 3,
      maxLevel: 10,
      nameAr: 'تدريع فرق الشحن',
      nameEn: 'Armored Freight',
      descAr: 'يزيد دفاع فرق الشحن +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Cargo Teams defense +10% per level (up to +100%)',
      requiredCenterLevel: 3,
      prereqTechKey: 'mil_leadership_1',
      prereqMinLevel: 1,
      baseCostCash: 14000,
      baseDurationSecs: 300,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 470,
      unitScope: 'cargo',
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'mil_infantry_hp',
      branch: ScienceBranch.military,
      tierRow: 5,
      colSlot: 0,
      maxLevel: 10,
      nameAr: 'حيوية المشاة',
      nameEn: 'Infantry Vitality',
      descAr: 'يزيد حيوية المشاة ويقلل خسائرهم +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Infantry vitality & lowers casualties +10% per level (up to +100%)',
      requiredCenterLevel: 4,
      prereqTechKey: 'mil_infantry_defense',
      prereqMinLevel: 2,
      baseCostCash: 18000,
      baseDurationSecs: 380,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 490,
      unitScope: 'infantry',
      statTag: 'hp',
    ),
    ScienceTechNode(
      techKey: 'mil_snipers_hp',
      branch: ScienceBranch.military,
      tierRow: 5,
      colSlot: 1,
      maxLevel: 10,
      nameAr: 'صمود القناصة',
      nameEn: 'Sniper Endurance',
      descAr: 'يزيد حيوية القناصة +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Snipers vitality +10% per level (up to +100%)',
      requiredCenterLevel: 4,
      prereqTechKey: 'mil_snipers_defense',
      prereqMinLevel: 2,
      baseCostCash: 18000,
      baseDurationSecs: 380,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 490,
      unitScope: 'snipers',
      statTag: 'hp',
    ),
    ScienceTechNode(
      techKey: 'mil_war_machines_hp',
      branch: ScienceBranch.military,
      tierRow: 5,
      colSlot: 2,
      maxLevel: 10,
      nameAr: 'متانة الهياكل الثقيلة',
      nameEn: 'Heavy Chassis Integrity',
      descAr: 'يزيد حيوية آلات الحرب +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases War Machines vitality +10% per level (up to +100%)',
      requiredCenterLevel: 4,
      prereqTechKey: 'mil_war_machines_defense',
      prereqMinLevel: 2,
      baseCostCash: 18000,
      baseDurationSecs: 380,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 490,
      unitScope: 'war_machines',
      statTag: 'hp',
    ),
    ScienceTechNode(
      techKey: 'mil_cargo_hp',
      branch: ScienceBranch.military,
      tierRow: 5,
      colSlot: 3,
      maxLevel: 10,
      nameAr: 'متانة قوافل الشحن',
      nameEn: 'Convoy Durability',
      descAr: 'يزيد حيوية فرق الشحن +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Cargo Teams vitality +10% per level (up to +100%)',
      requiredCenterLevel: 4,
      prereqTechKey: 'mil_cargo_defense',
      prereqMinLevel: 2,
      baseCostCash: 18000,
      baseDurationSecs: 380,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 490,
      unitScope: 'cargo',
      statTag: 'hp',
    ),
    ScienceTechNode(
      techKey: 'mil_leadership_2',
      branch: ScienceBranch.military,
      tierRow: 6,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 1,
      isGateCapstone: true,
      nameAr: 'قيادة المسيرة II',
      nameEn: 'March Leadership II',
      descAr: 'بوابة مركزية ثانية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)',
      descEn: 'Second gate unlocking +1 additional concurrent march slot',
      requiredCenterLevel: 6,
      prereqTechKey: 'mil_infantry_hp',
      prereqMinLevel: 2,
      visualParents: <String>[
        'mil_infantry_hp',
        'mil_snipers_hp',
        'mil_war_machines_hp',
        'mil_cargo_hp',
      ],
      baseCostCash: 32000,
      baseDurationSecs: 600,
      bonusBpsPerLevel: 100,
      powerPerLevel: 900,
      statTag: 'march',
    ),
    ScienceTechNode(
      techKey: 'mil_infantry_speed',
      branch: ScienceBranch.military,
      tierRow: 7,
      colSlot: 0,
      maxLevel: 10,
      nameAr: 'تكتيكات الاقتحام',
      nameEn: 'Infantry Assault Tempo',
      descAr: 'يرفع سرعة الضرب لدى المشاة +10% لكل مستوى (حتى +100%)',
      descEn: 'Boosts Infantry combat strike speed +10% per level (up to +100%)',
      requiredCenterLevel: 7,
      prereqTechKey: 'mil_leadership_2',
      prereqMinLevel: 1,
      baseCostCash: 24000,
      baseDurationSecs: 480,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 510,
      unitScope: 'infantry',
      statTag: 'spd',
    ),
    ScienceTechNode(
      techKey: 'mil_snipers_speed',
      branch: ScienceBranch.military,
      tierRow: 7,
      colSlot: 1,
      maxLevel: 10,
      nameAr: 'سرعة التلقيم والتصويب',
      nameEn: 'Rapid Target Lock',
      descAr: 'يرفع سرعة الضرب لدى القناصة +10% لكل مستوى (حتى +100%)',
      descEn: 'Boosts Snipers combat strike speed +10% per level (up to +100%)',
      requiredCenterLevel: 7,
      prereqTechKey: 'mil_leadership_2',
      prereqMinLevel: 1,
      baseCostCash: 24000,
      baseDurationSecs: 480,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 510,
      unitScope: 'snipers',
      statTag: 'spd',
    ),
    ScienceTechNode(
      techKey: 'mil_war_machines_evasion',
      branch: ScienceBranch.military,
      tierRow: 7,
      colSlot: 2,
      maxLevel: 10,
      nameAr: 'مناورات الدروع والطيران',
      nameEn: 'Evasive Countermeasures',
      descAr: 'يزيد معدل التفادي لدى آلات الحرب +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases War Machines combat evasion +10% per level (up to +100%)',
      requiredCenterLevel: 7,
      prereqTechKey: 'mil_leadership_2',
      prereqMinLevel: 1,
      baseCostCash: 24000,
      baseDurationSecs: 480,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 510,
      unitScope: 'war_machines',
      statTag: 'eva',
    ),
    ScienceTechNode(
      techKey: 'mil_cargo_evasion',
      branch: ScienceBranch.military,
      tierRow: 7,
      colSlot: 3,
      maxLevel: 10,
      nameAr: 'تفادي فرق الشحن',
      nameEn: 'Evasive Convoys',
      descAr: 'يزيد معدل التفادي لدى فرق الشحن +10% لكل مستوى (حتى +100%)',
      descEn: 'Increases Cargo Teams combat evasion +10% per level (up to +100%)',
      requiredCenterLevel: 7,
      prereqTechKey: 'mil_leadership_2',
      prereqMinLevel: 1,
      baseCostCash: 24000,
      baseDurationSecs: 480,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 510,
      unitScope: 'cargo',
      statTag: 'eva',
    ),
    ScienceTechNode(
      techKey: 'mil_infantry_train_speed',
      branch: ScienceBranch.military,
      tierRow: 8,
      colSlot: 0,
      maxLevel: 10,
      nameAr: 'تدريب المشاة السريع',
      nameEn: 'Rapid Infantry Drills',
      descAr: 'يسرّع تدريب المشاة في الثكنة +10% لكل مستوى (حتى +100%)',
      descEn: 'Accelerates Infantry barracks training +10% per level (up to +100%)',
      requiredCenterLevel: 8,
      prereqTechKey: 'mil_infantry_speed',
      prereqMinLevel: 2,
      baseCostCash: 28000,
      baseDurationSecs: 540,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 520,
      unitScope: 'infantry',
      statTag: 'trn',
    ),
    ScienceTechNode(
      techKey: 'mil_snipers_train_speed',
      branch: ScienceBranch.military,
      tierRow: 8,
      colSlot: 1,
      maxLevel: 10,
      nameAr: 'تأهيل القناصة السريع',
      nameEn: 'Sniper Academy Drills',
      descAr: 'يسرّع تدريب القناصة في الأكاديمية +10% لكل مستوى (حتى +100%)',
      descEn: 'Accelerates Sniper Academy training +10% per level (up to +100%)',
      requiredCenterLevel: 8,
      prereqTechKey: 'mil_snipers_speed',
      prereqMinLevel: 2,
      baseCostCash: 28000,
      baseDurationSecs: 540,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 520,
      unitScope: 'snipers',
      statTag: 'trn',
    ),
    ScienceTechNode(
      techKey: 'mil_war_machines_train_speed',
      branch: ScienceBranch.military,
      tierRow: 8,
      colSlot: 2,
      maxLevel: 10,
      nameAr: 'تصنيع آلات الحرب السريع',
      nameEn: 'War Machines Assembly',
      descAr: 'يسرّع تجهيز آلات الحرب في القاعدة +10% لكل مستوى (حتى +100%)',
      descEn: 'Accelerates War Machines Base assembly +10% per level (up to +100%)',
      requiredCenterLevel: 8,
      prereqTechKey: 'mil_war_machines_evasion',
      prereqMinLevel: 2,
      baseCostCash: 28000,
      baseDurationSecs: 540,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 520,
      unitScope: 'war_machines',
      statTag: 'trn',
    ),
    ScienceTechNode(
      techKey: 'mil_cargo_train_speed',
      branch: ScienceBranch.military,
      tierRow: 8,
      colSlot: 3,
      maxLevel: 10,
      nameAr: 'حشد فرق الشحن',
      nameEn: 'Swift Convoy Drills',
      descAr: 'يسرّع تجهيز فرق الشحن في المرآب +10% لكل مستوى (حتى +100%)',
      descEn: 'Accelerates Cargo Fleet Yard output +10% per level (up to +100%)',
      requiredCenterLevel: 8,
      prereqTechKey: 'mil_cargo_evasion',
      prereqMinLevel: 2,
      baseCostCash: 28000,
      baseDurationSecs: 540,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 520,
      unitScope: 'cargo',
      statTag: 'trn',
    ),
    ScienceTechNode(
      techKey: 'mil_leadership_3',
      branch: ScienceBranch.military,
      tierRow: 9,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 1,
      isGateCapstone: true,
      nameAr: 'قيادة المسيرة III',
      nameEn: 'March Leadership III',
      descAr: 'بوابة القيادة العليا تفتح مسيرة خامسة متزامنة (+1 مسيرة)',
      descEn: 'Supreme leadership gate unlocking your 5th concurrent march',
      requiredCenterLevel: 10,
      prereqTechKey: 'mil_infantry_train_speed',
      prereqMinLevel: 2,
      visualParents: <String>[
        'mil_infantry_train_speed',
        'mil_snipers_train_speed',
        'mil_war_machines_train_speed',
        'mil_cargo_train_speed',
      ],
      baseCostCash: 54000,
      baseDurationSecs: 960,
      bonusBpsPerLevel: 100,
      powerPerLevel: 1400,
      statTag: 'march',
    ),
    ScienceTechNode(
      techKey: 'mil_march_capacity',
      branch: ScienceBranch.military,
      tierRow: 10,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'قيادة الفيالق',
      nameEn: 'Legion Command',
      descAr: 'يزيد سعة المسيرة +10% والهجوم والدفاع الشامل +2% لكل مستوى (حتى +100%)',
      descEn: 'Expands march capacity +10% and all troop atk/def +2% per level (up to +100%)',
      requiredCenterLevel: 12,
      prereqTechKey: 'mil_leadership_3',
      prereqMinLevel: 1,
      baseCostCash: 68000,
      baseDurationSecs: 1200,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 680,
      statTag: 'atk',
    ),

    // =========================================================================
    // BRANCH 2: DEFENSE TECH (10 Nodes)
    // =========================================================================
    ScienceTechNode(
      techKey: 'dev_wall_durability',
      branch: ScienceBranch.defense,
      tierRow: 1,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 5,
      nameAr: 'أسوار التيتانيوم',
      nameEn: 'Titanium Perimeter',
      descAr: 'يرفع متانة سور الأمن الدفاعي +6% لكل مستوى',
      descEn: 'Boosts city perimeter wall durability +6% per level',
      requiredCenterLevel: 1,
      baseCostCash: 9000,
      baseDurationSecs: 200,
      bonusBpsPerLevel: 600,
      powerPerLevel: 260,
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'dev_anti_armor_traps',
      branch: ScienceBranch.defense,
      tierRow: 2,
      colSlot: 0,
      colPos: 0.5,
      maxLevel: 5,
      nameAr: 'منظومات مضادات الدروع',
      nameEn: 'Anti-Armor Defense',
      descAr: 'يزيد ضرر مضادات الدروع والطيران +5% لكل مستوى',
      descEn: 'Boosts Anti-Armor & Air Defense damage +5% per level',
      requiredCenterLevel: 2,
      prereqTechKey: 'dev_wall_durability',
      prereqMinLevel: 1,
      baseCostCash: 14000,
      baseDurationSecs: 300,
      bonusBpsPerLevel: 500,
      powerPerLevel: 280,
      unitScope: 'war_machines',
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'dev_anti_sniper_traps',
      branch: ScienceBranch.defense,
      tierRow: 2,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 5,
      nameAr: 'رادارات كشف القنص',
      nameEn: 'Anti-Sniper Recon',
      descAr: 'يزيد ضرر رادار التشويش ضد القناصة +5% لكل مستوى',
      descEn: 'Boosts Anti-Sniper Recon Radar damage +5% per level',
      requiredCenterLevel: 2,
      prereqTechKey: 'dev_wall_durability',
      prereqMinLevel: 1,
      baseCostCash: 14000,
      baseDurationSecs: 300,
      bonusBpsPerLevel: 500,
      powerPerLevel: 280,
      unitScope: 'snipers',
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'dev_anti_infantry_traps',
      branch: ScienceBranch.defense,
      tierRow: 2,
      colSlot: 2,
      colPos: 2.5,
      maxLevel: 5,
      nameAr: 'شبكات ألغام المشاة',
      nameEn: 'Anti-Infantry Mines',
      descAr: 'يزيد ضرر متاريس وألغام المشاة +5% لكل مستوى',
      descEn: 'Boosts Anti-Infantry Mines damage +5% per level',
      requiredCenterLevel: 2,
      prereqTechKey: 'dev_wall_durability',
      prereqMinLevel: 1,
      baseCostCash: 14000,
      baseDurationSecs: 300,
      bonusBpsPerLevel: 500,
      powerPerLevel: 280,
      unitScope: 'infantry',
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'def_garrison_command',
      branch: ScienceBranch.defense,
      tierRow: 3,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 1,
      isGateCapstone: true,
      nameAr: 'عقيدة الحامية',
      nameEn: 'Garrison Doctrine',
      descAr: 'بوابة مركزية ترفع دفاع قوات الحامية +8% ودفاع المدينة العام +3%',
      descEn: 'Central gate raising garrison defense +8% and all defense +3%',
      requiredCenterLevel: 4,
      prereqTechKey: 'dev_wall_durability',
      prereqMinLevel: 3,
      visualParents: <String>[
        'dev_anti_armor_traps',
        'dev_anti_sniper_traps',
        'dev_anti_infantry_traps',
      ],
      baseCostCash: 24000,
      baseDurationSecs: 480,
      bonusBpsPerLevel: 800,
      powerPerLevel: 700,
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'def_trap_capacity',
      branch: ScienceBranch.defense,
      tierRow: 4,
      colSlot: 0,
      colPos: 0.75,
      maxLevel: 10,
      nameAr: 'توسعة شبكة الفخاخ',
      nameEn: 'Trap Grid Expansion',
      descAr: 'يزيد السعة القصوى لفخاخ السور +6% لكل مستوى',
      descEn: 'Expands maximum wall trap capacity +6% per level',
      requiredCenterLevel: 5,
      prereqTechKey: 'def_garrison_command',
      prereqMinLevel: 1,
      baseCostCash: 22000,
      baseDurationSecs: 460,
      bonusBpsPerLevel: 600,
      powerPerLevel: 300,
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'def_garrison_vitality',
      branch: ScienceBranch.defense,
      tierRow: 4,
      colSlot: 2,
      colPos: 2.25,
      maxLevel: 10,
      nameAr: 'تحصين الحامية',
      nameEn: 'Bastion Vitality',
      descAr: 'يرفع حيوية القوات المدافعة عن المقر +3.5% لكل مستوى',
      descEn: 'Boosts garrison troop vitality when defending HQ +3.5% per level',
      requiredCenterLevel: 5,
      prereqTechKey: 'def_garrison_command',
      prereqMinLevel: 1,
      baseCostCash: 22000,
      baseDurationSecs: 460,
      bonusBpsPerLevel: 350,
      powerPerLevel: 310,
      statTag: 'hp',
    ),
    ScienceTechNode(
      techKey: 'def_garrison_evasion',
      branch: ScienceBranch.defense,
      tierRow: 5,
      colSlot: 0,
      colPos: 0.75,
      maxLevel: 10,
      nameAr: 'مراوغة الدفاعات',
      nameEn: 'Perimeter Evasion',
      descAr: 'يزيد تفادي الحامية أثناء الدفاع عن المدينة +3% لكل مستوى',
      descEn: 'Boosts garrison evasion while defending HQ +3% per level',
      requiredCenterLevel: 7,
      prereqTechKey: 'def_trap_capacity',
      prereqMinLevel: 2,
      baseCostCash: 34000,
      baseDurationSecs: 660,
      bonusBpsPerLevel: 300,
      powerPerLevel: 340,
      statTag: 'eva',
    ),
    ScienceTechNode(
      techKey: 'def_counter_siege',
      branch: ScienceBranch.defense,
      tierRow: 5,
      colSlot: 2,
      colPos: 2.25,
      maxLevel: 10,
      nameAr: 'مدفعية صد الحصار',
      nameEn: 'Counter-Siege Turrets',
      descAr: 'يرفع ضرر أبراج الدفاع وفخاخ السور ضد الغزاة +4% لكل مستوى',
      descEn: 'Boosts defensive trap/wall counter-siege power +4% per level',
      requiredCenterLevel: 7,
      prereqTechKey: 'def_garrison_vitality',
      prereqMinLevel: 2,
      baseCostCash: 34000,
      baseDurationSecs: 660,
      bonusBpsPerLevel: 400,
      powerPerLevel: 340,
      statTag: 'atk',
    ),
    ScienceTechNode(
      techKey: 'dev_city_fortress',
      branch: ScienceBranch.defense,
      tierRow: 6,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'الحصن المنيع',
      nameEn: 'Sovereign Citadel',
      descAr: 'يرفع الدفاع الكلي عن المدينة ضد الغزاة +4% لكل مستوى',
      descEn: 'Boosts overall city defense against attackers +4% per level',
      requiredCenterLevel: 9,
      prereqTechKey: 'def_garrison_vitality',
      prereqMinLevel: 3,
      visualParents: <String>[
        'def_garrison_evasion',
        'def_counter_siege',
      ],
      baseCostCash: 52000,
      baseDurationSecs: 1020,
      bonusBpsPerLevel: 400,
      powerPerLevel: 440,
      statTag: 'def',
    ),

    // =========================================================================
    // BRANCH 3: ART OF WAR — Enemy Debuffs (12 Nodes)
    // =========================================================================
    ScienceTechNode(
      techKey: 'aow_war_doctrine',
      branch: ScienceBranch.artOfWar,
      tierRow: 1,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 5,
      nameAr: 'عقيدة الحرب',
      nameEn: 'Art of War Doctrine',
      descAr: 'يخفض هجوم ودفاع جيش الخصم -1.5% لكل مستوى',
      descEn: 'Reduces enemy army attack & defense by -1.5% per level',
      requiredCenterLevel: 2,
      baseCostCash: 12000,
      baseDurationSecs: 260,
      bonusBpsPerLevel: 150,
      powerPerLevel: 280,
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_infantry_def',
      branch: ScienceBranch.artOfWar,
      tierRow: 2,
      colSlot: 0,
      maxLevel: 5,
      nameAr: 'خرق دروع المشاة',
      nameEn: 'Shatter Infantry Armor',
      descAr: 'يقلل دفاع مشاة الخصم بمقدار -2.5% لكل مستوى',
      descEn: 'Reduces enemy Infantry defense by -2.5% per level',
      requiredCenterLevel: 3,
      prereqTechKey: 'aow_war_doctrine',
      prereqMinLevel: 1,
      baseCostCash: 16000,
      baseDurationSecs: 340,
      bonusBpsPerLevel: 250,
      powerPerLevel: 290,
      unitScope: 'infantry',
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_snipers_def',
      branch: ScienceBranch.artOfWar,
      tierRow: 2,
      colSlot: 1,
      maxLevel: 5,
      nameAr: 'كشف سواتر القناصة',
      nameEn: 'Expose Sniper Cover',
      descAr: 'يقلل دفاع قناصة الخصم بمقدار -2.5% لكل مستوى',
      descEn: 'Reduces enemy Snipers defense by -2.5% per level',
      requiredCenterLevel: 3,
      prereqTechKey: 'aow_war_doctrine',
      prereqMinLevel: 1,
      baseCostCash: 16000,
      baseDurationSecs: 340,
      bonusBpsPerLevel: 250,
      powerPerLevel: 290,
      unitScope: 'snipers',
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_war_machines_def',
      branch: ScienceBranch.artOfWar,
      tierRow: 2,
      colSlot: 2,
      maxLevel: 5,
      nameAr: 'اختراق تدريع الآلات',
      nameEn: 'Pierce Armor Plating',
      descAr: 'يقلل دفاع آلات حرب الخصم بمقدار -2.5% لكل مستوى',
      descEn: 'Reduces enemy War Machines defense by -2.5% per level',
      requiredCenterLevel: 3,
      prereqTechKey: 'aow_war_doctrine',
      prereqMinLevel: 1,
      baseCostCash: 16000,
      baseDurationSecs: 340,
      bonusBpsPerLevel: 250,
      powerPerLevel: 290,
      unitScope: 'war_machines',
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_cargo_def',
      branch: ScienceBranch.artOfWar,
      tierRow: 2,
      colSlot: 3,
      maxLevel: 5,
      nameAr: 'تخريب قوافل الشحن',
      nameEn: 'Convoy Armor Sabotage',
      descAr: 'يقلل دفاع فرق شحن الخصم بمقدار -2.5% لكل مستوى',
      descEn: 'Reduces enemy Cargo Teams defense by -2.5% per level',
      requiredCenterLevel: 3,
      prereqTechKey: 'aow_war_doctrine',
      prereqMinLevel: 1,
      baseCostCash: 16000,
      baseDurationSecs: 340,
      bonusBpsPerLevel: 250,
      powerPerLevel: 290,
      unitScope: 'cargo',
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_tactical_disruption',
      branch: ScienceBranch.artOfWar,
      tierRow: 3,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 1,
      isGateCapstone: true,
      nameAr: 'إرباك القيادة',
      nameEn: 'Tactical Disruption',
      descAr: 'بوابة مركزية تقلل دفاع جيش الخصم بالكامل بمقدار -5%',
      descEn: 'Central gate reducing all enemy defense by -5%',
      requiredCenterLevel: 5,
      prereqTechKey: 'aow_war_doctrine',
      prereqMinLevel: 3,
      visualParents: <String>[
        'aow_debuff_infantry_def',
        'aow_debuff_snipers_def',
        'aow_debuff_war_machines_def',
        'aow_debuff_cargo_def',
      ],
      baseCostCash: 28000,
      baseDurationSecs: 560,
      bonusBpsPerLevel: 500,
      powerPerLevel: 800,
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_infantry_atk',
      branch: ScienceBranch.artOfWar,
      tierRow: 4,
      colSlot: 0,
      colPos: 0.75,
      maxLevel: 10,
      nameAr: 'إضعاف نيران المشاة',
      nameEn: 'Suppress Infantry Fire',
      descAr: 'يخفض قوة هجوم مشاة الخصم -2% لكل مستوى',
      descEn: 'Reduces enemy Infantry attack by -2% per level',
      requiredCenterLevel: 6,
      prereqTechKey: 'aow_tactical_disruption',
      prereqMinLevel: 1,
      baseCostCash: 26000,
      baseDurationSecs: 520,
      bonusBpsPerLevel: 200,
      powerPerLevel: 320,
      unitScope: 'infantry',
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_snipers_atk',
      branch: ScienceBranch.artOfWar,
      tierRow: 4,
      colSlot: 2,
      colPos: 2.25,
      maxLevel: 10,
      nameAr: 'تعطيل رماية القناصة',
      nameEn: 'Dampen Sniper Volleys',
      descAr: 'يخفض قوة هجوم قناصة الخصم -2% لكل مستوى',
      descEn: 'Reduces enemy Snipers attack by -2% per level',
      requiredCenterLevel: 6,
      prereqTechKey: 'aow_tactical_disruption',
      prereqMinLevel: 1,
      baseCostCash: 26000,
      baseDurationSecs: 520,
      bonusBpsPerLevel: 200,
      powerPerLevel: 320,
      unitScope: 'snipers',
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_enemy_hp',
      branch: ScienceBranch.artOfWar,
      tierRow: 5,
      colSlot: 0,
      colPos: 0.5,
      maxLevel: 10,
      nameAr: 'استنزاف حيوية الخصم',
      nameEn: 'Attrition Doctrine',
      descAr: 'يخفض حيوية جميع قوات الخصم -2% لكل مستوى',
      descEn: 'Reduces all enemy troop vitality by -2% per level',
      requiredCenterLevel: 8,
      prereqTechKey: 'aow_debuff_infantry_atk',
      prereqMinLevel: 2,
      baseCostCash: 38000,
      baseDurationSecs: 740,
      bonusBpsPerLevel: 200,
      powerPerLevel: 360,
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_enemy_evasion',
      branch: ScienceBranch.artOfWar,
      tierRow: 5,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'تتبع الأهداف',
      nameEn: 'Target Lock',
      descAr: 'يخفض تفادي قوات الخصم -2.5% لكل مستوى',
      descEn: 'Reduces enemy troop evasion by -2.5% per level',
      requiredCenterLevel: 8,
      prereqTechKey: 'aow_tactical_disruption',
      prereqMinLevel: 1,
      baseCostCash: 38000,
      baseDurationSecs: 740,
      bonusBpsPerLevel: 250,
      powerPerLevel: 360,
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_debuff_enemy_speed',
      branch: ScienceBranch.artOfWar,
      tierRow: 5,
      colSlot: 2,
      colPos: 2.5,
      maxLevel: 10,
      nameAr: 'تعطيل سرعة الخصم',
      nameEn: 'Tempo Interference',
      descAr: 'يخفض سرعة ضرب قوات الخصم -2% لكل مستوى',
      descEn: 'Reduces enemy combat speed by -2% per level',
      requiredCenterLevel: 8,
      prereqTechKey: 'aow_debuff_snipers_atk',
      prereqMinLevel: 2,
      baseCostCash: 38000,
      baseDurationSecs: 740,
      bonusBpsPerLevel: 200,
      powerPerLevel: 360,
      statTag: 'debuff',
    ),
    ScienceTechNode(
      techKey: 'aow_grand_sabotage',
      branch: ScienceBranch.artOfWar,
      tierRow: 6,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'التخريب الشامل',
      nameEn: 'Grand Sabotage',
      descAr: 'يخفض هجوم وحيوية جميع قوات الخصم -2% إضافية لكل مستوى',
      descEn: 'Reduces enemy army attack & vitality by -2% more per level',
      requiredCenterLevel: 10,
      prereqTechKey: 'aow_debuff_enemy_hp',
      prereqMinLevel: 3,
      visualParents: <String>[
        'aow_debuff_enemy_hp',
        'aow_debuff_enemy_evasion',
        'aow_debuff_enemy_speed',
      ],
      baseCostCash: 62000,
      baseDurationSecs: 1100,
      bonusBpsPerLevel: 200,
      powerPerLevel: 480,
      statTag: 'debuff',
    ),

    // =========================================================================
    // BRANCH 4: SUPPORT — Gathering Speed, Hospital, Marches (11 Nodes)
    // =========================================================================
    ScienceTechNode(
      techKey: 'sup_gather_speed',
      branch: ScienceBranch.support,
      tierRow: 1,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 5,
      nameAr: 'تقنيات التنقيب السريع',
      nameEn: 'Swift Extraction',
      descAr: 'يرفع سرعة جمع الموارد من خريطة العالم +6% لكل مستوى',
      descEn: 'Increases World Map resource gathering speed +6% per level',
      requiredCenterLevel: 1,
      baseCostCash: 8000,
      baseDurationSecs: 180,
      bonusBpsPerLevel: 600,
      powerPerLevel: 240,
      statTag: 'gather',
    ),
    ScienceTechNode(
      techKey: 'sup_hospital_capacity',
      branch: ScienceBranch.support,
      tierRow: 2,
      colSlot: 0,
      colPos: 0.5,
      maxLevel: 10,
      nameAr: 'توسعة أجنحة المستشفى',
      nameEn: 'Hospital Expansion',
      descAr: 'يزيد سعة المستشفى لاستيعاب الجرحى +8% لكل مستوى',
      descEn: 'Expands hospital wounded capacity +8% per level',
      requiredCenterLevel: 2,
      prereqTechKey: 'sup_gather_speed',
      prereqMinLevel: 1,
      baseCostCash: 15000,
      baseDurationSecs: 320,
      bonusBpsPerLevel: 800,
      powerPerLevel: 270,
      statTag: 'hp',
    ),
    ScienceTechNode(
      techKey: 'sup_heal_speed',
      branch: ScienceBranch.support,
      tierRow: 2,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'الاستشفاء السريع',
      nameEn: 'Rapid Triage',
      descAr: 'يسرّع علاج الجرحى في المستشفى +4% لكل مستوى',
      descEn: 'Speeds up wounded troop healing +4% per level',
      requiredCenterLevel: 2,
      prereqTechKey: 'sup_gather_speed',
      prereqMinLevel: 1,
      baseCostCash: 14000,
      baseDurationSecs: 300,
      bonusBpsPerLevel: 400,
      powerPerLevel: 260,
      statTag: 'trn',
    ),
    ScienceTechNode(
      techKey: 'sup_heal_cost',
      branch: ScienceBranch.support,
      tierRow: 2,
      colSlot: 2,
      colPos: 2.5,
      maxLevel: 5,
      nameAr: 'ترشيد الدواء',
      nameEn: 'Medical Logistics',
      descAr: 'يخفض تكلفة علاج الجرحى +4% لكل مستوى',
      descEn: 'Reduces hospital healing costs +4% per level',
      requiredCenterLevel: 2,
      prereqTechKey: 'sup_gather_speed',
      prereqMinLevel: 1,
      baseCostCash: 13000,
      baseDurationSecs: 280,
      bonusBpsPerLevel: 400,
      powerPerLevel: 250,
      statTag: 'eco',
    ),
    ScienceTechNode(
      techKey: 'sup_field_logistics',
      branch: ScienceBranch.support,
      tierRow: 3,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 1,
      isGateCapstone: true,
      nameAr: 'الإمداد الميداني',
      nameEn: 'Field Logistics Gate',
      descAr: 'بوابة مركزية ترفع سرعة الجمع +10% وسرعة المسير +5%',
      descEn: 'Central gate adding +10% gathering speed and +5% march speed',
      requiredCenterLevel: 4,
      prereqTechKey: 'sup_gather_speed',
      prereqMinLevel: 3,
      visualParents: <String>[
        'sup_hospital_capacity',
        'sup_heal_speed',
        'sup_heal_cost',
      ],
      baseCostCash: 22000,
      baseDurationSecs: 440,
      bonusBpsPerLevel: 1000,
      powerPerLevel: 650,
      statTag: 'gather',
    ),
    ScienceTechNode(
      techKey: 'sup_march_speed',
      branch: ScienceBranch.support,
      tierRow: 4,
      colSlot: 0,
      colPos: 0.5,
      maxLevel: 10,
      nameAr: 'مسير القوافل السريع',
      nameEn: 'Forced March',
      descAr: 'يزيد سرعة سير الجنود والمسيرات +4% لكل مستوى',
      descEn: 'Boosts world march travel speed +4% per level',
      requiredCenterLevel: 5,
      prereqTechKey: 'sup_field_logistics',
      prereqMinLevel: 1,
      baseCostCash: 20000,
      baseDurationSecs: 420,
      bonusBpsPerLevel: 400,
      powerPerLevel: 290,
      statTag: 'spd',
    ),
    ScienceTechNode(
      techKey: 'sup_return_speed',
      branch: ScienceBranch.support,
      tierRow: 4,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'انسحاب تكتيكي',
      nameEn: 'Swift Return',
      descAr: 'يزيد سرعة عودة المسيرات +5% لكل مستوى',
      descEn: 'Accelerates march return speed +5% per level',
      requiredCenterLevel: 5,
      prereqTechKey: 'sup_field_logistics',
      prereqMinLevel: 1,
      baseCostCash: 20000,
      baseDurationSecs: 420,
      bonusBpsPerLevel: 500,
      powerPerLevel: 290,
      statTag: 'spd',
    ),
    ScienceTechNode(
      techKey: 'sup_gather_speed_2',
      branch: ScienceBranch.support,
      tierRow: 4,
      colSlot: 2,
      colPos: 2.5,
      maxLevel: 10,
      nameAr: 'التنقيب المتقدم',
      nameEn: 'Deep Vein Extraction',
      descAr: 'يرفع سرعة جمع الموارد من الخريطة +7% لكل مستوى',
      descEn: 'Boosts World Map gathering speed +7% per level',
      requiredCenterLevel: 5,
      prereqTechKey: 'sup_field_logistics',
      prereqMinLevel: 1,
      baseCostCash: 22000,
      baseDurationSecs: 460,
      bonusBpsPerLevel: 700,
      powerPerLevel: 310,
      statTag: 'gather',
    ),
    ScienceTechNode(
      techKey: 'sup_hideout_capacity',
      branch: ScienceBranch.support,
      tierRow: 5,
      colSlot: 0,
      colPos: 0.75,
      maxLevel: 10,
      nameAr: 'توسعة المخبأ',
      nameEn: 'Deep Bunker',
      descAr: 'يرفع سعة المخبأ لإيواء القوات +6% لكل مستوى',
      descEn: 'Expands troop shelter capacity +6% per level',
      requiredCenterLevel: 7,
      prereqTechKey: 'sup_hospital_capacity',
      prereqMinLevel: 3,
      baseCostCash: 30000,
      baseDurationSecs: 620,
      bonusBpsPerLevel: 600,
      powerPerLevel: 330,
      statTag: 'def',
    ),
    ScienceTechNode(
      techKey: 'sup_rally_logistics',
      branch: ScienceBranch.support,
      tierRow: 5,
      colSlot: 2,
      colPos: 2.25,
      maxLevel: 10,
      nameAr: 'لوجستيات الحشود',
      nameEn: 'Rally Logistics',
      descAr: 'يعزز تنسيق وسرعة حشود التحالف +5% لكل مستوى',
      descEn: 'Boosts alliance rally coordination & speed +5% per level',
      requiredCenterLevel: 7,
      prereqTechKey: 'sup_march_speed',
      prereqMinLevel: 3,
      baseCostCash: 34000,
      baseDurationSecs: 700,
      bonusBpsPerLevel: 500,
      powerPerLevel: 350,
      statTag: 'march',
    ),
    ScienceTechNode(
      techKey: 'sup_vault_protection',
      branch: ScienceBranch.support,
      tierRow: 6,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'تشفير الخزينة',
      nameEn: 'Vault Encryption',
      descAr: 'يزيد سعة الحماية بالخزينة والمستودع +6% لكل مستوى',
      descEn: 'Strengthens protected vault & storage caps +6% per level',
      requiredCenterLevel: 9,
      prereqTechKey: 'sup_hideout_capacity',
      prereqMinLevel: 3,
      visualParents: <String>[
        'sup_hideout_capacity',
        'sup_rally_logistics',
      ],
      baseCostCash: 46000,
      baseDurationSecs: 880,
      bonusBpsPerLevel: 600,
      powerPerLevel: 390,
      statTag: 'def',
    ),

    // =========================================================================
    // BRANCH 5: RESOURCES & DEVELOPMENT (11 Nodes)
    // =========================================================================
    ScienceTechNode(
      techKey: 'eco_city_revenue',
      branch: ScienceBranch.economy,
      tierRow: 1,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 5,
      nameAr: 'إيرادات المشاريع',
      nameEn: 'Project Revenues',
      descAr: 'يرفع عوائد مشاريع المدينة عند التحصيل +3% لكل مستوى',
      descEn: 'Boosts city operating revenue on collection +3% per level',
      requiredCenterLevel: 1,
      baseCostCash: 8500,
      baseDurationSecs: 200,
      bonusBpsPerLevel: 300,
      powerPerLevel: 240,
      statTag: 'eco',
    ),
    ScienceTechNode(
      techKey: 'dev_construction_speed',
      branch: ScienceBranch.economy,
      tierRow: 2,
      colSlot: 0,
      colPos: 0.5,
      maxLevel: 10,
      nameAr: 'هندسة التشييد',
      nameEn: 'Construction Speed',
      descAr: 'يسرّع بناء وتطوير جميع المباني +3.5% لكل مستوى',
      descEn: 'Accelerates all building upgrades +3.5% per level',
      requiredCenterLevel: 1,
      prereqTechKey: 'eco_city_revenue',
      prereqMinLevel: 1,
      baseCostCash: 11000,
      baseDurationSecs: 240,
      bonusBpsPerLevel: 350,
      powerPerLevel: 260,
      statTag: 'trn',
    ),
    ScienceTechNode(
      techKey: 'dev_research_speed',
      branch: ScienceBranch.economy,
      tierRow: 2,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'منهجية الأبحاث',
      nameEn: 'Research Acceleration',
      descAr: 'يسرّع جميع الأبحاث العلمية في المعهد +4% لكل مستوى',
      descEn: 'Accelerates all institute science research +4% per level',
      requiredCenterLevel: 1,
      prereqTechKey: 'eco_city_revenue',
      prereqMinLevel: 1,
      baseCostCash: 11000,
      baseDurationSecs: 240,
      bonusBpsPerLevel: 400,
      powerPerLevel: 260,
      statTag: 'trn',
    ),
    ScienceTechNode(
      techKey: 'dev_construction_cost',
      branch: ScienceBranch.economy,
      tierRow: 2,
      colSlot: 2,
      colPos: 2.5,
      maxLevel: 5,
      nameAr: 'اقتصاد المواد',
      nameEn: 'Cost Architecture',
      descAr: 'يخفض تكلفة ترقية المباني +3% لكل مستوى',
      descEn: 'Reduces building upgrade resource & cash cost +3% per level',
      requiredCenterLevel: 2,
      prereqTechKey: 'eco_city_revenue',
      prereqMinLevel: 1,
      baseCostCash: 12000,
      baseDurationSecs: 260,
      bonusBpsPerLevel: 300,
      powerPerLevel: 250,
      statTag: 'eco',
    ),
    ScienceTechNode(
      techKey: 'eco_supply_efficiency',
      branch: ScienceBranch.economy,
      tierRow: 3,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 1,
      isGateCapstone: true,
      nameAr: 'سلاسل التوريد المتكاملة',
      nameEn: 'Supply Chain Gate',
      descAr: 'بوابة مركزية ترفع سرعة الجمع +5% وعائد التوريد +6%',
      descEn: 'Central gate adding +5% gather speed and +6% supply efficiency',
      requiredCenterLevel: 3,
      prereqTechKey: 'eco_city_revenue',
      prereqMinLevel: 2,
      visualParents: <String>[
        'dev_construction_speed',
        'dev_research_speed',
        'dev_construction_cost',
      ],
      baseCostCash: 20000,
      baseDurationSecs: 400,
      bonusBpsPerLevel: 600,
      powerPerLevel: 620,
      statTag: 'gather',
    ),
    ScienceTechNode(
      techKey: 'eco_agro_yield',
      branch: ScienceBranch.economy,
      tierRow: 4,
      colSlot: 0,
      colPos: 0.5,
      maxLevel: 10,
      nameAr: 'الهندسة الزراعية',
      nameEn: 'Agro Engineering',
      descAr: 'يرفع إنتاج المزارع والصوامع +3% لكل مستوى',
      descEn: 'Boosts farm & grain silo output +3% per level',
      requiredCenterLevel: 4,
      prereqTechKey: 'eco_supply_efficiency',
      prereqMinLevel: 1,
      baseCostCash: 18000,
      baseDurationSecs: 380,
      bonusBpsPerLevel: 300,
      powerPerLevel: 280,
      statTag: 'gather',
    ),
    ScienceTechNode(
      techKey: 'eco_industrial_output',
      branch: ScienceBranch.economy,
      tierRow: 4,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'الأتمتة الصناعية',
      nameEn: 'Industrial Automation',
      descAr: 'يعزز أرباح المصانع والمسابك +3% لكل مستوى',
      descEn: 'Enhances factories & iron foundry output +3% per level',
      requiredCenterLevel: 5,
      prereqTechKey: 'eco_supply_efficiency',
      prereqMinLevel: 1,
      baseCostCash: 24000,
      baseDurationSecs: 520,
      bonusBpsPerLevel: 300,
      powerPerLevel: 300,
      statTag: 'eco',
    ),
    ScienceTechNode(
      techKey: 'eco_cargo_load',
      branch: ScienceBranch.economy,
      tierRow: 4,
      colSlot: 2,
      colPos: 2.5,
      maxLevel: 10,
      nameAr: 'حمولة القوافل',
      nameEn: 'Heavy Cargo Payload',
      descAr: 'يزيد حمولة الغنائم والجمع في المسيرات +5% لكل مستوى',
      descEn: 'Increases march loot & gather load capacity +5% per level',
      requiredCenterLevel: 4,
      prereqTechKey: 'eco_supply_efficiency',
      prereqMinLevel: 1,
      baseCostCash: 18000,
      baseDurationSecs: 380,
      bonusBpsPerLevel: 500,
      powerPerLevel: 280,
      statTag: 'gather',
    ),
    ScienceTechNode(
      techKey: 'eco_aviation_profit',
      branch: ScienceBranch.economy,
      tierRow: 5,
      colSlot: 0,
      colPos: 0.75,
      maxLevel: 10,
      nameAr: 'اقتصاديات الطيران',
      nameEn: 'Aviation Economics',
      descAr: 'يزيد أرباح رحلات المطار الدولي +3% لكل مستوى',
      descEn: 'Increases International Airport flight revenue +3% per level',
      requiredCenterLevel: 6,
      prereqTechKey: 'eco_cargo_load',
      prereqMinLevel: 3,
      baseCostCash: 30000,
      baseDurationSecs: 640,
      bonusBpsPerLevel: 300,
      powerPerLevel: 320,
      statTag: 'eco',
    ),
    ScienceTechNode(
      techKey: 'eco_space_mining',
      branch: ScienceBranch.economy,
      tierRow: 5,
      colSlot: 2,
      colPos: 2.25,
      maxLevel: 10,
      nameAr: 'التعدين الكوني',
      nameEn: 'Cosmic Mining',
      descAr: 'يرفع عوائد المحطة الفضائية والمعادن +3% لكل مستوى',
      descEn: 'Boosts cosmic exchange & mining payouts +3% per level',
      requiredCenterLevel: 8,
      prereqTechKey: 'eco_industrial_output',
      prereqMinLevel: 3,
      baseCostCash: 46000,
      baseDurationSecs: 900,
      bonusBpsPerLevel: 300,
      powerPerLevel: 360,
      statTag: 'eco',
    ),
    ScienceTechNode(
      techKey: 'eco_empire_treasury',
      branch: ScienceBranch.economy,
      tierRow: 6,
      colSlot: 1,
      colPos: 1.5,
      maxLevel: 10,
      nameAr: 'الخزينة الملكية',
      nameEn: 'Royal Treasury',
      descAr: 'مضاعف شامل لأرباح المدينة +4% لكل مستوى',
      descEn: 'Extra global city revenue multiplier +4% per level',
      requiredCenterLevel: 10,
      prereqTechKey: 'eco_space_mining',
      prereqMinLevel: 3,
      visualParents: <String>[
        'eco_aviation_profit',
        'eco_space_mining',
      ],
      baseCostCash: 58000,
      baseDurationSecs: 1100,
      bonusBpsPerLevel: 400,
      powerPerLevel: 440,
      statTag: 'eco',
    ),
  ];

  static List<ScienceTechNode> byBranch(ScienceBranch branch) {
    return nodes.where((ScienceTechNode n) => n.branch == branch).toList();
  }

  static String normalizeTechKey(String? key) {
    final String clean = (key ?? '').trim();
    switch (clean) {
      case 'mil_guards_attack':
        return 'mil_infantry_attack';
      case 'mil_guards_defense':
        return 'mil_infantry_defense';
      case 'mil_guards_hp':
        return 'mil_infantry_hp';
      case 'mil_guards_speed':
        return 'mil_infantry_speed';
      case 'mil_guards_train_speed':
        return 'mil_infantry_train_speed';
      case 'mil_hackers_attack':
        return 'mil_snipers_attack';
      case 'mil_hackers_defense':
        return 'mil_snipers_defense';
      case 'mil_hackers_hp':
        return 'mil_snipers_hp';
      case 'mil_hackers_speed':
        return 'mil_snipers_speed';
      case 'mil_hackers_train_speed':
        return 'mil_snipers_train_speed';
      case 'mil_media_attack':
        return 'mil_war_machines_attack';
      case 'mil_media_defense':
        return 'mil_war_machines_defense';
      case 'mil_media_hp':
        return 'mil_war_machines_hp';
      case 'mil_media_evasion':
        return 'mil_war_machines_evasion';
      case 'mil_media_train_speed':
        return 'mil_war_machines_train_speed';
      case 'dev_legal_traps':
        return 'dev_anti_armor_traps';
      case 'dev_media_traps':
        return 'dev_anti_sniper_traps';
      case 'dev_financial_traps':
        return 'dev_anti_infantry_traps';
      case 'aow_debuff_guards_def':
        return 'aow_debuff_infantry_def';
      case 'aow_debuff_hackers_def':
        return 'aow_debuff_snipers_def';
      case 'aow_debuff_media_def':
        return 'aow_debuff_war_machines_def';
      case 'aow_debuff_guards_atk':
        return 'aow_debuff_infantry_atk';
      case 'aow_debuff_hackers_atk':
        return 'aow_debuff_snipers_atk';
      default:
        return clean;
    }
  }

  static String normalizeBonusStatKey(String key) {
    final String clean = key.trim();
    if (clean.startsWith('guards_')) {
      return 'infantry_${clean.substring('guards_'.length)}';
    }
    if (clean.startsWith('hackers_')) {
      return 'snipers_${clean.substring('hackers_'.length)}';
    }
    if (clean.startsWith('media_')) {
      return 'war_machines_${clean.substring('media_'.length)}';
    }
    if (clean.startsWith('debuff_enemy_guards_')) {
      return 'debuff_enemy_infantry_${clean.substring('debuff_enemy_guards_'.length)}';
    }
    if (clean.startsWith('debuff_enemy_hackers_')) {
      return 'debuff_enemy_snipers_${clean.substring('debuff_enemy_hackers_'.length)}';
    }
    if (clean.startsWith('debuff_enemy_media_')) {
      return 'debuff_enemy_war_machines_${clean.substring('debuff_enemy_media_'.length)}';
    }
    switch (clean) {
      case 'dev_legal_traps_bps':
        return 'dev_anti_armor_traps_bps';
      case 'dev_media_traps_bps':
        return 'dev_anti_sniper_traps_bps';
      case 'dev_financial_traps_bps':
        return 'dev_anti_infantry_traps_bps';
      default:
        return clean;
    }
  }

  static ScienceTechNode? byKey(String? key) {
    final String normalized = normalizeTechKey(key);
    if (normalized.isEmpty) {
      return null;
    }
    for (final ScienceTechNode n in nodes) {
      if (n.techKey == normalized) {
        return n;
      }
    }
    return null;
  }
}

class ScienceCalculator {
  const ScienceCalculator._();

  static int costForNextLevel(ScienceTechNode node, int currentLevel) {
    if (currentLevel >= node.maxLevel) {
      return 0;
    }
    return (node.baseCostCash * math.pow(1.55, currentLevel)).round();
  }

  static ResourceBundle costBundleForNextLevel(
    ScienceTechNode node,
    int currentLevel,
  ) {
    if (currentLevel >= node.maxLevel) {
      return ResourceBundle.zero;
    }
    return ResourceEconomyCatalog.scienceResearchCost(
      branch: node.branch,
      cashCost: costForNextLevel(node, currentLevel),
      requiredCenterLevel: node.requiredCenterLevel,
      currentLevel: currentLevel,
    );
  }

  static int durationSecsForNextLevel(
    ScienceTechNode node,
    int currentLevel, {
    int researchSpeedBonusBps = 0,
  }) {
    if (currentLevel >= node.maxLevel) {
      return 0;
    }
    final double raw = math.max(300, node.baseDurationSecs) *
        5.5 *
        (1.0 + (node.requiredCenterLevel * 0.45)) *
        math.pow(2.15, currentLevel).toDouble();
    final double eff = raw / (1.0 + (researchSpeedBonusBps / 10000.0));
    return eff.round().clamp(180, 8640000);
  }

  static int cancelRefundCash(int upgradingCostCash) {
    return math.max(0, (upgradingCostCash * 0.5).floor());
  }

  static ResourceBundle cancelRefundBundle(PlayerScienceProgress progress) {
    return progress.upgradingCostBundle.halfRefund();
  }

  static bool isCenterRequirementMet(
    ScienceTechNode node,
    int researchCenterLevel,
  ) {
    return researchCenterLevel >= node.requiredCenterLevel;
  }

  static bool isPrereqMet(
    ScienceTechNode node,
    Map<String, PlayerScienceProgress> progressByKey,
  ) {
    final String? prereqKey = node.prereqTechKey;
    if (prereqKey == null || node.prereqMinLevel <= 0) {
      return true;
    }
    final int prereqLvl = progressByKey[prereqKey]?.level ?? 0;
    return prereqLvl >= node.prereqMinLevel;
  }

  /// Exponential Conquerors research power gained by upgrading to [targetLevel] (1..maxLevel).
  /// Mirrors `public.compute_science_level_power(power_per_level, tier_row, target_level)` 1-to-1.
  static int powerForSingleLevel(ScienceTechNode node, int targetLevel) {
    final int lvl = targetLevel.clamp(0, node.maxLevel);
    if (lvl <= 0) {
      return 0;
    }
    final double tierFactor = 1.0 + (math.max(1, node.tierRow) - 1) * 0.45;
    final double levelFactor = math.pow(1.42, lvl - 1).toDouble();
    return (node.powerPerLevel * tierFactor * levelFactor * 12.0).round();
  }

  /// Cumulative research power for [node] at [currentLevel] (0..maxLevel).
  /// Mirrors `public.compute_science_total_power(power_per_level, tier_row, current_level)` 1-to-1.
  static int totalPowerForNode(ScienceTechNode node, int currentLevel) {
    final int lvl = currentLevel.clamp(0, node.maxLevel);
    int sum = 0;
    for (int i = 1; i <= lvl; i++) {
      sum += powerForSingleLevel(node, i);
    }
    return sum;
  }

  static ScienceBonusesSummary aggregateBonuses(
    Map<String, PlayerScienceProgress> progressByKey,
  ) {
    final Map<String, int> bpsMap = <String, int>{};
    int totalPower = 0;

    void addBps(String k, int amount) {
      bpsMap[k] = (bpsMap[k] ?? 0) + amount;
    }

    for (final ScienceTechNode node in ScienceCatalog.nodes) {
      final int rawLvl = progressByKey[node.techKey]?.level ?? 0;
      final int lvl = rawLvl.clamp(0, node.maxLevel);
      if (lvl <= 0) continue;
      totalPower += totalPowerForNode(node, lvl);
      final int val = lvl * node.bonusBpsPerLevel;

      switch (node.techKey) {
        case 'mil_combat_doctrine':
          addBps('mil_all_attack_bps', val);
          addBps('mil_all_defense_bps', val);
        case 'mil_leadership_1':
        case 'mil_leadership_2':
        case 'mil_leadership_3':
          addBps('mil_extra_marches', 1);
        case 'mil_march_capacity':
          addBps('mil_march_capacity_bps', val);
          addBps('mil_all_attack_bps', lvl * 200);
          addBps('mil_all_defense_bps', lvl * 200);
        case 'mil_infantry_attack':
          addBps('infantry_attack_bps', val);
        case 'mil_infantry_defense':
          addBps('infantry_defense_bps', val);
        case 'mil_infantry_hp':
          addBps('infantry_hp_bps', val);
        case 'mil_infantry_speed':
          addBps('infantry_speed_bps', val);
        case 'mil_infantry_train_speed':
          addBps('infantry_train_speed_bps', val);
        case 'mil_snipers_attack':
          addBps('snipers_attack_bps', val);
        case 'mil_snipers_defense':
          addBps('snipers_defense_bps', val);
        case 'mil_snipers_hp':
          addBps('snipers_hp_bps', val);
        case 'mil_snipers_speed':
          addBps('snipers_speed_bps', val);
        case 'mil_snipers_train_speed':
          addBps('snipers_train_speed_bps', val);
        case 'mil_war_machines_attack':
          addBps('war_machines_attack_bps', val);
        case 'mil_war_machines_defense':
          addBps('war_machines_defense_bps', val);
        case 'mil_war_machines_hp':
          addBps('war_machines_hp_bps', val);
        case 'mil_war_machines_evasion':
          addBps('war_machines_evasion_bps', val);
        case 'mil_war_machines_train_speed':
          addBps('war_machines_train_speed_bps', val);
        case 'mil_cargo_attack':
          addBps('cargo_attack_bps', val);
        case 'mil_cargo_defense':
          addBps('cargo_defense_bps', val);
        case 'mil_cargo_hp':
          addBps('cargo_hp_bps', val);
        case 'mil_cargo_evasion':
          addBps('cargo_evasion_bps', val);
        case 'mil_cargo_train_speed':
          addBps('cargo_train_speed_bps', val);

        // Defense Tech
        case 'dev_wall_durability':
          addBps('dev_wall_hp_bps', val);
          addBps('def_wall_hp_bps', val);
        case 'dev_anti_armor_traps':
          addBps('dev_anti_armor_traps_bps', val);
        case 'dev_anti_sniper_traps':
          addBps('dev_anti_sniper_traps_bps', val);
        case 'dev_anti_infantry_traps':
          addBps('dev_anti_infantry_traps_bps', val);
        case 'def_garrison_command':
          addBps('def_garrison_defense_bps', val);
          addBps('mil_all_defense_bps', lvl * 300);
        case 'def_trap_capacity':
          addBps('def_trap_capacity_bps', val);
        case 'def_garrison_vitality':
          addBps('def_garrison_vitality_bps', val);
        case 'def_garrison_evasion':
          addBps('def_garrison_evasion_bps', val);
        case 'def_counter_siege':
          addBps('def_counter_siege_bps', val);
          addBps('dev_anti_armor_traps_bps', val);
          addBps('dev_anti_sniper_traps_bps', val);
          addBps('dev_anti_infantry_traps_bps', val);
        case 'dev_city_fortress':
          addBps('dev_city_fortress_bps', val);

        // Art of War Debuffs
        case 'aow_war_doctrine':
          addBps('debuff_enemy_all_attack_bps', val);
          addBps('debuff_enemy_all_defense_bps', val);
        case 'aow_debuff_infantry_def':
          addBps('debuff_enemy_infantry_defense_bps', val);
        case 'aow_debuff_snipers_def':
          addBps('debuff_enemy_snipers_defense_bps', val);
        case 'aow_debuff_war_machines_def':
          addBps('debuff_enemy_war_machines_defense_bps', val);
        case 'aow_debuff_cargo_def':
          addBps('debuff_enemy_cargo_defense_bps', val);
        case 'aow_tactical_disruption':
          addBps('debuff_enemy_all_defense_bps', val);
        case 'aow_debuff_infantry_atk':
          addBps('debuff_enemy_infantry_attack_bps', val);
        case 'aow_debuff_snipers_atk':
          addBps('debuff_enemy_snipers_attack_bps', val);
        case 'aow_debuff_enemy_hp':
          addBps('debuff_enemy_all_hp_bps', val);
        case 'aow_debuff_enemy_evasion':
          addBps('debuff_enemy_evasion_bps', val);
        case 'aow_debuff_enemy_speed':
          addBps('debuff_enemy_speed_bps', val);
        case 'aow_grand_sabotage':
          addBps('debuff_enemy_all_attack_bps', val);
          addBps('debuff_enemy_all_hp_bps', val);

        // Support
        case 'sup_gather_speed':
        case 'sup_gather_speed_2':
          addBps('sup_gather_speed_bps', val);
        case 'sup_field_logistics':
          addBps('sup_gather_speed_bps', val);
          addBps('sup_march_speed_bps', lvl * 500);
        case 'sup_heal_speed':
          addBps('sup_heal_speed_bps', val);
        case 'sup_heal_cost':
          addBps('sup_heal_cost_reduction_bps', val);
        case 'sup_hospital_capacity':
          addBps('sup_hospital_cap_bps', val);
        case 'sup_march_speed':
          addBps('sup_march_speed_bps', val);
        case 'sup_return_speed':
          addBps('sup_return_speed_bps', val);
        case 'sup_hideout_capacity':
          addBps('sup_hideout_cap_bps', val);
        case 'sup_vault_protection':
          addBps('sup_vault_prot_bps', val);
        case 'sup_rally_logistics':
          addBps('sup_rally_logistics_bps', val);

        // Economy & Development
        case 'dev_construction_speed':
          addBps('dev_construction_speed_bps', val);
        case 'dev_construction_cost':
          addBps('dev_construction_cost_bps', val);
        case 'dev_research_speed':
          addBps('dev_research_speed_bps', val);
        case 'eco_city_revenue':
          addBps('eco_city_revenue_bps', val);
        case 'eco_supply_efficiency':
          addBps('eco_supply_efficiency_bps', val);
          addBps('sup_gather_speed_bps', lvl * 500);
        case 'eco_empire_treasury':
          addBps('eco_empire_treasury_bps', val);
        default:
          addBps('${node.techKey}_bps', val);
      }
    }

    return ScienceBonusesSummary(
      valuesBps: bpsMap,
      totalSciencePower: totalPower,
    );
  }
}

int _readInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw) ?? 0;
  return 0;
}

DateTime? _readDateTime(Object? raw) {
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw)?.toUtc();
  }
  return null;
}
