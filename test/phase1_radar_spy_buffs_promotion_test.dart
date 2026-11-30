import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/battle_reports_tab.dart';
import 'package:kom/features/combat/presentation/widgets/defense_fortress_tab.dart';
import 'package:kom/features/combat/presentation/widgets/unit_training_tab.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

class _SearchableFakeMapRepo
    implements WorldMapRepository, SearchableWorldMapRepository {
  WorldMapTile? remoteMatch;
  WorldTileType? lastType;
  int? lastMinLevel;

  @override
  Future<WorldMapTile?> searchNearestTile({
    required WorldTileType targetType,
    int minLevel = 1,
    required MapCoord origin,
  }) async {
    lastType = targetType;
    lastMinLevel = minLevel;
    return remoteMatch;
  }

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {}

  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => const WorldMapTile(
        x: 100,
        y: 100,
        tileType: WorldTileType.playerHq,
        level: 10,
      );

  @override
  Future<List<WorldMapBookmark>> fetchBookmarks(String userId) async =>
      const <WorldMapBookmark>[];

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(
    MapViewportBounds bounds,
  ) async =>
      const <WorldMapTile>[];

  @override
  Future<WorldMapBookmark> saveBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'custom',
  }) async =>
      WorldMapBookmark(id: 'bm', x: x, y: y, label: label, category: category);

  @override
  Stream<WorldMapTile> watchTileUpdates() => const Stream<WorldMapTile>.empty();
}

