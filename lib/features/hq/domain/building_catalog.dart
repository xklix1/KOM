import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum BuildingArchetype {
  parentHq,
  kiosk,
  coffeeCart,
  farm,
  supermarket,
  softwareCompany,
  shippingCompany,
  support,
  expansion,
  resource,
  military,
}

class BuildingDefinition {
  const BuildingDefinition({
    required this.buildingKey,
    required this.archetype,
    required this.assetPath,
    required this.nameAr,
    required this.nameEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.tier,
    required this.baseCashCost,
    required this.baseDurationSeconds,
    required this.mapPosition,
    required this.footprintSize,
    required this.accentColor,
    required this.icon,
    this.maxLevel = BuildingCatalog.maxBuildingLevel,
    this.requiredHqLevel = 1,
    this.isExpansion = false,
    this.isSupport = false,
    this.isMilitary = false,
    this.producedResource,
  });

  final String buildingKey;
  final BuildingArchetype archetype;
  final String assetPath;
  final String nameAr;
  final String nameEn;
  final String descriptionAr;
  final String descriptionEn;
  final int tier;
  final int baseCashCost;
  final int baseDurationSeconds;
  final Offset mapPosition;
  final Size footprintSize;
  final Color accentColor;
  final IconData icon;
  final int maxLevel;
  final int requiredHqLevel;
  final bool isExpansion;
  final bool isSupport;
  final bool isMilitary;
  final GameResourceType? producedResource;
}

class UpgradePreview {
  const UpgradePreview({
    required this.targetLevel,
    required this.cashCost,
    required this.durationSeconds,
    this.foodCost = 0,
    this.ironCost = 0,
    this.oilCost = 0,
  });

  final int targetLevel;
  final int cashCost;
  final int durationSeconds;
  final int foodCost;
  final int ironCost;
  final int oilCost;

  ResourceBundle get costBundle => ResourceBundle(
        cash: cashCost,
        food: foodCost,
        iron: ironCost,
        oil: oilCost,
      );
}

class SupportBuildingDefinition {
  const SupportBuildingDefinition({
    required this.buildingKey,
    required this.assetPath,
    required this.nameAr,
    required this.nameEn,
    required this.roleAr,
    required this.roleEn,
    required this.requiredHqLevel,
    required this.accentColor,
    required this.icon,
  });

  final String buildingKey;
  final String assetPath;
  final String nameAr;
  final String nameEn;
  final String roleAr;
  final String roleEn;
  final int requiredHqLevel;
  final Color accentColor;
  final IconData icon;
}

final class BuildingCatalog {
  const BuildingCatalog._();

  static const int maxBuildingLevel = 30;

  static const List<BuildingDefinition> starterBuildings = <BuildingDefinition>[
    BuildingDefinition(
      buildingKey: 'parent_hq',
      archetype: BuildingArchetype.parentHq,
      assetPath: GameAssets.buildingParentHq,
      nameAr: 'الشركة الأم',
      nameEn: 'Parent Company HQ',
      descriptionAr:
          'المبنى المحوري في قلب المدينة؛ يحدد سقف مستوى باقي المباني ويفتح المراحل الاستراتيجية عبر 30 مستوى.',
      descriptionEn:
          'Core command skyscraper of the empire. Sets the max level cap for all other facilities across 30 levels.',
      tier: 1,
      baseCashCost: 1200,
      baseDurationSeconds: 45,
      mapPosition: Offset(768, 492),
      footprintSize: Size(340, 310),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.crown,
    ),
    BuildingDefinition(
      buildingKey: 'corporate_bank',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingCorporateBank,
      nameAr: 'البنك',
      nameEn: 'Bank',
      descriptionAr:
          'المبنى المالي الرئيسي والوحيد لتوليد الكاش في المدينة — يولّد الكاش تلقائياً كل ساعة حسب مستواه.',
      descriptionEn:
          'Primary financial hub of the city — generates Cash automatically every hour based on level.',
      tier: 1,
      baseCashCost: 500,
      baseDurationSeconds: 30,
      mapPosition: Offset(422, 352),
      footprintSize: Size(205, 180),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.landmark,
      requiredHqLevel: 1,
      producedResource: GameResourceType.cash,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'farm',
      archetype: BuildingArchetype.farm,
      assetPath: GameAssets.buildingFarm,
      nameAr: 'المزرعة',
      nameEn: 'Farm',
      descriptionAr:
          'منشأة زراعية أيزومترية حديثة تؤمّن الإمداد الغذائي المستمر لتدريب القوات وتوسيع المدينة.',
      descriptionEn:
          'Modern agricultural hub anchoring continuous Food supply chains for troop training and city expansion.',
      tier: 1,
      baseCashCost: 600,
      baseDurationSeconds: 35,
      mapPosition: Offset(614, 2312),
      footprintSize: Size(205, 180),
      accentColor: AppColors.statusSuccess,
      icon: LucideIcons.sprout,
      requiredHqLevel: 1,
      producedResource: GameResourceType.food,
    ),
  ];

