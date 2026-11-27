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

class MaintenanceGateDialog extends ConsumerStatefulWidget {
  const MaintenanceGateDialog({
    required this.settings,
    required this.deviceId,
    required this.liveKickTriggered,
    required this.isArabic,
    required this.onRetry,
    super.key,
  });

  final SystemSettings settings;
  final String deviceId;
  final bool liveKickTriggered;
  final bool isArabic;
  final VoidCallback onRetry;

  @override
  ConsumerState<MaintenanceGateDialog> createState() =>
      _MaintenanceGateDialogState();
}

class _MaintenanceGateDialogState extends ConsumerState<MaintenanceGateDialog> {
  Timer? _countdownTimer;
  bool _autoRetried = false;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final DateTime? endsAt = widget.settings.maintenanceEndsAt;
      if (endsAt != null && !_autoRetried) {
        final Duration remaining =
            ref.read(serverTimeProvider.notifier).remainingUntil(endsAt);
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
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _copyDeviceId() async {
    await Clipboard.setData(ClipboardData(text: widget.deviceId));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            widget.isArabic
                ? 'تم نسخ معرف الجهاز للحافظة'
                : 'Device ID copied to clipboard',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime? endsAt = widget.settings.maintenanceEndsAt;
    final Duration remaining = endsAt == null
        ? Duration.zero
        : ref.read(serverTimeProvider.notifier).remainingUntil(endsAt);

    final String message = widget.settings.maintenanceMessage ??
        (widget.isArabic
            ? 'تجري حالياً أعمال صيانة مجدولة لتطوير الخوادم وتأمين البيانات.'
            : 'Scheduled server maintenance is currently in progress.');

    return KomPanelCard(
      elevated: true,
      borderColor: AppColors.statusWarning,
      startAccentColor: AppColors.statusWarning,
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
                  color: AppColors.statusWarning.withValues(alpha: 0.16),
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                    color: AppColors.statusWarning.withValues(alpha: 0.65),
                  ),
                ),
                child: const Icon(
                  LucideIcons.wrench,
                  color: AppColors.statusWarning,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      widget.isArabic ? 'وضع الصيانة' : 'Maintenance Mode',
                      style: textTheme.titleLarge,
                    ),
                    if (widget.liveKickTriggered)
                      Text(
                        widget.isArabic
                            ? 'تم قطع الجلسة لحماية أرصدة الحساب'
                            : 'Session paused for live maintenance',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.statusWarning,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            message,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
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
                  widget.isArabic
                      ? 'الوقت المتبقي للعودة'
                      : 'Estimated Return Countdown',
                  style: textTheme.labelMedium,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  endsAt == null
                      ? (widget.isArabic ? 'قريباً' : 'Shortly')
                      : formatCountdown(remaining, isArabic: widget.isArabic),
                  style: AppTypography.timer.copyWith(fontSize: 22),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: AppColors.bgNightSky.withValues(alpha: 0.6),
              borderRadius: AppRadii.chipRadius,
              border: Border.all(
                color: AppColors.borderGoldDark.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.isArabic ? 'معرف الجهاز' : 'Device ID',
                        style: textTheme.labelSmall,
                      ),
                      Text(
                        widget.deviceId,
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip:
                      widget.isArabic ? 'نسخ معرف الجهاز' : 'Copy Device ID',
                  onPressed: _copyDeviceId,
                  icon: const Icon(LucideIcons.copy, size: 18),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KomPrimaryButton(
            label: widget.isArabic ? 'إعادة المحاولة' : 'Retry Connection',
            icon: LucideIcons.refreshCw,
            isExpanded: true,
            onPressed: widget.onRetry,
          ),
        ],
      ),
    );
  }
}
