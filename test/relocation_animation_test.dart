import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/flame/world_map_flame_game.dart';
import 'package:kom/features/map/presentation/flame/world_map_relocation_fx.dart';

class _FakeRelocationRepo
    implements WorldMapRepository, RelocatableWorldMapRepository {
  _FakeRelocationRepo({
    required this.initialHq,
    required List<WorldMapTile> viewportTiles,
  }) : viewportTiles = List<WorldMapTile>.of(viewportTiles);

  WorldMapTile initialHq;
  final List<WorldMapTile> viewportTiles;
  final StreamController<WorldMapTile> _updates =
      StreamController<WorldMapTile>.broadcast();

  void emitRealtime(WorldMapTile tile) {
    if (!_updates.isClosed) {
      _updates.add(tile);
    }
  }

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => initialHq;

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(MapViewportBounds bounds) async {
    return viewportTiles
        .where((WorldMapTile t) => bounds.contains(t.x, t.y))
        .toList();
  }

  @override
  Future<List<WorldMapBookmark>> fetchBookmarks(String userId) async =>
      const <WorldMapBookmark>[];

  @override
  Future<WorldMapBookmark> saveBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'favorite',
  }) async =>
      WorldMapBookmark(id: 'bm-1', x: x, y: y, label: label, category: category);

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {}

  @override
  Future<WorldMapTile> relocateCity({
    required int targetX,
    required int targetY,
    required String idempotencyKey,
    int? maxBullionCost,
  }) async {
    final WorldMapTile moved = WorldMapTile(
      x: targetX,
      y: targetY,
      tileType: WorldTileType.playerHq,
      level: initialHq.level,
      ownerUserId: initialHq.ownerUserId,
      ownerName: initialHq.ownerName,
      ownerPower: initialHq.ownerPower,
      allianceTag: initialHq.allianceTag,
    );
    viewportTiles.removeWhere(
      (WorldMapTile t) =>
          t.x == initialHq.x &&
          t.y == initialHq.y &&
          t.ownerUserId == initialHq.ownerUserId,
    );
    viewportTiles.add(moved);
    initialHq = moved;
    return moved;
  }

  @override
  Stream<WorldMapTile> watchTileUpdates() => _updates.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> disposeTest() async {
    await _updates.close();
  }
}

