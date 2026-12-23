import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum GearLoadout {
  dev('dev'),
  war('war');

  const GearLoadout(this.key);

  final String key;

  String label({required bool isArabic}) => this == GearLoadout.war
      ? (isArabic ? 'عتاد الحرب' : 'War Gear')
      : (isArabic ? 'عتاد التطوير' : 'Dev Gear');

  static GearLoadout fromKey(String? raw) =>
      raw?.trim().toLowerCase() == 'war' ? GearLoadout.war : GearLoadout.dev;
}

enum CrystalColor {
  red('red'),
  blue('blue'),
  green('green'),
  purple('purple');

  const CrystalColor(this.key);

  final String key;

  Color get color {
    switch (this) {
      case CrystalColor.red:
        return AppColors.statusDanger;
      case CrystalColor.blue:
        return AppColors.statusInfo;
      case CrystalColor.green:
        return AppColors.statusSuccess;
      case CrystalColor.purple:
        return const Color(0xFFA855F7);
    }
  }

  IconData get icon {
    switch (this) {
      case CrystalColor.red:
        return LucideIcons.flame;
      case CrystalColor.blue:
        return LucideIcons.shield;
      case CrystalColor.green:
        return LucideIcons.heartPulse;
      case CrystalColor.purple:
        return LucideIcons.zap;
    }
  }

  String label({required bool isArabic}) {
    switch (this) {
      case CrystalColor.red:
        return isArabic ? 'أحمر' : 'Red';
      case CrystalColor.blue:
        return isArabic ? 'أزرق' : 'Blue';
      case CrystalColor.green:
        return isArabic ? 'أخضر' : 'Green';
      case CrystalColor.purple:
        return isArabic ? 'بنفسجي' : 'Purple';
    }
  }

  String statLabel({required bool isArabic}) {
    switch (this) {
      case CrystalColor.red:
        return isArabic ? 'هجوم القوات' : 'Troop Attack';
      case CrystalColor.blue:
        return isArabic ? 'دفاع القوات' : 'Troop Defense';
      case CrystalColor.green:
        return isArabic ? 'حيوية القوات' : 'Troop Vitality';
      case CrystalColor.purple:
        return isArabic ? 'السرعة والتفادي' : 'Speed & Evasion';
    }
  }

  static CrystalColor fromKey(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    for (final CrystalColor c in CrystalColor.values) {
      if (c.key == clean) {
        return c;
      }
    }
    return CrystalColor.red;
  }
}

final class CrystalCatalog {
  const CrystalCatalog._();

  static const int maxLevel = 6;
  static const int mergeRatio = 3;

  static String? assetPath(CrystalColor color, int level) =>
      GameAssets.crystalAsset(color.key, level);

  static String itemKey(CrystalColor color, int level) {
    final int clamped = level.clamp(1, maxLevel);
    return 'crystal_${color.key}_lv$clamped';
  }

  static int bonusBps(CrystalColor color, int level) {
    if (level <= 0) {
      return 0;
    }
    final int clamped = level.clamp(1, maxLevel);
    if (color == CrystalColor.purple) {
      switch (clamped) {
        case 1:
          return 100;
        case 2:
          return 200;
        case 3:
          return 350;
        case 4:
          return 550;
        case 5:
          return 800;
        default:
          return 1200;
      }
    }
    switch (clamped) {
      case 1:
        return 150;
      case 2:
        return 300;
      case 3:
        return 500;
      case 4:
        return 800;
      case 5:
        return 1200;
      default:
        return 1800;
    }
  }

  static const List<int> _crystalPowerCurve = <int>[
    0,
    6000,
    15000,
    32000,
    65000,
    125000,
    225000,
  ];

  static int powerBonus(int level) =>
      level <= 0 ? 0 : _crystalPowerCurve[level.clamp(1, maxLevel)];

