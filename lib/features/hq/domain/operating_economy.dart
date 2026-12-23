import 'dart:math' as math;

import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/features/hq/domain/hq_models.dart';

/// Centralized server-backed global economy tuning parameters.
/// Defaults match `public.economy_global_config` in step 5.1 1-to-1.
class EconomyGlobalConfig {
  const EconomyGlobalConfig({
    this.baseStorageHours = 8,
    this.storageHoursPerLevel = 0.75,
    this.maxStorageHours = 36,
    this.workerMaxCap = 50,
    this.workerBaseCapLv1 = 10,
    this.workerCapPerBuildingLevel = 1.25,
    this.workerCapPerHrLevel = 1.00,
    this.workerMaxMultiplier = 4.500,
    this.workerCurveBase = 1.0310,
    this.workerHireCostGrowth = 1.0450,
    this.levelProfitGrowthRate = 1.2200,
    this.supplyLevelCostStep = 0.1200,
    this.franchiseUnlockLevel = 10,
    this.franchisePriceBonusBps = 1000,
    this.defaultSupplyPackHours = 6,
    this.worldMineSupplyDiscountBps = 1500,
    this.darkMatterDailyConvertCap = 500,
    this.darkMatterToCashRate = 25000,
    this.darkMatterToBullionCost = 25,
    this.sovereignDividendCapHours = 24,
    this.allianceCreateCostCash = 25000,
    this.allianceMaxMembersBase = 20,
    this.allianceMaxMembersPerHq = 2,
    this.speedupFreeFinishSeconds = 30,
    this.speedupBullionScale = 1.0,
    this.speedupBullionExponent = 0.78,
  });

  static const EconomyGlobalConfig defaults = EconomyGlobalConfig();

  final int baseStorageHours;
  final double storageHoursPerLevel;
  final int maxStorageHours;
  final int workerMaxCap;
  final int workerBaseCapLv1;
  final double workerCapPerBuildingLevel;
  final double workerCapPerHrLevel;
  final double workerMaxMultiplier;
  final double workerCurveBase;
  final double workerHireCostGrowth;
  final double levelProfitGrowthRate;
  final double supplyLevelCostStep;
  final int franchiseUnlockLevel;
  final int franchisePriceBonusBps;
  final int defaultSupplyPackHours;
  final int worldMineSupplyDiscountBps;
  final int darkMatterDailyConvertCap;
  final int darkMatterToCashRate;
  final int darkMatterToBullionCost;
  final int sovereignDividendCapHours;
  final int allianceCreateCostCash;
  final int allianceMaxMembersBase;
  final int allianceMaxMembersPerHq;
  final int speedupFreeFinishSeconds;
  final double speedupBullionScale;
  final double speedupBullionExponent;

