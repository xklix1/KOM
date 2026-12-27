import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/ads/rewarded_ad_service.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/bank/application/bank_controller.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/chat/application/chat_controller.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/events/application/events_controller.dart';
import 'package:kom/features/events/domain/events_catalog.dart';
import 'package:kom/features/events/domain/events_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart'
    hide ValueChanged;
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/widgets/player_name_dialog.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/building_radial_action_ring.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/city_hud_overlay.dart';
import 'package:kom/features/hq/presentation/widgets/metropolis_city_canvas.dart';
import 'package:kom/features/hq/presentation/widgets/projects_quick_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/resource_vault_exchange_sheet.dart';
import 'package:kom/features/chapters/application/story_chapters_controller.dart';
import 'package:kom/features/chapters/presentation/widgets/tactical_ftue_chapters_overlay.dart';
import 'package:kom/features/quests/application/daily_quests_controller.dart';
import 'package:kom/features/quests/presentation/daily_quests_sheet.dart';
import 'package:kom/features/store/presentation/widgets/monetization_promos.dart';
import 'package:kom/features/vip/application/vip_controller.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HqCityScreen extends ConsumerStatefulWidget {
  const HqCityScreen({super.key});

  @override
  ConsumerState<HqCityScreen> createState() => _HqCityScreenState();
}

