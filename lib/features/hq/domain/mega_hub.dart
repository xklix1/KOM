import 'dart:math' as math;

import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';

/// Centralized server-backed config for the 3 Imperial Mega Hubs
/// (`farm`, `airport`, `space_station`). Matches `public.mega_hub_configs`.
class MegaHubConfig {
  const MegaHubConfig({
    required this.buildingKey,
    required this.hubCode,
    required this.hubNameAr,
    required this.hubNameEn,
    required this.missionNameAr,
    required this.missionNameEn,
    required this.track1NameAr,
    required this.track1NameEn,
    required this.track2NameAr,
    required this.track2NameEn,
    required this.track3NameAr,
    required this.track3NameEn,
    required this.maxTrackLevel,
    required this.track1BaseCostCash,
    required this.track2BaseCostCash,
    required this.track3BaseCostCash,
    required this.trackCostGrowth,
    required this.baseMissionCostCash,
    required this.baseMissionDurationSeconds,
    required this.track3SpeedBpsPerLevel,
    required this.baseCashReward,
    required this.track1CashBonus,
    required this.track2CashBonus,
    required this.track3CashBonus,
    required this.baseBullionReward,
    required this.baseDarkMatterReward,
    required this.farmSupplySynergySeconds,
    this.enabled = true,
  });

  final String buildingKey;
  final String hubCode;
  final String hubNameAr;
  final String hubNameEn;
  final String missionNameAr;
  final String missionNameEn;
  final String track1NameAr;
  final String track1NameEn;
  final String track2NameAr;
  final String track2NameEn;
  final String track3NameAr;
  final String track3NameEn;
  final int maxTrackLevel;
  final int track1BaseCostCash;
  final int track2BaseCostCash;
  final int track3BaseCostCash;
  final double trackCostGrowth;
  final int baseMissionCostCash;
  final int baseMissionDurationSeconds;
  final int track3SpeedBpsPerLevel;
  final int baseCashReward;
  final int track1CashBonus;
  final int track2CashBonus;
  final int track3CashBonus;
  final int baseBullionReward;
  final int baseDarkMatterReward;
  final int farmSupplySynergySeconds;
  final bool enabled;

  String trackTitle(int trackIndex, {required bool isArabic}) {
    switch (trackIndex) {
      case 1:
        return isArabic ? track1NameAr : track1NameEn;
      case 2:
        return isArabic ? track2NameAr : track2NameEn;
      default:
        return isArabic ? track3NameAr : track3NameEn;
    }
  }

  int trackBaseCost(int trackIndex) {
    switch (trackIndex) {
      case 1:
        return track1BaseCostCash;
      case 2:
        return track2BaseCostCash;
      default:
        return track3BaseCostCash;
    }
  }

  factory MegaHubConfig.fromJson(Map<Object?, Object?> raw) {
    return MegaHubConfig(
      buildingKey: (raw['building_key'] ?? '').toString().trim().toLowerCase(),
      hubCode: (raw['hub_code'] ?? '').toString().trim().toLowerCase(),
      hubNameAr: (raw['hub_name_ar'] ?? '').toString(),
      hubNameEn: (raw['hub_name_en'] ?? '').toString(),
      missionNameAr: (raw['mission_name_ar'] ?? '').toString(),
      missionNameEn: (raw['mission_name_en'] ?? '').toString(),
      track1NameAr: (raw['track1_name_ar'] ?? '').toString(),
      track1NameEn: (raw['track1_name_en'] ?? '').toString(),
      track2NameAr: (raw['track2_name_ar'] ?? '').toString(),
      track2NameEn: (raw['track2_name_en'] ?? '').toString(),
      track3NameAr: (raw['track3_name_ar'] ?? '').toString(),
      track3NameEn: (raw['track3_name_en'] ?? '').toString(),
      maxTrackLevel: _readInt(raw['max_track_level']) ?? 10,
      track1BaseCostCash: _readInt(raw['track1_base_cost_cash']) ?? 2500,
      track2BaseCostCash: _readInt(raw['track2_base_cost_cash']) ?? 4200,
      track3BaseCostCash: _readInt(raw['track3_base_cost_cash']) ?? 6500,
      trackCostGrowth: _readDouble(raw['track_cost_growth']) ?? 1.40,
      baseMissionCostCash: _readInt(raw['base_mission_cost_cash']) ?? 1200,
      baseMissionDurationSeconds:
          _readInt(raw['base_mission_duration_seconds']) ?? 3600,
      track3SpeedBpsPerLevel:
          _readInt(raw['track3_speed_bps_per_level']) ?? 1500,
      baseCashReward: _readInt(raw['base_cash_reward']) ?? 3500,
      track1CashBonus: _readInt(raw['track1_cash_bonus']) ?? 0,
      track2CashBonus: _readInt(raw['track2_cash_bonus']) ?? 0,
      track3CashBonus: _readInt(raw['track3_cash_bonus']) ?? 0,
      baseBullionReward: _readInt(raw['base_bullion_reward']) ?? 0,
      baseDarkMatterReward: _readInt(raw['base_dark_matter_reward']) ?? 0,
      farmSupplySynergySeconds:
          _readInt(raw['farm_supply_synergy_seconds']) ?? 0,
      enabled: _readBool(raw['enabled']) ?? true,
    );
  }
}