  factory EconomyGlobalConfig.fromJson(Map<Object?, Object?> raw) {
    return EconomyGlobalConfig(
      baseStorageHours:
          _parseInt(raw['base_storage_hours']) ?? defaults.baseStorageHours,
      storageHoursPerLevel: _parseDouble(raw['storage_hours_per_level']) ??
          defaults.storageHoursPerLevel,
      maxStorageHours:
          _parseInt(raw['max_storage_hours']) ?? defaults.maxStorageHours,
      workerMaxCap: _parseInt(raw['worker_max_cap']) ?? defaults.workerMaxCap,
      workerBaseCapLv1:
          _parseInt(raw['worker_base_cap_lv1']) ?? defaults.workerBaseCapLv1,
      workerCapPerBuildingLevel:
          _parseDouble(raw['worker_cap_per_building_level']) ??
              defaults.workerCapPerBuildingLevel,
      workerCapPerHrLevel: _parseDouble(raw['worker_cap_per_hr_level']) ??
          defaults.workerCapPerHrLevel,
      workerMaxMultiplier: _parseDouble(raw['worker_max_multiplier']) ??
          defaults.workerMaxMultiplier,
      workerCurveBase:
          _parseDouble(raw['worker_curve_base']) ?? defaults.workerCurveBase,
      workerHireCostGrowth: _parseDouble(raw['worker_hire_cost_growth']) ??
          defaults.workerHireCostGrowth,
      levelProfitGrowthRate: _parseDouble(raw['level_profit_growth_rate']) ??
          defaults.levelProfitGrowthRate,
      supplyLevelCostStep: _parseDouble(raw['supply_level_cost_step']) ??
          defaults.supplyLevelCostStep,
      franchiseUnlockLevel: _parseInt(raw['franchise_unlock_level']) ??
          defaults.franchiseUnlockLevel,
      franchisePriceBonusBps: _parseInt(raw['franchise_price_bonus_bps']) ??
          defaults.franchisePriceBonusBps,
      defaultSupplyPackHours: _parseInt(raw['default_supply_pack_hours']) ??
          defaults.defaultSupplyPackHours,
      worldMineSupplyDiscountBps:
          _parseInt(raw['world_mine_supply_discount_bps']) ??
              defaults.worldMineSupplyDiscountBps,
      darkMatterDailyConvertCap:
          _parseInt(raw['dark_matter_daily_convert_cap']) ??
              defaults.darkMatterDailyConvertCap,
      darkMatterToCashRate: _parseInt(raw['dark_matter_to_cash_rate']) ??
          defaults.darkMatterToCashRate,
      darkMatterToBullionCost: _parseInt(raw['dark_matter_to_bullion_cost']) ??
          defaults.darkMatterToBullionCost,
      sovereignDividendCapHours:
          _parseInt(raw['sovereign_dividend_cap_hours']) ??
              defaults.sovereignDividendCapHours,
      allianceCreateCostCash: _parseInt(raw['alliance_create_cost_cash']) ??
          defaults.allianceCreateCostCash,
      allianceMaxMembersBase: _parseInt(raw['alliance_max_members_base']) ??
          defaults.allianceMaxMembersBase,
      allianceMaxMembersPerHq:
          _parseInt(raw['alliance_max_members_per_hq']) ??
              defaults.allianceMaxMembersPerHq,
      speedupFreeFinishSeconds: _parseInt(raw['speedup_free_finish_seconds']) ??
          defaults.speedupFreeFinishSeconds,
      speedupBullionScale: _parseDouble(raw['speedup_bullion_scale']) ??
          defaults.speedupBullionScale,
      speedupBullionExponent: _parseDouble(raw['speedup_bullion_exponent']) ??
          defaults.speedupBullionExponent,
    );
  }
}

/// Per-building operating parameters matching `public.economy_building_configs`.
class BuildingEconomyConfig {
  const BuildingEconomyConfig({
    required this.buildingKey,
    required this.tier,
    required this.baseDemandPerHour,
    required this.unitPriceCash,
    required this.unitCogsCash,
    required this.workerHireCostCash,
    required this.workerWagePerHour,
    required this.supplyCostPerHourBase,
    required this.franchiseEligible,
    required this.franchiseUnlockCostCash,
    required this.roleLabelAr,
    required this.roleLabelEn,
    this.outputResource = GameResourceType.cash,
    this.enabled = true,
  });

  final String buildingKey;
  final int tier;
  final int baseDemandPerHour;
  final int unitPriceCash;
  final int unitCogsCash;
  final int workerHireCostCash;
  final int workerWagePerHour;
  final int supplyCostPerHourBase;
  final bool franchiseEligible;
  final int franchiseUnlockCostCash;
  final String roleLabelAr;
  final String roleLabelEn;
  final GameResourceType outputResource;
  final bool enabled;

  factory BuildingEconomyConfig.fromJson(Map<Object?, Object?> raw) {
    return BuildingEconomyConfig(
      buildingKey: (raw['building_key'] ?? '').toString().trim().toLowerCase(),
      tier: _parseInt(raw['tier']) ?? 1,
      baseDemandPerHour: _parseInt(raw['base_demand_per_hour']) ?? 10,
      unitPriceCash: _parseInt(raw['unit_price_cash']) ?? 20,
      unitCogsCash: _parseInt(raw['unit_cogs_cash']) ?? 10,
      workerHireCostCash: _parseInt(raw['worker_hire_cost_cash']) ?? 50,
      workerWagePerHour: _parseInt(raw['worker_wage_per_hour']) ?? 2,
      supplyCostPerHourBase: _parseInt(raw['supply_cost_per_hour_base']) ?? 25,
      franchiseEligible: _parseBool(raw['franchise_eligible']) ?? false,
      franchiseUnlockCostCash:
          _parseInt(raw['franchise_unlock_cost_cash']) ?? 0,
      roleLabelAr: (raw['role_label_ar'] ?? 'موظف').toString(),
      roleLabelEn: (raw['role_label_en'] ?? 'Worker').toString(),
      outputResource: GameResourceType.fromKey(raw['output_resource']?.toString()),
      enabled: _parseBool(raw['enabled']) ?? true,
    );
  }
}

