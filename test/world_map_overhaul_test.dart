import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_biome.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/flame/world_map_flame_game.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_detail_sheet.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_radial_overlay.dart';
import 'package:kom/features/map/presentation/world_map_screen.dart';
import 'package:kom/core/network/device_identity_service.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-overhaul-test';
}

class _StubEnvService implements AppEnvironmentService {
  @override
  Future<AppEnvironmentInfo> load() async =>
      const AppEnvironmentInfo(version: '1.0.0', isIos: false);
}

class _StubConfigCache implements ConfigCacheService {
  @override
  Future<String?> readActiveConfigVersion() async => '1.0.0';

  @override
  Future<void> writeActiveConfigVersion(String version) async {}
}

const PlayerProfile _overhaulProfile = PlayerProfile(
  id: 'overhaul-player-1',
  accountCode: 'KOM-OVH01',
  displayName: 'سلطان القارة',
  hqLevel: 24,
  vipLevel: 4,
  cash: 450000,
  bullion: 220,
  powerScore: 5200,
);

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => _overhaulProfile.id;

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _overhaulProfile;

  @override
  Future<DateTime> fetchServerNowUtc() async => DateTime.now().toUtc();

  @override
  Future<SystemSettings> fetchSystemSettings() async => const SystemSettings(
        isMaintenance: false,
        whitelistedDevices: <String>[],
        androidMinVersion: '1.0.0',
        androidLatestVersion: '1.0.0',
        iosMinVersion: '1.0.0',
        iosLatestVersion: '1.0.0',
        activeConfigVersion: '1.0.0',
      );

  @override
  Stream<PlayerSanction> watchPlayerSanctions({
    required String userId,
    required String deviceId,
  }) =>
      const Stream<PlayerSanction>.empty();

  @override
  Stream<SystemSettings> watchSystemSettings() =>
      const Stream<SystemSettings>.empty();
}

