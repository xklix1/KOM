import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum UnitType {
  infantry('infantry', LucideIcons.shield, AppColors.goldBright),
  snipers('snipers', LucideIcons.crosshair, AppColors.neonTechAccent),
  warMachines('war_machines', LucideIcons.rocket, AppColors.statusInfo),
  cargo('cargo', LucideIcons.truck, AppColors.statusSuccess);

  const UnitType(this.key, this.icon, this.accentColor);

  final String key;
  final IconData icon;
  final Color accentColor;

  String label({required bool isArabic}) {
    switch (this) {
      case UnitType.infantry:
        return isArabic ? 'المشاة' : 'Infantry';
      case UnitType.snipers:
        return isArabic ? 'القناصة' : 'Snipers';
      case UnitType.warMachines:
        return isArabic ? 'آلات الحرب' : 'War Machines';
      case UnitType.cargo:
        return isArabic ? 'فرق الشحن' : 'Cargo Teams';
    }
  }

  String get barracksBuildingKey {
    switch (this) {
      case UnitType.infantry:
        return 'infantry_barracks';
      case UnitType.snipers:
        return 'snipers_barracks';
      case UnitType.warMachines:
        return 'war_machines_barracks';
      case UnitType.cargo:
        return 'cargo_barracks';
    }
  }

  String barracksLabel({required bool isArabic}) {
    switch (this) {
      case UnitType.infantry:
        return isArabic ? 'ثكنة المشاة' : 'Infantry Barracks';
      case UnitType.snipers:
        return isArabic ? 'أكاديمية القناصة' : 'Sniper Academy';
      case UnitType.warMachines:
        return isArabic ? 'قاعدة آلات الحرب' : 'War Machines Base';
      case UnitType.cargo:
        return isArabic ? 'مرآب فرق الشحن' : 'Cargo Fleet Yard';
    }
  }

  String tacticalRole({required bool isArabic}) {
    switch (this) {
      case UnitType.infantry:
        return isArabic
            ? 'دفاع وحيوية عالية — يتفوق على آلات الحرب (+15%)'
            : 'High defense & vitality — counters War Machines (+15%)';
      case UnitType.snipers:
        return isArabic
            ? 'رماية واختراق بعيد المدى — يتفوق على المشاة (+15%)'
            : 'High-pierce ranged strikes — counters Infantry (+15%)';
      case UnitType.warMachines:
        return isArabic
            ? 'قوة ميكانيكية وجوية خاطفة — يتفوق على القناصة (+15%)'
            : 'Top speed & heavy firepower — counters Snipers (+15%)';
      case UnitType.cargo:
        return isArabic
            ? 'حصار السور والأفخاخ (+35%) وحمولة موارد قصوى'
            : 'Wall & traps siege (+35%) and maximum haul load';
    }
  }

  UnitType? get counters {
    switch (this) {
      case UnitType.infantry:
        return UnitType.warMachines;
      case UnitType.warMachines:
        return UnitType.snipers;
      case UnitType.snipers:
        return UnitType.infantry;
      case UnitType.cargo:
        return null;
    }
  }

  UnitType? get counteredBy {
    switch (this) {
      case UnitType.infantry:
        return UnitType.snipers;
      case UnitType.warMachines:
        return UnitType.infantry;
      case UnitType.snipers:
        return UnitType.warMachines;
      case UnitType.cargo:
        return null;
    }
  }

  double counterMultiplierAgainst(UnitType defender) {
    if (counters == defender) {
      return 1.15;
    }
    if (counteredBy == defender) {
      return 0.88;
    }
    return 1.0;
  }

  static UnitType fromKey(String? raw) {
    final String normalized = (raw ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'infantry':
      case 'guards':
        return UnitType.infantry;
      case 'snipers':
      case 'hackers':
        return UnitType.snipers;
      case 'war_machines':
      case 'warmachines':
      case 'media':
        return UnitType.warMachines;
      case 'cargo':
        return UnitType.cargo;
      default:
        return UnitType.infantry;
    }
  }

  static UnitType fromBarracksKey(String? buildingKey) {
    final String clean = (buildingKey ?? '').trim().toLowerCase();
    switch (clean) {
      case 'snipers_barracks':
      case 'hackers_barracks':
        return UnitType.snipers;
      case 'war_machines_barracks':
      case 'media_barracks':
        return UnitType.warMachines;
      case 'cargo_barracks':
        return UnitType.cargo;
      case 'infantry_barracks':
      case 'guards_barracks':
      default:
        return UnitType.infantry;
    }
  }
}