  static String formatPct(CrystalColor color, int level) {
    final int bps = bonusBps(color, level);
    final double pct = bps / 100.0;
    final String numStr =
        pct == pct.roundToDouble() ? '${pct.toInt()}' : pct.toStringAsFixed(1);
    if (color == CrystalColor.purple) {
      return '+$numStr% x2';
    }
    return '+$numStr%';
  }
}

enum GearSlot {
  watch,
  suit,
  phone,
  tablet,
  car,
  office,
  ring,
  jet,
  warHelm,
  warArmor,
  warWeapon,
  warInsignia,
  warGloves,
  warBoots,
  warComms,
  warBanner,
}

enum GearRarity {
  common,
  rare,
  epic,
  legendary,
  mythic,
}

class GearSlotDefinition {
  const GearSlotDefinition({
    required this.slot,
    required this.slotKey,
    required this.loadout,
    required this.nameAr,
    required this.nameEn,
    required this.roleAr,
    required this.roleEn,
    required this.icon,
    required this.baseCost,
    required this.powerPerLevel,
    this.assetPath,
    this.baseSpeedBps = 0,
    this.speedStepBps = 0,
    this.baseCostReductionBps = 0,
    this.costReductionStepBps = 0,
    this.baseProfitBps = 0,
    this.profitStepBps = 0,
    this.baseResearchSpeedBps = 0,
    this.researchSpeedStepBps = 0,
    this.baseGatherSpeedBps = 0,
    this.gatherSpeedStepBps = 0,
    this.baseAttackBps = 0,
    this.attackStepBps = 0,
    this.baseDefenseBps = 0,
    this.defenseStepBps = 0,
    this.baseVitalityBps = 0,
    this.vitalityStepBps = 0,
    this.baseCombatSpeedBps = 0,
    this.combatSpeedStepBps = 0,
    this.baseEvasionBps = 0,
    this.evasionStepBps = 0,
  });

  final GearSlot slot;
  final String slotKey;
  final GearLoadout loadout;
  final String? assetPath;
  final String nameAr;
  final String nameEn;
  final String roleAr;
  final String roleEn;
  final IconData icon;
  final int baseCost;
  final int powerPerLevel;
  final int baseSpeedBps;
  final int speedStepBps;
  final int baseCostReductionBps;
  final int costReductionStepBps;
  final int baseProfitBps;
  final int profitStepBps;
  final int baseResearchSpeedBps;
  final int researchSpeedStepBps;
  final int baseGatherSpeedBps;
  final int gatherSpeedStepBps;
  final int baseAttackBps;
  final int attackStepBps;
  final int baseDefenseBps;
  final int defenseStepBps;
  final int baseVitalityBps;
  final int vitalityStepBps;
  final int baseCombatSpeedBps;
  final int combatSpeedStepBps;
  final int baseEvasionBps;
  final int evasionStepBps;

  int speedBpsAt(int level) =>
      baseSpeedBps == 0 ? 0 : baseSpeedBps + ((level - 1) * speedStepBps);

  int costReductionBpsAt(int level) => baseCostReductionBps == 0
      ? 0
      : baseCostReductionBps + ((level - 1) * costReductionStepBps);

  int profitBpsAt(int level) =>
      baseProfitBps == 0 ? 0 : baseProfitBps + ((level - 1) * profitStepBps);

  int researchSpeedBpsAt(int level) => baseResearchSpeedBps == 0
      ? 0
      : baseResearchSpeedBps + ((level - 1) * researchSpeedStepBps);

  int gatherSpeedBpsAt(int level) => baseGatherSpeedBps == 0
      ? 0
      : baseGatherSpeedBps + ((level - 1) * gatherSpeedStepBps);

  int attackBpsAt(int level) =>
      baseAttackBps == 0 ? 0 : baseAttackBps + ((level - 1) * attackStepBps);

  int defenseBpsAt(int level) =>
      baseDefenseBps == 0 ? 0 : baseDefenseBps + ((level - 1) * defenseStepBps);

