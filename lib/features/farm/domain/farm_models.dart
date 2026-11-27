import 'dart:math' as math;

class FarmGlobalConfig {
  const FarmGlobalConfig({
    this.licenseCostCash = 5000,
    this.baseDailySalesCapCash = 250000,
    this.dailyCapPerLandLevel = 150000,
    this.compostMaxPit = 25,
    this.compostBoostCost = 5,
    this.compostReductionPct = 35,
    this.compostMinRemainingSecs = 30,
    this.compostIntervalSecs = 240,
    this.cowMaxCount = 8,
    this.cowBaseCostCash = 8000,
    this.cowCostGrowth = 1.35,
    this.cowMilkPerTick = 2,
    this.cowIntervalSecs = 90,
    this.henMaxCount = 10,
    this.henBaseCostCash = 5000,
    this.henCostGrowth = 1.30,
    this.henEggsPerTick = 1,
    this.henIntervalSecs = 120,
    this.workerMaxCount = 4,
    this.plotsPerWorker = 4,
    this.milkSellCash = 35,
    this.eggsSellCash = 45,
    this.totalContractSlots = 50,
    this.guaranteedSaffronSlots = 3,
  });

  static const FarmGlobalConfig defaults = FarmGlobalConfig();

  final int licenseCostCash;
  final int baseDailySalesCapCash;
  final int dailyCapPerLandLevel;
  final int compostMaxPit;
  final int compostBoostCost;
  final int compostReductionPct;
  final int compostMinRemainingSecs;
  final int compostIntervalSecs;
  final int cowMaxCount;
  final int cowBaseCostCash;
  final double cowCostGrowth;
  final int cowMilkPerTick;
  final int cowIntervalSecs;
  final int henMaxCount;
  final int henBaseCostCash;
  final double henCostGrowth;
  final int henEggsPerTick;
  final int henIntervalSecs;
  final int workerMaxCount;
  final int plotsPerWorker;
  final int milkSellCash;
  final int eggsSellCash;
  final int totalContractSlots;
  final int guaranteedSaffronSlots;

  factory FarmGlobalConfig.fromJson(Map<Object?, Object?> raw) {
    return FarmGlobalConfig(
      licenseCostCash: _readInt(raw['license_cost_cash']) ?? 5000,
      baseDailySalesCapCash:
          _readInt(raw['base_daily_sales_cap_cash']) ?? 250000,
      dailyCapPerLandLevel:
          _readInt(raw['daily_cap_per_land_level']) ?? 150000,
      compostMaxPit: _readInt(raw['compost_max_pit']) ?? 25,
      compostBoostCost: _readInt(raw['compost_boost_cost']) ?? 5,
      compostReductionPct: _readInt(raw['compost_reduction_pct']) ?? 35,
      compostMinRemainingSecs:
          _readInt(raw['compost_min_remaining_secs']) ?? 30,
      compostIntervalSecs: _readInt(raw['compost_interval_secs']) ?? 240,
      cowMaxCount: _readInt(raw['cow_max_count']) ?? 8,
      cowBaseCostCash: _readInt(raw['cow_base_cost_cash']) ?? 8000,
      cowCostGrowth: _readDouble(raw['cow_cost_growth']) ?? 1.35,
      cowMilkPerTick: _readInt(raw['cow_milk_per_tick']) ?? 2,
      cowIntervalSecs: _readInt(raw['cow_interval_secs']) ?? 90,
      henMaxCount: _readInt(raw['hen_max_count']) ?? 10,
      henBaseCostCash: _readInt(raw['hen_base_cost_cash']) ?? 5000,
      henCostGrowth: _readDouble(raw['hen_cost_growth']) ?? 1.30,
      henEggsPerTick: _readInt(raw['hen_eggs_per_tick']) ?? 1,
      henIntervalSecs: _readInt(raw['hen_interval_secs']) ?? 120,
      workerMaxCount: _readInt(raw['worker_max_count']) ?? 4,
      plotsPerWorker: _readInt(raw['plots_per_worker']) ?? 4,
      milkSellCash: _readInt(raw['milk_sell_cash']) ?? 35,
      eggsSellCash: _readInt(raw['eggs_sell_cash']) ?? 45,
      totalContractSlots: _readInt(raw['total_contract_slots']) ?? 50,
      guaranteedSaffronSlots: _readInt(raw['guaranteed_saffron_slots']) ?? 3,
    );
  }
}