class UnitTierSpec {
  const UnitTierSpec({
    required this.unitType,
    required this.tier,
    required this.nameAr,
    required this.nameEn,
    required this.weaponAr,
    required this.weaponEn,
  });

  final UnitType unitType;
  final int tier;
  final String nameAr;
  final String nameEn;
  final String weaponAr;
  final String weaponEn;

  String localizedName({required bool isArabic}) => isArabic ? nameAr : nameEn;
  String localizedWeapon({required bool isArabic}) =>
      isArabic ? weaponAr : weaponEn;
  String? get assetPath => GameAssets.unitTierAsset(unitType.key, tier);
}

class UnitTierStats {
  const UnitTierStats({
    required this.unitType,
    required this.tier,
    required this.requiredHqLevel,
    required this.attack,
    required this.defense,
    required this.loadCapacity,
    required this.power,
    required this.trainCashCost,
    required this.trainSeconds,
    required this.healCashCost,
    this.vitality = 30,
    this.speed = 18,
    this.evasion = 12,
    this.trainFoodCost = 0,
    this.trainIronCost = 0,
    this.trainOilCost = 0,
    this.healFoodCost = 0,
    this.healIronCost = 0,
    this.healOilCost = 0,
  });

  final UnitType unitType;
  final int tier;
  final int requiredHqLevel;
  final int attack;
  final int defense;
  final int vitality;
  final int speed;
  final int evasion;
  final int loadCapacity;
  final int power;
  final int trainCashCost;
  final int trainSeconds;
  final int healCashCost;
  final int trainFoodCost;
  final int trainIronCost;
  final int trainOilCost;
  final int healFoodCost;
  final int healIronCost;
  final int healOilCost;

  /// Unit tiers unlock according to the matching class barracks building level
  /// (`1 + (tier - 1) * 3`, identical numeric cadence). Kept `requiredHqLevel`
  /// alongside for backward compatibility with existing tests & callers.
  int get requiredBarracksLevel => requiredHqLevel;

  ResourceBundle get trainCostBundle => ResourceBundle(
        cash: trainCashCost,
        food: trainFoodCost,
        iron: trainIronCost,
        oil: trainOilCost,
      );

  ResourceBundle get healCostBundle => ResourceBundle(
        cash: healCashCost,
        food: healFoodCost,
        iron: healIronCost,
        oil: healOilCost,
      );
}

enum TrapType {
  antiArmorTrap('anti_armor_trap', LucideIcons.rocket, AppColors.statusInfo),
  antiSniperTrap(
    'anti_sniper_trap',
    LucideIcons.radar,
    AppColors.neonTechAccent,
  ),
  antiInfantryTrap(
    'anti_infantry_trap',
    LucideIcons.shieldAlert,
    AppColors.goldPrimary,
  );

  const TrapType(this.key, this.icon, this.accentColor);

  final String key;
  final IconData icon;
  final Color accentColor;

  static const int cashCost = 75;
  static const int powerEach = 25;
  static ResourceBundle get unitCostBundle => ResourceEconomyCatalog.trapUnitCost;

  String label({required bool isArabic}) {
    switch (this) {
      case TrapType.antiArmorTrap:
        return isArabic ? 'مضادات دروع وطيران' : 'Anti-Armor & Air Defense';
      case TrapType.antiSniperTrap:
        return isArabic ? 'رادار تشويش وكشف قنص' : 'Anti-Sniper Recon Radar';
      case TrapType.antiInfantryTrap:
        return isArabic ? 'متاريس وألغام مشاة' : 'Anti-Infantry Mines';
    }
  }

  UnitType get effectiveAgainst {
    switch (this) {
      case TrapType.antiArmorTrap:
        return UnitType.warMachines;
      case TrapType.antiSniperTrap:
        return UnitType.snipers;
      case TrapType.antiInfantryTrap:
        return UnitType.infantry;
    }
  }

  String get assetPath => switch (this) {
        TrapType.antiArmorTrap => GameAssets.defenseAntiArmorTrap,
        TrapType.antiSniperTrap => GameAssets.defenseAntiSniperTrap,
        TrapType.antiInfantryTrap => GameAssets.defenseAntiInfantryTrap,
      };

  static TrapType fromKey(String? raw) {
    final String normalized = (raw ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'anti_armor_trap':
      case 'legal_trap':
        return TrapType.antiArmorTrap;
      case 'anti_sniper_trap':
      case 'media_trap':
        return TrapType.antiSniperTrap;
      case 'anti_infantry_trap':
      case 'financial_trap':
        return TrapType.antiInfantryTrap;
      default:
        return TrapType.antiInfantryTrap;
    }
  }
}

