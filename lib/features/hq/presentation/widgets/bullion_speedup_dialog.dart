import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Future<bool> showBullionSpeedupConfirmDialog(
  BuildContext context, {
  required bool isArabic,
  required String actionTitle,
  required int bullionCost,
  required int bullionBalance,
  String? dialogTitle,
  Key confirmButtonKey = const Key('confirm_bullion_speedup_button'),
}) async {
  if (bullionCost <= 0) {
    return true;
  }

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      final TextTheme textTheme = Theme.of(dialogContext).textTheme;
      return AlertDialog(
        backgroundColor: AppColors.hudPanelElevated,
        title: Row(
          children: <Widget>[
            const Icon(
              LucideIcons.zap,
              color: AppColors.goldBright,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                dialogTitle ??
                    (isArabic
                        ? 'تأكيد الإنهاء الفوري'
                        : 'Confirm Instant Finish'),
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              actionTitle,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isArabic
                  ? 'التكلفة: ${NumberFormatter.full(bullionCost)} سبيكة ذهبية (رصيدك: ${NumberFormatter.full(bullionBalance)})'
                  : 'Cost: ${NumberFormatter.full(bullionCost)} Bullion (Balance: ${NumberFormatter.full(bullionBalance)})',
              style: AppTypography.tabular(
                textTheme.labelMedium!.copyWith(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          KomPrimaryButton(
            key: confirmButtonKey,
            label: isArabic
                ? 'صرف $bullionCost سبيكة'
                : 'Spend $bullionCost Bullion',
            icon: LucideIcons.zap,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      );
    },
  );

  return confirmed == true;
}
