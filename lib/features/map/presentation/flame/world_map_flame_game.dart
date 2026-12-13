import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/map/domain/world_map_biome.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/flame/world_map_relocation_fx.dart';

class WorldMapFlameGame extends FlameGame {
  static const double baseTileWidth = 148.0;
  static const double baseTileHeight = 74.0;

  double _cameraCenterX = WorldMapConfig.centerX.toDouble();
  double _cameraCenterY = WorldMapConfig.centerY.toDouble();
  double _zoom = 1.0;

  Map<String, WorldMapTile> _tilesByKey = const <String, WorldMapTile>{};
  Set<String> _renderableTileKeys = const <String>{};
  Set<String> _blockedDecorKeys = const <String>{};
  MapCoord? _selectedCoord;
  MapCoord? _myHqCoord;
  WorldTileType? _activeFilter;
  DateTime _serverNowUtc = DateTime.now().toUtc();
  String _currentUserId = '';
  String? _myAllianceTag;
  bool _isArabic = true;
  List<WorldMarch> _activeMarches = const <WorldMarch>[];

  ui.Image? _terrainImage;
  final Map<WorldTileType, Sprite> _tileSprites = <WorldTileType, Sprite>{};
  Sprite? _hqTier1Sprite;
  Sprite? _hqTier2Sprite;
  Sprite? _hqTier3Sprite;
  Sprite? _forestPropSprite;
  Sprite? _mountainPropSprite;
  Sprite? _campTentSprite;

  final List<ActiveRelocationFx> _relocationFxList = <ActiveRelocationFx>[];
  RelocationCameraTrack? _cameraTrack;
  int _lastRelocationFxId = 0;

  @override
  Color backgroundColor() => const Color(0xFF1F2D19);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    images.prefix = '';

    try {
      _terrainImage = await images.load(GameAssets.mapTerrainRealisticMeadow);
    } on Object catch (_) {
      try {
        _terrainImage = await images.load(GameAssets.mapTerrainNightTile);
      } on Object catch (_) {}
    }

    for (final WorldTileType type in WorldTileType.values) {
      final String? path = type.assetPath;
      if (path == null) {
        continue;
      }
      try {
        final ui.Image image = await images.load(path);
        _tileSprites[type] = Sprite(image);
      } on Object catch (_) {}
    }

    Future<Sprite?> loadOptionalSprite(String path) async {
      try {
        final ui.Image image = await images.load(path);
        return Sprite(image);
      } on Object catch (_) {
        return null;
      }
    }

    _hqTier1Sprite = await loadOptionalSprite(GameAssets.mapHqTier1);
    _hqTier2Sprite = await loadOptionalSprite(GameAssets.buildingParentHq);
    _hqTier3Sprite = await loadOptionalSprite(GameAssets.mapHqTier3);
    _forestPropSprite = await loadOptionalSprite(GameAssets.mapPropForest);
    _mountainPropSprite = await loadOptionalSprite(GameAssets.mapPropMountain);
    _campTentSprite = await loadOptionalSprite(GameAssets.mapCampTent);

