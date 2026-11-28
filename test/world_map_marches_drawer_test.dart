import 'dart:async';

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
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/data/combat_repository.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/march_detail_sheet.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/world_map_marches_drawer.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_detail_sheet.dart';
import 'package:kom/features/map/presentation/world_map_screen.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-drawer-test';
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

const PlayerProfile _drawerProfile = PlayerProfile(
  id: 'drawer-player-1',
  accountCode: 'KOM-DRW01',
  displayName: 'قائد الميدان',
  hqLevel: 24,
  vipLevel: 5,
  cash: 450000,
  bullion: 320,
  powerScore: 158000,
);

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => _drawerProfile.id;

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _drawerProfile;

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
      profile: _drawerProfile,
      buildings: BuildingCatalog.starterBuildings
          .map(
            (BuildingDefinition d) => PlayerBuilding(
              id: 'b-${d.buildingKey}',
              userId: _drawerProfile.id,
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

class _FakeMapRepo implements WorldMapRepository {
  int viewportFetchCount = 0;

  final Map<String, WorldMapTile> tiles = <String, WorldMapTile>{
    '72_114': const WorldMapTile(
      x: 72,
      y: 114,
      tileType: WorldTileType.playerHq,
      level: 24,
      ownerUserId: 'drawer-player-1',
      ownerName: 'قائد الميدان',
      allianceTag: 'KNG',
      ownerPower: 158000,
    ),
    '76_112': const WorldMapTile(
      x: 76,
      y: 112,
      tileType: WorldTileType.oilWell,
      level: 6,
      ownerUserId: 'drawer-player-1',
      ownerName: 'بئر بترول',
      resourceRemaining: 175000,
      resourceCapacity: 200000,
    ),
    '90_130': const WorldMapTile(
      x: 90,
      y: 130,
      tileType: WorldTileType.rebelCamp,
      level: 8,
      ownerName: 'معسكر متمردين',
      ownerPower: 28000,
    ),
  };

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => tiles['72_114']!;

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(
    MapViewportBounds bounds,
  ) async {
    viewportFetchCount++;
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
    String category = 'custom',
  }) async =>
      WorldMapBookmark(id: 'bm-$x-$y', x: x, y: y, label: label, category: category);

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {}

  @override
  Stream<WorldMapTile> watchTileUpdates() => const Stream<WorldMapTile>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeCombatRepo implements CombatRepository {
  _FakeCombatRepo({required List<WorldMarch> initialMarches})
      : marches = List<WorldMarch>.from(initialMarches);

  final List<WorldMarch> marches;
  final List<String> recalledMarchIds = <String>[];

  @override
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return CombatSnapshot(
      profile: fallbackProfile ?? _drawerProfile,
      defense: CityDefenseState(
        userId: userId,
        wallLevel: 10,
        wallHp: 12000,
        emergencyCenterLevel: 10,
        vaultLevel: 10,
        vaultCash: 0,
        hideoutLevel: 10,
      ),
      units: const <PlayerUnitStack>[
        PlayerUnitStack(
          id: 'stack-inf-5',
          userId: 'drawer-player-1',
          unitType: UnitType.infantry,
          tier: 5,
          readyCount: 5000,
          marchingCount: 3000,
        ),
      ],
      marches: List<WorldMarch>.from(marches),
      rallies: const <WorldRally>[],
      reports: const <BattleReport>[],
    );
  }

  @override
  Future<void> recallMarch({
    required String marchId,
    required String idempotencyKey,
  }) async {
    recalledMarchIds.add(marchId);
    final int idx = marches.indexWhere((WorldMarch m) => m.id == marchId);
    if (idx < 0) {
      return;
    }
    final WorldMarch curr = marches[idx];
    final DateTime now = DateTime.now().toUtc();
    marches[idx] = WorldMarch(
      id: curr.id,
      ownerUserId: curr.ownerUserId,
      ownerName: curr.ownerName,
      marchType: curr.marchType,
      origin: curr.origin,
      target: curr.target,
      targetLabel: curr.targetLabel,
      units: curr.units,
      heroKeys: curr.heroKeys,
      departedAtUtc: now.subtract(const Duration(seconds: 5)),
      arrivesAtUtc: now,
      returnsAtUtc: now.add(const Duration(seconds: 30)),
      status: 'returning',
      lootCash: curr.lootCash,
      targetResourceCap: curr.targetResourceCap,
    );
  }

  @override
  Future<void> activatePeaceShield({
    required int durationHours,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> buildTraps({
    required TrapType trapType,
    required int quantity,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> claimCompletedHealing() async {}

  @override
  Future<void> claimCompletedTraining() async {}

  @override
  Future<void> deleteReport(String reportId) async {}

  @override
  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async =>
      0;

  @override
  Future<void> dispatchMarch({
    required MarchType marchType,
    required int targetX,
    required int targetY,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
    List<String> heroKeys = const <String>[],
  }) async {}

  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<void> joinRally({
    required String rallyId,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> launchRally({
    required int targetX,
    required int targetY,
    required int prepMinutes,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> markReportRead(String reportId) async {}

  @override
  Future<void> resolveDueMarches() async {}

  @override
  Future<void> shareReportToChat({
    required String reportId,
    required String channel,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> speedupUnitHealing({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> speedupUnitTraining({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> startHealUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> trainUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {}

  @override
  Future<bool> toggleReportFavorite(String reportId) async => false;

  @override
  Future<void> updateHideoutShelter({
    required UnitType unitType,
    required int tier,
    required int shelteredCount,
  }) async {}

  @override
  Future<void> upgradeDefenseStructure({
    required DefenseStructureType structure,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> vaultTransferCash({
    required bool isDeposit,
    required int amount,
    required String idempotencyKey,
  }) async {}

  @override
  Stream<void> watchCombatChanges(String userId) => const Stream<void>.empty();
}

WorldMarch _makeMarch({
  required String id,
  required MarchType marchType,
  required MapCoord target,
  required String targetLabel,
  required String status,
  required DateTime nowUtc,
  String? ownerUserId,
  String? ownerName,
  List<String> heroKeys = const <String>[],
  int gatherCap = 0,
}) {
  return WorldMarch(
    id: id,
    ownerUserId: ownerUserId ?? _drawerProfile.id,
    ownerName: ownerName ?? _drawerProfile.displayName,
    marchType: marchType,
    origin: const MapCoord(x: 72, y: 114),
    target: target,
    targetLabel: targetLabel,
    units: const <UnitOrderEntry>[
      UnitOrderEntry(unitType: UnitType.infantry, tier: 5, count: 2500),
      UnitOrderEntry(unitType: UnitType.cargo, tier: 4, count: 1500),
    ],
    heroKeys: heroKeys,
    departedAtUtc: nowUtc.subtract(const Duration(seconds: 60)),
    arrivesAtUtc: status == 'marching'
        ? nowUtc.add(const Duration(seconds: 60))
        : nowUtc.subtract(const Duration(seconds: 30)),
    returnsAtUtc: status == 'returning'
        ? nowUtc.add(const Duration(seconds: 60))
        : nowUtc.add(const Duration(minutes: 25)),
    status: status,
    gatheringStartedAtUtc: status == 'gathering'
        ? nowUtc.subtract(const Duration(minutes: 5))
        : null,
    gatheringEndsAtUtc: status == 'gathering'
        ? nowUtc.add(const Duration(minutes: 15))
        : null,
    gatherRatePerSec: status == 'gathering' ? 120 : 0,
    targetResourceCap: gatherCap,
  );
}

Widget _wrapDrawerTest(
  Widget child, {
  Locale locale = AppConstants.arabicLocale,
}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    locale: locale,
    supportedLocales: AppConstants.supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            PositionedDirectional(
              top: 80,
              start: AppSpacing.xs,
              child: child,
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('liveCoordForMarch', () {
    final DateTime nowUtc = DateTime.utc(2026, 11, 28, 12, 0);

    test('interpolates moving and returning marches and pins stationed ones', () {
      final WorldMarch marching = WorldMarch(
        id: 'm1',
        ownerUserId: 'u1',
        ownerName: 'Commander',
        marchType: MarchType.attack,
        origin: const MapCoord(x: 72, y: 114),
        target: const MapCoord(x: 92, y: 134),
        targetLabel: 'Enemy',
        units: const <UnitOrderEntry>[],
        departedAtUtc: nowUtc.subtract(const Duration(seconds: 30)),
        arrivesAtUtc: nowUtc.add(const Duration(seconds: 30)),
        returnsAtUtc: nowUtc.add(const Duration(seconds: 90)),
        status: 'marching',
      );
      expect(liveCoordForMarch(marching, nowUtc), const MapCoord(x: 82, y: 124));

      final WorldMarch gathering = WorldMarch(
        id: 'm2',
        ownerUserId: 'u1',
        ownerName: 'Commander',
        marchType: MarchType.gather,
        origin: const MapCoord(x: 72, y: 114),
        target: const MapCoord(x: 124, y: 147),
        targetLabel: 'Oil Well',
        units: const <UnitOrderEntry>[],
        departedAtUtc: nowUtc.subtract(const Duration(minutes: 5)),
        arrivesAtUtc: nowUtc.subtract(const Duration(minutes: 4)),
        returnsAtUtc: nowUtc.add(const Duration(minutes: 20)),
        status: 'gathering',
        gatheringStartedAtUtc: nowUtc.subtract(const Duration(minutes: 4)),
        gatheringEndsAtUtc: nowUtc.add(const Duration(minutes: 16)),
      );
      expect(liveCoordForMarch(gathering, nowUtc), const MapCoord(x: 124, y: 147));

      final WorldMarch camping = WorldMarch(
        id: 'm3',
        ownerUserId: 'u1',
        ownerName: 'Commander',
        marchType: MarchType.camp,
        origin: const MapCoord(x: 72, y: 114),
        target: const MapCoord(x: 85, y: 118),
        targetLabel: 'Field Camp',
        units: const <UnitOrderEntry>[],
        departedAtUtc: nowUtc.subtract(const Duration(minutes: 2)),
        arrivesAtUtc: nowUtc.subtract(const Duration(minutes: 1)),
        returnsAtUtc: nowUtc.add(const Duration(hours: 2)),
        status: 'camping',
      );
      expect(liveCoordForMarch(camping, nowUtc), const MapCoord(x: 85, y: 118));

      final WorldMarch returning = WorldMarch(
        id: 'm4',
        ownerUserId: 'u1',
        ownerName: 'Commander',
        marchType: MarchType.attack,
        origin: const MapCoord(x: 72, y: 114),
        target: const MapCoord(x: 92, y: 134),
        targetLabel: 'Returning',
        units: const <UnitOrderEntry>[],
        departedAtUtc: nowUtc.subtract(const Duration(minutes: 2)),
        arrivesAtUtc: nowUtc.subtract(const Duration(seconds: 25)),
        returnsAtUtc: nowUtc.add(const Duration(seconds: 75)),
        status: 'returning',
      );
      // 25 / (25 + 75) = 0.25 from target (92,134) back toward origin (72,114)
      expect(liveCoordForMarch(returning, nowUtc), const MapCoord(x: 87, y: 129));
    });
  });

  group('WorldMapMarchesDrawer widget', () {
    final DateTime nowUtc = DateTime.utc(2026, 11, 28, 12, 0);

    testWidgets(
      'starts collapsed with 0/5 pill and expands to show empty state on 360x640 Arabic viewport',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrapDrawerTest(
            WorldMapMarchesDrawer(
              activeMarches: const <WorldMarch>[],
              maxMarches: 5,
              serverNowUtc: nowUtc,
              isArabic: true,
            ),
          ),
        );

        expect(find.byKey(const Key('map_marches_drawer_toggle')), findsOneWidget);
        expect(find.text('الحملات 0/5'), findsOneWidget);
        expect(find.byKey(const Key('map_marches_side_panel')), findsNothing);

        await tester.tap(find.byKey(const Key('map_marches_drawer_toggle')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('map_marches_side_panel')), findsOneWidget);
        expect(find.byKey(const Key('map_marches_empty_state')), findsOneWidget);
        expect(find.text('لا توجد حملات خارج المقر حالياً'), findsOneWidget);

        await tester.tap(find.byKey(const Key('map_marches_drawer_close')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('map_marches_side_panel')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'lists active marches in English, hides recall on returning, and fires locate/details/recall callbacks without overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? locatedId;
        String? detailsId;
        String? recalledId;

        final List<WorldMarch> marches = <WorldMarch>[
          _makeMarch(
            id: 'm-atk',
            marchType: MarchType.attack,
            target: const MapCoord(x: 90, y: 130),
            targetLabel: 'Rebel Outpost',
            status: 'marching',
            nowUtc: nowUtc,
          ),
          _makeMarch(
            id: 'm-gth',
            marchType: MarchType.gather,
            target: const MapCoord(x: 76, y: 112),
            targetLabel: 'Oil Well',
            status: 'gathering',
            nowUtc: nowUtc,
            gatherCap: 150000,
          ),
          _makeMarch(
            id: 'm-cmp',
            marchType: MarchType.camp,
            target: const MapCoord(x: 82, y: 119),
            targetLabel: 'Crossroads',
            status: 'camping',
            nowUtc: nowUtc,
          ),
          _makeMarch(
            id: 'm-ret',
            marchType: MarchType.attack,
            target: const MapCoord(x: 68, y: 110),
            targetLabel: 'Old Target',
            status: 'returning',
            nowUtc: nowUtc,
          ),
        ];

        await tester.pumpWidget(
          _wrapDrawerTest(
            WorldMapMarchesDrawer(
              activeMarches: marches,
              maxMarches: 5,
              serverNowUtc: nowUtc,
              isArabic: false,
              onLocateMarchTap: (WorldMarch m) => locatedId = m.id,
              onOpenMarchDetailsTap: (WorldMarch m) => detailsId = m.id,
              onRecallMarchTap: (WorldMarch m) => recalledId = m.id,
            ),
            locale: AppConstants.englishLocale,
          ),
        );

        expect(find.text('Marches 4/5'), findsOneWidget);

        await tester.tap(find.byKey(const Key('map_marches_drawer_toggle')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('map_march_drawer_item_m-atk')), findsOneWidget);
        expect(find.byKey(const Key('map_march_drawer_item_m-gth')), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        expect(find.byKey(const Key('map_march_recall_m-atk')), findsOneWidget);
        expect(find.byKey(const Key('map_march_recall_m-gth')), findsOneWidget);
        expect(find.byKey(const Key('map_march_recall_m-cmp')), findsOneWidget);
        expect(find.byKey(const Key('map_march_recall_m-ret')), findsNothing);

        await tester.tap(find.byKey(const Key('map_march_locate_m-atk')));
        await tester.pump();
        expect(locatedId, 'm-atk');

        await tester.tap(find.byKey(const Key('map_march_details_m-gth')));
        await tester.pump();
        expect(detailsId, 'm-gth');

        await tester.tap(find.byKey(const Key('map_march_recall_m-atk')));
        await tester.pump();
        expect(recalledId, 'm-atk');

        await tester.tap(find.byKey(const Key('map_march_recall_m-gth')));
        await tester.pump();
        expect(recalledId, 'm-gth');

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('WorldMapScreen marches drawer integration', () {
    testWidgets(
      'navigates camera to live march location, opens MarchDetailSheet, and recalls both gather and attack marches cleanly',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final DateTime nowUtc = DateTime.now().toUtc();
        final _FakeMapRepo mapRepo = _FakeMapRepo();
        final _FakeCombatRepo combatRepo = _FakeCombatRepo(
          initialMarches: <WorldMarch>[
            _makeMarch(
              id: 'march-gather',
              marchType: MarchType.gather,
              target: const MapCoord(x: 76, y: 112),
              targetLabel: 'بئر بترول',
              status: 'gathering',
              nowUtc: nowUtc,
              heroKeys: const <String>['hero_cargo_omar'],
              gatherCap: 175000,
            ),
            _makeMarch(
              id: 'march-attack',
              marchType: MarchType.attack,
              target: const MapCoord(x: 90, y: 130),
              targetLabel: 'معسكر متمردين',
              status: 'marching',
              nowUtc: nowUtc,
              heroKeys: const <String>['hero_infantry_tariq'],
            ),
            _makeMarch(
              id: 'march-other-player',
              ownerUserId: 'eslam-other-1',
              ownerName: 'EsLam',
              marchType: MarchType.gather,
              target: const MapCoord(x: 41, y: 115),
              targetLabel: 'أرض زراعية',
              status: 'gathering',
              nowUtc: nowUtc,
              gatherCap: 197190,
            ),
          ],
        );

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
          playerProfile: _drawerProfile,
        );

        final HqController hqController = HqController(
          repository: _StubHqRepo(),
          serverTimeSync: timeSync,
        );
        hqController.applyServerProfile(_drawerProfile);

        final WorldMapController mapController = WorldMapController(
          repository: mapRepo,
        );
        final CombatController combatController = CombatController(
          repository: combatRepo,
          serverTimeSync: timeSync,
          onProfileUpdated: (PlayerProfile p) {
            hqController.applyServerProfile(p);
          },
        );
        await combatController.initializeCombat(
          userId: _drawerProfile.id,
          fallbackProfile: _drawerProfile,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              bootControllerProvider.overrideWith((Ref _) => bootController),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              worldMapRepositoryProvider.overrideWithValue(mapRepo),
              worldMapControllerProvider.overrideWith((Ref _) => mapController),
              combatRepositoryProvider.overrideWithValue(combatRepo),
              combatControllerProvider.overrideWith((Ref _) => combatController),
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
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Starts collapsed showing only own active marches (2), ignoring enemy march.
        final int expectedCap = combatController.state.maxMarches;
        expect(combatController.state.worldActiveMarches.length, 3);
        expect(combatController.state.activeMarches.length, 2);
        expect(find.byKey(const Key('map_marches_drawer_toggle')), findsOneWidget);
        expect(find.text('الحملات 2/$expectedCap'), findsOneWidget);
        expect(find.byKey(const Key('map_marches_side_panel')), findsNothing);

        // Expand side marches panel.
        await tester.tap(find.byKey(const Key('map_marches_drawer_toggle')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const Key('map_marches_side_panel')), findsOneWidget);
        expect(find.byKey(const Key('map_march_drawer_item_march-other-player')), findsNothing);
        expect(find.byKey(const Key('map_march_recall_march-other-player')), findsNothing);

        // Tapping the gather march card centers map camera on (76, 112) without opening tile modal.
        await tester.tap(find.byKey(const Key('map_march_drawer_item_march-gather')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(mapController.state.cameraCenter, const MapCoord(x: 76, y: 112));
        expect(find.byType(WorldTileDetailSheet), findsNothing);

        // Opening MarchDetailSheet from the details button displays hero + tier breakdown.
        await tester.tap(find.byKey(const Key('map_march_details_march-gather')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(MarchDetailSheet), findsOneWidget);
        Navigator.of(tester.element(find.byType(MarchDetailSheet))).pop();
        await tester.pumpAndSettle();

        final int fetchesBeforeRecall = mapRepo.viewportFetchCount;

        // Recall gather march directly from side drawer.
        await tester.tap(find.byKey(const Key('map_march_recall_march-gather')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(combatRepo.recalledMarchIds, contains('march-gather'));
        expect(mapRepo.viewportFetchCount, greaterThan(fetchesBeforeRecall));
        expect(find.byKey(const Key('map_march_recall_march-gather')), findsNothing);

        // Recall attack march directly from side drawer as well.
        await tester.tap(find.byKey(const Key('map_march_recall_march-attack')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(combatRepo.recalledMarchIds, contains('march-attack'));
        expect(find.byKey(const Key('map_march_recall_march-attack')), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('CombatState multi-player march isolation', () {
    test('separates worldActiveMarches from own activeMarches including user_id vs id profiles', () {
      final DateTime nowUtc = DateTime.utc(2026, 11, 28, 14, 30);
      final CombatSnapshot snapshot = CombatSnapshot.fromJson(
        <String, Object?>{
          'profile': <String, Object?>{
            'id': 'legacy-profile-pk',
            'user_id': 'auth-uid-khaled',
            'company_name': 'خالد',
            'hq_level': 30,
            'cash': 1000,
            'bullion': 100,
            'power_score': 1300000,
          },
          'max_marches': 5,
          'marches': <Object?>[
            <String, Object?>{
              'id': 'own-march-1',
              'owner_user_id': 'auth-uid-khaled',
              'owner_name': 'خالد',
              'march_type': 'gather',
              'origin_x': 127,
              'origin_y': 150,
              'target_x': 136,
              'target_y': 158,
              'target_label': 'محطة طاقة',
              'status': 'gathering',
              'departed_at': nowUtc.subtract(const Duration(minutes: 10)).toIso8601String(),
              'arrives_at': nowUtc.subtract(const Duration(minutes: 9)).toIso8601String(),
              'returns_at': nowUtc.add(const Duration(minutes: 20)).toIso8601String(),
              'units': const <Object?>[],
            },
            <String, Object?>{
              'id': 'eslam-march-1',
              'owner_user_id': 'auth-uid-eslam',
              'owner_name': 'EsLam',
              'march_type': 'gather',
              'origin_x': 40,
              'origin_y': 110,
              'target_x': 41,
              'target_y': 115,
              'target_label': 'أرض زراعية',
              'status': 'gathering',
              'departed_at': nowUtc.subtract(const Duration(minutes: 2)).toIso8601String(),
              'arrives_at': nowUtc.subtract(const Duration(minutes: 1)).toIso8601String(),
              'returns_at': nowUtc.add(const Duration(minutes: 29)).toIso8601String(),
              'units': const <Object?>[],
            },
          ],
        },
      );

      final CombatState state = CombatState(
        currentUserId: snapshot.ownerUserId,
        profile: snapshot.profile,
        marches: snapshot.marches,
        maxMarches: snapshot.maxMarches,
      );

      expect(state.worldActiveMarches.length, 2);
      expect(state.activeMarches.length, 1);
      expect(state.activeMarches.single.id, 'own-march-1');

      // When the player has no own active marches, enemy marches never block relocation.
      final CombatState onlyEnemy = state.copyWith(
        marches: <WorldMarch>[snapshot.marches[1]],
      );
      expect(onlyEnemy.worldActiveMarches.length, 1);
      expect(onlyEnemy.activeMarches, isEmpty);
    });
  });
}
