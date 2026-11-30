import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/industrial_supply.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/hq/presentation/hq_city_screen.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/projects_quick_sheet.dart';
import 'package:kom/core/network/device_identity_service.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-hq-test';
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
      _initialProfile;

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

const PlayerProfile _initialProfile = PlayerProfile(
  id: 'player-1',
  accountCode: 'KOM-PLAYER01',
  displayName: 'مجموعة المجد القابضة',
  hqLevel: 1,
  cash: 50000,
  food: 40000,
  iron: 30000,
  oil: 20000,
  bullion: 120,
  powerScore: 1450,
);

class _FakeHqRepository implements HqRepository {
  _FakeHqRepository({
    PlayerProfile profile = _initialProfile,
    int initialParentHqLevel = 1,
  }) : currentProfile = profile {
    buildings = BuildingCatalog.starterBuildings.map((BuildingDefinition def) {
      return PlayerBuilding(
        id: 'id-${def.buildingKey}',
        userId: profile.id,
        buildingKey: def.buildingKey,
        level: def.buildingKey == 'parent_hq' ? initialParentHqLevel : 1,
      );
    }).toList();
  }

  PlayerProfile currentProfile;
  late List<PlayerBuilding> buildings;
  int initializeCalls = 0;
  int completedSyncCalls = 0;
  String? lastIdempotencyKey;
  Completer<UpgradeRpcResult>? pendingUpgradeCompleter;
  String? lastConstructIdempotencyKey;
  String? lastConstructedBuildingKey;
  Completer<UpgradeRpcResult>? pendingConstructCompleter;
  String? lastOperatingAction;
  String? lastOperatingIdempotencyKey;
  String? lastOperatingBuildingKey;
  int? lastHireCount;
  int? lastRestockHours;
  Completer<UpgradeRpcResult>? pendingOperatingCompleter;
  DateTime? fakeServerNowUtc;
  Map<String, PlayerIndustrialSector> industrialSectors =
      <String, PlayerIndustrialSector>{};
  String? lastIndustrialAction;
  String? lastIndustrialBuildingKey;
  int? lastIndustrialStageIndex;
  String? lastIndustrialIdempotencyKey;
  Completer<UpgradeRpcResult>? pendingIndustrialCompleter;
  Map<String, PlayerMegaHub> megaHubs = <String, PlayerMegaHub>{};
  String? lastMegaHubAction;
  String? lastMegaHubBuildingKey;
  int? lastMegaHubTrackIndex;
  int? lastDarkMatterAmount;
  String? lastDarkMatterTarget;
  String? lastMegaHubIdempotencyKey;
  Completer<UpgradeRpcResult>? pendingMegaHubCompleter;
  final StreamController<void> changesController =
      StreamController<void>.broadcast();

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    initializeCalls++;
    return CitySnapshot(
      profile: currentProfile,
      buildings: List<PlayerBuilding>.from(buildings),
      industrialSectors: Map<String, PlayerIndustrialSector>.from(
        industrialSectors,
      ),
      megaHubs: Map<String, PlayerMegaHub>.from(megaHubs),
    );
  }

  @override
  Future<CitySnapshot> refreshCity(String userId) async {
    return CitySnapshot(
      profile: currentProfile,
      buildings: List<PlayerBuilding>.from(buildings),
      industrialSectors: Map<String, PlayerIndustrialSector>.from(
        industrialSectors,
      ),
      megaHubs: Map<String, PlayerMegaHub>.from(megaHubs),
    );
  }

  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingUpgradeCompleter;
    if (completer != null) {
      return completer.future;
    }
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
    lastConstructIdempotencyKey = idempotencyKey;
    lastConstructedBuildingKey = buildingKey;
    final Completer<UpgradeRpcResult>? completer = pendingConstructCompleter;
    if (completer != null) {
      return completer.future;
    }
    final bool exists = buildings.any(
      (PlayerBuilding item) => item.buildingKey == buildingKey,
    );
    if (!exists) {
      buildings.add(
        PlayerBuilding(
          id: 'id-$buildingKey',
          userId: userId,
          buildingKey: buildingKey,
          level: 1,
        ),
      );
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async {
    lastOperatingAction = 'collect_building_income';
    lastOperatingIdempotencyKey = idempotencyKey;
    lastOperatingBuildingKey = building.buildingKey;
    final Completer<UpgradeRpcResult>? completer = pendingOperatingCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      collectedCash: 0,
      updatedSnapshot: await refreshCity(building.userId),
    );
  }

  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) async {
    lastOperatingAction = 'collect_all_buildings_income';
    lastOperatingIdempotencyKey = idempotencyKey;
    lastOperatingBuildingKey = '_all';
    final Completer<UpgradeRpcResult>? completer = pendingOperatingCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      collectedCash: 0,
      buildingsCollectedCount: 0,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) async {
    lastOperatingAction = 'hire_building_workers';
    lastOperatingIdempotencyKey = idempotencyKey;
    lastOperatingBuildingKey = building.buildingKey;
    lastHireCount = count;
    final Completer<UpgradeRpcResult>? completer = pendingOperatingCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(building.userId),
    );
  }

  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) async {
    lastOperatingAction = 'restock_building_supply';
    lastOperatingIdempotencyKey = idempotencyKey;
    lastOperatingBuildingKey = building.buildingKey;
    lastRestockHours = hours;
    final Completer<UpgradeRpcResult>? completer = pendingOperatingCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(building.userId),
    );
  }

  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async {
    lastOperatingAction = 'unlock_building_franchise';
    lastOperatingIdempotencyKey = idempotencyKey;
    lastOperatingBuildingKey = building.buildingKey;
    final Completer<UpgradeRpcResult>? completer = pendingOperatingCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(building.userId),
    );
  }

  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    lastIndustrialAction = 'unlock_industrial_sector';
    lastIndustrialBuildingKey = buildingKey;
    lastIndustrialIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingIndustrialCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  }) async {
    lastIndustrialAction = 'upgrade_industrial_stage';
    lastIndustrialBuildingKey = buildingKey;
    lastIndustrialStageIndex = stageIndex;
    lastIndustrialIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingIndustrialCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    lastIndustrialAction = 'start_industrial_export_batch';
    lastIndustrialBuildingKey = buildingKey;
    lastIndustrialIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingIndustrialCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    lastIndustrialAction = 'claim_industrial_export_batch';
    lastIndustrialBuildingKey = buildingKey;
    lastIndustrialIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingIndustrialCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      collectedCash: 0,
      collectedBullion: 0,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  }) async {
    lastMegaHubAction = 'upgrade_mega_hub_track';
    lastMegaHubBuildingKey = buildingKey;
    lastMegaHubTrackIndex = trackIndex;
    lastMegaHubIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingMegaHubCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    lastMegaHubAction = 'start_mega_hub_mission';
    lastMegaHubBuildingKey = buildingKey;
    lastMegaHubIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingMegaHubCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    lastMegaHubAction = 'claim_mega_hub_mission';
    lastMegaHubBuildingKey = buildingKey;
    lastMegaHubIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingMegaHubCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      collectedCash: 0,
      collectedBullion: 0,
      collectedDarkMatter: 0,
      updatedSnapshot: await refreshCity(userId),
    );
  }

  @override
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  }) async {
    lastMegaHubAction = 'convert_dark_matter';
    lastDarkMatterAmount = amount;
    lastDarkMatterTarget = target;
    lastMegaHubIdempotencyKey = idempotencyKey;
    final Completer<UpgradeRpcResult>? completer = pendingMegaHubCompleter;
    if (completer != null) {
      return completer.future;
    }
    return UpgradeRpcResult(
      success: true,
      collectedCash: 0,
      collectedBullion: 0,
      updatedSnapshot: await refreshCity(userId),
    );
  }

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
    completedSyncCalls++;
    buildings = buildings.map((PlayerBuilding b) {
      if (b.upgradeEndsAt != null) {
        return PlayerBuilding(
          id: b.id,
          userId: b.userId,
          buildingKey: b.buildingKey,
          level: b.targetLevel ?? (b.level + 1),
        );
      }
      return b;
    }).toList();
    return refreshCity(userId);
  }

  @override
  Stream<void> watchCityChanges(String userId) => changesController.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> disposeTest() async {
    await changesController.close();
  }
}

