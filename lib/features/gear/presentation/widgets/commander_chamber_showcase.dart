import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CommanderChamberShowcase extends StatelessWidget {
  const CommanderChamberShowcase({
    required this.profile,
    required this.hqLevel,
    required this.items,
    required this.bonuses,
    required this.isArabic,
    required this.onSlotTap,
    required this.onCustomizeTap,
    this.activeLoadout = GearLoadout.dev,
    this.onSwitchLoadout,
    this.onOpenCrystalForge,
    this.onEditNameTap,
    this.onPowerTap,
    this.onBackTap,
    this.onMedalsTap,
    this.onSettingsTap,
    this.onRankingsTap,
    this.allianceTag,
    this.serverNowUtc,
    this.isMutating = false,
    this.showIdentityHeader = true,
    this.fillViewport = false,
    super.key,
  });

  final PlayerProfile profile;
  final int hqLevel;
  final List<ExecutiveGearItem> items;
  final GearBonusSummary bonuses;
  final bool isArabic;
  final ValueChanged<ExecutiveGearItem> onSlotTap;
  final VoidCallback onCustomizeTap;
  final GearLoadout activeLoadout;
  final ValueChanged<GearLoadout>? onSwitchLoadout;
  final VoidCallback? onOpenCrystalForge;
  final VoidCallback? onEditNameTap;
  final VoidCallback? onPowerTap;
  final VoidCallback? onBackTap;
  final VoidCallback? onMedalsTap;
  final VoidCallback? onSettingsTap;
  final VoidCallback? onRankingsTap;
  final String? allianceTag;
  final DateTime? serverNowUtc;
  final bool isMutating;
  final bool showIdentityHeader;
  final bool fillViewport;

  Future<void> _copyAccountCode(BuildContext context) async {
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

  ExecutiveGearItem _resolveItem(GearSlotDefinition def) {
    for (final ExecutiveGearItem item in items) {
      if (item.slot == def.slot) {
        return item;
      }
    }
    return ExecutiveGearItem.fromDefinition(userId: profile.id, def: def);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ProfileAvatarOption avatar = GearCatalog.avatarById(profile.avatarId);
    final ProfileTitleOption title = GearCatalog.titleByKey(profile.titleKey);
    final ProfileFrameOption frame = GearCatalog.frameByKey(profile.frameKey);
    final int vipTier = profile.vipLevel.clamp(1, 15);
    final DateTime nowUtc = serverNowUtc ?? DateTime.now().toUtc();
    final int effStamina = profile.effectiveStaminaAt(nowUtc);
    final int xpTarget = profile.commanderLevel * 100;
    final double xpRatio = xpTarget > 0
        ? (profile.commanderXp / xpTarget).clamp(0.0, 1.0)
        : 1.0;
    final double staminaRatio = profile.staminaMax > 0
        ? (effStamina / profile.staminaMax).clamp(0.0, 1.0)
        : 1.0;

    final List<GearSlotDefinition> activeDefs =
        GearCatalog.slotsForLoadout(activeLoadout);
    final List<GearSlotDefinition> leftSlots = activeDefs.sublist(0, 4);
    final List<GearSlotDefinition> rightSlots = activeDefs.sublist(4, 8);
    const List<double> slotTops = <double>[0.155, 0.275, 0.395, 0.515];
    final List<({Key key, String label, GearLoadout target, bool active})>
        loadoutTabs =
        <({Key key, String label, GearLoadout target, bool active})>[
      (
        key: const Key('gear_loadout_gather_btn'),
        label: isArabic ? 'جمع' : 'Gather',
        target: GearLoadout.dev,
        active: false,
      ),
      (
        key: const Key('gear_loadout_research_btn'),
        label: isArabic ? 'أبحاث' : 'Research',
        target: GearLoadout.dev,
        active: false,
      ),
      (
        key: const Key('gear_loadout_dev_btn'),
        label: isArabic ? 'تطوير' : 'Dev',
        target: GearLoadout.dev,
        active: activeLoadout == GearLoadout.dev,
      ),
      (
        key: const Key('gear_loadout_war_btn'),
        label: isArabic ? 'حرب' : 'War',
        target: GearLoadout.war,
        active: activeLoadout == GearLoadout.war,
      ),
    ];

    Widget buildTemplateCanvas(double w, double h) {
      return SizedBox(
        width: w,
        height: h,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // 1. Rendered AAA Blank Profile & Gear Armory Template
            Positioned.fill(
              child: Image.asset(
                'assets/images/ui/profile_gear_template.jpg',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const ColoredBox(color: Color(0xFF0A101B)),
              ),
            ),

            // 2. Top Identity Bar (Commander Name, Tag, HQ Level, Account Code, Rename)
            Positioned(
              left: w * 0.03,
              top: h * 0.006,
              width: w * 0.77,
              height: h * 0.056,
              child: Row(
                children: <Widget>[
                  if (showIdentityHeader) ...<Widget>[
                    if (allianceTag != null &&
                        allianceTag!.isNotEmpty) ...<Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.statusInfo.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: AppColors.statusInfo.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          '[$allianceTag]',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.statusInfo,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        profile.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: const Color(0xFFF6E7C3),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (onEditNameTap != null) ...<Widget>[
                      const SizedBox(width: 4),
                      InkWell(
                        key: const Key('edit_player_name_button'),
                        onTap: onEditNameTap,
                        borderRadius: BorderRadius.circular(4),
                        child: const Padding(
                          padding: EdgeInsets.all(3),
                          child: Icon(
                            LucideIcons.pencil,
                            size: 13,
                            color: AppColors.goldBright,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => _copyAccountCode(context),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            profile.accountCode,
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                color: AppColors.textSecondary,
                                fontSize: 9.5,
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
                  ] else
                    Text(
                      activeLoadout.label(isArabic: isArabic),
                      style: textTheme.labelLarge?.copyWith(
                        color: const Color(0xFFF6E7C3),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                ],
              ),
            ),

            // 3. Top-Right Beveled Plate (Back Button in full-screen mode, or HQ Level)
            Positioned(
              left: w * 0.825,
              top: h * 0.008,
              width: w * 0.165,
              height: h * 0.052,
              child: onBackTap != null
                  ? Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onBackTap,
                        borderRadius: BorderRadius.circular(8),
                        child: const Center(
                          child: Icon(
                            LucideIcons.arrowRight,
                            color: Color(0xFFF6E7C3),
                            size: 20,
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isArabic ? 'مقر $hqLevel' : 'HQ $hqLevel',
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ),
            ),

            // 4. Top-Left VIP Ribbon Plate (mounted inside painted gold ribbon)
            Positioned(
              left: w * 0.032,
              top: h * 0.080,
              width: w * 0.285,
              height: h * 0.044,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Image.asset(
                        GameAssets.hudVip,
                        width: 14,
                        height: 14,
                        errorBuilder:
                            (BuildContext _, Object _, StackTrace? _) =>
                                const Icon(
                          LucideIcons.crown,
                          size: 12,
                          color: Color(0xFFFFF8E1),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'VIP $vipTier · ${isArabic ? 'مقر' : 'HQ'} $hqLevel',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: const Color(0xFFFFF8E1),
                            fontWeight: FontWeight.w900,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 4b. Top-Right Image Medallions (Medals, Rankings, Settings — real PNGs!)
            if (onMedalsTap != null ||
                onSettingsTap != null ||
                onRankingsTap != null)
              Positioned(
                right: w * 0.035,
                top: h * 0.076,
                height: h * 0.052,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (onMedalsTap != null)
                      _ArmoryCornerOrb(
                        buttonKey: const Key('profile_section_tab_1'),
                        assetPath: GameAssets.medalFounder,
                        tooltip: isArabic ? 'الأوسمة' : 'Medals',
                        onTap: onMedalsTap!,
                      ),
                    if (onRankingsTap != null) ...<Widget>[
                      const SizedBox(width: 6),
                      _ArmoryCornerOrb(
                        buttonKey: const Key('profile_rankings_appbar_button'),
                        assetPath: GameAssets.hudPower,
                        tooltip: isArabic ? 'التصنيفات' : 'Rankings',
                        onTap: onRankingsTap!,
                      ),
                    ],
                    if (onSettingsTap != null) ...<Widget>[
                      const SizedBox(width: 6),
                      _ArmoryCornerOrb(
                        buttonKey: const Key('profile_section_tab_2'),
                        assetPath: GameAssets.btnDetails,
                        tooltip: isArabic ? 'الإعدادات' : 'Settings',
                        onTap: onSettingsTap!,
                      ),
                    ],
                  ],
                ),
              ),

            // 5. Center Commander Standing on the 3D Armory Pedestal
            Positioned(
              left: w * 0.25,
              right: w * 0.25,
              top: h * 0.145,
              bottom: h * 0.375,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ShaderMask(
                  shaderCallback: (Rect bounds) => const RadialGradient(
                    center: Alignment(0, -0.05),
                    radius: 0.72,
                    colors: <Color>[
                      Colors.white,
                      Colors.white,
                      Color(0x99FFFFFF),
                      Colors.transparent,
                    ],
                    stops: <double>[0.0, 0.56, 0.78, 1.0],
                  ).createShader(bounds),
                  blendMode: BlendMode.dstIn,
                  child: Image.asset(
                    avatar.id == 'exec_gold'
                        ? GameAssets.hudCommanderPortrait
                        : (avatar.assetPath ?? GameAssets.hudExecAvatar),
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (
                      BuildContext _,
                      Object _,
                      StackTrace? _,
                    ) =>
                        Center(
                      child: Icon(
                        avatar.icon,
                        size: 72,
                        color: frame.borderColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 5b. Commander Title Badge & Slim XP/Stamina Gauges at Pedestal Base
            Positioned(
              left: w * 0.23,
              right: w * 0.23,
              top: h * 0.578,
              height: h * 0.072,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: (w * 0.54).clamp(160.0, 260.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC0A111D),
                          borderRadius: AppRadii.pillRadius,
                          border: Border.all(
                            color: AppColors.goldPrimary.withValues(alpha: 0.7),
                            width: 0.9,
                          ),
                        ),
                        child: Text(
                          isArabic ? title.labelAr : title.labelEn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      _CommanderGaugeBar(
                        key: const Key('commander_xp_bar'),
                        icon: LucideIcons.award,
                        label: 'Lv.${profile.commanderLevel}',
                        valueText:
                            '${NumberFormatter.compact(profile.commanderXp)}/${NumberFormatter.compact(xpTarget)}',
                        ratio: xpRatio,
                        barColor: AppColors.statusSuccess,
                      ),
                      const SizedBox(height: 2),
                      _CommanderGaugeBar(
                        key: const Key('commander_stamina_bar'),
                        icon: LucideIcons.zap,
                        label: isArabic ? 'طاقة' : 'STA',
                        valueText: '$effStamina/${profile.staminaMax}',
                        ratio: staminaRatio,
                        barColor: AppColors.goldBright,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 6. Left 4 Gear Slots (mounted directly inside painted left sockets)
            for (int i = 0; i < leftSlots.length; i++)
              Positioned(
                left: w * 0.044,
                top: h * slotTops[i],
                width: w * 0.174,
                height: h * 0.100,
                child: _TemplateGearSocket(
                  item: _resolveItem(leftSlots[i]),
                  onTap: () => onSlotTap(_resolveItem(leftSlots[i])),
                ),
              ),

            // 7. Right 4 Gear Slots (mounted directly inside painted right sockets)
            for (int i = 0; i < rightSlots.length; i++)
              Positioned(
                left: w * 0.782,
                top: h * slotTops[i],
                width: w * 0.174,
                height: h * 0.100,
                child: _TemplateGearSocket(
                  item: _resolveItem(rightSlots[i]),
                  onTap: () => onSlotTap(_resolveItem(rightSlots[i])),
                ),
              ),

            // 8. Four Loadout Switcher Tabs (mounted over painted 4-tab bar)
            for (int i = 0; i < loadoutTabs.length; i++)
              Positioned(
                left: w * (0.032 + i * 0.236),
                top: h * 0.662,
                width: w * 0.228,
                height: h * 0.048,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: loadoutTabs[i].key,
                    onTap: isMutating || onSwitchLoadout == null
                        ? null
                        : () => onSwitchLoadout!(loadoutTabs[i].target),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      decoration: loadoutTabs[i].active
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: AppColors.goldBright,
                                width: 1.5,
                              ),
                              color: AppColors.goldPrimary.withValues(
                                alpha: 0.22,
                              ),
                            )
                          : null,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          loadoutTabs[i].label,
                          style: textTheme.labelSmall?.copyWith(
                            color: loadoutTabs[i].active
                                ? const Color(0xFFFFF8E1)
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w900,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // 9. Lower 4-Quadrant Stats Console (inside painted divider box)
            Positioned(
              left: w * 0.056,
              top: h * 0.748,
              width: w * 0.888,
              height: h * 0.148,
              child: _TemplateStatsQuadrants(
                activeLoadout: activeLoadout,
                bonuses: bonuses,
                isArabic: isArabic,
              ),
            ),

            // 10. Three Bottom Action Buttons (inside painted bottom plates)
            // Left: Combat Power Details
            Positioned(
              left: w * 0.032,
              top: h * 0.925,
              width: w * 0.296,
              height: h * 0.052,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('profile_open_power_button'),
                  onTap: onPowerTap ??
                      () => GoRouter.maybeOf(context)?.push('/commander-power'),
                  borderRadius: BorderRadius.circular(6),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              isArabic ? 'القوة ' : 'PWR ',
                              style: textTheme.labelSmall?.copyWith(
                                color: const Color(0xFFE7D39B),
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                              ),
                            ),
                            Text(
                              profile.powerScore < 100000
                                  ? NumberFormatter.full(profile.powerScore)
                                  : NumberFormatter.compact(profile.powerScore),
                              style: AppTypography.tabular(
                                textTheme.labelSmall!.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Center (Gold): Crystal Forge
            Positioned(
              left: w * 0.352,
              top: h * 0.925,
              width: w * 0.296,
              height: h * 0.052,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('open_crystal_forge_button'),
                  onTap: onOpenCrystalForge,
                  borderRadius: BorderRadius.circular(6),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isArabic ? 'الكريستال' : 'Crystals',
                          style: textTheme.labelSmall?.copyWith(
                            color: const Color(0xFF1F1200),
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Right: Customize Profile
            Positioned(
              left: w * 0.672,
              top: h * 0.925,
              width: w * 0.296,
              height: h * 0.052,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: showIdentityHeader
                      ? const Key('customize_profile_button')
                      : null,
                  onTap: onCustomizeTap,
                  borderRadius: BorderRadius.circular(6),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isArabic ? 'تخصيص' : 'Customize',
                          style: textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 10.5,
                          ),
                        ),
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

    if (fillViewport) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final double h = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : (w * 1.62).clamp(560.0, 960.0);
          return buildTemplateCanvas(w, h);
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double w = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : MediaQuery.sizeOf(context).width;
              final double h = (w * 1.62).clamp(520.0, 680.0);
              return buildTemplateCanvas(w, h);
            },
          ),
        ),
        const SizedBox(height: 8),
        // Compact Commander XP & Stamina Gauges below the showcase frame
        _CommanderGaugeBar(
          key: const Key('commander_xp_bar'),
          icon: LucideIcons.award,
          label: 'Lv.${profile.commanderLevel}',
          valueText:
              '${NumberFormatter.compact(profile.commanderXp)} / ${NumberFormatter.compact(xpTarget)}',
          ratio: xpRatio,
          barColor: AppColors.statusSuccess,
        ),
        const SizedBox(height: 5),
        _CommanderGaugeBar(
          key: const Key('commander_stamina_bar'),
          icon: LucideIcons.zap,
          label: isArabic ? 'طاقة' : 'STA',
          valueText: '$effStamina / ${profile.staminaMax}',
          ratio: staminaRatio,
          barColor: AppColors.goldBright,
        ),
      ],
    );
  }
}

class _ArmoryCornerOrb extends StatelessWidget {
  const _ArmoryCornerOrb({
    required this.buttonKey,
    required this.assetPath,
    required this.tooltip,
    required this.onTap,
  });

  final Key buttonKey;
  final String assetPath;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 34,
            height: 34,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xCC0D1828),
              border: Border.all(
                color: AppColors.goldBright.withValues(alpha: 0.85),
                width: 1.3,
              ),
            ),
            child: ClipOval(
              child: Image.asset(
                assetPath,
                fit: BoxFit.contain,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const Icon(
                  LucideIcons.award,
                  size: 16,
                  color: AppColors.goldBright,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TemplateGearSocket extends StatelessWidget {
  const _TemplateGearSocket({
    required this.item,
    required this.onTap,
  });

  final ExecutiveGearItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final GearSlotDefinition def = item.definition;
    final Color rarityColor = GearCatalog.rarityColor(item.rarity);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('gear_slot_${def.slotKey}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Center(
                child: def.assetPath != null
                    ? Image.asset(
                        def.assetPath!,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (
                          BuildContext _,
                          Object _,
                          StackTrace? _,
                        ) =>
                            Icon(def.icon, size: 26, color: rarityColor),
                      )
                    : Icon(def.icon, size: 26, color: rarityColor),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: rarityColor.withValues(alpha: 0.75),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    '${item.level}',
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.labelSmall!.copyWith(
                            fontSize: 8.5,
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                    ),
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

class _TemplateStatsQuadrants extends StatelessWidget {
  const _TemplateStatsQuadrants({
    required this.activeLoadout,
    required this.bonuses,
    required this.isArabic,
  });

  final GearLoadout activeLoadout;
  final GearBonusSummary bonuses;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final List<({String label, String value, Color color})> cells =
        activeLoadout == GearLoadout.war
            ? <({String label, String value, Color color})>[
                (
                  label: isArabic ? 'هجوم' : 'Attack',
                  value:
                      '+${GearBonusSummary.formatPercentFromBps(bonuses.attackBps)}',
                  color: AppColors.statusDanger,
                ),
                (
                  label: isArabic ? 'دفاع' : 'Defense',
                  value:
                      '+${GearBonusSummary.formatPercentFromBps(bonuses.defenseBps)}',
                  color: AppColors.statusInfo,
                ),
                (
                  label: isArabic ? 'حيوية' : 'Vitality',
                  value:
                      '+${GearBonusSummary.formatPercentFromBps(bonuses.vitalityBps)}',
                  color: AppColors.statusSuccess,
                ),
                (
                  label: isArabic ? 'قوة العتاد' : 'Gear Power',
                  value: '+${NumberFormatter.compact(bonuses.totalPowerBonus)}',
                  color: AppColors.goldBright,
                ),
              ]
            : <({String label, String value, Color color})>[
                (
                  label: isArabic ? 'سرعة البناء' : 'Build Speed',
                  value:
                      '+${GearBonusSummary.formatPercentFromBps(bonuses.buildSpeedBonusBps)}',
                  color: AppColors.neonTechAccent,
                ),
                (
                  label: isArabic ? 'التكلفة' : 'Cost',
                  value:
                      '-${GearBonusSummary.formatPercentFromBps(bonuses.costReductionBps)}',
                  color: AppColors.statusSuccess,
                ),
                (
                  label: isArabic ? 'الأرباح' : 'Profit',
                  value:
                      '+${GearBonusSummary.formatPercentFromBps(bonuses.profitBonusBps)}',
                  color: AppColors.goldBright,
                ),
                (
                  label: isArabic ? 'قوة العتاد' : 'Gear Power',
                  value: '+${NumberFormatter.compact(bonuses.totalPowerBonus)}',
                  color: AppColors.goldPrimary,
                ),
              ];

    return Column(
      children: <Widget>[
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(child: _QuadrantCell(cell: cells[0])),
              Expanded(child: _QuadrantCell(cell: cells[1])),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(child: _QuadrantCell(cell: cells[2])),
              Expanded(child: _QuadrantCell(cell: cells[3])),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuadrantCell extends StatelessWidget {
  const _QuadrantCell({required this.cell});

  final ({String label, String value, Color color}) cell;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '${cell.label}: ',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            Text(
              cell.value,
              style: AppTypography.tabular(
                Theme.of(context).textTheme.labelSmall!.copyWith(
                      color: cell.color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommanderGaugeBar extends StatelessWidget {
  const _CommanderGaugeBar({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.ratio,
    required this.barColor,
    super.key,
  });

  final IconData icon;
  final String label;
  final String valueText;
  final double ratio;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        Icon(icon, size: 14, color: barColor),
        const SizedBox(width: 5),
        SizedBox(
          width: 46,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabular(
              textTheme.labelSmall!.copyWith(
                color: barColor,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
              ),
            ),
          ),
        ),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: LinearProgressIndicator(
                  minHeight: 14,
                  value: ratio,
                  backgroundColor: AppColors.bgNightSky,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    barColor.withValues(alpha: 0.72),
                  ),
                ),
              ),
              Text(
                valueText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
