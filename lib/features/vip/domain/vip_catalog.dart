import 'package:kom/features/vip/domain/vip_models.dart';

final class VipCatalog {
  const VipCatalog._();

  static const int maxVipLevel = 15;

  static const List<int> supportedBullionPacks = <int>[100, 500, 1000, 5000];

  /// 1-to-1 mirror of SQL `public.vip_tier_configs`.
  static const List<VipTierConfig> defaultTiers = <VipTierConfig>[
    VipTierConfig(
      vipLevel: 1,
      requiredPoints: 0,
      buildSpeedBps: 200,
      gatherSpeedBps: 200,
      resourceProdBps: 300,
      freeSpeedupMinutes: 5,
      extraMarchSlots: 0,
      dailyChestCash: 2000,
      dailyChestBullion: 5,
      dailyChestSpeedupKey: 'speedup_5m',
      dailyChestSpeedupQty: 1,
    ),
    VipTierConfig(
      vipLevel: 2,
      requiredPoints: 200,
      buildSpeedBps: 400,
      gatherSpeedBps: 400,
      resourceProdBps: 500,
      freeSpeedupMinutes: 7,
      extraMarchSlots: 0,
      dailyChestCash: 3500,
      dailyChestBullion: 8,
      dailyChestSpeedupKey: 'speedup_5m',
      dailyChestSpeedupQty: 2,
    ),
    VipTierConfig(
      vipLevel: 3,
      requiredPoints: 600,
      buildSpeedBps: 600,
      gatherSpeedBps: 600,
      resourceProdBps: 700,
      freeSpeedupMinutes: 10,
      extraMarchSlots: 0,
      dailyChestCash: 5500,
      dailyChestBullion: 10,
      dailyChestSpeedupKey: 'speedup_5m',
      dailyChestSpeedupQty: 2,
    ),
    VipTierConfig(
      vipLevel: 4,
      requiredPoints: 1200,
      buildSpeedBps: 800,
      gatherSpeedBps: 800,
      resourceProdBps: 900,
      freeSpeedupMinutes: 12,
      extraMarchSlots: 0,
      dailyChestCash: 8000,
      dailyChestBullion: 12,
      dailyChestSpeedupKey: 'speedup_15m',
      dailyChestSpeedupQty: 1,
    ),
    VipTierConfig(
      vipLevel: 5,
      requiredPoints: 2200,
      buildSpeedBps: 1000,
      gatherSpeedBps: 1000,
      resourceProdBps: 1100,
      freeSpeedupMinutes: 15,
      extraMarchSlots: 0,
      dailyChestCash: 12000,
      dailyChestBullion: 15,
      dailyChestSpeedupKey: 'speedup_15m',
      dailyChestSpeedupQty: 2,
    ),
    VipTierConfig(
      vipLevel: 6,
      requiredPoints: 3800,
      buildSpeedBps: 1200,
      gatherSpeedBps: 1200,
      resourceProdBps: 1300,
      freeSpeedupMinutes: 18,
      extraMarchSlots: 1,
      dailyChestCash: 18000,
      dailyChestBullion: 18,
      dailyChestSpeedupKey: 'speedup_15m',
      dailyChestSpeedupQty: 2,
    ),
    VipTierConfig(
      vipLevel: 7,
      requiredPoints: 6500,
      buildSpeedBps: 1400,
      gatherSpeedBps: 1400,
      resourceProdBps: 1500,
      freeSpeedupMinutes: 20,
      extraMarchSlots: 1,
      dailyChestCash: 25000,
      dailyChestBullion: 22,
      dailyChestSpeedupKey: 'speedup_15m',
      dailyChestSpeedupQty: 3,
    ),
    VipTierConfig(
      vipLevel: 8,
      requiredPoints: 11000,
      buildSpeedBps: 1500,
      gatherSpeedBps: 1500,
      resourceProdBps: 1700,
      freeSpeedupMinutes: 24,
      extraMarchSlots: 1,
      dailyChestCash: 35000,
      dailyChestBullion: 26,
      dailyChestSpeedupKey: 'speedup_60m',
      dailyChestSpeedupQty: 1,
    ),
    VipTierConfig(
      vipLevel: 9,
      requiredPoints: 18000,
      buildSpeedBps: 1700,
      gatherSpeedBps: 1700,
      resourceProdBps: 1900,
      freeSpeedupMinutes: 28,
      extraMarchSlots: 1,
      dailyChestCash: 50000,
      dailyChestBullion: 32,
      dailyChestSpeedupKey: 'speedup_60m',
      dailyChestSpeedupQty: 1,
    ),
    VipTierConfig(
      vipLevel: 10,
      requiredPoints: 30000,
      buildSpeedBps: 1800,
      gatherSpeedBps: 1800,
      resourceProdBps: 2100,
      freeSpeedupMinutes: 32,
      extraMarchSlots: 1,
      dailyChestCash: 70000,
      dailyChestBullion: 40,
      dailyChestSpeedupKey: 'speedup_60m',
      dailyChestSpeedupQty: 2,
    ),
    VipTierConfig(
      vipLevel: 11,
      requiredPoints: 50000,
      buildSpeedBps: 2000,
      gatherSpeedBps: 2000,
      resourceProdBps: 2300,
      freeSpeedupMinutes: 36,
      extraMarchSlots: 1,
      dailyChestCash: 95000,
      dailyChestBullion: 48,
      dailyChestSpeedupKey: 'speedup_60m',
      dailyChestSpeedupQty: 2,
    ),
    VipTierConfig(
      vipLevel: 12,
      requiredPoints: 80000,
      buildSpeedBps: 2100,
      gatherSpeedBps: 2100,
      resourceProdBps: 2500,
      freeSpeedupMinutes: 42,
      extraMarchSlots: 2,
      dailyChestCash: 130000,
      dailyChestBullion: 60,
      dailyChestSpeedupKey: 'speedup_60m',
      dailyChestSpeedupQty: 3,
    ),
    VipTierConfig(
      vipLevel: 13,
      requiredPoints: 120000,
      buildSpeedBps: 2200,
      gatherSpeedBps: 2200,
      resourceProdBps: 2700,
      freeSpeedupMinutes: 48,
      extraMarchSlots: 2,
      dailyChestCash: 175000,
      dailyChestBullion: 75,
      dailyChestSpeedupKey: 'speedup_3h',
      dailyChestSpeedupQty: 1,
    ),
    VipTierConfig(
      vipLevel: 14,
      requiredPoints: 180000,
      buildSpeedBps: 2400,
      gatherSpeedBps: 2400,
      resourceProdBps: 2800,
      freeSpeedupMinutes: 54,
      extraMarchSlots: 2,
      dailyChestCash: 240000,
      dailyChestBullion: 90,
      dailyChestSpeedupKey: 'speedup_3h',
      dailyChestSpeedupQty: 1,
    ),
    VipTierConfig(
      vipLevel: 15,
      requiredPoints: 250000,
      buildSpeedBps: 2500,
      gatherSpeedBps: 2500,
      resourceProdBps: 3000,
      freeSpeedupMinutes: 60,
      extraMarchSlots: 2,
      dailyChestCash: 350000,
      dailyChestBullion: 120,
      dailyChestSpeedupKey: 'speedup_3h',
      dailyChestSpeedupQty: 2,
    ),
  ];

