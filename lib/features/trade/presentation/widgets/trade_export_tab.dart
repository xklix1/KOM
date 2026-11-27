import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/trade/application/trade_controller.dart';
import 'package:kom/features/trade/domain/trade_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TradeExportTab extends ConsumerWidget {
  const TradeExportTab({
    required this.state,
    required this.company,
    required this.serverNowUtc,
    required this.isArabic,
    super.key,
  });

  final TradeState state;
  final PlayerTradeCompany company;
  final DateTime serverNowUtc;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool busy = state.isSubmitting;
    final TradeGoodConfig selectedGood = state.goodByKey(state.exportGoodKey);
    final int ownedContainers = state.warehouse[selectedGood.goodKey] ?? 0;
    final int qty = state.exportContainers;
    final int activeExports = state.shipments
        .where((TradeShipment s) => !s.claimed && s.isExport)
        .length;
    final int exportsTodayForGood =
        state.dailyUsage[selectedGood.goodKey]?.exportShipmentsCount ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Select warehouse good to export + quantity
        KomPanelCard(
          padding: AppSpacing.compactPadding,
          borderColor: AppColors.goldPrimary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic
                    ? 'اختر السلعة من المستودع للتصدير'
                    : 'Select Warehouse Good to Export',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final TradeGoodConfig good in state.goodsConfig) ...<Widget>[
                      Builder(
                        builder: (BuildContext _) {
                          final int stock = state.warehouse[good.goodKey] ?? 0;
                          final bool selected =
                              good.goodKey == selectedGood.goodKey;
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: ChoiceChip(
                              selected: selected,
                              label: Text(
                                '${good.localizedName(isArabic: isArabic)} ($stock)',
                              ),
                              onSelected: (_) => ref
                                  .read(tradeControllerProvider.notifier)
                                  .selectExportGood(good.goodKey),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'المتاح بالمستودع: $ownedContainers حاوية | الكمية:'
                          : 'In Warehouse: $ownedContainers | Dispatch:',
                      style: AppTypography.tabular(textTheme.labelMedium!),
                    ),
                  ),
                  IconButton(
                    onPressed: qty > 1
                        ? () => ref
                            .read(tradeControllerProvider.notifier)
                            .setExportContainers(qty - 1)
                        : null,
                    icon: const Icon(LucideIcons.minus),
                  ),
                  Text(
                    '$qty',
                    style: AppTypography.tabular(
                      textTheme.titleMedium!.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: qty < state.globalConfig.maxContainersPerShip
                        ? () => ref
                            .read(tradeControllerProvider.notifier)
                            .setExportContainers(qty + 1)
                        : null,
                    icon: const Icon(LucideIcons.plus),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 7 International Buyers List
        for (final TradeBuyerConfig buyer in state.buyersConfig) ...<Widget>[
          Builder(
            builder: (BuildContext _) {
              final TradeExportQuote quote = TradeCalculator.computeExportQuote(
                good: selectedGood,
                buyer: buyer,
                containers: qty,
                exportShipmentsToday: exportsTodayForGood,
                globalConfig: state.globalConfig,
              );
              final bool buyerBusy = state.shipments.any(
                (TradeShipment s) =>
                    !s.claimed && s.isExport && s.buyerKey == buyer.buyerKey,
              );
              final bool canDispatch = !busy &&
                  !buyerBusy &&
                  activeExports < state.globalConfig.maxConcurrentExports &&
                  ownedContainers >= qty;

              return KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: quote.isRequestedMatch
                    ? AppColors.statusSuccess
                    : AppColors.borderGoldDark,
                startAccentColor: quote.isRequestedMatch
                    ? AppColors.statusSuccess
                    : AppColors.statusWarning,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${buyer.localizedName(isArabic: isArabic)} (${buyer.localizedRegion(isArabic: isArabic)})',
                            style: textTheme.titleSmall,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: (quote.isRequestedMatch
                                    ? AppColors.statusSuccess
                                    : AppColors.statusDanger)
                                .withValues(alpha: 0.16),
                            borderRadius: AppRadii.chipRadius,
                          ),
                          child: Text(
                            quote.isRequestedMatch
                                ? '+${buyer.bonusPct}%'
                                : '-${state.globalConfig.unrequestedBuyerPenaltyPct}%',
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                color: quote.isRequestedMatch
                                    ? AppColors.statusSuccess
                                    : AppColors.statusDanger,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isArabic
                          ? 'الطلب: ${buyer.requestedGoods.map((String k) => TradeCalculator.goodDisplayName(k, isArabic: true, goods: state.goodsConfig)).join(' | ')}'
                          : 'Requests: ${buyer.requestedGoods.map((String k) => TradeCalculator.goodDisplayName(k, isArabic: false, goods: state.goodsConfig)).join(' | ')}',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isArabic
                          ? 'صافي العائد: ${NumberFormatter.full(quote.netPayoutCash)} كاش (تشبّع السوق: -${quote.saturationPenaltyPct}% | جمارك: -${quote.customsFeePct}%)'
                          : 'Net Payout: ${NumberFormatter.full(quote.netPayoutCash)} Cash (Saturation: -${quote.saturationPenaltyPct}% | Customs: -${quote.customsFeePct}%)',
                      style: AppTypography.tabular(
                        textTheme.labelMedium!.copyWith(
                          color: AppColors.neonTechAccent,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    KomPrimaryButton(
                      key: Key('export_to_${buyer.buyerKey}'),
                      label: buyerBusy
                          ? (isArabic
                              ? 'شحنة نشطة لهذا المشتري (1/1)'
                              : 'Buyer Busy (1/1)')
                          : (isArabic
                              ? 'تصدير x$qty (${NumberFormatter.compact(quote.netPayoutCash)} كاش)'
                              : 'Export x$qty (${NumberFormatter.compact(quote.netPayoutCash)} Cash)'),
                      icon: LucideIcons.send,
                      isExpanded: true,
                      onPressed: canDispatch
                          ? () => unawaited(
                                ref
                                    .read(tradeControllerProvider.notifier)
                                    .startExport(
                                      buyerKey: buyer.buyerKey,
                                      goodKey: selectedGood.goodKey,
                                      containers: qty,
                                    ),
                              )
                          : null,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}
