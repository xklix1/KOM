import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/app.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/semver_comparator.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/boot/presentation/widgets/ban_gate_dialog.dart';
import 'package:kom/features/boot/presentation/widgets/boot_error_panel.dart';
import 'package:kom/features/boot/presentation/widgets/maintenance_gate_dialog.dart';
import 'package:kom/features/boot/presentation/widgets/update_gate_dialog.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/hq_city_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDeviceIdentityService implements DeviceIdentityService {
  _FakeDeviceIdentityService(this.deviceId);

  final String deviceId;

  @override
  Future<String> getOrCreateDeviceId() async => deviceId;
}

class _FakeAppEnvironmentService implements AppEnvironmentService {
  _FakeAppEnvironmentService({
    required this.version,
    required this.isIos,
  });

  final String version;
  final bool isIos;

  @override
  Future<AppEnvironmentInfo> load() async {
    return AppEnvironmentInfo(version: version, isIos: isIos);
  }
}

class _InMemoryConfigCacheService implements ConfigCacheService {
  String? storedVersion;

  @override
  Future<String?> readActiveConfigVersion() async => storedVersion;

  @override
  Future<void> writeActiveConfigVersion(String version) async {
    storedVersion = version;
  }
}

class _FakeBootHqRepository implements HqRepository {
  static const PlayerProfile _profile = PlayerProfile(
    id: 'user-12345678-uuid',
    accountCode: 'KOM-USER1234',
    displayName: 'شركة النخبة القابضة',
    hqLevel: 1,
    cash: 5000,
    bullion: 25,
    powerScore: 120,
  );

  List<PlayerBuilding> get _starterBuildings => BuildingCatalog.starterBuildings
      .map(
        (BuildingDefinition def) => PlayerBuilding(
          id: 'b-${def.buildingKey}',
          userId: _profile.id,
          buildingKey: def.buildingKey,
          level: 1,
        ),
      )
      .toList();

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(profile: _profile, buildings: _starterBuildings);
  }

  @override
  Future<CitySnapshot> refreshCity(String userId) async {
    return CitySnapshot(profile: _profile, buildings: _starterBuildings);
  }

  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async {
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(building.userId),
    );
  }

  @override
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(userId),
    );
  }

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
  Future<CitySnapshot> syncCompletedUpgrades(String userId) async {
    return refreshCity(userId);
  }

  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeBootRepository implements BootRepository {
  _FakeBootRepository({
    required this.settings,
    required this.serverNowUtc,
    this.sanctions = const <PlayerSanction>[],
    this.failSettingsWithOffline = false,
  });

  SystemSettings settings;
  DateTime serverNowUtc;
  final String userId = 'user-12345678-uuid';
  List<PlayerSanction> sanctions;
  bool failSettingsWithOffline;

  final StreamController<SystemSettings> settingsStream =
      StreamController<SystemSettings>.broadcast();
  final StreamController<PlayerSanction> sanctionsStream =
      StreamController<PlayerSanction>.broadcast();

  @override
  Future<SystemSettings> fetchSystemSettings() async {
    if (failSettingsWithOffline) {
      throw const BootNetworkException(
        message: 'Network unreachable',
        isOffline: true,
      );
    }
    return settings;
  }

  @override
  Future<String> ensureAuthenticatedUserId() async => userId;

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async {
    return sanctions;
  }

  @override
  Future<DateTime> fetchServerNowUtc() async => serverNowUtc;

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async {
    return PlayerProfile(
      id: userId,
      accountCode: 'KOM-USER1234',
      displayName: 'شركة النخبة القابضة',
      hqLevel: 1,
      cash: 5000,
      bullion: 25,
      powerScore: 120,
    );
  }

  @override
  Stream<SystemSettings> watchSystemSettings() => settingsStream.stream;

  @override
  Stream<PlayerSanction> watchPlayerSanctions({
    required String userId,
    required String deviceId,
  }) =>
      sanctionsStream.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> closeControllers() async {
    await settingsStream.close();
    await sanctionsStream.close();
  }
}

