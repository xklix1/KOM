import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/unit_training_tab.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';

class _SpeedupFakeHqRepo implements HqRepository {
  _SpeedupFakeHqRepo({
    required this.profile,
    required this.buildings,
    required this.nowUtc,
  });

  PlayerProfile profile;
  List<PlayerBuilding> buildings;
  final DateTime nowUtc;
  String? lastIdempotencyKey;
  int lastSpentBullion = 0;

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async =>
      CitySnapshot(profile: profile, buildings: buildings);

  @override
  Future<CitySnapshot> refreshCity(String userId) async =>
      CitySnapshot(profile: profile, buildings: buildings);

  @override
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    final Duration rem = building.upgradeEndsAt != null
        ? building.upgradeEndsAt!.toUtc().difference(nowUtc.toUtc())
        : Duration.zero;
    final int cost = BullionSpeedupCalculator.costForDuration(rem);
    lastSpentBullion = cost;
    profile = profile.copyWith(bullion: profile.bullion - cost);
    buildings = buildings.map((PlayerBuilding b) {
      if (b.id != building.id) {
        return b;
      }
      return PlayerBuilding(
        id: b.id,
        userId: b.userId,
        buildingKey: b.buildingKey,
        level: b.targetLevel ?? (b.level + 1),
      );
    }).toList();
    return UpgradeRpcResult(
      success: true,
      serverNowUtc: nowUtc,
      updatedSnapshot: CitySnapshot(profile: profile, buildings: buildings),
    );
  }

  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<CitySnapshot> syncCompletedUpgrades(String userId) =>
      refreshCity(userId);

  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('BullionSpeedupCalculator', () {
    test('enforces 30s free window and curved bullion pricing parity with SQL', () {
      expect(BullionSpeedupCalculator.costForRemainingSeconds(0), 0);
      expect(BullionSpeedupCalculator.costForRemainingSeconds(30), 0);
      expect(BullionSpeedupCalculator.isFreeFinish(30), isTrue);

      expect(BullionSpeedupCalculator.costForRemainingSeconds(31), 1);
      expect(BullionSpeedupCalculator.isFreeFinish(31), isFalse);

      // 5 minutes = ceil(5^0.78) = 4
      expect(BullionSpeedupCalculator.costForRemainingSeconds(300), 4);
      // 1 hour = ceil(60^0.78) = 25
      expect(BullionSpeedupCalculator.costForRemainingSeconds(3600), 25);
      // 24 hours = ceil(1440^0.78) = 291
      expect(BullionSpeedupCalculator.costForRemainingSeconds(86400), 291);
    });
  });

  group('Bullion Speedup Widget Flows', () {
    testWidgets(
      'BuildingUpgradeSheet confirms bullion spend for >30s upgrade and completes upgrade immediately',
      (WidgetTester tester) async {
        final DateTime nowUtc = DateTime.utc(2026, 11, 23, 20, 0, 0);
        final ServerTimeSync timeSync = ServerTimeSync(clock: () => nowUtc);
        timeSync.syncWithServerUtc(nowUtc, deviceUtcNow: nowUtc);

        final _SpeedupFakeHqRepo repo = _SpeedupFakeHqRepo(
          nowUtc: nowUtc,
          profile: const PlayerProfile(
            id: 'p1',
            accountCode: 'KOM-P1',
            displayName: 'شركة القمة',
            hqLevel: 3,
            cash: 50000,
            bullion: 50,
            powerScore: 100,
          ),
          buildings: <PlayerBuilding>[
            PlayerBuilding(
              id: 'b-hq',
              userId: 'p1',
              buildingKey: 'parent_hq',
              level: 3,
              isUpgradingFlag: true,
              targetLevel: 4,
              upgradeStartedAt: nowUtc.subtract(const Duration(minutes: 1)),
              upgradeEndsAt: nowUtc.add(const Duration(hours: 1)),
            ),
          ],
        );

        final HqController hqController = HqController(
          repository: repo,
          serverTimeSync: timeSync,
        );
        await hqController.initializeCity(userId: 'p1');

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqRepositoryProvider.overrideWithValue(repo),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              activeGearBonusesProvider
                  .overrideWithValue(const GearBonusSummary()),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: AppConstants.arabicLocale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const Scaffold(
                body: BuildingUpgradeSheet(buildingKey: 'parent_hq'),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('building_speedup_button')), findsOneWidget);
        expect(find.textContaining('25 سبيكة'), findsOneWidget);

        await tester.tap(find.byKey(const Key('building_speedup_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('confirm_bullion_speedup_button')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('confirm_bullion_speedup_button')),
        );
        await tester.pumpAndSettle();

        expect(repo.lastSpentBullion, 25);
        expect(repo.lastIdempotencyKey, isNotNull);
        expect(hqController.state.profile?.bullion, 25);
        expect(hqController.state.parentHqLevel, 4);
      },
    );

    testWidgets(
      'BuildingUpgradeSheet finishes free <=30s upgrade in 1 tap without dialog',
      (WidgetTester tester) async {
        final DateTime nowUtc = DateTime.utc(2026, 11, 23, 20, 0, 0);
        final ServerTimeSync timeSync = ServerTimeSync(clock: () => nowUtc);
        timeSync.syncWithServerUtc(nowUtc, deviceUtcNow: nowUtc);

        final _SpeedupFakeHqRepo repo = _SpeedupFakeHqRepo(
          nowUtc: nowUtc,
          profile: const PlayerProfile(
            id: 'p1',
            accountCode: 'KOM-P1',
            displayName: 'شركة القمة',
            hqLevel: 3,
            cash: 50000,
            bullion: 10,
            powerScore: 100,
          ),
          buildings: <PlayerBuilding>[
            PlayerBuilding(
              id: 'b-kiosk',
              userId: 'p1',
              buildingKey: 'kiosk',
              level: 2,
              isUpgradingFlag: true,
              targetLevel: 3,
              upgradeStartedAt: nowUtc.subtract(const Duration(seconds: 40)),
              upgradeEndsAt: nowUtc.add(const Duration(seconds: 20)),
            ),
          ],
        );

        final HqController hqController = HqController(
          repository: repo,
          serverTimeSync: timeSync,
        );
        await hqController.initializeCity(userId: 'p1');

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqRepositoryProvider.overrideWithValue(repo),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              activeGearBonusesProvider
                  .overrideWithValue(const GearBonusSummary()),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: AppConstants.arabicLocale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const Scaffold(
                body: BuildingUpgradeSheet(buildingKey: 'kiosk'),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.textContaining('إنهاء مجاني'), findsOneWidget);
        await tester.tap(find.byKey(const Key('building_speedup_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('confirm_bullion_speedup_button')),
          findsNothing,
        );
        expect(repo.lastSpentBullion, 0);
        expect(hqController.state.profile?.bullion, 10);
        expect(hqController.state.buildingByKey('kiosk')?.level, 3);
      },
    );

    testWidgets(
      'UnitTrainingTab triggers confirmation and callbacks for training and healing speedups',
      (WidgetTester tester) async {
        final DateTime nowUtc = DateTime.utc(2026, 11, 23, 20, 0, 0);
        UnitType? spedUpTrainType;
        int? spedUpTrainTier;
        UnitType? spedUpHealType;
        int? spedUpHealTier;

        final CombatState combatState = CombatState(
          units: <PlayerUnitStack>[
            PlayerUnitStack(
              id: 'u1',
              userId: 'p1',
              unitType: UnitType.infantry,
              tier: 1,
              readyCount: 10,
              woundedCount: 4,
              trainingCount: 20,
              trainingEndsAtUtc: nowUtc.add(const Duration(minutes: 5)),
              healingCount: 5,
              healingEndsAtUtc: nowUtc.add(const Duration(minutes: 5)),
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            locale: AppConstants.arabicLocale,
            supportedLocales: AppConstants.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: SingleChildScrollView(
                child: UnitTrainingTab(
                  combatState: combatState,
                  hqLevel: 10,
                  cashBalance: 100000,
                  bullionBalance: 50,
                  serverNowUtc: nowUtc,
                  isArabic: true,
                  onTrainUnits: (UnitType _, int _, int _) async => true,
                  onHealUnits: (UnitType _, int _, int _) async => true,
                  onSpeedupTraining: (UnitType t, int tier) async {
                    spedUpTrainType = t;
                    spedUpTrainTier = tier;
                    return true;
                  },
                  onSpeedupHealing: (UnitType t, int tier) async {
                    spedUpHealType = t;
                    spedUpHealTier = tier;
                    return true;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final KomAccentButton trainSpeedup = tester.widget<KomAccentButton>(
          find.byKey(const Key('speedup_training_button')),
        );
        expect(trainSpeedup.onPressed, isNotNull);

        await tester.ensureVisible(
          find.byKey(const Key('speedup_training_button')),
        );
        await tester.tap(find.byKey(const Key('speedup_training_button')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('confirm_bullion_speedup_button')),
        );
        await tester.pumpAndSettle();

        expect(spedUpTrainType, UnitType.infantry);
        expect(spedUpTrainTier, 1);

        await tester.ensureVisible(
          find.byKey(const Key('speedup_healing_infantry_1')),
        );
        await tester.tap(find.byKey(const Key('speedup_healing_infantry_1')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('confirm_bullion_speedup_button')),
        );
        await tester.pumpAndSettle();

        expect(spedUpHealType, UnitType.infantry);
        expect(spedUpHealTier, 1);
      },
    );
  });
}