void main() {
  test(
    'WorldMapController emits self relocation FX with departure snapshot, detects realtime rival relocations, and avoids viewport pan false triggers',
    () async {
      const WorldMapTile myHq = WorldMapTile(
        x: 100,
        y: 100,
        tileType: WorldTileType.playerHq,
        level: 14,
        ownerUserId: 'user-self',
        ownerName: 'خالد',
        ownerPower: 250000,
        allianceTag: 'TST',
      );
      const WorldMapTile rivalHq = WorldMapTile(
        x: 102,
        y: 101,
        tileType: WorldTileType.playerHq,
        level: 12,
        ownerUserId: 'user-rival',
        ownerName: 'منافس',
        ownerPower: 180000,
      );

      final _FakeRelocationRepo repo = _FakeRelocationRepo(
        initialHq: myHq,
        viewportTiles: const <WorldMapTile>[myHq, rivalHq],
      );
      final WorldMapController controller = WorldMapController(repository: repo);
      addTearDown(() async {
        controller.dispose();
        await repo.disposeTest();
      });

      await controller.initializeWorldMap(userId: 'user-self');
      expect(controller.state.pendingRelocationFx, isNull);
      final int initialJump = controller.state.jumpVersion;

      // 1. Self relocation emits complete visual event without snapping camera via jumpVersion
      final bool relocated = await controller.relocateCity(
        targetX: 112,
        targetY: 115,
        maxBullionCost: 0,
      );
      expect(relocated, isTrue);
      expect(controller.state.myHqCoord, const MapCoord(x: 112, y: 115));
      expect(controller.state.tilesByKey.containsKey('100_100'), isFalse);
      expect(controller.state.tilesByKey.containsKey('112_115'), isTrue);
      expect(controller.state.jumpVersion, initialJump);

      final CityRelocationVisualEvent? selfFx =
          controller.state.pendingRelocationFx;
      expect(selfFx, isNotNull);
      expect(selfFx!.fromCoord, const MapCoord(x: 100, y: 100));
      expect(selfFx.toCoord, const MapCoord(x: 112, y: 115));
      expect(selfFx.departedTile?.coord, const MapCoord(x: 100, y: 100));
      expect(selfFx.animateCamera, isTrue);

      // 2. Normal viewport panning/loading does NOT trigger fake relocation animations
      await controller.loadViewportAround(
        const MapCoord(x: 140, y: 140),
        force: true,
      );
      expect(controller.state.pendingRelocationFx?.id, selfFx.id);

      // 3. Own Realtime echo for already-relocated tile does NOT re-trigger FX
      repo.emitRealtime(
        const WorldMapTile(
          x: 112,
          y: 115,
          tileType: WorldTileType.playerHq,
          level: 14,
          ownerUserId: 'user-self',
          ownerName: 'خالد',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(controller.state.pendingRelocationFx?.id, selfFx.id);

      // Jump camera back over cached rival so rival tile is loaded inside bounds
      await controller.jumpToCoord(const MapCoord(x: 103, y: 102));

      // 4. Realtime rival relocation clears stale tile and triggers camera-free FX
      repo.emitRealtime(
        const WorldMapTile(
          x: 106,
          y: 105,
          tileType: WorldTileType.playerHq,
          level: 12,
          ownerUserId: 'user-rival',
          ownerName: 'منافس',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final CityRelocationVisualEvent? rivalFx =
          controller.state.pendingRelocationFx;
      expect(rivalFx, isNotNull);
      expect(rivalFx!.id, greaterThan(selfFx.id));
      expect(rivalFx.animateCamera, isFalse);
      expect(rivalFx.fromCoord, const MapCoord(x: 102, y: 101));
      expect(rivalFx.toCoord, const MapCoord(x: 106, y: 105));
      expect(controller.state.tilesByKey.containsKey('102_101'), isFalse);
      expect(controller.state.tilesByKey.containsKey('106_105'), isTrue);
    },
  );

  test(
    'RelocationCameraTrack choreographs near and far moves smoothly without NaN or shake oscillation',
    () {
      // Near relocation keeps both cities in frame and settles on target
      final RelocationCameraTrack nearTrack = RelocationCameraTrack.create(
        startX: 103,
        startY: 102,
        startZoom: 1.05,
        fromCoord: const MapCoord(x: 100, y: 100),
        toCoord: const MapCoord(x: 103, y: 102),
      );
      expect(nearTrack.isNearPair, isTrue);
      expect(nearTrack.currentX, 103.0);
      expect(nearTrack.currentY, 102.0);
      while (!nearTrack.isDone) {
        nearTrack.update(0.05);
        expect(nearTrack.currentX.isNaN, isFalse);
        expect(nearTrack.currentY.isNaN, isFalse);
        expect(nearTrack.warpStreakIntensity, 0.0);
      }
      expect(nearTrack.currentX, closeTo(103.0, 0.01));
      expect(nearTrack.currentY, closeTo(102.0, 0.01));
      expect(nearTrack.currentZoom, closeTo(1.05, 0.01));

      // Far cross-continent relocation sweeps cleanly to old HQ then to destination
      final RelocationCameraTrack farTrack = RelocationCameraTrack.create(
        startX: 180,
        startY: 185,
        startZoom: 1.10,
        fromCoord: const MapCoord(x: 40, y: 45),
        toCoord: const MapCoord(x: 180, y: 185),
      );
      expect(farTrack.isNearPair, isFalse);
      bool visitedOld = false;
      bool sawWarpStreaks = false;
      while (!farTrack.isDone) {
        farTrack.update(0.04);
        expect(farTrack.currentX.isNaN, isFalse);
        expect(farTrack.currentY.isNaN, isFalse);
        if ((farTrack.currentX - 40.0).abs() < 0.2 &&
            (farTrack.currentY - 45.0).abs() < 0.2) {
          visitedOld = true;
        }
        if (farTrack.warpStreakIntensity > 0.1) {
          sawWarpStreaks = true;
        }
      }
      expect(visitedOld, isTrue);
      expect(sawWarpStreaks, isTrue);
      expect(farTrack.currentX, closeTo(180.0, 0.01));
      expect(farTrack.currentY, closeTo(185.0, 0.01));
      expect(farTrack.warpStreakIntensity, 0.0);
    },
  );

  test(
    'ActiveRelocationFx, WorldMapFlameGame lifecycle & Canvas renderer run cleanly across all keyframes',
    () {
      final WorldMapFlameGame game = WorldMapFlameGame();
      game.centerOnCoord(const MapCoord(x: 112, y: 115));

      const CityRelocationVisualEvent event = CityRelocationVisualEvent(
        id: 1,
        hqLevel: 25,
        fromCoord: MapCoord(x: 100, y: 100),
        toCoord: MapCoord(x: 112, y: 115),
        animateCamera: true,
      );

      game.triggerRelocationFx(event);
      // Duplicate id must be ignored idempotently
      game.triggerRelocationFx(event);
      expect(game.shouldSuppressStaticTile(const MapCoord(x: 112, y: 115)), isTrue);

      final ActiveRelocationFx fx = ActiveRelocationFx.fromEvent(
        event: event,
        cameraTrack: RelocationCameraTrack.create(
          startX: 112,
          startY: 115,
          startZoom: 1.0,
          fromCoord: event.fromCoord,
          toCoord: event.toCoord!,
        ),
      );

      // Cancel camera manually while portal visual rendering stays active
      game.cancelRelocationCamera();
      expect(game.shouldSuppressStaticTile(const MapCoord(x: 112, y: 115)), isTrue);

      // Render every keyframe onto real PictureRecorder Canvas (departure, beam, drop, shockwave)
      for (final double step in <double>[0.30, 0.35, 0.78, 0.35, 0.35, 0.35]) {
        fx.advance(step);
        final ui.PictureRecorder rec = ui.PictureRecorder();
        final Canvas canvas = Canvas(rec);
        WorldMapRelocationRenderer.renderEffect(
          canvas: canvas,
          fx: fx,
          fromCenter: const Offset(160, 260),
          toCenter: const Offset(220, 320),
          tileW: 148,
          tileH: 74,
          hqSprite: null,
          accentColor: AppColors.neonTechAccent,
          serverNowUtc: DateTime.now().toUtc(),
        );
        WorldMapRelocationRenderer.renderWarpStreaks(
          canvas: canvas,
          width: 400,
          height: 800,
          intensity: 0.5,
        );
        final ui.Picture pic = rec.endRecording();
        pic.dispose();
      }

      // Past touchdown (p > 0.56), static destination castle should no longer be hidden
      expect(
        fx.suppressesStaticNode(const MapCoord(x: 112, y: 115)),
        isFalse,
      );
      expect(fx.isDone, isTrue);
    },
  );
}
