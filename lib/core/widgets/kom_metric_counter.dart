import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';

class KomMetricCounter extends StatelessWidget {
  const KomMetricCounter({
    required this.icon,
    required this.label,
    required this.value,
    super.key,
    this.iconColor = AppColors.goldBright,
    this.valueStyle,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.bgCityGround,
        borderRadius: AppRadii.chipRadius,
        border: Border.all(
          color: AppColors.borderGoldDark.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: AppSpacing.xs),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              Text(
                value,
                style: AppTypography.tabular(
                  valueStyle ?? AppTypography.counterSmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
