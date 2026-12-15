import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/network/device_identity_service.dart';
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
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/flame/world_map_flame_game.dart';
import 'package:kom/features/map/presentation/widgets/coordinate_jump_sheet.dart';
import 'package:kom/features/map/presentation/widgets/royal_capital_radial_overlay.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_detail_sheet.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_radial_overlay.dart';
import 'package:kom/features/map/presentation/world_map_screen.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-map-test';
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

const PlayerProfile _mapProfile = PlayerProfile(
  id: 'map-player-1',
  accountCode: 'KOM-MAP0001',
  displayName: 'مجموعة الآفاق القابضة',
  hqLevel: 8,
  cash: 150000,
  bullion: 80,
  powerScore: 5200,
);

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => _mapProfile.id;

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _mapProfile;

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
      profile: _mapProfile,
      buildings: BuildingCatalog.starterBuildings
          .map(
            (BuildingDefinition d) => PlayerBuilding(
              id: 'b-${d.buildingKey}',
              userId: _mapProfile.id,
              buildingKey: d.buildingKey,
              level: 8,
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
        collectedCash: 0,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        collectedCash: 0,
        buildingsCollectedCount: 0,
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
        collectedCash: 0,
        collectedBullion: 0,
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
        collectedCash: 0,
        collectedBullion: 0,
        collectedDarkMatter: 0,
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
        collectedCash: 0,
        collectedBullion: 0,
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

class _FakeWorldMapRepository implements WorldMapRepository {
  _FakeWorldMapRepository() {
    for (final WorldMapTile tile in _seedTiles) {
      allTiles[tile.coordKey] = tile;
    }
  }

  static final List<WorldMapTile> _seedTiles = <WorldMapTile>[
    const WorldMapTile(
      x: 72,
      y: 114,
      tileType: WorldTileType.playerHq,
      level: 8,
      ownerUserId: 'map-player-1',
      ownerName: 'مجموعة الآفاق القابضة',
      ownerAccountCode: 'KOM-MAP0001',
      ownerPower: 5200,
    ),
    const WorldMapTile(
      x: 74,
      y: 113,
      tileType: WorldTileType.mineralMine,
      level: 5,
      ownerName: 'منجم معادن',
      resourceRemaining: 95000,
      resourceCapacity: 125000,
    ),
    const WorldMapTile(
      x: 71,
      y: 116,
      tileType: WorldTileType.farmland,
      level: 4,
      ownerName: 'أرض زراعية',
      resourceRemaining: 70000,
      resourceCapacity: 100000,
    ),
    const WorldMapTile(
      x: 73,
      y: 115,
      tileType: WorldTileType.powerPlant,
      level: 6,
      ownerName: 'محطة طاقة',
      resourceRemaining: 140000,
      resourceCapacity: 150000,
    ),
    const WorldMapTile(
      x: 70,
      y: 112,
      tileType: WorldTileType.pveFirm,
      level: 6,
      ownerName: 'شركة منافسة Lv.6',
      ownerPower: 3900,
    ),
    const WorldMapTile(
      x: 300,
      y: 300,
      tileType: WorldTileType.globalExchange,
      level: 30,
      ownerName: 'البورصة العالمية',
      occupantTitle: 'ملك المال',
    ),
    const WorldMapTile(
      x: 102,
      y: 98,
      tileType: WorldTileType.oilWell,
      level: 9,
      ownerName: 'بئر بترول',
      resourceRemaining: 210000,
      resourceCapacity: 225000,
    ),
  ];

  final Map<String, WorldMapTile> allTiles = <String, WorldMapTile>{};
  final List<WorldMapBookmark> bookmarks = <WorldMapBookmark>[];
  final List<MapViewportBounds> requestedViewports = <MapViewportBounds>[];
  Completer<WorldMapBookmark>? pendingSaveBookmarkCompleter;
  bool failNextEnsureHq = false;
  final StreamController<WorldMapTile> liveTileController =
      StreamController<WorldMapTile>.broadcast();

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async {
    if (failNextEnsureHq) {
      failNextEnsureHq = false;
      throw const WorldMapActionException(
        message: 'column p.id does not exist',
      );
    }
    return allTiles['72_114']!;
  }

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(
    MapViewportBounds bounds,
  ) async {
    requestedViewports.add(bounds);
    return allTiles.values
        .where((WorldMapTile t) => bounds.contains(t.x, t.y))
        .toList();
  }

  @override
  Future<List<WorldMapBookmark>> fetchBookmarks(String userId) async {
    return List<WorldMapBookmark>.from(bookmarks);
  }

  @override
  Future<WorldMapBookmark> saveBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'favorite',
  }) async {
    final Completer<WorldMapBookmark>? completer = pendingSaveBookmarkCompleter;
    if (completer != null) {
      pendingSaveBookmarkCompleter = null;
      final WorldMapBookmark result = await completer.future;
      bookmarks.add(result);
      return result;
    }
    final WorldMapBookmark saved = WorldMapBookmark(
      id: 'bm-${x}_$y',
      x: x,
      y: y,
      label: label,
      category: category,
    );
    bookmarks.add(saved);
    return saved;
  }

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {
    bookmarks.removeWhere((WorldMapBookmark b) => b.x == x && b.y == y);
  }

  @override
  Stream<WorldMapTile> watchTileUpdates() => liveTileController.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> disposeTest() async {
    await liveTileController.close();
  }
}

