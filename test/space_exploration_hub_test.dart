import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/space/data/space_repository.dart';
import 'package:kom/features/space/domain/space_models.dart';
import 'package:kom/features/space/presentation/space_hub_screen.dart';

class _FakeSpaceRepository implements SpaceRepository {
  _FakeSpaceRepository({
    required PlayerProfile initialProfile,
  })  : _profile = initialProfile,
        _station = PlayerSpaceStation.empty(initialProfile.id);

  PlayerProfile _profile;
  PlayerSpaceStation _station;
  final List<PlayerSpacecraft> _fleet = <PlayerSpacecraft>[];
  final Map<String, int> _inventory = <String, int>{};
  DateTime simulatedNowUtc = DateTime.utc(2026, 11, 24, 15, 0, 0);
  int _seq = 1;

  SpaceHubSnapshot _snapshot() {
    final DateTime cairoDate = SpaceCalculator.cairoTodayDate(simulatedNowUtc);
    return SpaceHubSnapshot(
      station: _station,
      fleet: List<PlayerSpacecraft>.from(_fleet),
      inventory: Map<String, int>.from(_inventory),
      exchangeQuotes: SpaceCalculator.buildExchangeQuotes(
        cairoDate: cairoDate,
        activeManagerKey: _station.activeManagerKey,
      ),
      profile: _profile,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<SpaceHubSnapshot> syncSpaceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return _snapshot();
  }

  @override
  Future<SpaceHubSnapshot> activateSpaceHub({
    required String userId,
    required String stationName,
    required String idempotencyKey,
  }) async {
    _profile = _profile.copyWith(
      cash: _profile.cash - SpaceGlobalConfig.defaults.licenseCostCash,
    );
    _station = _station.copyWith(
      licenseActive: true,
      stationName:
          stationName.trim().isEmpty ? 'مركز الفضاء الإمبراطوري' : stationName,
    );
    if (_fleet.isEmpty) {
      _fleet.add(
        PlayerSpacecraft(
          id: 'craft-starter',
          userId: userId,
          craftKey: 'orion_1_scout',
          isFreeGift: true,
          purchasePriceCash: 0,
          status: 'idle',
          planetKey: null,
          lastPlanetKey: null,
          missionStartedAt: null,
          missionArrivesAt: null,
          pendingCargo: const <String, int>{},
          pendingDarkMatter: 0,
          pendingXp: 0,
        ),
      );
    }
    return _snapshot();
  }

  @override
  Future<SpaceHubSnapshot> upgradeFacility({
    required String facilityKey,
    required String idempotencyKey,
  }) async {
    int currentLvl = 1;
    switch (facilityKey) {
      case 'launch_pads':
        currentLvl = _station.launchPadsLevel;
        _station = _station.copyWith(launchPadsLevel: currentLvl + 1);
      case 'mission_control':
        currentLvl = _station.missionControlLevel;
        _station = _station.copyWith(missionControlLevel: currentLvl + 1);
      case 'warehouse':
        currentLvl = _station.warehouseLevel;
        _station = _station.copyWith(warehouseLevel: currentLvl + 1);
      case 'refinery':
        currentLvl = _station.refineryLevel;
        _station = _station.copyWith(refineryLevel: currentLvl + 1);
    }
    final int cost =
        SpaceCalculator.facilityUpgradeCostCash(facilityKey, currentLvl);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    return _snapshot();
  }

  @override
  Future<SpaceHubSnapshot> buySpacecraft({
    required String craftKey,
    required String idempotencyKey,
  }) async {
    final SpaceCraftConfig cfg = SpaceCatalog.craftByKey(craftKey)!;
    _profile = _profile.copyWith(cash: _profile.cash - cfg.purchaseCash);
    _fleet.add(
      PlayerSpacecraft(
        id: 'craft-${_seq++}',
        userId: _profile.id,
        craftKey: craftKey,
        isFreeGift: false,
        purchasePriceCash: cfg.purchaseCash,
        status: 'idle',
        planetKey: null,
        lastPlanetKey: null,
        missionStartedAt: null,
        missionArrivesAt: null,
        pendingCargo: const <String, int>{},
        pendingDarkMatter: 0,
        pendingXp: 0,
      ),
    );
    return _snapshot();
  }

  @override
  Future<SpaceHubSnapshot> launchMission({
    required String craftId,
    required String planetKey,
    required String idempotencyKey,
  }) async {
    final int idx = _fleet.indexWhere((PlayerSpacecraft c) => c.id == craftId);
    final PlayerSpacecraft craft = _fleet[idx];
    final SpaceCraftConfig craftCfg = SpaceCatalog.craftByKey(craft.craftKey)!;
    final SpacePlanetConfig planet = SpaceCatalog.planetByKey(planetKey)!;
    final int durSecs = SpaceCalculator.effectiveDurationSecs(
      planet: planet,
      missionControlLevel: _station.missionControlLevel,
      activeManagerKey: _station.activeManagerKey,
    );
    final int yieldPct = SpaceCalculator.effectiveYieldBonusPct(
      refineryLevel: _station.refineryLevel,
      activeManagerKey: _station.activeManagerKey,
    );
    final ({Map<String, int> cargo, int darkMatter}) manifest =
        SpaceCalculator.generateCargoManifest(
      planet: planet,
      payloadKg: craftCfg.payloadKg,
      yieldBonusPct: yieldPct,
    );
    _profile = _profile.copyWith(cash: _profile.cash - planet.launchCostCash);
    _fleet[idx] = craft.copyWith(
      status: 'in_mission',
      planetKey: planetKey,
      missionStartedAt: simulatedNowUtc,
      missionArrivesAt: simulatedNowUtc.add(Duration(seconds: durSecs)),
      pendingCargo: manifest.cargo,
      pendingDarkMatter: manifest.darkMatter,
      pendingXp: planet.baseXp,
    );
    return _snapshot();
  }

  @override
  Future<SpaceHubSnapshot> speedupMission({
    required String craftId,
    required String idempotencyKey,
  }) async {
    final int idx = _fleet.indexWhere((PlayerSpacecraft c) => c.id == craftId);
    _profile = _profile.copyWith(bullion: _profile.bullion - 5);
    _fleet[idx] = _fleet[idx].copyWith(missionArrivesAt: simulatedNowUtc);
    return _snapshot();
  }

  @override
  Future<SpaceHubSnapshot> claimMission({
    required String craftId,
    required String idempotencyKey,
  }) async {
    final int idx = _fleet.indexWhere((PlayerSpacecraft c) => c.id == craftId);
    final PlayerSpacecraft craft = _fleet[idx];
    for (final MapEntry<String, int> entry in craft.pendingCargo.entries) {
      _inventory[entry.key] = (_inventory[entry.key] ?? 0) + entry.value;
    }
    _profile = _profile.copyWith(
      darkMatter: _profile.darkMatter + craft.pendingDarkMatter,
    );
    _station = _station.copyWith(
      spaceXp: _station.spaceXp + craft.pendingXp,
      missionsCompleted: _station.missionsCompleted + 1,
    );
    _fleet[idx] = craft.copyWith(
      status: 'idle',
      clearPlanet: true,
      lastPlanetKey: craft.planetKey,
      clearMissionTimes: true,
      pendingCargo: const <String, int>{},
      pendingDarkMatter: 0,
      pendingXp: 0,
    );
    return _snapshot();
  }

  @override
  Future<SpaceHubSnapshot> sellResource({
    required String resourceKey,
    required int quantity,
    required String idempotencyKey,
  }) async {
    final SpaceResourceConfig res = SpaceCatalog.resourceByKey(resourceKey)!;
    final int unitPrice = SpaceCalculator.exchangeEffectivePriceCash(
      resource: res,
      cairoDate: SpaceCalculator.cairoTodayDate(simulatedNowUtc),
      activeManagerKey: _station.activeManagerKey,
    );
    _inventory[resourceKey] = (_inventory[resourceKey] ?? 0) - quantity;
    final int gain = unitPrice * quantity;
    _profile = _profile.copyWith(cash: _profile.cash + gain);
    _station = _station.copyWith(
      totalOreSoldCash: _station.totalOreSoldCash + gain,
    );
    return _snapshot();
  }

  @override
  Future<SpaceHubSnapshot> hireManager({
    required String managerKey,
    required String idempotencyKey,
  }) async {
    final SpaceManagerConfig mgr = SpaceCatalog.managerByKey(managerKey)!;
    if (mgr.costCash > 0) {
      _profile = _profile.copyWith(cash: _profile.cash - mgr.costCash);
    }
    if (mgr.costBullion > 0) {
      _profile = _profile.copyWith(bullion: _profile.bullion - mgr.costBullion);
    }
    final List<String> unlocked = List<String>.from(_station.unlockedManagers);
    if (!unlocked.contains(managerKey)) {
      unlocked.add(managerKey);
    }
    _station = _station.copyWith(
      unlockedManagers: unlocked,
      activeManagerKey: managerKey,
      autopilotUntil: mgr.hasAutopilot
          ? simulatedNowUtc.add(const Duration(hours: 72))
          : null,
      clearAutopilot: !mgr.hasAutopilot,
    );
    return _snapshot();
  }
}

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => 'player-1';

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-P1',
        displayName: 'Test',
        hqLevel: 25,
        cash: 3000000,
        bullion: 300,
        powerScore: 25000,
      );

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

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-space-test';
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

