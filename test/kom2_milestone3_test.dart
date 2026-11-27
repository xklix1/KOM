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
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/data/combat_repository.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/operations_rallies_tab.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/world_map_hud.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_detail_sheet.dart';
import 'package:kom/features/research/data/science_repository.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:kom/features/research/presentation/science_hub_screen.dart';

final DateTime _m3Now = DateTime.utc(2026, 11, 25, 18, 0, 0);

const PlayerProfile _m3Profile = PlayerProfile(
  id: 'player-m3',
  accountCode: 'KOM-M3',
  displayName: 'قائد الميدان',
  hqLevel: 15,
  cash: 600000,
  food: 400000,
  iron: 400000,
  oil: 300000,
  bullion: 200,
  powerScore: 42000,
  vipLevel: 4,
  stamina: 80,
  staminaMax: 120,
  maxRebelLevelDefeated: 0,
);

class _FakeM3ScienceRepo implements ScienceRepository {
  @override
  Future<ScienceHubSnapshot> cancelResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      syncScienceHub(userId: _m3Profile.id);

  @override
  Future<ScienceHubSnapshot> speedupResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      syncScienceHub(userId: _m3Profile.id);

  @override
  Future<ScienceHubSnapshot> startResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      syncScienceHub(userId: _m3Profile.id);

  @override
  Future<ScienceHubSnapshot> syncScienceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
    int fallbackCenterLevel = 1,
  }) async {
    return ScienceHubSnapshot(
      researchCenterLevel: fallbackCenterLevel,
      progressByKey: const <String, PlayerScienceProgress>{
        'mil_combat_doctrine':
            PlayerScienceProgress(techKey: 'mil_combat_doctrine', level: 2),
        'aow_war_doctrine':
            PlayerScienceProgress(techKey: 'aow_war_doctrine', level: 3),
      },
      bonuses: ScienceCalculator.aggregateBonuses(
        const <String, PlayerScienceProgress>{
          'mil_combat_doctrine':
              PlayerScienceProgress(techKey: 'mil_combat_doctrine', level: 2),
          'aow_war_doctrine':
              PlayerScienceProgress(techKey: 'aow_war_doctrine', level: 3),
        },
      ),
      profile: fallbackProfile ?? _m3Profile,
      serverNowUtc: _m3Now,
    );
  }
}

class _FakeM3CombatRepo implements CombatRepository {
  _FakeM3CombatRepo({
    List<WorldMarch>? initialMarches,
    PlayerProfile? initialProfile,
  })  : marches = initialMarches ?? <WorldMarch>[],
        profile = initialProfile ?? _m3Profile;

  List<WorldMarch> marches;
  final int maxMarches = 3;
  PlayerProfile profile;
  Completer<void>? recallCompleter;
  String? lastRecalledMarchId;
  String? lastRecallIdempotencyKey;