final class MegaHubCatalog {
  const MegaHubCatalog._();

  static const List<MegaHubConfig> defaults = <MegaHubConfig>[
    MegaHubConfig(
      buildingKey: 'farm',
      hubCode: 'imperial_farm',
      hubNameAr: 'المزرعة الإمبراطورية',
      hubNameEn: 'Imperial Farm',
      missionNameAr: 'دورة حصاد وتوريد إمبراطورية',
      missionNameEn: 'Imperial Harvest & Supply',
      track1NameAr: 'الأراضي الزراعية وصوامع الغلال',
      track1NameEn: 'Crop Fields & Silos',
      track2NameAr: 'حظائر الثروة الحيوانية والألبان',
      track2NameEn: 'Livestock & Dairy',
      track3NameAr: 'نظام التسميد الصناعي',
      track3NameEn: 'Industrial Fertilization',
      maxTrackLevel: 10,
      track1BaseCostCash: 2500,
      track2BaseCostCash: 4200,
      track3BaseCostCash: 6500,
      trackCostGrowth: 1.40,
      baseMissionCostCash: 1200,
      baseMissionDurationSeconds: 3600,
      track3SpeedBpsPerLevel: 3000,
      baseCashReward: 3500,
      track1CashBonus: 1800,
      track2CashBonus: 2600,
      track3CashBonus: 900,
      baseBullionReward: 0,
      baseDarkMatterReward: 0,
      farmSupplySynergySeconds: 7200,
    ),
    MegaHubConfig(
      buildingKey: 'airport',
      hubCode: 'international_airport',
      hubNameAr: 'المطار الدولي والأسطول الجوي',
      hubNameEn: 'International Airport',
      missionNameAr: 'رحلة شحن وطيران دولي',
      missionNameEn: 'Intercontinental Flight',
      track1NameAr: 'مدرجات الهبوط وصالات VIP',
      track1NameEn: 'Runways & VIP Terminals',
      track2NameAr: 'أسطول الطائرات النفاثة الخاصة',
      track2NameEn: 'Private Jet Fleet',
      track3NameAr: 'أسطول الشحن العابر للقارات',
      track3NameEn: 'Cargo Air Fleet',
      maxTrackLevel: 10,
      track1BaseCostCash: 95000,
      track2BaseCostCash: 145000,
      track3BaseCostCash: 195000,
      trackCostGrowth: 1.40,
      baseMissionCostCash: 32000,
      baseMissionDurationSeconds: 7200,
      track3SpeedBpsPerLevel: 1500,
      baseCashReward: 95000,
      track1CashBonus: 38000,
      track2CashBonus: 52000,
      track3CashBonus: 44000,
      baseBullionReward: 1,
      baseDarkMatterReward: 0,
      farmSupplySynergySeconds: 0,
    ),
    MegaHubConfig(
      buildingKey: 'space_station',
      hubCode: 'orbital_space_station',
      hubNameAr: 'المحطة الفضائية المدارية',
      hubNameEn: 'Orbital Space Station',
      missionNameAr: 'مهمة استخراج المادة المظلمة',
      missionNameEn: 'Dark Matter Extraction',
      track1NameAr: 'منصات إطلاق الصواريخ الثقيلة',
      track1NameEn: 'Heavy Rocket Launchpads',
      track2NameAr: 'مستخلص المادة المظلمة المداري',
      track2NameEn: 'Dark Matter Extractor',
      track3NameAr: 'مستعمرة المريخ ومصفاة الكريستال',
      track3NameEn: 'Mars Colony & Refinery',
      maxTrackLevel: 10,
      track1BaseCostCash: 320000,
      track2BaseCostCash: 480000,
      track3BaseCostCash: 650000,
      trackCostGrowth: 1.40,
      baseMissionCostCash: 110000,
      baseMissionDurationSeconds: 14400,
      track3SpeedBpsPerLevel: 1500,
      baseCashReward: 320000,
      track1CashBonus: 125000,
      track2CashBonus: 90000,
      track3CashBonus: 165000,
      baseBullionReward: 2,
      baseDarkMatterReward: 8,
      farmSupplySynergySeconds: 0,
    ),
  ];

