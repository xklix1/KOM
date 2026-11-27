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
import 'package:kom/features/bag/data/bag_repository.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/building_speedup_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/city_hud_overlay.dart';
import 'package:kom/features/hq/presentation/widgets/projects_quick_sheet.dart';
import 'package:kom/features/store/data/store_billing_service.dart';
import 'package:kom/features/store/data/store_repository.dart';
import 'package:kom/features/store/domain/store_models.dart';
import 'package:kom/features/store/presentation/bullion_store_screen.dart';
import 'package:kom/features/vip/data/vip_repository.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:kom/features/vip/presentation/vip_screen.dart';

final DateTime _v2NowUtc = DateTime.utc(2026, 11, 27, 12, 0, 0);

const PlayerProfile _v2Profile = PlayerProfile(
  id: 'player-v2',
  accountCode: 'KOM-V2TEST',
  displayName: 'قائد التحقق',
  hqLevel: 10,
  vipLevel: 4, // VIP 4 => 12 minutes free speedup window
  vipPoints: 1500,
  cash: 300000,
  food: 150000,
  iron: 120000,
  oil: 90000,
  bullion: 250,
  powerScore: 18500,
);

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-v2-test';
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
  _StubBootRepo([this.profile = _v2Profile]);

  final PlayerProfile profile;

  @override
  Future<void> disposeRealtime() async {}
  @override
  Future<String> ensureAuthenticatedUserId() async => profile.id;
  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];
  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      profile;
  @override
  Future<DateTime> fetchServerNowUtc() async => _v2NowUtc;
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

class _GuardedFakeHqRepo implements HqRepository, GuardedSpeedupHqRepository {
  _GuardedFakeHqRepo({
    PlayerProfile? initialProfile,
    List<PlayerBuilding>? initialBuildings,
  })  : profile = initialProfile ?? _v2Profile,
        buildings = initialBuildings ??
            <PlayerBuilding>[
              PlayerBuilding(
                id: 'b-hq',
                userId: (initialProfile ?? _v2Profile).id,
                buildingKey: 'parent_hq',
                level: 10,
              ),
            ];

  PlayerProfile profile;
  List<PlayerBuilding> buildings;
  int speedupCallCount = 0;
  int? lastMaxBullionCost;
  String? throwErrorMessageOnNextSpeedup;
  int simulatedServerBullionCharge = 0;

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
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) =>
      speedupBuildingUpgradeWithBudget(
        building: building,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<UpgradeRpcResult> speedupBuildingUpgradeWithBudget({
    required PlayerBuilding building,
    required String idempotencyKey,
    int? maxBullionCost,
  }) async {
    speedupCallCount++;
    lastMaxBullionCost = maxBullionCost;

    if (throwErrorMessageOnNextSpeedup != null) {
      final String msg = throwErrorMessageOnNextSpeedup!;
      throwErrorMessageOnNextSpeedup = null;
      throw HqActionException(message: msg);
    }

    profile = profile.copyWith(
      bullion: (profile.bullion - simulatedServerBullionCharge).clamp(0, 999999),
    );
    buildings = buildings.map((PlayerBuilding b) {
      if (b.id == building.id) {
        return PlayerBuilding(
          id: b.id,
          userId: b.userId,
          buildingKey: b.buildingKey,
          level: b.targetLevel ?? (b.level + 1),
          workersCount: b.workersCount,
          supplySecondsRemaining: b.supplySecondsRemaining,
          lastCollectedAt: b.lastCollectedAt,
          franchiseUnlocked: b.franchiseUnlocked,
          franchiseUnlockedAt: b.franchiseUnlockedAt,
        );
      }
      return b;
    }).toList();

    return UpgradeRpcResult(
      success: true,
      bullionSpent: simulatedServerBullionCharge,
      updatedSnapshot: _snapshot(),
    );
  }

  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: _snapshot());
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
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();
  @override
  Future<void> disposeRealtime() async {}
}

class _StubBagRepo implements BagRepository {
  @override
  Future<BagSnapshot> loadBag({PlayerProfile? fallbackProfile}) async =>
      BagSnapshot(
        profile: fallbackProfile ?? _v2Profile,
        items: const <PlayerBagItem>[],
        catalog: BagCatalog.defaultDefinitions,
      );

  @override
  Future<BagSnapshot> useItem({
    required String itemKey,
    required int quantity,
    required String idempotencyKey,
    String? targetType,
    String? targetId,
  }) =>
      loadBag();
}

