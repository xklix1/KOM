import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/conquerors_hud/conquerors_bottom_dock.dart';
import 'package:kom/core/widgets/conquerors_hud/conquerors_top_hud.dart';
import 'package:kom/features/bag/data/bag_repository.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/bag/presentation/bag_screen.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/building_radial_action_ring.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/city_hud_overlay.dart';
import 'package:kom/features/vip/data/vip_repository.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:kom/features/vip/presentation/vip_screen.dart';

final RegExp _uuidV4Regex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

const PlayerProfile _m1Profile = PlayerProfile(
  id: 'm1-player-1',
  accountCode: 'KOM-M1TEST',
  displayName: 'قائد العاصمة',
  hqLevel: 10,
  vipLevel: 1,
  vipPoints: 40,
  vipLoginStreak: 2,
  cash: 120000,
  food: 90000,
  iron: 75000,
  oil: 45000,
  bullion: 500,
  powerScore: 8420,
);

class _FakeVipRepository implements VipRepository {
  Completer<VipOverview>? claimLoginCompleter;
  Completer<VipOverview>? claimChestCompleter;
  String? lastLoginIdempotencyKey;
  String? lastChestIdempotencyKey;
  bool canClaimLogin = true;
  bool canClaimChest = true;

  @override
  Future<VipOverview> getVipOverview({PlayerProfile? fallbackProfile}) async {
    return VipOverview(
      profile: fallbackProfile ?? _m1Profile,
      tiers: VipCatalog.defaultTiers,
      canClaimDailyLogin: canClaimLogin,
      canClaimDailyChest: canClaimChest,
    );
  }

  @override
  Future<VipOverview> claimDailyVipLogin({
    required String idempotencyKey,
  }) async {
    lastLoginIdempotencyKey = idempotencyKey;
    if (claimLoginCompleter != null) {
      return claimLoginCompleter!.future;
    }
    canClaimLogin = false;
    return VipOverview(
      profile: _m1Profile.copyWith(
        vipLevel: 2,
        vipPoints: 160,
        vipLoginStreak: 3,
      ),
      tiers: VipCatalog.defaultTiers,
      canClaimDailyLogin: false,
      canClaimDailyChest: canClaimChest,
      pointsAwarded: 120,
    );
  }

  @override
  Future<VipOverview> claimDailyVipChest({
    required String idempotencyKey,
  }) async {
    lastChestIdempotencyKey = idempotencyKey;
    if (claimChestCompleter != null) {
      return claimChestCompleter!.future;
    }
    canClaimChest = false;
    return VipOverview(
      profile: _m1Profile.copyWith(
        cash: _m1Profile.cash + 15000,
        bullion: _m1Profile.bullion + 10,
      ),
      tiers: VipCatalog.defaultTiers,
      canClaimDailyLogin: canClaimLogin,
      canClaimDailyChest: false,
      cashGranted: 15000,
      bullionGranted: 10,
      speedupItemKey: 'speedup_5m',
      speedupQty: 2,
    );
  }

  @override
  Future<VipOverview> buyVipPointsWithBullion({
    required int points,
    required String idempotencyKey,
  }) async {
    return VipOverview(
      profile: _m1Profile.copyWith(
        vipPoints: _m1Profile.vipPoints + points,
        bullion: _m1Profile.bullion - points,
      ),
      tiers: VipCatalog.defaultTiers,
      canClaimDailyLogin: canClaimLogin,
      canClaimDailyChest: canClaimChest,
      pointsAwarded: points,
    );
  }
}

class _FakeBagRepository implements BagRepository {
  Completer<BagSnapshot>? useItemCompleter;
  String? lastUsedItemKey;
  int? lastUsedQuantity;
  String? lastUseIdempotencyKey;

  final List<PlayerBagItem> _items = <PlayerBagItem>[
    const PlayerBagItem(itemKey: 'speedup_5m', quantity: 4),
    const PlayerBagItem(itemKey: 'cash_crate_50k', quantity: 2),
    const PlayerBagItem(itemKey: 'peace_shield_8h', quantity: 1),
    const PlayerBagItem(itemKey: 'hero_xp_tome_small', quantity: 3),
  ];

  @override
  Future<BagSnapshot> loadBag({PlayerProfile? fallbackProfile}) async {
    return BagSnapshot(
      profile: fallbackProfile ?? _m1Profile,
      items: List<PlayerBagItem>.from(_items),
      catalog: BagCatalog.defaultDefinitions,
    );
  }