final class OperatingEconomyCatalog {
  const OperatingEconomyCatalog._();

  static const List<BuildingEconomyConfig> defaults = <BuildingEconomyConfig>[
    BuildingEconomyConfig(
      buildingKey: 'kiosk',
      tier: 1,
      baseDemandPerHour: 16,
      unitPriceCash: 20,
      unitCogsCash: 10,
      workerHireCostCash: 65,
      workerWagePerHour: 2,
      supplyCostPerHourBase: 32,
      franchiseEligible: true,
      franchiseUnlockCostCash: 18000,
      roleLabelAr: 'عامل بيع',
      roleLabelEn: 'Retail Clerk',
    ),
    BuildingEconomyConfig(
      buildingKey: 'coffee_cart',
      tier: 1,
      baseDemandPerHour: 18,
      unitPriceCash: 24,
      unitCogsCash: 12,
      workerHireCostCash: 95,
      workerWagePerHour: 3,
      supplyCostPerHourBase: 44,
      franchiseEligible: true,
      franchiseUnlockCostCash: 26000,
      roleLabelAr: 'باريستا',
      roleLabelEn: 'Barista',
    ),
    BuildingEconomyConfig(
      buildingKey: 'farm',
      tier: 2,
      baseDemandPerHour: 22,
      unitPriceCash: 48,
      unitCogsCash: 22,
      workerHireCostCash: 260,
      workerWagePerHour: 8,
      supplyCostPerHourBase: 115,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس زراعي',
      roleLabelEn: 'Agronomist',
    ),
    BuildingEconomyConfig(
      buildingKey: 'supermarket',
      tier: 2,
      baseDemandPerHour: 28,
      unitPriceCash: 70,
      unitCogsCash: 35,
      workerHireCostCash: 480,
      workerWagePerHour: 14,
      supplyCostPerHourBase: 205,
      franchiseEligible: true,
      franchiseUnlockCostCash: 135000,
      roleLabelAr: 'موظف توزيع',
      roleLabelEn: 'Store Staff',
    ),
    BuildingEconomyConfig(
      buildingKey: 'software_company',
      tier: 2,
      baseDemandPerHour: 32,
      unitPriceCash: 100,
      unitCogsCash: 38,
      workerHireCostCash: 820,
      workerWagePerHour: 24,
      supplyCostPerHourBase: 310,
      franchiseEligible: true,
      franchiseUnlockCostCash: 240000,
      roleLabelAr: 'مبرمج',
      roleLabelEn: 'Engineer',
    ),
    BuildingEconomyConfig(
      buildingKey: 'shipping_company',
      tier: 3,
      baseDemandPerHour: 38,
      unitPriceCash: 140,
      unitCogsCash: 55,
      workerHireCostCash: 1300,
      workerWagePerHour: 38,
      supplyCostPerHourBase: 480,
      franchiseEligible: true,
      franchiseUnlockCostCash: 390000,
      roleLabelAr: 'سائق وموجه',
      roleLabelEn: 'Logistics Crew',
    ),
    BuildingEconomyConfig(
      buildingKey: 'import_export',
      tier: 3,
      baseDemandPerHour: 42,
      unitPriceCash: 170,
      unitCogsCash: 68,
      workerHireCostCash: 1650,
      workerWagePerHour: 48,
      supplyCostPerHourBase: 610,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مخلص جمركي',
      roleLabelEn: 'Trade Broker',
    ),
    BuildingEconomyConfig(
      buildingKey: 'food_factory',
      tier: 3,
      baseDemandPerHour: 46,
      unitPriceCash: 200,
      unitCogsCash: 82,
      workerHireCostCash: 2000,
      workerWagePerHour: 58,
      supplyCostPerHourBase: 740,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'فني أغذية',
      roleLabelEn: 'Food Tech',
    ),
    BuildingEconomyConfig(
      buildingKey: 'production_studio',
      tier: 3,
      baseDemandPerHour: 50,
      unitPriceCash: 250,
      unitCogsCash: 105,
      workerHireCostCash: 2550,
      workerWagePerHour: 72,
      supplyCostPerHourBase: 920,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'منتج ومخرج',
      roleLabelEn: 'Producer',
    ),
    BuildingEconomyConfig(
      buildingKey: 'solar_power',
      tier: 4,
      baseDemandPerHour: 56,
      unitPriceCash: 350,
      unitCogsCash: 145,
      workerHireCostCash: 3700,
      workerWagePerHour: 105,
      supplyCostPerHourBase: 1350,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس طاقة',
      roleLabelEn: 'Solar Engineer',
    ),
    BuildingEconomyConfig(
      buildingKey: 'hospital',
      tier: 4,
      baseDemandPerHour: 62,
      unitPriceCash: 420,
      unitCogsCash: 175,
      workerHireCostCash: 4600,
      workerWagePerHour: 130,
      supplyCostPerHourBase: 1680,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'طبيب وجراح',
      roleLabelEn: 'Specialist',
    ),
    BuildingEconomyConfig(
      buildingKey: 'corporate_bank',
      tier: 4,
      baseDemandPerHour: 68,
      unitPriceCash: 540,
      unitCogsCash: 220,
      workerHireCostCash: 5900,
      workerWagePerHour: 165,
      supplyCostPerHourBase: 2150,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'خبير مصرفي',
      roleLabelEn: 'Banker',
    ),
    BuildingEconomyConfig(
      buildingKey: 'car_factory',
      tier: 4,
      baseDemandPerHour: 74,
      unitPriceCash: 650,
      unitCogsCash: 270,
      workerHireCostCash: 7300,
      workerWagePerHour: 205,
      supplyCostPerHourBase: 2680,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس سيارات',
      roleLabelEn: 'Auto Engineer',
    ),
    BuildingEconomyConfig(
      buildingKey: 'chip_factory',
      tier: 5,
      baseDemandPerHour: 80,
      unitPriceCash: 880,
      unitCogsCash: 355,
      workerHireCostCash: 10200,
      workerWagePerHour: 285,
      supplyCostPerHourBase: 3700,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس رقائق',
      roleLabelEn: 'Chip Architect',
    ),
    BuildingEconomyConfig(
      buildingKey: 'petrochemicals',
      tier: 5,
      baseDemandPerHour: 86,
      unitPriceCash: 1100,
      unitCogsCash: 450,
      workerHireCostCash: 13000,
      workerWagePerHour: 365,
      supplyCostPerHourBase: 4750,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس كيميائي',
      roleLabelEn: 'Chem Engineer',
    ),
    BuildingEconomyConfig(
      buildingKey: 'oil_refinery',
      tier: 5,
      baseDemandPerHour: 92,
      unitPriceCash: 1350,
      unitCogsCash: 560,
      workerHireCostCash: 16200,
      workerWagePerHour: 0,
      supplyCostPerHourBase: 1,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس نفط',
      roleLabelEn: 'Oil Engineer',
      outputResource: GameResourceType.oil,
    ),
    BuildingEconomyConfig(
      buildingKey: 'airport',
      tier: 5,
      baseDemandPerHour: 98,
      unitPriceCash: 1750,
      unitCogsCash: 720,
      workerHireCostCash: 21500,
      workerWagePerHour: 600,
      supplyCostPerHourBase: 7800,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'طيار ومراقب',
      roleLabelEn: 'Aviation Crew',
    ),
    BuildingEconomyConfig(
      buildingKey: 'rocket_factory',
      tier: 6,
      baseDemandPerHour: 106,
      unitPriceCash: 2450,
      unitCogsCash: 1020,
      workerHireCostCash: 31000,
      workerWagePerHour: 860,
      supplyCostPerHourBase: 11200,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس صواريخ',
      roleLabelEn: 'Aerospace Eng.',
    ),
    BuildingEconomyConfig(
      buildingKey: 'satellites',
      tier: 6,
      baseDemandPerHour: 114,
      unitPriceCash: 3250,
      unitCogsCash: 1350,
      workerHireCostCash: 42000,
      workerWagePerHour: 1160,
      supplyCostPerHourBase: 15200,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس مداري',
      roleLabelEn: 'Orbital Tech',
    ),
    BuildingEconomyConfig(
      buildingKey: 'space_station',
      tier: 6,
      baseDemandPerHour: 124,
      unitPriceCash: 4500,
      unitCogsCash: 1880,
      workerHireCostCash: 60000,
      workerWagePerHour: 1650,
      supplyCostPerHourBase: 21800,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'عالم فضاء',
      roleLabelEn: 'Space Scientist',
    ),
    BuildingEconomyConfig(
      buildingKey: 'grain_silo',
      tier: 1,
      baseDemandPerHour: 36,
      unitPriceCash: 35,
      unitCogsCash: 10,
      workerHireCostCash: 120,
      workerWagePerHour: 0,
      supplyCostPerHourBase: 1,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'فني صوامع',
      roleLabelEn: 'Silo Operator',
      outputResource: GameResourceType.food,
    ),
    BuildingEconomyConfig(
      buildingKey: 'iron_foundry',
      tier: 2,
      baseDemandPerHour: 30,
      unitPriceCash: 28,
      unitCogsCash: 8,
      workerHireCostCash: 280,
      workerWagePerHour: 0,
      supplyCostPerHourBase: 1,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'عامل صهر',
      roleLabelEn: 'Smelter Tech',
      outputResource: GameResourceType.iron,
    ),
    BuildingEconomyConfig(
      buildingKey: 'oil_extractor',
      tier: 2,
      baseDemandPerHour: 24,
      unitPriceCash: 22,
      unitCogsCash: 7,
      workerHireCostCash: 520,
      workerWagePerHour: 0,
      supplyCostPerHourBase: 1,
      franchiseEligible: false,
      franchiseUnlockCostCash: 0,
      roleLabelAr: 'مهندس حفر',
      roleLabelEn: 'Drilling Eng.',
      outputResource: GameResourceType.oil,
    ),
  ];

