import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/unit_training_tab.dart';
import 'package:kom/features/map/domain/world_map_biome.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Step 6.10 — 3D Assets, Barracks Tier Gating & Realistic World Map', () {
    test('all 33 sliced 3D buildings, world props, meadow terrain, and alliance crests exist cleanly on disk', () {
      final List<String> requiredAssets = <String>[
        GameAssets.buildingParentHq,
        GameAssets.buildingCargoBarracks,
        GameAssets.buildingGrainSilo,
        GameAssets.buildingIronFoundry,
        GameAssets.buildingOilExtractor,
        GameAssets.buildingSolarPower,
        GameAssets.buildingHospital,
        GameAssets.buildingCorporateBank,
        GameAssets.buildingStorage,
        GameAssets.buildingGearWorkshop,
        GameAssets.buildingResearchCenter,
        GameAssets.buildingAllianceHq,
        GameAssets.buildingHrOffice,
        GameAssets.buildingFoodFactory,
        GameAssets.buildingImportExport,
        GameAssets.buildingProductionStudio,
        GameAssets.buildingOilRefinery,
        GameAssets.buildingPetrochemicals,
        GameAssets.buildingCarFactory,
        GameAssets.buildingChipFactory,
        GameAssets.buildingAirport,
        GameAssets.buildingRocketFactory,
        GameAssets.buildingSatellites,
        GameAssets.buildingSpaceStation,
        GameAssets.mapPveFirm,
        GameAssets.mapMineralMine,
        GameAssets.mapOilWell,
        GameAssets.mapPowerPlant,
        GameAssets.mapPropForest,
        GameAssets.mapPropMountain,
        GameAssets.mapCampTent,
        GameAssets.mapTerrainRealisticMeadow,
        GameAssets.hudAllianceCrest,
        GameAssets.hudAllianceEmblem,
      ];

      for (final String relPath in requiredAssets) {
        final File f = File(relPath);
        expect(f.existsSync(), isTrue, reason: 'Missing asset: $relPath');
        expect(
          f.lengthSync(),
          greaterThan(20 * 1024),
          reason: 'Asset $relPath appears suspiciously small',
        );
      }
    });

    test('WorldMapGeography maintains sparse realistic rocks (< 5%) and core highways', () {
      int mountainCount = 0;
      int sampled = 0;
      for (int x = 20; x <= 180; x += 2) {
        for (int y = 20; y <= 180; y += 2) {
          sampled++;
          if (WorldMapGeography.decorKindAt(x, y) == WorldDecorKind.mountain) {
            mountainCount++;
          }
        }
      }
      final double mountainRatio = mountainCount / sampled;
      expect(mountainRatio, lessThan(0.05));
      expect(WorldMapGeography.isCapitalPlaza(300, 300), isTrue);
      expect(WorldMapGeography.isWaterTile(225, 225), isTrue);
    });

    testWidgets(
      'UnitTrainingTab gates unit tiers strictly on matching barracks level instead of HQ level',
      (WidgetTester tester) async {
        const CombatState emptyCombat = CombatState();
        final DateTime nowUtc = DateTime.utc(2026, 11, 27, 15, 0);

        // Case A: High HQ Lv.25, Low Infantry Barracks Lv.1 -> T2 MUST be locked.
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            locale: AppConstants.arabicLocale,
            supportedLocales: AppConstants.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: SingleChildScrollView(
                child: UnitTrainingTab(
                  combatState: emptyCombat,
                  hqLevel: 25,
                  barracksLevels: const <String, int>{'infantry_barracks': 1},
                  cashBalance: 900000,
                  foodBalance: 900000,
                  ironBalance: 900000,
                  oilBalance: 900000,
                  serverNowUtc: nowUtc,
                  isArabic: true,
                  onTrainUnits: (UnitType _, int _, int _) async => true,
                  onHealUnits: (UnitType _, int _, int _) async => true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.ensureVisible(find.byKey(const Key('unit_tier_2')));
        await tester.tap(find.byKey(const Key('unit_tier_2')));
        await tester.pump();

        expect(find.textContaining('ثكنة المشاة إلى المستوى 4'), findsOneWidget);

        // Case B: Low HQ Lv.1, Infantry Barracks Lv.4 -> T2 unlocks cleanly!
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            locale: AppConstants.arabicLocale,
            supportedLocales: AppConstants.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: SingleChildScrollView(
                child: UnitTrainingTab(
                  combatState: emptyCombat,
                  hqLevel: 1,
                  barracksLevels: const <String, int>{'infantry_barracks': 4},
                  cashBalance: 900000,
                  foodBalance: 900000,
                  ironBalance: 900000,
                  oilBalance: 900000,
                  serverNowUtc: nowUtc,
                  isArabic: true,
                  onTrainUnits: (UnitType _, int _, int _) async => true,
                  onHealUnits: (UnitType _, int _, int _) async => true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.ensureVisible(find.byKey(const Key('unit_tier_2')));
        await tester.tap(find.byKey(const Key('unit_tier_2')));
        await tester.pump();

        expect(find.textContaining('مغلق — يتطلب'), findsNothing);
      },
    );
  });
}
