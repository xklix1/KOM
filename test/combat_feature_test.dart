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
import 'package:kom/features/combat/presentation/combat_command_screen.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_detail_sheet.dart';
import 'package:kom/features/map/presentation/world_map_screen.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-combat-test';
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

const PlayerProfile _baseProfile = PlayerProfile(
  id: 'combat-player-1',
  accountCode: 'KOM-CMB0001',
  displayName: 'إمبراطورية النخبة',
  hqLevel: 8,
  cash: 250000,
  food: 250000,
  iron: 250000,
  oil: 250000,
  bullion: 120,
  powerScore: 6400,
);

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => _baseProfile.id;

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _baseProfile;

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
      profile: _baseProfile,
      buildings: BuildingCatalog.allBuildings
          .map(
            (BuildingDefinition d) => PlayerBuilding(
              id: 'b-${d.buildingKey}',
              userId: _baseProfile.id,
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

class _FakeWorldMapRepo implements WorldMapRepository {
  _FakeWorldMapRepo({required List<WorldMapTile> seedTiles}) {
    for (final WorldMapTile tile in seedTiles) {
      _tiles[tile.coordKey] = tile;
    }
  }

  final Map<String, WorldMapTile> _tiles = <String, WorldMapTile>{};
  final List<WorldMapBookmark> _bookmarks = <WorldMapBookmark>[];
  final StreamController<WorldMapTile> _liveTileController =
      StreamController<WorldMapTile>.broadcast();

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => _tiles['72_114']!;

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(MapViewportBounds bounds) async {
    return _tiles.values
        .where((WorldMapTile t) => bounds.contains(t.x, t.y))
        .toList();
  }

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {
    _bookmarks.removeWhere((WorldMapBookmark b) => b.x == x && b.y == y);
  }

  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<List<WorldMapBookmark>> fetchBookmarks(String userId) async =>
      List<WorldMapBookmark>.unmodifiable(_bookmarks);

  @override
  Future<WorldMapBookmark> saveBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'custom',
  }) async {
    final WorldMapBookmark item = WorldMapBookmark(
      id: 'bm-${x}_$y',
      x: x,
      y: y,
      label: label,
      category: category,
    );
    _bookmarks.add(item);
    return item;
  }

  @override
  Stream<WorldMapTile> watchTileUpdates() => _liveTileController.stream;

  Future<void> disposeTest() async {
    await _liveTileController.close();
  }
}

class _FakeCombatRepository implements CombatRepository {
  _FakeCombatRepository({
    PlayerProfile? initialProfile,
    List<PlayerUnitStack>? initialUnits,
    List<WorldRally>? initialRallies,
    List<BattleReport>? initialReports,
    this.failOverviewErrorMessage,
  })  : profile = initialProfile ?? _baseProfile,
        defense = CityDefenseState(
          userId: (initialProfile ?? _baseProfile).id,
          wallLevel: 1,
          wallHp: 2000,
          emergencyCenterLevel: 1,
          vaultLevel: 1,
          vaultCash: 0,
          hideoutLevel: 1,
        ),
        units = initialUnits ?? <PlayerUnitStack>[],
        rallies = initialRallies ?? <WorldRally>[],
        reports = initialReports ?? <BattleReport>[];

  PlayerProfile profile;
  CityDefenseState defense;
  List<PlayerUnitStack> units;
  final List<WorldMarch> marches = <WorldMarch>[];
  final List<WorldRally> rallies;
  final List<BattleReport> reports;

  Completer<void>? pendingTrainCompleter;
  String? failOverviewErrorMessage;
  String? lastTrainIdempotencyKey;
  String? lastDispatchIdempotencyKey;
  int trainCallCount = 0;

  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  CombatSnapshot _snapshot() => CombatSnapshot(
        profile: profile,
        defense: defense,
        units: List<PlayerUnitStack>.from(units),
        marches: List<WorldMarch>.from(marches),
        rallies: List<WorldRally>.from(rallies),
        reports: List<BattleReport>.from(reports),
      );