enum DefenseStructureType {
  securityWall('security_wall', LucideIcons.brickWall, 600),
  emergencyCenter('emergency_center', LucideIcons.heartPulse, 500),
  vault('vault', LucideIcons.vault, 550),
  hideout('hideout', LucideIcons.archive, 450);

  const DefenseStructureType(this.key, this.icon, this.baseUpgradeCost);

  final String key;
  final IconData icon;
  final int baseUpgradeCost;

  String label({required bool isArabic}) {
    switch (this) {
      case DefenseStructureType.securityWall:
        return isArabic ? 'السور الأمني' : 'Security Wall';
      case DefenseStructureType.emergencyCenter:
        return isArabic ? 'مركز الطوارئ' : 'Emergency Center';
      case DefenseStructureType.vault:
        return isArabic ? 'الخزنة' : 'Vault';
      case DefenseStructureType.hideout:
        return isArabic ? 'المخبأ' : 'Hideout';
    }
  }

  int nextUpgradeCost(int currentLevel) {
    if (currentLevel >= 30) {
      return 0;
    }
    return (baseUpgradeCost * math.pow(1.34, currentLevel - 1)).round();
  }

  ResourceBundle nextUpgradeResourceCost(int currentLevel) {
    if (currentLevel >= 30) {
      return ResourceBundle.zero;
    }
    return ResourceEconomyCatalog.defenseStructureCost(
      nextLevel: currentLevel + 1,
      cashCost: nextUpgradeCost(currentLevel),
    );
  }

  String get assetPath => switch (this) {
        DefenseStructureType.securityWall => GameAssets.defenseSecurityWall,
        DefenseStructureType.emergencyCenter =>
          GameAssets.defenseEmergencyCenter,
        DefenseStructureType.vault => GameAssets.defenseVault,
        DefenseStructureType.hideout => GameAssets.defenseHideout,
      };
}

class PeaceShieldOption {
  const PeaceShieldOption({
    required this.hours,
    required this.bullionCost,
  });

  final int hours;
  final int bullionCost;
}

enum CityBuffKind {
  antiSpy,
  attack,
  defense,
}

class CityBuffOption {
  const CityBuffOption({
    required this.buffKey,
    required this.kind,
    required this.hours,
    required this.boostPct,
    required this.bullionCost,
    required this.titleAr,
    required this.titleEn,
  });

  final String buffKey;
  final CityBuffKind kind;
  final int hours;
  final int boostPct;
  final int bullionCost;
  final String titleAr;
  final String titleEn;
}

enum MarchType {
  spy('spy', LucideIcons.eye, AppColors.statusInfo, 3),
  attack('attack', LucideIcons.swords, AppColors.statusDanger, 6),
  gather('gather', LucideIcons.truck, AppColors.statusSuccess, 7),
  rally('rally', LucideIcons.users, AppColors.goldBright, 6),
  camp('camp', LucideIcons.tent, Color(0xFF10B981), 6),
  reinforce('reinforce', LucideIcons.shieldPlus, Color(0xFF22C55E), 5);

  const MarchType(this.key, this.icon, this.accentColor, this.secondsPerTile);

  final String key;
  final IconData icon;
  final Color accentColor;
  final int secondsPerTile;

  String label({required bool isArabic}) {
    switch (this) {
      case MarchType.spy:
        return isArabic ? 'استطلاع وتجسس' : 'Recon / Spy';
      case MarchType.attack:
        return isArabic ? 'هجوم مباشر' : 'Direct Attack';
      case MarchType.gather:
        return isArabic ? 'استخراج موارد' : 'Resource Gather';
      case MarchType.rally:
        return isArabic ? 'حشد جماعي' : 'Alliance Rally';
      case MarchType.camp:
        return isArabic ? 'احتلال وتخييم' : 'Occupy / Camp';
      case MarchType.reinforce:
        return isArabic ? 'دعم الحليف' : 'Reinforce Ally';
    }
  }

  static MarchType fromKey(String? raw) {
    final String normalized = (raw ?? '').trim().toLowerCase();
    for (final MarchType value in MarchType.values) {
      if (value.key == normalized) {
        return value;
      }
    }
    return MarchType.attack;
  }
}

final class CombatCatalog {
  const CombatCatalog._();

  static const int minTier = 1;
  static const int maxTier = 10;

  static const List<PeaceShieldOption> peaceShieldOptions = <PeaceShieldOption>[
    PeaceShieldOption(hours: 8, bullionCost: 25),
    PeaceShieldOption(hours: 24, bullionCost: 60),
    PeaceShieldOption(hours: 72, bullionCost: 150),
  ];

