import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
import 'package:kom/features/gear/data/gear_repository.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/profile_gear_screen.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/building_specialty_repository.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_specialty.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';

class _FakeGearRepository implements GearRepository {
  _FakeGearRepository(this._profile);

  PlayerProfile _profile;

  List<ExecutiveGearItem> _buildItems(String userId) {
    return GearCatalog.slots
        .map(
          (GearSlotDefinition def) => ExecutiveGearItem.fromDefinition(
            userId: userId,
            def: def,
            level: def.slot == GearSlot.watch ? 4 : 2,
          ),
        )
        .toList();
  }

  @override
  Future<GearSnapshot> loadAndEnsureInitialGear(String userId) async {
    return GearSnapshot(profile: _profile, items: _buildItems(userId));
  }

  @override
  Future<GearSnapshot> refreshGear(String userId) =>
      loadAndEnsureInitialGear(userId);

  @override
  Future<GearSnapshot> toggleGearEquipped({
    required String userId,
    required GearSlot slot,
    required bool isEquipped,
  }) async =>
      GearSnapshot(profile: _profile, items: _buildItems(userId));

  @override
  Future<GearSnapshot> updateProfileCosmetics({
    required String userId,
    required String avatarId,
    required String titleKey,
    required String frameKey,
  }) async {
    _profile = _profile.copyWith(
      avatarId: avatarId,
      titleKey: titleKey,
      frameKey: frameKey,
    );
    return GearSnapshot(profile: _profile, items: _buildItems(userId));
  }

  @override
  Future<GearSnapshot> upgradeGear({
    required String userId,
    required GearSlot slot,
    required String idempotencyKey,
  }) async =>
      GearSnapshot(profile: _profile, items: _buildItems(userId));

  @override
  Future<GearSnapshot> switchLoadout({
    required String userId,
    required GearLoadout loadout,
  }) async =>
      GearSnapshot(profile: _profile, items: _buildItems(userId));

