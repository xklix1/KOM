import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/bank/application/bank_controller.dart';
import 'package:kom/features/bank/domain/bank_models.dart';
import 'package:kom/features/bank/presentation/widgets/bank_balance_limits_card.dart';
import 'package:kom/features/bank/presentation/widgets/bank_confirm_transfer_sheet.dart';
import 'package:kom/features/bank/presentation/widgets/bank_history_list.dart';
import 'package:kom/features/bank/presentation/widgets/bank_transfer_form.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BankScreen extends ConsumerStatefulWidget {
  const BankScreen({super.key});

  @override
  ConsumerState<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends ConsumerState<BankScreen> {
  final TextEditingController _recipientCodeController =
      TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  Timer? _cooldownTicker;
  bool _wasCountingDown = false;
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final BankState bankState = ref.read(bankControllerProvider);
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null &&
          bankState.summary == null &&
          !bankState.isLoading) {
        ref.read(bankControllerProvider.notifier).initializeBank(
              userId: profile.id,
              fallbackProfile: profile,
            );
      }
    });

    _cooldownTicker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final BankAccountSummary? summary =
          ref.read(bankControllerProvider).summary;
      if (summary == null) {
        return;
      }
      final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
      final bool hasCooldown =
          summary.cooldownRemainingAt(nowUtc) > Duration.zero;
      final DateTime? freezeExpiry = summary.freezeExpiresAtUtc;
      final bool hasFreezeCountdown = summary.isFrozen &&
          freezeExpiry != null &&
          freezeExpiry.toUtc().isAfter(nowUtc.toUtc());
      final bool isCounting = hasCooldown || hasFreezeCountdown;

      if (isCounting || _wasCountingDown) {
        _wasCountingDown = isCounting;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _cooldownTicker?.cancel();
    _recipientCodeController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _openConfirmSheet(BankState bankState) async {
    final BankAccountSummary? summary = bankState.summary;
    if (summary == null) {
      return;
    }
    final int amount = int.tryParse(_amountController.text.trim()) ?? 0;
    final BankTaxBreakdown breakdown = summary.rules.calculateBreakdown(amount);
    final String cleanCode = _recipientCodeController.text.trim().toUpperCase();
    final BankRecipientPreview? preview = bankState.recipientPreview;
    final BankRecipientPreview? matchingPreview =
        preview != null && preview.accountCode.toUpperCase() == cleanCode
            ? preview
            : null;

    final bool? confirmed = await BankConfirmTransferSheet.show(
      context,
      recipientAccountCode: cleanCode,
      breakdown: breakdown,
      recipientPreview: matchingPreview,
      note: _noteController.text,
    );

    if (confirmed == true && mounted) {
      _amountController.clear();
      _noteController.clear();
      setState(() {});
    }
  }

  void _retryBank(PlayerProfile? profile) {
    final BankState current = ref.read(bankControllerProvider);
    final BankController notifier = ref.read(bankControllerProvider.notifier);
    if (current.summary == null && profile != null) {
      unawaited(
        notifier.initializeBank(
          userId: profile.id,
          fallbackProfile: profile,
        ),
      );
      return;
    }
    unawaited(notifier.refreshBank());
  }

  @override
  Widget build(BuildContext context) {
    final BankState bankState = ref.watch(bankControllerProvider);
    final PlayerProfile? fallbackProfile =
        ref.watch(hqControllerProvider).profile ??
            ref.watch(bootControllerProvider).playerProfile;
    ref.watch(serverTimeProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final BankAccountSummary? summary = bankState.summary;
    if (summary != null && summary.cooldownRemainingAt(nowUtc) > Duration.zero) {
      _wasCountingDown = true;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'البنك والتحويلات' : 'Bank & Transfers'),
        actions: <Widget>[
          IconButton(
            tooltip: isArabic ? 'تحديث' : 'Refresh',
            onPressed: () => _retryBank(fallbackProfile),
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              if (bankState.isOffline) const KomOfflineBanner(),
              Expanded(
                child: bankState.isLoading && summary == null
                    ? const Padding(
                        padding: AppSpacing.pagePadding,
                        child: Column(
                          children: <Widget>[
                            KomSkeletonCard(),
                            SizedBox(height: AppSpacing.md),
                            KomSkeletonCard(),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        padding: AppSpacing.pagePadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (summary != null) ...<Widget>[
                              BankBalanceLimitsCard(
                                summary: summary,
                                serverNowUtc: nowUtc,
                                isArabic: isArabic,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            if (summary != null &&
                                (bankState.errorMessage != null ||
                                    bankState.feedbackMessage != null)) ...<Widget>[
                              _BankStatusBanner(
                                isError: bankState.errorMessage != null,
                                message: bankState.errorMessage ??
                                    bankState.feedbackMessage!,
                                retryLabel: isArabic ? 'إعادة المحاولة' : 'Retry',
                                onRetry: bankState.errorMessage != null
                                    ? () => _retryBank(fallbackProfile)
                                    : null,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            if (summary != null) ...<Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _TabButton(
                                      key: const Key('bank_tab_transfer'),
                                      icon: LucideIcons.sendHorizontal,
                                      label: isArabic
                                          ? 'تحويل بنكي'
                                          : 'Transfer',
                                      selected: _selectedTabIndex == 0,
                                      onTap: () {
                                        setState(() {
                                          _selectedTabIndex = 0;
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: _TabButton(
                                      key: const Key('bank_tab_history'),
                                      icon: LucideIcons.landmark,
                                      label: isArabic
                                          ? 'سجل العمليات (${bankState.history.length})'
                                          : 'History (${bankState.history.length})',
                                      selected: _selectedTabIndex == 1,
                                      onTap: () {
                                        setState(() {
                                          _selectedTabIndex = 1;
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              if (_selectedTabIndex == 0)
                                BankTransferForm(
                                  summary: summary,
                                  recipientPreview: bankState.recipientPreview,
                                  serverNowUtc: nowUtc,
                                  isLookingUp: bankState.isLookingUpRecipient,
                                  isSubmitting: bankState.isSubmitting,
                                  isArabic: isArabic,
                                  recipientCodeController:
                                      _recipientCodeController,
                                  amountController: _amountController,
                                  noteController: _noteController,
                                  onRecipientChanged: (String _) {
                                    ref
                                        .read(bankControllerProvider.notifier)
                                        .onTransferInputChanged(
                                          clearRecipientPreview: true,
                                        );
                                    setState(() {});
                                  },
                                  onAmountChanged: (String _) {
                                    ref
                                        .read(bankControllerProvider.notifier)
                                        .onTransferInputChanged();
                                    setState(() {});
                                  },
                                  onNoteChanged: (String _) {
                                    ref
                                        .read(bankControllerProvider.notifier)
                                        .onTransferInputChanged();
                                    setState(() {});
                                  },
                                  onLookupRecipient: () {
                                    ref
                                        .read(bankControllerProvider.notifier)
                                        .lookupRecipient(
                                          _recipientCodeController.text,
                                        );
                                  },
                                  onSelectQuickAmount: (int preset) {
                                    _amountController.text = preset.toString();
                                    ref
                                        .read(bankControllerProvider.notifier)
                                        .onTransferInputChanged();
                                    setState(() {});
                                  },
                                  onReviewTransfer: () =>
                                      _openConfirmSheet(bankState),
                                )
                              else
                                BankHistoryList(
                                  records: bankState.history,
                                  currentUserId: summary.profile.id,
                                  isArabic: isArabic,
                                ),
                            ] else
                              KomPanelCard(
                                elevated: true,
                                borderColor: AppColors.statusDanger,
                                startAccentColor: AppColors.statusDanger,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Text(
                                      bankState.errorMessage ??
                                          (isArabic
                                              ? 'تعذر تحميل بيانات البنك.'
                                              : 'Unable to load bank details.'),
                                      style: textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    KomPrimaryButton(
                                      key: const Key('bank_retry_button'),
                                      label: isArabic
                                          ? 'إعادة المحاولة'
                                          : 'Retry',
                                      icon: LucideIcons.refreshCw,
                                      isExpanded: true,
                                      onPressed: () =>
                                          _retryBank(fallbackProfile),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.goldPrimary.withValues(alpha: 0.22)
          : AppColors.hudPanelDark,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.buttonRadius,
        side: BorderSide(
          color: selected
              ? AppColors.goldBright
              : AppColors.borderGoldDark.withValues(alpha: 0.6),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.buttonRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: selected ? AppColors.goldBright : AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.tabular(
                    Theme.of(context).textTheme.labelLarge!.copyWith(
                          color: selected
                              ? AppColors.goldBright
                              : AppColors.textPrimary,
                        ),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BankStatusBanner extends StatelessWidget {
  const _BankStatusBanner({
    required this.isError,
    required this.message,
    this.retryLabel,
    this.onRetry,
  });

  final bool isError;
  final String message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final Color color = isError ? AppColors.statusDanger : AppColors.statusSuccess;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.75)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isError ? LucideIcons.triangleAlert : LucideIcons.circleCheck,
            size: 18,
            color: color,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
            ),
          ),
          if (onRetry != null && retryLabel != null) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            TextButton(
              key: const Key('bank_retry_button'),
              onPressed: onRetry,
              child: Text(
                retryLabel!,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: AppColors.goldBright),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
