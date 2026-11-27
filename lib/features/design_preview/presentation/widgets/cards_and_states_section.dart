import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CardsAndStatesSection extends StatelessWidget {
  const CardsAndStatesSection({
    required this.isArabic,
    super.key,
  });

  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(
              LucideIcons.building,
              size: 18,
              color: AppColors.goldBright,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                isArabic
                    ? 'البطاقات والحالات والهيكل العظمي للتحميل'
                    : 'Cards, Status Chips & Dark Skeletons',
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        KomPanelCard(
          elevated: true,
          startAccentColor: AppColors.goldPrimary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'الشركة الأم — المستوى 1'
                          : 'Parent Company — Level 1',
                      style: textTheme.titleLarge,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.goldPrimary.withValues(alpha: 0.16),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(color: AppColors.borderGoldDark),
                    ),
                    child: Text(
                      isArabic ? 'الفئة 1' : 'Tier 1',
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
                isArabic
                    ? 'بطاقة HUD مرتفعة مع إطار ذهبي داكن وشريط اتجاهي متوافق مع RTL.'
                    : 'Elevated HUD card with dark gold border and directional start accent.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  _StatusBadge(
                    icon: LucideIcons.circleCheck,
                    label: isArabic ? 'نشط' : 'Active',
                    color: AppColors.statusSuccess,
                  ),
                  _StatusBadge(
                    icon: LucideIcons.triangleAlert,
                    label: isArabic ? 'تحذير' : 'Warning',
                    color: AppColors.statusWarning,
                  ),
                  _StatusBadge(
                    icon: LucideIcons.circleX,
                    label: isArabic ? 'خطر' : 'Danger',
                    color: AppColors.statusDanger,
                  ),
                  _StatusBadge(
                    icon: LucideIcons.info,
                    label: isArabic ? 'معلومة' : 'Info',
                    color: AppColors.statusInfo,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                isArabic ? 'حقل إدخال قياسي' : 'Themed Input Field',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    color: AppColors.goldPrimary,
                  ),
                  hintText: isArabic
                      ? 'ابحث باسم الشركة أو الإحداثيات...'
                      : 'Search by company name or coordinates...',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          isArabic
              ? 'هيكل التحميل الداكن (Shimmer Skeleton)'
              : 'Dark Shimmer Skeleton Loader',
          style: textTheme.labelLarge?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xs),
        const KomSkeletonCard(),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}
