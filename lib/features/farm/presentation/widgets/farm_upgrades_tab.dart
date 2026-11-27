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

class FarmUpgradesTab extends ConsumerWidget {
  const FarmUpgradesTab({
    required this.state,
    required this.farm,
    required this.isArabic,
    super.key,
  });

  final FarmState state;
  final PlayerFarmState farm;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int playerCash = state.profile?.cash ?? 0;
    final bool busy = state.isSubmitting;
    final int workerCost = FarmCalculator.workerHireCost(farm.workersCount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _TrackCard(
          trackKey: 'land',
          icon: LucideIcons.grid2x2,
          title: isArabic ? 'توسيع الأراضي الزراعية' : 'Land Expansion',
          level: farm.landLevel,
          effectText: isArabic
              ? 'الأحواض المفتوحة: ${FarmCalculator.plotCountForLevel(farm.landLevel)} / 16 حوض | السقف اليومي: ${NumberFormatter.compact(FarmCalculator.dailySalesCapCash(farm.landLevel, config: state.globalConfig))}'
              : 'Unlocked Plots: ${FarmCalculator.plotCountForLevel(farm.landLevel)} / 16 | Daily Cap: ${NumberFormatter.compact(FarmCalculator.dailySalesCapCash(farm.landLevel, config: state.globalConfig))}',
          nextEffectText: farm.landLevel >= 4
              ? null
              : (isArabic
                  ? 'المستوى التالي: ${FarmCalculator.plotCountForLevel(farm.landLevel + 1)} حوض'
                  : 'Next Level: ${FarmCalculator.plotCountForLevel(farm.landLevel + 1)} plots'),
          costCash: FarmCalculator.trackUpgradeCost('land', farm.landLevel),
          playerCash: playerCash,
          busy: busy,
          isArabic: isArabic,
        ),
        const SizedBox(height: AppSpacing.xs),
        _TrackCard(
          trackKey: 'irrigation',
          icon: LucideIcons.droplets,
          title: isArabic ? 'شبكات الري الذكية' : 'Smart Irrigation Networks',
          level: farm.irrigationLevel,
          effectText: isArabic
              ? 'تقليص وقت النمو الحالي: -${FarmCalculator.irrigationReductionPct(farm.irrigationLevel)}%'
              : 'Current Grow Time Reduction: -${FarmCalculator.irrigationReductionPct(farm.irrigationLevel)}%',
          nextEffectText: farm.irrigationLevel >= 4
              ? null
              : (isArabic
                  ? 'المستوى التالي: -${FarmCalculator.irrigationReductionPct(farm.irrigationLevel + 1)}%'
                  : 'Next Level: -${FarmCalculator.irrigationReductionPct(farm.irrigationLevel + 1)}%'),
          costCash:
              FarmCalculator.trackUpgradeCost('irrigation', farm.irrigationLevel),
          playerCash: playerCash,
          busy: busy,
          isArabic: isArabic,
        ),
        const SizedBox(height: AppSpacing.xs),
        _TrackCard(
          trackKey: 'fertilizer',
          icon: LucideIcons.leaf,
          title: isArabic ? 'المخصبات والأسمدة' : 'Fertilizers & Soil',
          level: farm.fertilizerLevel,
          effectText: isArabic
              ? 'مضاعفة الإنتاج الحالي: +${FarmCalculator.fertilizerBonusPct(farm.fertilizerLevel)}%'
              : 'Current Harvest Yield Bonus: +${FarmCalculator.fertilizerBonusPct(farm.fertilizerLevel)}%',
          nextEffectText: farm.fertilizerLevel >= 4
              ? null
              : (isArabic
                  ? 'المستوى التالي: +${FarmCalculator.fertilizerBonusPct(farm.fertilizerLevel + 1)}%'
                  : 'Next Level: +${FarmCalculator.fertilizerBonusPct(farm.fertilizerLevel + 1)}%'),
          costCash:
              FarmCalculator.trackUpgradeCost('fertilizer', farm.fertilizerLevel),
          playerCash: playerCash,
          busy: busy,
          isArabic: isArabic,
        ),
        const SizedBox(height: AppSpacing.xs),
        _TrackCard(
          trackKey: 'silo',
          icon: LucideIcons.warehouse,
          title: isArabic ? 'الصوامع والمستودعات' : 'Silos & Cold Storage',
          level: farm.siloLevel,
          effectText: isArabic
              ? 'السعة التخزينية الحالية: ${NumberFormatter.full(farm.siloCapacity)} وحدة (تشمل المحاصيل + المعمل + الحليب + البيض)'
              : 'Current Silo Capacity: ${NumberFormatter.full(farm.siloCapacity)} units (Raw + Processed + Milk + Eggs)',
          nextEffectText: farm.siloLevel >= 4
              ? null
              : (isArabic
                  ? 'المستوى التالي: ${NumberFormatter.full(FarmCalculator.siloCapacityForLevel(farm.siloLevel + 1))} وحدة'
                  : 'Next Level: ${NumberFormatter.full(FarmCalculator.siloCapacityForLevel(farm.siloLevel + 1))} units'),
          costCash: FarmCalculator.trackUpgradeCost('silo', farm.siloLevel),
          playerCash: playerCash,
          busy: busy,
          isArabic: isArabic,
        ),
        const SizedBox(height: AppSpacing.md),

        // Auto-Harvest Workers (0..4 covering up to 16 plots)
        KomPanelCard(
          borderColor: AppColors.neonTechAccent,
          startAccentColor: AppColors.neonTechAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.bot,
                    size: 20,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'فريق عمال الحصاد الآلي'
                          : 'Auto-Harvest Workers Team',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '${farm.workersCount} / ${state.globalConfig.workerMaxCount}',
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.titleSmall!.copyWith(
                            color: AppColors.neonTechAccent,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'كل عامل يحصد 4 أحواض تلقائياً فور نضوجها طالما توجد مساحة في الصومعة. التغطية الحالية: ${farm.autoHarvestCoveragePlots} / 16 حوضاً.'
                    : 'Each worker auto-harvests 4 plots into the Silo whenever space allows. Current coverage: ${farm.autoHarvestCoveragePlots} / 16 plots.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              KomPrimaryButton(
                key: const Key('hire_farm_worker_button'),
                label: farm.workersCount >= state.globalConfig.workerMaxCount
                    ? (isArabic
                        ? 'اكتمل فريق الحصاد الآلي (4/4)'
                        : 'Max Workers Hired (4/4)')
                    : (isArabic
                        ? 'توظيف عامل جديد (${NumberFormatter.compact(workerCost)} كاش)'
                        : 'Hire Worker (${NumberFormatter.compact(workerCost)} Cash)'),
                icon: LucideIcons.userPlus,
                isExpanded: true,
                onPressed: !busy &&
                        farm.workersCount < state.globalConfig.workerMaxCount &&
                        playerCash >= workerCost
                    ? () => unawaited(
                          ref.read(farmControllerProvider.notifier).hireWorker(),
                        )
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrackCard extends ConsumerWidget {
  const _TrackCard({
    required this.trackKey,
    required this.icon,
    required this.title,
    required this.level,
    required this.effectText,
    required this.nextEffectText,
    required this.costCash,
    required this.playerCash,
    required this.busy,
    required this.isArabic,
  });

  final String trackKey;
  final IconData icon;
  final String title;
  final int level;
  final String effectText;
  final String? nextEffectText;
  final int costCash;
  final int playerCash;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isMax = level >= 4;

    return KomPanelCard(
      padding: AppSpacing.compactPadding,
      borderColor: isMax ? AppColors.statusSuccess : AppColors.borderGoldDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 18, color: AppColors.goldBright),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(title, style: textTheme.titleSmall),
              ),
              Text(
                'Lv $level / 4',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(effectText, style: textTheme.bodySmall),
          if (nextEffectText != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              nextEffectText!,
              style: AppTypography.tabular(
                textTheme.labelSmall!.copyWith(color: AppColors.neonTechAccent),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          KomSecondaryButton(
            key: Key('upgrade_track_$trackKey'),
            label: isMax
                ? (isArabic ? 'المستوى الأقصى' : 'MAX LEVEL')
                : (isArabic
                    ? 'ترقية إلى المستوى ${level + 1} (${NumberFormatter.compact(costCash)} كاش)'
                    : 'Upgrade to Lv ${level + 1} (${NumberFormatter.compact(costCash)} Cash)'),
            icon: isMax ? LucideIcons.circleCheck : LucideIcons.arrowUpRight,
            isExpanded: true,
            onPressed: !busy && !isMax && playerCash >= costCash
                ? () => unawaited(
                      ref
                          .read(farmControllerProvider.notifier)
                          .upgradeTrack(trackKey),
                    )
                : null,
          ),
        ],
      ),
    );
  }
}