  static final Map<String, MegaHubConfig> defaultsByKey =
      <String, MegaHubConfig>{
    for (final MegaHubConfig cfg in defaults) cfg.buildingKey: cfg,
  };

  static bool isMegaHubBuildingKey(String key) =>
      defaultsByKey.containsKey(key.trim().toLowerCase());
}

class PlayerMegaHub {
  const PlayerMegaHub({
    required this.userId,
    required this.buildingKey,
    this.track1Level = 1,
    this.track2Level = 0,
    this.track3Level = 0,
    this.activeMissionStartedAt,
    this.activeMissionEndsAt,
    this.activeMissionCash = 0,
    this.activeMissionBullion = 0,
    this.activeMissionDarkMatter = 0,
    this.activeMissionSupplyBonusSecs = 0,
    this.missionsCompleted = 0,
  });

  final String userId;
  final String buildingKey;
  final int track1Level;
  final int track2Level;
  final int track3Level;
  final DateTime? activeMissionStartedAt;
  final DateTime? activeMissionEndsAt;
  final int activeMissionCash;
  final int activeMissionBullion;
  final int activeMissionDarkMatter;
  final int activeMissionSupplyBonusSecs;
  final int missionsCompleted;

  int trackLevel(int trackIndex) {
    switch (trackIndex) {
      case 1:
        return track1Level;
      case 2:
        return track2Level;
      default:
        return track3Level;
    }
  }

  bool isMissionActiveAt(DateTime serverNowUtc) {
    final DateTime? endsAt = activeMissionEndsAt;
    if (endsAt == null) {
      return false;
    }
    return endsAt.toUtc().isAfter(serverNowUtc.toUtc());
  }

  bool isMissionReadyAt(DateTime serverNowUtc) {
    final DateTime? endsAt = activeMissionEndsAt;
    if (endsAt == null) {
      return false;
    }
    return !endsAt.toUtc().isAfter(serverNowUtc.toUtc());
  }

