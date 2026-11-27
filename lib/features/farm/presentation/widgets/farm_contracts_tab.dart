import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/farm/application/farm_controller.dart';
import 'package:kom/features/farm/domain/farm_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class FarmContractsTab extends ConsumerWidget {
  const FarmContractsTab({
    required this.state,
    required this.farm,
    required this.serverNowUtc,
    required this.isArabic,
    super.key,
  });

  final FarmState state;
  final PlayerFarmState farm;
  final DateTime serverNowUtc;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool busy = state.isSubmitting;
    final int dailyCap = FarmCalculator.dailySalesCapCash(
      farm.landLevel,
      config: state.globalConfig,
    );
    final int dailyUsed =
        FarmCalculator.effectiveDailySalesUsed(farm, serverNowUtc);
    final double dailyPct = dailyCap > 0 ? (dailyUsed / dailyCap).clamp(0.0, 1.0) : 0.0;

    final List<FarmContract> readyContracts = state.contracts
        .where(
          (FarmContract c) =>
              FarmCalculator.canDeliverContract(c, state.inventory),
        )
        .toList();
    final List<FarmContract> saffronContracts =
        state.contracts.where((FarmContract c) => c.containsSaffron).toList();

    final List<FarmContract> displayed = switch (state.contractFilter) {
      FarmContractFilter.ready => readyContracts,
      FarmContractFilter.saffron => saffronContracts,
      FarmContractFilter.all => state.contracts,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Cairo Midnight Daily Cap Status
        KomPanelCard(
          padding: AppSpacing.compactPadding,
          borderColor: AppColors.goldPrimary,
          startAccentColor: AppColors.goldBright,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    isArabic
                        ? 'سقف السيولة اليومي (توقيت القاهرة 12:00 ص)'
                        : 'Cairo Daily Liquidation Cap',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.goldBright,
                    ),
                  ),
                  Text(
                    '${NumberFormatter.compact(dailyUsed)} / ${NumberFormatter.compact(dailyCap)}',
                    style: AppTypography.tabular(
                      textTheme.labelMedium!.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: LinearProgressIndicator(
                  value: dailyPct,
                  minHeight: 7,
                  backgroundColor: AppColors.bgNightSky,
                  color: dailyPct >= 0.95
                      ? AppColors.statusDanger
                      : AppColors.goldBright,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isArabic
                    ? 'العقود المتاحة: ${state.contracts.length} عقد دائم (لا تضيع عند تصفير منتصف الليل).'
                    : 'Persistent Contracts: ${state.contracts.length} active (never lost on daily reset).',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),

        // Filter Pills
        Row(
          children: <Widget>[
            Expanded(
              child: _FilterChip(
                key: const Key('farm_contract_filter_all'),
                label: isArabic
                    ? 'الكل (${state.contracts.length})'
                    : 'All (${state.contracts.length})',
                selected: state.contractFilter == FarmContractFilter.all,
                onTap: () => ref
                    .read(farmControllerProvider.notifier)
                    .setContractFilter(FarmContractFilter.all),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _FilterChip(
                key: const Key('farm_contract_filter_ready'),
                label: isArabic
                    ? 'جاهز (${readyContracts.length})'
                    : 'Ready (${readyContracts.length})',
                selected: state.contractFilter == FarmContractFilter.ready,
                onTap: () => ref
                    .read(farmControllerProvider.notifier)
                    .setContractFilter(FarmContractFilter.ready),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _FilterChip(
                key: const Key('farm_contract_filter_saffron'),
                label: isArabic
                    ? 'الزعفران (${saffronContracts.length})'
                    : 'Saffron (${saffronContracts.length})',
                selected: state.contractFilter == FarmContractFilter.saffron,
                onTap: () => ref
                    .read(farmControllerProvider.notifier)
                    .setContractFilter(FarmContractFilter.saffron),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        if (displayed.isEmpty)
          KomPanelCard(
            child: Text(
              isArabic
                  ? 'لا توجد عقود مطابقة لهذا الفلتر حالياً.'
                  : 'No contracts match this filter right now.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final FarmContract contract in displayed) ...<Widget>[
            _ContractCard(
              contract: contract,
              inventory: state.inventory,
              crops: state.crops,
              recipes: state.recipes,
              clients: state.clients,
              dailyUsed: dailyUsed,
              dailyCap: dailyCap,
              busy: busy,
              isArabic: isArabic,
            ),
            const SizedBox(height: AppSpacing.xs),
          ],

        if (state.inventory.entries.any((MapEntry<String, int> e) => e.value > 0)) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(
            isArabic
                ? 'التصفية المباشرة للمخزون الفائض'
                : 'Direct Surplus Silo Liquidation',
            style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final MapEntry<String, int> entry in state.inventory.entries)
            if (entry.value > 0) ...<Widget>[
              _LiquidationRow(
                itemKey: entry.key,
                quantity: entry.value,
                crops: state.crops,
                recipes: state.recipes,
                globalConfig: state.globalConfig,
                busy: busy,
                isArabic: isArabic,
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
        ],
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.xs,
            vertical: 8,
          ),
          alignment: AlignmentDirectional.center,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.goldPrimary.withValues(alpha: 0.2)
                : AppColors.bgNightSky,
            borderRadius: AppRadii.chipRadius,
            border: Border.all(
              color: selected ? AppColors.goldBright : AppColors.borderGoldDark,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected ? AppColors.goldBright : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ),
    );
  }
}

class _ContractCard extends ConsumerWidget {
  const _ContractCard({
    required this.contract,
    required this.inventory,
    required this.crops,
    required this.recipes,
    required this.clients,
    required this.dailyUsed,
    required this.dailyCap,
    required this.busy,
    required this.isArabic,
  });

  final FarmContract contract;
  final Map<String, int> inventory;
  final List<FarmCropConfig> crops;
  final List<FarmRecipeConfig> recipes;
  final List<FarmClientConfig> clients;
  final int dailyUsed;
  final int dailyCap;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool hasItems = FarmCalculator.canDeliverContract(contract, inventory);
    final bool withinCap = dailyUsed + contract.rewardCash <= dailyCap;
    final bool canDeliver = !busy && hasItems && withinCap;
    final String clientName = FarmCalculator.clientDisplayName(
      contract.clientKey,
      isArabic: isArabic,
      clients: clients,
    );

    return KomPanelCard(
      padding: AppSpacing.compactPadding,
      borderColor: hasItems
          ? AppColors.statusSuccess
          : (contract.isSaffronGuaranteed
              ? AppColors.goldBright
              : AppColors.borderGoldDark),
      startAccentColor: hasItems
          ? AppColors.statusSuccess
          : (contract.isSaffronGuaranteed ? AppColors.goldBright : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '#${contract.slotIndex} - $clientName',
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.goldBright,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.statusSuccess.withValues(alpha: 0.16),
                  borderRadius: AppRadii.chipRadius,
                ),
                child: Text(
                  '+${contract.bonusPercent}%',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: AppColors.statusSuccess,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final FarmContractItem req in contract.items) ...<Widget>[
            Builder(
              builder: (BuildContext _) {
                final int owned = inventory[req.itemKey] ?? 0;
                final bool met = owned >= req.qty;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 2),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        met ? LucideIcons.circleCheck : LucideIcons.circle,
                        size: 14,
                        color: met
                            ? AppColors.statusSuccess
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          FarmCalculator.itemDisplayName(
                            req.itemKey,
                            isArabic: isArabic,
                            crops: crops,
                            recipes: recipes,
                          ),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        '$owned / ${req.qty}',
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: met
                                ? AppColors.statusSuccess
                                : AppColors.statusWarning,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  isArabic
                      ? '${NumberFormatter.full(contract.rewardCash)} كاش | +${contract.reputationReward} سمعة'
                      : '${NumberFormatter.full(contract.rewardCash)} Cash | +${contract.reputationReward} Rep',
                  style: AppTypography.tabular(
                    textTheme.labelMedium!.copyWith(
                      color: AppColors.neonTechAccent,
                    ),
                  ),
                ),
              ),
              KomPrimaryButton(
                key: Key('deliver_contract_${contract.slotIndex}'),
                label: isArabic ? 'تسليم العقد' : 'Deliver',
                icon: LucideIcons.truck,
                onPressed: canDeliver
                    ? () => unawaited(
                          ref
                              .read(farmControllerProvider.notifier)
                              .deliverContract(contract.id),
                        )
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LiquidationRow extends ConsumerWidget {
  const _LiquidationRow({
    required this.itemKey,
    required this.quantity,
    required this.crops,
    required this.recipes,
    required this.globalConfig,
    required this.busy,
    required this.isArabic,
  });

  final String itemKey;
  final int quantity;
  final List<FarmCropConfig> crops;
  final List<FarmRecipeConfig> recipes;
  final FarmGlobalConfig globalConfig;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int unitPrice = FarmCalculator.itemBaseSellCash(
      itemKey,
      crops: crops,
      recipes: recipes,
      globalConfig: globalConfig,
    );
    final int totalCash = unitPrice * quantity;
    final String name = FarmCalculator.itemDisplayName(
      itemKey,
      isArabic: isArabic,
      crops: crops,
      recipes: recipes,
    );

    return KomPanelCard(
      padding: AppSpacing.compactPadding,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$name (x$quantity)',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Text(
                  isArabic
                      ? 'القيمة المباشرة: ${NumberFormatter.full(totalCash)} كاش'
                      : 'Direct value: ${NumberFormatter.full(totalCash)} Cash',
                  style: AppTypography.tabular(
                    Theme.of(context).textTheme.labelSmall!.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ),
              ],
            ),
          ),
          KomSecondaryButton(
            key: Key('liquidate_item_$itemKey'),
            label: isArabic ? 'بيع الكل' : 'Sell All',
            onPressed: !busy && quantity > 0
                ? () => unawaited(
                      ref
                          .read(farmControllerProvider.notifier)
                          .liquidateItem(itemKey, quantity),
                    )
                : null,
          ),
        ],
      ),
    );
  }
}