  int vitalityBpsAt(int level) => baseVitalityBps == 0
      ? 0
      : baseVitalityBps + ((level - 1) * vitalityStepBps);

  int combatSpeedBpsAt(int level) => baseCombatSpeedBps == 0
      ? 0
      : baseCombatSpeedBps + ((level - 1) * combatSpeedStepBps);

  int evasionBpsAt(int level) =>
      baseEvasionBps == 0 ? 0 : baseEvasionBps + ((level - 1) * evasionStepBps);

  int powerAt(int level) => level <= 0 ? 0 : level * 28000;
}

class ProfileAvatarOption {
  const ProfileAvatarOption({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    required this.accentColor,
    this.assetPath,
  });

  final String id;
  final String labelAr;
  final String labelEn;
  final IconData icon;
  final Color accentColor;
  final String? assetPath;
}

class ProfileTitleOption {
  const ProfileTitleOption({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    required this.requiredHqLevel,
  });

  final String key;
  final String labelAr;
  final String labelEn;
  final int requiredHqLevel;
}

class ProfileFrameOption {
  const ProfileFrameOption({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    required this.requiredHqLevel,
    required this.borderColor,
    required this.glowColor,
  });

  final String key;
  final String labelAr;
  final String labelEn;
  final int requiredHqLevel;
  final Color borderColor;
  final Color glowColor;
}

final class GearCatalog {
  const GearCatalog._();

  static const int maxGearLevel = 30;
  static const int maxCostReductionBps = 5000;

  static const List<GearSlotDefinition> devSlots = <GearSlotDefinition>[
    GearSlotDefinition(
      slot: GearSlot.watch,
      slotKey: 'watch',
      loadout: GearLoadout.dev,
      assetPath: GameAssets.gearWatch,
      nameAr: 'الساعة',
      nameEn: 'Watch',
      roleAr: 'تسريع وقت البناء والترقيات في المدينة.',
      roleEn: 'Boosts construction and project upgrade speed.',
      icon: LucideIcons.watch,
      baseCost: 400,
      baseSpeedBps: 150,
      speedStepBps: 55,
      powerPerLevel: 40,
    ),
    GearSlotDefinition(
      slot: GearSlot.suit,
      slotKey: 'suit',
      loadout: GearLoadout.dev,
      assetPath: GameAssets.gearSuit,
      nameAr: 'البدلة',
      nameEn: 'Suit',
      roleAr: 'تخفيض تكلفة المشاريع وترقيات المباني.',
      roleEn: 'Reduces cash costs for upgrades and investments.',
      icon: LucideIcons.shirt,
      baseCost: 500,
      baseCostReductionBps: 120,
      costReductionStepBps: 45,
      powerPerLevel: 45,
    ),
    GearSlotDefinition(
      slot: GearSlot.phone,
      slotKey: 'phone',
      loadout: GearLoadout.dev,
      assetPath: GameAssets.gearPhone,
      nameAr: 'الهاتف',
      nameEn: 'Phone',
      roleAr: 'يرفع الأرباح التشغيلية ويسرّع التنفيذ اليومي.',
      roleEn: 'Increases project profits and execution speed.',
      icon: LucideIcons.smartphone,
      baseCost: 450,
      baseSpeedBps: 60,
      speedStepBps: 25,
      baseProfitBps: 100,
      profitStepBps: 40,
      powerPerLevel: 40,
    ),
    GearSlotDefinition(
      slot: GearSlot.tablet,
      slotKey: 'tablet',
      loadout: GearLoadout.dev,
      assetPath: GameAssets.gearTablet,
      nameAr: 'الحاسوب',
      nameEn: 'Executive Tablet',
      roleAr: 'يسرّع الأبحاث العلمية في المعهد الدائري.',
      roleEn: 'Accelerates institute research timers.',
      icon: LucideIcons.tablet,
      baseCost: 600,
      baseResearchSpeedBps: 140,
      researchSpeedStepBps: 50,
      powerPerLevel: 45,
    ),
    GearSlotDefinition(
      slot: GearSlot.car,
      slotKey: 'car',
      loadout: GearLoadout.dev,
      assetPath: GameAssets.gearCar,
      nameAr: 'السيارة',
      nameEn: 'Car',
      roleAr: 'يعزز سرعة البناء ويرفع القوة التنفيذية.',
      roleEn: 'Accelerates build queues and boosts executive power.',
      icon: LucideIcons.car,
      baseCost: 650,
      baseSpeedBps: 80,
      speedStepBps: 35,
      powerPerLevel: 65,
    ),
    GearSlotDefinition(
      slot: GearSlot.office,
      slotKey: 'office',
      loadout: GearLoadout.dev,
      assetPath: GameAssets.gearOffice,
      nameAr: 'المكتب',
      nameEn: 'Office',
      roleAr: 'يقلل المصاريف التشغيلية ويزيد عائد الأرباح.',
      roleEn: 'Lowers overhead costs while boosting corporate profits.',
      icon: LucideIcons.armchair,
      baseCost: 750,
      baseCostReductionBps: 90,
      costReductionStepBps: 35,
      baseProfitBps: 140,
      profitStepBps: 50,
      powerPerLevel: 55,
    ),
    GearSlotDefinition(
      slot: GearSlot.ring,
      slotKey: 'ring',
      loadout: GearLoadout.dev,
      assetPath: GameAssets.gearRing,
      nameAr: 'الخاتم',
      nameEn: 'Ring',
      roleAr: 'يرفع صافي الأرباح ويمنح أعلى نقاط قوة.',
      roleEn: 'Maximizes profit margins and corporate prestige power.',
      icon: LucideIcons.gem,
      baseCost: 900,
      baseProfitBps: 180,
      profitStepBps: 65,
      powerPerLevel: 85,
    ),
    GearSlotDefinition(
      slot: GearSlot.jet,
      slotKey: 'jet',
      loadout: GearLoadout.dev,
      assetPath: GameAssets.gearJet,
      nameAr: 'الطائرة',
      nameEn: 'Private Jet',
      roleAr: 'يسرّع جمع الموارد من خريطة العالم.',
      roleEn: 'Boosts World Map resource gathering velocity.',
      icon: LucideIcons.plane,
      baseCost: 800,
      baseGatherSpeedBps: 160,
      gatherSpeedStepBps: 55,
      powerPerLevel: 60,
    ),
  ];