  double missionProgressAt(DateTime serverNowUtc) {
    final DateTime? startsAt = activeMissionStartedAt;
    final DateTime? endsAt = activeMissionEndsAt;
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

  PlayerMegaHub copyWith({
    int? track1Level,
    int? track2Level,
    int? track3Level,
    DateTime? activeMissionStartedAt,
    DateTime? activeMissionEndsAt,
    bool clearActiveMission = false,
    int? activeMissionCash,
    int? activeMissionBullion,
    int? activeMissionDarkMatter,
    int? activeMissionSupplyBonusSecs,
    int? missionsCompleted,
  }) {
    return PlayerMegaHub(
      userId: userId,
      buildingKey: buildingKey,
      track1Level: track1Level ?? this.track1Level,
      track2Level: track2Level ?? this.track2Level,
      track3Level: track3Level ?? this.track3Level,
      activeMissionStartedAt: clearActiveMission
          ? null
          : (activeMissionStartedAt ?? this.activeMissionStartedAt),
      activeMissionEndsAt: clearActiveMission
          ? null
          : (activeMissionEndsAt ?? this.activeMissionEndsAt),
      activeMissionCash: clearActiveMission
          ? 0
          : (activeMissionCash ?? this.activeMissionCash),
      activeMissionBullion: clearActiveMission
          ? 0
          : (activeMissionBullion ?? this.activeMissionBullion),
      activeMissionDarkMatter: clearActiveMission
          ? 0
          : (activeMissionDarkMatter ?? this.activeMissionDarkMatter),
      activeMissionSupplyBonusSecs: clearActiveMission
          ? 0
          : (activeMissionSupplyBonusSecs ?? this.activeMissionSupplyBonusSecs),
      missionsCompleted: missionsCompleted ?? this.missionsCompleted,
    );
  }

  factory PlayerMegaHub.fromJson(Map<Object?, Object?> raw) {
    return PlayerMegaHub(
      userId: (raw['user_id'] ?? '').toString().trim(),
      buildingKey: (raw['building_key'] ?? '').toString().trim().toLowerCase(),
      track1Level: _readInt(raw['track1_level']) ?? 1,
      track2Level: _readInt(raw['track2_level']) ?? 0,
      track3Level: _readInt(raw['track3_level']) ?? 0,
      activeMissionStartedAt: _readDateTime(raw['active_mission_started_at']),
      activeMissionEndsAt: _readDateTime(raw['active_mission_ends_at']),
      activeMissionCash: _readInt(raw['active_mission_cash']) ?? 0,
      activeMissionBullion: _readInt(raw['active_mission_bullion']) ?? 0,
      activeMissionDarkMatter: _readInt(raw['active_mission_dark_matter']) ?? 0,
      activeMissionSupplyBonusSecs:
          _readInt(raw['active_mission_supply_bonus_secs']) ?? 0,
      missionsCompleted: _readInt(raw['missions_completed']) ?? 0,
    );
  }
}

class MegaHubMissionQuote {
  const MegaHubMissionQuote({
    required this.totalSpeedBps,
    required this.effectiveDurationSeconds,
    required this.effectiveCostCash,
    required this.rewardCash,
    required this.rewardBullion,
    required this.rewardDarkMatter,
    required this.supplySynergySeconds,
  });

  final int totalSpeedBps;
  final int effectiveDurationSeconds;
  final int effectiveCostCash;
  final int rewardCash;
  final int rewardBullion;
  final int rewardDarkMatter;
  final int supplySynergySeconds;
}

class DarkMatterConvertQuote {
  const DarkMatterConvertQuote({
    required this.canConvert,
    required this.darkMatterConsumed,
    required this.cashGained,
    required this.bullionGained,
    required this.remainingDailyCap,
  });

  final bool canConvert;
  final int darkMatterConsumed;
  final int cashGained;
  final int bullionGained;
  final int remainingDailyCap;
}

/// Deterministic calculator matching SQL `compute_mega_hub_quote` and `convert_dark_matter`.
final class MegaHubCalculator {
  const MegaHubCalculator._();

  static int computeTrackUpgradeCost({
    required MegaHubConfig config,
    required int trackIndex,
    required int currentLevel,
    int gearCostReductionBps = 0,
  }) {
    final int baseCost = config.trackBaseCost(trackIndex);
    final int clampedBps = gearCostReductionBps.clamp(0, 5000);
    final double growth = math.pow(config.trackCostGrowth, currentLevel)
        .toDouble();
    return math.max<int>(
      1,
      (baseCost * growth * (1.0 - clampedBps / 10000.0)).round(),
    );
  }

