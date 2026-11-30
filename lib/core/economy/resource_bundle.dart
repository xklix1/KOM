import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum GameResourceType {
  cash('cash', 1),
  food('food', 1),
  iron('iron', 2),
  oil('oil', 4);

  const GameResourceType(this.key, this.baseCashValue);

  final String key;
  final int baseCashValue;

  String label({required bool isArabic}) {
    switch (this) {
      case GameResourceType.cash:
        return isArabic ? 'كاش' : 'Cash';
      case GameResourceType.food:
        return isArabic ? 'غذاء' : 'Food';
      case GameResourceType.iron:
        return isArabic ? 'حديد' : 'Iron';
      case GameResourceType.oil:
        return isArabic ? 'بترول' : 'Oil';
    }
  }

  IconData get icon {
    switch (this) {
      case GameResourceType.cash:
        return LucideIcons.coins;
      case GameResourceType.food:
        return LucideIcons.wheat;
      case GameResourceType.iron:
        return LucideIcons.hammer;
      case GameResourceType.oil:
        return LucideIcons.droplet;
    }
  }

  Color get accentColor {
    switch (this) {
      case GameResourceType.cash:
        return AppColors.statusSuccess;
      case GameResourceType.food:
        return const Color(0xFF8CD959);
      case GameResourceType.iron:
        return const Color(0xFF9FB4CC);
      case GameResourceType.oil:
        return AppColors.statusWarning;
    }
  }

  /// Cash spent when buying [amount] units of this resource (15% market fee).
  int buyCashCost(int amount) {
    if (amount <= 0 || this == GameResourceType.cash) {
      return 0;
    }
    return ((amount * baseCashValue * 115) + 99) ~/ 100;
  }

  /// Cash received when selling [amount] units of this resource (15% market fee).
  int sellCashProceeds(int amount) {
    if (amount <= 0 || this == GameResourceType.cash) {
      return 0;
    }
    final int raw = (amount * baseCashValue * 85) ~/ 100;
    return raw < 1 ? 1 : raw;
  }

  static GameResourceType fromKey(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    for (final GameResourceType t in GameResourceType.values) {
      if (t.key == clean) {
        return t;
      }
    }
    return GameResourceType.cash;
  }
}

class ResourceBundle {
  const ResourceBundle({
    this.cash = 0,
    this.food = 0,
    this.iron = 0,
    this.oil = 0,
  });

  static const ResourceBundle zero = ResourceBundle();

  final int cash;
  final int food;
  final int iron;
  final int oil;

  int get total => cash + food + iron + oil;

  bool get isZero => cash <= 0 && food <= 0 && iron <= 0 && oil <= 0;

  int amountOf(GameResourceType type) {
    switch (type) {
      case GameResourceType.cash:
        return cash;
      case GameResourceType.food:
        return food;
      case GameResourceType.iron:
        return iron;
      case GameResourceType.oil:
        return oil;
    }
  }

  bool canAfford(ResourceBundle cost) {
    return cash >= cost.cash &&
        food >= cost.food &&
        iron >= cost.iron &&
        oil >= cost.oil;
  }

  ResourceBundle missingFrom(ResourceBundle balance) {
    return ResourceBundle(
      cash: costDelta(balance.cash, cash),
      food: costDelta(balance.food, food),
      iron: costDelta(balance.iron, iron),
      oil: costDelta(balance.oil, oil),
    );
  }

  static int costDelta(int have, int need) => need > have ? need - have : 0;

  ResourceBundle scaledBy(int quantity) {
    final int q = quantity < 0 ? 0 : quantity;
    return ResourceBundle(
      cash: cash * q,
      food: food * q,
      iron: iron * q,
      oil: oil * q,
    );
  }

  ResourceBundle withReductionBps(int reductionBps, {int minIfPositive = 1}) {
    final int bps = reductionBps.clamp(0, 5000);
    if (bps <= 0) {
      return this;
    }
    int reduceVal(int raw) {
      if (raw <= 0) {
        return 0;
      }
      final int reduced = (raw * (1.0 - (bps / 10000.0))).round();
      return reduced.clamp(minIfPositive, raw);
    }

    return ResourceBundle(
      cash: reduceVal(cash),
      food: reduceVal(food),
      iron: reduceVal(iron),
      oil: reduceVal(oil),
    );
  }

