import 'dart:math' as math;

import 'package:kom/features/boot/domain/boot_models.dart';

class SpaceGlobalConfig {
  const SpaceGlobalConfig({
    this.licenseCostCash = 120000,
    this.maxDurationReductionPct = 75,
    this.autopilotMaxHours = 72,
    this.sellRefundPct = 50,
  });

  static const SpaceGlobalConfig defaults = SpaceGlobalConfig();

  final int licenseCostCash;
  final int maxDurationReductionPct;
  final int autopilotMaxHours;
  final int sellRefundPct;
}

class SpaceCraftConfig {
  const SpaceCraftConfig({
    required this.craftKey,
    required this.nameAr,
    required this.nameEn,
    required this.tier,
    required this.payloadKg,
    required this.purchaseCash,
    required this.sortOrder,
  });

  final String craftKey;
  final String nameAr;
  final String nameEn;
  final int tier;
  final int payloadKg;
  final int purchaseCash;
  final int sortOrder;

  String localizedName({required bool isArabic}) => isArabic ? nameAr : nameEn;
}

class SpacePlanetConfig {
  const SpacePlanetConfig({
    required this.planetKey,
    required this.nameAr,
    required this.nameEn,
    required this.minTier,
    required this.baseDurationSecs,
    required this.launchCostCash,
    required this.baseXp,
    required this.hasDarkMatter,
    required this.sortOrder,
  });

  final String planetKey;
  final String nameAr;
  final String nameEn;
  final int minTier;
  final int baseDurationSecs;
  final int launchCostCash;
  final int baseXp;
  final bool hasDarkMatter;
  final int sortOrder;

  String localizedName({required bool isArabic}) => isArabic ? nameAr : nameEn;
}

class SpaceResourceConfig {
  const SpaceResourceConfig({
    required this.resourceKey,
    required this.nameAr,
    required this.nameEn,
    required this.basePriceCash,
    required this.unitWeightKg,
    required this.storedInWarehouse,
    required this.sortOrder,
  });

  final String resourceKey;
  final String nameAr;
  final String nameEn;
  final int basePriceCash;
  final int unitWeightKg;
  final bool storedInWarehouse;
  final int sortOrder;

  String localizedName({required bool isArabic}) => isArabic ? nameAr : nameEn;
}

class SpaceManagerConfig {
  const SpaceManagerConfig({
    required this.managerKey,
    required this.nameAr,
    required this.nameEn,
    required this.tier,
    required this.isVip,
    required this.costCash,
    required this.costBullion,
    required this.durationReductionPct,
    required this.yieldBonusPct,
    required this.sellBonusPct,
    required this.hasAutopilot,
  });

  final String managerKey;
  final String nameAr;
  final String nameEn;
  final int tier;
  final bool isVip;
  final int costCash;
  final int costBullion;
  final int durationReductionPct;
  final int yieldBonusPct;
  final int sellBonusPct;
  final bool hasAutopilot;

  String localizedName({required bool isArabic}) => isArabic ? nameAr : nameEn;
}

class SpaceExchangeQuote {
  const SpaceExchangeQuote({
    required this.resourceKey,
    required this.nameAr,
    required this.nameEn,
    required this.basePriceCash,
    required this.swingPct,
    required this.effectivePriceCash,
  });

  final String resourceKey;
  final String nameAr;
  final String nameEn;
  final int basePriceCash;
  final int swingPct;
  final int effectivePriceCash;

  String localizedName({required bool isArabic}) => isArabic ? nameAr : nameEn;

  factory SpaceExchangeQuote.fromJson(Map<String, Object?> json) {
    return SpaceExchangeQuote(
      resourceKey: (json['resource_key'] as String?) ?? '',
      nameAr: (json['name_ar'] as String?) ?? '',
      nameEn: (json['name_en'] as String?) ?? '',
      basePriceCash: _asInt(json['base_price_cash']),
      swingPct: _asInt(json['swing_pct']),
      effectivePriceCash: _asInt(json['effective_price_cash']),
    );
  }
}

