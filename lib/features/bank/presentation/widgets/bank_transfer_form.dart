import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/bank/domain/bank_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BankTransferForm extends StatelessWidget {
  const BankTransferForm({
    required this.summary,
    required this.serverNowUtc,
    required this.isLookingUp,
    required this.isSubmitting,
    required this.isArabic,
    required this.recipientCodeController,
    required this.amountController,
    required this.noteController,
    required this.onRecipientChanged,
    required this.onAmountChanged,
    required this.onNoteChanged,
    required this.onLookupRecipient,
    required this.onSelectQuickAmount,
    required this.onReviewTransfer,
    this.recipientPreview,
    super.key,
  });

  final BankAccountSummary summary;
  final BankRecipientPreview? recipientPreview;
  final DateTime serverNowUtc;
  final bool isLookingUp;
  final bool isSubmitting;
  final bool isArabic;
  final TextEditingController recipientCodeController;
  final TextEditingController amountController;
  final TextEditingController noteController;
  final ValueChanged<String> onRecipientChanged;
  final ValueChanged<String> onAmountChanged;
  final ValueChanged<String> onNoteChanged;
  final VoidCallback onLookupRecipient;
  final ValueChanged<int> onSelectQuickAmount;
  final VoidCallback onReviewTransfer;

  int get _parsedAmount => int.tryParse(amountController.text.trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BankTransferRules rules = summary.rules;
    final int amount = _parsedAmount;
    final BankTaxBreakdown breakdown = rules.calculateBreakdown(amount);
    final String cleanCode = recipientCodeController.text.trim().toUpperCase();
    final BankRecipientPreview? preview = recipientPreview;
    final bool previewMatches =
        preview != null && preview.accountCode.toUpperCase() == cleanCode;

    final int maxAllowedAmount = <int>[
      summary.profile.cash,
      rules.maxSingleTransferAmount,
      summary.dailySendRemaining,
    ].reduce((int a, int b) => a < b ? a : b);

    final String? validationHint = _validationMessage(
      amount: amount,
      cleanCode: cleanCode,
      preview: previewMatches ? preview : null,
      breakdown: breakdown,
    );

    final bool canReview = !isSubmitting &&
        summary.canSendAt(serverNowUtc) &&
        cleanCode.isNotEmpty &&
        validationHint == null;

    return KomPanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            isArabic ? 'رقم حساب المستلم' : 'Recipient Account Code',
            style: textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('bank_recipient_code_field'),
                  controller: recipientCodeController,
                  enabled: !isSubmitting,
                  textDirection: TextDirection.ltr,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: onRecipientChanged,
                  decoration: const InputDecoration(
                    hintText: 'KOM-XXXXXXXX',
                    prefixIcon: Icon(
                      LucideIcons.search,
                      size: 18,
                      color: AppColors.neonTechAccent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              KomSecondaryButton(
                key: const Key('bank_lookup_recipient_button'),
                label: isLookingUp
                    ? (isArabic ? 'فحص...' : 'Checking...')
                    : (isArabic ? 'تحقق' : 'Verify'),
                icon: LucideIcons.userCheck,
                onPressed: isLookingUp || isSubmitting ? null : onLookupRecipient,
              ),
            ],
          ),
          if (previewMatches) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            _RecipientPreviewCard(preview: preview, isArabic: isArabic),
          ],
          const SizedBox(height: AppSpacing.md),
          Text(
            isArabic ? 'المبلغ المراد تحويله' : 'Transfer Amount',
            style: textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            key: const Key('bank_amount_field'),
            controller: amountController,
            enabled: !isSubmitting,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            style: AppTypography.counterMedium,
            onChanged: onAmountChanged,
            decoration: InputDecoration(
              hintText: '${rules.minTransferAmount} - ${NumberFormatter.full(rules.maxSingleTransferAmount)}',
              prefixIcon: const Icon(
                LucideIcons.coins,
                size: 18,
                color: AppColors.goldBright,
              ),
              suffixText: isArabic ? 'كاش' : 'Cash',
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final int preset in <int>[1000, 5000, 25000])
                _QuickAmountChip(
                  label: NumberFormatter.compact(preset),
                  onTap: isSubmitting ? null : () => onSelectQuickAmount(preset),
                ),
              _QuickAmountChip(
                label: isArabic ? 'الحد الأقصى' : 'MAX',
                highlighted: true,
                onTap: isSubmitting || maxAllowedAmount < rules.minTransferAmount
                    ? null
                    : () => onSelectQuickAmount(maxAllowedAmount),
              ),
            ],
          ),
          if (amount > 0) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.bgCityGround,
                borderRadius: AppRadii.cardRadius,
                border: Border.all(
                  color: AppColors.borderGoldDark.withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                children: <Widget>[
                  _BreakdownRow(
                    label: isArabic ? 'المبلغ المخصوم' : 'Gross Deducted',
                    value: NumberFormatter.full(breakdown.grossAmount),
                    valueColor: AppColors.textPrimary,
                  ),
                  const SizedBox(height: 6),
                  _BreakdownRow(
                    label: isArabic
                        ? 'ضريبة الحرق (${breakdown.taxPercentText})'
                        : 'Burn Tax (${breakdown.taxPercentText})',
                    value: '- ${NumberFormatter.full(breakdown.taxBurned)}',
                    valueColor: AppColors.statusWarning,
                  ),
                  const Divider(height: AppSpacing.md),
                  _BreakdownRow(
                    label: isArabic ? 'الصافي للمستلم' : 'Net Delivered',
                    value: NumberFormatter.full(breakdown.netAmount),
                    valueColor: AppColors.statusSuccess,
                    isBold: true,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Text(
            isArabic ? 'ملاحظة (اختياري)' : 'Note (Optional)',
            style: textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            key: const Key('bank_note_field'),
            controller: noteController,
            enabled: !isSubmitting,
            maxLength: 120,
            onChanged: onNoteChanged,
            decoration: InputDecoration(
              counterText: '${noteController.text.trim().length}/120',
              hintText: isArabic
                  ? 'مثال: دفعة توريد أو دعم مشروع...'
                  : 'e.g. Supply settlement or project funding...',
            ),
          ),
          if (validationHint != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              validationHint,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.statusWarning,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          KomPrimaryButton(
            key: const Key('bank_review_transfer_button'),
            label: isArabic
                ? 'مراجعة وتأكيد التحويل'
                : 'Review & Confirm Transfer',
            icon: LucideIcons.sendHorizontal,
            isExpanded: true,
            onPressed: canReview ? onReviewTransfer : null,
          ),
        ],
      ),
    );
  }

  String? _validationMessage({
    required int amount,
    required String cleanCode,
    required BankRecipientPreview? preview,
    required BankTaxBreakdown breakdown,
  }) {
    final BankTransferRules rules = summary.rules;
    if (!rules.isEnabled) {
      return isArabic
          ? 'خدمة التحويلات متوقفة مؤقتاً.'
          : 'Transfers are temporarily disabled.';
    }
    if (summary.isFrozen) {
      return isArabic
          ? 'الحساب مجمد عن إجراء التحويلات.'
          : 'Account transfers are currently frozen.';
    }
    if (!summary.meetsAgeRequirement) {
      return isArabic
          ? 'يتطلب التحويل مرور ${rules.minAccountAgeHours} ساعة على إنشاء الحساب.'
          : 'Account must be at least ${rules.minAccountAgeHours}h old.';
    }
    if (!summary.meetsHqRequirement) {
      return isArabic
          ? 'يتطلب التحويل وصول الشركة الأم إلى المستوى ${rules.minHqLevel}.'
          : 'Requires Parent HQ Level ${rules.minHqLevel}.';
    }
    if (summary.cooldownRemainingAt(serverNowUtc) > Duration.zero) {
      return isArabic
          ? 'يرجى انتظار انتهاء فترة التهدئة الحالية.'
          : 'Please wait for the active cooldown to finish.';
    }
    if (summary.dailyCountRemaining <= 0) {
      return isArabic
          ? 'استهلكت الحد اليومي لعدد التحويلات.'
          : 'Daily transfer count limit reached.';
    }
    if (preview != null) {
      if (preview.isSameDevice) {
        return isArabic
            ? 'لا يمكن التحويل بين حسابات مرتبطة بنفس الجهاز.'
            : 'Transfers to accounts on the same device are blocked.';
      }
      if (preview.isRecipientFrozen) {
        return isArabic
            ? 'حساب المستلم مجمد عن استلام التحويلات.'
            : 'Recipient account is frozen from receiving transfers.';
      }
      if (amount > 0 && breakdown.netAmount > preview.dailyReceiveRemaining) {
        return isArabic
            ? 'يتجاوز الحد المتبقي لاستلام المستلم (${NumberFormatter.full(preview.dailyReceiveRemaining)}).'
            : 'Exceeds recipient daily receive remaining (${NumberFormatter.full(preview.dailyReceiveRemaining)}).';
      }
    }
    if (cleanCode.isNotEmpty &&
        cleanCode == summary.profile.accountCode.trim().toUpperCase()) {
      return isArabic
          ? 'لا يمكنك التحويل إلى حسابك الشخصي.'
          : 'Cannot transfer to your own account.';
    }
    if (amount <= 0) {
      return null;
    }
    if (amount < rules.minTransferAmount) {
      return isArabic
          ? 'الحد الأدنى للتحويل هو ${NumberFormatter.full(rules.minTransferAmount)} كاش.'
          : 'Minimum transfer is ${NumberFormatter.full(rules.minTransferAmount)} Cash.';
    }
    if (amount > rules.maxSingleTransferAmount) {
      return isArabic
          ? 'الحد الأقصى للعملية الواحدة هو ${NumberFormatter.full(rules.maxSingleTransferAmount)} كاش.'
          : 'Maximum single transfer is ${NumberFormatter.full(rules.maxSingleTransferAmount)} Cash.';
    }
    if (amount > summary.profile.cash) {
      return isArabic
          ? 'رصيد الكاش الحالي لا يكفي.'
          : 'Insufficient Cash balance.';
    }
    if (amount > summary.dailySendRemaining) {
      return isArabic
          ? 'المبلغ يتجاوز المتبقي من حد الإرسال اليومي (${NumberFormatter.full(summary.dailySendRemaining)}).'
          : 'Exceeds daily send cap remaining (${NumberFormatter.full(summary.dailySendRemaining)}).';
    }
    return null;
  }
}