    await add(WorldMapGridComponent());
  }

  void syncState({
    required WorldMapState mapState,
    required DateTime serverNowUtc,
    bool centerOnCamera = false,
    List<WorldMarch> activeMarches = const <WorldMarch>[],
    String? myAllianceTag,
    bool isArabic = true,
  }) {
    _tilesByKey = mapState.tilesByKey;
    _selectedCoord = mapState.selectedCoord;
    _myHqCoord = mapState.myHqCoord;
    _activeFilter = mapState.activeFilter;
    _currentUserId = mapState.currentUserId;
    _serverNowUtc = serverNowUtc;
    _activeMarches = activeMarches;
    _myAllianceTag = myAllianceTag;
    _isArabic = isArabic;
    _zoom = mapState.zoom.clamp(
      WorldMapConfig.minZoom,
      WorldMapConfig.maxZoom,
    );
    _rebuildSpacedRenderIndex();

    if (centerOnCamera) {
      cancelRelocationCamera();
      centerOnCoord(mapState.cameraCenter);
    }
  }

  void markRelocationFxConsumed(int fxId) {
    if (fxId > _lastRelocationFxId) {
      _lastRelocationFxId = fxId;
    }
  }

  void cancelRelocationCamera() {
    _cameraTrack = null;
  }

  void triggerRelocationFx(CityRelocationVisualEvent event) {
    if (event.id <= _lastRelocationFxId) {
      return;
    }
    _lastRelocationFxId = event.id;

    RelocationCameraTrack? track;
    if (event.animateCamera && event.toCoord != null) {
      track = RelocationCameraTrack.create(
        startX: _cameraCenterX,
        startY: _cameraCenterY,
        startZoom: _zoom,
        fromCoord: event.fromCoord,
        toCoord: event.toCoord!,
      );
      _cameraTrack = track;
    }

    _relocationFxList.add(
      ActiveRelocationFx.fromEvent(
        event: event,
        cameraTrack: track,
      ),
    );
  }

  bool shouldSuppressStaticTile(MapCoord coord) {
    for (final ActiveRelocationFx fx in _relocationFxList) {
      if (fx.suppressesStaticNode(coord)) {
        return true;
      }
    }
    return false;
  }

  Sprite? resolveHqSprite(int level) {
    if (level >= 20) {
      return _hqTier3Sprite ?? _hqTier2Sprite ?? _tileSprites[WorldTileType.playerHq];
    }
    if (level >= 10) {
      return _hqTier2Sprite ?? _tileSprites[WorldTileType.playerHq];
    }
    return _hqTier1Sprite ?? _hqTier2Sprite ?? _tileSprites[WorldTileType.playerHq];
  }

  void _advanceRelocationAnimations(double dt) {
    final double safeDt = math.min(dt, 0.05);
    final RelocationCameraTrack? track = _cameraTrack;
    if (track != null) {
      track.update(safeDt);
      _cameraCenterX = track.currentX;
      _cameraCenterY = track.currentY;
      _zoom = track.currentZoom.clamp(
        WorldMapConfig.minZoom,
        WorldMapConfig.maxZoom,
      );
      if (track.isDone) {
        _cameraTrack = null;
      }
    }
    for (int i = _relocationFxList.length - 1; i >= 0; i--) {
      final ActiveRelocationFx fx = _relocationFxList[i];
      fx.advance(safeDt);
      if (fx.isDone) {
        _relocationFxList.removeAt(i);
      }
    }
  }

  void _rebuildSpacedRenderIndex() {
    final Set<String> keepKeys = <String>{};
    final Set<String> blockedNodes = <String>{};
    final Set<String> blockedDecor = <String>{};

    void reserveAround(int cx, int cy) {
      for (int dx = -1; dx <= 1; dx++) {
        for (int dy = -1; dy <= 1; dy++) {
          final String nk = '${cx + dx}_${cy + dy}';
          blockedNodes.add(nk);
          blockedDecor.add(nk);
        }
      }
    }

    final Set<String> marchEndpoints = <String>{};
    for (final WorldMarch m in _activeMarches) {
      marchEndpoints.add('${m.origin.x}_${m.origin.y}');
      marchEndpoints.add('${m.target.x}_${m.target.y}');
    }

    final List<WorldMapTile> clutterCandidates = <WorldMapTile>[];

    for (final WorldMapTile tile in _tilesByKey.values) {
      if (tile.tileType == WorldTileType.empty) {
        continue;
      }
      final bool isPriority =
          tile.tileType == WorldTileType.globalExchange ||
          tile.tileType == WorldTileType.allianceBase ||
          tile.tileType == WorldTileType.regionalCity ||
          tile.tileType == WorldTileType.playerHq ||
          tile.tileType == WorldTileType.camp ||
          (tile.ownerUserId != null && tile.ownerUserId!.isNotEmpty) ||
          tile.isOccupiedAt(_serverNowUtc) ||
          (_selectedCoord != null && tile.coord == _selectedCoord) ||
          (_activeFilter != null && tile.tileType == _activeFilter) ||
          marchEndpoints.contains(tile.coordKey);

      if (isPriority) {
        keepKeys.add(tile.coordKey);
        reserveAround(tile.x, tile.y);
      } else {
        clutterCandidates.add(tile);
      }
    }

    clutterCandidates.sort(
      (WorldMapTile a, WorldMapTile b) =>
          (a.y * 1000 + a.x).compareTo(b.y * 1000 + b.x),
    );
    final bool thinDenseMap = _tilesByKey.length > 24;

    for (final WorldMapTile tile in clutterCandidates) {
      if (blockedNodes.contains(tile.coordKey)) {
        continue;
      }
      if (thinDenseMap &&
          (WorldMapGeography.hashCoord(tile.x, tile.y, salt: 53) % 10) >= 6) {
        continue;
      }
      keepKeys.add(tile.coordKey);
      reserveAround(tile.x, tile.y);
    }

    _renderableTileKeys = keepKeys;
    _blockedDecorKeys = blockedDecor;
  }

  void setZoom(double nextZoom) {
    _zoom = nextZoom.clamp(WorldMapConfig.minZoom, WorldMapConfig.maxZoom);
  }

  double get currentZoom => _zoom;

  void centerOnCoord(MapCoord coord) {
    final MapCoord clamped = coord.clamped();
    _cameraCenterX = clamped.x.toDouble();
    _cameraCenterY = clamped.y.toDouble();
  }

  Offset tileCenterToScreen(
    double tx,
    double ty, {
    double? viewportWidth,
    double? viewportHeight,
  }) {
    final double w = viewportWidth ?? (size.x > 0 ? size.x : 400.0);
    final double h = viewportHeight ?? (size.y > 0 ? size.y : 720.0);
    final double hw = (baseTileWidth * _zoom) * 0.5;
    final double hh = (baseTileHeight * _zoom) * 0.5;
    final double u = tx - _cameraCenterX;
    final double v = ty - _cameraCenterY;
    return Offset(
      w * 0.5 + (u - v) * hw,
      h * 0.5 + (u + v) * hh,
    );
  }

  void panByScreenDelta(Offset delta) {
    final double hw = (baseTileWidth * _zoom) * 0.5;
    final double hh = (baseTileHeight * _zoom) * 0.5;
    if (hw <= 0 || hh <= 0) {
      return;
    }
    final double du = 0.5 * (delta.dx / hw + delta.dy / hh);
    final double dv = 0.5 * (delta.dy / hh - delta.dx / hw);
    _cameraCenterX = (_cameraCenterX - du).clamp(
      WorldMapConfig.minCoord.toDouble(),
      WorldMapConfig.maxCoord.toDouble(),
    );
    _cameraCenterY = (_cameraCenterY - dv).clamp(
      WorldMapConfig.minCoord.toDouble(),
      WorldMapConfig.maxCoord.toDouble(),
    );
  }

  MapCoord currentCameraCoord() {
    return MapCoord(
      x: _cameraCenterX.round().clamp(
            WorldMapConfig.minCoord,
            WorldMapConfig.maxCoord,
          ),
      y: _cameraCenterY.round().clamp(
            WorldMapConfig.minCoord,
            WorldMapConfig.maxCoord,
          ),
    );
  }

  MapCoord screenToTileCoord(
    Offset localPos, {
    double? viewportWidth,
    double? viewportHeight,
  }) {
    final double w = viewportWidth ?? (size.x > 0 ? size.x : 400.0);
    final double h = viewportHeight ?? (size.y > 0 ? size.y : 720.0);
    final double hw = (baseTileWidth * _zoom) * 0.5;
    final double hh = (baseTileHeight * _zoom) * 0.5;

    final double dx = localPos.dx - w * 0.5;
    final double dy = localPos.dy - h * 0.5;
    final double u = 0.5 * (dx / hw + dy / hh);
    final double v = 0.5 * (dy / hh - dx / hw);
    final double tx = u + _cameraCenterX;
    final double ty = v + _cameraCenterY;

    return MapCoord(
      x: tx.round().clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord),
      y: ty.round().clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord),
    );
  }
}