Widget _buildHqHarness({
  required _FakeHqRepository repo,
  required ServerTimeSync serverTimeSync,
}) {
  final BootController bootController = BootController(
    repository: _StubBootRepo(),
    isBackendConfigured: true,
    deviceIdentityService: _StubDeviceService(),
    appEnvironmentService: _StubEnvService(),
    configCacheService: _StubConfigCache(),
    serverTimeSync: serverTimeSync,
  );
  bootController.state = const BootState(
    progress: 1.0,
    stage: BootStage.ready,
    gateStatus: BootGateStatus.ready,
    playerProfile: _initialProfile,
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => serverTimeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      hqRepositoryProvider.overrideWithValue(repo),
      hqControllerProvider.overrideWith(
        (Ref _) => HqController(
          repository: repo,
          serverTimeSync: serverTimeSync,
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
          home: const HqCityScreen(),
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

  test('BuildingCatalog defines parent_hq and exact 6 starter projects up to Lv 30', () {
    expect(BuildingCatalog.maxBuildingLevel, 30);
    expect(BuildingCatalog.starterBuildings.length, 7);
    expect(
      BuildingCatalog.starterBuildings.map((BuildingDefinition d) => d.buildingKey),
      <String>[
        'parent_hq',
        'kiosk',
        'coffee_cart',
        'farm',
        'supermarket',
        'software_company',
        'shipping_company',
      ],
    );

    final UpgradePreview lv1 = BuildingCatalog.estimateNextUpgrade(
      BuildingCatalog.byKey('parent_hq'),
      1,
    );
    final UpgradePreview lv26 = BuildingCatalog.estimateNextUpgrade(
      BuildingCatalog.byKey('parent_hq'),
      26,
    );
    expect(lv1.targetLevel, 2);
    expect(lv1.cashCost, 1200);
    expect(lv26.durationSeconds, greaterThan(lv1.durationSeconds));
  });

  test('NumberFormatter formats compact and full values cleanly', () {
    expect(NumberFormatter.compact(14800000), '14.8M');
    expect(NumberFormatter.compact(1450000), '1.45M');
    expect(NumberFormatter.compact(85000), '85K');
    expect(NumberFormatter.compact(2450), '2,450');
    expect(NumberFormatter.full(50000), '50,000');
  });

  testWidgets('HQ screen auto-initializes 7 buildings and renders Night Metropolis HUD', (
    WidgetTester tester,
  ) async {
    final _FakeHqRepository repo = _FakeHqRepository();
    final ServerTimeSync timeSync = ServerTimeSync();

    await tester.pumpWidget(_buildHqHarness(repo: repo, serverTimeSync: timeSync));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(repo.initializeCalls, 1);
    expect(find.text('مقر 1'), findsOneWidget);
    expect(find.text('50K'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('القوة 1,450'), findsOneWidget);
    expect(find.text('البناء متاح'), findsOneWidget);
    expect(find.byKey(const Key('dock_projects_button')), findsOneWidget);
    expect(find.text('VIP 1'), findsOneWidget);
    expect(find.byKey(const Key('dock_heroes_button')), findsOneWidget);
    expect(find.byKey(const Key('dock_bag_button')), findsOneWidget);
    expect(find.byKey(const Key('dock_mail_button')), findsOneWidget);
    expect(find.byKey(const Key('dock_alliance_button')), findsOneWidget);
    expect(find.text('الخريطة'), findsOneWidget);

    expect(find.byKey(const Key('building_node_parent_hq')), findsOneWidget);
    expect(find.byKey(const Key('building_node_farm')), findsOneWidget);

    await repo.disposeTest();
  });

  testWidgets('Project building cannot exceed Parent HQ level in upgrade sheet', (
    WidgetTester tester,
  ) async {
    final _FakeHqRepository repo = _FakeHqRepository(initialParentHqLevel: 1);
    repo.buildings.add(
      const PlayerBuilding(
        id: 'id-storage',
        userId: 'player-1',
        buildingKey: 'storage',
        level: 1,
      ),
    );
    final ServerTimeSync timeSync = ServerTimeSync();

    await tester.pumpWidget(_buildHqHarness(repo: repo, serverTimeSync: timeSync));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const Key('building_node_storage')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('radial_action_upgrade')), findsOneWidget);
    await tester.tap(find.byKey(const Key('radial_action_upgrade')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(BuildingUpgradeSheet), findsOneWidget);
    expect(
      find.text('لا يمكن تجاوز مستوى الشركة الأم — قم بترقية الشركة الأم أولاً.'),
      findsOneWidget,
    );

    final KomPrimaryButton button = tester.widget<KomPrimaryButton>(
      find.byKey(const Key('confirm_upgrade_button')),
    );
    expect(button.onPressed, isNull);

    await repo.disposeTest();
  });

  testWidgets(
    'start_building_upgrade uses idempotency_key, performs zero fake mutations, and runs synced UTC countdown',
    (WidgetTester tester) async {
      final _FakeHqRepository repo = _FakeHqRepository();
      DateTime fakeDeviceUtc = DateTime.utc(2026, 11, 22, 18, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(
        clock: () => fakeDeviceUtc,
      );
      final DateTime skewedServerUtc =
          fakeDeviceUtc.add(const Duration(minutes: 5));
      timeSync.syncWithServerUtc(
        skewedServerUtc,
        deviceUtcNow: fakeDeviceUtc,
      );

      final Completer<UpgradeRpcResult> completer = Completer<UpgradeRpcResult>();
      repo.pendingUpgradeCompleter = completer;

      await tester.pumpWidget(
        _buildHqHarness(repo: repo, serverTimeSync: timeSync),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byKey(const Key('building_node_parent_hq')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('radial_action_upgrade')), findsOneWidget);
      await tester.tap(find.byKey(const Key('radial_action_upgrade')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BuildingUpgradeSheet), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('confirm_upgrade_button')));
      await tester.tap(find.byKey(const Key('confirm_upgrade_button')));
      await tester.pump();

      expect(find.text('50K'), findsOneWidget);
      expect(repo.lastIdempotencyKey, isNotNull);
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(repo.lastIdempotencyKey!),
        isTrue,
      );

      final DateTime startedUtc = timeSync.nowUtc;
      final DateTime endsUtc = startedUtc.add(const Duration(seconds: 125));
      repo.currentProfile = const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 1,
        cash: 48800,
        food: 39520,
        iron: 30000,
        oil: 20000,
        bullion: 120,
        powerScore: 1450,
      );
      repo.buildings = repo.buildings.map((PlayerBuilding b) {
        if (b.buildingKey == 'parent_hq') {
          return b.copyWith(
            isUpgradingFlag: true,
            targetLevel: 2,
            upgradeStartedAt: startedUtc,
            upgradeEndsAt: endsUtc,
          );
        }
        return b;
      }).toList();

      completer.complete(
        UpgradeRpcResult(
          success: true,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('48.8K'), findsOneWidget);
      expect(find.text('00:02:05'), findsWidgets);

      fakeDeviceUtc = fakeDeviceUtc.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('00:02:03'), findsWidgets);

      fakeDeviceUtc = fakeDeviceUtc.add(const Duration(seconds: 123));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.completedSyncCalls, greaterThanOrEqualTo(1));
      expect(find.text('المستوى 2 / 30'), findsOneWidget);

      await repo.disposeTest();
    },
  );

  testWidgets('ProjectsQuickSheet opens from dock and displays busy queue guard when another building upgrades', (
    WidgetTester tester,
  ) async {
    final _FakeHqRepository repo = _FakeHqRepository(initialParentHqLevel: 3);
    final ServerTimeSync timeSync = ServerTimeSync();
    final DateTime nowUtc = timeSync.nowUtc;
    repo.buildings = repo.buildings.map((PlayerBuilding b) {
      if (b.buildingKey == 'kiosk') {
        return b.copyWith(
          isUpgradingFlag: true,
          targetLevel: 2,
          upgradeStartedAt: nowUtc.subtract(const Duration(seconds: 10)),
          upgradeEndsAt: nowUtc.add(const Duration(minutes: 4)),
        );
      }
      return b;
    }).toList();

    await tester.pumpWidget(_buildHqHarness(repo: repo, serverTimeSync: timeSync));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const Key('dock_projects_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ProjectsQuickSheet), findsOneWidget);
    await tester.tap(find.text('عربة القهوة').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(BuildingUpgradeSheet), findsOneWidget);
    expect(find.text('مشغول (الكشك)'), findsOneWidget);

    final KomPrimaryButton button = tester.widget<KomPrimaryButton>(
      find.byKey(const Key('confirm_upgrade_button')),
    );
    expect(button.onPressed, isNull);

    await repo.disposeTest();
  });

  test('Starter Lv1 gear + Parent HQ Lv1->2 matches 44s & 1,175 cash formula parity with SQL step4_6', () {
    final List<ExecutiveGearItem> starterGear = GearCatalog.slots
        .map(
          (GearSlotDefinition def) => ExecutiveGearItem.fromDefinition(
            userId: 'player-1',
            def: def,
          ),
        )
        .toList();
    final GearBonusSummary bonuses =
        GearBonusCalculator.aggregateEquipped(starterGear);
    expect(bonuses.buildSpeedBonusBps, 290);
    expect(bonuses.costReductionBps, 210);

    final UpgradePreview baseLv1 = BuildingCatalog.estimateNextUpgrade(
      BuildingCatalog.byKey('parent_hq'),
      1,
    );
    expect(baseLv1.targetLevel, 2);
    expect(baseLv1.cashCost, 1200);
    expect(baseLv1.durationSeconds, 45);

    expect(
      GearBonusCalculator.applyBuildSpeedFormula(
        baseLv1.durationSeconds,
        bonuses.buildSpeedBonusPct,
      ),
      44,
    );
    expect(
      GearBonusCalculator.applyCostReductionFormula(
        baseLv1.cashCost,
        bonuses.costReductionPct,
      ),
      1175,
    );

    int prevDuration = baseLv1.durationSeconds;
    for (int lvl = 2; lvl <= 29; lvl++) {
      final UpgradePreview next = BuildingCatalog.estimateNextUpgrade(
        BuildingCatalog.byKey('parent_hq'),
        lvl,
      );
      expect(next.durationSeconds, greaterThanOrEqualTo(prevDuration));
      prevDuration = next.durationSeconds;
    }
  });

  testWidgets(
    'City HUD promotes Forces dock button, labels side medallions, and ticks open upgrade sheet countdown live',
    (WidgetTester tester) async {
      DateTime fakeDeviceUtc = DateTime.utc(2026, 11, 23, 1, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(
        clock: () => fakeDeviceUtc,
      );
      final _FakeHqRepository repo = _FakeHqRepository();
      repo.buildings = repo.buildings.map((PlayerBuilding b) {
        if (b.buildingKey == 'parent_hq') {
          return b.copyWith(
            isUpgradingFlag: true,
            targetLevel: 2,
            upgradeStartedAt: fakeDeviceUtc,
            upgradeEndsAt: fakeDeviceUtc.add(const Duration(seconds: 44)),
          );
        }
        return b;
      }).toList();

      await tester.pumpWidget(
        _buildHqHarness(repo: repo, serverTimeSync: timeSync),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('dock_forces_button')), findsOneWidget);
      expect(find.text('القوات'), findsOneWidget);
      expect(find.text('الأهداف'), findsOneWidget);
      expect(find.byKey(const Key('dock_bag_button')), findsOneWidget);
      expect(find.byKey(const Key('dock_mail_button')), findsOneWidget);
      expect(find.byKey(const Key('dock_heroes_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('building_node_parent_hq')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('radial_action_upgrade')), findsOneWidget);
      await tester.tap(find.byKey(const Key('radial_action_upgrade')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BuildingUpgradeSheet), findsOneWidget);
      expect(
        find.byKey(const Key('upgrade_sheet_live_countdown')),
        findsOneWidget,
      );
      expect(find.text('00:00:44'), findsWidgets);

      fakeDeviceUtc = fakeDeviceUtc.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('00:00:42'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );

  test(
    'BuildingCatalog exposes all 33 playable buildings with strict HQ unlock gates',
    () {
      expect(BuildingCatalog.starterBuildings.length, 7);
      expect(BuildingCatalog.resourceBuildings.length, 3);
      expect(BuildingCatalog.supportPlayableBuildings.length, 5);
      expect(BuildingCatalog.expansionBuildings.length, 14);
      expect(BuildingCatalog.militaryBuildings.length, 4);
      expect(BuildingCatalog.allBuildings.length, 33);

      final Set<String> uniqueKeys = BuildingCatalog.allBuildings
          .map((BuildingDefinition def) => def.buildingKey)
          .toSet();
      expect(uniqueKeys.length, 33);

      for (final BuildingDefinition def in BuildingCatalog.resourceBuildings) {
        expect(def.archetype, BuildingArchetype.resource);
      }
      expect(
        BuildingCatalog.byKey('grain_silo').requiredHqLevel,
        1,
      );
      expect(
        BuildingCatalog.byKey('iron_foundry').requiredHqLevel,
        3,
      );
      expect(
        BuildingCatalog.byKey('oil_extractor').requiredHqLevel,
        6,
      );

      for (final BuildingDefinition def
          in BuildingCatalog.supportPlayableBuildings) {
        expect(def.isSupport, isTrue);
        expect(def.requiredHqLevel, inInclusiveRange(4, 8));
      }

      for (final BuildingDefinition def
          in BuildingCatalog.expansionBuildings) {
        expect(def.isExpansion, isTrue);
        if (def.buildingKey == 'corporate_bank') {
          expect(def.requiredHqLevel, 1);
          expect(def.tier, 1);
        } else {
          expect(def.requiredHqLevel, inInclusiveRange(11, 30));
          expect(def.tier, inInclusiveRange(3, 6));
        }
      }
    },
  );

  testWidgets(
    'ProjectsQuickSheet shows expansion stages and constructs unlocked expansion buildings with idempotency_key',
    (WidgetTester tester) async {
      const PlayerProfile hq11Profile = PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 11,
        cash: 100000,
        food: 85000,
        iron: 75000,
        oil: 65000,
        bullion: 120,
        powerScore: 8400,
      );
      final _FakeHqRepository repo = _FakeHqRepository(
        profile: hq11Profile,
        initialParentHqLevel: 11,
      );
      final DateTime fakeDeviceUtc = DateTime.utc(2026, 11, 23, 2, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(
        clock: () => fakeDeviceUtc,
      );
      final Completer<UpgradeRpcResult> completer =
          Completer<UpgradeRpcResult>();
      repo.pendingConstructCompleter = completer;

      await tester.pumpWidget(
        _buildHqHarness(repo: repo, serverTimeSync: timeSync),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byKey(const Key('dock_projects_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ProjectsQuickSheet), findsOneWidget);
      final Finder sheetScrollable = find.descendant(
        of: find.byType(ProjectsQuickSheet),
        matching: find.byType(Scrollable),
      );

      await tester.dragUntilVisible(
        find.byKey(const Key('construct_import_export')),
        sheetScrollable,
        const Offset(0, -300),
      );
      await tester.pump();

      expect(find.text('المشاريع التوسعية: مرحلة 11–15'), findsOneWidget);
      expect(
        find.byKey(const Key('expansion_building_import_export')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('construct_import_export')),
      );
      await tester.tap(find.byKey(const Key('construct_import_export')));
      await tester.pump();

      expect(repo.lastConstructedBuildingKey, 'import_export');
      expect(repo.lastConstructIdempotencyKey, isNotNull);
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(repo.lastConstructIdempotencyKey!),
        isTrue,
      );
      // Zero optimistic cash deduction before server response.
      expect(find.text('100K'), findsOneWidget);

      await tester.dragUntilVisible(
        find.text('المشاريع التوسعية: مرحلة 26–30'),
        sheetScrollable,
        const Offset(0, -350),
      );
      await tester.pump();
      expect(find.text('المشاريع التوسعية: مرحلة 26–30'), findsOneWidget);

      repo.currentProfile = const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 11,
        cash: 82000,
        food: 77000,
        iron: 68000,
        oil: 61000,
        bullion: 120,
        powerScore: 8650,
      );
      repo.buildings.add(
        const PlayerBuilding(
          id: 'id-import_export',
          userId: 'player-1',
          buildingKey: 'import_export',
          level: 1,
        ),
      );
      completer.complete(
        UpgradeRpcResult(
          success: true,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('82K'), findsOneWidget);
      expect(find.byKey(const Key('construct_import_export')), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );

  test(
    'OperatingEconomyCalculator enforces supply stop, storage cap, HR worker cap, and Level 10 franchise across all 20 revenue buildings and 3 passive resource buildings',
    () {
      expect(OperatingEconomyCatalog.defaults.length, 23);
      final List<BuildingEconomyConfig> cashRevenueConfigs =
          OperatingEconomyCatalog.defaults
              .where(
                (BuildingEconomyConfig c) =>
                    c.outputResource == GameResourceType.cash,
              )
              .toList();
      final List<BuildingEconomyConfig> passiveResourceConfigs =
          OperatingEconomyCatalog.defaults
              .where(
                (BuildingEconomyConfig c) =>
                    c.outputResource != GameResourceType.cash,
              )
              .toList();
      expect(cashRevenueConfigs.length, 20);
      expect(passiveResourceConfigs.length, 3);
      final DateTime nowUtc = DateTime.utc(2026, 11, 23, 12, 0, 0);

      int franchiseCount = 0;
      for (final BuildingEconomyConfig cfg in cashRevenueConfigs) {
        if (cfg.franchiseEligible) {
          franchiseCount++;
        }
        final BuildingOperatingMetrics lv1 =
            OperatingEconomyCalculator.computeMetrics(
          building: PlayerBuilding(
            id: 'b-${cfg.buildingKey}',
            userId: 'player-1',
            buildingKey: cfg.buildingKey,
            level: 1,
            workersCount: 0,
            supplySecondsRemaining: 21600,
            lastCollectedAt: nowUtc.subtract(const Duration(hours: 2)),
          ),
          config: cfg,
          globalConfig: EconomyGlobalConfig.defaults,
          hrOfficeLevel: 0,
          storageLevel: 0,
          serverNowUtc: nowUtc,
        );
        expect(lv1.isRevenueBuilding, isTrue);
        expect(lv1.netProfitPerHour, greaterThan(0), reason: cfg.buildingKey);
        expect(lv1.supplyCostPerHour, greaterThan(0), reason: cfg.buildingKey);

        final BuildingOperatingMetrics lv30 =
            OperatingEconomyCalculator.computeMetrics(
          building: PlayerBuilding(
            id: 'b-${cfg.buildingKey}',
            userId: 'player-1',
            buildingKey: cfg.buildingKey,
            level: 30,
            workersCount: 50,
            supplySecondsRemaining: 21600,
            lastCollectedAt: nowUtc.subtract(const Duration(hours: 2)),
          ),
          config: cfg,
          globalConfig: EconomyGlobalConfig.defaults,
          hrOfficeLevel: 10,
          storageLevel: 10,
          serverNowUtc: nowUtc,
        );
        expect(lv30.maxWorkers, 50);
        expect(lv30.workerMultiplier, closeTo(4.5, 0.001));
        expect(lv30.netProfitPerHour, greaterThan(lv1.netProfitPerHour));
      }
      expect(franchiseCount, 5);

      for (final BuildingEconomyConfig resCfg in passiveResourceConfigs) {
        final BuildingOperatingMetrics passive =
            OperatingEconomyCalculator.computeMetrics(
          building: PlayerBuilding(
            id: 'b-${resCfg.buildingKey}',
            userId: 'player-1',
            buildingKey: resCfg.buildingKey,
            level: 1,
            workersCount: 0,
            supplySecondsRemaining: 0,
            lastCollectedAt: nowUtc.subtract(const Duration(hours: 2)),
          ),
          config: resCfg,
          globalConfig: EconomyGlobalConfig.defaults,
          hrOfficeLevel: 0,
          storageLevel: 0,
          serverNowUtc: nowUtc,
        );
        expect(passive.isPassiveResourceBuilding, isTrue);
        expect(passive.isSupplyDepleted, isFalse);
        expect(passive.supplyCostPerHour, 0);
        expect(passive.netProfitPerHour, greaterThan(0));
        expect(passive.accruedCash, passive.netProfitPerHour * 2);
      }

      final BuildingEconomyConfig kioskCfg =
          OperatingEconomyCatalog.defaultsByKey['kiosk']!;
      final BuildingOperatingMetrics depleted =
          OperatingEconomyCalculator.computeMetrics(
        building: PlayerBuilding(
          id: 'b-kiosk',
          userId: 'player-1',
          buildingKey: 'kiosk',
          level: 1,
          workersCount: 0,
          supplySecondsRemaining: 0,
          lastCollectedAt: nowUtc.subtract(const Duration(hours: 4)),
        ),
        config: kioskCfg,
        globalConfig: EconomyGlobalConfig.defaults,
        hrOfficeLevel: 0,
        storageLevel: 0,
        serverNowUtc: nowUtc,
      );
      expect(depleted.isSupplyDepleted, isTrue);
      expect(depleted.payableSeconds, 0);
      expect(depleted.accruedCash, 0);

      final BuildingOperatingMetrics capped =
          OperatingEconomyCalculator.computeMetrics(
        building: PlayerBuilding(
          id: 'b-kiosk',
          userId: 'player-1',
          buildingKey: 'kiosk',
          level: 1,
          workersCount: 0,
          supplySecondsRemaining: 12 * 3600,
          lastCollectedAt: nowUtc.subtract(const Duration(hours: 15)),
        ),
        config: kioskCfg,
        globalConfig: EconomyGlobalConfig.defaults,
        hrOfficeLevel: 5,
        storageLevel: 0,
        serverNowUtc: nowUtc,
      );
      expect(capped.storageCapHours, 8);
      expect(capped.payableSeconds, 8 * 3600);
      expect(capped.remainingSupplySeconds, 4 * 3600);
      expect(capped.accruedCash, capped.netProfitPerHour * 8);
      expect(capped.maxWorkers, 15);

      final BuildingOperatingMetrics withStorageBonus =
          OperatingEconomyCalculator.computeMetrics(
        building: PlayerBuilding(
          id: 'b-kiosk',
          userId: 'player-1',
          buildingKey: 'kiosk',
          level: 10,
          franchiseUnlocked: true,
          supplySecondsRemaining: 21600,
          lastCollectedAt: nowUtc,
        ),
        config: kioskCfg,
        globalConfig: EconomyGlobalConfig.defaults,
        hrOfficeLevel: 0,
        storageLevel: 8,
        serverNowUtc: nowUtc,
      );
      expect(withStorageBonus.storageCapHours, 14);
      final BuildingOperatingMetrics withoutFranchise =
          OperatingEconomyCalculator.computeMetrics(
        building: PlayerBuilding(
          id: 'b-kiosk',
          userId: 'player-1',
          buildingKey: 'kiosk',
          level: 10,
          franchiseUnlocked: false,
          supplySecondsRemaining: 21600,
          lastCollectedAt: nowUtc,
        ),
        config: kioskCfg,
        globalConfig: EconomyGlobalConfig.defaults,
        hrOfficeLevel: 0,
        storageLevel: 8,
        serverNowUtc: nowUtc,
      );
      expect(
        withStorageBonus.grossRevenuePerHour,
        greaterThan(withoutFranchise.grossRevenuePerHour),
      );
    },
  );

  testWidgets(
    'BuildingUpgradeSheet exposes Operations tab strictly for revenue buildings and hires workers with idempotency_key and zero optimistic cash',
    (WidgetTester tester) async {
      final DateTime fakeDeviceUtc = DateTime.utc(2026, 11, 23, 10, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(
        clock: () => fakeDeviceUtc,
      );
      final _FakeHqRepository repo = _FakeHqRepository(initialParentHqLevel: 6);
      repo.buildings = repo.buildings.map((PlayerBuilding b) {
        if (b.buildingKey == 'corporate_bank') {
          return b.copyWith(
            workersCount: 2,
            supplySecondsRemaining: 21600,
            lastCollectedAt: fakeDeviceUtc.subtract(const Duration(hours: 2)),
          );
        }
        return b;
      }).toList();
      repo.buildings.add(
        const PlayerBuilding(
          id: 'id-storage',
          userId: 'player-1',
          buildingKey: 'storage',
          level: 2,
        ),
      );
      repo.buildings.add(
        PlayerBuilding(
          id: 'id-corporate_bank',
          userId: 'player-1',
          buildingKey: 'corporate_bank',
          level: 1,
          workersCount: 2,
          supplySecondsRemaining: 21600,
          lastCollectedAt: fakeDeviceUtc.subtract(const Duration(hours: 2)),
        ),
      );

      await tester.pumpWidget(
        _buildHqHarness(repo: repo, serverTimeSync: timeSync),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Parent HQ must stay single-purpose without Operations tab.
      await tester.tap(find.byKey(const Key('building_node_parent_hq')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('radial_action_upgrade')), findsOneWidget);
      await tester.tap(find.byKey(const Key('radial_action_upgrade')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(BuildingUpgradeSheet), findsOneWidget);
      expect(find.byKey(const Key('building_tab_operations')), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Bank (revenue building) shows both Upgrade and Operations tabs.
      await tester.tap(find.byKey(const Key('dock_projects_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final Finder sheetList = find.descendant(
        of: find.byType(ProjectsQuickSheet),
        matching: find.byType(Scrollable),
      );
      final Finder bankItem = find.byKey(
        const Key('active_building_corporate_bank'),
      );
      await tester.scrollUntilVisible(
        bankItem,
        240,
        scrollable: sheetList,
      );
      await tester.ensureVisible(bankItem);
      await tester.tap(bankItem);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('building_tab_upgrade')), findsOneWidget);
      expect(find.byKey(const Key('building_tab_operations')), findsOneWidget);

      await tester.tap(find.byKey(const Key('building_tab_operations')));
      await tester.pump();

      expect(
        find.byKey(const Key('collect_building_income_button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('hire_1_worker_button')), findsOneWidget);
      expect(find.byKey(const Key('restock_6h_button')), findsOneWidget);

      final Completer<UpgradeRpcResult> completer =
          Completer<UpgradeRpcResult>();
      repo.pendingOperatingCompleter = completer;

      await tester.ensureVisible(
        find.byKey(const Key('hire_1_worker_button')),
      );
      await tester.tap(find.byKey(const Key('hire_1_worker_button')));
      await tester.pump();

      expect(repo.lastOperatingAction, 'hire_building_workers');
      expect(repo.lastOperatingBuildingKey, 'corporate_bank');
      expect(repo.lastHireCount, 1);
      expect(repo.lastOperatingIdempotencyKey, isNotNull);
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(repo.lastOperatingIdempotencyKey!),
        isTrue,
      );
      // Zero optimistic cash mutation while server confirmation is pending.
      expect(find.text('50K'), findsOneWidget);

      repo.currentProfile = const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 6,
        cash: 49929,
        bullion: 120,
        powerScore: 1450,
      );
      repo.buildings = repo.buildings.map((PlayerBuilding b) {
        if (b.buildingKey == 'corporate_bank') {
          return b.copyWith(
            workersCount: 3,
            lastCollectedAt: fakeDeviceUtc,
          );
        }
        return b;
      }).toList();
      completer.complete(
        UpgradeRpcResult(
          success: true,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('operating_workers_count_value')),
            )
            .data,
        contains('3 / 10'),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );

  testWidgets(
    'ProjectsQuickSheet Collect All gathers accrued city earnings atomically with idempotency_key',
    (WidgetTester tester) async {
      final DateTime fakeDeviceUtc = DateTime.utc(2026, 11, 23, 14, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(
        clock: () => fakeDeviceUtc,
      );
      final _FakeHqRepository repo = _FakeHqRepository(initialParentHqLevel: 3);
      repo.buildings = repo.buildings.map((PlayerBuilding b) {
        if (b.buildingKey == 'kiosk' || b.buildingKey == 'coffee_cart') {
          return b.copyWith(
            supplySecondsRemaining: 21600,
            lastCollectedAt: fakeDeviceUtc.subtract(const Duration(hours: 2)),
          );
        }
        return b;
      }).toList();

      await tester.pumpWidget(
        _buildHqHarness(repo: repo, serverTimeSync: timeSync),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('hud_collect_all_pill')), findsOneWidget);

      await tester.tap(find.byKey(const Key('dock_projects_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ProjectsQuickSheet), findsOneWidget);
      expect(find.byKey(const Key('collect_all_income_button')), findsOneWidget);

      final Completer<UpgradeRpcResult> completer =
          Completer<UpgradeRpcResult>();
      repo.pendingOperatingCompleter = completer;

      await tester.tap(find.byKey(const Key('collect_all_income_button')));
      await tester.pump();

      expect(repo.lastOperatingAction, 'collect_all_buildings_income');
      expect(repo.lastOperatingIdempotencyKey, isNotNull);
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(repo.lastOperatingIdempotencyKey!),
        isTrue,
      );
      expect(find.text('50K'), findsOneWidget);

      repo.currentProfile = const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 3,
        cash: 51000,
        bullion: 120,
        powerScore: 1450,
      );
      repo.buildings = repo.buildings.map((PlayerBuilding b) {
        if (b.buildingKey == 'kiosk' || b.buildingKey == 'coffee_cart') {
          return b.copyWith(
            supplySecondsRemaining: 14400,
            lastCollectedAt: fakeDeviceUtc,
          );
        }
        return b;
      }).toList();
      completer.complete(
        UpgradeRpcResult(
          success: true,
          collectedCash: 1000,
          buildingsCollectedCount: 2,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('51K'), findsOneWidget);
      final KomPrimaryButton collectBtn = tester.widget<KomPrimaryButton>(
        find.byKey(const Key('collect_all_income_button')),
      );
      expect(collectBtn.onPressed, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );

  test(
    'IndustrialSupplyCalculator enforces 5 sector quotas, sequential stage locks, and T_actual = T_base / (1 + B_total)',
    () {
      expect(IndustrialSectorCatalog.defaults.length, 5);
      final Map<String, int> expectedCaps = <String, int>{
        'food_factory': 20,
        'car_factory': 8,
        'chip_factory': 40,
        'petrochemicals': 8,
        'rocket_factory': 12,
      };

      for (final IndustrialSectorConfig cfg
          in IndustrialSectorCatalog.defaults) {
        expect(cfg.containerCapacity, expectedCaps[cfg.buildingKey]);
        const PlayerIndustrialSector sector = PlayerIndustrialSector(
          userId: 'player-1',
          buildingKey: 'food_factory',
          licenseUnlocked: true,
          stage1Level: 1,
          stage2Level: 1,
          stage3Level: 1,
          logisticsLevel: 1,
        );
        final IndustrialBatchQuote baseQuote =
            IndustrialSupplyCalculator.computeBatchQuote(
          config: cfg,
          sector: sector,
          shippingCompanyLevel: 0,
          importExportLevel: 0,
        );
        expect(
          baseQuote.exportPayoutCash,
          greaterThan(baseQuote.effectiveBatchCostCash),
          reason: cfg.buildingKey,
        );

        final IndustrialBatchQuote fastQuote =
            IndustrialSupplyCalculator.computeBatchQuote(
          config: cfg,
          sector: sector.copyWith(logisticsLevel: 4),
          shippingCompanyLevel: 5,
          importExportLevel: 3,
          gearSpeedBonusBps: 500,
        );
        expect(
          fastQuote.effectiveDurationSeconds,
          lessThan(baseQuote.effectiveDurationSeconds),
        );
        expect(
          fastQuote.exportPayoutCash,
          greaterThan(baseQuote.exportPayoutCash),
        );
      }

      final IndustrialSectorConfig foodCfg =
          IndustrialSectorCatalog.defaultsByKey['food_factory']!;
      const PlayerIndustrialSector freshSector = PlayerIndustrialSector(
        userId: 'player-1',
        buildingKey: 'food_factory',
        licenseUnlocked: true,
        stage1Level: 0,
        stage2Level: 0,
        stage3Level: 0,
        logisticsLevel: 0,
      );
      expect(
        IndustrialSupplyCalculator.canUpgradeStage(
          sector: freshSector,
          config: foodCfg,
          stageIndex: 1,
        ),
        isTrue,
      );
      expect(
        IndustrialSupplyCalculator.canUpgradeStage(
          sector: freshSector,
          config: foodCfg,
          stageIndex: 2,
        ),
        isFalse,
      );
      expect(
        IndustrialSupplyCalculator.canUpgradeStage(
          sector: freshSector.copyWith(stage1Level: 1, stage2Level: 1),
          config: foodCfg,
          stageIndex: 4,
        ),
        isFalse,
      );
      expect(
        IndustrialSupplyCalculator.canUpgradeStage(
          sector: freshSector.copyWith(
            stage1Level: 1,
            stage2Level: 1,
            stage3Level: 1,
          ),
          config: foodCfg,
          stageIndex: 4,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'BuildingUpgradeSheet restricts Export tab to 5 factory buildings and runs server-authoritative batch export flow',
    (WidgetTester tester) async {
      DateTime fakeDeviceUtc = DateTime.utc(2026, 11, 23, 16, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(
        clock: () => fakeDeviceUtc,
      );
      const PlayerProfile hq12Profile = PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 12,
        cash: 200000,
        bullion: 120,
        powerScore: 9500,
      );
      final _FakeHqRepository repo = _FakeHqRepository(
        profile: hq12Profile,
        initialParentHqLevel: 12,
      );
      repo.buildings.add(
        const PlayerBuilding(
          id: 'id-food_factory',
          userId: 'player-1',
          buildingKey: 'food_factory',
          level: 1,
        ),
      );

      repo.buildings.add(
        const PlayerBuilding(
          id: 'id-storage',
          userId: 'player-1',
          buildingKey: 'storage',
          level: 1,
        ),
      );
      await tester.pumpWidget(
        _buildHqHarness(repo: repo, serverTimeSync: timeSync),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Non-factory storage keeps 1/2 tabs and hides Export tab.
      await tester.tap(find.byKey(const Key('building_node_storage')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('radial_action_upgrade')), findsOneWidget);
      await tester.tap(find.byKey(const Key('radial_action_upgrade')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('building_tab_upgrade')), findsOneWidget);
      expect(find.byKey(const Key('building_tab_industrial')), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Open food_factory via ProjectsQuickSheet to avoid viewport dependency.
      await tester.tap(find.byKey(const Key('dock_projects_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final Finder sheetScrollable = find.descendant(
        of: find.byType(ProjectsQuickSheet),
        matching: find.byType(Scrollable),
      );
      await tester.drag(sheetScrollable, const Offset(0, -420));
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const Key('active_building_food_factory')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('active_building_food_factory')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('building_tab_industrial')), findsOneWidget);
      await tester.tap(find.byKey(const Key('building_tab_industrial')));
      await tester.pump();

      expect(
        find.byKey(const Key('unlock_industrial_sector_button')),
        findsOneWidget,
      );

      final Completer<UpgradeRpcResult> unlockCompleter =
          Completer<UpgradeRpcResult>();
      repo.pendingIndustrialCompleter = unlockCompleter;

      await tester.ensureVisible(
        find.byKey(const Key('unlock_industrial_sector_button')),
      );
      await tester.tap(find.byKey(const Key('unlock_industrial_sector_button')));
      await tester.pump();

      expect(repo.lastIndustrialAction, 'unlock_industrial_sector');
      expect(repo.lastIndustrialBuildingKey, 'food_factory');
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(repo.lastIndustrialIdempotencyKey!),
        isTrue,
      );
      expect(find.text('200K'), findsOneWidget);

      repo.currentProfile = const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 12,
        cash: 175000,
        bullion: 120,
        powerScore: 9500,
      );
      repo.industrialSectors['food_factory'] = const PlayerIndustrialSector(
        userId: 'player-1',
        buildingKey: 'food_factory',
        licenseUnlocked: true,
        stage1Level: 1,
        stage2Level: 1,
        stage3Level: 1,
        logisticsLevel: 1,
      );
      repo.pendingIndustrialCompleter = null;
      unlockCompleter.complete(
        UpgradeRpcResult(
          success: true,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
            industrialSectors: Map<String, PlayerIndustrialSector>.from(
              repo.industrialSectors,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('175K'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('start_industrial_export_button')),
      );

      final Completer<UpgradeRpcResult> startCompleter =
          Completer<UpgradeRpcResult>();
      repo.pendingIndustrialCompleter = startCompleter;
      await tester.tap(find.byKey(const Key('start_industrial_export_button')));
      await tester.pump();

      expect(repo.lastIndustrialAction, 'start_industrial_export_batch');
      expect(find.text('175K'), findsOneWidget);

      final DateTime batchEndUtc = fakeDeviceUtc.add(const Duration(seconds: 3600));
      repo.currentProfile = const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 12,
        cash: 169000,
        bullion: 120,
        powerScore: 9500,
      );
      repo.industrialSectors['food_factory'] = PlayerIndustrialSector(
        userId: 'player-1',
        buildingKey: 'food_factory',
        licenseUnlocked: true,
        stage1Level: 1,
        stage2Level: 1,
        stage3Level: 1,
        logisticsLevel: 1,
        activeBatchStartedAt: fakeDeviceUtc,
        activeBatchEndsAt: batchEndUtc,
        activeBatchContainers: 1,
        activeBatchPayoutCash: 17000,
      );
      repo.pendingIndustrialCompleter = null;
      startCompleter.complete(
        UpgradeRpcResult(
          success: true,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
            industrialSectors: Map<String, PlayerIndustrialSector>.from(
              repo.industrialSectors,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.byKey(const Key('industrial_batch_live_countdown')),
        findsOneWidget,
      );
      expect(find.text('01:00:00'), findsOneWidget);

      fakeDeviceUtc = fakeDeviceUtc.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('00:59:58'), findsOneWidget);

      fakeDeviceUtc = batchEndUtc.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byKey(const Key('claim_industrial_export_button')),
        findsOneWidget,
      );

      final Completer<UpgradeRpcResult> claimCompleter =
          Completer<UpgradeRpcResult>();
      repo.pendingIndustrialCompleter = claimCompleter;
      await tester.ensureVisible(
        find.byKey(const Key('claim_industrial_export_button')),
      );
      await tester.tap(find.byKey(const Key('claim_industrial_export_button')));
      await tester.pump();

      expect(repo.lastIndustrialAction, 'claim_industrial_export_batch');
      expect(find.text('169K'), findsOneWidget);

      repo.currentProfile = const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 12,
        cash: 186000,
        bullion: 120,
        powerScore: 9500,
      );
      repo.industrialSectors['food_factory'] = const PlayerIndustrialSector(
        userId: 'player-1',
        buildingKey: 'food_factory',
        licenseUnlocked: true,
        stage1Level: 1,
        stage2Level: 1,
        stage3Level: 1,
        logisticsLevel: 1,
        exportsCompleted: 1,
        totalExportRevenueCash: 17000,
      );
      claimCompleter.complete(
        UpgradeRpcResult(
          success: true,
          collectedCash: 17000,
          collectedBullion: 0,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
            industrialSectors: Map<String, PlayerIndustrialSector>.from(
              repo.industrialSectors,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('186K'), findsOneWidget);
      expect(find.text('المكتمل: 1'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );

  test(
    'MegaHubCalculator enforces Farm fertilization speed +300%, Airport/Space caps, and daily Dark Matter conversion cap',
    () {
      expect(MegaHubCatalog.defaults.length, 3);
      final DateTime nowUtc = DateTime.utc(2026, 11, 23, 18, 0, 0);

      final MegaHubConfig farmCfg = MegaHubCatalog.defaultsByKey['farm']!;
      final MegaHubMissionQuote farmMaxSpeed =
          MegaHubCalculator.computeMissionQuote(
        config: farmCfg,
        hub: const PlayerMegaHub(
          userId: 'player-1',
          buildingKey: 'farm',
          track1Level: 5,
          track2Level: 5,
          track3Level: 10,
        ),
        buildingLevel: 10,
      );
      expect(farmMaxSpeed.totalSpeedBps, 30000);
      expect(farmMaxSpeed.effectiveDurationSeconds, 900);
      expect(farmMaxSpeed.supplySynergySeconds, 7200);
      expect(farmMaxSpeed.rewardCash, greaterThan(farmMaxSpeed.effectiveCostCash));

      final MegaHubConfig airportCfg =
          MegaHubCatalog.defaultsByKey['airport']!;
      final MegaHubMissionQuote airportMax =
          MegaHubCalculator.computeMissionQuote(
        config: airportCfg,
        hub: const PlayerMegaHub(
          userId: 'player-1',
          buildingKey: 'airport',
          track1Level: 10,
          track2Level: 10,
          track3Level: 10,
        ),
        buildingLevel: 30,
      );
      expect(airportMax.rewardBullion, inInclusiveRange(1, 12));

      final MegaHubConfig spaceCfg =
          MegaHubCatalog.defaultsByKey['space_station']!;
      final MegaHubMissionQuote spaceMax =
          MegaHubCalculator.computeMissionQuote(
        config: spaceCfg,
        hub: const PlayerMegaHub(
          userId: 'player-1',
          buildingKey: 'space_station',
          track1Level: 10,
          track2Level: 10,
          track3Level: 10,
        ),
        buildingLevel: 30,
      );
      expect(spaceMax.rewardDarkMatter, 60);
      expect(spaceMax.rewardBullion, inInclusiveRange(2, 10));

      final PlayerProfile dmProfile = PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 30,
        cash: 1000000,
        bullion: 50,
        powerScore: 50000,
        darkMatter: 100,
        darkMatterConvertedToday: 480,
        darkMatterConvertDate: DateTime.utc(2026, 11, 23),
      );
      final DarkMatterConvertQuote okCash =
          MegaHubCalculator.computeDarkMatterConvert(
        profile: dmProfile,
        globalConfig: EconomyGlobalConfig.defaults,
        serverNowUtc: nowUtc,
        requestedAmount: 20,
        target: 'cash',
      );
      expect(okCash.remainingDailyCap, 20);
      expect(okCash.canConvert, isTrue);
      expect(okCash.cashGained, 500000);

      final DarkMatterConvertQuote cappedBullion =
          MegaHubCalculator.computeDarkMatterConvert(
        profile: dmProfile,
        globalConfig: EconomyGlobalConfig.defaults,
        serverNowUtc: nowUtc,
        requestedAmount: 25,
        target: 'bullion',
      );
      expect(cappedBullion.canConvert, isFalse);

      final DarkMatterConvertQuote nextDayBullion =
          MegaHubCalculator.computeDarkMatterConvert(
        profile: dmProfile,
        globalConfig: EconomyGlobalConfig.defaults,
        serverNowUtc: nowUtc.add(const Duration(days: 1)),
        requestedAmount: 25,
        target: 'bullion',
      );
      expect(nextDayBullion.remainingDailyCap, 500);
      expect(nextDayBullion.canConvert, isTrue);
      expect(nextDayBullion.bullionGained, 1);
    },
  );

  testWidgets(
    'BuildingUpgradeSheet exposes Mega Hub tab on 3 hubs only and executes Space Station Dark Matter mission and refinery flow',
    (WidgetTester tester) async {
      DateTime fakeDeviceUtc = DateTime.utc(2026, 11, 23, 19, 0, 0);
      final ServerTimeSync timeSync = ServerTimeSync(
        clock: () => fakeDeviceUtc,
      );
      const PlayerProfile hq30Profile = PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-PLAYER01',
        displayName: 'مجموعة المجد القابضة',
        hqLevel: 30,
        cash: 500000,
        bullion: 100,
        powerScore: 95000,
        darkMatter: 25,
      );
      final _FakeHqRepository repo = _FakeHqRepository(
        profile: hq30Profile,
        initialParentHqLevel: 30,
      );
      repo.buildings.add(
        const PlayerBuilding(
          id: 'id-space_station',
          userId: 'player-1',
          buildingKey: 'space_station',
          level: 1,
        ),
      );

      repo.buildings.add(
        const PlayerBuilding(
          id: 'id-storage',
          userId: 'player-1',
          buildingKey: 'storage',
          level: 1,
        ),
      );
      await tester.pumpWidget(
        _buildHqHarness(repo: repo, serverTimeSync: timeSync),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Regular building storage must NOT show Mega Hub tab.
      await tester.tap(find.byKey(const Key('building_node_storage')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('radial_action_upgrade')), findsOneWidget);
      await tester.tap(find.byKey(const Key('radial_action_upgrade')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('building_tab_mega_hub')), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Open space_station via ProjectsQuickSheet.
      await tester.tap(find.byKey(const Key('dock_projects_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final Finder sheetScrollable = find.descendant(
        of: find.byType(ProjectsQuickSheet),
        matching: find.byType(Scrollable),
      );
      await tester.drag(sheetScrollable, const Offset(0, -450));
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const Key('active_building_space_station')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('active_building_space_station')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('building_tab_mega_hub')), findsOneWidget);
      expect(find.byKey(const Key('building_tab_industrial')), findsNothing);
      await tester.tap(find.byKey(const Key('building_tab_mega_hub')));
      await tester.pump();

      expect(
        find.byKey(const Key('start_mega_hub_mission_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('dark_matter_balance_value')),
        findsOneWidget,
      );

      final Completer<UpgradeRpcResult> startCompleter =
          Completer<UpgradeRpcResult>();
      repo.pendingMegaHubCompleter = startCompleter;
      await tester.ensureVisible(
        find.byKey(const Key('start_mega_hub_mission_button')),
      );
      await tester.tap(find.byKey(const Key('start_mega_hub_mission_button')));
      await tester.pump();

      expect(repo.lastMegaHubAction, 'start_mega_hub_mission');
      expect(repo.lastMegaHubBuildingKey, 'space_station');
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(repo.lastMegaHubIdempotencyKey!),
        isTrue,
      );
      expect(find.text('500K'), findsOneWidget);

      final DateTime endsAt = fakeDeviceUtc.add(const Duration(seconds: 14400));
      repo.currentProfile = hq30Profile.copyWith(cash: 390000);
      repo.megaHubs['space_station'] = PlayerMegaHub(
        userId: 'player-1',
        buildingKey: 'space_station',
        track1Level: 1,
        activeMissionStartedAt: fakeDeviceUtc,
        activeMissionEndsAt: endsAt,
        activeMissionCash: 445000,
        activeMissionBullion: 2,
        activeMissionDarkMatter: 10,
      );
      repo.pendingMegaHubCompleter = null;
      startCompleter.complete(
        UpgradeRpcResult(
          success: true,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
            megaHubs: Map<String, PlayerMegaHub>.from(repo.megaHubs),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.byKey(const Key('mega_hub_mission_live_countdown')),
        findsOneWidget,
      );
      expect(find.text('04:00:00'), findsOneWidget);

      fakeDeviceUtc = fakeDeviceUtc.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('03:59:58'), findsOneWidget);

      fakeDeviceUtc = endsAt.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byKey(const Key('claim_mega_hub_mission_button')),
        findsOneWidget,
      );

      final Completer<UpgradeRpcResult> convertCompleter =
          Completer<UpgradeRpcResult>();
      repo.pendingMegaHubCompleter = convertCompleter;
      await tester.ensureVisible(
        find.byKey(const Key('convert_dark_matter_bullion_button')),
      );
      await tester.tap(
        find.byKey(const Key('convert_dark_matter_bullion_button')),
      );
      await tester.pump();

      expect(repo.lastMegaHubAction, 'convert_dark_matter');
      expect(repo.lastDarkMatterAmount, 25);
      expect(repo.lastDarkMatterTarget, 'bullion');

      repo.currentProfile = hq30Profile.copyWith(
        cash: 390000,
        bullion: 101,
        darkMatter: 0,
        darkMatterConvertedToday: 25,
        darkMatterConvertDate: DateTime.utc(2026, 11, 23),
      );
      convertCompleter.complete(
        UpgradeRpcResult(
          success: true,
          collectedBullion: 1,
          updatedSnapshot: CitySnapshot(
            profile: repo.currentProfile,
            buildings: List<PlayerBuilding>.from(repo.buildings),
            megaHubs: Map<String, PlayerMegaHub>.from(repo.megaHubs),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('101'), findsOneWidget);
      expect(find.text('0 DM'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await repo.disposeTest();
    },
  );
}