  @override
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    final String? err = failOverviewErrorMessage;
    if (err != null) {
      throw CombatActionException(message: err);
    }
    return _snapshot();
  }

  @override
  Future<void> trainUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {
    trainCallCount++;
    lastTrainIdempotencyKey = idempotencyKey;
    if (pendingTrainCompleter != null) {
      await pendingTrainCompleter!.future;
    }
    final UnitTierStats stats = CombatCatalog.statsFor(unitType, tier);
    final int cost = stats.trainCashCost * quantity;
    if (profile.cash < cost) {
      throw const CombatActionException(message: 'رصيد الكاش غير كاف.');
    }
    profile = profile.copyWith(cash: profile.cash - cost);

    final DateTime endsAt = DateTime.now().toUtc().add(
          Duration(seconds: (stats.trainSeconds * quantity).clamp(5, 86400)),
        );
    final int idx = units.indexWhere(
      (PlayerUnitStack s) => s.unitType == unitType && s.tier == tier,
    );
    if (idx >= 0) {
      units[idx] = units[idx].copyWith(
        trainingCount: units[idx].trainingCount + quantity,
        trainingEndsAtUtc: endsAt,
      );
    } else {
      units.add(
        PlayerUnitStack(
          id: 'stack-${unitType.key}-$tier',
          userId: profile.id,
          unitType: unitType,
          tier: tier,
          trainingCount: quantity,
          trainingEndsAtUtc: endsAt,
        ),
      );
    }
  }

  @override
  Future<void> claimCompletedTraining() async {
    final DateTime now = DateTime.now().toUtc();
    for (int i = 0; i < units.length; i++) {
      final PlayerUnitStack stack = units[i];
      if (stack.isTrainingReadyToClaimAt(now)) {
        units[i] = stack.copyWith(
          readyCount: stack.readyCount + stack.trainingCount,
          trainingCount: 0,
          clearTrainingEnds: true,
        );
      }
    }
  }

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
  }) async {
    final int currLevel = defense.levelOf(structure);
    final int cost = structure.nextUpgradeCost(currLevel);
    profile = profile.copyWith(cash: profile.cash - cost);
    switch (structure) {
      case DefenseStructureType.securityWall:
        defense = defense.copyWith(
          wallLevel: currLevel + 1,
          wallHp: defense.wallHp + 800,
        );
      case DefenseStructureType.emergencyCenter:
        defense = defense.copyWith(emergencyCenterLevel: currLevel + 1);
      case DefenseStructureType.vault:
        defense = defense.copyWith(vaultLevel: currLevel + 1);
      case DefenseStructureType.hideout:
        defense = defense.copyWith(hideoutLevel: currLevel + 1);
    }
  }

  @override
  Future<void> buildTraps({
    required TrapType trapType,
    required int quantity,
    required String idempotencyKey,
  }) async {
    final int cost = quantity * TrapType.cashCost;
    profile = profile.copyWith(cash: profile.cash - cost);
    switch (trapType) {
      case TrapType.antiArmorTrap:
        defense =
            defense.copyWith(antiArmorTraps: defense.antiArmorTraps + quantity);
      case TrapType.antiSniperTrap:
        defense = defense.copyWith(
          antiSniperTraps: defense.antiSniperTraps + quantity,
        );
      case TrapType.antiInfantryTrap:
        defense = defense.copyWith(
          antiInfantryTraps: defense.antiInfantryTraps + quantity,
        );
    }
  }

  @override
  Future<void> vaultTransferCash({
    required bool isDeposit,
    required int amount,
    required String idempotencyKey,
  }) async {
    if (isDeposit) {
      profile = profile.copyWith(cash: profile.cash - amount);
      defense = defense.copyWith(vaultCash: defense.vaultCash + amount);
    } else {
      profile = profile.copyWith(cash: profile.cash + amount);
      defense = defense.copyWith(vaultCash: defense.vaultCash - amount);
    }
  }

  @override
  Future<void> updateHideoutShelter({
    required UnitType unitType,
    required int tier,
    required int shelteredCount,
  }) async {
    final int idx = units.indexWhere(
      (PlayerUnitStack s) => s.unitType == unitType && s.tier == tier,
    );
    if (idx < 0) {
      return;
    }
    final PlayerUnitStack stack = units[idx];
    final int pool = stack.readyCount + stack.shelteredCount;
    units[idx] = stack.copyWith(
      readyCount: pool - shelteredCount,
      shelteredCount: shelteredCount,
    );
  }

  @override
  Future<void> activatePeaceShield({
    required int durationHours,
    required String idempotencyKey,
  }) async {
    final DateTime endsAt =
        DateTime.now().toUtc().add(Duration(hours: durationHours));
    defense = defense.copyWith(shieldEndsAtUtc: endsAt);
    profile = profile.copyWith(bullion: profile.bullion - 25);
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
    lastDispatchIdempotencyKey = idempotencyKey;
    final DateTime now = DateTime.now().toUtc();
    final DateTime arrives = now.add(const Duration(seconds: 25));
    final DateTime returns = arrives.add(const Duration(seconds: 25));

    for (final UnitOrderEntry order in units) {
      final int idx = this.units.indexWhere(
            (PlayerUnitStack s) =>
                s.unitType == order.unitType && s.tier == order.tier,
          );
      if (idx >= 0) {
        final PlayerUnitStack curr = this.units[idx];
        this.units[idx] = curr.copyWith(
          readyCount: curr.readyCount - order.count,
          marchingCount: curr.marchingCount + order.count,
        );
      }
    }

    marches.insert(
      0,
      WorldMarch(
        id: 'march-${marches.length + 1}',
        ownerUserId: profile.id,
        ownerName: profile.displayName,
        marchType: marchType,
        origin: const MapCoord(x: 72, y: 114),
        target: MapCoord(x: targetX, y: targetY),
        targetLabel: 'هدف ($targetX, $targetY)',
        units: units,
        departedAtUtc: now,
        arrivesAtUtc: arrives,
        returnsAtUtc: returns,
        status: 'marching',
      ),
    );
  }

  @override
  Future<void> recallMarch({
    required String marchId,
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
  Future<void> joinRally({
    required String rallyId,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {
    final int idx = rallies.indexWhere((WorldRally r) => r.id == rallyId);
    if (idx < 0) {
      return;
    }
    final WorldRally old = rallies[idx];
    rallies[idx] = WorldRally(
      id: old.id,
      leaderUserId: old.leaderUserId,
      leaderName: old.leaderName,
      target: old.target,
      targetLabel: old.targetLabel,
      prepEndsAtUtc: old.prepEndsAtUtc,
      status: old.status,
      members: <WorldRallyMember>[
        ...old.members,
        WorldRallyMember(
          rallyId: rallyId,
          userId: profile.id,
          playerName: profile.displayName,
          units: units,
        ),
      ],
    );
  }

  @override
  Future<void> resolveDueMarches() async {
    for (int i = 0; i < units.length; i++) {
      final PlayerUnitStack curr = units[i];
      if (curr.marchingCount > 0) {
        units[i] = curr.copyWith(
          readyCount: curr.readyCount + curr.marchingCount,
          marchingCount: 0,
        );
      }
    }
    reports.insert(
      0,
      BattleReport(
        id: 'rep-${reports.length + 1}',
        userId: profile.id,
        reportType: 'attack',
        title: 'انتصار حاسم على الشركة المنافسة',
        target: const MapCoord(x: 70, y: 112),
        attackerName: profile.displayName,
        defenderName: 'شركة منافسة Lv.6',
        outcome: 'victory',
        lootCash: 4200,
        attackerLosses: 3,
        defenderLosses: 14,
        trapsTriggered: 2,
        isRead: false,
        createdAtUtc: DateTime.now().toUtc(),
      ),
    );
    marches.clear();
  }

  @override
  Future<void> markReportRead(String reportId) async {
    final int idx = reports.indexWhere((BattleReport r) => r.id == reportId);
    if (idx >= 0) {
      reports[idx] = reports[idx].copyWith(isRead: true);
    }
  }

  @override
  Future<bool> toggleReportFavorite(String reportId) async {
    final int idx = reports.indexWhere((BattleReport r) => r.id == reportId);
    if (idx >= 0) {
      final bool next = !reports[idx].isFavorite;
      reports[idx] = reports[idx].copyWith(isFavorite: next);
      return next;
    }
    return false;
  }

  @override
  Future<void> deleteReport(String reportId) async {
    reports.removeWhere((BattleReport r) => r.id == reportId);
  }

  @override
  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async {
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
  Future<void> shareReportToChat({
    required String reportId,
    required String channel,
    required String idempotencyKey,
  }) async {}

  @override
  Stream<void> watchCombatChanges(String userId) => _changesController.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> disposeTest() async {
    await _changesController.close();
  }
}

Widget _buildCombatScreenHarness({
  required _FakeCombatRepository combatRepo,
  int initialTabIndex = 0,
}) {
  final ServerTimeSync timeSync = ServerTimeSync();
  final BootController bootController = BootController(
    repository: _StubBootRepo(),
    isBackendConfigured: true,
    deviceIdentityService: _StubDeviceService(),
    appEnvironmentService: _StubEnvService(),
    configCacheService: _StubConfigCache(),
    serverTimeSync: timeSync,
  );
  bootController.state = BootState(
    progress: 1.0,
    stage: BootStage.ready,
    gateStatus: BootGateStatus.ready,
    playerProfile: combatRepo.profile,
  );

  final HqController hqController = HqController(
    repository: _StubHqRepo(),
    serverTimeSync: timeSync,
  );
  hqController.state = HqState(
    profile: combatRepo.profile,
    buildings: BuildingCatalog.militaryBuildings
        .map(
          (BuildingDefinition d) => PlayerBuilding(
            id: 'b-${d.buildingKey}',
            userId: combatRepo.profile.id,
            buildingKey: d.buildingKey,
            level: 8,
          ),
        )
        .toList(),
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      hqControllerProvider.overrideWith((Ref _) => hqController),
      combatRepositoryProvider.overrideWithValue(combatRepo),
      combatControllerProvider.overrideWith(
        (Ref ref) => CombatController(
          repository: combatRepo,
          serverTimeSync: timeSync,
          onProfileUpdated: (PlayerProfile p) {
            ref.read(hqControllerProvider.notifier).applyServerProfile(p);
          },
        ),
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
          home: CombatCommandScreen(initialTabIndex: initialTabIndex),
        );
      },
    ),
  );
}

Widget _buildMapCombatHarness({
  required _FakeWorldMapRepo mapRepo,
  required _FakeCombatRepository combatRepo,
}) {
  final ServerTimeSync timeSync = ServerTimeSync();
  final BootController bootController = BootController(
    repository: _StubBootRepo(),
    isBackendConfigured: true,
    deviceIdentityService: _StubDeviceService(),
    appEnvironmentService: _StubEnvService(),
    configCacheService: _StubConfigCache(),
    serverTimeSync: timeSync,
  );
  bootController.state = BootState(
    progress: 1.0,
    stage: BootStage.ready,
    gateStatus: BootGateStatus.ready,
    playerProfile: combatRepo.profile,
  );

  final HqController hqController = HqController(
    repository: _StubHqRepo(),
    serverTimeSync: timeSync,
  );
  hqController.state = HqState(
    profile: combatRepo.profile,
    buildings: BuildingCatalog.militaryBuildings
        .map(
          (BuildingDefinition d) => PlayerBuilding(
            id: 'b-${d.buildingKey}',
            userId: combatRepo.profile.id,
            buildingKey: d.buildingKey,
            level: 8,
          ),
        )
        .toList(),
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      hqControllerProvider.overrideWith((Ref _) => hqController),
      worldMapRepositoryProvider.overrideWithValue(mapRepo),
      worldMapControllerProvider.overrideWith(
        (Ref _) => WorldMapController(repository: mapRepo),
      ),
      combatRepositoryProvider.overrideWithValue(combatRepo),
      combatControllerProvider.overrideWith(
        (Ref ref) => CombatController(
          repository: combatRepo,
          serverTimeSync: timeSync,
          onProfileUpdated: (PlayerProfile p) {
            ref.read(hqControllerProvider.notifier).applyServerProfile(p);
          },
        ),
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

  test(
    'CombatCatalog supports T1-T10 scaling and enforces 5-stat counter triangle',
    () {
      for (final UnitType type in UnitType.values) {
        int previousPower = 0;
        for (int tier = CombatCatalog.minTier;
            tier <= CombatCatalog.maxTier;
            tier++) {
          final UnitTierStats stats = CombatCatalog.statsFor(type, tier);
          expect(stats.requiredHqLevel, 1 + (tier - 1) * 3);
          expect(stats.power, greaterThan(previousPower));
          expect(stats.vitality, greaterThan(0));
          expect(stats.speed, greaterThan(0));
          expect(stats.evasion, greaterThan(0));
          previousPower = stats.power;
        }
      }

      // Infantry > War Machines > Snipers > Infantry (+15% / -12%); Cargo is neutral.
      expect(
        UnitType.infantry.counterMultiplierAgainst(UnitType.warMachines),
        1.15,
      );
      expect(
        UnitType.warMachines.counterMultiplierAgainst(UnitType.snipers),
        1.15,
      );
      expect(UnitType.snipers.counterMultiplierAgainst(UnitType.infantry), 1.15);

      expect(
        UnitType.warMachines.counterMultiplierAgainst(UnitType.infantry),
        0.88,
      );
      expect(
        UnitType.snipers.counterMultiplierAgainst(UnitType.warMachines),
        0.88,
      );
      expect(UnitType.infantry.counterMultiplierAgainst(UnitType.snipers), 0.88);
      expect(UnitType.cargo.counterMultiplierAgainst(UnitType.infantry), 1.0);

      final SquadEvaluation eval = CombatCalculator.evaluateSquad(
        const <UnitOrderEntry>[
          UnitOrderEntry(unitType: UnitType.infantry, tier: 2, count: 10),
          UnitOrderEntry(unitType: UnitType.cargo, tier: 1, count: 5),
        ],
      );
      expect(eval.totalUnits, 15);
      expect(eval.totalAttack, greaterThan(0));
      expect(eval.totalLoadCapacity, greaterThan(1000));
    },
  );

  testWidgets(
    'Training units enforces UUID v4 idempotency_key and avoids fake optimistic deduction before server confirmation',
    (WidgetTester tester) async {
      final _FakeCombatRepository combatRepo = _FakeCombatRepository();
      final Completer<void> gate = Completer<void>();
      combatRepo.pendingTrainCompleter = gate;

      await tester.pumpWidget(_buildCombatScreenHarness(combatRepo: combatRepo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      final Finder snipersBtn = find.byKey(const Key('unit_type_snipers'));
      await tester.ensureVisible(snipersBtn);
      await tester.pump();
      await tester.tap(snipersBtn);
      await tester.pump();

      final Finder tier2Btn = find.byKey(const Key('unit_tier_2'));
      await tester.ensureVisible(tier2Btn);
      await tester.pump();
      await tester.tap(tier2Btn);
      await tester.pump();

      final Finder trainBtn = find.byKey(const Key('train_units_button'));
      await tester.ensureVisible(trainBtn);
      await tester.pump();
      await tester.tap(trainBtn);
      await tester.pump();

      // Server has not responded yet: profile cash and units remain untouched.
      expect(combatRepo.trainCallCount, 1);
      expect(combatRepo.profile.cash, 250000);
      expect(combatRepo.units, isEmpty);
      expect(
        combatRepo.lastTrainIdempotencyKey,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );

      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(combatRepo.profile.cash, lessThan(250000));
      expect(combatRepo.units.single.unitType, UnitType.snipers);
      expect(combatRepo.units.single.tier, 2);
      expect(combatRepo.units.single.trainingCount, 10);
      expect(find.textContaining('قيد التدريب'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await combatRepo.disposeTest();
    },
  );

  testWidgets(
    'Defense tab upgrades Security Wall, deploys Traps, transfers Vault Cash, shelters troops in Hideout, and activates Peace Shield',
    (WidgetTester tester) async {
      final _FakeCombatRepository combatRepo = _FakeCombatRepository(
        initialUnits: <PlayerUnitStack>[
          const PlayerUnitStack(
            id: 'stack-g1',
            userId: 'combat-player-1',
            unitType: UnitType.infantry,
            tier: 1,
            readyCount: 40,
          ),
        ],
      );

      await tester.pumpWidget(
        _buildCombatScreenHarness(combatRepo: combatRepo, initialTabIndex: 1),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      // 1. Peace Shield activation (8h)
      final Finder shieldBtn = find.byKey(const Key('shield_option_8'));
      await tester.ensureVisible(shieldBtn);
      await tester.pump();
      await tester.tap(shieldBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_bullion_speedup_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(combatRepo.defense.shieldEndsAtUtc, isNotNull);

      // 2. Security Wall upgrade
      final Finder wallBtn = find.byKey(const Key('upgrade_security_wall_btn'));
      await tester.ensureVisible(wallBtn);
      await tester.pump();
      await tester.tap(wallBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(combatRepo.defense.wallLevel, 2);
      expect(combatRepo.defense.wallHp, 2800);

      // 3. Deploy 10 Anti-Armor Traps
      final Finder buildTrapsBtn = find.byKey(const Key('build_traps_button'));
      await tester.ensureVisible(buildTrapsBtn);
      await tester.pump();
      await tester.tap(buildTrapsBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(combatRepo.defense.antiArmorTraps, 10);

      // 4. Deposit 5,000 into Protected Vault
      final Finder vaultDepositBtn =
          find.byKey(const Key('vault_deposit_button'));
      await tester.ensureVisible(vaultDepositBtn);
      await tester.pump();
      await tester.tap(vaultDepositBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(combatRepo.defense.vaultCash, 5000);

      // 5. Shelter 5 Infantry inside Hideout
      final Finder shelterBtn = find.byKey(const Key('shelter_inc_infantry_1'));
      await tester.ensureVisible(shelterBtn);
      await tester.pump();
      await tester.tap(shelterBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(combatRepo.units.single.shelteredCount, 5);
      expect(combatRepo.units.single.readyCount, 35);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await combatRepo.disposeTest();
    },
  );

  testWidgets(
    'WorldMap dispatches Attack march, enforces Peace Shield lock on shielded HQ, joins Rally, and renders Battle Report',
    (WidgetTester tester) async {
      final DateTime nowUtc = DateTime.now().toUtc();
      final _FakeWorldMapRepo mapRepo = _FakeWorldMapRepo(
        seedTiles: <WorldMapTile>[
          const WorldMapTile(
            x: 72,
            y: 114,
            tileType: WorldTileType.playerHq,
            level: 8,
            ownerUserId: 'combat-player-1',
            ownerName: 'إمبراطورية النخبة',
            ownerAccountCode: 'KOM-CMB0001',
            ownerPower: 6400,
          ),
          const WorldMapTile(
            x: 70,
            y: 112,
            tileType: WorldTileType.pveFirm,
            level: 6,
            ownerName: 'شركة منافسة Lv.6',
            ownerPower: 3900,
          ),
          WorldMapTile(
            x: 74,
            y: 114,
            tileType: WorldTileType.playerHq,
            level: 7,
            ownerUserId: 'rival-shielded-2',
            ownerName: 'شركة الدرع الحديدي',
            ownerAccountCode: 'KOM-SHLD02',
            shieldEndsAtUtc: nowUtc.add(const Duration(hours: 6)),
          ),
        ],
      );

      final _FakeCombatRepository combatRepo = _FakeCombatRepository(
        initialUnits: <PlayerUnitStack>[
          const PlayerUnitStack(
            id: 'stack-g1',
            userId: 'combat-player-1',
            unitType: UnitType.infantry,
            tier: 1,
            readyCount: 40,
          ),
        ],
        initialRallies: <WorldRally>[
          WorldRally(
            id: 'rally-alpha-1',
            leaderUserId: 'ally-leader-9',
            leaderName: 'قائد الحلف',
            target: const MapCoord(x: 100, y: 100),
            targetLabel: 'البورصة العالمية',
            prepEndsAtUtc: nowUtc.add(const Duration(minutes: 4)),
            status: 'preparing',
            members: const <WorldRallyMember>[
              WorldRallyMember(
                rallyId: 'rally-alpha-1',
                userId: 'ally-leader-9',
                playerName: 'قائد الحلف',
                units: <UnitOrderEntry>[
                  UnitOrderEntry(unitType: UnitType.infantry, tier: 2, count: 30),
                ],
              ),
            ],
          ),
        ],
      );

      // Part A: Dispatch attack from WorldTileDetailSheet on WorldMapScreen.
      await tester.pumpWidget(
        _buildMapCombatHarness(mapRepo: mapRepo, combatRepo: combatRepo),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      final BuildContext mapCtx = tester.element(find.byType(WorldMapScreen));
      unawaited(
        WorldTileDetailSheet.show(
          mapCtx,
          coord: const MapCoord(x: 70, y: 112),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const Key('tile_action_attack')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(MarchDispatchSheet), findsOneWidget);
      await tester.tap(find.byKey(const Key('march_fast_pick_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('dispatch_march_confirm_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(combatRepo.marches.length, 1);
      expect(combatRepo.marches.single.marchType, MarchType.attack);
      expect(combatRepo.marches.single.target, const MapCoord(x: 70, y: 112));
      expect(combatRepo.lastDispatchIdempotencyKey, isNotEmpty);

      // Verify Peace Shield blocks attack/spy/rally actions on shielded player HQ.
      unawaited(
        WorldTileDetailSheet.show(
          mapCtx,
          coord: const MapCoord(x: 74, y: 114),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('هذا المقر محمي بدرع سلام ولا يمكن استهدافه حالياً.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('tile_action_attack')));
      await tester.pump();
      expect(find.byType(MarchDispatchSheet), findsNothing);

      // Part B: Switch to CombatCommandScreen -> Ops & Rally Join + Resolve Reports.
      await tester.pumpWidget(
        _buildCombatScreenHarness(combatRepo: combatRepo, initialTabIndex: 2),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      await tester.tap(find.byKey(const Key('sync_marches_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(combatRepo.reports.length, 1);

      final Finder joinBtn = find.byKey(const Key('join_rally_rally-alpha-1'));
      await tester.ensureVisible(joinBtn);
      await tester.pump();
      await tester.tap(joinBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('march_max_infantry_1')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('dispatch_march_confirm_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(combatRepo.rallies.single.members.length, 2);

      await tester.tap(find.byKey(const Key('combat_tab_reports')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('انتصار حاسم على الشركة المنافسة'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await mapRepo.disposeTest();
      await combatRepo.disposeTest();
    },
  );

  testWidgets(
    'CombatCommandScreen shows Retry recovery UI on overview error and uses HqController.parentHqLevel to unlock higher tiers',
    (WidgetTester tester) async {
      const PlayerProfile lowProfile = PlayerProfile(
        id: 'combat-player-1',
        accountCode: 'KOM-CMB0001',
        displayName: 'إمبراطورية النخبة',
        hqLevel: 1,
        cash: 250000,
        bullion: 120,
        powerScore: 6400,
      );
      final _FakeCombatRepository combatRepo = _FakeCombatRepository(
        initialProfile: lowProfile,
        failOverviewErrorMessage: 'تعذر جلب القوات مؤقتاً',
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
        playerProfile: lowProfile,
      );

      final HqController hqController = HqController(
        repository: _StubHqRepo(),
        serverTimeSync: timeSync,
      );
      // Infantry barracks is Lv.4 while Parent HQ stays Lv.1 (barracks unlocks T2).
      hqController.state = const HqState(
        profile: lowProfile,
        buildings: <PlayerBuilding>[
          PlayerBuilding(
            id: 'b-parent_hq',
            userId: 'combat-player-1',
            buildingKey: 'parent_hq',
            level: 1,
          ),
          PlayerBuilding(
            id: 'b-infantry_barracks',
            userId: 'combat-player-1',
            buildingKey: 'infantry_barracks',
            level: 4,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: <Override>[
            serverTimeProvider.overrideWith((Ref _) => timeSync),
            bootControllerProvider.overrideWith((Ref _) => bootController),
            hqControllerProvider.overrideWith((Ref _) => hqController),
            combatRepositoryProvider.overrideWithValue(combatRepo),
            combatControllerProvider.overrideWith(
              (Ref ref) => CombatController(
                repository: combatRepo,
                serverTimeSync: timeSync,
                onProfileUpdated: (PlayerProfile p) {
                  ref.read(hqControllerProvider.notifier).applyServerProfile(p);
                },
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            locale: AppConstants.arabicLocale,
            supportedLocales: AppConstants.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const CombatCommandScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byKey(const Key('combat_retry_button')), findsOneWidget);
      expect(find.text('تعذر جلب القوات مؤقتاً'), findsOneWidget);

      combatRepo.failOverviewErrorMessage = null;
      await tester.tap(find.byKey(const Key('combat_retry_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byKey(const Key('combat_retry_button')), findsNothing);
      expect(find.byKey(const Key('unit_type_infantry')), findsOneWidget);

      // Select T2 (requires Infantry Barracks Lv.4): unlocked cleanly even with HQ Lv.1.
      final Finder tier2Btn = find.byKey(const Key('unit_tier_2'));
      await tester.ensureVisible(tier2Btn);
      await tester.pump();
      await tester.tap(tier2Btn);
      await tester.pump();
      expect(
        find.textContaining('مغلق — يتطلب'),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await combatRepo.disposeTest();
    },
  );
}
