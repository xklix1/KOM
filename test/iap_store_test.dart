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
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/store/application/store_controller.dart';
import 'package:kom/features/store/data/store_billing_service.dart';
import 'package:kom/features/store/data/store_repository.dart';
import 'package:kom/features/store/domain/store_models.dart';
import 'package:kom/features/store/presentation/bullion_store_screen.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-iap-test';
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

const PlayerProfile _initialStoreProfile = PlayerProfile(
  id: 'iap-player-1',
  accountCode: 'KOM-IAP0001',
  displayName: 'مجموعة الماس القابضة',
  hqLevel: 6,
  cash: 120000,
  bullion: 50,
  powerScore: 4100,
);

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => _initialStoreProfile.id;

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _initialStoreProfile;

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
      profile: _initialStoreProfile,
      buildings: BuildingCatalog.starterBuildings
          .map(
            (BuildingDefinition d) => PlayerBuilding(
              id: 'b-${d.buildingKey}',
              userId: _initialStoreProfile.id,
              buildingKey: d.buildingKey,
              level: 6,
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

class _FakeStoreBillingService implements StoreBillingService {
  final StreamController<List<StorePurchaseEvent>> _events =
      StreamController<List<StorePurchaseEvent>>.broadcast();

  final List<String> completedTxIds = <String>[];
  String? lastBoughtProductId;
  bool available = true;

  @override
  String get platformKey => 'android';

  @override
  Stream<List<StorePurchaseEvent>> get purchaseEvents => _events.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<Map<String, StoreProductListing>> queryProducts(
    Set<String> productIds,
  ) async {
    final Map<String, StoreProductListing> map = <String, StoreProductListing>{};
    for (final String id in productIds) {
      map[id] = StoreProductListing(
        productId: id,
        title: id,
        description: id,
        localizedPrice: id == 'kom_bullion_100' ? r'$0.99' : r'$9.99',
        currencyCode: 'USD',
      );
    }
    return map;
  }

  @override
  Future<bool> buyConsumable({
    required String productId,
    required String obfuscatedUserId,
  }) async {
    lastBoughtProductId = productId;
    return true;
  }

  void emitEvent(StorePurchaseEvent event) {
    _events.add(<StorePurchaseEvent>[event]);
  }

  @override
  Future<void> completePurchase(StorePurchaseEvent event) async {
    completedTxIds.add(event.storeTransactionId);
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  void dispose() {
    unawaited(_events.close());
  }
}

class _FakeStoreRepository implements StoreRepository {
  PlayerProfile profile = _initialStoreProfile;
  bool firstBuy100Eligible = true;
  final List<IapTransaction> transactions = <IapTransaction>[];

  Completer<void>? pendingVerifyCompleter;
  bool rejectNextVerification = false;
  int verifyCalls = 0;
  String? lastIdempotencyKey;

  @override
  Future<StoreOverviewSnapshot> fetchStoreOverview({
    PlayerProfile? fallbackProfile,
  }) async {
    return StoreOverviewSnapshot(
      profile: profile,
      products: <IapProduct>[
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
          firstPurchaseEligible: firstBuy100Eligible,
        ),
        const IapProduct(
          productId: 'kom_bullion_1200',
          titleAr: 'خزينة النخبة',
          titleEn: 'Executive Safe',
          subtitleAr: 'الأكثر اختياراً',
          subtitleEn: 'Most popular',
          bullionAmount: 1200,
          bonusBullion: 250,
          priceUsdCents: 999,
          sortOrder: 2,
          firstPurchaseEligible: true,
          isPopular: true,
        ),
      ],
      recentTransactions: List<IapTransaction>.from(transactions),
    );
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
    verifyCalls++;
    lastIdempotencyKey = idempotencyKey;

    if (pendingVerifyCompleter != null) {
      await pendingVerifyCompleter!.future;
    }

    if (rejectNextVerification) {
      throw const StoreActionException(
        message: 'تم رفض إيصال الشراء من خادم المتجر.',
      );
    }

    final bool applyBonus =
        productId == 'kom_bullion_100' && firstBuy100Eligible;
    final int credit = productId == 'kom_bullion_100'
        ? (applyBonus ? 115 : 100)
        : 1450;

    if (productId == 'kom_bullion_100') {
      firstBuy100Eligible = false;
    }

    profile = profile.copyWith(bullion: profile.bullion + credit);
    final String txUuid = 'tx-verified-${transactions.length + 1}';
    transactions.insert(
      0,
      IapTransaction(
        id: txUuid,
        productId: productId,
        platform: platform,
        storeTransactionId: storeTransactionId,
        environment: 'sandbox',
        bullionCredited: credit,
        firstPurchaseBonusApplied: applyBonus,
        verificationStatus: 'verified',
        createdAtUtc: DateTime.now().toUtc(),
      ),
    );

    return IapVerificationResult(
      alreadyProcessed: false,
      transactionId: txUuid,
      bullionCredited: credit,
      firstPurchaseBonusApplied: applyBonus,
      profile: profile,
    );
  }
}

Widget _buildStoreHarness({
  required _FakeStoreRepository storeRepo,
  required _FakeStoreBillingService billingService,
  required HqController hqController,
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
    playerProfile: storeRepo.profile,
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      hqControllerProvider.overrideWith((Ref _) => hqController),
      storeRepositoryProvider.overrideWithValue(storeRepo),
      storeBillingServiceProvider.overrideWithValue(billingService),
      storeControllerProvider.overrideWith(
        (Ref ref) => StoreController(
          repository: storeRepo,
          billingService: billingService,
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
          home: const BullionStoreScreen(),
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
    'IapProduct computes first-purchase bonus math and parses IapTransaction cleanly',
    () {
      const IapProduct firstBuyPack = IapProduct(
        productId: 'kom_bullion_100',
        titleAr: 'حزمة البداية',
        titleEn: 'Starter Vault',
        subtitleAr: '',
        subtitleEn: '',
        bullionAmount: 100,
        bonusBullion: 15,
        priceUsdCents: 99,
        sortOrder: 1,
        firstPurchaseEligible: true,
      );
      expect(firstBuyPack.effectiveBullion, 115);
      expect(firstBuyPack.formattedFallbackPrice, r'$0.99');

      final IapProduct repeatPack =
          firstBuyPack.copyWith(firstPurchaseEligible: false);
      expect(repeatPack.effectiveBullion, 100);

      final IapTransaction tx = IapTransaction.fromJson(
        <String, Object?>{
          'id': 'tx-1',
          'product_id': 'kom_bullion_100',
          'platform': 'android',
          'store_transaction_id': 'GPA.1234',
          'environment': 'sandbox',
          'bullion_credited': 115,
          'first_purchase_bonus_applied': true,
          'verification_status': 'verified',
          'created_at': '2026-11-22T20:00:00Z',
        },
      );
      expect(tx.bullionCredited, 115);
      expect(tx.firstPurchaseBonusApplied, isTrue);
    },
  );

  testWidgets(
    'BullionStoreScreen credits Bullion ONLY after server receipt verification and defers completePurchase until confirmed',
    (WidgetTester tester) async {
      final _FakeStoreRepository repo = _FakeStoreRepository();
      final _FakeStoreBillingService billing = _FakeStoreBillingService();
      final Completer<void> verifyGate = Completer<void>();
      repo.pendingVerifyCompleter = verifyGate;

      final ServerTimeSync timeSync = ServerTimeSync();
      final HqController hqController = HqController(
        repository: _StubHqRepo(),
        serverTimeSync: timeSync,
      );
      hqController.applyServerProfile(_initialStoreProfile);

      await tester.pumpWidget(
        _buildStoreHarness(
          storeRepo: repo,
          billingService: billing,
          hqController: hqController,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byKey(const Key('store_bullion_balance')), findsOneWidget);
      expect(find.text('50'), findsOneWidget);

      await tester.tap(find.byKey(const Key('buy_pack_kom_bullion_100')));
      await tester.pump();
      expect(billing.lastBoughtProductId, 'kom_bullion_100');

      // Store emits a purchased event with receipt verification data.
      billing.emitEvent(
        const StorePurchaseEvent(
          productId: 'kom_bullion_100',
          status: StorePurchaseStatus.purchased,
          storeTransactionId: 'GPA.9999-1111',
          receiptData: 'kom_sandbox_test_token_001',
          pendingCompletePurchase: true,
          nativeHandle: null,
        ),
      );
      await tester.pump();

      // Server has not responded yet: zero optimistic Bullion and completePurchase NOT called.
      expect(repo.verifyCalls, 1);
      expect(billing.completedTxIds, isEmpty);
      expect(hqController.state.profile?.bullion, 50);
      expect(find.text('50'), findsOneWidget);
      expect(
        repo.lastIdempotencyKey,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );

      // Complete server verification -> Bullion updates, completePurchase called, tx logged.
      verifyGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(billing.completedTxIds, contains('GPA.9999-1111'));
      expect(hqController.state.profile?.bullion, 165);
      expect(find.text('165'), findsOneWidget);
      expect(find.byKey(const Key('store_tx_tx-verified-1')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      billing.dispose();
    },
  );

  testWidgets(
    'Canceled or server-rejected IAP receipt never credits Bullion and preserves integrity',
    (WidgetTester tester) async {
      final _FakeStoreRepository repo = _FakeStoreRepository();
      final _FakeStoreBillingService billing = _FakeStoreBillingService();
      final ServerTimeSync timeSync = ServerTimeSync();
      final HqController hqController = HqController(
        repository: _StubHqRepo(),
        serverTimeSync: timeSync,
      );
      hqController.applyServerProfile(_initialStoreProfile);

      await tester.pumpWidget(
        _buildStoreHarness(
          storeRepo: repo,
          billingService: billing,
          hqController: hqController,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      // 1. User cancels store dialog: server verification must not be called.
      billing.emitEvent(
        const StorePurchaseEvent(
          productId: 'kom_bullion_100',
          status: StorePurchaseStatus.canceled,
          storeTransactionId: '',
          receiptData: '',
          pendingCompletePurchase: false,
          nativeHandle: null,
        ),
      );
      await tester.pump();
      expect(repo.verifyCalls, 0);
      expect(hqController.state.profile?.bullion, 50);

      // 2. Server rejects forged receipt: completePurchase is NOT called and Bullion stays 50.
      repo.rejectNextVerification = true;
      billing.emitEvent(
        const StorePurchaseEvent(
          productId: 'kom_bullion_100',
          status: StorePurchaseStatus.purchased,
          storeTransactionId: 'GPA.FAKE-0001',
          receiptData: 'forged_receipt_data',
          pendingCompletePurchase: true,
          nativeHandle: null,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(repo.verifyCalls, 1);
      expect(billing.completedTxIds, isEmpty);
      expect(hqController.state.profile?.bullion, 50);
      expect(find.text('تم رفض إيصال الشراء من خادم المتجر.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      billing.dispose();
    },
  );
}
