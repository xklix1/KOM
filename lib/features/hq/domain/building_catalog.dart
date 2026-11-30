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
          'المبنى المحوري في قلب المدينة الليلية؛ يحدد سقف مستوى باقي المباني ويفتح المراحل الاستثمارية الجديدة عبر 30 مستوى.',
      descriptionEn:
          'Core command skyscraper of the empire. Sets the max level cap for all other facilities across 30 levels.',
      tier: 1,
      baseCashCost: 1200,
      baseDurationSeconds: 45,
      mapPosition: Offset(1612, 550),
      footprintSize: Size(218, 252),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.crown,
    ),
    BuildingDefinition(
      buildingKey: 'kiosk',
      archetype: BuildingArchetype.kiosk,
      assetPath: GameAssets.buildingKiosk,
      nameAr: 'الكشك',
      nameEn: 'Kiosk',
      descriptionAr:
          'وحدة تجارية حضرية سريعة على أطراف الطرق المضيئة لتوليد سيولة مبكرة وتعلم دورة الترقية والإنتاج.',
      descriptionEn:
          'Compact street retail kiosk generating fast early liquidity and operating cashflow.',
      tier: 1,
      baseCashCost: 500,
      baseDurationSeconds: 20,
      mapPosition: Offset(1395, 884),
      footprintSize: Size(144, 146),
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.store,
    ),
    BuildingDefinition(
      buildingKey: 'coffee_cart',
      archetype: BuildingArchetype.coffeeCart,
      assetPath: GameAssets.buildingCoffeeCart,
      nameAr: 'عربة القهوة',
      nameEn: 'Coffee Cart',
      descriptionAr:
          'مشروع خدمات ليلية أنيق بمظلة ذهبية دافئة يرفع التدفق النقدي اليومي في المراحل الأولى.',
      descriptionEn:
          'High-margin evening coffee stand scaling recurring daily revenue in early districts.',
      tier: 1,
      baseCashCost: 750,
      baseDurationSeconds: 30,
      mapPosition: Offset(1395, 1076),
      footprintSize: Size(144, 146),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.coffee,
    ),
    BuildingDefinition(
      buildingKey: 'farm',
      archetype: BuildingArchetype.farm,
      assetPath: GameAssets.buildingFarm,
      nameAr: 'المزرعة',
      nameEn: 'Farm',
      descriptionAr:
          'منشأة زراعية أيزومترية حديثة تبدأ سلسلة الإمداد الغذائي والمواد الخام للمشاريع الأعلى.',
      descriptionEn:
          'Modern night-lit agricultural hub anchoring food supply chains and raw materials.',
      tier: 2,
      baseCashCost: 2400,
      baseDurationSeconds: 120,
      mapPosition: Offset(1674, 2070),
      footprintSize: Size(152, 148),
      accentColor: AppColors.statusSuccess,
      icon: LucideIcons.sprout,
    ),
    BuildingDefinition(
      buildingKey: 'supermarket',
      archetype: BuildingArchetype.supermarket,
      assetPath: GameAssets.buildingSupermarket,
      nameAr: 'السوبرماركت',
      nameEn: 'Supermarket',
      descriptionAr:
          'مركز تسوق تجاري متوسط بمداخل مضيئة يربط مخرجات الإنتاج بقناة بيع وتوزيع مباشرة.',
      descriptionEn:
          'Commercial market channel converting agricultural supply into high-volume cashflow.',
      tier: 2,
      baseCashCost: 4800,
      baseDurationSeconds: 240,
      mapPosition: Offset(1705, 1076),
      footprintSize: Size(152, 150),
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.shoppingCart,
    ),
    BuildingDefinition(
      buildingKey: 'software_company',
      archetype: BuildingArchetype.softwareCompany,
      assetPath: GameAssets.buildingSoftwareCo,
      nameAr: 'شركة البرمجة',
      nameEn: 'Software Company',
      descriptionAr:
          'مبنى تقني بواجهة زجاجية داكنة ولمسات سماوية ينقل المجموعة للأنشطة ذات القيمة العالية وكفاءة التشغيل.',
      descriptionEn:
          'Tech hub with cyan digital accents driving high-value corporate automation and efficiency.',
      tier: 2,
      baseCashCost: 8500,
      baseDurationSeconds: 360,
      mapPosition: Offset(1860, 980),
      footprintSize: Size(150, 156),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.code,
    ),
    BuildingDefinition(
      buildingKey: 'shipping_company',
      archetype: BuildingArchetype.shippingCompany,
      assetPath: GameAssets.buildingShippingCo,
      nameAr: 'شركة الشحن',
      nameEn: 'Shipping Company',
      descriptionAr:
          'مركز لوجستي ومينائي ليلي بساحات حاويات ورافعات يربط سلاسل التوريد ويدعم التوسع التجاري.',
      descriptionEn:
          'Harbor logistics terminal with container yards and cranes connecting regional supply routes.',
      tier: 3,
      baseCashCost: 14000,
      baseDurationSeconds: 600,
      mapPosition: Offset(1550, 1172),
      footprintSize: Size(154, 148),
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.ship,
    ),
  ];

  static const List<BuildingDefinition> supportPlayableBuildings =
      <BuildingDefinition>[
    BuildingDefinition(
      buildingKey: 'research_center',
      archetype: BuildingArchetype.support,
      assetPath: GameAssets.buildingResearchCenter,
      nameAr: 'مركز الأبحاث',
      nameEn: 'Research Center',
      descriptionAr:
          'منشأة بحث وتطوير تعزز كفاءة التطوير والقدرات الاقتصادية عبر تقنيات المجموعة.',
      descriptionEn:
          'R&D complex boosting corporate research velocity and operational capabilities.',
      tier: 2,
      baseCashCost: 3500,
      baseDurationSeconds: 180,
      mapPosition: Offset(1767, 1022),
      footprintSize: Size(146, 148),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.cpu,
      requiredHqLevel: 4,
      isSupport: true,
    ),
    BuildingDefinition(
      buildingKey: 'hr_office',
      archetype: BuildingArchetype.support,
      assetPath: GameAssets.buildingHrOffice,
      nameAr: 'مكتب التوظيف',
      nameEn: 'HR Office',
      descriptionAr:
          'مركز إدارة الكوادر والفرق لدعم الكفاءة التشغيلية وتسريع أداء الأقسام.',
      descriptionEn:
          'Corporate talent division coordinating executive teams and staffing efficiency.',
      tier: 2,
      baseCashCost: 4600,
      baseDurationSeconds: 220,
      mapPosition: Offset(1190, 1808),
      footprintSize: Size(144, 146),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.users,
      requiredHqLevel: 5,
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
      mapPosition: Offset(1364, 865),
      footprintSize: Size(144, 146),
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.vault,
      requiredHqLevel: 6,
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
      baseCashCost: 7200,
      baseDurationSeconds: 320,
      mapPosition: Offset(1643, 681),
      footprintSize: Size(148, 152),
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.shield,
      requiredHqLevel: 7,
      isSupport: true,
    ),
    BuildingDefinition(
      buildingKey: 'gear_workshop',
      archetype: BuildingArchetype.support,
      assetPath: GameAssets.buildingGearWorkshop,
      nameAr: 'ورشة العتاد',
      nameEn: 'Gear Workshop',
      descriptionAr:
          'مركز تجهيز وتطوير قطع العتاد التنفيذي: الساعة، البدلة، الهاتف، السيارة، المكتب، الخاتم.',
      descriptionEn:
          'Artisan forge refining executive gear slots for speed, cost, and combat.',
      tier: 2,
      baseCashCost: 9000,
      baseDurationSeconds: 420,
      mapPosition: Offset(2356, 917),
      footprintSize: Size(148, 150),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.wrench,
      requiredHqLevel: 8,
      isSupport: true,
    ),
  ];

  static const List<BuildingDefinition> expansionBuildings =
      <BuildingDefinition>[
    // Stage 11-15
    BuildingDefinition(
      buildingKey: 'import_export',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingImportExport,
      nameAr: 'الاستيراد والتصدير',
      nameEn: 'Import & Export Hub',
      descriptionAr:
          'محطة تجارة دولية وجمركية تربط الموانئ بالأسواق الخارجية عبر بوابات شحن ذهبية.',
      descriptionEn:
          'International trade and customs terminal linking harbors to global markets.',
      tier: 3,
      baseCashCost: 18000,
      baseDurationSeconds: 600,
      mapPosition: Offset(1085, 1076),
      footprintSize: Size(148, 148),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.arrowLeftRight,
      requiredHqLevel: 11,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'food_factory',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingFoodFactory,
      nameAr: 'مصنع الأغذية',
      nameEn: 'Food Factory',
      descriptionAr:
          'مجمع صناعي مؤتمت لتحويل المحاصيل الأولية إلى منتجات غذائية عالية القيمة.',
      descriptionEn:
          'Automated processing plant scaling agricultural supply into packaged goods.',
      tier: 3,
      baseCashCost: 22000,
      baseDurationSeconds: 660,
      mapPosition: Offset(1085, 884),
      footprintSize: Size(148, 148),
      accentColor: AppColors.statusSuccess,
      icon: LucideIcons.factory,
      requiredHqLevel: 12,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'production_studio',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingProductionStudio,
      nameAr: 'استوديو الإنتاج',
      nameEn: 'Production Studio',
      descriptionAr:
          'صرح إعلامي وبث رقمي يعزز النفوذ التسويقي وعوائد العلامات التجارية.',
      descriptionEn:
          'Broadcast media and digital entertainment studio boosting brand revenue.',
      tier: 3,
      baseCashCost: 28000,
      baseDurationSeconds: 720,
      mapPosition: Offset(1550, 788),
      footprintSize: Size(148, 148),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.film,
      requiredHqLevel: 14,
      isExpansion: true,
    ),

    // Stage 16-20
    BuildingDefinition(
      buildingKey: 'solar_power',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingSolarPower,
      nameAr: 'الطاقة الشمسية',
      nameEn: 'Solar Power Plant',
      descriptionAr:
          'منشأة طاقة نظيفة بألواح كهروضوئية لتغذية المجمعات الصناعية بالكهرباء المستدامة.',
      descriptionEn:
          'High-output photovoltaic energy hub powering industrial megaprojects.',
      tier: 4,
      baseCashCost: 42000,
      baseDurationSeconds: 780,
      mapPosition: Offset(2230, 2220),
      footprintSize: Size(148, 148),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.sun,
      requiredHqLevel: 16,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'hospital',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingHospital,
      nameAr: 'المستشفى',
      nameEn: 'Executive Hospital',
      descriptionAr:
          'مركز طبي متقدم يرفع كفاءة الرعاية الصحية وعلاج الجرحى السريع في المدينة.',
      descriptionEn:
          'Flagship medical complex providing advanced healthcare and trauma recovery.',
      tier: 4,
      baseCashCost: 52000,
      baseDurationSeconds: 810,
      mapPosition: Offset(1581, 1834),
      footprintSize: Size(150, 156),
      accentColor: AppColors.statusSuccess,
      icon: LucideIcons.heartPulse,
      requiredHqLevel: 17,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'corporate_bank',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingCorporateBank,
      nameAr: 'البنك',
      nameEn: 'Bank',
      descriptionAr:
          'المبنى المالي الرئيسي في المدينة — يولّد الكاش تلقائياً كل ساعة حسب مستواه.',
      descriptionEn:
          'Primary financial hub of the city — generates Cash automatically every hour based on level.',
      tier: 1,
      baseCashCost: 500,
      baseDurationSeconds: 30,
      mapPosition: Offset(2108, 786),
      footprintSize: Size(152, 152),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.landmark,
      requiredHqLevel: 1,
      producedResource: GameResourceType.cash,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'car_factory',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingCarFactory,
      nameAr: 'مصنع السيارات',
      nameEn: 'Automotive Factory',
      descriptionAr:
          'مجمع هندسي وصناعي ضخم لإنتاج المركبات الفاخرة وتوريد الأساطيل التجارية.',
      descriptionEn:
          'High-precision automotive gigafactory producing luxury vehicles and fleets.',
      tier: 4,
      baseCashCost: 85000,
      baseDurationSeconds: 870,
      mapPosition: Offset(1395, 1268),
      footprintSize: Size(152, 148),
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.car,
      requiredHqLevel: 20,
      isExpansion: true,
    ),

    // Stage 21-25
    BuildingDefinition(
      buildingKey: 'chip_factory',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingChipFactory,
      nameAr: 'مصنع الرقائق',
      nameEn: 'Chip Fab',
      descriptionAr:
          'منشأة تقنية فائقة الدقة لتصنيع المعالجات والرقائق الذكية للأسواق العالمية.',
      descriptionEn:
          'Ultra-clean semiconductor foundry manufacturing high-margin silicon chips.',
      tier: 5,
      baseCashCost: 120000,
      baseDurationSeconds: 900,
      mapPosition: Offset(1705, 1268),
      footprintSize: Size(150, 148),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.cpu,
      requiredHqLevel: 21,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'petrochemicals',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingPetrochemicals,
      nameAr: 'البتروكيماويات',
      nameEn: 'Petrochemicals Plant',
      descriptionAr:
          'مجمع صناعي ثقيل لتحويل المواد الخام النفطية إلى بوليمرات ومواد استراتيجية.',
      descriptionEn:
          'Heavy chemical processing complex converting hydrocarbons into strategic materials.',
      tier: 5,
      baseCashCost: 155000,
      baseDurationSeconds: 900,
      mapPosition: Offset(1860, 1172),
      footprintSize: Size(150, 150),
      accentColor: AppColors.statusWarning,
      icon: LucideIcons.flaskConical,
      requiredHqLevel: 22,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'oil_refinery',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingOilRefinery,
      nameAr: 'مصفاة البترول',
      nameEn: 'Oil Refinery',
      descriptionAr:
          'مصفاة تكرير ضخمة بأبراج تقطير وجسور أنابيب لتعظيم عوائد الطاقة والوقود.',
      descriptionEn:
          'Industrial refining powerhouse scaling crude oil into global energy revenues.',
      tier: 5,
      baseCashCost: 195000,
      baseDurationSeconds: 900,
      mapPosition: Offset(2697, 1886),
      footprintSize: Size(150, 152),
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.fuel,
      requiredHqLevel: 23,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'airport',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingAirport,
      nameAr: 'المطار الدولي',
      nameEn: 'International Airport',
      descriptionAr:
          'بوابة طيران وتجارة جوية عالمية تسرّع الإمدادات وتربط الإمبراطورية بالقارات.',
      descriptionEn:
          'Executive aviation hub expanding rapid global trade corridors and logistics.',
      tier: 5,
      baseCashCost: 260000,
      baseDurationSeconds: 900,
      mapPosition: Offset(1116, 707),
      footprintSize: Size(156, 146),
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.plane,
      requiredHqLevel: 25,
      isExpansion: true,
    ),

    // Stage 26-30
    BuildingDefinition(
      buildingKey: 'rocket_factory',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingRocketFactory,
      nameAr: 'مصنع الصواريخ',
      nameEn: 'Rocket Factory',
      descriptionAr:
          'مجمع هندسة فضائية لبناء وتجميع صواريخ الإطلاق المدارية العملاقة.',
      descriptionEn:
          'Heavy aerospace assembly hangar constructing orbital launch vehicles.',
      tier: 6,
      baseCashCost: 380000,
      baseDurationSeconds: 900,
      mapPosition: Offset(1860, 788),
      footprintSize: Size(150, 154),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.rocket,
      requiredHqLevel: 26,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'satellites',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingSatellites,
      nameAr: 'الأقمار الصناعية',
      nameEn: 'Satellite Complex',
      descriptionAr:
          'مركز اتصالات فضائية وأطباق استقبال مدارية للتحكم في الشبكات والبيانات العالمية.',
      descriptionEn:
          'Orbital telemetry campus deploying commercial communications constellations.',
      tier: 6,
      baseCashCost: 520000,
      baseDurationSeconds: 900,
      mapPosition: Offset(1705, 692),
      footprintSize: Size(148, 150),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.radar,
      requiredHqLevel: 28,
      isExpansion: true,
    ),
    BuildingDefinition(
      buildingKey: 'space_station',
      archetype: BuildingArchetype.expansion,
      assetPath: GameAssets.buildingSpaceStation,
      nameAr: 'محطة الفضاء',
      nameEn: 'Orbital Space Station',
      descriptionAr:
          'قمة التطور الصناعي والتكنولوجي في ملوك المال بتصميم ليلي مستقبلي وحلقات ذهبية.',
      descriptionEn:
          'Apex orbital command facility representing peak technological supremacy at Lv 30.',
      tier: 6,
      baseCashCost: 750000,
      baseDurationSeconds: 900,
      mapPosition: Offset(1395, 692),
      footprintSize: Size(156, 158),
      accentColor: AppColors.goldBright,
      icon: LucideIcons.orbit,
      requiredHqLevel: 30,
      isExpansion: true,
    ),
  ];

  static const List<BuildingDefinition> resourceBuildings =
      <BuildingDefinition>[
    BuildingDefinition(
      buildingKey: 'grain_silo',
      archetype: BuildingArchetype.resource,
      assetPath: GameAssets.buildingGrainSilo,
      nameAr: 'صومعة الغذاء',
      nameEn: 'Grain Silo',
      descriptionAr:
          'مخزون استراتيجي وصوامع آلية تنتج الغذاء على مدار الساعة لتدريب القوات وبناء المدينة.',
      descriptionEn:
          'Automated agricultural silos continuously generating Food reserves for city expansion and troop training.',
      tier: 1,
      baseCashCost: 600,
      baseDurationSeconds: 25,
      mapPosition: Offset(1830, 1466),
      footprintSize: Size(148, 150),
      accentColor: Color(0xFF8CD959),
      icon: LucideIcons.wheat,
      requiredHqLevel: 1,
      producedResource: GameResourceType.food,
    ),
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
      mapPosition: Offset(2573, 1624),
      footprintSize: Size(150, 152),
      accentColor: Color(0xFF9FB4CC),
      icon: LucideIcons.hammer,
      requiredHqLevel: 3,
      producedResource: GameResourceType.iron,
    ),
    BuildingDefinition(
      buildingKey: 'oil_extractor',
      archetype: BuildingArchetype.resource,
      assetPath: GameAssets.buildingOilExtractor,
      nameAr: 'حقل البترول',
      nameEn: 'Oil Extractor',
      descriptionAr:
          'منصة استخراج نفطي متواصلة توفر البترول والوقود لترقيات المستوى الأعلى والأبحاث المتقدمة.',
      descriptionEn:
          'Deep drilling derrick extracting strategic Oil reserves for upper-tier upgrades and advanced research.',
      tier: 2,
      baseCashCost: 4200,
      baseDurationSeconds: 150,
      mapPosition: Offset(2130, 1654),
      footprintSize: Size(152, 154),
      accentColor: AppColors.statusWarning,
      icon: LucideIcons.droplet,
      requiredHqLevel: 6,
      producedResource: GameResourceType.oil,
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
      mapPosition: Offset(651, 1310),
      footprintSize: Size(148, 150),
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
      mapPosition: Offset(1023, 1493),
      footprintSize: Size(148, 150),
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.crosshair,
      requiredHqLevel: 2,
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
      mapPosition: Offset(930, 1965),
      footprintSize: Size(148, 150),
      accentColor: AppColors.statusWarning,
      icon: LucideIcons.truck,
      requiredHqLevel: 3,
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
      mapPosition: Offset(620, 1755),
      footprintSize: Size(148, 150),
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.radar,
      requiredHqLevel: 4,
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

    final int durationSeconds = _slgDurationForTargetLevel(
      baseSeconds: def.baseDurationSeconds,
      targetLevel: target,
    );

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
    if (targetLevel <= 5) {
      return math.min(
        900,
        (baseSeconds * math.pow(1.8, targetLevel - 2)).round(),
      );
    }
    if (targetLevel <= 10) {
      final int t = targetLevel - 6;
      return 1800 + (t * 3150);
    }
    if (targetLevel <= 15) {
      final int t = targetLevel - 11;
      return 21600 + (t * 16200);
    }
    if (targetLevel <= 20) {
      final int t = targetLevel - 16;
      return 129600 + (t * 75600);
    }
    if (targetLevel <= 25) {
      final int t = targetLevel - 21;
      return 604800 + (t * 237600);
    }
    final int t = targetLevel - 26;
    return 1900800 + (t * 928800);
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
      nameAr: 'مكتب التوظيف',
      nameEn: 'HR & Recruitment Office',
      roleAr: 'يدير استقطاب الكوادر الإدارية وتدريب الفرق التنفيذية.',
      roleEn: 'Recruits corporate managers and trains operational divisions.',
      requiredHqLevel: 5,
      accentColor: AppColors.goldBright,
      icon: LucideIcons.users,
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
