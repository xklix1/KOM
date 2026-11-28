import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/components.dart' show Vector2;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/domain/five_stat_combat_engine.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/flame/world_map_flame_game.dart';

class _FakeZoomMapRepository implements WorldMapRepository {
  _FakeZoomMapRepository({required this.myHq});

  final WorldMapTile myHq;
  final List<MapViewportBounds> requestedBounds = <MapViewportBounds>[];
  final StreamController<WorldMapTile> _updates =
      StreamController<WorldMapTile>.broadcast();

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => myHq;

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(MapViewportBounds bounds) async {
    requestedBounds.add(bounds);
    return <WorldMapTile>[myHq];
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
  Stream<WorldMapTile> watchTileUpdates() => _updates.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> disposeTest() async {
    await _updates.close();
  }
}

void main() {
  group('Step 6.13 - Combat Report Buffs & Highlights Models', () {
    test('BattleCombatHighlights parses att_dodge_pct and falls back cleanly for legacy reports', () {
      final BattleCombatHighlights explicit = BattleCombatHighlights.fromJson(
        const <String, Object?>{
          'first_strike_side': 'defender',
          'avg_attacker_speed': 24.5,
          'avg_defender_speed': 28.0,
          'avg_attacker_evasion': 16.0,
          'avg_defender_evasion': 22.0,
          'att_dodge_pct': 18.4,
          'avg_dodge_pct': 24.9,
          'rounds_fought': 3,
        },
      );
      expect(explicit.firstStrikeSide, 'defender');
      expect(explicit.avgAttackerSpeed, 24.5);
      expect(explicit.avgDefenderSpeed, 28.0);
      expect(explicit.attDodgePct, 18.4);
      expect(explicit.avgDodgePct, 24.9);

      // Historical report saved without att_dodge_pct derives from attEvasion + defSpeed
      final BattleCombatHighlights legacy = BattleCombatHighlights.fromJson(
        const <String, Object?>{
          'first_strike_side': 'attacker',
          'avg_attacker_speed': 20.0,
          'avg_defender_speed': 14.0,
          'avg_attacker_evasion': 15.0,
          'avg_defender_evasion': 10.0,
          'avg_dodge_pct': 16.7,
        },
      );
      expect(legacy.attDodgePct, closeTo(27.6, 0.1));
      expect(legacy.avgDodgePct, 16.7);

      final BattleCombatHighlights empty =
          BattleCombatHighlights.fromJson(const <String, Object?>{});
      expect(empty.attDodgePct, 0.0);
      expect(empty.avgDodgePct, 0.0);
    });

    test('BattleBuffProfile parses all class stats, speed/evasion classes, siege, and negative debuffs', () {
      final BattleBuffProfile profile = BattleBuffProfile.fromJson(
        const <String, Object?>{
          'all_attack_bps': 1800,
          'all_defense_bps': -450,
          'all_vitality_bps': 750,
          'all_speed_bps': 600,
          'all_evasion_bps': 400,
          'infantry_attack_bps': 1200,
          'infantry_defense_bps': 900,
          'infantry_vitality_bps': 800,
          'infantry_speed_bps': 350,
          'infantry_evasion_bps': 150,
          'snipers_attack_bps': 500,
          'snipers_defense_bps': -200,
          'snipers_vitality_bps': 450,
          'snipers_speed_bps': 250,
          'snipers_evasion_bps': 550,
          'war_machines_attack_bps': 700,
          'war_machines_defense_bps': 650,
          'war_machines_vitality_bps': 500,
          'war_machines_speed_bps': 100,
          'war_machines_evasion_bps': 600,
          'cargo_attack_bps': 300,
          'cargo_defense_bps': 200,
          'cargo_vitality_bps': 550,
          'cargo_speed_bps': 120,
          'cargo_evasion_bps': 180,
          'siege_attack_bps': 950,
        },
      );

      expect(profile.allAttackBps, 1800);
      expect(profile.allDefenseBps, -450);
      expect(profile.allVitalityBps, 750);
      expect(profile.allSpeedBps, 600);
      expect(profile.allEvasionBps, 400);
      expect(profile.infantryAttackBps, 1200);
      expect(profile.infantrySpeedBps, 350);
      expect(profile.snipersDefenseBps, -200);
      expect(profile.warMachinesEvasionBps, 600);
      expect(profile.cargoEvasionBps, 180);
      expect(profile.siegeAttackBps, 950);
    });

    test('FiveStatCombatEngine keeps class buffs separate from general buffs and records attDodgePct', () {
      final CombatSimulationResult sim = FiveStatCombatEngine.simulate(
        const CombatSimulationInput(
          attackerEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.infantry, tier: 4, count: 120),
          ],
          defenderEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.snipers, tier: 4, count: 100),
          ],
          attackerBuffs: CombatSideBuffs(
            allAttackBps: 2000,
            allEvasionBps: 800,
            classAttackBps: <UnitType, int>{UnitType.infantry: 500},
          ),
        ),
      );

      expect(sim.details.attackerBuffs.allAttackBps, 2000);
      expect(sim.details.attackerBuffs.infantryAttackBps, 500);
      expect(sim.details.combatHighlights.attDodgePct, greaterThan(0));
    });
  });

  group('Step 6.13 - World Map Deep Zoom-Out & LOD', () {
    test('WorldMapConfig scales viewport radius dynamically with zoom out down to 0.25x', () {
      expect(WorldMapConfig.minZoom, 0.25);
      expect(WorldMapConfig.maxZoom, 1.75);
      expect(WorldMapConfig.maxCachedTiles, 750);
      expect(WorldMapConfig.viewportRadiusForZoom(1.0), 6);
      expect(WorldMapConfig.viewportRadiusForZoom(0.55), 8);
      expect(WorldMapConfig.viewportRadiusForZoom(0.42), 10);
      expect(WorldMapConfig.viewportRadiusForZoom(0.25), 12);
    });

    test('WorldMapController clamps zoom at 0.25x and reloads wider bounds without panning', () async {
      const WorldMapTile hq = WorldMapTile(
        x: 100,
        y: 100,
        tileType: WorldTileType.playerHq,
        level: 15,
        ownerUserId: 'u1',
        ownerName: 'خالد',
        allianceTag: 'TST',
      );
      final _FakeZoomMapRepository repo = _FakeZoomMapRepository(myHq: hq);
      final WorldMapController controller = WorldMapController(repository: repo);
      addTearDown(() async {
        controller.dispose();
        await repo.disposeTest();
      });

      await controller.initializeWorldMap(userId: 'u1');
      expect(repo.requestedBounds.length, 1);
      expect(repo.requestedBounds.first.minX, 94);
      expect(repo.requestedBounds.first.maxX, 106);

      controller.setZoom(0.10);
      expect(controller.state.zoom, 0.25);

      await controller.loadViewportAround(const MapCoord(x: 100, y: 100));
      expect(repo.requestedBounds.length, 2);
      expect(repo.requestedBounds.last.minX, 88);
      expect(repo.requestedBounds.last.maxX, 112);

      controller.setZoom(2.40);
      expect(controller.state.zoom, 1.75);
    });

    test('WorldMapFlameGame renders cleanly at 0.25x continental zoom with LOD beacons', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final WorldMapFlameGame game = WorldMapFlameGame();
      await game.onLoad();
      game.onGameResize(Vector2(400, 720));

      const WorldMapTile myHq = WorldMapTile(
        x: 100,
        y: 102,
        tileType: WorldTileType.playerHq,
        level: 30,
        ownerUserId: 'u1',
        ownerName: 'خالد',
        allianceTag: 'TST',
      );
      const WorldMapTile allyHq = WorldMapTile(
        x: 103,
        y: 101,
        tileType: WorldTileType.playerHq,
        level: 18,
        ownerUserId: 'u2',
        ownerName: 'حليف',
        allianceTag: 'TST',
      );
      const WorldMapTile exchange = WorldMapTile(
        x: 100,
        y: 100,
        tileType: WorldTileType.globalExchange,
        level: 30,
        ownerName: 'البورصة العالمية',
      );

      final WorldMapState state = WorldMapState(
        currentUserId: 'u1',
        myHqCoord: myHq.coord,
        cameraCenter: exchange.coord,
        zoom: 0.25,
        tilesByKey: <String, WorldMapTile>{
          myHq.coordKey: myHq,
          allyHq.coordKey: allyHq,
          exchange.coordKey: exchange,
        },
      );

      game.syncState(
        mapState: state,
        centerOnCamera: true,
        serverNowUtc: DateTime.utc(2026, 11, 28, 12, 0),
        myAllianceTag: 'TST',
      );
      expect(game.currentZoom, 0.25);

      game.updateTree(0.016);
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);
      game.render(canvas);
      recorder.endRecording().dispose();
      game.onRemove();
    });
  });
}
