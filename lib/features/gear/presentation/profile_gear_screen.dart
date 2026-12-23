import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/widgets/commander_chamber_showcase.dart';
import 'package:kom/features/gear/presentation/widgets/crystal_forge_sheet.dart';
import 'package:kom/features/gear/presentation/widgets/gear_detail_sheet.dart';
import 'package:kom/features/gear/presentation/widgets/player_name_dialog.dart';
import 'package:kom/features/gear/presentation/widgets/profile_customization_sheet.dart';
import 'package:kom/features/gear/presentation/widgets/profile_imperial_sections.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/rankings/presentation/server_rankings_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileGearScreen extends ConsumerStatefulWidget {
  const ProfileGearScreen({super.key});

  @override
  ConsumerState<ProfileGearScreen> createState() => _ProfileGearScreenState();
}

class _ProfileGearScreenState extends ConsumerState<ProfileGearScreen> {
  int _activeTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final GearState current = ref.read(gearControllerProvider);
      final PlayerProfile? profile = current.profile ??
          ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;

      if (profile != null && current.items.isEmpty && !current.isLoading) {
        unawaited(
          ref.read(gearControllerProvider.notifier).initializeGear(
                userId: profile.id,
                fallbackProfile: profile,
              ),
        );
      } else if (!current.isLoading) {
        unawaited(ref.read(gearControllerProvider.notifier).refreshGear());
      }
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
    });
  }

  void _retryGear(PlayerProfile? profile) {
    final GearState current = ref.read(gearControllerProvider);
    final GearController notifier = ref.read(gearControllerProvider.notifier);
    if (current.items.isEmpty && profile != null) {
      unawaited(
        notifier.initializeGear(
          userId: profile.id,
          fallbackProfile: profile,
        ),
      );
      return;
    }
    unawaited(notifier.refreshGear());
  }

  @override
  Widget build(BuildContext context) {
    final GearState gearState = ref.watch(gearControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    final AllianceState allianceState = ref.watch(allianceControllerProvider);
    final PlayerProfile? profile = hqState.profile ??
        gearState.profile ??
        ref.watch(bootControllerProvider).playerProfile;
    final int effectiveHqLevel = math.max(
      profile?.hqLevel ?? 1,
      hqState.parentHqLevel,
    );
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String? allianceTag = allianceState.myAlliance?.tag;

    void openCustomizeSheet() {
      if (profile == null) {
        return;
      }
      ProfileCustomizationSheet.show(
        context,
        profile: profile,
        hqLevelOverride: effectiveHqLevel,
      );
    }

    void openEditNameDialog() {
      if (profile == null) {
        return;
      }
      unawaited(
        PlayerNameDialog.show(
          context,
          profile: profile,
          isMandatoryOnboarding: false,
        ),
      );
    }

    void openRankingsScreen() {
      final GoRouter? router = GoRouter.maybeOf(context);
      if (router != null) {
        unawaited(router.push('/rankings'));
        return;
      }
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext _) => const ServerRankingsScreen(),
          ),
        ),
      );
    }

    void openCommanderPower() {
      GoRouter.maybeOf(context)?.push('/commander-power');
    }

    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (gearState.isLoading && gearState.items.isEmpty)
              const Padding(
                padding: AppSpacing.pagePadding,
                child: Column(
                  children: <Widget>[
                    KomLoadingCrest(),
                  ],
                ),
              )
            else if (profile != null)
              CommanderChamberShowcase(
                profile: profile,
                hqLevel: effectiveHqLevel,
                items: gearState.items,
                bonuses: gearState.activeBonuses,
                activeLoadout: gearState.activeLoadout,
                isMutating: gearState.isMutating,
                allianceTag: allianceTag,
                isArabic: isArabic,
                showIdentityHeader: true,
                fillViewport: true,
                onBackTap: () => Navigator.of(context).maybePop(),
                onCustomizeTap: openCustomizeSheet,
                onEditNameTap: openEditNameDialog,
                onPowerTap: openCommanderPower,
                onRankingsTap: openRankingsScreen,
                onMedalsTap: () => setState(() => _activeTab = 1),
                onSettingsTap: () => setState(() => _activeTab = 2),
                onSwitchLoadout: (GearLoadout loadout) {
                  unawaited(
                    ref
                        .read(gearControllerProvider.notifier)
                        .switchLoadout(loadout),
                  );
                },
                onOpenCrystalForge: () {
                  ref.read(gearControllerProvider.notifier).clearMessages();
                  unawaited(CrystalForgeSheet.show(context));
                },
                onSlotTap: (ExecutiveGearItem item) {
                  ref.read(gearControllerProvider.notifier).clearMessages();
                  GearDetailSheet.show(context, slot: item.slot);
                },
              ),

            // Overlay Drawer for Medals (tab 1) or Settings (tab 2) — sits below top medallions
            if (profile != null && _activeTab != 0)
              Positioned(
                top: 96,
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: const Color(0xF5080E1A),
                  child: Column(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          14,
                          10,
                          8,
                          6,
                        ),
                        child: Row(
                          children: <Widget>[
                            Text(
                              _activeTab == 1
                                  ? (isArabic ? 'الأوسمة' : 'Medals')
                                  : (isArabic
                                      ? 'المظهر والإعدادات'
                                      : 'Appearance & Settings'),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w900,
                                  ),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: () => setState(() => _activeTab = 0),
                              icon: const Icon(
                                LucideIcons.x,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: Color(0xFF284060)),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(12),
                          child: _activeTab == 1
                              ? ProfileMedalsView(
                                  profile: profile,
                                  hqLevel: effectiveHqLevel,
                                  buildings: hqState.buildings,
                                  gearItems: gearState.items,
                                  isArabic: isArabic,
                                )
                              : ProfileLookAndSettingsView(
                                  profile: profile,
                                  isArabic: isArabic,
                                  onCustomizeTap: openCustomizeSheet,
                                  onOpenCityDetailsTap: openCommanderPower,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            if (gearState.isOffline)
              const Positioned(
                top: 4,
                left: 8,
                right: 8,
                child: KomOfflineBanner(),
              ),
            if (gearState.errorMessage != null)
              Positioned(
                top: 46,
                left: 12,
                right: 12,
                child: KomPanelCard(
                  padding: AppSpacing.compactPadding,
                  borderColor: AppColors.statusDanger,
                  startAccentColor: AppColors.statusDanger,
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          gearState.errorMessage!,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      KomSecondaryButton(
                        key: const Key('gear_retry_button'),
                        label: isArabic ? 'إعادة المحاولة' : 'Retry',
                        onPressed: () => _retryGear(profile),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
