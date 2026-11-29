import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/features/gear/domain/player_name_models.dart';

enum BootStage {
  idle,
  gatekeeper,
  authAndSanctions,
  configSync,
  timeAndProfile,
  realtimeAndPreload,
  ready,
}

enum BootGateStatus {
  loading,
  authRequired,
  configurationMissing,
  networkError,
  maintenance,
  forceUpdate,
  softUpdate,
  banned,
  ready,
}

class SystemSettings {
  const SystemSettings({
    required this.isMaintenance,
    required this.whitelistedDevices,
    required this.androidMinVersion,
    required this.androidLatestVersion,
    required this.iosMinVersion,
    required this.iosLatestVersion,
    required this.activeConfigVersion,
    this.maintenanceMessage,
    this.maintenanceEndsAt,
    this.androidStoreUrl,
    this.iosStoreUrl,
  });

  final bool isMaintenance;
  final String? maintenanceMessage;
  final DateTime? maintenanceEndsAt;
  final List<String> whitelistedDevices;
  final String androidMinVersion;
  final String androidLatestVersion;
  final String? androidStoreUrl;
  final String iosMinVersion;
  final String iosLatestVersion;
  final String? iosStoreUrl;
  final String activeConfigVersion;

  bool isDeviceWhitelisted(String deviceId) {
    final String normalized = deviceId.trim().toLowerCase();
    if (normalized.isEmpty) {
      return false;
    }
    for (final String entry in whitelistedDevices) {
      if (entry.trim().toLowerCase() == normalized) {
        return true;
      }
    }
    return false;
  }

  factory SystemSettings.fromJson(Map<Object?, Object?> raw) {
    final String androidMin = _readString(
          raw,
          const <String>[
            'android_min_version',
            'min_supported_android',
            'android_min_supported',
          ],
        ) ??
        '1.0.0';
    final String androidLatest = _readString(
          raw,
          const <String>[
            'android_latest_version',
            'latest_android',
            'android_latest',
          ],
        ) ??
        androidMin;

    final String iosMin = _readString(
          raw,
          const <String>[
            'ios_min_version',
            'min_supported_ios',
            'ios_min_supported',
          ],
        ) ??
        '1.0.0';
    final String iosLatest = _readString(
          raw,
          const <String>[
            'ios_latest_version',
            'latest_ios',
            'ios_latest',
          ],
        ) ??
        iosMin;

    return SystemSettings(
      isMaintenance: _readBool(
            raw,
            const <String>['is_maintenance', 'maintenance_mode'],
          ) ??
          false,
      maintenanceMessage: _readString(
        raw,
        const <String>['maintenance_message', 'maintenance_reason'],
      ),
      maintenanceEndsAt: _readDateTime(
        raw,
        const <String>[
          'maintenance_ends_at',
          'maintenance_end_at',
          'maintenance_until',
        ],
      ),
      whitelistedDevices: _readStringList(
        raw,
        const <String>['whitelisted_devices', 'admin_whitelist'],
      ),
      androidMinVersion: androidMin,
      androidLatestVersion: androidLatest,
      androidStoreUrl: _readString(
        raw,
        const <String>['android_store_url', 'android_update_url'],
      ),
      iosMinVersion: iosMin,
      iosLatestVersion: iosLatest,
      iosStoreUrl: _readString(
        raw,
        const <String>['ios_store_url', 'ios_update_url'],
      ),
      activeConfigVersion: _readString(
            raw,
            const <String>['active_config_version', 'config_version'],
          ) ??
          '1.0.0',
    );
  }
}

class PlayerSanction {
  const PlayerSanction({
    required this.id,
    required this.sanctionType,
    required this.reason,
    required this.isActive,
    this.userId,
    this.deviceId,
    this.expiresAt,
  });

  final String id;
  final String? userId;
  final String? deviceId;
  final String sanctionType;
  final String reason;
  final bool isActive;
  final DateTime? expiresAt;

