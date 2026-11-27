import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/battle_reports_tab.dart';
import 'package:kom/features/combat/presentation/widgets/defense_fortress_tab.dart';
import 'package:kom/features/combat/presentation/widgets/unit_training_tab.dart';
import 'package:kom/features/gear/application/gear_controller.dart'
    show activeGearBonusesProvider;
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/data/resource_economy_repository.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/resource_vault_exchange_sheet.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:kom/features/research/data/science_repository.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:kom/features/research/presentation/widgets/science_node_detail_sheet.dart';

class _TestHqRepo implements HqRepository {
  _TestHqRepo(this.profile, this.buildings);

  PlayerProfile profile;
  List<PlayerBuilding> buildings;

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(profile: profile, buildings: buildings);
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
  }) async {
    return UpgradeRpcResult(
      success: true,
      collectedCash: 500,
      collectedFood: 350,
      collectedIron: 200,
      collectedOil: 90,
      buildingsCollectedCount: 4,
      updatedSnapshot: await refreshCity(userId),
    );
  }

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

class _TestExchangeRepo implements ResourceEconomyRepository {
  Completer<PlayerProfile?>? pendingExchange;
  String? lastDirection;
  GameResourceType? lastResourceType;
  int? lastAmount;
  String? lastIdempotencyKey;

  @override
  Future<PlayerProfile?> exchangeResource({
    required String direction,
    required GameResourceType resourceType,
    required int amount,
    required String idempotencyKey,
  }) async {
    lastDirection = direction;
    lastResourceType = resourceType;
    lastAmount = amount;
    lastIdempotencyKey = idempotencyKey;
    final Completer<PlayerProfile?>? gate = pendingExchange;
    if (gate != null) {
      return gate.future;
    }
    return null;
  }
}

class _TestScienceRepo implements ScienceRepository {
  _TestScienceRepo(this.snapshot);

  ScienceHubSnapshot snapshot;

  @override
  Future<ScienceHubSnapshot> syncScienceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
    int fallbackCenterLevel = 1,
  }) async =>
      snapshot;

  @override
  Future<ScienceHubSnapshot> startResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      snapshot;

  @override
  Future<ScienceHubSnapshot> speedupResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      snapshot;

  @override
  Future<ScienceHubSnapshot> cancelResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      snapshot;
}

class _FixedScienceController extends ScienceController {
  _FixedScienceController(this._initial);

  final ScienceState _initial;

  @override
  ScienceState build() => _initial;
}