  static const List<GearSlotDefinition> warSlots = <GearSlotDefinition>[
    GearSlotDefinition(
      slot: GearSlot.warHelm,
      slotKey: 'war_helm',
      loadout: GearLoadout.war,
      assetPath: GameAssets.gearWarHelm,
      nameAr: 'خوذة القيادة',
      nameEn: 'War Helm',
      roleAr: 'ترفع دفاع القوات وحيويتها أثناء المعارك.',
      roleEn: 'Boosts troop defense and vitality in battle.',
      icon: LucideIcons.hardHat,
      baseCost: 600,
      baseDefenseBps: 160,
      defenseStepBps: 50,
      baseVitalityBps: 100,
      vitalityStepBps: 35,
      powerPerLevel: 60,
    ),
    GearSlotDefinition(
      slot: GearSlot.warArmor,
      slotKey: 'war_armor',
      loadout: GearLoadout.war,
      assetPath: GameAssets.gearWarArmor,
      nameAr: 'درع الميدان',
      nameEn: 'Tactical Armor',
      roleAr: 'درع ثقيل يرفع دفاع وحيوية الجيش بالكامل.',
      roleEn: 'Heavy combat plating raising army defense & vitality.',
      icon: LucideIcons.shield,
      baseCost: 720,
      baseDefenseBps: 190,
      defenseStepBps: 60,
      baseVitalityBps: 140,
      vitalityStepBps: 45,
      powerPerLevel: 70,
    ),
    GearSlotDefinition(
      slot: GearSlot.warWeapon,
      slotKey: 'war_weapon',
      loadout: GearLoadout.war,
      assetPath: GameAssets.gearWarWeapon,
      nameAr: 'سلاح النخبة',
      nameEn: 'Precision Rifle',
      roleAr: 'يعزز قوة هجوم جميع القوات وسرعة الضرب.',
      roleEn: 'Increases all troop attack and strike tempo.',
      icon: LucideIcons.sword,
      baseCost: 850,
      baseAttackBps: 220,
      attackStepBps: 65,
      baseCombatSpeedBps: 80,
      combatSpeedStepBps: 25,
      powerPerLevel: 85,
    ),
    GearSlotDefinition(
      slot: GearSlot.warInsignia,
      slotKey: 'war_insignia',
      loadout: GearLoadout.war,
      assetPath: GameAssets.gearWarInsignia,
      nameAr: 'وسام الغزو',
      nameEn: 'War Insignia',
      roleAr: 'يمنح توازناً قتالياً في الهجوم والدفاع.',
      roleEn: 'Grants balanced combat attack and defense buffs.',
      icon: LucideIcons.award,
      baseCost: 780,
      baseAttackBps: 130,
      attackStepBps: 45,
      baseDefenseBps: 130,
      defenseStepBps: 45,
      powerPerLevel: 75,
    ),
    GearSlotDefinition(
      slot: GearSlot.warGloves,
      slotKey: 'war_gloves',
      loadout: GearLoadout.war,
      assetPath: GameAssets.gearWarGloves,
      nameAr: 'قفازات الاشتباك',
      nameEn: 'Combat Gauntlets',
      roleAr: 'ترفع سرعة الاشتباك وقوة الضربة الهجومية.',
      roleEn: 'Increases attack output and strike speed.',
      icon: LucideIcons.hand,
      baseCost: 550,
      baseAttackBps: 150,
      attackStepBps: 45,
      baseCombatSpeedBps: 110,
      combatSpeedStepBps: 35,
      powerPerLevel: 55,
    ),
    GearSlotDefinition(
      slot: GearSlot.warBoots,
      slotKey: 'war_boots',
      loadout: GearLoadout.war,
      assetPath: GameAssets.gearWarBoots,
      nameAr: 'أحذية الاقتحام',
      nameEn: 'Assault Boots',
      roleAr: 'تزيد سرعة المبادرة والتفادي الميداني.',
      roleEn: 'Boosts first-strike speed and battlefield evasion.',
      icon: LucideIcons.footprints,
      baseCost: 620,
      baseCombatSpeedBps: 160,
      combatSpeedStepBps: 50,
      baseEvasionBps: 140,
      evasionStepBps: 45,
      powerPerLevel: 60,
    ),
    GearSlotDefinition(
      slot: GearSlot.warComms,
      slotKey: 'war_comms',
      loadout: GearLoadout.war,
      assetPath: GameAssets.gearWarComms,
      nameAr: 'مناظير التشويش',
      nameEn: 'Recon Optics',
      roleAr: 'ترفع تفادي الهجمات وحيوية الفرق المشاركة.',
      roleEn: 'Boosts combat evasion and squad vitality.',
      icon: LucideIcons.radio,
      baseCost: 680,
      baseEvasionBps: 150,
      evasionStepBps: 50,
      baseVitalityBps: 120,
      vitalityStepBps: 40,
      powerPerLevel: 65,
    ),
    GearSlotDefinition(
      slot: GearSlot.warBanner,
      slotKey: 'war_banner',
      loadout: GearLoadout.war,
      assetPath: GameAssets.gearWarBanner,
      nameAr: 'راية النصر',
      nameEn: 'Victory Banner',
      roleAr: 'راية قيادية شاملة ترفع الهجوم والدفاع والحيوية معاً.',
      roleEn: 'Royal war banner boosting attack, defense, and vitality.',
      icon: LucideIcons.flag,
      baseCost: 950,
      baseAttackBps: 150,
      attackStepBps: 45,
      baseDefenseBps: 150,
      defenseStepBps: 45,
      baseVitalityBps: 150,
      vitalityStepBps: 45,
      powerPerLevel: 90,
    ),
  ];