SystemSettings _defaultSettings({
  bool isMaintenance = false,
  DateTime? maintenanceEndsAt,
  List<String> whitelistedDevices = const <String>[],
  String androidMinVersion = '1.0.0',
  String androidLatestVersion = '1.0.0',
  String iosMinVersion = '1.0.0',
  String iosLatestVersion = '1.0.0',
  String activeConfigVersion = '2026.11.1',
}) {
  return SystemSettings(
    isMaintenance: isMaintenance,
    maintenanceMessage: 'صيانة مجدولة للخوادم',
    maintenanceEndsAt: maintenanceEndsAt,
    whitelistedDevices: whitelistedDevices,
    androidMinVersion: androidMinVersion,
    androidLatestVersion: androidLatestVersion,
    androidStoreUrl: 'https://play.google.com/store/apps/details?id=com.kom.kom',
    iosMinVersion: iosMinVersion,
    iosLatestVersion: iosLatestVersion,
    iosStoreUrl: 'https://apps.apple.com/app/id000000000',
    activeConfigVersion: activeConfigVersion,
  );
}

Future<void> _pumpBootFrames(WidgetTester tester) async {
  await tester.pump();
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

ProviderScope _buildTestApp({
  required _FakeBootRepository repo,
  required _InMemoryConfigCacheService configCache,
  required ServerTimeSync serverTimeSync,
  String deviceId = 'dev-abc-001',
  String appVersion = '1.0.0',
  bool isIos = false,
  bool backendConfigured = true,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      supabaseInitializedProvider.overrideWithValue(backendConfigured),
      serverTimeProvider.overrideWith((Ref _) => serverTimeSync),
      hqRepositoryProvider.overrideWithValue(_FakeBootHqRepository()),
      bootControllerProvider.overrideWith(
        (Ref ref) => BootController(
          repository: backendConfigured ? repo : null,
          isBackendConfigured: backendConfigured,
          deviceIdentityService: _FakeDeviceIdentityService(deviceId),
          appEnvironmentService: _FakeAppEnvironmentService(
            version: appVersion,
            isIos: isIos,
          ),
          configCacheService: configCache,
          serverTimeSync: serverTimeSync,
        ),
      ),
    ],
    child: const KomApp(),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('SemverComparator evaluates forced, optional, and up-to-date versions', () {
    expect(
      SemverComparator.evaluate(
        currentVersion: '1.0.0+1',
        minSupportedVersion: '1.2.0',
        latestVersion: '1.3.0',
      ),
      UpdateRequirement.forced,
    );
    expect(
      SemverComparator.evaluate(
        currentVersion: '1.2.0',
        minSupportedVersion: '1.2.0',
        latestVersion: '1.3.0',
      ),
      UpdateRequirement.optional,
    );
    expect(
      SemverComparator.evaluate(
        currentVersion: '1.3.0',
        minSupportedVersion: '1.2.0',
        latestVersion: '1.3.0',
      ),
      UpdateRequirement.none,
    );
  });

  test('ServerTimeSync computes UTC clock offset and countdown accurately', () {
    final ServerTimeSync sync = ServerTimeSync();
    final DateTime deviceUtc = DateTime.utc(2026, 11, 22, 18, 0, 0);
    final DateTime serverUtc = DateTime.utc(2026, 11, 22, 18, 5, 30);

    sync.syncWithServerUtc(serverUtc, deviceUtcNow: deviceUtc);
    expect(sync.state.isSynced, isTrue);
    expect(sync.state.offset, const Duration(minutes: 5, seconds: 30));
    expect(
      formatCountdown(
        const Duration(hours: 2, minutes: 4, seconds: 9),
        isArabic: true,
      ),
      '02:04:09',
    );
  });

  test('SharedPreferencesConfigCache persists active_config_version', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferencesConfigCache cache = SharedPreferencesConfigCache();
    expect(await cache.readActiveConfigVersion(), isNull);
    await cache.writeActiveConfigVersion('2026.11.2');
    expect(await cache.readActiveConfigVersion(), '2026.11.2');
  });

  testWidgets('Boot completes 0-100% pipeline and lands on HqCityScreen', (
    WidgetTester tester,
  ) async {
    final _FakeBootRepository repo = _FakeBootRepository(
      settings: _defaultSettings(activeConfigVersion: 'v2.4.0'),
      serverNowUtc: DateTime.now().toUtc().add(const Duration(seconds: 42)),
    );
    final _InMemoryConfigCacheService cache = _InMemoryConfigCacheService();
    final ServerTimeSync timeSync = ServerTimeSync();

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: timeSync,
      ),
    );

    await _pumpBootFrames(tester);

    expect(find.byType(HqCityScreen), findsOneWidget);
    expect(find.byKey(const Key('hud_power_crest')), findsOneWidget);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(HqCityScreen)),
    );
    expect(
      container.read(bootControllerProvider).playerProfile?.displayName,
      'شركة النخبة القابضة',
    );
    expect(cache.storedVersion, 'v2.4.0');
    expect(timeSync.state.isSynced, isTrue);

    await repo.closeControllers();
  });

  testWidgets('Maintenance blocks non-whitelisted device and lets whitelisted device pass', (
    WidgetTester tester,
  ) async {
    final DateTime endsAt = DateTime.now().toUtc().add(const Duration(minutes: 15));
    final _FakeBootRepository repo = _FakeBootRepository(
      settings: _defaultSettings(
        isMaintenance: true,
        maintenanceEndsAt: endsAt,
        whitelistedDevices: <String>['admin-dev-99'],
      ),
      serverNowUtc: DateTime.now().toUtc(),
    );
    final _InMemoryConfigCacheService cache = _InMemoryConfigCacheService();

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
        deviceId: 'player-dev-01',
      ),
    );
    await _pumpBootFrames(tester);

    expect(find.byType(MaintenanceGateDialog), findsOneWidget);
    expect(find.text('player-dev-01'), findsOneWidget);
    expect(find.byType(HqCityScreen), findsNothing);

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
        deviceId: 'admin-dev-99',
      ),
    );
    await _pumpBootFrames(tester);

    expect(find.byType(HqCityScreen), findsOneWidget);

    await repo.closeControllers();
  });

  testWidgets('Forced Android update blocks and optional iOS update can be skipped', (
    WidgetTester tester,
  ) async {
    final _FakeBootRepository repo = _FakeBootRepository(
      settings: _defaultSettings(
        androidMinVersion: '2.0.0',
        androidLatestVersion: '2.1.0',
        iosMinVersion: '1.0.0',
        iosLatestVersion: '1.5.0',
      ),
      serverNowUtc: DateTime.now().toUtc(),
    );
    final _InMemoryConfigCacheService cache = _InMemoryConfigCacheService();

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
        appVersion: '1.0.0',
        isIos: false,
      ),
    );
    await _pumpBootFrames(tester);

    expect(find.byType(UpdateGateDialog), findsOneWidget);
    expect(find.text('تحديث إجباري'), findsOneWidget);
    expect(find.text('لاحقاً'), findsNothing);

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
        appVersion: '1.0.0',
        isIos: true,
      ),
    );
    await _pumpBootFrames(tester);

    expect(find.byType(UpdateGateDialog), findsOneWidget);
    expect(find.text('تحديث جديد متاح'), findsOneWidget);
    expect(find.text('لاحقاً'), findsOneWidget);

    await tester.tap(find.text('لاحقاً'));
    await _pumpBootFrames(tester);

    expect(find.byType(HqCityScreen), findsOneWidget);

    await repo.closeControllers();
  });

  testWidgets('Active ban blocks with reason and copy button; mute does not block', (
    WidgetTester tester,
  ) async {
    final _FakeBootRepository repo = _FakeBootRepository(
      settings: _defaultSettings(),
      serverNowUtc: DateTime.now().toUtc(),
      sanctions: <PlayerSanction>[
        const PlayerSanction(
          id: 's-1',
          userId: 'user-12345678-uuid',
          sanctionType: 'ban',
          reason: 'استخدام برمجيات مخالفة',
          isActive: true,
        ),
      ],
    );
    final _InMemoryConfigCacheService cache = _InMemoryConfigCacheService();

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
      ),
    );
    await _pumpBootFrames(tester);

    expect(find.byType(BanGateDialog), findsOneWidget);
    expect(find.text('استخدام برمجيات مخالفة'), findsOneWidget);
    expect(find.text('نسخ رقم الحساب'), findsOneWidget);
    expect(find.text('حظر دائم'), findsOneWidget);

    repo.sanctions = <PlayerSanction>[
      const PlayerSanction(
        id: 's-2',
        userId: 'user-12345678-uuid',
        sanctionType: 'mute',
        reason: 'كتم مؤقت في الدردشة',
        isActive: true,
      ),
    ];

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
      ),
    );
    await _pumpBootFrames(tester);

    expect(find.byType(HqCityScreen), findsOneWidget);

    await repo.closeControllers();
  });

  testWidgets('Realtime Live Kick returns player from HQ City to Boot on maintenance or ban', (
    WidgetTester tester,
  ) async {
    final _FakeBootRepository repo = _FakeBootRepository(
      settings: _defaultSettings(),
      serverNowUtc: DateTime.now().toUtc(),
    );
    final _InMemoryConfigCacheService cache = _InMemoryConfigCacheService();

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
      ),
    );
    await _pumpBootFrames(tester);
    expect(find.byType(HqCityScreen), findsOneWidget);

    repo.settingsStream.add(
      _defaultSettings(
        isMaintenance: true,
        maintenanceEndsAt: DateTime.now().toUtc().add(const Duration(minutes: 10)),
      ),
    );
    await _pumpBootFrames(tester);

    expect(find.byType(MaintenanceGateDialog), findsOneWidget);
    expect(find.byType(HqCityScreen), findsNothing);

    repo.settings = _defaultSettings(isMaintenance: false);
    await tester.ensureVisible(find.text('إعادة المحاولة'));
    await tester.tap(find.text('إعادة المحاولة'));
    await _pumpBootFrames(tester);
    expect(find.byType(HqCityScreen), findsOneWidget);

    repo.sanctionsStream.add(
      const PlayerSanction(
        id: 'live-ban-1',
        userId: 'user-12345678-uuid',
        sanctionType: 'ban',
        reason: 'إيقاف فوري من لوحة الإدارة',
        isActive: true,
      ),
    );
    await _pumpBootFrames(tester);

    expect(find.byType(BanGateDialog), findsOneWidget);
    expect(find.text('إيقاف فوري من لوحة الإدارة'), findsOneWidget);

    await repo.closeControllers();
  });

  testWidgets('Missing config and network outage render actionable gate panels', (
    WidgetTester tester,
  ) async {
    final _FakeBootRepository repo = _FakeBootRepository(
      settings: _defaultSettings(),
      serverNowUtc: DateTime.now().toUtc(),
      failSettingsWithOffline: true,
    );
    final _InMemoryConfigCacheService cache = _InMemoryConfigCacheService();

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
        backendConfigured: false,
      ),
    );
    await _pumpBootFrames(tester);
    expect(find.byType(BootErrorPanel), findsOneWidget);
    expect(find.text('إعدادات البيئة غير مهيأة'), findsOneWidget);

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        configCache: cache,
        serverTimeSync: ServerTimeSync(),
        backendConfigured: true,
      ),
    );
    await _pumpBootFrames(tester);
    expect(find.byType(BootErrorPanel), findsOneWidget);
    expect(find.text('تعذر الاتصال بالخادم'), findsOneWidget);

    repo.failSettingsWithOffline = false;
    await tester.ensureVisible(find.text('إعادة المحاولة'));
    await tester.tap(find.text('إعادة المحاولة'));
    await _pumpBootFrames(tester);
    expect(find.byType(HqCityScreen), findsOneWidget);

    await repo.closeControllers();
  });
}