  bool isBlockingAt(DateTime serverNowUtc) {
    if (!isActive) {
      return false;
    }
    final String normalizedType = sanctionType.trim().toLowerCase();
    if (normalizedType == 'mute' || normalizedType == 'transfer_freeze') {
      return false;
    }
    final DateTime? expiry = expiresAt;
    if (expiry == null) {
      return true;
    }
    return expiry.toUtc().isAfter(serverNowUtc.toUtc());
  }

  factory PlayerSanction.fromJson(Map<Object?, Object?> raw) {
    final bool? activeFlag = _readBool(
      raw,
      const <String>['is_active', 'active'],
    );
    final DateTime? revokedAt = _readDateTime(
      raw,
      const <String>['revoked_at', 'lifted_at'],
    );

    return PlayerSanction(
      id: _readString(raw, const <String>['id']) ?? '',
      userId: _readString(raw, const <String>['user_id', 'player_id']),
      deviceId: _readString(raw, const <String>['device_id']),
      sanctionType: _readString(
            raw,
            const <String>['sanction_type', 'type', 'kind'],
          ) ??
          'ban',
      reason: _readString(
            raw,
            const <String>['reason', 'ban_reason', 'message'],
          ) ??
          'مخالفة شروط الاستخدام وسياسة اللعب العادل.',
      isActive: (activeFlag ?? true) && revokedAt == null,
      expiresAt: _readDateTime(
        raw,
        const <String>['expires_at', 'ends_at', 'until'],
      ),
    );
  }
}

