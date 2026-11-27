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
import 'package:kom/features/airport/data/airport_repository.dart';
import 'package:kom/features/airport/domain/airport_models.dart';
import 'package:kom/features/airport/presentation/airport_hub_screen.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';

class _FakeAirportRepository implements AirportRepository {
  _FakeAirportRepository({
    required PlayerProfile initialProfile,
    bool initialLicenseActive = false,
  })  : _profile = initialProfile,
        _airport = PlayerAirportState(
          userId: initialProfile.id,
          licenseActive: initialLicenseActive,
          transitLastCollectedAt: DateTime.utc(2026, 11, 24, 15, 0, 0),
          dutyFreeLastCollectedAt: DateTime.utc(2026, 11, 24, 15, 0, 0),
        ) {
    if (initialLicenseActive) {
      _fleet.add(
        const PlayerAircraft(
          id: 'ac-starter',
          userId: 'player-1',
          modelKey: 'cessna_sky_courier',
          isFreeGift: true,
          purchasePriceCash: 0,
        ),
      );
    }
  }

  PlayerProfile _profile;
  PlayerAirportState _airport;
  final List<PlayerAircraft> _fleet = <PlayerAircraft>[];
  DateTime simulatedNowUtc = DateTime.utc(2026, 11, 24, 15, 0, 0);
  int _seq = 1;

