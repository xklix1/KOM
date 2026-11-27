import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';

class ExecutiveGearItem {
  const ExecutiveGearItem({
    required this.id,
    required this.userId,
    required this.slot,
    required this.level,
    required this.rarity,
    this.loadout,
    required this.buildSpeedBonusBps,
    required this.costReductionBps,
    required this.profitBonusBps,
    this.researchSpeedBps = 0,
    this.gatherSpeedBps = 0,
    this.attackBonusBps = 0,
    this.defenseBonusBps = 0,
    this.vitalityBonusBps = 0,
    this.speedBonusBps = 0,
    this.evasionBonusBps = 0,
    required this.powerBonus,
    required this.isEquipped,
    this.socketRedLevel = 0,
    this.socketBlueLevel = 0,
    this.socketGreenLevel = 0,
    this.socketPurpleLevel = 0,
    this.serverNextUpgradeCost,
  });

  final String id;
  final String userId;
  final GearSlot slot;
  final GearLoadout? loadout;
  final int level;
  final GearRarity rarity;
  final int buildSpeedBonusBps;
  final int costReductionBps;
  final int profitBonusBps;
  final int researchSpeedBps;
  final int gatherSpeedBps;
  final int attackBonusBps;
  final int defenseBonusBps;
  final int vitalityBonusBps;
  final int speedBonusBps;
  final int evasionBonusBps;
  final int powerBonus;
  final bool isEquipped;
  final int socketRedLevel;
  final int socketBlueLevel;
  final int socketGreenLevel;
  final int socketPurpleLevel;
  final int? serverNextUpgradeCost;

  GearSlotDefinition get definition => GearCatalog.bySlot(slot);

  GearLoadout get effectiveLoadout => loadout ?? definition.loadout;

  bool get isMaxLevel => level >= GearCatalog.maxGearLevel;

  int get nextLevel => isMaxLevel ? level : level + 1;

  int get effectiveUpgradeCost =>
      serverNextUpgradeCost ??
      GearCatalog.estimateUpgradeCost(definition, level);

  int socketLevelOf(CrystalColor color) {
    switch (color) {
      case CrystalColor.red:
        return socketRedLevel;
      case CrystalColor.blue:
        return socketBlueLevel;
      case CrystalColor.green:
        return socketGreenLevel;
      case CrystalColor.purple:
        return socketPurpleLevel;
    }
  }

  int get socketedCrystalCount =>
      (socketRedLevel > 0 ? 1 : 0) +
      (socketBlueLevel > 0 ? 1 : 0) +
      (socketGreenLevel > 0 ? 1 : 0) +
      (socketPurpleLevel > 0 ? 1 : 0);

  int get socketedCrystalPower =>
      CrystalCatalog.powerBonus(socketRedLevel) +
      CrystalCatalog.powerBonus(socketBlueLevel) +
      CrystalCatalog.powerBonus(socketGreenLevel) +
      CrystalCatalog.powerBonus(socketPurpleLevel);

  int get totalPowerWithCrystals => powerBonus + socketedCrystalPower;

