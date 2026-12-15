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
                            8,
                            4,
                            8,
                            16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              if (profile != null) ...<Widget>[
                                if (_activeTab == 0) ...<Widget>[
                                  // Option B Top Tactical Commander Identity Banner
                                  _TacticalOptionBHeaderCard(
                                    profile: profile,
                                    hqLevel: effectiveHqLevel,
                                    allianceTag: allianceTag,
                                    isArabic: isArabic,
                                    onEditNameTap: openEditNameDialog,
                                    onCustomizeTap: openCustomizeSheet,
                                  ),
                                  const SizedBox(height: 8),
                                  // Option B Center Chamber: Commander flanked by glowing Gear Slots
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
                                  ),
                                  const SizedBox(height: 8),
                                  // Option B Lower Combat Power & Dossier Stats Card
                                  _ConquerorsCompactIdentityStrip(
                                    profile: profile,
                                    hqLevel: effectiveHqLevel,
                                    allianceTag: allianceTag,
                                    isArabic: isArabic,
                                    onEditNameTap: openEditNameDialog,
                                    onPowerTap: openCommanderPower,
                                  ),
                                  const SizedBox(height: 10),
                                  _FeaturedMedalsShowcaseRow(
                                    profile: profile,
                                    hqLevel: effectiveHqLevel,
                                    isArabic: isArabic,
                                    onTap: () => setState(() => _activeTab = 1),
                                  ),
                                ] else if (_activeTab == 1)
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
                if (profile != null)
                  _ConquerorsProfileBottomBar(
                    activeTab: _activeTab,
                    isArabic: isArabic,
                    onSelectTab: (int tab) => setState(() => _activeTab = tab),
                    onCustomizeTap: openCustomizeSheet,
                    onRankingsTap: openRankingsScreen,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConquerorsCompactIdentityStrip extends StatelessWidget {
  const _ConquerorsCompactIdentityStrip({
    required this.profile,
    required this.hqLevel,
    required this.isArabic,
    required this.onEditNameTap,
    required this.onPowerTap,
    this.allianceTag,
  });

  final PlayerProfile profile;
  final int hqLevel;
  final String? allianceTag;
  final bool isArabic;
  final VoidCallback onEditNameTap;
  final VoidCallback onPowerTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int vipTier = profile.vipLevel.clamp(1, 15);
    final ProfileTitleOption title = GearCatalog.titleByKey(profile.titleKey);
    final String displayName = allianceTag != null && allianceTag!.isNotEmpty
        ? '[$allianceTag] ${profile.displayName}'
        : profile.displayName;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF131D2E), Color(0xFF0A101B)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.neonTechAccent.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: InkWell(
                  key: const Key('edit_player_name_button'),
                  onTap: onEditNameTap,
                  borderRadius: AppRadii.chipRadius,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        LucideIcons.pencil,
                        size: 12,
                        color: AppColors.goldBright,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          isArabic ? title.labelAr : title.labelEn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 7,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.goldPrimary.withValues(alpha: 0.2),
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(color: AppColors.goldPrimary),
                ),
                child: Text(
                  'VIP $vipTier',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w900,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: InkWell(
                  key: const Key('profile_open_power_button'),
                  onTap: onPowerTap,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        LucideIcons.swords,
                        size: 14,
                        color: AppColors.goldBright,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isArabic ? 'القوة:' : 'Power:',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 10.5,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          NumberFormatter.full(profile.powerScore),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.tabular(
                            textTheme.labelMedium!.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: InkWell(
                  key: const Key('profile_copy_account_code_button'),
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: profile.accountCode),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            isArabic
                                ? 'تم نسخ رقم الحساب: ${profile.accountCode}'
                                : 'Copied: ${profile.accountCode}',
                          ),
                        ),
                      );
                  },
                  child: Text(
                    '${profile.accountCode} · ${isArabic ? 'مقر $hqLevel' : 'HQ $hqLevel'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.tabular(
                      textTheme.labelSmall!.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeaturedMedalsShowcaseRow extends StatelessWidget {
  const _FeaturedMedalsShowcaseRow({
    required this.profile,
    required this.hqLevel,
    required this.isArabic,
    required this.onTap,
  });

  final PlayerProfile profile;
  final int hqLevel;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final List<({String label, IconData icon, Color color, bool unlocked})>
        medals = <({String label, IconData icon, Color color, bool unlocked})>[
      (
        label: isArabic ? 'وسام السيادة' : 'Sovereignty',
        icon: LucideIcons.crown,
        color: AppColors.goldBright,
        unlocked: hqLevel >= 10,
      ),
      (
        label: isArabic ? 'وسام الفتح' : 'Conquest',
        icon: LucideIcons.swords,
        color: AppColors.statusDanger,
        unlocked: profile.maxRebelLevelDefeated >= 5,
      ),
      (
        label: isArabic ? 'وسام النخبة' : 'Elite VIP',
        icon: LucideIcons.award,
        color: AppColors.neonTechAccent,
        unlocked: profile.vipLevel >= 5,
      ),
    ];

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.cardRadius,
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
        decoration: BoxDecoration(
          gradient: const RadialGradient(
            center: Alignment.center,
            radius: 0.9,
            colors: <Color>[
              Color(0xFF231D13),
              Color(0xFF12100C),
            ],
          ),
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: AppColors.borderGoldDark.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: medals.map((m) {
            return Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          (m.unlocked ? m.color : AppColors.textSecondary)
                              .withValues(alpha: 0.28),
                          const Color(0xFF0E0C09),
                        ],
                      ),
                      border: Border.all(
                        color: m.unlocked
                            ? m.color
                            : AppColors.borderGoldDark.withValues(alpha: 0.4),
                        width: m.unlocked ? 1.8 : 1.0,
                      ),
                    ),
                    child: Icon(
                      m.icon,
                      size: 28,
                      color: m.unlocked
                          ? m.color
                          : AppColors.textSecondary.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    m.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: m.unlocked
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _ConquerorsProfileBottomBar extends StatelessWidget {
  const _ConquerorsProfileBottomBar({
    required this.activeTab,
    required this.isArabic,
    required this.onSelectTab,
    required this.onCustomizeTap,
    required this.onRankingsTap,
  });

  final int activeTab;
  final bool isArabic;
  final void Function(int) onSelectTab;
  final VoidCallback onCustomizeTap;
  final VoidCallback onRankingsTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 8, 8),
      decoration: const BoxDecoration(
        color: Color(0xFF14110B),
        border: Border(
          top: BorderSide(color: AppColors.borderGoldDark, width: 1),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _BottomBarAction(
              key: const Key('profile_section_tab_0'),
              icon: LucideIcons.shield,
              label: isArabic ? 'العتاد' : 'Gear',
              selected: activeTab == 0,
              onTap: () => onSelectTab(0),
            ),
          ),
          Expanded(
            child: _BottomBarAction(
              key: const Key('profile_section_tab_1'),
              icon: LucideIcons.award,
              label: isArabic ? 'الأوسمة' : 'Medals',
              selected: activeTab == 1,
              onTap: () => onSelectTab(1),
            ),
          ),
          Expanded(
            child: _BottomBarAction(
              key: const Key('customize_profile_button'),
              icon: LucideIcons.sparkles,
              label: isArabic ? 'التخصيص' : 'Customize',
              selected: false,
              onTap: onCustomizeTap,
            ),
          ),
          Expanded(
            child: _BottomBarAction(
              key: const Key('profile_open_rankings_button'),
              icon: LucideIcons.trophy,
              label: isArabic ? 'الترتيب' : 'Rankings',
              selected: false,
              onTap: onRankingsTap,
            ),
          ),
          Expanded(
            child: _BottomBarAction(
              key: const Key('profile_section_tab_2'),
              icon: LucideIcons.settings,
              label: isArabic ? 'الإعدادات' : 'Settings',
              selected: activeTab == 2,
              onTap: () => onSelectTab(2),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBarAction extends StatelessWidget {
  const _BottomBarAction({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = selected ? AppColors.goldBright : AppColors.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.chipRadius,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Option B Top Tactical Commander Identity Banner (Avatar + Lv + Name + VIP Crest).
class _TacticalOptionBHeaderCard extends StatelessWidget {
  const _TacticalOptionBHeaderCard({
    required this.profile,
    required this.hqLevel,
    required this.isArabic,
    required this.onEditNameTap,
    required this.onCustomizeTap,
    this.allianceTag,
  });

  final PlayerProfile profile;
  final int hqLevel;
  final String? allianceTag;
  final bool isArabic;
  final VoidCallback onEditNameTap;
  final VoidCallback onCustomizeTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ProfileAvatarOption avatar = GearCatalog.avatarById(profile.avatarId);
    final ProfileTitleOption title = GearCatalog.titleByKey(profile.titleKey);
    final ProfileFrameOption frame = GearCatalog.frameByKey(profile.frameKey);
    final int vipTier = profile.vipLevel.clamp(1, 15);

    return Container(
      key: const Key('profile_option_b_header'),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: <Color>[Color(0xFF172336), Color(0xFF0D1422)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.goldPrimary.withValues(alpha: 0.72),
          width: 1.4,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.neonTechAccent.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: onCustomizeTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: frame.borderColor, width: 2.0),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: frame.glowColor.withValues(alpha: 0.3),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      avatar.assetPath ?? GameAssets.hudExecAvatar,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                    ),
                  ),
                ),
                Positioned(
                  bottom: -6,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B111C),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.goldBright),
                      ),
                      child: Text(
                        'HQ $hqLevel',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: AppColors.goldBright,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                InkWell(
                  onTap: onEditNameTap,
                  child: Row(
                    children: <Widget>[
                      if (allianceTag != null && allianceTag!.isNotEmpty) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.neonTechAccent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: AppColors.neonTechAccent.withValues(alpha: 0.65),
                            ),
                          ),
                          child: Text(
                            '[$allianceTag]',
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                color: AppColors.neonTechAccent,
                                fontWeight: FontWeight.w900,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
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
                      const SizedBox(width: 5),
                      const Icon(
                        LucideIcons.pencil,
                        size: 13,
                        color: AppColors.goldBright,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: <Color>[
                            AppColors.goldPrimary,
                            AppColors.goldBright,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'VIP $vipTier',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: Colors.black,
                            fontWeight: FontWeight.w900,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isArabic ? title.labelAr : title.labelEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w700,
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
    );
  }
}