  static final Map<String, BuildingEconomyConfig> defaultsByKey =
      <String, BuildingEconomyConfig>{
    for (final BuildingEconomyConfig item in defaults) item.buildingKey: item,
  };

  static bool isRevenueBuildingKey(String key) =>
      defaultsByKey.containsKey(key.trim().toLowerCase());
}

class BuildingOperatingMetrics {
  const BuildingOperatingMetrics({
    required this.isRevenueBuilding,
    required this.config,
    required this.maxWorkers,
    required this.effectiveWorkers,
    required this.workerMultiplier,
    required this.storageCapSeconds,
    required this.grossRevenuePerHour,
    required this.cogsPerHour,
    required this.wagesPerHour,
    required this.netProfitPerHour,
    required this.supplyCostPerHour,
    required this.nextWorkerHireCost,
    required this.franchiseEligible,
    required this.franchiseUnlocked,
    required this.franchiseCostCash,
    required this.franchiseUnlockLevel,
    required this.payableSeconds,
    required this.accruedCash,
    required this.remainingSupplySeconds,
    required this.isSupplyDepleted,
    this.outputResource = GameResourceType.cash,
  });

  static const BuildingOperatingMetrics nonRevenue = BuildingOperatingMetrics(
    isRevenueBuilding: false,
    config: null,
    maxWorkers: 0,
    effectiveWorkers: 0,
    workerMultiplier: 1.0,
    storageCapSeconds: 0,
    grossRevenuePerHour: 0,
    cogsPerHour: 0,
    wagesPerHour: 0,
    netProfitPerHour: 0,
    supplyCostPerHour: 0,
    nextWorkerHireCost: 0,
    franchiseEligible: false,
    franchiseUnlocked: false,
    franchiseCostCash: 0,
    franchiseUnlockLevel: 10,
    payableSeconds: 0,
    accruedCash: 0,
    remainingSupplySeconds: 0,
    isSupplyDepleted: false,
    outputResource: GameResourceType.cash,
  );

