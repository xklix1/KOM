import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CrystalForgeSheet extends ConsumerStatefulWidget {
  const CrystalForgeSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => const CrystalForgeSheet(),
    );
  }

  @override
  ConsumerState<CrystalForgeSheet> createState() => _CrystalForgeSheetState();
}

class _CrystalForgeSheetState extends ConsumerState<CrystalForgeSheet> {
  CrystalColor _selectedColor = CrystalColor.red;

  @override
  Widget build(BuildContext context) {
    final GearState gearState = ref.watch(gearControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.50,
        maxChildSize: 0.92,
        builder: (BuildContext _, ScrollController scrollController) {
          return SingleChildScrollView(
            controller: scrollController,
            padding: AppSpacing.pagePadding,
            child: Column(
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
                    const Icon(LucideIcons.gem, color: AppColors.goldBright, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            isArabic ? 'ورشة دمج الكريستالات' : 'Crystal Merge Forge',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleLarge?.copyWith(
                              color: AppColors.goldBright,
                            ),
                          ),
                          Text(
                            isArabic
                                ? 'ادمج 3 كريستالات متطابقة للترقية (حتى Lv.6) — التركيب والفك مجاني.'
                                : 'Merge 3 matching crystals to upgrade (up to Lv.6). Socket/remove is free.',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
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
                const SizedBox(height: AppSpacing.md),

                // 4 Crystal Color Tabs
                Row(
                  children: CrystalColor.values.map((CrystalColor color) {
                    final bool selected = _selectedColor == color;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(horizontal: 2),
                        child: InkWell(
                          key: Key('crystal_tab_${color.key}'),
                          onTap: () => setState(() => _selectedColor = color),
                          borderRadius: AppRadii.chipRadius,
                          child: Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              vertical: 8,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? color.color.withValues(alpha: 0.22)
                                  : AppColors.hudPanelDark,
                              borderRadius: AppRadii.chipRadius,
                              border: Border.all(
                                color: selected
                                    ? color.color
                                    : AppColors.borderGoldDark.withValues(alpha: 0.4),
                                width: selected ? 1.5 : 1.0,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Builder(
                                  builder: (BuildContext _) {
                                    final String? path =
                                        CrystalCatalog.assetPath(color, 4);
                                    if (path == null) {
                                      return Icon(
                                        color.icon,
                                        size: 16,
                                        color: color.color,
                                      );
                                    }
                                    return Image.asset(
                                      path,
                                      width: 22,
                                      height: 22,
                                      fit: BoxFit.contain,
                                      errorBuilder: (
                                        BuildContext _,
                                        Object _,
                                        StackTrace? _,
                                      ) =>
                                          Icon(
                                        color.icon,
                                        size: 16,
                                        color: color.color,
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  color.label(isArabic: isArabic),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: selected
                                        ? color.color
                                        : AppColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.xs),

                Text(
                  '${_selectedColor.label(isArabic: isArabic)} — ${_selectedColor.statLabel(isArabic: isArabic)}',
                  style: textTheme.titleSmall?.copyWith(
                    color: _selectedColor.color,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),

                if (gearState.feedbackMessage != null) ...<Widget>[
                  KomPanelCard(
                    borderColor: AppColors.statusSuccess,
                    startAccentColor: AppColors.statusSuccess,
                    padding: AppSpacing.compactPadding,
                    child: Text(
                      gearState.feedbackMessage!,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.statusSuccess,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                if (gearState.errorMessage != null) ...<Widget>[
                  KomPanelCard(
                    borderColor: AppColors.statusDanger,
                    startAccentColor: AppColors.statusDanger,
                    padding: AppSpacing.compactPadding,
                    child: Text(
                      gearState.errorMessage!,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.statusDanger,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],

                for (int lvl = 1; lvl <= CrystalCatalog.maxLevel; lvl++) ...<Widget>[
                  _CrystalForgeLevelRow(
                    color: _selectedColor,
                    level: lvl,
                    ownedCount: gearState.crystalCount(_selectedColor, lvl),
                    isBusy: gearState.isMutating,
                    isArabic: isArabic,
                    onMergeTap: () => ref
                        .read(gearControllerProvider.notifier)
                        .mergeCrystals(
                          color: _selectedColor,
                          fromLevel: lvl,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CrystalForgeLevelRow extends StatelessWidget {
  const _CrystalForgeLevelRow({
    required this.color,
    required this.level,
    required this.ownedCount,
    required this.isBusy,
    required this.isArabic,
    required this.onMergeTap,
  });

  final CrystalColor color;
  final int level;
  final int ownedCount;
  final bool isBusy;
  final bool isArabic;
  final VoidCallback onMergeTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool canMerge =
        level < CrystalCatalog.maxLevel && ownedCount >= CrystalCatalog.mergeRatio;

    return Container(
      padding: AppSpacing.compactPadding,
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: ownedCount > 0
              ? color.color.withValues(alpha: 0.7)
              : AppColors.borderGoldDark.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            padding: const EdgeInsetsDirectional.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.color.withValues(alpha: 0.16),
              border: Border.all(color: color.color, width: 1.4),
            ),
            child: Builder(
              builder: (BuildContext _) {
                final String? path = CrystalCatalog.assetPath(color, level);
                if (path == null) {
                  return Icon(color.icon, size: 18, color: color.color);
                }
                return Image.asset(
                  path,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      Icon(color.icon, size: 18, color: color.color),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${color.label(isArabic: isArabic)} Lv.$level (${CrystalCatalog.formatPct(color, level)})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                if (level < CrystalCatalog.maxLevel)
                  Text(
                    isArabic
                        ? 'الدمج يرفع التأثير إلى ${CrystalCatalog.formatPct(color, level + 1)}'
                        : 'Merge upgrades to ${CrystalCatalog.formatPct(color, level + 1)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.statusSuccess,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                Text(
                  isArabic ? 'المملوك: ×$ownedCount' : 'Owned: x$ownedCount',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: ownedCount > 0
                          ? AppColors.goldBright
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (level < CrystalCatalog.maxLevel)
            KomSecondaryButton(
              key: Key('merge_crystal_${color.key}_lv$level'),
              label: isArabic ? 'دمج 3<-1' : 'Merge 3->1',
              icon: LucideIcons.arrowUpCircle,
              onPressed: canMerge && !isBusy ? onMergeTap : null,
            )
          else
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: AppColors.goldBright.withValues(alpha: 0.18),
                borderRadius: AppRadii.pillRadius,
              ),
              child: Text(
                isArabic ? 'الحد الأقصى' : 'MAX Lv.6',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
