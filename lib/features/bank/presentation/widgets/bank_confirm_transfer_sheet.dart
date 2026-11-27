import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/bank/application/bank_controller.dart';
import 'package:kom/features/bank/domain/bank_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BankConfirmTransferSheet extends ConsumerWidget {
  const BankConfirmTransferSheet({
    required this.recipientAccountCode,
    required this.breakdown,
    this.recipientPreview,
    this.note,
    super.key,
  });

  final String recipientAccountCode;
  final BankTaxBreakdown breakdown;
  final BankRecipientPreview? recipientPreview;
  final String? note;

  static Future<bool?> show(
    BuildContext context, {
    required String recipientAccountCode,
    required BankTaxBreakdown breakdown,
    BankRecipientPreview? recipientPreview,
    String? note,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) {
        return BankConfirmTransferSheet(
          recipientAccountCode: recipientAccountCode,
          breakdown: breakdown,
          recipientPreview: recipientPreview,
          note: note,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final BankState bankState = ref.watch(bankControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BankRecipientPreview? preview = recipientPreview;
    final String recipientLabel = preview != null
        ? '${preview.displayName} (${preview.accountCode})'
        : recipientAccountCode.trim().toUpperCase();

    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.landmark,
                  size: 20,
                  color: AppColors.goldBright,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'مراجعة وتأكيد التحويل'
                        : 'Confirm Bank Transfer',
                    style: textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.hudPanelDark,
                borderRadius: AppRadii.cardRadius,
                border: Border.all(
                  color: AppColors.borderGoldDark.withValues(alpha: 0.7),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _SummaryRow(
                    label: isArabic ? 'المستلم' : 'Recipient',
                    value: recipientLabel,
                    valueColor: AppColors.textPrimary,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _SummaryRow(
                    label: isArabic ? 'المبلغ المخصوم' : 'Gross Deducted',
                    value:
                        '${NumberFormatter.full(breakdown.grossAmount)} ${isArabic ? 'كاش' : 'Cash'}',
                    valueColor: AppColors.textPrimary,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _SummaryRow(
                    label: isArabic
                        ? 'ضريبة الحرق (${breakdown.taxPercentText})'
                        : 'Burn Tax (${breakdown.taxPercentText})',
                    value:
                        '- ${NumberFormatter.full(breakdown.taxBurned)} ${isArabic ? 'كاش' : 'Cash'}',
                    valueColor: AppColors.statusWarning,
                  ),
                  const Divider(height: AppSpacing.md),
                  _SummaryRow(
                    label: isArabic ? 'الصافي للمستلم' : 'Net Delivered',
                    value:
                        '${NumberFormatter.full(breakdown.netAmount)} ${isArabic ? 'كاش' : 'Cash'}',
                    valueColor: AppColors.statusSuccess,
                    isBold: true,
                  ),
                  if (note != null && note!.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    _SummaryRow(
                      label: isArabic ? 'الملاحظة' : 'Note',
                      value: note!.trim(),
                      valueColor: AppColors.textSecondary,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: AppColors.neonTechAccent.withValues(alpha: 0.08),
                borderRadius: AppRadii.chipRadius,
                border: Border.all(
                  color: AppColors.neonTechAccent.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.shield,
                    size: 16,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'تُنفذ العملية بمعاملة خادم ذرية مع قفل الحسابات وفحص الجهاز والحد اليومي.'
                          : 'Executed via atomic server lock with idempotency and multi-account verification.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (bankState.errorMessage != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                bankState.errorMessage!,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.statusDanger,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: KomSecondaryButton(
                    label: isArabic ? 'إلغاء' : 'Cancel',
                    onPressed: bankState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  flex: 2,
                  child: KomPrimaryButton(
                    key: const Key('bank_confirm_transfer_button'),
                    label: bankState.isSubmitting
                        ? (isArabic ? 'جارٍ التأكيد...' : 'Processing...')
                        : (isArabic ? 'تأكيد الإرسال' : 'Confirm Send'),
                    icon: LucideIcons.sendHorizontal,
                    isExpanded: true,
                    onPressed: bankState.isSubmitting
                        ? null
                        : () async {
                            final bool ok = await ref
                                .read(bankControllerProvider.notifier)
                                .submitTransfer(
                                  recipientAccountCode: recipientAccountCode,
                                  grossAmount: breakdown.grossAmount,
                                  note: note,
                                );
                            if (ok && context.mounted) {
                              Navigator.of(context).pop(true);
                            }
                          },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: isBold ? textTheme.titleSmall : textTheme.bodySmall,
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTypography.tabular(
              (isBold ? textTheme.titleMedium : textTheme.labelLarge)!.copyWith(
                color: valueColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