  static const List<GearSlotDefinition> slots = devSlots;

  static const List<GearSlotDefinition> allSlots = <GearSlotDefinition>[
    ...devSlots,
    ...warSlots,
  ];

  static List<GearSlotDefinition> slotsForLoadout(GearLoadout loadout) =>
      loadout == GearLoadout.war ? warSlots : devSlots;

  static const List<ProfileAvatarOption> avatarOptions = <ProfileAvatarOption>[
    ProfileAvatarOption(
      id: 'exec_gold',
      labelAr: 'تنفيذي ذهبي',
      labelEn: 'Gold Executive',
      icon: LucideIcons.user,
      accentColor: AppColors.goldBright,
      assetPath: GameAssets.avatarExecGold,
    ),
    ProfileAvatarOption(
      id: 'exec_cyber',
      labelAr: 'خبير تقني',
      labelEn: 'Tech Mogul',
      icon: LucideIcons.shield,
      accentColor: AppColors.neonTechAccent,
      assetPath: GameAssets.avatarExecCyber,
    ),
    ProfileAvatarOption(
      id: 'exec_architect',
      labelAr: 'مطور عمراني',
      labelEn: 'City Architect',
      icon: LucideIcons.crown,
      accentColor: AppColors.goldPrimary,
      assetPath: GameAssets.avatarExecArchitect,
    ),
    ProfileAvatarOption(
      id: 'exec_strategist',
      labelAr: 'استراتيجي مالي',
      labelEn: 'Chief Strategist',
      icon: LucideIcons.award,
      accentColor: AppColors.statusSuccess,
      assetPath: GameAssets.avatarExecStrategist,
    ),
  ];

