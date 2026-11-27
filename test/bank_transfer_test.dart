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
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/bank/application/bank_controller.dart';
import 'package:kom/features/bank/data/bank_repository.dart';
import 'package:kom/features/bank/domain/bank_models.dart';
import 'package:kom/features/bank/presentation/bank_screen.dart';
import 'package:kom/features/bank/presentation/widgets/bank_confirm_transfer_sheet.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-bank-sender-01';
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
  _StubBootRepo(this.profile);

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
  _StubHqRepo(this.profile);

  final PlayerProfile profile;

  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(
      profile: profile,
      buildings: BuildingCatalog.starterBuildings
          .map(
            (BuildingDefinition d) => PlayerBuilding(
              id: 'b-${d.buildingKey}',
              userId: profile.id,
              buildingKey: d.buildingKey,
              level: profile.hqLevel,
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

const PlayerProfile _eligibleSender = PlayerProfile(
  id: 'sender-user-1',
  accountCode: 'KOM-SENDER01',
  displayName: 'مجموعة النهضة المالية',
  hqLevel: 5,
  cash: 100000,
  bullion: 200,
  powerScore: 3400,
);

class _FakeBankRepository implements BankRepository {
  _FakeBankRepository({
    PlayerProfile profile = _eligibleSender,
    BankTransferRules rules = const BankTransferRules.defaults(),
    this.accountAgeHours = 72,
    this.dailySentAmount = 0,
    this.dailySendCount = 0,
    this.dailyReceivedAmount = 0,
    this.cooldownEndsAtUtc,
    this.isFrozen = false,
    this.freezeReason,
    this.freezeExpiresAtUtc,
    List<BankTransferRecord> initialHistory = const <BankTransferRecord>[],
    Map<String, BankRecipientPreview>? recipients,
  })  : currentProfile = profile,
        currentRules = rules,
        history = List<BankTransferRecord>.from(initialHistory),
        recipients = recipients ??
            <String, BankRecipientPreview>{
              'KOM-ALLY0002': const BankRecipientPreview(
                recipientId: 'recipient-user-2',
                displayName: 'شركة الأفق الذهبي',
                accountCode: 'KOM-ALLY0002',
                hqLevel: 6,
                avatarId: 'exec_gold',
                frameKey: 'dark_gold',
                dailyReceiveRemaining: 900000,
                isSameDevice: false,
                isRecipientFrozen: false,
              ),
              'KOM-CLONE003': const BankRecipientPreview(
                recipientId: 'clone-user-3',
                displayName: 'حساب مكرر',
                accountCode: 'KOM-CLONE003',
                hqLevel: 4,
                avatarId: 'exec_cyber',
                frameKey: 'bronze_edge',
                dailyReceiveRemaining: 1000000,
                isSameDevice: true,
                isRecipientFrozen: false,
              ),
            };

  PlayerProfile currentProfile;
  BankTransferRules currentRules;
  final int accountAgeHours;
  int dailySentAmount;
  int dailySendCount;
  final int dailyReceivedAmount;
  DateTime? cooldownEndsAtUtc;
  final bool isFrozen;
  final String? freezeReason;
  final DateTime? freezeExpiresAtUtc;
  final List<BankTransferRecord> history;
  final Map<String, BankRecipientPreview> recipients;

  int executeCalls = 0;
  final List<String> transmittedIdempotencyKeys = <String>[];
  final Map<String, BankTransferResult> idempotencyCache =
      <String, BankTransferResult>{};
  Completer<BankTransferResult>? pendingTransferCompleter;
  BankActionException? nextExecuteError;
  DateTime Function()? clockUtc;

  final StreamController<void> changesController =
      StreamController<void>.broadcast();

  @override
  Future<void> registerDevice(String deviceId) async {}

  @override
  Future<BankAccountSummary> fetchBankSummary({
    required String userId,
    required String deviceId,
    PlayerProfile? fallbackProfile,
  }) async {
    return BankAccountSummary(
      profile: currentProfile,
      rules: currentRules,
      accountAgeHours: accountAgeHours,
      dailySentAmount: dailySentAmount,
      dailySendCount: dailySendCount,
      dailyReceivedAmount: dailyReceivedAmount,
      cooldownEndsAtUtc: cooldownEndsAtUtc,
      isFrozen: isFrozen,
      freezeReason: freezeReason,
      freezeExpiresAtUtc: freezeExpiresAtUtc,
    );
  }

  @override
  Future<List<BankTransferRecord>> fetchTransferHistory({
    required String userId,
    int limit = 30,
  }) async {
    return List<BankTransferRecord>.from(history);
  }

  @override
  Future<BankRecipientPreview> lookupRecipient({
    required String accountCode,
    required String deviceId,
  }) async {
    final BankRecipientPreview? found = recipients[accountCode.toUpperCase()];
    if (found == null) {
      throw const BankActionException(
        code: 'RECIPIENT_NOT_FOUND',
        message: 'لم يتم العثور على حساب بهذا الرقم.',
      );
    }
    return found;
  }

  @override
  Future<BankTransferResult> executeTransfer({
    required String recipientAccountCode,
    required int grossAmount,
    required String idempotencyKey,
    required String deviceId,
    String? note,
  }) async {
    executeCalls++;
    transmittedIdempotencyKeys.add(idempotencyKey);

    final BankActionException? injected = nextExecuteError;
    if (injected != null) {
      nextExecuteError = null;
      throw injected;
    }

    final Completer<BankTransferResult>? pending = pendingTransferCompleter;
    if (pending != null) {
      pendingTransferCompleter = null;
      return pending.future;
    }

    final BankTransferResult? cached = idempotencyCache[idempotencyKey];
    if (cached != null) {
      return cached;
    }

    final BankRecipientPreview? preview =
        recipients[recipientAccountCode.toUpperCase()];
    if (preview == null) {
      throw const BankActionException(
        code: 'RECIPIENT_NOT_FOUND',
        message: 'لم يتم العثور على حساب بهذا الرقم.',
      );
    }
    if (preview.isSameDevice) {
      throw const BankActionException(
        code: 'SAME_DEVICE',
        message: 'يُمنع التحويل بين الحسابات المرتبطة بنفس الجهاز.',
      );
    }

    final DateTime nowUtc = (clockUtc ?? () => DateTime.now().toUtc())();
    final BankTaxBreakdown breakdown = currentRules.calculateBreakdown(grossAmount);
    final int newCash = currentProfile.cash - grossAmount;
    currentProfile = currentProfile.copyWith(cash: newCash);
    dailySentAmount += grossAmount;
    dailySendCount += 1;
    cooldownEndsAtUtc =
        nowUtc.add(Duration(seconds: currentRules.transferCooldownSeconds));

    final BankTransferRecord record = BankTransferRecord(
      id: 'tx-$executeCalls',
      idempotencyKey: idempotencyKey,
      senderId: currentProfile.id,
      senderName: currentProfile.displayName,
      senderAccountCode: currentProfile.accountCode,
      recipientId: preview.recipientId,
      recipientName: preview.displayName,
      recipientAccountCode: preview.accountCode,
      grossAmount: grossAmount,
      taxBps: currentRules.taxBps,
      taxBurned: breakdown.taxBurned,
      netAmount: breakdown.netAmount,
      note: note,
      status: 'completed',
      createdAtUtc: nowUtc,
    );
    history.insert(0, record);

    final BankTransferResult result = BankTransferResult(
      transfer: record,
      senderCashAfter: newCash,
      taxBurned: breakdown.taxBurned,
      netAmount: breakdown.netAmount,
      serverNowUtc: nowUtc,
    );
    idempotencyCache[idempotencyKey] = result;
    return result;
  }

  @override
  Stream<void> watchBankChanges(String userId) => changesController.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> disposeTest() async {
    await changesController.close();
  }
}

Widget _buildBankHarness({
  required _FakeBankRepository repo,
  required ServerTimeSync timeSync,
  required HqController hqController,
}) {
  final BootController bootController = BootController(
    repository: _StubBootRepo(repo.currentProfile),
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
    playerProfile: repo.currentProfile,
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      deviceIdentityServiceProvider.overrideWithValue(_StubDeviceService()),
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      hqControllerProvider.overrideWith((Ref _) => hqController),
      bankRepositoryProvider.overrideWithValue(repo),
      bankControllerProvider.overrideWith(
        (Ref _) => BankController(
          repository: repo,
          deviceIdentityService: _StubDeviceService(),
          serverTimeSync: timeSync,
          onProfileUpdated: hqController.applyServerProfile,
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
          home: const BankScreen(),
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

  test('BankTransferRules calculates exact ceiling integer burn tax sink', () {
    const BankTransferRules rules = BankTransferRules.defaults();

    final BankTaxBreakdown even = rules.calculateBreakdown(10000);
    expect(even.grossAmount, 10000);
    expect(even.taxBurned, 800);
    expect(even.netAmount, 9200);
    expect(even.taxPercentText, '8%');

    final BankTaxBreakdown oddCeil = rules.calculateBreakdown(1005);
    expect(oddCeil.taxBurned, 81);
    expect(oddCeil.netAmount, 924);

    final BankTaxBreakdown zeroRules = const BankTransferRules(
      isEnabled: true,
      minAccountAgeHours: 0,
      minHqLevel: 1,
      minTransferAmount: 100,
      maxSingleTransferAmount: 500000,
      taxBps: 0,
      dailySendCap: 1000000,
      dailyReceiveCap: 1000000,
      dailyTransferCountLimit: 5,
      transferCooldownSeconds: 0,
      enforceDeviceProtection: true,
      enforceIpProtection: true,
    ).calculateBreakdown(1500);
    expect(zeroRules.taxBurned, 0);
    expect(zeroRules.netAmount, 1500);
  });

  testWidgets(
    'Account age and HQ level guards block transfer and prevent submission',
    (WidgetTester tester) async {
      final _FakeBankRepository repo = _FakeBankRepository(
        profile: _eligibleSender.copyWith(hqLevel: 2),
        accountAgeHours: 6,
      );
      final ServerTimeSync timeSync = ServerTimeSync();
      final HqController hqController = HqController(
        repository: _StubHqRepo(repo.currentProfile),
        serverTimeSync: timeSync,
      );

      await tester.pumpWidget(
        _buildBankHarness(
          repo: repo,
          timeSync: timeSync,
          hqController: hqController,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('عمر الحساب: 6/24 س'), findsOneWidget);
      expect(find.text('الشركة الأم: 2/3'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('bank_review_transfer_button')),
      );
      final KomPrimaryButton reviewBtn = tester.widget<KomPrimaryButton>(
        find.byKey(const Key('bank_review_transfer_button')),
      );
      expect(reviewBtn.onPressed, isNull);
      expect(repo.executeCalls, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await repo.disposeTest();
    },
  );

  testWidgets(
    'Same-device recipient lookup triggers security warning and blocks transfer',
    (WidgetTester tester) async {
      final _FakeBankRepository repo = _FakeBankRepository();
      final ServerTimeSync timeSync = ServerTimeSync();
      final HqController hqController = HqController(
        repository: _StubHqRepo(repo.currentProfile),
        serverTimeSync: timeSync,
      );

      await tester.pumpWidget(
        _buildBankHarness(
          repo: repo,
          timeSync: timeSync,
          hqController: hqController,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.enterText(
        find.byKey(const Key('bank_recipient_code_field')),
        'KOM-CLONE003',
      );
      await tester.tap(find.byKey(const Key('bank_lookup_recipient_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('bank_same_device_warning')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('bank_amount_field')),
        '5000',
      );
      await tester.pump();

      await tester.ensureVisible(
        find.byKey(const Key('bank_review_transfer_button')),
      );
      final KomPrimaryButton reviewBtn = tester.widget<KomPrimaryButton>(
        find.byKey(const Key('bank_review_transfer_button')),
      );
      expect(reviewBtn.onPressed, isNull);
      expect(repo.executeCalls, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await repo.disposeTest();
    },
  );

  testWidgets(
    'Confirmed transfer uses idempotency_key, performs zero optimistic mutations, updates HQ cash & history, and runs cooldown',
    (WidgetTester tester) async {
      final DateTime fakeUtc = DateTime.utc(2026, 11, 22, 20, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(clock: () => fakeUtc);
      timeSync.syncWithServerUtc(fakeUtc, deviceUtcNow: fakeUtc);

      final _FakeBankRepository repo = _FakeBankRepository();
      repo.clockUtc = () => timeSync.nowUtc;

      final Completer<BankTransferResult> pendingRpc =
          Completer<BankTransferResult>();
      repo.pendingTransferCompleter = pendingRpc;

      final HqController hqController = HqController(
        repository: _StubHqRepo(repo.currentProfile),
        serverTimeSync: timeSync,
      );

      await tester.pumpWidget(
        _buildBankHarness(
          repo: repo,
          timeSync: timeSync,
          hqController: hqController,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('100,000'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('bank_recipient_code_field')),
        'KOM-ALLY0002',
      );
      await tester.tap(find.byKey(const Key('bank_lookup_recipient_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('شركة الأفق الذهبي (KOM-ALLY0002)'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('bank_amount_field')),
        '10000',
      );
      await tester.enterText(
        find.byKey(const Key('bank_note_field')),
        'تمويل سلسلة الإمداد',
      );
      await tester.pump();

      expect(find.text('- 800'), findsOneWidget);
      expect(find.text('9,200'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('bank_review_transfer_button')),
      );
      await tester.tap(find.byKey(const Key('bank_review_transfer_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BankConfirmTransferSheet), findsOneWidget);

      await tester.tap(find.byKey(const Key('bank_confirm_transfer_button')));
      await tester.pump();

      // Still pending server confirmation: cash balance MUST remain 100,000!
      expect(find.text('100,000'), findsOneWidget);
      expect(repo.executeCalls, 1);
      final String usedKey = repo.transmittedIdempotencyKeys.single;
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(usedKey),
        isTrue,
      );

      final BankTransferRecord committedRecord = BankTransferRecord(
        id: 'tx-confirmed-1',
        idempotencyKey: usedKey,
        senderId: repo.currentProfile.id,
        senderName: repo.currentProfile.displayName,
        senderAccountCode: repo.currentProfile.accountCode,
        recipientId: 'recipient-user-2',
        recipientName: 'شركة الأفق الذهبي',
        recipientAccountCode: 'KOM-ALLY0002',
        grossAmount: 10000,
        taxBps: 800,
        taxBurned: 800,
        netAmount: 9200,
        note: 'تمويل سلسلة الإمداد',
        status: 'completed',
        createdAtUtc: fakeUtc,
      );
      repo.currentProfile = repo.currentProfile.copyWith(cash: 90000);
      repo.history.insert(0, committedRecord);

      pendingRpc.complete(
        BankTransferResult(
          transfer: committedRecord,
          senderCashAfter: 90000,
          taxBurned: 800,
          netAmount: 9200,
          serverNowUtc: fakeUtc,
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BankConfirmTransferSheet), findsNothing);
      expect(find.text('90,000'), findsOneWidget);
      expect(hqController.state.profile?.cash, 90000);
      expect(find.text('سجل العمليات (1)'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('bank_tab_history')));
      await tester.tap(find.byKey(const Key('bank_tab_history')));
      await tester.pump();

      expect(find.text('صادر إلى شركة الأفق الذهبي'), findsOneWidget);
      expect(find.text('الصافي: 9,200 | حرق: 800'), findsOneWidget);
      expect(find.text('تمويل سلسلة الإمداد'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await repo.disposeTest();
    },
  );

  testWidgets(
    'Frozen account and server UTC cooldown block transfers until cooldown reaches zero',
    (WidgetTester tester) async {
      DateTime fakeUtc = DateTime.utc(2026, 11, 22, 21, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(clock: () => fakeUtc);
      timeSync.syncWithServerUtc(fakeUtc, deviceUtcNow: fakeUtc);

      final _FakeBankRepository cooldownRepo = _FakeBankRepository(
        cooldownEndsAtUtc: fakeUtc.add(const Duration(seconds: 5)),
      );
      final HqController hqController = HqController(
        repository: _StubHqRepo(cooldownRepo.currentProfile),
        serverTimeSync: timeSync,
      );

      await tester.pumpWidget(
        _buildBankHarness(
          repo: cooldownRepo,
          timeSync: timeSync,
          hqController: hqController,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('التهدئة: 00:00:05'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('bank_recipient_code_field')),
        'KOM-ALLY0002',
      );
      await tester.enterText(
        find.byKey(const Key('bank_amount_field')),
        '2000',
      );
      await tester.pump();

      await tester.ensureVisible(
        find.byKey(const Key('bank_review_transfer_button')),
      );
      expect(
        tester
            .widget<KomPrimaryButton>(
              find.byKey(const Key('bank_review_transfer_button')),
            )
            .onPressed,
        isNull,
      );

      fakeUtc = fakeUtc.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('التهدئة: 00:00:03'), findsOneWidget);

      fakeUtc = fakeUtc.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester
            .widget<KomPrimaryButton>(
              find.byKey(const Key('bank_review_transfer_button')),
            )
            .onPressed,
        isNotNull,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await cooldownRepo.disposeTest();

      final ServerTimeSync frozenTimeSync = ServerTimeSync(clock: () => fakeUtc)
        ..syncWithServerUtc(fakeUtc, deviceUtcNow: fakeUtc);
      final _FakeBankRepository frozenRepo = _FakeBankRepository(
        isFrozen: true,
        freezeReason: 'تحقق أمني على معاملات اليوم',
        freezeExpiresAtUtc: fakeUtc.add(const Duration(hours: 2)),
      );
      await tester.pumpWidget(
        _buildBankHarness(
          repo: frozenRepo,
          timeSync: frozenTimeSync,
          hqController: HqController(
            repository: _StubHqRepo(frozenRepo.currentProfile),
            serverTimeSync: frozenTimeSync,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('الحساب مجمد عن التحويلات'), findsOneWidget);
      expect(
        find.text('تحقق أمني على معاملات اليوم (02:00:00)'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await frozenRepo.disposeTest();
    },
  );

  test(
    'BankController reuses idempotency_key on offline retry and rotates key on input change',
    () async {
      final ServerTimeSync timeSync = ServerTimeSync();
      final _FakeBankRepository repo = _FakeBankRepository();
      final BankController controller = BankController(
        repository: repo,
        deviceIdentityService: _StubDeviceService(),
        serverTimeSync: timeSync,
      );

      await controller.initializeBank(
        userId: repo.currentProfile.id,
        fallbackProfile: repo.currentProfile,
      );

      repo.nextExecuteError = const BankActionException(
        message: 'Network timeout',
        isOffline: true,
      );

      final bool firstAttempt = await controller.submitTransfer(
        recipientAccountCode: 'KOM-ALLY0002',
        grossAmount: 2000,
        note: 'اختبار انقطاع',
      );
      expect(firstAttempt, isFalse);
      expect(controller.state.isOffline, isTrue);

      final bool retryAttempt = await controller.submitTransfer(
        recipientAccountCode: 'KOM-ALLY0002',
        grossAmount: 2000,
        note: 'اختبار انقطاع',
      );
      expect(retryAttempt, isTrue);
      expect(repo.transmittedIdempotencyKeys.length, 2);
      expect(
        repo.transmittedIdempotencyKeys[0],
        repo.transmittedIdempotencyKeys[1],
      );

      controller.onTransferInputChanged();
      repo.cooldownEndsAtUtc = null;
      repo.currentRules = const BankTransferRules(
        isEnabled: true,
        minAccountAgeHours: 24,
        minHqLevel: 3,
        minTransferAmount: 500,
        maxSingleTransferAmount: 500000,
        taxBps: 800,
        dailySendCap: 1000000,
        dailyReceiveCap: 1000000,
        dailyTransferCountLimit: 5,
        transferCooldownSeconds: 0,
        enforceDeviceProtection: true,
        enforceIpProtection: true,
      );
      await controller.refreshBank();

      final bool secondTransfer = await controller.submitTransfer(
        recipientAccountCode: 'KOM-ALLY0002',
        grossAmount: 3000,
      );
      expect(secondTransfer, isTrue);
      expect(repo.transmittedIdempotencyKeys.length, 3);
      expect(
        repo.transmittedIdempotencyKeys[2],
        isNot(repo.transmittedIdempotencyKeys[1]),
      );

      controller.dispose();
      await repo.disposeTest();
    },
  );

  test(
    'Daily send cap, daily count limit, and recipient daily receive cap block excess transfers',
    () async {
      final ServerTimeSync timeSync = ServerTimeSync();
      final _FakeBankRepository capRepo = _FakeBankRepository(
        dailySentAmount: 998000,
        dailySendCount: 4,
        dailyReceivedAmount: 250000,
        recipients: <String, BankRecipientPreview>{
          'KOM-LOWCAP1': const BankRecipientPreview(
            recipientId: 'low-cap-user',
            displayName: 'شركة محدودة الاستلام',
            accountCode: 'KOM-LOWCAP1',
            hqLevel: 5,
            avatarId: 'exec_gold',
            frameKey: 'bronze_edge',
            dailyReceiveRemaining: 1000,
            isSameDevice: false,
            isRecipientFrozen: false,
          ),
        },
      );
      final BankController controller = BankController(
        repository: capRepo,
        deviceIdentityService: _StubDeviceService(),
        serverTimeSync: timeSync,
      );

      await controller.initializeBank(
        userId: capRepo.currentProfile.id,
        fallbackProfile: capRepo.currentProfile,
      );

      expect(controller.state.summary?.dailySendRemaining, 2000);
      expect(controller.state.summary?.dailyCountRemaining, 1);
      expect(controller.state.summary?.dailyReceiveRemaining, 750000);

      final bool lookedUp = await controller.lookupRecipient('KOM-LOWCAP1');
      expect(lookedUp, isTrue);

      final bool blockedByReceiveCap = await controller.submitTransfer(
        recipientAccountCode: 'KOM-LOWCAP1',
        grossAmount: 2000,
      );
      expect(blockedByReceiveCap, isFalse);
      expect(capRepo.executeCalls, 0);

      final bool blockedBySendCap = await controller.submitTransfer(
        recipientAccountCode: 'KOM-ALLY0002',
        grossAmount: 3000,
      );
      expect(blockedBySendCap, isFalse);
      expect(capRepo.executeCalls, 0);

      capRepo.dailySendCount = 5;
      await controller.refreshBank();
      final bool blockedByCountLimit = await controller.submitTransfer(
        recipientAccountCode: 'KOM-ALLY0002',
        grossAmount: 1000,
      );
      expect(blockedByCountLimit, isFalse);
      expect(capRepo.executeCalls, 0);

      controller.dispose();
      await capRepo.disposeTest();
    },
  );
}
