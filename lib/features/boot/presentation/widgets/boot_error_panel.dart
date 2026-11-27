import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BootErrorPanel extends StatelessWidget {
  const BootErrorPanel({
    required this.isConfigurationMissing,
    required this.isArabic,
    required this.onRetry,
    super.key,
    this.details,
  });

  final bool isConfigurationMissing;
  final bool isArabic;
  final VoidCallback onRetry;
  final String? details;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return KomPanelCard(
      elevated: true,
      borderColor: isConfigurationMissing
          ? AppColors.statusWarning
          : AppColors.statusDanger,
      startAccentColor: isConfigurationMissing
          ? AppColors.statusWarning
          : AppColors.statusDanger,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
                decoration: BoxDecoration(
                  color: AppColors.statusDanger.withValues(alpha: 0.16),
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                    color: AppColors.statusDanger.withValues(alpha: 0.65),
                  ),
                ),
                child: Icon(
                  isConfigurationMissing
                      ? LucideIcons.keyRound
                      : LucideIcons.serverOff,
                  color: isConfigurationMissing
                      ? AppColors.statusWarning
                      : AppColors.statusDanger,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  isConfigurationMissing
                      ? (isArabic
                          ? 'إعدادات البيئة غير مهيأة'
                          : 'Environment Not Configured')
                      : (isArabic ? 'تعذر الاتصال بالخادم' : 'Connection Error'),
                  style: textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            isConfigurationMissing
                ? (isArabic
                    ? 'يرجى تشغيل التطبيق مع تمرير متغيرات Supabase عبر --dart-define=SUPABASE_URL و --dart-define=SUPABASE_ANON_KEY دون حفظ أي مفاتيح داخل الكود.'
                    : 'Run the app with --dart-define=SUPABASE_URL and --dart-define=SUPABASE_ANON_KEY.')
                : (isArabic
                    ? 'تعذر التحقق من بوابة اللعبة. تأكد من اتصال الإنترنت ثم أعد المحاولة.'
                    : 'Could not reach the game gatekeeper. Check your internet connection and retry.'),
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textPrimary),
          ),
          if (details != null && details!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: AppColors.bgNightSky.withValues(alpha: 0.7),
                borderRadius: AppRadii.chipRadius,
              ),
              child: Text(
                details!,
                style: AppTypography.tabular(textTheme.labelSmall!),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          if (!isConfigurationMissing) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            KomPrimaryButton(
              label: isArabic ? 'إعادة المحاولة' : 'Retry',
              icon: LucideIcons.refreshCw,
              isExpanded: true,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}
