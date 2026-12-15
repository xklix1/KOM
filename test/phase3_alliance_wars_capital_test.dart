import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/features/alliance/application/alliance_war_controller.dart';
import 'package:kom/features/alliance/data/alliance_repository.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/alliance/domain/alliance_war_models.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_wars_tab.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/map/application/capital_controller.dart';
import 'package:kom/features/map/data/capital_repository.dart';
import 'package:kom/features/map/domain/capital_models.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/capital_palace_sheet.dart';

class _FakeCapitalRepo implements CapitalRepository {
  bool warActive = false;
  String? kingName;
  ServerDecree decree = ServerDecree.none;

  CapitalSnapshot _snap() => CapitalSnapshot(
        warActive: warActive,
        kingUserId: kingName != null ? 'u1' : null,
        kingName: kingName,
        kingAllianceTag: kingName != null ? 'KOM' : null,
        activeDecree: decree,
        royalTitles: const <RoyalTitleSlot>[
          RoyalTitleSlot(
            titleKey: 'minister_dev',
            titleAr: 'وزير التطوير',
            titleEn: 'Minister of Development',
            buffSummaryAr: 'سرعة البناء والبحث +10%',
            buffSummaryEn: 'Build & Research Speed +10%',
          ),
          RoyalTitleSlot(
            titleKey: 'war_commander',
            titleAr: 'القائد الحربي',
            titleEn: 'War Commander',
            buffSummaryAr: 'هجوم ودفاع القوات +10%',
            buffSummaryEn: 'Troop Attack & Defense +10%',
          ),
        ],
        occupationLeaderboard: warActive
            ? const <CapitalOccupationEntry>[
                CapitalOccupationEntry(
                  allianceId: 'a1',
                  allianceName: 'Knights',
                  allianceTag: 'KOM',
                  occupiedSeconds: 180,
                ),
              ]
            : const <CapitalOccupationEntry>[],
      );

  @override
  Future<CapitalSnapshot> fetchCapitalState() async => _snap();

  @override
  Future<CapitalSnapshot> triggerCapitalWar({int durationMinutes = 30}) async {
    warActive = true;
    return _snap();
  }

  @override
  Future<CapitalSnapshot> occupyCapitalCheckpoint() async => _snap();

  @override
  Future<CapitalSnapshot> finalizeCapitalWar() async {
    warActive = false;
    kingName = 'Khaled';
    return _snap();
  }

  @override
  Future<CapitalSnapshot> activateServerDecree(ServerDecree d) async {
    decree = d;
    return _snap();
  }

  @override
  Future<CapitalSnapshot> appointRoyalTitle({
    required String titleKey,
    required String targetUserId,
  }) async =>
      _snap();
}

class _FakePhase3AllianceRepo
    implements AllianceRepository, Phase3AllianceRepository {
  AllianceBaseInfo? myBase;
  final List<AllianceWarInfo> wars = <AllianceWarInfo>[];

  @override
  Future<AllianceWarHubSnapshot> fetchWarHub() async => AllianceWarHubSnapshot(
        myBase: myBase,
        activeWars: wars,
        allBases: myBase != null ? <AllianceBaseInfo>[myBase!] : const <AllianceBaseInfo>[],
      );

  @override
  Future<void> buildAllianceBase({required int x, required int y}) async {
    myBase = AllianceBaseInfo(
      allianceId: 'a1',
      x: x,
      y: y,
      allianceName: 'Knights',
      allianceTag: 'KOM',
    );
  }

  @override
  Future<AllianceMutationResult> setMemberRank({
    required String targetUserId,
    required AllianceRole newRank,
  }) async =>
      const AllianceMutationResult(success: true);

  @override
  Future<AllianceMutationResult> transferLeadership({
    required String targetUserId,
  }) async =>
      const AllianceMutationResult(success: true);

  @override
  Future<AllianceMutationResult> kickMember({
    required String targetUserId,
  }) async =>
      const AllianceMutationResult(success: true);

  @override
  Future<AllianceMutationResult> updateAnnouncement({
    required String description,
  }) async =>
      const AllianceMutationResult(success: true);

  @override
  Future<void> declareAllianceWar(String targetAllianceId) async {
    wars.add(
      AllianceWarInfo(
        id: 'w1',
        attackerAllianceId: 'a1',
        defenderAllianceId: targetAllianceId,
        attackerTag: 'KOM',
        defenderTag: 'RIV',
      ),
    );
  }

  @override
  Future<int> attackAllianceBase(String targetAllianceId) async => 900;

  @override
  Future<AllianceMutationResult> claimSovereignDividend(
          {required String projectKey, required String idempotencyKey}) =>
      throw UnimplementedError();

  @override
  Future<AllianceMutationResult> contributeSovereignProject(
          {required String projectKey,
          required int cashAmount,
          required int darkMatterAmount,
          required String idempotencyKey}) =>
      throw UnimplementedError();

  @override
  Future<AllianceMutationResult> createAlliance(
          {required String name,
          required String tag,
          required String description,
          required String idempotencyKey}) =>
      throw UnimplementedError();

  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<AllianceMutationResult> donateToTreasury(
          {required int cashAmount,
          required int darkMatterAmount,
          required String idempotencyKey}) =>
      throw UnimplementedError();

  @override
  Future<AllianceSnapshot> fetchAllianceSnapshot(
          {required String userId, PlayerProfile? fallbackProfile}) =>
      throw UnimplementedError();

  @override
  Future<AllianceMutationResult> joinAlliance(
          {required String allianceId, required String idempotencyKey}) =>
      throw UnimplementedError();

  @override
  Future<AllianceMutationResult> leaveAlliance(
          {required String idempotencyKey}) =>
      throw UnimplementedError();

  @override
  Stream<void> watchAllianceChanges(String userId, String? allianceId) =>
      const Stream<void>.empty();
}

