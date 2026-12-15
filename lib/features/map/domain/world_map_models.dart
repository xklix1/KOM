import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

final class WorldMapConfig {
  const WorldMapConfig._();

  static const int gridSize = 600;
  static const int minCoord = 0;
  static const int maxCoord = 599;
  static const int centerX = 300;
  static const int centerY = 300;
  static const int defaultViewportRadius = 6;
  static const int maxCachedTiles = 750;
  static const double minZoom = 0.25;
  static const double maxZoom = 1.75;
  static const MapCoord exchangeCoord = MapCoord(x: centerX, y: centerY);
  static const List<MapCoord> regionalCityCoords = <MapCoord>[
    MapCoord(x: 150, y: 150),
    MapCoord(x: 450, y: 150),
    MapCoord(x: 150, y: 450),
    MapCoord(x: 450, y: 450),
  ];

  /// Expands fetched viewport radius smoothly as the player zooms out,
  /// matching the server's 25x25 viewport query cap (radius 12).
  static int viewportRadiusForZoom(double zoom) {
    final double z = zoom.clamp(minZoom, maxZoom);
    if (z < 0.36) return 12;
    if (z < 0.48) return 10;
    if (z < 0.65) return 8;
    return defaultViewportRadius;
  }
}

enum WorldTileType {
  globalExchange('global_exchange', LucideIcons.crown, AppColors.goldBright),
  regionalCity('regional_city', LucideIcons.landmark, AppColors.goldPrimary),
  playerHq('player_hq', LucideIcons.building2, AppColors.neonTechAccent),
  oilWell('oil_well', LucideIcons.fuel, AppColors.statusWarning),
  mineralMine('mineral_mine', LucideIcons.pickaxe, AppColors.statusInfo),
  farmland('farmland', LucideIcons.sprout, AppColors.statusSuccess),
  powerPlant('power_plant', LucideIcons.zap, AppColors.goldPrimary),
  pveFirm('pve_firm', LucideIcons.briefcase, AppColors.statusDanger),
  rebelCamp('rebel_camp', LucideIcons.skull, Color(0xFFEF4444)),
  allianceBase('alliance_base', LucideIcons.flag, AppColors.neonTechAccent),
  camp('camp', LucideIcons.tent, Color(0xFF10B981)),
  empty('empty', LucideIcons.mapPin, AppColors.textSecondary);

  const WorldTileType(this.key, this.icon, this.accentColor);

  final String key;
  final IconData icon;
  final Color accentColor;

  String? get assetPath => switch (this) {
        WorldTileType.globalExchange => GameAssets.mapGlobalExchange,
        WorldTileType.regionalCity => GameAssets.buildingAllianceHq,
        WorldTileType.playerHq => GameAssets.buildingParentHq,
        WorldTileType.oilWell => GameAssets.mapOilWell,
        WorldTileType.mineralMine => GameAssets.mapMineralMine,
        WorldTileType.farmland => GameAssets.mapFarmland,
        WorldTileType.powerPlant => GameAssets.mapPowerPlant,
        WorldTileType.pveFirm => GameAssets.mapPveFirm,
        WorldTileType.rebelCamp => GameAssets.mapPveFirm,
        WorldTileType.allianceBase => GameAssets.buildingAllianceHq,
        WorldTileType.camp => null,
        WorldTileType.empty => null,
      };

  bool get isMine =>
      this == WorldTileType.oilWell ||
      this == WorldTileType.mineralMine ||
      this == WorldTileType.farmland ||
      this == WorldTileType.powerPlant;

  String label({required bool isArabic}) {
    switch (this) {
      case WorldTileType.globalExchange:
        return isArabic ? 'العاصمة الملكية' : 'Royal Capital';
      case WorldTileType.regionalCity:
        return isArabic ? 'مدينة إقليمية' : 'Regional City';
      case WorldTileType.playerHq:
        return isArabic ? 'مقر شركة' : 'Corporate HQ';
      case WorldTileType.oilWell:
        return isArabic ? 'بئر بترول' : 'Oil Well';
      case WorldTileType.mineralMine:
        return isArabic ? 'منجم معادن' : 'Mineral Mine';
      case WorldTileType.farmland:
        return isArabic ? 'أرض زراعية' : 'Farmland';
      case WorldTileType.powerPlant:
        return isArabic ? 'محطة طاقة' : 'Power Plant';
      case WorldTileType.pveFirm:
        return isArabic ? 'شركة منافسة (PvE)' : 'Rival Firm (PvE)';
      case WorldTileType.rebelCamp:
        return isArabic ? 'معسكر متمردين' : 'Rebel Camp';
      case WorldTileType.allianceBase:
        return isArabic ? 'قاعدة التحالف' : 'Alliance Base';
      case WorldTileType.camp:
        return isArabic ? 'معسكر ميداني' : 'Field Camp';
      case WorldTileType.empty:
        return isArabic ? 'أرض شاغرة' : 'Open Sector';
    }
  }