  static MegaHubMissionQuote computeMissionQuote({
    required MegaHubConfig config,
    required PlayerMegaHub hub,
    required int buildingLevel,
    int synergyBuildingLevel = 0,
    int gearSpeedBonusBps = 0,
    int gearCostReductionBps = 0,
  }) {
    final int level = buildingLevel.clamp(1, 30);
    final int t1 = math.max<int>(0, hub.track1Level);
    final int t2 = math.max<int>(0, hub.track2Level);
    final int t3 = math.max<int>(0, hub.track3Level);
    final int syn = math.max<int>(0, synergyBuildingLevel);

    final int totalSpeedBps = math.max<int>(0, gearSpeedBonusBps) +
        (t3 * config.track3SpeedBpsPerLevel) +
        (syn * 150);

    final int effectiveDuration = math.max<int>(
      60,
      (config.baseMissionDurationSeconds / (1.0 + totalSpeedBps / 10000.0))
          .round(),
    );

    final int clampedCostBps = gearCostReductionBps.clamp(0, 5000);
    final int effectiveCostCash = math.max<int>(
      1,
      (config.baseMissionCostCash * (1.0 - clampedCostBps / 10000.0)).round(),
    );

    final int rewardCash = ((config.baseCashReward +
                (t1 * config.track1CashBonus) +
                (t2 * config.track2CashBonus) +
                (t3 * config.track3CashBonus)) *
            (1.0 + 0.05 * (level - 1)))
        .round();

    final int rewardBullion;
    if (config.buildingKey == 'airport') {
      rewardBullion =
          math.min<int>(12, config.baseBullionReward + ((t2 + t3) ~/ 3));
    } else if (config.buildingKey == 'space_station') {
      rewardBullion =
          math.min<int>(10, config.baseBullionReward + (t3 ~/ 3));
    } else {
      rewardBullion = 0;
    }

    final int rewardDarkMatter = config.buildingKey == 'space_station'
        ? math.min<int>(
            60,
            config.baseDarkMatterReward + (t1 * 2) + (t2 * 4) + (t3 * 2),
          )
        : 0;

    return MegaHubMissionQuote(
      totalSpeedBps: totalSpeedBps,
      effectiveDurationSeconds: effectiveDuration,
      effectiveCostCash: effectiveCostCash,
      rewardCash: rewardCash,
      rewardBullion: rewardBullion,
      rewardDarkMatter: rewardDarkMatter,
      supplySynergySeconds: config.farmSupplySynergySeconds,
    );
  }

  static int remainingDailyDarkMatterCap({
    required PlayerProfile profile,
    required EconomyGlobalConfig globalConfig,
    required DateTime serverNowUtc,
  }) {
    final DateTime utcNow = serverNowUtc.toUtc();
    final DateTime todayUtc =
        DateTime.utc(utcNow.year, utcNow.month, utcNow.day);
    final DateTime? recorded = profile.darkMatterConvertDate?.toUtc();
    final bool sameUtcDay = recorded != null &&
        recorded.year == todayUtc.year &&
        recorded.month == todayUtc.month &&
        recorded.day == todayUtc.day;
    final int usedToday =
        sameUtcDay ? math.max<int>(0, profile.darkMatterConvertedToday) : 0;
    return math.max<int>(0, globalConfig.darkMatterDailyConvertCap - usedToday);
  }

  static DarkMatterConvertQuote computeDarkMatterConvert({
    required PlayerProfile profile,
    required EconomyGlobalConfig globalConfig,
    required DateTime serverNowUtc,
    required int requestedAmount,
    required String target,
  }) {
    final int remainingCap = remainingDailyDarkMatterCap(
      profile: profile,
      globalConfig: globalConfig,
      serverNowUtc: serverNowUtc,
    );
    final String cleanTarget = target.trim().toLowerCase();
    if (requestedAmount <= 0 ||
        (cleanTarget != 'cash' && cleanTarget != 'bullion')) {
      return DarkMatterConvertQuote(
        canConvert: false,
        darkMatterConsumed: 0,
        cashGained: 0,
        bullionGained: 0,
        remainingDailyCap: remainingCap,
      );
    }

    if (cleanTarget == 'bullion') {
      final int unitCost = math.max<int>(1, globalConfig.darkMatterToBullionCost);
      final int bullionGained = requestedAmount ~/ unitCost;
      final int consumed = bullionGained * unitCost;
      final bool ok = bullionGained > 0 &&
          profile.darkMatter >= consumed &&
          consumed <= remainingCap;
      return DarkMatterConvertQuote(
        canConvert: ok,
        darkMatterConsumed: consumed,
        cashGained: 0,
        bullionGained: bullionGained,
        remainingDailyCap: remainingCap,
      );
    }

    final int consumed = requestedAmount;
    final int cashGained =
        consumed * math.max<int>(1, globalConfig.darkMatterToCashRate);
    final bool ok = profile.darkMatter >= consumed && consumed <= remainingCap;
    return DarkMatterConvertQuote(
      canConvert: ok,
      darkMatterConsumed: consumed,
      cashGained: cashGained,
      bullionGained: 0,
      remainingDailyCap: remainingCap,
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
