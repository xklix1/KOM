import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/bank/domain/bank_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BankBalanceLimitsCard extends StatelessWidget {
  const BankBalanceLimitsCard({
    required this.summary,
    required this.serverNowUtc,
    required this.isArabic,
    super.key,
  });

  final BankAccountSummary summary;
  final DateTime serverNowUtc;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BankTransferRules rules = summary.rules;
    final Duration cooldown = summary.cooldownRemainingAt(serverNowUtc);
    final DateTime? freezeExpiry = summary.freezeExpiresAtUtc;
    final Duration freezeRemaining = freezeExpiry != null
        ? freezeExpiry.toUtc().difference(serverNowUtc.toUtc())
        : Duration.zero;
    final double dailySendRatio = rules.dailySendCap <= 0
        ? 1.0
        : (summary.dailySentAmount / rules.dailySendCap).clamp(0.0, 1.0);

    return KomPanelCard(
      elevated: true,
      startAccentColor: AppColors.goldPrimary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isArabic ? 'رصيد الكاش المتاح' : 'Available Cash Balance',
                      style: textTheme.labelMedium,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: <Widget>[
                        const Icon(
                          LucideIcons.coins,
                          size: 20,
                          color: AppColors.statusSuccess,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            NumberFormatter.full(summary.profile.cash),
                            style: AppTypography.counterLarge.copyWith(
                              color: AppColors.goldBright,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Material(
                color: AppColors.bgCityGround,
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.buttonRadius,
                  side: BorderSide(color: AppColors.borderGoldDark),
                ),
                child: InkWell(
                  key: const Key('bank_copy_account_code'),
                  borderRadius: AppRadii.buttonRadius,
                  onTap: () {
                    Clipboard.setData(
                      ClipboardData(text: summary.profile.accountCode),
                    );
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            isArabic
                                ? 'تم نسخ رقم الحساب: ${summary.profile.accountCode}'
                                : 'Account code copied: ${summary.profile.accountCode}',
                          ),
                        ),
                      );
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 6,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            isArabic ? 'رقم حسابك' : 'Your Code',
                            style: textTheme.labelSmall?.copyWith(fontSize: 10),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                summary.profile.accountCode,
                                style: AppTypography.coordinates.copyWith(
                                  color: AppColors.goldBright,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                LucideIcons.copy,
                                size: 13,
                                color: AppColors.goldBright,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (!rules.isEnabled) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            _StatusNoticeBox(
              icon: LucideIcons.lock,
              color: AppColors.statusDanger,
              title: isArabic
                  ? 'خدمة التحويلات متوقفة مؤقتاً من الإدارة'
                  : 'Bank transfers are currently disabled',
            ),
          ],
          if (summary.isFrozen) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            _StatusNoticeBox(
              icon: LucideIcons.shieldAlert,
              color: AppColors.statusDanger,
              title: isArabic ? 'الحساب مجمد عن التحويلات' : 'Transfers Frozen',
              subtitle: freezeRemaining > Duration.zero
                  ? '${summary.freezeReason ?? ''} (${formatCountdown(freezeRemaining, isArabic: isArabic)})'
                  : summary.freezeReason,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              _RuleBadge(
                passed: summary.meetsAgeRequirement,
                icon: summary.meetsAgeRequirement
                    ? LucideIcons.circleCheck
                    : LucideIcons.clock,
                label: isArabic
                    ? 'عمر الحساب: ${summary.accountAgeHours}/${rules.minAccountAgeHours} س'
                    : 'Age: ${summary.accountAgeHours}/${rules.minAccountAgeHours}h',
              ),
              _RuleBadge(
                passed: summary.meetsHqRequirement,
                icon: summary.meetsHqRequirement
                    ? LucideIcons.circleCheck
                    : LucideIcons.building2,
                label: isArabic
                    ? 'الشركة الأم: ${summary.profile.hqLevel}/${rules.minHqLevel}'
                    : 'HQ: Lv.${summary.profile.hqLevel}/${rules.minHqLevel}',
              ),
              if (cooldown > Duration.zero)
                _RuleBadge(
                  passed: false,
                  isWarning: true,
                  icon: LucideIcons.clock,
                  label: isArabic
                      ? 'التهدئة: ${formatCountdown(cooldown, isArabic: true)}'
                      : 'Cooldown: ${formatCountdown(cooldown, isArabic: false)}',
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                isArabic ? 'حد الإرسال اليومي' : 'Daily Send Cap',
                style: textTheme.labelMedium,
              ),
              Text(
                '${NumberFormatter.compact(summary.dailySendRemaining)} / ${NumberFormatter.compact(rules.dailySendCap)}',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: AppRadii.pillRadius,
            child: LinearProgressIndicator(
              value: dailySendRatio,
              minHeight: 6,
              backgroundColor: AppColors.bgNightSky,
              color: summary.dailySendRemaining > 0
                  ? AppColors.goldPrimary
                  : AppColors.statusDanger,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: _CompactStatTile(
                  icon: LucideIcons.sendHorizontal,
                  iconColor: AppColors.neonTechAccent,
                  label: isArabic ? 'العمليات المتبقية' : 'Ops Left',
                  value:
                      '${summary.dailyCountRemaining}/${rules.dailyTransferCountLimit}',
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _CompactStatTile(
                  icon: LucideIcons.flame,
                  iconColor: AppColors.statusWarning,
                  label: isArabic ? 'ضريبة الحرق' : 'Burn Tax',
                  value: rules.taxPercentText,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _CompactStatTile(
                  icon: LucideIcons.arrowDownLeft,
                  iconColor: AppColors.statusSuccess,
                  label: isArabic ? 'متبقي للاستلام' : 'Receive Left',
                  value: NumberFormatter.compact(summary.dailyReceiveRemaining),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusNoticeBox extends StatelessWidget {
  const _StatusNoticeBox({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: textTheme.labelMedium?.copyWith(color: color),
                ),
                if (subtitle != null && subtitle!.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTypography.tabular(
                      textTheme.bodySmall!.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleBadge extends StatelessWidget {
  const _RuleBadge({
    required this.passed,
    required this.icon,
    required this.label,
    this.isWarning = false,
  });

  final bool passed;
  final bool isWarning;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final Color color = passed
        ? AppColors.statusSuccess
        : (isWarning ? AppColors.statusWarning : AppColors.statusDanger);

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: AppColors.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactStatTile extends StatelessWidget {
  const _CompactStatTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.bgCityGround,
        borderRadius: AppRadii.chipRadius,
        border: Border.all(
          color: AppColors.borderGoldDark.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 13, color: iconColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(fontSize: 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.counterSmall.copyWith(
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
