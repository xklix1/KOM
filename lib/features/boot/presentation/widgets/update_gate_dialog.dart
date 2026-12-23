import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateGateDialog extends StatelessWidget {
  const UpdateGateDialog({
    required this.info,
    required this.isArabic,
    required this.onSkipOptional,
    super.key,
  });

  final UpdateGateInfo info;
  final bool isArabic;
  final VoidCallback onSkipOptional;

  bool get _isTelegramUrl {
    final String lower = (info.storeUrl ?? '').trim().toLowerCase();
    return lower.contains('t.me/') ||
        lower.contains('telegram.me/') ||
        lower.contains('telegram.org/') ||
        lower.startsWith('tg://');
  }

  Future<void> _openStoreUrl(BuildContext context) async {
    final String? rawUrl = info.storeUrl?.trim();
    final Uri? uri =
        (rawUrl == null || rawUrl.isEmpty) ? null : Uri.tryParse(rawUrl);
    if (uri != null) {
      try {
        final bool launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) {
          return;
        }
      } catch (_) {
        // Fall through to helpful fallback snackbar.
      }
    }
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            _isTelegramUrl
                ? (isArabic
                    ? 'يرجى فتح قناة إمبراطورية العرب على تليجرام لتحميل التحديث الجديد.'
                    : 'Please open the Arab Empire Telegram channel to download the latest update.')
                : (isArabic
                    ? 'يرجى تحديث التطبيق من رابط التحديث الرسمي.'
                    : 'Please update the app from the official update link.'),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color accentColor =
        info.isForced ? AppColors.statusDanger : AppColors.goldPrimary;
    final String platformName = _isTelegramUrl
        ? (isArabic
            ? 'قناة إمبراطورية العرب — تليجرام'
            : 'Arab Empire — Telegram Channel')
        : info.isIos
            ? (isArabic ? 'متجر آيفون (App Store)' : 'iOS (App Store)')
            : (isArabic ? 'متجر أندرويد (Google Play)' : 'Android (Google Play)');

    return KomPanelCard(
      elevated: true,
      borderColor: accentColor,
      startAccentColor: accentColor,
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
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.65),
                  ),
                ),
                child: Icon(
                  LucideIcons.download,
                  color: accentColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      info.isForced
                          ? (isArabic ? 'تحديث إجباري' : 'Required Update')
                          : (isArabic ? 'تحديث جديد متاح' : 'Update Available'),
                      style: textTheme.titleLarge,
                    ),
                    Text(
                      platformName,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.neonTechAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            info.isForced
                ? (isArabic
                    ? 'نسخة التطبيق الحالية لم تعد مدعومة. يرجى التحديث للمتابعة بأمان.'
                    : 'Your app version is no longer supported. Please update to continue.')
                : (isArabic
                    ? 'يتوفر إصدار أحدث يتضمن تحسينات في الأداء والاستقرار.'
                    : 'A newer version with performance improvements is available.'),
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.bgCityGround,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: AppColors.borderGoldDark.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic ? 'الإصدار الحالي' : 'Current',
                        style: textTheme.labelSmall,
                      ),
                      Text(
                        info.currentVersion,
                        style: AppTypography.counterSmall,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        info.isForced
                            ? (isArabic ? 'الحد الأدنى' : 'Minimum')
                            : (isArabic ? 'الإصدار الأحدث' : 'Latest'),
                        style: textTheme.labelSmall,
                      ),
                      Text(
                        info.targetVersion,
                        style: AppTypography.counterSmall.copyWith(
                          color: AppColors.goldBright,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KomPrimaryButton(
            label: _isTelegramUrl
                ? (isArabic
                    ? 'تحميل التحديث من تليجرام'
                    : 'Download Update on Telegram')
                : (isArabic ? 'تحديث الآن' : 'Update Now'),
            icon: _isTelegramUrl ? LucideIcons.send : LucideIcons.download,
            isExpanded: true,
            onPressed: () => _openStoreUrl(context),
          ),
          if (!info.isForced) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            KomSecondaryButton(
              label: isArabic ? 'لاحقاً' : 'Later',
              icon: LucideIcons.arrowRight,
              isExpanded: true,
              onPressed: onSkipOptional,
            ),
          ],
        ],
      ),
    );
  }
}
