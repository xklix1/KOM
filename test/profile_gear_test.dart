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
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/data/gear_repository.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/profile_gear_screen.dart';
import 'package:kom/features/gear/presentation/widgets/gear_detail_sheet.dart';
import 'package:kom/features/gear/presentation/widgets/profile_customization_sheet.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/hq_city_screen.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-gear-test';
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
  Future<String> ensureAuthenticatedUserId() async => 'player-gear-1';

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _baseProfile;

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

const PlayerProfile _baseProfile = PlayerProfile(
  id: 'player-gear-1',
  accountCode: 'KOM-GEAR001',
  displayName: 'مجموعة الريادة القابضة',
  hqLevel: 1,
  cash: 50000,
  food: 50000,
  iron: 50000,
  oil: 50000,
  bullion: 200,
  powerScore: 1450,
);

class _FakeGearRepository implements GearRepository {
  _FakeGearRepository({
    PlayerProfile profile = _baseProfile,
    List<ExecutiveGearItem>? initialItems,
  }) : currentProfile = profile {
    items = initialItems ??
        GearCatalog.slots
            .map(
              (GearSlotDefinition def) => ExecutiveGearItem.fromDefinition(
                userId: profile.id,
                def: def,
              ),
            )
            .toList();
  }

  PlayerProfile currentProfile;
  late List<ExecutiveGearItem> items;
  String? lastIdempotencyKey;
  Completer<GearSnapshot>? pendingUpgradeCompleter;
  final StreamController<void> changesController =
      StreamController<void>.broadcast();

  @override
  Future<GearSnapshot> loadAndEnsureInitialGear(String userId) async {
    return GearSnapshot(
      profile: currentProfile,
      items: List<ExecutiveGearItem>.from(items),
    );
  }

  @override
  Future<GearSnapshot> refreshGear(String userId) async {
    return GearSnapshot(
      profile: currentProfile,
      items: List<ExecutiveGearItem>.from(items),
    );
  }

  @override
  Future<GearSnapshot> upgradeGear({
    required String userId,
    required GearSlot slot,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    final Completer<GearSnapshot>? completer = pendingUpgradeCompleter;
    if (completer != null) {
      return completer.future;
    }
    return refreshGear(userId);
  }

  @override
  Future<GearSnapshot> toggleGearEquipped({
    required String userId,
    required GearSlot slot,
    required bool isEquipped,
  }) async {
    items = items.map((ExecutiveGearItem item) {
      if (item.slot == slot) {
        return item.copyWith(isEquipped: isEquipped);
      }
      return item;
    }).toList();
    return refreshGear(userId);
  }

  @override
  Future<GearSnapshot> updateProfileCosmetics({
    required String userId,
    required String avatarId,
    required String titleKey,
    required String frameKey,
  }) async {
    currentProfile = currentProfile.copyWith(
      avatarId: avatarId,
      titleKey: titleKey,
      frameKey: frameKey,
    );
    return refreshGear(userId);
  }

  @override
  Future<GearSnapshot> switchLoadout({
    required String userId,
    required GearLoadout loadout,
  }) async {
    currentProfile = currentProfile.copyWith(activeGearLoadout: loadout.key);
    return refreshGear(userId);
  }

  @override
  Future<GearSnapshot> socketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required int level,
    required String idempotencyKey,
  }) async =>
      refreshGear(userId);

  @override
  Future<GearSnapshot> unsocketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required String idempotencyKey,
  }) async =>
      refreshGear(userId);

  @override
  Future<GearSnapshot> mergeCrystals({
    required String userId,
    required CrystalColor color,
    required int fromLevel,
    required int mergeCount,
    required String idempotencyKey,
  }) async =>
      refreshGear(userId);

  @override
  Stream<void> watchGearChanges(String userId) => changesController.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> close() async {
    await changesController.close();
  }
}

class _FakeCityHqRepository implements HqRepository {
  _FakeCityHqRepository(this.profile);

  final PlayerProfile profile;

  List<PlayerBuilding> get _buildings => BuildingCatalog.starterBuildings
      .map(
        (BuildingDefinition def) => PlayerBuilding(
          id: 'id-${def.buildingKey}',
          userId: profile.id,
          buildingKey: def.buildingKey,
          level: 1,
        ),
      )
      .toList();

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async =>
      CitySnapshot(profile: profile, buildings: _buildings);

