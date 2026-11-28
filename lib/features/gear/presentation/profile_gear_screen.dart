import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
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
        ref.read(gearControllerProvider.notifier).initializeGear(
              userId: profile.id,
              fallbackProfile: profile,
            );
      }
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
    final PlayerProfile? fallbackProfile =
        hqState.profile ?? ref.watch(bootControllerProvider).playerProfile;
    final PlayerProfile? profile = gearState.profile ?? fallbackProfile;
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

    final List<({String labelAr, String labelEn, IconData icon})> tabs =
        <({String labelAr, String labelEn, IconData icon})>[
      (
        labelAr: 'العتاد والكريستال',
        labelEn: 'Gear & Crystals',
        icon: LucideIcons.shield,
      ),
      (
        labelAr: 'الأوسمة',
        labelEn: 'Medals',
        icon: LucideIcons.award,
      ),
      (
        labelAr: 'المظهر والإعدادات',
        labelEn: 'Look & Settings',
        icon: LucideIcons.settings,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isArabic ? 'ملف القائد والعتاد' : 'Commander Profile',
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('profile_rankings_appbar_button'),
            tooltip: isArabic ? 'تصنيفات السيرفر' : 'Server Rankings',
            onPressed: openRankingsScreen,
            icon: const Icon(
              LucideIcons.trophy,
              size: 20,
              color: AppColors.goldBright,
            ),
          ),
          IconButton(
            tooltip: isArabic ? 'تحديث' : 'Refresh',
            onPressed: () => _retryGear(profile),
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          top: false,
          child: KomResponsiveBody(
            child: Column(
              children: <Widget>[
                if (gearState.isOffline) const KomOfflineBanner(),
                if (gearState.errorMessage != null ||
                    gearState.feedbackMessage != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.md,
                      0,
                    ),
                    child: KomPanelCard(
                      padding: AppSpacing.compactPadding,
                      borderColor: gearState.errorMessage != null
                          ? AppColors.statusDanger
                          : AppColors.statusSuccess,
                      startAccentColor: gearState.errorMessage != null
                          ? AppColors.statusDanger
                          : AppColors.statusSuccess,
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              gearState.errorMessage ?? gearState.feedbackMessage!,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                          if (gearState.errorMessage != null) ...<Widget>[
                            const SizedBox(width: AppSpacing.xs),
                            KomSecondaryButton(
                              key: const Key('gear_retry_button'),
                              label: isArabic ? 'إعادة المحاولة' : 'Retry',
                              onPressed: () => _retryGear(profile),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: gearState.isLoading && gearState.items.isEmpty
                      ? const Padding(
                          padding: AppSpacing.pagePadding,
                          child: Column(
                            children: <Widget>[
                              KomSkeletonCard(),
                              SizedBox(height: AppSpacing.md),
                              KomSkeletonCard(),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            12,
                            10,
                            12,
                            24,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              if (profile != null) ...<Widget>[
                                _RoyalProfileHeaderCard(
                                  profile: profile,
                                  hqLevel: effectiveHqLevel,
                                  allianceTag: allianceTag,
                                  isArabic: isArabic,
                                  onEditNameTap: openEditNameDialog,
                                  onCustomizeTap: openCustomizeSheet,
                                  onPowerTap: openCommanderPower,
                                  onRankingsTap: openRankingsScreen,
                                ),
                                const SizedBox(height: 10),
                                // 3 Clean Conquerors Profile Tabs
                                Container(
                                  padding: const EdgeInsetsDirectional.all(4),
                                  decoration: BoxDecoration(
                                    color: AppColors.hudPanelDark,
                                    borderRadius: AppRadii.cardRadius,
                                    border: Border.all(
                                      color: AppColors.borderGoldDark
                                          .withValues(alpha: 0.65),
                                    ),
                                  ),
                                  child: Row(
                                    children: List<Widget>.generate(
                                      tabs.length,
                                      (int i) {
                                        final bool selected = _activeTab == i;
                                        return Expanded(
                                          child: Material(
                                            color: Colors.transparent,
                                            child: InkWell(
                                              key: Key('profile_section_tab_$i'),
                                              onTap: () =>
                                                  setState(() => _activeTab = i),
                                              borderRadius: AppRadii.chipRadius,
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 160,
                                                ),
                                                padding:
                                                    const EdgeInsetsDirectional
                                                        .symmetric(
                                                  vertical: 8,
                                                  horizontal: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  gradient: selected
                                                      ? const LinearGradient(
                                                          colors: <Color>[
                                                            Color(0xFF423620),
                                                            Color(0xFF282012),
                                                          ],
                                                        )
                                                      : null,
                                                  borderRadius:
                                                      AppRadii.chipRadius,
                                                  border: Border.all(
                                                    color: selected
                                                        ? AppColors.goldBright
                                                        : Colors.transparent,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: <Widget>[
                                                    Icon(
                                                      tabs[i].icon,
                                                      size: 14,
                                                      color: selected
                                                          ? AppColors.goldBright
                                                          : AppColors
                                                              .textSecondary,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Flexible(
                                                      child: Text(
                                                        isArabic
                                                            ? tabs[i].labelAr
                                                            : tabs[i].labelEn,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                              fontSize: 10.5,
                                                              color: selected
                                                                  ? AppColors
                                                                      .goldBright
                                                                  : AppColors
                                                                      .textSecondary,
                                                              fontWeight:
                                                                  selected
                                                                      ? FontWeight
                                                                          .w800
                                                                      : FontWeight
                                                                          .w600,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if (_activeTab == 0)
                                  CommanderChamberShowcase(
                                    profile: profile,
                                    hqLevel: effectiveHqLevel,
                                    items: gearState.items,
                                    bonuses: gearState.activeBonuses,
                                    activeLoadout: gearState.activeLoadout,
                                    isMutating: gearState.isMutating,
                                    allianceTag: allianceTag,
                                    isArabic: isArabic,
                                    showIdentityHeader: false,
                                    onCustomizeTap: openCustomizeSheet,
                                    onEditNameTap: openEditNameDialog,
                                    onSwitchLoadout: (GearLoadout loadout) {
                                      unawaited(
                                        ref
                                            .read(
                                              gearControllerProvider.notifier,
                                            )
                                            .switchLoadout(loadout),
                                      );
                                    },
                                    onOpenCrystalForge: () {
                                      ref
                                          .read(gearControllerProvider.notifier)
                                          .clearMessages();
                                      unawaited(
                                        CrystalForgeSheet.show(context),
                                      );
                                    },
                                    onSlotTap: (ExecutiveGearItem item) {
                                      ref
                                          .read(gearControllerProvider.notifier)
                                          .clearMessages();
                                      GearDetailSheet.show(
                                        context,
                                        slot: item.slot,
                                      );
                                    },
                                  )
                                else if (_activeTab == 1)
                                  ProfileMedalsView(
                                    profile: profile,
                                    hqLevel: effectiveHqLevel,
                                    buildings: hqState.buildings,
                                    gearItems: gearState.items,
                                    isArabic: isArabic,
                                  )
                                else
                                  ProfileLookAndSettingsView(
                                    profile: profile,
                                    isArabic: isArabic,
                                    onCustomizeTap: openCustomizeSheet,
                                    onOpenCityDetailsTap: openCommanderPower,
                                  ),
                              ],
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoyalProfileHeaderCard extends StatelessWidget {
  const _RoyalProfileHeaderCard({
    required this.profile,
    required this.hqLevel,
    required this.allianceTag,
    required this.isArabic,
    required this.onEditNameTap,
    required this.onCustomizeTap,
    required this.onPowerTap,
    required this.onRankingsTap,
  });

  final PlayerProfile profile;
  final int hqLevel;
  final String? allianceTag;
  final bool isArabic;
  final VoidCallback onEditNameTap;
  final VoidCallback onCustomizeTap;
  final VoidCallback onPowerTap;
  final VoidCallback onRankingsTap;

  Future<void> _copyCode(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: profile.accountCode));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تم نسخ رقم الحساب: ${profile.accountCode}'
                : 'Copied account code: ${profile.accountCode}',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ProfileAvatarOption avatar = GearCatalog.avatarById(profile.avatarId);
    final ProfileTitleOption title = GearCatalog.titleByKey(profile.titleKey);
    final ProfileFrameOption frame = GearCatalog.frameByKey(profile.frameKey);
    final int vipTier = profile.vipLevel.clamp(1, 15);

    return Container(
      padding: const EdgeInsetsDirectional.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            frame.borderColor.withValues(alpha: 0.16),
            const Color(0xFF141D2F),
            const Color(0xFF0A101D),
          ],
        ),
        borderRadius: AppRadii.cardLargeRadius,
        border: Border.all(
          color: frame.borderColor.withValues(alpha: 0.72),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              // Framed Portrait Thumbnail
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(color: frame.borderColor, width: 2),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: frame.glowColor.withValues(alpha: 0.28),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      color: AppColors.hudPanelElevated,
                    ),
                    child: Image.asset(
                      avatar.assetPath ?? GameAssets.hudExecAvatar,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.medium,
                      errorBuilder:
                          (BuildContext _, Object _, StackTrace? _) => Icon(
                        avatar.icon,
                        size: 32,
                        color: avatar.accentColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          key: const Key('edit_player_name_button'),
                          onTap: onEditNameTap,
                          borderRadius: AppRadii.chipRadius,
                          child: const Padding(
                            padding: EdgeInsetsDirectional.all(4),
                            child: Icon(
                              LucideIcons.pencil,
                              size: 14,
                              color: AppColors.goldBright,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      isArabic ? title.labelAr : title.labelEn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        _HeaderPill(
                          label: 'VIP $vipTier',
                          color: const Color(0xFFF59E0B),
                          filled: true,
                        ),
                        _HeaderPill(
                          label: isArabic ? 'مقر $hqLevel' : 'HQ $hqLevel',
                          color: AppColors.neonTechAccent,
                        ),
                        if (allianceTag != null && allianceTag!.isNotEmpty)
                          _HeaderPill(
                            label: '[$allianceTag]',
                            color: AppColors.statusInfo,
                          ),
                        InkWell(
                          onTap: () => _copyCode(context),
                          borderRadius: AppRadii.chipRadius,
                          child: Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.bgNightSky,
                              borderRadius: AppRadii.chipRadius,
                              border: Border.all(
                                color: Colors.white12,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  profile.accountCode,
                                  style: AppTypography.tabular(
                                    textTheme.labelSmall!.copyWith(
                                      color: AppColors.textSecondary,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                const Icon(
                                  LucideIcons.copy,
                                  size: 11,
                                  color: AppColors.goldPrimary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Action Strip: Power Details | Rankings | Customize
          Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: _HeaderActionChip(
                  key: const Key('profile_open_power_button'),
                  icon: LucideIcons.swords,
                  label: isArabic ? 'القوة:' : 'Power:',
                  valueText: NumberFormatter.full(profile.powerScore),
                  color: const Color(0xFF38BDF8),
                  onTap: onPowerTap,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: _HeaderActionChip(
                  key: const Key('profile_open_rankings_button'),
                  icon: LucideIcons.trophy,
                  label: isArabic ? 'التصنيف' : 'Rankings',
                  color: AppColors.goldBright,
                  onTap: onRankingsTap,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: _HeaderActionChip(
                  key: const Key('customize_profile_button'),
                  icon: LucideIcons.sparkles,
                  label: isArabic ? 'تخصيص' : 'Customize',
                  color: const Color(0xFFA855F7),
                  onTap: onCustomizeTap,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    required this.label,
    required this.color,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: AppTypography.tabular(
          Theme.of(context).textTheme.labelSmall!.copyWith(
                color: filled ? AppColors.bgNightSky : color,
                fontWeight: FontWeight.w800,
                fontSize: 10,
              ),
        ),
      ),
    );
  }
}

class _HeaderActionChip extends StatelessWidget {
  const _HeaderActionChip({
    required this.icon,
    required this.label,
    this.valueText,
    required this.color,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? valueText;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: AppRadii.chipRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 8,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.chipRadius,
            border: Border.all(color: color.withValues(alpha: 0.55)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              if (valueText != null) ...<Widget>[
                Text(
                  label,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    valueText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.labelSmall!.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w900,
                            fontSize: 10.5,
                          ),
                    ),
                  ),
                ),
              ] else
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 10.5,
                        ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
