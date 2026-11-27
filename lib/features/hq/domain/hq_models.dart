import 'dart:math' as math;

import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/industrial_supply.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';

class PlayerBuilding {
  const PlayerBuilding({
    required this.id,
    required this.userId,
    required this.buildingKey,
    required this.level,
    this.isUpgradingFlag = false,
    this.targetLevel,
    this.upgradeStartedAt,
    this.upgradeEndsAt,
    this.serverNextUpgradeCost,
    this.serverNextUpgradeSeconds,
    this.serverRequiredHqLevel,
    this.serverNextFoodCost,
    this.serverNextIronCost,
    this.serverNextOilCost,
    this.workersCount = 0,
    this.supplySecondsRemaining = 21600,
    this.lastCollectedAt,
    this.franchiseUnlocked = false,
    this.franchiseUnlockedAt,
  });

  final String id;
  final String userId;
  final String buildingKey;
  final int level;
  final bool isUpgradingFlag;
  final int? targetLevel;
  final DateTime? upgradeStartedAt;
  final DateTime? upgradeEndsAt;
  final int? serverNextUpgradeCost;
  final int? serverNextUpgradeSeconds;
  final int? serverRequiredHqLevel;
  final int? serverNextFoodCost;
  final int? serverNextIronCost;
  final int? serverNextOilCost;
  final int workersCount;
  final int supplySecondsRemaining;
  final DateTime? lastCollectedAt;
  final bool franchiseUnlocked;
  final DateTime? franchiseUnlockedAt;

  bool get isParentHq => buildingKey == 'parent_hq';

  bool get isMaxLevel => level >= BuildingCatalog.maxBuildingLevel;

  int get nextLevel => isMaxLevel ? level : level + 1;

  BuildingDefinition get definition => BuildingCatalog.byKey(buildingKey);

  int get visualTierIndex => ((level - 1) ~/ 5).clamp(0, 5);

  bool isUpgradingAt(DateTime serverNowUtc) {
    final DateTime? endsAt = upgradeEndsAt;
    if (endsAt == null) {
      return false;
    }
    return endsAt.toUtc().isAfter(serverNowUtc.toUtc());
  }

  bool isUpgradeReadyToFinalizeAt(DateTime serverNowUtc) {
    final DateTime? endsAt = upgradeEndsAt;
    if (endsAt == null) {
      return false;
    }
    return !endsAt.toUtc().isAfter(serverNowUtc.toUtc());
  }

  int requiredHqLevelForUpgrade() {
    if (isParentHq) {
      return 0;
    }
    return serverRequiredHqLevel ??
        math.max(definition.requiredHqLevel, nextLevel);
  }

  bool get hasServerUpgradeQuote =>
      serverNextUpgradeCost != null || serverNextUpgradeSeconds != null;

  UpgradePreview effectiveUpgradePreview() {
    final UpgradePreview estimated = BuildingCatalog.estimateNextUpgrade(
      definition,
      level,
    );
    final int nextCash = serverNextUpgradeCost ?? estimated.cashCost;
    final ResourceBundle fallbackCosts =
        ResourceEconomyCatalog.buildingUpgradeCost(
      buildingKey: buildingKey,
      targetLevel: targetLevel ?? estimated.targetLevel,
      baseCashCost: nextCash,
      unlockHqLevel: definition.requiredHqLevel,
    );
    return UpgradePreview(
      targetLevel: targetLevel ?? estimated.targetLevel,
      cashCost: nextCash,
      durationSeconds: serverNextUpgradeSeconds ?? estimated.durationSeconds,
      foodCost: serverNextFoodCost ??
          (serverNextUpgradeCost != null
              ? fallbackCosts.food
              : estimated.foodCost),
      ironCost: serverNextIronCost ??
          (serverNextUpgradeCost != null
              ? fallbackCosts.iron
              : estimated.ironCost),
      oilCost: serverNextOilCost ??
          (serverNextUpgradeCost != null
              ? fallbackCosts.oil
              : estimated.oilCost),
    );
  }

