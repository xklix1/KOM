import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/metropolis_city_canvas.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Three-Island Metropolis Geometric Layout', () {
    test(
      'places all 33 buildings inside their 3 functional islands with zero overlaps',
      () {
        final List<BuildingDefinition> all = BuildingCatalog.allBuildings;
        expect(all.length, 33);
        expect(CityDistrictLayout.islands.length, 3);
        expect(
          CityDistrictLayout.islandById(
            CityDistrictId.projectsCommerce,
          ).buildingKeys.length,
          20,
        );
        expect(
          CityDistrictLayout.islandById(
            CityDistrictId.militaryUtility,
          ).buildingKeys.length,
          10,
        );
        expect(
          CityDistrictLayout.islandById(
            CityDistrictId.rawResources,
          ).buildingKeys.length,
          3,
        );

        final Set<String> seenKeys = <String>{};
        for (final BuildingDefinition def in all) {
          expect(seenKeys.add(def.buildingKey), isTrue);

          // Inside canvas safe perimeter
          expect(
            def.mapPosition.dx >= 100 &&
                def.mapPosition.dx <= CityDistrictLayout.worldWidth - 100,
            isTrue,
            reason: '${def.buildingKey} x=${def.mapPosition.dx} out of bounds',
          );
          expect(
            def.mapPosition.dy >= 100 &&
                def.mapPosition.dy <= CityDistrictLayout.worldHeight - 100,
            isTrue,
            reason: '${def.buildingKey} y=${def.mapPosition.dy} out of bounds',
          );

          // Assigned to one of the 3 islands & strictly inside island deck
          final CityIslandSpec? island =
              CityDistrictLayout.islandForBuilding(def.buildingKey);
          expect(
            island,
            isNotNull,
            reason: '${def.buildingKey} missing from CityDistrictLayout.islands',
          );
          final double metric = island!.normalizedDiamondMetric(def.mapPosition);
          expect(
            metric <= 0.65,
            isTrue,
            reason:
                '${def.buildingKey} metric $metric exceeds safe island interior',
          );

          // Lies on an integer isometric grid cell (so avenues on +-0.5 never cross plots)
          final ({double i, double j}) grid =
              island.worldToGrid(def.mapPosition);
          expect(
            (grid.i - grid.i.roundToDouble()).abs() < 0.02,
            isTrue,
            reason: '${def.buildingKey} i=${grid.i} is not an integer cell',
          );
          expect(
            (grid.j - grid.j.roundToDouble()).abs() < 0.02,
            isTrue,
            reason: '${def.buildingKey} j=${grid.j} is not an integer cell',
          );
        }

        // Check pairwise separation across all 33 buildings
        for (int a = 0; a < all.length; a++) {
          for (int b = a + 1; b < all.length; b++) {
            final double dist =
                (all[a].mapPosition - all[b].mapPosition).distance;
            expect(
              dist >= 165.0,
              isTrue,
              reason:
                  'Overlap risk between ${all[a].buildingKey} and ${all[b].buildingKey} (dist=$dist)',
            );
          }
        }
      },
    );

    testWidgets('renders built buildings AND clickable empty construction plots', (
      WidgetTester tester,
    ) async {
      BuildingDefinition? tappedEmptyDef;
      final List<PlayerBuilding> starterBuilt = <PlayerBuilding>[
        const PlayerBuilding(
          id: 'b-hq',
          userId: 'p1',
          buildingKey: 'parent_hq',
          level: 10,
        ),
        const PlayerBuilding(
          id: 'b-kiosk',
          userId: 'p1',
          buildingKey: 'kiosk',
          level: 3,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          locale: AppConstants.arabicLocale,
          supportedLocales: const <Locale>[
            AppConstants.arabicLocale,
            AppConstants.englishLocale,
          ],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: MetropolisCityCanvas(
              buildings: starterBuilt,
              serverNowUtc: DateTime.utc(2026, 11, 24, 15, 0),
              isArabic: true,
              recenterNonce: 0,
              onBuildingTap: (PlayerBuilding _) {},
              onEmptyPlotTap: (BuildingDefinition def) {
                tappedEmptyDef = def;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Built buildings render as CityBuildingNode
      expect(find.byKey(const Key('building_node_parent_hq')), findsOneWidget);
      expect(find.byKey(const Key('building_node_kiosk')), findsOneWidget);

      // Unbuilt buildings render as empty construction plots on their islands
      expect(find.byKey(const Key('empty_plot_coffee_cart')), findsOneWidget);
      expect(find.byKey(const Key('empty_plot_airport')), findsOneWidget);
      expect(find.byKey(const Key('empty_plot_space_station')), findsOneWidget);

      // Tapping an empty plot centered in initial viewport opens projects trigger
      await tester.tap(find.byKey(const Key('empty_plot_coffee_cart')));
      await tester.pumpAndSettle();
      expect(tappedEmptyDef?.buildingKey, 'coffee_cart');
    });
  });
}
