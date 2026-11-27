import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/trade/application/trade_controller.dart';
import 'package:kom/features/trade/domain/trade_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TradeImportTab extends ConsumerWidget {
  const TradeImportTab({
    required this.state,
    required this.company,
    required this.isArabic,
    super.key,
  });

  final TradeState state;
  final PlayerTradeCompany company;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int playerCash = state.profile?.cash ?? 0;
    final bool busy = state.isSubmitting;
    final int qty = state.importContainers;

    final int whUsed = TradeCalculator.warehouseUsed(state.warehouse) +
        TradeCalculator.inTransitImportContainers(state.shipments);
    final int activeImports =
        state.shipments.where((TradeShipment s) => !s.claimed && s.isImport).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          padding: AppSpacing.compactPadding,
          borderColor: AppColors.goldPrimary,
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  isArabic
                      ? 'كمية الشحنة (1 - 10 حاويات/سفينة)'
                      : 'Containers per Shipment (1 - 10)',
                  style: textTheme.labelLarge,
                ),
              ),
              IconButton(
                onPressed: qty > 1
                    ? () => ref
                        .read(tradeControllerProvider.notifier)
                        .setImportContainers(qty - 1)
                    : null,
                icon: const Icon(LucideIcons.minus),
              ),
              Text(
                '$qty',
                style: AppTypography.tabular(
                  textTheme.titleMedium!.copyWith(color: AppColors.goldBright),
                ),
              ),
              IconButton(
                onPressed: qty < state.globalConfig.maxContainersPerShip
                    ? () => ref
                        .read(tradeControllerProvider.notifier)
                        .setImportContainers(qty + 1)
                    : null,
                icon: const Icon(LucideIcons.plus),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final TradeGoodConfig good in state.goodsConfig) ...<Widget>[
          Builder(
            builder: (BuildContext _) {
              final int usedQuota =
                  state.dailyUsage[good.goodKey]?.importedContainers ?? 0;
              final int? maxQuota = good.dailyQuota;
              final bool quotaOk =
                  maxQuota == null || (usedQuota + qty <= maxQuota);
              final int totalCost = TradeCalculator.importTotalCostCash(
                good,
                qty,
                globalConfig: state.globalConfig,
              );
              final bool spaceOk = whUsed + qty <= company.warehouseCapacity;
              final bool fleetOk =
                  activeImports < state.globalConfig.maxConcurrentImports;
              final bool canImport = !busy &&
                  fleetOk &&
                  spaceOk &&
                  quotaOk &&
                  playerCash >= totalCost;

              return KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: canImport
                    ? AppColors.borderGoldDark
                    : AppColors.borderGoldDark.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            good.localizedName(isArabic: isArabic),
                            style: textTheme.titleSmall,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.neonTechAccent.withValues(alpha: 0.14),
                            borderRadius: AppRadii.chipRadius,
                          ),
                          child: Text(
                            '${good.localizedTier(isArabic: isArabic)} (${formatCountdown(Duration(seconds: good.voyageSecs), isArabic: isArabic)})',
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                color: AppColors.neonTechAccent,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isArabic
                          ? 'الحصة اليومية: ${maxQuota == null ? 'مفتوحة' : '$usedQuota / $maxQuota حاوية'} | سعر التصدير الأساسي: ${NumberFormatter.compact(good.exportBasePriceCash)}/حاوية'
                          : 'Daily Quota: ${maxQuota == null ? 'Open' : '$usedQuota / $maxQuota'} | Base Export: ${NumberFormatter.compact(good.exportBasePriceCash)}/cnt',
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: quotaOk
                              ? AppColors.textSecondary
                              : AppColors.statusDanger,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    KomPrimaryButton(
                      key: Key('import_good_${good.goodKey}'),
                      label: isArabic
                          ? 'استيراد x$qty (${NumberFormatter.compact(totalCost)} شامل 5% جمارك)'
                          : 'Import x$qty (${NumberFormatter.compact(totalCost)} incl. 5%)',
                      icon: LucideIcons.ship,
                      isExpanded: true,
                      onPressed: canImport
                          ? () => unawaited(
                                ref
                                    .read(tradeControllerProvider.notifier)
                                    .startImport(
                                      goodKey: good.goodKey,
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
