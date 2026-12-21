import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/heroes/data/hero_repository.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/hero_recruitment_screen.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/research/domain/science_models.dart';

class _FakeHeroTavernRepo implements HeroRepository, Phase2HeroRepository {
  String? lastMode;

  @override
  Future<HeroesSnapshot> loadHeroes() async {
    return HeroesSnapshot(
      heroes: PlayerHero.starterRoster(),
      recruitTickets: 12,
      freeSummonReady: true,
      genericShards: 8,
    );
  }

  @override
  Future<HeroesSnapshot> summonHeroBox({
    required String mode,
    required String idempotencyKey,
  }) async {
    lastMode = mode;
    final int count = mode.endsWith('_10') ? 10 : 1;
    final List<HeroSummonEntry> draws = List<HeroSummonEntry>.generate(
      count,
      (int i) => HeroSummonEntry(
        heroKey: i == 0 ? 'hero_infantry_layla' : 'hero_snipers_zaid',
        heroNameAr: i == 0 ? 'العميدة ليلى الفولاذ' : 'المهندس زيد السيبراني',
        heroNameEn: i == 0 ? 'Commander Layla Steel' : 'Engineer Zaid Cyber',
        unlockedNewHero: i == 0,
        heroShardsGranted: i == 0 ? 3 : 4,
        genericShardsGranted: 2,
        xpBooksSmallGranted: 2,
        xpBooksLargeGranted: i == 0 ? 1 : 0,
      ),
    );
    return HeroesSnapshot(
      heroes: PlayerHero.starterRoster(),
      recruitTickets: mode == 'ticket_10' ? 2 : 12,
      freeSummonReady: mode != 'free_daily',
      genericShards: 10,
      summonResult: HeroSummonResult(
        mode: mode,
        heroKey: 'hero_infantry_layla',
        heroNameAr: 'العميدة ليلى الفولاذ',
        heroNameEn: 'Commander Layla Steel',
        unlockedNewHero: true,
        heroShardsGranted: count == 10 ? 39 : 3,
        genericShardsGranted: count * 2,
        xpBooksSmallGranted: count * 2,
        xpBooksLargeGranted: 1,
        drawCount: count,
        bullionSpent: mode == 'bullion_10'
            ? 9000
            : (mode == 'bullion' ? 1000 : 0),
        draws: draws,
      ),
    );
  }

  @override
  Future<HeroesSnapshot> assignGarrison({required List<String> heroKeys}) =>
      loadHeroes();

  @override
  Future<HeroesSnapshot> upgradeHeroSkill({
    required String heroKey,
    required String skillKey,
    required String idempotencyKey,
  }) =>
      loadHeroes();

  @override
  Future<HeroesSnapshot> grantHeroXp({
    required String heroKey,
    required String bookItemKey,
    required int quantity,
    required String idempotencyKey,
  }) =>
      loadHeroes();

  @override
  Future<HeroesSnapshot> recruitOrStarUp({
    required String heroKey,
    required String idempotencyKey,
  }) =>
      loadHeroes();
}

class _StaticHqController extends HqController {
  _StaticHqController(HqState initial)
      : super(repository: null, serverTimeSync: ServerTimeSync()) {
    state = initial;
  }
}

void main() {
  test('City catalog keeps exactly 16 buildings and removes all 17 obsolete cash projects', () {
    expect(BuildingCatalog.allBuildings.length, 16);
    expect(CityDistrictLayout.activeCityBuildingKeys.length, 16);
    expect(BuildingCatalog.isActiveBuildingKey('corporate_bank'), isTrue);
    expect(BuildingCatalog.isActiveBuildingKey('hr_office'), isTrue);

    const List<String> removedKeys = <String>[
      'kiosk',
      'coffee_cart',
      'supermarket',
      'software_company',
      'shipping_company',
      'import_export',
      'food_factory',
      'production_studio',
      'car_factory',
      'chip_factory',
      'petrochemicals',
      'airport',
      'rocket_factory',
      'satellites',
      'space_station',
      'grain_silo',
      'oil_extractor',
    ];
    for (final String obsolete in removedKeys) {
      expect(
        BuildingCatalog.isActiveBuildingKey(obsolete),
        isFalse,
        reason: 'Obsolete building $obsolete must not be active',
      );
      expect(
        CityDistrictLayout.activeCityBuildingKeys.contains(obsolete),
        isFalse,
      );
    }
  });

  test('Military research stats reach +100% (10,000 bps) at max level 10', () {
    const List<String> fullPctKeys = <String>[
      'mil_infantry_attack',
      'mil_snipers_attack',
      'mil_war_machines_attack',
      'mil_cargo_attack',
      'mil_infantry_defense',
      'mil_snipers_defense',
      'mil_war_machines_defense',
      'mil_cargo_defense',
      'mil_infantry_hp',
      'mil_snipers_hp',
      'mil_war_machines_hp',
      'mil_cargo_hp',
      'mil_infantry_speed',
      'mil_snipers_speed',
      'mil_war_machines_evasion',
      'mil_cargo_evasion',
      'mil_march_capacity',
    ];

    final Map<String, PlayerScienceProgress> maxed =
        <String, PlayerScienceProgress>{};
    for (final String key in fullPctKeys) {
      final ScienceTechNode? node = ScienceCatalog.byKey(key);
      expect(node, isNotNull, reason: 'Missing node $key');
      expect(node!.maxLevel, 10);
      expect(node.bonusBpsPerLevel, 1000);
      maxed[key] = PlayerScienceProgress(techKey: key, level: 10);
    }

    final ScienceBonusesSummary summary =
        ScienceCalculator.aggregateBonuses(maxed);
    expect(summary.bps('infantry_attack_bps'), 10000);
    expect(summary.bps('snipers_defense_bps'), 10000);
    expect(summary.bps('war_machines_hp_bps'), 10000);
    expect(summary.bps('cargo_evasion_bps'), 10000);
    expect(summary.bps('mil_march_capacity_bps'), 10000);
  });

  testWidgets(
    'HeroRecruitmentScreen renders at 360x640 Arabic without overflow and executes 10x Bullion draw',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final _FakeHeroTavernRepo fakeRepo = _FakeHeroTavernRepo();
      const HqState hqState = HqState(
        profile: PlayerProfile(
          id: 'u1',
          accountCode: 'KOM-TEST01',
          displayName: 'إمبراطورية النخبة',
          cash: 50000,
          bullion: 15000,
          hqLevel: 10,
          powerScore: 5000,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            heroRepositoryProvider.overrideWithValue(fakeRepo),
            hqControllerProvider.overrideWith(
              (Ref ref) => _StaticHqController(hqState),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.darkTheme,
            home: const HeroRecruitmentScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('hero_recruit_balance_card')), findsOneWidget);
      expect(find.byKey(const Key('hero_recruit_free_button')), findsOneWidget);

      final Finder mainScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('hero_recruit_1x_bullion_button')),
        200,
        scrollable: mainScrollable,
      );
      expect(find.byKey(const Key('hero_recruit_1x_bullion_button')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('hero_recruit_10x_bullion_button')),
        120,
        scrollable: mainScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const Key('hero_recruit_10x_bullion_button')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('hero_recruit_10x_bullion_button')));
      await tester.pumpAndSettle();

      expect(fakeRepo.lastMode, 'bullion_10');
      expect(find.byKey(const Key('hero_recruit_reward_dialog')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