class _FixedBootController extends BootController {
  _FixedBootController(PlayerProfile profile, ServerTimeSync timeSync)
      : super(
          repository: _StubBootRepo(),
          isBackendConfigured: true,
          deviceIdentityService: _StubDeviceService(),
          appEnvironmentService: _StubEnvService(),
          configCacheService: _StubConfigCache(),
          serverTimeSync: timeSync,
        ) {
    state = BootState(
      gateStatus: BootGateStatus.ready,
      playerProfile: profile,
    );
  }
}

class _MinimalSpaceHqRepo implements HqRepository {
  _MinimalSpaceHqRepo(this.profile);

  final PlayerProfile profile;

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(
      profile: profile,
      buildings: const <PlayerBuilding>[
        PlayerBuilding(
          id: 'b-hq',
          userId: 'player-1',
          buildingKey: 'parent_hq',
          level: 25,
        ),
        PlayerBuilding(
          id: 'b-space',
          userId: 'player-1',
          buildingKey: 'space_station',
          level: 1,
        ),
      ],
      megaHubConfigs: <String, MegaHubConfig>{
        for (final MegaHubConfig cfg in MegaHubCatalog.defaults)
          cfg.buildingKey: cfg,
      },
    );
  }

  @override
  Future<CitySnapshot> refreshCity(String userId) =>
      loadAndEnsureInitialCity(userId);

  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<CitySnapshot> syncCompletedUpgrades(String userId) =>
      loadAndEnsureInitialCity(userId);

  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();

  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  }) =>
      throw UnimplementedError();
}