  ExecutiveGearItem copyWith({
    String? id,
    String? userId,
    GearSlot? slot,
    GearLoadout? loadout,
    int? level,
    GearRarity? rarity,
    int? buildSpeedBonusBps,
    int? costReductionBps,
    int? profitBonusBps,
    int? researchSpeedBps,
    int? gatherSpeedBps,
    int? attackBonusBps,
    int? defenseBonusBps,
    int? vitalityBonusBps,
    int? speedBonusBps,
    int? evasionBonusBps,
    int? powerBonus,
    bool? isEquipped,
    int? socketRedLevel,
    int? socketBlueLevel,
    int? socketGreenLevel,
    int? socketPurpleLevel,
    int? serverNextUpgradeCost,
  }) {
    return ExecutiveGearItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      slot: slot ?? this.slot,
      loadout: loadout ?? this.loadout,
      level: level ?? this.level,
      rarity: rarity ?? this.rarity,
      buildSpeedBonusBps: buildSpeedBonusBps ?? this.buildSpeedBonusBps,
      costReductionBps: costReductionBps ?? this.costReductionBps,
      profitBonusBps: profitBonusBps ?? this.profitBonusBps,
      researchSpeedBps: researchSpeedBps ?? this.researchSpeedBps,
      gatherSpeedBps: gatherSpeedBps ?? this.gatherSpeedBps,
      attackBonusBps: attackBonusBps ?? this.attackBonusBps,
      defenseBonusBps: defenseBonusBps ?? this.defenseBonusBps,
      vitalityBonusBps: vitalityBonusBps ?? this.vitalityBonusBps,
      speedBonusBps: speedBonusBps ?? this.speedBonusBps,
      evasionBonusBps: evasionBonusBps ?? this.evasionBonusBps,
      powerBonus: powerBonus ?? this.powerBonus,
      isEquipped: isEquipped ?? this.isEquipped,
      socketRedLevel: socketRedLevel ?? this.socketRedLevel,
      socketBlueLevel: socketBlueLevel ?? this.socketBlueLevel,
      socketGreenLevel: socketGreenLevel ?? this.socketGreenLevel,
      socketPurpleLevel: socketPurpleLevel ?? this.socketPurpleLevel,
      serverNextUpgradeCost:
          serverNextUpgradeCost ?? this.serverNextUpgradeCost,
    );
  }

  factory ExecutiveGearItem.fromDefinition({
    required String userId,
    required GearSlotDefinition def,
    int level = 1,
    bool isEquipped = true,
    int socketRedLevel = 0,
    int socketBlueLevel = 0,
    int socketGreenLevel = 0,
    int socketPurpleLevel = 0,
  }) {
    return ExecutiveGearItem(
      id: 'local-${def.slotKey}',
      userId: userId,
      slot: def.slot,
      loadout: def.loadout,
      level: level,
      rarity: GearCatalog.rarityForLevel(level),
      buildSpeedBonusBps: def.speedBpsAt(level),
      costReductionBps: def.costReductionBpsAt(level),
      profitBonusBps: def.profitBpsAt(level),
      researchSpeedBps: def.researchSpeedBpsAt(level),
      gatherSpeedBps: def.gatherSpeedBpsAt(level),
      attackBonusBps: def.attackBpsAt(level),
      defenseBonusBps: def.defenseBpsAt(level),
      vitalityBonusBps: def.vitalityBpsAt(level),
      speedBonusBps: def.combatSpeedBpsAt(level),
      evasionBonusBps: def.evasionBpsAt(level),
      powerBonus: def.powerAt(level),
      isEquipped: isEquipped,
      socketRedLevel: socketRedLevel,
      socketBlueLevel: socketBlueLevel,
      socketGreenLevel: socketGreenLevel,
      socketPurpleLevel: socketPurpleLevel,
    );
  }

  factory ExecutiveGearItem.fromJson(Map<Object?, Object?> raw) {
    final String slotRaw = _readString(raw, const <String>['slot']) ?? 'watch';
    final GearSlot slot = GearCatalog.slotFromKey(slotRaw);
    final GearSlotDefinition def = GearCatalog.bySlot(slot);
    final int level = (_readInt(raw, const <String>['level']) ?? 1)
        .clamp(1, GearCatalog.maxGearLevel);
    final String? loadoutRaw = _readString(raw, const <String>['loadout_type']);

    return ExecutiveGearItem(
      id: _readString(raw, const <String>['id']) ?? '',
      userId: _readString(raw, const <String>['user_id']) ?? '',
      slot: slot,
      loadout:
          loadoutRaw == null ? def.loadout : GearLoadout.fromKey(loadoutRaw),
      level: level,
      rarity: GearCatalog.rarityFromKey(
        _readString(raw, const <String>['rarity']),
        fallbackLevel: level,
      ),
      buildSpeedBonusBps:
          _readInt(raw, const <String>['build_speed_bonus_bps']) ??
              def.speedBpsAt(level),
      costReductionBps:
          _readInt(raw, const <String>['cost_reduction_bps']) ??
              def.costReductionBpsAt(level),
      profitBonusBps: _readInt(raw, const <String>['profit_bonus_bps']) ??
          def.profitBpsAt(level),
      researchSpeedBps: _readInt(raw, const <String>['research_speed_bps']) ??
          def.researchSpeedBpsAt(level),
      gatherSpeedBps: _readInt(raw, const <String>['gather_speed_bps']) ??
          def.gatherSpeedBpsAt(level),
      attackBonusBps: _readInt(raw, const <String>['attack_bonus_bps']) ??
          def.attackBpsAt(level),
      defenseBonusBps: _readInt(raw, const <String>['defense_bonus_bps']) ??
          def.defenseBpsAt(level),
      vitalityBonusBps: _readInt(raw, const <String>['vitality_bonus_bps']) ??
          def.vitalityBpsAt(level),
      speedBonusBps: _readInt(raw, const <String>['speed_bonus_bps']) ??
          def.combatSpeedBpsAt(level),
      evasionBonusBps: _readInt(raw, const <String>['evasion_bonus_bps']) ??
          def.evasionBpsAt(level),
      powerBonus: _readInt(raw, const <String>['power_bonus']) ??
          def.powerAt(level),
      isEquipped: _readBool(raw, const <String>['is_equipped']) ?? true,
      socketRedLevel:
          (_readInt(raw, const <String>['socket_red_level']) ?? 0).clamp(0, 6),
      socketBlueLevel:
          (_readInt(raw, const <String>['socket_blue_level']) ?? 0).clamp(0, 6),
      socketGreenLevel:
          (_readInt(raw, const <String>['socket_green_level']) ?? 0).clamp(0, 6),
      socketPurpleLevel:
          (_readInt(raw, const <String>['socket_purple_level']) ?? 0).clamp(0, 6),
      serverNextUpgradeCost: _readInt(
        raw,
        const <String>['next_upgrade_cost', 'upgrade_cost_cash'],
      ),
    );
  }
}