class FarmCropConfig {
  const FarmCropConfig({
    required this.cropKey,
    required this.nameAr,
    required this.nameEn,
    required this.seedCostCash,
    required this.baseDurationSecs,
    required this.baseYield,
    required this.unitSellCash,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String cropKey;
  final String nameAr;
  final String nameEn;
  final int seedCostCash;
  final int baseDurationSecs;
  final int baseYield;
  final int unitSellCash;
  final int sortOrder;
  final bool enabled;

  String localizedName({required bool isArabic}) =>
      isArabic ? nameAr : nameEn;

  factory FarmCropConfig.fromJson(Map<Object?, Object?> raw) {
    return FarmCropConfig(
      cropKey: (raw['crop_key'] ?? '').toString().trim().toLowerCase(),
      nameAr: (raw['name_ar'] ?? '').toString(),
      nameEn: (raw['name_en'] ?? '').toString(),
      seedCostCash: _readInt(raw['seed_cost_cash']) ?? 20,
      baseDurationSecs: _readInt(raw['base_duration_secs']) ?? 60,
      baseYield: _readInt(raw['base_yield']) ?? 10,
      unitSellCash: _readInt(raw['unit_sell_cash']) ?? 12,
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

class FarmRecipeConfig {
  const FarmRecipeConfig({
    required this.recipeKey,
    required this.nameAr,
    required this.nameEn,
    required this.inputItemKey,
    required this.inputQty,
    required this.outputQty,
    required this.unitSellCash,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String recipeKey;
  final String nameAr;
  final String nameEn;
  final String inputItemKey;
  final int inputQty;
  final int outputQty;
  final int unitSellCash;
  final int sortOrder;
  final bool enabled;

  String localizedName({required bool isArabic}) =>
      isArabic ? nameAr : nameEn;

  factory FarmRecipeConfig.fromJson(Map<Object?, Object?> raw) {
    return FarmRecipeConfig(
      recipeKey: (raw['recipe_key'] ?? '').toString().trim().toLowerCase(),
      nameAr: (raw['name_ar'] ?? '').toString(),
      nameEn: (raw['name_en'] ?? '').toString(),
      inputItemKey:
          (raw['input_item_key'] ?? '').toString().trim().toLowerCase(),
      inputQty: _readInt(raw['input_qty']) ?? 5,
      outputQty: _readInt(raw['output_qty']) ?? 1,
      unitSellCash: _readInt(raw['unit_sell_cash']) ?? 70,
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

class FarmClientConfig {
  const FarmClientConfig({
    required this.clientKey,
    required this.nameAr,
    required this.nameEn,
    required this.bonusMultiplier,
    required this.repPerItem,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String clientKey;
  final String nameAr;
  final String nameEn;
  final double bonusMultiplier;
  final int repPerItem;
  final int sortOrder;
  final bool enabled;

  int get bonusPercent => ((bonusMultiplier - 1.0) * 100).round();

  String localizedName({required bool isArabic}) =>
      isArabic ? nameAr : nameEn;

  factory FarmClientConfig.fromJson(Map<Object?, Object?> raw) {
    return FarmClientConfig(
      clientKey: (raw['client_key'] ?? '').toString().trim().toLowerCase(),
      nameAr: (raw['name_ar'] ?? '').toString(),
      nameEn: (raw['name_en'] ?? '').toString(),
      bonusMultiplier: _readDouble(raw['bonus_multiplier']) ?? 1.10,
      repPerItem: _readInt(raw['rep_per_item']) ?? 15,
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

final class FarmCatalog {
  const FarmCatalog._();

  static const List<FarmCropConfig> defaultCrops = <FarmCropConfig>[
    FarmCropConfig(
      cropKey: 'wheat',
      nameAr: 'القمح الذهبي',
      nameEn: 'Golden Wheat',
      seedCostCash: 20,
      baseDurationSecs: 60,
      baseYield: 10,
      unitSellCash: 12,
      sortOrder: 1,
    ),
    FarmCropConfig(
      cropKey: 'tomato',
      nameAr: 'طماطم وخضار طازجة',
      nameEn: 'Fresh Tomatoes',
      seedCostCash: 55,
      baseDurationSecs: 180,
      baseYield: 10,
      unitSellCash: 26,
      sortOrder: 2,
    ),
    FarmCropConfig(
      cropKey: 'strawberry',
      nameAr: 'فراولة عضوية فاخرة',
      nameEn: 'Organic Strawberries',
      seedCostCash: 140,
      baseDurationSecs: 480,
      baseYield: 10,
      unitSellCash: 62,
      sortOrder: 3,
    ),
    FarmCropConfig(
      cropKey: 'coffee_beans',
      nameAr: 'حبوب البن العربي',
      nameEn: 'Arabica Coffee Beans',
      seedCostCash: 320,
      baseDurationSecs: 1200,
      baseYield: 12,
      unitSellCash: 115,
      sortOrder: 4,
    ),
    FarmCropConfig(
      cropKey: 'medjool_dates',
      nameAr: 'نخيل تمور المجدول',
      nameEn: 'Medjool Dates',
      seedCostCash: 850,
      baseDurationSecs: 3600,
      baseYield: 12,
      unitSellCash: 285,
      sortOrder: 5,
    ),
    FarmCropConfig(
      cropKey: 'saffron',
      nameAr: 'الزعفران الإمبراطوري',
      nameEn: 'Imperial Saffron',
      seedCostCash: 2200,
      baseDurationSecs: 10800,
      baseYield: 12,
      unitSellCash: 740,
      sortOrder: 6,
    ),
  ];

  static const List<FarmRecipeConfig> defaultRecipes = <FarmRecipeConfig>[
    FarmRecipeConfig(
      recipeKey: 'bakery_basket',
      nameAr: 'سلة مخابز ذهبية',
      nameEn: 'Golden Bakery Basket',
      inputItemKey: 'wheat',
      inputQty: 5,
      outputQty: 1,
      unitSellCash: 70,
      sortOrder: 1,
    ),
    FarmRecipeConfig(
      recipeKey: 'tomato_paste',
      nameAr: 'صلصة طماطم مركزة',
      nameEn: 'Concentrated Tomato Paste',
      inputItemKey: 'tomato',
      inputQty: 5,
      outputQty: 1,
      unitSellCash: 154,
      sortOrder: 2,
    ),
    FarmRecipeConfig(
      recipeKey: 'strawberry_jam',
      nameAr: 'مربى فراولة عضوي',
      nameEn: 'Organic Strawberry Jam',
      inputItemKey: 'strawberry',
      inputQty: 4,
      outputQty: 1,
      unitSellCash: 292,
      sortOrder: 3,
    ),
    FarmRecipeConfig(
      recipeKey: 'specialty_coffee',
      nameAr: 'قهوة مختصة محمصة',
      nameEn: 'Roasted Specialty Coffee',
      inputItemKey: 'coffee_beans',
      inputQty: 4,
      outputQty: 1,
      unitSellCash: 540,
      sortOrder: 4,
    ),
    FarmRecipeConfig(
      recipeKey: 'royal_dates_box',
      nameAr: 'صندوق تمور ملكي',
      nameEn: 'Royal Dates Box',
      inputItemKey: 'medjool_dates',
      inputQty: 4,
      outputQty: 1,
      unitSellCash: 1338,
      sortOrder: 5,
    ),
    FarmRecipeConfig(
      recipeKey: 'saffron_extract',
      nameAr: 'خلاصة الزعفران الإمبراطوري',
      nameEn: 'Imperial Saffron Extract',
      inputItemKey: 'saffron',
      inputQty: 3,
      outputQty: 1,
      unitSellCash: 2604,
      sortOrder: 6,
    ),
  ];

  static const List<FarmClientConfig> defaultClients = <FarmClientConfig>[
    FarmClientConfig(
      clientKey: 'hypermarket',
      nameAr: 'هايبرماركت كارفور وسعودي',
      nameEn: 'Carrefour & Seoudi Hypermarkets',
      bonusMultiplier: 1.10,
      repPerItem: 15,
      sortOrder: 1,
    ),
    FarmClientConfig(
      clientKey: 'restaurants',
      nameAr: 'مطاعم قصر الكبابجي والريف',
      nameEn: 'Qasr El Kababgi & Al Reef',
      bonusMultiplier: 1.10,
      repPerItem: 15,
      sortOrder: 2,
    ),
    FarmClientConfig(
      clientKey: 'cafes',
      nameAr: 'كافيهات كاريبو الفاخرة',
      nameEn: 'Caribou Premium Cafes',
      bonusMultiplier: 1.12,
      repPerItem: 15,
      sortOrder: 3,
    ),
    FarmClientConfig(
      clientKey: 'hotels',
      nameAr: 'فنادق فورسيزونز الفاخرة',
      nameEn: 'Four Seasons Luxury Hotels',
      bonusMultiplier: 1.15,
      repPerItem: 20,
      sortOrder: 4,
    ),
    FarmClientConfig(
      clientKey: 'pharma_labs',
      nameAr: 'مختبرات الأدوية والتجميل الملكية',
      nameEn: 'Royal Pharma & Cosmetics Labs',
      bonusMultiplier: 1.18,
      repPerItem: 30,
      sortOrder: 5,
    ),
  ];
}

class PlayerFarmState {
  const PlayerFarmState({
    required this.userId,
    this.licenseActive = false,
    this.licenseActivatedAt,
    this.landLevel = 1,
    this.irrigationLevel = 1,
    this.fertilizerLevel = 1,
    this.siloLevel = 1,
    this.workersCount = 0,
    this.cowsCount = 0,
    this.hensCount = 0,
    this.compostCount = 0,
    this.lastMilkSyncAt,
    this.lastEggsSyncAt,
    this.lastCompostSyncAt,
    this.reputation = 0,
    this.contractsCompleted = 0,
    this.dailySalesCash = 0,
    this.dailySalesDate,
  });

  final String userId;
  final bool licenseActive;
  final DateTime? licenseActivatedAt;
  final int landLevel;
  final int irrigationLevel;
  final int fertilizerLevel;
  final int siloLevel;
  final int workersCount;
  final int cowsCount;
  final int hensCount;
  final int compostCount;
  final DateTime? lastMilkSyncAt;
  final DateTime? lastEggsSyncAt;
  final DateTime? lastCompostSyncAt;
  final int reputation;
  final int contractsCompleted;
  final int dailySalesCash;
  final DateTime? dailySalesDate;

  int get unlockedPlotCount => FarmCalculator.plotCountForLevel(landLevel);

  int get siloCapacity => FarmCalculator.siloCapacityForLevel(siloLevel);

  int get autoHarvestCoveragePlots =>
      FarmCalculator.autoHarvestPlotCoverage(workersCount);

  PlayerFarmState copyWith({
    bool? licenseActive,
    DateTime? licenseActivatedAt,
    int? landLevel,
    int? irrigationLevel,
    int? fertilizerLevel,
    int? siloLevel,
    int? workersCount,
    int? cowsCount,
    int? hensCount,
    int? compostCount,
    int? reputation,
    int? contractsCompleted,
    int? dailySalesCash,
    DateTime? dailySalesDate,
  }) {
    return PlayerFarmState(
      userId: userId,
      licenseActive: licenseActive ?? this.licenseActive,
      licenseActivatedAt: licenseActivatedAt ?? this.licenseActivatedAt,
      landLevel: landLevel ?? this.landLevel,
      irrigationLevel: irrigationLevel ?? this.irrigationLevel,
      fertilizerLevel: fertilizerLevel ?? this.fertilizerLevel,
      siloLevel: siloLevel ?? this.siloLevel,
      workersCount: workersCount ?? this.workersCount,
      cowsCount: cowsCount ?? this.cowsCount,
      hensCount: hensCount ?? this.hensCount,
      compostCount: compostCount ?? this.compostCount,
      lastMilkSyncAt: lastMilkSyncAt,
      lastEggsSyncAt: lastEggsSyncAt,
      lastCompostSyncAt: lastCompostSyncAt,
      reputation: reputation ?? this.reputation,
      contractsCompleted: contractsCompleted ?? this.contractsCompleted,
      dailySalesCash: dailySalesCash ?? this.dailySalesCash,
      dailySalesDate: dailySalesDate ?? this.dailySalesDate,
    );
  }

  factory PlayerFarmState.fromJson(Map<Object?, Object?> raw) {
    return PlayerFarmState(
      userId: (raw['user_id'] ?? '').toString().trim(),
      licenseActive: _readBool(raw['license_active']) ?? false,
      licenseActivatedAt: _readDateTime(raw['license_activated_at']),
      landLevel: (_readInt(raw['land_level']) ?? 1).clamp(1, 4),
      irrigationLevel: (_readInt(raw['irrigation_level']) ?? 1).clamp(1, 4),
      fertilizerLevel: (_readInt(raw['fertilizer_level']) ?? 1).clamp(1, 4),
      siloLevel: (_readInt(raw['silo_level']) ?? 1).clamp(1, 4),
      workersCount: (_readInt(raw['workers_count']) ?? 0).clamp(0, 4),
      cowsCount: (_readInt(raw['cows_count']) ?? 0).clamp(0, 8),
      hensCount: (_readInt(raw['hens_count']) ?? 0).clamp(0, 10),
      compostCount: (_readInt(raw['compost_count']) ?? 0).clamp(0, 25),
      lastMilkSyncAt: _readDateTime(raw['last_milk_sync_at']),
      lastEggsSyncAt: _readDateTime(raw['last_eggs_sync_at']),
      lastCompostSyncAt: _readDateTime(raw['last_compost_sync_at']),
      reputation: _readInt(raw['reputation']) ?? 0,
      contractsCompleted: _readInt(raw['contracts_completed']) ?? 0,
      dailySalesCash: _readInt(raw['daily_sales_cash']) ?? 0,
      dailySalesDate: _readDateTime(raw['daily_sales_date']),
    );
  }
}

class FarmPlot {
  const FarmPlot({
    required this.userId,
    required this.plotIndex,
    this.cropKey,
    this.plantedAt,
    this.readyAt,
    this.expectedYield = 0,
  });

  final String userId;
  final int plotIndex;
  final String? cropKey;
  final DateTime? plantedAt;
  final DateTime? readyAt;
  final int expectedYield;

  bool get isEmpty => cropKey == null || cropKey!.isEmpty;

  bool isGrowingAt(DateTime serverNowUtc) {
    final DateTime? end = readyAt;
    if (isEmpty || end == null) {
      return false;
    }
    return end.toUtc().isAfter(serverNowUtc.toUtc());
  }

  bool isReadyAt(DateTime serverNowUtc) {
    final DateTime? end = readyAt;
    if (isEmpty || end == null) {
      return false;
    }
    return !end.toUtc().isAfter(serverNowUtc.toUtc());
  }

  double progressAt(DateTime serverNowUtc) {
    final DateTime? start = plantedAt;
    final DateTime? end = readyAt;
    if (isEmpty || start == null || end == null) {
      return 0.0;
    }
    final int totalMs = end.toUtc().difference(start.toUtc()).inMilliseconds;
    if (totalMs <= 0) {
      return 1.0;
    }
    final int elapsedMs =
        serverNowUtc.toUtc().difference(start.toUtc()).inMilliseconds;
    return (elapsedMs / totalMs).clamp(0.0, 1.0);
  }

  FarmPlot copyWith({
    String? cropKey,
    DateTime? plantedAt,
    DateTime? readyAt,
    int? expectedYield,
    bool clearCrop = false,
  }) {
    return FarmPlot(
      userId: userId,
      plotIndex: plotIndex,
      cropKey: clearCrop ? null : (cropKey ?? this.cropKey),
      plantedAt: clearCrop ? null : (plantedAt ?? this.plantedAt),
      readyAt: clearCrop ? null : (readyAt ?? this.readyAt),
      expectedYield: clearCrop ? 0 : (expectedYield ?? this.expectedYield),
    );
  }

  factory FarmPlot.fromJson(Map<Object?, Object?> raw) {
    final String? crop = raw['crop_key']?.toString().trim().toLowerCase();
    return FarmPlot(
      userId: (raw['user_id'] ?? '').toString().trim(),
      plotIndex: (_readInt(raw['plot_index']) ?? 1).clamp(1, 16),
      cropKey: (crop == null || crop.isEmpty) ? null : crop,
      plantedAt: _readDateTime(raw['planted_at']),
      readyAt: _readDateTime(raw['ready_at']),
      expectedYield: _readInt(raw['expected_yield']) ?? 0,
    );
  }
}

class FarmContractItem {
  const FarmContractItem({
    required this.itemKey,
    required this.qty,
  });

  final String itemKey;
  final int qty;

  factory FarmContractItem.fromJson(Map<Object?, Object?> raw) {
    return FarmContractItem(
      itemKey: (raw['item_key'] ?? '').toString().trim().toLowerCase(),
      qty: _readInt(raw['qty']) ?? 1,
    );
  }
}

class FarmContract {
  const FarmContract({
    required this.id,
    required this.userId,
    required this.slotIndex,
    required this.clientKey,
    required this.items,
    required this.bonusMultiplier,
    required this.rewardCash,
    required this.reputationReward,
    this.isSaffronGuaranteed = false,
    this.createdAt,
  });

  final String id;
  final String userId;
  final int slotIndex;
  final String clientKey;
  final List<FarmContractItem> items;
  final double bonusMultiplier;
  final int rewardCash;
  final int reputationReward;
  final bool isSaffronGuaranteed;
  final DateTime? createdAt;

  int get bonusPercent => ((bonusMultiplier - 1.0) * 100).round();

  bool get containsSaffron => items.any(
        (FarmContractItem i) =>
            i.itemKey == 'saffron' || i.itemKey == 'saffron_extract',
      );

  factory FarmContract.fromJson(Map<Object?, Object?> raw) {
    final List<FarmContractItem> parsedItems = <FarmContractItem>[];
    final Object? rawItems = raw['items'];
    if (rawItems is List<Object?>) {
      for (final Object? entry in rawItems) {
        if (entry is Map<Object?, Object?>) {
          final FarmContractItem parsed = FarmContractItem.fromJson(entry);
          if (parsed.itemKey.isNotEmpty) {
            parsedItems.add(parsed);
          }
        }
      }
    }

    return FarmContract(
      id: (raw['id'] ?? '').toString().trim(),
      userId: (raw['user_id'] ?? '').toString().trim(),
      slotIndex: _readInt(raw['slot_index']) ?? 1,
      clientKey: (raw['client_key'] ?? '').toString().trim().toLowerCase(),
      items: parsedItems,
      bonusMultiplier: _readDouble(raw['bonus_multiplier']) ?? 1.10,
      rewardCash: _readInt(raw['reward_cash']) ?? 0,
      reputationReward: _readInt(raw['reputation_reward']) ?? 15,
      isSaffronGuaranteed: _readBool(raw['is_saffron_guaranteed']) ?? false,
      createdAt: _readDateTime(raw['created_at']),
    );
  }
}

class FarmMutationResult {
  const FarmMutationResult({
    required this.success,
    this.serverNowUtc,
    this.cashSpent = 0,
    this.collectedCash = 0,
    this.bullionSpent = 0,
    this.reputationGained = 0,
    this.plantedCount = 0,
    this.harvestedPlots = 0,
    this.harvestedUnits = 0,
    this.boostedPlots = 0,
    this.consumedQty = 0,
    this.producedQty = 0,
    this.autoHarvestedPlots = 0,
    this.milkAdded = 0,
    this.eggsAdded = 0,
    this.compostAdded = 0,
  });

  final bool success;
  final DateTime? serverNowUtc;
  final int cashSpent;
  final int collectedCash;
  final int bullionSpent;
  final int reputationGained;
  final int plantedCount;
  final int harvestedPlots;
  final int harvestedUnits;
  final int boostedPlots;
  final int consumedQty;
  final int producedQty;
  final int autoHarvestedPlots;
  final int milkAdded;
  final int eggsAdded;
  final int compostAdded;

  factory FarmMutationResult.fromJson(Map<Object?, Object?> raw) {
    return FarmMutationResult(
      success: _readBool(raw['success']) ?? true,
      serverNowUtc: _readDateTime(raw['server_now_utc']),
      cashSpent: _readInt(raw['cash_spent']) ?? 0,
      collectedCash: _readInt(raw['collected_cash']) ?? 0,
      bullionSpent: _readInt(raw['bullion_spent']) ?? 0,
      reputationGained: _readInt(raw['reputation_gained']) ?? 0,
      plantedCount: _readInt(raw['planted_count']) ?? 0,
      harvestedPlots: _readInt(raw['harvested_plots']) ?? 0,
      harvestedUnits: _readInt(raw['harvested_units']) ?? 0,
      boostedPlots: _readInt(raw['boosted_plots']) ?? 0,
      consumedQty: _readInt(raw['consumed_qty']) ?? 0,
      producedQty: _readInt(raw['produced_qty']) ?? 0,
      autoHarvestedPlots: _readInt(raw['auto_harvested_plots']) ?? 0,
      milkAdded: _readInt(raw['milk_added']) ?? 0,
      eggsAdded: _readInt(raw['eggs_added']) ?? 0,
      compostAdded: _readInt(raw['compost_added']) ?? 0,
    );
  }
}

/// Deterministic calculator matching SQL helpers 1-to-1.
final class FarmCalculator {
  const FarmCalculator._();

  static int plotCountForLevel(int landLevel) {
    switch (landLevel) {
      case 1:
        return 4;
      case 2:
        return 8;
      case 3:
        return 12;
      default:
        return 16;
    }
  }

  static int siloCapacityForLevel(int siloLevel) {
    switch (siloLevel) {
      case 1:
        return 500;
      case 2:
        return 1500;
      case 3:
        return 4000;
      default:
        return 10000;
    }
  }

  static int irrigationReductionPct(int irrigationLevel) {
    switch (irrigationLevel) {
      case 1:
        return 0;
      case 2:
        return 15;
      case 3:
        return 35;
      default:
        return 55;
    }
  }

  static int fertilizerBonusPct(int fertilizerLevel) {
    switch (fertilizerLevel) {
      case 1:
        return 0;
      case 2:
        return 10;
      case 3:
        return 20;
      default:
        return 35;
    }
  }

  static int effectiveGrowSeconds(int baseSeconds, int irrigationLevel) {
    final int pct = irrigationReductionPct(irrigationLevel);
    return math.max<int>(10, (baseSeconds * (100 - pct) / 100.0).round());
  }

  static int effectiveYield(int baseYield, int fertilizerLevel) {
    final int pct = fertilizerBonusPct(fertilizerLevel);
    return math.max<int>(1, (baseYield * (100 + pct) / 100.0).round());
  }

  static int compostBoostRemainingSeconds(
    int remainingSeconds, {
    FarmGlobalConfig config = FarmGlobalConfig.defaults,
  }) {
    if (remainingSeconds <= 0) {
      return 0;
    }
    final int reduced =
        (remainingSeconds * (100 - config.compostReductionPct) / 100.0).floor();
    return math.min<int>(
      remainingSeconds,
      math.max<int>(config.compostMinRemainingSecs, reduced),
    );
  }

  static int compostPerTickForCows(int cowsCount) {
    if (cowsCount <= 0) {
      return 0;
    }
    return math.min<int>(3, math.max<int>(1, (cowsCount / 2.5).ceil()));
  }

  static int autoHarvestPlotCoverage(
    int workersCount, {
    FarmGlobalConfig config = FarmGlobalConfig.defaults,
  }) {
    return math.max<int>(0, workersCount) * config.plotsPerWorker;
  }

  static int trackUpgradeCost(String track, int currentLevel) {
    switch (track.trim().toLowerCase()) {
      case 'land':
        return switch (currentLevel) {
          1 => 15000,
          2 => 45000,
          3 => 120000,
          _ => 0,
        };
      case 'irrigation':
        return switch (currentLevel) {
          1 => 12000,
          2 => 38000,
          3 => 105000,
          _ => 0,
        };
      case 'fertilizer':
        return switch (currentLevel) {
          1 => 14000,
          2 => 42000,
          3 => 115000,
          _ => 0,
        };
      case 'silo':
        return switch (currentLevel) {
          1 => 10000,
          2 => 35000,
          3 => 95000,
          _ => 0,
        };
      default:
        return 0;
    }
  }

  static int workerHireCost(int currentWorkers) {
    return switch (currentWorkers) {
      0 => 12000,
      1 => 28000,
      2 => 60000,
      3 => 120000,
      _ => 0,
    };
  }

  static int cowCost(
    int currentCows, {
    FarmGlobalConfig config = FarmGlobalConfig.defaults,
  }) {
    if (currentCows >= config.cowMaxCount) {
      return 0;
    }
    return (config.cowBaseCostCash *
            math.pow(config.cowCostGrowth, currentCows))
        .round();
  }

  static int henCost(
    int currentHens, {
    FarmGlobalConfig config = FarmGlobalConfig.defaults,
  }) {
    if (currentHens >= config.henMaxCount) {
      return 0;
    }
    return (config.henBaseCostCash *
            math.pow(config.henCostGrowth, currentHens))
        .round();
  }

  static int dailySalesCapCash(
    int landLevel, {
    FarmGlobalConfig config = FarmGlobalConfig.defaults,
  }) {
    return config.baseDailySalesCapCash +
        ((math.max<int>(1, landLevel) - 1) * config.dailyCapPerLandLevel);
  }

  /// Effective Cairo calendar day (`UTC+2` standard / `UTC+3` DST fallback)
  /// matches PostgreSQL `Africa/Cairo` timezone reset logic.
  static DateTime cairoDateForUtc(DateTime serverNowUtc) {
    final DateTime utc = serverNowUtc.toUtc();
    // Egypt uses UTC+2 standard (Nov-Apr) and UTC+3 DST (late Apr-Oct).
    final int offsetHours = (utc.month >= 5 && utc.month <= 10) ? 3 : 2;
    final DateTime cairo = utc.add(Duration(hours: offsetHours));
    return DateTime.utc(cairo.year, cairo.month, cairo.day);
  }

  static int effectiveDailySalesUsed(
    PlayerFarmState farm,
    DateTime serverNowUtc,
  ) {
    final DateTime? recorded = farm.dailySalesDate;
    if (recorded == null) {
      return 0;
    }
    final DateTime cairoToday = cairoDateForUtc(serverNowUtc);
    final bool sameCairoDay = recorded.year == cairoToday.year &&
        recorded.month == cairoToday.month &&
        recorded.day == cairoToday.day;
    return sameCairoDay ? farm.dailySalesCash : 0;
  }

  static int siloUsed(Map<String, int> inventory) {
    int total = 0;
    for (final int qty in inventory.values) {
      if (qty > 0) {
        total += qty;
      }
    }
    return total;
  }

  static double recipeValueAddedPct({
    required FarmRecipeConfig recipe,
    List<FarmCropConfig> crops = FarmCatalog.defaultCrops,
  }) {
    final int rawPrice = itemBaseSellCash(
      recipe.inputItemKey,
      crops: crops,
      recipes: const <FarmRecipeConfig>[],
    );
    final int rawTotal = rawPrice * recipe.inputQty;
    if (rawTotal <= 0) {
      return 0.0;
    }
    final int outTotal = recipe.unitSellCash * recipe.outputQty;
    return ((outTotal - rawTotal) / rawTotal) * 100.0;
  }

  static bool canDeliverContract(
    FarmContract contract,
    Map<String, int> inventory,
  ) {
    for (final FarmContractItem req in contract.items) {
      if ((inventory[req.itemKey] ?? 0) < req.qty) {
        return false;
      }
    }
    return contract.items.isNotEmpty;
  }

  static String itemDisplayName(
    String itemKey, {
    required bool isArabic,
    List<FarmCropConfig> crops = FarmCatalog.defaultCrops,
    List<FarmRecipeConfig> recipes = FarmCatalog.defaultRecipes,
  }) {
    final String clean = itemKey.trim().toLowerCase();
    for (final FarmCropConfig c in crops) {
      if (c.cropKey == clean) {
        return c.localizedName(isArabic: isArabic);
      }
    }
    for (final FarmRecipeConfig r in recipes) {
      if (r.recipeKey == clean) {
        return r.localizedName(isArabic: isArabic);
      }
    }
    if (clean == 'milk') {
      return isArabic ? 'زجاجة حليب هولشتاين' : 'Holstein Milk Bottle';
    }
    if (clean == 'eggs') {
      return isArabic ? 'كرتونة بيض مزارع' : 'Farm Egg Carton';
    }
    return itemKey;
  }

  static int itemBaseSellCash(
    String itemKey, {
    List<FarmCropConfig> crops = FarmCatalog.defaultCrops,
    List<FarmRecipeConfig> recipes = FarmCatalog.defaultRecipes,
    FarmGlobalConfig globalConfig = FarmGlobalConfig.defaults,
  }) {
    final String clean = itemKey.trim().toLowerCase();
    for (final FarmCropConfig c in crops) {
      if (c.cropKey == clean) {
        return c.unitSellCash;
      }
    }
    for (final FarmRecipeConfig r in recipes) {
      if (r.recipeKey == clean) {
        return r.unitSellCash;
      }
    }
    if (clean == 'milk') {
      return globalConfig.milkSellCash;
    }
    if (clean == 'eggs') {
      return globalConfig.eggsSellCash;
    }
    return 0;
  }

  static String clientDisplayName(
    String clientKey, {
    required bool isArabic,
    List<FarmClientConfig> clients = FarmCatalog.defaultClients,
  }) {
    final String clean = clientKey.trim().toLowerCase();
    for (final FarmClientConfig c in clients) {
      if (c.clientKey == clean) {
        return c.localizedName(isArabic: isArabic);
      }
    }
    return clientKey;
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