  static const List<CityBuffOption> cityBuffOptions = <CityBuffOption>[
    CityBuffOption(
      buffKey: 'anti_spy_8h',
      kind: CityBuffKind.antiSpy,
      hours: 8,
      boostPct: 0,
      bullionCost: 20,
      titleAr: 'مضاد تجسس 8س',
      titleEn: '8h Anti-Spy',
    ),
    CityBuffOption(
      buffKey: 'anti_spy_24h',
      kind: CityBuffKind.antiSpy,
      hours: 24,
      boostPct: 0,
      bullionCost: 45,
      titleAr: 'مضاد تجسس 24س',
      titleEn: '24h Anti-Spy',
    ),
    CityBuffOption(
      buffKey: 'atk_boost_15_8h',
      kind: CityBuffKind.attack,
      hours: 8,
      boostPct: 15,
      bullionCost: 30,
      titleAr: 'هجوم +15% (8س)',
      titleEn: 'Attack +15% (8h)',
    ),
    CityBuffOption(
      buffKey: 'atk_boost_25_24h',
      kind: CityBuffKind.attack,
      hours: 24,
      boostPct: 25,
      bullionCost: 75,
      titleAr: 'هجوم +25% (24س)',
      titleEn: 'Attack +25% (24h)',
    ),
    CityBuffOption(
      buffKey: 'def_boost_15_8h',
      kind: CityBuffKind.defense,
      hours: 8,
      boostPct: 15,
      bullionCost: 30,
      titleAr: 'دفاع +15% (8س)',
      titleEn: 'Defense +15% (8h)',
    ),
    CityBuffOption(
      buffKey: 'def_boost_25_24h',
      kind: CityBuffKind.defense,
      hours: 24,
      boostPct: 25,
      bullionCost: 75,
      titleAr: 'دفاع +25% (24س)',
      titleEn: 'Defense +25% (24h)',
    ),
  ];

  static UnitTierStats statsFor(UnitType type, int tier) {
    final int safeTier = tier.clamp(minTier, maxTier);
    final int requiredHqLevel = 1 + (safeTier - 1) * 3;
    final double mult = math.pow(1.38, safeTier - 1).toDouble();

    int healOf(int trainCost) =>
        trainCost > 0 ? math.max(5, trainCost ~/ 3) : 0;

    switch (type) {
      case UnitType.infantry:
        final double costMult = math.pow(1.32, safeTier - 1).toDouble();
        const List<int> infantryPowerCurve = <int>[
          2, 4, 8, 14, 24, 38, 58, 85, 120, 165,
        ];
        final int cost = (90 * costMult).round();
        final int food = (80 * costMult).round();
        final int iron = safeTier >= 2 ? (55 * costMult).round() : 0;
        final int oil = safeTier >= 3 ? (16 * costMult).round() : 0;
        return UnitTierStats(
          unitType: type,
          tier: safeTier,
          requiredHqLevel: requiredHqLevel,
          attack: (14 * mult).round(),
          defense: (22 * mult).round(),
          vitality: (42 * mult).round(),
          speed: 18 + (safeTier - 1) * 4,
          evasion: 12 + (safeTier - 1) * 3,
          loadCapacity: (32 * mult).round(),
          power: infantryPowerCurve[safeTier - 1],
          trainCashCost: cost,
          trainSeconds: 10 + safeTier * 8,
          healCashCost: math.max(15, cost ~/ 3),
          trainFoodCost: food,
          trainIronCost: iron,
          trainOilCost: oil,
          healFoodCost: healOf(food),
          healIronCost: healOf(iron),
          healOilCost: healOf(oil),
        );
      case UnitType.snipers:
        const List<int> snipersPowerCurve = <int>[
          2, 4, 8, 15, 25, 40, 60, 88, 125, 170,
        ];
        final double costMult = math.pow(1.32, safeTier - 1).toDouble();
        final int cost = (110 * costMult).round();
        final int food = (45 * costMult).round();
        final int iron = safeTier >= 2 ? (25 * costMult).round() : 0;
        final int oil = safeTier >= 3 ? (38 * costMult).round() : 0;
        return UnitTierStats(
          unitType: type,
          tier: safeTier,
          requiredHqLevel: requiredHqLevel,
          attack: (23 * mult).round(),
          defense: (13 * mult).round(),
          vitality: (28 * mult).round(),
          speed: 26 + (safeTier - 1) * 5,
          evasion: 20 + (safeTier - 1) * 4,
          loadCapacity: (22 * mult).round(),
          power: snipersPowerCurve[safeTier - 1],
          trainCashCost: cost,
          trainSeconds: 12 + safeTier * 9,
          healCashCost: math.max(15, cost ~/ 3),
          trainFoodCost: food,
          trainIronCost: iron,
          trainOilCost: oil,
          healFoodCost: healOf(food),
          healIronCost: healOf(iron),
          healOilCost: healOf(oil),
        );
      case UnitType.warMachines:
        const List<int> warMachinesPowerCurve = <int>[
          2, 4, 8, 14, 24, 38, 58, 85, 120, 165,
        ];
        final double costMult = math.pow(1.32, safeTier - 1).toDouble();
        final int cost = (100 * costMult).round();
        final int food = (70 * costMult).round();
        final int iron = safeTier >= 2 ? (30 * costMult).round() : 0;
        final int oil = safeTier >= 3 ? (18 * costMult).round() : 0;
        return UnitTierStats(
          unitType: type,
          tier: safeTier,
          requiredHqLevel: requiredHqLevel,
          attack: (19 * mult).round(),
          defense: (15 * mult).round(),
          vitality: (32 * mult).round(),
          speed: 32 + (safeTier - 1) * 6,
          evasion: 28 + (safeTier - 1) * 5,
          loadCapacity: (26 * mult).round(),
          power: warMachinesPowerCurve[safeTier - 1],
          trainCashCost: cost,
          trainSeconds: 11 + safeTier * 8,
          healCashCost: math.max(15, cost ~/ 3),
          trainFoodCost: food,
          trainIronCost: iron,
          trainOilCost: oil,
          healFoodCost: healOf(food),
          healIronCost: healOf(iron),
          healOilCost: healOf(oil),
        );
      case UnitType.cargo:
        const List<int> cargoPowerCurve = <int>[
          2, 3, 6, 11, 19, 30, 46, 68, 96, 132,
        ];
        final double costMult = math.pow(1.30, safeTier - 1).toDouble();
        final int cost = (80 * costMult).round();
        final int food = (50 * costMult).round();
        final int iron = safeTier >= 2 ? (50 * costMult).round() : 0;
        final int oil = safeTier >= 3 ? (32 * costMult).round() : 0;
        return UnitTierStats(
          unitType: type,
          tier: safeTier,
          requiredHqLevel: requiredHqLevel,
          attack: (10 * mult).round(),
          defense: (14 * mult).round(),
          vitality: (36 * mult).round(),
          speed: 14 + (safeTier - 1) * 3,
          evasion: 8 + (safeTier - 1) * 2,
          loadCapacity: (300 * mult).round(),
          power: cargoPowerCurve[safeTier - 1],
          trainCashCost: cost,
          trainSeconds: 9 + safeTier * 6,
          healCashCost: math.max(10, cost ~/ 3),
          trainFoodCost: food,
          trainIronCost: iron,
          trainOilCost: oil,
          healFoodCost: healOf(food),
          healIronCost: healOf(iron),
          healOilCost: healOf(oil),
        );
    }
  }