  static const List<ProfileTitleOption> titleOptions = <ProfileTitleOption>[
    ProfileTitleOption(
      key: 'founder',
      labelAr: 'المؤسس',
      labelEn: 'Founder',
      requiredHqLevel: 1,
    ),
    ProfileTitleOption(
      key: 'entrepreneur',
      labelAr: 'رائد أعمال',
      labelEn: 'Entrepreneur',
      requiredHqLevel: 5,
    ),
    ProfileTitleOption(
      key: 'tycoon',
      labelAr: 'قطب الأعمال',
      labelEn: 'Tycoon',
      requiredHqLevel: 10,
    ),
    ProfileTitleOption(
      key: 'magnate',
      labelAr: 'عملاق السوق',
      labelEn: 'Market Magnate',
      requiredHqLevel: 20,
    ),
    ProfileTitleOption(
      key: 'money_king',
      labelAr: 'ملك المال',
      labelEn: 'King of Money',
      requiredHqLevel: 30,
    ),
  ];

  static const List<ProfileFrameOption> frameOptions = <ProfileFrameOption>[
    ProfileFrameOption(
      key: 'bronze_edge',
      labelAr: 'إطار برونزي داكن',
      labelEn: 'Dark Bronze',
      requiredHqLevel: 1,
      borderColor: AppColors.borderGoldDark,
      glowColor: AppColors.borderGoldDark,
    ),
    ProfileFrameOption(
      key: 'dark_gold',
      labelAr: 'إطار الذهب الملكي',
      labelEn: 'Royal Gold',
      requiredHqLevel: 5,
      borderColor: AppColors.goldPrimary,
      glowColor: AppColors.goldBright,
    ),
    ProfileFrameOption(
      key: 'neon_matrix',
      labelAr: 'إطار النيون التقني',
      labelEn: 'Neon Matrix',
      requiredHqLevel: 10,
      borderColor: AppColors.neonTechAccent,
      glowColor: AppColors.neonTechAccent,
    ),
    ProfileFrameOption(
      key: 'sovereign_crown',
      labelAr: 'إطار السيادة الذهبي',
      labelEn: 'Sovereign Crown',
      requiredHqLevel: 20,
      borderColor: AppColors.goldBright,
      glowColor: AppColors.goldBright,
    ),
  ];