Widget _wrapSpaceScreen({
  required _FakeSpaceRepository repo,
  required PlayerProfile profile,
  required ServerTimeSync timeSync,
}) {
  return ProviderScope(
    overrides: <Override>[
      spaceRepositoryProvider.overrideWithValue(repo),
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith(
        (Ref _) => _FixedBootController(profile, timeSync),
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
      home: const SpaceHubScreen(),
    ),
  );
}

Future<void> _scrollAndTap(
  WidgetTester tester,
  Key key, {
  Finder? scrollable,
}) async {
  final Finder finder = find.byKey(key);
  if (finder.evaluate().isEmpty && scrollable != null) {
    await tester.scrollUntilVisible(finder, 180, scrollable: scrollable);
    await tester.pumpAndSettle();
  }
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.5,
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase D — Space Exploration Calculations', () {
    test('enforces 75% mission time-reduction cap, warehouse capacities, hangar cap, and -25%..+35% 24h Exchange bounds', () {
      expect(SpaceCalculator.warehouseCapacityKg(1), 1000);
      expect(SpaceCalculator.warehouseCapacityKg(2), 5000);
      expect(SpaceCalculator.warehouseCapacityKg(3), 20000);
      expect(SpaceCalculator.warehouseCapacityKg(4), 100000);
      expect(SpaceCalculator.hangarCapacity(1), 3);
      expect(SpaceCalculator.hangarCapacity(3), 5);

      // Control Lv4 (15%) + Dr. Liam (20%) = 35%
      expect(
        SpaceCalculator.effectiveDurationReductionPct(
          missionControlLevel: 4,
          activeManagerKey: 'dr_liam',
        ),
        35,
      );

      // Extra +60% stacks up cleanly to 75% ceiling, never above 75%
      final SpacePlanetConfig moon = SpaceCatalog.planetByKey('moon')!;
      final int cappedSecs = SpaceCalculator.effectiveDurationSecs(
        planet: moon,
        missionControlLevel: 4,
        activeManagerKey: 'dr_liam',
        extraBonusReductionPct: 60,
      );
      expect(cappedSecs, (moon.baseDurationSecs * 0.25).round());

      // Exchange swing always within [-25, +35]
      final DateTime day = DateTime.utc(2026, 11, 24);
      for (final SpaceResourceConfig res in SpaceCatalog.resources) {
        if (!res.storedInWarehouse) continue;
        final int swing = SpaceCalculator.exchangeSwingPct(day, res.sortOrder);
        expect(swing >= -25 && swing <= 35, isTrue);
      }

      // Admiral Falcon adds +15% to sell price
      final SpaceResourceConfig lithium =
          SpaceCatalog.resourceByKey('space_lithium')!;
      final int baseSell = SpaceCalculator.exchangeEffectivePriceCash(
        resource: lithium,
        cairoDate: day,
      );
      final int admiralSell = SpaceCalculator.exchangeEffectivePriceCash(
        resource: lithium,
        cairoDate: day,
        activeManagerKey: 'admiral_falcon',
      );
      expect(admiralSell > baseSell, isTrue);
    });
  });

  group('Phase D — SpaceHubScreen Full Flow', () {
    testWidgets(
      'runs full mission, exchange sell, facility upgrade, dreadnought + Admiral Falcon Dark Matter flow',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة الفضاء',
          hqLevel: 25,
          cash: 3000000,
          bullion: 300,
          darkMatter: 5,
          powerScore: 25000,
        );
        final _FakeSpaceRepository repo =
            _FakeSpaceRepository(initialProfile: profile);
        final ServerTimeSync timeSync = ServerTimeSync()
          ..syncWithServerUtc(repo.simulatedNowUtc);

        await tester.pumpWidget(
          _wrapSpaceScreen(repo: repo, profile: profile, timeSync: timeSync),
        );
        await tester.pumpAndSettle();

        // 1. Activate Space Hub
        await _scrollAndTap(tester, const Key('activate_space_hub_button'));
        expect(repo._station.licenseActive, isTrue);

        // 2. Launch Moon mission on starter Orion-1
        await _scrollAndTap(
          tester,
          const Key('launch_space_mission_craft-starter'),
        );

        // Advance time 12h & sync
        repo.simulatedNowUtc =
            repo.simulatedNowUtc.add(const Duration(hours: 12));
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);
        await tester.tap(find.byKey(const Key('space_sync_button')));
        await tester.pumpAndSettle();

        await _scrollAndTap(
          tester,
          const Key('claim_space_mission_craft-starter'),
        );
        expect((repo._inventory['regolith'] ?? 0) > 0, isTrue);

        // 3. Exchange tab -> sell Regolith
        await _scrollAndTap(tester, const Key('space_tab_1'));
        final int cashBeforeSell = repo._profile.cash;
        await _scrollAndTap(tester, const Key('sell_ore_all_regolith'));
        expect(repo._profile.cash > cashBeforeSell, isTrue);

        // 4. Facilities tab -> upgrade Launch Pads & Warehouse
        await _scrollAndTap(tester, const Key('space_tab_2'));
        await _scrollAndTap(
          tester,
          const Key('upgrade_space_facility_warehouse'),
        );
        expect(repo._station.warehouseLevel, 2);

        // 5. Managers tab -> hire VIP Admiral Falcon
        await _scrollAndTap(tester, const Key('space_tab_3'));
        await _scrollAndTap(
          tester,
          const Key('hire_space_manager_admiral_falcon'),
        );
        await _scrollAndTap(
          tester,
          const Key('confirm_bullion_speedup_button'),
        );
        expect(repo._station.activeManagerKey, 'admiral_falcon');
        expect(repo._profile.bullion, 150);

        // 6. Missions tab -> Buy Quantum Dreadnought, launch Jupiter/Europa, claim Dark Matter
        await _scrollAndTap(tester, const Key('space_tab_0'));
        final Finder missionsScroll = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await _scrollAndTap(
          tester,
          const Key('buy_spacecraft_quantum_dreadnought'),
          scrollable: missionsScroll,
        );
        expect(repo._fleet.length, 2);

        await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
        await tester.pumpAndSettle();

        final String dreadnoughtId = repo._fleet
            .firstWhere((PlayerSpacecraft c) => c.craftKey == 'quantum_dreadnought')
            .id;
        await _scrollAndTap(
          tester,
          Key('planet_chip_${dreadnoughtId}_jupiter_europa'),
          scrollable: missionsScroll,
        );
        await _scrollAndTap(
          tester,
          Key('launch_space_mission_$dreadnoughtId'),
          scrollable: missionsScroll,
        );

        repo.simulatedNowUtc =
            repo.simulatedNowUtc.add(const Duration(hours: 72));
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);
        await tester.tap(find.byKey(const Key('space_sync_button')));
        await tester.pumpAndSettle();

        await _scrollAndTap(
          tester,
          Key('claim_space_mission_$dreadnoughtId'),
          scrollable: missionsScroll,
        );
        expect(repo._profile.darkMatter > 5, isTrue);
      },
    );
  });

  group('Phase D — BuildingUpgradeSheet Integration', () {
    testWidgets(
      'keeps legacy building_tab_mega_hub AND shows open_space_hub_button on space_station',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة الفضاء',
          hqLevel: 25,
          cash: 500000,
          bullion: 20,
          powerScore: 25000,
        );
        final _MinimalSpaceHqRepo hqRepo = _MinimalSpaceHqRepo(profile);
        final ServerTimeSync timeSync = ServerTimeSync();
        final HqController controller = HqController(
          repository: hqRepo,
          serverTimeSync: timeSync,
        );
        await controller.initializeCity(
          userId: 'player-1',
          fallbackProfile: profile,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              hqRepositoryProvider.overrideWithValue(hqRepo),
              hqControllerProvider.overrideWith((Ref _) => controller),
              serverTimeProvider.overrideWith((Ref _) => timeSync),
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
              home: const Scaffold(
                body: BuildingUpgradeSheet(buildingKey: 'space_station'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('open_space_hub_button')), findsOneWidget);
        expect(find.byKey(const Key('building_tab_mega_hub')), findsOneWidget);
      },
    );
  });
}