void main() {
  group('Phase 3: Alliance Wars & Royal Capital', () {
    test('WorldTileType supports alliance_base and Royal Capital label', () {
      expect(WorldTileType.fromKey('alliance_base'), WorldTileType.allianceBase);
      expect(
        WorldTileType.globalExchange.label(isArabic: true),
        'العاصمة الملكية',
      );
      expect(
        WorldTileType.allianceBase.label(isArabic: true),
        'قاعدة التحالف',
      );
    });

    test('CapitalController handles war trigger, finalize & decree', () async {
      final _FakeCapitalRepo repo = _FakeCapitalRepo();
      final CapitalController controller = CapitalController(repo);
      await controller.load();
      expect(controller.state.snapshot.warActive, isFalse);

      expect(await controller.triggerCapitalWar(), isTrue);
      expect(controller.state.snapshot.warActive, isTrue);

      expect(await controller.finalizeWar(), isTrue);
      expect(controller.state.snapshot.warActive, isFalse);
      expect(controller.state.snapshot.kingName, 'Khaled');

      expect(await controller.activateDecree(ServerDecree.warDecree), isTrue);
      expect(controller.state.snapshot.activeDecree, ServerDecree.warDecree);
    });

    test('AllianceWarController builds base, declares war & attacks', () async {
      final _FakePhase3AllianceRepo repo = _FakePhase3AllianceRepo();
      final AllianceWarController controller = AllianceWarController(repo);
      await controller.load();
      expect(controller.state.hub.myBase, isNull);

      expect(await controller.buildBase(x: 42, y: 55), isTrue);
      expect(controller.state.hub.myBase?.x, 42);
      expect(controller.state.hub.myBase?.y, 55);

      expect(await controller.declareWar('rival_1'), isTrue);
      expect(controller.state.hub.activeWars.length, 1);

      expect(await controller.attackBase('rival_1'), isTrue);
      expect(controller.state.feedbackMessage, contains('900'));
    });

    testWidgets('CapitalPalaceSheet renders King, Decrees & Royal Titles',
        (WidgetTester tester) async {
      final _FakeCapitalRepo repo = _FakeCapitalRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            capitalRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: <Locale>[Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(body: CapitalPalaceSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('capital_king_banner')), findsOneWidget);
      expect(find.byKey(const Key('capital_decrees_card')), findsOneWidget);
      expect(
        find.byKey(const Key('capital_royal_titles_card')),
        findsOneWidget,
      );
    });

    testWidgets('AllianceWarsTab renders Base, Active Wars & Rival Actions',
        (WidgetTester tester) async {
      final _FakePhase3AllianceRepo repo = _FakePhase3AllianceRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            allianceRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: <Locale>[Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: SingleChildScrollView(
                child: AllianceWarsTab(
                  myAlliance: AllianceInfo(
                    id: 'a1',
                    name: 'Knights',
                    tag: 'KOM',
                    leaderId: 'u1',
                  ),
                  canManageWar: true,
                  directory: <AllianceInfo>[
                    AllianceInfo(
                      id: 'a2',
                      name: 'Rivals',
                      tag: 'RIV',
                      leaderId: 'u2',
                      totalPower: 50000,
                    ),
                  ],
                  isArabic: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('alliance_base_status_card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('alliance_active_wars_card')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('declare_war_a2')), findsOneWidget);
      expect(find.byKey(const Key('attack_base_a2')), findsOneWidget);
    });
  });
}