  String resourceLabel({required bool isArabic}) {
    switch (this) {
      case WorldTileType.oilWell:
        return isArabic ? 'النفط الخام' : 'Crude Oil';
      case WorldTileType.mineralMine:
        return isArabic ? 'المعادن النادرة' : 'Rare Minerals';
      case WorldTileType.farmland:
        return isArabic ? 'الإمداد الغذائي' : 'Agri Supplies';
      case WorldTileType.powerPlant:
        return isArabic ? 'الطاقة الكهربائية' : 'Electric Power';
      case WorldTileType.globalExchange:
        return isArabic ? 'خزينة العاصمة' : 'Capital Treasury';
      case WorldTileType.regionalCity:
        return isArabic ? 'امتياز المدينة' : 'City Territory Buff';
      case WorldTileType.playerHq:
      case WorldTileType.pveFirm:
      case WorldTileType.rebelCamp:
      case WorldTileType.allianceBase:
      case WorldTileType.camp:
      case WorldTileType.empty:
        return isArabic ? 'الموارد' : 'Resources';
    }
  }

  static WorldTileType fromKey(String? raw) {
    final String normalized = (raw ?? '').trim().toLowerCase();
    for (final WorldTileType value in WorldTileType.values) {
      if (value.key == normalized) {
        return value;
      }
    }
    return WorldTileType.empty;
  }
}

class MapCoord {
  const MapCoord({required this.x, required this.y});

  final int x;
  final int y;

  String get key => '${x}_$y';

  String get formatted => '($x, $y)';

