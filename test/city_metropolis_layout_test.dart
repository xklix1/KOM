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

  group('Modern Tactical City Layout', () {
    test(
      'places all 16 active core buildings inside 3 districts with zero overlaps',
      () {
        final List<BuildingDefinition> active = BuildingCatalog.allBuildings
            .where(
              (BuildingDefinition d) =>
                  CityDistrictLayout.activeCityBuildingKeys
                      .contains(d.buildingKey),
            )
            .toList();
        expect(active.length, 16);
        expect(CityDistrictLayout.islands.length, 3);
        expect(
          CityDistrictLayout.islandById(
            CityDistrictId.projectsCommerce,
          ).buildingKeys.length,
          7,
        );
        expect(
          CityDistrictLayout.islandById(
            CityDistrictId.militaryUtility,
          ).buildingKeys.length,
          5,
        );
        expect(
          CityDistrictLayout.islandById(
            CityDistrictId.rawResources,
          ).buildingKeys.length,
          4,
        );

        final Set<String> seenKeys = <String>{};
        for (final BuildingDefinition def in active) {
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

          // Assigned to one of the 3 districts
          final CityIslandSpec? island =
              CityDistrictLayout.islandForBuilding(def.buildingKey);
          expect(
            island,
            isNotNull,
            reason: '${def.buildingKey} missing from CityDistrictLayout.islands',
          );
        }

        // Check pairwise separation across all 16 active buildings
        for (int a = 0; a < active.length; a++) {
          for (int b = a + 1; b < active.length; b++) {
            final double dist =
                (active[a].mapPosition - active[b].mapPosition).distance;
            expect(
              dist >= 130.0,
              isTrue,
              reason:
                  'Overlap risk between ${active[a].buildingKey} and ${active[b].buildingKey} (dist=$dist)',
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
          id: 'b-bank',
          userId: 'p1',
          buildingKey: 'corporate_bank',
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
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Built buildings render as CityBuildingNode
      expect(find.byKey(const Key('building_node_parent_hq')), findsOneWidget);
      expect(
        find.byKey(const Key('building_node_corporate_bank')),
        findsOneWidget,
      );

      // Unbuilt active buildings render as empty construction plots
      expect(find.byKey(const Key('empty_plot_hr_office')), findsOneWidget);
      expect(find.byKey(const Key('empty_plot_farm')), findsOneWidget);

      // Legacy removed project buildings are NOT rendered on city canvas
      expect(find.byKey(const Key('empty_plot_kiosk')), findsNothing);
      expect(find.byKey(const Key('empty_plot_airport')), findsNothing);
      expect(find.byKey(const Key('empty_plot_space_station')), findsNothing);

      // Tapping an empty plot centered in initial viewport triggers onEmptyPlotTap
      await tester.tap(find.byKey(const Key('empty_plot_alliance_hq')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tappedEmptyDef?.buildingKey, 'alliance_hq');
    });
  });
}