Widget _wrapWidget(Widget child) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    locale: AppConstants.arabicLocale,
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

  group('Phase 1 — Radar, Spy Intel, City Buffs, and Troop Promotion', () {
    test('WorldMapController.searchNearestTile queries full-map SearchableWorldMapRepository', () async {
      final _SearchableFakeMapRepo repo = _SearchableFakeMapRepo()
        ..remoteMatch = const WorldMapTile(
          x: 20,
          y: 25,
          tileType: WorldTileType.oilWell,
          level: 8,
          ownerName: 'بئر بترول',
          resourceRemaining: 190000,
          resourceCapacity: 190000,
        );
      final WorldMapController controller = WorldMapController(repository: repo);
      addTearDown(controller.dispose);

      final WorldMapTile? result = await controller.searchNearestTile(
        targetType: WorldTileType.oilWell,
        minLevel: 8,
        origin: const MapCoord(x: 100, y: 100),
      );

      expect(repo.lastType, WorldTileType.oilWell);
      expect(repo.lastMinLevel, 8);
      expect(result, isNotNull);
      expect(result!.coord, const MapCoord(x: 20, y: 25));
      expect(controller.state.tilesByKey['20_25'], isNotNull);
    });

    test('WorldMapController.searchNearestTile returns null without local Lv>= fallback when server returns null', () async {
      final _SearchableFakeMapRepo repo = _SearchableFakeMapRepo()
        ..remoteMatch = null;
      final WorldMapController controller = WorldMapController(repository: repo);
      addTearDown(controller.dispose);

      final WorldMapTile? result = await controller.searchNearestTile(
        targetType: WorldTileType.rebelCamp,
        minLevel: 1,
        origin: const MapCoord(x: 50, y: 50),
      );

      expect(repo.lastType, WorldTileType.rebelCamp);
      expect(repo.lastMinLevel, 1);
      expect(result, isNull);
    });

    test('PlayerProfile & BagCatalog support Anti-Spy, Attack, and Defense city buffs', () {
      final DateTime nowUtc = DateTime.utc(2026, 11, 29, 18, 0);
      final PlayerProfile profile = PlayerProfile.fromJson(<String, Object?>{
        'id': 'u1',
        'company_name': 'قائد الاختبار',
        'hq_level': 20,
        'cash': 10000,
        'bullion': 500,
        'power_score': 50000,
        'anti_spy_ends_at': nowUtc.add(const Duration(hours: 6)).toIso8601String(),
        'attack_boost_bps': 2500,
        'attack_boost_ends_at': nowUtc.add(const Duration(hours: 10)).toIso8601String(),
        'defense_boost_bps': 1500,
        'defense_boost_ends_at': nowUtc.add(const Duration(hours: 4)).toIso8601String(),
      });

      expect(profile.isAntiSpyActiveAt(nowUtc), isTrue);
      expect(profile.effectiveAttackBoostBpsAt(nowUtc), 2500);
      expect(profile.effectiveDefenseBoostBpsAt(nowUtc), 1500);
      expect(profile.effectiveAttackBoostBpsAt(nowUtc.add(const Duration(hours: 11))), 0);

      final Set<String> bagKeys =
          BagCatalog.defaultDefinitions.map((e) => e.itemKey).toSet();
      expect(
        bagKeys,
        containsAll(<String>[
          'anti_spy_8h',
          'anti_spy_24h',
          'atk_boost_15_8h',
          'atk_boost_25_24h',
          'def_boost_15_8h',
          'def_boost_25_24h',
        ]),
      );
    });

    testWidgets('BattleReportsTab renders detailed garrison troops and Anti-Spy block warning', (WidgetTester tester) async {
      final DateTime nowUtc = DateTime.utc(2026, 11, 29, 18, 0);
      final BattleReport detailedSpy = BattleReport.fromJson(<String, Object?>{
        'id': 'spy-1',
        'user_id': 'u1',
        'report_type': 'spy',
        'title': 'تقرير استطلاع: مدينة العدو',
        'target_x': 80,
        'target_y': 90,
        'attacker_name': 'قائدنا',
        'defender_name': 'العدو',
        'outcome': 'intel',
        'created_at': nowUtc.toIso8601String(),
        'details': <String, Object?>{
          'anti_spy_blocked': false,
          'unvaulted_cash': 120000,
          'exposed_food': 40000,
          'exposed_iron': 20000,
          'exposed_oil': 10000,
          'vault_cash': 50000,
          'wall_level': 12,
          'total_troops': 3500,
          'total_power': 98000,
          'troops': <Object?>[
            <String, Object?>{'unit_type': 'infantry', 'tier': 5, 'count': 2000, 'power': 60000},
            <String, Object?>{'unit_type': 'snipers', 'tier': 4, 'count': 1500, 'power': 38000},
          ],
        },
      });
      final BattleReport blockedSpy = BattleReport.fromJson(<String, Object?>{
        'id': 'spy-2',
        'user_id': 'u1',
        'report_type': 'spy',
        'title': 'فشل استطلاع',
        'target_x': 82,
        'target_y': 91,
        'attacker_name': 'قائدنا',
        'defender_name': 'محمي',
        'outcome': 'blocked',
        'created_at': nowUtc.toIso8601String(),
        'details': <String, Object?>{'anti_spy_blocked': true},
      });

      await tester.pumpWidget(
        _wrapWidget(
          BattleReportsTab(
            reports: <BattleReport>[detailedSpy, blockedSpy],
            isArabic: true,
            onMarkRead: (String _) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('T5'), findsOneWidget);
      expect(find.textContaining('T4'), findsOneWidget);
      expect(find.textContaining('3,500'), findsOneWidget);
      expect(find.textContaining('محمية بمضاد تجسس نشط'), findsOneWidget);
    });

    testWidgets('DefenseFortressTab displays City Buffs and triggers activateCityBuff', (WidgetTester tester) async {
      final DateTime nowUtc = DateTime.utc(2026, 11, 29, 18, 0);
      String? activatedKey;
      final PlayerProfile profile = PlayerProfile(
        id: 'u1',
        accountCode: 'KOM-U1',
        displayName: 'قائد',
        hqLevel: 15,
        cash: 100000,
        bullion: 500,
        powerScore: 80000,
        attackBoostBps: 1500,
        attackBoostEndsAt: nowUtc.add(const Duration(hours: 3)),
      );

      await tester.pumpWidget(
        _wrapWidget(
          DefenseFortressTab(
            combatState: CombatState(
              profile: profile,
              defense: const CityDefenseState(userId: 'u1', wallLevel: 10),
            ),
            hqLevel: 15,
            cashBalance: 100000,
            bullionBalance: 500,
            serverNowUtc: nowUtc,
            isArabic: true,
            onActivateShield: (int _) async => true,
            onActivateCityBuff: (String key) async {
              activatedKey = key;
              return true;
            },
            onUpgradeStructure: (DefenseStructureType _) async => true,
            onBuildTraps: (TrapType _, int _) async => true,
            onVaultTransfer: (bool _, int _) async => true,
            onUpdateShelter: (UnitType _, int _, int _) async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('city_buffs_card')), findsOneWidget);
      expect(find.textContaining('هجوم +15%'), findsWidgets);

      await tester.ensureVisible(find.byKey(const Key('city_buff_anti_spy_8h')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('city_buff_anti_spy_8h')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_bullion_speedup_button')));
      await tester.pumpAndSettle();

      expect(activatedKey, 'anti_spy_8h');
    });

    testWidgets('UnitTrainingTab supports promoting T1 infantry directly to unlocked T4', (WidgetTester tester) async {
      final DateTime nowUtc = DateTime.utc(2026, 11, 29, 18, 0);
      UnitType? promotedType;
      int? promotedFrom;
      int? promotedTo;
      int? promotedQty;

      await tester.pumpWidget(
        _wrapWidget(
          UnitTrainingTab(
            combatState: const CombatState(
              units: <PlayerUnitStack>[
                PlayerUnitStack(
                  id: 's1',
                  userId: 'u1',
                  unitType: UnitType.infantry,
                  tier: 1,
                  readyCount: 100,
                ),
              ],
            ),
            hqLevel: 15,
            barracksLevels: const <String, int>{'infantry_barracks': 10},
            cashBalance: 5000000,
            foodBalance: 5000000,
            ironBalance: 5000000,
            oilBalance: 5000000,
            bullionBalance: 500,
            economyConfig: EconomyGlobalConfig.defaults,
            serverNowUtc: nowUtc,
            isArabic: true,
            onTrainUnits: (UnitType _, int _, int _) async => true,
            onHealUnits: (UnitType _, int _, int _) async => true,
            onPromoteUnits: (UnitType t, int from, int to, int qty) async {
              promotedType = t;
              promotedFrom = from;
              promotedTo = to;
              promotedQty = qty;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('troop_promotion_card')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('promote_unit_infantry_t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('promote_unit_infantry_t1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('promote_target_t4')), findsOneWidget);
      await tester.tap(find.byKey(const Key('promote_target_t4')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('confirm_promote_units_button')));
      await tester.pumpAndSettle();

      expect(promotedType, UnitType.infantry);
      expect(promotedFrom, 1);
      expect(promotedTo, 4);
      expect(promotedQty, 100);
    });
  });
}