  @override
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return CombatSnapshot(
      profile: profile,
      defense: CityDefenseState(userId: userId, wallLevel: 5),
      units: const <PlayerUnitStack>[
        PlayerUnitStack(
          id: 'u1',
          userId: 'player-m3',
          unitType: UnitType.infantry,
          tier: 3,
          readyCount: 200,
        ),
        PlayerUnitStack(
          id: 'u2',
          userId: 'player-m3',
          unitType: UnitType.cargo,
          tier: 2,
          readyCount: 100,
        ),
      ],
      marches: List<WorldMarch>.from(marches),
      rallies: const <WorldRally>[],
      reports: const <BattleReport>[],
      maxMarches: maxMarches,
    );
  }

  @override
  Future<void> recallMarch({
    required String marchId,
    required String idempotencyKey,
  }) async {
    lastRecalledMarchId = marchId;
    lastRecallIdempotencyKey = idempotencyKey;
    if (recallCompleter != null) {
      await recallCompleter!.future;
    }
    marches = marches.map((WorldMarch m) {
      if (m.id != marchId) return m;
      return WorldMarch(
        id: m.id,
        ownerUserId: m.ownerUserId,
        ownerName: m.ownerName,
        marchType: m.marchType,
        origin: m.origin,
        target: m.target,
        targetLabel: m.targetLabel,
        units: m.units,
        departedAtUtc: m.departedAtUtc,
        arrivesAtUtc: _m3Now,
        returnsAtUtc: _m3Now.add(const Duration(seconds: 30)),
        status: 'returning',
        lootOil: 1200,
      );
    }).toList();
  }

  @override
  Future<void> activatePeaceShield({
    required int durationHours,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> buildTraps({
    required TrapType trapType,
    required int quantity,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> claimCompletedHealing() async {}
  @override
  Future<void> claimCompletedTraining() async {}
  @override
  Future<void> deleteReport(String reportId) async {}
  @override
  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async =>
      0;
  @override
  Future<void> dispatchMarch({
    required MarchType marchType,
    required int targetX,
    required int targetY,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
    List<String> heroKeys = const <String>[],
  }) async {}
  @override
  Future<void> disposeRealtime() async {}
  @override
  Future<void> joinRally({
    required String rallyId,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> launchRally({
    required int targetX,
    required int targetY,
    required int prepMinutes,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> markReportRead(String reportId) async {}
  @override
  Future<void> resolveDueMarches() async {}
  @override
  Future<void> shareReportToChat({
    required String reportId,
    required String channel,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> speedupUnitHealing({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> speedupUnitTraining({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> startHealUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {}
  @override
  Future<bool> toggleReportFavorite(String reportId) async => false;
  @override
  Future<void> trainUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> updateHideoutShelter({
    required UnitType unitType,
    required int tier,
    required int shelteredCount,
  }) async {}
  @override
  Future<void> upgradeDefenseStructure({
    required DefenseStructureType structure,
    required String idempotencyKey,
  }) async {}
  @override
  Future<void> vaultTransferCash({
    required bool isDeposit,
    required int amount,
    required String idempotencyKey,
  }) async {}
  @override
  Stream<void> watchCombatChanges(String userId) => const Stream<void>.empty();
}

class _FakeM3WorldMapRepo implements WorldMapRepository {
  _FakeM3WorldMapRepo(this.tiles);

  final List<WorldMapTile> tiles;

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => const WorldMapTile(
        x: 100,
        y: 100,
        tileType: WorldTileType.playerHq,
        level: 15,
        ownerUserId: 'player-m3',
        ownerName: 'قائد الميدان',
      );

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(
    MapViewportBounds bounds,
  ) async =>
      tiles;

  @override
  Future<List<WorldMapBookmark>> fetchBookmarks(String userId) async =>
      const <WorldMapBookmark>[];

  @override
  Future<WorldMapBookmark> saveBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'favorite',
  }) async =>
      WorldMapBookmark(id: 'b1', x: x, y: y, label: label, category: category);

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {}

  @override
  Stream<WorldMapTile> watchTileUpdates() => const Stream<WorldMapTile>.empty();

  @override
  Future<void> disposeRealtime() async {}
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
  Future<DateTime> fetchServerNowUtc() async => _m3Now;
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
  Future<String> getOrCreateDeviceId() async => 'dev-m3-test';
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
  _FixedBootController(this._profile, ServerTimeSync timeSync)
      : super(
          repository: _StubBootRepo(_profile),
          isBackendConfigured: true,
          deviceIdentityService: _StubDeviceService(),
          appEnvironmentService: _StubEnvService(),
          configCacheService: _StubConfigCache(),
          serverTimeSync: timeSync,
        ) {
    state = BootState(
      gateStatus: BootGateStatus.ready,
      playerProfile: _profile,
    );
  }

  final PlayerProfile _profile;
}

Widget _wrapApp(
  Widget child, {
  required Locale locale,
  List<Override> overrides = const <Override>[],
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides,
    child: MaterialApp(
      locale: locale,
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
      home: child,
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('KOM 2.0 Milestone 3 — 5-Branch Science & Research Institute', () {
    test(
      'aggregates March Leadership gates (2 -> 5 marches), Art of War debuffs, and Support gather speed',
      () {
        final ScienceBonusesSummary sum = ScienceCalculator.aggregateBonuses(
          const <String, PlayerScienceProgress>{
            'mil_leadership_1':
                PlayerScienceProgress(techKey: 'mil_leadership_1', level: 1),
            'mil_leadership_2':
                PlayerScienceProgress(techKey: 'mil_leadership_2', level: 1),
            'mil_leadership_3':
                PlayerScienceProgress(techKey: 'mil_leadership_3', level: 1),
            'aow_war_doctrine':
                PlayerScienceProgress(techKey: 'aow_war_doctrine', level: 4),
            'aow_debuff_infantry_def':
                PlayerScienceProgress(techKey: 'aow_debuff_infantry_def', level: 4),
            'aow_debuff_enemy_speed':
                PlayerScienceProgress(techKey: 'aow_debuff_enemy_speed', level: 5),
            'sup_gather_speed':
                PlayerScienceProgress(techKey: 'sup_gather_speed', level: 5),
            'sup_field_logistics':
                PlayerScienceProgress(techKey: 'sup_field_logistics', level: 1),
            'sup_gather_speed_2':
                PlayerScienceProgress(techKey: 'sup_gather_speed_2', level: 4),
          },
        );

        expect(sum.maxConcurrentMarches, 5);
        expect(sum.bps('debuff_enemy_all_attack_bps'), 600);
        expect(sum.bps('debuff_enemy_all_defense_bps'), 600);
        expect(sum.bps('debuff_enemy_infantry_defense_bps'), 1000);
        expect(sum.bps('debuff_enemy_speed_bps'), 1000);
        // 5*600 + 1*1000 + 4*700 = 6800 bps (+68% gather speed)
        expect(sum.bps('sup_gather_speed_bps'), 6800);
      },
    );

    for (final Locale locale in <Locale>[
      AppConstants.arabicLocale,
      AppConstants.englishLocale,
    ]) {
      testWidgets(
        'Radial Institute Hub & Circular Diamond Tree render at 360x640 with zero overflow (${locale.languageCode})',
        (WidgetTester tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 640));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final _FakeM3ScienceRepo repo = _FakeM3ScienceRepo();
          final ServerTimeSync timeSync = ServerTimeSync()
            ..syncWithServerUtc(_m3Now);

          await tester.pumpWidget(
            _wrapApp(
              const ScienceHubScreen(),
              locale: locale,
              overrides: <Override>[
                scienceRepositoryProvider.overrideWithValue(repo),
                serverTimeProvider.overrideWith((Ref _) => timeSync),
                bootControllerProvider.overrideWith(
                  (Ref _) => _FixedBootController(_m3Profile, timeSync),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('science_radial_hub')), findsOneWidget);
          for (final ScienceBranch br in ScienceBranch.values) {
            expect(
              find.byKey(Key('science_hub_branch_${br.key}')),
              findsOneWidget,
            );
          }

          // Enter Art of War tree
          await tester.tap(find.byKey(const Key('science_hub_branch_art_of_war')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('science_radial_hub')), findsNothing);
          expect(
            find.byKey(const Key('science_node_aow_war_doctrine')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('science_node_aow_debuff_infantry_def')),
            findsOneWidget,
          );

          // Open circular node detail sheet & return to Radial Hub
          await tester.tap(
            find.byKey(const Key('science_node_aow_debuff_infantry_def')),
          );
          await tester.pumpAndSettle();
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const Key('science_back_to_hub_button')),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('science_radial_hub')), findsOneWidget);
        },
      );
    }
  });

  group('KOM 2.0 Milestone 3 — Stamina, Timed Gather, Recall & Rebels Lv.1-30',
      () {
    test(
      'computes +1 stamina per 5m regen, timed gather duration scaling, and live estimatedGatheredAt',
      () {
        final PlayerProfile recovering = _m3Profile.copyWith(
          stamina: 80,
          staminaMax: 120,
          staminaUpdatedAt: _m3Now,
        );
        expect(
          recovering.effectiveStaminaAt(_m3Now.add(const Duration(minutes: 75))),
          95,
        );
        expect(
          recovering.effectiveStaminaAt(_m3Now.add(const Duration(hours: 10))),
          120,
        );
        expect(
          recovering.nextStaminaRegenIn(_m3Now.add(const Duration(minutes: 2))),
          const Duration(minutes: 3),
        );

        final Duration slowGather = CombatCalculator.estimateGatherDuration(
          targetCap: 12000,
          tileLevel: 5,
          gatherSpeedBps: 0,
        );
        final Duration fastGather = CombatCalculator.estimateGatherDuration(
          targetCap: 12000,
          tileLevel: 5,
          gatherSpeedBps: 6000,
        );
        expect(fastGather < slowGather, isTrue);

        final WorldMarch gatherMarch = WorldMarch(
          id: 'march-g1',
          ownerUserId: _m3Profile.id,
          ownerName: _m3Profile.displayName,
          marchType: MarchType.gather,
          origin: const MapCoord(x: 100, y: 100),
          target: const MapCoord(x: 104, y: 102),
          targetLabel: 'بئر بترول',
          units: const <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.cargo, tier: 2, count: 50),
          ],
          departedAtUtc: _m3Now.subtract(const Duration(seconds: 60)),
          arrivesAtUtc: _m3Now.subtract(const Duration(seconds: 30)),
          returnsAtUtc: _m3Now.add(const Duration(seconds: 90)),
          status: 'gathering',
          gatheringStartedAtUtc: _m3Now.subtract(const Duration(seconds: 30)),
          gatheringEndsAtUtc: _m3Now.add(const Duration(seconds: 30)),
          gatherRatePerSec: 40.0,
          targetResourceCap: 2400,
        );

        expect(gatherMarch.isGathering, isTrue);
        expect(gatherMarch.canRecall, isTrue);
        expect(gatherMarch.isActive, isTrue);
        expect(gatherMarch.progressAt(_m3Now), closeTo(0.5, 0.05));
        expect(gatherMarch.estimatedGatheredAt(_m3Now), 1200);
        expect(gatherMarch.isReadyToResolveAt(_m3Now), isFalse);
        expect(
          gatherMarch.isReadyToResolveAt(_m3Now.add(const Duration(seconds: 35))),
          isTrue,
        );
      },
    );

    for (final Locale locale in <Locale>[
      AppConstants.arabicLocale,
      AppConstants.englishLocale,
    ]) {
      testWidgets(
        'WorldMapHudOverlay shows Stamina pill (95/120) at 360x640 with zero overflow (${locale.languageCode})',
        (WidgetTester tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 640));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final PlayerProfile profileWithRegen = _m3Profile.copyWith(
            stamina: 80,
            staminaMax: 120,
            staminaUpdatedAt: _m3Now,
          );
          final DateTime hudNow = _m3Now.add(const Duration(minutes: 75));

          await tester.pumpWidget(
            _wrapApp(
              Scaffold(
                body: WorldMapHudOverlay(
                  mapState: const WorldMapState(
                    currentUserId: 'player-m3',
                    cameraCenter: MapCoord(x: 112, y: 108),
                  ),
                  isArabic: locale.languageCode == 'ar',
                  profile: profileWithRegen,
                  serverNowUtc: hudNow,
                  homeDistanceTiles: 12,
                  homeDirectionRadians: 0.5,
                  onBackTap: () {},
                  onCoordPillTap: () {},
                  onJumpToMyHqTap: () {},
                  onJumpToExchangeTap: () {},
                  onZoomInTap: () {},
                  onZoomOutTap: () {},
                  onBookmarksTap: () {},
                  onRefreshTap: () {},
                  onFilterSelected: (WorldTileType? _) {},
                ),
              ),
              locale: locale,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('map_stamina_pill')), findsOneWidget);
          expect(
            find.byKey(const Key('map_home_direction_pill')),
            findsOneWidget,
          );
          expect(find.textContaining('95/120'), findsOneWidget);
        },
      );
    }

    test(
      'CombatController.recallMarch waits for server confirmation and sends UUID v4 idempotency key',
      () async {
        final Completer<void> recallGate = Completer<void>();
        final WorldMarch gatherMarch = WorldMarch(
          id: 'march-recall-1',
          ownerUserId: _m3Profile.id,
          ownerName: _m3Profile.displayName,
          marchType: MarchType.gather,
          origin: const MapCoord(x: 100, y: 100),
          target: const MapCoord(x: 105, y: 105),
          targetLabel: 'منجم معادن',
          units: const <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.cargo, tier: 2, count: 50),
          ],
          departedAtUtc: _m3Now.subtract(const Duration(minutes: 2)),
          arrivesAtUtc: _m3Now.subtract(const Duration(minutes: 1)),
          returnsAtUtc: _m3Now.add(const Duration(minutes: 3)),
          status: 'gathering',
          gatheringStartedAtUtc: _m3Now.subtract(const Duration(minutes: 1)),
          gatheringEndsAtUtc: _m3Now.add(const Duration(minutes: 1)),
          gatherRatePerSec: 30.0,
          targetResourceCap: 3600,
        );
        final _FakeM3CombatRepo repo =
            _FakeM3CombatRepo(initialMarches: <WorldMarch>[gatherMarch])
              ..recallCompleter = recallGate;
        final ServerTimeSync timeSync = ServerTimeSync()
          ..syncWithServerUtc(_m3Now);
        final CombatController controller = CombatController(
          repository: repo,
          serverTimeSync: timeSync,
        );
        addTearDown(controller.dispose);

        await controller.initializeCombat(
          userId: _m3Profile.id,
          fallbackProfile: _m3Profile,
        );
        expect(controller.state.maxMarches, 3);
        expect(controller.state.activeMarches.single.status, 'gathering');

        final Future<bool> pendingRecall =
            controller.recallMarch('march-recall-1');
        // Zero optimistic mutation while waiting on server RPC:
        expect(controller.state.activeMarches.single.status, 'gathering');

        recallGate.complete();
        final bool ok = await pendingRecall;
        expect(ok, isTrue);
        expect(repo.lastRecalledMarchId, 'march-recall-1');
        expect(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ).hasMatch(repo.lastRecallIdempotencyKey ?? ''),
          isTrue,
        );
        expect(controller.state.activeMarches.single.status, 'returning');
      },
    );

    testWidgets(
      'OperationsRalliesTab renders gathering countdown, march limit, and Recall button at 360x640',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? recalledId;
        final WorldMarch gatherMarch = WorldMarch(
          id: 'm-ops-1',
          ownerUserId: _m3Profile.id,
          ownerName: _m3Profile.displayName,
          marchType: MarchType.gather,
          origin: const MapCoord(x: 100, y: 100),
          target: const MapCoord(x: 102, y: 103),
          targetLabel: 'بئر بترول',
          units: const <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.cargo, tier: 2, count: 40),
          ],
          departedAtUtc: _m3Now.subtract(const Duration(seconds: 40)),
          arrivesAtUtc: _m3Now.subtract(const Duration(seconds: 20)),
          returnsAtUtc: _m3Now.add(const Duration(seconds: 60)),
          status: 'gathering',
          gatheringStartedAtUtc: _m3Now.subtract(const Duration(seconds: 20)),
          gatheringEndsAtUtc: _m3Now.add(const Duration(seconds: 40)),
          gatherRatePerSec: 25.0,
          targetResourceCap: 1500,
        );

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: SingleChildScrollView(
                padding: AppSpacing.pagePadding,
                child: OperationsRalliesTab(
                  combatState: CombatState(
                    profile: _m3Profile,
                    marches: <WorldMarch>[gatherMarch],
                    maxMarches: 3,
                  ),
                  currentUserId: _m3Profile.id,
                  serverNowUtc: _m3Now,
                  isArabic: true,
                  onSyncDueMarches: () {},
                  onJoinRallyTap: (WorldRally _) {},
                  onRecallMarch: (WorldMarch m) => recalledId = m.id,
                ),
              ),
            ),
            locale: AppConstants.arabicLocale,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('1/3'), findsOneWidget);
        expect(find.byKey(const Key('recall_march_m-ops-1')), findsOneWidget);
        await tester.tap(find.byKey(const Key('recall_march_m-ops-1')));
        await tester.pump();
        expect(recalledId, 'm-ops-1');
      },
    );

    testWidgets(
      'WorldTileDetailSheet enforces Rebel Camp Lv.1-30 sequential unlock & stamina gating and supports Occupied Node Raid/Recall',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final List<WorldMapTile> tiles = <WorldMapTile>[
          const WorldMapTile(
            x: 101,
            y: 101,
            tileType: WorldTileType.rebelCamp,
            level: 1,
            ownerName: 'معسكر متمردين Lv.1',
            ownerPower: 345,
          ),
          const WorldMapTile(
            x: 102,
            y: 102,
            tileType: WorldTileType.rebelCamp,
            level: 5,
            ownerName: 'معسكر متمردين Lv.5',
            ownerPower: 3625,
          ),
          WorldMapTile(
            x: 103,
            y: 103,
            tileType: WorldTileType.oilWell,
            level: 4,
            ownerName: 'بئر بترول',
            resourceRemaining: 80000,
            resourceCapacity: 100000,
            occupyingMarchId: 'm-rival',
            occupyingUserId: 'rival-user',
            occupyingOwnerName: 'خصم قوي',
            occupyingAllianceTag: 'RVL',
            occupyingEndsAtUtc: _m3Now.add(const Duration(minutes: 5)),
          ),
          WorldMapTile(
            x: 104,
            y: 104,
            tileType: WorldTileType.mineralMine,
            level: 3,
            ownerName: 'منجم معادن',
            resourceRemaining: 60000,
            resourceCapacity: 75000,
            occupyingMarchId: 'm-mine',
            occupyingUserId: _m3Profile.id,
            occupyingOwnerName: _m3Profile.displayName,
            occupyingEndsAtUtc: _m3Now.add(const Duration(minutes: 4)),
          ),
        ];

        Future<void> pumpSheet({
          required MapCoord coord,
          required PlayerProfile profile,
        }) async {
          final ServerTimeSync timeSync = ServerTimeSync()
            ..syncWithServerUtc(_m3Now);
          final _FakeM3WorldMapRepo mapRepo = _FakeM3WorldMapRepo(tiles);
          final WorldMapController mapCtrl = WorldMapController(
            repository: mapRepo,
          );
          await mapCtrl.initializeWorldMap(userId: profile.id);
          await mapCtrl.loadViewportAround(const MapCoord(x: 102, y: 102));

          final _FakeM3CombatRepo combatRepo =
              _FakeM3CombatRepo(initialProfile: profile);
          final CombatController combatCtrl = CombatController(
            repository: combatRepo,
            serverTimeSync: timeSync,
          );
          await combatCtrl.initializeCombat(
            userId: profile.id,
            fallbackProfile: profile,
          );

          await tester.pumpWidget(
            _wrapApp(
              Scaffold(body: WorldTileDetailSheet(coord: coord)),
              locale: AppConstants.arabicLocale,
              overrides: <Override>[
                serverTimeProvider.overrideWith((Ref _) => timeSync),
                bootControllerProvider.overrideWith(
                  (Ref _) => _FixedBootController(profile, timeSync),
                ),
                worldMapControllerProvider.overrideWith((Ref _) => mapCtrl),
                combatControllerProvider.overrideWith((Ref _) => combatCtrl),
              ],
            ),
          );
          await tester.pumpAndSettle();
        }

        // 1. Rebel Lv.5 locked when maxRebelLevelDefeated == 0
        await pumpSheet(
          coord: const MapCoord(x: 102, y: 102),
          profile: _m3Profile.copyWith(stamina: 120, maxRebelLevelDefeated: 0),
        );
        final KomPrimaryButton lockedBtn = tester.widget<KomPrimaryButton>(
          find.byKey(const Key('tile_action_attack_rebel')),
        );
        expect(lockedBtn.onPressed, isNull);

        // 2. Rebel Lv.1 blocked when stamina < 10
        await pumpSheet(
          coord: const MapCoord(x: 101, y: 101),
          profile: _m3Profile.copyWith(stamina: 5, maxRebelLevelDefeated: 0),
        );
        final KomPrimaryButton lowStamBtn = tester.widget<KomPrimaryButton>(
          find.byKey(const Key('tile_action_attack_rebel')),
        );
        expect(lowStamBtn.onPressed, isNull);

        // 3. Rebel Lv.1 enabled when stamina >= 10
        await pumpSheet(
          coord: const MapCoord(x: 101, y: 101),
          profile: _m3Profile.copyWith(stamina: 120, maxRebelLevelDefeated: 0),
        );
        final KomPrimaryButton readyBtn = tester.widget<KomPrimaryButton>(
          find.byKey(const Key('tile_action_attack_rebel')),
        );
        expect(readyBtn.onPressed, isNotNull);

        // 4. Rival-occupied resource node shows PvP Raid button
        await pumpSheet(
          coord: const MapCoord(x: 103, y: 103),
          profile: _m3Profile,
        );
        expect(find.byKey(const Key('tile_action_raid_node')), findsOneWidget);

        // 5. Own-occupied resource node shows Recall Convoy button
        await pumpSheet(
          coord: const MapCoord(x: 104, y: 104),
          profile: _m3Profile,
        );
        expect(find.byKey(const Key('tile_action_recall')), findsOneWidget);
      },
    );
  });
}