class GearBonusSummary {
  const GearBonusSummary({
    this.buildSpeedBonusBps = 0,
    this.costReductionBps = 0,
    this.profitBonusBps = 0,
    this.researchSpeedBps = 0,
    this.gatherSpeedBps = 0,
    this.attackBps = 0,
    this.defenseBps = 0,
    this.vitalityBps = 0,
    this.speedBps = 0,
    this.evasionBps = 0,
    this.totalPowerBonus = 0,
  });

  final int buildSpeedBonusBps;
  final int costReductionBps;
  final int profitBonusBps;
  final int researchSpeedBps;
  final int gatherSpeedBps;
  final int attackBps;
  final int defenseBps;
  final int vitalityBps;
  final int speedBps;
  final int evasionBps;
  final int totalPowerBonus;

  double get buildSpeedBonusPct => buildSpeedBonusBps / 10000.0;

  double get costReductionPct =>
      (costReductionBps.clamp(0, GearCatalog.maxCostReductionBps)) / 10000.0;

  double get profitBonusPct => profitBonusBps / 10000.0;

  bool get hasAnyBonuses =>
      buildSpeedBonusBps > 0 ||
      costReductionBps > 0 ||
      profitBonusBps > 0 ||
      researchSpeedBps > 0 ||
      gatherSpeedBps > 0 ||
      attackBps > 0 ||
      defenseBps > 0 ||
      vitalityBps > 0 ||
      speedBps > 0 ||
      evasionBps > 0;

  static String formatPercentFromBps(int bps) {
    final double pct = bps / 100.0;
    final String fixed = pct.toStringAsFixed(2);
    if (fixed.endsWith('.00')) {
      return '${fixed.substring(0, fixed.length - 3)}%';
    }
    if (fixed.endsWith('0')) {
      return '${fixed.substring(0, fixed.length - 1)}%';
    }
    return '$fixed%';
  }
}

final class GearBonusCalculator {
  const GearBonusCalculator._();

  static GearBonusSummary aggregateEquipped(
    List<ExecutiveGearItem> items, {
    GearLoadout activeLoadout = GearLoadout.dev,
  }) {
    int buildSpeedBps = 0;
    int costBps = 0;
    int profitBps = 0;
    int researchBps = 0;
    int gatherBps = 0;
    int attackBps = 0;
    int defenseBps = 0;
    int vitalityBps = 0;
    int speedBps = 0;
    int evasionBps = 0;
    int power = 0;

    for (final ExecutiveGearItem item in items) {
      if (!item.isEquipped || item.effectiveLoadout != activeLoadout) {
        continue;
      }
      if (activeLoadout == GearLoadout.dev) {
        buildSpeedBps += item.buildSpeedBonusBps;
        costBps += item.costReductionBps;
        profitBps += item.profitBonusBps;
        researchBps += item.researchSpeedBps;
        gatherBps += item.gatherSpeedBps;
      } else {
        attackBps += item.attackBonusBps;
        defenseBps += item.defenseBonusBps;
        vitalityBps += item.vitalityBonusBps;
        speedBps += item.speedBonusBps;
        evasionBps += item.evasionBonusBps;
      }

      // Socketed crystals apply combat buffs on the active equipped set.
      attackBps +=
          CrystalCatalog.bonusBps(CrystalColor.red, item.socketRedLevel);
      defenseBps +=
          CrystalCatalog.bonusBps(CrystalColor.blue, item.socketBlueLevel);
      vitalityBps +=
          CrystalCatalog.bonusBps(CrystalColor.green, item.socketGreenLevel);
      final int purpleBps =
          CrystalCatalog.bonusBps(CrystalColor.purple, item.socketPurpleLevel);
      speedBps += purpleBps;
      evasionBps += purpleBps;

      power += item.totalPowerWithCrystals;
    }

    return GearBonusSummary(
      buildSpeedBonusBps: buildSpeedBps,
      costReductionBps: costBps.clamp(0, GearCatalog.maxCostReductionBps),
      profitBonusBps: profitBps,
      researchSpeedBps: researchBps,
      gatherSpeedBps: gatherBps,
      attackBps: attackBps,
      defenseBps: defenseBps,
      vitalityBps: vitalityBps,
      speedBps: speedBps,
      evasionBps: evasionBps,
      totalPowerBonus: power,
    );
  }