  static VipTierConfig tierFor(
    int level, {
    List<VipTierConfig> tiers = defaultTiers,
  }) {
    final List<VipTierConfig> source = tiers.isEmpty ? defaultTiers : tiers;
    final int clamped = level.clamp(1, maxVipLevel);
    for (final VipTierConfig t in source) {
      if (t.vipLevel == clamped) {
        return t;
      }
    }
    return source.first;
  }

  static VipTierConfig? nextTierFor(
    int level, {
    List<VipTierConfig> tiers = defaultTiers,
  }) {
    final int clamped = level.clamp(1, maxVipLevel);
    if (clamped >= maxVipLevel) {
      return null;
    }
    return tierFor(clamped + 1, tiers: tiers);
  }

  static int levelForPoints(
    int points, {
    List<VipTierConfig> tiers = defaultTiers,
  }) {
    final List<VipTierConfig> source = tiers.isEmpty ? defaultTiers : tiers;
    int best = 1;
    for (final VipTierConfig t in source) {
      if (points >= t.requiredPoints && t.vipLevel > best) {
        best = t.vipLevel;
      }
    }
    return best.clamp(1, maxVipLevel);
  }

  static int dailyLoginPointsForStreak(int nextStreak) {
    final int step = (nextStreak - 1).clamp(0, 6);
    return 100 + (step * 50);
  }
}
