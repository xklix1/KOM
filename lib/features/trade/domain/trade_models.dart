import 'dart:math' as math;

class TradeGlobalConfig {
  const TradeGlobalConfig({
    this.licenseCostCash = 15000,
    this.baseWarehouseCapacity = 10,
    this.warehouseStep = 10,
    this.maxWarehouseCapacity = 50,
    this.maxConcurrentImports = 2,
    this.maxConcurrentExports = 2,
    this.maxContainersPerShip = 10,
    this.customsFeePct = 5,
    this.factoryInstantSellFeePct = 15,
    this.unrequestedBuyerPenaltyPct = 15,
    this.saturationStepShipments = 3,
    this.saturationStepPct = 5,
    this.saturationMaxPct = 25,
    this.bottleneckPenaltyPerLevelPct = 5,
    this.bottleneckMinEfficiencyPct = 65,
    this.factoryBaseStorage = 600,
    this.factoryStoragePerLogistics = 100,
    this.logisticsSpeedPctPerLevel = 15,
  });

  static const TradeGlobalConfig defaults = TradeGlobalConfig();

  final int licenseCostCash;
  final int baseWarehouseCapacity;
  final int warehouseStep;
  final int maxWarehouseCapacity;
  final int maxConcurrentImports;
  final int maxConcurrentExports;
  final int maxContainersPerShip;
  final int customsFeePct;
  final int factoryInstantSellFeePct;
  final int unrequestedBuyerPenaltyPct;
  final int saturationStepShipments;
  final int saturationStepPct;
  final int saturationMaxPct;
  final int bottleneckPenaltyPerLevelPct;
  final int bottleneckMinEfficiencyPct;
  final int factoryBaseStorage;
  final int factoryStoragePerLogistics;
  final int logisticsSpeedPctPerLevel;

  factory TradeGlobalConfig.fromJson(Map<Object?, Object?> raw) {
    return TradeGlobalConfig(
      licenseCostCash: _readInt(raw['license_cost_cash']) ?? 15000,
      baseWarehouseCapacity:
          _readInt(raw['base_warehouse_capacity']) ?? 10,
      warehouseStep: _readInt(raw['warehouse_step']) ?? 10,
      maxWarehouseCapacity: _readInt(raw['max_warehouse_capacity']) ?? 50,
      maxConcurrentImports: _readInt(raw['max_concurrent_imports']) ?? 2,
      maxConcurrentExports: _readInt(raw['max_concurrent_exports']) ?? 2,
      maxContainersPerShip: _readInt(raw['max_containers_per_ship']) ?? 10,
      customsFeePct: _readInt(raw['customs_fee_pct']) ?? 5,
      factoryInstantSellFeePct:
          _readInt(raw['factory_instant_sell_fee_pct']) ?? 15,
      unrequestedBuyerPenaltyPct:
          _readInt(raw['unrequested_buyer_penalty_pct']) ?? 15,
      saturationStepShipments:
          _readInt(raw['saturation_step_shipments']) ?? 3,
      saturationStepPct: _readInt(raw['saturation_step_pct']) ?? 5,
      saturationMaxPct: _readInt(raw['saturation_max_pct']) ?? 25,
      bottleneckPenaltyPerLevelPct:
          _readInt(raw['bottleneck_penalty_per_level_pct']) ?? 5,
      bottleneckMinEfficiencyPct:
          _readInt(raw['bottleneck_min_efficiency_pct']) ?? 65,
      factoryBaseStorage: _readInt(raw['factory_base_storage']) ?? 600,
      factoryStoragePerLogistics:
          _readInt(raw['factory_storage_per_logistics']) ?? 100,
      logisticsSpeedPctPerLevel:
          _readInt(raw['logistics_speed_pct_per_level']) ?? 15,
    );
  }
}