class _HqCityScreenState extends ConsumerState<HqCityScreen>
    with WidgetsBindingObserver {
  Timer? _countdownTicker;
  int _recenterNonce = 0;
  int _focusNonce = 0;
  CityDistrictId _activeIsland = CityDistrictId.projectsCommerce;
  String? _selectedBuildingKey;
  bool _initialNameDialogOpen = false;
  bool _loginPromoScheduled = false;
  int _coinBurstNonce = 0;
  DateTime? _lastMissionSyncAt;

  void _syncMissionsDebounced() {
    final DateTime now = DateTime.now();
    if (_lastMissionSyncAt != null &&
        now.difference(_lastMissionSyncAt!).inMilliseconds < 1800) {
      return;
    }
    _lastMissionSyncAt = now;
    unawaited(ref.read(storyChaptersProvider.notifier).refresh());
    unawaited(ref.read(dailyQuestsProvider.notifier).refresh());
  }

  Future<void> _pushAndRefreshMissions(String route) async {
    await context.push(route);
    if (!mounted) return;
    _lastMissionSyncAt = null;
    _syncMissionsDebounced();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final PlayerProfile? bootProfile =
          ref.read(bootControllerProvider).playerProfile;
      final String? userId = bootProfile?.id;
      if (userId != null && userId.isNotEmpty) {
        ref.read(hqControllerProvider.notifier).initializeCity(
              userId: userId,
              fallbackProfile: bootProfile,
            );
        ref.read(gearControllerProvider.notifier).initializeGear(
              userId: userId,
              fallbackProfile: bootProfile,
            );
        ref.read(chatControllerProvider.notifier).initializeChat(
              userId: userId,
            );
        ref.read(combatControllerProvider.notifier).initializeCombat(
              userId: userId,
              fallbackProfile: bootProfile,
            );
        ref.read(vipControllerProvider.notifier).initializeVip(
              fallbackProfile: bootProfile,
            );
        ref.read(bagControllerProvider.notifier).initializeBag(
              fallbackProfile: bootProfile,
            );
        ref
            .read(bankControllerProvider.notifier)
            .registerCurrentDeviceBestEffort();
        unawaited(ref.read(dailyQuestsProvider.notifier).refresh());
        unawaited(ref.read(monetizationProvider.notifier).refresh());
        unawaited(ref.read(storyChaptersProvider.notifier).refresh());
      }
    });

    _countdownTicker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
      final HqState hqState = ref.read(hqControllerProvider);
      if (hqState.readyToFinalizeAt(nowUtc) != null) {
        ref
            .read(hqControllerProvider.notifier)
            .onActiveUpgradeTimerCompleted();
      }
      final CombatState combatState = ref.read(combatControllerProvider);
      final bool hasDueCombat = combatState.units.any(
            (PlayerUnitStack s) =>
                s.isTrainingReadyToClaimAt(nowUtc) ||
                s.isHealingReadyToClaimAt(nowUtc),
          ) ||
          combatState.activeMarches.any(
            (WorldMarch m) => m.isReadyToResolveAt(nowUtc),
          );
      if (hasDueCombat) {
        unawaited(
          ref
              .read(combatControllerProvider.notifier)
              .syncCompletedTimersIfDue(),
        );
      }
      if (hqState.activeUpgradeAt(nowUtc) != null) {
        setState(() {});
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(
        ref.read(hqControllerProvider.notifier).onActiveUpgradeTimerCompleted(),
      );
      unawaited(
        ref.read(combatControllerProvider.notifier).syncCompletedTimersIfDue(),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTicker?.cancel();
    super.dispose();
  }

  void _openBuildingSheet(PlayerBuilding building) {
    ref.read(hqControllerProvider.notifier).clearMessages();
    BuildingUpgradeSheet.show(
      context,
      buildingKey: building.buildingKey,
    );
  }

  void _onCanvasBuildingTap(PlayerBuilding building) {
    unawaited(SoundService.play(KomSfx.click));
    setState(() {
      _selectedBuildingKey = _selectedBuildingKey == building.buildingKey
          ? null
          : building.buildingKey;
    });
  }

  void _clearBuildingSelection() {
    if (_selectedBuildingKey != null) {
      setState(() {
        _selectedBuildingKey = null;
      });
    }
  }

  void _showComingSoon(String featureTitle, bool isArabic) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? '$featureTitle سيتاح في المرحلة القادمة.'
                : '$featureTitle will open in the next phase.',
          ),
        ),
      );
  }

  void _handleDailyQuestNav(String navAction, bool isArabic) {
    final HqState hqState = ref.read(hqControllerProvider);
    void openBuildingOrProjects(String buildingKey) {
      final PlayerBuilding? b = hqState.buildingByKey(buildingKey);
      if (b != null) {
        _openBuildingSheet(b);
      } else {
        ProjectsQuickSheet.show(
          context,
          onSelectBuilding: _openBuildingSheet,
        );
      }
    }

    switch (navAction) {
      case 'upgrade_hq':
        openBuildingOrProjects('parent_hq');
      case 'upgrade_building':
        ProjectsQuickSheet.show(
          context,
          onSelectBuilding: _openBuildingSheet,
        );
      case 'open_heroes':
        unawaited(_pushAndRefreshMissions('/heroes'));
      case 'open_research':
        openBuildingOrProjects('research_center');
      case 'open_hospital':
        openBuildingOrProjects('hospital');
      case 'open_defense':
        unawaited(_pushAndRefreshMissions('/wall-defense'));
      case 'open_alliance':
        unawaited(_pushAndRefreshMissions('/alliance'));
      case 'open_profile':
        unawaited(
          ref
              .read(storyChaptersProvider.notifier)
              .markAvatarCustomizedBestEffort(),
        );
        unawaited(_pushAndRefreshMissions('/profile-gear'));
      case 'watch_ad':
        unawaited(_triggerRewardedAdFromHud());
      case 'train_infantry':
        openBuildingOrProjects('infantry_barracks');
      case 'train_snipers':
        openBuildingOrProjects('snipers_barracks');
      case 'train_war_machines':
        openBuildingOrProjects('war_machines_barracks');
      case 'train_cargo':
        openBuildingOrProjects('cargo_barracks');
      case 'collect_resources':
        unawaited(
          ref.read(hqControllerProvider.notifier).collectAllBuildingsIncome(),
        );
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                isArabic
                    ? 'تم تحصيل موارد المدينة! يمكنك أيضاً الجمع من خريطة العالم.'
                    : 'Collected city income! You can also gather on the World Map.',
              ),
              action: SnackBarAction(
                label: isArabic ? 'الخريطة' : 'Map',
                onPressed: () => context.push('/world-map'),
              ),
            ),
          );
      case 'send_ally_supply':
      case 'attack_rebels':
        unawaited(_pushAndRefreshMissions('/world-map'));
      default:
        ProjectsQuickSheet.show(
          context,
          onSelectBuilding: _openBuildingSheet,
        );
    }
  }

  Future<void> _triggerRewardedAdFromHud() async {
    final String msg = await ref
        .read(monetizationProvider.notifier)
        .watchRewardedAdAndClaim(context);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openObjectivesSheet(bool isArabic) {
    unawaited(
      _EmpireObjectivesSheet.show(
        context,
        isArabic: isArabic,
        onOpenBuilding: (String buildingKey) {
          final PlayerBuilding? b =
              ref.read(hqControllerProvider).buildingByKey(buildingKey);
          if (b != null) {
            _openBuildingSheet(b);
          }
        },
        onOpenProjects: () {
          ProjectsQuickSheet.show(
            context,
            onSelectBuilding: _openBuildingSheet,
          );
        },
        onOpenGear: () => context.push('/profile-gear'),
        onOpenCombat: () => context.push('/combat'),
        onOpenAlliance: () => context.push('/alliance'),
        onOpenWorldMap: () => context.push('/world-map'),
      ),
    );
  }

  void _maybeScheduleInitialNameDialog(
    PlayerProfile? effectiveProfile,
    bool isLoading,
  ) {
    if (_initialNameDialogOpen ||
        isLoading ||
        effectiveProfile == null ||
        !effectiveProfile.needsInitialNameSelection) {
      return;
    }
    _initialNameDialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) async {
      if (!mounted) {
        _initialNameDialogOpen = false;
        return;
      }
      final PlayerProfile? latestProfile =
          ref.read(hqControllerProvider).profile ??
              ref.read(bootControllerProvider).playerProfile;
      if (latestProfile == null || !latestProfile.needsInitialNameSelection) {
        _initialNameDialogOpen = false;
        return;
      }
      await PlayerNameDialog.show(
        context,
        profile: latestProfile,
        isMandatoryOnboarding: true,
      );
      if (mounted) {
        _initialNameDialogOpen = false;
      }
    });
  }

  void _maybeScheduleLoginPromo(
    PlayerProfile? effectiveProfile,
    HqState hqState,
    bool isArabic,
  ) {
    if (_loginPromoScheduled ||
        _initialNameDialogOpen ||
        hqState.isLoading ||
        hqState.buildings.isEmpty ||
        effectiveProfile == null ||
        effectiveProfile.needsInitialNameSelection) {
      return;
    }
    _loginPromoScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) async {
      // Skip in headless widget tests where Supabase is not initialized or no live session exists.
      try {
        if (Supabase.instance.client.auth.currentUser == null) return;
      } catch (_) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted || _initialNameDialogOpen) return;
      // Never interrupt mandatory Chapter 1 FTUE welcome briefing with a store promo popup!
      final StoryChaptersState chState = ref.read(storyChaptersProvider);
      if (chState.isMandatoryChapter || !chState.ftueWelcomeSeen) {
        return;
      }
      await LoginPromoPopupDialog.maybeShow(
        context,
        isArabic: isArabic,
        onOpenStore: () {
          if (mounted) {
            unawaited(context.push('/store'));
          }
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Auto-refresh Story Chapters & Daily Quests whenever buildings, units, or resources change!
    ref.listen<HqState>(hqControllerProvider, (HqState? prev, HqState next) {
      if (prev == null) return;
      final int prevLevels = prev.buildings.fold<int>(0, (int s, PlayerBuilding b) => s + b.level);
      final int nextLevels = next.buildings.fold<int>(0, (int s, PlayerBuilding b) => s + b.level);
      final int prevUpgrading = prev.buildings.where((PlayerBuilding b) => b.upgradeEndsAt != null).length;
      final int nextUpgrading = next.buildings.where((PlayerBuilding b) => b.upgradeEndsAt != null).length;
      if (prevLevels != nextLevels ||
          prevUpgrading != nextUpgrading ||
          prev.profile?.cash != next.profile?.cash) {
        _syncMissionsDebounced();
      }
    });
    ref.listen<CombatState>(combatControllerProvider, (CombatState? prev, CombatState next) {
      if (prev == null) return;
      if (prev.totalReadyUnits != next.totalReadyUnits ||
          prev.totalTrainingUnits != next.totalTrainingUnits) {
        _syncMissionsDebounced();
      }
    });

    final BootState bootState = ref.watch(bootControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    final CombatState combatState = ref.watch(combatControllerProvider);
    final VipState vipState = ref.watch(vipControllerProvider);
    final BagState bagState = ref.watch(bagControllerProvider);
    final DailyQuestsState dailyQuestsState = ref.watch(dailyQuestsProvider);
    final MonetizationState monetizationState = ref.watch(monetizationProvider);
    final StoryChaptersState storyChaptersState =
        ref.watch(storyChaptersProvider);
    final bool showWelcomeSword = storyChaptersState.loaded &&
        storyChaptersState.isMandatoryChapter &&
        !storyChaptersState.ftueWelcomeSeen;
    final String? guidedBuildingKey = (storyChaptersState.loaded &&
            (showWelcomeSword || storyChaptersState.showSwordGuide))
        ? TacticalFtueChaptersOverlay.buildingKeyForTarget(
            showWelcomeSword
                ? 'hq_center'
                : storyChaptersState.activeSwordTarget,
            showWelcomeSword
                ? 'upgrade_hq'
                : storyChaptersState.nextPendingMission?.navAction,
          )
        : null;
    final Locale locale = ref.watch(localeProvider);
    final bool isArabic = locale.languageCode == 'ar';
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

    final PlayerProfile? effectiveProfile =
        hqState.profile ?? bootState.playerProfile;
    _maybeScheduleInitialNameDialog(effectiveProfile, hqState.isLoading);
    _maybeScheduleLoginPromo(effectiveProfile, hqState, isArabic);
    final PlayerBuilding? activeUpgrade = hqState.activeUpgradeAt(serverNowUtc);
    final ChatMessage? latestChatPreview = ref.watch(latestChatPreviewProvider);
    final bool showOffline = bootState.isOffline || hqState.isOffline;
    final bool showDailyVipBadge = vipState.canClaimDailyLogin ||
        vipState.canClaimDailyChest ||
        (effectiveProfile?.isDailyVipLoginAvailableAt(serverNowUtc) ?? false);

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          MetropolisCityCanvas(
            buildings: hqState.buildings,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
            recenterNonce: _recenterNonce,
            focusIsland: _activeIsland,
            focusNonce: _focusNonce,
            selectedBuildingKey: _selectedBuildingKey,
            guidedBuildingKey: guidedBuildingKey,
            guidedBuildingOverlayBuilder: (
              BuildContext _,
              Offset screenAnchor,
              Size _,
            ) {
              return Positioned(
                left: screenAnchor.dx - 66,
                top: screenAnchor.dy - 66,
                child: const IgnorePointer(
                  child: TacticalSwordPointerWidget(),
                ),
              );
            },
            collectibleBuildingKeys: <String>{
              for (final PlayerBuilding b in hqState.buildings)
                if (!b.isUpgradingAt(serverNowUtc) &&
                    hqState.metricsFor(b, serverNowUtc).accruedCash > 0)
                  b.buildingKey,
            },
            onCollectBubbleTap: (PlayerBuilding b) {
              setState(() => _coinBurstNonce++);
              unawaited(SoundService.play(KomSfx.collect));
              unawaited(
                ref.read(hqControllerProvider.notifier).collectBuildingIncome(b),
              );
            },
            onBackgroundTap: _clearBuildingSelection,
            onBuildingTap: _onCanvasBuildingTap,
            onEmptyPlotTap: (BuildingDefinition _) {
              _clearBuildingSelection();
              ProjectsQuickSheet.show(
                context,
                onSelectBuilding: _openBuildingSheet,
              );
            },
            radialOverlayBuilder: (
              BuildContext _,
              Offset screenAnchor,
              Size viewportSize,
            ) {
              final String? selKey = _selectedBuildingKey;
              final PlayerBuilding? selBuilding =
                  selKey == null ? null : hqState.buildingByKey(selKey);
              if (selBuilding == null) {
                return const SizedBox.shrink();
              }
              return BuildingRadialActionRing(
                building: selBuilding,
                screenAnchor: screenAnchor,
                viewportSize: viewportSize,
                serverNowUtc: serverNowUtc,
                isArabic: isArabic,
                onDismiss: _clearBuildingSelection,
                onSelectBuilding: _openBuildingSheet,
              );
            },
          ),
          SafeArea(
            child: Column(
              children: <Widget>[
                if (showOffline) const KomOfflineBanner(),
                Expanded(
                  child: CityHudOverlay(
                    profile: effectiveProfile,
                    hqLevel: hqState.parentHqLevel,
                    activeUpgrade: activeUpgrade,
                    eventsBadgeCount: EventsCatalog.all.fold<int>(
                      0,
                      (int sum, EventDefinition e) =>
                          sum +
                          (ref
                                  .watch(eventsControllerProvider)
                                  .statusFor(e.eventKey)
                                  ?.claimableCountFor(e) ??
                              0),
                    ),
                    serverNowUtc: serverNowUtc,
                    isArabic: isArabic,
                    readyUnitsCount: combatState.totalReadyUnits,
                    trainingUnitsCount: combatState.totalTrainingUnits,
                    unreadReportsCount: combatState.unreadReportsCount,
                    activeMarchesCount: combatState.activeMarches.length,
                    activeRalliesCount: combatState.rallies
                        .where(
                          (WorldRally r) =>
                              r.status == 'preparing' || r.status == 'marching',
                        )
                        .length,
                    bagBadgeCount: bagState.totalItemCount,
                    showDailyVipBadge: showDailyVipBadge,
                    activeIsland: _activeIsland,
                    totalAccruedCash: hqState
                        .cityOperatingTotalsAt(serverNowUtc)
                        .totalAccruedCash,
                    totalAccruedBundle: hqState
                        .cityOperatingTotalsAt(serverNowUtc)
                        .accruedBundle,
                    onIslandJumpTap: (CityDistrictId islandId) {
                      setState(() {
                        _selectedBuildingKey = null;
                        _activeIsland = islandId;
                        _focusNonce++;
                      });
                    },
                    onResourcesTap: () => unawaited(
                      ResourceVaultExchangeSheet.show(context),
                    ),
                    onPowerTap: () => context.push('/commander-power'),
                    onCollectAllTap: hqState.isAnyMutationBusy
                        ? null
                        : () {
                            setState(() => _coinBurstNonce++);
                            unawaited(SoundService.play(KomSfx.collect));
                            unawaited(
                              ref
                                  .read(hqControllerProvider.notifier)
                                  .collectAllBuildingsIncome(),
                            );
                          },
                    onProfileTap: () {
                      unawaited(
                        ref
                            .read(storyChaptersProvider.notifier)
                            .markAvatarCustomizedBestEffort(),
                      );
                      unawaited(_pushAndRefreshMissions('/profile-gear'));
                    },
                    onVipTap: () => unawaited(_pushAndRefreshMissions('/vip')),
                    onHeroesTap: () => unawaited(_pushAndRefreshMissions('/heroes')),
                    onBagTap: () => unawaited(_pushAndRefreshMissions('/bag')),
                    onBuildTimerTap: () {
                      if (activeUpgrade != null) {
                        _openBuildingSheet(activeUpgrade);
                      } else {
                        ProjectsQuickSheet.show(
                          context,
                          onSelectBuilding: _openBuildingSheet,
                        );
                      }
                    },
                    onProjectsTap: () {
                      ProjectsQuickSheet.show(
                        context,
                        onSelectBuilding: _openBuildingSheet,
                      );
                    },
                    onGearTap: () => context.push('/profile-gear'),
                    onBankTap: () => context.push('/bank'),
                    latestChatPreview: latestChatPreview,
                    onChatTap: () => context.push('/chat'),
                    onWorldMapTap: () => unawaited(_pushAndRefreshMissions('/world-map')),
                    onCombatTap: () => unawaited(_pushAndRefreshMissions('/combat')),
                    onDefenseTap: () => unawaited(_pushAndRefreshMissions('/wall-defense')),
                    onDailyQuestsTap: () => DailyQuestsSheet.show(
                      context,
                      isArabic: isArabic,
                      onNavigateAction: (String action) =>
                          _handleDailyQuestNav(action, isArabic),
                    ),
                    dailyQuestsBadgeCount: dailyQuestsState.claimableCount,
                    onWatchAdTap: monetizationState.status.adsEnabled
                        ? () => unawaited(_triggerRewardedAdFromHud())
                        : null,
                    rewardedAdsBadgeCount:
                        monetizationState.status.adsRemaining,
                    onAllianceTap: () => context.push('/alliance'),
                    onObjectivesTap: () => _openObjectivesSheet(isArabic),
                    onReportsTap: () => context.push('/mail'),
                    onStoreTap: () => context.push('/store'),
                    onRecenterTap: () {
                      setState(() {
                        _selectedBuildingKey = null;
                        _activeIsland = CityDistrictId.projectsCommerce;
                        _recenterNonce++;
                      });
                    },
                    onRefreshTap: () => context.push('/events'),
                    onReferralsTap: () => context.push('/referrals'),
                    onToggleLocale: () {
                      ref.read(localeProvider.notifier).state = isArabic
                          ? AppConstants.englishLocale
                          : AppConstants.arabicLocale;
                    },
                    onFutureFeatureTap: (String title) {
                      _showComingSoon(title, isArabic);
                    },
                  ),
                ),
              ],
            ),
          ),
          TacticalFtueChaptersOverlay(
            isArabic: isArabic,
            onNavigateMissionAction: (String action) =>
                _handleDailyQuestNav(action, isArabic),
          ),
          if (_coinBurstNonce > 0)
            Positioned.fill(
              child: _CityCoinBurstOverlay(burstNonce: _coinBurstNonce),
            ),
          if (hqState.isLoading && hqState.buildings.isEmpty)
            ColoredBox(
              color: AppColors.bgNightSky.withValues(alpha: 0.72),
              child: const SafeArea(
                child: Padding(
                  padding: AppSpacing.pagePadding,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      KomLoadingCrest(),
                    ],
                  ),
                ),
              ),
            ),
          if (!hqState.isLoading &&
              hqState.buildings.isEmpty &&
              hqState.errorMessage != null)
            ColoredBox(
              color: AppColors.bgNightSky.withValues(alpha: 0.78),
              child: SafeArea(
                child: Center(
                  child: Padding(
                    padding: AppSpacing.pagePadding,
                    child: KomPanelCard(
                      elevated: true,
                      borderColor: AppColors.statusDanger,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            isArabic
                                ? 'تعذر تحميل مباني المدينة'
                                : 'Failed to Load City Buildings',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            hqState.errorMessage!,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          KomPrimaryButton(
                            label: isArabic ? 'إعادة المحاولة' : 'Retry',
                            icon: LucideIcons.refreshCw,
                            isExpanded: true,
                            onPressed: () {
                              final String? userId = effectiveProfile?.id;
                              if (userId != null) {
                                ref
                                    .read(hqControllerProvider.notifier)
                                    .initializeCity(
                                      userId: userId,
                                      fallbackProfile: effectiveProfile,
                                    );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmpireObjectivesSheet extends ConsumerWidget {
  const _EmpireObjectivesSheet({
    required this.isArabic,
    required this.onOpenBuilding,
    required this.onOpenProjects,
    required this.onOpenGear,
    required this.onOpenCombat,
    required this.onOpenAlliance,
    required this.onOpenWorldMap,
  });

  final bool isArabic;
  final ValueChanged<String> onOpenBuilding;
  final VoidCallback onOpenProjects;
  final VoidCallback onOpenGear;
  final VoidCallback onOpenCombat;
  final VoidCallback onOpenAlliance;
  final VoidCallback onOpenWorldMap;

  static Future<void> show(
    BuildContext context, {
    required bool isArabic,
    required ValueChanged<String> onOpenBuilding,
    required VoidCallback onOpenProjects,
    required VoidCallback onOpenGear,
    required VoidCallback onOpenCombat,
    required VoidCallback onOpenAlliance,
    required VoidCallback onOpenWorldMap,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => _EmpireObjectivesSheet(
        isArabic: isArabic,
        onOpenBuilding: onOpenBuilding,
        onOpenProjects: onOpenProjects,
        onOpenGear: onOpenGear,
        onOpenCombat: onOpenCombat,
        onOpenAlliance: onOpenAlliance,
        onOpenWorldMap: onOpenWorldMap,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HqState hqState = ref.watch(hqControllerProvider);
    final GearState gearState = ref.watch(gearControllerProvider);
    final CombatState combatState = ref.watch(combatControllerProvider);
    final TextTheme textTheme = Theme.of(context).textTheme;

    final int hqLevel = hqState.parentHqLevel;
    final int totalLevels = hqState.buildings.fold<int>(
      0,
      (int sum, PlayerBuilding b) => sum + b.level,
    );
    final int equippedGear =
        gearState.items.where((ExecutiveGearItem g) => g.isEquipped).length;
    final GearBonusSummary bonuses = gearState.activeBonuses;
    final int readyUnits = combatState.totalReadyUnits;
    final int trainingUnits = combatState.totalTrainingUnits;
    final int wallLevel = combatState.defense?.wallLevel ?? 1;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.scrollText,
                    color: AppColors.goldBright,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'أهداف النمو والعمليات'
                          : 'Empire Growth Objectives',
                      style: textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: isArabic ? 'إغلاق' : 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    _ObjectiveRowCard(
                      icon: LucideIcons.crown,
                      accentColor: AppColors.goldBright,
                      title: isArabic
                          ? 'الشركة الأم (المستوى $hqLevel / ${BuildingCatalog.maxBuildingLevel})'
                          : 'Parent HQ (Lv $hqLevel / ${BuildingCatalog.maxBuildingLevel})',
                      subtitle: isArabic
                          ? 'طوّر الشركة الأم لرفع سقف المشاريع وفتح فئات القوات الأعلى.'
                          : 'Upgrade Parent HQ to unlock higher project levels and unit tiers.',
                      actionLabel: isArabic ? 'ترقية' : 'Upgrade',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenBuilding('parent_hq');
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _ObjectiveRowCard(
                      icon: LucideIcons.briefcase,
                      accentColor: AppColors.goldPrimary,
                      title: isArabic
                          ? 'تطوير المشاريع (إجمالي المستويات: $totalLevels)'
                          : 'Corporate Projects (Total Levels: $totalLevels)',
                      subtitle: isArabic
                          ? 'استثمر السيولة في الكشك وعربة القهوة والمزرعة والمشاريع العليا.'
                          : 'Level up starter and industrial buildings across your district.',
                      actionLabel: isArabic ? 'عرض' : 'Open',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenProjects();
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _ObjectiveRowCard(
                      icon: LucideIcons.wrench,
                      accentColor: AppColors.neonTechAccent,
                      title: isArabic
                          ? 'العتاد التنفيذي ($equippedGear / 6 مجهز)'
                          : 'Executive Gear ($equippedGear / 6 Equipped)',
                      subtitle: isArabic
                          ? 'تسريع البناء +${GearBonusSummary.formatPercentFromBps(bonuses.buildSpeedBonusBps)} | خصم التكلفة -${GearBonusSummary.formatPercentFromBps(bonuses.costReductionBps)}'
                          : 'Build Speed +${GearBonusSummary.formatPercentFromBps(bonuses.buildSpeedBonusBps)} | Cost -${GearBonusSummary.formatPercentFromBps(bonuses.costReductionBps)}',
                      actionLabel: isArabic ? 'تجهيز' : 'Gear',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenGear();
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _ObjectiveRowCard(
                      icon: LucideIcons.swords,
                      accentColor: AppColors.statusSuccess,
                      title: isArabic
                          ? 'القوات والدفاع (جاهز: ${NumberFormatter.full(readyUnits)} | سور Lv.$wallLevel)'
                          : 'Forces & Wall (Ready: ${NumberFormatter.full(readyUnits)} | Wall Lv.$wallLevel)',
                      subtitle: trainingUnits > 0
                          ? (isArabic
                              ? 'قيد التدريب حالياً: ${NumberFormatter.full(trainingUnits)} وحدة.'
                              : 'Currently training: ${NumberFormatter.full(trainingUnits)} units.')
                          : (isArabic
                              ? 'درّب المشاة والقناصة وآلات الحرب وفرق الشحن وجهّز المتاريس والمضادات.'
                              : 'Train Infantry, Snipers, War Machines, and Cargo squads plus traps.'),
                      actionLabel: isArabic ? 'القوات' : 'Forces',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenCombat();
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _ObjectiveRowCard(
                      icon: LucideIcons.shieldCheck,
                      accentColor: AppColors.goldBright,
                      title: isArabic
                          ? 'التحالف والمشاريع السيادية (5)'
                          : 'Alliance & Sovereign Projects (5)',
                      subtitle: isArabic
                          ? 'أسّس تحالفاً أو انضم لشركاء لتمويل المشاريع السيادية وتحصيل السبائك.'
                          : 'Found or join an alliance to fund the 5 Sovereign Projects.',
                      actionLabel: isArabic ? 'التحالف' : 'Alliance',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenAlliance();
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _ObjectiveRowCard(
                      icon: LucideIcons.globe,
                      accentColor: AppColors.statusInfo,
                      title: isArabic
                          ? 'التوسع على خريطة العالم'
                          : 'World Map Operations',
                      subtitle: isArabic
                          ? 'أرسل فرق الشحن للمناجم وتابع المنافسين والعاصمة الملكية.'
                          : 'Dispatch Cargo marches to mines and contest the Royal Capital.',
                      actionLabel: isArabic ? 'الخريطة' : 'Map',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenWorldMap();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ObjectiveRowCard extends StatelessWidget {
  const _ObjectiveRowCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return KomPanelCard(
      padding: AppSpacing.compactPadding,
      startAccentColor: accentColor,
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: AppRadii.cardRadius,
              border: Border.all(color: accentColor.withValues(alpha: 0.65)),
            ),
            child: Icon(icon, color: accentColor, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTypography.tabular(
                    textTheme.titleSmall!.copyWith(color: AppColors.textPrimary),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          KomSecondaryButton(
            label: actionLabel,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}

class _CityCoinBurstOverlay extends StatefulWidget {
  const _CityCoinBurstOverlay({required this.burstNonce});

  final int burstNonce;

  @override
  State<_CityCoinBurstOverlay> createState() => _CityCoinBurstOverlayState();
}

class _CityCoinBurstOverlayState extends State<_CityCoinBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant _CityCoinBurstOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.burstNonce != widget.burstNonce) {
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (BuildContext _, Widget? _) {
          if (_ctrl.value >= 1.0) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            painter: _CoinBurstPainter(progress: _ctrl.value),
          );
        },
      ),
    );
  }
}

class _CoinBurstPainter extends CustomPainter {
  const _CoinBurstPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset startCenter = Offset(size.width * 0.5, size.height * 0.52);
    final Offset targetHud = Offset(size.width * 0.5, 42.0);
    for (int i = 0; i < 12; i++) {
      final double delay = (i * 0.032).clamp(0.0, 0.35);
      final double localT = ((progress - delay) / (1.0 - delay)).clamp(0.0, 1.0);
      if (localT <= 0.0) continue;
      final double eased = Curves.easeInOutCubic.transform(localT);
      final double angle = (i / 12.0) * math.pi * 2.0;
      final Offset burstSpread = Offset(
        math.cos(angle) * (64.0 * math.sin(localT * math.pi)),
        math.sin(angle) * (42.0 * math.sin(localT * math.pi)),
      );
      final Offset pos =
          (Offset.lerp(startCenter, targetHud, eased) ?? startCenter) +
              burstSpread;
      final double alpha = (1.0 - math.pow(localT, 3)).clamp(0.0, 1.0).toDouble();
      final double r = 6.5 * (1.0 - eased * 0.35);
      canvas.drawCircle(
        pos,
        r + 2.5,
        Paint()..color = AppColors.goldBright.withValues(alpha: alpha * 0.35),
      );
      canvas.drawCircle(
        pos,
        r,
        Paint()..color = AppColors.goldBright.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        pos,
        r * 0.45,
        Paint()..color = const Color(0xFFFFFBEB).withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CoinBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
