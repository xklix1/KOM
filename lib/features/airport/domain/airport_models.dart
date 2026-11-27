import 'dart:math' as math;

class AirportGlobalConfig {
  const AirportGlobalConfig({
    this.licenseCostCash = 45000,
    this.maxFleetSize = 12,
    this.maxConcurrentFlights = 5,
    this.sellRefundPct = 50,
    this.passiveCapHours = 8,
    this.autopilotMaxHours = 72,
  });

  static const AirportGlobalConfig defaults = AirportGlobalConfig();

  final int licenseCostCash;
  final int maxFleetSize;
  final int maxConcurrentFlights;
  final int sellRefundPct;
  final int passiveCapHours;
  final int autopilotMaxHours;

  factory AirportGlobalConfig.fromJson(Map<Object?, Object?> raw) {
    return AirportGlobalConfig(
      licenseCostCash: _readInt(raw['license_cost_cash']) ?? 45000,
      maxFleetSize: _readInt(raw['max_fleet_size']) ?? 12,
      maxConcurrentFlights: _readInt(raw['max_concurrent_flights']) ?? 5,
      sellRefundPct: _readInt(raw['sell_refund_pct']) ?? 50,
      passiveCapHours: _readInt(raw['passive_cap_hours']) ?? 8,
      autopilotMaxHours: _readInt(raw['autopilot_max_hours']) ?? 72,
    );
  }
}

