import 'dart:math' as math;

import 'package:kom/features/hq/domain/operating_economy.dart';

final class BullionSpeedupCalculator {
  const BullionSpeedupCalculator._();

  static int effectiveFreeFinishSeconds({
    EconomyGlobalConfig config = EconomyGlobalConfig.defaults,
    int vipFreeMinutes = 0,
  }) {
    return math.max(
      config.speedupFreeFinishSeconds,
      math.max(0, vipFreeMinutes) * 60,
    );
  }

  static bool isFreeFinish(
    int remainingSeconds, {
    EconomyGlobalConfig config = EconomyGlobalConfig.defaults,
    int vipFreeMinutes = 0,
  }) {
    return remainingSeconds <=
        effectiveFreeFinishSeconds(
          config: config,
          vipFreeMinutes: vipFreeMinutes,
        );
  }

  static int costForRemainingSeconds(
    int remainingSeconds, {
    EconomyGlobalConfig config = EconomyGlobalConfig.defaults,
    int vipFreeMinutes = 0,
  }) {
    final int secs = math.max(0, remainingSeconds);
    if (secs <= 0 ||
        secs <=
            effectiveFreeFinishSeconds(
              config: config,
              vipFreeMinutes: vipFreeMinutes,
            )) {
      return 0;
    }
    final double minutes = secs / 60.0;
    final double rawCost =
        math.pow(minutes, config.speedupBullionExponent).toDouble() *
            config.speedupBullionScale;
    return math.max(1, rawCost.ceil());
  }

  static int costForDuration(
    Duration remaining, {
    EconomyGlobalConfig config = EconomyGlobalConfig.defaults,
    int vipFreeMinutes = 0,
  }) {
    if (remaining <= Duration.zero) {
      return 0;
    }
    final int ceilSeconds = (remaining.inMilliseconds / 1000.0).ceil();
    return costForRemainingSeconds(
      ceilSeconds,
      config: config,
      vipFreeMinutes: vipFreeMinutes,
    );
  }
}
