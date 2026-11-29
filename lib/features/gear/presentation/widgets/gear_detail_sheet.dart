import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class GearDetailSheet extends ConsumerWidget {
  const GearDetailSheet({
    required this.slot,
    super.key,
  });

  final GearSlot slot;

  static Future<void> show(
    BuildContext context, {
    required GearSlot slot,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => GearDetailSheet(slot: slot),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GearState gearState = ref.watch(gearControllerProvider);
    final GearSlotDefinition def = GearCatalog.bySlot(slot);
    final ExecutiveGearItem item = gearState.itemBySlot(slot) ??
        ExecutiveGearItem.fromDefinition(
          userId: gearState.profile?.id ?? '',
          def: def,
        );

    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color rarityColor = GearCatalog.rarityColor(item.rarity);
    final int nextLevel = item.nextLevel;
    final int upgradeCost = item.effectiveUpgradeCost;
    final int playerCash = gearState.profile?.cash ?? 0;
    final bool hasEnoughCash = playerCash >= upgradeCost;
    final bool isMutatingThis =
        gearState.isMutating && gearState.mutatingSlot == slot;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: AppSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: const BoxDecoration(
                  color: AppColors.borderGoldDark,
                  borderRadius: AppRadii.pillRadius,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsetsDirectional.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.bgNightSky,
                    borderRadius: AppRadii.cardRadius,
                    border: Border.all(color: rarityColor, width: 1.5),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: rarityColor.withValues(alpha: 0.24),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: def.assetPath != null
                      ? Image.asset(
                          def.assetPath!,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                          errorBuilder: (
                            BuildContext _,
                            Object _,
                            StackTrace? _,
                          ) =>
                              Icon(def.icon, color: rarityColor, size: 28),
                        )
                      : Icon(def.icon, color: rarityColor, size: 30),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic ? def.nameAr : def.nameEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleLarge,
                      ),
                      Text(
                        isArabic
                            ? '${GearCatalog.rarityLabel(item.rarity, isArabic: true)} — المستوى ${item.level} / ${GearCatalog.maxGearLevel}'
                            : '${GearCatalog.rarityLabel(item.rarity, isArabic: false)} — Lv ${item.level} / ${GearCatalog.maxGearLevel}',
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(color: rarityColor),
                        ),
                      ),
                    ],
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
            Text(
              isArabic ? def.roleAr : def.roleEn,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.md),

            // Linked Stat Bonuses (Dev + War)
            KomPanelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isArabic ? 'التأثيرات المرتبطة' : 'Linked Stat Bonuses',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.goldBright,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (item.buildSpeedBonusBps > 0 || def.baseSpeedBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.hammer,
                      color: AppColors.neonTechAccent,
                      label: isArabic ? 'تسريع البناء' : 'Build Speed',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.buildSpeedBonusBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.speedBpsAt(nextLevel))}',
                    ),
                  if (item.costReductionBps > 0 || def.baseCostReductionBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.percent,
                      color: AppColors.statusSuccess,
                      label: isArabic ? 'تقليل التكلفة' : 'Cost Reduction',
                      currentValue:
                          '-${GearBonusSummary.formatPercentFromBps(item.costReductionBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '-${GearBonusSummary.formatPercentFromBps(def.costReductionBpsAt(nextLevel))}',
                    ),
                  if (item.profitBonusBps > 0 || def.baseProfitBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.trendingUp,
                      color: AppColors.goldBright,
                      label: isArabic ? 'تعزيز الأرباح' : 'Profit Boost',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.profitBonusBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.profitBpsAt(nextLevel))}',
                    ),
                  if (item.researchSpeedBps > 0 || def.baseResearchSpeedBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.cpu,
                      color: AppColors.neonTechAccent,
                      label: isArabic ? 'سرعة الأبحاث' : 'Research Speed',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.researchSpeedBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.researchSpeedBpsAt(nextLevel))}',
                    ),
                  if (item.gatherSpeedBps > 0 || def.baseGatherSpeedBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.pickaxe,
                      color: AppColors.statusSuccess,
                      label: isArabic ? 'سرعة الجمع' : 'Gather Speed',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.gatherSpeedBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.gatherSpeedBpsAt(nextLevel))}',
                    ),
                  if (item.attackBonusBps > 0 || def.baseAttackBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.swords,
                      color: AppColors.statusDanger,
                      label: isArabic ? 'هجوم القوات' : 'Attack Bonus',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.attackBonusBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.attackBpsAt(nextLevel))}',
                    ),
                  if (item.defenseBonusBps > 0 || def.baseDefenseBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.shield,
                      color: AppColors.statusInfo,
                      label: isArabic ? 'دفاع القوات' : 'Defense Bonus',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.defenseBonusBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.defenseBpsAt(nextLevel))}',
                    ),
                  if (item.vitalityBonusBps > 0 || def.baseVitalityBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.heartPulse,
                      color: AppColors.statusSuccess,
                      label: isArabic ? 'حيوية القوات' : 'Vitality Bonus',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.vitalityBonusBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.vitalityBpsAt(nextLevel))}',
                    ),
                  if (item.speedBonusBps > 0 || def.baseCombatSpeedBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.zap,
                      color: AppColors.goldBright,
                      label: isArabic ? 'السرعة القتالية' : 'Combat Speed',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.speedBonusBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.combatSpeedBpsAt(nextLevel))}',
                    ),
                  if (item.evasionBonusBps > 0 || def.baseEvasionBps > 0)
                    _StatDeltaRow(
                      icon: LucideIcons.wind,
                      color: const Color(0xFFA855F7),
                      label: isArabic ? 'التفادي القتالي' : 'Combat Evasion',
                      currentValue:
                          '+${GearBonusSummary.formatPercentFromBps(item.evasionBonusBps)}',
                      nextValue: item.isMaxLevel
                          ? null
                          : '+${GearBonusSummary.formatPercentFromBps(def.evasionBpsAt(nextLevel))}',
                    ),
                  _StatDeltaRow(
                    icon: LucideIcons.shield,
                    color: AppColors.goldPrimary,
                    label: isArabic ? 'القوة المضافة' : 'Power Bonus',
                    currentValue: '+${NumberFormatter.full(item.powerBonus)}',
                    nextValue: item.isMaxLevel
                        ? null
                        : '+${NumberFormatter.full(def.powerAt(nextLevel))}',
                  ),
                  if (!item.isMaxLevel) ...<Widget>[
                    const Divider(),
                    Row(
                      children: <Widget>[
                        Icon(
                          LucideIcons.coins,
                          size: 16,
                          color: hasEnoughCash
                              ? AppColors.goldBright
                              : AppColors.statusDanger,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            isArabic ? 'تكلفة التطوير (كاش)' : 'Upgrade Cost',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          NumberFormatter.full(upgradeCost),
                          style: AppTypography.tabular(
                            textTheme.labelLarge!.copyWith(
                              color: hasEnoughCash
                                  ? AppColors.goldBright
                                  : AppColors.statusDanger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // 4 Crystal Sockets Section
            KomPanelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(LucideIcons.gem, size: 16, color: AppColors.goldBright),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'منافذ الكريستال (4 منافذ — فك وتركيب مجاني)'
                              : 'Crystal Sockets (4 Slots — Free Swap)',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.goldBright,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    key: const Key('gear_crystal_slots_overview'),
                    children: CrystalColor.values.map((CrystalColor c) {
                      final int lvl = item.socketLevelOf(c);
                      final String? asset =
                          CrystalCatalog.assetPath(c, lvl > 0 ? lvl : 1);
                      return Expanded(
                        child: Container(
                          margin: const EdgeInsetsDirectional.symmetric(
                            horizontal: 2,
                          ),
                          padding: const EdgeInsetsDirectional.symmetric(
                            vertical: 6,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            color: lvl > 0
                                ? c.color.withValues(alpha: 0.16)
                                : AppColors.bgCityGround,
                            borderRadius: AppRadii.chipRadius,
                            border: Border.all(
                              color: lvl > 0
                                  ? c.color
                                  : AppColors.borderGoldDark
                                      .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (asset != null)
                                Opacity(
                                  opacity: lvl > 0 ? 1.0 : 0.3,
                                  child: Image.asset(
                                    asset,
                                    width: 22,
                                    height: 22,
                                    fit: BoxFit.contain,
                                    errorBuilder: (
                                      BuildContext _,
                                      Object _,
                                      StackTrace? _,
                                    ) =>
                                        Icon(c.icon, size: 16, color: c.color),
                                  ),
                                )
                              else
                                Icon(c.icon, size: 16, color: c.color),
                              const SizedBox(height: 2),
                              Text(
                                lvl > 0
                                    ? 'Lv.$lvl'
                                    : (isArabic ? 'فارغ' : 'Empty'),
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: lvl > 0
                                      ? c.color
                                      : AppColors.textSecondary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  for (final CrystalColor color in CrystalColor.values)
                    _GearCrystalSocketTile(
                      key: Key('gear_socket_${color.key}'),
                      slot: slot,
                      color: color,
                      socketedLevel: item.socketLevelOf(color),
                      gearState: gearState,
                      isArabic: isArabic,
                    ),
                ],
              ),
            ),

            if (gearState.errorMessage != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                gearState.errorMessage!,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.statusDanger,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: KomSecondaryButton(
                    key: const Key('toggle_equip_gear_button'),
                    label: item.isEquipped
                        ? (isArabic ? 'إلغاء التجهيز' : 'Unequip')
                        : (isArabic ? 'تجهيز' : 'Equip'),
                    icon: item.isEquipped
                        ? LucideIcons.x
                        : LucideIcons.circleCheck,
                    isExpanded: true,
                    onPressed: gearState.isMutating
                        ? null
                        : () => ref
                            .read(gearControllerProvider.notifier)
                            .toggleEquipped(slot, !item.isEquipped),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: KomPrimaryButton(
                    key: const Key('upgrade_gear_button'),
                    label: item.isMaxLevel
                        ? (isArabic ? 'المستوى الأقصى' : 'Max Level')
                        : (isMutatingThis
                            ? (isArabic ? 'جارٍ التأكيد...' : 'Upgrading...')
                            : (isArabic
                                ? 'تطوير للمستوى $nextLevel'
                                : 'Upgrade Lv $nextLevel')),
                    icon: item.isMaxLevel ? null : LucideIcons.arrowUpRight,
                    isExpanded: true,
                    onPressed: (!item.isMaxLevel &&
                            hasEnoughCash &&
                            !gearState.isMutating)
                        ? () => ref
                            .read(gearControllerProvider.notifier)
                            .upgradeGear(slot)
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GearCrystalSocketTile extends ConsumerWidget {
  const _GearCrystalSocketTile({
    required this.slot,
    required this.color,
    required this.socketedLevel,
    required this.gearState,
    required this.isArabic,
    super.key,
  });

  final GearSlot slot;
  final CrystalColor color;
  final int socketedLevel;
  final GearState gearState;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<int> ownedLevels = <int>[
      for (int lvl = 1; lvl <= CrystalCatalog.maxLevel; lvl++)
        if (gearState.crystalCount(color, lvl) > 0) lvl,
    ];

    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 8),
      padding: const EdgeInsetsDirectional.all(8),
      decoration: BoxDecoration(
        color: AppColors.bgCityGround,
        borderRadius: AppRadii.chipRadius,
        border: Border.all(
          color: socketedLevel > 0
              ? color.color.withValues(alpha: 0.75)
              : AppColors.borderGoldDark.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Builder(
                builder: (BuildContext _) {
                  final String? crystalImg = CrystalCatalog.assetPath(
                    color,
                    socketedLevel > 0 ? socketedLevel : 1,
                  );
                  if (crystalImg == null) {
                    return Icon(color.icon, size: 15, color: color.color);
                  }
                  return Opacity(
                    opacity: socketedLevel > 0 ? 1.0 : 0.45,
                    child: Image.asset(
                      crystalImg,
                      width: 22,
                      height: 22,
                      fit: BoxFit.contain,
                      errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                          Icon(color.icon, size: 15, color: color.color),
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  socketedLevel > 0
                      ? '${color.label(isArabic: isArabic)} Lv.$socketedLevel (${CrystalCatalog.formatPct(color, socketedLevel)})'
                      : '${color.label(isArabic: isArabic)} — ${isArabic ? 'منفذ فارغ (${color.statLabel(isArabic: true)})' : 'Empty (${color.statLabel(isArabic: false)})'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: socketedLevel > 0
                        ? color.color
                        : AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (socketedLevel > 0)
                TextButton(
                  key: Key('unsocket_crystal_${color.key}'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
                  ),
                  onPressed: gearState.isMutating
                      ? null
                      : () => ref
                          .read(gearControllerProvider.notifier)
                          .unsocketCrystal(slot: slot, color: color),
                  child: Text(
                    isArabic ? 'فك مجاني' : 'Unsocket',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          if (ownedLevels.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ownedLevels.map((int lvl) {
                final int qty = gearState.crystalCount(color, lvl);
                return ActionChip(
                  key: Key('socket_crystal_${color.key}_lv$lvl'),
                  avatar: Builder(
                    builder: (BuildContext _) {
                      final String? path = CrystalCatalog.assetPath(color, lvl);
                      if (path == null) {
                        return Icon(color.icon, size: 13, color: color.color);
                      }
                      return Image.asset(
                        path,
                        width: 18,
                        height: 18,
                        fit: BoxFit.contain,
                        errorBuilder:
                            (BuildContext _, Object _, StackTrace? _) =>
                                Icon(color.icon, size: 13, color: color.color),
                      );
                    },
                  ),
                  label: Text(
                    isArabic ? 'تركيب Lv.$lvl (×$qty)' : 'Socket Lv.$lvl (x$qty)',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: color.color.withValues(alpha: 0.14),
                  side: BorderSide(color: color.color.withValues(alpha: 0.6)),
                  onPressed: gearState.isMutating
                      ? null
                      : () => ref
                          .read(gearControllerProvider.notifier)
                          .socketCrystal(slot: slot, color: color, level: lvl),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatDeltaRow extends StatelessWidget {
  const _StatDeltaRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.currentValue,
    this.nextValue,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String currentValue;
  final String? nextValue;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium,
            ),
          ),
          Text(
            currentValue,
            style: AppTypography.tabular(
              textTheme.labelMedium!.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (nextValue != null) ...<Widget>[
            const SizedBox(width: 6),
            const Icon(
              LucideIcons.arrowLeftRight,
              size: 12,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              nextValue!,
              style: AppTypography.tabular(
                textTheme.labelMedium!.copyWith(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
