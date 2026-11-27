import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/gear/application/gear_controller.dart'
    show activeGearBonusesProvider;
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/industrial_supply.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BuildingIndustrialPanel extends ConsumerWidget {
  const BuildingIndustrialPanel({
    required this.building,
    required this.hqState,
    required this.serverNowUtc,
    required this.isArabic,
    super.key,
  });

  final PlayerBuilding building;
  final HqState hqState;
  final DateTime serverNowUtc;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final IndustrialSectorConfig? config = hqState.industrialConfigFor(
      building.buildingKey,
    );
    if (config == null) {
      return const SizedBox.shrink();
    }

    final PlayerIndustrialSector sector =
        hqState.industrialSectorFor(building.buildingKey) ??
            PlayerIndustrialSector(
              userId: building.userId,
              buildingKey: building.buildingKey,
            );
    final GearBonusSummary gearBonuses = ref.watch(activeGearBonusesProvider);
    final int playerCash = hqState.profile?.cash ?? 0;
    final bool busy = hqState.isAnyMutationBusy;

    final int licenseCost = IndustrialSupplyCalculator.computeLicenseCost(
      config: config,
      gearCostReductionBps: gearBonuses.costReductionBps,
    );

    if (!sector.licenseUnlocked) {
      final IndustrialBatchQuote previewQuote =
          IndustrialSupplyCalculator.computeBatchQuote(
        config: config,
        sector: sector.copyWith(
          licenseUnlocked: true,
          stage1Level: 1,
          stage2Level: 1,
          stage3Level: 1,
          logisticsLevel: 1,
        ),
        shippingCompanyLevel: hqState.shippingCompanyLevel,
        importExportLevel: hqState.importExportLevel,
        gearSpeedBonusBps: gearBonuses.buildSpeedBonusBps,
        gearCostReductionBps: gearBonuses.costReductionBps,
      );

      return KomPanelCard(
        borderColor: AppColors.goldBright,
        startAccentColor: AppColors.goldBright,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.factory,
                  size: 18,
                  color: AppColors.goldBright,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'ترخيص قطاع ${config.sectorNameAr}'
                        : '${config.sectorNameEn} License',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isArabic
                  ? 'المنتج: ${config.productNameAr} (${config.containerCapacity} وحدة/حاوية) — السلعة العالمية: ${config.commodityNameAr}.'
                  : 'Product: ${config.productNameEn} (${config.containerCapacity} units/container) — Commodity: ${config.commodityNameEn}.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isArabic
                  ? 'عائد الحاوية الأساسي: ${NumberFormatter.full(previewQuote.exportPayoutCash)} كاش${previewQuote.exportPayoutBullion > 0 ? ' + ${previewQuote.exportPayoutBullion} سبائك' : ''}'
                  : 'Base Container Payout: ${NumberFormatter.full(previewQuote.exportPayoutCash)} Cash${previewQuote.exportPayoutBullion > 0 ? ' + ${previewQuote.exportPayoutBullion} Bullion' : ''}',
              style: AppTypography.tabular(
                textTheme.labelMedium!.copyWith(color: AppColors.statusSuccess),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            KomPrimaryButton(
              key: const Key('unlock_industrial_sector_button'),
              label: isArabic
                  ? 'فتح الترخيص (${NumberFormatter.compact(licenseCost)})'
                  : 'Unlock License (${NumberFormatter.compact(licenseCost)})',
              icon: LucideIcons.keyRound,
              isExpanded: true,
              onPressed: !busy && playerCash >= licenseCost
                  ? () => unawaited(
                        ref
                            .read(hqControllerProvider.notifier)
                            .unlockIndustrialSector(building.buildingKey),
                      )
                  : null,
            ),
          ],
        ),
      );
    }

    final IndustrialBatchQuote quote =
        IndustrialSupplyCalculator.computeBatchQuote(
      config: config,
      sector: sector,
      shippingCompanyLevel: hqState.shippingCompanyLevel,
      importExportLevel: hqState.importExportLevel,
      gearSpeedBonusBps: gearBonuses.buildSpeedBonusBps,
      gearCostReductionBps: gearBonuses.costReductionBps,
    );

    final bool batchActive = sector.isBatchActiveAt(serverNowUtc);
    final bool batchReady = sector.isBatchReadyAt(serverNowUtc);
    final Duration batchRemaining =
        batchActive && sector.activeBatchEndsAt != null
            ? ref
                .read(serverTimeProvider.notifier)
                .remainingUntil(sector.activeBatchEndsAt!)
            : Duration.zero;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. 3 Sequential Manufacturing Stages + Logistics Card
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.layers,
                    size: 18,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'مراحل التصنيع واللوجستيات (${config.sectorNameAr})'
                          : '${config.sectorNameEn} Stages & Logistics',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              for (int stageIndex = 1; stageIndex <= 4; stageIndex++) ...<Widget>[
                _StageUpgradeRow(
                  stageIndex: stageIndex,
                  title: config.stageTitle(stageIndex, isArabic: isArabic),
                  currentLevel: sector.stageLevel(stageIndex),
                  maxLevel: config.maxStageLevel,
                  canUpgrade: IndustrialSupplyCalculator.canUpgradeStage(
                    sector: sector,
                    config: config,
                    stageIndex: stageIndex,
                  ),
                  costCash: IndustrialSupplyCalculator.computeStageUpgradeCost(
                    config: config,
                    stageIndex: stageIndex,
                    currentStageLevel: sector.stageLevel(stageIndex),
                    gearCostReductionBps: gearBonuses.costReductionBps,
                  ),
                  playerCash: playerCash,
                  isBusy: busy,
                  isArabic: isArabic,
                  onUpgrade: () => unawaited(
                    ref
                        .read(hqControllerProvider.notifier)
                        .upgradeIndustrialStage(
                          building.buildingKey,
                          stageIndex,
                        ),
                  ),
                ),
                if (stageIndex < 4) const SizedBox(height: AppSpacing.xs),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 2. Container Export Dispatch Card
        KomPanelCard(
          borderColor: batchReady
              ? AppColors.statusSuccess
              : (batchActive ? AppColors.neonTechAccent : AppColors.goldPrimary),
          startAccentColor: batchReady
              ? AppColors.statusSuccess
              : (batchActive ? AppColors.neonTechAccent : AppColors.goldBright),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.ship,
                    size: 18,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'تصدير حاوية (${config.containerCapacity} وحدة)'
                          : 'Export Container (${config.containerCapacity} units)',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    isArabic
                        ? 'المكتمل: ${sector.exportsCompleted}'
                        : 'Shipped: ${sector.exportsCompleted}',
                    style: AppTypography.tabular(
                      textTheme.labelSmall!.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'العائد المتوقع: ${NumberFormatter.full(batchActive || batchReady ? sector.activeBatchPayoutCash : quote.exportPayoutCash)} كاش${(batchActive || batchReady ? sector.activeBatchPayoutBullion : quote.exportPayoutBullion) > 0 ? ' + ${batchActive || batchReady ? sector.activeBatchPayoutBullion : quote.exportPayoutBullion} سبائك' : ''}'
                    : 'Payout: ${NumberFormatter.full(batchActive || batchReady ? sector.activeBatchPayoutCash : quote.exportPayoutCash)} Cash${(batchActive || batchReady ? sector.activeBatchPayoutBullion : quote.exportPayoutBullion) > 0 ? ' + ${batchActive || batchReady ? sector.activeBatchPayoutBullion : quote.exportPayoutBullion} Bullion' : ''}',
                style: AppTypography.tabular(
                  textTheme.labelLarge!.copyWith(color: AppColors.statusSuccess),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isArabic
                    ? 'مدة الشحن: ${formatCountdown(Duration(seconds: quote.effectiveDurationSeconds), isArabic: isArabic)} (تسريع +${(quote.totalSpeedBonusBps / 100).toStringAsFixed(1)}%)'
                    : 'Transit Time: ${formatCountdown(Duration(seconds: quote.effectiveDurationSeconds), isArabic: isArabic)} (Speed +${(quote.totalSpeedBonusBps / 100).toStringAsFixed(1)}%)',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (batchActive) ...<Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'جاري تجهيز وتصدير الحاوية...'
                          : 'Export shipment in transit...',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.neonTechAccent,
                      ),
                    ),
                    Text(
                      formatCountdown(batchRemaining, isArabic: isArabic),
                      key: const Key('industrial_batch_live_countdown'),
                      style: AppTypography.timer,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: AppRadii.pillRadius,
                  child: LinearProgressIndicator(
                    value: sector.batchProgressAt(serverNowUtc),
                    minHeight: 8,
                    backgroundColor: AppColors.bgNightSky,
                    color: AppColors.neonTechAccent,
                  ),
                ),
              ] else if (batchReady) ...<Widget>[
                KomPrimaryButton(
                  key: const Key('claim_industrial_export_button'),
                  label: isArabic
                      ? 'تحصيل شحنة التصدير (${NumberFormatter.compact(sector.activeBatchPayoutCash)})'
                      : 'Claim Export (${NumberFormatter.compact(sector.activeBatchPayoutCash)})',
                  icon: LucideIcons.circleCheck,
                  isExpanded: true,
                  onPressed: !busy
                      ? () => unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .claimIndustrialExportBatch(
                                  building.buildingKey,
                                ),
                          )
                      : null,
                ),
              ] else if (!sector.allStagesOperational) ...<Widget>[
                Text(
                  isArabic
                      ? 'قم بترقية المراحل الثلاث ووحدة اللوجستيات إلى المستوى 1 أولاً لبدء التصدير.'
                      : 'Upgrade all 3 stages and Logistics to Level 1 to dispatch containers.',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.statusWarning,
                  ),
                ),
              ] else ...<Widget>[
                KomPrimaryButton(
                  key: const Key('start_industrial_export_button'),
                  label: isArabic
                      ? 'بدء تجهيز حاوية (${NumberFormatter.compact(quote.effectiveBatchCostCash)})'
                      : 'Dispatch Container (${NumberFormatter.compact(quote.effectiveBatchCostCash)})',
                  icon: LucideIcons.packagePlus,
                  isExpanded: true,
                  onPressed: !busy && playerCash >= quote.effectiveBatchCostCash
                      ? () => unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .startIndustrialExportBatch(
                                  building.buildingKey,
                                ),
                          )
                      : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StageUpgradeRow extends StatelessWidget {
  const _StageUpgradeRow({
    required this.stageIndex,
    required this.title,
    required this.currentLevel,
    required this.maxLevel,
    required this.canUpgrade,
    required this.costCash,
    required this.playerCash,
    required this.isBusy,
    required this.isArabic,
    required this.onUpgrade,
  });

  final int stageIndex;
  final String title;
  final int currentLevel;
  final int maxLevel;
  final bool canUpgrade;
  final int costCash;
  final int playerCash;
  final bool isBusy;
  final bool isArabic;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isMax = currentLevel >= maxLevel;
    final bool enabled = !isBusy && canUpgrade && !isMax && playerCash >= costCash;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.bgNightSky.withValues(alpha: 0.65),
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: currentLevel > 0
              ? AppColors.borderGoldDark
              : AppColors.borderGoldDark.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            stageIndex == 4 ? LucideIcons.truck : LucideIcons.cog,
            size: 16,
            color: currentLevel > 0
                ? AppColors.goldBright
                : AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$stageIndex. $title',
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  isMax
                      ? (isArabic ? 'المستوى الأقصى' : 'Max Level')
                      : (!canUpgrade
                          ? (isArabic
                              ? 'يتطلب فتح المرحلة ${stageIndex - 1}'
                              : 'Unlock Stage ${stageIndex - 1} first')
                          : 'Lv.$currentLevel / $maxLevel'),
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: currentLevel > 0
                          ? AppColors.neonTechAccent
                          : AppColors.statusWarning,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          KomSecondaryButton(
            key: Key('upgrade_industrial_stage_$stageIndex'),
            label: isMax ? 'MAX' : (isArabic ? 'ترقية' : 'Upgrade'),
            subtitle: isMax
                ? null
                : (isArabic
                    ? '${NumberFormatter.compact(costCash)} كاش'
                    : NumberFormatter.compact(costCash)),
            icon: isMax ? null : LucideIcons.arrowUpRight,
            onPressed: enabled ? onUpgrade : null,
          ),
        ],
      ),
    );
  }
}
