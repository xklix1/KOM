import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class GearSlotsGrid extends StatelessWidget {
  const GearSlotsGrid({
    required this.items,
    required this.isArabic,
    required this.onSlotTap,
    super.key,
  });

  final List<ExecutiveGearItem> items;
  final bool isArabic;
  final ValueChanged<ExecutiveGearItem> onSlotTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(
              LucideIcons.layers,
              size: 18,
              color: AppColors.goldBright,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                isArabic
                    ? 'خانات العتاد التنفيذي الستة'
                    : 'Six Executive Gear Slots',
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final int columns = constraints.maxWidth > 540 ? 3 : 2;
            final double tileWidth =
                (constraints.maxWidth - (AppSpacing.xs * (columns - 1))) /
                    columns;

            return Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: GearCatalog.slots.map((GearSlotDefinition def) {
                ExecutiveGearItem? matched;
                for (final ExecutiveGearItem item in items) {
                  if (item.slot == def.slot) {
                    matched = item;
                    break;
                  }
                }
                final ExecutiveGearItem item = matched ??
                    ExecutiveGearItem.fromDefinition(
                      userId: '',
                      def: def,
                    );
                final Color rarityColor = GearCatalog.rarityColor(item.rarity);

                return SizedBox(
                  width: tileWidth,
                  child: Material(
                    color: AppColors.hudPanelDark,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.cardRadius,
                      side: BorderSide(
                        color: item.isEquipped
                            ? rarityColor.withValues(alpha: 0.8)
                            : AppColors.borderGoldDark.withValues(alpha: 0.35),
                        width: item.isEquipped ? 1.4 : 1.0,
                      ),
                    ),
                    child: InkWell(
                      key: Key('gear_slot_${def.slotKey}'),
                      onTap: () => onSlotTap(item),
                      borderRadius: AppRadii.cardRadius,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 48,
                                  height: 48,
                                  padding: const EdgeInsetsDirectional.all(4),
                                  decoration: BoxDecoration(
                                    color: AppColors.bgNightSky,
                                    borderRadius: AppRadii.chipRadius,
                                    border: Border.all(color: rarityColor),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: rarityColor.withValues(alpha: 0.2),
                                        blurRadius: 10,
                                      ),
                                    ],
                                  ),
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
                                              Icon(
                                            def.icon,
                                            size: 22,
                                            color: rarityColor,
                                          ),
                                        )
                                      : Icon(
                                          def.icon,
                                          size: 22,
                                          color: rarityColor,
                                        ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsetsDirectional.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: const BoxDecoration(
                                    color: AppColors.bgCityGround,
                                    borderRadius: AppRadii.chipRadius,
                                  ),
                                  child: Text(
                                    isArabic
                                        ? 'م ${item.level}'
                                        : 'Lv ${item.level}',
                                    style: AppTypography.tabular(
                                      textTheme.labelSmall!.copyWith(
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              isArabic ? def.nameAr : def.nameEn,
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              GearCatalog.rarityLabel(
                                item.rarity,
                                isArabic: isArabic,
                              ),
                              style: textTheme.labelSmall?.copyWith(
                                color: rarityColor,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              _primaryStatSummary(item, isArabic: isArabic),
                              style: AppTypography.tabular(
                                textTheme.labelSmall!.copyWith(
                                  color: item.isEquipped
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                ),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.isEquipped
                                  ? (isArabic ? 'مجهز' : 'Equipped')
                                  : (isArabic ? 'غير مجهز' : 'Unequipped'),
                              style: textTheme.labelSmall?.copyWith(
                                color: item.isEquipped
                                    ? AppColors.statusSuccess
                                    : AppColors.statusWarning,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  static String _primaryStatSummary(
    ExecutiveGearItem item, {
    required bool isArabic,
  }) {
    if (item.buildSpeedBonusBps > 0) {
      final String pct =
          GearBonusSummary.formatPercentFromBps(item.buildSpeedBonusBps);
      return isArabic ? 'تسريع +$pct' : 'Speed +$pct';
    }
    if (item.costReductionBps > 0) {
      final String pct =
          GearBonusSummary.formatPercentFromBps(item.costReductionBps);
      return isArabic ? 'تكلفة -$pct' : 'Cost -$pct';
    }
    final String pct =
        GearBonusSummary.formatPercentFromBps(item.profitBonusBps);
    return isArabic ? 'أرباح +$pct' : 'Profit +$pct';
  }
}
