import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/data/combat_repository.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/domain/five_stat_combat_engine.dart';
import 'package:kom/features/combat/presentation/battle_report_detail_screen.dart';
import 'package:kom/features/combat/presentation/widgets/battle_reports_tab.dart';
import 'package:kom/features/combat/presentation/widgets/unit_training_tab.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

final RegExp _uuidV4Regex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

const PlayerProfile _m2Profile = PlayerProfile(
  id: 'm2-player-1',
  accountCode: 'KOM-M2TEST',
  displayName: 'قائد الفيلق',
  hqLevel: 15,
  vipLevel: 2,
  cash: 400000,
  food: 300000,
  iron: 250000,
  oil: 150000,
  bullion: 200,
  powerScore: 28000,
);

class _FakeM2CombatRepo implements CombatRepository {
  _FakeM2CombatRepo({List<BattleReport>? initialReports})
      : reports = initialReports ?? <BattleReport>[];

  List<BattleReport> reports;
  Completer<bool>? toggleFavoriteCompleter;
  Completer<void>? shareCompleter;
  Completer<void>? deleteCompleter;
  String? lastShareChannel;
  String? lastShareReportId;
  String? lastShareIdempotencyKey;
  String? lastDeletedReportId;
  final List<String> markedReadIds = <String>[];

