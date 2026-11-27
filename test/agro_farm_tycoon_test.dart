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
import 'package:kom/features/farm/data/farm_repository.dart';
import 'package:kom/features/farm/domain/farm_models.dart';
import 'package:kom/features/farm/presentation/farm_hub_screen.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';

class _FakeFarmRepository implements FarmRepository {
  _FakeFarmRepository({
    required PlayerProfile initialProfile,
    bool initialLicenseActive = false,
    int initialCompost = 0,
  })  : _profile = initialProfile,
        _farm = PlayerFarmState(
          userId: initialProfile.id,
          licenseActive: initialLicenseActive,
          compostCount: initialCompost,
        ) {
    if (initialLicenseActive) {
      _seedInitialFarm();
    }
  }

  PlayerProfile _profile;
  PlayerFarmState _farm;
  final List<FarmPlot> _plots = <FarmPlot>[];
  final Map<String, int> _inventory = <String, int>{};
  final List<FarmContract> _contracts = <FarmContract>[];
  DateTime simulatedNowUtc = DateTime.utc(2026, 11, 24, 10, 0, 0);

  void _seedInitialFarm() {
    _plots
      ..clear()
      ..addAll(
        List<FarmPlot>.generate(
          4,
          (int i) => FarmPlot(userId: _profile.id, plotIndex: i + 1),
        ),
      );
    _contracts.clear();
    for (int i = 1; i <= 50; i++) {
      final bool isSaffron = i <= 3;
      _contracts.add(
        FarmContract(
          id: 'contract-$i',
          userId: _profile.id,
          slotIndex: i,
          clientKey: isSaffron ? 'pharma_labs' : 'hypermarket',
          items: <FarmContractItem>[
            FarmContractItem(
              itemKey: isSaffron ? 'saffron_extract' : 'bakery_basket',
              qty: 1,
            ),
          ],
          bonusMultiplier: isSaffron ? 1.18 : 1.10,
          rewardCash: isSaffron ? 3073 : 77,
          reputationReward: isSaffron ? 30 : 15,
          isSaffronGuaranteed: isSaffron,
          createdAt: simulatedNowUtc,
        ),
      );
    }
  }