  final bool isRevenueBuilding;
  final BuildingEconomyConfig? config;
  final int maxWorkers;
  final int effectiveWorkers;
  final double workerMultiplier;
  final int storageCapSeconds;
  final int grossRevenuePerHour;
  final int cogsPerHour;
  final int wagesPerHour;
  final int netProfitPerHour;
  final int supplyCostPerHour;
  final int nextWorkerHireCost;
  final bool franchiseEligible;
  final bool franchiseUnlocked;
  final int franchiseCostCash;
  final int franchiseUnlockLevel;
  final int payableSeconds;
  final int accruedCash;
  final int remainingSupplySeconds;
  final bool isSupplyDepleted;
  final GameResourceType outputResource;

  bool get isPassiveResourceBuilding => outputResource != GameResourceType.cash;

  int get storageCapHours => storageCapSeconds ~/ 3600;
}

class CityOperatingTotals {
  const CityOperatingTotals({
    required this.totalNetProfitPerHour,
    required this.totalAccruedCash,
    required this.activeRevenueBuildingsCount,
    required this.depletedSupplyBuildingsCount,
    this.foodPerHour = 0,
    this.ironPerHour = 0,
    this.oilPerHour = 0,
    this.totalAccruedFood = 0,
    this.totalAccruedIron = 0,
    this.totalAccruedOil = 0,
  });

