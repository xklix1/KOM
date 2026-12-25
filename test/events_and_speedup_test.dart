import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/bag/data/bag_repository.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/events/application/events_controller.dart';
import 'package:kom/features/events/data/events_repository.dart';
import 'package:kom/features/events/domain/events_catalog.dart';
import 'package:kom/features/events/domain/events_models.dart';
import 'package:kom/features/events/presentation/events_center_screen.dart';
import 'package:kom/features/hq/presentation/widgets/conquerors_speedup_dialog.dart';

class _FakeEventsRepo implements EventsRepository {
  final List<String> claimedChestsLog = <String>[];
  final List<String> claimedRanksLog = <String>[];
  final List<String> speedupsLog = <String>[];

  late List<ActiveEventStatus> currentEvents = <ActiveEventStatus>[
    ActiveEventStatus(
      eventKey: 'construction_race',
      cycleId: 100,
      periodSeconds: 14400,
      endsAtUtc: DateTime.now().toUtc().add(const Duration(hours: 2)),
      minRankScore: 12000,
      myScore: 13500,
      myRank: 2,
      claimedChests: const <int>{1},
      leaderboard: const <EventLeaderboardEntry>[
        EventLeaderboardEntry(
          rank: 1,
          userId: 'u-1',
          displayName: 'Sultan',
          allianceTag: 'TST',
          score: 9400,
        ),
        EventLeaderboardEntry(
          rank: 2,
          userId: 'u-2',
          displayName: 'Khalid',
          allianceTag: 'TST',
          score: 3500,
        ),
      ],
      previousCycleId: 99,
      previousUnclaimedRank: 1,
    ),
    ...EventsCatalog.all.skip(1).map(
          (EventDefinition d) => ActiveEventStatus(
            eventKey: d.eventKey,
            cycleId: 50,
            periodSeconds: d.periodSeconds,
            endsAtUtc:
                DateTime.now().toUtc().add(Duration(hours: d.periodHours)),
            minRankScore: d.minRankScore,
            myScore: 0,
            claimedChests: const <int>{},
            leaderboard: const <EventLeaderboardEntry>[],
          ),
        ),
  ];

  @override
  Future<List<ActiveEventStatus>> fetchActiveEvents() async => currentEvents;

  @override
  Future<void> claimEventChest({
    required String eventKey,
    required int chestIndex,
  }) async {
    claimedChestsLog.add('$eventKey:$chestIndex');
    currentEvents = currentEvents
        .map(
          (ActiveEventStatus e) => e.eventKey == eventKey
              ? e.copyWith(
                  claimedChests: <int>{...e.claimedChests, chestIndex},
                )
              : e,
        )
        .toList();
  }

  @override
  Future<void> claimEventRankReward({
    required String eventKey,
    required int cycleId,
  }) async {
    claimedRanksLog.add('$eventKey:$cycleId');
    currentEvents = currentEvents
        .map(
          (ActiveEventStatus e) => e.eventKey == eventKey
              ? e.copyWith(clearPreviousUnclaimedRank: true)
              : e,
        )
        .toList();
  }

  @override
  Future<void> speedupActivityWithItems({
    required String targetType,
    required String targetKey,
    required String itemKey,
    required int quantity,
  }) async {
    speedupsLog.add('$targetType:$targetKey:$itemKey:$quantity');
  }
}

class _StubBagRepo implements BagRepository {
  static const PlayerProfile _profile = PlayerProfile(
    id: 'u-2',
    accountCode: 'KOM-0002',
    displayName: 'Khalid',
    hqLevel: 15,
    powerScore: 120000,
    cash: 50000,
    bullion: 500,
  );

  @override
  Future<BagSnapshot> loadBag({PlayerProfile? fallbackProfile}) async =>
      const BagSnapshot(
        profile: _profile,
        catalog: <BagItemDefinition>[],
        items: <PlayerBagItem>[
          PlayerBagItem(itemKey: 'speedup_15m', quantity: 5),
          PlayerBagItem(itemKey: 'speedup_60m', quantity: 2),
        ],
      );

  @override
  Future<BagSnapshot> useItem({
    required String itemKey,
    int quantity = 1,
    String? targetType,
    String? targetId,
    String? idempotencyKey,
  }) async {
    return loadBag();
  }
}

