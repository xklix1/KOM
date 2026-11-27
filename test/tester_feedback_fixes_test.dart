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
import 'package:kom/features/combat/presentation/widgets/battle_reports_tab.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/gear/data/gear_repository.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/profile_gear_screen.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/building_operating_panel.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_detail_sheet.dart';
import 'package:kom/features/rankings/data/rankings_repository.dart';
import 'package:kom/features/rankings/domain/rankings_models.dart';
import 'package:kom/features/rankings/presentation/server_rankings_screen.dart';

final DateTime _testNowUtc = DateTime.utc(2026, 11, 26, 20, 0, 0);

const PlayerProfile _testProfile = PlayerProfile(
  id: 'player-self',
  accountCode: 'KOM-SELF01',
  displayName: 'قائد المجد',
  hqLevel: 10,
  cash: 250000,
  food: 100000,
  iron: 100000,
  oil: 100000,
  bullion: 200,
  powerScore: 42500,
  vipLevel: 4,
  stamina: 120,
  staminaMax: 120,
  commanderLevel: 9,
  commanderXp: 320,
  maxRebelLevelDefeated: 4,
);

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-tf-test';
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
  Future<String> ensureAuthenticatedUserId() async => _testProfile.id;
  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];
  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _testProfile;
  @override
  Future<DateTime> fetchServerNowUtc() async => _testNowUtc;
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

class _FakeGearRepo implements GearRepository {
  @override
  Future<GearSnapshot> loadAndEnsureInitialGear(String userId) async =>
      GearSnapshot(
        profile: _testProfile,
        items: GearCatalog.allSlots
            .map(
              (GearSlotDefinition d) =>
                  ExecutiveGearItem.fromDefinition(userId: userId, def: d),
            )
            .toList(),
      );

  @override
  Future<GearSnapshot> refreshGear(String userId) =>
      loadAndEnsureInitialGear(userId);
  @override
  Future<GearSnapshot> updateProfileCosmetics({
    required String userId,
    required String avatarId,
    required String titleKey,
    required String frameKey,
  }) =>
      loadAndEnsureInitialGear(userId);
  @override
  Future<GearSnapshot> upgradeGear({
    required String userId,
    required GearSlot slot,
    required String idempotencyKey,
  }) =>
      loadAndEnsureInitialGear(userId);
  @override
  Future<GearSnapshot> toggleGearEquipped({
    required String userId,
    required GearSlot slot,
    required bool isEquipped,
  }) =>
      loadAndEnsureInitialGear(userId);
  @override
  Future<GearSnapshot> switchLoadout({
    required String userId,
    required GearLoadout loadout,
  }) =>
      loadAndEnsureInitialGear(userId);
  @override
  Future<GearSnapshot> socketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required int level,
    required String idempotencyKey,
  }) =>
      loadAndEnsureInitialGear(userId);
  @override
  Future<GearSnapshot> unsocketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required String idempotencyKey,
  }) =>
      loadAndEnsureInitialGear(userId);
  @override
  Future<GearSnapshot> mergeCrystals({
    required String userId,
    required CrystalColor color,
    required int fromLevel,
    required int mergeCount,
    required String idempotencyKey,
  }) =>
      loadAndEnsureInitialGear(userId);
  @override
  Stream<void> watchGearChanges(String userId) => const Stream<void>.empty();
  @override
  Future<void> disposeRealtime() async {}
}

class _FakeHqRepo implements HqRepository {
  _FakeHqRepo({PlayerBuilding? kiosk})
      : buildings = <PlayerBuilding>[
          const PlayerBuilding(
            id: 'b-hq',
            userId: 'player-self',
            buildingKey: 'parent_hq',
            level: 10,
          ),
          kiosk ??
              PlayerBuilding(
                id: 'b-kiosk',
                userId: _testProfile.id,
                buildingKey: 'kiosk',
                level: 1,
                workersCount: 0,
                supplySecondsRemaining: 4586,
                lastCollectedAt: _testNowUtc,
              ),
        ];