  final int totalNetProfitPerHour;
  final int totalAccruedCash;
  final int activeRevenueBuildingsCount;
  final int depletedSupplyBuildingsCount;
  final int foodPerHour;
  final int ironPerHour;
  final int oilPerHour;
  final int totalAccruedFood;
  final int totalAccruedIron;
  final int totalAccruedOil;

  int get totalAnyAccrued =>
      totalAccruedCash + totalAccruedFood + totalAccruedIron + totalAccruedOil;

  ResourceBundle get hourlyRates => ResourceBundle(
        cash: totalNetProfitPerHour,
        food: foodPerHour,
        iron: ironPerHour,
        oil: oilPerHour,
      );

  ResourceBundle get accruedBundle => ResourceBundle(
        cash: totalAccruedCash,
        food: totalAccruedFood,
        iron: totalAccruedIron,
        oil: totalAccruedOil,
      );
}

class RestockQuote {
  const RestockQuote({
    required this.addedSeconds,
    required this.cashCost,
  });

  final int addedSeconds;
  final int cashCost;
}

/// Pure deterministic operating calculator matching SQL `compute_building_operating_metrics`.
final class OperatingEconomyCalculator {
  const OperatingEconomyCalculator._();

  static BuildingOperatingMetrics computeMetrics({
    required PlayerBuilding building,
    required BuildingEconomyConfig? config,
    required EconomyGlobalConfig globalConfig,
    required int hrOfficeLevel,
    required int storageLevel,
    required DateTime serverNowUtc,
    int worldMineDiscountBps = 0,
  }) {
    if (config == null || !config.enabled) {
      return BuildingOperatingMetrics.nonRevenue;
    }

    final int level = building.level.clamp(1, 30);
    final int hr = math.max(0, hrOfficeLevel);
    final int storage = math.max(0, storageLevel);

    final int storageHours = math.min(
      globalConfig.maxStorageHours,
      (globalConfig.baseStorageHours + storage * globalConfig.storageHoursPerLevel)
          .floor(),
    );
    final int storageCapSeconds = math.max(3600, storageHours * 3600);

    final int maxWorkers = math.min(
      globalConfig.workerMaxCap,
      math.max(
        globalConfig.workerBaseCapLv1,
        (globalConfig.workerBaseCapLv1 +
                ((level - 1) * globalConfig.workerCapPerBuildingLevel) +
                (hr * globalConfig.workerCapPerHrLevel))
            .floor(),
      ),
    );
    final int effectiveWorkers = math.min(
      maxWorkers,
      math.max(0, building.workersCount),
    );

    final double workerMultiplier;
    if (effectiveWorkers <= 0) {
      workerMultiplier = 1.0;
    } else {
      final double denom =
          math.pow(globalConfig.workerCurveBase, globalConfig.workerMaxCap)
                  .toDouble() -
              1.0;
      final double numer =
          math.pow(globalConfig.workerCurveBase, effectiveWorkers).toDouble() -
              1.0;
      workerMultiplier = 1.0 +
          (globalConfig.workerMaxMultiplier - 1.0) *
              (denom > 0 ? (numer / denom) : 0.0);
    }

    final double levelMult =
        math.pow(globalConfig.levelProfitGrowthRate, level - 1).toDouble();
    final double franchiseMult =
        (building.franchiseUnlocked && config.franchiseEligible)
            ? (1.0 + globalConfig.franchisePriceBonusBps / 10000.0)
            : 1.0;
    final double effUnitPrice = config.unitPriceCash * franchiseMult;
    final double effUnits =
        config.baseDemandPerHour * levelMult * workerMultiplier;

    final int grossPerHour = (effUnits * effUnitPrice).round();
    final int cogsPerHour = (effUnits * config.unitCogsCash).round();
    final int wagesPerHour = (effectiveWorkers *
            config.workerWagePerHour *
            (1.0 + 0.08 * (level - 1)))
        .round();
    final int netPerHour = math.max(1, grossPerHour - cogsPerHour - wagesPerHour);

    final bool isPassiveResource = config.outputResource != GameResourceType.cash;
    final int clampedDiscountBps = worldMineDiscountBps.clamp(
      0,
      math.max(0, globalConfig.worldMineSupplyDiscountBps),
    );
    final int supplyCostPerHour = isPassiveResource
        ? 0
        : math.max(
            1,
            (config.supplyCostPerHourBase *
                    (1.0 + globalConfig.supplyLevelCostStep * (level - 1)) *
                    (1.0 - clampedDiscountBps / 10000.0))
                .round(),
          );

    final int nextWorkerHireCost = effectiveWorkers >= maxWorkers
        ? 0
        : (config.workerHireCostCash *
                math.pow(globalConfig.workerHireCostGrowth, effectiveWorkers))
            .round();

    final DateTime collectedAt =
        (building.lastCollectedAt ?? serverNowUtc).toUtc();
    final int elapsedSeconds = math.max(
      0,
      serverNowUtc.toUtc().difference(collectedAt).inSeconds,
    );
    final int rawSupplySeconds = math.max(0, building.supplySecondsRemaining);
    final int payableSeconds = isPassiveResource
        ? math.min(elapsedSeconds, storageCapSeconds)
        : math.min(
            elapsedSeconds,
            math.min(rawSupplySeconds, storageCapSeconds),
          );
    final int accruedCash = ((netPerHour * payableSeconds) / 3600.0).floor();
    final int remainingSupplySeconds = isPassiveResource
        ? storageCapSeconds
        : math.max(0, rawSupplySeconds - payableSeconds);

    return BuildingOperatingMetrics(
      isRevenueBuilding: true,
      config: config,
      maxWorkers: maxWorkers,
      effectiveWorkers: effectiveWorkers,
      workerMultiplier: workerMultiplier,
      storageCapSeconds: storageCapSeconds,
      grossRevenuePerHour: grossPerHour,
      cogsPerHour: cogsPerHour,
      wagesPerHour: wagesPerHour,
      netProfitPerHour: netPerHour,
      supplyCostPerHour: supplyCostPerHour,
      nextWorkerHireCost: nextWorkerHireCost,
      franchiseEligible: config.franchiseEligible,
      franchiseUnlocked: building.franchiseUnlocked,
      franchiseCostCash: config.franchiseUnlockCostCash,
      franchiseUnlockLevel: globalConfig.franchiseUnlockLevel,
      payableSeconds: payableSeconds,
      accruedCash: accruedCash,
      remainingSupplySeconds: remainingSupplySeconds,
      isSupplyDepleted: !isPassiveResource && remainingSupplySeconds <= 0,
      outputResource: config.outputResource,
    );
  }

