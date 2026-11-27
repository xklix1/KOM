import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BanGateDialog extends ConsumerStatefulWidget {
  const BanGateDialog({
    required this.info,
    required this.liveKickTriggered,
    required this.isArabic,
    required this.onRetry,
    super.key,
  });

  final BanGateInfo info;
  final bool liveKickTriggered;
  final bool isArabic;
  final VoidCallback onRetry;

  @override
  ConsumerState<BanGateDialog> createState() => _BanGateDialogState();
}

class _BanGateDialogState extends ConsumerState<BanGateDialog> {
  Timer? _timer;
  bool _autoRetried = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final DateTime? expiresAt = widget.info.sanction.expiresAt;
      if (expiresAt != null && !_autoRetried) {
        final Duration remaining =
            ref.read(serverTimeProvider.notifier).remainingUntil(expiresAt);
        if (remaining == Duration.zero) {
          _autoRetried = true;
          widget.onRetry();
          return;
        }
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copyAccountNumber() async {
    final String textToCopy =
        '${widget.info.accountCode} (${widget.info.accountId})';
    await Clipboard.setData(ClipboardData(text: textToCopy));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            widget.isArabic
                ? 'تم نسخ رقم الحساب للدعم الفني'
                : 'Account ID copied for support',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerSanction sanction = widget.info.sanction;
    final DateTime? expiresAt = sanction.expiresAt;
    final Duration remaining = expiresAt == null
        ? Duration.zero
        : ref.read(serverTimeProvider.notifier).remainingUntil(expiresAt);

    return KomPanelCard(
      elevated: true,
      borderColor: AppColors.statusDanger,
      startAccentColor: AppColors.statusDanger,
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
                    color: AppColors.statusDanger.withValues(alpha: 0.7),
                  ),
                ),
                child: const Icon(
                  LucideIcons.shieldAlert,
                  color: AppColors.statusDanger,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      widget.isArabic
                          ? 'الحساب محظور من الدخول'
                          : 'Account Suspended',
                      style: textTheme.titleLarge,
                    ),
                    if (widget.liveKickTriggered)
                      Text(
                        widget.isArabic
                            ? 'تم إنهاء الجلسة فوراً بقرار إداري'
                            : 'Session terminated immediately by moderation',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.statusDanger,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.bgCityGround,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: AppColors.statusDanger.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.isArabic ? 'سبب العقوبة' : 'Reason',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusDanger,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  sanction.reason,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.bgCityGround,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: AppColors.borderGoldDark.withValues(alpha: 0.55),
              ),
            ),
            child: Column(
              children: <Widget>[
                Text(
                  widget.isArabic ? 'المدة المتبقية' : 'Remaining Duration',
                  style: textTheme.labelMedium,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  expiresAt == null
                      ? (widget.isArabic ? 'حظر دائم' : 'Permanent Ban')
                      : formatCountdown(remaining, isArabic: widget.isArabic),
                  style: AppTypography.timer.copyWith(
                    fontSize: 20,
                    color: AppColors.statusDanger,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.bgNightSky.withValues(alpha: 0.7),
              borderRadius: AppRadii.chipRadius,
              border: Border.all(
                color: AppColors.borderGoldDark.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.isArabic ? 'رقم الحساب المرجعي' : 'Account Reference',
                  style: textTheme.labelSmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  widget.info.accountCode,
                  style: AppTypography.counterSmall.copyWith(
                    color: AppColors.goldBright,
                  ),
                ),
                Text(
                  widget.info.accountId,
                  style: AppTypography.tabular(
                    textTheme.labelSmall!,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KomPrimaryButton(
            label: widget.isArabic ? 'نسخ رقم الحساب' : 'Copy Account ID',
            icon: LucideIcons.copy,
            isExpanded: true,
            onPressed: _copyAccountNumber,
          ),
          if (expiresAt != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            KomSecondaryButton(
              label: widget.isArabic ? 'تحقق مجدداً' : 'Check Again',
              icon: LucideIcons.refreshCw,
              isExpanded: true,
              onPressed: widget.onRetry,
            ),
          ],
        ],
      ),
    );
  }
}