  double upgradeProgressAt(DateTime serverNowUtc) {
    final DateTime? startsAt = upgradeStartedAt;
    final DateTime? endsAt = upgradeEndsAt;
    if (endsAt == null || startsAt == null) {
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

  PlayerBuilding copyWith({
    String? id,
    String? userId,
    String? buildingKey,
    int? level,
    bool? isUpgradingFlag,
    int? targetLevel,
    DateTime? upgradeStartedAt,
    DateTime? upgradeEndsAt,
    int? serverNextUpgradeCost,
    int? serverNextUpgradeSeconds,
    int? serverRequiredHqLevel,
    int? serverNextFoodCost,
    int? serverNextIronCost,
    int? serverNextOilCost,
    int? workersCount,
    int? supplySecondsRemaining,
    DateTime? lastCollectedAt,
    bool? franchiseUnlocked,
    DateTime? franchiseUnlockedAt,
  }) {
    return PlayerBuilding(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      buildingKey: buildingKey ?? this.buildingKey,
      level: level ?? this.level,
      isUpgradingFlag: isUpgradingFlag ?? this.isUpgradingFlag,
      targetLevel: targetLevel ?? this.targetLevel,
      upgradeStartedAt: upgradeStartedAt ?? this.upgradeStartedAt,
      upgradeEndsAt: upgradeEndsAt ?? this.upgradeEndsAt,
      serverNextUpgradeCost:
          serverNextUpgradeCost ?? this.serverNextUpgradeCost,
      serverNextUpgradeSeconds:
          serverNextUpgradeSeconds ?? this.serverNextUpgradeSeconds,
      serverRequiredHqLevel:
          serverRequiredHqLevel ?? this.serverRequiredHqLevel,
      serverNextFoodCost: serverNextFoodCost ?? this.serverNextFoodCost,
      serverNextIronCost: serverNextIronCost ?? this.serverNextIronCost,
      serverNextOilCost: serverNextOilCost ?? this.serverNextOilCost,
      workersCount: workersCount ?? this.workersCount,
      supplySecondsRemaining:
          supplySecondsRemaining ?? this.supplySecondsRemaining,
      lastCollectedAt: lastCollectedAt ?? this.lastCollectedAt,
      franchiseUnlocked: franchiseUnlocked ?? this.franchiseUnlocked,
      franchiseUnlockedAt: franchiseUnlockedAt ?? this.franchiseUnlockedAt,
    );
  }

  factory PlayerBuilding.fromJson(Map<Object?, Object?> raw) {
    final String status = (_readString(raw, const <String>['status']) ?? '')
        .toLowerCase();
    final DateTime? endsAt = _readDateTime(
      raw,
      const <String>[
        'upgrade_ends_at',
        'upgrade_finishes_at',
        'finishes_at',
        'completes_at',
        'ends_at',
      ],
    );
    final bool upgradingFlag = (_readBool(
              raw,
              const <String>['is_upgrading'],
            ) ??
            status == 'upgrading' ||
            status == 'in_progress') ||
        endsAt != null;

    return PlayerBuilding(
      id: _readString(raw, const <String>['id', 'building_id']) ?? '',
      userId: _readString(raw, const <String>['user_id', 'player_id']) ?? '',
      buildingKey: BuildingCatalog.normalizeBuildingKey(
        _readString(
              raw,
              const <String>['building_key', 'type_key', 'building_type'],
            ) ??
            'parent_hq',
      ),
      level: (_readInt(raw, const <String>['level', 'current_level']) ?? 1)
          .clamp(1, BuildingCatalog.maxBuildingLevel),
      isUpgradingFlag: upgradingFlag,
      targetLevel: _readInt(raw, const <String>['target_level', 'to_level']),
      upgradeStartedAt: _readDateTime(
        raw,
        const <String>['upgrade_started_at', 'started_at'],
      ),
      upgradeEndsAt: endsAt,
      serverNextUpgradeCost: _readInt(
        raw,
        const <String>['next_upgrade_cost', 'upgrade_cost_cash', 'cost_cash'],
      ),
      serverNextUpgradeSeconds: _readInt(
        raw,
        const <String>[
          'next_upgrade_seconds',
          'upgrade_duration_seconds',
          'duration_seconds',
        ],
      ),
      serverRequiredHqLevel: _readInt(
        raw,
        const <String>['required_hq_level'],
      ),
      serverNextFoodCost: _readInt(
        raw,
        const <String>['next_food_cost', 'upgrade_cost_food', 'cost_food'],
      ),
      serverNextIronCost: _readInt(
        raw,
        const <String>['next_iron_cost', 'upgrade_cost_iron', 'cost_iron'],
      ),
      serverNextOilCost: _readInt(
        raw,
        const <String>['next_oil_cost', 'upgrade_cost_oil', 'cost_oil'],
      ),
      workersCount: (_readInt(raw, const <String>['workers_count']) ?? 0)
          .clamp(0, 200),
      supplySecondsRemaining: math.max(
        0,
        _readInt(raw, const <String>['supply_seconds_remaining']) ?? 21600,
      ),
      lastCollectedAt: _readDateTime(
        raw,
        const <String>['last_collected_at', 'updated_at', 'created_at'],
      ),
      franchiseUnlocked:
          _readBool(raw, const <String>['franchise_unlocked']) ?? false,
      franchiseUnlockedAt: _readDateTime(
        raw,
        const <String>['franchise_unlocked_at'],
      ),
    );
  }
}

class CitySnapshot {
  const CitySnapshot({
    required this.profile,
    required this.buildings,
    this.economyGlobalConfig = EconomyGlobalConfig.defaults,
    this.economyBuildingConfigs = const <String, BuildingEconomyConfig>{},
    this.worldMineDiscountBps = 0,
    this.industrialConfigs = const <String, IndustrialSectorConfig>{},
    this.industrialSectors = const <String, PlayerIndustrialSector>{},
    this.megaHubConfigs = const <String, MegaHubConfig>{},
    this.megaHubs = const <String, PlayerMegaHub>{},
  });

  final PlayerProfile profile;
  final List<PlayerBuilding> buildings;
  final EconomyGlobalConfig economyGlobalConfig;
  final Map<String, BuildingEconomyConfig> economyBuildingConfigs;
  final int worldMineDiscountBps;
  final Map<String, IndustrialSectorConfig> industrialConfigs;
  final Map<String, PlayerIndustrialSector> industrialSectors;
  final Map<String, MegaHubConfig> megaHubConfigs;
  final Map<String, PlayerMegaHub> megaHubs;
}

class UpgradeRpcResult {
  const UpgradeRpcResult({
    required this.success,
    this.message,
    this.updatedSnapshot,
    this.serverNowUtc,
    this.collectedCash,
    this.collectedFood,
    this.collectedIron,
    this.collectedOil,
    this.collectedBullion,
    this.collectedDarkMatter,
    this.buildingsCollectedCount,
    this.bullionSpent,
  });

  final bool success;
  final String? message;
  final CitySnapshot? updatedSnapshot;
  final DateTime? serverNowUtc;
  final int? collectedCash;
  final int? collectedFood;
  final int? collectedIron;
  final int? collectedOil;
  final int? collectedBullion;
  final int? collectedDarkMatter;
  final int? buildingsCollectedCount;
  final int? bullionSpent;
}

class HqState {
  const HqState({
    this.isLoading = false,
    this.isInitializingCity = false,
    this.isSubmittingUpgrade = false,
    this.upgradingBuildingKey,
    this.isOperatingActionBusy = false,
    this.operatingBuildingKey,
    this.profile,
    this.buildings = const <PlayerBuilding>[],
    this.economyGlobalConfig = EconomyGlobalConfig.defaults,
    this.economyBuildingConfigs = const <String, BuildingEconomyConfig>{},
    this.worldMineDiscountBps = 0,
    this.industrialConfigs = const <String, IndustrialSectorConfig>{},
    this.industrialSectors = const <String, PlayerIndustrialSector>{},
    this.megaHubConfigs = const <String, MegaHubConfig>{},
    this.megaHubs = const <String, PlayerMegaHub>{},
    this.errorMessage,
    this.feedbackMessage,
    this.isOffline = false,
  });

  final bool isLoading;
  final bool isInitializingCity;
  final bool isSubmittingUpgrade;
  final String? upgradingBuildingKey;
  final bool isOperatingActionBusy;
  final String? operatingBuildingKey;
  final PlayerProfile? profile;
  final List<PlayerBuilding> buildings;
  final EconomyGlobalConfig economyGlobalConfig;
  final Map<String, BuildingEconomyConfig> economyBuildingConfigs;
  final int worldMineDiscountBps;
  final Map<String, IndustrialSectorConfig> industrialConfigs;
  final Map<String, PlayerIndustrialSector> industrialSectors;
  final Map<String, MegaHubConfig> megaHubConfigs;
  final Map<String, PlayerMegaHub> megaHubs;
  final String? errorMessage;
  final String? feedbackMessage;
  final bool isOffline;

  PlayerBuilding? get parentHq => buildingByKey('parent_hq');

  int get parentHqLevel => parentHq?.level ?? profile?.hqLevel ?? 1;

  int get hrOfficeLevel => buildingByKey('hr_office')?.level ?? 0;

  int get storageLevel => buildingByKey('storage')?.level ?? 0;

  int get shippingCompanyLevel => buildingByKey('shipping_company')?.level ?? 0;

  int get importExportLevel => buildingByKey('import_export')?.level ?? 0;

  int get satellitesLevel => buildingByKey('satellites')?.level ?? 0;

  bool get isAnyMutationBusy => isSubmittingUpgrade || isOperatingActionBusy;

  IndustrialSectorConfig? industrialConfigFor(String buildingKey) {
    final String normalized = BuildingCatalog.normalizeBuildingKey(buildingKey);
    return industrialConfigs[normalized] ??
        industrialConfigs[buildingKey] ??
        IndustrialSectorCatalog.defaultsByKey[normalized];
  }

  PlayerIndustrialSector? industrialSectorFor(String buildingKey) {
    final String normalized = BuildingCatalog.normalizeBuildingKey(buildingKey);
    return industrialSectors[normalized] ?? industrialSectors[buildingKey];
  }

  bool isIndustrialBuilding(String buildingKey) =>
      industrialConfigFor(buildingKey) != null;

  MegaHubConfig? megaHubConfigFor(String buildingKey) {
    final String normalized = BuildingCatalog.normalizeBuildingKey(buildingKey);
    return megaHubConfigs[normalized] ??
        megaHubConfigs[buildingKey] ??
        MegaHubCatalog.defaultsByKey[normalized];
  }

  PlayerMegaHub? megaHubFor(String buildingKey) {
    final String normalized = BuildingCatalog.normalizeBuildingKey(buildingKey);
    return megaHubs[normalized] ?? megaHubs[buildingKey];
  }

  bool isMegaHubBuilding(String buildingKey) =>
      megaHubConfigFor(buildingKey) != null;

  int readyIndustrialExportsCountAt(DateTime serverNowUtc) {
    int count = 0;
    for (final PlayerIndustrialSector sector in industrialSectors.values) {
      if (sector.isBatchReadyAt(serverNowUtc)) {
        count++;
      }
    }
    return count;
  }

  BuildingEconomyConfig? configFor(String buildingKey) {
    final String normalized = BuildingCatalog.normalizeBuildingKey(buildingKey);
    return economyBuildingConfigs[normalized] ??
        economyBuildingConfigs[buildingKey] ??
        OperatingEconomyCatalog.defaultsByKey[normalized];
  }

  BuildingOperatingMetrics metricsFor(
    PlayerBuilding building,
    DateTime serverNowUtc,
  ) {
    return OperatingEconomyCalculator.computeMetrics(
      building: building,
      config: configFor(building.buildingKey),
      globalConfig: economyGlobalConfig,
      hrOfficeLevel: hrOfficeLevel,
      storageLevel: storageLevel,
      serverNowUtc: serverNowUtc,
      worldMineDiscountBps: worldMineDiscountBps,
    );
  }

  CityOperatingTotals cityOperatingTotalsAt(DateTime serverNowUtc) {
    return OperatingEconomyCalculator.computeCityTotals(
      buildings: buildings,
      configsByKey: economyBuildingConfigs,
      globalConfig: economyGlobalConfig,
      hrOfficeLevel: hrOfficeLevel,
      storageLevel: storageLevel,
      serverNowUtc: serverNowUtc,
      worldMineDiscountBps: worldMineDiscountBps,
    );
  }

  PlayerBuilding? buildingByKey(String key) {
    final String normalizedTarget = BuildingCatalog.normalizeBuildingKey(key);
    for (final PlayerBuilding building in buildings) {
      if (BuildingCatalog.normalizeBuildingKey(building.buildingKey) ==
          normalizedTarget) {
        return building;
      }
    }
    return null;
  }

  PlayerBuilding? activeUpgradeAt(DateTime serverNowUtc) {
    for (final PlayerBuilding building in buildings) {
      if (building.isUpgradingAt(serverNowUtc)) {
        return building;
      }
    }
    return null;
  }

  PlayerBuilding? readyToFinalizeAt(DateTime serverNowUtc) {
    for (final PlayerBuilding building in buildings) {
      if (building.isUpgradeReadyToFinalizeAt(serverNowUtc)) {
        return building;
      }
    }
    return null;
  }

  HqState copyWith({
    bool? isLoading,
    bool? isInitializingCity,
    bool? isSubmittingUpgrade,
    String? upgradingBuildingKey,
    bool clearUpgradingBuildingKey = false,
    bool? isOperatingActionBusy,
    String? operatingBuildingKey,
    bool clearOperatingBuildingKey = false,
    PlayerProfile? profile,
    List<PlayerBuilding>? buildings,
    EconomyGlobalConfig? economyGlobalConfig,
    Map<String, BuildingEconomyConfig>? economyBuildingConfigs,
    int? worldMineDiscountBps,
    Map<String, IndustrialSectorConfig>? industrialConfigs,
    Map<String, PlayerIndustrialSector>? industrialSectors,
    Map<String, MegaHubConfig>? megaHubConfigs,
    Map<String, PlayerMegaHub>? megaHubs,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
    bool? isOffline,
  }) {
    return HqState(
      isLoading: isLoading ?? this.isLoading,
      isInitializingCity: isInitializingCity ?? this.isInitializingCity,
      isSubmittingUpgrade: isSubmittingUpgrade ?? this.isSubmittingUpgrade,
      upgradingBuildingKey: clearUpgradingBuildingKey
          ? null
          : (upgradingBuildingKey ?? this.upgradingBuildingKey),
      isOperatingActionBusy:
          isOperatingActionBusy ?? this.isOperatingActionBusy,
      operatingBuildingKey: clearOperatingBuildingKey
          ? null
          : (operatingBuildingKey ?? this.operatingBuildingKey),
      profile: profile ?? this.profile,
      buildings: buildings ?? this.buildings,
      economyGlobalConfig: economyGlobalConfig ?? this.economyGlobalConfig,
      economyBuildingConfigs:
          economyBuildingConfigs ?? this.economyBuildingConfigs,
      worldMineDiscountBps: worldMineDiscountBps ?? this.worldMineDiscountBps,
      industrialConfigs: industrialConfigs ?? this.industrialConfigs,
      industrialSectors: industrialSectors ?? this.industrialSectors,
      megaHubConfigs: megaHubConfigs ?? this.megaHubConfigs,
      megaHubs: megaHubs ?? this.megaHubs,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
      isOffline: isOffline ?? this.isOffline,
    );
  }
}

Object? _firstPresent(Map<Object?, Object?> raw, List<String> keys) {
  for (final String key in keys) {
    if (raw.containsKey(key) && raw[key] != null) {
      return raw[key];
    }
  }
  return null;
}

String? _readString(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value == null) {
    return null;
  }
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}

bool? _readBool(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final String lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') {
      return true;
    }
    if (lower == 'false' || lower == '0') {
      return false;
    }
  }
  return null;
}

int? _readInt(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? double.tryParse(value.trim())?.toInt();
  }
  return null;
}

DateTime? _readDateTime(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is DateTime) {
    return value.toUtc();
  }
  if (value is String) {
    return DateTime.tryParse(value.trim())?.toUtc();
  }
  return null;
}
