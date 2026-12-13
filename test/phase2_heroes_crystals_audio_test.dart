import 'package:flutter/material.dart' hide HeroController;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/widgets/crystal_forge_sheet.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/data/hero_repository.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/heroes_hall_screen.dart';

class _FakePhase2HeroRepo implements HeroRepository, Phase2HeroRepository {
  int summonCalls = 0;
  String? lastSummonMode;
  int tickets = 2;
  bool freeReady = true;

  @override
  Future<HeroesSnapshot> loadHeroes() async {
    return HeroesSnapshot(
      heroes: PlayerHero.starterRoster(),
      maxMarchHeroes: 3,
      genericShards: 10,
      xpBooksSmall: 4,
      xpBooksLarge: 1,
      recruitTickets: tickets,
      freeSummonReady: freeReady,
    );
  }

  @override
  Future<HeroesSnapshot> summonHeroBox({
    required String mode,
    required String idempotencyKey,
  }) async {
    summonCalls++;
    lastSummonMode = mode;
    if (mode == 'ticket' && tickets > 0) {
      tickets--;
    } else if (mode == 'free_daily') {
      freeReady = false;
    }
    final List<PlayerHero> updated = PlayerHero.starterRoster()
        .map(
          (PlayerHero h) => h.heroKey == 'hero_snipers_layla'
              ? h.copyWith(isUnlocked: true, shards: 3)
              : h,
        )
        .toList();
    return HeroesSnapshot(
      heroes: updated,
      maxMarchHeroes: 3,
      genericShards: 12,
      xpBooksSmall: 6,
      xpBooksLarge: 1,
      recruitTickets: tickets,
      freeSummonReady: freeReady,
      summonResult: const HeroSummonResult(
        mode: 'ticket',
        heroKey: 'hero_snipers_layla',
        heroNameAr: 'ليلى القناصة',
        heroNameEn: 'Layla the Sniper',
        unlockedNewHero: true,
        heroShardsGranted: 3,
        genericShardsGranted: 2,
        xpBooksSmallGranted: 2,
        xpBooksLargeGranted: 0,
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

void main() {
  group('Phase 2: Hero Summon, Crystals & Audio', () {
    test('BagCatalog includes hero_recruit_ticket', () {
      final BagItemDefinition ticket = BagCatalog.byKey('hero_recruit_ticket');
      expect(ticket.itemKey, 'hero_recruit_ticket');
      expect(ticket.category, BagItemCategory.hero);
    });

    test('HeroesSnapshot.fromJson parses recruit_tickets & summon_result', () {
      final HeroesSnapshot snap = HeroesSnapshot.fromJson(<String, Object?>{
        'max_march_heroes': 3,
        'generic_shards': 15,
        'xp_books_small': 5,
        'xp_books_large': 2,
        'recruit_tickets': 4,
        'free_summon_ready': false,
        'summon_result': <String, Object?>{
          'mode': 'bullion',
          'hero_key': 'hero_infantry_tariq',
          'hero_name_ar': 'طارق الحديدي',
          'hero_name_en': 'Tariq Ironwall',
          'unlocked_new_hero': false,
          'hero_shards_granted': 9,
          'generic_shards_granted': 4,
          'xp_books_small_granted': 3,
          'xp_books_large_granted': 1,
        },
        'heroes': const <Object?>[],
      });

      expect(snap.recruitTickets, 4);
      expect(snap.freeSummonReady, isFalse);
      expect(snap.summonResult, isNotNull);
      expect(snap.summonResult!.heroShardsGranted, 9);
      expect(snap.summonResult!.xpBooksLargeGranted, 1);
    });

    test('HeroController.summonHeroBox updates state & tickets cleanly',
        () async {
      final _FakePhase2HeroRepo repo = _FakePhase2HeroRepo();
      final HeroController controller = HeroController(repository: repo);
      await controller.initializeHeroes();
      expect(controller.state.recruitTickets, 2);

      final HeroSummonResult? res = await controller.summonHeroBox('ticket');
      expect(res, isNotNull);
      expect(res!.unlockedNewHero, isTrue);
      expect(repo.summonCalls, 1);
      expect(repo.lastSummonMode, 'ticket');
      expect(controller.state.recruitTickets, 1);
      expect(controller.state.lastSummonResult?.heroKey, 'hero_snipers_layla');
    });

    test('SoundSettingsNotifier toggles SFX enabled state safely', () async {
      final SoundSettingsNotifier notifier = SoundSettingsNotifier();
      expect(notifier.state, isTrue);
      await notifier.setSfxEnabled(false);
      expect(notifier.state, isFalse);
      expect(SoundService.isEnabled, isFalse);
      await SoundService.play(KomSfx.click);
      await notifier.setSfxEnabled(true);
      expect(notifier.state, isTrue);
      expect(SoundService.isEnabled, isTrue);
      await SoundService.play(KomSfx.summon);
    });

    testWidgets('HeroesHallScreen renders Hero Summon Portal buttons',
        (WidgetTester tester) async {
      final _FakePhase2HeroRepo repo = _FakePhase2HeroRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            heroRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            home: HeroesHallScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('hero_summon_portal_card')), findsOneWidget);
      expect(find.byKey(const Key('summon_free_button')), findsOneWidget);
      expect(find.byKey(const Key('summon_ticket_button')), findsOneWidget);
      expect(find.byKey(const Key('summon_bullion_button')), findsOneWidget);
    });

    testWidgets('CrystalForgeSheet shows merge upgrade stat preview',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            gearControllerProvider.overrideWith(
              (Ref ref) => GearController(repository: null)
                ..state = const GearState(
                  crystalInventory: <String, int>{'crystal_red_lv1': 3},
                ),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: <Locale>[Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(body: CrystalForgeSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('merge_crystal_red_lv1')), findsOneWidget);
      expect(find.textContaining('الدمج يرفع التأثير إلى'), findsWidgets);
    });
  });
}