class _RecipientPreviewCard extends StatelessWidget {
  const _RecipientPreviewCard({
    required this.preview,
    required this.isArabic,
  });

  final BankRecipientPreview preview;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color borderColor = preview.isBlocked
        ? AppColors.statusDanger
        : AppColors.statusSuccess;

    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: borderColor.withValues(alpha: 0.1),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: borderColor.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                preview.isBlocked
                    ? LucideIcons.shieldAlert
                    : LucideIcons.circleCheck,
                size: 16,
                color: borderColor,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '${preview.displayName} (${preview.accountCode})',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                isArabic ? 'مقر ${preview.hqLevel}' : 'HQ ${preview.hqLevel}',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(color: AppColors.goldBright),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isArabic
                ? 'الحد اليومي المتاح للاستلام: ${NumberFormatter.full(preview.dailyReceiveRemaining)} كاش'
                : 'Daily receive capacity left: ${NumberFormatter.full(preview.dailyReceiveRemaining)} Cash',
            style: AppTypography.tabular(textTheme.bodySmall!),
          ),
          if (preview.isSameDevice) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              key: const Key('bank_same_device_warning'),
              isArabic
                  ? 'تحذير أمني: هذا الحساب مسجل على نفس الجهاز — التحويل مرفوض.'
                  : 'Security block: Account shares this device — transfer blocked.',
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.statusDanger,
              ),
            ),
          ] else if (preview.isRecipientFrozen) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              isArabic
                  ? 'حساب المستلم مجمد حالياً عن استلام الأموال.'
                  : 'Recipient account is frozen from receiving funds.',
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.statusDanger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickAmountChip extends StatelessWidget {
  const _QuickAmountChip({
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Material(
      color: highlighted && enabled
          ? AppColors.goldPrimary.withValues(alpha: 0.18)
          : AppColors.bgCityGround,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.chipRadius,
        side: BorderSide(
          color: highlighted && enabled
              ? AppColors.goldPrimary
              : AppColors.borderGoldDark.withValues(alpha: 0.6),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: Center(
              child: Text(
                label,
                style: AppTypography.tabular(
                  Theme.of(context).textTheme.labelMedium!.copyWith(
                        color: !enabled
                            ? AppColors.textSecondary.withValues(alpha: 0.4)
                            : (highlighted
                                ? AppColors.goldBright
                                : AppColors.textPrimary),
                      ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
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
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: isBold ? textTheme.titleSmall : textTheme.bodySmall,
        ),
        Text(
          value,
          style: AppTypography.tabular(
            (isBold ? textTheme.titleMedium : textTheme.labelLarge)!.copyWith(
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