class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.accountCode,
    required this.displayName,
    required this.hqLevel,
    required this.cash,
    required this.bullion,
    required this.powerScore,
    this.food = 0,
    this.iron = 0,
    this.oil = 0,
    this.avatarId = 'exec_gold',
    this.titleKey = 'founder',
    this.frameKey = 'bronze_edge',
    this.darkMatter = 0,
    this.darkMatterConvertedToday = 0,
    this.darkMatterConvertDate,
    this.allianceId,
    this.nameChosenAt,
    this.nameChangeCount = 0,
    this.createdAt,
    this.vipLevel = 1,
    this.vipPoints = 0,
    this.vipLoginStreak = 0,
    this.vipLastDailyClaimDate,
    this.vipLastChestClaimDate,
    this.commanderLevel = 1,
    this.commanderXp = 0,
    this.stamina = 120,
    this.staminaMax = 120,
    this.staminaUpdatedAt,
    this.maxRebelLevelDefeated = 0,
    this.shieldEndsAt,
    this.antiSpyEndsAt,
    this.attackBoostBps = 0,
    this.attackBoostEndsAt,
    this.defenseBoostBps = 0,
    this.defenseBoostEndsAt,
    this.activeGearLoadout = 'dev',
  });

  final String id;
  final String accountCode;
  final String displayName;
  final int hqLevel;
  final int cash;
  final int bullion;
  final int powerScore;
  final int food;
  final int iron;
  final int oil;
  final String avatarId;
  final String titleKey;
  final String frameKey;
  final int darkMatter;
  final int darkMatterConvertedToday;
  final DateTime? darkMatterConvertDate;
  final String? allianceId;
  final DateTime? nameChosenAt;
  final int nameChangeCount;
  final DateTime? createdAt;
  final int vipLevel;
  final int vipPoints;
  final int vipLoginStreak;
  final DateTime? vipLastDailyClaimDate;
  final DateTime? vipLastChestClaimDate;
  final int commanderLevel;
  final int commanderXp;
  final int stamina;
  final int staminaMax;
  final DateTime? staminaUpdatedAt;
  final int maxRebelLevelDefeated;
  final DateTime? shieldEndsAt;
  final DateTime? antiSpyEndsAt;
  final int attackBoostBps;
  final DateTime? attackBoostEndsAt;
  final int defenseBoostBps;
  final DateTime? defenseBoostEndsAt;
  final String activeGearLoadout;

  bool isAntiSpyActiveAt(DateTime serverNowUtc) {
    final DateTime? ends = antiSpyEndsAt;
    return ends != null && ends.toUtc().isAfter(serverNowUtc.toUtc());
  }

  Duration antiSpyRemainingAt(DateTime serverNowUtc) {
    final DateTime? ends = antiSpyEndsAt;
    if (ends == null) {
      return Duration.zero;
    }
    final Duration diff = ends.toUtc().difference(serverNowUtc.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  int effectiveAttackBoostBpsAt(DateTime serverNowUtc) {
    final DateTime? ends = attackBoostEndsAt;
    if (ends == null || !ends.toUtc().isAfter(serverNowUtc.toUtc())) {
      return 0;
    }
    return attackBoostBps;
  }

  Duration attackBoostRemainingAt(DateTime serverNowUtc) {
    final DateTime? ends = attackBoostEndsAt;
    if (ends == null) {
      return Duration.zero;
    }
    final Duration diff = ends.toUtc().difference(serverNowUtc.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  int effectiveDefenseBoostBpsAt(DateTime serverNowUtc) {
    final DateTime? ends = defenseBoostEndsAt;
    if (ends == null || !ends.toUtc().isAfter(serverNowUtc.toUtc())) {
      return 0;
    }
    return defenseBoostBps;
  }

  Duration defenseBoostRemainingAt(DateTime serverNowUtc) {
    final DateTime? ends = defenseBoostEndsAt;
    if (ends == null) {
      return Duration.zero;
    }
    final Duration diff = ends.toUtc().difference(serverNowUtc.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  int effectiveStaminaAt(DateTime serverNowUtc) {
    if (stamina >= staminaMax) {
      return stamina;
    }
    final DateTime? updated = staminaUpdatedAt;
    if (updated == null) {
      return stamina.clamp(0, staminaMax);
    }
    final int elapsedSecs =
        serverNowUtc.toUtc().difference(updated.toUtc()).inSeconds;
    if (elapsedSecs <= 0) {
      return stamina.clamp(0, staminaMax);
    }
    final int gained = elapsedSecs ~/ 300;
    return (stamina + gained).clamp(0, staminaMax);
  }

  Duration? nextStaminaRegenIn(DateTime serverNowUtc) {
    final int eff = effectiveStaminaAt(serverNowUtc);
    if (eff >= staminaMax) {
      return null;
    }
    final DateTime? updated = staminaUpdatedAt;
    if (updated == null) {
      return const Duration(minutes: 5);
    }
    final int elapsedSecs =
        serverNowUtc.toUtc().difference(updated.toUtc()).inSeconds;
    if (elapsedSecs <= 0) {
      return const Duration(minutes: 5);
    }
    final int rem = 300 - (elapsedSecs % 300);
    return Duration(seconds: rem);
  }

  int get maxUnlockedRebelLevel => (maxRebelLevelDefeated + 1).clamp(1, 30);

  ResourceBundle get resources => ResourceBundle(
        cash: cash,
        food: food,
        iron: iron,
        oil: oil,
      );

  bool get needsInitialNameSelection =>
      nameChosenAt == null &&
      PlayerNameValidator.isDefaultOrEmptyName(displayName);

  int get nextNameChangeBullionCost =>
      needsInitialNameSelection ? 0 : PlayerNameValidator.renameBullionCost;

  bool isDailyVipLoginAvailableAt(DateTime serverNowUtc) {
    final DateTime? last = vipLastDailyClaimDate;
    if (last == null) {
      return true;
    }
    final DateTime today = DateTime.utc(
      serverNowUtc.toUtc().year,
      serverNowUtc.toUtc().month,
      serverNowUtc.toUtc().day,
    );
    final DateTime lastDay = DateTime.utc(last.year, last.month, last.day);
    return lastDay.isBefore(today);
  }

  bool isDailyVipChestAvailableAt(DateTime serverNowUtc) {
    final DateTime? last = vipLastChestClaimDate;
    if (last == null) {
      return true;
    }
    final DateTime today = DateTime.utc(
      serverNowUtc.toUtc().year,
      serverNowUtc.toUtc().month,
      serverNowUtc.toUtc().day,
    );
    final DateTime lastDay = DateTime.utc(last.year, last.month, last.day);
    return lastDay.isBefore(today);
  }

  PlayerProfile copyWith({
    String? id,
    String? accountCode,
    String? displayName,
    int? hqLevel,
    int? cash,
    int? bullion,
    int? powerScore,
    int? food,
    int? iron,
    int? oil,
    String? avatarId,
    String? titleKey,
    String? frameKey,
    int? darkMatter,
    int? darkMatterConvertedToday,
    DateTime? darkMatterConvertDate,
    String? allianceId,
    bool clearAllianceId = false,
    DateTime? nameChosenAt,
    bool clearNameChosenAt = false,
    int? nameChangeCount,
    DateTime? createdAt,
    int? vipLevel,
    int? vipPoints,
    int? vipLoginStreak,
    DateTime? vipLastDailyClaimDate,
    DateTime? vipLastChestClaimDate,
    int? commanderLevel,
    int? commanderXp,
    int? stamina,
    int? staminaMax,
    DateTime? staminaUpdatedAt,
    int? maxRebelLevelDefeated,
    DateTime? shieldEndsAt,
    DateTime? antiSpyEndsAt,
    int? attackBoostBps,
    DateTime? attackBoostEndsAt,
    int? defenseBoostBps,
    DateTime? defenseBoostEndsAt,
    String? activeGearLoadout,
  }) {
    return PlayerProfile(
      id: id ?? this.id,
      accountCode: accountCode ?? this.accountCode,
      displayName: displayName ?? this.displayName,
      hqLevel: hqLevel ?? this.hqLevel,
      cash: cash ?? this.cash,
      bullion: bullion ?? this.bullion,
      powerScore: powerScore ?? this.powerScore,
      food: food ?? this.food,
      iron: iron ?? this.iron,
      oil: oil ?? this.oil,
      avatarId: avatarId ?? this.avatarId,
      titleKey: titleKey ?? this.titleKey,
      frameKey: frameKey ?? this.frameKey,
      darkMatter: darkMatter ?? this.darkMatter,
      darkMatterConvertedToday:
          darkMatterConvertedToday ?? this.darkMatterConvertedToday,
      darkMatterConvertDate:
          darkMatterConvertDate ?? this.darkMatterConvertDate,
      allianceId: clearAllianceId ? null : (allianceId ?? this.allianceId),
      nameChosenAt:
          clearNameChosenAt ? null : (nameChosenAt ?? this.nameChosenAt),
      nameChangeCount: nameChangeCount ?? this.nameChangeCount,
      createdAt: createdAt ?? this.createdAt,
      vipLevel: vipLevel ?? this.vipLevel,
      vipPoints: vipPoints ?? this.vipPoints,
      vipLoginStreak: vipLoginStreak ?? this.vipLoginStreak,
      vipLastDailyClaimDate:
          vipLastDailyClaimDate ?? this.vipLastDailyClaimDate,
      vipLastChestClaimDate:
          vipLastChestClaimDate ?? this.vipLastChestClaimDate,
      commanderLevel: commanderLevel ?? this.commanderLevel,
      commanderXp: commanderXp ?? this.commanderXp,
      stamina: stamina ?? this.stamina,
      staminaMax: staminaMax ?? this.staminaMax,
      staminaUpdatedAt: staminaUpdatedAt ?? this.staminaUpdatedAt,
      maxRebelLevelDefeated:
          maxRebelLevelDefeated ?? this.maxRebelLevelDefeated,
      shieldEndsAt: shieldEndsAt ?? this.shieldEndsAt,
      antiSpyEndsAt: antiSpyEndsAt ?? this.antiSpyEndsAt,
      attackBoostBps: attackBoostBps ?? this.attackBoostBps,
      attackBoostEndsAt: attackBoostEndsAt ?? this.attackBoostEndsAt,
      defenseBoostBps: defenseBoostBps ?? this.defenseBoostBps,
      defenseBoostEndsAt: defenseBoostEndsAt ?? this.defenseBoostEndsAt,
      activeGearLoadout: activeGearLoadout ?? this.activeGearLoadout,
    );
  }

  factory PlayerProfile.fromJson(Map<Object?, Object?> raw) {
    final String id = _readString(raw, const <String>['id', 'user_id']) ?? '';
    final String shortId = id.length >= 8 ? id.substring(0, 8) : id;
    final String fallbackCode =
        shortId.isEmpty ? 'KOM-0000' : 'KOM-${shortId.toUpperCase()}';

    return PlayerProfile(
      id: id,
      accountCode: _readString(
            raw,
            const <String>['account_code', 'player_code', 'public_id'],
          ) ??
          fallbackCode,
      displayName: _readString(
            raw,
            const <String>['company_name', 'display_name', 'username'],
          ) ??
          'شركة ناشئة',
      hqLevel: _readInt(raw, const <String>['hq_level']) ?? 1,
      cash: _readInt(raw, const <String>['cash', 'cash_balance']) ?? 0,
      bullion:
          _readInt(raw, const <String>['bullion', 'bullion_balance']) ?? 0,
      powerScore: _readInt(raw, const <String>['power_score', 'power']) ?? 0,
      food: _readInt(raw, const <String>['food']) ?? 0,
      iron: _readInt(raw, const <String>['iron']) ?? 0,
      oil: _readInt(raw, const <String>['oil']) ?? 0,
      avatarId: _readString(raw, const <String>['avatar_id']) ?? 'exec_gold',
      titleKey: _readString(raw, const <String>['title_key']) ?? 'founder',
      frameKey: _readString(raw, const <String>['frame_key']) ?? 'bronze_edge',
      darkMatter: _readInt(raw, const <String>['dark_matter']) ?? 0,
      darkMatterConvertedToday:
          _readInt(raw, const <String>['dark_matter_converted_today']) ?? 0,
      darkMatterConvertDate:
          _readDateTime(raw, const <String>['dark_matter_convert_date']),
      allianceId: _readString(raw, const <String>['alliance_id']),
      nameChosenAt: _readDateTime(raw, const <String>['name_chosen_at']),
      nameChangeCount:
          _readInt(raw, const <String>['name_change_count']) ?? 0,
      createdAt: _readDateTime(raw, const <String>['created_at']),
      vipLevel:
          (_readInt(raw, const <String>['vip_level']) ?? 1).clamp(1, 15),
      vipPoints: _readInt(raw, const <String>['vip_points']) ?? 0,
      vipLoginStreak: _readInt(raw, const <String>['vip_login_streak']) ?? 0,
      vipLastDailyClaimDate:
          _readDateTime(raw, const <String>['vip_last_daily_claim_date']),
      vipLastChestClaimDate:
          _readDateTime(raw, const <String>['vip_last_chest_claim_date']),
      commanderLevel:
          (_readInt(raw, const <String>['commander_level']) ?? 1).clamp(1, 99),
      commanderXp: _readInt(raw, const <String>['commander_xp']) ?? 0,
      stamina: (_readInt(raw, const <String>['stamina']) ?? 120).clamp(0, 999),
      staminaMax:
          (_readInt(raw, const <String>['stamina_max']) ?? 120).clamp(120, 999),
      staminaUpdatedAt:
          _readDateTime(raw, const <String>['stamina_updated_at']),
      maxRebelLevelDefeated:
          (_readInt(raw, const <String>['max_rebel_level_defeated']) ?? 0)
              .clamp(0, 30),
      shieldEndsAt: _readDateTime(raw, const <String>['shield_ends_at']),
      antiSpyEndsAt: _readDateTime(raw, const <String>['anti_spy_ends_at']),
      attackBoostBps: _readInt(raw, const <String>['attack_boost_bps']) ?? 0,
      attackBoostEndsAt:
          _readDateTime(raw, const <String>['attack_boost_ends_at']),
      defenseBoostBps: _readInt(raw, const <String>['defense_boost_bps']) ?? 0,
      defenseBoostEndsAt:
          _readDateTime(raw, const <String>['defense_boost_ends_at']),
      activeGearLoadout:
          _readString(raw, const <String>['active_gear_loadout']) == 'war'
              ? 'war'
              : 'dev',
    );
  }
}

class UpdateGateInfo {
  const UpdateGateInfo({
    required this.isForced,
    required this.isIos,
    required this.currentVersion,
    required this.targetVersion,
    this.storeUrl,
  });

  final bool isForced;
  final bool isIos;
  final String currentVersion;
  final String targetVersion;
  final String? storeUrl;
}

class BanGateInfo {
  const BanGateInfo({
    required this.sanction,
    required this.accountId,
    required this.accountCode,
    required this.deviceId,
  });

  final PlayerSanction sanction;
  final String accountId;
  final String accountCode;
  final String deviceId;
}

class BootState {
  const BootState({
    this.progress = 0.0,
    this.stage = BootStage.idle,
    this.gateStatus = BootGateStatus.loading,
    this.statusMessageAr = 'جارٍ تهيئة النظام...',
    this.statusMessageEn = 'Initializing system...',
    this.isOffline = false,
    this.liveKickTriggered = false,
    this.deviceId,
    this.appVersion,
    this.syncedConfigVersion,
    this.systemSettings,
    this.playerProfile,
    this.updateInfo,
    this.banInfo,
    this.errorDetails,
  });

  final double progress;
  final BootStage stage;
  final BootGateStatus gateStatus;
  final String statusMessageAr;
  final String statusMessageEn;
  final bool isOffline;
  final bool liveKickTriggered;
  final String? deviceId;
  final String? appVersion;
  final String? syncedConfigVersion;
  final SystemSettings? systemSettings;
  final PlayerProfile? playerProfile;
  final UpdateGateInfo? updateInfo;
  final BanGateInfo? banInfo;
  final String? errorDetails;

  int get percent => (progress.clamp(0.0, 1.0) * 100).round();

  BootState copyWith({
    double? progress,
    BootStage? stage,
    BootGateStatus? gateStatus,
    String? statusMessageAr,
    String? statusMessageEn,
    bool? isOffline,
    bool? liveKickTriggered,
    String? deviceId,
    String? appVersion,
    String? syncedConfigVersion,
    SystemSettings? systemSettings,
    PlayerProfile? playerProfile,
    bool clearPlayerProfile = false,
    UpdateGateInfo? updateInfo,
    bool clearUpdateInfo = false,
    BanGateInfo? banInfo,
    bool clearBanInfo = false,
    String? errorDetails,
    bool clearErrorDetails = false,
  }) {
    return BootState(
      progress: progress ?? this.progress,
      stage: stage ?? this.stage,
      gateStatus: gateStatus ?? this.gateStatus,
      statusMessageAr: statusMessageAr ?? this.statusMessageAr,
      statusMessageEn: statusMessageEn ?? this.statusMessageEn,
      isOffline: isOffline ?? this.isOffline,
      liveKickTriggered: liveKickTriggered ?? this.liveKickTriggered,
      deviceId: deviceId ?? this.deviceId,
      appVersion: appVersion ?? this.appVersion,
      syncedConfigVersion: syncedConfigVersion ?? this.syncedConfigVersion,
      systemSettings: systemSettings ?? this.systemSettings,
      playerProfile:
          clearPlayerProfile ? null : (playerProfile ?? this.playerProfile),
      updateInfo: clearUpdateInfo ? null : (updateInfo ?? this.updateInfo),
      banInfo: clearBanInfo ? null : (banInfo ?? this.banInfo),
      errorDetails:
          clearErrorDetails ? null : (errorDetails ?? this.errorDetails),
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

List<String> _readStringList(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is List<Object?>) {
    return value
        .where((Object? e) => e != null)
        .map((Object? e) => e.toString().trim())
        .where((String e) => e.isNotEmpty)
        .toList();
  }
  if (value is String && value.trim().isNotEmpty) {
    return value
        .split(',')
        .map((String e) => e.trim())
        .where((String e) => e.isNotEmpty)
        .toList();
  }
  return const <String>[];
}
