import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';

class KomActionBadge extends StatelessWidget {
  const KomActionBadge({
    required this.icon,
    required this.onTap,
    super.key,
    this.label,
    this.badgeCount,
    this.accentColor = AppColors.goldPrimary,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final int? badgeCount;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Material(
              color: AppColors.hudPanelElevated,
              shape: CircleBorder(
                side: BorderSide(color: accentColor, width: 1.5),
              ),
              child: InkWell(
                onTap: onTap,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: AppSpacing.minTouchTarget,
                  height: AppSpacing.minTouchTarget,
                  child: Icon(icon, color: AppColors.goldBright, size: 22),
                ),
              ),
            ),
            if (badgeCount != null && badgeCount! > 0)
              PositionedDirectional(
                top: -4,
                end: -4,
                child: Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.statusDanger,
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(color: AppColors.bgNightSky, width: 1.5),
                  ),
                  child: Text(
                    badgeCount.toString(),
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.labelSmall!.copyWith(
                            color: AppColors.textPrimary,
                            fontSize: 10,
                          ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (label != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label!,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }
}