  static UnitTierSpec tierSpec(UnitType type, int tier) {
    final int safeTier = tier.clamp(1, 10);
    return _unitTierSpecs[type]![safeTier - 1];
  }

  static const Map<UnitType, List<UnitTierSpec>> _unitTierSpecs =
      <UnitType, List<UnitTierSpec>>{
    UnitType.infantry: <UnitTierSpec>[
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 1,
        nameAr: 'جندي مسدس تكتيكي',
        nameEn: 'Tactical Pistol Soldier',
        weaponAr: 'مسدس تكتيكي خفيف للاشتباك الأولي',
        weaponEn: 'Compact semi-auto tactical pistol for perimeter defense',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 2,
        nameAr: 'جندي رشاش خفيف',
        nameEn: 'Light SMG Trooper',
        weaponAr: 'رشاش خفيف سريع الطلقات للمناورة الحضرية',
        weaponEn: 'High-rate submachine gun for agile urban skirmishes',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 3,
        nameAr: 'جندي بندقية صيد قتالية',
        nameEn: 'Combat Shotgunner',
        weaponAr: 'بندقية اقتحام قريبة المدى بضرر انفجاري مركز',
        weaponEn: 'Pump-action combat shotgun built for close-range breaching',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 4,
        nameAr: 'جندي بندقية اقتحام',
        nameEn: 'Assault Rifleman',
        weaponAr: 'بندقية هجومية متوازنة مع خوذة ومناظير قتال',
        weaponEn: 'Modular assault carbine with full tactical plate rig',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 5,
        nameAr: 'جندي درع وبندقية متطورة',
        nameEn: 'Shielded Vanguard',
        weaponAr: 'درع باليستي مقوى مع بندقية اقتحام أمامية',
        weaponEn: 'Heavy ballistic riot shield paired with tactical carbine',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 6,
        nameAr: 'جندي رشاش ثقيل',
        nameEn: 'Heavy Machine Gunner',
        weaponAr: 'رشاش ثقيل بشريط ذخيرة لتغطية النيران الكثيفة',
        weaponEn: 'Belt-fed squad heavy machine gun delivering suppressive fire',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 7,
        nameAr: 'مقاتل قاذف قنابل',
        nameEn: 'Grenadier Commando',
        weaponAr: 'قاذف قنابل دوار لاختراق التحصينات المتقدمة',
        weaponEn: 'Multi-shot rotary grenade launcher for bunker clearing',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 8,
        nameAr: 'جندي مضاد للدروع',
        nameEn: 'Anti-Armor Trooper',
        weaponAr: 'قاذف صواريخ محمول لتدمير المدرعات والدبابات',
        weaponEn: 'Shoulder-fired anti-armor rocket launcher targeting heavy plating',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 9,
        nameAr: 'جندي قوات خاصة متقدم',
        nameEn: 'Special Forces Operative',
        weaponAr: 'عتاد ليلي رباعي وبندقية اقتحام كاتمة متطورة',
        weaponEn: 'Quad-optic night vision and customized suppressed assault rifle',
      ),
      UnitTierSpec(
        unitType: UnitType.infantry,
        tier: 10,
        nameAr: 'نخبة المشاة المدرعة',
        nameEn: 'Armored Juggernaut Elite',
        weaponAr: 'درع هيكلي فائق الصلابة ومدفع اقتحام ثقيل',
        weaponEn: 'Full powered exo-ballistic armor and heavy rotary cannon',
      ),
    ],
    UnitType.snipers: <UnitTierSpec>[
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 1,
        nameAr: 'رامي كشافة',
        nameEn: 'Scout Marksman',
        weaponAr: 'بندقية استطلاع خفيفة لتثبيت الرماية الأولية',
        weaponEn: 'Light recon carbine suited for rooftop observation and fire',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 2,
        nameAr: 'قناص ميداني',
        nameEn: 'Field Sniper',
        weaponAr: 'بندقية قنص ميدانية بمنظار بصري قياسي',
        weaponEn: 'Bolt-action field sniper rifle with precision medium optic',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 3,
        nameAr: 'قناص بندقية طويلة',
        nameEn: 'Long-Rifle Marksman',
        weaponAr: 'بندقية بسبطانة طويلة لمدى إصابة أبعد ودقة أعلى',
        weaponEn: 'Long-barrel fluted marksman rifle extending effective lethal range',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 4,
        nameAr: 'قناص تمويه غابي',
        nameEn: 'Woodland Ghillie Sniper',
        weaponAr: 'بدلة تمويه متكاملة لإخفاء الموقع وتفادي الرد',
        weaponEn: 'Camouflage ghillie wrap reducing detection during ranged engagement',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 5,
        nameAr: 'قناص منظار ليلي',
        nameEn: 'Night-Optic Sniper',
        weaponAr: 'منظار رؤية ليلية متقدم للاشتباك في العتمة الكاملة',
        weaponEn: 'Low-light illuminated night-vision scope for nocturnal strikes',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 6,
        nameAr: 'قناص عيار ثقيل',
        nameEn: 'Heavy Caliber Sniper',
        weaponAr: 'بندقية عيار ثقيل خارقة للدروع والتحصينات',
        weaponEn: 'Large-caliber anti-materiel sniper rifle piercing heavy plates',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 7,
        nameAr: 'قناص صامت متخفٍ',
        nameEn: 'Silenced Stealth Sniper',
        weaponAr: 'بندقية كاتمة مدمجة للقضاء على الأهداف دون أثر',
        weaponEn: 'Integrally suppressed covert sniper system with zero flash',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 8,
        nameAr: 'قناص استطلاع حراري',
        nameEn: 'Thermal Recon Sniper',
        weaponAr: 'منظار حراري مع وحدة رصد ليزري بعيد المدى',
        weaponEn: 'Digital thermal imaging optics paired with tripod laser rangefinder',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 9,
        nameAr: 'قناص عمليات خاصة',
        nameEn: 'Spec-Ops Ghost Sniper',
        weaponAr: 'خوذة استشعار طيفية وبندقية كربونية خفيفة الدقة',
        weaponEn: 'Spectral visor stealth armor with custom carbon-fiber precision rifle',
      ),
      UnitTierSpec(
        unitType: UnitType.snipers,
        tier: 10,
        nameAr: 'قناص الشبح الكهرومغناطيسي',
        nameEn: 'Electromagnetic Ghost Sniper',
        weaponAr: 'مدفع قنص كهرومغناطيسي مزدوج المسار بأقصى اختراق',
        weaponEn: 'Twin-rail electromagnetic sniper cannon delivering hypersonic pierce',
      ),
    ],
    UnitType.warMachines: <UnitTierSpec>[
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 1,
        nameAr: 'مركبة استطلاع مسلحة',
        nameEn: 'Armed Recon Vehicle',
        weaponAr: 'عربة دفع رباعي مصفحة برشاش سقف دوار',
        weaponEn: '4x4 armored tactical scout vehicle with roof-mounted ring gun',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 2,
        nameAr: 'مدرعة قتالية خفيفة',
        nameEn: 'Light Armored Carrier',
        weaponAr: 'ناقلة قتالية بست عجلات ومدفع آلي سريع',
        weaponEn: '6x6 wheeled infantry fighting carrier with compact autocannon',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 3,
        nameAr: 'مدفعية متحركة',
        nameEn: 'Self-Propelled Artillery',
        weaponAr: 'مدفع هاوتزر مجنزر لقصف الأهداف المتحصنة عن بعد',
        weaponEn: 'Tracked mobile howitzer cannon providing long-range fire support',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 4,
        nameAr: 'دبابة خفيفة',
        nameEn: 'Light Combat Tank',
        weaponAr: 'دبابة سريعة المناورة بدروع تفاعلية ومدفع متوسط',
        weaponEn: 'Agile tracked light tank built for flanking and rapid armor thrusts',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 5,
        nameAr: 'راجمة صواريخ تكتيكية',
        nameEn: 'Tactical Rocket Launcher',
        weaponAr: 'راجمة متعددة الفوهات لإمطار ساحة القتال بالصواريخ',
        weaponEn: 'Multi-tube tactical rocket artillery saturating wide target zones',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 6,
        nameAr: 'مروحية هجومية',
        nameEn: 'Attack Helicopter',
        weaponAr: 'مروحية إسناد مزودة بصواريخ موجهة ومدفع أمامي',
        weaponEn: 'Twin-turbine combat gunship armed with rocket pods and chin cannon',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 7,
        nameAr: 'دبابة قتال رئيسية',
        nameEn: 'Main Battle Tank',
        weaponAr: 'دبابة قتال ثقيلة بدروع مركبة ومدفع عيار رئيسي',
        weaponEn: 'Heavy composite-armored Main Battle Tank dominating ground engagements',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 8,
        nameAr: 'منظومة صواريخ ثقيلة',
        nameEn: 'Heavy Missile System',
        weaponAr: 'بطارية صواريخ تكتيكية ثقيلة بعيدة المدى عالية التدمير',
        weaponEn: '8x8 transporter-erector launcher firing heavy long-range missiles',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 9,
        nameAr: 'طائرة مقاتلة نفاثة',
        nameEn: 'Supersonic Jet Fighter',
        weaponAr: 'مقاتلة نفاثة للتفوق الجوي والضربات الخاطفة',
        weaponEn: 'Twin-engine supersonic stealth fighter commanding the skies',
      ),
      UnitTierSpec(
        unitType: UnitType.warMachines,
        tier: 10,
        nameAr: 'قاذفة شبح استراتيجية',
        nameEn: 'Strategic Stealth Bomber',
        weaponAr: 'قاذفة شبح استراتيجية بحمولة تدميرية شاملة',
        weaponEn: 'Flying-wing strategic stealth bomber unleashing devastating payloads',
      ),
    ],
    UnitType.cargo: <UnitTierSpec>[
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 1,
        nameAr: 'عربة نقل سريعة',
        nameEn: 'Fast Courier Van',
        weaponAr: 'فان حضري مصفح لجمع الموارد والغنائم بسرعة',
        weaponEn: 'Compact armored courier utility van for agile resource runs',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 2,
        nameAr: 'شاحنة خفيفة',
        nameEn: 'Light Supply Truck',
        weaponAr: 'شاحنة دفع رباعي لصناديق الإمداد والمعدات الخفيفة',
        weaponEn: '4x4 rugged supply pickup engineered for field haul capacity',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 3,
        nameAr: 'شاحنة لوجستية',
        nameEn: 'Logistics Haul Truck',
        weaponAr: 'شاحنة نقل 6×6 لخطوط الإمداد الطويلة عبر الخريطة',
        weaponEn: '6x6 covered logistics lorry built for sustained resource extraction',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 4,
        nameAr: 'ناقلة مدرعة',
        nameEn: 'Armored Transport Carrier',
        weaponAr: 'ناقلة مصفحة لحماية السبائك والسيولة والغنائم الثمينة',
        weaponEn: 'Reinforced vault-plated carrier protecting high-value loot convoys',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 5,
        nameAr: 'شاحنة ثقيلة',
        nameEn: 'Heavy Cargo Truck',
        weaponAr: 'رأس جر ثقيل مزدوج المحاور بحاويات إمداد ضخمة',
        weaponEn: 'Heavy-duty twin-axle tractor hauling armored cargo containers',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 6,
        nameAr: 'قاطرة معدات',
        nameEn: 'Heavy Equipment Hauler',
        weaponAr: 'شاحنة 8×8 مع رافعة شحن لإمداد الجبهات الثقيلة',
        weaponEn: '8x8 mechanical boom flatbed transporting heavy vault modules',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 7,
        nameAr: 'عربة اختراق وحصار',
        nameEn: 'Siege Breacher Vehicle',
        weaponAr: 'مدق فولاذي أمامي لتحطيم الأسوار وتجاوز المتاريس',
        weaponEn: 'Plow-ram armored engineering rig built to shatter city walls',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 8,
        nameAr: 'ناقلة ثقيلة',
        nameEn: 'Heavy Super-Hauler',
        weaponAr: 'ناقلة عملاقة بأبراج حماية مضاعفة لقوافل الموارد الكبرى',
        weaponEn: 'Ultra-wide turreted super-hauler moving twin vault containers',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 9,
        nameAr: 'قافلة حصار مصفحة',
        nameEn: 'Armored Siege Convoy',
        weaponAr: 'مركبة حصار كاملة التدريع بمقدمة اقتحام ثقيلة',
        weaponEn: 'Fortified multi-track siege convoy with heavy angled prow plow',
      ),
      UnitTierSpec(
        unitType: UnitType.cargo,
        tier: 10,
        nameAr: 'قاطرة الإمداد العملاقة',
        nameEn: 'Mega Supply Crawler',
        weaponAr: 'زاحفة عملاقة بأقصى سعة تحميل ومصدات حصار هيدروليكية',
        weaponEn: 'Colossal multi-track supply crawler with maximum siege & haul power',
      ),
    ],
  };
}