class _FakeVipRepo implements VipRepository {
  PlayerProfile profile = _v2Profile;
  int buyPointsCallCount = 0;
  int? lastPurchasedPoints;

  @override
  Future<VipOverview> getVipOverview({PlayerProfile? fallbackProfile}) async =>
      VipOverview(
        profile: profile,
        tiers: VipCatalog.defaultTiers,
        canClaimDailyLogin: false,
        canClaimDailyChest: false,
      );

  @override
  Future<VipOverview> claimDailyVipLogin({
    required String idempotencyKey,
  }) =>
      getVipOverview();

  @override
  Future<VipOverview> claimDailyVipChest({
    required String idempotencyKey,
  }) =>
      getVipOverview();

  @override
  Future<VipOverview> buyVipPointsWithBullion({
    required int points,
    required String idempotencyKey,
  }) async {
    buyPointsCallCount++;
    lastPurchasedPoints = points;
    profile = profile.copyWith(
      bullion: (profile.bullion - points).clamp(0, 999999),
      vipPoints: profile.vipPoints + points,
    );
    return VipOverview(
      profile: profile,
      tiers: VipCatalog.defaultTiers,
      canClaimDailyLogin: false,
      canClaimDailyChest: false,
    );
  }
}

class _FakeLedgerStoreRepo implements StoreRepository, BullionLedgerRepository {
  _FakeLedgerStoreRepo({this.ledgerEntries = const <BullionTransaction>[]});

  List<BullionTransaction> ledgerEntries;
  int fetchLedgerCallCount = 0;

  @override
  Future<StoreOverviewSnapshot> fetchStoreOverview({
    PlayerProfile? fallbackProfile,
  }) async {
    return StoreOverviewSnapshot(
      profile: fallbackProfile ?? _v2Profile,
      products: const <IapProduct>[
        IapProduct(
          productId: 'kom_bullion_100',
          titleAr: 'حزمة البداية',
          titleEn: 'Starter Vault',
          subtitleAr: 'دفعة سريعة',
          subtitleEn: 'Quick boost',
          bullionAmount: 100,
          bonusBullion: 15,
          priceUsdCents: 99,
          sortOrder: 1,
          firstPurchaseEligible: true,
        ),
      ],
      recentTransactions: const <IapTransaction>[],
    );
  }

  @override
  Future<List<BullionTransaction>> fetchBullionLedger({int limit = 50}) async {
    fetchLedgerCallCount++;
    return ledgerEntries;
  }

  @override
  Future<IapVerificationResult> verifyPurchaseReceipt({
    required String platform,
    required String productId,
    required String receiptData,
    required String storeTransactionId,
    required String idempotencyKey,
    required PlayerProfile fallbackProfile,
  }) async {
    throw UnimplementedError();
  }
}

class _StubBillingService implements StoreBillingService {
  final StreamController<List<StorePurchaseEvent>> _events =
      StreamController<List<StorePurchaseEvent>>.broadcast();

  @override
  String get platformKey => 'android';
  @override
  Stream<List<StorePurchaseEvent>> get purchaseEvents => _events.stream;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<Map<String, StoreProductListing>> queryProducts(
    Set<String> productIds,
  ) async =>
      const <String, StoreProductListing>{};
  @override
  Future<bool> buyConsumable({
    required String productId,
    required String obfuscatedUserId,
  }) async =>
      true;
  @override
  Future<void> completePurchase(StorePurchaseEvent event) async {}
  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}
  @override
  void dispose() {
    unawaited(_events.close());
  }
}

