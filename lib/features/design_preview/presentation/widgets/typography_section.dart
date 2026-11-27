import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_metric_counter.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TypographySection extends StatelessWidget {
  const TypographySection({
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
              LucideIcons.type,
              size: 18,
              color: AppColors.goldBright,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                isArabic
                    ? 'الخطوط والأرقام الجدولية — Cairo & Tabular Figures'
                    : 'Typography & Tabular Figures — Cairo',
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                isArabic
                    ? 'ملوك المال — إمبراطورية الأعمال الليلية'
                    : 'Kings of Money — Night Business Empire',
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                isArabic
                    ? 'عنوان رئيسي للقسم ولوحات القيادة الاقتصادية'
                    : 'Section Title & Economic HUD Heading',
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.goldBright,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                isArabic
                    ? 'نص قياسي بخط Cairo يدعم العربية من اليمين إلى اليسار بوضوح تام في شاشات الهواتف.'
                    : 'Standard Cairo body copy designed for high legibility on dark Metropolis surfaces.',
                style: textTheme.bodyMedium,
              ),
              const Divider(),
              Text(
                isArabic
                    ? 'العدادات والأرقام (Tabular Figures)'
                    : 'HUD Counters & Timers (Tabular Figures)',
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.neonTechAccent,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  KomMetricCounter(
                    icon: LucideIcons.coins,
                    label: isArabic ? 'الكاش' : 'Cash',
                    value: '1,250,840',
                    iconColor: AppColors.goldBright,
                    valueStyle: AppTypography.counterMedium.copyWith(
                      color: AppColors.goldBright,
                    ),
                  ),
                  KomMetricCounter(
                    icon: LucideIcons.gem,
                    label: isArabic ? 'السبائك' : 'Bullion',
                    value: '4,920',
                    iconColor: AppColors.goldPrimary,
                    valueStyle: AppTypography.counterMedium,
                  ),
                  KomMetricCounter(
                    icon: LucideIcons.clock,
                    label: isArabic ? 'المؤقت' : 'Timer',
                    value: '04:18:52',
                    iconColor: AppColors.goldBright,
                    valueStyle: AppTypography.timer,
                  ),
                  KomMetricCounter(
                    icon: LucideIcons.compass,
                    label: isArabic ? 'الإحداثيات' : 'Coordinates',
                    value: '(X: 412, Y: 809)',
                    iconColor: AppColors.neonTechAccent,
                    valueStyle: AppTypography.coordinates,
                  ),
                  KomMetricCounter(
                    icon: LucideIcons.shield,
                    label: isArabic ? 'القوة' : 'Power',
                    value: '128,450',
                    iconColor: AppColors.goldPrimary,
                    valueStyle: AppTypography.powerScore,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