  @override
  Future<CitySnapshot> refreshCity(String userId) async =>
      CitySnapshot(profile: profile, buildings: _buildings);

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
  Future<CitySnapshot> syncCompletedUpgrades(String userId) async =>
      refreshCity(userId);

  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

Widget _buildGearHarness({
  required _FakeGearRepository gearRepo,
  Widget? home,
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
    playerProfile: gearRepo.currentProfile,
  );

  final _FakeCityHqRepository hqRepo = _FakeCityHqRepository(
    gearRepo.currentProfile,
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      hqRepositoryProvider.overrideWithValue(hqRepo),
      gearRepositoryProvider.overrideWithValue(gearRepo),
      hqControllerProvider.overrideWith(
        (Ref _) => HqController(
          repository: hqRepo,
          serverTimeSync: timeSync,
        ),
      ),
      gearControllerProvider.overrideWith(
        (Ref ref) => GearController(
          repository: gearRepo,
          onProfileUpdated: (PlayerProfile profile) {
            ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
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
          home: home ?? const ProfileGearScreen(),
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

  test('GearCatalog defines 8 dev slots + 8 war slots and GearBonusCalculator enforces formulas and caps', () {
    expect(GearCatalog.slots.length, 8);
    expect(GearCatalog.warSlots.length, 8);
    expect(GearCatalog.allSlots.length, 16);
    expect(
      GearCatalog.slots.map((GearSlotDefinition d) => d.nameAr),
      <String>[
        'الساعة',
        'البدلة',
        'الهاتف',
        'الحاسوب',
        'السيارة',
        'المكتب',
        'الخاتم',
        'الطائرة',
      ],
    );

    expect(GearBonusCalculator.applyBuildSpeedFormula(100, 0.25), 80);
    expect(GearBonusCalculator.applyCostReductionFormula(1000, 0.70), 500);
    expect(GearBonusCalculator.applyProfitBoostFormula(1000, 0.15), 1150);

    final List<ExecutiveGearItem> items = <ExecutiveGearItem>[
      const ExecutiveGearItem(
        id: '1',
        userId: 'u1',
        slot: GearSlot.watch,
        level: 5,
        rarity: GearRarity.rare,
        buildSpeedBonusBps: 1000,
        costReductionBps: 0,
        profitBonusBps: 0,
        powerBonus: 200,
        isEquipped: true,
      ),
      const ExecutiveGearItem(
        id: '2',
        userId: 'u1',
        slot: GearSlot.suit,
        level: 5,
        rarity: GearRarity.rare,
        buildSpeedBonusBps: 0,
        costReductionBps: 6000,
        profitBonusBps: 0,
        powerBonus: 250,
        isEquipped: true,
      ),
      const ExecutiveGearItem(
        id: '3',
        userId: 'u1',
        slot: GearSlot.ring,
        level: 5,
        rarity: GearRarity.rare,
        buildSpeedBonusBps: 0,
        costReductionBps: 0,
        profitBonusBps: 500,
        powerBonus: 400,
        isEquipped: false,
      ),
    ];

    final GearBonusSummary summary = GearBonusCalculator.aggregateEquipped(items);
    expect(summary.buildSpeedBonusBps, 1000);
    expect(summary.costReductionBps, 5000);
    expect(summary.profitBonusBps, 0);
    expect(summary.totalPowerBonus, 450);
  });

  testWidgets('ProfileGearScreen displays Profile Hero, 6 gear slots, and linked bonus totals', (
    WidgetTester tester,
  ) async {
    final _FakeGearRepository gearRepo = _FakeGearRepository();

    await tester.pumpWidget(_buildGearHarness(gearRepo: gearRepo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('مجموعة الريادة القابضة'), findsOneWidget);
    expect(find.text('المؤسس'), findsOneWidget);
    expect(find.text('1,450'), findsOneWidget);

    expect(find.text('+2.9%'), findsOneWidget);
    expect(find.text('-2.1%'), findsOneWidget);
    expect(find.text('+4.2%'), findsOneWidget);

    expect(find.byKey(const Key('gear_slot_watch')), findsOneWidget);
    expect(find.byKey(const Key('gear_slot_suit')), findsOneWidget);
    expect(find.byKey(const Key('gear_slot_phone')), findsOneWidget);
    expect(find.byKey(const Key('gear_slot_car')), findsOneWidget);
    expect(find.byKey(const Key('gear_slot_office')), findsOneWidget);
    expect(find.byKey(const Key('gear_slot_ring')), findsOneWidget);

    await gearRepo.close();
  });

  testWidgets('Gear upgrade enforces idempotency_key, zero fake mutation, and toggle equipped', (
    WidgetTester tester,
  ) async {
    final _FakeGearRepository gearRepo = _FakeGearRepository();
    final Completer<GearSnapshot> completer = Completer<GearSnapshot>();
    gearRepo.pendingUpgradeCompleter = completer;

    await tester.pumpWidget(_buildGearHarness(gearRepo: gearRepo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.ensureVisible(find.byKey(const Key('gear_slot_watch')));
    await tester.tap(find.byKey(const Key('gear_slot_watch')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(GearDetailSheet), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('upgrade_gear_button')));
    await tester.tap(find.byKey(const Key('upgrade_gear_button')));
    await tester.pump();

    expect(find.text('1,450'), findsOneWidget);
    expect(gearRepo.lastIdempotencyKey, isNotNull);
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(gearRepo.lastIdempotencyKey!),
      isTrue,
    );

    gearRepo.currentProfile = _baseProfile.copyWith(
      cash: 49600,
      powerScore: 1490,
    );
    gearRepo.items = gearRepo.items.map((ExecutiveGearItem item) {
      if (item.slot == GearSlot.watch) {
        return ExecutiveGearItem.fromDefinition(
          userId: _baseProfile.id,
          def: item.definition,
          level: 2,
        );
      }
      return item;
    }).toList();

    completer.complete(
      GearSnapshot(
        profile: gearRepo.currentProfile,
        items: List<ExecutiveGearItem>.from(gearRepo.items),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('1,490'), findsOneWidget);
    expect(find.text('+3.45%'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('toggle_equip_gear_button')));
    await tester.tap(find.byKey(const Key('toggle_equip_gear_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('+3.45%'), findsNothing);
    expect(find.text('+1.4%'), findsWidgets);

    await gearRepo.close();
  });

  testWidgets('ProfileCustomizationSheet updates cosmetics and enforces HQ level locks', (
    WidgetTester tester,
  ) async {
    final _FakeGearRepository gearRepo = _FakeGearRepository();

    await tester.pumpWidget(_buildGearHarness(gearRepo: gearRepo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.ensureVisible(find.byKey(const Key('customize_profile_button')));
    await tester.tap(find.byKey(const Key('customize_profile_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ProfileCustomizationSheet), findsOneWidget);

    final InkWell lockedTitle = tester.widget<InkWell>(
      find.byKey(const Key('title_option_entrepreneur')),
    );
    expect(lockedTitle.onTap, isNull);

    await tester.tap(find.byKey(const Key('avatar_option_exec_architect')));
    await tester.pump();

    await tester.ensureVisible(
      find.byKey(const Key('save_profile_cosmetics_button')),
    );
    await tester.tap(find.byKey(const Key('save_profile_cosmetics_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(gearRepo.currentProfile.avatarId, 'exec_architect');

    await gearRepo.close();
  });

  testWidgets('BuildingUpgradeSheet reflects active Gear build speed and cost reduction', (
    WidgetTester tester,
  ) async {
    final _FakeGearRepository gearRepo = _FakeGearRepository(
      initialItems: <ExecutiveGearItem>[
        const ExecutiveGearItem(
          id: 'g-watch',
          userId: 'player-gear-1',
          slot: GearSlot.watch,
          level: 10,
          rarity: GearRarity.epic,
          buildSpeedBonusBps: 2500,
          costReductionBps: 0,
          profitBonusBps: 0,
          powerBonus: 400,
          isEquipped: true,
        ),
        const ExecutiveGearItem(
          id: 'g-suit',
          userId: 'player-gear-1',
          slot: GearSlot.suit,
          level: 10,
          rarity: GearRarity.epic,
          buildSpeedBonusBps: 0,
          costReductionBps: 1000,
          profitBonusBps: 0,
          powerBonus: 450,
          isEquipped: true,
        ),
      ],
    );

    await tester.pumpWidget(
      _buildGearHarness(
        gearRepo: gearRepo,
        home: const HqCityScreen(),
      ),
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
    expect(find.textContaining('1,080'), findsOneWidget);
    expect(find.textContaining('432'), findsOneWidget);
    expect(find.text('00:00:36'), findsOneWidget);

    await gearRepo.close();
  });
}
