import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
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
    this.allianceTag,
    this.serverNowUtc,
    this.isMutating = false,
    this.showIdentityHeader = true,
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
  final String? allianceTag;
  final DateTime? serverNowUtc;
  final bool isMutating;
  final bool showIdentityHeader;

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

    return KomPanelCard(
      elevated: true,
      borderColor: frame.borderColor,
      padding: const EdgeInsetsDirectional.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (showIdentityHeader) ...<Widget>[
            // Royal Identity Banner
          Container(
            padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: <Color>[
                  frame.borderColor.withValues(alpha: 0.16),
                  AppColors.bgNightSky.withValues(alpha: 0.9),
                  AppColors.goldPrimary.withValues(alpha: 0.12),
                ],
              ),
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: frame.borderColor.withValues(alpha: 0.55),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 3,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[
                            AppColors.goldPrimary,
                            AppColors.goldBright,
                          ],
                        ),
                        borderRadius: AppRadii.chipRadius,
                      ),
                      child: Text(
                        'VIP $vipTier',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: AppColors.bgNightSky,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    if (allianceTag != null && allianceTag!.isNotEmpty) ...<Widget>[
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.statusInfo.withValues(alpha: 0.18),
                          borderRadius: AppRadii.chipRadius,
                          border: Border.all(
                            color: AppColors.statusInfo.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          '[$allianceTag]',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.statusInfo,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              profile.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (onEditNameTap != null) ...<Widget>[
                            const SizedBox(width: 4),
                            Tooltip(
                              message: isArabic ? 'تغيير الاسم' : 'Rename',
                              child: InkWell(
                                key: const Key('edit_player_name_button'),
                                onTap: onEditNameTap,
                                borderRadius: AppRadii.chipRadius,
                                child: Container(
                                  padding: const EdgeInsetsDirectional.all(4),
                                  decoration: BoxDecoration(
                                    color: AppColors.goldPrimary
                                        .withValues(alpha: 0.14),
                                    borderRadius: AppRadii.chipRadius,
                                    border: Border.all(
                                      color: AppColors.goldPrimary
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: const Icon(
                                    LucideIcons.pencil,
                                    size: 13,
                                    color: AppColors.goldBright,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => _copyAccountCode(context),
                      borderRadius: AppRadii.chipRadius,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              profile.accountCode,
                              style: AppTypography.tabular(
                                textTheme.labelSmall!.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              LucideIcons.copy,
                              size: 13,
                              color: AppColors.goldPrimary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xxs,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        InkWell(
                          onTap: () => GoRouter.maybeOf(context)
                              ?.push('/commander-power'),
                          borderRadius: AppRadii.chipRadius,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                LucideIcons.shield,
                                size: 16,
                                color: AppColors.goldBright,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isArabic
                                    ? 'القوة: ${NumberFormatter.full(profile.powerScore)}'
                                    : 'Power: ${NumberFormatter.full(profile.powerScore)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.tabular(
                                  textTheme.labelMedium!.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.hudPanelDark,
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color:
                              AppColors.neonTechAccent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            LucideIcons.crown,
                            size: 13,
                            color: AppColors.neonTechAccent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isArabic ? 'مقر $hqLevel' : 'HQ $hqLevel',
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    KomSecondaryButton(
                      key: const Key('customize_profile_button'),
                      label: isArabic ? 'تخصيص' : 'Customize',
                      icon: LucideIcons.sparkles,
                      onPressed: onCustomizeTap,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ],

          // Dual Loadout Switcher (Dev 8 vs War 8) + Crystal Forge Trigger
          Row(
            children: <Widget>[
              Expanded(
                child: _LoadoutSwitchChip(
                  key: const Key('gear_loadout_dev_btn'),
                  icon: LucideIcons.building2,
                  label: GearLoadout.dev.label(isArabic: isArabic),
                  selected: activeLoadout == GearLoadout.dev,
                  accent: AppColors.goldBright,
                  onTap: isMutating || onSwitchLoadout == null
                      ? null
                      : () => onSwitchLoadout!(GearLoadout.dev),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _LoadoutSwitchChip(
                  key: const Key('gear_loadout_war_btn'),
                  icon: LucideIcons.swords,
                  label: GearLoadout.war.label(isArabic: isArabic),
                  selected: activeLoadout == GearLoadout.war,
                  accent: AppColors.statusDanger,
                  onTap: isMutating || onSwitchLoadout == null
                      ? null
                      : () => onSwitchLoadout!(GearLoadout.war),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _LoadoutSwitchChip(
                  key: const Key('open_crystal_forge_button'),
                  icon: LucideIcons.gem,
                  label: isArabic ? 'الكريستال' : 'Crystals',
                  selected: false,
                  accent: AppColors.neonTechAccent,
                  onTap: onOpenCrystalForge,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Conquerors 4 + Commander Portrait + 4 (8 Active Slots) Showcase
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  width: 72,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: leftSlots.map((GearSlotDefinition def) {
                      return _CompactGearTile(
                        item: _resolveItem(def),
                        isArabic: isArabic,
                        onTap: () => onSlotTap(_resolveItem(def)),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _CommanderPortraitFrame(
                    avatar: avatar,
                    title: title,
                    frame: frame,
                    activeLoadout: activeLoadout,
                    isArabic: isArabic,
                    showTitleBadge: showIdentityHeader,
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 72,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: rightSlots.map((GearSlotDefinition def) {
                      return _CompactGearTile(
                        item: _resolveItem(def),
                        isArabic: isArabic,
                        onTap: () => onSlotTap(_resolveItem(def)),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),

          // Commander Level/XP Bar & Stamina Bar (120/120)
          _CommanderGaugeBar(
            key: const Key('commander_xp_bar'),
            icon: LucideIcons.award,
            label: 'Lv.${profile.commanderLevel}',
            valueText: '${NumberFormatter.compact(profile.commanderXp)} / ${NumberFormatter.compact(xpTarget)}',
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
          const SizedBox(height: AppSpacing.xs),

          // Active Buffs Ribbon (Dev or War + Crystals)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: activeLoadout == GearLoadout.dev
                ? <Widget>[
                    _BuffBadge(
                      icon: LucideIcons.zap,
                      color: AppColors.neonTechAccent,
                      label: isArabic ? 'البناء' : 'Speed',
                      value:
                          '+${GearBonusSummary.formatPercentFromBps(bonuses.buildSpeedBonusBps)}',
                    ),
                    _BuffBadge(
                      icon: LucideIcons.percent,
                      color: AppColors.statusSuccess,
                      label: isArabic ? 'التكلفة' : 'Cost',
                      value:
                          '-${GearBonusSummary.formatPercentFromBps(bonuses.costReductionBps)}',
                    ),
                    _BuffBadge(
                      icon: LucideIcons.trendingUp,
                      color: AppColors.goldBright,
                      label: isArabic ? 'الأرباح' : 'Profit',
                      value:
                          '+${GearBonusSummary.formatPercentFromBps(bonuses.profitBonusBps)}',
                    ),
                    if (bonuses.researchSpeedBps > 0)
                      _BuffBadge(
                        icon: LucideIcons.cpu,
                        color: AppColors.neonTechAccent,
                        label: isArabic ? 'أبحاث' : 'R&D',
                        value:
                            '+${GearBonusSummary.formatPercentFromBps(bonuses.researchSpeedBps)}',
                      ),
                    if (bonuses.gatherSpeedBps > 0)
                      _BuffBadge(
                        icon: LucideIcons.pickaxe,
                        color: AppColors.statusSuccess,
                        label: isArabic ? 'جمع' : 'Gather',
                        value:
                            '+${GearBonusSummary.formatPercentFromBps(bonuses.gatherSpeedBps)}',
                      ),
                    _BuffBadge(
                      icon: LucideIcons.shield,
                      color: AppColors.goldPrimary,
                      label: isArabic ? 'قوة العتاد' : 'Gear',
                      value: '+${NumberFormatter.compact(bonuses.totalPowerBonus)}',
                    ),
                  ]
                : <Widget>[
                    _BuffBadge(
                      icon: LucideIcons.swords,
                      color: AppColors.statusDanger,
                      label: isArabic ? 'هجوم' : 'Atk',
                      value:
                          '+${GearBonusSummary.formatPercentFromBps(bonuses.attackBps)}',
                    ),
                    _BuffBadge(
                      icon: LucideIcons.shield,
                      color: AppColors.statusInfo,
                      label: isArabic ? 'دفاع' : 'Def',
                      value:
                          '+${GearBonusSummary.formatPercentFromBps(bonuses.defenseBps)}',
                    ),
                    _BuffBadge(
                      icon: LucideIcons.heartPulse,
                      color: AppColors.statusSuccess,
                      label: isArabic ? 'حيوية' : 'Vit',
                      value:
                          '+${GearBonusSummary.formatPercentFromBps(bonuses.vitalityBps)}',
                    ),
                    _BuffBadge(
                      icon: LucideIcons.zap,
                      color: AppColors.goldBright,
                      label: isArabic ? 'سرعة' : 'Spd',
                      value:
                          '+${GearBonusSummary.formatPercentFromBps(bonuses.speedBps)}',
                    ),
                    _BuffBadge(
                      icon: LucideIcons.wind,
                      color: const Color(0xFFA855F7),
                      label: isArabic ? 'تفادي' : 'Eva',
                      value:
                          '+${GearBonusSummary.formatPercentFromBps(bonuses.evasionBps)}',
                    ),
                    _BuffBadge(
                      icon: LucideIcons.gem,
                      color: AppColors.goldPrimary,
                      label: isArabic ? 'قوة' : 'Pwr',
                      value: '+${NumberFormatter.compact(bonuses.totalPowerBonus)}',
                    ),
                  ],
          ),
        ],
      ),
    );
  }
}

class _LoadoutSwitchChip extends StatelessWidget {
  const _LoadoutSwitchChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.22)
          : AppColors.hudPanelDark,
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
            border: Border.all(
              color: selected
                  ? accent
                  : AppColors.borderGoldDark.withValues(alpha: 0.45),
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: selected ? accent : AppColors.textPrimary,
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

class _CommanderPortraitFrame extends StatelessWidget {
  const _CommanderPortraitFrame({
    required this.avatar,
    required this.title,
    required this.frame,
    required this.activeLoadout,
    required this.isArabic,
    this.showTitleBadge = true,
  });

  final ProfileAvatarOption avatar;
  final ProfileTitleOption title;
  final ProfileFrameOption frame;
  final GearLoadout activeLoadout;
  final bool isArabic;
  final bool showTitleBadge;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 270),
      decoration: BoxDecoration(
        color: AppColors.bgNightSky,
        borderRadius: AppRadii.cardLargeRadius,
        border: Border.all(
          color: activeLoadout == GearLoadout.war
              ? AppColors.statusDanger.withValues(alpha: 0.85)
              : frame.borderColor,
          width: 2.0,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: (activeLoadout == GearLoadout.war
                    ? AppColors.statusDanger
                    : frame.glowColor)
                .withValues(alpha: 0.25),
            blurRadius: 18,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              avatar.id == 'exec_gold'
                  ? GameAssets.hudCommanderPortrait
                  : (avatar.assetPath ?? GameAssets.hudExecAvatar),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.medium,
              errorBuilder: (BuildContext _, Object _, StackTrace? _) {
                return Image.asset(
                  avatar.assetPath ?? GameAssets.hudExecAvatar,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      Center(
                    child: Icon(
                      avatar.icon,
                      size: 64,
                      color: avatar.accentColor,
                    ),
                  ),
                );
              },
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.transparent,
                      Color(0x66060A14),
                      Color(0xEE060A14),
                    ],
                    stops: <double>[0.45, 0.72, 1.0],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              bottom: AppSpacing.xs,
              start: AppSpacing.xs,
              end: AppSpacing.xs,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: frame.borderColor.withValues(alpha: 0.24),
                      borderRadius: AppRadii.pillRadius,
                      border: Border.all(
                        color: frame.borderColor.withValues(alpha: 0.85),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ClipOval(
                          child: Image.asset(
                            avatar.assetPath ?? GameAssets.hudExecAvatar,
                            width: 16,
                            height: 16,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            errorBuilder: (
                              BuildContext _,
                              Object _,
                              StackTrace? _,
                            ) =>
                                Icon(
                              avatar.icon,
                              size: 13,
                              color: avatar.accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            showTitleBadge
                                ? (isArabic ? title.labelAr : title.labelEn)
                                : (isArabic
                                    ? (activeLoadout == GearLoadout.war
                                        ? 'طقم الحرب'
                                        : 'طقم التطوير')
                                    : (activeLoadout == GearLoadout.war
                                        ? 'War Gear'
                                        : 'Dev Gear')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactGearTile extends StatelessWidget {
  const _CompactGearTile({
    required this.item,
    required this.isArabic,
    required this.onTap,
  });

  final ExecutiveGearItem item;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final GearSlotDefinition def = item.definition;
    final Color rarityColor = GearCatalog.rarityColor(item.rarity);
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 5),
      child: Material(
        color: AppColors.bgCityGround,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.cardRadius,
          side: BorderSide(
            color: item.isEquipped
                ? rarityColor.withValues(alpha: 0.88)
                : AppColors.borderGoldDark.withValues(alpha: 0.3),
            width: item.isEquipped ? 1.4 : 1.0,
          ),
        ),
        child: InkWell(
          key: Key('gear_slot_${def.slotKey}'),
          onTap: onTap,
          borderRadius: AppRadii.cardRadius,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 4,
              vertical: 5,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 28,
                  height: 28,
                  child: def.assetPath != null
                      ? Image.asset(
                          def.assetPath!,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder:
                              (BuildContext _, Object _, StackTrace? _) =>
                                  Icon(def.icon, size: 20, color: rarityColor),
                        )
                      : Icon(def.icon, size: 20, color: rarityColor),
                ),
                const SizedBox(height: 2),
                Text(
                  isArabic ? def.nameAr : def.nameEn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 9,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Lv ${item.level}',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      fontSize: 8.5,
                      color: item.isEquipped
                          ? rarityColor
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                // 4 Crystal Socket Pips (Red, Blue, Green, Purple)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: CrystalColor.values.map((CrystalColor color) {
                    final int lvl = item.socketLevelOf(color);
                    final String? path =
                        lvl > 0 ? CrystalCatalog.assetPath(color, lvl) : null;
                    return Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsetsDirectional.symmetric(horizontal: 1),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: lvl > 0 && path == null
                            ? color.color.withValues(alpha: 0.85)
                            : AppColors.bgNightSky,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: lvl > 0
                              ? color.color.withValues(alpha: 0.9)
                              : color.color.withValues(alpha: 0.3),
                          width: 0.8,
                        ),
                      ),
                      child: lvl > 0
                          ? Stack(
                              alignment: Alignment.center,
                              children: <Widget>[
                                if (path != null)
                                  Image.asset(
                                    path,
                                    width: 12,
                                    height: 12,
                                    fit: BoxFit.contain,
                                    errorBuilder: (
                                      BuildContext _,
                                      Object _,
                                      StackTrace? _,
                                    ) =>
                                        Icon(
                                      color.icon,
                                      size: 9,
                                      color: color.color,
                                    ),
                                  ),
                                PositionedDirectional(
                                  bottom: 0,
                                  end: 0,
                                  child: Text(
                                    '$lvl',
                                    style: const TextStyle(
                                      fontSize: 6.5,
                                      height: 1,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      shadows: <Shadow>[
                                        Shadow(
                                          color: Colors.black,
                                          blurRadius: 2,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : null,
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BuffBadge extends StatelessWidget {
  const _BuffBadge({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = AppTypography.tabular(
      Theme.of(context).textTheme.labelSmall!.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
    );
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text('$label ', style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}