class WorldMapGridComponent extends Component
    with HasGameReference<WorldMapFlameGame> {
  double _pulseTime = 0.0;
  final Map<String, TextPainter> _labelCache = <String, TextPainter>{};

  @override
  void update(double dt) {
    super.update(dt);
    _pulseTime += dt;
    game._advanceRelocationAnimations(dt);
  }

  @override
  void render(Canvas canvas) {
    final double width = game.size.x;
    final double height = game.size.y;
    if (width <= 0 || height <= 0) {
      return;
    }

    final double tileW = WorldMapFlameGame.baseTileWidth * game._zoom;
    final double tileH = WorldMapFlameGame.baseTileHeight * game._zoom;
    final double hw = tileW * 0.5;
    final double hh = tileH * 0.5;

    // 1. World-anchored seamless painterly night terrain layer
    _drawTerrainBackdrop(canvas, width, height, tileW, tileH);

    // 2. Compute visible isometric diamond tile bounds from 4 viewport corners
    final List<Offset> corners = <Offset>[
      const Offset(0, 0),
      Offset(width, 0),
      Offset(0, height),
      Offset(width, height),
    ];
    int minX = WorldMapConfig.maxCoord;
    int maxX = WorldMapConfig.minCoord;
    int minY = WorldMapConfig.maxCoord;
    int maxY = WorldMapConfig.minCoord;

    for (final Offset c in corners) {
      final double dx = c.dx - width * 0.5;
      final double dy = c.dy - height * 0.5;
      final double tx = 0.5 * (dx / hw + dy / hh) + game._cameraCenterX;
      final double ty = 0.5 * (dy / hh - dx / hw) + game._cameraCenterY;
      minX = math.min(minX, tx.floor());
      maxX = math.max(maxX, tx.ceil());
      minY = math.min(minY, ty.floor());
      maxY = math.max(maxY, ty.ceil());
    }

    // Pad slightly so large spires and 3x3 Exchange landmark stay visible near edges
    minX = (minX - 2).clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    maxX = (maxX + 3).clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    minY = (minY - 2).clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    maxY = (maxY + 3).clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);

    // Build visible tile list sorted back-to-front by isometric depth (x + y)
    final int minDepth = minX + minY;
    final int maxDepth = maxX + maxY;

    // 3. Pass A: Ground Features (Biomes tint, waterways, highways, bridges, capital dais, diamond seams)
    for (int d = minDepth; d <= maxDepth; d++) {
      for (int x = minX; x <= maxX; x++) {
        final int y = d - x;
        if (y < minY || y > maxY) {
          continue;
        }
        final Offset center = game.tileCenterToScreen(
          x.toDouble(),
          y.toDouble(),
          viewportWidth: width,
          viewportHeight: height,
        );
        if (center.dx < -tileW * 1.4 ||
            center.dx > width + tileW * 1.4 ||
            center.dy < -tileH * 2.0 ||
            center.dy > height + tileH * 2.5) {
          continue;
        }
        _drawGroundDiamond(canvas, center, hw, hh, x, y);
      }
    }

    // 4. Pass B: Depth-sorted 3D Decor & Gameplay Nodes (back to front)
    final WorldTileType? filter = game._activeFilter;
    final MapCoord? selected = game._selectedCoord;

    for (int d = minDepth; d <= maxDepth; d++) {
      for (int x = minX; x <= maxX; x++) {
        final int y = d - x;
        if (y < minY || y > maxY) {
          continue;
        }
        final Offset center = game.tileCenterToScreen(
          x.toDouble(),
          y.toDouble(),
          viewportWidth: width,
          viewportHeight: height,
        );
        if (center.dx < -tileW * 1.6 ||
            center.dx > width + tileW * 1.6 ||
            center.dy < -tileH * 2.2 ||
            center.dy > height + tileH * 3.5) {
          continue;
        }

        final WorldMapTile? tile = game._tilesByKey['${x}_$y'];
        final bool hiddenByRelocation = tile != null &&
            tile.tileType == WorldTileType.playerHq &&
            game.shouldSuppressStaticTile(tile.coord);
        if (tile != null &&
            tile.tileType != WorldTileType.empty &&
            !hiddenByRelocation &&
            game._renderableTileKeys.contains('${x}_$y')) {
          final bool dimmed = filter != null && tile.tileType != filter;
          _drawGameplayNode(
            canvas: canvas,
            center: center,
            hw: hw,
            hh: hh,
            tileW: tileW,
            tileH: tileH,
            tile: tile,
            dimmed: dimmed,
          );
        } else if (!WorldMapGeography.isCapitalPlaza(x, y) &&
            !game._blockedDecorKeys.contains('${x}_$y')) {
          _drawEmptyTileDecor(canvas, center, tileW, tileH, x, y);
        }

        if (selected != null && selected.x == x && selected.y == y) {
          _drawIsometricSelection(canvas, center, hw, hh);
        }
      }
    }

    // 5. Pass C: Active Marches & Convoys on Top
    _drawActiveMarches(
      canvas: canvas,
      width: width,
      height: height,
    );

    // 6. Pass D: Sovereign Relocation Portals, Beams, & Shockwaves
    _drawRelocationFxLayer(
      canvas: canvas,
      width: width,
      height: height,
      tileW: tileW,
      tileH: tileH,
    );
  }

  void _drawRelocationFxLayer({
    required Canvas canvas,
    required double width,
    required double height,
    required double tileW,
    required double tileH,
  }) {
    final RelocationCameraTrack? track = game._cameraTrack;
    if (track != null && track.warpStreakIntensity > 0.02) {
      WorldMapRelocationRenderer.renderWarpStreaks(
        canvas: canvas,
        width: width,
        height: height,
        intensity: track.warpStreakIntensity,
      );
    }

    for (final ActiveRelocationFx fx in game._relocationFxList) {
      final MapCoord? fromC = fx.event.fromCoord;
      final MapCoord? toC = fx.event.toCoord;
      final Offset? fromPx = fromC == null
          ? null
          : game.tileCenterToScreen(
              fromC.x.toDouble(),
              fromC.y.toDouble(),
              viewportWidth: width,
              viewportHeight: height,
            );
      final Offset? toPx = toC == null
          ? null
          : game.tileCenterToScreen(
              toC.x.toDouble(),
              toC.y.toDouble(),
              viewportWidth: width,
              viewportHeight: height,
            );
      final bool isMine = fx.event.ownerUserId == game._currentUserId ||
          (toC != null && toC == game._myHqCoord);
      final bool sameAlliance = !isMine &&
          game._myAllianceTag != null &&
          game._myAllianceTag!.isNotEmpty &&
          (fx.event.arrivedTile?.allianceTag ??
                  fx.event.departedTile?.allianceTag) ==
              game._myAllianceTag;
      final Color accent = isMine
          ? AppColors.neonTechAccent
          : (sameAlliance ? AppColors.statusSuccess : AppColors.goldPrimary);

      WorldMapRelocationRenderer.renderEffect(
        canvas: canvas,
        fx: fx,
        fromCenter: fromPx,
        toCenter: toPx,
        tileW: tileW,
        tileH: tileH,
        hqSprite: game.resolveHqSprite(fx.event.hqLevel),
        accentColor: accent,
        serverNowUtc: game._serverNowUtc,
      );
    }
  }

  void _drawTerrainBackdrop(
    Canvas canvas,
    double width,
    double height,
    double tileW,
    double tileH,
  ) {
    final ui.Image? terrainImg = game._terrainImage;
    if (terrainImg != null) {
      final Offset origin = game.tileCenterToScreen(
        0,
        0,
        viewportWidth: width,
        viewportHeight: height,
      );
      final double scale = 0.85 * game._zoom;
      final Float64List matrix = Float64List.fromList(<double>[
        scale, 0.0, 0.0, 0.0,
        0.0, scale, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        0.0, 0.0, 0.0, 1.0,
      ]);
      // Offset translation in post-scale coordinates by transforming canvas around origin
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      final Paint p = Paint()
        ..shader = ui.ImageShader(
          terrainImg,
          TileMode.repeated,
          TileMode.repeated,
          matrix,
        );
      canvas.drawRect(
        Rect.fromLTWH(-origin.dx, -origin.dy, width, height),
        p,
      );
      canvas.restore();
      return;
    }

      // Soft natural turf fallback gradient for headless tests / load frame
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF2B3B1E),
            Color(0xFF364A25),
            Color(0xFF25341B),
          ],
        ).createShader(Rect.fromLTWH(0, 0, width, height)),
    );
  }

  Path _diamondPath(Offset c, double hw, double hh) {
    return Path()
      ..moveTo(c.dx, c.dy - hh)
      ..lineTo(c.dx + hw, c.dy)
      ..lineTo(c.dx, c.dy + hh)
      ..lineTo(c.dx - hw, c.dy)
      ..close();
  }

  void _drawGroundDiamond(
    Canvas canvas,
    Offset center,
    double hw,
    double hh,
    int x,
    int y,
  ) {
    final Path diamond = _diamondPath(center, hw, hh);
    final WorldBiomeRegion region = WorldMapGeography.regionAt(x, y);

    // Subtle atmospheric biome warmth tint without breaking natural terrain photo texture
    final double biomeAlpha = game._zoom < 0.42 ? 0.045 : 0.07;
    canvas.drawPath(
      diamond,
      Paint()..color = region.color.withValues(alpha: biomeAlpha),
    );

    final bool isPlaza = WorldMapGeography.isCapitalPlaza(x, y);
    final bool isWater = WorldMapGeography.isWaterway(x, y);
    final bool isRoad = WorldMapGeography.isRoad(x, y);
    final bool isBridge = WorldMapGeography.isBridge(x, y);

    if (isPlaza) {
      final Rect plazaRect =
          Rect.fromCenter(center: center, width: hw * 1.9, height: hh * 1.9);
      canvas.drawOval(
        plazaRect,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              const Color(0xFF423A2B).withValues(alpha: 0.85),
              const Color(0xFF2A261E).withValues(alpha: 0.45),
              const Color(0x00000000),
            ],
          ).createShader(plazaRect),
      );
    } else if (isWater) {
      // Continuous connected river stream across neighboring water cells (no blue dots or slashes)
      final Paint bankPaint = Paint()
        ..color = const Color(0xFF3E4E2D).withValues(alpha: 0.72)
        ..strokeWidth = hh * 1.18
        ..strokeCap = StrokeCap.round;
      final Paint streamPaint = Paint()
        ..color = const Color(0xFF174E6B).withValues(alpha: 0.88)
        ..strokeWidth = hh * 0.78
        ..strokeCap = StrokeCap.round;

      final List<Offset> neighborOffsets = <Offset>[];
      if (WorldMapGeography.isWaterway(x + 1, y)) {
        neighborOffsets.add(Offset(center.dx + hw * 0.52, center.dy + hh * 0.52));
      }
      if (WorldMapGeography.isWaterway(x - 1, y)) {
        neighborOffsets.add(Offset(center.dx - hw * 0.52, center.dy - hh * 0.52));
      }
      if (WorldMapGeography.isWaterway(x, y + 1)) {
        neighborOffsets.add(Offset(center.dx - hw * 0.52, center.dy + hh * 0.52));
      }
      if (WorldMapGeography.isWaterway(x, y - 1)) {
        neighborOffsets.add(Offset(center.dx + hw * 0.52, center.dy - hh * 0.52));
      }

      for (final Offset edgePt in neighborOffsets) {
        canvas.drawLine(center, edgePt, bankPaint);
      }
      for (final Offset edgePt in neighborOffsets) {
        canvas.drawLine(center, edgePt, streamPaint);
      }
    }

    if (isRoad) {
      final bool horizontalAlongX = y == 100;
      final bool horizontalAlongY = x == 100;

      if (horizontalAlongX) {
        final Offset a = Offset(center.dx - hw * 0.52, center.dy - hh * 0.52);
        final Offset b = Offset(center.dx + hw * 0.52, center.dy + hh * 0.52);
        _drawPavedSegment(canvas, a, b, hw * 0.24, isBridge: isBridge);
      }
      if (horizontalAlongY) {
        final Offset a = Offset(center.dx + hw * 0.52, center.dy - hh * 0.52);
        final Offset b = Offset(center.dx - hw * 0.52, center.dy + hh * 0.52);
        _drawPavedSegment(canvas, a, b, hw * 0.24, isBridge: isBridge);
      }
    }
  }

  void _drawPavedSegment(
    Canvas canvas,
    Offset a,
    Offset b,
    double roadWidth, {
    required bool isBridge,
  }) {
    if (isBridge) {
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = const Color(0xFF5D4C38).withValues(alpha: 0.85)
          ..strokeWidth = roadWidth * 1.15
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = const Color(0xFF9E8763).withValues(alpha: 0.85)
          ..strokeWidth = roadWidth * 0.72
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = const Color(0xFF4F462F).withValues(alpha: 0.24)
        ..strokeWidth = roadWidth * 1.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = const Color(0xFF7B6B4D).withValues(alpha: 0.34)
        ..strokeWidth = roadWidth * 0.72
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawEmptyTileDecor(
    Canvas canvas,
    Offset center,
    double tileW,
    double tileH,
    int x,
    int y,
  ) {
    if (game._zoom < 0.48) {
      return;
    }
    final WorldDecorKind kind = WorldMapGeography.decorKindAt(x, y);
    if (kind == WorldDecorKind.none) {
      return;
    }

    final Offset relOff = WorldMapGeography.decorOffsetAt(x, y);
    final double scale = WorldMapGeography.decorScaleAt(x, y);
    final Offset drawCenter = Offset(
      center.dx + relOff.dx * tileW,
      center.dy + relOff.dy * tileH,
    );

    if (kind == WorldDecorKind.forest) {
      final Sprite? forest = game._forestPropSprite;
      if (forest != null) {
        final double extent = tileW * 0.60 * scale;
        _drawSoftContactShadow(
          canvas: canvas,
          center: Offset(drawCenter.dx, drawCenter.dy + tileH * 0.16),
          width: extent * 0.74,
          height: extent * 0.28,
          opacity: 0.24,
        );
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: forest,
          groundAnchor: Offset(drawCenter.dx, drawCenter.dy + tileH * 0.30),
          extent: extent,
          opacity: 0.96,
        );
      }
      return;
    }

    if (kind == WorldDecorKind.mountain) {
      final Sprite? mountain = game._mountainPropSprite;
      if (mountain != null) {
        final double extent = tileW * 0.68 * scale;
        _drawSoftContactShadow(
          canvas: canvas,
          center: Offset(drawCenter.dx, drawCenter.dy + tileH * 0.16),
          width: extent * 0.78,
          height: extent * 0.28,
          opacity: 0.26,
        );
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: mountain,
          groundAnchor: Offset(drawCenter.dx, drawCenter.dy + tileH * 0.30),
          extent: extent,
          opacity: 0.96,
        );
      }
      return;
    }
  }

  void _drawGameplayNode({
    required Canvas canvas,
    required Offset center,
    required double hw,
    required double hh,
    required double tileW,
    required double tileH,
    required WorldMapTile tile,
    required bool dimmed,
  }) {
    final double opacity = dimmed ? 0.28 : 1.0;

    if (tile.tileType == WorldTileType.globalExchange) {
      // Pulsing golden sovereignty aura directly on ground
      final double pulse = 1.0 + 0.06 * math.sin(_pulseTime * 2.8);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + tileH * 0.14),
          width: tileW * 1.95 * pulse,
          height: tileH * 1.55 * pulse,
        ),
        Paint()..color = AppColors.goldBright.withValues(alpha: 0.14 * opacity),
      );
      if (game._zoom < 0.72) {
        canvas.drawPath(
          _diamondPath(center, hw * 1.38, hh * 1.38),
          Paint()
            ..color = AppColors.goldBright.withValues(alpha: 0.62 * opacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }

      final Sprite? exSprite = game._tileSprites[WorldTileType.globalExchange];
      if (exSprite != null) {
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: exSprite,
          groundAnchor: Offset(center.dx, center.dy + tileH * 0.56),
          extent: tileW * 2.15,
          opacity: opacity,
        );
      } else {
        _drawVectorFallbackNode(
          canvas: canvas,
          center: center,
          tileW: tileW,
          color: AppColors.goldBright,
          opacity: opacity,
        );
      }

      _drawSovereignNameplate(
        canvas: canvas,
        anchor: Offset(center.dx, center.dy + tileH * 0.58),
        level: 30,
        title: game._isArabic ? 'العاصمة الملكية' : 'Royal Capital',
        badgeColor: AppColors.goldBright,
        textColor: AppColors.goldBright,
        borderColor: AppColors.goldBright,
        opacity: opacity,
      );
      return;
    }

    if (tile.tileType == WorldTileType.regionalCity) {
      final Sprite? citySprite =
          game._tileSprites[WorldTileType.regionalCity] ??
              game._tileSprites[WorldTileType.allianceBase];
      canvas.drawPath(
        _diamondPath(center, hw * 1.18, hh * 1.18),
        Paint()..color = AppColors.goldPrimary.withValues(alpha: 0.14 * opacity),
      );
      if (citySprite != null) {
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: citySprite,
          groundAnchor: Offset(center.dx, center.dy + tileH * 0.50),
          extent: tileW * 1.65,
          opacity: opacity,
        );
      } else {
        _drawVectorFallbackNode(
          canvas: canvas,
          center: center,
          tileW: tileW,
          color: AppColors.goldPrimary,
          opacity: opacity,
        );
      }
      final String cityName = tile.ownerName?.isNotEmpty == true
          ? tile.ownerName!
          : (game._isArabic ? 'مدينة إقليمية' : 'Regional City');
      final String? tag = tile.allianceTag;
      _drawSovereignNameplate(
        canvas: canvas,
        anchor: Offset(center.dx, center.dy + tileH * 0.56),
        level: tile.level,
        title: tag != null && tag.isNotEmpty ? '[$tag] $cityName' : cityName,
        badgeColor: AppColors.goldPrimary,
        textColor: AppColors.textPrimary,
        borderColor: AppColors.goldPrimary,
        opacity: opacity,
      );
      return;
    }

    if (tile.tileType == WorldTileType.playerHq) {
      final bool isMine =
          tile.isOwnedBy(game._currentUserId) || tile.coord == game._myHqCoord;
      final bool isSameAlliance = !isMine &&
          game._myAllianceTag != null &&
          game._myAllianceTag!.isNotEmpty &&
          tile.allianceTag == game._myAllianceTag;
      final Color accent = isMine
          ? AppColors.neonTechAccent
          : (isSameAlliance ? AppColors.statusSuccess : AppColors.goldPrimary);

      // Ground territory diamond outline (NO enclosing circle!)
      final bool zoomedOutBeacon = game._zoom < 0.72;
      final Path plotDiamond = _diamondPath(center, hw * 0.96, hh * 0.96);
      canvas.drawPath(
        plotDiamond,
        Paint()
          ..color = accent.withValues(
            alpha: (zoomedOutBeacon ? (isMine ? 0.24 : 0.14) : (isMine ? 0.14 : 0.08)) *
                opacity,
          ),
      );
      canvas.drawPath(
        plotDiamond,
        Paint()
          ..color = accent.withValues(
            alpha: (zoomedOutBeacon ? (isMine ? 0.95 : 0.72) : (isMine ? 0.85 : 0.45)) *
                opacity,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = zoomedOutBeacon ? (isMine ? 2.4 : 1.7) : (isMine ? 2.0 : 1.3),
      );

      // Subtle tucked contact shadow beneath HQ plinth (no hard dark oval below base)
      _drawSoftContactShadow(
        canvas: canvas,
        center: Offset(center.dx, center.dy + tileH * 0.18),
        width: tileW * 0.76,
        height: tileH * 0.32,
        opacity: 0.28 * opacity,
      );

      final Sprite? hqSprite = _resolveHqSprite(tile.level);
      if (hqSprite != null) {
        final double extent =
            tile.level >= 20 ? tileW * 1.12 : (tile.level >= 10 ? tileW * 1.00 : tileW * 0.90);
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: hqSprite,
          groundAnchor: Offset(center.dx, center.dy + tileH * 0.44),
          extent: extent,
          opacity: opacity,
        );
      } else {
        _drawVectorFallbackNode(
          canvas: canvas,
          center: center,
          tileW: tileW * 0.85,
          color: accent,
          opacity: opacity,
        );
      }

      // 3D Translucent Cyan Peace Shield Dome when active
      if (tile.isProtectedAt(game._serverNowUtc)) {
        final double domeW = tileW * 0.98;
        final double domeH = tileW * 0.72;
        final Rect domeRect = Rect.fromCenter(
          center: Offset(center.dx, center.dy - tileH * 0.25),
          width: domeW,
          height: domeH,
        );
        canvas.drawOval(
          domeRect,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.25, -0.35),
              colors: <Color>[
                const Color(0xFF7DD3FC).withValues(alpha: 0.06 * opacity),
                const Color(0xFF38BDF8).withValues(alpha: 0.26 * opacity),
              ],
            ).createShader(domeRect),
        );
        canvas.drawOval(
          domeRect,
          Paint()
            ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.58 * opacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }

      final String rawName = (tile.ownerName != null && tile.ownerName!.isNotEmpty)
          ? tile.ownerName!
          : (game._isArabic ? 'قائد' : 'Commander');
      final String displayLabel =
          (tile.allianceTag != null && tile.allianceTag!.isNotEmpty)
              ? '[${tile.allianceTag}] $rawName'
              : rawName;

      _drawSovereignNameplate(
        canvas: canvas,
        anchor: Offset(center.dx, center.dy + tileH * 0.42),
        level: tile.level,
        title: displayLabel,
        badgeColor: accent,
        textColor: AppColors.textPrimary,
        borderColor: accent,
        opacity: opacity,
      );
      return;
    }

    if (tile.tileType == WorldTileType.camp) {
      final bool isMine = tile.isOwnedBy(game._currentUserId);
      final bool isSameAlliance = !isMine &&
          game._myAllianceTag != null &&
          game._myAllianceTag!.isNotEmpty &&
          tile.allianceTag == game._myAllianceTag;
      final Color campColor = isMine
          ? AppColors.neonTechAccent
          : (isSameAlliance ? AppColors.statusSuccess : const Color(0xFF10B981));

      // Subtle tucked ground shadow under camp tent base
      _drawSoftContactShadow(
        canvas: canvas,
        center: Offset(center.dx, center.dy + tileH * 0.16),
        width: tileW * 0.64,
        height: tileH * 0.28,
        opacity: 0.24 * opacity,
      );

      final Sprite? campSprite = game._campTentSprite;
      if (campSprite != null) {
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: campSprite,
          groundAnchor: Offset(center.dx, center.dy + tileH * 0.42),
          extent: tileW * 0.74,
          opacity: opacity,
        );
      } else {
        final double tentW = tileW * 0.36;
        final double tentH = tileH * 0.42;
        final Path tent = Path()
          ..moveTo(center.dx, center.dy - tentH)
          ..lineTo(center.dx + tentW * 0.52, center.dy + tentH * 0.28)
          ..lineTo(center.dx - tentW * 0.52, center.dy + tentH * 0.28)
          ..close();
        canvas.drawPath(
          tent,
          Paint()..color = campColor.withValues(alpha: 0.48 * opacity),
        );
        canvas.drawPath(
          tent,
          Paint()
            ..color = campColor.withValues(alpha: 0.95 * opacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }

      final String campOwner = (tile.ownerName != null && tile.ownerName!.isNotEmpty)
          ? tile.ownerName!
          : (game._isArabic ? 'معسكر' : 'Camp');
      final String campLabel =
          (tile.allianceTag != null && tile.allianceTag!.isNotEmpty)
              ? '[${tile.allianceTag}] $campOwner'
              : campOwner;

      _drawSovereignNameplate(
        canvas: canvas,
        anchor: Offset(center.dx, center.dy + tileH * 0.40),
        level: tile.level,
        title: campLabel,
        badgeColor: campColor,
        textColor: AppColors.textPrimary,
        borderColor: campColor,
        opacity: opacity,
      );
      return;
    }

    // Resource & Rival PvE nodes — planted flush on grass with soft tucked AO (no floating dark oval!)
    final Color nodeAccent = tile.tileType.accentColor;
    _drawSoftContactShadow(
      canvas: canvas,
      center: Offset(center.dx, center.dy + tileH * 0.18),
      width: tileW * 0.68,
      height: tileH * 0.28,
      opacity: 0.24 * opacity,
    );

    final Sprite? nodeSprite = game._tileSprites[tile.tileType];
    if (nodeSprite != null) {
      _renderSpriteBottomAnchored(
        canvas: canvas,
        sprite: nodeSprite,
        groundAnchor: Offset(center.dx, center.dy + tileH * 0.43),
        extent: tileW * 0.78,
        opacity: opacity,
      );
    } else {
      _drawVectorFallbackNode(
        canvas: canvas,
        center: center,
        tileW: tileW * 0.7,
        color: nodeAccent,
        opacity: opacity,
      );
    }

    _drawCompactResourceBadge(
      canvas: canvas,
      anchor: Offset(center.dx, center.dy + tileH * 0.44),
      level: tile.level,
      accentColor: nodeAccent,
      fillRatio: tile.tileType.isMine ? tile.resourceFillRatio : null,
      opacity: opacity,
    );

    if (tile.tileType.isMine && tile.isOccupiedAt(game._serverNowUtc)) {
      final Color occColor = tile.isOccupiedBy(game._currentUserId, game._serverNowUtc)
          ? AppColors.statusSuccess
          : AppColors.statusWarning;
      final double pulse = 0.65 + 0.35 * math.sin(_pulseTime * 4.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + tileH * 0.22),
          width: tileW * 0.84,
          height: tileH * 0.44,
        ),
        Paint()
          ..color = occColor.withValues(alpha: pulse * 0.55 * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    } else if (tile.tileType == WorldTileType.rebelCamp) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + tileH * 0.24),
          width: tileW * 0.86,
          height: tileH * 0.44,
        ),
        Paint()..color = AppColors.statusDanger.withValues(alpha: 0.14 * opacity),
      );
    }
  }

  Sprite? _resolveHqSprite(int level) => game.resolveHqSprite(level);

  void _drawSoftContactShadow({
    required Canvas canvas,
    required Offset center,
    required double width,
    required double height,
    required double opacity,
  }) {
    final Rect shadowRect = Rect.fromCenter(
      center: center,
      width: width,
      height: height,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF030705).withValues(alpha: opacity),
            const Color(0xFF030705).withValues(alpha: 0.0),
          ],
          stops: const <double>[0.18, 1.0],
        ).createShader(shadowRect),
    );
  }

  void _renderSpriteBottomAnchored({
    required Canvas canvas,
    required Sprite sprite,
    required Offset groundAnchor,
    required double extent,
    required double opacity,
  }) {
    final Rect dst = Rect.fromLTWH(
      groundAnchor.dx - extent * 0.5,
      groundAnchor.dy - extent,
      extent,
      extent,
    );
    sprite.render(
      canvas,
      position: Vector2(dst.left, dst.top),
      size: Vector2(dst.width, dst.height),
      overridePaint: Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity),
    );
  }

  void _drawVectorFallbackNode({
    required Canvas canvas,
    required Offset center,
    required double tileW,
    required Color color,
    required double opacity,
  }) {
    final Rect r = Rect.fromCenter(
      center: Offset(center.dx, center.dy - tileW * 0.14),
      width: tileW * 0.34,
      height: tileW * 0.42,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(6)),
      Paint()..color = color.withValues(alpha: 0.35 * opacity),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(6)),
      Paint()
        ..color = color.withValues(alpha: 0.9 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  void _drawSovereignNameplate({
    required Canvas canvas,
    required Offset anchor,
    required int level,
    required String title,
    required Color badgeColor,
    required Color textColor,
    required Color borderColor,
    required double opacity,
  }) {
    if (game._zoom < 0.72) {
      return;
    }

    final TextPainter lvlPainter = _getCachedText(
      text: '$level',
      color: AppColors.bgNightSky.withValues(alpha: opacity),
      fontSize: 9.5,
      weight: FontWeight.w800,
    );
    final String clippedTitle =
        title.length > 18 ? '${title.substring(0, 17)}...' : title;
    final TextPainter namePainter = _getCachedText(
      text: clippedTitle,
      color: textColor.withValues(alpha: opacity),
      fontSize: 10.0,
      weight: FontWeight.w700,
    );

    final double lvlBoxW = math.max(18.0, lvlPainter.width + 8.0);
    final double plateH = math.max(18.0, namePainter.height + 5.0);
    final double totalW = lvlBoxW + namePainter.width + 12.0;
    final double left = anchor.dx - totalW * 0.5;
    final double top = anchor.dy - plateH * 0.5;

    final Rect plateRect = Rect.fromLTWH(left, top, totalW, plateH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(plateRect, const Radius.circular(5)),
      Paint()..color = const Color(0xE60A101B).withValues(alpha: 0.90 * opacity),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(plateRect, const Radius.circular(5)),
      Paint()
        ..color = borderColor.withValues(alpha: 0.78 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    final Rect lvlRect = Rect.fromLTWH(left, top, lvlBoxW, plateH);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        lvlRect,
        topLeft: const Radius.circular(5),
        bottomLeft: const Radius.circular(5),
      ),
      Paint()..color = badgeColor.withValues(alpha: 0.96 * opacity),
    );

    lvlPainter.paint(
      canvas,
      Offset(
        lvlRect.center.dx - lvlPainter.width * 0.5,
        lvlRect.center.dy - lvlPainter.height * 0.5,
      ),
    );
    namePainter.paint(
      canvas,
      Offset(
        left + lvlBoxW + 6.0,
        top + (plateH - namePainter.height) * 0.5,
      ),
    );
  }

  void _drawCompactResourceBadge({
    required Canvas canvas,
    required Offset anchor,
    required int level,
    required Color accentColor,
    required double? fillRatio,
    required double opacity,
  }) {
    if (game._zoom < 0.70) {
      return;
    }

    final TextPainter lvlPainter = _getCachedText(
      text: '$level',
      color: AppColors.textPrimary.withValues(alpha: opacity),
      fontSize: 9.5,
      weight: FontWeight.w800,
    );
    final double w = math.max(22.0, lvlPainter.width + 10.0);
    final double h = math.max(16.0, lvlPainter.height + 4.0);
    final Rect box = Rect.fromCenter(center: anchor, width: w, height: h);

    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(4)),
      Paint()..color = const Color(0xEB0B121E).withValues(alpha: 0.92 * opacity),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(4)),
      Paint()
        ..color = accentColor.withValues(alpha: 0.85 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    lvlPainter.paint(
      canvas,
      Offset(box.center.dx - lvlPainter.width * 0.5, box.center.dy - lvlPainter.height * 0.5),
    );

    if (fillRatio != null) {
      final double barW = math.max(w + 6.0, 28.0);
      final Rect barBg = Rect.fromLTWH(
        anchor.dx - barW * 0.5,
        box.bottom + 2.5,
        barW,
        3.0,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(barBg, const Radius.circular(2)),
        Paint()..color = const Color(0xFF060B12).withValues(alpha: 0.85 * opacity),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(barBg.left, barBg.top, barW * fillRatio, 3.0),
          const Radius.circular(2),
        ),
        Paint()..color = accentColor.withValues(alpha: 0.92 * opacity),
      );
    }
  }

  TextPainter _getCachedText({
    required String text,
    required Color color,
    required double fontSize,
    required FontWeight weight,
  }) {
    final String key = '$text|${color.toARGB32()}|$fontSize|${weight.value}';
    TextPainter? cached = _labelCache[key];
    if (cached != null) {
      return cached;
    }
    if (_labelCache.length > 250) {
      _labelCache.clear();
    }
    cached = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: weight,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    _labelCache[key] = cached;
    return cached;
  }

  void _drawIsometricSelection(
    Canvas canvas,
    Offset center,
    double hw,
    double hh,
  ) {
    final double pulse = 0.72 + 0.28 * math.sin(_pulseTime * 5.0);
    final Path dia = _diamondPath(center, hw * 1.03, hh * 1.03);
    canvas.drawPath(
      dia,
      Paint()..color = AppColors.goldBright.withValues(alpha: 0.14 * pulse),
    );
    canvas.drawPath(
      dia,
      Paint()
        ..color = AppColors.goldBright.withValues(alpha: pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
  }

  void _drawActiveMarches({
    required Canvas canvas,
    required double width,
    required double height,
  }) {
    final List<WorldMarch> marches = game._activeMarches;
    if (marches.isEmpty) {
      return;
    }

    final DateTime nowUtc = game._serverNowUtc;
    for (final WorldMarch march in marches) {
      if (!march.isActive) {
        continue;
      }

      final Offset originPx = game.tileCenterToScreen(
        march.origin.x.toDouble(),
        march.origin.y.toDouble(),
        viewportWidth: width,
        viewportHeight: height,
      );
      final Offset targetPx = game.tileCenterToScreen(
        march.target.x.toDouble(),
        march.target.y.toDouble(),
        viewportWidth: width,
        viewportHeight: height,
      );

      if (march.isGathering || march.isCamping) {
        final Color ringColor =
            march.isCamping ? const Color(0xFF10B981) : AppColors.statusSuccess;
        final double pulseR = 16.0 + 4.0 * math.sin(_pulseTime * 5.0);
        canvas.drawCircle(
          targetPx,
          pulseR,
          Paint()..color = ringColor.withValues(alpha: 0.25),
        );
        canvas.drawCircle(
          targetPx,
          pulseR,
          Paint()
            ..color = ringColor.withValues(alpha: 0.9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        continue;
      }

      final bool isReturning = march.status == 'returning';
      final Offset fromPx = isReturning ? targetPx : originPx;
      final Offset toPx = isReturning ? originPx : targetPx;
      final Offset delta = toPx - fromPx;
      final double distance = delta.distance;
      final Color accent = march.marchType.accentColor;

      if (distance > 4.0) {
        canvas.drawLine(
          fromPx,
          toPx,
          Paint()
            ..color = accent.withValues(alpha: 0.22)
            ..strokeWidth = 3.0,
        );

        final Offset unitDir = delta / distance;
        const double dashStep = 20.0;
        final double phase = (_pulseTime * 42.0) % dashStep;
        for (double d = phase; d < distance; d += dashStep) {
          final double dEnd = math.min(d + 9.0, distance);
          canvas.drawLine(
            fromPx + unitDir * d,
            fromPx + unitDir * dEnd,
            Paint()
              ..color = accent.withValues(alpha: 0.85)
              ..strokeWidth = 2.5
              ..strokeCap = StrokeCap.round,
          );
        }
      }

      final double progress = march.progressAt(nowUtc);
      final Offset markerPos = Offset.lerp(fromPx, toPx, progress) ?? fromPx;
      final double angle = math.atan2(delta.dy, delta.dx);

      // Pulsing destination reticle at target when outbound
      if (!isReturning) {
        final double targetRingR = 11.0 + 3.0 * math.sin(_pulseTime * 6.0);
        canvas.drawCircle(
          toPx,
          targetRingR,
          Paint()
            ..color = accent.withValues(alpha: 0.65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }

      // Fiery clash / impact VFX when attack or rally reaches target
      if (!isReturning &&
          progress >= 0.90 &&
          (march.marchType == MarchType.attack ||
              march.marchType == MarchType.rally)) {
        _drawClashImpactVfx(canvas, toPx);
      }

      // Ground aura under formation
      final double auraR =
          (march.marchType == MarchType.rally ? 26.0 : 21.0) +
              2.5 * math.sin(_pulseTime * 4.5);
      canvas.drawCircle(
        markerPos,
        auraR,
        Paint()..color = accent.withValues(alpha: 0.18),
      );

      // Draw animated multi-unit formation oriented along march direction
      canvas.save();
      canvas.translate(markerPos.dx, markerPos.dy);
      canvas.rotate(angle);

      // Staggered animated dust / contrail puffs behind formation
      _drawMarchTrailPuffs(
        canvas,
        isAirborne: march.marchType == MarchType.spy,
        accent: accent,
      );

      switch (march.marchType) {
        case MarchType.spy:
          _drawReconDroneFormation(canvas, accent: accent);
        case MarchType.gather:
          _drawSupplyConvoyFormation(
            canvas,
            accent: accent,
            hasLoot: isReturning,
          );
        case MarchType.attack:
        case MarchType.rally:
        case MarchType.camp:
          _drawArmoredArmyFormation(
            canvas,
            accent: accent,
            isRally: march.marchType == MarchType.rally,
          );
      }
      canvas.restore();

      // Waving Commander Pennant & Live Tactical Nameplate above formation
      _drawMarchBannerAndLabel(
        canvas,
        pos: markerPos,
        march: march,
        nowUtc: nowUtc,
        isReturning: isReturning,
        accent: accent,
      );
    }
  }

  void _drawMarchTrailPuffs(
    Canvas canvas, {
    required bool isAirborne,
    required Color accent,
  }) {
    for (int i = 0; i < 4; i++) {
      final double t = ((_pulseTime * 2.4) + (i * 0.25)) % 1.0;
      final double x = -14.0 - (t * 22.0);
      final double y = math.sin((_pulseTime * 6.0) + i * 1.9) * 3.0;
      final double r = isAirborne ? (2.2 * (1.0 - t * 0.6)) : (2.6 + t * 4.2);
      final double alpha = (1.0 - t) * (isAirborne ? 0.55 : 0.34);
      final Color puffColor = isAirborne
          ? accent.withValues(alpha: alpha)
          : const Color(0xFFD6C7A3).withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), r, Paint()..color = puffColor);
    }
  }

  void _drawArmoredArmyFormation(
    Canvas canvas, {
    required Color accent,
    required bool isRally,
  }) {
    final double bob = math.sin(_pulseTime * 11.0) * 1.1;
    final Paint shadowPaint = Paint()
      ..color = const Color(0xFF000000).withValues(alpha: 0.40);
    final Paint hullDark = Paint()..color = const Color(0xFF283447);
    final Paint hullArmor = Paint()..color = const Color(0xFF42546E);
    final Paint treadPaint = Paint()..color = const Color(0xFF141B26);
    final Paint accentPaint = Paint()..color = accent;
    final Paint outlinePaint = Paint()
      ..color = const Color(0xFF0A0E17)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    // 1. Two flanking armored infantry/APC escorts (rear-left & rear-right)
    for (final double side in const <double>[-1.0, 1.0]) {
      final double ex = -12.0 + (side * bob * 0.6);
      final double ey = side * 11.5;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(ex - 1, ey + 2), width: 13, height: 8),
        shadowPaint,
      );
      final RRect apc = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(ex, ey), width: 11.5, height: 6.5),
        const Radius.circular(2.0),
      );
      canvas.drawRRect(apc, hullDark);
      canvas.drawRRect(apc, outlinePaint);
      // Accent stripe + tiny turret dot
      canvas.drawRect(
        Rect.fromCenter(center: Offset(ex + 1.2, ey), width: 3.5, height: 4.5),
        accentPaint,
      );

      // 2 marching infantry soldiers flanking each APC
      for (int s = 0; s < 2; s++) {
        final double sx = ex - 8.0 - (s * 4.5);
        final double sy = ey + (s.isEven ? -2.2 : 2.2) + (bob * (s.isEven ? 1 : -1));
        canvas.drawCircle(Offset(sx, sy), 2.3, Paint()..color = const Color(0xFF1F2937));
        canvas.drawCircle(Offset(sx + 0.5, sy), 1.4, accentPaint);
      }
    }

    // 2. Lead Heavy Battle Tank in front center
    final double tx = isRally ? 6.0 : 4.5;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(tx - 1, 2.5), width: 22, height: 14),
      shadowPaint,
    );
    // Tank tracks (top & bottom)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(tx, -5.8), width: 17.5, height: 3.2),
        const Radius.circular(1.4),
      ),
      treadPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(tx, 5.8), width: 17.5, height: 3.2),
        const Radius.circular(1.4),
      ),
      treadPaint,
    );
    // Tank main hull
    final RRect tankHull = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(tx, 0), width: 16.5, height: 10.0),
      const Radius.circular(2.4),
    );
    canvas.drawRRect(tankHull, hullArmor);
    canvas.drawRRect(tankHull, outlinePaint);
    // Accent chevron stripe on hull
    canvas.drawRect(
      Rect.fromCenter(center: Offset(tx - 4.0, 0), width: 2.5, height: 8.0),
      accentPaint,
    );
    // Cannon barrel
    canvas.drawLine(
      Offset(tx + 2.0, 0),
      Offset(tx + 14.5, 0),
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    // Tank turret
    canvas.drawCircle(Offset(tx + 0.5, 0), 4.4, hullDark);
    canvas.drawCircle(Offset(tx + 0.5, 0), 4.4, outlinePaint);
    canvas.drawCircle(Offset(tx + 0.5, 0), 2.1, accentPaint);
  }

  void _drawSupplyConvoyFormation(
    Canvas canvas, {
    required Color accent,
    required bool hasLoot,
  }) {
    final Paint shadowPaint = Paint()
      ..color = const Color(0xFF000000).withValues(alpha: 0.35);
    final Paint cabPaint = Paint()..color = const Color(0xFF334155);
    final Paint bedPaint = Paint()..color = const Color(0xFF1E293B);
    final Paint cratePaint = Paint()
      ..color = hasLoot ? AppColors.goldBright : accent;
    final Paint outlinePaint = Paint()
      ..color = const Color(0xFF0A0E17)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // 2 tandem armored cargo trucks
    for (final double ox in const <double>[6.0, -10.5]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(ox - 1, 2.0), width: 16, height: 9.5),
        shadowPaint,
      );
      // Flatbed cargo bay
      final RRect bed = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(ox - 2.2, 0), width: 9.5, height: 7.4),
        const Radius.circular(1.6),
      );
      canvas.drawRRect(bed, bedPaint);
      canvas.drawRRect(bed, outlinePaint);
      // Loaded resource crates
      canvas.drawRect(
        Rect.fromCenter(center: Offset(ox - 2.4, 0), width: 6.4, height: 4.8),
        cratePaint,
      );
      // Front armored cab
      final RRect cab = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(ox + 4.4, 0), width: 4.6, height: 6.8),
        const Radius.circular(1.5),
      );
      canvas.drawRRect(cab, cabPaint);
      canvas.drawRRect(cab, outlinePaint);
    }
  }

  void _drawReconDroneFormation(
    Canvas canvas, {
    required Color accent,
  }) {
    // Rotating radar sweep ring
    final double sweepR = 13.0 + 3.0 * math.sin(_pulseTime * 7.0);
    canvas.drawCircle(
      Offset.zero,
      sweepR,
      Paint()
        ..color = accent.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // Swept-wing stealth recon jet
    final Path wing = Path()
      ..moveTo(12.0, 0.0)
      ..lineTo(-5.0, 11.5)
      ..lineTo(-8.5, 9.0)
      ..lineTo(-3.5, 0.0)
      ..lineTo(-8.5, -9.0)
      ..lineTo(-5.0, -11.5)
      ..close();
    canvas.drawPath(wing, Paint()..color = const Color(0xFF1E293B));
    canvas.drawPath(
      wing,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    // Cockpit canopy glow
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(3.5, 0), width: 5.5, height: 2.6),
      Paint()..color = accent,
    );
  }

  void _drawClashImpactVfx(Canvas canvas, Offset center) {
    final double t = (_pulseTime * 3.2) % 1.0;
    final double ringR = 10.0 + (t * 18.0);
    canvas.drawCircle(
      center,
      ringR,
      Paint()
        ..color = const Color(0xFFFF6B35).withValues(alpha: (1.0 - t) * 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
    for (int i = 0; i < 6; i++) {
      final double a = (i * math.pi / 3.0) + (_pulseTime * 2.5);
      final double d = 6.0 + (t * 12.0);
      canvas.drawCircle(
        center + Offset(math.cos(a) * d, math.sin(a) * d),
        2.2 * (1.0 - t * 0.5),
        Paint()..color = AppColors.goldBright.withValues(alpha: 1.0 - t),
      );
    }
  }

  void _drawMarchBannerAndLabel(
    Canvas canvas, {
    required Offset pos,
    required WorldMarch march,
    required DateTime nowUtc,
    required bool isReturning,
    required Color accent,
  }) {
    // Small waving flagpole on top-left of formation
    final double wave = math.sin(_pulseTime * 9.0) * 2.0;
    final Offset poleBase = pos + const Offset(-10, -8);
    final Offset poleTop = poleBase + const Offset(0, -14);
    canvas.drawLine(
      poleBase,
      poleTop,
      Paint()
        ..color = AppColors.goldBright
        ..strokeWidth = 1.4,
    );
    final Path flag = Path()
      ..moveTo(poleTop.dx, poleTop.dy)
      ..lineTo(poleTop.dx + 10.0, poleTop.dy + 2.5 + wave * 0.4)
      ..lineTo(poleTop.dx, poleTop.dy + 6.0)
      ..close();
    canvas.drawPath(flag, Paint()..color = accent);

    // Compact tactical nameplate with countdown timer
    final DateTime endUtc =
        isReturning ? march.returnsAtUtc : march.arrivesAtUtc;
    final int remSecs =
        math.max(0, endUtc.toUtc().difference(nowUtc.toUtc()).inSeconds);
    final int mins = remSecs ~/ 60;
    final int secs = remSecs % 60;
    final String timerStr =
        '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    final String shortOwner = march.ownerName.trim().isEmpty
        ? timerStr
        : '${march.ownerName.trim()} · $timerStr';

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: shortOwner,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.rtl,
      maxLines: 1,
    )..layout(maxWidth: 130);

    final double pillW = tp.width + 12.0;
    final double pillH = tp.height + 5.0;
    final Rect pillRect = Rect.fromCenter(
      center: pos + const Offset(0, -28),
      width: pillW,
      height: pillH,
    );
    final RRect pillRRect =
        RRect.fromRectAndRadius(pillRect, const Radius.circular(6.0));
    canvas.drawRRect(
      pillRRect,
      Paint()..color = AppColors.bgNightSky.withValues(alpha: 0.84),
    );
    canvas.drawRRect(
      pillRRect,
      Paint()
        ..color = accent.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    tp.paint(
      canvas,
      Offset(
        pillRect.left + (pillW - tp.width) * 0.5,
        pillRect.top + (pillH - tp.height) * 0.5,
      ),
    );
  }
}