  static const List<BuildingDefinition> supportPlayableBuildings =
      <BuildingDefinition>[
    BuildingDefinition(
      buildingKey: 'hr_office',
      archetype: BuildingArchetype.support,
      assetPath: GameAssets.buildingHrOffice,
      nameAr: 'قاعدة تجنيد الأبطال',
      nameEn: 'Hero Recruitment Base',
      descriptionAr:
          'مقر استدعاء وتجنيد القادة والأبطال الأسطوريين عبر السحب اليومي المجاني أو المفاتيح أو السبائك.',
      descriptionEn:
          'Hero recruitment hall for summoning commanders and collecting hero shards via daily free draws, keys, or Bullion.',
      tier: 1,
      baseCashCost: 1800,
      baseDurationSeconds: 90,
      mapPosition: Offset(1114, 352),
      footprintSize: Size(205, 180),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.sparkles,
      requiredHqLevel: 2,
      isSupport: true,
    ),
    BuildingDefinition(
      buildingKey: 'research_center',
      archetype: BuildingArchetype.support,
      assetPath: GameAssets.buildingResearchCenter,
      nameAr: 'مركز الأبحاث',
      nameEn: 'Research Center',
      descriptionAr:
          'منشأة بحث وتطوير تعزز القوة العسكرية والدفاع وفن الحرب وكفاءة الاقتصاد عبر تقنيات المجموعة.',
      descriptionEn:
          'R&D complex boosting military combat stats, defense, art of war, and corporate efficiency.',
      tier: 2,
      baseCashCost: 3500,
      baseDurationSeconds: 180,
      mapPosition: Offset(284, 545),
      footprintSize: Size(200, 176),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.cpu,
      requiredHqLevel: 4,
      isSupport: true,
    ),
    BuildingDefinition(
      buildingKey: 'gear_workshop',
      archetype: BuildingArchetype.support,
      assetPath: GameAssets.buildingGearWorkshop,
      nameAr: 'ورشة العتاد',
      nameEn: 'Gear Workshop',
      descriptionAr:
          'مركز تجهيز وتطوير عتاد التطوير وعتاد الحرب وتركيب الكريستالات القتالية.',
      descriptionEn:
          'Artisan forge refining development & war gear sets and socketing combat crystals.',
      tier: 2,
      baseCashCost: 6500,
      baseDurationSeconds: 320,
      mapPosition: Offset(1252, 545),
      footprintSize: Size(200, 176),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.wrench,
      requiredHqLevel: 5,
      isSupport: true,
    ),
    BuildingDefinition(
      buildingKey: 'alliance_hq',
      archetype: BuildingArchetype.support,
      assetPath: GameAssets.buildingAllianceHq,
      nameAr: 'مقر التحالف',
      nameEn: 'Alliance Citadel',
      descriptionAr:
          'مركز تنسيق التعاون والتحالفات والحشود المشتركة بين اللاعبين.',
      descriptionEn:
          'Diplomatic and coalition hub organizing alliance operations and rallies.',
      tier: 2,
      baseCashCost: 5200,
      baseDurationSeconds: 260,
      mapPosition: Offset(422, 738),
      footprintSize: Size(200, 176),
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.shield,
      requiredHqLevel: 6,
      isSupport: true,
    ),
    BuildingDefinition(
      buildingKey: 'storage',
      archetype: BuildingArchetype.support,
      assetPath: GameAssets.buildingStorage,
      nameAr: 'المخزن الرئيسي',
      nameEn: 'Main Storage',
      descriptionAr:
          'منشأة تخزين وحفظ متقدمة لحماية الموارد والمخرجات والسيولة الاحتياطية.',
      descriptionEn:
          'Fortified reserve facility safeguarding corporate outputs and inventory.',
      tier: 2,
      baseCashCost: 5800,
      baseDurationSeconds: 260,
      mapPosition: Offset(1114, 738),
      footprintSize: Size(200, 176),
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.vault,
      requiredHqLevel: 6,
      isSupport: true,
    ),
  ];