class AircraftModelConfig {
  const AircraftModelConfig({
    required this.modelKey,
    required this.nameAr,
    required this.nameEn,
    required this.tier,
    required this.capacityLabelAr,
    required this.capacityLabelEn,
    required this.baseFlightSecs,
    required this.baseXp,
    required this.purchaseCash,
    required this.baseRevenueCash,
    required this.baseFuelCash,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String modelKey;
  final String nameAr;
  final String nameEn;
  final int tier;
  final String capacityLabelAr;
  final String capacityLabelEn;
  final int baseFlightSecs;
  final int baseXp;
  final int purchaseCash;
  final int baseRevenueCash;
  final int baseFuelCash;
  final int sortOrder;
  final bool enabled;

  String localizedName({required bool isArabic}) =>
      isArabic ? nameAr : nameEn;

  String localizedCapacity({required bool isArabic}) =>
      isArabic ? capacityLabelAr : capacityLabelEn;

  factory AircraftModelConfig.fromJson(Map<Object?, Object?> raw) {
    return AircraftModelConfig(
      modelKey: (raw['model_key'] ?? '').toString().trim().toLowerCase(),
      nameAr: (raw['name_ar'] ?? '').toString(),
      nameEn: (raw['name_en'] ?? '').toString(),
      tier: (_readInt(raw['tier']) ?? 1).clamp(1, 4),
      capacityLabelAr: (raw['capacity_label_ar'] ?? '').toString(),
      capacityLabelEn: (raw['capacity_label_en'] ?? '').toString(),
      baseFlightSecs: _readInt(raw['base_flight_secs']) ?? 5400,
      baseXp: _readInt(raw['base_xp']) ?? 150,
      purchaseCash: _readInt(raw['purchase_cash']) ?? 25000,
      baseRevenueCash: _readInt(raw['base_revenue_cash']) ?? 14000,
      baseFuelCash: _readInt(raw['base_fuel_cash']) ?? 2500,
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

class AirportDestinationConfig {
  const AirportDestinationConfig({
    required this.destKey,
    required this.nameAr,
    required this.nameEn,
    required this.multiplier,
    required this.minTier,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String destKey;
  final String nameAr;
  final String nameEn;
  final double multiplier;
  final int minTier;
  final int sortOrder;
  final bool enabled;

  String localizedName({required bool isArabic}) =>
      isArabic ? nameAr : nameEn;

  factory AirportDestinationConfig.fromJson(Map<Object?, Object?> raw) {
    return AirportDestinationConfig(
      destKey: (raw['dest_key'] ?? '').toString().trim().toLowerCase(),
      nameAr: (raw['name_ar'] ?? '').toString(),
      nameEn: (raw['name_en'] ?? '').toString(),
      multiplier: _readDouble(raw['multiplier']) ?? 1.0,
      minTier: (_readInt(raw['min_tier']) ?? 1).clamp(1, 4),
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

class AirportManagerConfig {
  const AirportManagerConfig({
    required this.managerKey,
    required this.nameAr,
    required this.nameEn,
    required this.tier,
    required this.isVip,
    required this.costCash,
    required this.costBullion,
    required this.revenueBonusPct,
    required this.opsCostReductionPct,
    required this.xpBonusPct,
    required this.hasAutopilot,
    this.sortOrder = 1,
    this.enabled = true,
  });

  final String managerKey;
  final String nameAr;
  final String nameEn;
  final int tier;
  final bool isVip;
  final int costCash;
  final int costBullion;
  final int revenueBonusPct;
  final int opsCostReductionPct;
  final int xpBonusPct;
  final bool hasAutopilot;
  final int sortOrder;
  final bool enabled;

  String localizedName({required bool isArabic}) =>
      isArabic ? nameAr : nameEn;

  factory AirportManagerConfig.fromJson(Map<Object?, Object?> raw) {
    return AirportManagerConfig(
      managerKey: (raw['manager_key'] ?? '').toString().trim().toLowerCase(),
      nameAr: (raw['name_ar'] ?? '').toString(),
      nameEn: (raw['name_en'] ?? '').toString(),
      tier: (_readInt(raw['tier']) ?? 1).clamp(1, 3),
      isVip: _readBool(raw['is_vip']) ?? false,
      costCash: _readInt(raw['cost_cash']) ?? 0,
      costBullion: _readInt(raw['cost_bullion']) ?? 0,
      revenueBonusPct: _readInt(raw['revenue_bonus_pct']) ?? 0,
      opsCostReductionPct: _readInt(raw['ops_cost_reduction_pct']) ?? 0,
      xpBonusPct: _readInt(raw['xp_bonus_pct']) ?? 0,
      hasAutopilot: _readBool(raw['has_autopilot']) ?? false,
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

final class AirportCatalog {
  const AirportCatalog._();

  static const List<AircraftModelConfig> defaultAircraft =
      <AircraftModelConfig>[
    AircraftModelConfig(
      modelKey: 'cessna_sky_courier',
      nameAr: 'سيسنا سكاي كوريير',
      nameEn: 'Cessna Sky Courier',
      tier: 1,
      capacityLabelAr: '8 ركاب VIP',
      capacityLabelEn: '8 VIP Pax',
      baseFlightSecs: 5400,
      baseXp: 150,
      purchaseCash: 25000,
      baseRevenueCash: 14000,
      baseFuelCash: 2500,
      sortOrder: 1,
    ),
    AircraftModelConfig(
      modelKey: 'airbus_a320neo',
      nameAr: 'إيرباص A320neo',
      nameEn: 'Airbus A320neo',
      tier: 2,
      capacityLabelAr: '180 راكب',
      capacityLabelEn: '180 Pax',
      baseFlightSecs: 10800,
      baseXp: 450,
      purchaseCash: 85000,
      baseRevenueCash: 42000,
      baseFuelCash: 7500,
      sortOrder: 2,
    ),
    AircraftModelConfig(
      modelKey: 'boeing_777_300er',
      nameAr: 'بوينج 777-300ER',
      nameEn: 'Boeing 777-300ER',
      tier: 3,
      capacityLabelAr: '390 راكب',
      capacityLabelEn: '390 Pax',
      baseFlightSecs: 16200,
      baseXp: 1200,
      purchaseCash: 220000,
      baseRevenueCash: 96000,
      baseFuelCash: 17000,
      sortOrder: 3,
    ),
    AircraftModelConfig(
      modelKey: 'gulfstream_g650',
      nameAr: 'جلف ستريم G650 VIP',
      nameEn: 'Gulfstream G650 VIP',
      tier: 4,
      capacityLabelAr: 'كبار التنفيذيين VIP',
      capacityLabelEn: 'VIP Executives',
      baseFlightSecs: 21600,
      baseXp: 1500,
      purchaseCash: 450000,
      baseRevenueCash: 185000,
      baseFuelCash: 32000,
      sortOrder: 4,
    ),
    AircraftModelConfig(
      modelKey: 'airbus_beluga_xl',
      nameAr: 'إيرباص بيلوجا XL شحن',
      nameEn: 'Airbus BelugaXL Cargo',
      tier: 4,
      capacityLabelAr: '50 طن شحن ثقيل',
      capacityLabelEn: '50t Heavy Cargo',
      baseFlightSecs: 27000,
      baseXp: 2200,
      purchaseCash: 680000,
      baseRevenueCash: 275000,
      baseFuelCash: 48000,
      sortOrder: 5,
    ),
    AircraftModelConfig(
      modelKey: 'airbus_a380',
      nameAr: 'إيرباص A380 سوبر جامبو',
      nameEn: 'Airbus A380 Superjumbo',
      tier: 4,
      capacityLabelAr: '615 راكب طابقين',
      capacityLabelEn: '615 Pax Double-Deck',
      baseFlightSecs: 36000,
      baseXp: 4500,
      purchaseCash: 1100000,
      baseRevenueCash: 440000,
      baseFuelCash: 78000,
      sortOrder: 6,
    ),
  ];

  static const List<AirportDestinationConfig> defaultDestinations =
      <AirportDestinationConfig>[
    AirportDestinationConfig(
      destKey: 'riyadh',
      nameAr: 'الرياض',
      nameEn: 'Riyadh',
      multiplier: 1.00,
      minTier: 1,
      sortOrder: 1,
    ),
    AirportDestinationConfig(
      destKey: 'dubai',
      nameAr: 'دبي',
      nameEn: 'Dubai',
      multiplier: 1.25,
      minTier: 1,
      sortOrder: 2,
    ),
    AirportDestinationConfig(
      destKey: 'istanbul',
      nameAr: 'إسطنبول',
      nameEn: 'Istanbul',
      multiplier: 1.50,
      minTier: 2,
      sortOrder: 3,
    ),
    AirportDestinationConfig(
      destKey: 'london',
      nameAr: 'لندن',
      nameEn: 'London',
      multiplier: 2.00,
      minTier: 2,
      sortOrder: 4,
    ),
    AirportDestinationConfig(
      destKey: 'paris',
      nameAr: 'باريس',
      nameEn: 'Paris',
      multiplier: 2.20,
      minTier: 2,
      sortOrder: 5,
    ),
    AirportDestinationConfig(
      destKey: 'new_york',
      nameAr: 'نيويورك',
      nameEn: 'New York',
      multiplier: 3.00,
      minTier: 3,
      sortOrder: 6,
    ),
    AirportDestinationConfig(
      destKey: 'tokyo',
      nameAr: 'طوكيو',
      nameEn: 'Tokyo',
      multiplier: 3.50,
      minTier: 3,
      sortOrder: 7,
    ),
  ];

  static const List<AirportManagerConfig> defaultManagers =
      <AirportManagerConfig>[
    AirportManagerConfig(
      managerKey: 'captain_liam',
      nameAr: 'الكابتن ليام',
      nameEn: 'Captain Liam',
      tier: 1,
      isVip: false,
      costCash: 65000,
      costBullion: 0,
      revenueBonusPct: 5,
      opsCostReductionPct: 0,
      xpBonusPct: 0,
      hasAutopilot: false,
      sortOrder: 1,
    ),
    AirportManagerConfig(
      managerKey: 'captain_alpha',
      nameAr: 'الكابتن ألفا (VIP)',
      nameEn: 'Captain Alpha (VIP)',
      tier: 2,
      isVip: true,
      costCash: 0,
      costBullion: 40,
      revenueBonusPct: 10,
      opsCostReductionPct: 5,
      xpBonusPct: 10,
      hasAutopilot: false,
      sortOrder: 2,
    ),
    AirportManagerConfig(
      managerKey: 'ceo_alexander',
      nameAr: 'المدير التنفيذي ألكسندر (VIP)',
      nameEn: 'CEO Alexander (VIP)',
      tier: 3,
      isVip: true,
      costCash: 0,
      costBullion: 120,
      revenueBonusPct: 15,
      opsCostReductionPct: 10,
      xpBonusPct: 10,
      hasAutopilot: true,
      sortOrder: 3,
    ),
  ];
}

class PlayerAirportState {
  const PlayerAirportState({
    required this.userId,
    this.licenseActive = false,
    this.airportName = 'مطار الإمبراطورية الدولي',
    this.licenseActivatedAt,
    this.runwayLevel = 1,
    this.terminalLevel = 1,
    this.hangarLevel = 1,
    this.dutyFreeLevel = 0,
    this.transitLastCollectedAt,
    this.dutyFreeLastCollectedAt,
    this.activeManagerKey,
    this.unlockedManagers = const <String>[],
    this.autopilotUntil,
    this.aviationXp = 0,
    this.flightsCompleted = 0,
    this.totalFlightRevenueCash = 0,
  });

  final String userId;
  final bool licenseActive;
  final String airportName;
  final DateTime? licenseActivatedAt;
  final int runwayLevel;
  final int terminalLevel;
  final int hangarLevel;
  final int dutyFreeLevel;
  final DateTime? transitLastCollectedAt;
  final DateTime? dutyFreeLastCollectedAt;
  final String? activeManagerKey;
  final List<String> unlockedManagers;
  final DateTime? autopilotUntil;
  final int aviationXp;
  final int flightsCompleted;
  final int totalFlightRevenueCash;

  PlayerAirportState copyWith({
    bool? licenseActive,
    String? airportName,
    DateTime? licenseActivatedAt,
    int? runwayLevel,
    int? terminalLevel,
    int? hangarLevel,
    int? dutyFreeLevel,
    DateTime? transitLastCollectedAt,
    DateTime? dutyFreeLastCollectedAt,
    String? activeManagerKey,
    List<String>? unlockedManagers,
    DateTime? autopilotUntil,
    int? aviationXp,
    int? flightsCompleted,
    int? totalFlightRevenueCash,
  }) {
    return PlayerAirportState(
      userId: userId,
      licenseActive: licenseActive ?? this.licenseActive,
      airportName: airportName ?? this.airportName,
      licenseActivatedAt: licenseActivatedAt ?? this.licenseActivatedAt,
      runwayLevel: runwayLevel ?? this.runwayLevel,
      terminalLevel: terminalLevel ?? this.terminalLevel,
      hangarLevel: hangarLevel ?? this.hangarLevel,
      dutyFreeLevel: dutyFreeLevel ?? this.dutyFreeLevel,
      transitLastCollectedAt:
          transitLastCollectedAt ?? this.transitLastCollectedAt,
      dutyFreeLastCollectedAt:
          dutyFreeLastCollectedAt ?? this.dutyFreeLastCollectedAt,
      activeManagerKey: activeManagerKey ?? this.activeManagerKey,
      unlockedManagers: unlockedManagers ?? this.unlockedManagers,
      autopilotUntil: autopilotUntil ?? this.autopilotUntil,
      aviationXp: aviationXp ?? this.aviationXp,
      flightsCompleted: flightsCompleted ?? this.flightsCompleted,
      totalFlightRevenueCash:
          totalFlightRevenueCash ?? this.totalFlightRevenueCash,
    );
  }

  factory PlayerAirportState.fromJson(Map<Object?, Object?> raw) {
    final List<String> unlocked = <String>[];
    final Object? rawMgrs = raw['unlocked_managers'];
    if (rawMgrs is List<Object?>) {
      for (final Object? item in rawMgrs) {
        final String key = (item ?? '').toString().trim().toLowerCase();
        if (key.isNotEmpty) {
          unlocked.add(key);
        }
      }
    }

    final String? activeMgr =
        raw['active_manager_key']?.toString().trim().toLowerCase();
    return PlayerAirportState(
      userId: (raw['user_id'] ?? '').toString().trim(),
      licenseActive: _readBool(raw['license_active']) ?? false,
      airportName:
          (raw['airport_name'] ?? 'مطار الإمبراطورية الدولي').toString(),
      licenseActivatedAt: _readDateTime(raw['license_activated_at']),
      runwayLevel: (_readInt(raw['runway_level']) ?? 1).clamp(1, 4),
      terminalLevel: (_readInt(raw['terminal_level']) ?? 1).clamp(1, 4),
      hangarLevel: (_readInt(raw['hangar_level']) ?? 1).clamp(1, 4),
      dutyFreeLevel: (_readInt(raw['duty_free_level']) ?? 0).clamp(0, 4),
      transitLastCollectedAt: _readDateTime(raw['transit_last_collected_at']),
      dutyFreeLastCollectedAt:
          _readDateTime(raw['duty_free_last_collected_at']),
      activeManagerKey:
          (activeMgr == null || activeMgr.isEmpty) ? null : activeMgr,
      unlockedManagers: unlocked,
      autopilotUntil: _readDateTime(raw['autopilot_until']),
      aviationXp: _readInt(raw['aviation_xp']) ?? 0,
      flightsCompleted: _readInt(raw['flights_completed']) ?? 0,
      totalFlightRevenueCash:
          _readInt(raw['total_flight_revenue_cash']) ?? 0,
    );
  }
}

class PlayerAircraft {
  const PlayerAircraft({
    required this.id,
    required this.userId,
    required this.modelKey,
    this.isFreeGift = false,
    this.purchasePriceCash = 0,
    this.status = 'idle',
    this.destinationKey,
    this.lastDestinationKey,
    this.flightStartedAt,
    this.flightArrivesAt,
    this.flightRevenueCash = 0,
    this.flightXpReward = 0,
  });

  final String id;
  final String userId;
  final String modelKey;
  final bool isFreeGift;
  final int purchasePriceCash;
  final String status;
  final String? destinationKey;
  final String? lastDestinationKey;
  final DateTime? flightStartedAt;
  final DateTime? flightArrivesAt;
  final int flightRevenueCash;
  final int flightXpReward;

  bool get isIdle => status == 'idle';
  bool get isInFlight => status == 'in_flight';

  bool isReadyAt(DateTime serverNowUtc) {
    final DateTime? end = flightArrivesAt;
    if (!isInFlight || end == null) {
      return false;
    }
    return !end.toUtc().isAfter(serverNowUtc.toUtc());
  }

  double progressAt(DateTime serverNowUtc) {
    final DateTime? start = flightStartedAt;
    final DateTime? end = flightArrivesAt;
    if (!isInFlight || start == null || end == null) {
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

  PlayerAircraft copyWith({
    String? status,
    String? destinationKey,
    bool clearDestination = false,
    String? lastDestinationKey,
    DateTime? flightStartedAt,
    DateTime? flightArrivesAt,
    int? flightRevenueCash,
    int? flightXpReward,
  }) {
    return PlayerAircraft(
      id: id,
      userId: userId,
      modelKey: modelKey,
      isFreeGift: isFreeGift,
      purchasePriceCash: purchasePriceCash,
      status: status ?? this.status,
      destinationKey:
          clearDestination ? null : (destinationKey ?? this.destinationKey),
      lastDestinationKey: lastDestinationKey ?? this.lastDestinationKey,
      flightStartedAt:
          clearDestination ? null : (flightStartedAt ?? this.flightStartedAt),
      flightArrivesAt:
          clearDestination ? null : (flightArrivesAt ?? this.flightArrivesAt),
      flightRevenueCash:
          clearDestination ? 0 : (flightRevenueCash ?? this.flightRevenueCash),
      flightXpReward:
          clearDestination ? 0 : (flightXpReward ?? this.flightXpReward),
    );
  }

  factory PlayerAircraft.fromJson(Map<Object?, Object?> raw) {
    return PlayerAircraft(
      id: (raw['id'] ?? '').toString().trim(),
      userId: (raw['user_id'] ?? '').toString().trim(),
      modelKey: (raw['model_key'] ?? '').toString().trim().toLowerCase(),
      isFreeGift: _readBool(raw['is_free_gift']) ?? false,
      purchasePriceCash: _readInt(raw['purchase_price_cash']) ?? 0,
      status: (raw['status'] ?? 'idle').toString().trim().toLowerCase(),
      destinationKey: raw['destination_key']?.toString().trim().toLowerCase(),
      lastDestinationKey:
          raw['last_destination_key']?.toString().trim().toLowerCase(),
      flightStartedAt: _readDateTime(raw['flight_started_at']),
      flightArrivesAt: _readDateTime(raw['flight_arrives_at']),
      flightRevenueCash: _readInt(raw['flight_revenue_cash']) ?? 0,
      flightXpReward: _readInt(raw['flight_xp_reward']) ?? 0,
    );
  }
}

class FlightQuote {
  const FlightQuote({
    required this.durationSecs,
    required this.fuelCostCash,
    required this.revenueCash,
    required this.xpReward,
  });

  final int durationSecs;
  final int fuelCostCash;
  final int revenueCash;
  final int xpReward;
}

class PassiveIncomeQuote {
  const PassiveIncomeQuote({
    required this.transitCash,
    required this.transitXp,
    required this.transitProgress,
    required this.dutyFreeCash,
    required this.dutyFreeProgress,
  });

  final int transitCash;
  final int transitXp;
  final double transitProgress;
  final int dutyFreeCash;
  final double dutyFreeProgress;

  int get totalCash => transitCash + dutyFreeCash;
}

class AirportMutationResult {
  const AirportMutationResult({
    required this.success,
    this.serverNowUtc,
    this.cashSpent = 0,
    this.collectedCash = 0,
    this.bullionSpent = 0,
    this.xpGained = 0,
    this.autopilotClaimedFlights = 0,
  });

  final bool success;
  final DateTime? serverNowUtc;
  final int cashSpent;
  final int collectedCash;
  final int bullionSpent;
  final int xpGained;
  final int autopilotClaimedFlights;

  factory AirportMutationResult.fromJson(Map<Object?, Object?> raw) {
    return AirportMutationResult(
      success: _readBool(raw['success']) ?? true,
      serverNowUtc: _readDateTime(raw['server_now_utc']),
      cashSpent: _readInt(raw['cash_spent']) ?? 0,
      collectedCash: _readInt(raw['collected_cash']) ?? 0,
      bullionSpent: _readInt(raw['bullion_spent']) ?? 0,
      xpGained: _readInt(raw['xp_gained']) ?? 0,
      autopilotClaimedFlights:
          _readInt(raw['autopilot_claimed_flights']) ?? 0,
    );
  }
}

/// Deterministic calculator matching SQL helpers 1-to-1.
final class AirportCalculator {
  const AirportCalculator._();

  static int terminalBonusPct(int level) {
    switch (level) {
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

  static int hangarReductionPct(int level) {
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

  static int transitHourlyCash(int runwayLevel) {
    switch (runwayLevel) {
      case 1:
        return 6000;
      case 2:
        return 14000;
      case 3:
        return 28000;
      default:
        return 55000;
    }
  }

  static int dutyFreeHourlyCash(int dutyFreeLevel) {
    switch (dutyFreeLevel) {
      case 0:
        return 0;
      case 1:
        return 5000;
      case 2:
        return 15000;
      case 3:
        return 38000;
      default:
        return 85000;
    }
  }

  static int facilityUpgradeCost(String facility, int currentLevel) {
    switch (facility.trim().toLowerCase()) {
      case 'runway':
        return switch (currentLevel) {
          1 => 45000,
          2 => 135000,
          3 => 360000,
          _ => 0,
        };
      case 'terminal':
        return switch (currentLevel) {
          1 => 40000,
          2 => 120000,
          3 => 320000,
          _ => 0,
        };
      case 'hangar':
        return switch (currentLevel) {
          1 => 38000,
          2 => 115000,
          3 => 300000,
          _ => 0,
        };
      case 'duty_free':
        return switch (currentLevel) {
          0 => 35000,
          1 => 95000,
          2 => 240000,
          3 => 580000,
          _ => 0,
        };
      default:
        return 0;
    }
  }

  static int sellRefundCash(
    PlayerAircraft aircraft, {
    AirportGlobalConfig config = AirportGlobalConfig.defaults,
  }) {
    if (aircraft.isFreeGift || aircraft.purchasePriceCash <= 0) {
      return 0;
    }
    return (aircraft.purchasePriceCash * config.sellRefundPct / 100.0).round();
  }

  static FlightQuote computeFlightQuote({
    required AircraftModelConfig model,
    required AirportDestinationConfig destination,
    required PlayerAirportState airport,
    AirportManagerConfig? activeManager,
  }) {
    final int hangarPct = hangarReductionPct(airport.hangarLevel);
    final int terminalPct = terminalBonusPct(airport.terminalLevel);
    final int mgrRevPct = activeManager?.revenueBonusPct ?? 0;
    final int mgrOpsPct = activeManager?.opsCostReductionPct ?? 0;
    final int mgrXpPct = activeManager?.xpBonusPct ?? 0;

    final int dur = math.max<int>(
      60,
      (model.baseFlightSecs * destination.multiplier * ((100 - hangarPct) / 100.0))
          .round(),
    );
    final int fuel = math.max<int>(
      0,
      (model.baseFuelCash *
              destination.multiplier *
              ((100 - hangarPct - mgrOpsPct) / 100.0))
          .round(),
    );
    final int rev = math.max<int>(
      1,
      (model.baseRevenueCash *
              destination.multiplier *
              ((100 + terminalPct + mgrRevPct) / 100.0))
          .round(),
    );
    final int xp = math.max<int>(
      1,
      (model.baseXp * destination.multiplier * ((100 + mgrXpPct) / 100.0))
          .round(),
    );

    return FlightQuote(
      durationSecs: dur,
      fuelCostCash: fuel,
      revenueCash: rev,
      xpReward: xp,
    );
  }

  static PassiveIncomeQuote computePassiveQuote({
    required PlayerAirportState airport,
    required DateTime serverNowUtc,
    AirportGlobalConfig globalConfig = AirportGlobalConfig.defaults,
  }) {
    final double capHours = globalConfig.passiveCapHours.toDouble();
    final DateTime? transitLast = airport.transitLastCollectedAt;
    final double transitElapsed = transitLast == null
        ? 0.0
        : math.max<double>(
            0.0,
            serverNowUtc.toUtc().difference(transitLast.toUtc()).inSeconds /
                3600.0,
          );
    final double transitCapped = math.min<double>(capHours, transitElapsed);
    final int transitCash =
        (transitCapped * transitHourlyCash(airport.runwayLevel)).floor();
    final int transitXp =
        (transitCapped * 40.0 * airport.runwayLevel).floor();

    double dfCapped = 0.0;
    int dfCash = 0;
    if (airport.dutyFreeLevel > 0) {
      final DateTime? dfLast = airport.dutyFreeLastCollectedAt;
      final double dfElapsed = dfLast == null
          ? 0.0
          : math.max<double>(
              0.0,
              serverNowUtc.toUtc().difference(dfLast.toUtc()).inSeconds /
                  3600.0,
            );
      dfCapped = math.min<double>(capHours, dfElapsed);
      dfCash = (dfCapped * dutyFreeHourlyCash(airport.dutyFreeLevel)).floor();
    }

    return PassiveIncomeQuote(
      transitCash: transitCash,
      transitXp: transitXp,
      transitProgress: (transitCapped / capHours).clamp(0.0, 1.0),
      dutyFreeCash: dfCash,
      dutyFreeProgress: (dfCapped / capHours).clamp(0.0, 1.0),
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
