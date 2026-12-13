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
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/research/data/science_repository.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:kom/features/research/presentation/science_hub_screen.dart';

class _FakeScienceRepository implements ScienceRepository {
  _FakeScienceRepository({
    required PlayerProfile initialProfile,
  }) : _profile = initialProfile;

  PlayerProfile _profile;
  final int centerLevel = 10;
  final Map<String, PlayerScienceProgress> _progress =
      <String, PlayerScienceProgress>{};
  DateTime simulatedNowUtc = DateTime.utc(2026, 11, 24, 15, 0, 0);

  ScienceHubSnapshot _snapshot() {
    final ScienceBonusesSummary bonuses =
        ScienceCalculator.aggregateBonuses(_progress);
    return ScienceHubSnapshot(
      researchCenterLevel: centerLevel,
      progressByKey: Map<String, PlayerScienceProgress>.from(_progress),
      bonuses: bonuses,
      profile: _profile.copyWith(
        powerScore: 20000 + bonuses.totalSciencePower,
      ),
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<ScienceHubSnapshot> syncScienceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
    int fallbackCenterLevel = 1,
  }) async {
    return _snapshot();
  }

  @override
  Future<ScienceHubSnapshot> startResearch({
    required String techKey,
    required String idempotencyKey,
  }) async {
    final ScienceTechNode node = ScienceCatalog.byKey(techKey)!;
    final int lvl = _progress[techKey]?.level ?? 0;
    final int cost = ScienceCalculator.costForNextLevel(node, lvl);
    final int durSecs = ScienceCalculator.durationSecsForNextLevel(
      node,
      lvl,
      researchSpeedBonusBps:
          ScienceCalculator.aggregateBonuses(_progress).bps('dev_research_speed_bps'),
    );
    _profile = _profile.copyWith(cash: _profile.cash - cost);
    _progress[techKey] = PlayerScienceProgress(
      techKey: techKey,
      level: lvl,
      upgradingEndsAt: simulatedNowUtc.add(Duration(seconds: durSecs)),
      upgradingCostCash: cost,
    );
    return _snapshot();
  }

  @override
  Future<ScienceHubSnapshot> speedupResearch({
    required String techKey,
    required String idempotencyKey,
  }) async {
    final int lvl = _progress[techKey]?.level ?? 0;
    _profile = _profile.copyWith(bullion: _profile.bullion - 3);
    _progress[techKey] = PlayerScienceProgress(
      techKey: techKey,
      level: lvl + 1,
    );
    return _snapshot();
  }

