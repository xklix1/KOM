import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/metropolis_city_canvas.dart';

void main() {
  test('HeroCatalog exposes 16 heroes (4 per class), 4 skills each, skill Lv.1-10 scaling, and 8 synergies', () {
    expect(HeroCatalog.heroes.length, 16);
    expect(HeroCatalog.byClass(UnitType.infantry).length, 4);
    expect(HeroCatalog.byClass(UnitType.snipers).length, 4);
    expect(HeroCatalog.byClass(UnitType.warMachines).length, 4);
    expect(HeroCatalog.byClass(UnitType.cargo).length, 4);
    expect(HeroCatalog.synergies.length, 8);

    for (final HeroDefinition hero in HeroCatalog.heroes) {
      expect(
        hero.skills.length,
        4,
        reason: '${hero.heroKey} must have 4 skills including 3-star tactical skill',
      );
      expect(
        hero.skills.where((HeroSkillSpec s) => s.unlockStar == 3 && s.isTactical).length,
        1,
      );
    }

    // Skill level scaling from Lv.1 -> Lv.10 adds +9 * 120 = +1,080 bps
    final HeroSkillSpec skill = HeroCatalog.byKey('hero_infantry_khalid').skills.first;
    final int lv1 = skill.bpsAt(level: 1, stars: 1, isUnlocked: true, skillLevel: 1);
    final int lv10 = skill.bpsAt(level: 1, stars: 1, isUnlocked: true, skillLevel: 10);
    expect(lv10 - lv1, 1080);

    // Synergy pair activation & bonus aggregation
    final List<HeroSynergySpec> active = HeroCatalog.activeSynergiesFor(
      const <String>['hero_infantry_khalid', 'hero_infantry_amira'],
    );
    expect(active.length, 1);
    expect(active.first.key, 'syn_infantry_bastion');

    final Map<String, int> totals = HeroBonusesCalculator.aggregateForHeroes(
      const <PlayerHero>[
        PlayerHero(heroKey: 'hero_infantry_khalid', isUnlocked: true, stars: 3),
        PlayerHero(heroKey: 'hero_infantry_amira', isUnlocked: true, stars: 3),
      ],
    );
    // Includes +1000 bps synergy bonus on infantry_speed_bps & infantry_vitality_bps
    expect(totals['infantry_speed_bps'], greaterThanOrEqualTo(1750));
    expect(totals['infantry_vitality_bps'], greaterThanOrEqualTo(1000));
  });

  testWidgets(
    'MetropolisCityCanvas panning at zoomed-out scale never snaps scale to 1.0 or top-left (0,0)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: MetropolisCityCanvas(
              buildings: const <PlayerBuilding>[
                PlayerBuilding(
                  id: 'b1',
                  userId: 'u1',
                  buildingKey: 'parent_hq',
                  level: 5,
                ),
                PlayerBuilding(
                  id: 'b2',
                  userId: 'u1',
                  buildingKey: 'corporate_bank',
                  level: 3,
                ),
              ],
              serverNowUtc: DateTime.utc(2026, 12, 13, 18, 0),
              isArabic: true,
              recenterNonce: 0,
              onBuildingTap: (PlayerBuilding _) {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final Transform beforeTransform = tester.widget<Transform>(
        find.descendant(
          of: find.byType(MetropolisCityCanvas),
          matching: find.byType(Transform),
        ).first,
      );
      final double scaleBefore = beforeTransform.transform.storage[0];
      expect(scaleBefore, lessThan(0.6));

      // Perform a vertical drag (pan) on the city map
      await tester.drag(find.byType(MetropolisCityCanvas), const Offset(0, -120));
      await tester.pump(const Duration(milliseconds: 250));

      final Transform afterTransform = tester.widget<Transform>(
        find.descendant(
          of: find.byType(MetropolisCityCanvas),
          matching: find.byType(Transform),
        ).first,
      );
      final double scaleAfter = afterTransform.transform.storage[0];
      final double tyAfter = afterTransform.transform.storage[13];

      // Scale must remain identical to before (must NOT jump to 1.0!)
      expect((scaleAfter - scaleBefore).abs(), lessThan(0.01));
      // Camera must pan down smoothly instead of snapping to ty == 0
      expect(tyAfter, lessThan(-20.0));
    },
  );
}