class SpaceCatalog {
  const SpaceCatalog._();

  static const List<SpaceCraftConfig> crafts = <SpaceCraftConfig>[
    SpaceCraftConfig(
      craftKey: 'orion_1_scout',
      nameAr: 'مستكشف أوريون-1',
      nameEn: 'Orion-1 Scout',
      tier: 1,
      payloadKg: 800,
      purchaseCash: 45000,
      sortOrder: 1,
    ),
    SpaceCraftConfig(
      craftKey: 'falcon_star',
      nameAr: 'فالكون ستار',
      nameEn: 'Falcon Star',
      tier: 2,
      payloadKg: 1500,
      purchaseCash: 140000,
      sortOrder: 2,
    ),
    SpaceCraftConfig(
      craftKey: 'heavy_starship',
      nameAr: 'ستارشيب الثقيلة',
      nameEn: 'Heavy Starship',
      tier: 3,
      payloadKg: 3500,
      purchaseCash: 360000,
      sortOrder: 3,
    ),
    SpaceCraftConfig(
      craftKey: 'quantum_dreadnought',
      nameAr: 'المدمرة الكمومية',
      nameEn: 'Quantum Dreadnought',
      tier: 4,
      payloadKg: 7000,
      purchaseCash: 850000,
      sortOrder: 4,
    ),
  ];

  static const List<SpacePlanetConfig> planets = <SpacePlanetConfig>[
    SpacePlanetConfig(
      planetKey: 'moon',
      nameAr: 'القمر',
      nameEn: 'The Moon',
      minTier: 1,
      baseDurationSecs: 43200,
      launchCostCash: 8000,
      baseXp: 250,
      hasDarkMatter: false,
      sortOrder: 1,
    ),
    SpacePlanetConfig(
      planetKey: 'mars',
      nameAr: 'المريخ',
      nameEn: 'Mars',
      minTier: 2,
      baseDurationSecs: 86400,
      launchCostCash: 24000,
      baseXp: 650,
      hasDarkMatter: false,
      sortOrder: 2,
    ),
    SpacePlanetConfig(
      planetKey: 'asteroid_belt',
      nameAr: 'حزام الكويكبات',
      nameEn: 'Asteroid Belt',
      minTier: 3,
      baseDurationSecs: 172800,
      launchCostCash: 65000,
      baseXp: 1600,
      hasDarkMatter: false,
      sortOrder: 3,
    ),
    SpacePlanetConfig(
      planetKey: 'jupiter_europa',
      nameAr: 'المشتري وأوروبا',
      nameEn: 'Jupiter & Europa',
      minTier: 4,
      baseDurationSecs: 259200,
      launchCostCash: 150000,
      baseXp: 4200,
      hasDarkMatter: true,
      sortOrder: 4,
    ),
  ];

  static const List<SpaceResourceConfig> resources = <SpaceResourceConfig>[
    SpaceResourceConfig(
      resourceKey: 'regolith',
      nameAr: 'تراب قمري (ريجوليث)',
      nameEn: 'Lunar Regolith',
      basePriceCash: 60,
      unitWeightKg: 1,
      storedInWarehouse: true,
      sortOrder: 1,
    ),
    SpaceResourceConfig(
      resourceKey: 'meteoric_iron',
      nameAr: 'حديد نيزكي',
      nameEn: 'Meteoric Iron',
      basePriceCash: 145,
      unitWeightKg: 1,
      storedInWarehouse: true,
      sortOrder: 2,
    ),
    SpaceResourceConfig(
      resourceKey: 'platinum',
      nameAr: 'بلاتين فضائي',
      nameEn: 'Space Platinum',
      basePriceCash: 380,
      unitWeightKg: 1,
      storedInWarehouse: true,
      sortOrder: 3,
    ),
    SpaceResourceConfig(
      resourceKey: 'helium3',
      nameAr: 'هيليوم-3',
      nameEn: 'Helium-3',
      basePriceCash: 720,
      unitWeightKg: 1,
      storedInWarehouse: true,
      sortOrder: 4,
    ),
    SpaceResourceConfig(
      resourceKey: 'space_lithium',
      nameAr: 'ليثيوم فضائي',
      nameEn: 'Space Lithium',
      basePriceCash: 1250,
      unitWeightKg: 1,
      storedInWarehouse: true,
      sortOrder: 5,
    ),
    SpaceResourceConfig(
      resourceKey: 'dark_matter',
      nameAr: 'مادة مظلمة',
      nameEn: 'Dark Matter',
      basePriceCash: 0,
      unitWeightKg: 0,
      storedInWarehouse: false,
      sortOrder: 6,
    ),
  ];

