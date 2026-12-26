import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/features/airport/presentation/airport_hub_screen.dart';
import 'package:kom/features/alliance/presentation/alliance_screen.dart';
import 'package:kom/features/auth/presentation/auth_screen.dart';
import 'package:kom/features/bag/presentation/bag_screen.dart';
import 'package:kom/features/research/presentation/science_hub_screen.dart';
import 'package:kom/features/space/presentation/space_hub_screen.dart';
import 'package:kom/features/bank/presentation/bank_screen.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/boot/presentation/boot_screen.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:kom/features/chat/presentation/chat_screen.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/presentation/barracks_recruit_screen.dart';
import 'package:kom/features/combat/presentation/combat_command_screen.dart';
import 'package:kom/features/combat/presentation/hospital_heal_screen.dart';
import 'package:kom/features/combat/presentation/march_dispatch_screen.dart';
import 'package:kom/features/combat/presentation/wall_defense_screen.dart';
import 'package:kom/features/commander/presentation/commander_power_screen.dart';
import 'package:kom/features/design_preview/presentation/design_system_preview_screen.dart';
import 'package:kom/features/events/presentation/events_center_screen.dart';
import 'package:kom/features/events/presentation/tester_referral_screen.dart';
import 'package:kom/features/farm/presentation/farm_hub_screen.dart';
import 'package:kom/features/gear/presentation/profile_gear_screen.dart';
import 'package:kom/features/heroes/presentation/hero_recruitment_screen.dart';
import 'package:kom/features/heroes/presentation/heroes_hall_screen.dart';
import 'package:kom/features/hq/presentation/castle_buffs_screen.dart';
import 'package:kom/features/hq/presentation/hq_city_screen.dart';
import 'package:kom/features/mail/presentation/mail_inbox_screen.dart';
import 'package:kom/features/map/presentation/world_map_screen.dart';
import 'package:kom/features/rankings/presentation/server_rankings_screen.dart';
import 'package:kom/features/store/presentation/bullion_store_screen.dart';
import 'package:kom/features/store/presentation/bundle_store_screen.dart';
import 'package:kom/features/store/presentation/war_pass_screen.dart';
import 'package:kom/features/trade/presentation/trade_hub_screen.dart';
import 'package:kom/features/vip/presentation/vip_screen.dart';