  static const List<BuildingDefinition> expansionBuildings =
      <BuildingDefinition>[
    BuildingDefinition(
      buildingKey: 'hospital',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingHospital,
      nameAr: 'المستشفى',
      nameEn: 'Executive Hospital',
      descriptionAr:
          'مركز طبي متقدم يرفع سعة استقبال الجرحى وسرعة علاج القوات بعد المعارك.',
      descriptionEn:
          'Flagship medical complex increasing wounded troop capacity and trauma recovery speed.',
      tier: 2,
      baseCashCost: 4800,
      baseDurationSeconds: 210,
      mapPosition: Offset(857, 1618),
      footprintSize: Size(196, 172),
      accentColor: AppColors.statusSuccess,
      icon: LucideIcons.heartPulse,
      requiredHqLevel: 3,
      isExpansion: true,
    ),
  ];

  static const List<BuildingDefinition> resourceBuildings =
      <BuildingDefinition>[
    BuildingDefinition(
      buildingKey: 'iron_foundry',
      archetype: BuildingArchetype.resource,
      assetPath: GameAssets.buildingIronFoundry,
      nameAr: 'مصهر الحديد',
      nameEn: 'Iron Foundry',
      descriptionAr:
          'أفران صهر عالية الحرارة تصوغ خامات الحديد اللازمة للمنشآت والدفاعات والعتاد.',
      descriptionEn:
          'High-temperature blast furnaces smelting refined Iron for infrastructure, defenses, and heavy forces.',
      tier: 2,
      baseCashCost: 1800,
      baseDurationSeconds: 60,
      mapPosition: Offset(949, 2160),
      footprintSize: Size(196, 172),
      accentColor: Color(0xFF9FB4CC),
      icon: LucideIcons.hammer,
      requiredHqLevel: 3,
      producedResource: GameResourceType.iron,
    ),
    BuildingDefinition(
      buildingKey: 'oil_refinery',
      archetype: BuildingArchetype.resource,
      assetPath: GameAssets.buildingOilRefinery,
      nameAr: 'مصفاة البترول',
      nameEn: 'Oil Refinery',
      descriptionAr:
          'مصفاة تكرير متقدمة توفر البترول والوقود لترقيات المستوى الأعلى والأبحاث المتقدمة.',
      descriptionEn:
          'Industrial refining powerhouse supplying strategic Oil reserves for upper-tier upgrades and advanced research.',
      tier: 3,
      baseCashCost: 4200,
      baseDurationSeconds: 150,
      mapPosition: Offset(906, 2499),
      footprintSize: Size(196, 172),
      accentColor: AppColors.statusWarning,
      icon: LucideIcons.fuel,
      requiredHqLevel: 6,
      producedResource: GameResourceType.oil,
    ),
    BuildingDefinition(
      buildingKey: 'solar_power',
      archetype: BuildingArchetype.resource,
      assetPath: GameAssets.buildingSolarPower,
      nameAr: 'الطاقة الشمسية',
      nameEn: 'Solar Power Plant',
      descriptionAr:
          'منشأة طاقة نظيفة بألواح كهروضوئية تعزز كفاءة تشغيل المدينة وإنتاج الموارد.',
      descriptionEn:
          'High-output photovoltaic energy hub boosting city operations and resource output.',
      tier: 3,
      baseCashCost: 6800,
      baseDurationSeconds: 240,
      mapPosition: Offset(1236, 2339),
      footprintSize: Size(196, 172),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.sun,
      requiredHqLevel: 8,
    ),
  ];