class TradeGoodConfig {
  const TradeGoodConfig({
    required this.goodKey,
    required this.nameAr,
    required this.nameEn,
    required this.transportTier,
    required this.voyageSecs,
    this.dailyQuota,
    required this.importPriceCash,
    required this.exportBasePriceCash,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String goodKey;
  final String nameAr;
  final String nameEn;
  final String transportTier;
  final int voyageSecs;
  final int? dailyQuota;
  final int importPriceCash;
  final int exportBasePriceCash;
  final int sortOrder;
  final bool enabled;

  String localizedName({required bool isArabic}) =>
      isArabic ? nameAr : nameEn;

  String localizedTier({required bool isArabic}) {
    switch (transportTier) {
      case 'air':
        return isArabic ? 'شحن جوي سريع' : 'Express Air';
      case 'regional':
        return isArabic ? 'نقل إقليمي' : 'Regional';
      case 'sea':
        return isArabic ? 'شحن بحري' : 'Sea Freight';
      default:
        return isArabic ? 'شحن عابر للمحيطات' : 'Ocean Cargo';
    }
  }

  factory TradeGoodConfig.fromJson(Map<Object?, Object?> raw) {
    return TradeGoodConfig(
      goodKey: (raw['good_key'] ?? '').toString().trim().toLowerCase(),
      nameAr: (raw['name_ar'] ?? '').toString(),
      nameEn: (raw['name_en'] ?? '').toString(),
      transportTier:
          (raw['transport_tier'] ?? 'air').toString().trim().toLowerCase(),
      voyageSecs: _readInt(raw['voyage_secs']) ?? 2700,
      dailyQuota: _readInt(raw['daily_quota']),
      importPriceCash: _readInt(raw['import_price_cash']) ?? 8000,
      exportBasePriceCash: _readInt(raw['export_base_price_cash']) ?? 11200,
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

class TradeSectorConfig {
  const TradeSectorConfig({
    required this.sectorKey,
    required this.sectorNameAr,
    required this.sectorNameEn,
    required this.line1NameAr,
    required this.line1NameEn,
    required this.line2NameAr,
    required this.line2NameEn,
    required this.line3NameAr,
    required this.line3NameEn,
    required this.line4NameAr,
    required this.line4NameEn,
    required this.outputGoodKey,
    required this.unitsPerContainer,
    required this.baseUnitsPerHour,
    required this.unitBaseSellCash,
    required this.baseLineCostCash,
    this.maxLineLevel = 50,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String sectorKey;
  final String sectorNameAr;
  final String sectorNameEn;
  final String line1NameAr;
  final String line1NameEn;
  final String line2NameAr;
  final String line2NameEn;
  final String line3NameAr;
  final String line3NameEn;
  final String line4NameAr;
  final String line4NameEn;
  final String outputGoodKey;
  final int unitsPerContainer;
  final int baseUnitsPerHour;
  final int unitBaseSellCash;
  final int baseLineCostCash;
  final int maxLineLevel;
  final int sortOrder;
  final bool enabled;

  String localizedName({required bool isArabic}) =>
      isArabic ? sectorNameAr : sectorNameEn;

  String lineTitle(int index, {required bool isArabic}) {
    switch (index) {
      case 1:
        return isArabic ? line1NameAr : line1NameEn;
      case 2:
        return isArabic ? line2NameAr : line2NameEn;
      case 3:
        return isArabic ? line3NameAr : line3NameEn;
      default:
        return isArabic ? line4NameAr : line4NameEn;
    }
  }

  factory TradeSectorConfig.fromJson(Map<Object?, Object?> raw) {
    return TradeSectorConfig(
      sectorKey: (raw['sector_key'] ?? '').toString().trim().toLowerCase(),
      sectorNameAr: (raw['sector_name_ar'] ?? '').toString(),
      sectorNameEn: (raw['sector_name_en'] ?? '').toString(),
      line1NameAr: (raw['line1_name_ar'] ?? '').toString(),
      line1NameEn: (raw['line1_name_en'] ?? '').toString(),
      line2NameAr: (raw['line2_name_ar'] ?? '').toString(),
      line2NameEn: (raw['line2_name_en'] ?? '').toString(),
      line3NameAr: (raw['line3_name_ar'] ?? '').toString(),
      line3NameEn: (raw['line3_name_en'] ?? '').toString(),
      line4NameAr: (raw['line4_name_ar'] ?? '').toString(),
      line4NameEn: (raw['line4_name_en'] ?? '').toString(),
      outputGoodKey:
          (raw['output_good_key'] ?? '').toString().trim().toLowerCase(),
      unitsPerContainer: _readInt(raw['units_per_container']) ?? 10,
      baseUnitsPerHour: _readInt(raw['base_units_per_hour']) ?? 6,
      unitBaseSellCash: _readInt(raw['unit_base_sell_cash']) ?? 850,
      baseLineCostCash: _readInt(raw['base_line_cost_cash']) ?? 5000,
      maxLineLevel: _readInt(raw['max_line_level']) ?? 50,
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

class TradeBuyerConfig {
  const TradeBuyerConfig({
    required this.buyerKey,
    required this.nameAr,
    required this.nameEn,
    required this.regionAr,
    required this.regionEn,
    required this.bonusMultiplier,
    required this.requestedGoods,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String buyerKey;
  final String nameAr;
  final String nameEn;
  final String regionAr;
  final String regionEn;
  final double bonusMultiplier;
  final List<String> requestedGoods;
  final int sortOrder;
  final bool enabled;

  int get bonusPct => ((bonusMultiplier - 1.0) * 100).round();

  String localizedName({required bool isArabic}) =>
      isArabic ? nameAr : nameEn;

  String localizedRegion({required bool isArabic}) =>
      isArabic ? regionAr : regionEn;

  factory TradeBuyerConfig.fromJson(Map<Object?, Object?> raw) {
    final List<String> goods = <String>[];
    final Object? rawList = raw['requested_goods'];
    if (rawList is List<Object?>) {
      for (final Object? g in rawList) {
        final String key = (g ?? '').toString().trim().toLowerCase();
        if (key.isNotEmpty) {
          goods.add(key);
        }
      }
    }

    return TradeBuyerConfig(
      buyerKey: (raw['buyer_key'] ?? '').toString().trim().toLowerCase(),
      nameAr: (raw['name_ar'] ?? '').toString(),
      nameEn: (raw['name_en'] ?? '').toString(),
      regionAr: (raw['region_ar'] ?? '').toString(),
      regionEn: (raw['region_en'] ?? '').toString(),
      bonusMultiplier: _readDouble(raw['bonus_multiplier']) ?? 1.05,
      requestedGoods: goods,
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

final class TradeCatalog {
  const TradeCatalog._();

  static const List<TradeGoodConfig> defaultGoods = <TradeGoodConfig>[
    TradeGoodConfig(
      goodKey: 'luxury_fashion',
      nameAr: 'أزياء وملابس ماركات عالمية',
      nameEn: 'Luxury Fashion & Apparel',
      transportTier: 'air',
      voyageSecs: 2700,
      dailyQuota: null,
      importPriceCash: 8000,
      exportBasePriceCash: 11200,
      sortOrder: 1,
    ),
    TradeGoodConfig(
      goodKey: 'colombian_espresso',
      nameAr: 'بن إسبريسو كولومبي فاخر',
      nameEn: 'Colombian Espresso Coffee',
      transportTier: 'air',
      voyageSecs: 4500,
      dailyQuota: null,
      importPriceCash: 13000,
      exportBasePriceCash: 18500,
      sortOrder: 2,
    ),
    TradeGoodConfig(
      goodKey: 'auto_parts',
      nameAr: 'قطع غيار سيارات أوروبية أصلية',
      nameEn: 'European Auto Parts',
      transportTier: 'regional',
      voyageSecs: 10800,
      dailyQuota: 15,
      importPriceCash: 22000,
      exportBasePriceCash: 31000,
      sortOrder: 3,
    ),
    TradeGoodConfig(
      goodKey: 'solar_panels',
      nameAr: 'ألواح وخلايا طاقة شمسية ألمانية',
      nameEn: 'German Solar Panels',
      transportTier: 'regional',
      voyageSecs: 18000,
      dailyQuota: 10,
      importPriceCash: 34000,
      exportBasePriceCash: 48000,
      sortOrder: 4,
    ),
    TradeGoodConfig(
      goodKey: 'luxury_cars',
      nameAr: 'سيارات فارهة ومدرعة مستوردة',
      nameEn: 'Luxury Armored Cars',
      transportTier: 'sea',
      voyageSecs: 28800,
      dailyQuota: 6,
      importPriceCash: 54000,
      exportBasePriceCash: 76000,
      sortOrder: 5,
    ),
    TradeGoodConfig(
      goodKey: 'industrial_turbines',
      nameAr: 'توربينات وخطوط إنتاج صناعية ثقيلة',
      nameEn: 'Heavy Industrial Turbines',
      transportTier: 'sea',
      voyageSecs: 43200,
      dailyQuota: 4,
      importPriceCash: 82000,
      exportBasePriceCash: 116000,
      sortOrder: 6,
    ),
    TradeGoodConfig(
      goodKey: 'ai_chips',
      nameAr: 'رقائق ومعالجات ذكاء اصطناعي سيليكونية',
      nameEn: 'AI Silicon Chips',
      transportTier: 'ocean',
      voyageSecs: 64800,
      dailyQuota: 3,
      importPriceCash: 125000,
      exportBasePriceCash: 178000,
      sortOrder: 7,
    ),
    TradeGoodConfig(
      goodKey: 'gold_rare_metals',
      nameAr: 'سبائك ذهب ومعادن نادرة نقية',
      nameEn: 'Pure Gold & Rare Metals',
      transportTier: 'ocean',
      voyageSecs: 86400,
      dailyQuota: 2,
      importPriceCash: 190000,
      exportBasePriceCash: 272000,
      sortOrder: 8,
    ),
  ];

  static const List<TradeSectorConfig> defaultSectors = <TradeSectorConfig>[
    TradeSectorConfig(
      sectorKey: 'food_factory',
      sectorNameAr: 'الصناعات الغذائية',
      sectorNameEn: 'Food Industry',
      line1NameAr: 'مزارع خام',
      line1NameEn: 'Raw Farms',
      line2NameAr: 'مطاحن ومعالجة',
      line2NameEn: 'Milling & Roasting',
      line3NameAr: 'تعبئة وتغليف',
      line3NameEn: 'Packaging',
      line4NameAr: 'شاحنات مبردة',
      line4NameEn: 'Cold Trucks',
      outputGoodKey: 'colombian_espresso',
      unitsPerContainer: 20,
      baseUnitsPerHour: 12,
      unitBaseSellCash: 850,
      baseLineCostCash: 5000,
      sortOrder: 1,
    ),
    TradeSectorConfig(
      sectorKey: 'car_factory',
      sectorNameAr: 'تجميع السيارات',
      sectorNameEn: 'Automotive Assembly',
      line1NameAr: 'مناجم حديد ومطاط',
      line1NameEn: 'Iron & Rubber Mines',
      line2NameAr: 'مسابك محركات',
      line2NameEn: 'Engine Foundries',
      line3NameAr: 'تجميع روبوتي',
      line3NameEn: 'Robotic Assembly',
      line4NameAr: 'ناقلات مركبات',
      line4NameEn: 'Vehicle Carriers',
      outputGoodKey: 'auto_parts',
      unitsPerContainer: 8,
      baseUnitsPerHour: 6,
      unitBaseSellCash: 3200,
      baseLineCostCash: 16000,
      sortOrder: 2,
    ),
    TradeSectorConfig(
      sectorKey: 'chip_factory',
      sectorNameAr: 'أشباه الموصلات والـ AI',
      sectorNameEn: 'Semiconductors & AI',
      line1NameAr: 'تنقية السيليكون',
      line1NameEn: 'Silicon Purification',
      line2NameAr: 'غرف ليزرية',
      line2NameEn: 'Laser Cleanrooms',
      line3NameAr: 'معالجات AI',
      line3NameEn: 'AI Processors',
      line4NameAr: 'طيران دبلوماسي',
      line4NameEn: 'Diplomatic Air',
      outputGoodKey: 'ai_chips',
      unitsPerContainer: 40,
      baseUnitsPerHour: 20,
      unitBaseSellCash: 1450,
      baseLineCostCash: 32000,
      sortOrder: 3,
    ),
    TradeSectorConfig(
      sectorKey: 'petrochemicals',
      sectorNameAr: 'البتروكيماويات',
      sectorNameEn: 'Petrochemicals',
      line1NameAr: 'منصات حفر',
      line1NameEn: 'Drilling Rigs',
      line2NameAr: 'مصافي تقطير',
      line2NameEn: 'Distillation Refineries',
      line3NameAr: 'وحدات البلمرة',
      line3NameEn: 'Polymerization Units',
      line4NameAr: 'أنابيب وناقلات',
      line4NameEn: 'Pipelines & Tankers',
      outputGoodKey: 'industrial_turbines',
      unitsPerContainer: 8,
      baseUnitsPerHour: 5,
      unitBaseSellCash: 6800,
      baseLineCostCash: 48000,
      sortOrder: 4,
    ),
    TradeSectorConfig(
      sectorKey: 'rocket_factory',
      sectorNameAr: 'الصناعات الفضائية',
      sectorNameEn: 'Aerospace Manufacturing',
      line1NameAr: 'سبائك تيتانيوم',
      line1NameEn: 'Titanium Alloys',
      line2NameAr: 'محركات دفع',
      line2NameEn: 'Propulsion Engines',
      line3NameAr: 'تجميع صواريخ',
      line3NameEn: 'Rocket Assembly',
      line4NameAr: 'منصات توجيه',
      line4NameEn: 'Launch Logistics',
      outputGoodKey: 'gold_rare_metals',
      unitsPerContainer: 12,
      baseUnitsPerHour: 4,
      unitBaseSellCash: 9500,
      baseLineCostCash: 85000,
      sortOrder: 5,
    ),
  ];

  static const List<TradeBuyerConfig> defaultBuyers = <TradeBuyerConfig>[
    TradeBuyerConfig(
      buyerKey: 'dubai_retail',
      nameAr: 'دبي القابضة للتجزئة',
      nameEn: 'Dubai Retail Holding',
      regionAr: 'الخليج العربي',
      regionEn: 'Arabian Gulf',
      bonusMultiplier: 1.05,
      requestedGoods: <String>['luxury_fashion', 'colombian_espresso'],
      sortOrder: 1,
    ),
    TradeBuyerConfig(
      buyerKey: 'berlin_renewable',
      nameAr: 'اتحاد برلين للطاقة المتجددة',
      nameEn: 'Berlin Renewable Consortium',
      regionAr: 'الاتحاد الأوروبي',
      regionEn: 'European Union',
      bonusMultiplier: 1.08,
      requestedGoods: <String>['solar_panels', 'industrial_turbines'],
      sortOrder: 2,
    ),
    TradeBuyerConfig(
      buyerKey: 'tokyo_tech',
      nameAr: 'مجموعة طوكيو للتكنولوجيا',
      nameEn: 'Tokyo Tech Conglomerate',
      regionAr: 'شرق آسيا',
      regionEn: 'East Asia',
      bonusMultiplier: 1.08,
      requestedGoods: <String>['ai_chips', 'auto_parts'],
      sortOrder: 3,
    ),
    TradeBuyerConfig(
      buyerKey: 'london_metals',
      nameAr: 'بنك وخزائن لندن للمعادن',
      nameEn: 'London Metals Bank & Vaults',
      regionAr: 'المملكة المتحدة',
      regionEn: 'United Kingdom',
      bonusMultiplier: 1.07,
      requestedGoods: <String>['gold_rare_metals', 'luxury_cars'],
      sortOrder: 4,
    ),
    TradeBuyerConfig(
      buyerKey: 'singapore_trade',
      nameAr: 'منظمة سنغافورة للتجارة الحرة',
      nameEn: 'Singapore Free Trade Org',
      regionAr: 'جنوب شرق آسيا',
      regionEn: 'Southeast Asia',
      bonusMultiplier: 1.06,
      requestedGoods: <String>[
        'auto_parts',
        'luxury_fashion',
        'colombian_espresso',
      ],
      sortOrder: 5,
    ),
    TradeBuyerConfig(
      buyerKey: 'north_africa_supply',
      nameAr: 'هيئة إمداد شمال أفريقيا',
      nameEn: 'North Africa Supply Authority',
      regionAr: 'شمال أفريقيا',
      regionEn: 'North Africa',
      bonusMultiplier: 1.05,
      requestedGoods: <String>[
        'solar_panels',
        'luxury_cars',
        'industrial_turbines',
      ],
      sortOrder: 6,
    ),
    TradeBuyerConfig(
      buyerKey: 'zurich_private',
      nameAr: 'النخبة المصرفية الخاصة زيورخ',
      nameEn: 'Zurich Private Banking Elite',
      regionAr: 'سويسرا',
      regionEn: 'Switzerland',
      bonusMultiplier: 1.09,
      requestedGoods: <String>['gold_rare_metals', 'ai_chips'],
      sortOrder: 7,
    ),
  ];

  static bool isTradeOrFactoryKey(String key) {
    final String clean = key.trim().toLowerCase();
    return clean == 'import_export' ||
        defaultSectors.any((TradeSectorConfig s) => s.sectorKey == clean);
  }
}

class PlayerTradeCompany {
  const PlayerTradeCompany({
    required this.userId,
    this.licenseActive = false,
    this.licenseActivatedAt,
    this.warehouseCapacity = 10,
    this.dailyContainersUsed = 0,
    this.dailyUsageDate,
    this.shipmentsCompleted = 0,
    this.totalTradeRevenueCash = 0,
    this.tradeReputation = 0,
  });

  final String userId;
  final bool licenseActive;
  final DateTime? licenseActivatedAt;
  final int warehouseCapacity;
  final int dailyContainersUsed;
  final DateTime? dailyUsageDate;
  final int shipmentsCompleted;
  final int totalTradeRevenueCash;
  final int tradeReputation;

  PlayerTradeCompany copyWith({
    bool? licenseActive,
    DateTime? licenseActivatedAt,
    int? warehouseCapacity,
    int? dailyContainersUsed,
    DateTime? dailyUsageDate,
    int? shipmentsCompleted,
    int? totalTradeRevenueCash,
    int? tradeReputation,
  }) {
    return PlayerTradeCompany(
      userId: userId,
      licenseActive: licenseActive ?? this.licenseActive,
      licenseActivatedAt: licenseActivatedAt ?? this.licenseActivatedAt,
      warehouseCapacity: warehouseCapacity ?? this.warehouseCapacity,
      dailyContainersUsed: dailyContainersUsed ?? this.dailyContainersUsed,
      dailyUsageDate: dailyUsageDate ?? this.dailyUsageDate,
      shipmentsCompleted: shipmentsCompleted ?? this.shipmentsCompleted,
      totalTradeRevenueCash:
          totalTradeRevenueCash ?? this.totalTradeRevenueCash,
      tradeReputation: tradeReputation ?? this.tradeReputation,
    );
  }

  factory PlayerTradeCompany.fromJson(Map<Object?, Object?> raw) {
    return PlayerTradeCompany(
      userId: (raw['user_id'] ?? '').toString().trim(),
      licenseActive: _readBool(raw['license_active']) ?? false,
      licenseActivatedAt: _readDateTime(raw['license_activated_at']),
      warehouseCapacity:
          (_readInt(raw['warehouse_capacity']) ?? 10).clamp(10, 50),
      dailyContainersUsed: _readInt(raw['daily_containers_used']) ?? 0,
      dailyUsageDate: _readDateTime(raw['daily_usage_date']),
      shipmentsCompleted: _readInt(raw['shipments_completed']) ?? 0,
      totalTradeRevenueCash: _readInt(raw['total_trade_revenue_cash']) ?? 0,
      tradeReputation: _readInt(raw['trade_reputation']) ?? 0,
    );
  }
}

class PlayerTradeSector {
  const PlayerTradeSector({
    required this.userId,
    required this.sectorKey,
    this.stage1Level = 1,
    this.stage2Level = 1,
    this.stage3Level = 1,
    this.logisticsLevel = 1,
    this.unitsStored = 0.0,
    this.lastSyncAt,
  });

  final String userId;
  final String sectorKey;
  final int stage1Level;
  final int stage2Level;
  final int stage3Level;
  final int logisticsLevel;
  final double unitsStored;
  final DateTime? lastSyncAt;

  int get wholeUnitsStored => unitsStored.floor();

  int lineLevel(int index) {
    switch (index) {
      case 1:
        return stage1Level;
      case 2:
        return stage2Level;
      case 3:
        return stage3Level;
      default:
        return logisticsLevel;
    }
  }

  PlayerTradeSector copyWith({
    int? stage1Level,
    int? stage2Level,
    int? stage3Level,
    int? logisticsLevel,
    double? unitsStored,
    DateTime? lastSyncAt,
  }) {
    return PlayerTradeSector(
      userId: userId,
      sectorKey: sectorKey,
      stage1Level: stage1Level ?? this.stage1Level,
      stage2Level: stage2Level ?? this.stage2Level,
      stage3Level: stage3Level ?? this.stage3Level,
      logisticsLevel: logisticsLevel ?? this.logisticsLevel,
      unitsStored: unitsStored ?? this.unitsStored,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    );
  }

  factory PlayerTradeSector.fromJson(Map<Object?, Object?> raw) {
    return PlayerTradeSector(
      userId: (raw['user_id'] ?? '').toString().trim(),
      sectorKey: (raw['sector_key'] ?? '').toString().trim().toLowerCase(),
      stage1Level: (_readInt(raw['stage1_level']) ?? 1).clamp(1, 50),
      stage2Level: (_readInt(raw['stage2_level']) ?? 1).clamp(1, 50),
      stage3Level: (_readInt(raw['stage3_level']) ?? 1).clamp(1, 50),
      logisticsLevel: (_readInt(raw['logistics_level']) ?? 1).clamp(1, 50),
      unitsStored: _readDouble(raw['units_stored']) ?? 0.0,
      lastSyncAt: _readDateTime(raw['last_sync_at']),
    );
  }
}

class TradeDailyGoodUsage {
  const TradeDailyGoodUsage({
    required this.goodKey,
    this.importedContainers = 0,
    this.exportShipmentsCount = 0,
  });

  final String goodKey;
  final int importedContainers;
  final int exportShipmentsCount;

  factory TradeDailyGoodUsage.fromJson(Map<Object?, Object?> raw) {
    return TradeDailyGoodUsage(
      goodKey: (raw['good_key'] ?? '').toString().trim().toLowerCase(),
      importedContainers: _readInt(raw['imported_containers']) ?? 0,
      exportShipmentsCount: _readInt(raw['export_shipments_count']) ?? 0,
    );
  }
}

class TradeShipment {
  const TradeShipment({
    required this.id,
    required this.userId,
    required this.direction,
    required this.goodKey,
    this.buyerKey,
    required this.containers,
    this.costCash = 0,
    this.payoutCash = 0,
    this.buyerMultiplier = 1.0,
    this.saturationPenaltyPct = 0,
    this.startedAt,
    required this.arrivesAt,
    this.claimed = false,
  });

  final String id;
  final String userId;
  final String direction;
  final String goodKey;
  final String? buyerKey;
  final int containers;
  final int costCash;
  final int payoutCash;
  final double buyerMultiplier;
  final int saturationPenaltyPct;
  final DateTime? startedAt;
  final DateTime arrivesAt;
  final bool claimed;

  bool get isImport => direction == 'import';
  bool get isExport => direction == 'export';

  bool isReadyAt(DateTime serverNowUtc) =>
      !claimed && !arrivesAt.toUtc().isAfter(serverNowUtc.toUtc());

  bool isInTransitAt(DateTime serverNowUtc) =>
      !claimed && arrivesAt.toUtc().isAfter(serverNowUtc.toUtc());

  double progressAt(DateTime serverNowUtc) {
    final DateTime? start = startedAt;
    if (start == null) {
      return isReadyAt(serverNowUtc) ? 1.0 : 0.0;
    }
    final int totalMs = arrivesAt.toUtc().difference(start.toUtc()).inMilliseconds;
    if (totalMs <= 0) {
      return 1.0;
    }
    final int elapsedMs =
        serverNowUtc.toUtc().difference(start.toUtc()).inMilliseconds;
    return (elapsedMs / totalMs).clamp(0.0, 1.0);
  }

  TradeShipment copyWith({
    DateTime? arrivesAt,
    bool? claimed,
  }) {
    return TradeShipment(
      id: id,
      userId: userId,
      direction: direction,
      goodKey: goodKey,
      buyerKey: buyerKey,
      containers: containers,
      costCash: costCash,
      payoutCash: payoutCash,
      buyerMultiplier: buyerMultiplier,
      saturationPenaltyPct: saturationPenaltyPct,
      startedAt: startedAt,
      arrivesAt: arrivesAt ?? this.arrivesAt,
      claimed: claimed ?? this.claimed,
    );
  }

  factory TradeShipment.fromJson(Map<Object?, Object?> raw) {
    return TradeShipment(
      id: (raw['id'] ?? '').toString().trim(),
      userId: (raw['user_id'] ?? '').toString().trim(),
      direction: (raw['direction'] ?? 'import').toString().trim().toLowerCase(),
      goodKey: (raw['good_key'] ?? '').toString().trim().toLowerCase(),
      buyerKey: raw['buyer_key']?.toString().trim().toLowerCase(),
      containers: _readInt(raw['containers']) ?? 1,
      costCash: _readInt(raw['cost_cash']) ?? 0,
      payoutCash: _readInt(raw['payout_cash']) ?? 0,
      buyerMultiplier: _readDouble(raw['buyer_multiplier']) ?? 1.0,
      saturationPenaltyPct: _readInt(raw['saturation_penalty_pct']) ?? 0,
      startedAt: _readDateTime(raw['started_at']),
      arrivesAt: _readDateTime(raw['arrives_at']) ?? DateTime.now().toUtc(),
      claimed: _readBool(raw['claimed']) ?? false,
    );
  }
}

class TradeExportQuote {
  const TradeExportQuote({
    required this.isRequestedMatch,
    required this.buyerMultiplier,
    required this.saturationPenaltyPct,
    required this.customsFeePct,
    required this.netPayoutCash,
  });

  final bool isRequestedMatch;
  final double buyerMultiplier;
  final int saturationPenaltyPct;
  final int customsFeePct;
  final int netPayoutCash;
}

class TradeMutationResult {
  const TradeMutationResult({
    required this.success,
    this.serverNowUtc,
    this.cashSpent = 0,
    this.collectedCash = 0,
    this.bullionSpent = 0,
    this.reputationGained = 0,
    this.containersAdded = 0,
    this.unitsSold = 0,
  });

  final bool success;
  final DateTime? serverNowUtc;
  final int cashSpent;
  final int collectedCash;
  final int bullionSpent;
  final int reputationGained;
  final int containersAdded;
  final int unitsSold;

  factory TradeMutationResult.fromJson(Map<Object?, Object?> raw) {
    return TradeMutationResult(
      success: _readBool(raw['success']) ?? true,
      serverNowUtc: _readDateTime(raw['server_now_utc']),
      cashSpent: _readInt(raw['cash_spent']) ?? 0,
      collectedCash: _readInt(raw['collected_cash']) ?? 0,
      bullionSpent: _readInt(raw['bullion_spent']) ?? 0,
      reputationGained: _readInt(raw['reputation_gained']) ?? 0,
      containersAdded: _readInt(raw['containers_added']) ?? 0,
      unitsSold: _readInt(raw['units_sold']) ?? 0,
    );
  }
}

/// Deterministic calculator matching SQL helpers 1-to-1.
final class TradeCalculator {
  const TradeCalculator._();

  static int bottleneckSpread(int s1, int s2, int s3) {
    final int maxL = math.max<int>(s1, math.max<int>(s2, s3));
    final int minL = math.min<int>(s1, math.min<int>(s2, s3));
    return math.max<int>(0, maxL - minL);
  }

  static int bottleneckEfficiencyPct(
    int s1,
    int s2,
    int s3, {
    TradeGlobalConfig config = TradeGlobalConfig.defaults,
  }) {
    final int spread = bottleneckSpread(s1, s2, s3);
    return math.max<int>(
      config.bottleneckMinEfficiencyPct,
      100 - (spread * config.bottleneckPenaltyPerLevelPct),
    );
  }

  static int bottleneckMinLine(int s1, int s2, int s3) =>
      math.min<int>(s1, math.min<int>(s2, s3));

  static int sectorStorageCap(
    int logisticsLevel, {
    TradeGlobalConfig config = TradeGlobalConfig.defaults,
  }) {
    return config.factoryBaseStorage +
        ((math.max<int>(1, logisticsLevel) - 1) *
            config.factoryStoragePerLogistics);
  }

  static double sectorHourlyRate(
    TradeSectorConfig cfg,
    PlayerTradeSector sector, {
    TradeGlobalConfig globalConfig = TradeGlobalConfig.defaults,
  }) {
    final int minLine = bottleneckMinLine(
      sector.stage1Level,
      sector.stage2Level,
      sector.stage3Level,
    );
    final int effPct = bottleneckEfficiencyPct(
      sector.stage1Level,
      sector.stage2Level,
      sector.stage3Level,
      config: globalConfig,
    );
    final double logisticsSpeed = 1.0 +
        ((sector.logisticsLevel - 1) *
            globalConfig.logisticsSpeedPctPerLevel /
            100.0);
    return cfg.baseUnitsPerHour * minLine * (effPct / 100.0) * logisticsSpeed;
  }

  static int sectorLineUpgradeCost(
    TradeSectorConfig cfg,
    int currentLevel,
  ) {
    if (currentLevel >= cfg.maxLineLevel) {
      return 0;
    }
    return math.max<int>(
      1,
      (cfg.baseLineCostCash * math.pow(1.28, math.max<int>(0, currentLevel - 1)))
          .round(),
    );
  }

  static int factoryInstantSellPayout(
    TradeSectorConfig cfg,
    int quantity, {
    TradeGlobalConfig globalConfig = TradeGlobalConfig.defaults,
  }) {
    if (quantity <= 0) {
      return 0;
    }
    return math.max<int>(
      1,
      (quantity *
              cfg.unitBaseSellCash *
              ((100 - globalConfig.factoryInstantSellFeePct) / 100.0))
          .round(),
    );
  }

  static int warehouseExpandCost(int currentCapacity) {
    switch (currentCapacity) {
      case 10:
        return 25000;
      case 20:
        return 60000;
      case 30:
        return 135000;
      case 40:
        return 280000;
      default:
        return 0;
    }
  }

  static int importTotalCostCash(
    TradeGoodConfig good,
    int containers, {
    TradeGlobalConfig globalConfig = TradeGlobalConfig.defaults,
  }) {
    return math.max<int>(
      1,
      (containers *
              good.importPriceCash *
              ((100 + globalConfig.customsFeePct) / 100.0))
          .round(),
    );
  }

  static int marketSaturationPenaltyPct(
    int exportShipmentsToday, {
    TradeGlobalConfig globalConfig = TradeGlobalConfig.defaults,
  }) {
    if (exportShipmentsToday <= 0) {
      return 0;
    }
    final int steps =
        exportShipmentsToday ~/ globalConfig.saturationStepShipments;
    return math.min<int>(
      globalConfig.saturationMaxPct,
      steps * globalConfig.saturationStepPct,
    );
  }

  static TradeExportQuote computeExportQuote({
    required TradeGoodConfig good,
    required TradeBuyerConfig buyer,
    required int containers,
    required int exportShipmentsToday,
    TradeGlobalConfig globalConfig = TradeGlobalConfig.defaults,
  }) {
    final bool isMatch = buyer.requestedGoods.contains(good.goodKey);
    final double buyerMult = isMatch
        ? buyer.bonusMultiplier
        : ((100 - globalConfig.unrequestedBuyerPenaltyPct) / 100.0);
    final int satPct = marketSaturationPenaltyPct(
      exportShipmentsToday,
      globalConfig: globalConfig,
    );
    final int netPayout = math.max<int>(
      1,
      (containers *
              good.exportBasePriceCash *
              buyerMult *
              ((100 - satPct) / 100.0) *
              ((100 - globalConfig.customsFeePct) / 100.0))
          .round(),
    );
    return TradeExportQuote(
      isRequestedMatch: isMatch,
      buyerMultiplier: buyerMult,
      saturationPenaltyPct: satPct,
      customsFeePct: globalConfig.customsFeePct,
      netPayoutCash: netPayout,
    );
  }

  static int warehouseUsed(Map<String, int> warehouse) {
    int total = 0;
    for (final int qty in warehouse.values) {
      if (qty > 0) {
        total += qty;
      }
    }
    return total;
  }

  static int inTransitImportContainers(List<TradeShipment> shipments) {
    int total = 0;
    for (final TradeShipment s in shipments) {
      if (!s.claimed && s.isImport) {
        total += s.containers;
      }
    }
    return total;
  }

  static DateTime cairoDateForUtc(DateTime serverNowUtc) {
    final DateTime utc = serverNowUtc.toUtc();
    final int offsetHours = (utc.month >= 5 && utc.month <= 10) ? 3 : 2;
    final DateTime cairo = utc.add(Duration(hours: offsetHours));
    return DateTime.utc(cairo.year, cairo.month, cairo.day);
  }

  static int effectiveDailyContainersUsed(
    PlayerTradeCompany company,
    DateTime serverNowUtc,
  ) {
    final DateTime? recorded = company.dailyUsageDate;
    if (recorded == null) {
      return 0;
    }
    final DateTime cairoToday = cairoDateForUtc(serverNowUtc);
    final bool sameCairoDay = recorded.year == cairoToday.year &&
        recorded.month == cairoToday.month &&
        recorded.day == cairoToday.day;
    return sameCairoDay ? company.dailyContainersUsed : 0;
  }

  static String goodDisplayName(
    String goodKey, {
    required bool isArabic,
    List<TradeGoodConfig> goods = TradeCatalog.defaultGoods,
  }) {
    final String clean = goodKey.trim().toLowerCase();
    for (final TradeGoodConfig g in goods) {
      if (g.goodKey == clean) {
        return g.localizedName(isArabic: isArabic);
      }
    }
    return goodKey;
  }

  static String buyerDisplayName(
    String buyerKey, {
    required bool isArabic,
    List<TradeBuyerConfig> buyers = TradeCatalog.defaultBuyers,
  }) {
    final String clean = buyerKey.trim().toLowerCase();
    for (final TradeBuyerConfig b in buyers) {
      if (b.buyerKey == clean) {
        return b.localizedName(isArabic: isArabic);
      }
    }
    return buyerKey;
  }
}

int? _readInt(Object? raw) {
  if (raw is int) {
    return raw;
  }
  if (raw is num) {
    return raw.toInt();
  }
  if (raw is String) {
    return int.tryParse(raw.trim()) ?? double.tryParse(raw.trim())?.toInt();
  }
  return null;
}

double? _readDouble(Object? raw) {
  if (raw is double) {
    return raw;
  }
  if (raw is num) {
    return raw.toDouble();
  }
  if (raw is String) {
    return double.tryParse(raw.trim());
  }
  return null;
}

bool? _readBool(Object? raw) {
  if (raw is bool) {
    return raw;
  }
  if (raw is num) {
    return raw != 0;
  }
  if (raw is String) {
    final String lower = raw.trim().toLowerCase();
    if (lower == 'true' || lower == '1') {
      return true;
    }
    if (lower == 'false' || lower == '0') {
      return false;
    }
  }
  return null;
}

DateTime? _readDateTime(Object? raw) {
  if (raw is DateTime) {
    return raw.toUtc();
  }
  if (raw is String) {
    return DateTime.tryParse(raw.trim())?.toUtc();
  }
  return null;
}