  ResourceBundle halfRefund() {
    return ResourceBundle(
      cash: cash > 0 ? cash ~/ 2 : 0,
      food: food > 0 ? food ~/ 2 : 0,
      iron: iron > 0 ? iron ~/ 2 : 0,
      oil: oil > 0 ? oil ~/ 2 : 0,
    );
  }

  List<({GameResourceType type, int amount})> get nonZeroEntries {
    final List<({GameResourceType type, int amount})> out =
        <({GameResourceType type, int amount})>[];
    if (cash > 0) out.add((type: GameResourceType.cash, amount: cash));
    if (food > 0) out.add((type: GameResourceType.food, amount: food));
    if (iron > 0) out.add((type: GameResourceType.iron, amount: iron));
    if (oil > 0) out.add((type: GameResourceType.oil, amount: oil));
    return out;
  }

  @override
  bool operator ==(Object other) {
    return other is ResourceBundle &&
        other.cash == cash &&
        other.food == food &&
        other.iron == iron &&
        other.oil == oil;
  }

  @override
  int get hashCode => Object.hash(cash, food, iron, oil);
}

final class ResourceEconomyCatalog {
  const ResourceEconomyCatalog._();

  static const ResourceBundle trapUnitCost = ResourceBundle(
    cash: 75,
    food: 25,
    iron: 25,
    oil: 0,
  );

  /// 1-to-1 with SQL `compute_storage_safe_caps(storage_level)`.
  static ResourceBundle safeCapsForStorageLevel(int storageLevel) {
    final int lvl = storageLevel < 0 ? 0 : storageLevel;
    if (lvl <= 0) {
      return const ResourceBundle(
        cash: 15000,
        food: 15000,
        iron: 7500,
        oil: 3500,
      );
    }
    return ResourceBundle(
      cash: 25000 + lvl * 20000,
      food: 25000 + lvl * 20000,
      iron: 12500 + lvl * 10000,
      oil: 6000 + lvl * 5000,
    );
  }

  static int unlockHqLevelForBuilding(String buildingKey) {
    switch (buildingKey.trim().toLowerCase()) {
      case 'infantry_barracks':
      case 'guards_barracks':
        return 1;
      case 'snipers_barracks':
      case 'hackers_barracks':
        return 2;
      case 'iron_foundry':
      case 'cargo_barracks':
        return 3;
      case 'research_center':
      case 'war_machines_barracks':
      case 'media_barracks':
        return 4;
      case 'hr_office':
        return 5;
      case 'storage':
      case 'oil_extractor':
        return 6;
      case 'alliance_hq':
        return 7;
      case 'gear_workshop':
        return 8;
      case 'import_export':
        return 11;
      case 'food_factory':
        return 12;
      case 'production_studio':
        return 14;
      case 'solar_power':
        return 16;
      case 'hospital':
        return 17;
      case 'corporate_bank':
        return 18;
      case 'car_factory':
        return 20;
      case 'chip_factory':
        return 21;
      case 'petrochemicals':
        return 22;
      case 'oil_refinery':
        return 23;
      case 'airport':
        return 25;
      case 'rocket_factory':
        return 26;
      case 'satellites':
        return 28;
      case 'space_station':
        return 30;
      default:
        return 1;
    }
  }