Widget _wrapTestApp({
  required Widget child,
  List<Override> overrides = const <Override>[],
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      locale: AppConstants.arabicLocale,
      supportedLocales: AppConstants.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Step 5.14 — Multi-Resource Formulas & Operating Catalog', () {
    test('buildingUpgradeCost enforces HQ/level gates and category weights', () {
      final ResourceBundle hq1Cost = ResourceEconomyCatalog.buildingUpgradeCost(
        buildingKey: 'kiosk',
        targetLevel: 2,
        baseCashCost: 1000,
      );
      expect(hq1Cost.cash, 1000);
      expect(hq1Cost.food, 400);
      expect(hq1Cost.iron, 0);
      expect(hq1Cost.oil, 0);

      final ResourceBundle hq3Cost = ResourceEconomyCatalog.buildingUpgradeCost(
        buildingKey: 'iron_foundry',
        targetLevel: 2,
        baseCashCost: 2000,
      );
      expect(hq3Cost.cash, 2000);
      expect(hq3Cost.food, 600);
      expect(hq3Cost.iron, 900);
      expect(hq3Cost.oil, 0);

      final ResourceBundle hq6Cost = ResourceEconomyCatalog.buildingUpgradeCost(
        buildingKey: 'oil_extractor',
        targetLevel: 2,
        baseCashCost: 5000,
      );
      expect(hq6Cost.cash, 5000);
      expect(hq6Cost.food, 1400);
      expect(hq6Cost.iron, 1750);
      expect(hq6Cost.oil, 1400);
    });

    test('safeCaps, defense structures, traps, science & tile gather formulas match SQL', () {
      expect(
        ResourceEconomyCatalog.safeCapsForStorageLevel(0),
        const ResourceBundle(cash: 15000, food: 15000, iron: 7500, oil: 3500),
      );
      expect(
        ResourceEconomyCatalog.safeCapsForStorageLevel(5),
        const ResourceBundle(
          cash: 125000,
          food: 125000,
          iron: 62500,
          oil: 31000,
        ),
      );

      expect(
        ResourceEconomyCatalog.defenseStructureCost(nextLevel: 2, cashCost: 1000),
        const ResourceBundle(cash: 1000, food: 250, iron: 0, oil: 0),
      );
      expect(
        ResourceEconomyCatalog.defenseStructureCost(nextLevel: 3, cashCost: 1000),
        const ResourceBundle(cash: 1000, food: 250, iron: 450, oil: 0),
      );
      expect(
        ResourceEconomyCatalog.defenseStructureCost(nextLevel: 6, cashCost: 1000),
        const ResourceBundle(cash: 1000, food: 250, iron: 450, oil: 180),
      );
      expect(
        TrapType.unitCostBundle,
        const ResourceBundle(cash: 75, food: 25, iron: 25, oil: 0),
      );

      expect(
        ResourceEconomyCatalog.scienceResearchCost(
          branch: ScienceBranch.military,
          cashCost: 10000,
          requiredCenterLevel: 1,
          currentLevel: 0,
        ),
        const ResourceBundle(cash: 10000, food: 4500, iron: 3500, oil: 0),
      );
      expect(
        ResourceEconomyCatalog.scienceResearchCost(
          branch: ScienceBranch.economy,
          cashCost: 10000,
          requiredCenterLevel: 6,
          currentLevel: 0,
        ),
        const ResourceBundle(cash: 10000, food: 2000, iron: 3000, oil: 2200),
      );
      expect(
        ResourceEconomyCatalog.scienceResearchCost(
          branch: ScienceBranch.defense,
          cashCost: 10000,
          requiredCenterLevel: 6,
          currentLevel: 0,
        ),
        const ResourceBundle(cash: 10000, food: 2500, iron: 4500, oil: 1800),
      );
      expect(
        ResourceEconomyCatalog.scienceResearchCost(
          branch: ScienceBranch.artOfWar,
          cashCost: 10000,
          requiredCenterLevel: 6,
          currentLevel: 0,
        ),
        const ResourceBundle(cash: 10000, food: 3500, iron: 3500, oil: 2500),
      );

      expect(
        ResourceEconomyCatalog.tileGatherResource(WorldTileType.farmland),
        GameResourceType.food,
      );
      expect(
        ResourceEconomyCatalog.tileGatherResource(WorldTileType.mineralMine),
        GameResourceType.iron,
      );
      expect(
        ResourceEconomyCatalog.tileGatherResource(WorldTileType.oilWell),
        GameResourceType.oil,
      );
      expect(
        ResourceEconomyCatalog.tileGatherResource(WorldTileType.powerPlant),
        GameResourceType.cash,
      );

      expect(GameResourceType.food.buyCashCost(1000), 1150);
      expect(GameResourceType.food.sellCashProceeds(1000), 850);
      expect(GameResourceType.oil.buyCashCost(100), 460);
      expect(GameResourceType.oil.sellCashProceeds(100), 340);

      const ResourceBundle sample = ResourceBundle(
        cash: 10000,
        food: 4500,
        iron: 3500,
        oil: 2000,
      );
      expect(
        sample.halfRefund(),
        const ResourceBundle(cash: 5000, food: 2250, iron: 1750, oil: 1000),
      );
      expect(
        sample.withReductionBps(1000),
        const ResourceBundle(cash: 9000, food: 4050, iron: 3150, oil: 1800),
      );
    });

    test('OperatingEconomyCalculator accrues passive resource buildings without cash restock', () {
      final DateTime nowUtc = DateTime.utc(2026, 11, 24, 12, 0, 0);
      final Map<String, BuildingEconomyConfig> configs =
          OperatingEconomyCatalog.defaultsByKey;

      final List<PlayerBuilding> buildings = <PlayerBuilding>[
        PlayerBuilding(
          id: 'b-silo',
          userId: 'p1',
          buildingKey: 'grain_silo',
          level: 1,
          supplySecondsRemaining: 0,
          lastCollectedAt: nowUtc.subtract(const Duration(hours: 2)),
        ),
        PlayerBuilding(
          id: 'b-foundry',
          userId: 'p1',
          buildingKey: 'iron_foundry',
          level: 1,
          supplySecondsRemaining: 0,
          lastCollectedAt: nowUtc.subtract(const Duration(hours: 2)),
        ),
        PlayerBuilding(
          id: 'b-oil',
          userId: 'p1',
          buildingKey: 'oil_extractor',
          level: 1,
          supplySecondsRemaining: 0,
          lastCollectedAt: nowUtc.subtract(const Duration(hours: 2)),
        ),
      ];

      final CityOperatingTotals totals =
          OperatingEconomyCalculator.computeCityTotals(
        buildings: buildings,
        configsByKey: configs,
        globalConfig: EconomyGlobalConfig.defaults,
        hrOfficeLevel: 0,
        storageLevel: 0,
        serverNowUtc: nowUtc,
      );

      expect(totals.foodPerHour, greaterThan(0));
      expect(totals.ironPerHour, greaterThan(0));
      expect(totals.oilPerHour, greaterThan(0));
      expect(totals.totalAccruedFood, totals.foodPerHour * 2);
      expect(totals.totalAccruedIron, totals.ironPerHour * 2);
      expect(totals.totalAccruedOil, totals.oilPerHour * 2);
      expect(totals.depletedSupplyBuildingsCount, 0);
      expect(totals.accruedBundle.food, totals.totalAccruedFood);
      expect(totals.accruedBundle.iron, totals.totalAccruedIron);
      expect(totals.accruedBundle.oil, totals.totalAccruedOil);
    });
  });

  group('Step 5.14 — Multi-Resource UI & Enforcement Flows', () {
    testWidgets(
      'ResourceVaultExchangeSheet enforces 15% quotes, UUID v4 idempotency_key, and server-confirmed exchange',
      (WidgetTester tester) async {
        const PlayerProfile beforeProfile = PlayerProfile(
          id: 'p1',
          accountCode: 'KOM-RES1',
          displayName: 'مصفاة الشمال',
          hqLevel: 6,
          cash: 50000,
          food: 8000,
          iron: 4000,
          oil: 1500,
          bullion: 50,
          powerScore: 3000,
        );
        final _TestHqRepo hqRepo = _TestHqRepo(beforeProfile, const <PlayerBuilding>[]);
        final _TestExchangeRepo exchangeRepo = _TestExchangeRepo();
        final Completer<PlayerProfile?> completer = Completer<PlayerProfile?>();
        exchangeRepo.pendingExchange = completer;

        final ServerTimeSync timeSync = ServerTimeSync(
          clock: () => DateTime.utc(2026, 11, 24, 12, 0),
        );
        final HqController controller = HqController(
          repository: hqRepo,
          serverTimeSync: timeSync,
          resourceEconomyRepository: exchangeRepo,
        );
        await controller.initializeCity(userId: 'p1');

        await tester.pumpWidget(
          _wrapTestApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqControllerProvider.overrideWith((Ref _) => controller),
            ],
            child: const ResourceVaultExchangeSheet(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('resource_vault_sheet')), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('exchange_resource_iron')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('exchange_resource_iron')));
        await tester.pumpAndSettle();

        // Buying 1000 iron (base 2x) with 15% spread = 2,300 cash.
        expect(find.textContaining('2,300'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('exchange_submit_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('exchange_submit_button')));
        await tester.pump();

        expect(exchangeRepo.lastDirection, 'buy');
        expect(exchangeRepo.lastResourceType, GameResourceType.iron);
        expect(exchangeRepo.lastAmount, 1000);
        expect(
          exchangeRepo.lastIdempotencyKey,
          matches(
            RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
            ),
          ),
        );
        // Zero optimistic mutation before server response:
        expect(controller.state.profile?.cash, 50000);
        expect(controller.state.profile?.iron, 4000);

        completer.complete(
          beforeProfile.copyWith(cash: 47700, iron: 5000),
        );
        await tester.pumpAndSettle();

        expect(controller.state.profile?.cash, 47700);
        expect(controller.state.profile?.iron, 5000);
      },
    );

    testWidgets(
      'BuildingUpgradeSheet blocks upgrade on non-cash shortfall and links to ResourceVaultExchangeSheet',
      (WidgetTester tester) async {
        const PlayerProfile cashRichNoFood = PlayerProfile(
          id: 'p1',
          accountCode: 'KOM-RES2',
          displayName: 'شركة التحدي',
          hqLevel: 1,
          cash: 50000,
          food: 0,
          iron: 0,
          oil: 0,
          bullion: 20,
          powerScore: 1200,
        );
        final _TestHqRepo hqRepo = _TestHqRepo(
          cashRichNoFood,
          const <PlayerBuilding>[
            PlayerBuilding(
              id: 'b-hq',
              userId: 'p1',
              buildingKey: 'parent_hq',
              level: 1,
            ),
          ],
        );
        final ServerTimeSync timeSync = ServerTimeSync(
          clock: () => DateTime.utc(2026, 11, 24, 12, 0),
        );
        final HqController controller = HqController(
          repository: hqRepo,
          serverTimeSync: timeSync,
        );
        await controller.initializeCity(userId: 'p1');

        await tester.pumpWidget(
          _wrapTestApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqControllerProvider.overrideWith((Ref _) => controller),
              activeGearBonusesProvider.overrideWithValue(
                const GearBonusSummary(),
              ),
            ],
            child: const BuildingUpgradeSheet(buildingKey: 'parent_hq'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('upgrade_resource_cost_strip')), findsOneWidget);
        expect(find.byKey(const Key('upgrade_open_exchange_button')), findsOneWidget);
        final KomPrimaryButton btn = tester.widget<KomPrimaryButton>(
          find.byKey(const Key('confirm_upgrade_button')),
        );
        expect(btn.onPressed, isNull);
      },
    );

    testWidgets(
      'Combat training/defense enforce non-cash resources and BattleReportsTab shows 4-resource intel and loot',
      (WidgetTester tester) async {
        final DateTime nowUtc = DateTime.utc(2026, 11, 24, 12, 0);
        const CombatState combatState = CombatState(
          defense: CityDefenseState(
            userId: 'p1',
            wallLevel: 1,
            wallHp: 2000,
          ),
        );

        await tester.pumpWidget(
          _wrapTestApp(
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  UnitTrainingTab(
                    combatState: combatState,
                    hqLevel: 6,
                    cashBalance: 250000,
                    foodBalance: 0,
                    ironBalance: 0,
                    oilBalance: 0,
                    serverNowUtc: nowUtc,
                    isArabic: true,
                    onTrainUnits: (UnitType _, int _, int _) async => true,
                    onHealUnits: (UnitType _, int _, int _) async => true,
                  ),
                  DefenseFortressTab(
                    combatState: combatState,
                    hqLevel: 6,
                    cashBalance: 250000,
                    foodBalance: 0,
                    ironBalance: 0,
                    oilBalance: 0,
                    bullionBalance: 100,
                    serverNowUtc: nowUtc,
                    isArabic: true,
                    onActivateShield: (int _) async => true,
                    onUpgradeStructure: (DefenseStructureType _) async => true,
                    onBuildTraps: (TrapType _, int _) async => true,
                    onVaultTransfer: (bool _, int _) async => true,
                    onUpdateShelter: (UnitType _, int _, int _) async => true,
                  ),
                  BattleReportsTab(
                    isArabic: true,
                    onMarkRead: (String _) {},
                    reports: <BattleReport>[
                      BattleReport(
                        id: 'r-spy',
                        userId: 'p1',
                        reportType: 'spy',
                        outcome: 'intel',
                        title: 'تقرير استطلاع',
                        attackerName: 'الصقر',
                        defenderName: 'الخصم',
                        target: const MapCoord(x: 10, y: 20),
                        lootCash: 0,
                        attackerLosses: 0,
                        defenderLosses: 0,
                        trapsTriggered: 0,
                        isRead: false,
                        unvaultedCashIntel: 42000,
                        exposedFoodIntel: 18000,
                        exposedIronIntel: 9500,
                        exposedOilIntel: 3200,
                        vaultCashIntel: 15000,
                        wallLevelIntel: 4,
                        createdAtUtc: nowUtc,
                      ),
                      BattleReport(
                        id: 'r-atk',
                        userId: 'p1',
                        reportType: 'attack',
                        outcome: 'victory',
                        title: 'انتصار ميداني',
                        attackerName: 'الصقر',
                        defenderName: 'الخصم',
                        target: const MapCoord(x: 10, y: 20),
                        lootCash: 12000,
                        lootFood: 6400,
                        lootIron: 3100,
                        lootOil: 1400,
                        attackerLosses: 0,
                        defenderLosses: 0,
                        trapsTriggered: 0,
                        isRead: false,
                        createdAtUtc: nowUtc,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('train_resource_cost_strip')), findsOneWidget);
        expect(find.byKey(const Key('trap_resource_cost_strip')), findsOneWidget);
        final KomPrimaryButton trainBtn = tester.widget<KomPrimaryButton>(
          find.byKey(const Key('train_units_button')),
        );
        expect(trainBtn.onPressed, isNull);

        final KomPrimaryButton trapsBtn = tester.widget<KomPrimaryButton>(
          find.byKey(const Key('build_traps_button')),
        );
        expect(trapsBtn.onPressed, isNull);

        expect(find.textContaining('غذاء'), findsWidgets);
        expect(find.textContaining('حديد'), findsWidgets);
        expect(find.textContaining('بترول'), findsWidgets);
      },
    );

    testWidgets(
      'ScienceNodeDetailSheet blocks research when food/iron are 0 and shows 50% 4-resource refund on active cancel',
      (WidgetTester tester) async {
        final DateTime nowUtc = DateTime.utc(2026, 11, 24, 12, 0);
        final ServerTimeSync timeSync = ServerTimeSync(clock: () => nowUtc);
        const PlayerProfile lowNonCashProfile = PlayerProfile(
          id: 'p1',
          accountCode: 'KOM-SCI',
          displayName: 'مختبر الموارد',
          hqLevel: 10,
          cash: 500000,
          food: 0,
          iron: 0,
          oil: 0,
          bullion: 50,
          powerScore: 5000,
        );

        final _TestScienceRepo sciRepo = _TestScienceRepo(
          ScienceHubSnapshot(
            researchCenterLevel: 6,
            progressByKey: const <String, PlayerScienceProgress>{},
            bonuses: const ScienceBonusesSummary(),
            profile: lowNonCashProfile,
            serverNowUtc: nowUtc,
          ),
        );

        const ScienceState lockedState = ScienceState(
          profile: lowNonCashProfile,
          researchCenterLevel: 6,
          progressByKey: <String, PlayerScienceProgress>{
            'dev_research_speed': PlayerScienceProgress(
              techKey: 'dev_research_speed',
              level: 1,
            ),
          },
        );

        // 1. Blocked start when Cash = 500K but Food = 0 / Iron = 0
        await tester.pumpWidget(
          _wrapTestApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              scienceRepositoryProvider.overrideWithValue(sciRepo),
              scienceControllerProvider.overrideWith(
                () => _FixedScienceController(lockedState),
              ),
            ],
            child: const ScienceNodeDetailSheet(techKey: 'mil_combat_doctrine'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('science_resource_cost_strip')), findsOneWidget);
        final KomPrimaryButton startBtn = tester.widget<KomPrimaryButton>(
          find.byKey(const Key('start_science_research_button')),
        );
        expect(startBtn.onPressed, isNull);

        // 2. Active research cancel shows 50% refund across all 4 resources
        final ServerTimeSync timeSync2 = ServerTimeSync(clock: () => nowUtc);
        final ScienceState activeState = ScienceState(
          profile: lowNonCashProfile,
          researchCenterLevel: 6,
          progressByKey: <String, PlayerScienceProgress>{
            'mil_combat_doctrine': PlayerScienceProgress(
              techKey: 'mil_combat_doctrine',
              level: 0,
              upgradingEndsAt: nowUtc.add(const Duration(minutes: 3)),
              upgradingCostCash: 8000,
              upgradingCostFood: 3600,
              upgradingCostIron: 2800,
              upgradingCostOil: 1600,
            ),
          },
        );

        await tester.pumpWidget(
          _wrapTestApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync2),
              scienceRepositoryProvider.overrideWithValue(sciRepo),
              scienceControllerProvider.overrideWith(
                () => _FixedScienceController(activeState),
              ),
            ],
            child: const ScienceNodeDetailSheet(techKey: 'mil_combat_doctrine'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('cancel_science_research_button')), findsOneWidget);
        expect(find.textContaining('4,000 كاش'), findsOneWidget);
        expect(find.textContaining('1,800 غذاء'), findsOneWidget);
        expect(find.textContaining('1,400 حديد'), findsOneWidget);
        expect(find.textContaining('800 بترول'), findsOneWidget);
      },
    );
  });
}