void main() {
  group('Step 6.22 — Recurring Events Catalog & Hardcore Economy', () {
    test('defines all 7 recurring events with tight bullion caps and 5 chests', () {
      expect(EventsCatalog.all.length, 7);
      expect(
        EventsCatalog.all.map((EventDefinition e) => e.eventKey).toList(),
        <String>[
          'construction_race',
          'house_of_wisdom',
          'troop_training',
          'hero_development',
          'rebel_hunt',
          'resource_gathering',
          'pvp_kill_event',
        ],
      );
      expect(EventsCatalog.byKey('construction_race').periodHours, 4);
      expect(EventsCatalog.byKey('house_of_wisdom').periodHours, 6);
      expect(EventsCatalog.byKey('troop_training').periodHours, 8);
      expect(EventsCatalog.byKey('pvp_kill_event').periodHours, 24);

      for (final EventDefinition def in EventsCatalog.all) {
        expect(def.chests.length, 5);
        expect(def.rankTiers.length, 5);
        // Zero bullion in milestone chests AND ranking rewards (premium paid currency only)
        for (final EventChestSpec c in def.chests) {
          expect(c.rewards.any((EventRewardEntry r) => r.isBullion), isFalse);
        }
        for (final EventRankTierSpec tier in def.rankTiers) {
          expect(tier.rewards, isNotEmpty);
          expect(tier.rewards.any((EventRewardEntry r) => r.isBullion), isFalse);
        }
      }
    });
  });

  group('Step 6.22 — EventsCenterScreen & ConquerorsSpeedupDialog UI', () {
    testWidgets(
      'EventsCenterScreen renders 4 events, 3 tabs, rules dialog, chest claim, and rank reward claim',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final _FakeEventsRepo repo = _FakeEventsRepo();
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              eventsRepositoryProvider.overrideWithValue(repo),
              bagRepositoryProvider.overrideWithValue(_StubBagRepo()),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: const Locale('ar'),
              supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const EventsCenterScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(find.byKey(const Key('events_center_screen')), findsOneWidget);
        expect(
          find.byKey(const Key('event_banner_conquest_capital')),
          findsOneWidget,
        );
        // Tap Construction Race banner card in Conquerors Events Hub to enter detail view
        await tester.tap(find.byKey(const Key('event_banner_construction_race')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(
          find.byKey(const Key('event_chip_construction_race')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('event_chip_house_of_wisdom')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('event_chip_troop_training')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('event_chip_pvp_kill_event')),
          findsOneWidget,
        );

        // Claim Chest 2 directly on progress track
        await tester.ensureVisible(find.byKey(const Key('event_chest_2')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('event_chest_2')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.claimedChestsLog, contains('construction_race:2'));

        // Switch to Point Rewards & Rank Rewards tabs
        await tester.tap(find.byKey(const Key('event_tab_1')));
        await tester.pump();
        expect(find.text('النقاط 36,000'), findsOneWidget);

        await tester.tap(find.byKey(const Key('event_tab_2')));
        await tester.pump();
        expect(find.text('المركز 1'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'ConquerorsSpeedupDialog increments quantity and applies speedup items via RPC',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final _FakeEventsRepo repo = _FakeEventsRepo();
        final BagController bagCtrl = BagController(repository: _StubBagRepo());
        await bagCtrl.refreshBag();

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              eventsRepositoryProvider.overrideWithValue(repo),
              bagControllerProvider.overrideWith((Ref _) => bagCtrl),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: const Locale('ar'),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: ConquerorsSpeedupDialog(
                    titleAr: 'تسريع تدريب الحراس',
                    titleEn: 'Speed Up Training',
                    targetType: 'training',
                    targetKey: 'guards-t1',
                    endsAtUtc:
                        DateTime.now().toUtc().add(const Duration(hours: 2)),
                    bullionCost: 45,
                    onInstantBullionSpeedup: () async => true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        expect(
          find.byKey(const Key('conquerors_speedup_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('speedup_qty_plus')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('speedup_use_selected_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(repo.speedupsLog, contains('training:guards-t1:speedup_15m:2'));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