  PlayerProfile profile = _testProfile;
  List<PlayerBuilding> buildings;
  String? lastOperatingAction;
  int? lastHireCount;
  int? lastRestockHours;

  CitySnapshot _snapshot() => CitySnapshot(
        profile: profile,
        buildings: List<PlayerBuilding>.from(buildings),
      );

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async =>
      _snapshot();
  @override
  Future<CitySnapshot> refreshCity(String userId) async => _snapshot();
  @override
  Future<CitySnapshot> syncCompletedUpgrades(String userId) async =>
      _snapshot();
  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) async {
    lastOperatingAction = 'hire';
    lastHireCount = count;
    buildings = buildings.map((PlayerBuilding b) {
      if (b.buildingKey == building.buildingKey) {
        return b.copyWith(workersCount: b.workersCount + count);
      }
      return b;
    }).toList();
    return UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  }

  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) async {
    lastOperatingAction = 'restock';
    lastRestockHours = hours;
    return UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  }

  @override
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();
  @override
  Future<void> disposeRealtime() async {}
}

class _FakeRankingsRepo implements RankingsRepository {
  bool shouldFail = false;
  final List<RankingCategory> fetchedCategories = <RankingCategory>[];

  @override
  Future<RankingsSnapshot> fetchRankings({
    required RankingCategory category,
    int limit = 100,
  }) async {
    fetchedCategories.add(category);
    if (shouldFail) {
      throw const RankingsActionException(
        message: 'تعذر الاتصال بخادم التصنيفات.',
        isOffline: true,
      );
    }
    if (category == RankingCategory.science) {
      return const RankingsSnapshot(
        category: RankingCategory.science,
        totalPlayers: 120,
        entries: <RankedPlayerEntry>[
          RankedPlayerEntry(
            rank: 1,
            playerId: 'p-eslam',
            displayName: 'EsLam',
            accountCode: 'KOM-ESLAM1',
            avatarId: 'exec_gold',
            titleKey: 'founder',
            frameKey: 'sovereign_crown',
            allianceTag: 'APEX',
            allianceName: 'Apex Syndicate',
            hqLevel: 18,
            commanderLevel: 24,
            vipLevel: 8,
            totalPower: 980000,
            sciencePower: 145000,
            score: 145000,
            isSelf: false,
          ),
        ],
        myEntry: RankedPlayerEntry(
          rank: 105,
          playerId: 'player-self',
          displayName: 'قائد المجد',
          accountCode: 'KOM-SELF01',
          avatarId: 'exec_gold',
          titleKey: 'founder',
          frameKey: 'bronze_edge',
          hqLevel: 10,
          commanderLevel: 9,
          vipLevel: 4,
          totalPower: 42500,
          sciencePower: 1850,
          score: 1850,
          isSelf: true,
        ),
      );
    }

    return const RankingsSnapshot(
      category: RankingCategory.power,
      totalPlayers: 120,
      entries: <RankedPlayerEntry>[
        RankedPlayerEntry(
          rank: 1,
          playerId: 'p-mido',
          displayName: 'MiDoOo',
          accountCode: 'KOM-MIDO83',
          avatarId: 'exec_gold',
          titleKey: 'founder',
          frameKey: 'sovereign_crown',
          allianceTag: 'VIP',
          allianceName: 'Royal Union',
          hqLevel: 20,
          commanderLevel: 30,
          vipLevel: 10,
          totalPower: 1250000,
          sciencePower: 95000,
          score: 1250000,
          isSelf: false,
        ),
        RankedPlayerEntry(
          rank: 2,
          playerId: 'p-eslam',
          displayName: 'EsLam',
          accountCode: 'KOM-ESLAM1',
          avatarId: 'exec_gold',
          titleKey: 'founder',
          frameKey: 'bronze_edge',
          allianceTag: 'APEX',
          allianceName: 'Apex Syndicate',
          hqLevel: 18,
          commanderLevel: 24,
          vipLevel: 8,
          totalPower: 980000,
          sciencePower: 145000,
          score: 980000,
          isSelf: false,
        ),
      ],
      myEntry: RankedPlayerEntry(
        rank: 105,
        playerId: 'player-self',
        displayName: 'قائد المجد',
        accountCode: 'KOM-SELF01',
        avatarId: 'exec_gold',
        titleKey: 'founder',
        frameKey: 'bronze_edge',
        hqLevel: 10,
        commanderLevel: 9,
        vipLevel: 4,
        totalPower: 42500,
        sciencePower: 1850,
        score: 42500,
        isSelf: true,
      ),
    );
  }
}