  static const List<BuildingDefinition> militaryBuildings =
      <BuildingDefinition>[
    BuildingDefinition(
      buildingKey: 'infantry_barracks',
      archetype: BuildingArchetype.military,
      assetPath: GameAssets.buildingInfantryBarracks,
      nameAr: 'ثكنة المشاة',
      nameEn: 'Infantry Barracks',
      descriptionAr:
          'مركز تجنيد وتأهيل جنود المشاة التكتيكيين بالأسلحة الفردية والرشاشات ومضادات الدروع.',
      descriptionEn:
          'Primary recruitment base training tactical Infantry from pistols to heavy armor squads.',
      tier: 1,
      baseCashCost: 900,
      baseDurationSeconds: 35,
      mapPosition: Offset(412, 1315),
      footprintSize: Size(196, 172),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.shield,
      requiredHqLevel: 1,
      isMilitary: true,
    ),
    BuildingDefinition(
      buildingKey: 'snipers_barracks',
      archetype: BuildingArchetype.military,
      assetPath: GameAssets.buildingSnipersBarracks,
      nameAr: 'أكاديمية القناصة',
      nameEn: 'Sniper Academy',
      descriptionAr:
          'منشأة رماية متقدمة لتدريب نخبة القناصة والتمويه الحراري لضرب تشكيلات المشاة عن بُعد.',
      descriptionEn:
          'Precision marksmanship academy training elite Snipers and thermal stealth units.',
      tier: 2,
      baseCashCost: 1400,
      baseDurationSeconds: 55,
      mapPosition: Offset(223, 1492),
      footprintSize: Size(196, 172),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.crosshair,
      requiredHqLevel: 2,
      isMilitary: true,
    ),
    BuildingDefinition(
      buildingKey: 'war_machines_barracks',
      archetype: BuildingArchetype.military,
      assetPath: GameAssets.buildingWarMachinesBarracks,
      nameAr: 'قاعدة آلات الحرب',
      nameEn: 'War Machines Base',
      descriptionAr:
          'مجمع صناعي عسكري لتجهيز المدرعات والدبابات والراجمات والمروحيات والطائرات المقاتلة.',
      descriptionEn:
          'Heavy ordnance hangar deploying armored vehicles, tanks, artillery, and strike aircraft.',
      tier: 2,
      baseCashCost: 2600,
      baseDurationSeconds: 120,
      mapPosition: Offset(622, 1464),
      footprintSize: Size(196, 172),
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.radar,
      requiredHqLevel: 4,
      isMilitary: true,
    ),
    BuildingDefinition(
      buildingKey: 'cargo_barracks',
      archetype: BuildingArchetype.military,
      assetPath: GameAssets.buildingCargoBarracks,
      nameAr: 'مرآب فرق الشحن',
      nameEn: 'Cargo Fleet Yard',
      descriptionAr:
          'قاعدة تجهيز قوافل فرق الشحن المصفحة وعربات الحصار لنقل الغنائم وجمع الموارد.',
      descriptionEn:
          'Armored motor pool deploying Cargo Teams and siege rigs for raids and gathering.',
      tier: 2,
      baseCashCost: 1900,
      baseDurationSeconds: 80,
      mapPosition: Offset(461, 1657),
      footprintSize: Size(196, 172),
      accentColor: AppColors.statusWarning,
      icon: LucideIcons.truck,
      requiredHqLevel: 3,
      isMilitary: true,
    ),
  ];

  static const List<BuildingDefinition> allBuildings = <BuildingDefinition>[
    ...starterBuildings,
    ...supportPlayableBuildings,
    ...expansionBuildings,
    ...resourceBuildings,
    ...militaryBuildings,
  ];

  static String normalizeBuildingKey(String key) {
    switch (key.trim().toLowerCase()) {
      case 'guards_barracks':
        return 'infantry_barracks';
      case 'hackers_barracks':
        return 'snipers_barracks';
      case 'media_barracks':
        return 'war_machines_barracks';
      default:
        return key;
    }
  }

  static bool isActiveBuildingKey(String key) {
    final String normalized = normalizeBuildingKey(key);
    for (final BuildingDefinition def in allBuildings) {
      if (def.buildingKey == normalized) {
        return true;
      }
    }
    return false;
  }

  static BuildingDefinition byKey(String key) {
    final String normalized = normalizeBuildingKey(key);
    for (final BuildingDefinition def in allBuildings) {
      if (def.buildingKey == normalized) {
        return def;
      }
    }
    return starterBuildings.first;
  }

  static int orderIndex(String key) {
    final String normalized = normalizeBuildingKey(key);
    for (int i = 0; i < allBuildings.length; i++) {
      if (allBuildings[i].buildingKey == normalized) {
        return i;
      }
    }
    return allBuildings.length;
  }

