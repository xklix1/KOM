import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/core/theme/app_spacing.dart';
import 'package:kom/core/theme/app_typography.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';

/// Displays the tier portrait artwork when generated, or a themed tactical
/// military card emblem preserving Night Metropolis styling cleanly.
class UnitTierAvatar extends StatelessWidget {
  const UnitTierAvatar({
    required this.unitType,
    required this.tier,
    this.size = 48,
    this.showTierBadge = false,
    super.key,
  });

  final UnitType unitType;
  final int tier;
  final double size;
  final bool showTierBadge;

  @override
  Widget build(BuildContext context) {
    final UnitTierSpec spec = CombatCatalog.tierSpec(unitType, tier);
    final String? assetPath = spec.assetPath;
    final Color accent = unitType.accentColor;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.bgCityGround,
        borderRadius: AppRadii.chipRadius,
        border: Border.all(
          color: accent.withValues(alpha: 0.65),
          width: 1.2,
        ),
        gradient: assetPath == null
            ? LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: <Color>[
                  accent.withValues(alpha: 0.22),
                  AppColors.bgCityGround,
                  AppColors.hudPanelDark,
                ],
              )
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (assetPath != null)
            Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                  _FallbackEmblem(icon: unitType.icon, accent: accent, size: size),
            )
          else
            _FallbackEmblem(icon: unitType.icon, accent: accent, size: size),
          if (showTierBadge)
            PositionedDirectional(
              bottom: 3,
              end: 3,
              child: Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 5,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: AppColors.hudPanelDark.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: AppColors.goldPrimary.withValues(alpha: 0.65),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  'T${spec.tier}',
                  style: AppTypography.tabular(
                    Theme.of(context).textTheme.labelSmall!.copyWith(
                          color: AppColors.goldBright,
                          fontSize: size <= 44 ? 9 : 10,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FallbackEmblem extends StatelessWidget {
  const _FallbackEmblem({
    required this.icon,
    required this.accent,
    required this.size,
  });

  final IconData icon;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        icon,
        size: size * 0.48,
        color: accent,
      ),
    );
  }
}