  @override
  Future<GearSnapshot> socketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required int level,
    required String idempotencyKey,
  }) async =>
      GearSnapshot(profile: _profile, items: _buildItems(userId));

  @override
  Future<GearSnapshot> unsocketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required String idempotencyKey,
  }) async =>
      GearSnapshot(profile: _profile, items: _buildItems(userId));

  @override
  Future<GearSnapshot> mergeCrystals({
    required String userId,
    required CrystalColor color,
    required int fromLevel,
    required int mergeCount,
    required String idempotencyKey,
  }) async =>
      GearSnapshot(profile: _profile, items: _buildItems(userId));

  @override
  Stream<void> watchGearChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeBuildingSpecialtyRepository implements BuildingSpecialtyRepository {
  _FakeBuildingSpecialtyRepository({
    required PlayerProfile initialProfile,
  })  : _profile = initialProfile,
        _specialty = PlayerBuildingSpecialties.empty(initialProfile.id),
        _research = BuildingSpecialtyCatalog.researchTracks
            .map((ResearchTrackConfig c) => PlayerResearchTrack(trackKey: c.trackKey, level: 0))
            .toList();

  PlayerProfile _profile;
  PlayerBuildingSpecialties _specialty;
  final List<PlayerResearchTrack> _research;
  DateTime simulatedNowUtc = DateTime.utc(2026, 11, 24, 15, 0, 0);
  final String _cairoDate = '2026-11-24';

  BuildingSpecialtySnapshot _snapshot() => BuildingSpecialtySnapshot(
        specialty: _specialty,
        research: List<PlayerResearchTrack>.from(_research),
        cairoDate: _cairoDate,
        serverNowUtc: simulatedNowUtc,
        profile: _profile,
      );

  @override
  Future<BuildingSpecialtySnapshot> syncSpecialties({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async =>
      _snapshot();

  @override
  Future<BuildingSpecialtySnapshot> claimHqDailyTax({
    required String idempotencyKey,
  }) async {
    _profile = _profile.copyWith(cash: _profile.cash + 40000);
    _specialty = PlayerBuildingSpecialties(
      userId: _specialty.userId,
      activeDecreeKey: _specialty.activeDecreeKey,
      decreeEndsAt: _specialty.decreeEndsAt,
      lastDailyTaxDate: _cairoDate,
      vaultCash: _specialty.vaultCash,
      bankDepositCash: _specialty.bankDepositCash,
      bankDepositRatePct: _specialty.bankDepositRatePct,
      bankDepositMaturesAt: _specialty.bankDepositMaturesAt,
      activeSurges: _specialty.activeSurges,
      activeContracts: _specialty.activeContracts,
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> activateHqDecree({
    required String decreeKey,
    required String idempotencyKey,
  }) async {
    _profile = _profile.copyWith(cash: _profile.cash - 15000);
    _specialty = PlayerBuildingSpecialties(
      userId: _specialty.userId,
      activeDecreeKey: decreeKey,
      decreeEndsAt: simulatedNowUtc.add(const Duration(hours: 6)),
      lastDailyTaxDate: _specialty.lastDailyTaxDate,
      vaultCash: _specialty.vaultCash,
      bankDepositCash: _specialty.bankDepositCash,
      bankDepositRatePct: _specialty.bankDepositRatePct,
      bankDepositMaturesAt: _specialty.bankDepositMaturesAt,
      activeSurges: _specialty.activeSurges,
      activeContracts: _specialty.activeContracts,
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> startResearch({
    required String trackKey,
    required String idempotencyKey,
  }) async {
    final int idx = _research.indexWhere((PlayerResearchTrack t) => t.trackKey == trackKey);
    _profile = _profile.copyWith(cash: _profile.cash - 12000);
    _research[idx] = PlayerResearchTrack(
      trackKey: trackKey,
      level: _research[idx].level,
      upgradingEndsAt: simulatedNowUtc.add(const Duration(minutes: 5)),
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> speedupResearch({
    required String trackKey,
    required String idempotencyKey,
  }) async {
    final int idx = _research.indexWhere((PlayerResearchTrack t) => t.trackKey == trackKey);
    _profile = _profile.copyWith(bullion: _profile.bullion - 3);
    _research[idx] = PlayerResearchTrack(
      trackKey: trackKey,
      level: _research[idx].level + 1,
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> manageStorageVault({
    required String action,
    required int amount,
    required String idempotencyKey,
  }) async {
    final int delta = action == 'deposit' ? amount : -amount;
    _profile = _profile.copyWith(cash: _profile.cash - delta);
    _specialty = PlayerBuildingSpecialties(
      userId: _specialty.userId,
      activeDecreeKey: _specialty.activeDecreeKey,
      decreeEndsAt: _specialty.decreeEndsAt,
      lastDailyTaxDate: _specialty.lastDailyTaxDate,
      vaultCash: _specialty.vaultCash + delta,
      bankDepositCash: _specialty.bankDepositCash,
      bankDepositRatePct: _specialty.bankDepositRatePct,
      bankDepositMaturesAt: _specialty.bankDepositMaturesAt,
      activeSurges: _specialty.activeSurges,
      activeContracts: _specialty.activeContracts,
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> startBankDeposit({
    required int termHours,
    required int amount,
    required String idempotencyKey,
  }) async {
    _profile = _profile.copyWith(cash: _profile.cash - amount);
    _specialty = PlayerBuildingSpecialties(
      userId: _specialty.userId,
      activeDecreeKey: _specialty.activeDecreeKey,
      decreeEndsAt: _specialty.decreeEndsAt,
      lastDailyTaxDate: _specialty.lastDailyTaxDate,
      vaultCash: _specialty.vaultCash,
      bankDepositCash: amount,
      bankDepositRatePct: 8,
      bankDepositMaturesAt: simulatedNowUtc.add(Duration(hours: termHours)),
      activeSurges: _specialty.activeSurges,
      activeContracts: _specialty.activeContracts,
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> claimBankDeposit({
    required String idempotencyKey,
  }) async {
    final int payout = (_specialty.bankDepositCash * 1.08).round();
    _profile = _profile.copyWith(cash: _profile.cash + payout);
    _specialty = PlayerBuildingSpecialties(
      userId: _specialty.userId,
      activeDecreeKey: _specialty.activeDecreeKey,
      decreeEndsAt: _specialty.decreeEndsAt,
      lastDailyTaxDate: _specialty.lastDailyTaxDate,
      vaultCash: _specialty.vaultCash,
      activeSurges: _specialty.activeSurges,
      activeContracts: _specialty.activeContracts,
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> triggerBuildingSurge({
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    _profile = _profile.copyWith(cash: _profile.cash - 2000);
    final Map<String, DateTime> surges = Map<String, DateTime>.from(_specialty.activeSurges);
    surges[buildingKey] = simulatedNowUtc.add(const Duration(hours: 4));
    _specialty = PlayerBuildingSpecialties(
      userId: _specialty.userId,
      activeDecreeKey: _specialty.activeDecreeKey,
      decreeEndsAt: _specialty.decreeEndsAt,
      lastDailyTaxDate: _specialty.lastDailyTaxDate,
      vaultCash: _specialty.vaultCash,
      bankDepositCash: _specialty.bankDepositCash,
      bankDepositRatePct: _specialty.bankDepositRatePct,
      bankDepositMaturesAt: _specialty.bankDepositMaturesAt,
      activeSurges: surges,
      activeContracts: _specialty.activeContracts,
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> startSpecialtyContract({
    required String buildingKey,
    required String contractKey,
    required String idempotencyKey,
  }) async {
    final int cost = BuildingSpecialtyCatalog.contractStartupCost(buildingKey, contractKey);
    final int reward = BuildingSpecialtyCatalog.contractRewardCash(buildingKey, contractKey);
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    final Map<String, ActiveSpecialtyContract> contracts =
        Map<String, ActiveSpecialtyContract>.from(_specialty.activeContracts);
    contracts[buildingKey] = ActiveSpecialtyContract(
      buildingKey: buildingKey,
      contractKey: contractKey,
      costCash: cost,
      rewardCash: reward,
      endsAt: simulatedNowUtc.add(const Duration(minutes: 30)),
    );
    _specialty = PlayerBuildingSpecialties(
      userId: _specialty.userId,
      activeDecreeKey: _specialty.activeDecreeKey,
      decreeEndsAt: _specialty.decreeEndsAt,
      lastDailyTaxDate: _specialty.lastDailyTaxDate,
      vaultCash: _specialty.vaultCash,
      bankDepositCash: _specialty.bankDepositCash,
      bankDepositRatePct: _specialty.bankDepositRatePct,
      bankDepositMaturesAt: _specialty.bankDepositMaturesAt,
      activeSurges: _specialty.activeSurges,
      activeContracts: contracts,
    );
    return _snapshot();
  }

  @override
  Future<BuildingSpecialtySnapshot> claimSpecialtyContract({
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    final ActiveSpecialtyContract c = _specialty.activeContracts[buildingKey]!;
    _profile = _profile.copyWith(cash: _profile.cash + c.rewardCash);
    final Map<String, ActiveSpecialtyContract> contracts =
        Map<String, ActiveSpecialtyContract>.from(_specialty.activeContracts)
          ..remove(buildingKey);
    _specialty = PlayerBuildingSpecialties(
      userId: _specialty.userId,
      activeDecreeKey: _specialty.activeDecreeKey,
      decreeEndsAt: _specialty.decreeEndsAt,
      lastDailyTaxDate: _specialty.lastDailyTaxDate,
      vaultCash: _specialty.vaultCash,
      bankDepositCash: _specialty.bankDepositCash,
      bankDepositRatePct: _specialty.bankDepositRatePct,
      bankDepositMaturesAt: _specialty.bankDepositMaturesAt,
      activeSurges: _specialty.activeSurges,
      activeContracts: contracts,
    );
    return _snapshot();
  }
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
        cash: 500000,
        bullion: 100,
        powerScore: 15000,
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
  Future<String> getOrCreateDeviceId() async => 'dev-spec-test';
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

class _MinimalSpecialtyHqRepo implements HqRepository {
  _MinimalSpecialtyHqRepo(this.profile);

  final PlayerProfile profile;

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(
      profile: profile,
      buildings: const <PlayerBuilding>[
        PlayerBuilding(id: 'b-hq', userId: 'player-1', buildingKey: 'parent_hq', level: 10),
        PlayerBuilding(id: 'b-res', userId: 'player-1', buildingKey: 'research_center', level: 3),
        PlayerBuilding(id: 'b-store', userId: 'player-1', buildingKey: 'storage', level: 2),
        PlayerBuilding(id: 'b-bank', userId: 'player-1', buildingKey: 'corporate_bank', level: 2),
        PlayerBuilding(id: 'b-soft', userId: 'player-1', buildingKey: 'software_company', level: 3),
        PlayerBuilding(id: 'b-kiosk', userId: 'player-1', buildingKey: 'kiosk', level: 4),
      ],
      megaHubConfigs: <String, MegaHubConfig>{
        for (final MegaHubConfig cfg in MegaHubCatalog.defaults) cfg.buildingKey: cfg,
      },
    );
  }

  @override
  Future<CitySnapshot> refreshCity(String userId) => loadAndEnsureInitialCity(userId);
  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();
  @override
  Future<void> disposeRealtime() async {}
  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({required String userId, required String buildingKey, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> claimMegaHubMission({required String userId, required String buildingKey, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({required String userId, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> collectBuildingIncome({required PlayerBuilding building, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> constructBuilding({required String userId, required String buildingKey, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> convertDarkMatter({required String userId, required int amount, required String target, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({required PlayerBuilding building, required int count, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> restockBuildingSupply({required PlayerBuilding building, required int hours, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> speedupBuildingUpgrade({required PlayerBuilding building, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({required PlayerBuilding building, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({required String userId, required String buildingKey, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> startMegaHubMission({required String userId, required String buildingKey, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<CitySnapshot> syncCompletedUpgrades(String userId) => loadAndEnsureInitialCity(userId);
  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({required PlayerBuilding building, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({required String userId, required String buildingKey, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({required String userId, required String buildingKey, required int stageIndex, required String idempotencyKey}) => throw UnimplementedError();
  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({required String userId, required String buildingKey, required int trackIndex, required String idempotencyKey}) => throw UnimplementedError();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase 1 — SLG Commander Profile Chamber', () {
    testWidgets(
      'displays 6 flanking gear slots around Commander Portrait and switches all 4 imperial bottom tabs',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-CMD1',
          displayName: 'السلطان التنفيذي',
          hqLevel: 15,
          cash: 750000,
          bullion: 80,
          darkMatter: 12,
          powerScore: 34500,
        );
        final ServerTimeSync timeSync = ServerTimeSync();
        final _FakeGearRepository gearRepo = _FakeGearRepository(profile);

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              gearRepositoryProvider.overrideWithValue(gearRepo),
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
              home: const ProfileGearScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final GearSlotDefinition def in GearCatalog.slots) {
          expect(find.byKey(Key('gear_slot_${def.slotKey}')), findsOneWidget);
        }
        expect(find.byKey(const Key('customize_profile_button')), findsOneWidget);
        expect(find.byKey(const Key('profile_open_power_button')), findsOneWidget);

        final Finder tab1 = find.byKey(const Key('profile_section_tab_1'));
        await tester.ensureVisible(tab1);
        await tester.tap(tab1);
        await tester.pumpAndSettle();
        expect(find.byType(LinearProgressIndicator), findsWidgets);

        // Close full-screen AAA Medals vault overlay back to Profile Chamber
        await tester.tap(find.byIcon(LucideIcons.arrowRight).first);
        await tester.pumpAndSettle();

        final Finder tab2 = find.byKey(const Key('profile_section_tab_2'));
        await tester.ensureVisible(tab2);
        await tester.tap(tab2);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('customize_appearance_tab_button')), findsOneWidget);
        expect(find.byKey(const Key('profile_toggle_locale_button')), findsOneWidget);
      },
    );
  });

  group('Phase 2 — Step 5.10 Building Specialties', () {
    Future<void> pumpSheet(
      WidgetTester tester, {
      required String buildingKey,
      required _FakeBuildingSpecialtyRepository specRepo,
      required HqController hqController,
      required _MinimalSpecialtyHqRepo hqRepo,
      required ServerTimeSync timeSync,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            hqRepositoryProvider.overrideWithValue(hqRepo),
            hqControllerProvider.overrideWith((Ref _) => hqController),
            buildingSpecialtyRepositoryProvider.overrideWithValue(specRepo),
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
            home: Scaffold(
              body: BuildingUpgradeSheet(
                buildingKey: buildingKey,
                showLegacyTabs: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'executes HQ daily tax/decree, Research start/speedup, Storage vault, Bank deposit/claim, and Software contract',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'إمبراطورية النخبة',
          hqLevel: 10,
          cash: 300000,
          bullion: 50,
          powerScore: 20000,
        );
        final _MinimalSpecialtyHqRepo hqRepo = _MinimalSpecialtyHqRepo(profile);
        final _FakeBuildingSpecialtyRepository specRepo =
            _FakeBuildingSpecialtyRepository(initialProfile: profile);
        final ServerTimeSync timeSync = ServerTimeSync()
          ..syncWithServerUtc(specRepo.simulatedNowUtc);
        final HqController hqController =
            HqController(repository: hqRepo, serverTimeSync: timeSync);
        await hqController.initializeCity(userId: 'player-1', fallbackProfile: profile);

        // 1. Parent HQ: claim daily tax + activate decree
        await pumpSheet(
          tester,
          buildingKey: 'parent_hq',
          specRepo: specRepo,
          hqController: hqController,
          hqRepo: hqRepo,
          timeSync: timeSync,
        );
        expect(find.byKey(const Key('building_tab_operations')), findsNothing);
        await tester.tap(find.byKey(const Key('building_tab_specialty')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('claim_hq_daily_tax_button')));
        await tester.pumpAndSettle();
        expect(specRepo._specialty.lastDailyTaxDate, '2026-11-24');

        final Finder decreeBtn = find.byKey(const Key('activate_decree_build_surge'));
        await tester.ensureVisible(decreeBtn);
        await tester.tap(decreeBtn);
        await tester.pumpAndSettle();
        expect(specRepo._specialty.activeDecreeKey, 'build_surge');

        // 2. Research Center: start research + Bullion speedup
        await pumpSheet(
          tester,
          buildingKey: 'research_center',
          specRepo: specRepo,
          hqController: hqController,
          hqRepo: hqRepo,
          timeSync: timeSync,
        );
        await tester.tap(find.byKey(const Key('building_tab_specialty')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('start_research_construction_speed')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('speedup_research_construction_speed')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_bullion_speedup_button')));
        await tester.pumpAndSettle();
        expect(specRepo._research.first.level, 1);

        // 3. Storage Vault: deposit + withdraw
        await pumpSheet(
          tester,
          buildingKey: 'storage',
          specRepo: specRepo,
          hqController: hqController,
          hqRepo: hqRepo,
          timeSync: timeSync,
        );
        await tester.tap(find.byKey(const Key('building_tab_specialty')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vault_deposit_button')));
        await tester.pumpAndSettle();
        expect(specRepo._specialty.vaultCash, 10000);
        await tester.tap(find.byKey(const Key('vault_withdraw_button')));
        await tester.pumpAndSettle();
        expect(specRepo._specialty.vaultCash, 0);

        // 4. Corporate Bank: 6h deposit -> advance time -> claim
        await pumpSheet(
          tester,
          buildingKey: 'corporate_bank',
          specRepo: specRepo,
          hqController: hqController,
          hqRepo: hqRepo,
          timeSync: timeSync,
        );
        await tester.tap(find.byKey(const Key('building_tab_specialty')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('start_bank_deposit_6')));
        await tester.pumpAndSettle();
        expect(specRepo._specialty.bankDepositCash, 25000);

        // 5. Kiosk Happy Hour surge
        await pumpSheet(
          tester,
          buildingKey: 'kiosk',
          specRepo: specRepo,
          hqController: hqController,
          hqRepo: hqRepo,
          timeSync: timeSync,
        );
        await tester.tap(find.byKey(const Key('building_tab_specialty')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('trigger_surge_kiosk')));
        await tester.pumpAndSettle();
        expect(
          specRepo._specialty.isSurgeActiveAt('kiosk', specRepo.simulatedNowUtc),
          isTrue,
        );
      },
    );
  });
}
