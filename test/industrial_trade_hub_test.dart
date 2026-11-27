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
import 'package:kom/features/hq/domain/industrial_supply.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/trade/data/trade_repository.dart';
import 'package:kom/features/trade/domain/trade_models.dart';
import 'package:kom/features/trade/presentation/trade_hub_screen.dart';

class _FakeTradeRepository implements TradeRepository {
  _FakeTradeRepository({
    required PlayerProfile initialProfile,
    bool initialLicenseActive = false,
    double initialFoodUnits = 0.0,
  })  : _profile = initialProfile,
        _company = PlayerTradeCompany(
          userId: initialProfile.id,
          licenseActive: initialLicenseActive,
          warehouseCapacity: 10,
        ) {
    if (initialLicenseActive) {
      _sectors['food_factory'] = PlayerTradeSector(
        userId: _profile.id,
        sectorKey: 'food_factory',
        unitsStored: initialFoodUnits,
      );
    }
  }

  PlayerProfile _profile;
  PlayerTradeCompany _company;
  final Map<String, PlayerTradeSector> _sectors = <String, PlayerTradeSector>{};
  final Map<String, int> _warehouse = <String, int>{};
  final Map<String, TradeDailyGoodUsage> _dailyUsage =
      <String, TradeDailyGoodUsage>{};
  final List<TradeShipment> _shipments = <TradeShipment>[];
  DateTime simulatedNowUtc = DateTime.utc(2026, 11, 24, 14, 0, 0);
  int _seq = 1;

  @override
  Future<TradeSnapshot> fetchTradeSnapshot({
    required String userId,
    required DateTime serverNowUtc,
    PlayerProfile? fallbackProfile,
  }) async {
    return TradeSnapshot(
      profile: _profile,
      economyGlobalConfig: EconomyGlobalConfig.defaults,
      globalConfig: TradeGlobalConfig.defaults,
      sectorsConfig: TradeCatalog.defaultSectors,
      goodsConfig: TradeCatalog.defaultGoods,
      buyersConfig: TradeCatalog.defaultBuyers,
      company: _company,
      sectors: Map<String, PlayerTradeSector>.from(_sectors),
      warehouse: Map<String, int>.from(_warehouse),
      dailyUsage: Map<String, TradeDailyGoodUsage>.from(_dailyUsage),
      shipments: _shipments.where((TradeShipment s) => !s.claimed).toList(),
    );
  }