class _BootRouterRefreshNotifier extends ChangeNotifier {
  void trigger() {
    notifyListeners();
  }
}

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>(
  (Ref ref) {
    final _BootRouterRefreshNotifier refreshNotifier =
        _BootRouterRefreshNotifier();

    ref.listen<BootState>(
      bootControllerProvider,
      (BootState? previous, BootState next) {
        if (previous?.gateStatus != next.gateStatus) {
          refreshNotifier.trigger();
        }
      },
    );

    final GoRouter router = GoRouter(
      initialLocation: '/boot',
      refreshListenable: refreshNotifier,
      redirect: (BuildContext context, GoRouterState state) {
        final BootState bootState = ref.read(bootControllerProvider);
        final String location = state.matchedLocation;

        if (bootState.gateStatus == BootGateStatus.authRequired) {
          return location == '/auth' ? null : '/auth';
        }

        if (bootState.gateStatus != BootGateStatus.ready) {
          return location == '/boot' ? null : '/boot';
        }

        if (location == '/boot' || location == '/auth') {
          return '/home';
        }
        return null;
      },
      routes: <RouteBase>[
        GoRoute(
          path: '/auth',
          name: 'auth',
          builder: (BuildContext context, GoRouterState state) {
            return const AuthScreen();
          },
        ),
        GoRoute(
          path: '/boot',
          name: 'boot',
          builder: (BuildContext context, GoRouterState state) {
            return const BootScreen();
          },
        ),
        GoRoute(
          path: '/home',
          name: 'home',
          builder: (BuildContext context, GoRouterState state) {
            return const HqCityScreen();
          },
        ),
        GoRoute(
          path: '/design-preview',
          name: 'design-preview',
          builder: (BuildContext context, GoRouterState state) {
            return const DesignSystemPreviewScreen();
          },
        ),
        GoRoute(
          path: '/profile-gear',
          name: 'profile-gear',
          builder: (BuildContext context, GoRouterState state) {
            return const ProfileGearScreen();
          },
        ),
        GoRoute(
          path: '/chat',
          name: 'chat',
          builder: (BuildContext context, GoRouterState state) {
            final String? ch = state.uri.queryParameters['channel'];
            return ChatScreen(
              initialChannel:
                  ch == null ? null : ChatChannelSpec.fromKey(ch),
            );
          },
        ),
        GoRoute(
          path: '/bank',
          name: 'bank',
          builder: (BuildContext context, GoRouterState state) {
            return const BankScreen();
          },
        ),
        GoRoute(
          path: '/world-map',
          name: 'world-map',
          builder: (BuildContext context, GoRouterState state) {
            return const WorldMapScreen();
          },
        ),
        GoRoute(
          path: '/combat',
          name: 'combat',
          builder: (BuildContext context, GoRouterState state) {
            final String? tab = state.uri.queryParameters['tab'];
            final int tabIndex = switch (tab) {
              'defense' => 1,
              'ops' => 2,
              'reports' => 3,
              _ => 0,
            };
            final String? unitParam = state.uri.queryParameters['unit'];
            final UnitType? initialUnit = switch (unitParam) {
              'infantry' || 'guards' => UnitType.infantry,
              'snipers' || 'hackers' => UnitType.snipers,
              'war_machines' || 'media' => UnitType.warMachines,
              'cargo' => UnitType.cargo,
              _ => null,
            };
            return CombatCommandScreen(
              initialTabIndex: tabIndex,
              initialUnitType: initialUnit,
            );
          },
        ),
        GoRoute(
          path: '/vip',
          name: 'vip',
          builder: (BuildContext context, GoRouterState state) {
            return const VipScreen();
          },
        ),
        GoRoute(
          path: '/mail',
          name: 'mail',
          builder: (BuildContext context, GoRouterState state) {
            return const MailInboxScreen();
          },
        ),
        GoRoute(
          path: '/castle-buffs',
          name: 'castle-buffs',
          builder: (BuildContext context, GoRouterState state) {
            return const CastleBuffsScreen();
          },
        ),
        GoRoute(
          path: '/bag',
          name: 'bag',
          builder: (BuildContext context, GoRouterState state) {
            return const BagScreen();
          },
        ),
        GoRoute(
          path: '/heroes',
          name: 'heroes',
          builder: (BuildContext context, GoRouterState state) {
            return const HeroesHallScreen();
          },
        ),
        GoRoute(
          path: '/heroes/recruit',
          name: 'heroes-recruit',
          builder: (BuildContext context, GoRouterState state) {
            return const HeroRecruitmentScreen();
          },
        ),
        GoRoute(
          path: '/store',
          name: 'store',
          builder: (BuildContext context, GoRouterState state) {
            return const BundleStoreScreen();
          },
        ),
        GoRoute(
          path: '/bullion-store',
          name: 'bullion-store',
          builder: (BuildContext context, GoRouterState state) {
            return const BullionStoreScreen();
          },
        ),
        GoRoute(
          path: '/war-pass',
          name: 'war-pass',
          builder: (BuildContext context, GoRouterState state) {
            return const WarPassScreen();
          },
        ),
        GoRoute(
          path: '/alliance',
          name: 'alliance',
          builder: (BuildContext context, GoRouterState state) {
            return const AllianceScreen();
          },
        ),
        GoRoute(
          path: '/farm-hub',
          name: 'farm-hub',
          builder: (BuildContext context, GoRouterState state) {
            return const FarmHubScreen();
          },
        ),
        GoRoute(
          path: '/trade-hub',
          name: 'trade-hub',
          builder: (BuildContext context, GoRouterState state) {
            return const TradeHubScreen();
          },
        ),
        GoRoute(
          path: '/airport-hub',
          name: 'airport-hub',
          builder: (BuildContext context, GoRouterState state) {
            return const AirportHubScreen();
          },
        ),
        GoRoute(
          path: '/space-hub',
          name: 'space-hub',
          builder: (BuildContext context, GoRouterState state) {
            return const SpaceHubScreen();
          },
        ),
        GoRoute(
          path: '/research-hub',
          name: 'research-hub',
          builder: (BuildContext context, GoRouterState state) {
            return const ScienceHubScreen();
          },
        ),
        GoRoute(
          path: '/rankings',
          name: 'rankings',
          builder: (BuildContext context, GoRouterState state) {
            return const ServerRankingsScreen();
          },
        ),
        GoRoute(
          path: '/events',
          name: 'events',
          builder: (BuildContext context, GoRouterState state) {
            return const EventsCenterScreen();
          },
        ),
        GoRoute(
          path: '/commander-power',
          name: 'commander-power',
          builder: (BuildContext context, GoRouterState state) {
            return const CommanderPowerScreen();
          },
        ),
        GoRoute(
          path: '/recruit/:unitType',
          name: 'recruit',
          builder: (BuildContext context, GoRouterState state) {
            final UnitType unitType =
                UnitType.fromKey(state.pathParameters['unitType']);
            return BarracksRecruitScreen(unitType: unitType);
          },
        ),
        GoRoute(
          path: '/hospital',
          name: 'hospital',
          builder: (BuildContext context, GoRouterState state) =>
              const HospitalHealScreen(),
        ),
        GoRoute(
          path: '/wall-defense',
          name: 'wall-defense',
          builder: (BuildContext context, GoRouterState state) =>
              const WallDefenseScreen(),
        ),
        GoRoute(
          path: '/referrals',
          name: 'referrals',
          builder: (BuildContext context, GoRouterState state) =>
              const TesterReferralScreen(),
        ),
        GoRoute(
          path: '/dispatch',
          name: 'dispatch',
          builder: (BuildContext context, GoRouterState state) {
            final MarchDispatchArgs? args = state.extra is MarchDispatchArgs
                ? state.extra as MarchDispatchArgs
                : null;
            if (args == null) {
              return const CombatCommandScreen();
            }
            return MarchDispatchScreen(
              marchType: args.marchType,
              targetCoord: args.targetCoord,
              targetLabel: args.targetLabel,
              joinRallyId: args.joinRallyId,
              isRebelCamp: args.isRebelCamp,
              tileLevel: args.tileLevel,
              targetResourceRemaining: args.targetResourceRemaining,
            );
          },
        ),
      ],
    );

    ref.onDispose(() {
      router.dispose();
      refreshNotifier.dispose();
    });

    return router;
  },
);
