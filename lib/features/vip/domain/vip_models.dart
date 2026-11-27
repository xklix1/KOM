import 'package:kom/features/boot/domain/boot_models.dart';

class VipTierConfig {
  const VipTierConfig({
    required this.vipLevel,
    required this.requiredPoints,
    required this.buildSpeedBps,
    required this.gatherSpeedBps,
    required this.resourceProdBps,
    required this.freeSpeedupMinutes,
    required this.extraMarchSlots,
    required this.dailyChestCash,
    required this.dailyChestBullion,
    required this.dailyChestSpeedupKey,
    required this.dailyChestSpeedupQty,
  });

  final int vipLevel;
  final int requiredPoints;
  final int buildSpeedBps;
  final int gatherSpeedBps;
  final int resourceProdBps;
  final int freeSpeedupMinutes;
  final int extraMarchSlots;
  final int dailyChestCash;
  final int dailyChestBullion;
  final String dailyChestSpeedupKey;
  final int dailyChestSpeedupQty;

  factory VipTierConfig.fromJson(Map<Object?, Object?> raw) {
    return VipTierConfig(
      vipLevel: (_readInt(raw, const <String>['vip_level']) ?? 1).clamp(1, 15),
      requiredPoints: _readInt(raw, const <String>['required_points']) ?? 0,
      buildSpeedBps: _readInt(raw, const <String>['build_speed_bps']) ?? 0,
      gatherSpeedBps: _readInt(raw, const <String>['gather_speed_bps']) ?? 0,
      resourceProdBps:
          _readInt(raw, const <String>['resource_prod_bps']) ?? 0,
      freeSpeedupMinutes:
          _readInt(raw, const <String>['free_speedup_minutes']) ?? 5,
      extraMarchSlots:
          _readInt(raw, const <String>['extra_march_slots']) ?? 0,
      dailyChestCash: _readInt(raw, const <String>['daily_chest_cash']) ?? 0,
      dailyChestBullion:
          _readInt(raw, const <String>['daily_chest_bullion']) ?? 0,
      dailyChestSpeedupKey:
          _readString(raw, const <String>['daily_chest_speedup_key']) ??
              'speedup_5m',
      dailyChestSpeedupQty:
          _readInt(raw, const <String>['daily_chest_speedup_qty']) ?? 1,
    );
  }
}

class VipOverview {
  const VipOverview({
    required this.profile,
    required this.tiers,
    required this.canClaimDailyLogin,
    required this.canClaimDailyChest,
    this.pointsAwarded,
    this.cashGranted,
    this.bullionGranted,
    this.speedupItemKey,
    this.speedupQty,
  });

  final PlayerProfile profile;
  final List<VipTierConfig> tiers;
  final bool canClaimDailyLogin;
  final bool canClaimDailyChest;
  final int? pointsAwarded;
  final int? cashGranted;
  final int? bullionGranted;
  final String? speedupItemKey;
  final int? speedupQty;
}

class VipState {
  const VipState({
    this.isLoading = false,
    this.isMutating = false,
    this.profile,
    this.tiers = const <VipTierConfig>[],
    this.canClaimDailyLogin = false,
    this.canClaimDailyChest = false,
    this.isOffline = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isMutating;
  final PlayerProfile? profile;
  final List<VipTierConfig> tiers;
  final bool canClaimDailyLogin;
  final bool canClaimDailyChest;
  final bool isOffline;
  final String? errorMessage;
  final String? feedbackMessage;

  int get vipLevel => profile?.vipLevel ?? 1;

  int get vipPoints => profile?.vipPoints ?? 0;

  int get loginStreak => profile?.vipLoginStreak ?? 0;

  VipState copyWith({
    bool? isLoading,
    bool? isMutating,
    PlayerProfile? profile,
    List<VipTierConfig>? tiers,
    bool? canClaimDailyLogin,
    bool? canClaimDailyChest,
    bool? isOffline,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return VipState(
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      profile: profile ?? this.profile,
      tiers: tiers ?? this.tiers,
      canClaimDailyLogin: canClaimDailyLogin ?? this.canClaimDailyLogin,
      canClaimDailyChest: canClaimDailyChest ?? this.canClaimDailyChest,
      isOffline: isOffline ?? this.isOffline,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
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
