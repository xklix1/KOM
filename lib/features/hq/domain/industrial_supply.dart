import 'dart:math' as math;

/// Centralized config for the 5 industrial supply chains and container exports.
/// Matches `public.industrial_sector_configs` in step 5.2 1-to-1.
class IndustrialSectorConfig {
  const IndustrialSectorConfig({
    required this.buildingKey,
    required this.sectorCode,
    required this.sectorNameAr,
    required this.sectorNameEn,
    required this.productNameAr,
    required this.productNameEn,
    required this.commodityNameAr,
    required this.commodityNameEn,
    required this.stage1NameAr,
    required this.stage1NameEn,
    required this.stage2NameAr,
    required this.stage2NameEn,
    required this.stage3NameAr,
    required this.stage3NameEn,
    required this.logisticsNameAr,
    required this.logisticsNameEn,
    required this.containerCapacity,
    required this.maxStageLevel,
    required this.licenseCostCash,
    required this.stage1BaseCostCash,
    required this.stage2BaseCostCash,
    required this.stage3BaseCostCash,
    required this.logisticsBaseCostCash,
    required this.stageCostGrowth,
    required this.baseBatchCostCash,
    required this.unitExportPriceCash,
    required this.baseBatchDurationSeconds,
    required this.exportBullionReward,
    this.enabled = true,
  });

  final String buildingKey;
  final String sectorCode;
  final String sectorNameAr;
  final String sectorNameEn;
  final String productNameAr;
  final String productNameEn;
  final String commodityNameAr;
  final String commodityNameEn;
  final String stage1NameAr;
  final String stage1NameEn;
  final String stage2NameAr;
  final String stage2NameEn;
  final String stage3NameAr;
  final String stage3NameEn;
  final String logisticsNameAr;
  final String logisticsNameEn;
  final int containerCapacity;
  final int maxStageLevel;
  final int licenseCostCash;
  final int stage1BaseCostCash;
  final int stage2BaseCostCash;
  final int stage3BaseCostCash;
  final int logisticsBaseCostCash;
  final double stageCostGrowth;
  final int baseBatchCostCash;
  final int unitExportPriceCash;
  final int baseBatchDurationSeconds;
  final int exportBullionReward;
  final bool enabled;

  String stageTitle(int stageIndex, {required bool isArabic}) {
    switch (stageIndex) {
      case 1:
        return isArabic ? stage1NameAr : stage1NameEn;
      case 2:
        return isArabic ? stage2NameAr : stage2NameEn;
      case 3:
        return isArabic ? stage3NameAr : stage3NameEn;
      default:
        return isArabic ? logisticsNameAr : logisticsNameEn;
    }
  }

  int stageBaseCost(int stageIndex) {
    switch (stageIndex) {
      case 1:
        return stage1BaseCostCash;
      case 2:
        return stage2BaseCostCash;
      case 3:
        return stage3BaseCostCash;
      default:
        return logisticsBaseCostCash;
    }
  }