  @override
  Future<TradeMutationResult> activateTradeHub({
    required String idempotencyKey,
  }) async {
    _profile = _profile.copyWith(cash: _profile.cash - 15000);
    _company = _company.copyWith(
      licenseActive: true,
      licenseActivatedAt: simulatedNowUtc,
      dailyUsageDate: TradeCalculator.cairoDateForUtc(simulatedNowUtc),
    );
    _sectors['food_factory'] = PlayerTradeSector(
      userId: _profile.id,
      sectorKey: 'food_factory',
      unitsStored: 40.0,
      lastSyncAt: simulatedNowUtc,
    );
    return TradeMutationResult(
      success: true,
      cashSpent: 15000,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> syncTradeHub() async {
    return TradeMutationResult(
      success: true,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> upgradeSectorLine({
    required String sectorKey,
    required int lineIndex,
    required String idempotencyKey,
  }) async {
    final TradeSectorConfig cfg = TradeCatalog.defaultSectors.firstWhere(
      (TradeSectorConfig c) => c.sectorKey == sectorKey,
    );
    final PlayerTradeSector s = _sectors[sectorKey]!;
    final int curr = s.lineLevel(lineIndex);
    final int cost = TradeCalculator.sectorLineUpgradeCost(cfg, curr);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    _sectors[sectorKey] = s.copyWith(
      stage1Level: lineIndex == 1 ? curr + 1 : null,
      stage2Level: lineIndex == 2 ? curr + 1 : null,
      stage3Level: lineIndex == 3 ? curr + 1 : null,
      logisticsLevel: lineIndex == 4 ? curr + 1 : null,
    );
    return TradeMutationResult(
      success: true,
      cashSpent: cost,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> sellIndustrialUnits({
    required String sectorKey,
    required int quantity,
    required String idempotencyKey,
  }) async {
    final TradeSectorConfig cfg = TradeCatalog.defaultSectors.firstWhere(
      (TradeSectorConfig c) => c.sectorKey == sectorKey,
    );
    final PlayerTradeSector s = _sectors[sectorKey]!;
    final int payout = TradeCalculator.factoryInstantSellPayout(cfg, quantity);
    _sectors[sectorKey] = s.copyWith(unitsStored: s.unitsStored - quantity);
    _profile = _profile.copyWith(cash: _profile.cash + payout);
    return TradeMutationResult(
      success: true,
      unitsSold: quantity,
      collectedCash: payout,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> convertToContainers({
    required String sectorKey,
    required int containers,
    required String idempotencyKey,
  }) async {
    final TradeSectorConfig cfg = TradeCatalog.defaultSectors.firstWhere(
      (TradeSectorConfig c) => c.sectorKey == sectorKey,
    );
    final PlayerTradeSector s = _sectors[sectorKey]!;
    final int consumedUnits = containers * cfg.unitsPerContainer;
    _sectors[sectorKey] =
        s.copyWith(unitsStored: s.unitsStored - consumedUnits);
    _warehouse[cfg.outputGoodKey] =
        (_warehouse[cfg.outputGoodKey] ?? 0) + containers;
    return TradeMutationResult(
      success: true,
      containersAdded: containers,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> expandWarehouse({
    required String idempotencyKey,
  }) async {
    final int cost =
        TradeCalculator.warehouseExpandCost(_company.warehouseCapacity);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    _company = _company.copyWith(
      warehouseCapacity: _company.warehouseCapacity + 10,
    );
    return TradeMutationResult(
      success: true,
      cashSpent: cost,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> startImport({
    required String goodKey,
    required int containers,
    required String idempotencyKey,
  }) async {
    final TradeGoodConfig good = TradeCatalog.defaultGoods.firstWhere(
      (TradeGoodConfig g) => g.goodKey == goodKey,
    );
    final int cost = TradeCalculator.importTotalCostCash(good, containers);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    _company = _company.copyWith(
      dailyContainersUsed: _company.dailyContainersUsed + containers,
      dailyUsageDate: TradeCalculator.cairoDateForUtc(simulatedNowUtc),
    );
    final TradeDailyGoodUsage prev =
        _dailyUsage[goodKey] ?? TradeDailyGoodUsage(goodKey: goodKey);
    _dailyUsage[goodKey] = TradeDailyGoodUsage(
      goodKey: goodKey,
      importedContainers: prev.importedContainers + containers,
      exportShipmentsCount: prev.exportShipmentsCount,
    );
    _shipments.add(
      TradeShipment(
        id: 'ship-${_seq++}',
        userId: _profile.id,
        direction: 'import',
        goodKey: goodKey,
        containers: containers,
        costCash: cost,
        startedAt: simulatedNowUtc,
        arrivesAt: simulatedNowUtc.add(Duration(seconds: good.voyageSecs)),
      ),
    );
    return TradeMutationResult(
      success: true,
      cashSpent: cost,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> startExport({
    required String goodKey,
    required String buyerKey,
    required int containers,
    required String idempotencyKey,
  }) async {
    final bool buyerBusy = _shipments.any(
      (TradeShipment s) =>
          !s.claimed && s.isExport && s.buyerKey == buyerKey,
    );
    if (buyerBusy) {
      throw const TradeActionException(
        message: 'لديك شحنة تصدير نشطة بالفعل مع هذا المشتري الدولي (حد 1 لكل مشتري).',
      );
    }
    final TradeGoodConfig good = TradeCatalog.defaultGoods.firstWhere(
      (TradeGoodConfig g) => g.goodKey == goodKey,
    );
    final TradeBuyerConfig buyer = TradeCatalog.defaultBuyers.firstWhere(
      (TradeBuyerConfig b) => b.buyerKey == buyerKey,
    );
    final int todayCount =
        _dailyUsage[goodKey]?.exportShipmentsCount ?? 0;
    final TradeExportQuote quote = TradeCalculator.computeExportQuote(
      good: good,
      buyer: buyer,
      containers: containers,
      exportShipmentsToday: todayCount,
    );
    _warehouse[goodKey] = (_warehouse[goodKey] ?? 0) - containers;
    _company = _company.copyWith(
      dailyContainersUsed: _company.dailyContainersUsed + containers,
      dailyUsageDate: TradeCalculator.cairoDateForUtc(simulatedNowUtc),
    );
    final TradeDailyGoodUsage prev =
        _dailyUsage[goodKey] ?? TradeDailyGoodUsage(goodKey: goodKey);
    _dailyUsage[goodKey] = TradeDailyGoodUsage(
      goodKey: goodKey,
      importedContainers: prev.importedContainers,
      exportShipmentsCount: prev.exportShipmentsCount + 1,
    );
    _shipments.add(
      TradeShipment(
        id: 'ship-${_seq++}',
        userId: _profile.id,
        direction: 'export',
        goodKey: goodKey,
        buyerKey: buyerKey,
        containers: containers,
        payoutCash: quote.netPayoutCash,
        buyerMultiplier: quote.buyerMultiplier,
        saturationPenaltyPct: quote.saturationPenaltyPct,
        startedAt: simulatedNowUtc,
        arrivesAt: simulatedNowUtc.add(Duration(seconds: good.voyageSecs)),
      ),
    );
    return TradeMutationResult(
      success: true,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> speedupShipment({
    required String shipmentId,
    required String idempotencyKey,
  }) async {
    final int idx =
        _shipments.indexWhere((TradeShipment s) => s.id == shipmentId);
    _shipments[idx] = _shipments[idx].copyWith(arrivesAt: simulatedNowUtc);
    return TradeMutationResult(
      success: true,
      bullionSpent: 1,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<TradeMutationResult> claimShipment({
    required String shipmentId,
    required String idempotencyKey,
  }) async {
    final int idx =
        _shipments.indexWhere((TradeShipment s) => s.id == shipmentId);
    final TradeShipment ship = _shipments[idx];
    _shipments[idx] = ship.copyWith(claimed: true);
    if (ship.isImport) {
      _warehouse[ship.goodKey] =
          (_warehouse[ship.goodKey] ?? 0) + ship.containers;
      return TradeMutationResult(
        success: true,
        containersAdded: ship.containers,
        serverNowUtc: simulatedNowUtc,
      );
    }
    _profile = _profile.copyWith(cash: _profile.cash + ship.payoutCash);
    _company = _company.copyWith(
      shipmentsCompleted: _company.shipmentsCompleted + 1,
      totalTradeRevenueCash: _company.totalTradeRevenueCash + ship.payoutCash,
      tradeReputation: _company.tradeReputation + (ship.containers * 15),
    );
    return TradeMutationResult(
      success: true,
      collectedCash: ship.payoutCash,
      reputationGained: ship.containers * 15,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Stream<void> watchTradeChanges(String userId) => const Stream<void>.empty();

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
        hqLevel: 20,
        cash: 1000000,
        bullion: 50,
        powerScore: 10000,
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
  Future<String> getOrCreateDeviceId() async => 'dev-trade-test';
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

class _MinimalTradeHqRepo implements HqRepository {
  _MinimalTradeHqRepo(this.profile);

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
          level: 20,
        ),
        PlayerBuilding(
          id: 'b-ie',
          userId: 'player-1',
          buildingKey: 'import_export',
          level: 1,
        ),
        PlayerBuilding(
          id: 'b-food',
          userId: 'player-1',
          buildingKey: 'food_factory',
          level: 1,
        ),
      ],
      industrialConfigs: <String, IndustrialSectorConfig>{
        for (final IndustrialSectorConfig cfg in IndustrialSectorCatalog.defaults)
          cfg.buildingKey: cfg,
      },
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

Widget _wrapTradeScreen({
  required _FakeTradeRepository repo,
  required PlayerProfile profile,
  required ServerTimeSync timeSync,
}) {
  return ProviderScope(
    overrides: <Override>[
      tradeRepositoryProvider.overrideWithValue(repo),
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
      home: const TradeHubScreen(),
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase B — Industrial Bottleneck & Global Trade Calculations', () {
    test('enforces Bottleneck Law, 65% floor, Logistics bonus, -15% factory sell, buyer bonuses & saturation', () {
      // Bottleneck efficiency: balanced=100%, 3-level gap=85%, large gap=65% floor
      expect(TradeCalculator.bottleneckEfficiencyPct(5, 5, 5), 100);
      expect(TradeCalculator.bottleneckEfficiencyPct(4, 1, 2), 85);
      expect(TradeCalculator.bottleneckEfficiencyPct(15, 2, 10), 65);

      // Logistics cap (+100/Lv over 600 base) & rate (+15%/Lv speed)
      expect(TradeCalculator.sectorStorageCap(1), 600);
      expect(TradeCalculator.sectorStorageCap(5), 1000);
      final TradeSectorConfig food = TradeCatalog.defaultSectors.first;
      final double lv1Rate = TradeCalculator.sectorHourlyRate(
        food,
        const PlayerTradeSector(userId: 'p1', sectorKey: 'food_factory'),
      );
      expect(lv1Rate, closeTo(12.0, 0.01));

      // Instant Factory Sell deducts 15%
      expect(TradeCalculator.factoryInstantSellPayout(food, 10), 7225);

      // Warehouse expansion costs (10->20->30->40->50)
      expect(TradeCalculator.warehouseExpandCost(10), 25000);
      expect(TradeCalculator.warehouseExpandCost(50), 0);

      // Import cost includes +5% customs
      final TradeGoodConfig fashion = TradeCatalog.defaultGoods.first;
      expect(TradeCalculator.importTotalCostCash(fashion, 2), 16800);

      // Market saturation: 0..2 -> 0%, 3..5 -> 5%, 15+ -> 25% cap
      expect(TradeCalculator.marketSaturationPenaltyPct(2), 0);
      expect(TradeCalculator.marketSaturationPenaltyPct(3), 5);
      expect(TradeCalculator.marketSaturationPenaltyPct(18), 25);

      // Buyer Match vs Unrequested Penalty (-15%) + Customs (5%)
      final TradeGoodConfig espresso = TradeCatalog.defaultGoods[1];
      final TradeBuyerConfig dubai = TradeCatalog.defaultBuyers.first;
      final TradeBuyerConfig zurich = TradeCatalog.defaultBuyers.last;
      final TradeExportQuote matchQuote = TradeCalculator.computeExportQuote(
        good: espresso,
        buyer: dubai,
        containers: 1,
        exportShipmentsToday: 0,
      );
      final TradeExportQuote mismatchQuote = TradeCalculator.computeExportQuote(
        good: espresso,
        buyer: zurich,
        containers: 1,
        exportShipmentsToday: 0,
      );
      expect(matchQuote.isRequestedMatch, isTrue);
      expect(mismatchQuote.isRequestedMatch, isFalse);
      expect(matchQuote.netPayoutCash, greaterThan(mismatchQuote.netPayoutCash));
    });
  });

  group('Phase B — TradeHubScreen Widget Flows', () {
    testWidgets(
      'activates trade license, upgrades line, packs container 0% fee, imports, exports to matching buyer, and expands warehouse',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة النيل الصناعية',
          hqLevel: 20,
          cash: 2000000,
          bullion: 30,
          powerScore: 10000,
        );
        final _FakeTradeRepository repo = _FakeTradeRepository(
          initialProfile: profile,
          initialLicenseActive: false,
        );
        final ServerTimeSync timeSync = ServerTimeSync(
          clock: () => repo.simulatedNowUtc,
        );
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);

        await tester.pumpWidget(
          _wrapTradeScreen(repo: repo, profile: profile, timeSync: timeSync),
        );
        await tester.pumpAndSettle();

        // 1. Activate Trade Hub License (starts food_factory with 40 units)
        await tester.tap(find.byKey(const Key('activate_trade_hub_button')));
        await tester.pumpAndSettle();
        expect(repo._company.licenseActive, isTrue);

        // 2. Pack 20 units into 1 container of colombian_espresso FREE (0% fee)
        await tester.ensureVisible(
          find.byKey(const Key('convert_container_food_factory')),
        );
        await tester.tap(
          find.byKey(const Key('convert_container_food_factory')),
        );
        await tester.pumpAndSettle();
        expect(repo._warehouse['colombian_espresso'], 1);

        // 3. Upgrade line 1 of food_factory
        await tester.ensureVisible(
          find.byKey(const Key('upgrade_line_food_factory_1')),
        );
        await tester.tap(
          find.byKey(const Key('upgrade_line_food_factory_1')),
        );
        await tester.pumpAndSettle();
        expect(repo._sectors['food_factory']!.stage1Level, 2);

        // 4. Switch to Import Tab & import luxury_fashion x1
        await tester.ensureVisible(find.byKey(const Key('trade_tab_1')));
        await tester.tap(find.byKey(const Key('trade_tab_1')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('import_good_luxury_fashion')),
        );
        await tester.tap(find.byKey(const Key('import_good_luxury_fashion')));
        await tester.pumpAndSettle();
        expect(repo._shipments.length, 1);

        // 5. Switch to Export Tab & export colombian_espresso x1 to Dubai Retail
        await tester.ensureVisible(find.byKey(const Key('trade_tab_2')));
        await tester.tap(find.byKey(const Key('trade_tab_2')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('export_to_dubai_retail')),
        );
        await tester.tap(find.byKey(const Key('export_to_dubai_retail')));
        await tester.pumpAndSettle();
        expect(repo._shipments.length, 2);

        // 6. Switch to Fleet & Warehouse Tab: expand warehouse 10 -> 20 & claim arrived shipment
        await tester.ensureVisible(find.byKey(const Key('trade_tab_3')));
        await tester.tap(find.byKey(const Key('trade_tab_3')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('expand_trade_warehouse_button')),
        );
        await tester.tap(find.byKey(const Key('expand_trade_warehouse_button')));
        await tester.pumpAndSettle();
        expect(repo._company.warehouseCapacity, 20);

        repo.simulatedNowUtc =
            repo.simulatedNowUtc.add(const Duration(hours: 2));
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);
        await tester.pump(const Duration(seconds: 1));

        await tester.ensureVisible(
          find.byKey(const Key('claim_shipment_ship-2')),
        );
        await tester.tap(find.byKey(const Key('claim_shipment_ship-2')));
        await tester.pumpAndSettle();
        expect(repo._company.shipmentsCompleted, 1);
      },
    );
  });

  group('Phase B — BuildingUpgradeSheet Integration', () {
    testWidgets(
      'shows open_trade_hub_button on import_export and food_factory while keeping legacy industrial tab',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة النيل',
          hqLevel: 20,
          cash: 500000,
          bullion: 20,
          powerScore: 10000,
        );
        final _MinimalTradeHqRepo hqRepo = _MinimalTradeHqRepo(profile);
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
                body: BuildingUpgradeSheet(buildingKey: 'food_factory'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('open_trade_hub_button')), findsOneWidget);
        expect(find.byKey(const Key('building_tab_industrial')), findsOneWidget);
      },
    );
  });
}