  @override
  Future<FarmSnapshot> fetchFarmSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return FarmSnapshot(
      profile: _profile,
      farmBuildingLevel: 1,
      economyGlobalConfig: EconomyGlobalConfig.defaults,
      globalConfig: FarmGlobalConfig.defaults,
      crops: FarmCatalog.defaultCrops,
      recipes: FarmCatalog.defaultRecipes,
      clients: FarmCatalog.defaultClients,
      farm: _farm,
      plots: List<FarmPlot>.from(_plots),
      inventory: Map<String, int>.from(_inventory),
      contracts: List<FarmContract>.from(_contracts),
    );
  }

  @override
  Future<FarmMutationResult> activateLicense({
    required String idempotencyKey,
  }) async {
    _profile = _profile.copyWith(cash: _profile.cash - 5000);
    _farm = _farm.copyWith(
      licenseActive: true,
      licenseActivatedAt: simulatedNowUtc,
      compostCount: _farm.compostCount,
    );
    _seedInitialFarm();
    return FarmMutationResult(
      success: true,
      cashSpent: 5000,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> syncFarmState() async {
    return FarmMutationResult(
      success: true,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> plantPlot({
    required int plotIndex,
    required String cropKey,
    required String idempotencyKey,
  }) async {
    final FarmCropConfig crop = FarmCatalog.defaultCrops.firstWhere(
      (FarmCropConfig c) => c.cropKey == cropKey,
    );
    final int secs = FarmCalculator.effectiveGrowSeconds(
      crop.baseDurationSecs,
      _farm.irrigationLevel,
    );
    final int yieldQty = FarmCalculator.effectiveYield(
      crop.baseYield,
      _farm.fertilizerLevel,
    );
    _profile = _profile.copyWith(cash: _profile.cash - crop.seedCostCash);
    final int idx = _plots.indexWhere((FarmPlot p) => p.plotIndex == plotIndex);
    _plots[idx] = FarmPlot(
      userId: _profile.id,
      plotIndex: plotIndex,
      cropKey: cropKey,
      plantedAt: simulatedNowUtc,
      readyAt: simulatedNowUtc.add(Duration(seconds: secs)),
      expectedYield: yieldQty,
    );
    return FarmMutationResult(
      success: true,
      cashSpent: crop.seedCostCash,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> plantAllPlots({
    required String cropKey,
    required String idempotencyKey,
  }) async {
    final FarmCropConfig crop = FarmCatalog.defaultCrops.firstWhere(
      (FarmCropConfig c) => c.cropKey == cropKey,
    );
    final int secs = FarmCalculator.effectiveGrowSeconds(
      crop.baseDurationSecs,
      _farm.irrigationLevel,
    );
    final int yieldQty = FarmCalculator.effectiveYield(
      crop.baseYield,
      _farm.fertilizerLevel,
    );
    int planted = 0;
    for (int i = 0; i < _plots.length; i++) {
      if (_plots[i].isEmpty && _profile.cash >= crop.seedCostCash) {
        _profile = _profile.copyWith(cash: _profile.cash - crop.seedCostCash);
        _plots[i] = FarmPlot(
          userId: _profile.id,
          plotIndex: _plots[i].plotIndex,
          cropKey: cropKey,
          plantedAt: simulatedNowUtc,
          readyAt: simulatedNowUtc.add(Duration(seconds: secs)),
          expectedYield: yieldQty,
        );
        planted++;
      }
    }
    return FarmMutationResult(
      success: true,
      plantedCount: planted,
      cashSpent: planted * crop.seedCostCash,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> applyCompost({
    required String idempotencyKey,
  }) async {
    int boosted = 0;
    for (int i = 0; i < _plots.length; i++) {
      final FarmPlot p = _plots[i];
      if (!p.isEmpty && p.readyAt != null && p.readyAt!.isAfter(simulatedNowUtc)) {
        final int rem = p.readyAt!.difference(simulatedNowUtc).inSeconds;
        final int nextRem = FarmCalculator.compostBoostRemainingSeconds(rem);
        _plots[i] = p.copyWith(
          readyAt: simulatedNowUtc.add(Duration(seconds: nextRem)),
        );
        boosted++;
      }
    }
    _farm = _farm.copyWith(compostCount: _farm.compostCount - 5);
    return FarmMutationResult(
      success: true,
      boostedPlots: boosted,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> harvestPlot({
    required int plotIndex,
    required String idempotencyKey,
  }) async {
    final int idx = _plots.indexWhere((FarmPlot p) => p.plotIndex == plotIndex);
    final FarmPlot p = _plots[idx];
    final String crop = p.cropKey!;
    final int qty = p.expectedYield;
    _inventory[crop] = (_inventory[crop] ?? 0) + qty;
    _plots[idx] = p.copyWith(clearCrop: true);
    return FarmMutationResult(
      success: true,
      harvestedPlots: 1,
      harvestedUnits: qty,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> harvestAllPlots({
    required String idempotencyKey,
  }) async {
    int plots = 0;
    int units = 0;
    for (int i = 0; i < _plots.length; i++) {
      final FarmPlot p = _plots[i];
      if (p.isReadyAt(simulatedNowUtc)) {
        final String crop = p.cropKey!;
        final int qty = p.expectedYield;
        _inventory[crop] = (_inventory[crop] ?? 0) + qty;
        _plots[i] = p.copyWith(clearCrop: true);
        plots++;
        units += qty;
      }
    }
    return FarmMutationResult(
      success: true,
      harvestedPlots: plots,
      harvestedUnits: units,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> speedupPlot({
    required int plotIndex,
    required String idempotencyKey,
  }) async {
    final int idx = _plots.indexWhere((FarmPlot p) => p.plotIndex == plotIndex);
    _plots[idx] = _plots[idx].copyWith(readyAt: simulatedNowUtc);
    return FarmMutationResult(
      success: true,
      bullionSpent: 1,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> upgradeTrack({
    required String track,
    required String idempotencyKey,
  }) async {
    final int curr = switch (track) {
      'land' => _farm.landLevel,
      'irrigation' => _farm.irrigationLevel,
      'fertilizer' => _farm.fertilizerLevel,
      _ => _farm.siloLevel,
    };
    final int cost = FarmCalculator.trackUpgradeCost(track, curr);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    _farm = _farm.copyWith(
      landLevel: track == 'land' ? curr + 1 : null,
      irrigationLevel: track == 'irrigation' ? curr + 1 : null,
      fertilizerLevel: track == 'fertilizer' ? curr + 1 : null,
      siloLevel: track == 'silo' ? curr + 1 : null,
    );
    if (track == 'land') {
      for (int p = (curr * 4) + 1; p <= (curr + 1) * 4; p++) {
        _plots.add(FarmPlot(userId: _profile.id, plotIndex: p));
      }
    }
    return FarmMutationResult(
      success: true,
      cashSpent: cost,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> hireWorker({
    required String idempotencyKey,
  }) async {
    final int cost = FarmCalculator.workerHireCost(_farm.workersCount);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    _farm = _farm.copyWith(workersCount: _farm.workersCount + 1);
    return FarmMutationResult(
      success: true,
      cashSpent: cost,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> buyLivestock({
    required String animalType,
    required String idempotencyKey,
  }) async {
    final int cost = animalType == 'cow'
        ? FarmCalculator.cowCost(_farm.cowsCount)
        : FarmCalculator.henCost(_farm.hensCount);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    _farm = _farm.copyWith(
      cowsCount: animalType == 'cow' ? _farm.cowsCount + 1 : null,
      hensCount: animalType == 'hen' ? _farm.hensCount + 1 : null,
    );
    return FarmMutationResult(
      success: true,
      cashSpent: cost,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> processRecipe({
    required String recipeKey,
    required int batches,
    required String idempotencyKey,
  }) async {
    final FarmRecipeConfig recipe = FarmCatalog.defaultRecipes.firstWhere(
      (FarmRecipeConfig r) => r.recipeKey == recipeKey,
    );
    final int consumed = recipe.inputQty * batches;
    final int produced = recipe.outputQty * batches;
    _inventory[recipe.inputItemKey] =
        (_inventory[recipe.inputItemKey] ?? 0) - consumed;
    _inventory[recipe.recipeKey] =
        (_inventory[recipe.recipeKey] ?? 0) + produced;
    return FarmMutationResult(
      success: true,
      consumedQty: consumed,
      producedQty: produced,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> deliverContract({
    required String contractId,
    required String idempotencyKey,
  }) async {
    final int idx =
        _contracts.indexWhere((FarmContract c) => c.id == contractId);
    final FarmContract contract = _contracts[idx];
    for (final FarmContractItem item in contract.items) {
      _inventory[item.itemKey] = (_inventory[item.itemKey] ?? 0) - item.qty;
    }
    _profile = _profile.copyWith(
      cash: _profile.cash + contract.rewardCash,
      powerScore: _profile.powerScore + contract.reputationReward,
    );
    _farm = _farm.copyWith(
      reputation: _farm.reputation + contract.reputationReward,
      contractsCompleted: _farm.contractsCompleted + 1,
      dailySalesCash: _farm.dailySalesCash + contract.rewardCash,
      dailySalesDate: FarmCalculator.cairoDateForUtc(simulatedNowUtc),
    );
    _contracts[idx] = FarmContract(
      id: '${contract.id}-next',
      userId: _profile.id,
      slotIndex: contract.slotIndex,
      clientKey: 'hotels',
      items: const <FarmContractItem>[
        FarmContractItem(itemKey: 'milk', qty: 4),
      ],
      bonusMultiplier: 1.15,
      rewardCash: 161,
      reputationReward: 20,
      isSaffronGuaranteed: contract.isSaffronGuaranteed,
      createdAt: simulatedNowUtc,
    );
    return FarmMutationResult(
      success: true,
      collectedCash: contract.rewardCash,
      reputationGained: contract.reputationReward,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<FarmMutationResult> liquidateItem({
    required String itemKey,
    required int quantity,
    required String idempotencyKey,
  }) async {
    final int unitPrice = FarmCalculator.itemBaseSellCash(itemKey);
    final int revenue = unitPrice * quantity;
    _inventory[itemKey] = (_inventory[itemKey] ?? 0) - quantity;
    _profile = _profile.copyWith(cash: _profile.cash + revenue);
    return FarmMutationResult(
      success: true,
      consumedQty: quantity,
      collectedCash: revenue,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Stream<void> watchFarmChanges(String userId) => const Stream<void>.empty();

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
        hqLevel: 10,
        cash: 100000,
        bullion: 50,
        powerScore: 5000,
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
  Future<String> getOrCreateDeviceId() async => 'dev-farm-test';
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

class _MinimalHqRepo implements HqRepository {
  _MinimalHqRepo(this.profile);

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
          level: 10,
        ),
        PlayerBuilding(
          id: 'b-farm',
          userId: 'player-1',
          buildingKey: 'farm',
          level: 2,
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

Widget _wrapFarmScreen({
  required _FakeFarmRepository repo,
  required PlayerProfile profile,
  required ServerTimeSync timeSync,
}) {
  return ProviderScope(
    overrides: <Override>[
      farmRepositoryProvider.overrideWithValue(repo),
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
      home: const FarmHubScreen(),
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase A — Agro Farm Tycoon Calculations', () {
    test('matches Ras ALmal guide irrigation, fertilizer, compost, silo & recipe numbers', () {
      // Irrigation Lv4 (-55%): Wheat 60s->27s, Tomato 180s->81s, Saffron 10800s->4860s (81m)
      expect(FarmCalculator.effectiveGrowSeconds(60, 4), 27);
      expect(FarmCalculator.effectiveGrowSeconds(180, 4), 81);
      expect(FarmCalculator.effectiveGrowSeconds(10800, 4), 4860);

      // Fertilizer Lv4 (+35%): 10->14, 12->16
      expect(FarmCalculator.effectiveYield(10, 4), 14);
      expect(FarmCalculator.effectiveYield(12, 4), 16);

      // Organic compost (-35% remaining time, min 30s floor)
      expect(FarmCalculator.compostBoostRemainingSeconds(100), 65);
      expect(FarmCalculator.compostBoostRemainingSeconds(40), 30);

      // Silo & Plot capacities across levels 1..4
      expect(FarmCalculator.plotCountForLevel(1), 4);
      expect(FarmCalculator.plotCountForLevel(4), 16);
      expect(FarmCalculator.siloCapacityForLevel(1), 500);
      expect(FarmCalculator.siloCapacityForLevel(2), 1500);
      expect(FarmCalculator.siloCapacityForLevel(3), 4000);
      expect(FarmCalculator.siloCapacityForLevel(4), 10000);

      // Compost pit generation per cow count (1-3 every 4m)
      expect(FarmCalculator.compostPerTickForCows(0), 0);
      expect(FarmCalculator.compostPerTickForCows(2), 1);
      expect(FarmCalculator.compostPerTickForCows(4), 2);
      expect(FarmCalculator.compostPerTickForCows(8), 3);

      // Recipe value-added percentages (+16.7% to +18.5%)
      for (final FarmRecipeConfig r in FarmCatalog.defaultRecipes) {
        final double pct = FarmCalculator.recipeValueAddedPct(recipe: r);
        expect(pct, greaterThanOrEqualTo(16.5));
        expect(pct, lessThanOrEqualTo(19.0));
      }
    });
  });

  group('Phase A — FarmHubScreen Widget Flows', () {
    testWidgets(
      'activates farm license, plants all plots, applies compost boost, harvests, crafts in workshop, and delivers B2B contract',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة النيل الزراعية',
          hqLevel: 12,
          cash: 500000,
          bullion: 20,
          powerScore: 5000,
        );
        final _FakeFarmRepository repo = _FakeFarmRepository(
          initialProfile: profile,
          initialLicenseActive: false,
          initialCompost: 5,
        );
        final ServerTimeSync timeSync = ServerTimeSync(
          clock: () => repo.simulatedNowUtc,
        );
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);

        await tester.pumpWidget(
          _wrapFarmScreen(repo: repo, profile: profile, timeSync: timeSync),
        );
        await tester.pumpAndSettle();

        // 1. Activate License
        expect(
          find.byKey(const Key('activate_farm_license_button')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('activate_farm_license_button')));
        await tester.pumpAndSettle();

        expect(repo._farm.licenseActive, isTrue);
        expect(repo._plots.length, 4);
        expect(repo._contracts.length, 50);

        // 2. Plant all 4 plots with Wheat
        await tester.tap(find.byKey(const Key('farm_plant_all_button')));
        await tester.pumpAndSettle();
        expect(
          repo._plots.every((FarmPlot p) => p.cropKey == 'wheat'),
          isTrue,
        );

        // 3. Apply Organic Compost (-35% remaining time: 60s -> 39s)
        await tester.tap(find.byKey(const Key('farm_apply_compost_button')));
        await tester.pumpAndSettle();
        expect(repo._farm.compostCount, 0);
        expect(
          repo._plots.first.readyAt!
              .difference(repo.simulatedNowUtc)
              .inSeconds,
          39,
        );

        // 4. Advance server time and Harvest All
        repo.simulatedNowUtc =
            repo.simulatedNowUtc.add(const Duration(seconds: 40));
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.byKey(const Key('farm_harvest_all_button')));
        await tester.pumpAndSettle();

        expect(repo._inventory['wheat'], 40);

        // 5. Switch to Workshop Tab and convert 5 wheat -> 1 bakery_basket
        await tester.ensureVisible(find.byKey(const Key('farm_tab_2')));
        await tester.tap(find.byKey(const Key('farm_tab_2')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('recipe_convert_1_bakery_basket')),
        );
        await tester.tap(find.byKey(const Key('recipe_convert_1_bakery_basket')));
        await tester.pumpAndSettle();

        expect(repo._inventory['wheat'], 35);
        expect(repo._inventory['bakery_basket'], 1);

        // 6. Switch to B2B Contracts Tab and deliver Contract #4
        await tester.ensureVisible(find.byKey(const Key('farm_tab_3')));
        await tester.tap(find.byKey(const Key('farm_tab_3')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('deliver_contract_4')),
        );
        await tester.tap(find.byKey(const Key('deliver_contract_4')));
        await tester.pumpAndSettle();

        expect(repo._farm.contractsCompleted, 1);
        expect(repo._farm.reputation, 15);
        expect(repo._contracts.length, 50);
      },
    );

    testWidgets(
      'upgrades farm track, hires auto-harvest worker, and buys Holstein cow',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة النيل الزراعية',
          hqLevel: 12,
          cash: 500000,
          bullion: 20,
          powerScore: 5000,
        );
        final _FakeFarmRepository repo = _FakeFarmRepository(
          initialProfile: profile,
          initialLicenseActive: true,
        );
        final ServerTimeSync timeSync = ServerTimeSync(
          clock: () => repo.simulatedNowUtc,
        );
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);

        await tester.pumpWidget(
          _wrapFarmScreen(repo: repo, profile: profile, timeSync: timeSync),
        );
        await tester.pumpAndSettle();

        // Upgrades Tab -> Land Expansion Lv1->Lv2 + Hire Worker
        await tester.ensureVisible(find.byKey(const Key('farm_tab_4')));
        await tester.tap(find.byKey(const Key('farm_tab_4')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('upgrade_track_land')));
        await tester.tap(find.byKey(const Key('upgrade_track_land')));
        await tester.pumpAndSettle();
        expect(repo._farm.landLevel, 2);
        expect(repo._plots.length, 8);

        await tester.ensureVisible(
          find.byKey(const Key('hire_farm_worker_button')),
        );
        await tester.tap(find.byKey(const Key('hire_farm_worker_button')));
        await tester.pumpAndSettle();
        expect(repo._farm.workersCount, 1);

        // Livestock Tab -> Buy Holstein Cow
        await tester.ensureVisible(find.byKey(const Key('farm_tab_1')));
        await tester.tap(find.byKey(const Key('farm_tab_1')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('farm_buy_cow_button')),
        );
        await tester.tap(find.byKey(const Key('farm_buy_cow_button')));
        await tester.pumpAndSettle();
        expect(repo._farm.cowsCount, 1);
      },
    );
  });

  group('Phase A — BuildingUpgradeSheet Integration', () {
    testWidgets(
      'shows open_farm_hub_button on farm building and hides legacy MegaHub tab',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة النيل',
          hqLevel: 10,
          cash: 100000,
          bullion: 10,
          powerScore: 5000,
        );
        final _MinimalHqRepo hqRepo = _MinimalHqRepo(profile);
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
                body: BuildingUpgradeSheet(buildingKey: 'farm'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('open_farm_hub_button')), findsOneWidget);
        expect(find.byKey(const Key('building_tab_upgrade')), findsOneWidget);
        expect(find.byKey(const Key('building_tab_operations')), findsOneWidget);
        expect(find.byKey(const Key('building_tab_mega_hub')), findsNothing);
      },
    );
  });
}
