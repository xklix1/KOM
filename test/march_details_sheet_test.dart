import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/march_detail_sheet.dart';
import 'package:kom/features/combat/presentation/widgets/operations_rallies_tab.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

Widget _wrapTestApp(
  Widget child, {
  Locale locale = const Locale('ar'),
}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    locale: locale,
    supportedLocales: AppConstants.supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: AppSpacing.pagePadding,
        child: child,
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final DateTime nowUtc = DateTime.utc(2026, 11, 28, 8, 50);
  const PlayerProfile profile = PlayerProfile(
    id: 'user-ops-1',
    accountCode: 'KOM-OPS1',
    displayName: 'قائد العمليات',
    hqLevel: 12,
    cash: 50000,
    bullion: 200,
    powerScore: 150000,
  );

  testWidgets(
    'Tapping an active operation opens MarchDetailSheet with heroes and troop details while keeping Recall functional',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      String? recalledMarchId;
      final WorldMarch march = WorldMarch(
        id: 'march-124-147',
        ownerUserId: profile.id,
        ownerName: profile.displayName,
        marchType: MarchType.gather,
        origin: const MapCoord(x: 100, y: 100),
        target: const MapCoord(x: 124, y: 147),
        targetLabel: 'محطة طاقة',
        units: const <UnitOrderEntry>[
          UnitOrderEntry(unitType: UnitType.cargo, tier: 4, count: 10000),
          UnitOrderEntry(unitType: UnitType.infantry, tier: 5, count: 1820),
        ],
        heroKeys: const <String>['hero_cargo_omar', 'hero_infantry_tariq'],
        departedAtUtc: nowUtc.subtract(const Duration(minutes: 2)),
        arrivesAtUtc: nowUtc.subtract(const Duration(minutes: 1)),
        returnsAtUtc: nowUtc.add(const Duration(minutes: 30)),
        status: 'gathering',
        gatheringStartedAtUtc: nowUtc.subtract(const Duration(minutes: 1)),
        gatheringEndsAtUtc: nowUtc.add(const Duration(minutes: 29)),
        gatherRatePerSec: 100,
        targetResourceCap: 175000,
      );

      final List<PlayerHero> roster = <PlayerHero>[
        const PlayerHero(
          heroKey: 'hero_cargo_omar',
          isUnlocked: true,
          level: 14,
          stars: 3,
        ),
        const PlayerHero(
          heroKey: 'hero_infantry_tariq',
          isUnlocked: true,
          level: 10,
          stars: 2,
        ),
      ];

      await tester.pumpWidget(
        _wrapTestApp(
          OperationsRalliesTab(
            combatState: CombatState(
              profile: profile,
              marches: <WorldMarch>[march],
              maxMarches: 5,
            ),
            currentUserId: profile.id,
            serverNowUtc: nowUtc,
            isArabic: true,
            playerHeroes: roster,
            onSyncDueMarches: () {},
            onJoinRallyTap: (WorldRally _) {},
            onRecallMarch: (WorldMarch m) => recalledMarchId = m.id,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Direct card Recall still triggers recall without opening details sheet.
      await tester.tap(find.byKey(const Key('recall_march_march-124-147')));
      await tester.pumpAndSettle();
      expect(recalledMarchId, 'march-124-147');
      expect(find.byType(MarchDetailSheet), findsNothing);
      recalledMarchId = null;

      // Card shows preview & tap opens details sheet cleanly.
      expect(find.byKey(const Key('march_card_march-124-147')), findsOneWidget);
      await tester.tap(find.byKey(const Key('march_card_march-124-147')));
      await tester.pumpAndSettle();

      expect(find.byType(MarchDetailSheet), findsOneWidget);
      expect(find.text('الأبطال المرسلون (2)'), findsOneWidget);
      expect(find.text('القوات المرسلة (2)'), findsOneWidget);

      // Verify both heroes & their levels render.
      expect(
        find.byKey(const Key('march_detail_hero_hero_cargo_omar')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('march_detail_hero_hero_infantry_tariq')),
        findsOneWidget,
      );
      expect(find.text(HeroCatalog.byKey('hero_cargo_omar').nameAr), findsWidgets);
      expect(find.text('المستوى 14'), findsOneWidget);

      // Verify both unit tier rows & exact counts render.
      expect(
        find.byKey(const Key('march_detail_unit_cargo_t4')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('march_detail_unit_infantry_t5')),
        findsOneWidget,
      );
      expect(find.text('×10,000'), findsOneWidget);
      expect(find.text('×1,820'), findsOneWidget);
      expect(find.text('11,820'), findsOneWidget);

      // Trigger recall directly from inside MarchDetailSheet.
      final Finder detailRecallBtn =
          find.byKey(const Key('march_detail_recall_march-124-147'));
      await tester.ensureVisible(detailRecallBtn);
      await tester.tap(detailRecallBtn);
      await tester.pumpAndSettle();

      expect(find.byType(MarchDetailSheet), findsNothing);
      expect(recalledMarchId, 'march-124-147');
    },
  );

  testWidgets(
    'MarchDetailSheet handles empty heroes cleanly in English LTR without overflow',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final WorldMarch noHeroMarch = WorldMarch(
        id: 'march-no-hero',
        ownerUserId: profile.id,
        ownerName: profile.displayName,
        marchType: MarchType.attack,
        origin: const MapCoord(x: 100, y: 100),
        target: const MapCoord(x: 112, y: 119),
        targetLabel: 'Rebel Camp Lv.4',
        units: const <UnitOrderEntry>[
          UnitOrderEntry(unitType: UnitType.snipers, tier: 3, count: 250),
        ],
        departedAtUtc: nowUtc.subtract(const Duration(seconds: 20)),
        arrivesAtUtc: nowUtc.add(const Duration(seconds: 40)),
        returnsAtUtc: nowUtc.add(const Duration(seconds: 100)),
        status: 'marching',
      );

      await tester.pumpWidget(
        _wrapTestApp(
          OperationsRalliesTab(
            combatState: CombatState(
              profile: profile,
              marches: <WorldMarch>[noHeroMarch],
              maxMarches: 3,
            ),
            currentUserId: profile.id,
            serverNowUtc: nowUtc,
            isArabic: false,
            onSyncDueMarches: () {},
            onJoinRallyTap: (WorldRally _) {},
          ),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('march_card_march-no-hero')));
      await tester.pumpAndSettle();

      expect(find.text('Assigned Heroes (0)'), findsOneWidget);
      expect(find.text('No heroes assigned to this march.'), findsOneWidget);
      expect(find.text('Sent Troops (1)'), findsOneWidget);
      expect(find.text('×250'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
