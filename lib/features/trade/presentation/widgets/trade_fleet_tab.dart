import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/trade/application/trade_controller.dart';
import 'package:kom/features/trade/domain/trade_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TradeFleetTab extends ConsumerWidget {
  const TradeFleetTab({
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
    final int playerCash = state.profile?.cash ?? 0;
    final int playerBullion = state.profile?.bullion ?? 0;
    final bool busy = state.isSubmitting;
    final int expandCost =
        TradeCalculator.warehouseExpandCost(company.warehouseCapacity);
    final bool isMaxWh =
        company.warehouseCapacity >= state.globalConfig.maxWarehouseCapacity;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Warehouse Expansion Card (10 -> 50)
        KomPanelCard(
          borderColor: AppColors.goldPrimary,
          startAccentColor: AppColors.goldBright,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.warehouse,
                    size: 18,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'مستودع الحاويات العالمي'
                          : 'Global Container Warehouse',
                      style: textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '${TradeCalculator.warehouseUsed(state.warehouse)} / ${company.warehouseCapacity}',
                    style: AppTypography.tabular(
                      textTheme.titleSmall!.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'السعة القصوى 50 حاوية (+10 لكل توسعة)، كما يحدد السقف اليومي للوارد والصادر.'
                    : 'Expandable +10 containers per tier up to 50 containers; also sets your Cairo daily container cap.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              KomSecondaryButton(
                key: const Key('expand_trade_warehouse_button'),
                label: isMaxWh
                    ? (isArabic ? 'السعة القصوى (50/50)' : 'MAX CAPACITY (50/50)')
                    : (isArabic
                        ? 'توسعة +10 حاويات (${NumberFormatter.compact(expandCost)} كاش)'
                        : 'Expand +10 Containers (${NumberFormatter.compact(expandCost)} Cash)'),
                icon: isMaxWh
                    ? LucideIcons.circleCheck
                    : LucideIcons.arrowUpRight,
                isExpanded: true,
                onPressed: !busy && !isMaxWh && playerCash >= expandCost
                    ? () => unawaited(
                          ref
                              .read(tradeControllerProvider.notifier)
                              .expandWarehouse(),
                        )
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        Text(
          isArabic
              ? 'الأسطول البحري والجوي النشط (${state.shipments.length})'
              : 'Active Cargo Fleet (${state.shipments.length})',
          style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
        ),
        const SizedBox(height: AppSpacing.xs),

        if (state.shipments.isEmpty)
          KomPanelCard(
            child: Text(
              isArabic
                  ? 'لا توجد شحنات استيراد أو تصدير قيد الإبحار حالياً.'
                  : 'No active import or export shipments in transit.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final TradeShipment ship in state.shipments) ...<Widget>[
            _ShipmentCard(
              shipment: ship,
              goods: state.goodsConfig,
              buyers: state.buyersConfig,
              playerBullion: playerBullion,
              serverNowUtc: serverNowUtc,
              busy: busy,
              isArabic: isArabic,
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
      ],
    );
  }
}

class _ShipmentCard extends ConsumerWidget {
  const _ShipmentCard({
    required this.shipment,
    required this.goods,
    required this.buyers,
    required this.playerBullion,
    required this.serverNowUtc,
    required this.busy,
    required this.isArabic,
  });

  final TradeShipment shipment;
  final List<TradeGoodConfig> goods;
  final List<TradeBuyerConfig> buyers;
  final int playerBullion;
  final DateTime serverNowUtc;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool ready = shipment.isReadyAt(serverNowUtc);
    final Duration remaining = ready
        ? Duration.zero
        : ref.read(serverTimeProvider.notifier).remainingUntil(shipment.arrivesAt);
    final int speedupCost = BullionSpeedupCalculator.costForDuration(remaining);
    final String goodName = TradeCalculator.goodDisplayName(
      shipment.goodKey,
      isArabic: isArabic,
      goods: goods,
    );
    final String directionLabel = shipment.isImport
        ? (isArabic ? 'استيراد' : 'IMPORT')
        : (isArabic
            ? 'تصدير -> ${TradeCalculator.buyerDisplayName(shipment.buyerKey ?? '', isArabic: true, buyers: buyers)}'
            : 'EXPORT -> ${TradeCalculator.buyerDisplayName(shipment.buyerKey ?? '', isArabic: false, buyers: buyers)}');

    return KomPanelCard(
      padding: AppSpacing.compactPadding,
      borderColor:
          ready ? AppColors.statusSuccess : AppColors.neonTechAccent,
      startAccentColor:
          ready ? AppColors.statusSuccess : AppColors.neonTechAccent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '$directionLabel (${shipment.containers}x $goodName)',
                  style: textTheme.labelLarge,
                ),
              ),
              Text(
                ready
                    ? (isArabic ? 'وصلت' : 'Arrived')
                    : formatCountdown(remaining, isArabic: isArabic),
                style: AppTypography.timer.copyWith(
                  color: ready
                      ? AppColors.statusSuccess
                      : AppColors.neonTechAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: AppRadii.pillRadius,
            child: LinearProgressIndicator(
              value: shipment.progressAt(serverNowUtc),
              minHeight: 7,
              backgroundColor: AppColors.bgNightSky,
              color: ready ? AppColors.statusSuccess : AppColors.neonTechAccent,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (ready)
            KomPrimaryButton(
              key: Key('claim_shipment_${shipment.id}'),
              label: shipment.isExport
                  ? (isArabic
                      ? 'استلام عائد التصدير (${NumberFormatter.compact(shipment.payoutCash)})'
                      : 'Claim Payout (${NumberFormatter.compact(shipment.payoutCash)})')
                  : (isArabic
                      ? 'إدخال ${shipment.containers} حاوية للمستودع'
                      : 'Unload ${shipment.containers} Containers'),
              icon: LucideIcons.circleCheck,
              isExpanded: true,
              onPressed: !busy
                  ? () => unawaited(
                        ref
                            .read(tradeControllerProvider.notifier)
                            .claimShipment(shipment.id),
                      )
                  : null,
            )
          else
            KomAccentButton(
              key: Key('speedup_shipment_${shipment.id}'),
              label: speedupCost == 0
                  ? (isArabic ? 'إنهاء مجاني الآن' : 'Free Finish Now')
                  : (isArabic
                      ? 'إنهاء فوري ($speedupCost سبيكة)'
                      : 'Instant Finish ($speedupCost Bullion)'),
              icon: LucideIcons.zap,
              isExpanded: true,
              onPressed: !busy && playerBullion >= speedupCost
                  ? () async {
                      final bool ok = await showBullionSpeedupConfirmDialog(
                        context,
                        isArabic: isArabic,
                        actionTitle: isArabic
                            ? 'إنهاء شحنة $goodName فوراً.'
                            : 'Instantly complete $goodName shipment.',
                        bullionCost: speedupCost,
                        bullionBalance: playerBullion,
                      );
                      if (ok && context.mounted) {
                        unawaited(
                          ref
                              .read(tradeControllerProvider.notifier)
                              .speedupShipment(shipment.id),
                        );
                      }
                    }
                  : null,
            ),
        ],
      ),
    );
  }
}
