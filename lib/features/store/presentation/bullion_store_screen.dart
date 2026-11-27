import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/store/application/store_controller.dart';
import 'package:kom/features/store/domain/store_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BullionStoreScreen extends ConsumerStatefulWidget {
  const BullionStoreScreen({super.key});

  @override
  ConsumerState<BullionStoreScreen> createState() => _BullionStoreScreenState();
}

class _BullionStoreScreenState extends ConsumerState<BullionStoreScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final StoreState current = ref.read(storeControllerProvider);
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null && current.products.isEmpty && !current.isLoading) {
        unawaited(
          ref.read(storeControllerProvider.notifier).initializeStore(
                userId: profile.id,
                fallbackProfile: profile,
              ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final StoreState storeState = ref.watch(storeControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final PlayerProfile? profile = storeState.profile ??
        ref.watch(hqControllerProvider).profile ??
        ref.watch(bootControllerProvider).playerProfile;

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      appBar: AppBar(
        title: Text(isArabic ? 'متجر السبائك الملكي' : 'Royal Bullion Store'),
        actions: <Widget>[
          IconButton(
            key: const Key('store_restore_button'),
            tooltip: isArabic ? 'استعادة المشتريات' : 'Restore Purchases',
            onPressed: storeState.isBusy
                ? null
                : () =>
                    ref.read(storeControllerProvider.notifier).restorePurchases(),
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
              if (storeState.isOffline) const KomOfflineBanner(),
              if (storeState.errorMessage != null ||
                  storeState.feedbackMessage != null)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    0,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: (storeState.errorMessage != null
                              ? AppColors.statusDanger
                              : AppColors.statusSuccess)
                          .withValues(alpha: 0.16),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: storeState.errorMessage != null
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess,
                      ),
                    ),
                    child: Text(
                      storeState.errorMessage ?? storeState.feedbackMessage!,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: storeState.isLoading && storeState.products.isEmpty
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
                            _StoreBalanceBanner(
                              bullionBalance: profile?.bullion ?? 0,
                              isStoreAvailable: storeState.isStoreAvailable,
                              isVerifying: storeState.isVerifyingReceipt,
                              isArabic: isArabic,
                            ),
                            if (!storeState.isStoreAvailable) ...<Widget>[
                              const SizedBox(height: AppSpacing.md),
                              KomPanelCard(
                                startAccentColor: AppColors.statusWarning,
                                child: Text(
                                  isArabic
                                      ? 'بوابة الدفع الخاصة بالمتجر غير متصلة على هذا الجهاز حالياً — تُفعّل تلقائياً على نسخ المتجر الموقعة.'
                                      : 'Native Store Billing is unavailable on this device/environment — active automatically on signed store builds.',
                                  style: textTheme.bodySmall,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              isArabic ? 'حزم السبائك المعتمدة' : 'Bullion Packs',
                              style: textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ...storeState.products.map((IapProduct product) {
                              final bool purchasingThis =
                                  storeState.activeProductPurchaseId ==
                                      product.productId;
                              return Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: _BullionPackCard(
                                  product: product,
                                  isArabic: isArabic,
                                  isBusy: storeState.isBusy,
                                  isPurchasingThis: purchasingThis,
                                  isStoreAvailable: storeState.isStoreAvailable,
                                  onBuyTap: () {
                                    unawaited(
                                      ref
                                          .read(storeControllerProvider.notifier)
                                          .purchasePack(product),
                                    );
                                  },
                                ),
                              );
                            }),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              isArabic
                                  ? 'سجل حركة السبائك'
                                  : 'Bullion Transactions Ledger',
                              style: textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            if (storeState.bullionLedger.isEmpty)
                              KomPanelCard(
                                key: const Key('store_bullion_ledger_empty'),
                                child: Text(
                                  isArabic
                                      ? 'لا توجد حركات سبائك مسجلة بعد — يتم توثيق كل إضافة أو خصم تلقائياً هنا.'
                                      : 'No bullion ledger entries yet — every credit or spend is logged here.',
                                  style: textTheme.bodyMedium,
                                ),
                              )
                            else
                              ...storeState.bullionLedger.map(
                                (BullionTransaction tx) => Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    bottom: AppSpacing.xs,
                                  ),
                                  child: _BullionLedgerRowCard(
                                    tx: tx,
                                    isArabic: isArabic,
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              isArabic
                                  ? 'سجل المعاملات الموثقة'
                                  : 'Verified Purchases Log',
                              style: textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            if (storeState.recentTransactions.isEmpty)
                              KomPanelCard(
                                child: Text(
                                  isArabic
                                      ? 'لا توجد عمليات شراء موثقة بعد.'
                                      : 'No verified store transactions yet.',
                                  style: textTheme.bodyMedium,
                                ),
                              )
                            else
                              ...storeState.recentTransactions
                                  .map((IapTransaction tx) {
                                return Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    bottom: AppSpacing.xs,
                                  ),
                                  child: _TransactionRowCard(
                                    tx: tx,
                                    isArabic: isArabic,
                                  ),
                                );
                              }),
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

class _StoreBalanceBanner extends StatelessWidget {
  const _StoreBalanceBanner({
    required this.bullionBalance,
    required this.isStoreAvailable,
    required this.isVerifying,
    required this.isArabic,
  });

  final int bullionBalance;
  final bool isStoreAvailable;
  final bool isVerifying;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return KomPanelCard(
      elevated: true,
      startAccentColor: AppColors.goldBright,
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.goldPrimary.withValues(alpha: 0.16),
              border: Border.all(color: AppColors.goldBright),
            ),
            child: const Icon(
              LucideIcons.gem,
              color: AppColors.goldBright,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  isArabic ? 'رصيد السبائك الحالي' : 'Current Bullion Balance',
                  style: textTheme.labelMedium,
                ),
                Text(
                  NumberFormatter.full(bullionBalance),
                  key: const Key('store_bullion_balance'),
                  style: AppTypography.tabular(
                    textTheme.headlineMedium!.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: <Widget>[
                    Icon(
                      LucideIcons.shieldCheck,
                      size: 14,
                      color: isStoreAvailable
                          ? AppColors.statusSuccess
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        isVerifying
                            ? (isArabic
                                ? 'جارٍ التحقق السيرفري من الإيصال...'
                                : 'Verifying receipt on server...')
                            : (isArabic
                                ? 'تحقق سيرفري فوري عبر خوادم المتجر'
                                : 'Server-side receipt verification enabled'),
                        style: textTheme.labelSmall?.copyWith(
                          color: isVerifying
                              ? AppColors.neonTechAccent
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BullionPackCard extends StatelessWidget {
  const _BullionPackCard({
    required this.product,
    required this.isArabic,
    required this.isBusy,
    required this.isPurchasingThis,
    required this.isStoreAvailable,
    required this.onBuyTap,
  });

  final IapProduct product;
  final bool isArabic;
  final bool isBusy;
  final bool isPurchasingThis;
  final bool isStoreAvailable;
  final VoidCallback onBuyTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool highlighted = product.isBestValue || product.isPopular;
    final Color accentColor = product.isBestValue
        ? AppColors.goldBright
        : (product.isPopular ? AppColors.neonTechAccent : AppColors.goldPrimary);
    final bool canPurchase =
        !isBusy && isStoreAvailable && product.storeAvailable;

    return KomPanelCard(
      key: Key('store_pack_card_${product.productId}'),
      elevated: highlighted,
      startAccentColor: accentColor,
      borderColor: highlighted
          ? accentColor.withValues(alpha: 0.75)
          : AppColors.borderGoldDark.withValues(alpha: 0.55),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      product.displayTitle(isArabic: isArabic),
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (product.isBestValue)
                      _PackBadge(
                        label: isArabic ? 'أفضل قيمة' : 'Best Value',
                        color: AppColors.goldBright,
                      )
                    else if (product.isPopular)
                      _PackBadge(
                        label: isArabic ? 'الأكثر طلباً' : 'Most Popular',
                        color: AppColors.neonTechAccent,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.gem,
                      size: 16,
                      color: AppColors.goldBright,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${NumberFormatter.full(product.bullionAmount)} ${isArabic ? 'سبيكة' : 'Bullion'}',
                      style: AppTypography.tabular(
                        textTheme.titleMedium!.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                if (product.firstPurchaseEligible &&
                    product.bonusBullion > 0) ...<Widget>[
                  const SizedBox(height: 4),
                  _PackBadge(
                    label: isArabic
                        ? '+${NumberFormatter.full(product.bonusBullion)} مكافأة الشراء الأول'
                        : '+${NumberFormatter.full(product.bonusBullion)} First-Buy Bonus',
                    color: AppColors.statusSuccess,
                  ),
                ],
                if (product.displaySubtitle(isArabic: isArabic).isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    product.displaySubtitle(isArabic: isArabic),
                    style: textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          KomPrimaryButton(
            key: Key('buy_pack_${product.productId}'),
            label: isPurchasingThis
                ? (isArabic ? 'تحقق...' : 'Verify...')
                : product.displayPrice,
            icon: LucideIcons.sparkles,
            onPressed: canPurchase ? onBuyTap : null,
          ),
        ],
      ),
    );
  }
}

class _PackBadge extends StatelessWidget {
  const _PackBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 8,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: AppTypography.tabular(
          Theme.of(context).textTheme.labelSmall!.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _BullionLedgerRowCard extends StatelessWidget {
  const _BullionLedgerRowCard({
    required this.tx,
    required this.isArabic,
  });

  final BullionTransaction tx;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color accent =
        tx.isCredit ? AppColors.statusSuccess : AppColors.statusDanger;
    final String signedDelta = tx.isCredit
        ? '+${NumberFormatter.full(tx.delta)}'
        : NumberFormatter.full(tx.delta);
    final DateTime local = tx.createdAtUtc.toLocal();
    final String timeStr =
        '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';

    return KomPanelCard(
      key: Key('bullion_ledger_${tx.id}'),
      startAccentColor: accent,
      padding: AppSpacing.compactPadding,
      child: Row(
        children: <Widget>[
          Icon(
            tx.isCredit ? LucideIcons.arrowUpRight : LucideIcons.arrowDownLeft,
            size: 18,
            color: accent,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tx.localizedReason(isArabic: isArabic),
                  style: textTheme.labelLarge,
                ),
                Text(
                  '${NumberFormatter.full(tx.balanceBefore)} → ${NumberFormatter.full(tx.balanceAfter)} | $timeStr',
                  style: AppTypography.coordinates,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            signedDelta,
            style: AppTypography.tabular(
              textTheme.titleSmall!.copyWith(
                color: accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionRowCard extends StatelessWidget {
  const _TransactionRowCard({
    required this.tx,
    required this.isArabic,
  });

  final IapTransaction tx;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return KomPanelCard(
      key: Key('store_tx_${tx.id}'),
      startAccentColor: AppColors.statusSuccess,
      child: Row(
        children: <Widget>[
          const Icon(
            LucideIcons.check,
            size: 18,
            color: AppColors.statusSuccess,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tx.productId,
                  style: textTheme.labelLarge,
                ),
                Text(
                  '${tx.platform.toUpperCase()} | ${tx.storeTransactionId}',
                  style: AppTypography.coordinates,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            '+${NumberFormatter.full(tx.bullionCredited)}',
            style: AppTypography.tabular(
              textTheme.titleSmall!.copyWith(
                color: AppColors.goldBright,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