  static UpgradePreview estimateNextUpgrade(
    BuildingDefinition def,
    int currentLevel,
  ) {
    final int clamped = currentLevel.clamp(1, def.maxLevel);
    if (clamped >= def.maxLevel) {
      return UpgradePreview(
        targetLevel: def.maxLevel,
        cashCost: 0,
        durationSeconds: 0,
      );
    }

    final int target = clamped + 1;
    final double costMultiplier = math.pow(1.42, clamped - 1).toDouble();
    final int cashCost = (def.baseCashCost * costMultiplier).round();
    final ResourceBundle bundle = ResourceEconomyCatalog.buildingUpgradeCost(
      buildingKey: def.buildingKey,
      targetLevel: target,
      baseCashCost: cashCost,
      unlockHqLevel: def.requiredHqLevel,
    );

    final int baseDur = _slgDurationForTargetLevel(
      baseSeconds: def.baseDurationSeconds,
      targetLevel: target,
    );
    final int durationSeconds =
        (def.buildingKey == 'parent_hq' || def.buildingKey == 'research_center')
            ? (baseDur * 1.15).round()
            : baseDur;

    return UpgradePreview(
      targetLevel: target,
      cashCost: bundle.cash,
      durationSeconds: durationSeconds,
      foodCost: bundle.food,
      ironCost: bundle.iron,
      oilCost: bundle.oil,
    );
  }

  static int _slgDurationForTargetLevel({
    required int baseSeconds,
    required int targetLevel,
  }) {
    if (targetLevel <= 2) return 300;
    if (targetLevel == 3) return 600;
    if (targetLevel == 4) return 1080;
    if (targetLevel == 5) return 1800;
    if (targetLevel <= 10) {
      final int t = targetLevel - 6;
      return 3600 + (t * 6300);
    }
    if (targetLevel <= 15) {
      final int t = targetLevel - 11;
      return 50400 + (t * 52200);
    }
    if (targetLevel <= 20) {
      final int t = targetLevel - 16;
      return 432000 + (t * 216000);
    }
    if (targetLevel <= 25) {
      final int t = targetLevel - 21;
      return 1900800 + (t * 604800);
    }
    final int t = targetLevel - 26;
    return 5184000 + (t * 864000);
  }

  static const List<SupportBuildingDefinition> supportBuildings =
      <SupportBuildingDefinition>[
    SupportBuildingDefinition(
      buildingKey: 'research_center',
      assetPath: GameAssets.buildingResearchCenter,
      nameAr: 'مركز الأبحاث',
      nameEn: 'Research Center',
      roleAr: 'يطوّر التقنيات الاقتصادية ويرفع كفاءة المشاريع والوحدات.',
      roleEn: 'Researches corporate technologies and efficiency boosts.',
      requiredHqLevel: 4,
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.cpu,
    ),
    SupportBuildingDefinition(
      buildingKey: 'hr_office',
      assetPath: GameAssets.buildingHrOffice,
      nameAr: 'قاعدة تجنيد الأبطال',
      nameEn: 'Hero Recruitment Base',
      roleAr: 'مقر استدعاء الأبطال وجمع شظاياهم عبر السحب اليومي والمفاتيح والسبائك.',
      roleEn: 'Summons heroes and shards through daily draws, recruitment keys, or Bullion.',
      requiredHqLevel: 2,
      accentColor: AppColors.goldBright,
      icon: LucideIcons.sparkles,
    ),
    SupportBuildingDefinition(
      buildingKey: 'storage',
      assetPath: GameAssets.buildingStorage,
      nameAr: 'المخزن الرئيسي',
      nameEn: 'Treasury Vault & Storage',
      roleAr: 'يؤمّن السيولة الاحتياطية ويحمي الأصول من الغارات.',
      roleEn: 'Secures reserve cash and bullion behind fortified vault doors.',
      requiredHqLevel: 6,
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.vault,
    ),
    SupportBuildingDefinition(
      buildingKey: 'alliance_hq',
      assetPath: GameAssets.buildingAllianceHq,
      nameAr: 'مقر التحالف',
      nameEn: 'Alliance Citadel',
      roleAr: 'ينسق الدعم المتبادل والحشود الاقتصادية مع أعضاء التحالف.',
      roleEn: 'Coordinates alliance reinforcements and coalition rallies.',
      requiredHqLevel: 7,
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.shield,
    ),
    SupportBuildingDefinition(
      buildingKey: 'gear_workshop',
      assetPath: GameAssets.buildingGearWorkshop,
      nameAr: 'ورشة العتاد',
      nameEn: 'Executive Gear Workshop',
      roleAr: 'تصنّع وترقي قطع العتاد التنفيذي النادرة لتعزيز الأرباح.',
      roleEn: 'Forges and refines rare executive gear to amplify bonuses.',
      requiredHqLevel: 8,
      accentColor: AppColors.goldBright,
      icon: LucideIcons.wrench,
    ),
  ];

  static SupportBuildingDefinition? supportByKey(String key) {
    for (final SupportBuildingDefinition def in supportBuildings) {
      if (def.buildingKey == key) {
        return def;
      }
    }
    return null;
  }
}
