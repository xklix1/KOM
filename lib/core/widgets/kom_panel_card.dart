import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';

class KomPanelCard extends StatelessWidget {
  const KomPanelCard({
    required this.child,
    super.key,
    this.elevated = false,
    this.padding = AppSpacing.cardPadding,
    this.borderColor,
    this.startAccentColor,
    this.borderRadius = AppRadii.cardLargeRadius,
  });

  final Widget child;
  final bool elevated;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? startAccentColor;
  final BorderRadiusGeometry borderRadius;

  @override
  Widget build(BuildContext context) {
    final LinearGradient panelGradient = elevated
        ? AppColors.medallionSurfaceGradient
        : AppColors.hudPanelGradient;
    final Color effectiveBorder =
        borderColor ?? AppColors.goldPrimary.withValues(alpha: 0.62);

    if (startAccentColor != null) {
      return ClipRRect(
        borderRadius: borderRadius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: panelGradient,
            borderRadius: borderRadius,
            border: Border.all(color: effectiveBorder, width: 1.2),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.bgNightSky.withValues(alpha: 0.55),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(color: startAccentColor!, width: 3),
              ),
            ),
            child: child,
          ),
        ),
      );
    }

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: panelGradient,
        borderRadius: borderRadius,
        border: Border.all(color: effectiveBorder, width: 1.2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.bgNightSky.withValues(alpha: 0.55),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}
