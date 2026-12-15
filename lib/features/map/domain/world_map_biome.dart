import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

enum WorldBiomeRegion {
  capitalCore(
    color: Color(0xFF1F2A38),
    miniMapColor: Color(0xFF283447),
  ),
  northernHighlands(
    color: Color(0xFF132236),
    miniMapColor: Color(0xFF1A2D46),
  ),
  westernOilBasin(
    color: Color(0xFF1D2432),
    miniMapColor: Color(0xFF262D3B),
  ),
  easternEmeraldEstates(
    color: Color(0xFF0E2C24),
    miniMapColor: Color(0xFF153D32),
  ),
  southernWaterfront(
    color: Color(0xFF0C2233),
    miniMapColor: Color(0xFF123047),
  );

  const WorldBiomeRegion({
    required this.color,
    required this.miniMapColor,
  });

  final Color color;
  final Color miniMapColor;

  String label({required bool isArabic}) {
    switch (this) {
      case WorldBiomeRegion.capitalCore:
        return isArabic ? 'العاصمة المالية' : 'Financial Capital';
      case WorldBiomeRegion.northernHighlands:
        return isArabic ? 'المرتفعات الشمالية' : 'Northern Highlands';
      case WorldBiomeRegion.westernOilBasin:
        return isArabic ? 'حوض البترول الغربي' : 'Western Oil Basin';
      case WorldBiomeRegion.easternEmeraldEstates:
        return isArabic ? 'الحدائق الشرقية' : 'Emerald Estates';
      case WorldBiomeRegion.southernWaterfront:
        return isArabic ? 'الواجهة البحرية' : 'Southern Waterfront';
    }
  }
}

enum WorldDecorKind {
  none,
  forest,
  mountain,
  cityLights,
}

final class WorldMapGeography {
  const WorldMapGeography._();

  static int hashCoord(int x, int y, {int salt = 0}) {
    int h = x * 374761393 + y * 668265263 + salt * 1442695041;
    h = (h ^ (h >> 13)) * 1274126177;
    return (h ^ (h >> 16)) & 0x7FFFFFFF;
  }

  static WorldBiomeRegion regionAt(int x, int y) {
    final int dx = x - 100;
    final int dy = y - 100;
    if (dx * dx + dy * dy <= 169) {
      return WorldBiomeRegion.capitalCore;
    }
    if (y < 75 && x >= 35 && x <= 165) {
      return WorldBiomeRegion.northernHighlands;
    }
    if (x < 95 && y >= 55 && y <= 145) {
      return WorldBiomeRegion.westernOilBasin;
    }
    if (x > 105 && y >= 55 && y <= 145) {
      return WorldBiomeRegion.easternEmeraldEstates;
    }
    if (y > 125) {
      return WorldBiomeRegion.southernWaterfront;
    }
    return dx < 0
        ? WorldBiomeRegion.westernOilBasin
        : WorldBiomeRegion.easternEmeraldEstates;
  }

  static bool isCapitalPlaza(int x, int y) =>
      x >= WorldMapConfig.centerX - 1 &&
      x <= WorldMapConfig.centerX + 1 &&
      y >= WorldMapConfig.centerY - 1 &&
      y <= WorldMapConfig.centerY + 1;

  /// Deterministic water lakes matching SQL `public._is_water_tile(x, y)`.
  /// Cities, alliance bases, and resource nodes cannot be placed on water.
  static bool isWaterTile(int x, int y) {
    bool inEllipse(int cx, int cy, double rx2, double ry2) {
      final double dx = (x - cx).toDouble();
      final double dy = (y - cy).toDouble();
      return ((dx * dx) / rx2) + ((dy * dy) / ry2) <= 1.0;
    }

    return inEllipse(225, 225, 81.0, 36.0) ||
        inEllipse(375, 225, 81.0, 36.0) ||
        inEllipse(225, 375, 81.0, 36.0) ||
        inEllipse(375, 375, 81.0, 36.0) ||
        inEllipse(85, 300, 100.0, 49.0) ||
        inEllipse(515, 300, 100.0, 49.0) ||
        inEllipse(300, 85, 100.0, 49.0) ||
        inEllipse(300, 515, 100.0, 49.0);
  }

  static bool isCardinalHighway(int x, int y) {
    if (isCapitalPlaza(x, y)) {
      return false;
    }
    return x == WorldMapConfig.centerX || y == WorldMapConfig.centerY;
  }

  static bool isRingBoulevard(int x, int y) {
    final int chebyshev = math.max(
      (x - WorldMapConfig.centerX).abs(),
      (y - WorldMapConfig.centerY).abs(),
    );
    return chebyshev == 12;
  }

  static bool isRoad(int x, int y) => isCardinalHighway(x, y);

  /// Procedural blue waterways removed in favor of the new living terrain artwork.
  static bool isWaterway(int x, int y) => false;

  static bool isBridge(int x, int y) => isRoad(x, y) && isWaterway(x, y);

  static WorldDecorKind decorKindAt(int x, int y) {
    if (isCapitalPlaza(x, y) || isRoad(x, y) || isWaterway(x, y)) {
      return WorldDecorKind.none;
    }

    // Stagger scenic nature props so trees & rocks never clump adjacent to each other
    if ((x + y).isOdd || (x % 3 == 0 && y % 2 == 0)) {
      return WorldDecorKind.none;
    }

    final WorldBiomeRegion region = regionAt(x, y);
    final int roll = hashCoord(x, y, salt: 9) % 100;

    switch (region) {
      case WorldBiomeRegion.northernHighlands:
        if (roll < 3) {
          return WorldDecorKind.mountain;
        }
        if (roll < 10) {
          return WorldDecorKind.forest;
        }
        return WorldDecorKind.none;
      case WorldBiomeRegion.easternEmeraldEstates:
        if (roll < 12) {
          return WorldDecorKind.forest;
        }
        return WorldDecorKind.none;
      case WorldBiomeRegion.westernOilBasin:
        if (roll < 3) {
          return WorldDecorKind.mountain;
        }
        if (roll < 9) {
          return WorldDecorKind.forest;
        }
        return WorldDecorKind.none;
      case WorldBiomeRegion.southernWaterfront:
        if (roll < 10) {
          return WorldDecorKind.forest;
        }
        return WorldDecorKind.none;
      case WorldBiomeRegion.capitalCore:
        if (roll < 7) {
          return WorldDecorKind.forest;
        }
        return WorldDecorKind.none;
    }
  }

  static double decorScaleAt(int x, int y) {
    final int v = hashCoord(x, y, salt: 23) % 26;
    return 0.88 + v / 100.0;
  }

  static Offset decorOffsetAt(int x, int y) {
    final double dx = ((hashCoord(x, y, salt: 41) % 200) - 100) / 100.0;
    final double dy = ((hashCoord(x, y, salt: 67) % 200) - 100) / 100.0;
    return Offset(dx * 0.14, dy * 0.09);
  }
}