  static const List<SpaceManagerConfig> managers = <SpaceManagerConfig>[
    SpaceManagerConfig(
      managerKey: 'dr_liam',
      nameAr: 'د. ليام فانس',
      nameEn: 'Dr. Liam Vance',
      tier: 1,
      isVip: false,
      costCash: 95000,
      costBullion: 0,
      durationReductionPct: 20,
      yieldBonusPct: 0,
      sellBonusPct: 0,
      hasAutopilot: false,
    ),
    SpaceManagerConfig(
      managerKey: 'dr_sarah',
      nameAr: 'د. سارة تشين',
      nameEn: 'Dr. Sarah Chen',
      tier: 2,
      isVip: false,
      costCash: 240000,
      costBullion: 0,
      durationReductionPct: 0,
      yieldBonusPct: 25,
      sellBonusPct: 0,
      hasAutopilot: false,
    ),
    SpaceManagerConfig(
      managerKey: 'admiral_falcon',
      nameAr: 'الأدميرال فالكون (VIP)',
      nameEn: 'Admiral Falcon (VIP)',
      tier: 3,
      isVip: true,
      costCash: 0,
      costBullion: 150,
      durationReductionPct: 15,
      yieldBonusPct: 15,
      sellBonusPct: 15,
      hasAutopilot: true,
    ),
  ];

  static SpaceCraftConfig? craftByKey(String key) {
    for (final SpaceCraftConfig item in crafts) {
      if (item.craftKey == key) {
        return item;
      }
    }
    return null;
  }

  static SpacePlanetConfig? planetByKey(String key) {
    for (final SpacePlanetConfig item in planets) {
      if (item.planetKey == key) {
        return item;
      }
    }
    return null;
  }

  static SpaceResourceConfig? resourceByKey(String key) {
    for (final SpaceResourceConfig item in resources) {
      if (item.resourceKey == key) {
        return item;
      }
    }
    return null;
  }

  static SpaceManagerConfig? managerByKey(String? key) {
    if (key == null || key.isEmpty) {
      return null;
    }
    for (final SpaceManagerConfig item in managers) {
      if (item.managerKey == key) {
        return item;
      }
    }
    return null;
  }
}

class PlayerSpaceStation {
  const PlayerSpaceStation({
    required this.userId,
    required this.licenseActive,
    required this.stationName,
    required this.launchPadsLevel,
    required this.missionControlLevel,
    required this.warehouseLevel,
    required this.refineryLevel,
    required this.activeManagerKey,
    required this.unlockedManagers,
    required this.autopilotUntil,
    required this.spaceXp,
    required this.missionsCompleted,
    required this.totalOreSoldCash,
  });

  final String userId;
  final bool licenseActive;
  final String stationName;
  final int launchPadsLevel;
  final int missionControlLevel;
  final int warehouseLevel;
  final int refineryLevel;
  final String? activeManagerKey;
  final List<String> unlockedManagers;
  final DateTime? autopilotUntil;
  final int spaceXp;
  final int missionsCompleted;
  final int totalOreSoldCash;

