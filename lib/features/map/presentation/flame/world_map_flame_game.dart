import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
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
  Sprite? _marchTankSprite;
  Sprite? _marchTankSpriteNe;
  Sprite? _marchApcSprite;
  Sprite? _marchApcSpriteNe;
  Sprite? _marchConvoySprite;
  Sprite? _marchConvoySpriteNe;
  Sprite? _marchReconJetSprite;
  Sprite? _marchReconJetSpriteNe;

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
        final ByteData data = await rootBundle.load(path);
        final ui.Codec codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(),
        );
        final ui.FrameInfo frame = await codec.getNextFrame();
        return Sprite(frame.image);
      } on Object catch (_) {
        return null;
      }
    }

    _hqTier1Sprite = await loadOptionalSprite(GameAssets.mapHqTier1);
    _hqTier2Sprite = await loadOptionalSprite(GameAssets.mapHqTier2);
    _hqTier3Sprite = await loadOptionalSprite(GameAssets.mapHqTier3);
    _forestPropSprite = await loadOptionalSprite(GameAssets.mapPropForest);
    _mountainPropSprite = await loadOptionalSprite(GameAssets.mapPropMountain);
    _campTentSprite = await loadOptionalSprite(GameAssets.mapCampTent);
    _marchTankSprite = await loadOptionalSprite(GameAssets.marchTank3d);
    _marchTankSpriteNe = await loadOptionalSprite(GameAssets.marchTank3dNe);
    _marchApcSprite = await loadOptionalSprite(GameAssets.marchApc3d);
    _marchApcSpriteNe = await loadOptionalSprite(GameAssets.marchApc3dNe);
    _marchConvoySprite = await loadOptionalSprite(GameAssets.marchConvoy3d);
    _marchConvoySpriteNe = await loadOptionalSprite(GameAssets.marchConvoy3dNe);
    _marchReconJetSprite = await loadOptionalSprite(GameAssets.marchReconJet3d);
    _marchReconJetSpriteNe =
        await loadOptionalSprite(GameAssets.marchReconJet3dNe);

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

    // Render all non-empty tiles consistently regardless of whether a filter
    // is active (never hide real database tiles behind spacing or thinning).
    for (final WorldMapTile tile in clutterCandidates) {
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

  /// Returns the live fractional tile coordinate of a march at [nowUtc].
  Offset liveTilePositionForMarch(WorldMarch march, DateTime nowUtc) {
    if (march.isGathering || march.status == 'camping') {
      return Offset(march.target.x.toDouble(), march.target.y.toDouble());
    }
    final double p = march.progressAt(nowUtc).clamp(0.0, 1.0);
    final double fromX = march.isReturning
        ? march.target.x.toDouble()
        : march.origin.x.toDouble();
    final double fromY = march.isReturning
        ? march.target.y.toDouble()
        : march.origin.y.toDouble();
    final double toX = march.isReturning
        ? march.origin.x.toDouble()
        : march.target.x.toDouble();
    final double toY = march.isReturning
        ? march.origin.y.toDouble()
        : march.target.y.toDouble();
    return Offset(
      fromX + (toX - fromX) * p,
      fromY + (toY - fromY) * p,
    );
  }

  /// Centers the camera smoothly on a fractional tile coordinate (used when
  /// focusing an active moving march).
  void centerOnFractionalCoord(double tx, double ty) {
    _cameraCenterX = tx.clamp(
      WorldMapConfig.minCoord.toDouble(),
      WorldMapConfig.maxCoord.toDouble(),
    );
    _cameraCenterY = ty.clamp(
      WorldMapConfig.minCoord.toDouble(),
      WorldMapConfig.maxCoord.toDouble(),
    );
  }

  /// Hit-tests active marches near [localPos] (prioritizing moving/returning
  /// marches first, and preferring the current player's own marches).
  WorldMarch? hitTestActiveMarch(
    Offset localPos,
    DateTime nowUtc, {
    String? preferredOwnerUserId,
    double hitRadius = 42.0,
    double? viewportWidth,
    double? viewportHeight,
  }) {
    WorldMarch? bestMatch;
    double bestScore = double.infinity;

    for (final WorldMarch march in _activeMarches) {
      if (!march.isActive) {
        continue;
      }
      // For stationary gathering/camping marches, let normal tile tap handle
      // the tile unless it's actively moving (marching/returning).
      if (!march.isMarching && !march.isReturning) {
        continue;
      }
      final Offset tilePos = liveTilePositionForMarch(march, nowUtc);
      final Offset screenPos = tileCenterToScreen(
        tilePos.dx,
        tilePos.dy,
        viewportWidth: viewportWidth,
        viewportHeight: viewportHeight,
      );
      final double dist = (screenPos - localPos).distance;
      if (dist <= hitRadius) {
        final bool isOwn = preferredOwnerUserId != null &&
            preferredOwnerUserId.isNotEmpty &&
            march.ownerUserId == preferredOwnerUserId;
        final double score = isOwn ? dist * 0.5 : dist;
        if (score < bestScore) {
          bestScore = score;
          bestMatch = march;
        }
      }
    }
    return bestMatch;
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
    final double tileW = baseTileWidth * _zoom;
    final double tileH = baseTileHeight * _zoom;
    final double hw = tileW * 0.5;
    final double hh = tileH * 0.5;

    // 1. Sprite-footprint hit-testing (front-to-back) so tapping ANYWHERE on a
    //    building/city/capital/resource sprite selects it reliably!
    if (_tilesByKey.isNotEmpty) {
      final List<WorldMapTile> candidates = _tilesByKey.values
          .where((WorldMapTile t) => t.tileType != WorldTileType.empty)
          .toList()
        ..sort((WorldMapTile a, WorldMapTile b) {
          final int depthCmp = (b.x + b.y).compareTo(a.x + a.y);
          return depthCmp != 0 ? depthCmp : b.y.compareTo(a.y);
        });

      for (final WorldMapTile tile in candidates) {
        final Offset center = tileCenterToScreen(
          tile.x.toDouble(),
          tile.y.toDouble(),
          viewportWidth: w,
          viewportHeight: h,
        );
        if (center.dx < -tileW * 2.5 ||
            center.dx > w + tileW * 2.5 ||
            center.dy < -tileH * 3.0 ||
            center.dy > h + tileH * 3.0) {
          continue;
        }
        final double extent = switch (tile.tileType) {
          WorldTileType.globalExchange => tileW * 2.15,
          WorldTileType.regionalCity => tileW * 1.48,
          WorldTileType.playerHq =>
            tile.level >= 20 ? tileW * 0.92 : tileW * 0.86,
          WorldTileType.allianceBase => tileW * 1.15,
          _ => tileW * 0.84,
        };
        final double groundY = center.dy + tileH * 0.56;
        final Rect hitRect = Rect.fromLTRB(
          center.dx - extent * 0.48,
          groundY - extent * 0.88,
          center.dx + extent * 0.48,
          groundY + tileH * 0.08,
        );
        if (hitRect.contains(localPos)) {
          return MapCoord(x: tile.x, y: tile.y);
        }
      }
    }

    // 2. Fallback: exact isometric ground tile diamond lookup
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
  double _marchParticleAccum = 0.0;
  final math.Random _rng = math.Random(77);
  final Map<String, TextPainter> _labelCache = <String, TextPainter>{};

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = math.min(dt, 0.05);
    _pulseTime += safeDt;
    game._advanceRelocationAnimations(safeDt);

    _marchParticleAccum += safeDt;
    if (_marchParticleAccum >= 0.22 &&
        game._activeMarches.isNotEmpty &&
        game.size.x > 0 &&
        game.size.y > 0) {
      _marchParticleAccum = 0.0;
      _emitFlameMarchParticles();
    }
  }

  void _emitFlameMarchParticles() {
    final DateTime nowUtc = game._serverNowUtc;
    final double w = game.size.x;
    final double h = game.size.y;
    final double scale = game._zoom.clamp(0.72, 1.32);

    for (final WorldMarch march in game._activeMarches) {
      if (!march.isActive || march.isGathering || march.isCamping) {
        continue;
      }
      final bool isReturning = march.status == 'returning';
      final Offset originPx = game.tileCenterToScreen(
        march.origin.x.toDouble(),
        march.origin.y.toDouble(),
        viewportWidth: w,
        viewportHeight: h,
      );
      final Offset targetPx = game.tileCenterToScreen(
        march.target.x.toDouble(),
        march.target.y.toDouble(),
        viewportWidth: w,
        viewportHeight: h,
      );
      final Offset fromPx = isReturning ? targetPx : originPx;
      final Offset toPx = isReturning ? originPx : targetPx;
      final Offset delta = toPx - fromPx;
      final double dist = delta.distance;
      final Offset unitDir =
          dist > 0.001 ? delta / dist : const Offset(1.0, 0.45);
      final double progress = march.progressAt(nowUtc);
      final Offset pos = Offset.lerp(fromPx, toPx, progress) ?? fromPx;

      if (pos.dx < -80 || pos.dx > w + 80 || pos.dy < -80 || pos.dy > h + 80) {
        continue;
      }

      // 1. Physics dust / jet contrail particle behind moving march
      final bool isSpy = march.marchType == MarchType.spy;
      final Offset emitter = pos - unitDir * (16.0 * scale);
      game.add(
        ParticleSystemComponent(
          position: Vector2(emitter.dx, emitter.dy),
          particle: AcceleratedParticle(
            lifespan: isSpy ? 0.65 : 0.85,
            speed: Vector2(
              -unitDir.dx * 22.0 + (_rng.nextDouble() - 0.5) * 8.0,
              -unitDir.dy * 22.0 - (isSpy ? 0.0 : 5.0),
            ),
            acceleration: Vector2(0, isSpy ? 0.0 : -6.0),
            child: ComputedParticle(
              renderer: (Canvas c, Particle p) {
                final double a =
                    math.sin(p.progress * math.pi) * (isSpy ? 0.34 : 0.24);
                final double r =
                    (isSpy ? 2.5 + p.progress * 4.0 : 4.0 + p.progress * 7.5) *
                        scale;
                c.drawCircle(
                  Offset.zero,
                  r,
                  Paint()
                    ..color = (isSpy
                            ? const Color(0xFFE2E8F0)
                            : const Color(0xFFCBBBA0))
                        .withValues(alpha: a)
                    ..maskFilter = MaskFilter.blur(
                      BlurStyle.normal,
                      isSpy ? 3.5 : 5.5,
                    ),
                );
              },
            ),
          ),
        ),
      );

      // 2. Artillery tracer shell + explosion sparks when attack/rally engages target
      if (!isReturning &&
          progress >= 0.85 &&
          (march.marchType == MarchType.attack ||
              march.marchType == MarchType.rally)) {
        final Offset shellDelta = toPx - pos;
        game.add(
          ParticleSystemComponent(
            position: Vector2(pos.dx, pos.dy - 6.0 * scale),
            particle: AcceleratedParticle(
              lifespan: 0.32,
              speed: Vector2(shellDelta.dx * 3.1, shellDelta.dy * 3.1 - 35.0),
              acceleration: Vector2(0, 140.0),
              child: ComputedParticle(
                renderer: (Canvas c, Particle p) {
                  c.drawCircle(
                    Offset.zero,
                    2.6 * scale,
                    Paint()
                      ..color = const Color(0xFFFFE082)
                          .withValues(alpha: (1.0 - p.progress) * 0.95)
                      ..maskFilter =
                          const MaskFilter.blur(BlurStyle.normal, 2.5),
                  );
                },
              ),
            ),
          ),
        );
      }
    }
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
        } else if (WorldMapGeography.isWaterTile(x, y)) {
          // Scenic natural water lake tile (blocks city relocation & construction)
          final Path waterDiamond = _diamondPath(center, hw * 1.04, hh * 1.04);
          canvas.drawPath(
            waterDiamond,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  const Color(0xFF1A6A8C).withValues(alpha: 0.78),
                  const Color(0xFF0E4766).withValues(alpha: 0.85),
                ],
              ).createShader(
                Rect.fromCenter(center: center, width: tileW, height: tileH),
              ),
          );
          final double waveShift = math.sin(_pulseTime * 2.2 + (x + y) * 0.7) * 3.0;
          canvas.drawLine(
            Offset(center.dx - hw * 0.28 + waveShift, center.dy - hh * 0.08),
            Offset(center.dx + hw * 0.22 + waveShift, center.dy - hh * 0.08),
            Paint()
              ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.32)
              ..strokeWidth = 1.2
              ..strokeCap = StrokeCap.round,
          );
        } else if (!WorldMapGeography.isCapitalPlaza(x, y) &&
            !game._blockedDecorKeys.contains('${x}_$y')) {
          _drawEmptyTileDecor(canvas, center, tileW, tileH, x, y);
        }

        if (selected != null && selected.x == x && selected.y == y) {
          _drawIsometricSelection(
            canvas,
            center,
            hw,
            hh,
            tileType: tile?.tileType,
          );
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
    final bool isRoad = WorldMapGeography.isRoad(x, y);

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
    }

    if (isRoad) {
      final bool horizontalAlongX = y == WorldMapConfig.centerY;
      final bool horizontalAlongY = x == WorldMapConfig.centerX;

      if (horizontalAlongX) {
        final Offset a = Offset(center.dx - hw * 0.52, center.dy - hh * 0.52);
        final Offset b = Offset(center.dx + hw * 0.52, center.dy + hh * 0.52);
        _drawPavedSegment(canvas, a, b, hw * 0.24, isBridge: false);
      }
      if (horizontalAlongY) {
        final Offset a = Offset(center.dx + hw * 0.52, center.dy - hh * 0.52);
        final Offset b = Offset(center.dx - hw * 0.52, center.dy + hh * 0.52);
        _drawPavedSegment(canvas, a, b, hw * 0.24, isBridge: false);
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
        _drawSoftContactShadow(
          canvas: canvas,
          center: Offset(center.dx, center.dy + tileH * 0.24),
          width: tileW * 1.85,
          height: tileH * 0.78,
          opacity: 0.34 * opacity,
        );
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: exSprite,
          groundAnchor: Offset(center.dx, center.dy + tileH * 0.92),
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

      if (tile.isProtectedAt(game._serverNowUtc) ||
          game._serverNowUtc.weekday != DateTime.monday) {
        _drawHexPeaceShieldDome(
          canvas: canvas,
          center: Offset(center.dx, center.dy - tileH * 0.12),
          tileW: tileW * 2.15,
          tileH: tileH * 2.15,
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
        _drawSoftContactShadow(
          canvas: canvas,
          center: Offset(center.dx, center.dy + tileH * 0.22),
          width: tileW * 1.38,
          height: tileH * 0.62,
          opacity: 0.32 * opacity,
        );
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: citySprite,
          groundAnchor: Offset(center.dx, center.dy + tileH * 0.72),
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
      if (tile.isProtectedAt(game._serverNowUtc) ||
          game._serverNowUtc.weekday != DateTime.monday) {
        _drawHexPeaceShieldDome(
          canvas: canvas,
          center: Offset(center.dx, center.dy - tileH * 0.08),
          tileW: tileW * 1.62,
          tileH: tileH * 1.62,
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

      // Subtle tucked contact shadow beneath HQ plinth aligned inside diamond
      _drawSoftContactShadow(
        canvas: canvas,
        center: Offset(center.dx, center.dy + tileH * 0.24),
        width: tileW * 0.72,
        height: tileH * 0.32,
        opacity: 0.28 * opacity,
      );

      final Sprite? hqSprite = _resolveHqSprite(tile.level);
      if (hqSprite != null) {
        final double extent = tile.level >= 20
            ? tileW * 0.88
            : (tile.level >= 10 ? tileW * 0.84 : tileW * 0.80);
        _renderSpriteBottomAnchored(
          canvas: canvas,
          sprite: hqSprite,
          groundAnchor: Offset(center.dx, center.dy + tileH * 0.62),
          extent: extent,
          opacity: opacity,
        );
      } else {
        _drawVectorFallbackNode(
          canvas: canvas,
          center: center,
          tileW: tileW * 0.80,
          color: accent,
          opacity: opacity,
        );
      }

      // Option A: Hex-Grid Sci-Fi Tactical Energy Peace Shield Dome
      if (tile.isProtectedAt(game._serverNowUtc)) {
        _drawHexPeaceShieldDome(
          canvas: canvas,
          center: center,
          tileW: tileW,
          tileH: tileH,
          opacity: opacity,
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
        anchor: Offset(center.dx, center.dy + tileH * 0.52),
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
          groundAnchor: Offset(center.dx, center.dy + tileH * 0.58),
          extent: tileW * 0.72,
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
        groundAnchor: Offset(center.dx, center.dy + tileH * 0.56),
        extent: tileW * 0.76,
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

  /// Option A: Hex-Grid Sci-Fi Tactical Energy Peace Shield Dome.
  /// Translucent glowing cyan forcefield hemisphere with clipped hexagonal
  /// energy mesh, bright neon ground contact ring, and glass specular highlight.
  void _drawHexPeaceShieldDome({
    required Canvas canvas,
    required Offset center,
    required double tileW,
    required double tileH,
    required double opacity,
  }) {
    final double pulse = 0.88 + 0.12 * math.sin(_pulseTime * 2.6);
    final double domeW = tileW * 1.12;
    final double domeH = tileW * 0.82;
    final Offset domeCenter = Offset(center.dx, center.dy - tileH * 0.02);
    final Rect domeRect = Rect.fromCenter(
      center: domeCenter,
      width: domeW,
      height: domeH,
    );

    // 1. Bright glowing cyan ground base ring anchoring the dome onto terrain
    final Rect baseRingRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + tileH * 0.24),
      width: domeW * 0.94,
      height: tileH * 0.64,
    );
    canvas.drawOval(
      baseRingRect,
      Paint()
        ..color = const Color(0xFF00E5FF).withValues(alpha: 0.28 * opacity * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0,
    );
    canvas.drawOval(
      baseRingRect,
      Paint()
        ..color = const Color(0xFFA5F3FC).withValues(alpha: 0.92 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // 2. Translucent cyan-blue spherical energy field fill
    final Path domePath = Path()..addOval(domeRect);
    canvas.drawPath(
      domePath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.22, -0.32),
          radius: 0.92,
          colors: <Color>[
            const Color(0xFFE0F7FA).withValues(alpha: 0.08 * opacity),
            const Color(0xFF22D3EE).withValues(alpha: 0.16 * opacity),
            const Color(0xFF06B6D4).withValues(alpha: 0.36 * opacity * pulse),
          ],
          stops: const <double>[0.0, 0.58, 1.0],
        ).createShader(domeRect),
    );

    // 3. Clipped procedural hexagonal sci-fi grid mesh across the dome
    canvas.save();
    canvas.clipPath(domePath);
    final double hexR = (domeW * 0.105).clamp(5.0, 14.0);
    final double dxStep = hexR * 1.5;
    final double dyStep = hexR * math.sqrt(3);
    final Paint hexPaint = Paint()
      ..color = const Color(0xFF67E8F9).withValues(alpha: 0.34 * opacity * pulse)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;

    final int cols = (domeW / dxStep).ceil() + 1;
    final int rows = (domeH / dyStep).ceil() + 1;
    for (int c = -1; c <= cols; c++) {
      final double hx = domeRect.left + c * dxStep;
      final double yOffset = c.isOdd ? dyStep * 0.5 : 0.0;
      for (int r = -1; r <= rows; r++) {
        final double hy = domeRect.top + r * dyStep + yOffset;
        final Path hex = Path();
        for (int s = 0; s < 6; s++) {
          final double angle = (math.pi / 3.0) * s;
          final double px = hx + hexR * math.cos(angle);
          final double py = hy + hexR * math.sin(angle);
          if (s == 0) {
            hex.moveTo(px, py);
          } else {
            hex.lineTo(px, py);
          }
        }
        hex.close();
        canvas.drawPath(hex, hexPaint);
      }
    }

    // 4. Soft top-left specular glass sheen
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(
          domeCenter.dx - domeW * 0.16,
          domeCenter.dy - domeH * 0.22,
        ),
        width: domeW * 0.42,
        height: domeH * 0.22,
      ),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.16 * opacity),
    );
    canvas.restore();

    // 5. Crisp outer glowing cyan dome rim
    canvas.drawPath(
      domePath,
      Paint()
        ..color = const Color(0xFF67E8F9).withValues(alpha: 0.82 * opacity * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9,
    );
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
    double hh, {
    WorldTileType? tileType,
  }) {
    final double scale = switch (tileType) {
      WorldTileType.globalExchange => 2.45,
      WorldTileType.regionalCity => 1.72,
      WorldTileType.allianceBase => 1.30,
      _ => 1.03,
    };
    final double pulse = 0.72 + 0.28 * math.sin(_pulseTime * 5.0);
    final Path dia = _diamondPath(center, hw * scale, hh * scale);
    canvas.drawPath(
      dia,
      Paint()..color = AppColors.goldBright.withValues(alpha: 0.14 * pulse),
    );
    canvas.drawPath(
      dia,
      Paint()
        ..color = AppColors.goldBright.withValues(alpha: pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = tileType == WorldTileType.globalExchange ? 3.0 : 2.4,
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
      final Offset unitDir =
          distance > 0.001 ? delta / distance : const Offset(1.0, 0.45);
      final Offset perpDir = Offset(-unitDir.dy, unitDir.dx);
      final double marchScale = game._zoom.clamp(0.72, 1.32);

      // 1. Subtle tactical route line with soft animated directional chevrons
      if (distance > 4.0) {
        canvas.drawLine(
          fromPx,
          toPx,
          Paint()
            ..color = accent.withValues(alpha: 0.16)
            ..strokeWidth = 3.2
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
        );
        canvas.drawLine(
          fromPx,
          toPx,
          Paint()
            ..color = accent.withValues(alpha: 0.34)
            ..strokeWidth = 1.4,
        );

        const double chevronStep = 28.0;
        final double phase = (_pulseTime * 34.0) % chevronStep;
        final Paint chevronPaint = Paint()
          ..color = accent.withValues(alpha: 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        for (double d = phase; d < distance - 6.0; d += chevronStep) {
          final Offset tip = fromPx + unitDir * d;
          final Offset leftWing = tip - unitDir * 5.0 + perpDir * 3.8;
          final Offset rightWing = tip - unitDir * 5.0 - perpDir * 3.8;
          final Path chevron = Path()
            ..moveTo(leftWing.dx, leftWing.dy)
            ..lineTo(tip.dx, tip.dy)
            ..lineTo(rightWing.dx, rightWing.dy);
          canvas.drawPath(chevron, chevronPaint);
        }
      }

      final double progress = march.progressAt(nowUtc);
      final Offset markerPos = Offset.lerp(fromPx, toPx, progress) ?? fromPx;
      final bool flipX = unitDir.dx < 0;
      // Gentle terrain-slope tilt that preserves upright 3D isometric perspective
      final double slopeTilt = (unitDir.dy * 0.22) * (flipX ? -1.0 : 1.0);

      // 2. Soft destination pulse ring at target when outbound
      if (!isReturning) {
        final double targetPhase = (_pulseTime * 1.4) % 1.0;
        final double targetRingR = 10.0 + targetPhase * 16.0;
        canvas.drawOval(
          Rect.fromCenter(
            center: toPx,
            width: targetRingR * 2.0,
            height: targetRingR * 1.15,
          ),
          Paint()
            ..color = accent.withValues(alpha: (1.0 - targetPhase) * 0.62)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }

      // 3. Cinematic combat fireball & billowing smoke clash VFX on arrival
      if (!isReturning &&
          progress >= 0.90 &&
          (march.marchType == MarchType.attack ||
              march.marchType == MarchType.rally)) {
        _drawClashImpactVfx(canvas, toPx);
      }

      // 4. Soft blurred faction ground glow under formation
      final double auraW =
          (march.marchType == MarchType.rally ? 68.0 : 54.0) * marchScale;
      final double auraH = auraW * 0.52;
      canvas.drawOval(
        Rect.fromCenter(
          center: markerPos + Offset(0, 6.0 * marchScale),
          width: auraW,
          height: auraH,
        ),
        Paint()
          ..color = accent.withValues(alpha: 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8.0),
      );

      // 5. Realistic 3D isometric vehicle / aircraft formation
      switch (march.marchType) {
        case MarchType.spy:
          _drawReconJetFormation3d(
            canvas,
            center: markerPos,
            unitDir: unitDir,
            perpDir: perpDir,
            flipX: flipX,
            slopeTilt: slopeTilt,
            scale: marchScale,
            accent: accent,
          );
        case MarchType.gather:
        case MarchType.reinforce:
          _drawSupplyConvoyFormation3d(
            canvas,
            center: markerPos,
            unitDir: unitDir,
            flipX: flipX,
            slopeTilt: slopeTilt,
            scale: marchScale,
            accent: accent,
            hasLoot: isReturning,
          );
        case MarchType.attack:
        case MarchType.rally:
        case MarchType.camp:
          _drawArmoredArmyFormation3d(
            canvas,
            center: markerPos,
            unitDir: unitDir,
            perpDir: perpDir,
            flipX: flipX,
            slopeTilt: slopeTilt,
            scale: marchScale,
            accent: accent,
            isRally: march.marchType == MarchType.rally,
          );
      }

      // 6. Sleek tactical commander nameplate & live countdown
      _drawMarchBannerAndLabel(
        canvas,
        pos: markerPos,
        march: march,
        nowUtc: nowUtc,
        isReturning: isReturning,
        accent: accent,
        scale: marchScale,
      );
    }
  }

  void _drawBlurredDustWake(
    Canvas canvas, {
    required Offset emitterPos,
    required Offset unitDir,
    required double scale,
    required double seed,
    bool isJetContrail = false,
    Color accent = const Color(0xFFD6C7A3),
  }) {
    final int count = isJetContrail ? 5 : 4;
    for (int i = 0; i < count; i++) {
      final double t = ((_pulseTime * (isJetContrail ? 2.6 : 1.7)) +
              (i / count) +
              seed) %
          1.0;
      final Offset drift = -unitDir * ((8.0 + t * 24.0) * scale) +
          Offset(0, (isJetContrail ? 0.0 : -t * 4.5 * scale));
      final Offset p = emitterPos + drift;
      final double r = isJetContrail
          ? ((2.0 + t * 3.8) * scale)
          : ((3.8 + t * 7.5) * scale);
      final double alpha =
          math.sin(t * math.pi) * (isJetContrail ? 0.34 : 0.24);
      final Color col = isJetContrail
          ? Color.lerp(const Color(0xFFE2E8F0), accent, 0.35)!
          : const Color(0xFFCBBBA0);
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color = col.withValues(alpha: alpha)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            isJetContrail ? 3.5 : 5.5,
          ),
      );
    }
  }

  void _drawIsometricUnitSprite({
    required Canvas canvas,
    required Sprite? sprite,
    Sprite? neSprite,
    required Offset center,
    required double size,
    required bool flipX,
    required double slopeTilt,
    required double bobY,
    required Color fallbackAccent,
    double dirY = 0.5,
    Offset shadowOffset = const Offset(2.0, 9.0),
    double shadowAlpha = 0.42,
    double shadowBlur = 5.5,
  }) {
    final Sprite? activeSprite =
        (dirY < -0.05 && neSprite != null) ? neSprite : sprite;
    final double effectiveTilt =
        (dirY < -0.05 && neSprite != null) ? 0.0 : slopeTilt;

    // 1. Soft Gaussian-blurred isometric contact shadow on terrain
    canvas.drawOval(
      Rect.fromCenter(
        center: center + shadowOffset,
        width: size * 0.78,
        height: size * 0.36,
      ),
      Paint()
        ..color = const Color(0xFF04070B).withValues(alpha: shadowAlpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlur),
    );

    if (activeSprite != null) {
      canvas.save();
      canvas.translate(center.dx, center.dy + bobY);
      if (flipX) {
        canvas.scale(-1.0, 1.0);
      }
      if (effectiveTilt.abs() > 0.005) {
        canvas.rotate(effectiveTilt);
      }
      activeSprite.render(
        canvas,
        position: Vector2(-size * 0.5, -size * 0.5),
        size: Vector2(size, size),
      );
      canvas.restore();
      return;
    }

    // Minimal clean fallback for headless unit tests without loaded assets
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(0, bobY),
        width: size * 0.55,
        height: size * 0.32,
      ),
      Paint()..color = const Color(0xFF283447),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(0, bobY),
        width: size * 0.55,
        height: size * 0.32,
      ),
      Paint()
        ..color = fallbackAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _drawArmoredArmyFormation3d(
    Canvas canvas, {
    required Offset center,
    required Offset unitDir,
    required Offset perpDir,
    required bool flipX,
    required double slopeTilt,
    required double scale,
    required Color accent,
    required bool isRally,
  }) {
    final List<
        ({
          Offset pos,
          Sprite? sprite,
          Sprite? neSprite,
          double size,
          double phase,
        })> units = <({
      Offset pos,
      Sprite? sprite,
      Sprite? neSprite,
      double size,
      double phase,
    })>[
      // Lead 3D Main Battle Tank
      (
        pos: center + unitDir * (14.0 * scale),
        sprite: game._marchTankSprite,
        neSprite: game._marchTankSpriteNe,
        size: (isRally ? 60.0 : 54.0) * scale,
        phase: 0.0,
      ),
      // Flanking left 3D Armored APC
      (
        pos: center - unitDir * (15.0 * scale) + perpDir * (16.0 * scale),
        sprite: game._marchApcSprite,
        neSprite: game._marchApcSpriteNe,
        size: 42.0 * scale,
        phase: 1.4,
      ),
      // Flanking right 3D Armored APC
      (
        pos: center - unitDir * (15.0 * scale) - perpDir * (16.0 * scale),
        sprite: game._marchApcSprite,
        neSprite: game._marchApcSpriteNe,
        size: 42.0 * scale,
        phase: 2.8,
      ),
      if (isRally)
        // Heavy rear command APC for Rally marches
        (
          pos: center - unitDir * (30.0 * scale),
          sprite: game._marchApcSprite,
          neSprite: game._marchApcSpriteNe,
          size: 44.0 * scale,
          phase: 4.1,
        ),
    ];

    // Depth-sort back-to-front by screen Y so foreground units overlap naturally
    units.sort(
      (
        ({
          Offset pos,
          Sprite? sprite,
          Sprite? neSprite,
          double size,
          double phase,
        }) a,
        ({
          Offset pos,
          Sprite? sprite,
          Sprite? neSprite,
          double size,
          double phase,
        }) b,
      ) =>
          a.pos.dy.compareTo(b.pos.dy),
    );

    for (final ({
          Offset pos,
          Sprite? sprite,
          Sprite? neSprite,
          double size,
          double phase,
        }) u in units) {
      _drawBlurredDustWake(
        canvas,
        emitterPos: u.pos - unitDir * (u.size * 0.28) + Offset(0, 5.0 * scale),
        unitDir: unitDir,
        scale: scale * (u.size / 54.0),
        seed: u.phase * 0.17,
      );
      final double suspensionBob =
          math.sin(_pulseTime * 9.5 + u.phase) * 0.85 * scale;
      _drawIsometricUnitSprite(
        canvas: canvas,
        sprite: u.sprite,
        neSprite: u.neSprite,
        center: u.pos,
        size: u.size,
        flipX: flipX,
        slopeTilt: slopeTilt,
        dirY: unitDir.dy,
        bobY: suspensionBob,
        fallbackAccent: accent,
        shadowOffset: Offset(2.0 * scale, u.size * 0.19),
      );
    }
  }

  void _drawSupplyConvoyFormation3d(
    Canvas canvas, {
    required Offset center,
    required Offset unitDir,
    required bool flipX,
    required double slopeTilt,
    required double scale,
    required Color accent,
    required bool hasLoot,
  }) {
    final List<({Offset pos, double phase})> trucks =
        <({Offset pos, double phase})>[
      (pos: center + unitDir * (13.0 * scale), phase: 0.0),
      (pos: center - unitDir * (17.0 * scale), phase: 2.1),
    ]..sort(
            (
              ({Offset pos, double phase}) a,
              ({Offset pos, double phase}) b,
            ) =>
                a.pos.dy.compareTo(b.pos.dy),
          );

    for (final ({Offset pos, double phase}) tr in trucks) {
      _drawBlurredDustWake(
        canvas,
        emitterPos: tr.pos - unitDir * (12.0 * scale) + Offset(0, 5.0 * scale),
        unitDir: unitDir,
        scale: scale * 0.88,
        seed: tr.phase * 0.23,
      );
      if (hasLoot) {
        canvas.drawOval(
          Rect.fromCenter(
            center: tr.pos + Offset(0, 3.0 * scale),
            width: 34.0 * scale,
            height: 18.0 * scale,
          ),
          Paint()
            ..color = AppColors.goldBright.withValues(alpha: 0.24)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7.0),
        );
      }
      final double bounce =
          math.sin(_pulseTime * 8.5 + tr.phase) * 0.75 * scale;
      _drawIsometricUnitSprite(
        canvas: canvas,
        sprite: game._marchConvoySprite,
        neSprite: game._marchConvoySpriteNe,
        center: tr.pos,
        size: 48.0 * scale,
        flipX: flipX,
        slopeTilt: slopeTilt,
        dirY: unitDir.dy,
        bobY: bounce,
        fallbackAccent: hasLoot ? AppColors.goldBright : accent,
        shadowOffset: Offset(2.0 * scale, 10.0 * scale),
      );
    }
  }

  void _drawReconJetFormation3d(
    Canvas canvas, {
    required Offset center,
    required Offset unitDir,
    required Offset perpDir,
    required bool flipX,
    required double slopeTilt,
    required double scale,
    required Color accent,
  }) {
    // Soft expanding cyan radar scan ring on the ground directly beneath flight path
    final double scanPhase = (_pulseTime * 1.5) % 1.0;
    final double scanR = (10.0 + scanPhase * 22.0) * scale;
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(12.0 * scale, 22.0 * scale),
        width: scanR * 2.0,
        height: scanR * 1.08,
      ),
      Paint()
        ..color = accent.withValues(alpha: (1.0 - scanPhase) * 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Twin translucent wingtip contrails
    for (final double side in const <double>[-1.0, 1.0]) {
      _drawBlurredDustWake(
        canvas,
        emitterPos:
            center - unitDir * (10.0 * scale) + perpDir * (side * 9.0 * scale),
        unitDir: unitDir,
        scale: scale,
        seed: side > 0 ? 0.0 : 0.45,
        isJetContrail: true,
        accent: accent,
      );
    }

    // Smooth aerodynamic banking float + distant offset high-altitude shadow
    final double airFloat = math.sin(_pulseTime * 3.8) * 2.2 * scale;
    _drawIsometricUnitSprite(
      canvas: canvas,
      sprite: game._marchReconJetSprite,
      neSprite: game._marchReconJetSpriteNe,
      center: center + Offset(0, -10.0 * scale),
      size: 52.0 * scale,
      flipX: flipX,
      slopeTilt: slopeTilt,
      dirY: unitDir.dy,
      bobY: airFloat,
      fallbackAccent: accent,
      shadowOffset: Offset(14.0 * scale, 30.0 * scale),
      shadowAlpha: 0.24,
      shadowBlur: 8.5,
    );
  }

  void _drawClashImpactVfx(Canvas canvas, Offset center) {
    final double t = (_pulseTime * 2.4) % 1.0;

    // 1. Billowing dark combat smoke plumes rising from impact site
    for (int i = 0; i < 4; i++) {
      final double sp = (t + i * 0.25) % 1.0;
      final Offset smokePos = center +
          Offset(
            math.cos(i * 1.7 + _pulseTime) * (8.0 + sp * 10.0),
            -4.0 - sp * 26.0,
          );
      canvas.drawCircle(
        smokePos,
        7.0 + sp * 12.0,
        Paint()
          ..color = const Color(0xFF1F242D).withValues(alpha: (1.0 - sp) * 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7.0),
      );
    }

    // 2. Warm volumetric fireball core glow
    final double flash = math.sin(t * math.pi);
    canvas.drawCircle(
      center + const Offset(0, -4),
      11.0 + flash * 9.0,
      Paint()
        ..color = const Color(0xFFFF6B2B).withValues(alpha: flash * 0.62)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8.0),
    );
    canvas.drawCircle(
      center + const Offset(0, -4),
      5.0 + flash * 4.5,
      Paint()
        ..color = const Color(0xFFFFF3B0).withValues(alpha: flash * 0.85)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
    );

    // 3. Expanding ground blast shockwave + flying ember sparks
    final double ringR = 10.0 + t * 24.0;
    canvas.drawOval(
      Rect.fromCenter(center: center, width: ringR * 2.0, height: ringR * 1.1),
      Paint()
        ..color = const Color(0xFFFF8C42).withValues(alpha: (1.0 - t) * 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    for (int i = 0; i < 6; i++) {
      final double a = (i * math.pi / 3.0) + (_pulseTime * 2.2);
      final double d = 6.0 + t * 18.0;
      canvas.drawCircle(
        center + Offset(math.cos(a) * d, math.sin(a) * d * 0.6 - t * 12.0),
        1.8 * (1.0 - t * 0.5),
        Paint()
          ..color = AppColors.goldBright.withValues(alpha: (1.0 - t) * 0.92),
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
    double scale = 1.0,
  }) {
    // Sleek dark-obsidian tactical nameplate with faction indicator & live timer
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

    final TextPainter tp = _getCachedText(
      text: shortOwner,
      color: AppColors.textPrimary,
      fontSize: 9.5,
      weight: FontWeight.w800,
    );

    final double dotSpace = 10.0;
    final double pillW = tp.width + 14.0 + dotSpace;
    final double pillH = tp.height + 5.0;
    final Rect pillRect = Rect.fromCenter(
      center: pos + Offset(0, -34.0 * scale),
      width: pillW,
      height: pillH,
    );
    final RRect pillRRect =
        RRect.fromRectAndRadius(pillRect, const Radius.circular(6.0));
    canvas.drawRRect(
      pillRRect,
      Paint()..color = const Color(0xE0080D16),
    );
    canvas.drawRRect(
      pillRRect,
      Paint()
        ..color = accent.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    // Live tactical pulse dot on left edge
    canvas.drawCircle(
      Offset(pillRect.left + 7.5, pillRect.center.dy),
      2.6,
      Paint()..color = accent,
    );
    tp.paint(
      canvas,
      Offset(
        pillRect.left + dotSpace + 5.0,
        pillRect.top + (pillH - tp.height) * 0.5,
      ),
    );
  }
}
