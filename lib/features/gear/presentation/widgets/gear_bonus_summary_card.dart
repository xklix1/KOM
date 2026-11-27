import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class GearBonusSummaryCard extends StatelessWidget {
  const GearBonusSummaryCard({
    required this.bonuses,
    required this.isArabic,
    super.key,
  });

  final GearBonusSummary bonuses;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return KomPanelCard(
      startAccentColor: AppColors.neonTechAccent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.sparkles,
                size: 18,
                color: AppColors.neonTechAccent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic
                      ? 'إجمالي تأثيرات العتاد المجهز'
                      : 'Active Equipped Gear Bonuses',
                  style: textTheme.titleMedium,
                ),
              ),
              Text(
                '+${NumberFormatter.full(bonuses.totalPowerBonus)}',
                style: AppTypography.tabular(
                  textTheme.labelLarge!.copyWith(color: AppColors.goldBright),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: _BonusTile(
                  icon: LucideIcons.hammer,
                  color: AppColors.neonTechAccent,
                  label: isArabic ? 'تسريع البناء' : 'Build Speed',
                  value:
                      '+${GearBonusSummary.formatPercentFromBps(bonuses.buildSpeedBonusBps)}',
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _BonusTile(
                  icon: LucideIcons.percent,
                  color: AppColors.statusSuccess,
                  label: isArabic ? 'تقليل التكلفة' : 'Cost Cut',
                  value:
                      '-${GearBonusSummary.formatPercentFromBps(bonuses.costReductionBps)}',
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _BonusTile(
                  icon: LucideIcons.trendingUp,
                  color: AppColors.goldBright,
                  label: isArabic ? 'تعزيز الأرباح' : 'Profit Boost',
                  value:
                      '+${GearBonusSummary.formatPercentFromBps(bonuses.profitBonusBps)}',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            isArabic
                ? 'صيغة وقت البناء: T_actual = T_base / (1 + B_total) — حد تقليل التكلفة الأقصى 50%'
                : 'Build Time Formula: T_actual = T_base / (1 + B_total) — Max cost reduction 50%',
            style: AppTypography.tabular(textTheme.labelSmall!),
          ),
        ],
      ),
    );
  }
}

class _BonusTile extends StatelessWidget {
  const _BonusTile({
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
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.bgCityGround,
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.tabular(
              textTheme.titleSmall!.copyWith(color: color),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: textTheme.labelSmall,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