  factory PlayerSpaceStation.empty(String userId) {
    return PlayerSpaceStation(
      userId: userId,
      licenseActive: false,
      stationName: 'مركز الفضاء الإمبراطوري',
      launchPadsLevel: 1,
      missionControlLevel: 1,
      warehouseLevel: 1,
      refineryLevel: 1,
      activeManagerKey: null,
      unlockedManagers: const <String>[],
      autopilotUntil: null,
      spaceXp: 0,
      missionsCompleted: 0,
      totalOreSoldCash: 0,
    );
  }

  factory PlayerSpaceStation.fromJson(Map<String, Object?> json) {
    final Object? rawMgrs = json['unlocked_managers'];
    final List<String> mgrList = <String>[];
    if (rawMgrs is List<Object?>) {
      for (final Object? item in rawMgrs) {
        if (item is String && item.isNotEmpty) {
          mgrList.add(item);
        }
      }
    }
    return PlayerSpaceStation(
      userId: (json['user_id'] as String?) ?? '',
      licenseActive: json['license_active'] == true,
      stationName: (json['station_name'] as String?) ?? 'مركز الفضاء الإمبراطوري',
      launchPadsLevel: _asInt(json['launch_pads_level'], fallback: 1).clamp(1, 3),
      missionControlLevel: _asInt(json['mission_control_level'], fallback: 1).clamp(1, 4),
      warehouseLevel: _asInt(json['warehouse_level'], fallback: 1).clamp(1, 4),
      refineryLevel: _asInt(json['refinery_level'], fallback: 1).clamp(1, 4),
      activeManagerKey: json['active_manager_key'] as String?,
      unlockedManagers: mgrList,
      autopilotUntil: _asDateTime(json['autopilot_until']),
      spaceXp: _asInt(json['space_xp']),
      missionsCompleted: _asInt(json['missions_completed']),
      totalOreSoldCash: _asInt(json['total_ore_sold_cash']),
    );
  }

  PlayerSpaceStation copyWith({
    bool? licenseActive,
    String? stationName,
    int? launchPadsLevel,
    int? missionControlLevel,
    int? warehouseLevel,
    int? refineryLevel,
    String? activeManagerKey,
    bool clearManager = false,
    List<String>? unlockedManagers,
    DateTime? autopilotUntil,
    bool clearAutopilot = false,
    int? spaceXp,
    int? missionsCompleted,
    int? totalOreSoldCash,
  }) {
    return PlayerSpaceStation(
      userId: userId,
      licenseActive: licenseActive ?? this.licenseActive,
      stationName: stationName ?? this.stationName,
      launchPadsLevel: launchPadsLevel ?? this.launchPadsLevel,
      missionControlLevel: missionControlLevel ?? this.missionControlLevel,
      warehouseLevel: warehouseLevel ?? this.warehouseLevel,
      refineryLevel: refineryLevel ?? this.refineryLevel,
      activeManagerKey:
          clearManager ? null : (activeManagerKey ?? this.activeManagerKey),
      unlockedManagers: unlockedManagers ?? this.unlockedManagers,
      autopilotUntil:
          clearAutopilot ? null : (autopilotUntil ?? this.autopilotUntil),
      spaceXp: spaceXp ?? this.spaceXp,
      missionsCompleted: missionsCompleted ?? this.missionsCompleted,
      totalOreSoldCash: totalOreSoldCash ?? this.totalOreSoldCash,
    );
  }
}

class PlayerSpacecraft {
  const PlayerSpacecraft({
    required this.id,
    required this.userId,
    required this.craftKey,
    required this.isFreeGift,
    required this.purchasePriceCash,
    required this.status,
    required this.planetKey,
    required this.lastPlanetKey,
    required this.missionStartedAt,
    required this.missionArrivesAt,
    required this.pendingCargo,
    required this.pendingDarkMatter,
    required this.pendingXp,
  });