  static int computeHireBatchCost({
    required BuildingOperatingMetrics metrics,
    required EconomyGlobalConfig globalConfig,
    required int count,
  }) {
    final BuildingEconomyConfig? config = metrics.config;
    if (config == null || count <= 0) {
      return 0;
    }
    final int available =
        math.max(0, metrics.maxWorkers - metrics.effectiveWorkers);
    final int actualCount = math.min(count, available);
    if (actualCount <= 0) {
      return 0;
    }
    int total = 0;
    for (int i = 0; i < actualCount; i++) {
      total += (config.workerHireCostCash *
              math.pow(
                globalConfig.workerHireCostGrowth,
                metrics.effectiveWorkers + i,
              ))
          .round();
    }
    return total;
  }

  static RestockQuote computeRestockQuote({
    required BuildingOperatingMetrics metrics,
    required int requestedHours,
  }) {
    final int missingSeconds = math.max(
      0,
      metrics.storageCapSeconds - metrics.remainingSupplySeconds,
    );
    if (missingSeconds <= 0) {
      return const RestockQuote(addedSeconds: 0, cashCost: 0);
    }
    final int addSeconds = requestedHours <= 0
        ? missingSeconds
        : math.min(missingSeconds, requestedHours * 3600);
    final int cost = math.max(
      1,
      ((metrics.supplyCostPerHour * addSeconds) / 3600.0).round(),
    );
    return RestockQuote(addedSeconds: addSeconds, cashCost: cost);
  }