  static GearSlotDefinition bySlot(GearSlot slot) {
    for (final GearSlotDefinition def in allSlots) {
      if (def.slot == slot) {
        return def;
      }
    }
    return allSlots.first;
  }

  static GearSlot slotFromKey(String raw) {
    final String normalized = raw.trim().toLowerCase();
    for (final GearSlotDefinition def in allSlots) {
      if (def.slotKey == normalized) {
        return def.slot;
      }
    }
    return GearSlot.watch;
  }

  static GearRarity rarityForLevel(int level) {
    if (level >= 25) {
      return GearRarity.mythic;
    }
    if (level >= 17) {
      return GearRarity.legendary;
    }
    if (level >= 10) {
      return GearRarity.epic;
    }
    if (level >= 5) {
      return GearRarity.rare;
    }
    return GearRarity.common;
  }

  static GearRarity rarityFromKey(String? raw, {required int fallbackLevel}) {
    final String normalized = (raw ?? '').trim().toLowerCase();
    for (final GearRarity r in GearRarity.values) {
      if (r.name == normalized) {
        return r;
      }
    }
    return rarityForLevel(fallbackLevel);
  }

  static String rarityLabel(GearRarity rarity, {required bool isArabic}) {
    switch (rarity) {
      case GearRarity.common:
        return isArabic ? 'عادي' : 'Common';
      case GearRarity.rare:
        return isArabic ? 'نادر' : 'Rare';
      case GearRarity.epic:
        return isArabic ? 'ملحمي' : 'Epic';
      case GearRarity.legendary:
        return isArabic ? 'أسطوري' : 'Legendary';
      case GearRarity.mythic:
        return isArabic ? 'سيادي' : 'Mythic';
    }
  }

  static Color rarityColor(GearRarity rarity) {
    switch (rarity) {
      case GearRarity.common:
        return AppColors.textSecondary;
      case GearRarity.rare:
        return AppColors.statusInfo;
      case GearRarity.epic:
        return AppColors.neonTechAccent;
      case GearRarity.legendary:
        return AppColors.goldPrimary;
      case GearRarity.mythic:
        return AppColors.goldBright;
    }
  }

  static int estimateUpgradeCost(GearSlotDefinition def, int currentLevel) {
    final int clamped = currentLevel.clamp(1, maxGearLevel);
    if (clamped >= maxGearLevel) {
      return 0;
    }
    return (def.baseCost * math.pow(1.38, clamped - 1)).round();
  }

  static ProfileAvatarOption avatarById(String id) {
    final String clean = id.trim().toLowerCase();
    for (final ProfileAvatarOption option in avatarOptions) {
      if (option.id == clean) {
        return option;
      }
    }
    if (clean.startsWith('hero_')) {
      for (final HeroDefinition hero in HeroCatalog.heroes) {
        if (hero.heroKey.toLowerCase() == clean) {
          return ProfileAvatarOption(
            id: hero.heroKey,
            labelAr: hero.nameAr,
            labelEn: hero.nameEn,
            icon: LucideIcons.shield,
            accentColor: hero.rarity.color,
            assetPath: hero.assetPath,
          );
        }
      }
    }
    return avatarOptions.first;
  }

  static ProfileTitleOption titleByKey(String key) {
    for (final ProfileTitleOption option in titleOptions) {
      if (option.key == key) {
        return option;
      }
    }
    return titleOptions.first;
  }

  static ProfileFrameOption frameByKey(String key) {
    for (final ProfileFrameOption option in frameOptions) {
      if (option.key == key) {
        return option;
      }
    }
    return frameOptions.first;
  }
}