Widget _buildMapHarness({
  required _FakeWorldMapRepository repo,
  required ServerTimeSync timeSync,
}) {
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
    playerProfile: _mapProfile,
  );

  final HqController hqController = HqController(
    repository: _StubHqRepo(),
    serverTimeSync: timeSync,
  );
  hqController.applyServerProfile(_mapProfile);

  return ProviderScope(
    key: UniqueKey(),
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
        final Locale locale = ref.watch(localeProvider);
        return MaterialApp(
          theme: AppTheme.darkTheme,
          locale: locale,
          supportedLocales: AppConstants.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const WorldMapScreen(),
        );
      },
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('MapViewportBounds clamps corners and WorldTileType maps all 7 node types', () {
    final MapViewportBounds topLeft = MapViewportBounds.centeredAt(
      const MapCoord(x: 0, y: 0),
    );
    expect(topLeft.minX, 0);
    expect(topLeft.minY, 0);
    expect(topLeft.maxX, 6);
    expect(topLeft.maxY, 6);

    final MapViewportBounds bottomRight = MapViewportBounds.centeredAt(
      const MapCoord(x: 599, y: 599),
    );
    expect(bottomRight.minX, 593);
    expect(bottomRight.minY, 593);
    expect(bottomRight.maxX, 599);
    expect(bottomRight.maxY, 599);

    expect(WorldTileType.fromKey('global_exchange'), WorldTileType.globalExchange);
    expect(WorldTileType.fromKey('player_hq'), WorldTileType.playerHq);
    expect(WorldTileType.fromKey('oil_well'), WorldTileType.oilWell);
    expect(WorldTileType.fromKey('mineral_mine'), WorldTileType.mineralMine);
    expect(WorldTileType.fromKey('farmland'), WorldTileType.farmland);
    expect(WorldTileType.fromKey('power_plant'), WorldTileType.powerPlant);
    expect(WorldTileType.fromKey('pve_firm'), WorldTileType.pveFirm);
    expect(WorldTileType.fromKey('rebel_camp'), WorldTileType.rebelCamp);
    expect(WorldTileType.fromKey('unknown'), WorldTileType.empty);
  });

  testWidgets(
    'WorldMapScreen embeds Flame GameWidget, loads player HQ chunk, and jumps to Global Exchange',
    (WidgetTester tester) async {
      final _FakeWorldMapRepository repo = _FakeWorldMapRepository();
      final ServerTimeSync timeSync = ServerTimeSync();

      await tester.pumpWidget(_buildMapHarness(repo: repo, timeSync: timeSync));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(GameWidget<WorldMapFlameGame>), findsOneWidget);
      expect(find.text('(72, 114)'), findsOneWidget);
      expect(repo.requestedViewports.length, 1);
      expect(repo.requestedViewports.single.contains(74, 113), isTrue);

      await tester.tap(find.byKey(const Key('map_jump_exchange_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('(300, 300)'), findsWidgets);
      expect(find.byType(RoyalCapitalRadialOverlay), findsOneWidget);
      await tester.tap(find.text('تفاصيل'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(WorldTileDetailSheet), findsOneWidget);
      expect(find.text('العاصمة الملكية'), findsNWidgets(2));
      expect(find.text('اللقب السيادي للمسيطر: ملك المال'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );

  testWidgets(
    'CoordinateJumpSheet jumps to Oil Well (102, 98) and bookmarks without fake optimistic state',
    (WidgetTester tester) async {
      final _FakeWorldMapRepository repo = _FakeWorldMapRepository();
      final ServerTimeSync timeSync = ServerTimeSync();

      await tester.pumpWidget(_buildMapHarness(repo: repo, timeSync: timeSync));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      await tester.tap(find.byKey(const Key('map_coord_pill')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CoordinateJumpSheet), findsOneWidget);

      await tester.enterText(find.byKey(const Key('jump_x_field')), '102');
      await tester.enterText(find.byKey(const Key('jump_y_field')), '98');
      await tester.tap(find.byKey(const Key('jump_confirm_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(WorldTileRadialOverlay), findsOneWidget);
      expect(find.text('الجمع'), findsOneWidget);
      expect(find.text('210,000'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tile_radial_details')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(WorldTileDetailSheet), findsOneWidget);
      expect(find.text('بئر بترول'), findsWidgets);
      expect(find.text('210,000 / 225,000'), findsOneWidget);

      final Completer<WorldMapBookmark> pendingBookmark =
          Completer<WorldMapBookmark>();
      repo.pendingSaveBookmarkCompleter = pendingBookmark;

      await tester.tap(find.byKey(const Key('map_toggle_bookmark_button')));
      await tester.pump();

      // Before server confirmation completes, bookmark list must stay empty.
      expect(repo.bookmarks, isEmpty);

      pendingBookmark.complete(
        const WorldMapBookmark(
          id: 'bm-oil-102-98',
          x: 102,
          y: 98,
          label: 'بئر بترول',
          category: 'mine',
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.bookmarks.length, 1);
      expect(repo.bookmarks.single.x, 102);
      expect(repo.bookmarks.single.y, 98);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );

  test(
    'WorldMapController updates live tile state on Realtime stream events',
    () async {
      final _FakeWorldMapRepository repo = _FakeWorldMapRepository();
      final WorldMapController controller = WorldMapController(repository: repo);

      await controller.initializeWorldMap(userId: _mapProfile.id);
      expect(controller.state.tileAt(74, 113).resourceRemaining, 95000);

      repo.liveTileController.add(
        const WorldMapTile(
          x: 74,
          y: 113,
          tileType: WorldTileType.mineralMine,
          level: 5,
          ownerName: 'منجم معادن',
          resourceRemaining: 42000,
          resourceCapacity: 125000,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(controller.state.tileAt(74, 113).resourceRemaining, 42000);

      controller.dispose();
      await repo.disposeTest();
    },
  );

  testWidgets(
    'WorldMapScreen shows actionable retry recovery and initializes HQ cleanly when retried',
    (WidgetTester tester) async {
      final _FakeWorldMapRepository repo = _FakeWorldMapRepository()
        ..failNextEnsureHq = true;
      final ServerTimeSync timeSync = ServerTimeSync();

      await tester.pumpWidget(_buildMapHarness(repo: repo, timeSync: timeSync));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.text('column p.id does not exist'), findsOneWidget);
      expect(find.byKey(const Key('world_map_retry_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('world_map_retry_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byKey(const Key('world_map_retry_button')), findsNothing);
      expect(find.text('(72, 114)'), findsOneWidget);
      expect(repo.requestedViewports.length, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );
}
