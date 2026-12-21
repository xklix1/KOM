import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/conquerors_hud/conquerors_top_hud.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/bag/data/bag_repository.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/data/combat_repository.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/barracks_recruit_screen.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/commander/data/commander_repository.dart';
import 'package:kom/features/commander/domain/commander_city_details.dart';
import 'package:kom/features/commander/presentation/commander_power_screen.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/building_radial_action_ring.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_detail_sheet.dart';
import 'package:kom/core/network/device_identity_service.dart';

final RegExp _uuidV4Regex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

const PlayerProfile _uiOverhaulProfile = PlayerProfile(
  id: 'overhaul-u1',
  accountCode: 'KOM-884380',
  displayName: 'السلطان المنصور',
  hqLevel: 24,
  vipLevel: 5,
  cash: 900000,
  food: 800000,
  iron: 700000,
  oil: 500000,
  bullion: 500,
  powerScore: 152989,
  staminaMax: 150,
);

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-ui-overhaul';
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

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => _uiOverhaulProfile.id;

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _uiOverhaulProfile;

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

class _FakeHqRepo implements HqRepository {
  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(
      profile: _uiOverhaulProfile,
      buildings: BuildingCatalog.allBuildings
          .map(
            (BuildingDefinition d) => PlayerBuilding(
              id: 'b-${d.buildingKey}',
              userId: userId,
              buildingKey: d.buildingKey,
              level: 20,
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

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeOverhaulCombatRepo
    implements CombatRepository, InstantTrainingCombatRepository {
  PlayerProfile profile = _uiOverhaulProfile;
  List<PlayerUnitStack> units = const <PlayerUnitStack>[
    PlayerUnitStack(
      id: 'u-inf-1',
      userId: 'overhaul-u1',
      unitType: UnitType.infantry,
      tier: 1,
      readyCount: 100,
    ),
    PlayerUnitStack(
      id: 'u-snp-1',
      userId: 'overhaul-u1',
      unitType: UnitType.snipers,
      tier: 1,
      readyCount: 40,
    ),
    PlayerUnitStack(
      id: 'u-wm-1',
      userId: 'overhaul-u1',
      unitType: UnitType.warMachines,
      tier: 1,
      readyCount: 20,
    ),
    PlayerUnitStack(
      id: 'u-crg-1',
      userId: 'overhaul-u1',
      unitType: UnitType.cargo,
      tier: 1,
      readyCount: 15,
    ),
  ];

  int trainCalls = 0;
  int instantTrainCalls = 0;
  UnitType? lastTrainedType;
  int? lastTrainedTier;
  int? lastTrainedQty;
  int? lastInstantMaxBullion;
  String? lastIdempotencyKey;
  MarchType? lastMarchType;
  int? lastMarchTargetX;
  int? lastMarchTargetY;

  @override
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return CombatSnapshot(
      profile: profile,
      defense: CityDefenseState(
        userId: userId,
        wallLevel: 8,
        wallHp: 12000,
      ),
      units: units,
      marches: const <WorldMarch>[],
      rallies: const <WorldRally>[],
      reports: const <BattleReport>[],
      maxMarches: 3,
    );
  }

  @override
  Future<void> trainUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {
    trainCalls++;
    lastTrainedType = unitType;
    lastTrainedTier = tier;
    lastTrainedQty = quantity;
    lastIdempotencyKey = idempotencyKey;
  }

  @override
  Future<void> trainUnitsInstant({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
    int? maxBullionCost,
  }) async {
    instantTrainCalls++;
    lastTrainedType = unitType;
    lastTrainedTier = tier;
    lastTrainedQty = quantity;
    lastInstantMaxBullion = maxBullionCost;
    lastIdempotencyKey = idempotencyKey;
    profile = profile.copyWith(bullion: profile.bullion - (maxBullionCost ?? 1));
  }

  @override
  Future<void> claimCompletedTraining() async {}

  @override
  Future<void> startHealUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> claimCompletedHealing() async {}

  @override
  Future<void> speedupUnitTraining({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> speedupUnitHealing({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> upgradeDefenseStructure({
    required DefenseStructureType structure,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> buildTraps({
    required TrapType trapType,
    required int quantity,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> vaultTransferCash({
    required bool isDeposit,
    required int amount,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> updateHideoutShelter({
    required UnitType unitType,
    required int tier,
    required int shelteredCount,
  }) async {}

  @override
  Future<void> activatePeaceShield({
    required int durationHours,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> dispatchMarch({
    required MarchType marchType,
    required int targetX,
    required int targetY,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
    List<String> heroKeys = const <String>[],
  }) async {
    lastMarchType = marchType;
    lastMarchTargetX = targetX;
    lastMarchTargetY = targetY;
    lastIdempotencyKey = idempotencyKey;
  }

  @override
  Future<void> launchRally({
    required int targetX,
    required int targetY,
    required int prepMinutes,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> joinRally({
    required String rallyId,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> recallMarch({
    required String marchId,
    required String idempotencyKey,
  }) async {}

  @override
  Future<void> resolveDueMarches() async {}

  @override
  Future<void> markReportRead(String reportId) async {}

  @override
  Future<bool> toggleReportFavorite(String reportId) async => false;

  @override
  Future<void> deleteReport(String reportId) async {}

  @override
  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async =>
      0;

  @override
  Future<void> shareReportToChat({
    required String reportId,
    required String channel,
    required String idempotencyKey,
  }) async {}

  @override
  Stream<void> watchCombatChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeRelocatableMapRepo
    implements WorldMapRepository, RelocatableWorldMapRepository {
  final Map<String, WorldMapTile> tiles = <String, WorldMapTile>{
    '72_114': const WorldMapTile(
      x: 72,
      y: 114,
      tileType: WorldTileType.playerHq,
      level: 24,
      ownerUserId: 'overhaul-u1',
      ownerName: 'السلطان المنصور',
      ownerPower: 152989,
    ),
    '77_114': const WorldMapTile(
      x: 77,
      y: 114,
      tileType: WorldTileType.camp,
      level: 1,
      occupyingMarchId: 'm-camp-mine',
      occupyingUserId: 'overhaul-u1',
      occupyingOwnerName: 'السلطان المنصور',
      occupyingAllianceTag: 'KNG',
    ),
    '78_114': const WorldMapTile(
      x: 78,
      y: 114,
      tileType: WorldTileType.camp,
      level: 1,
      occupyingMarchId: 'm-camp-rival',
      occupyingUserId: 'rival-u2',
      occupyingOwnerName: 'قائد خصم',
      occupyingAllianceTag: 'RIV',
    ),
    '100_100': const WorldMapTile(
      x: 100,
      y: 100,
      tileType: WorldTileType.globalExchange,
      level: 30,
      ownerName: 'البورصة العالمية',
    ),
  };

  int relocateCalls = 0;
  int? lastTargetX;
  int? lastTargetY;
  int? lastMaxBullionCost;
  String? lastIdempotencyKey;

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async =>
      tiles.values.firstWhere((WorldMapTile t) => t.tileType == WorldTileType.playerHq);

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(
    MapViewportBounds bounds,
  ) async =>
      tiles.values.where((WorldMapTile t) => bounds.contains(t.x, t.y)).toList();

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
      WorldMapBookmark(id: 'bm', x: x, y: y, label: label, category: category);

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {}

  @override
  Future<WorldMapTile> relocateCity({
    required int targetX,
    required int targetY,
    required String idempotencyKey,
    int? maxBullionCost,
  }) async {
    relocateCalls++;
    lastTargetX = targetX;
    lastTargetY = targetY;
    lastMaxBullionCost = maxBullionCost;
    lastIdempotencyKey = idempotencyKey;

    tiles.remove('72_114');
    final WorldMapTile moved = WorldMapTile(
      x: targetX,
      y: targetY,
      tileType: WorldTileType.playerHq,
      level: 24,
      ownerUserId: _uiOverhaulProfile.id,
      ownerName: _uiOverhaulProfile.displayName,
      ownerPower: _uiOverhaulProfile.powerScore,
    );
    tiles[moved.coordKey] = moved;
    return moved;
  }

  @override
  Stream<WorldMapTile> watchTileUpdates() => const Stream<WorldMapTile>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeBagRepo implements BagRepository {
  _FakeBagRepo({required this.items});

  List<PlayerBagItem> items;

  @override
  Future<BagSnapshot> loadBag({PlayerProfile? fallbackProfile}) async {
    return BagSnapshot(
      profile: fallbackProfile ?? _uiOverhaulProfile,
      items: items,
      catalog: BagCatalog.defaultDefinitions,
    );
  }

  @override
  Future<BagSnapshot> useItem({
    required String itemKey,
    required int quantity,
    required String idempotencyKey,
    String? targetType,
    String? targetId,
  }) async =>
      loadBag();
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Assets — Bag, Crystal & March Action Sprites', () {
    test('all 26 bag items, 24 crystal assets, and march action PNGs resolve and exist on disk', () {
      expect(GameAssets.bagItemAssetKeys.length, 26);
      for (final String uiPath in const <String>[
        GameAssets.btnMarchTarget,
        GameAssets.btnMarchTroops,
        GameAssets.btnMarchSpeedup,
      ]) {
        expect(File(uiPath).existsSync(), isTrue, reason: 'Missing $uiPath');
      }
      for (final String key in GameAssets.bagItemAssetKeys) {
        final String? path = GameAssets.bagItemAsset(key);
        expect(path, 'assets/images/bag/$key.png');
        expect(File(path!).existsSync(), isTrue, reason: 'Missing file: $path');
      }

      int crystalCount = 0;
      for (final CrystalColor color in CrystalColor.values) {
        for (int lv = 1; lv <= 6; lv++) {
          final String? path = GameAssets.crystalAsset(color.key, lv);
          expect(path, 'assets/images/crystals/crystal_${color.key}_lv$lv.png');
          expect(File(path!).existsSync(), isTrue, reason: 'Missing file: $path');
          expect(GameAssets.bagItemAsset('crystal_${color.key}_lv$lv'), path);
          crystalCount++;
        }
      }
      expect(crystalCount, 24);
    });
  });

  group('ConquerorsTopHud & CommanderPowerScreen (/commander-power)', () {
    test('CommanderCityDetails.fromJson parses full server breakdown cleanly', () {
      final CommanderCityDetails parsed = CommanderCityDetails.fromJson(
        <String, Object?>{
          'power_breakdown': <String, Object?>{
            'total_power': 152989019,
            'commander_power': 2621500,
            'heroes_power': 93581383,
            'troops_power': 3655331,
            'buildings_power': 23192390,
            'science_power': 18931081,
            'traps_power': 5802,
            'gear_power': 9974405,
            'mega_power': 0,
          },
          'troops': <String, Object?>{
            'total_in_citadel': 1044100,
            'infantry': 176800,
            'snipers': 345200,
            'war_machines': 199300,
            'cargo': 322800,
            'marching': 900,
            'wounded': 0,
          },
          'battle_record': <String, Object?>{
            'kills_total': 74527560,
            'wins_count': 6874,
            'spy_count': 3088,
            'losses_total': 15797543,
            'healed_total': 66666780,
          },
          'military_stats': <String, Object?>{
            'max_marches': 5,
            'max_march_heroes': 2,
            'wall_level': 24,
            'wall_hp': 26700,
            'stamina_max': 150,
          },
          'alliance': <String, Object?>{
            'name': 'صقور النخبة',
            'tag': 'ELITE',
          },
        },
      );

      expect(parsed.powerScore, 152989019);
      expect(parsed.totalInCitadel, 1044100);
      expect(parsed.killsTotal, 74527560);
      expect(parsed.maxMarches, 5);
      expect(parsed.allianceTag, 'ELITE');
    });

    testWidgets(
      'ConquerorsTopHud omits display name clutter & routes Power Crest to CommanderPowerScreen',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final ServerTimeSync timeSync = ServerTimeSync();
        final _FakeOverhaulCombatRepo combatRepo = _FakeOverhaulCombatRepo();
        final _FakeHqRepo hqRepo = _FakeHqRepo();
        final GoRouter router = GoRouter(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (BuildContext ctx, GoRouterState _) => Scaffold(
                body: SafeArea(
                  child: ConquerorsTopHud(
                    profile: _uiOverhaulProfile,
                    hqLevel: _uiOverhaulProfile.hqLevel,
                    isArabic: true,
                    onProfileTap: () {},
                    onPowerTap: () => ctx.push('/commander-power'),
                    onVipTap: () {},
                    onStoreTap: () {},
                  ),
                ),
              ),
            ),
            GoRoute(
              path: '/commander-power',
              builder: (BuildContext _, GoRouterState _) =>
                  const CommanderPowerScreen(),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              deviceIdentityServiceProvider.overrideWithValue(_StubDeviceService()),
              appEnvironmentServiceProvider.overrideWithValue(_StubEnvService()),
              configCacheServiceProvider.overrideWithValue(_StubConfigCache()),
              bootRepositoryProvider.overrideWithValue(_StubBootRepo()),
              hqRepositoryProvider.overrideWithValue(hqRepo),
              combatRepositoryProvider.overrideWithValue(combatRepo),
              commanderDetailsRepositoryProvider.overrideWithValue(null),
              hqControllerProvider.overrideWith(
                (Ref _) => HqController(
                  repository: hqRepo,
                  serverTimeSync: timeSync,
                )..initializeCity(
                    userId: _uiOverhaulProfile.id,
                    fallbackProfile: _uiOverhaulProfile,
                  ),
              ),
              combatControllerProvider.overrideWith(
                (Ref _) => CombatController(
                  repository: combatRepo,
                  serverTimeSync: timeSync,
                )..initializeCombat(
                    userId: _uiOverhaulProfile.id,
                    fallbackProfile: _uiOverhaulProfile,
                  ),
              ),
            ],
            child: MaterialApp.router(
              locale: AppConstants.arabicLocale,
              supportedLocales: const <Locale>[
                AppConstants.arabicLocale,
                AppConstants.englishLocale,
              ],
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: AppTheme.darkTheme,
              routerConfig: router,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(find.byKey(const Key('hud_power_crest')), findsOneWidget);
        expect(find.text(_uiOverhaulProfile.displayName), findsNothing);
        final double profileTop =
            tester.getTopLeft(find.byKey(const Key('hud_profile_crest'))).dy;
        final double vipTop =
            tester.getTopLeft(find.byKey(const Key('hud_vip_crest'))).dy;
        final double powerTop =
            tester.getTopLeft(find.byKey(const Key('hud_power_crest'))).dy;
        final double storeTop = tester
            .getTopLeft(find.byKey(const Key('hud_bullion_store_button')))
            .dy;
        expect(profileTop, greaterThanOrEqualTo(0));
        expect(vipTop, greaterThan(profileTop));
        expect(powerTop, greaterThan(profileTop));
        expect(storeTop, greaterThan(profileTop));
        expect(vipTop, lessThan(140));
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('hud_power_crest')));
        await tester.pumpAndSettle();

        expect(find.byType(CommanderPowerScreen), findsOneWidget);
        expect(find.text(_uiOverhaulProfile.displayName), findsOneWidget);
        expect(find.textContaining('175'), findsOneWidget);
        expect(find.text('100'), findsOneWidget);

        final Finder upgradeBtn =
            find.byKey(const Key('commander_upgrade_power_button'));
        await tester.ensureVisible(upgradeBtn);
        await tester.tap(upgradeBtn);
        await tester.pumpAndSettle();
        expect(find.text('ترقية قوة الإمبراطورية'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Dedicated Barracks Screen (/recruit/:unitType) & Radial Routing', () {
    testWidgets(
      'Radial ring labels Infantry Barracks "تجنيد" and navigates to single-class BarracksRecruitScreen with timed + instant bullion recruitment',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final ServerTimeSync timeSync = ServerTimeSync();
        final _FakeOverhaulCombatRepo combatRepo = _FakeOverhaulCombatRepo();
        final _FakeHqRepo hqRepo = _FakeHqRepo();
        const PlayerBuilding infBarracks = PlayerBuilding(
          id: 'b-inf',
          userId: 'overhaul-u1',
          buildingKey: 'infantry_barracks',
          level: 20,
        );

        final GoRouter router = GoRouter(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (BuildContext ctx, GoRouterState _) => Scaffold(
                body: Stack(
                  children: <Widget>[
                    BuildingRadialActionRing(
                      building: infBarracks,
                      screenAnchor: const Offset(180, 300),
                      viewportSize: const Size(360, 640),
                      serverNowUtc: DateTime.now().toUtc(),
                      isArabic: true,
                      onDismiss: () {},
                      onSelectBuilding: (PlayerBuilding _) {},
                    ),
                  ],
                ),
              ),
            ),
            GoRoute(
              path: '/recruit/:unitType',
              builder: (BuildContext _, GoRouterState state) =>
                  BarracksRecruitScreen(
                unitType: UnitType.fromKey(state.pathParameters['unitType']),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              deviceIdentityServiceProvider.overrideWithValue(_StubDeviceService()),
              appEnvironmentServiceProvider.overrideWithValue(_StubEnvService()),
              configCacheServiceProvider.overrideWithValue(_StubConfigCache()),
              bootRepositoryProvider.overrideWithValue(_StubBootRepo()),
              hqRepositoryProvider.overrideWithValue(hqRepo),
              combatRepositoryProvider.overrideWithValue(combatRepo),
              hqControllerProvider.overrideWith(
                (Ref _) => HqController(
                  repository: hqRepo,
                  serverTimeSync: timeSync,
                )..initializeCity(
                    userId: _uiOverhaulProfile.id,
                    fallbackProfile: _uiOverhaulProfile,
                  ),
              ),
              combatControllerProvider.overrideWith(
                (Ref _) => CombatController(
                  repository: combatRepo,
                  serverTimeSync: timeSync,
                )..initializeCombat(
                    userId: _uiOverhaulProfile.id,
                    fallbackProfile: _uiOverhaulProfile,
                  ),
              ),
            ],
            child: MaterialApp.router(
              locale: AppConstants.arabicLocale,
              supportedLocales: const <Locale>[
                AppConstants.arabicLocale,
                AppConstants.englishLocale,
              ],
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: AppTheme.darkTheme,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('radial_action_enter')), findsOneWidget);
        expect(find.text('تجنيد'), findsOneWidget);

        await tester.tap(find.byKey(const Key('radial_action_enter')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(BarracksRecruitScreen), findsOneWidget);
        expect(find.text('ثكنة المشاة'), findsOneWidget);
        expect(find.text('أكاديمية القناصة'), findsNothing);
        expect(find.byKey(const Key('recruit_tier_chip_1')), findsOneWidget);
        final Finder tier10Finder = find.byKey(const Key('recruit_tier_chip_10'));
        await tester.scrollUntilVisible(
          tier10Finder,
          120,
          scrollable: find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        );
        expect(tier10Finder, findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('recruit_quantity_field')),
          '25',
        );
        await tester.pump();

        final Finder trainBtn = find.byKey(const Key('recruit_train_button'));
        await tester.ensureVisible(trainBtn);
        await tester.tap(trainBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(combatRepo.trainCalls, 1);
        expect(combatRepo.lastTrainedType, UnitType.infantry);
        expect(combatRepo.lastTrainedQty, 25);
        expect(combatRepo.lastIdempotencyKey, matches(_uuidV4Regex));

        final Finder instantBtn =
            find.byKey(const Key('recruit_instant_button'));
        await tester.ensureVisible(instantBtn);
        await tester.tap(instantBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('confirm_bullion_speedup_button')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('confirm_bullion_speedup_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(combatRepo.instantTrainCalls, 1);
        expect(combatRepo.lastTrainedType, UnitType.infantry);
        expect(combatRepo.lastTrainedQty, 25);
        expect(combatRepo.lastInstantMaxBullion, greaterThan(0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('World Map Empty Tile Relocate + Occupy / Camp Flows', () {
    Future<void> pumpTileSheet(
      WidgetTester tester, {
      required MapCoord coord,
      required _FakeRelocatableMapRepo mapRepo,
      required _FakeOverhaulCombatRepo combatRepo,
      required _FakeBagRepo bagRepo,
    }) async {
      final ServerTimeSync timeSync = ServerTimeSync();
      final _FakeHqRepo hqRepo = _FakeHqRepo();
      final WorldMapController mapCtrl = WorldMapController(repository: mapRepo);
      await mapCtrl.initializeWorldMap(userId: _uiOverhaulProfile.id);

      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey<String>('${coord.x}_${coord.y}_${bagRepo.items.length}'),
          overrides: <Override>[
            serverTimeProvider.overrideWith((Ref _) => timeSync),
            deviceIdentityServiceProvider.overrideWithValue(_StubDeviceService()),
            appEnvironmentServiceProvider.overrideWithValue(_StubEnvService()),
            configCacheServiceProvider.overrideWithValue(_StubConfigCache()),
            bootRepositoryProvider.overrideWithValue(_StubBootRepo()),
            hqRepositoryProvider.overrideWithValue(hqRepo),
            combatRepositoryProvider.overrideWithValue(combatRepo),
            worldMapRepositoryProvider.overrideWithValue(mapRepo),
            bagRepositoryProvider.overrideWithValue(bagRepo),
            hqControllerProvider.overrideWith(
              (Ref _) => HqController(
                repository: hqRepo,
                serverTimeSync: timeSync,
              )..initializeCity(
                  userId: _uiOverhaulProfile.id,
                  fallbackProfile: _uiOverhaulProfile,
                ),
            ),
            combatControllerProvider.overrideWith(
              (Ref _) => CombatController(
                repository: combatRepo,
                serverTimeSync: timeSync,
              )..initializeCombat(
                  userId: _uiOverhaulProfile.id,
                  fallbackProfile: _uiOverhaulProfile,
                ),
            ),
            worldMapControllerProvider.overrideWith((Ref _) => mapCtrl),
            bagControllerProvider.overrideWith(
              (Ref _) => BagController(repository: bagRepo)
                ..initializeBag(fallbackProfile: _uiOverhaulProfile),
            ),
          ],
          child: MaterialApp(
            locale: AppConstants.arabicLocale,
            supportedLocales: const <Locale>[
              AppConstants.arabicLocale,
              AppConstants.englishLocale,
            ],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (BuildContext ctx) => Center(
                  child: ElevatedButton(
                    key: const Key('open_tile_sheet_btn'),
                    onPressed: () => WorldTileDetailSheet.show(ctx, coord: coord),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open_tile_sheet_btn')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'Empty tile offers Relocate City (free ticket first, then 150 Bullion) and Occupy/Camp',
      (WidgetTester tester) async {
        final _FakeRelocatableMapRepo mapRepo = _FakeRelocatableMapRepo();
        final _FakeOverhaulCombatRepo combatRepo = _FakeOverhaulCombatRepo();
        final _FakeBagRepo ticketBag = _FakeBagRepo(
          items: const <PlayerBagItem>[
            PlayerBagItem(itemKey: 'city_relocate', quantity: 1),
          ],
        );

        await pumpTileSheet(
          tester,
          coord: const MapCoord(x: 75, y: 114),
          mapRepo: mapRepo,
          combatRepo: combatRepo,
          bagRepo: ticketBag,
        );

        expect(find.byKey(const Key('tile_action_relocate_city')), findsOneWidget);
        expect(find.byKey(const Key('tile_action_camp')), findsOneWidget);

        await tester.tap(find.byKey(const Key('tile_action_relocate_city')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('confirm_relocate_ticket_button')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('confirm_relocate_ticket_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(mapRepo.relocateCalls, 1);
        expect(mapRepo.lastTargetX, 75);
        expect(mapRepo.lastTargetY, 114);
        expect(mapRepo.lastMaxBullionCost, 0);
        expect(mapRepo.lastIdempotencyKey, matches(_uuidV4Regex));

        // Now verify Bullion 150 fallback when bag tickets == 0
        final _FakeBagRepo emptyBag = _FakeBagRepo(items: const <PlayerBagItem>[]);
        await pumpTileSheet(
          tester,
          coord: const MapCoord(x: 76, y: 114),
          mapRepo: mapRepo,
          combatRepo: combatRepo,
          bagRepo: emptyBag,
        );

        await tester.tap(find.byKey(const Key('tile_action_relocate_city')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('confirm_bullion_speedup_button')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('confirm_bullion_speedup_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(mapRepo.relocateCalls, 2);
        expect(mapRepo.lastMaxBullionCost, 150);

        // Now verify Occupy / Camp launches MarchDispatchSheet with MarchType.camp
        await pumpTileSheet(
          tester,
          coord: const MapCoord(x: 74, y: 114),
          mapRepo: mapRepo,
          combatRepo: combatRepo,
          bagRepo: emptyBag,
        );

        await tester.tap(find.byKey(const Key('tile_action_camp')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(MarchDispatchSheet), findsOneWidget);
        final MarchDispatchSheet dispatch = tester.widget<MarchDispatchSheet>(
          find.byType(MarchDispatchSheet),
        );
        expect(dispatch.marchType, MarchType.camp);
      },
    );

    testWidgets(
      'Camp tile exposes Recall for owner and Spy/Attack for rival',
      (WidgetTester tester) async {
        final _FakeRelocatableMapRepo mapRepo = _FakeRelocatableMapRepo();
        final _FakeOverhaulCombatRepo combatRepo = _FakeOverhaulCombatRepo();
        final _FakeBagRepo bagRepo = _FakeBagRepo(items: const <PlayerBagItem>[]);

        await pumpTileSheet(
          tester,
          coord: const MapCoord(x: 77, y: 114),
          mapRepo: mapRepo,
          combatRepo: combatRepo,
          bagRepo: bagRepo,
        );
        expect(find.byKey(const Key('tile_action_recall_camp')), findsOneWidget);
        expect(find.byKey(const Key('tile_action_attack')), findsNothing);

        await pumpTileSheet(
          tester,
          coord: const MapCoord(x: 78, y: 114),
          mapRepo: mapRepo,
          combatRepo: combatRepo,
          bagRepo: bagRepo,
        );
        expect(find.byKey(const Key('tile_action_spy')), findsOneWidget);
        expect(find.byKey(const Key('tile_action_attack')), findsOneWidget);
      },
    );
  });
}