class SquadEvaluation {
  const SquadEvaluation({
    required this.totalUnits,
    required this.totalAttack,
    required this.totalDefense,
    required this.totalLoadCapacity,
    required this.totalPower,
    this.totalVitality = 0,
    this.averageSpeed = 0.0,
    this.averageEvasion = 0.0,
  });

  final int totalUnits;
  final int totalAttack;
  final int totalDefense;
  final int totalVitality;
  final double averageSpeed;
  final double averageEvasion;
  final int totalLoadCapacity;
  final int totalPower;
}

final class CombatCalculator {
  const CombatCalculator._();

  static SquadEvaluation evaluateSquad(List<UnitOrderEntry> entries) {
    int units = 0;
    int atk = 0;
    int def = 0;
    int vit = 0;
    int spdWeighted = 0;
    int evaWeighted = 0;
    int load = 0;
    int power = 0;

    for (final UnitOrderEntry entry in entries) {
      if (entry.count <= 0) {
        continue;
      }
      final UnitTierStats stats =
          CombatCatalog.statsFor(entry.unitType, entry.tier);
      units += entry.count;
      atk += stats.attack * entry.count;
      def += stats.defense * entry.count;
      vit += stats.vitality * entry.count;
      spdWeighted += stats.speed * entry.count;
      evaWeighted += stats.evasion * entry.count;
      load += stats.loadCapacity * entry.count;
      power += stats.power * entry.count;
    }

    return SquadEvaluation(
      totalUnits: units,
      totalAttack: atk,
      totalDefense: def,
      totalVitality: vit,
      averageSpeed: units > 0 ? spdWeighted / units : 0.0,
      averageEvasion: units > 0 ? evaWeighted / units : 0.0,
      totalLoadCapacity: load,
      totalPower: power,
    );
  }

  static Duration estimateTravelDuration({
    required MapCoord origin,
    required MapCoord target,
    required MarchType marchType,
  }) {
    final double distance = math.max(1.0, origin.distanceTo(target));
    final int secs =
        (distance * marchType.secondsPerTile).round().clamp(8, 600);
    return Duration(seconds: secs);
  }

  static Duration estimateGatherDuration({
    required int targetCap,
    required int tileLevel,
    int gatherSpeedBps = 0,
  }) {
    if (targetCap <= 0) {
      return Duration.zero;
    }
    final double rate =
        (8.0 + tileLevel * 4.0) * (1.0 + (gatherSpeedBps / 10000.0));
    final int secs = (targetCap / math.max(1.0, rate)).ceil().clamp(15, 1800);
    return Duration(seconds: secs);
  }
}
