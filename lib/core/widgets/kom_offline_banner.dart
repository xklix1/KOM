import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class KomOfflineBanner extends StatelessWidget {
  const KomOfflineBanner({
    super.key,
    this.message,
  });

  final String? message;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String displayMessage = message ??
        (isArabic
            ? 'لا يوجد اتصال بالخادم — الوضع غير المتصل'
            : 'No server connection — Offline mode');

    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.statusDanger.withValues(alpha: 0.16),
        border: Border(
          bottom: BorderSide(
            color: AppColors.statusDanger.withValues(alpha: 0.7),
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            LucideIcons.wifiOff,
            size: 16,
            color: AppColors.statusDanger,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              displayMessage,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