  @override
  Future<BagSnapshot> useItem({
    required String itemKey,
    required int quantity,
    required String idempotencyKey,
    String? targetType,
    String? targetId,
  }) async {
    lastUsedItemKey = itemKey;
    lastUsedQuantity = quantity;
    lastUseIdempotencyKey = idempotencyKey;
    if (useItemCompleter != null) {
      return useItemCompleter!.future;
    }
    return BagSnapshot(
      profile: _m1Profile.copyWith(cash: _m1Profile.cash + 50000),
      items: const <PlayerBagItem>[
        PlayerBagItem(itemKey: 'speedup_5m', quantity: 4),
        PlayerBagItem(itemKey: 'cash_crate_50k', quantity: 1),
        PlayerBagItem(itemKey: 'peace_shield_8h', quantity: 1),
        PlayerBagItem(itemKey: 'hero_xp_tome_small', quantity: 3),
      ],
      catalog: BagCatalog.defaultDefinitions,
      usedItemKey: itemKey,
      usedQuantity: quantity,
    );
  }
}

Widget _wrapWithApp({
  required Widget child,
  List<Override> overrides = const <Override>[],
  Locale locale = AppConstants.arabicLocale,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      locale: locale,
      supportedLocales: AppConstants.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('KOM 2.0 Milestone 1 - 3-Island City & Barracks Economy', () {
    test('catalog has 16 kept city buildings split 7/5/4 and multi-resource barracks costs', () {
      expect(BuildingCatalog.allBuildings.length, 16);
      expect(BuildingCatalog.militaryBuildings.length, 4);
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

      for (final BuildingDefinition def in BuildingCatalog.militaryBuildings) {
        expect(def.archetype, BuildingArchetype.military);
        final ResourceBundle lv2Cost = ResourceEconomyCatalog.buildingUpgradeCost(
          buildingKey: def.buildingKey,
          targetLevel: 2,
          baseCashCost: def.baseCashCost,
          unlockHqLevel: def.requiredHqLevel,
        );
        expect(lv2Cost.cash, greaterThan(0));
        expect(lv2Cost.food, greaterThan(0));

        final ResourceBundle lv8Cost = ResourceEconomyCatalog.buildingUpgradeCost(
          buildingKey: def.buildingKey,
          targetLevel: 8,
          baseCashCost: def.baseCashCost,
          unlockHqLevel: def.requiredHqLevel,
        );
        expect(lv8Cost.cash, greaterThan(0));
        expect(lv8Cost.food, greaterThan(0));
        expect(lv8Cost.iron, greaterThan(0));
        expect(lv8Cost.oil, greaterThan(0));
      }
    });
  });

  group('KOM 2.0 Milestone 1 - Radial Building Action Ring', () {
    testWidgets(
      'displays 3 base medallions, speedup medallion when upgrading, and collect medallion when income accrued',
      (WidgetTester tester) async {
        final DateTime nowUtc = DateTime.utc(2026, 11, 25, 12, 0);
        final ServerTimeSync timeSync = ServerTimeSync(clock: () => nowUtc);
        timeSync.syncWithServerUtc(nowUtc, deviceUtcNow: nowUtc);

        const PlayerBuilding idleKiosk = PlayerBuilding(
          id: 'b-kiosk',
          userId: 'm1-player-1',
          buildingKey: 'kiosk',
          level: 2,
        );
        final PlayerBuilding accruedKiosk = PlayerBuilding(
          id: 'b-kiosk',
          userId: 'm1-player-1',
          buildingKey: 'kiosk',
          level: 2,
          workersCount: 1,
          lastCollectedAt: nowUtc.subtract(const Duration(hours: 2)),
          supplySecondsRemaining: 21600,
        );
        final PlayerBuilding upgradingKiosk = PlayerBuilding(
          id: 'b-kiosk',
          userId: 'm1-player-1',
          buildingKey: 'kiosk',
          level: 2,
          targetLevel: 3,
          upgradeEndsAt: nowUtc.add(const Duration(minutes: 10)),
        );

        final _FakeVipRepository vipRepo = _FakeVipRepository();
        final _FakeBagRepository bagRepo = _FakeBagRepository();
        final HqController hqController = HqController(
          repository: null,
          serverTimeSync: timeSync,
        );
        hqController.state = const HqState(
          profile: _m1Profile,
          buildings: <PlayerBuilding>[idleKiosk],
        );

        bool dismissed = false;

        // 1. Base 3 buttons (Details, Enter, Upgrade) + opens Details sheet
        await tester.pumpWidget(
          _wrapWithApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              vipRepositoryProvider.overrideWithValue(vipRepo),
              bagRepositoryProvider.overrideWithValue(bagRepo),
            ],
            child: Scaffold(
              body: Stack(
                children: <Widget>[
                  BuildingRadialActionRing(
                    building: idleKiosk,
                    screenAnchor: const Offset(400, 280),
                    viewportSize: const Size(800, 600),
                    serverNowUtc: nowUtc,
                    isArabic: true,
                    onDismiss: () => dismissed = true,
                    onSelectBuilding: (PlayerBuilding _) {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('radial_building_title_pill')), findsOneWidget);
        expect(find.byKey(const Key('radial_action_details')), findsOneWidget);
        expect(find.byKey(const Key('radial_action_enter')), findsOneWidget);
        expect(find.byKey(const Key('radial_action_upgrade')), findsOneWidget);
        expect(find.byKey(const Key('radial_action_speedup')), findsNothing);
        expect(find.byKey(const Key('radial_action_collect')), findsNothing);

        await tester.tap(find.byKey(const Key('radial_action_details')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(dismissed, isTrue);
        expect(find.byKey(const Key('building_details_sheet')), findsOneWidget);
        await tester.tapAt(const Offset(10, 10));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 2. Accrued income adds radial_action_collect
        final ServerTimeSync timeSync2 = ServerTimeSync(clock: () => nowUtc)
          ..syncWithServerUtc(nowUtc, deviceUtcNow: nowUtc);
        final HqController hqControllerAccrued = HqController(
          repository: null,
          serverTimeSync: timeSync2,
        );
        hqControllerAccrued.state = HqState(
          profile: _m1Profile,
          buildings: <PlayerBuilding>[accruedKiosk],
        );
        await tester.pumpWidget(
          _wrapWithApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync2),
              hqControllerProvider.overrideWith((Ref _) => hqControllerAccrued),
              vipRepositoryProvider.overrideWithValue(vipRepo),
              bagRepositoryProvider.overrideWithValue(bagRepo),
            ],
            child: Scaffold(
              body: Stack(
                children: <Widget>[
                  BuildingRadialActionRing(
                    building: accruedKiosk,
                    screenAnchor: const Offset(400, 280),
                    viewportSize: const Size(800, 600),
                    serverNowUtc: nowUtc,
                    isArabic: true,
                    onDismiss: () {},
                    onSelectBuilding: (PlayerBuilding _) {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byKey(const Key('radial_action_collect')), findsOneWidget);
        expect(find.byKey(const Key('radial_action_speedup')), findsNothing);

        // 3. Upgrading adds radial_action_speedup and opens BuildingSpeedupSheet
        final ServerTimeSync timeSync3 = ServerTimeSync(clock: () => nowUtc)
          ..syncWithServerUtc(nowUtc, deviceUtcNow: nowUtc);
        final HqController hqControllerUpgrading = HqController(
          repository: null,
          serverTimeSync: timeSync3,
        );
        hqControllerUpgrading.state = HqState(
          profile: _m1Profile,
          buildings: <PlayerBuilding>[upgradingKiosk],
        );
        await tester.pumpWidget(
          _wrapWithApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync3),
              hqControllerProvider.overrideWith((Ref _) => hqControllerUpgrading),
              vipRepositoryProvider.overrideWithValue(vipRepo),
              bagRepositoryProvider.overrideWithValue(bagRepo),
            ],
            child: Scaffold(
              body: Stack(
                children: <Widget>[
                  BuildingRadialActionRing(
                    building: upgradingKiosk,
                    screenAnchor: const Offset(400, 280),
                    viewportSize: const Size(800, 600),
                    serverNowUtc: nowUtc,
                    isArabic: true,
                    onDismiss: () {},
                    onSelectBuilding: (PlayerBuilding _) {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byKey(const Key('radial_action_speedup')), findsOneWidget);
        expect(
          find.byKey(const Key('radial_action_speedup_gold')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('radial_action_speedup')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('conquerors_speedup_dialog')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'details_sheet_go_upgrade_button opens BuildingUpgradeSheet even after radial ring unmounts on dismiss',
      (WidgetTester tester) async {
        final DateTime nowUtc = DateTime.utc(2026, 11, 28, 10, 45);
        final ServerTimeSync timeSync = ServerTimeSync(clock: () => nowUtc)
          ..syncWithServerUtc(nowUtc, deviceUtcNow: nowUtc);
        final _FakeVipRepository vipRepo = _FakeVipRepository();
        final _FakeBagRepository bagRepo = _FakeBagRepository();

        const PlayerBuilding idleKiosk = PlayerBuilding(
          id: 'b-kiosk-nav',
          userId: 'm1-player-1',
          buildingKey: 'kiosk',
          level: 3,
        );

        final HqController hqController = HqController(
          repository: null,
          serverTimeSync: timeSync,
        );
        hqController.state = const HqState(
          profile: _m1Profile,
          buildings: <PlayerBuilding>[idleKiosk],
        );

        bool ringVisible = true;
        await tester.pumpWidget(
          _wrapWithApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              vipRepositoryProvider.overrideWithValue(vipRepo),
              bagRepositoryProvider.overrideWithValue(bagRepo),
            ],
            child: StatefulBuilder(
              builder: (BuildContext _, StateSetter setLocalState) {
                return Scaffold(
                  body: Stack(
                    children: <Widget>[
                      if (ringVisible)
                        BuildingRadialActionRing(
                          building: idleKiosk,
                          screenAnchor: const Offset(400, 280),
                          viewportSize: const Size(800, 600),
                          serverNowUtc: nowUtc,
                          isArabic: true,
                          onDismiss: () => setLocalState(() {
                            ringVisible = false;
                          }),
                          onSelectBuilding: (PlayerBuilding _) {},
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();

        // 1. Open BuildingDetailsSheet -> dismisses & unmounts the radial ring immediately
        await tester.tap(find.byKey(const Key('radial_action_details')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(ringVisible, isFalse);
        expect(find.byType(BuildingRadialActionRing), findsNothing);
        expect(find.byKey(const Key('building_details_sheet')), findsOneWidget);

        // 2. Tap "الانتقال إلى التطوير" inside the sheet -> must still open BuildingUpgradeSheet
        final Finder goUpgrade =
            find.byKey(const Key('details_sheet_go_upgrade_button'));
        await tester.ensureVisible(goUpgrade);
        await tester.tap(goUpgrade);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('building_details_sheet')), findsNothing);
        expect(find.byType(BuildingUpgradeSheet), findsOneWidget);
      },
    );
  });

  group('KOM 2.0 Milestone 1 - Conquerors Unified HUD Responsive RTL/LTR', () {
    testWidgets(
      'ConquerorsTopHud, ConquerorsBottomDock, and CityHudOverlay render with zero overflow on 360x640 AR & EN',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final Locale locale in const <Locale>[
          AppConstants.arabicLocale,
          AppConstants.englishLocale,
        ]) {
          final bool isAr = locale.languageCode == 'ar';
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.darkTheme,
              locale: locale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: CityHudOverlay(
                  profile: _m1Profile,
                  hqLevel: _m1Profile.hqLevel,
                  activeUpgrade: null,
                  serverNowUtc: DateTime.utc(2026, 11, 25, 12, 0),
                  isArabic: isAr,
                  onProfileTap: () {},
                  onVipTap: () {},
                  onHeroesTap: () {},
                  onBagTap: () {},
                  onIslandJumpTap: (CityDistrictId _) {},
                  onBuildTimerTap: () {},
                  onProjectsTap: () {},
                  onGearTap: () {},
                  onBankTap: () {},
                  onChatTap: () {},
                  onWorldMapTap: () {},
                  onRecenterTap: () {},
                  onRefreshTap: () {},
                  onToggleLocale: () {},
                  onFutureFeatureTap: (String _) {},
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Expected zero overflow in ${locale.languageCode} 360x640',
          );
          expect(find.byType(ConquerorsTopHud), findsOneWidget);
          expect(find.byType(ConquerorsBottomDock), findsOneWidget);
          expect(find.text('VIP 1'), findsOneWidget);
        }
      },
    );
  });

  group('KOM 2.0 Milestone 1 - Server-Authoritative VIP & Bag Flows', () {
    testWidgets(
      'VipScreen claimDailyLogin sends UUID v4 idempotency_key with zero optimistic mutation',
      (WidgetTester tester) async {
        final _FakeVipRepository vipRepo = _FakeVipRepository();
        final Completer<VipOverview> completer = Completer<VipOverview>();
        vipRepo.claimLoginCompleter = completer;

        final _FakeBagRepository bagRepo = _FakeBagRepository();
        final ServerTimeSync timeSync = ServerTimeSync();
        final HqController hqController = HqController(
          repository: null,
          serverTimeSync: timeSync,
        );
        hqController.state = const HqState(profile: _m1Profile);

        await tester.pumpWidget(
          _wrapWithApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              vipRepositoryProvider.overrideWithValue(vipRepo),
              bagRepositoryProvider.overrideWithValue(bagRepo),
            ],
            child: const VipScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('VIP 1'), findsWidgets);
        final Finder claimBtn =
            find.byKey(const Key('vip_claim_daily_login_button'));
        await tester.ensureVisible(claimBtn);
        await tester.tap(claimBtn);
        await tester.pump();

        // Pending: UUID v4 idempotency key sent, VIP level still 1 (no optimistic flip)
        expect(vipRepo.lastLoginIdempotencyKey, isNotNull);
        expect(_uuidV4Regex.hasMatch(vipRepo.lastLoginIdempotencyKey!), isTrue);
        expect(find.text('تم الاستلام اليوم'), findsNothing);
        expect(hqController.state.profile?.vipLevel, 1);

        // Server responds -> VIP level advances to VIP 2
        vipRepo.canClaimLogin = false;
        completer.complete(
          VipOverview(
            profile: _m1Profile.copyWith(
              vipLevel: 2,
              vipPoints: 160,
              vipLoginStreak: 3,
            ),
            tiers: VipCatalog.defaultTiers,
            canClaimDailyLogin: false,
            canClaimDailyChest: true,
            pointsAwarded: 120,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(hqController.state.profile?.vipLevel, 2);
        expect(find.text('تم الاستلام اليوم'), findsOneWidget);
      },
    );

    testWidgets(
      'BagScreen category tabs filter items and useItem enforces server-authoritative confirmation',
      (WidgetTester tester) async {
        final _FakeBagRepository bagRepo = _FakeBagRepository();
        final Completer<BagSnapshot> completer = Completer<BagSnapshot>();
        bagRepo.useItemCompleter = completer;

        final _FakeVipRepository vipRepo = _FakeVipRepository();
        final ServerTimeSync timeSync = ServerTimeSync();
        final HqController hqController = HqController(
          repository: null,
          serverTimeSync: timeSync,
        );
        hqController.state = const HqState(profile: _m1Profile);

        await tester.pumpWidget(
          _wrapWithApp(
            overrides: <Override>[
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqControllerProvider.overrideWith((Ref _) => hqController),
              bagRepositoryProvider.overrideWithValue(bagRepo),
              vipRepositoryProvider.overrideWithValue(vipRepo),
            ],
            child: const BagScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // All items visible initially
        expect(find.byKey(const Key('bag_item_card_speedup_5m')), findsOneWidget);
        expect(
          find.byKey(const Key('bag_item_card_cash_crate_50k')),
          findsOneWidget,
        );

        // Filter: Speedups (tab 1)
        await tester.tap(find.byKey(const Key('bag_filter_tab_1')));
        await tester.pump();
        expect(find.byKey(const Key('bag_item_card_speedup_5m')), findsOneWidget);
        expect(
          find.byKey(const Key('bag_item_card_cash_crate_50k')),
          findsNothing,
        );

        // Filter: Resources (tab 2)
        await tester.tap(find.byKey(const Key('bag_filter_tab_2')));
        await tester.pump();
        expect(
          find.byKey(const Key('bag_item_card_cash_crate_50k')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('bag_item_card_speedup_5m')), findsNothing);

        // Open item bottom sheet & tap Use
        await tester.tap(find.byKey(const Key('bag_item_card_cash_crate_50k')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('bag_use_item_confirm_button')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('bag_use_item_confirm_button')));
        await tester.pump();

        // Pending: UUID v4 idempotency_key recorded, zero optimistic quantity/cash mutation
        expect(bagRepo.lastUsedItemKey, 'cash_crate_50k');
        expect(bagRepo.lastUsedQuantity, 1);
        expect(_uuidV4Regex.hasMatch(bagRepo.lastUseIdempotencyKey!), isTrue);
        expect(hqController.state.profile?.cash, 120000);
        expect(find.text('x2'), findsOneWidget);

        // Server resolves -> cash updates cleanly & quantity decrements to x1
        completer.complete(
          BagSnapshot(
            profile: _m1Profile.copyWith(cash: 170000),
            items: const <PlayerBagItem>[
              PlayerBagItem(itemKey: 'speedup_5m', quantity: 4),
              PlayerBagItem(itemKey: 'cash_crate_50k', quantity: 1),
              PlayerBagItem(itemKey: 'peace_shield_8h', quantity: 1),
              PlayerBagItem(itemKey: 'hero_xp_tome_small', quantity: 3),
            ],
            catalog: BagCatalog.defaultDefinitions,
            usedItemKey: 'cash_crate_50k',
            usedQuantity: 1,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(hqController.state.profile?.cash, 170000);
        expect(find.text('x1'), findsWidgets);
      },
    );
  });
}