Widget _wrapWithProviders({
  required Widget home,
  required _GuardedFakeHqRepo hqRepo,
  _FakeVipRepo? vipRepo,
  _FakeLedgerStoreRepo? storeRepo,
  _StubBillingService? billingService,
  bool isArabic = true,
  Size viewport = const Size(390, 844),
}) {
  final ServerTimeSync timeSync = ServerTimeSync()..syncWithServerUtc(_v2NowUtc);
  final BootController bootController = BootController(
    repository: _StubBootRepo(hqRepo.profile),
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
    playerProfile: hqRepo.profile,
  );

  final _FakeVipRepo resolvedVipRepo = vipRepo ?? _FakeVipRepo();
  final HqController hqController = HqController(
    repository: hqRepo,
    serverTimeSync: timeSync,
  );
  unawaited(
    hqController.initializeCity(
      userId: hqRepo.profile.id,
      fallbackProfile: hqRepo.profile,
    ),
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      hqControllerProvider.overrideWith((Ref _) => hqController),
      hqRepositoryProvider.overrideWithValue(hqRepo),
      vipRepositoryProvider.overrideWithValue(resolvedVipRepo),
      bagRepositoryProvider.overrideWithValue(_StubBagRepo()),
      if (storeRepo != null) storeRepositoryProvider.overrideWithValue(storeRepo),
      if (billingService != null)
        storeBillingServiceProvider.overrideWithValue(billingService),
    ],
    child: Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? _) {
        return MaterialApp(
          theme: AppTheme.darkTheme,
          locale: isArabic ? const Locale('ar') : const Locale('en'),
          supportedLocales: AppConstants.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: MediaQuery(
            data: MediaQueryData(size: viewport),
            child: Directionality(
              textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
              child: Scaffold(body: home),
            ),
          ),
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

  group('Tester Feedback V2 Regression Suite', () {
    testWidgets(
      'Q1: Forces side HUD badge ignores ready/training troop totals and reflects active operations only',
      (WidgetTester tester) async {
        Future<void> pumpHud({
          required int readyUnitsCount,
          required int trainingUnitsCount,
          required int activeMarchesCount,
          required int activeRalliesCount,
        }) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.darkTheme,
              locale: const Locale('ar'),
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: SizedBox(
                  width: 390,
                  height: 844,
                  child: CityHudOverlay(
                    profile: _v2Profile,
                    hqLevel: 10,
                    activeUpgrade: null,
                    serverNowUtc: _v2NowUtc,
                    isArabic: true,
                    readyUnitsCount: readyUnitsCount,
                    trainingUnitsCount: trainingUnitsCount,
                    activeMarchesCount: activeMarchesCount,
                    activeRalliesCount: activeRalliesCount,
                    onProfileTap: () {},
                    onBuildTimerTap: () {},
                    onProjectsTap: () {},
                    onGearTap: () {},
                    onBankTap: () {},
                    onChatTap: () {},
                    onWorldMapTap: () {},
                    onRecenterTap: () {},
                    onRefreshTap: () {},
                    onToggleLocale: () {},
                    onFutureFeatureTap: (String _) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
        }

        // With 500 idle/ready units & 250 training, but 0 marches/rallies -> NO badge!
        await pumpHud(
          readyUnitsCount: 500,
          trainingUnitsCount: 250,
          activeMarchesCount: 0,
          activeRalliesCount: 0,
        );
        final Finder forcesBtn = find.byKey(const Key('dock_forces_button'));
        expect(forcesBtn, findsOneWidget);
        expect(
          find.descendant(of: forcesBtn, matching: find.text('+99')),
          findsNothing,
        );
        expect(
          find.descendant(of: forcesBtn, matching: find.text('99+')),
          findsNothing,
        );
        expect(
          find.descendant(of: forcesBtn, matching: find.text('500')),
          findsNothing,
        );

        // With 2 active marches + 1 active rally -> badge displays '3'
        await pumpHud(
          readyUnitsCount: 500,
          trainingUnitsCount: 250,
          activeMarchesCount: 2,
          activeRalliesCount: 1,
        );
        expect(
          find.descendant(of: forcesBtn, matching: find.text('3')),
          findsOneWidget,
        );

        // With > 99 active operational queues -> badge caps at '99+'
        await pumpHud(
          readyUnitsCount: 0,
          trainingUnitsCount: 0,
          activeMarchesCount: 95,
          activeRalliesCount: 10,
        );
        expect(
          find.descendant(of: forcesBtn, matching: find.text('99+')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Q2: Legacy barracks keys normalize bidirectionally and ProjectsQuickSheet shows built level instead of Construct',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        expect(
          BuildingCatalog.normalizeBuildingKey('guards_barracks'),
          'infantry_barracks',
        );
        expect(
          BuildingCatalog.normalizeBuildingKey('hackers_barracks'),
          'snipers_barracks',
        );
        expect(
          BuildingCatalog.normalizeBuildingKey('media_barracks'),
          'war_machines_barracks',
        );

        final List<PlayerBuilding> legacyParsedBuildings = <PlayerBuilding>[
          PlayerBuilding.fromJson(<String, Object?>{
            'id': 'b-hq',
            'user_id': _v2Profile.id,
            'building_key': 'parent_hq',
            'level': 10,
          }),
          PlayerBuilding.fromJson(<String, Object?>{
            'id': 'b-inf',
            'user_id': _v2Profile.id,
            'building_key': 'guards_barracks',
            'level': 2,
          }),
          PlayerBuilding.fromJson(<String, Object?>{
            'id': 'b-snp',
            'user_id': _v2Profile.id,
            'building_key': 'hackers_barracks',
            'level': 3,
          }),
          PlayerBuilding.fromJson(<String, Object?>{
            'id': 'b-war',
            'user_id': _v2Profile.id,
            'building_key': 'media_barracks',
            'level': 4,
          }),
          PlayerBuilding.fromJson(<String, Object?>{
            'id': 'b-cargo',
            'user_id': _v2Profile.id,
            'building_key': 'cargo_garage',
            'level': 1,
          }),
        ];

        final HqState probeState = HqState(buildings: legacyParsedBuildings);
        expect(
          probeState.buildingByKey('guards_barracks')?.buildingKey,
          'infantry_barracks',
        );
        expect(probeState.buildingByKey('infantry_barracks')?.level, 2);
        expect(probeState.buildingByKey('hackers_barracks')?.level, 3);
        expect(probeState.buildingByKey('media_barracks')?.level, 4);

        final _GuardedFakeHqRepo hqRepo = _GuardedFakeHqRepo(
          initialBuildings: legacyParsedBuildings,
        );

        await tester.pumpWidget(
          _wrapWithProviders(
            hqRepo: hqRepo,
            home: ProjectsQuickSheet(onSelectBuilding: (_) {}),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        const Map<String, int> expectedLevels = <String, int>{
          'infantry_barracks': 2,
          'snipers_barracks': 3,
          'war_machines_barracks': 4,
        };
        final Finder sheetScrollable = find.descendant(
          of: find.byType(ProjectsQuickSheet),
          matching: find.byType(Scrollable),
        );
        for (final MapEntry<String, int> entry in expectedLevels.entries) {
          final String canonicalKey = entry.key;
          final Finder militaryTile =
              find.byKey(Key('military_building_$canonicalKey'));
          await tester.dragUntilVisible(
            militaryTile,
            sheetScrollable,
            const Offset(0, -300),
          );
          await tester.pump();
          expect(militaryTile, findsOneWidget);
          expect(find.byKey(Key('construct_$canonicalKey')), findsNothing);
          expect(
            find.descendant(
              of: militaryTile,
              matching: find.text('Lv.${entry.value}'),
            ),
            findsOneWidget,
          );
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    test(
      'Q3 unit & controller: BullionSpeedupCalculator honors VIP free window & HqController passes maxBullionCost and surfaces FREE_WINDOW_EXPIRED without deducting Bullion',
      () async {
        expect(
          BullionSpeedupCalculator.costForDuration(
            const Duration(minutes: 10),
            vipFreeMinutes: 12,
          ),
          0,
        );
        expect(
          BullionSpeedupCalculator.costForDuration(
            const Duration(minutes: 15),
            vipFreeMinutes: 12,
          ),
          greaterThan(0),
        );

        final PlayerBuilding upgradingHq = PlayerBuilding(
          id: 'b-hq',
          userId: _v2Profile.id,
          buildingKey: 'parent_hq',
          level: 10,
          targetLevel: 11,
          isUpgradingFlag: true,
          upgradeStartedAt: _v2NowUtc.subtract(const Duration(minutes: 5)),
          upgradeEndsAt: _v2NowUtc.add(const Duration(minutes: 10)),
        );
        final _GuardedFakeHqRepo repo = _GuardedFakeHqRepo(
          initialBuildings: <PlayerBuilding>[upgradingHq],
        );
        final ServerTimeSync timeSync = ServerTimeSync()
          ..syncWithServerUtc(_v2NowUtc);
        final HqController controller = HqController(
          repository: repo,
          serverTimeSync: timeSync,
        );
        await controller.initializeCity(
          userId: _v2Profile.id,
          fallbackProfile: _v2Profile,
        );

        // Simulate free window expiring right as the RPC reaches the server
        repo.throwErrorMessageOnNextSpeedup =
            'انتهت نافذة التسريع المجاني قبل تنفيذ الطلب.';
        final bool ok = await controller.speedupBuildingUpgrade(
          upgradingHq,
          maxBullionCost: 0,
        );

        expect(ok, isFalse);
        expect(repo.lastMaxBullionCost, 0);
        expect(controller.state.profile?.bullion, _v2Profile.bullion);
        expect(
          controller.state.errorMessage,
          contains('انتهت نافذة التسريع المجاني'),
        );
      },
    );

    testWidgets(
      'Q3 widgets: ProjectsQuickSheet, BuildingUpgradeSheet & BuildingSpeedupSheet pass maxBullionCost=0 in VIP free window and confirm before paid Bullion spend',
      (WidgetTester tester) async {
        final PlayerBuilding vipFreeBuilding = PlayerBuilding(
          id: 'b-hq',
          userId: _v2Profile.id,
          buildingKey: 'parent_hq',
          level: 10,
          targetLevel: 11,
          isUpgradingFlag: true,
          upgradeStartedAt: _v2NowUtc.subtract(const Duration(minutes: 2)),
          upgradeEndsAt: _v2NowUtc.add(const Duration(minutes: 10)), // < VIP4 12m
        );

        // 1. ProjectsQuickSheet: 1 tap, maxBullionCost == 0
        final _GuardedFakeHqRepo projectsRepo = _GuardedFakeHqRepo(
          initialBuildings: <PlayerBuilding>[vipFreeBuilding],
        );
        await tester.pumpWidget(
          _wrapWithProviders(
            hqRepo: projectsRepo,
            home: ProjectsQuickSheet(onSelectBuilding: (_) {}),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.byKey(const Key('projects_speedup_button')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.byKey(const Key('confirm_bullion_speedup_button')),
          findsNothing,
        );
        expect(projectsRepo.speedupCallCount, 1);
        expect(projectsRepo.lastMaxBullionCost, 0);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));

        // 2. BuildingSpeedupSheet: 1 tap, maxBullionCost == 0
        final _GuardedFakeHqRepo sheetRepo = _GuardedFakeHqRepo(
          initialBuildings: <PlayerBuilding>[vipFreeBuilding],
        );
        await tester.pumpWidget(
          _wrapWithProviders(
            hqRepo: sheetRepo,
            home: const BuildingSpeedupSheet(buildingKey: 'parent_hq'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(
          find.byKey(const Key('speedup_sheet_instant_finish_button')),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.byKey(const Key('confirm_bullion_speedup_button')),
          findsNothing,
        );
        expect(sheetRepo.speedupCallCount, 1);
        expect(sheetRepo.lastMaxBullionCost, 0);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));

        // 3. BuildingUpgradeSheet when > VIP free window (30m remaining): opens confirm dialog!
        final PlayerBuilding paidBuilding = vipFreeBuilding.copyWith(
          upgradeEndsAt: _v2NowUtc.add(const Duration(minutes: 30)),
        );
        final _GuardedFakeHqRepo upgradeRepo = _GuardedFakeHqRepo(
          initialBuildings: <PlayerBuilding>[paidBuilding],
        );
        await tester.pumpWidget(
          _wrapWithProviders(
            hqRepo: upgradeRepo,
            home: const BuildingUpgradeSheet(buildingKey: 'parent_hq'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        final int expectedCost = BullionSpeedupCalculator.costForDuration(
          const Duration(minutes: 30),
          vipFreeMinutes: 12,
        );
        expect(expectedCost, greaterThan(0));

        final Finder upgradeSpeedupBtn =
            find.byKey(const Key('building_speedup_button'));
        await tester.ensureVisible(upgradeSpeedupBtn);
        await tester.tap(upgradeSpeedupBtn);
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.byKey(const Key('confirm_bullion_speedup_button')),
          findsOneWidget,
        );
        expect(upgradeRepo.speedupCallCount, 0);

        await tester.tap(find.byKey(const Key('confirm_bullion_speedup_button')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(upgradeRepo.speedupCallCount, 1);
        expect(upgradeRepo.lastMaxBullionCost, expectedCost);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'Q3 direct spend: VipScreen requires confirmation before buying VIP point pack with Bullion',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final _GuardedFakeHqRepo hqRepo = _GuardedFakeHqRepo();
        final _FakeVipRepo vipRepo = _FakeVipRepo();

        await tester.pumpWidget(
          _wrapWithProviders(
            hqRepo: hqRepo,
            vipRepo: vipRepo,
            home: const VipScreen(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        final Finder pack100Btn = find.byKey(const Key('vip_buy_pack_100'));
        await tester.scrollUntilVisible(
          pack100Btn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(pack100Btn);
        await tester.pump(const Duration(milliseconds: 100));

        // Tap pack -> confirmation dialog opens; dismissing leaves bullion untouched
        await tester.tap(pack100Btn);
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.byKey(const Key('confirm_bullion_speedup_button')),
          findsOneWidget,
        );
        expect(vipRepo.buyPointsCallCount, 0);

        await tester.tap(find.text('إلغاء'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(vipRepo.buyPointsCallCount, 0);

        // Tap pack again & confirm -> executes buy_vip_points_with_bullion
        await tester.ensureVisible(pack100Btn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(pack100Btn);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byKey(const Key('confirm_bullion_speedup_button')));
        await tester.pump(const Duration(milliseconds: 200));

        expect(vipRepo.buyPointsCallCount, 1);
        expect(vipRepo.lastPurchasedPoints, 100);
        expect(vipRepo.profile.bullion, 150);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'Q4: BullionTransaction parses ledger rows and BullionStoreScreen renders the automatic Bullion Ledger section',
      (WidgetTester tester) async {
        final BullionTransaction parsedCredit = BullionTransaction.fromJson(
          <String, Object?>{
            'id': 'tx-1',
            'delta': 100,
            'balance_before': 0,
            'balance_after': 100,
            'reason_code': 'starter_grant',
            'reason_ar': 'رصيد ترحيبي للحساب الجديد',
            'reason_en': 'Starter Bullion grant',
            'ref_id': null,
            'created_at': '2026-11-27T10:00:00Z',
          },
        );
        final BullionTransaction parsedDebit = BullionTransaction.fromJson(
          <String, Object?>{
            'id': 'tx-2',
            'delta': -60,
            'balance_before': 100,
            'balance_after': 40,
            'reason_code': 'activate_peace_shield',
            'reason_ar': 'تفعيل درع حماية (24 ساعة)',
            'reason_en': 'Activate 24h Peace Shield',
            'ref_id': '24h',
            'created_at': '2026-11-27T10:15:00Z',
          },
        );

        expect(parsedCredit.delta, 100);
        expect(parsedDebit.delta, -60);
        expect(parsedDebit.balanceBefore, 100);
        expect(parsedDebit.balanceAfter, 40);

        // 1. Empty ledger displays empty state card
        final _FakeLedgerStoreRepo emptyStoreRepo = _FakeLedgerStoreRepo();
        final _StubBillingService billingEmpty = _StubBillingService();
        final _GuardedFakeHqRepo hqRepoEmpty = _GuardedFakeHqRepo();
        await tester.pumpWidget(
          _wrapWithProviders(
            hqRepo: hqRepoEmpty,
            storeRepo: emptyStoreRepo,
            billingService: billingEmpty,
            home: const BullionStoreScreen(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        final Finder emptyLedgerFinder =
            find.byKey(const Key('store_bullion_ledger_empty'));
        await tester.scrollUntilVisible(
          emptyLedgerFinder,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(emptyLedgerFinder, findsOneWidget);
        expect(emptyStoreRepo.fetchLedgerCallCount, 1);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        billingEmpty.dispose();

        // 2. Populated ledger renders both rows with exact Arabic reasons & deltas
        final _FakeLedgerStoreRepo populatedStoreRepo = _FakeLedgerStoreRepo(
          ledgerEntries: <BullionTransaction>[parsedDebit, parsedCredit],
        );
        final _StubBillingService billingPopulated = _StubBillingService();
        final _GuardedFakeHqRepo hqRepoPopulated = _GuardedFakeHqRepo();
        await tester.pumpWidget(
          _wrapWithProviders(
            hqRepo: hqRepoPopulated,
            storeRepo: populatedStoreRepo,
            billingService: billingPopulated,
            home: const BullionStoreScreen(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        final Finder debitCard = find.byKey(const Key('bullion_ledger_tx-2'));
        await tester.scrollUntilVisible(
          debitCard,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(debitCard, findsOneWidget);
        expect(
          find.textContaining('تفعيل درع حماية (24 ساعة)'),
          findsOneWidget,
        );
        expect(find.textContaining('-60'), findsWidgets);

        final Finder creditCard = find.byKey(const Key('bullion_ledger_tx-1'));
        await tester.scrollUntilVisible(
          creditCard,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(creditCard, findsOneWidget);
        expect(
          find.textContaining('رصيد ترحيبي للحساب الجديد'),
          findsOneWidget,
        );
        expect(find.textContaining('+100'), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        billingPopulated.dispose();
      },
    );
  });
}