  @override
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return CombatSnapshot(
      profile: fallbackProfile ?? _m2Profile,
      defense: CityDefenseState(userId: userId, wallLevel: 5, antiArmorTraps: 20),
      units: const <PlayerUnitStack>[],
      marches: const <WorldMarch>[],
      rallies: const <WorldRally>[],
      reports: List<BattleReport>.from(reports),
    );
  }

  @override
  Future<void> markReportRead(String reportId) async {
    markedReadIds.add(reportId);
    for (int i = 0; i < reports.length; i++) {
      if (reports[i].id == reportId) {
        reports[i] = reports[i].copyWith(isRead: true);
      }
    }
  }

  @override
  Future<bool> toggleReportFavorite(String reportId) async {
    if (toggleFavoriteCompleter != null) {
      final bool res = await toggleFavoriteCompleter!.future;
      for (int i = 0; i < reports.length; i++) {
        if (reports[i].id == reportId) {
          reports[i] = reports[i].copyWith(isFavorite: res);
        }
      }
      return res;
    }
    for (int i = 0; i < reports.length; i++) {
      if (reports[i].id == reportId) {
        final bool next = !reports[i].isFavorite;
        reports[i] = reports[i].copyWith(isFavorite: next);
        return next;
      }
    }
    return false;
  }

  @override
  Future<void> deleteReport(String reportId) async {
    lastDeletedReportId = reportId;
    if (deleteCompleter != null) {
      await deleteCompleter!.future;
    }
    reports.removeWhere((BattleReport r) => r.id == reportId);
  }

  @override
  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async {
    final int before = reports.length;
    reports.removeWhere((BattleReport r) {
      final bool match = switch (filter) {
        'battles' => r.isBattleReport,
        'recon' => r.reportType == 'spy' || r.reportType == 'gather',
        'favorites' => r.isFavorite,
        _ => true,
      };
      if (!match) return false;
      if (filter != 'favorites' && !includeFavorites && r.isFavorite) {
        return false;
      }
      return true;
    });
    return before - reports.length;
  }

  @override
  Future<void> shareReportToChat({
    required String reportId,
    required String channel,
    required String idempotencyKey,
  }) async {
    lastShareReportId = reportId;
    lastShareChannel = channel;
    lastShareIdempotencyKey = idempotencyKey;
    if (shareCompleter != null) {
      await shareCompleter!.future;
    }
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
  Future<void> resolveDueMarches() async {}

  @override
  Future<void> recallMarch({
    required String marchId,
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

BattleReport _buildRichBattleReport({
  String id = 'rep-battle-1',
  bool isFavorite = false,
  bool isRead = false,
}) {
  final CombatSimulationResult sim = FiveStatCombatEngine.simulate(
    const CombatSimulationInput(
      attackerEntries: <UnitOrderEntry>[
        UnitOrderEntry(unitType: UnitType.infantry, tier: 4, count: 200),
        UnitOrderEntry(unitType: UnitType.cargo, tier: 4, count: 80),
      ],
      defenderEntries: <UnitOrderEntry>[
        UnitOrderEntry(unitType: UnitType.warMachines, tier: 3, count: 140),
      ],
      attackerBuffs: CombatSideBuffs(
        allAttackBps: 1500,
        allSpeedBps: 800,
        classAttackBps: <UnitType, int>{UnitType.infantry: 1200},
      ),
      defenderBuffs: CombatSideBuffs(
        allDefenseBps: 900,
        classDefenseBps: <UnitType, int>{UnitType.warMachines: 600},
      ),
      defenderWallLevel: 6,
      defenderTrapsCount: 40,
    ),
  );

  return BattleReport(
    id: id,
    userId: _m2Profile.id,
    reportType: 'attack',
    title: 'تقرير هجوم: مقر المنافس',
    target: const MapCoord(x: 112, y: 124),
    attackerName: 'قائد الفيلق',
    defenderName: 'حصن الخصم',
    outcome: sim.attackerWon ? 'victory' : 'defeat',
    lootCash: 185000,
    lootFood: 75000,
    lootIron: 42000,
    lootOil: 18000,
    attackerLosses: sim.details.attackerTotals.totalLosses,
    defenderLosses: sim.details.defenderTotals.totalLosses,
    trapsTriggered: 40,
    isRead: isRead,
    isFavorite: isFavorite,
    createdAtUtc: DateTime.utc(2026, 11, 25, 14, 30),
    richDetails: sim.details,
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('KOM 2.0 Milestone 2 - 5-Stat Opposed Combat Engine', () {
    test('enforces 15% damage floor, speed First Strike, 45% evasion dodge cap, cargo siege reduction, and hospital cap', () {
      // 1. Overwhelmed attack hits 15% floor (never 0) and defender wins
      final CombatSimulationResult floored = FiveStatCombatEngine.simulate(
        const CombatSimulationInput(
          attackerEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.infantry, tier: 1, count: 10),
          ],
          defenderEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.snipers, tier: 10, count: 500),
          ],
        ),
      );
      expect(floored.attackerWon, isFalse);
      expect(floored.attackerAttackVsDefenseMultiplier, 0.15);

      // 2. Speed advantage -> First Strike & Evasion dodge capped at 45%
      final CombatSimulationResult speedAndEvasion = FiveStatCombatEngine.simulate(
        const CombatSimulationInput(
          attackerEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.warMachines, tier: 6, count: 120),
          ],
          defenderEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.cargo, tier: 1, count: 120),
          ],
          defenderBuffs: CombatSideBuffs(allEvasionBps: 30000),
        ),
      );
      expect(speedAndEvasion.firstStrikeSide, 'attacker');
      expect(speedAndEvasion.defenderDodgePct, lessThanOrEqualTo(0.45));
      expect(speedAndEvasion.defenderDodgePct, greaterThan(0.0));

      // 3. Cargo siege bonus reduces wall/trap power up to 35%
      final CombatSimulationResult withCargo = FiveStatCombatEngine.simulate(
        const CombatSimulationInput(
          attackerEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.cargo, tier: 4, count: 100),
          ],
          defenderEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.infantry, tier: 4, count: 50),
          ],
          defenderWallLevel: 15,
          defenderTrapsCount: 300,
        ),
      );
      expect(withCargo.cargoSiegeReductionPct, closeTo(0.35, 0.001));

      // 4. Hospital capacity caps wounded and puts remainder into dead
      final CombatSimulationResult hospTest = FiveStatCombatEngine.simulate(
        const CombatSimulationInput(
          attackerEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.infantry, tier: 2, count: 300),
          ],
          defenderEntries: <UnitOrderEntry>[
            UnitOrderEntry(unitType: UnitType.snipers, tier: 5, count: 300),
          ],
          attackerHospitalCap: 15,
          attackerHospitalUsed: 5,
        ),
      );
      expect(hospTest.details.attackerTotals.wounded, lessThanOrEqualTo(10));
      expect(hospTest.details.attackerTotals.dead, greaterThan(0));
    });
  });

  group('KOM 2.0 Milestone 2 - Unit Training UI (5 Stats + Dedicated Barracks)', () {
    testWidgets(
      'UnitTrainingTab renders 5 opposed stats, barracks banner, and renamed classes with zero overflow on 360x640',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            locale: AppConstants.arabicLocale,
            supportedLocales: AppConstants.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: AppSpacing.pagePadding,
                child: UnitTrainingTab(
                  combatState: const CombatState(profile: _m2Profile),
                  hqLevel: 15,
                  cashBalance: _m2Profile.cash,
                  foodBalance: _m2Profile.food,
                  ironBalance: _m2Profile.iron,
                  oilBalance: _m2Profile.oil,
                  barracksLevels: const <String, int>{
                    'infantry_barracks': 5,
                    'snipers_barracks': 3,
                    'war_machines_barracks': 2,
                    'cargo_barracks': 4,
                  },
                  serverNowUtc: DateTime.utc(2026, 11, 25, 14, 0),
                  isArabic: true,
                  onTrainUnits: (UnitType _, int _, int _) async => true,
                  onHealUnits: (UnitType _, int _, int _) async => true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('unit_barracks_banner')), findsOneWidget);
        expect(find.textContaining('ثكنة المشاة'), findsOneWidget);
        expect(find.textContaining('+10%'), findsOneWidget);
        expect(find.text('آلات الحرب'), findsOneWidget);
        expect(find.text('فرق الشحن'), findsOneWidget);
        expect(find.text('هجوم'), findsOneWidget);
        expect(find.text('دفاع'), findsOneWidget);
        expect(find.text('حيوية'), findsOneWidget);
        expect(find.text('سرعة'), findsOneWidget);
        expect(find.text('تفادي'), findsOneWidget);
      },
    );
  });

  group('KOM 2.0 Milestone 2 - Conquerors Battle Report Detail & Inbox', () {
    testWidgets(
      'BattleReportDetailScreen renders Tab 1 & Tab 2, Spy, and Gather cleanly on 360x640 AR & EN',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final BattleReport battleReport = _buildRichBattleReport();
        final _FakeM2CombatRepo repo = _FakeM2CombatRepo(
          initialReports: <BattleReport>[battleReport],
        );
        final ServerTimeSync timeSync = ServerTimeSync();

        Future<CombatController> buildFreshController() async {
          final CombatController c = CombatController(
            repository: repo,
            serverTimeSync: timeSync,
          );
          await c.initializeCombat(
            userId: _m2Profile.id,
            fallbackProfile: _m2Profile,
          );
          return c;
        }

        for (final Locale locale in const <Locale>[
          AppConstants.arabicLocale,
          AppConstants.englishLocale,
        ]) {
          final CombatController controller = await buildFreshController();
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: <Override>[
                serverTimeProvider.overrideWith((Ref _) => timeSync),
                combatRepositoryProvider.overrideWithValue(repo),
                combatControllerProvider.overrideWith((Ref _) => controller),
              ],
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                locale: locale,
                supportedLocales: AppConstants.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: BattleReportDetailScreen(report: battleReport),
              ),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Summary tab overflow in ${locale.languageCode}',
          );

          expect(find.byKey(const Key('report_tab_summary')), findsOneWidget);
          expect(find.byKey(const Key('report_tab_troops')), findsOneWidget);
          expect(find.text('VS'), findsOneWidget);

          // Switch to Tab 2: Troop Details
          await tester.ensureVisible(find.byKey(const Key('report_tab_troops')));
          await tester.tap(find.byKey(const Key('report_tab_troops')));
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Troops tab overflow in ${locale.languageCode}',
          );
          expect(
            find.textContaining(
              locale.languageCode == 'ar' ? 'خسائر' : 'Lost',
            ),
            findsAtLeastNWidgets(2),
          );
        }

        // Spy report detail screen
        final BattleReport spyReport = BattleReport(
          id: 'rep-spy-1',
          userId: _m2Profile.id,
          reportType: 'spy',
          title: 'تقرير استطلاع: قصر المنافس',
          target: const MapCoord(x: 115, y: 128),
          attackerName: 'قائد الفيلق',
          defenderName: 'قصر المنافس',
          outcome: 'intel',
          lootCash: 0,
          attackerLosses: 0,
          defenderLosses: 0,
          trapsTriggered: 0,
          isRead: false,
          createdAtUtc: DateTime.utc(2026, 11, 25, 14, 0),
          unvaultedCashIntel: 42000,
          exposedFoodIntel: 19000,
          exposedIronIntel: 8500,
          exposedOilIntel: 3200,
          vaultCashIntel: 12000,
          wallLevelIntel: 7,
        );

        final CombatController spyController = await buildFreshController();
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              combatRepositoryProvider.overrideWithValue(repo),
              combatControllerProvider.overrideWith((Ref _) => spyController),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: AppConstants.arabicLocale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: BattleReportDetailScreen(report: spyReport),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('كاش مكشوف'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Lv.7'),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Lv.7'), findsOneWidget);
      },
    );

    testWidgets(
      'Favorite, Share to Chat (UUID v4 idempotency_key, zero optimistic mutation), Delete, and Filters work accurately',
      (WidgetTester tester) async {
        final BattleReport battleRep = _buildRichBattleReport(
          id: 'rep-b1',
          isFavorite: false,
        );
        final BattleReport spyRep = BattleReport(
          id: 'rep-s1',
          userId: _m2Profile.id,
          reportType: 'spy',
          title: 'استطلاع المصفاة',
          target: const MapCoord(x: 104, y: 109),
          attackerName: 'قائد الفيلق',
          defenderName: 'هدف استطلاع',
          outcome: 'intel',
          lootCash: 0,
          attackerLosses: 0,
          defenderLosses: 0,
          trapsTriggered: 0,
          isRead: true,
          isFavorite: false,
          createdAtUtc: DateTime.utc(2026, 11, 25, 13, 0),
        );

        final _FakeM2CombatRepo repo = _FakeM2CombatRepo(
          initialReports: <BattleReport>[battleRep, spyRep],
        );
        final ServerTimeSync timeSync = ServerTimeSync();
        final CombatController controller = CombatController(
          repository: repo,
          serverTimeSync: timeSync,
        );
        await controller.initializeCombat(
          userId: _m2Profile.id,
          fallbackProfile: _m2Profile,
        );

        // 1. Inbox filters test
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              combatRepositoryProvider.overrideWithValue(repo),
              combatControllerProvider.overrideWith((Ref _) => controller),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: AppConstants.arabicLocale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Consumer(
                    builder: (BuildContext _, WidgetRef ref, Widget? _) {
                      final CombatState st = ref.watch(combatControllerProvider);
                      return BattleReportsTab(
                        reports: st.reports,
                        isArabic: true,
                        onMarkRead: controller.markReportRead,
                        onToggleFavorite: controller.toggleReportFavorite,
                        onShareToChat: (String id, String ch) =>
                            controller.shareReportToChat(
                          reportId: id,
                          channel: ch,
                        ),
                        onDeleteReport: controller.deleteReport,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('report_card_rep-b1')), findsOneWidget);
        expect(find.byKey(const Key('report_card_rep-s1')), findsOneWidget);

        await tester.tap(find.byKey(const Key('reports_filter_recon')));
        await tester.pump();
        expect(find.byKey(const Key('report_card_rep-b1')), findsNothing);
        expect(find.byKey(const Key('report_card_rep-s1')), findsOneWidget);

        await tester.tap(find.byKey(const Key('reports_filter_battles')));
        await tester.pump();
        expect(find.byKey(const Key('report_card_rep-b1')), findsOneWidget);
        expect(find.byKey(const Key('report_card_rep-s1')), findsNothing);

        // 2. Open battle report -> marks read, test Share UUID v4, Favorite (zero optimistic), and Delete
        await tester.tap(find.byKey(const Key('report_card_rep-b1')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(repo.markedReadIds, contains('rep-b1'));

        // Share to global chat with Completer
        final Completer<void> shareCompleter = Completer<void>();
        repo.shareCompleter = shareCompleter;
        await tester.tap(find.byKey(const Key('report_action_share')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('share_report_global_button')));
        await tester.pump();

        expect(repo.lastShareReportId, 'rep-b1');
        expect(repo.lastShareChannel, 'global');
        expect(_uuidV4Regex.hasMatch(repo.lastShareIdempotencyKey!), isTrue);
        expect(controller.state.isMutating, isTrue);

        shareCompleter.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.state.isMutating, isFalse);

        // Favorite toggle with Completer (zero optimistic mutation while pending)
        final Completer<bool> favCompleter = Completer<bool>();
        repo.toggleFavoriteCompleter = favCompleter;
        await tester.tap(find.byKey(const Key('report_action_favorite')));
        await tester.pump();
        expect(controller.state.reports.first.isFavorite, isFalse);

        favCompleter.complete(true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.state.reports.first.isFavorite, isTrue);

        // Delete favorited report -> shows confirmation dialog, confirms & deletes
        repo.toggleFavoriteCompleter = null;
        await tester.tap(find.byKey(const Key('report_action_delete')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.byKey(const Key('confirm_delete_favorite_report_button')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('confirm_delete_favorite_report_button')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(repo.lastDeletedReportId, 'rep-b1');
        expect(
          controller.state.reports.any((BattleReport r) => r.id == 'rep-b1'),
          isFalse,
        );
      },
    );

    testWidgets(
      'Step 6.13 - Commander Comparison integrates Initiative, Speed, Dodge, signed debuffs, and split class stats while removing middle strip',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final BattleReport customReport = BattleReport(
          id: 'rep-step613',
          userId: _m2Profile.id,
          reportType: 'attack',
          title: 'تقرير هجوم: معركة التحالف',
          target: const MapCoord(x: 112, y: 124),
          attackerName: 'خالد',
          defenderName: 'MiDoOo',
          outcome: 'victory',
          lootCash: 1000,
          attackerLosses: 5,
          defenderLosses: 20,
          trapsTriggered: 0,
          isRead: true,
          createdAtUtc: DateTime.utc(2026, 11, 28, 10, 0),
          richDetails: const BattleReportDetails(
            attackerPowerBefore: 5000,
            defenderPowerBefore: 8140,
            attackerTotals: BattleSideTotals(sent: 100, survived: 95, wounded: 5, kills: 20),
            defenderTotals: BattleSideTotals(sent: 200, survived: 180, wounded: 12, dead: 8, kills: 5),
            attackerBuffs: BattleBuffProfile(
              allAttackBps: 1500,
              allDefenseBps: -450,
              allVitalityBps: 600,
              allSpeedBps: 500,
              allEvasionBps: 400,
              infantryAttackBps: 1200,
              warMachinesEvasionBps: 350,
              siegeAttackBps: 800,
            ),
            defenderBuffs: BattleBuffProfile(
              allAttackBps: 700,
              allDefenseBps: 900,
            ),
            combatHighlights: BattleCombatHighlights(
              firstStrikeSide: 'attacker',
              avgAttackerSpeed: 24.5,
              avgDefenderSpeed: 14.0,
              attDodgePct: 22.3,
              avgDodgePct: 30.6,
            ),
          ),
        );

        final _FakeM2CombatRepo repo = _FakeM2CombatRepo(
          initialReports: <BattleReport>[customReport],
        );
        final ServerTimeSync timeSync = ServerTimeSync();
        final CombatController controller = CombatController(
          repository: repo,
          serverTimeSync: timeSync,
        );
        await controller.initializeCombat(
          userId: _m2Profile.id,
          fallbackProfile: _m2Profile,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              combatRepositoryProvider.overrideWithValue(repo),
              combatControllerProvider.overrideWith((Ref _) => controller),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: AppConstants.arabicLocale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: BattleReportDetailScreen(report: customReport),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Standalone middle tactical strip is removed
        expect(find.text('السرعة (هـ/د)'), findsNothing);
        expect(find.text('تخفيف التفادي'), findsNothing);

        // Scroll down the ListView on 360x640 to build Commander Comparison
        await tester.scrollUntilVisible(
          find.text('مقارنة القادة'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Integrated rows live inside مقارنة القادة
        expect(find.text('مقارنة القادة'), findsOneWidget);
        expect(find.text('بدأ أولاً ⚡'), findsOneWidget);
        expect(find.text('المبادأة'), findsOneWidget);
        expect(find.text('ضرب أولاً ⚡'), findsOneWidget);
        expect(find.text('ثانياً'), findsOneWidget);
        expect(find.text('السرعة الفعلية في القتال'), findsOneWidget);
        expect(find.text('24.5'), findsOneWidget);
        expect(find.text('14.0'), findsOneWidget);
        expect(find.text('التفادي الفعلي للضرر'), findsOneWidget);
        expect(find.text('22.3%'), findsOneWidget);
        expect(find.text('30.6%'), findsOneWidget);
        expect(find.text('حيوية الجيوش'), findsOneWidget);
        expect(find.text('بونص التفادي'), findsOneWidget);

        // Signed negative debuff never shows +-
        expect(find.text('-4.5%'), findsOneWidget);
        expect(find.text('+-4.5%'), findsNothing);

        // General (+15%) and class (+12%) stay split + conditional non-zero rows appear
        expect(find.text('+15%'), findsOneWidget);
        expect(find.text('+12%'), findsOneWidget);
        expect(find.text('تفادي آلات الحرب'), findsOneWidget);
        expect(find.text('هجوم الحصار (الشحن)'), findsOneWidget);
      },
    );
  });
}
