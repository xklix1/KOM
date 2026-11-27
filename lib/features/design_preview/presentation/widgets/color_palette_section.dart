import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _ColorTokenSpec {
  const _ColorTokenSpec({
    required this.name,
    required this.hex,
    required this.color,
  });

  final String name;
  final String hex;
  final Color color;
}

class ColorPaletteSection extends StatelessWidget {
  const ColorPaletteSection({
    required this.isArabic,
    super.key,
  });

  final bool isArabic;

  static const List<_ColorTokenSpec> _tokens = <_ColorTokenSpec>[
    _ColorTokenSpec(
      name: 'bgNightSky',
      hex: '#070C16',
      color: AppColors.bgNightSky,
    ),
    _ColorTokenSpec(
      name: 'bgCityGround',
      hex: '#0E1626',
      color: AppColors.bgCityGround,
    ),
    _ColorTokenSpec(
      name: 'hudPanelDark',
      hex: '#121826',
      color: AppColors.hudPanelDark,
    ),
    _ColorTokenSpec(
      name: 'hudPanelElevated',
      hex: '#1B2438',
      color: AppColors.hudPanelElevated,
    ),
    _ColorTokenSpec(
      name: 'borderGoldDark',
      hex: '#8C6A19',
      color: AppColors.borderGoldDark,
    ),
    _ColorTokenSpec(
      name: 'goldPrimary',
      hex: '#D4AF37',
      color: AppColors.goldPrimary,
    ),
    _ColorTokenSpec(
      name: 'goldBright',
      hex: '#F6D365',
      color: AppColors.goldBright,
    ),
    _ColorTokenSpec(
      name: 'neonTechAccent',
      hex: '#22D3EE',
      color: AppColors.neonTechAccent,
    ),
    _ColorTokenSpec(
      name: 'textPrimary',
      hex: '#F8FAFC',
      color: AppColors.textPrimary,
    ),
    _ColorTokenSpec(
      name: 'textSecondary',
      hex: '#94A3B8',
      color: AppColors.textSecondary,
    ),
    _ColorTokenSpec(
      name: 'statusSuccess',
      hex: '#10B981',
      color: AppColors.statusSuccess,
    ),
    _ColorTokenSpec(
      name: 'statusDanger',
      hex: '#EF4444',
      color: AppColors.statusDanger,
    ),
    _ColorTokenSpec(
      name: 'statusWarning',
      hex: '#F59E0B',
      color: AppColors.statusWarning,
    ),
    _ColorTokenSpec(
      name: 'statusInfo',
      hex: '#38BDF8',
      color: AppColors.statusInfo,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(
              LucideIcons.palette,
              size: 18,
              color: AppColors.goldBright,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                isArabic
                    ? 'لوحة الألوان — Night Metropolis & Dark Gold'
                    : 'Color Tokens — Night Metropolis & Dark Gold',
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        KomPanelCard(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final int columns = constraints.maxWidth > 420 ? 3 : 2;
              final double itemWidth = (constraints.maxWidth -
                      (AppSpacing.xs * (columns - 1))) /
                  columns;

              return Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: _tokens.map((_ColorTokenSpec token) {
                  return SizedBox(
                    width: itemWidth,
                    child: Container(
                      padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: AppColors.bgCityGround,
                        borderRadius: AppRadii.chipRadius,
                        border: Border.all(
                          color: AppColors.borderGoldDark.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: token.color,
                              borderRadius: AppRadii.chipRadius,
                              border: Border.all(
                                color: AppColors.textPrimary.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  token.name,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  token.hex,
                                  style: AppTypography.tabular(
                                    textTheme.labelSmall!,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ],
    );
  }
}