  final String id;
  final String userId;
  final String craftKey;
  final bool isFreeGift;
  final int purchasePriceCash;
  final String status;
  final String? planetKey;
  final String? lastPlanetKey;
  final DateTime? missionStartedAt;
  final DateTime? missionArrivesAt;
  final Map<String, int> pendingCargo;
  final int pendingDarkMatter;
  final int pendingXp;

  bool get isInMission => status == 'in_mission';

  bool hasReturned(DateTime serverNowUtc) =>
      isInMission &&
      missionArrivesAt != null &&
      !missionArrivesAt!.isAfter(serverNowUtc);

  int get pendingCargoTotalKg {
    int sum = 0;
    for (final int qty in pendingCargo.values) {
      sum += qty;
    }
    return sum;
  }

  factory PlayerSpacecraft.fromJson(Map<String, Object?> json) {
    final Map<String, int> cargo = <String, int>{};
    final Object? rawCargo = json['pending_cargo'];
    if (rawCargo is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawCargo.entries) {
        final String key = entry.key?.toString() ?? '';
        final int qty = _asInt(entry.value);
        if (key.isNotEmpty && qty > 0) {
          cargo[key] = qty;
        }
      }
    }
    return PlayerSpacecraft(
      id: (json['id'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      craftKey: (json['craft_key'] as String?) ?? 'orion_1_scout',
      isFreeGift: json['is_free_gift'] == true,
      purchasePriceCash: _asInt(json['purchase_price_cash']),
      status: (json['status'] as String?) ?? 'idle',
      planetKey: json['planet_key'] as String?,
      lastPlanetKey: json['last_planet_key'] as String?,
      missionStartedAt: _asDateTime(json['mission_started_at']),
      missionArrivesAt: _asDateTime(json['mission_arrives_at']),
      pendingCargo: cargo,
      pendingDarkMatter: _asInt(json['pending_dark_matter']),
      pendingXp: _asInt(json['pending_xp']),
    );
  }

  PlayerSpacecraft copyWith({
    String? status,
    String? planetKey,
    bool clearPlanet = false,
    String? lastPlanetKey,
    DateTime? missionStartedAt,
    bool clearMissionTimes = false,
    DateTime? missionArrivesAt,
    Map<String, int>? pendingCargo,
    int? pendingDarkMatter,
    int? pendingXp,
  }) {
    return PlayerSpacecraft(
      id: id,
      userId: userId,
      craftKey: craftKey,
      isFreeGift: isFreeGift,
      purchasePriceCash: purchasePriceCash,
      status: status ?? this.status,
      planetKey: clearPlanet ? null : (planetKey ?? this.planetKey),
      lastPlanetKey: lastPlanetKey ?? this.lastPlanetKey,
      missionStartedAt:
          clearMissionTimes ? null : (missionStartedAt ?? this.missionStartedAt),
      missionArrivesAt:
          clearMissionTimes ? null : (missionArrivesAt ?? this.missionArrivesAt),
      pendingCargo: pendingCargo ?? this.pendingCargo,
      pendingDarkMatter: pendingDarkMatter ?? this.pendingDarkMatter,
      pendingXp: pendingXp ?? this.pendingXp,
    );
  }
}

class SpaceHubSnapshot {
  const SpaceHubSnapshot({
    required this.station,
    required this.fleet,
    required this.inventory,
    required this.exchangeQuotes,
    required this.profile,
    required this.serverNowUtc,
    this.autopilotClaimedMissions = 0,
    this.autopilotDarkMatter = 0,
  });

  final PlayerSpaceStation station;
  final List<PlayerSpacecraft> fleet;
  final Map<String, int> inventory;
  final List<SpaceExchangeQuote> exchangeQuotes;
  final PlayerProfile? profile;
  final DateTime serverNowUtc;
  final int autopilotClaimedMissions;
  final int autopilotDarkMatter;
}

class SpaceCalculator {
  const SpaceCalculator._();