  static CityOperatingTotals computeCityTotals({
    required Iterable<PlayerBuilding> buildings,
    required Map<String, BuildingEconomyConfig> configsByKey,
    required EconomyGlobalConfig globalConfig,
    required int hrOfficeLevel,
    required int storageLevel,
    required DateTime serverNowUtc,
    int worldMineDiscountBps = 0,
  }) {
    int totalNetPerHour = 0;
    int totalAccruedCash = 0;
    int foodPerHour = 0;
    int ironPerHour = 0;
    int oilPerHour = 0;
    int totalAccruedFood = 0;
    int totalAccruedIron = 0;
    int totalAccruedOil = 0;
    int activeCount = 0;
    int depletedCount = 0;

    for (final PlayerBuilding building in buildings) {
      final BuildingEconomyConfig? cfg = configsByKey[building.buildingKey] ??
          OperatingEconomyCatalog.defaultsByKey[building.buildingKey];
      final BuildingOperatingMetrics m = computeMetrics(
        building: building,
        config: cfg,
        globalConfig: globalConfig,
        hrOfficeLevel: hrOfficeLevel,
        storageLevel: storageLevel,
        serverNowUtc: serverNowUtc,
        worldMineDiscountBps: worldMineDiscountBps,
      );
      if (!m.isRevenueBuilding) {
        continue;
      }
      switch (m.outputResource) {
        case GameResourceType.cash:
          totalNetPerHour += m.netProfitPerHour;
          totalAccruedCash += m.accruedCash;
        case GameResourceType.food:
          foodPerHour += m.netProfitPerHour;
          totalAccruedFood += m.accruedCash;
        case GameResourceType.iron:
          ironPerHour += m.netProfitPerHour;
          totalAccruedIron += m.accruedCash;
        case GameResourceType.oil:
          oilPerHour += m.netProfitPerHour;
          totalAccruedOil += m.accruedCash;
      }
      if (m.isSupplyDepleted) {
        depletedCount++;
      } else {
        activeCount++;
      }
    }

    return CityOperatingTotals(
      totalNetProfitPerHour: totalNetPerHour,
      totalAccruedCash: totalAccruedCash,
      activeRevenueBuildingsCount: activeCount,
      depletedSupplyBuildingsCount: depletedCount,
      foodPerHour: foodPerHour,
      ironPerHour: ironPerHour,
      oilPerHour: oilPerHour,
      totalAccruedFood: totalAccruedFood,
      totalAccruedIron: totalAccruedIron,
      totalAccruedOil: totalAccruedOil,
    );
  }

  static const List<int> _hqPowerCurve = <int>[
    400, 1040, 2100, 3700, 6200,
    9900, 15200, 22800, 33600, 48400,
    67600, 92400, 123800, 163000, 211600,
    271200, 316000, 360000, 396000, 424000,
    451680, 580260, 733620, 911760, 1131760,
    1393620, 1697340, 2042920, 2510360, 3639660,
  ];

  static const List<int> _researchCenterPowerCurve = <int>[
    460, 1200, 2420, 4260, 7120,
    11400, 17500, 26200, 38600, 55600,
    77800, 106200, 142400, 187400, 243400,
    311800, 363400, 414000, 455400, 487600,
    519440, 667300, 843670, 1048530, 1301530,
    1602670, 1951950, 2349360, 2886920, 4185610,
  ];

  static const Set<String> _tier2PowerBuildings = <String>{
    'infantry_barracks',
    'snipers_barracks',
    'war_machines_barracks',
    'cargo_barracks',
    'hospital',
    'corporate_bank',
    'gear_workshop',
    'alliance_hq',
  };

  /// Mirrors `public.compute_building_power(p_building_key, p_level)` 1-to-1.
  static int computeBuildingPower(String buildingKey, int level) {
    final int lvl = level.clamp(0, 30);
    if (lvl <= 0) {
      return 0;
    }
    final String clean = buildingKey.trim().toLowerCase();
    if (clean == 'research_center') {
      return _researchCenterPowerCurve[lvl - 1];
    }
    final int base = _hqPowerCurve[lvl - 1];
    if (clean == 'parent_hq') {
      return base;
    }
    if (_tier2PowerBuildings.contains(clean)) {
      return (base * 0.75).round();
    }
    return (base * 0.55).round();
  }
}

int? _parseInt(Object? raw) {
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

double? _parseDouble(Object? raw) {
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

bool? _parseBool(Object? raw) {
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
