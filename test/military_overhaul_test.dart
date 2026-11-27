import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/unit_tier_avatar.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/research/domain/science_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Military Overhaul — Catalogs, Counter Triangle & Backward Compatibility', () {
    test('all 40 unit tiers have unique bilingual military names and weapon descriptions', () {
      final Set<String> arNames = <String>{};
      final Set<String> enNames = <String>{};
      for (final UnitType unitType in UnitType.values) {
        for (int tier = 1; tier <= 10; tier++) {
          final UnitTierSpec spec = CombatCatalog.tierSpec(unitType, tier);
          expect(spec.unitType, unitType);
          expect(spec.tier, tier);
          expect(spec.nameAr.trim(), isNotEmpty);
          expect(spec.nameEn.trim(), isNotEmpty);
          expect(spec.weaponAr.trim(), isNotEmpty);
          expect(spec.weaponEn.trim(), isNotEmpty);
          expect(arNames.add(spec.nameAr), isTrue, reason: 'Duplicate AR ${spec.nameAr}');
          expect(enNames.add(spec.nameEn), isTrue, reason: 'Duplicate EN ${spec.nameEn}');

          final UnitTierStats stats = CombatCatalog.statsFor(unitType, tier);
          expect(stats.power, greaterThan(0));
          expect(
            spec.assetPath,
            GameAssets.unitTierAsset(unitType.key, tier),
          );
        }
      }
      expect(arNames.length, 40);
      expect(enNames.length, 40);
    });

    test('counter triangle and legacy key normalization preserve full backward compatibility', () {
      // Counter triangle: Infantry > War Machines > Snipers > Infantry
      expect(UnitType.infantry.counterMultiplierAgainst(UnitType.warMachines), 1.15);
      expect(UnitType.warMachines.counterMultiplierAgainst(UnitType.snipers), 1.15);
      expect(UnitType.snipers.counterMultiplierAgainst(UnitType.infantry), 1.15);
      expect(UnitType.warMachines.counterMultiplierAgainst(UnitType.infantry), 0.88);
      expect(UnitType.snipers.counterMultiplierAgainst(UnitType.warMachines), 0.88);
      expect(UnitType.infantry.counterMultiplierAgainst(UnitType.snipers), 0.88);

      // Legacy UnitType & TrapType parsing
      expect(UnitType.fromKey('guards'), UnitType.infantry);
      expect(UnitType.fromKey('hackers'), UnitType.snipers);
      expect(UnitType.fromKey('media'), UnitType.warMachines);
      expect(UnitType.fromKey('cargo'), UnitType.cargo);

      expect(TrapType.fromKey('legal_trap'), TrapType.antiArmorTrap);
      expect(TrapType.fromKey('media_trap'), TrapType.antiSniperTrap);
      expect(TrapType.fromKey('financial_trap'), TrapType.antiInfantryTrap);

      // Legacy CityDefenseState & BattleBuffProfile JSON keys
      final CityDefenseState def = CityDefenseState.fromJson(const <String, Object?>{
        'user_id': 'u1',
        'legal_traps': 12,
        'media_traps': 8,
        'financial_traps': 15,
      });
      expect(def.antiArmorTraps, 12);
      expect(def.antiSniperTraps, 8);
      expect(def.antiInfantryTraps, 15);
      expect(def.totalTraps, 35);

      final BattleBuffProfile buffs = BattleBuffProfile.fromJson(const <String, Object?>{
        'guards_attack_bps': 500,
        'hackers_defense_bps': 400,
        'media_vitality_bps': 300,
      });
      expect(buffs.infantryAttackBps, 500);
      expect(buffs.snipersDefenseBps, 400);
      expect(buffs.warMachinesVitalityBps, 300);

      // Legacy Building, Hero & Science key normalization
      expect(BuildingCatalog.byKey('guards_barracks').buildingKey, 'infantry_barracks');
      expect(BuildingCatalog.byKey('hackers_barracks').buildingKey, 'snipers_barracks');
      expect(BuildingCatalog.byKey('media_barracks').buildingKey, 'war_machines_barracks');

      expect(HeroCatalog.byKey('hero_guards_tariq').heroKey, 'hero_infantry_tariq');
      expect(HeroCatalog.byKey('hero_hackers_zaid').heroKey, 'hero_snipers_zaid');
      expect(HeroCatalog.byKey('hero_media_karim').heroKey, 'hero_war_machines_karim');

      expect(ScienceCatalog.normalizeTechKey('mil_guards_attack'), 'mil_infantry_attack');
      expect(ScienceCatalog.normalizeTechKey('dev_legal_traps'), 'dev_anti_armor_traps');
      expect(ScienceCatalog.normalizeBonusStatKey('guards_attack_bps'), 'infantry_attack_bps');
      expect(ScienceCatalog.normalizeBonusStatKey('debuff_enemy_media_defense_bps'), 'debuff_enemy_war_machines_defense_bps');
    });

    testWidgets('UnitTierAvatar renders art cards for all unit classes and handles tier clamping cleanly', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: Row(
              children: <Widget>[
                UnitTierAvatar(unitType: UnitType.infantry, tier: 1),
                UnitTierAvatar(
                  unitType: UnitType.snipers,
                  tier: 10,
                  showTierBadge: true,
                ),
                UnitTierAvatar(
                  unitType: UnitType.cargo,
                  tier: 10,
                  showTierBadge: true,
                ),
                UnitTierAvatar(
                  unitType: UnitType.warMachines,
                  tier: 11,
                  showTierBadge: true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(Image), findsNWidgets(4));
      expect(GameAssets.unitTierAsset('infantry', 1), GameAssets.unitInfantryT1);
      expect(GameAssets.unitTierAsset('snipers', 10), GameAssets.unitSnipersT10);
      expect(GameAssets.unitTierAsset('cargo', 10), GameAssets.unitCargoT10);
      expect(
        GameAssets.unitTierAsset('war_machines', 10),
        GameAssets.unitWarMachinesT10,
      );
      expect(GameAssets.unitTierAsset('war_machines', 11), isNull);
      expect(GameAssets.unitTierAsset('unknown', 1), isNull);
      expect(find.text('T10'), findsNWidgets(3));
    });
  });
}