  static int warehouseCapacityKg(int level) {
    switch (level) {
      case 1:
        return 1000;
      case 2:
        return 5000;
      case 3:
        return 20000;
      default:
        return 100000;
    }
  }

  static int controlReductionPct(int level) {
    switch (level) {
      case 1:
        return 0;
      case 2:
        return 5;
      case 3:
        return 10;
      default:
        return 15;
    }
  }

  static int refineryBonusPct(int level) {
    switch (level) {
      case 1:
        return 0;
      case 2:
        return 4;
      case 3:
        return 8;
      default:
        return 12;
    }
  }

  static int hangarCapacity(int launchPadsLevel) => launchPadsLevel + 2;

  static int facilityMaxLevel(String facilityKey) =>
      facilityKey == 'launch_pads' ? 3 : 4;

  static int facilityUpgradeCostCash(String facilityKey, int currentLevel) {
    switch (facilityKey) {
      case 'launch_pads':
        if (currentLevel == 1) return 150000;
        if (currentLevel == 2) return 450000;
        return 0;
      case 'mission_control':
        if (currentLevel == 1) return 75000;
        if (currentLevel == 2) return 180000;
        if (currentLevel == 3) return 420000;
        return 0;
      case 'warehouse':
        if (currentLevel == 1) return 60000;
        if (currentLevel == 2) return 160000;
        if (currentLevel == 3) return 380000;
        return 0;
      case 'refinery':
        if (currentLevel == 1) return 90000;
        if (currentLevel == 2) return 220000;
        if (currentLevel == 3) return 520000;
        return 0;
      default:
        return 0;
    }
  }

  static int effectiveDurationReductionPct({
    required int missionControlLevel,
    String? activeManagerKey,
    int maxReductionPct = 75,
  }) {
    final SpaceManagerConfig? mgr = SpaceCatalog.managerByKey(activeManagerKey);
    final int raw =
        controlReductionPct(missionControlLevel) + (mgr?.durationReductionPct ?? 0);
    return math.min(maxReductionPct, raw);
  }

  static int effectiveDurationSecs({
    required SpacePlanetConfig planet,
    required int missionControlLevel,
    String? activeManagerKey,
    int extraBonusReductionPct = 0,
  }) {
    final SpaceManagerConfig? mgr = SpaceCatalog.managerByKey(activeManagerKey);
    final int raw = controlReductionPct(missionControlLevel) +
        (mgr?.durationReductionPct ?? 0) +
        extraBonusReductionPct;
    final int capped = math.min(75, raw);
    final int secs =
        (planet.baseDurationSecs * (100 - capped) / 100.0).round();
    return math.max(60, secs);
  }

  static int effectiveYieldBonusPct({
    required int refineryLevel,
    String? activeManagerKey,
  }) {
    final SpaceManagerConfig? mgr = SpaceCatalog.managerByKey(activeManagerKey);
    return refineryBonusPct(refineryLevel) + (mgr?.yieldBonusPct ?? 0);
  }

  static DateTime cairoTodayDate(DateTime serverNowUtc) {
    final DateTime shifted = serverNowUtc.toUtc().add(const Duration(hours: 2));
    return DateTime.utc(shifted.year, shifted.month, shifted.day);
  }

  static int exchangeSwingPct(DateTime cairoDate, int sortOrder) {
    final DateTime epoch = DateTime.utc(1970, 1, 1);
    final DateTime norm = DateTime.utc(
      cairoDate.year,
      cairoDate.month,
      cairoDate.day,
    );
    final int daysSinceEpoch = norm.difference(epoch).inDays;
    final int hash = (daysSinceEpoch * 37) + (sortOrder * 19) + 11;
    return (hash.abs() % 61) - 25;
  }