  static int applyBuildSpeedFormula(int baseSeconds, double buildSpeedBonusPct) {
    if (baseSeconds <= 0) {
      return 0;
    }
    if (buildSpeedBonusPct <= 0) {
      return baseSeconds;
    }
    return (baseSeconds / (1.0 + buildSpeedBonusPct))
        .round()
        .clamp(1, baseSeconds);
  }

  static int applyCostReductionFormula(
    int baseCashCost,
    double costReductionPct,
  ) {
    if (baseCashCost <= 0) {
      return 0;
    }
    final double clamped = costReductionPct.clamp(0.0, 0.50);
    if (clamped <= 0) {
      return baseCashCost;
    }
    return (baseCashCost * (1.0 - clamped)).round().clamp(1, baseCashCost);
  }

  static int applyProfitBoostFormula(int baseProfit, double profitBonusPct) {
    if (baseProfit <= 0) {
      return 0;
    }
    if (profitBonusPct <= 0) {
      return baseProfit;
    }
    return (baseProfit * (1.0 + profitBonusPct)).round();
  }
}

class GearSnapshot {
  const GearSnapshot({
    required this.profile,
    required this.items,
    this.activeLoadout,
    this.crystalInventory = const <String, int>{},
  });

  final PlayerProfile profile;
  final List<ExecutiveGearItem> items;
  final GearLoadout? activeLoadout;
  final Map<String, int> crystalInventory;

  GearLoadout get effectiveLoadout =>
      activeLoadout ?? GearLoadout.fromKey(profile.activeGearLoadout);
}

class GearState {
  const GearState({
    this.isLoading = false,
    this.isMutating = false,
    this.mutatingSlot,
    this.profile,
    this.items = const <ExecutiveGearItem>[],
    this.activeLoadout = GearLoadout.dev,
    this.crystalInventory = const <String, int>{},
    this.errorMessage,
    this.feedbackMessage,
    this.isOffline = false,
  });

  final bool isLoading;
  final bool isMutating;
  final GearSlot? mutatingSlot;
  final PlayerProfile? profile;
  final List<ExecutiveGearItem> items;
  final GearLoadout activeLoadout;
  final Map<String, int> crystalInventory;
  final String? errorMessage;
  final String? feedbackMessage;
  final bool isOffline;

  GearBonusSummary get activeBonuses => GearBonusCalculator.aggregateEquipped(
        items,
        activeLoadout: activeLoadout,
      );

  List<ExecutiveGearItem> itemsForLoadout(GearLoadout loadout) => items
      .where((ExecutiveGearItem i) => i.effectiveLoadout == loadout)
      .toList();

  int crystalCount(CrystalColor color, int level) =>
      crystalInventory[CrystalCatalog.itemKey(color, level)] ?? 0;

  ExecutiveGearItem? itemBySlot(GearSlot slot) {
    for (final ExecutiveGearItem item in items) {
      if (item.slot == slot) {
        return item;
      }
    }
    return null;
  }

  GearState copyWith({
    bool? isLoading,
    bool? isMutating,
    GearSlot? mutatingSlot,
    bool clearMutatingSlot = false,
    PlayerProfile? profile,
    List<ExecutiveGearItem>? items,
    GearLoadout? activeLoadout,
    Map<String, int>? crystalInventory,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
    bool? isOffline,
  }) {
    return GearState(
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      mutatingSlot:
          clearMutatingSlot ? null : (mutatingSlot ?? this.mutatingSlot),
      profile: profile ?? this.profile,
      items: items ?? this.items,
      activeLoadout: activeLoadout ?? this.activeLoadout,
      crystalInventory: crystalInventory ?? this.crystalInventory,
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
    return int.tryParse(value.trim());
  }
  return null;
}
