import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/bank/domain/bank_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BankHistoryList extends StatelessWidget {
  const BankHistoryList({
    required this.records,
    required this.currentUserId,
    required this.isArabic,
    super.key,
  });

  final List<BankTransferRecord> records;
  final String currentUserId;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (records.isEmpty) {
      return KomPanelCard(
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            vertical: AppSpacing.lg,
          ),
          child: Column(
            children: <Widget>[
              const Icon(
                LucideIcons.landmark,
                size: 28,
                color: AppColors.textSecondary,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'لا توجد عمليات تحويل مسجلة بعد.'
                    : 'No bank transfers recorded yet.',
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: records.map((BankTransferRecord record) {
        final bool isOutgoing = record.isOutgoingFor(currentUserId);
        final Color accent =
            isOutgoing ? AppColors.goldBright : AppColors.statusSuccess;
        final String counterpartyName =
            isOutgoing ? record.recipientName : record.senderName;
        final String counterpartyCode =
            isOutgoing ? record.recipientAccountCode : record.senderAccountCode;
        final String directionLabel = isOutgoing
            ? (isArabic ? 'صادر إلى' : 'Sent to')
            : (isArabic ? 'وارد من' : 'Received from');
        final String amountText = isOutgoing
            ? '- ${NumberFormatter.full(record.grossAmount)}'
            : '+ ${NumberFormatter.full(record.netAmount)}';

        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
          child: KomPanelCard(
            startAccentColor: accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withValues(alpha: 0.14),
                        border: Border.all(color: accent.withValues(alpha: 0.6)),
                      ),
                      child: Icon(
                        isOutgoing
                            ? LucideIcons.arrowUpRight
                            : LucideIcons.arrowDownLeft,
                        size: 18,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '$directionLabel $counterpartyName',
                            style: textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            counterpartyCode,
                            style: AppTypography.coordinates.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      amountText,
                      style: AppTypography.counterSmall.copyWith(
                        color: accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'الصافي: ${NumberFormatter.full(record.netAmount)} | حرق: ${NumberFormatter.full(record.taxBurned)}'
                          : 'Net: ${NumberFormatter.full(record.netAmount)} | Burned: ${NumberFormatter.full(record.taxBurned)}',
                      style: AppTypography.tabular(textTheme.bodySmall!),
                    ),
                    Text(
                      _formatUtcTimestamp(record.createdAtUtc),
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (record.note != null &&
                    record.note!.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    record.note!,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  static String _formatUtcTimestamp(DateTime dt) {
    final DateTime u = dt.toUtc();
    final String y = u.year.toString().padLeft(4, '0');
    final String m = u.month.toString().padLeft(2, '0');
    final String d = u.day.toString().padLeft(2, '0');
    final String h = u.hour.toString().padLeft(2, '0');
    final String min = u.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min UTC';
  }
}