  static int exchangeEffectivePriceCash({
    required SpaceResourceConfig resource,
    required DateTime cairoDate,
    String? activeManagerKey,
  }) {
    final int swingPct = exchangeSwingPct(cairoDate, resource.sortOrder);
    final SpaceManagerConfig? mgr = SpaceCatalog.managerByKey(activeManagerKey);
    final int sellBonusPct = mgr?.sellBonusPct ?? 0;
    final double raw = resource.basePriceCash *
        ((100 + swingPct) / 100.0) *
        ((100 + sellBonusPct) / 100.0);
    return math.max(1, raw.round());
  }

  static List<SpaceExchangeQuote> buildExchangeQuotes({
    required DateTime cairoDate,
    String? activeManagerKey,
  }) {
    return SpaceCatalog.resources
        .where((SpaceResourceConfig r) => r.storedInWarehouse)
        .map((SpaceResourceConfig r) {
          return SpaceExchangeQuote(
            resourceKey: r.resourceKey,
            nameAr: r.nameAr,
            nameEn: r.nameEn,
            basePriceCash: r.basePriceCash,
            swingPct: exchangeSwingPct(cairoDate, r.sortOrder),
            effectivePriceCash: exchangeEffectivePriceCash(
              resource: r,
              cairoDate: cairoDate,
              activeManagerKey: activeManagerKey,
            ),
          );
        })
        .toList();
  }

  static int usedWarehouseKg(Map<String, int> inventory) {
    int total = 0;
    for (final MapEntry<String, int> entry in inventory.entries) {
      final SpaceResourceConfig? cfg = SpaceCatalog.resourceByKey(entry.key);
      if (cfg != null && cfg.storedInWarehouse && entry.value > 0) {
        total += entry.value * cfg.unitWeightKg;
      }
    }
    return total;
  }

  static ({Map<String, int> cargo, int darkMatter}) generateCargoManifest({
    required SpacePlanetConfig planet,
    required int payloadKg,
    required int yieldBonusPct,
  }) {
    final int totalKg = math.max(
      1,
      (payloadKg * (100 + math.max(0, yieldBonusPct)) / 100.0).round(),
    );
    final Map<String, int> cargo = <String, int>{};
    if (planet.planetKey == 'moon') {
      final int reg = (totalKg * 0.65).round();
      final int iron = (totalKg * 0.25).round();
      final int he3 = math.max(1, totalKg - reg - iron);
      cargo['regolith'] = reg;
      cargo['meteoric_iron'] = iron;
      cargo['helium3'] = he3;
    } else if (planet.planetKey == 'mars') {
      final int reg = (totalKg * 0.25).round();
      final int iron = (totalKg * 0.45).round();
      final int plat = (totalKg * 0.20).round();
      final int li = math.max(1, totalKg - reg - iron - plat);
      cargo['regolith'] = reg;
      cargo['meteoric_iron'] = iron;
      cargo['platinum'] = plat;
      cargo['space_lithium'] = li;
    } else if (planet.planetKey == 'asteroid_belt') {
      final int iron = (totalKg * 0.20).round();
      final int plat = (totalKg * 0.40).round();
      final int he3 = (totalKg * 0.20).round();
      final int li = math.max(1, totalKg - iron - plat - he3);
      cargo['meteoric_iron'] = iron;
      cargo['platinum'] = plat;
      cargo['helium3'] = he3;
      cargo['space_lithium'] = li;
    } else {
      final int plat = (totalKg * 0.25).round();
      final int he3 = (totalKg * 0.40).round();
      final int li = math.max(1, totalKg - plat - he3);
      cargo['platinum'] = plat;
      cargo['helium3'] = he3;
      cargo['space_lithium'] = li;
    }
    final int dm = planet.hasDarkMatter
        ? math.max(
            1,
            ((payloadKg / 1000.0) * (100 + math.max(0, yieldBonusPct)) / 100.0)
                .round(),
          )
        : 0;
    return (cargo: cargo, darkMatter: dm);
  }
}

int _asInt(Object? raw, {int fallback = 0}) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw) ?? fallback;
  return fallback;
}

DateTime? _asDateTime(Object? raw) {
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw)?.toUtc();
  }
  return null;
}