class _StubHqRepo implements HqRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(
      profile: _overhaulProfile,
      buildings: BuildingCatalog.starterBuildings
          .map(
            (BuildingDefinition d) => PlayerBuilding(
              id: 'b-${d.buildingKey}',
              userId: _overhaulProfile.id,
              buildingKey: d.buildingKey,
              level: 24,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<CitySnapshot> refreshCity(String userId) =>
      loadAndEnsureInitialCity(userId);

  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<CitySnapshot> syncCompletedUpgrades(String userId) =>
      refreshCity(userId);

  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();
}

class _FakeOverhaulMapRepo implements WorldMapRepository {
  MapViewportBounds? lastRequestedBounds;
  int viewportFetchCount = 0;

  final Map<String, WorldMapTile> tiles = <String, WorldMapTile>{
    '72_114': const WorldMapTile(
      x: 72,
      y: 114,
      tileType: WorldTileType.playerHq,
      level: 24,
      ownerUserId: 'overhaul-player-1',
      ownerName: 'سلطان القارة',
      allianceTag: 'KNG',
      ownerPower: 5200,
    ),
    '76_112': const WorldMapTile(
      x: 76,
      y: 112,
      tileType: WorldTileType.oilWell,
      level: 6,
      ownerName: 'بئر بترول',
      resourceRemaining: 180000,
      resourceCapacity: 200000,
    ),
    '73_115': const WorldMapTile(
      x: 73,
      y: 115,
      tileType: WorldTileType.oilWell,
      level: 2,
      ownerName: 'بئر بترول',
      resourceRemaining: 90000,
      resourceCapacity: 100000,
    ),
    '100_100': const WorldMapTile(
      x: 100,
      y: 100,
      tileType: WorldTileType.globalExchange,
      level: 30,
      ownerName: 'البورصة العالمية',
      occupantTitle: 'ملك المال',
    ),
  };

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => tiles['72_114']!;

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(
    MapViewportBounds bounds,
  ) async {
    viewportFetchCount++;
    lastRequestedBounds = bounds;
    return tiles.values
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
      WorldMapBookmark(id: 'bm-$x-$y', x: x, y: y, label: label, category: category);

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {}

  @override
  Stream<WorldMapTile> watchTileUpdates() => const Stream<WorldMapTile>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Step 5.13 — 2.5D Isometric Math & Continent Geography', () {
    test('tileCenterToScreen and screenToTileCoord invert cleanly across zooms', () {
      final WorldMapFlameGame game = WorldMapFlameGame();
      game.centerOnCoord(const MapCoord(x: 72, y: 114));

      for (final double zoom in <double>[0.25, 0.4, 0.7, 1.0, 1.5]) {
        game.setZoom(zoom);
        for (final MapCoord target in const <MapCoord>[
          MapCoord(x: 72, y: 114),
          MapCoord(x: 75, y: 112),
          MapCoord(x: 70, y: 117),
          MapCoord(x: 74, y: 114),
        ]) {
          final Offset px = game.tileCenterToScreen(
            target.x.toDouble(),
            target.y.toDouble(),
            viewportWidth: 400,
            viewportHeight: 800,
          );
          final MapCoord resolved = game.screenToTileCoord(
            px,
            viewportWidth: 400,
            viewportHeight: 800,
          );
          expect(resolved, target);
        }
      }

      game.setZoom(1.0);
      game.centerOnCoord(const MapCoord(x: 100, y: 100));
      game.panByScreenDelta(const Offset(148.0, 74.0));
      expect(game.currentCameraCoord(), isNot(const MapCoord(x: 100, y: 100)));
      game.panByScreenDelta(const Offset(-148.0, -74.0));
      expect(game.currentCameraCoord(), const MapCoord(x: 100, y: 100));
    });

    test('WorldMapGeography partitions 5 regions, highways, bridges, and clean plaza', () {
      expect(WorldMapGeography.regionAt(100, 100), WorldBiomeRegion.capitalCore);
      expect(WorldMapGeography.regionAt(100, 30), WorldBiomeRegion.northernHighlands);
      expect(WorldMapGeography.regionAt(35, 100), WorldBiomeRegion.westernOilBasin);
      expect(WorldMapGeography.regionAt(165, 100), WorldBiomeRegion.easternEmeraldEstates);
      expect(WorldMapGeography.regionAt(100, 175), WorldBiomeRegion.southernWaterfront);

      expect(WorldMapGeography.isCapitalPlaza(300, 300), isTrue);
      expect(WorldMapGeography.isCardinalHighway(300, 50), isTrue);
      expect(WorldMapGeography.isWaterTile(225, 225), isTrue);
      expect(WorldMapGeography.decorKindAt(300, 300), WorldDecorKind.none);
      expect(WorldMapGeography.decorKindAt(300, 50), WorldDecorKind.none);
    });
  });

  group('Step 5.13 — Conquerors HUD, MiniMap, Radar & Home Indicator', () {
    testWidgets(
      'supports Mini-Map jump, Home Direction return, collapsible filters, and Radar Search for Lv.5+ Oil Well',
      (WidgetTester tester) async {
        final _FakeOverhaulMapRepo repo = _FakeOverhaulMapRepo();
        final ServerTimeSync timeSync = ServerTimeSync();
        final BootController bootController = BootController(
          repository: _StubBootRepo(),
          isBackendConfigured: true,
          deviceIdentityService: _StubDeviceService(),
          appEnvironmentService: _StubEnvService(),
          configCacheService: _StubConfigCache(),
          serverTimeSync: timeSync,
        );
        bootController.state = const BootState(
          progress: 1.0,
          stage: BootStage.ready,
          gateStatus: BootGateStatus.ready,
          playerProfile: _overhaulProfile,
        );
        final HqController hqController = HqController(
          repository: _StubHqRepo(),
          serverTimeSync: timeSync,
        );
        hqController.applyServerProfile(_overhaulProfile);

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              bootControllerProvider.overrideWith((Ref _) => bootController),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              worldMapRepositoryProvider.overrideWithValue(repo),
              worldMapControllerProvider.overrideWith(
                (Ref _) => WorldMapController(repository: repo),
              ),
            ],
            child: Consumer(
              builder: (BuildContext context, WidgetRef ref, Widget? _) {
                return MaterialApp(
                  theme: AppTheme.darkTheme,
                  locale: ref.watch(localeProvider),
                  supportedLocales: AppConstants.supportedLocales,
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  home: const WorldMapScreen(),
                );
              },
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        // Top Conquerors Imperial Strip & bottom City monument return
        expect(find.text('VIP 4'), findsOneWidget);
        expect(find.text('المدينة'), findsOneWidget);
        expect(find.byKey(const Key('map_home_direction_pill')), findsNothing);
        expect(find.byKey(const Key('map_filter_oil_well')), findsNothing);

        // Toggle collapsible filter bar
        await tester.tap(find.byKey(const Key('map_filter_toggle_button')));
        await tester.pump();
        expect(find.byKey(const Key('map_filter_oil_well')), findsOneWidget);
        await tester.tap(find.byKey(const Key('map_filter_toggle_button')));
        await tester.pump();

        // Open Continent Mini-Map and jump to Capital (100, 100)
        await tester.tap(find.byKey(const Key('map_minimap_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const Key('world_minimap_dialog')), findsOneWidget);

        await tester.tap(find.text('العاصمة'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byKey(const Key('world_minimap_dialog')), findsNothing);
        expect(find.text('(300, 300)'), findsWidgets);
        // Far away from HQ (72,114) -> Home Direction Pill appears!
        expect(find.byKey(const Key('map_home_direction_pill')), findsOneWidget);

        // Tap Home Direction Pill to return directly to My HQ
        await tester.tap(find.byKey(const Key('map_home_direction_pill')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('(72, 114)'), findsWidgets);
        expect(find.byKey(const Key('map_home_direction_pill')), findsNothing);
        if (find.byType(WorldTileDetailSheet).evaluate().isNotEmpty) {
          Navigator.of(
            tester.element(find.byType(WorldTileDetailSheet)),
          ).pop();
          await tester.pumpAndSettle();
        }

        // Open Radar Search and locate Lv.5+ Oil Well at (76, 112)
        await tester.tap(find.byKey(const Key('map_radar_search_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const Key('world_map_radar_sheet')), findsOneWidget);

        await tester.tap(find.byKey(const Key('radar_type_oil_well')));
        await tester.pump();
        for (int i = 0; i < 5; i++) {
          await tester.tap(find.byKey(const Key('radar_level_plus')));
          await tester.pump();
        }
        expect(find.text('6 / 10'), findsOneWidget);

        await tester.tap(find.byKey(const Key('radar_search_confirm_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(WorldTileRadialOverlay), findsOneWidget);
        expect(find.text('X: 76, Y: 112'), findsOneWidget);

        await tester.tap(find.byKey(const Key('tile_radial_details')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(WorldTileDetailSheet), findsOneWidget);
        expect(find.text('(76, 112)'), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'zoom-out button scales down to 0.25x continent view and expands viewport bounds to radius 12',
      (WidgetTester tester) async {
        final _FakeOverhaulMapRepo repo = _FakeOverhaulMapRepo();
        final ServerTimeSync timeSync = ServerTimeSync();
        final BootController bootController = BootController(
          repository: _StubBootRepo(),
          isBackendConfigured: true,
          deviceIdentityService: _StubDeviceService(),
          appEnvironmentService: _StubEnvService(),
          configCacheService: _StubConfigCache(),
          serverTimeSync: timeSync,
        );
        bootController.state = const BootState(
          progress: 1.0,
          stage: BootStage.ready,
          gateStatus: BootGateStatus.ready,
          playerProfile: _overhaulProfile,
        );
        final HqController hqController = HqController(
          repository: _StubHqRepo(),
          serverTimeSync: timeSync,
        );
        hqController.applyServerProfile(_overhaulProfile);

        final WorldMapController mapController = WorldMapController(
          repository: repo,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              bootControllerProvider.overrideWith((Ref _) => bootController),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              worldMapRepositoryProvider.overrideWithValue(repo),
              worldMapControllerProvider.overrideWith((Ref _) => mapController),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: AppConstants.arabicLocale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const WorldMapScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        expect(mapController.state.zoom, 1.0);
        expect(repo.lastRequestedBounds?.maxX, 78);

        for (int i = 0; i < 8; i++) {
          await tester.tap(find.byKey(const Key('map_zoom_out_button')));
          await tester.pump();
        }
        expect(mapController.state.zoom, closeTo(WorldMapConfig.minZoom, 0.0001));

        // Let debounced viewport loader trigger after zoom out
        await tester.pump(const Duration(milliseconds: 400));
        expect(repo.lastRequestedBounds, isNotNull);
        expect(repo.lastRequestedBounds!.minX, 60);
        expect(repo.lastRequestedBounds!.maxX, 84);
        expect(repo.lastRequestedBounds!.minY, 102);
        expect(repo.lastRequestedBounds!.maxY, 126);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  });
}