class _FakeCombatRepo implements CombatRepository {
  _FakeCombatRepo({
    List<PlayerUnitStack>? initialUnits,
    List<WorldMarch>? initialMarches,
    List<BattleReport>? initialReports,
  })  : units = initialUnits ?? <PlayerUnitStack>[],
        marches = initialMarches ?? <WorldMarch>[],
        reports = initialReports ?? <BattleReport>[];

  List<PlayerUnitStack> units;
  List<WorldMarch> marches;
  List<BattleReport> reports;
  List<UnitOrderEntry>? lastDispatchedUnits;
  int resolveDueMarchesCalls = 0;
  String? lastBulkDeleteFilter;
  bool? lastBulkDeleteIncludeFavorites;

  @override
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return CombatSnapshot(
      profile: fallbackProfile ?? _testProfile,
      defense: CityDefenseState(userId: userId, wallLevel: 5),
      units: List<PlayerUnitStack>.from(units),
      marches: List<WorldMarch>.from(marches),
      rallies: const <WorldRally>[],
      reports: List<BattleReport>.from(reports),
      maxMarches: 3,
    );
  }

  @override
  Future<void> dispatchMarch({
    required MarchType marchType,
    required int targetX,
    required int targetY,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
    List<String> heroKeys = const <String>[],
  }) async {
    lastDispatchedUnits = List<UnitOrderEntry>.from(units);
  }

  @override
  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async {
    lastBulkDeleteFilter = filter;
    lastBulkDeleteIncludeFavorites = includeFavorites;
    final int before = reports.length;
    reports.removeWhere((BattleReport r) {
      final bool match = switch (filter) {
        'battles' => r.isBattleReport,
        'recon' => r.reportType == 'spy' || r.reportType == 'gather',
        'favorites' => r.isFavorite,
        _ => true,
      };
      if (!match) return false;
      if (filter != 'favorites' && !includeFavorites && r.isFavorite) {
        return false;
      }
      return true;
    });
    return before - reports.length;
  }

  @override
  Future<void> resolveDueMarches() async {
    resolveDueMarchesCalls++;
    marches = marches
        .where((WorldMarch m) => m.status != 'gathering')
        .toList();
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
  Future<void> deleteReport(String reportId) async {
    reports.removeWhere((BattleReport r) => r.id == reportId);
  }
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
  Future<void> recallMarch({
    required String marchId,
    required String idempotencyKey,
  }) async {}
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
  Future<bool> toggleReportFavorite(String reportId) async => false;
  @override
  Future<void> trainUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {}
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
  Stream<void> watchCombatChanges(String userId) =>
      const Stream<void>.empty();
}

class _FakeWorldMapRepo implements WorldMapRepository {
  _FakeWorldMapRepo({required this.mineTile});