  @override
  Future<AirportSnapshot> fetchAirportSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return AirportSnapshot(
      profile: _profile,
      economyGlobalConfig: EconomyGlobalConfig.defaults,
      globalConfig: AirportGlobalConfig.defaults,
      aircraftModels: AirportCatalog.defaultAircraft,
      destinations: AirportCatalog.defaultDestinations,
      managers: AirportCatalog.defaultManagers,
      airport: _airport,
      fleet: List<PlayerAircraft>.from(_fleet),
    );
  }

  @override
  Future<AirportMutationResult> activateAirport({
    required String airportName,
    required String idempotencyKey,
  }) async {
    _profile = _profile.copyWith(cash: _profile.cash - 45000);
    _airport = _airport.copyWith(
      licenseActive: true,
      airportName: airportName.isEmpty ? 'مطار النيل الدولي' : airportName,
      licenseActivatedAt: simulatedNowUtc,
      transitLastCollectedAt: simulatedNowUtc,
      dutyFreeLastCollectedAt: simulatedNowUtc,
    );
    _fleet.add(
      const PlayerAircraft(
        id: 'ac-starter',
        userId: 'player-1',
        modelKey: 'cessna_sky_courier',
        isFreeGift: true,
        purchasePriceCash: 0,
      ),
    );
    return AirportMutationResult(
      success: true,
      cashSpent: 45000,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AirportMutationResult> renameAirport({
    required String airportName,
    required String idempotencyKey,
  }) async {
    _airport = _airport.copyWith(airportName: airportName);
    return AirportMutationResult(success: true, serverNowUtc: simulatedNowUtc);
  }

  @override
  Future<AirportMutationResult> syncAirportHub() async {
    return AirportMutationResult(success: true, serverNowUtc: simulatedNowUtc);
  }

  @override
  Future<AirportMutationResult> upgradeFacility({
    required String facility,
    required String idempotencyKey,
  }) async {
    final int curr = switch (facility) {
      'runway' => _airport.runwayLevel,
      'terminal' => _airport.terminalLevel,
      'hangar' => _airport.hangarLevel,
      _ => _airport.dutyFreeLevel,
    };
    final int cost = AirportCalculator.facilityUpgradeCost(facility, curr);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    _airport = _airport.copyWith(
      runwayLevel: facility == 'runway' ? curr + 1 : null,
      terminalLevel: facility == 'terminal' ? curr + 1 : null,
      hangarLevel: facility == 'hangar' ? curr + 1 : null,
      dutyFreeLevel: facility == 'duty_free' ? curr + 1 : null,
    );
    return AirportMutationResult(
      success: true,
      cashSpent: cost,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AirportMutationResult> buyAircraft({
    required String modelKey,
    required String idempotencyKey,
  }) async {
    final AircraftModelConfig model = AirportCatalog.defaultAircraft.firstWhere(
      (AircraftModelConfig m) => m.modelKey == modelKey,
    );
    _profile = _profile.copyWith(cash: _profile.cash - model.purchaseCash);
    _fleet.add(
      PlayerAircraft(
        id: 'ac-${_seq++}',
        userId: _profile.id,
        modelKey: modelKey,
        isFreeGift: false,
        purchasePriceCash: model.purchaseCash,
      ),
    );
    return AirportMutationResult(
      success: true,
      cashSpent: model.purchaseCash,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AirportMutationResult> sellAircraft({
    required String aircraftId,
    required String idempotencyKey,
  }) async {
    final int idx = _fleet.indexWhere((PlayerAircraft a) => a.id == aircraftId);
    final PlayerAircraft ac = _fleet[idx];
    final int refund = AirportCalculator.sellRefundCash(ac);
    _fleet.removeAt(idx);
    _profile = _profile.copyWith(cash: _profile.cash + refund);
    return AirportMutationResult(
      success: true,
      collectedCash: refund,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AirportMutationResult> dispatchFlight({
    required String aircraftId,
    required String destinationKey,
    required String idempotencyKey,
  }) async {
    final int idx = _fleet.indexWhere((PlayerAircraft a) => a.id == aircraftId);
    final PlayerAircraft ac = _fleet[idx];
    final AircraftModelConfig model = AirportCatalog.defaultAircraft.firstWhere(
      (AircraftModelConfig m) => m.modelKey == ac.modelKey,
    );
    final AirportDestinationConfig dest =
        AirportCatalog.defaultDestinations.firstWhere(
      (AirportDestinationConfig d) => d.destKey == destinationKey,
    );
    final AirportManagerConfig? mgr = _airport.activeManagerKey == null
        ? null
        : AirportCatalog.defaultManagers.firstWhere(
            (AirportManagerConfig m) =>
                m.managerKey == _airport.activeManagerKey,
          );
    final FlightQuote quote = AirportCalculator.computeFlightQuote(
      model: model,
      destination: dest,
      airport: _airport,
      activeManager: mgr,
    );
    _profile = _profile.copyWith(cash: _profile.cash - quote.fuelCostCash);
    _fleet[idx] = ac.copyWith(
      status: 'in_flight',
      destinationKey: destinationKey,
      lastDestinationKey: destinationKey,
      flightStartedAt: simulatedNowUtc,
      flightArrivesAt: simulatedNowUtc.add(Duration(seconds: quote.durationSecs)),
      flightRevenueCash: quote.revenueCash,
      flightXpReward: quote.xpReward,
    );
    return AirportMutationResult(
      success: true,
      cashSpent: quote.fuelCostCash,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AirportMutationResult> speedupFlight({
    required String aircraftId,
    required String idempotencyKey,
  }) async {
    final int idx = _fleet.indexWhere((PlayerAircraft a) => a.id == aircraftId);
    _fleet[idx] = _fleet[idx].copyWith(flightArrivesAt: simulatedNowUtc);
    return AirportMutationResult(
      success: true,
      bullionSpent: 1,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AirportMutationResult> claimFlight({
    required String aircraftId,
    required String idempotencyKey,
  }) async {
    final int idx = _fleet.indexWhere((PlayerAircraft a) => a.id == aircraftId);
    final PlayerAircraft ac = _fleet[idx];
    final int rev = ac.flightRevenueCash;
    final int xp = ac.flightXpReward;
    _profile = _profile.copyWith(
      cash: _profile.cash + rev,
      powerScore: _profile.powerScore + xp,
    );
    _airport = _airport.copyWith(
      aviationXp: _airport.aviationXp + xp,
      flightsCompleted: _airport.flightsCompleted + 1,
      totalFlightRevenueCash: _airport.totalFlightRevenueCash + rev,
    );
    _fleet[idx] = ac.copyWith(status: 'idle', clearDestination: true);
    return AirportMutationResult(
      success: true,
      collectedCash: rev,
      xpGained: xp,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AirportMutationResult> collectPassive({
    required String stream,
    required String idempotencyKey,
  }) async {
    final PassiveIncomeQuote quote = AirportCalculator.computePassiveQuote(
      airport: _airport,
      serverNowUtc: simulatedNowUtc,
    );
    _profile = _profile.copyWith(cash: _profile.cash + quote.totalCash);
    _airport = _airport.copyWith(
      transitLastCollectedAt: simulatedNowUtc,
      dutyFreeLastCollectedAt: simulatedNowUtc,
      aviationXp: _airport.aviationXp + quote.transitXp,
    );
    return AirportMutationResult(
      success: true,
      collectedCash: quote.totalCash,
      xpGained: quote.transitXp,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AirportMutationResult> hireManager({
    required String managerKey,
    required String idempotencyKey,
  }) async {
    final AirportManagerConfig mgr = AirportCatalog.defaultManagers.firstWhere(
      (AirportManagerConfig m) => m.managerKey == managerKey,
    );
    if (!_airport.unlockedManagers.contains(managerKey)) {
      _profile = _profile.copyWith(
        cash: _profile.cash - mgr.costCash,
        bullion: _profile.bullion - mgr.costBullion,
      );
      _airport = _airport.copyWith(
        unlockedManagers: <String>[..._airport.unlockedManagers, managerKey],
      );
    }
    _airport = _airport.copyWith(
      activeManagerKey: managerKey,
      autopilotUntil:
          mgr.hasAutopilot ? simulatedNowUtc.add(const Duration(hours: 72)) : null,
    );
    return AirportMutationResult(success: true, serverNowUtc: simulatedNowUtc);
  }

  @override
  Stream<void> watchAirportChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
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
        cash: 2000000,
        bullion: 200,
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
  Future<String> getOrCreateDeviceId() async => 'dev-airport-test';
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

class _MinimalAirportHqRepo implements HqRepository {
  _MinimalAirportHqRepo(this.profile);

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
          id: 'b-airport',
          userId: 'player-1',
          buildingKey: 'airport',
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

Widget _wrapAirportScreen({
  required _FakeAirportRepository repo,
  required PlayerProfile profile,
  required ServerTimeSync timeSync,
}) {
  return ProviderScope(
    overrides: <Override>[
      airportRepositoryProvider.overrideWithValue(repo),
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
      home: const AirportHubScreen(),
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase C — International Airport Calculations', () {
    test('verifies Terminal/Hangar bonuses, Tokyo 3.5x multiplier, CEO Alexander bonuses, 8h passive cap, and 50% sell refund', () {
      expect(AirportCalculator.terminalBonusPct(4), 35);
      expect(AirportCalculator.hangarReductionPct(4), 15);

      final AircraftModelConfig a380 = AirportCatalog.defaultAircraft.last;
      final AirportDestinationConfig tokyo =
          AirportCatalog.defaultDestinations.last;
      final AirportManagerConfig ceo = AirportCatalog.defaultManagers.last;
      const PlayerAirportState maxAirport = PlayerAirportState(
        userId: 'p1',
        runwayLevel: 4,
        terminalLevel: 4,
        hangarLevel: 4,
      );

      final FlightQuote quote = AirportCalculator.computeFlightQuote(
        model: a380,
        destination: tokyo,
        airport: maxAirport,
        activeManager: ceo,
      );
      // A380 rev=440000 * 3.5 * (100+35+15)/100 = 2,310,000
      expect(quote.revenueCash, 2310000);
      // A380 xp=4500 * 3.5 * 1.10 = 17,325
      expect(quote.xpReward, 17325);

      // 12h elapsed still caps at 8h
      final DateTime start = DateTime.utc(2026, 11, 24, 0, 0, 0);
      final PassiveIncomeQuote passive = AirportCalculator.computePassiveQuote(
        airport: PlayerAirportState(
          userId: 'p1',
          runwayLevel: 1,
          dutyFreeLevel: 1,
          transitLastCollectedAt: start,
          dutyFreeLastCollectedAt: start,
        ),
        serverNowUtc: start.add(const Duration(hours: 12)),
      );
      expect(passive.transitCash, 6000 * 8);
      expect(passive.dutyFreeCash, 5000 * 8);

      // 50% sell refund vs 0 on free gift
      expect(
        AirportCalculator.sellRefundCash(
          const PlayerAircraft(
            id: 'a1',
            userId: 'p1',
            modelKey: 'airbus_a320neo',
            isFreeGift: false,
            purchasePriceCash: 85000,
          ),
        ),
        42500,
      );
      expect(
        AirportCalculator.sellRefundCash(
          const PlayerAircraft(
            id: 'a0',
            userId: 'p1',
            modelKey: 'cessna_sky_courier',
            isFreeGift: true,
            purchasePriceCash: 0,
          ),
        ),
        0,
      );
    });
  });

  group('Phase C — AirportHubScreen Widget Flows', () {
    testWidgets(
      'activates airport with free Cessna, flies to Dubai & claims, upgrades Runway, buys/sells A320neo, collects 8h transit, and hires CEO Alexander',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة النيل للطيران',
          hqLevel: 25,
          cash: 3000000,
          bullion: 200,
          powerScore: 25000,
        );
        final _FakeAirportRepository repo = _FakeAirportRepository(
          initialProfile: profile,
          initialLicenseActive: false,
        );
        final ServerTimeSync timeSync = ServerTimeSync(
          clock: () => repo.simulatedNowUtc,
        );
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);

        await tester.pumpWidget(
          _wrapAirportScreen(repo: repo, profile: profile, timeSync: timeSync),
        );
        await tester.pumpAndSettle();

        // 1. Activate Airport -> Free Cessna Sky Courier
        await tester.enterText(
          find.byKey(const Key('airport_name_field')),
          'مطار القاهرة الإمبراطوري',
        );
        await tester.tap(find.byKey(const Key('activate_airport_hub_button')));
        await tester.pumpAndSettle();

        expect(repo._airport.licenseActive, isTrue);
        expect(repo._airport.airportName, 'مطار القاهرة الإمبراطوري');
        expect(repo._fleet.length, 1);
        expect(repo._fleet.first.modelKey, 'cessna_sky_courier');

        // 2. Dispatch Cessna to Dubai (1.25x) & claim
        await tester.ensureVisible(
          find.byKey(const Key('dispatch_aircraft_ac-starter')),
        );
        await tester.tap(
          find.byKey(const Key('dispatch_aircraft_ac-starter')),
        );
        await tester.pumpAndSettle();
        expect(repo._fleet.first.isInFlight, isTrue);

        repo.simulatedNowUtc =
            repo.simulatedNowUtc.add(const Duration(hours: 2));
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);
        await tester.pump(const Duration(seconds: 1));

        await tester.ensureVisible(
          find.byKey(const Key('claim_flight_ac-starter')),
        );
        await tester.tap(find.byKey(const Key('claim_flight_ac-starter')));
        await tester.pumpAndSettle();
        expect(repo._airport.flightsCompleted, 1);
        expect(repo._airport.aviationXp, 188);

        // 3. Upgrade Runway Lv1->Lv2, return to Fleet & buy+sell Airbus A320neo
        await tester.ensureVisible(find.byKey(const Key('airport_tab_1')));
        await tester.tap(find.byKey(const Key('airport_tab_1')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('upgrade_facility_runway')),
        );
        await tester.tap(find.byKey(const Key('upgrade_facility_runway')));
        await tester.pumpAndSettle();
        expect(repo._airport.runwayLevel, 2);

        await tester.ensureVisible(find.byKey(const Key('airport_tab_0')));
        await tester.tap(find.byKey(const Key('airport_tab_0')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('buy_aircraft_airbus_a320neo')),
        );
        await tester.tap(find.byKey(const Key('buy_aircraft_airbus_a320neo')));
        await tester.pumpAndSettle();
        expect(repo._fleet.length, 2);

        await tester.ensureVisible(find.byKey(const Key('sell_aircraft_ac-1')));
        await tester.tap(find.byKey(const Key('sell_aircraft_ac-1')));
        await tester.pumpAndSettle();
        expect(repo._fleet.length, 1);

        // 4. Advance 8 hours & collect Transit Control Tower passive earnings
        repo.simulatedNowUtc =
            repo.simulatedNowUtc.add(const Duration(hours: 8));
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);
        await tester.ensureVisible(find.byKey(const Key('airport_tab_2')));
        await tester.tap(find.byKey(const Key('airport_tab_2')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('collect_airport_passive_button')),
        );
        await tester.tap(
          find.byKey(const Key('collect_airport_passive_button')),
        );
        await tester.pumpAndSettle();

        // 5. Hire VIP Manager CEO Alexander (Auto-Pilot 72h)
        await tester.ensureVisible(find.byKey(const Key('airport_tab_3')));
        await tester.tap(find.byKey(const Key('airport_tab_3')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('hire_manager_ceo_alexander')),
        );
        await tester.tap(find.byKey(const Key('hire_manager_ceo_alexander')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('confirm_bullion_speedup_button')),
        );
        await tester.pumpAndSettle();
        expect(repo._airport.activeManagerKey, 'ceo_alexander');
      },
    );
  });

  group('Phase C — BuildingUpgradeSheet Integration', () {
    testWidgets(
      'shows open_airport_hub_button on airport building and hides legacy MegaHub tab',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة النيل',
          hqLevel: 25,
          cash: 500000,
          bullion: 20,
          powerScore: 25000,
        );
        final _MinimalAirportHqRepo hqRepo = _MinimalAirportHqRepo(profile);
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
                body: BuildingUpgradeSheet(buildingKey: 'airport'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('open_airport_hub_button')), findsOneWidget);
        expect(find.byKey(const Key('building_tab_mega_hub')), findsNothing);
      },
    );
  });
}