  /// 1-to-1 with SQL `compute_building_upgrade_quote` weights and HQ gates.
  static ResourceBundle buildingUpgradeCost({
    required String buildingKey,
    required int targetLevel,
    required int baseCashCost,
    int? unlockHqLevel,
  }) {
    if (baseCashCost <= 0) {
      return ResourceBundle.zero;
    }
    final String cleanKey = buildingKey.trim().toLowerCase();
    final int gate = targetLevel > (unlockHqLevel ?? unlockHqLevelForBuilding(cleanKey))
        ? targetLevel
        : (unlockHqLevel ?? unlockHqLevelForBuilding(cleanKey));

    double wFood = 0.40;
    double wIron = 0.30;
    double wOil = 0.16;

    if (const <String>{
      'infantry_barracks',
      'snipers_barracks',
      'war_machines_barracks',
      'guards_barracks',
      'hackers_barracks',
      'media_barracks',
      'cargo_barracks',
    }.contains(cleanKey)) {
      wFood = 0.35;
      wIron = 0.45;
      wOil = 0.16;
    } else if (const <String>{
      'farm',
      'food_factory',
      'grain_silo',
      'supermarket',
      'hospital',
    }.contains(cleanKey)) {
      wFood = 0.35;
      wIron = 0.25;
      wOil = 0.12;
    } else if (const <String>{
      'iron_foundry',
      'shipping_company',
      'import_export',
      'car_factory',
      'chip_factory',
      'rocket_factory',
      'storage',
      'gear_workshop',
    }.contains(cleanKey)) {
      wFood = 0.30;
      wIron = 0.45;
      wOil = 0.18;
    } else if (const <String>{
      'oil_extractor',
      'solar_power',
      'petrochemicals',
      'oil_refinery',
      'airport',
      'satellites',
      'space_station',
    }.contains(cleanKey)) {
      wFood = 0.28;
      wIron = 0.35;
      wOil = 0.28;
    }

    return ResourceBundle(
      cash: baseCashCost,
      food: (baseCashCost * wFood).round(),
      iron: gate >= 3 ? (baseCashCost * wIron).round() : 0,
      oil: gate >= 6 ? (baseCashCost * wOil).round() : 0,
    );
  }

  /// 1-to-1 with SQL `upgrade_defense_structure` multi-resource rules.
  static ResourceBundle defenseStructureCost({
    required int nextLevel,
    required int cashCost,
  }) {
    if (cashCost <= 0) {
      return ResourceBundle.zero;
    }
    return ResourceBundle(
      cash: cashCost,
      food: (cashCost * 0.25).round(),
      iron: nextLevel >= 3 ? (cashCost * 0.45).round() : 0,
      oil: nextLevel >= 6 ? (cashCost * 0.18).round() : 0,
    );
  }

  /// 1-to-1 with SQL `start_science_research` branch weights & oil gate.
  static ResourceBundle scienceResearchCost({
    required ScienceBranch branch,
    required int cashCost,
    required int requiredCenterLevel,
    required int currentLevel,
  }) {
    if (cashCost <= 0) {
      return ResourceBundle.zero;
    }
    final bool unlockOil = requiredCenterLevel >= 6 || currentLevel >= 3;
    final (double wFood, double wIron, double wOil) = switch (branch) {
      ScienceBranch.military => (0.45, 0.35, 0.20),
      ScienceBranch.defense => (0.25, 0.45, 0.18),
      ScienceBranch.artOfWar => (0.35, 0.35, 0.25),
      ScienceBranch.support => (0.45, 0.15, 0.12),
      ScienceBranch.economy => (0.20, 0.30, 0.22),
    };
    return ResourceBundle(
      cash: cashCost,
      food: (cashCost * wFood).round(),
      iron: (cashCost * wIron).round(),
      oil: unlockOil ? (cashCost * wOil).round() : 0,
    );
  }

  static GameResourceType tileGatherResource(WorldTileType type) {
    switch (type) {
      case WorldTileType.farmland:
        return GameResourceType.food;
      case WorldTileType.mineralMine:
        return GameResourceType.iron;
      case WorldTileType.oilWell:
        return GameResourceType.oil;
      case WorldTileType.powerPlant:
      case WorldTileType.playerHq:
      case WorldTileType.pveFirm:
      case WorldTileType.rebelCamp:
      case WorldTileType.allianceBase:
      case WorldTileType.regionalCity:
      case WorldTileType.globalExchange:
      case WorldTileType.camp:
      case WorldTileType.empty:
        return GameResourceType.cash;
    }
  }
}