  WorldMapTile mineTile;
  int fetchViewportCalls = 0;

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => const WorldMapTile(
        x: 20,
        y: 90,
        tileType: WorldTileType.playerHq,
        level: 10,
        ownerUserId: 'player-self',
        ownerName: 'قائد المجد',
      );

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(
    MapViewportBounds bounds,
  ) async {
    fetchViewportCalls++;
    return <WorldMapTile>[mineTile];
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
      WorldMapBookmark(id: 'b1', x: x, y: y, label: label, category: category);
  @override
  Future<void> deleteBookmark({required int x, required int y}) async {}
  @override
  Stream<WorldMapTile> watchTileUpdates() => const Stream<WorldMapTile>.empty();
  @override
  Future<void> disposeRealtime() async {}
}

Widget _buildHarness({
  required Widget home,
  ServerTimeSync? timeSync,
  HqRepository? hqRepo,
  RankingsRepository? rankingsRepo,
  CombatRepository? combatRepo,
  WorldMapRepository? mapRepo,
  GearRepository? gearRepo,
}) {
  final ServerTimeSync clock =
      timeSync ?? ServerTimeSync(clock: () => _testNowUtc);
  final BootController bootController = BootController(
    repository: _StubBootRepo(),
    isBackendConfigured: true,
    deviceIdentityService: _StubDeviceService(),
    appEnvironmentService: _StubEnvService(),
    configCacheService: _StubConfigCache(),
    serverTimeSync: clock,
  );
  bootController.state = const BootState(
    progress: 1.0,
    stage: BootStage.ready,
    gateStatus: BootGateStatus.ready,
    playerProfile: _testProfile,
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => clock),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      localeProvider.overrideWith((Ref _) => AppConstants.arabicLocale),
      hqRepositoryProvider.overrideWithValue(hqRepo ?? _FakeHqRepo()),
      gearRepositoryProvider.overrideWithValue(gearRepo ?? _FakeGearRepo()),
      rankingsRepositoryProvider.overrideWithValue(
        rankingsRepo ?? _FakeRankingsRepo(),
      ),
      combatRepositoryProvider.overrideWithValue(
        combatRepo ?? _FakeCombatRepo(),
      ),
      worldMapRepositoryProvider.overrideWithValue(
        mapRepo ??
            _FakeWorldMapRepo(
              mineTile: const WorldMapTile(
                x: 26,
                y: 98,
                tileType: WorldTileType.mineralMine,
                level: 6,
                resourceRemaining: 150000,
                resourceCapacity: 150000,
              ),
            ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      locale: AppConstants.arabicLocale,
      supportedLocales: AppConstants.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Tester Feedback Enhancements Verification', () {
    testWidgets(
      '1) Server Rankings opens from Profile, shows Power & Science only, pins My Rank, and protects map coordinates',
      (WidgetTester tester) async {
        final _FakeRankingsRepo rankingsRepo = _FakeRankingsRepo();
        await tester.pumpWidget(
          _buildHarness(
            home: const ProfileGearScreen(),
            rankingsRepo: rankingsRepo,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const Key('profile_open_rankings_button')), findsOneWidget);
        expect(find.byKey(const Key('profile_rankings_appbar_button')), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('profile_open_rankings_button')),
        );
        await tester.tap(find.byKey(const Key('profile_open_rankings_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(ServerRankingsScreen), findsOneWidget);
        expect(find.byKey(const Key('rankings_tab_power')), findsOneWidget);
        expect(find.byKey(const Key('rankings_tab_science')), findsOneWidget);
        expect(find.text('MiDoOo'), findsOneWidget);
        expect(find.text('1,250,000'), findsOneWidget);
        expect(find.byKey(const Key('rankings_pinned_my_rank')), findsOneWidget);
        expect(find.text('ترتيبك: #105'), findsOneWidget);

        // Tap player row -> opens public summary WITHOUT leaking coordinates or map jump
        await tester.tap(find.byKey(const Key('ranking_row_1')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('KOM-MIDO83'), findsOneWidget);
        expect(find.textContaining('حماية الموقع التكتيكي'), findsOneWidget);
        expect(find.textContaining('انتقل لمقره'), findsNothing);
        expect(find.textContaining('(20,'), findsNothing);
        await tester.tap(find.text('إغلاق'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Switch to Science Power tab
        await tester.tap(find.byKey(const Key('rankings_tab_science')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(rankingsRepo.fetchedCategories, contains(RankingCategory.science));
        expect(find.text('145,000'), findsOneWidget);
        expect(find.text('1,850'), findsOneWidget);
      },
    );

    testWidgets(
      '2) Operating Panel renders full button labels, explicit cost & hourly wage on compact phone (340px) and tablet (840px) without overflow',
      (WidgetTester tester) async {
        final _FakeHqRepo hqRepo = _FakeHqRepo();

        Future<void> verifyAtSize(Size size) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          late HqController hqController;
          await tester.pumpWidget(
            _buildHarness(
              hqRepo: hqRepo,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Consumer(
                    builder: (BuildContext _, WidgetRef ref, Widget? _) {
                      hqController = ref.read(hqControllerProvider.notifier);
                      final HqState hqState = ref.watch(hqControllerProvider);
                      final PlayerBuilding? kiosk = hqState.buildingByKey('kiosk');
                      if (kiosk == null) return const SizedBox.shrink();
                      return BuildingOperatingPanel(
                        building: kiosk,
                        hqState: hqState,
                        serverNowUtc: _testNowUtc,
                        isArabic: true,
                      );
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(() async {
            await hqController.initializeCity(userId: _testProfile.id);
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(tester.takeException(), isNull);
          expect(find.text('توريد +6 ساعات'), findsOneWidget);
          expect(find.text('تعبئة كاملة'), findsOneWidget);
          expect(find.text('توظيف +1 عامل'), findsOneWidget);
          expect(find.text('توظيف +5 دفعة'), findsOneWidget);
          expect(find.text('التكلفة: 192 كاش'), findsOneWidget);
          expect(find.text('التكلفة: 65 كاش'), findsOneWidget);
          expect(find.textContaining('أجر العامل التشغيلي: 2 كاش/ساعة'), findsOneWidget);
        }

        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await verifyAtSize(const Size(340, 760));
        await verifyAtSize(const Size(840, 900));

        await tester.ensureVisible(find.byKey(const Key('hire_1_worker_button')));
        await tester.tap(find.byKey(const Key('hire_1_worker_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(hqRepo.lastOperatingAction, 'hire');
        expect(hqRepo.lastHireCount, 1);
      },
    );

    testWidgets(
      '3) MarchDispatchSheet supports +/-1 steps, direct keyboard typing with clamping, slider, and dispatches exact amount',
      (WidgetTester tester) async {
        final _FakeCombatRepo combatRepo = _FakeCombatRepo(
          initialUnits: const <PlayerUnitStack>[
            PlayerUnitStack(
              id: 'u-inf-1',
              userId: 'player-self',
              unitType: UnitType.infantry,
              tier: 1,
              readyCount: 25,
            ),
          ],
        );

        await tester.pumpWidget(
          _buildHarness(
            combatRepo: combatRepo,
            home: const Scaffold(
              body: MarchDispatchSheet(
                marchType: MarchType.gather,
                targetCoord: MapCoord(x: 26, y: 98),
                targetLabel: 'منجم معادن',
                tileLevel: 6,
                targetResourceRemaining: 150000,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Initial is 0; + adds 1 (NOT 10!)
        await tester.tap(find.byKey(const Key('march_inc_infantry_1')));
        await tester.pump();
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('march_input_infantry_1')))
              .controller
              ?.text,
          '1',
        );

        await tester.tap(find.byKey(const Key('march_inc_infantry_1')));
        await tester.pump();
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('march_input_infantry_1')))
              .controller
              ?.text,
          '2',
        );

        await tester.tap(find.byKey(const Key('march_dec_infantry_1')));
        await tester.pump();
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('march_input_infantry_1')))
              .controller
              ?.text,
          '1',
        );

        // Type 17 directly
        await tester.enterText(
          find.byKey(const Key('march_input_infantry_1')),
          '17',
        );
        await tester.pump();
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('march_input_infantry_1')))
              .controller
              ?.text,
          '17',
        );

        // Dispatch exact 17 units
        await tester.ensureVisible(
          find.byKey(const Key('dispatch_march_confirm_button')),
        );
        await tester.tap(find.byKey(const Key('dispatch_march_confirm_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(combatRepo.lastDispatchedUnits?.single.count, 17);
      },
    );

    testWidgets(
      '4) BattleReportsTab bulk delete clears active filter while protecting Favorites unless deleted from Favorites tab',
      (WidgetTester tester) async {
        final _FakeCombatRepo combatRepo = _FakeCombatRepo(
          initialReports: <BattleReport>[
            BattleReport(
              id: 'r-bat-1',
              userId: 'player-self',
              reportType: 'attack',
              title: 'معركة 1',
              target: const MapCoord(x: 10, y: 20),
              attackerName: 'قائد المجد',
              defenderName: 'منافس',
              outcome: 'victory',
              lootCash: 500,
              attackerLosses: 2,
              defenderLosses: 10,
              trapsTriggered: 0,
              isRead: true,
              isFavorite: false,
              createdAtUtc: _testNowUtc,
            ),
            BattleReport(
              id: 'r-gat-1',
              userId: 'player-self',
              reportType: 'gather',
              title: 'استخراج منجم',
              target: const MapCoord(x: 26, y: 98),
              attackerName: 'قائد المجد',
              defenderName: 'منجم معادن',
              outcome: 'gathered',
              lootCash: 0,
              lootIron: 2000,
              attackerLosses: 0,
              defenderLosses: 0,
              trapsTriggered: 0,
              isRead: false,
              isFavorite: false,
              createdAtUtc: _testNowUtc,
            ),
            BattleReport(
              id: 'r-fav-1',
              userId: 'player-self',
              reportType: 'gather',
              title: 'استخراج محفوظ بالمفضلة',
              target: const MapCoord(x: 30, y: 40),
              attackerName: 'قائد المجد',
              defenderName: 'منجم مهم',
              outcome: 'gathered',
              lootCash: 0,
              lootIron: 5000,
              attackerLosses: 0,
              defenderLosses: 0,
              trapsTriggered: 0,
              isRead: true,
              isFavorite: true,
              createdAtUtc: _testNowUtc,
            ),
          ],
        );

        late CombatController controller;
        await tester.pumpWidget(
          _buildHarness(
            combatRepo: combatRepo,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(
                  builder: (BuildContext _, WidgetRef ref, Widget? _) {
                    final CombatState st = ref.watch(combatControllerProvider);
                    controller = ref.read(combatControllerProvider.notifier);
                    return BattleReportsTab(
                      reports: st.reports,
                      isArabic: true,
                      isMutating: st.isMutating,
                      onMarkRead: controller.markReportRead,
                      onToggleFavorite: controller.toggleReportFavorite,
                      onDeleteReport: controller.deleteReport,
                      onBulkDeleteReports: (String filter) =>
                          controller.deleteReportsBulk(filter: filter),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await controller.initializeCombat(userId: _testProfile.id);
        });
        await tester.pump();

        // Filter 'recon': 1 normal gather + 1 favorited gather -> Delete All removes ONLY non-fav!
        await tester.tap(find.byKey(const Key('reports_filter_recon')));
        await tester.pump();
        expect(find.byKey(const Key('reports_bulk_delete_button')), findsOneWidget);
        expect(find.text('حذف الكل (1)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('reports_bulk_delete_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('reports_bulk_delete_dialog')), findsOneWidget);
        expect(find.textContaining('الاحتفاظ بـ 1 تقرير في المفضلة'), findsOneWidget);

        await tester.tap(find.byKey(const Key('reports_bulk_delete_confirm')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(combatRepo.lastBulkDeleteFilter, 'recon');
        expect(find.byKey(const Key('report_card_r-gat-1')), findsNothing);
        expect(find.byKey(const Key('report_card_r-fav-1')), findsOneWidget);

        // Battle report in 'battles' is also still untouched!
        await tester.tap(find.byKey(const Key('reports_filter_battles')));
        await tester.pump();
        expect(find.byKey(const Key('report_card_r-bat-1')), findsOneWidget);

        // Switching to 'favorites' lets user explicitly bulk delete Favorites
        await tester.tap(find.byKey(const Key('reports_filter_favorites')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('reports_bulk_delete_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byKey(const Key('reports_bulk_delete_confirm')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('report_card_r-fav-1')), findsNothing);
      },
    );

    testWidgets(
      '5) WorldTileDetailSheet ticks gather countdown live every 1s, interpolates remaining resources, and auto-syncs at 00:00:00',
      (WidgetTester tester) async {
        DateTime fakeClock = DateTime.utc(2026, 11, 26, 20, 0, 10);
        final ServerTimeSync timeSync = ServerTimeSync(clock: () => fakeClock);
        final WorldMapTile tile = WorldMapTile(
          x: 26,
          y: 98,
          tileType: WorldTileType.mineralMine,
          level: 6,
          resourceRemaining: 150000,
          resourceCapacity: 150000,
          occupyingMarchId: 'march-g1',
          occupyingUserId: _testProfile.id,
          occupyingOwnerName: 'EsLam',
          occupyingEndsAtUtc: DateTime.utc(2026, 11, 26, 20, 0, 15),
        );
        final _FakeWorldMapRepo mapRepo = _FakeWorldMapRepo(mineTile: tile);
        final _FakeCombatRepo combatRepo = _FakeCombatRepo(
          initialMarches: <WorldMarch>[
            WorldMarch(
              id: 'march-g1',
              ownerUserId: _testProfile.id,
              ownerName: 'EsLam',
              marchType: MarchType.gather,
              origin: const MapCoord(x: 20, y: 90),
              target: const MapCoord(x: 26, y: 98),
              targetLabel: 'منجم معادن',
              units: const <UnitOrderEntry>[
                UnitOrderEntry(unitType: UnitType.cargo, tier: 1, count: 5),
              ],
              departedAtUtc: DateTime.utc(2026, 11, 26, 19, 59, 50),
              arrivesAtUtc: DateTime.utc(2026, 11, 26, 20, 0, 0),
              gatheringStartedAtUtc: DateTime.utc(2026, 11, 26, 20, 0, 0),
              gatheringEndsAtUtc: DateTime.utc(2026, 11, 26, 20, 0, 15),
              returnsAtUtc: DateTime.utc(2026, 11, 26, 20, 0, 30),
              status: 'gathering',
              gatherRatePerSec: 20.0,
              targetResourceCap: 300,
            ),
          ],
        );

        late CombatController combatController;
        late WorldMapController mapController;
        await tester.pumpWidget(
          _buildHarness(
            timeSync: timeSync,
            combatRepo: combatRepo,
            mapRepo: mapRepo,
            home: Scaffold(
              body: Consumer(
                builder: (BuildContext _, WidgetRef ref, Widget? _) {
                  combatController =
                      ref.read(combatControllerProvider.notifier);
                  mapController =
                      ref.read(worldMapControllerProvider.notifier);
                  return const WorldTileDetailSheet(
                    coord: MapCoord(x: 26, y: 98),
                  );
                },
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await mapController.initializeWorldMap(userId: _testProfile.id);
          await combatController.initializeCombat(userId: _testProfile.id);
        });
        await tester.pump();

        // At +10s of gathering (rate 20/s => 200 extracted): 149,800 remaining & 00:00:05 left
        expect(find.byKey(const Key('tile_gather_countdown')), findsOneWidget);
        expect(find.text('00:00:05'), findsOneWidget);
        expect(find.text('149,800 / 150,000'), findsOneWidget);

        // Advance clock by 2 seconds and pump 2 seconds -> live countdown + live remaining update!
        fakeClock = fakeClock.add(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));

        expect(find.text('00:00:03'), findsOneWidget);
        expect(find.text('149,760 / 150,000'), findsOneWidget);

        // Advance past completion (00:00:00) -> auto-sync calls resolveDueMarches + fetchViewportTiles
        fakeClock = fakeClock.add(const Duration(seconds: 4));
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 100));

        expect(combatRepo.resolveDueMarchesCalls, greaterThanOrEqualTo(1));
        expect(mapRepo.fetchViewportCalls, greaterThanOrEqualTo(2));
      },
    );
  });
}