  MapCoord clamped() {
    return MapCoord(
      x: x.clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord),
      y: y.clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord),
    );
  }

  double distanceTo(MapCoord other) {
    final int dx = x - other.x;
    final int dy = y - other.y;
    return math.sqrt((dx * dx + dy * dy).toDouble());
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MapCoord && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

class MapViewportBounds {
  const MapViewportBounds({
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  final int minX;
  final int maxX;
  final int minY;
  final int maxY;

  int get centerX => (minX + maxX) ~/ 2;
  int get centerY => (minY + maxY) ~/ 2;

  bool contains(int x, int y) =>
      x >= minX && x <= maxX && y >= minY && y <= maxY;

  static MapViewportBounds centeredAt(
    MapCoord center, {
    int radius = WorldMapConfig.defaultViewportRadius,
  }) {
    final int r = radius.clamp(2, 12);
    final int minX =
        (center.x - r).clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    final int maxX =
        (center.x + r).clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    final int minY =
        (center.y - r).clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    final int maxY =
        (center.y + r).clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    return MapViewportBounds(
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MapViewportBounds &&
          other.minX == minX &&
          other.maxX == maxX &&
          other.minY == minY &&
          other.maxY == maxY;

  @override
  int get hashCode => Object.hash(minX, maxX, minY, maxY);
}

class WorldMapTile {
  const WorldMapTile({
    required this.x,
    required this.y,
    required this.tileType,
    this.level = 1,
    this.ownerUserId,
    this.ownerName,
    this.ownerAccountCode,
    this.ownerPower = 0,
    this.allianceTag,
    this.resourceRemaining = 0,
    this.resourceCapacity = 0,
    this.shieldEndsAtUtc,
    this.occupantTitle,
    this.occupyingMarchId,
    this.occupyingUserId,
    this.occupyingOwnerName,
    this.occupyingAllianceTag,
    this.occupyingEndsAtUtc,
  });

  final int x;
  final int y;
  final WorldTileType tileType;
  final int level;
  final String? ownerUserId;
  final String? ownerName;
  final String? ownerAccountCode;
  final int ownerPower;
  final String? allianceTag;
  final int resourceRemaining;
  final int resourceCapacity;
  final DateTime? shieldEndsAtUtc;
  final String? occupantTitle;
  final String? occupyingMarchId;
  final String? occupyingUserId;
  final String? occupyingOwnerName;
  final String? occupyingAllianceTag;
  final DateTime? occupyingEndsAtUtc;

  MapCoord get coord => MapCoord(x: x, y: y);

  String get coordKey => '${x}_$y';

  bool isOwnedBy(String? userId) =>
      userId != null && userId.isNotEmpty && ownerUserId == userId;

  bool isOccupiedAt(DateTime nowUtc) {
    final String? occUid = occupyingUserId;
    if (occUid == null || occUid.isEmpty) {
      return false;
    }
    final DateTime? ends = occupyingEndsAtUtc;
    if (ends == null) {
      return true;
    }
    return ends.toUtc().isAfter(nowUtc.toUtc());
  }

  bool isOccupiedBy(String? userId, DateTime nowUtc) =>
      userId != null &&
      userId.isNotEmpty &&
      occupyingUserId == userId &&
      isOccupiedAt(nowUtc);

  bool isProtectedAt(DateTime nowUtc) {
    final DateTime? ends = shieldEndsAtUtc;
    if (ends == null) {
      return false;
    }
    return ends.toUtc().isAfter(nowUtc.toUtc());
  }

  double get resourceFillRatio {
    if (resourceCapacity <= 0) {
      return 0.0;
    }
    return (resourceRemaining / resourceCapacity).clamp(0.0, 1.0);
  }

  static WorldMapTile emptyAt(int x, int y) {
    return WorldMapTile(x: x, y: y, tileType: WorldTileType.empty, level: 1);
  }

  factory WorldMapTile.fromJson(Map<Object?, Object?> raw) {
    return WorldMapTile(
      x: _readInt(raw, const <String>['x']) ?? 0,
      y: _readInt(raw, const <String>['y']) ?? 0,
      tileType: WorldTileType.fromKey(
        _readString(raw, const <String>['tile_type']),
      ),
      level: (_readInt(raw, const <String>['level']) ?? 1).clamp(1, 30),
      ownerUserId: _readString(raw, const <String>['owner_user_id']),
      ownerName: _readString(raw, const <String>['owner_name']),
      ownerAccountCode: _readString(raw, const <String>['owner_account_code']),
      ownerPower: _readInt(raw, const <String>['owner_power']) ?? 0,
      allianceTag: _readString(raw, const <String>['alliance_tag']),
      resourceRemaining:
          _readInt(raw, const <String>['resource_remaining']) ?? 0,
      resourceCapacity:
          _readInt(raw, const <String>['resource_capacity']) ?? 0,
      shieldEndsAtUtc: _readDateTime(raw, const <String>['shield_ends_at']),
      occupantTitle: _readString(raw, const <String>['occupant_title']),
      occupyingMarchId: _readString(raw, const <String>['occupying_march_id']),
      occupyingUserId: _readString(raw, const <String>['occupying_user_id']),
      occupyingOwnerName:
          _readString(raw, const <String>['occupying_owner_name']),
      occupyingAllianceTag:
          _readString(raw, const <String>['occupying_alliance_tag']),
      occupyingEndsAtUtc:
          _readDateTime(raw, const <String>['occupying_ends_at']),
    );
  }
}

final class RebelCampCatalog {
  const RebelCampCatalog._();

  static const int staminaCostPerAttack = 10;

  static int estimatedPower(int level) {
    final int lv = level.clamp(1, 30);
    return 250 * lv + 95 * lv * lv;
  }

  static int expectedResourceTotal(int level) {
    final int lv = level.clamp(1, 30);
    return 2000 + lv * 1800;
  }

  static int expectedCommanderXp(int level) {
    final int lv = level.clamp(1, 30);
    return 40 + lv * 25;
  }

  static List<String> expectedDropLabels(int level, {required bool isArabic}) {
    final int lv = level.clamp(1, 30);
    final List<String> drops = <String>[
      isArabic
          ? '${lv >= 15 ? 2 : 1}x مسرّع 5 د'
          : '${lv >= 15 ? 2 : 1}x 5m Speedup',
      isArabic
          ? '${lv >= 10 ? 2 : 1}x كتاب خبرة البطل'
          : '${lv >= 10 ? 2 : 1}x Hero XP Manual',
    ];
    if (lv >= 3) {
      drops.add(
        isArabic
            ? '${lv >= 15 ? 2 : 1}x شظية بطل'
            : '${lv >= 15 ? 2 : 1}x Hero Shard',
      );
    }
    if (lv >= 15) {
      drops.add(isArabic ? '1x كريستال Lv.2' : '1x Crystal Lv.2');
    } else if (lv >= 5) {
      drops.add(isArabic ? '1x كريستال Lv.1' : '1x Crystal Lv.1');
    }
    return drops;
  }
}

class WorldMapBookmark {
  const WorldMapBookmark({
    required this.id,
    required this.x,
    required this.y,
    required this.label,
    required this.category,
  });

  final String id;
  final int x;
  final int y;
  final String label;
  final String category;

  MapCoord get coord => MapCoord(x: x, y: y);

  factory WorldMapBookmark.fromJson(Map<Object?, Object?> raw) {
    return WorldMapBookmark(
      id: _readString(raw, const <String>['id']) ?? '',
      x: _readInt(raw, const <String>['x']) ?? 0,
      y: _readInt(raw, const <String>['y']) ?? 0,
      label: _readString(raw, const <String>['label']) ?? '',
      category: _readString(raw, const <String>['category']) ?? 'favorite',
    );
  }
}

class CityRelocationVisualEvent {
  const CityRelocationVisualEvent({
    required this.id,
    required this.hqLevel,
    this.fromCoord,
    this.toCoord,
    this.departedTile,
    this.arrivedTile,
    this.ownerUserId,
    this.animateCamera = true,
  });

  final int id;
  final MapCoord? fromCoord;
  final MapCoord? toCoord;
  final int hqLevel;
  final WorldMapTile? departedTile;
  final WorldMapTile? arrivedTile;
  final String? ownerUserId;
  final bool animateCamera;
}

class WorldMapState {
  const WorldMapState({
    this.isLoading = false,
    this.isLoadingViewport = false,
    this.isMutatingBookmark = false,
    this.isOffline = false,
    this.currentUserId = '',
    this.myHqCoord,
    this.cameraCenter = WorldMapConfig.exchangeCoord,
    this.loadedBounds,
    this.tilesByKey = const <String, WorldMapTile>{},
    this.selectedCoord,
    this.activeFilter,
    this.bookmarks = const <WorldMapBookmark>[],
    this.zoom = 1.0,
    this.jumpVersion = 0,
    this.pendingRelocationFx,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isLoadingViewport;
  final bool isMutatingBookmark;
  final bool isOffline;
  final String currentUserId;
  final MapCoord? myHqCoord;
  final MapCoord cameraCenter;
  final MapViewportBounds? loadedBounds;
  final Map<String, WorldMapTile> tilesByKey;
  final MapCoord? selectedCoord;
  final WorldTileType? activeFilter;
  final List<WorldMapBookmark> bookmarks;
  final double zoom;
  final int jumpVersion;
  final CityRelocationVisualEvent? pendingRelocationFx;
  final String? errorMessage;
  final String? feedbackMessage;

  WorldMapTile tileAt(int x, int y) {
    return tilesByKey['${x}_$y'] ?? WorldMapTile.emptyAt(x, y);
  }

  WorldMapTile? get selectedTile {
    final MapCoord? coord = selectedCoord;
    if (coord == null) {
      return null;
    }
    return tileAt(coord.x, coord.y);
  }

  bool isBookmarked(int x, int y) {
    for (final WorldMapBookmark item in bookmarks) {
      if (item.x == x && item.y == y) {
        return true;
      }
    }
    return false;
  }

  WorldMapState copyWith({
    bool? isLoading,
    bool? isLoadingViewport,
    bool? isMutatingBookmark,
    bool? isOffline,
    String? currentUserId,
    MapCoord? myHqCoord,
    MapCoord? cameraCenter,
    MapViewportBounds? loadedBounds,
    Map<String, WorldMapTile>? tilesByKey,
    MapCoord? selectedCoord,
    bool clearSelectedCoord = false,
    WorldTileType? activeFilter,
    bool clearActiveFilter = false,
    List<WorldMapBookmark>? bookmarks,
    double? zoom,
    int? jumpVersion,
    CityRelocationVisualEvent? pendingRelocationFx,
    bool clearPendingRelocationFx = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return WorldMapState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingViewport: isLoadingViewport ?? this.isLoadingViewport,
      isMutatingBookmark: isMutatingBookmark ?? this.isMutatingBookmark,
      isOffline: isOffline ?? this.isOffline,
      currentUserId: currentUserId ?? this.currentUserId,
      myHqCoord: myHqCoord ?? this.myHqCoord,
      cameraCenter: cameraCenter ?? this.cameraCenter,
      loadedBounds: loadedBounds ?? this.loadedBounds,
      tilesByKey: tilesByKey ?? this.tilesByKey,
      selectedCoord:
          clearSelectedCoord ? null : (selectedCoord ?? this.selectedCoord),
      activeFilter:
          clearActiveFilter ? null : (activeFilter ?? this.activeFilter),
      bookmarks: bookmarks ?? this.bookmarks,
      zoom: zoom ?? this.zoom,
      jumpVersion: jumpVersion ?? this.jumpVersion,
      pendingRelocationFx: clearPendingRelocationFx
          ? null
          : (pendingRelocationFx ?? this.pendingRelocationFx),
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
