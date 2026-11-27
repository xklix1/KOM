import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/farm/application/farm_controller.dart';
import 'package:kom/features/farm/domain/farm_models.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class FarmPlotsTab extends ConsumerWidget {
  const FarmPlotsTab({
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
    final FarmCropConfig selectedCrop = state.selectedCrop;
    final int unlockedCount = farm.unlockedPlotCount;
    final int playerCash = state.profile?.cash ?? 0;
    final int playerBullion = state.profile?.bullion ?? 0;
    final bool busy = state.isSubmitting;

    final int effSecs = FarmCalculator.effectiveGrowSeconds(
      selectedCrop.baseDurationSecs,
      farm.irrigationLevel,
    );
    final int effYield = FarmCalculator.effectiveYield(
      selectedCrop.baseYield,
      farm.fertilizerLevel,
    );

    final Map<int, FarmPlot> plotsByIndex = <int, FarmPlot>{
      for (final FarmPlot p in state.plots) p.plotIndex: p,
    };

    int emptyCount = 0;
    int growingCount = 0;
    int readyCount = 0;
    for (int idx = 1; idx <= unlockedCount; idx++) {
      final FarmPlot p = plotsByIndex[idx] ?? FarmPlot(userId: farm.userId, plotIndex: idx);
      if (p.isEmpty) {
        emptyCount++;
      } else if (p.isReadyAt(serverNowUtc)) {
        readyCount++;
      } else {
        growingCount++;
      }
    }

    final int compostCost = state.globalConfig.compostBoostCost;
    final bool canApplyCompost =
        !busy && farm.compostCount >= compostCost && growingCount > 0;
    final bool canPlantAll =
        !busy && emptyCount > 0 && playerCash >= selectedCrop.seedCostCash;
    final bool canHarvestAll = !busy && readyCount > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Crop selector strip
        KomPanelCard(
          padding: AppSpacing.compactPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic ? 'اختر المحصول للزراعة' : 'Select Crop to Plant',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final FarmCropConfig crop in state.crops) ...<Widget>[
                      _CropChip(
                        key: Key('crop_chip_${crop.cropKey}'),
                        crop: crop,
                        selected: crop.cropKey == selectedCrop.cropKey,
                        irrigationLevel: farm.irrigationLevel,
                        fertilizerLevel: farm.fertilizerLevel,
                        isArabic: isArabic,
                        onTap: () => ref
                            .read(farmControllerProvider.notifier)
                            .selectCrop(crop.cropKey),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'البذور: ${NumberFormatter.full(selectedCrop.seedCostCash)} | المدة الفعلية: ${formatCountdown(Duration(seconds: effSecs), isArabic: true)} | الإنتاج: $effYield وحدة | البيع: ${selectedCrop.unitSellCash}'
                    : 'Seed: ${NumberFormatter.full(selectedCrop.seedCostCash)} | Effective: ${formatCountdown(Duration(seconds: effSecs), isArabic: false)} | Yield: $effYield | Sell: ${selectedCrop.unitSellCash}',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(
                    color: AppColors.neonTechAccent,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Batch Actions: Plant All / Harvest All / Organic Compost Boost (-35%)
        Row(
          children: <Widget>[
            Expanded(
              child: KomPrimaryButton(
                key: const Key('farm_plant_all_button'),
                label: isArabic
                    ? 'زراعة الكل ($emptyCount)'
                    : 'Plant All ($emptyCount)',
                icon: LucideIcons.sprout,
                isExpanded: true,
                onPressed: canPlantAll
                    ? () => unawaited(
                          ref.read(farmControllerProvider.notifier).plantAll(),
                        )
                    : null,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: KomSecondaryButton(
                key: const Key('farm_harvest_all_button'),
                label: isArabic
                    ? 'حصاد الكل ($readyCount)'
                    : 'Harvest All ($readyCount)',
                icon: LucideIcons.packageCheck,
                isExpanded: true,
                onPressed: canHarvestAll
                    ? () => unawaited(
                          ref.read(farmControllerProvider.notifier).harvestAll(),
                        )
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        KomAccentButton(
          key: const Key('farm_apply_compost_button'),
          label: isArabic
              ? 'تسميد عضوي فوري -35% من الوقت المتبقي (التكلفة: $compostCost | المتاح: ${farm.compostCount}/${state.globalConfig.compostMaxPit})'
              : 'Apply Organic Compost -35% Time (Cost: $compostCost | Have: ${farm.compostCount}/${state.globalConfig.compostMaxPit})',
          icon: LucideIcons.sparkles,
          isExpanded: true,
          onPressed: canApplyCompost
              ? () => unawaited(
                    ref.read(farmControllerProvider.notifier).applyCompost(),
                  )
              : null,
        ),
        const SizedBox(height: AppSpacing.md),

        // 2-Column Agricultural Plots Grid (up to 16)
        for (int rowStart = 1; rowStart <= 16; rowStart += 2) ...<Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _PlotCard(
                  plotIndex: rowStart,
                  unlocked: rowStart <= unlockedCount,
                  autoHarvestCovered:
                      rowStart <= farm.autoHarvestCoveragePlots,
                  plot: plotsByIndex[rowStart] ??
                      FarmPlot(userId: farm.userId, plotIndex: rowStart),
                  crops: state.crops,
                  selectedCrop: selectedCrop,
                  playerCash: playerCash,
                  playerBullion: playerBullion,
                  economyConfig: state.economyGlobalConfig,
                  serverNowUtc: serverNowUtc,
                  busy: busy,
                  isArabic: isArabic,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _PlotCard(
                  plotIndex: rowStart + 1,
                  unlocked: (rowStart + 1) <= unlockedCount,
                  autoHarvestCovered:
                      (rowStart + 1) <= farm.autoHarvestCoveragePlots,
                  plot: plotsByIndex[rowStart + 1] ??
                      FarmPlot(userId: farm.userId, plotIndex: rowStart + 1),
                  crops: state.crops,
                  selectedCrop: selectedCrop,
                  playerCash: playerCash,
                  playerBullion: playerBullion,
                  economyConfig: state.economyGlobalConfig,
                  serverNowUtc: serverNowUtc,
                  busy: busy,
                  isArabic: isArabic,
                ),
              ),
            ],
          ),
          if (rowStart < 15) const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _CropChip extends StatelessWidget {
  const _CropChip({
    required this.crop,
    required this.selected,
    required this.irrigationLevel,
    required this.fertilizerLevel,
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final FarmCropConfig crop;
  final bool selected;
  final int irrigationLevel;
  final int fertilizerLevel;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int secs = FarmCalculator.effectiveGrowSeconds(
      crop.baseDurationSecs,
      irrigationLevel,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.xs,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.goldPrimary.withValues(alpha: 0.2)
                : AppColors.bgNightSky,
            borderRadius: AppRadii.chipRadius,
            border: Border.all(
              color: selected ? AppColors.goldBright : AppColors.borderGoldDark,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                crop.localizedName(isArabic: isArabic),
                style: textTheme.labelMedium?.copyWith(
                  color: selected ? AppColors.goldBright : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${NumberFormatter.compact(crop.seedCostCash)} | ${formatCountdown(Duration(seconds: secs), isArabic: isArabic)}',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(
                    color: AppColors.textSecondary,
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

class _PlotCard extends ConsumerWidget {
  const _PlotCard({
    required this.plotIndex,
    required this.unlocked,
    required this.autoHarvestCovered,
    required this.plot,
    required this.crops,
    required this.selectedCrop,
    required this.playerCash,
    required this.playerBullion,
    required this.economyConfig,
    required this.serverNowUtc,
    required this.busy,
    required this.isArabic,
  });

  final int plotIndex;
  final bool unlocked;
  final bool autoHarvestCovered;
  final FarmPlot plot;
  final List<FarmCropConfig> crops;
  final FarmCropConfig selectedCrop;
  final int playerCash;
  final int playerBullion;
  final Object economyConfig;
  final DateTime serverNowUtc;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (!unlocked) {
      return KomPanelCard(
        key: Key('plot_card_$plotIndex'),
        padding: AppSpacing.compactPadding,
        borderColor: AppColors.borderGoldDark.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.lock,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  isArabic ? 'حوض #$plotIndex' : 'Plot #$plotIndex',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isArabic
                  ? 'يُفتح عبر توسيع الأراضي'
                  : 'Unlock via Land Expansion',
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final bool isEmpty = plot.isEmpty;
    final bool isReady = plot.isReadyAt(serverNowUtc);
    final bool isGrowing = plot.isGrowingAt(serverNowUtc);
    final Duration remaining = isGrowing && plot.readyAt != null
        ? ref.read(serverTimeProvider.notifier).remainingUntil(plot.readyAt!)
        : Duration.zero;
    final int speedupCost = BullionSpeedupCalculator.costForDuration(remaining);

    final Color borderColor = isReady
        ? AppColors.statusSuccess
        : (isGrowing ? AppColors.neonTechAccent : AppColors.borderGoldDark);

    return KomPanelCard(
      key: Key('plot_card_$plotIndex'),
      padding: AppSpacing.compactPadding,
      borderColor: borderColor,
      startAccentColor: isReady
          ? AppColors.statusSuccess
          : (isGrowing ? AppColors.neonTechAccent : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  isArabic ? 'حوض #$plotIndex' : 'Plot #$plotIndex',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (autoHarvestCovered)
                const Tooltip(
                  message: 'Auto-Harvest Covered',
                  child: Icon(
                    LucideIcons.bot,
                    size: 14,
                    color: AppColors.statusSuccess,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (isEmpty) ...<Widget>[
            Text(
              isArabic ? 'حوض جاهز للزراعة' : 'Empty Plot',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xs),
            KomSecondaryButton(
              key: Key('plot_plant_btn_$plotIndex'),
              label: isArabic
                  ? 'زراعة (${NumberFormatter.compact(selectedCrop.seedCostCash)})'
                  : 'Plant (${NumberFormatter.compact(selectedCrop.seedCostCash)})',
              icon: LucideIcons.sprout,
              isExpanded: true,
              onPressed: !busy && playerCash >= selectedCrop.seedCostCash
                  ? () => unawaited(
                        ref.read(farmControllerProvider.notifier).plantPlot(
                              plotIndex,
                            ),
                      )
                  : null,
            ),
          ] else if (isReady) ...<Widget>[
            Text(
              FarmCalculator.itemDisplayName(
                plot.cropKey!,
                isArabic: isArabic,
                crops: crops,
              ),
              style: textTheme.labelLarge?.copyWith(
                color: AppColors.statusSuccess,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              isArabic
                  ? 'جاهز للحصاد: +${plot.expectedYield} وحدة'
                  : 'Ready: +${plot.expectedYield} units',
              style: AppTypography.tabular(
                textTheme.labelSmall!.copyWith(color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            KomPrimaryButton(
              key: Key('plot_harvest_btn_$plotIndex'),
              label: isArabic ? 'حصاد إلى الصومعة' : 'Harvest',
              icon: LucideIcons.packageCheck,
              isExpanded: true,
              onPressed: !busy
                  ? () => unawaited(
                        ref
                            .read(farmControllerProvider.notifier)
                            .harvestPlot(plotIndex),
                      )
                  : null,
            ),
          ] else ...<Widget>[
            Text(
              FarmCalculator.itemDisplayName(
                plot.cropKey!,
                isArabic: isArabic,
                crops: crops,
              ),
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  '+${plot.expectedYield}',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Text(
                  formatCountdown(remaining, isArabic: isArabic),
                  style: AppTypography.timer.copyWith(fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: AppRadii.pillRadius,
              child: LinearProgressIndicator(
                value: plot.progressAt(serverNowUtc),
                minHeight: 6,
                backgroundColor: AppColors.bgNightSky,
                color: AppColors.neonTechAccent,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            KomAccentButton(
              key: Key('plot_speedup_btn_$plotIndex'),
              label: speedupCost == 0
                  ? (isArabic ? 'إنهاء مجاني' : 'Free Finish')
                  : (isArabic
                      ? 'تسريع ($speedupCost سبيكة)'
                      : 'Finish ($speedupCost)'),
              icon: LucideIcons.zap,
              isExpanded: true,
              onPressed: !busy && playerBullion >= speedupCost
                  ? () async {
                      final bool ok = await showBullionSpeedupConfirmDialog(
                        context,
                        isArabic: isArabic,
                        actionTitle: isArabic
                            ? 'إنهاء نمو الحوض #$plotIndex فوراً.'
                            : 'Instantly finish growing Plot #$plotIndex.',
                        bullionCost: speedupCost,
                        bullionBalance: playerBullion,
                      );
                      if (ok && context.mounted) {
                        unawaited(
                          ref
                              .read(farmControllerProvider.notifier)
                              .speedupPlot(plotIndex),
                        );
                      }
                    }
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}