  @override
  Future<ScienceHubSnapshot> cancelResearch({
    required String techKey,
    required String idempotencyKey,
  }) async {
    final PlayerScienceProgress cur = _progress[techKey]!;
    final int refund =
        ScienceCalculator.cancelRefundCash(cur.upgradingCostCash);
    _profile = _profile.copyWith(cash: _profile.cash + refund);
    _progress[techKey] = PlayerScienceProgress(
      techKey: techKey,
      level: cur.level,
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
        hqLevel: 15,
        cash: 500000,
        food: 500000,
        iron: 500000,
        oil: 500000,
        bullion: 100,
        powerScore: 20000,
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
  Future<String> getOrCreateDeviceId() async => 'dev-sci-test';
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

class _MinimalScienceHqRepo implements HqRepository {
  _MinimalScienceHqRepo(this.profile);

  final PlayerProfile profile;

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(
      profile: profile,
      buildings: const <PlayerBuilding>[
        PlayerBuilding(id: 'b-hq', userId: 'player-1', buildingKey: 'parent_hq', level: 15),
        PlayerBuilding(id: 'b-res', userId: 'player-1', buildingKey: 'research_center', level: 10),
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

  group('Step 5.11 + Step 6.3 — 5-Branch Science Tree Catalog & Calculations', () {
    test('defines 69 technologies across 5 branches with Tier I (5), Gates (1), Tier II (10) and accurate bonuses', () {
      expect(ScienceCatalog.nodes.length, 69);
      expect(ScienceCatalog.byBranch(ScienceBranch.military).length, 25);
      expect(ScienceCatalog.byBranch(ScienceBranch.defense).length, 10);
      expect(ScienceCatalog.byBranch(ScienceBranch.artOfWar).length, 12);
      expect(ScienceCatalog.byBranch(ScienceBranch.support).length, 11);
      expect(ScienceCatalog.byBranch(ScienceBranch.economy).length, 11);

      for (final ScienceTechNode node in ScienceCatalog.nodes) {
        expect(<int>[1, 5, 10].contains(node.maxLevel), isTrue);
        if (node.isGateCapstone) {
          expect(node.maxLevel, 1);
        }
      }

      // Check prerequisite gating
      final ScienceTechNode infantryAtk =
          ScienceCatalog.byKey('mil_infantry_attack')!;
      expect(ScienceCalculator.isPrereqMet(infantryAtk, const <String, PlayerScienceProgress>{}), isFalse);
      expect(
        ScienceCalculator.isPrereqMet(
          infantryAtk,
          const <String, PlayerScienceProgress>{
            'mil_combat_doctrine': PlayerScienceProgress(
              techKey: 'mil_combat_doctrine',
              level: 1,
            ),
          },
        ),
        isTrue,
      );

      // Check cancel 50% refund & research speed duration scaling
      expect(ScienceCalculator.cancelRefundCash(15000), 7500);
      final int normalSecs = ScienceCalculator.durationSecsForNextLevel(infantryAtk, 0);
      final int fastSecs = ScienceCalculator.durationSecsForNextLevel(
        infantryAtk,
        0,
        researchSpeedBonusBps: 4000,
      );
      expect(fastSecs < normalSecs, isTrue);

      // Check aggregated bonuses across military/support/economy
      final ScienceBonusesSummary summary = ScienceCalculator.aggregateBonuses(
        const <String, PlayerScienceProgress>{
          'mil_combat_doctrine': PlayerScienceProgress(techKey: 'mil_combat_doctrine', level: 2),
          'mil_infantry_attack': PlayerScienceProgress(techKey: 'mil_infantry_attack', level: 3),
          'sup_hospital_capacity': PlayerScienceProgress(techKey: 'sup_hospital_capacity', level: 2),
          'dev_construction_speed': PlayerScienceProgress(techKey: 'dev_construction_speed', level: 4),
        },
      );
      expect(summary.bps('mil_all_attack_bps'), 1000);
      expect(summary.bps('infantry_attack_bps'), 3000);
      expect(summary.bps('sup_hospital_cap_bps'), 1600);
      expect(summary.bps('dev_construction_speed_bps'), 1400);
      expect(summary.totalSciencePower > 0, isTrue);
    });
  });

  group('Step 5.11 + Step 6.3 — Radial ScienceHubScreen & Circular Tree Flows', () {
    testWidgets(
      'navigates radial hub & all 5 branches, researches & speeds up Combat Doctrine, unlocks & starts Infantry Firepower, then cancels for 50% cash refund',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مختبر العلوم',
          hqLevel: 15,
          cash: 500000,
          food: 500000,
          iron: 500000,
          oil: 500000,
          bullion: 100,
          powerScore: 20000,
        );
        final _FakeScienceRepository repo =
            _FakeScienceRepository(initialProfile: profile);
        final ServerTimeSync timeSync = ServerTimeSync()
          ..syncWithServerUtc(repo.simulatedNowUtc);

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              scienceRepositoryProvider.overrideWithValue(repo),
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
              home: const ScienceHubScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Starts on Radial Institute Hub
        expect(find.byKey(const Key('science_radial_hub')), findsOneWidget);

        // Open Military branch via Radial Hub medallion
        await tester.tap(find.byKey(const Key('science_hub_branch_military')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('science_node_mil_combat_doctrine')), findsOneWidget);

        // Check all remaining 4 branch tabs work cleanly (defense, art_of_war, support, economy)
        await tester.ensureVisible(find.byKey(const Key('science_branch_tab_1')));
        await tester.tap(find.byKey(const Key('science_branch_tab_1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('science_node_dev_wall_durability')), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('science_branch_tab_2')));
        await tester.tap(find.byKey(const Key('science_branch_tab_2')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('science_node_aow_war_doctrine')), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('science_branch_tab_3')));
        await tester.tap(find.byKey(const Key('science_branch_tab_3')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('science_node_sup_gather_speed')), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('science_branch_tab_4')));
        await tester.tap(find.byKey(const Key('science_branch_tab_4')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('science_node_eco_city_revenue')), findsOneWidget);

        // Return to Military branch (tab 0)
        await tester.ensureVisible(find.byKey(const Key('science_branch_tab_0')));
        await tester.tap(find.byKey(const Key('science_branch_tab_0')));
        await tester.pumpAndSettle();

        // Start Combat Doctrine
        await tester.ensureVisible(find.byKey(const Key('science_node_mil_combat_doctrine')));
        await tester.tap(find.byKey(const Key('science_node_mil_combat_doctrine')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('start_science_research_button')));
        await tester.pumpAndSettle();
        expect(repo._progress['mil_combat_doctrine']?.hasPendingTimer, isTrue);

        // Speedup Combat Doctrine via top active banner -> Lv 1
        await tester.tap(find.byKey(const Key('banner_speedup_science_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_bullion_speedup_button')));
        await tester.pumpAndSettle();
        expect(repo._progress['mil_combat_doctrine']?.level, 1);

        // Now Infantry Attack is unlocked! Start and cancel with 50% cash refund
        final int cashBeforeInfantry = repo._profile.cash;
        await tester.ensureVisible(find.byKey(const Key('science_node_mil_infantry_attack')));
        await tester.tap(find.byKey(const Key('science_node_mil_infantry_attack')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('start_science_research_button')));
        await tester.pumpAndSettle();
        expect(repo._profile.cash, cashBeforeInfantry - 10000);

        await tester.tap(find.byKey(const Key('banner_cancel_science_button')));
        await tester.pumpAndSettle();
        expect(repo._profile.cash, cashBeforeInfantry - 5000);
        expect(repo._progress['mil_infantry_attack']?.hasPendingTimer, isFalse);
      },
    );

    testWidgets(
      'shows open_research_hub_button on research_center in BuildingUpgradeSheet',
      (WidgetTester tester) async {
        const PlayerProfile profile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مختبر العلوم',
          hqLevel: 15,
          cash: 500000,
          bullion: 50,
          powerScore: 20000,
        );
        final _MinimalScienceHqRepo hqRepo = _MinimalScienceHqRepo(profile);
        final ServerTimeSync timeSync = ServerTimeSync();
        final HqController controller =
            HqController(repository: hqRepo, serverTimeSync: timeSync);
        await controller.initializeCity(userId: 'player-1', fallbackProfile: profile);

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
                body: BuildingUpgradeSheet(buildingKey: 'research_center'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('open_research_hub_button')), findsOneWidget);
        expect(find.byKey(const Key('building_tab_specialty')), findsOneWidget);
      },
    );
  });
}