  factory IndustrialSectorConfig.fromJson(Map<Object?, Object?> raw) {
    return IndustrialSectorConfig(
      buildingKey: (raw['building_key'] ?? '').toString().trim().toLowerCase(),
      sectorCode: (raw['sector_code'] ?? '').toString().trim().toLowerCase(),
      sectorNameAr: (raw['sector_name_ar'] ?? '').toString(),
      sectorNameEn: (raw['sector_name_en'] ?? '').toString(),
      productNameAr: (raw['product_name_ar'] ?? '').toString(),
      productNameEn: (raw['product_name_en'] ?? '').toString(),
      commodityNameAr: (raw['commodity_name_ar'] ?? '').toString(),
      commodityNameEn: (raw['commodity_name_en'] ?? '').toString(),
      stage1NameAr: (raw['stage1_name_ar'] ?? 'المرحلة 1').toString(),
      stage1NameEn: (raw['stage1_name_en'] ?? 'Stage 1').toString(),
      stage2NameAr: (raw['stage2_name_ar'] ?? 'المرحلة 2').toString(),
      stage2NameEn: (raw['stage2_name_en'] ?? 'Stage 2').toString(),
      stage3NameAr: (raw['stage3_name_ar'] ?? 'المرحلة 3').toString(),
      stage3NameEn: (raw['stage3_name_en'] ?? 'Stage 3').toString(),
      logisticsNameAr: (raw['logistics_name_ar'] ?? 'اللوجستيات').toString(),
      logisticsNameEn: (raw['logistics_name_en'] ?? 'Logistics').toString(),
      containerCapacity: _readInt(raw['container_capacity']) ?? 10,
      maxStageLevel: _readInt(raw['max_stage_level']) ?? 10,
      licenseCostCash: _readInt(raw['license_cost_cash']) ?? 25000,
      stage1BaseCostCash: _readInt(raw['stage1_base_cost_cash']) ?? 4500,
      stage2BaseCostCash: _readInt(raw['stage2_base_cost_cash']) ?? 9000,
      stage3BaseCostCash: _readInt(raw['stage3_base_cost_cash']) ?? 16000,
      logisticsBaseCostCash: _readInt(raw['logistics_base_cost_cash']) ?? 11000,
      stageCostGrowth: _readDouble(raw['stage_cost_growth']) ?? 1.38,
      baseBatchCostCash: _readInt(raw['base_batch_cost_cash']) ?? 6000,
      unitExportPriceCash: _readInt(raw['unit_export_price_cash']) ?? 850,
      baseBatchDurationSeconds:
          _readInt(raw['base_batch_duration_seconds']) ?? 3600,
      exportBullionReward: _readInt(raw['export_bullion_reward']) ?? 0,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

final class IndustrialSectorCatalog {
  const IndustrialSectorCatalog._();

  static const List<IndustrialSectorConfig> defaults = <IndustrialSectorConfig>[
    IndustrialSectorConfig(
      buildingKey: 'food_factory',
      sectorCode: 'food',
      sectorNameAr: 'الصناعات الغذائية',
      sectorNameEn: 'Food Processing',
      productNameAr: 'سلع تموينية وغذائية فاخرة',
      productNameEn: 'Premium Packaged Foods',
      commodityNameAr: 'قهوة ومحاصيل راقية',
      commodityNameEn: 'Specialty Coffee & Crops',
      stage1NameAr: 'خط الفرز والطحن',
      stage1NameEn: 'Sorting & Milling',
      stage2NameAr: 'المعالجة والتنقية',
      stage2NameEn: 'Thermal Processing',
      stage3NameAr: 'التعبئة والتغليف المعقم',
      stage3NameEn: 'Sealed Packaging',
      logisticsNameAr: 'سلسلة التبريد والتصدير',
      logisticsNameEn: 'Cold-Chain Logistics',
      containerCapacity: 20,
      maxStageLevel: 10,
      licenseCostCash: 25000,
      stage1BaseCostCash: 4500,
      stage2BaseCostCash: 9000,
      stage3BaseCostCash: 16000,
      logisticsBaseCostCash: 11000,
      stageCostGrowth: 1.38,
      baseBatchCostCash: 6000,
      unitExportPriceCash: 850,
      baseBatchDurationSeconds: 3600,
      exportBullionReward: 0,
    ),
    IndustrialSectorConfig(
      buildingKey: 'car_factory',
      sectorCode: 'auto',
      sectorNameAr: 'تجميع السيارات',
      sectorNameEn: 'Auto Assembly',
      productNameAr: 'سيارات سيدان وتجارية',
      productNameEn: 'Sedan & Fleet Vehicles',
      commodityNameAr: 'قطع غيار وهياكل مركبات',
      commodityNameEn: 'Chassis & Components',
      stage1NameAr: 'كبس الهياكل المعدنية',
      stage1NameEn: 'Chassis Stamping',
      stage2NameAr: 'خط المحركات والنقل',
      stage2NameEn: 'Powertrain Line',
      stage3NameAr: 'التجميع النهائي والاختبار',
      stage3NameEn: 'Final Assembly & QA',
      logisticsNameAr: 'ناقلات الشحن المينائية',
      logisticsNameEn: 'Fleet Port Carriers',
      containerCapacity: 8,
      maxStageLevel: 10,
      licenseCostCash: 110000,
      stage1BaseCostCash: 18000,
      stage2BaseCostCash: 36000,
      stage3BaseCostCash: 68000,
      logisticsBaseCostCash: 42000,
      stageCostGrowth: 1.38,
      baseBatchCostCash: 28000,
      unitExportPriceCash: 9800,
      baseBatchDurationSeconds: 7200,
      exportBullionReward: 1,
    ),
    IndustrialSectorConfig(
      buildingKey: 'chip_factory',
      sectorCode: 'semiconductor',
      sectorNameAr: 'أشباه الموصلات',
      sectorNameEn: 'Semiconductors',
      productNameAr: 'رقائق كوانتم وسيرفرات AI',
      productNameEn: 'Quantum & AI Chips',
      commodityNameAr: 'رقائق ذكاء اصطناعي',
      commodityNameEn: 'AI Silicon Wafers',
      stage1NameAr: 'تنقية شرائح السيليكون',
      stage1NameEn: 'Silicon Wafer Prep',
      stage2NameAr: 'الطباعة الضوئية الدقيقة',
      stage2NameEn: 'EUV Lithography',
      stage3NameAr: 'التغليف الكوانتي والاختبار',
      stage3NameEn: 'Quantum Packaging',
      logisticsNameAr: 'حاويات الشحن فائقة الأمان',
      logisticsNameEn: 'Clean-Room Export',
      containerCapacity: 40,
      maxStageLevel: 10,
      licenseCostCash: 210000,
      stage1BaseCostCash: 34000,
      stage2BaseCostCash: 68000,
      stage3BaseCostCash: 128000,
      logisticsBaseCostCash: 78000,
      stageCostGrowth: 1.38,
      baseBatchCostCash: 55000,
      unitExportPriceCash: 4000,
      baseBatchDurationSeconds: 10800,
      exportBullionReward: 2,
    ),
    IndustrialSectorConfig(
      buildingKey: 'petrochemicals',
      sectorCode: 'petrochemical',
      sectorNameAr: 'البتروكيماويات',
      sectorNameEn: 'Petrochemicals',
      productNameAr: 'بوليمرات ووقود طائرات عالي النقاوة',
      productNameEn: 'Aviation Fuel & Polymers',
      commodityNameAr: 'توربينات ومشتقات بترولية',
      commodityNameEn: 'Refined Derivatives',
      stage1NameAr: 'وحدة التكسير الحراري',
      stage1NameEn: 'Thermal Cracking',
      stage2NameAr: 'مفاعل البلمرة والتنقية',
      stage2NameEn: 'Polymer Synthesis',
      stage3NameAr: 'تكرير الوقود الفائق',
      stage3NameEn: 'High-Octane Refining',
      logisticsNameAr: 'ناقلات الصهاريج الدولية',
      logisticsNameEn: 'Marine Tanker Ops',
      containerCapacity: 8,
      maxStageLevel: 10,
      licenseCostCash: 320000,
      stage1BaseCostCash: 52000,
      stage2BaseCostCash: 104000,
      stage3BaseCostCash: 195000,
      logisticsBaseCostCash: 118000,
      stageCostGrowth: 1.38,
      baseBatchCostCash: 85000,
      unitExportPriceCash: 31500,
      baseBatchDurationSeconds: 14400,
      exportBullionReward: 3,
    ),
    IndustrialSectorConfig(
      buildingKey: 'rocket_factory',
      sectorCode: 'aerospace',
      sectorNameAr: 'الصناعات الفضائية',
      sectorNameEn: 'Aerospace Manufacturing',
      productNameAr: 'مركبات فضائية ومحطات مدارية',
      productNameEn: 'Orbital Craft & Modules',
      commodityNameAr: 'سبائك ومركبات فضائية',
      commodityNameEn: 'Aerospace Alloys',
      stage1NameAr: 'سبك السبائك الفضائية',
      stage1NameEn: 'Alloy Forging',
      stage2NameAr: 'محركات الدفع الصاروخي',
      stage2NameEn: 'Propulsion Assembly',
      stage3NameAr: 'وحدة الملاحة والمدار',
      stage3NameEn: 'Avionics Integration',
      logisticsNameAr: 'منصة الشحن المداري الثقيل',
      logisticsNameEn: 'Heavy Launch Logistics',
      containerCapacity: 12,
      maxStageLevel: 10,
      licenseCostCash: 850000,
      stage1BaseCostCash: 135000,
      stage2BaseCostCash: 270000,
      stage3BaseCostCash: 510000,
      logisticsBaseCostCash: 310000,
      stageCostGrowth: 1.38,
      baseBatchCostCash: 220000,
      unitExportPriceCash: 58000,
      baseBatchDurationSeconds: 21600,
      exportBullionReward: 5,
    ),
  ];

  static final Map<String, IndustrialSectorConfig> defaultsByKey =
      <String, IndustrialSectorConfig>{
    for (final IndustrialSectorConfig cfg in defaults) cfg.buildingKey: cfg,
  };

  static bool isIndustrialBuildingKey(String key) =>
      defaultsByKey.containsKey(key.trim().toLowerCase());
}

class PlayerIndustrialSector {
  const PlayerIndustrialSector({
    required this.userId,
    required this.buildingKey,
    this.licenseUnlocked = false,
    this.stage1Level = 0,
    this.stage2Level = 0,
    this.stage3Level = 0,
    this.logisticsLevel = 0,
    this.activeBatchStartedAt,
    this.activeBatchEndsAt,
    this.activeBatchContainers = 0,
    this.activeBatchPayoutCash = 0,
    this.activeBatchPayoutBullion = 0,
    this.exportsCompleted = 0,
    this.totalExportRevenueCash = 0,
  });

  final String userId;
  final String buildingKey;
  final bool licenseUnlocked;
  final int stage1Level;
  final int stage2Level;
  final int stage3Level;
  final int logisticsLevel;
  final DateTime? activeBatchStartedAt;
  final DateTime? activeBatchEndsAt;
  final int activeBatchContainers;
  final int activeBatchPayoutCash;
  final int activeBatchPayoutBullion;
  final int exportsCompleted;
  final int totalExportRevenueCash;

  bool get allStagesOperational =>
      licenseUnlocked &&
      stage1Level >= 1 &&
      stage2Level >= 1 &&
      stage3Level >= 1 &&
      logisticsLevel >= 1;

  int stageLevel(int stageIndex) {
    switch (stageIndex) {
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

  bool isBatchActiveAt(DateTime serverNowUtc) {
    final DateTime? endsAt = activeBatchEndsAt;
    if (endsAt == null) {
      return false;
    }
    return endsAt.toUtc().isAfter(serverNowUtc.toUtc());
  }

  bool isBatchReadyAt(DateTime serverNowUtc) {
    final DateTime? endsAt = activeBatchEndsAt;
    if (endsAt == null) {
      return false;
    }
    return !endsAt.toUtc().isAfter(serverNowUtc.toUtc());
  }

  double batchProgressAt(DateTime serverNowUtc) {
    final DateTime? startsAt = activeBatchStartedAt;
    final DateTime? endsAt = activeBatchEndsAt;
    if (startsAt == null || endsAt == null) {
      return 0.0;
    }
    final int totalMs =
        endsAt.toUtc().difference(startsAt.toUtc()).inMilliseconds;
    if (totalMs <= 0) {
      return 1.0;
    }
    final int elapsedMs =
        serverNowUtc.toUtc().difference(startsAt.toUtc()).inMilliseconds;
    return (elapsedMs / totalMs).clamp(0.0, 1.0);
  }

  PlayerIndustrialSector copyWith({
    bool? licenseUnlocked,
    int? stage1Level,
    int? stage2Level,
    int? stage3Level,
    int? logisticsLevel,
    DateTime? activeBatchStartedAt,
    DateTime? activeBatchEndsAt,
    bool clearActiveBatch = false,
    int? activeBatchContainers,
    int? activeBatchPayoutCash,
    int? activeBatchPayoutBullion,
    int? exportsCompleted,
    int? totalExportRevenueCash,
  }) {
    return PlayerIndustrialSector(
      userId: userId,
      buildingKey: buildingKey,
      licenseUnlocked: licenseUnlocked ?? this.licenseUnlocked,
      stage1Level: stage1Level ?? this.stage1Level,
      stage2Level: stage2Level ?? this.stage2Level,
      stage3Level: stage3Level ?? this.stage3Level,
      logisticsLevel: logisticsLevel ?? this.logisticsLevel,
      activeBatchStartedAt: clearActiveBatch
          ? null
          : (activeBatchStartedAt ?? this.activeBatchStartedAt),
      activeBatchEndsAt: clearActiveBatch
          ? null
          : (activeBatchEndsAt ?? this.activeBatchEndsAt),
      activeBatchContainers: clearActiveBatch
          ? 0
          : (activeBatchContainers ?? this.activeBatchContainers),
      activeBatchPayoutCash: clearActiveBatch
          ? 0
          : (activeBatchPayoutCash ?? this.activeBatchPayoutCash),
      activeBatchPayoutBullion: clearActiveBatch
          ? 0
          : (activeBatchPayoutBullion ?? this.activeBatchPayoutBullion),
      exportsCompleted: exportsCompleted ?? this.exportsCompleted,
      totalExportRevenueCash:
          totalExportRevenueCash ?? this.totalExportRevenueCash,
    );
  }

  factory PlayerIndustrialSector.fromJson(Map<Object?, Object?> raw) {
    return PlayerIndustrialSector(
      userId: (raw['user_id'] ?? '').toString().trim(),
      buildingKey: (raw['building_key'] ?? '').toString().trim().toLowerCase(),
      licenseUnlocked: _readBool(raw['license_unlocked']) ?? false,
      stage1Level: _readInt(raw['stage1_level']) ?? 0,
      stage2Level: _readInt(raw['stage2_level']) ?? 0,
      stage3Level: _readInt(raw['stage3_level']) ?? 0,
      logisticsLevel: _readInt(raw['logistics_level']) ?? 0,
      activeBatchStartedAt: _readDateTime(raw['active_batch_started_at']),
      activeBatchEndsAt: _readDateTime(raw['active_batch_ends_at']),
      activeBatchContainers: _readInt(raw['active_batch_containers']) ?? 0,
      activeBatchPayoutCash: _readInt(raw['active_batch_payout_cash']) ?? 0,
      activeBatchPayoutBullion:
          _readInt(raw['active_batch_payout_bullion']) ?? 0,
      exportsCompleted: _readInt(raw['exports_completed']) ?? 0,
      totalExportRevenueCash: _readInt(raw['total_export_revenue_cash']) ?? 0,
    );
  }
}

class IndustrialBatchQuote {
  const IndustrialBatchQuote({
    required this.totalSpeedBonusBps,
    required this.effectiveDurationSeconds,
    required this.effectiveBatchCostCash,
    required this.exportPayoutCash,
    required this.exportPayoutBullion,
  });

  final int totalSpeedBonusBps;
  final int effectiveDurationSeconds;
  final int effectiveBatchCostCash;
  final int exportPayoutCash;
  final int exportPayoutBullion;
}

/// Deterministic industrial calculator matching SQL `compute_industrial_sector_quote`.
final class IndustrialSupplyCalculator {
  const IndustrialSupplyCalculator._();

  static int computeLicenseCost({
    required IndustrialSectorConfig config,
    required int gearCostReductionBps,
  }) {
    final int costBps = gearCostReductionBps.clamp(0, 5000);
    return math.max(
      1,
      (config.licenseCostCash * (1.0 - costBps / 10000.0)).round(),
    );
  }

  static bool canUpgradeStage({
    required PlayerIndustrialSector sector,
    required IndustrialSectorConfig config,
    required int stageIndex,
  }) {
    if (!sector.licenseUnlocked) {
      return false;
    }
    if (stageIndex == 2 && sector.stage1Level < 1) {
      return false;
    }
    if (stageIndex == 3 && sector.stage2Level < 1) {
      return false;
    }
    if (stageIndex == 4 && sector.stage3Level < 1) {
      return false;
    }
    return sector.stageLevel(stageIndex) < config.maxStageLevel;
  }

  static int computeStageUpgradeCost({
    required IndustrialSectorConfig config,
    required int stageIndex,
    required int currentStageLevel,
    required int gearCostReductionBps,
  }) {
    final int baseCost = config.stageBaseCost(stageIndex);
    final int costBps = gearCostReductionBps.clamp(0, 5000);
    final double growth = math.pow(config.stageCostGrowth, currentStageLevel)
        .toDouble();
    return math.max(
      1,
      (baseCost * growth * (1.0 - costBps / 10000.0)).round(),
    );
  }

  static IndustrialBatchQuote computeBatchQuote({
    required IndustrialSectorConfig config,
    required PlayerIndustrialSector sector,
    required int shippingCompanyLevel,
    required int importExportLevel,
    int gearSpeedBonusBps = 0,
    int gearCostReductionBps = 0,
  }) {
    final int totalSpeedBps = math.max<int>(0, gearSpeedBonusBps) +
        math.max<int>(0, shippingCompanyLevel) * 150 +
        math.max<int>(0, importExportLevel) * 200 +
        math.max<int>(0, sector.logisticsLevel - 1) * 350;

    final int effectiveDuration = math.max<int>(
      60,
      (config.baseBatchDurationSeconds / (1.0 + totalSpeedBps / 10000.0))
          .round(),
    );

    final int clampedCostBps = gearCostReductionBps.clamp(0, 5000);
    final int effectiveBatchCost = math.max<int>(
      1,
      (config.baseBatchCostCash * (1.0 - clampedCostBps / 10000.0)).round(),
    );

    final int stageBonusSum = math.max<int>(0, sector.stage1Level - 1) +
        math.max<int>(0, sector.stage2Level - 1) +
        math.max<int>(0, sector.stage3Level - 1);
    final int logisticsBonus = math.max<int>(0, sector.logisticsLevel - 1);

    final int payoutCash = (config.containerCapacity *
            config.unitExportPriceCash *
            (1.0 + 0.12 * stageBonusSum) *
            (1.0 + 0.08 * logisticsBonus))
        .round();

    return IndustrialBatchQuote(
      totalSpeedBonusBps: totalSpeedBps,
      effectiveDurationSeconds: effectiveDuration,
      effectiveBatchCostCash: effectiveBatchCost,
      exportPayoutCash: payoutCash,
      exportPayoutBullion: config.exportBullionReward,
    );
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
