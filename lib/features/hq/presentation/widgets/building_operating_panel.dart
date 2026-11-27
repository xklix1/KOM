import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BuildingOperatingPanel extends ConsumerWidget {
  const BuildingOperatingPanel({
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
    final BuildingOperatingMetrics metrics = hqState.metricsFor(
      building,
      serverNowUtc,
    );
    final BuildingEconomyConfig? config = metrics.config;
    if (!metrics.isRevenueBuilding || config == null) {
      return const SizedBox.shrink();
    }

    final int playerCash = hqState.profile?.cash ?? 0;
    final bool busy = hqState.isAnyMutationBusy;
    final bool isThisBusy = hqState.isOperatingActionBusy &&
        hqState.operatingBuildingKey == building.buildingKey;

    final int hire1Cost = OperatingEconomyCalculator.computeHireBatchCost(
      metrics: metrics,
      globalConfig: hqState.economyGlobalConfig,
      count: 1,
    );
    final int hire5Cost = OperatingEconomyCalculator.computeHireBatchCost(
      metrics: metrics,
      globalConfig: hqState.economyGlobalConfig,
      count: 5,
    );
    final RestockQuote restock6h = OperatingEconomyCalculator.computeRestockQuote(
      metrics: metrics,
      requestedHours: hqState.economyGlobalConfig.defaultSupplyPackHours,
    );
    final RestockQuote restockFull =
        OperatingEconomyCalculator.computeRestockQuote(
      metrics: metrics,
      requestedHours: 0,
    );

    final double supplyRatio = metrics.storageCapSeconds > 0
        ? (metrics.remainingSupplySeconds / metrics.storageCapSeconds)
            .clamp(0.0, 1.0)
        : 0.0;
    final String roleLabel = isArabic ? config.roleLabelAr : config.roleLabelEn;
    final String multiplierText =
        'x${metrics.workerMultiplier.toStringAsFixed(2)}';
    final GameResourceType outputRes = metrics.outputResource;
    final bool isPassive = metrics.isPassiveResourceBuilding;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. Live Earnings & Atomic Collect Card
        KomPanelCard(
          borderColor: metrics.accruedCash > 0
              ? outputRes.accentColor
              : AppColors.borderGoldDark,
          startAccentColor: metrics.isSupplyDepleted && !isPassive
              ? AppColors.statusDanger
              : outputRes.accentColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    metrics.isSupplyDepleted && !isPassive
                        ? LucideIcons.circleAlert
                        : outputRes.icon,
                    size: 18,
                    color: metrics.isSupplyDepleted && !isPassive
                        ? AppColors.statusDanger
                        : outputRes.accentColor,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isPassive
                          ? (isArabic
                              ? 'إنتاج المورد الجاهز للتحصيل'
                              : 'Accrued Resource Output')
                          : (isArabic
                              ? 'الأرباح الجاهزة للتحصيل'
                              : 'Accrued Operating Earnings'),
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: (metrics.isSupplyDepleted && !isPassive
                              ? AppColors.statusDanger
                              : AppColors.statusSuccess)
                          .withValues(alpha: 0.16),
                      borderRadius: AppRadii.chipRadius,
                    ),
                    child: Text(
                      isPassive
                          ? (isArabic ? 'إنتاج تلقائي' : 'Auto Output')
                          : (metrics.isSupplyDepleted
                              ? (isArabic
                                  ? 'متوقف — نفد التوريد'
                                  : 'Paused (No Supply)')
                              : (isArabic ? 'قيد التشغيل' : 'Operating')),
                      style: textTheme.labelSmall?.copyWith(
                        color: metrics.isSupplyDepleted && !isPassive
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${NumberFormatter.full(metrics.accruedCash)} ${outputRes.label(isArabic: isArabic)}',
                          key: const Key('operating_accrued_cash_value'),
                          style: AppTypography.tabular(
                            textTheme.headlineSmall!.copyWith(
                              color: outputRes.accentColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isPassive
                              ? (isArabic
                                  ? 'معدل الإنتاج: +${NumberFormatter.full(metrics.netProfitPerHour)} ${outputRes.label(isArabic: true)} / ساعة'
                                  : 'Output Rate: +${NumberFormatter.full(metrics.netProfitPerHour)} ${outputRes.label(isArabic: false)} / hr')
                              : (isArabic
                                  ? 'صافي الربح: +${NumberFormatter.full(metrics.netProfitPerHour)} / ساعة'
                                  : 'Net Profit: +${NumberFormatter.full(metrics.netProfitPerHour)} / hr'),
                          style: AppTypography.tabular(
                            textTheme.labelMedium!.copyWith(
                              color: AppColors.statusSuccess,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  KomPrimaryButton(
                    key: const Key('collect_building_income_button'),
                    label: isThisBusy
                        ? (isArabic ? 'جارٍ...' : 'Wait...')
                        : (isArabic ? 'تحصيل' : 'Collect'),
                    icon: LucideIcons.download,
                    onPressed: !busy && metrics.accruedCash > 0
                        ? () => unawaited(
                              ref
                                  .read(hqControllerProvider.notifier)
                                  .collectBuildingIncome(building),
                            )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isPassive
                    ? (isArabic
                        ? 'مورد الإنتاج: ${outputRes.label(isArabic: true)} | سعة التخزين التلقائي: ${metrics.storageCapHours} ساعة'
                        : 'Produces: ${outputRes.label(isArabic: false)} | Accumulation Cap: ${metrics.storageCapHours}h')
                    : (isArabic
                        ? 'الإيراد ${NumberFormatter.compact(metrics.grossRevenuePerHour)}/س  |  البضاعة -${NumberFormatter.compact(metrics.cogsPerHour)}/س  |  الرواتب -${NumberFormatter.compact(metrics.wagesPerHour)}/س'
                        : 'Gross ${NumberFormatter.compact(metrics.grossRevenuePerHour)}/h  |  COGS -${NumberFormatter.compact(metrics.cogsPerHour)}/h  |  Wages -${NumberFormatter.compact(metrics.wagesPerHour)}/h'),
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 2. Supply & Storage Cap Card (passive automated card for resource buildings)
        if (isPassive)
          KomPanelCard(
            child: Row(
              children: <Widget>[
                Icon(
                  outputRes.icon,
                  size: 18,
                  color: outputRes.accentColor,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'منشأة استخراج تلقائي للموارد — يستمر الإنتاج دون توريد نقدي ويدخل في زر تحصيل الكل.'
                        : 'Passive resource extractor — runs automatically without manual cash restock and is included in Collect All.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.packageCheck,
                    size: 18,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'سلاسل التوريد وسعة التخزين'
                          : 'Supply Chain & Storage Cap',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    isArabic
                        ? 'السقف ${metrics.storageCapHours} ساعة'
                        : 'Cap ${metrics.storageCapHours}h',
                    style: AppTypography.tabular(
                      textTheme.labelSmall!.copyWith(
                        color: AppColors.neonTechAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    isArabic ? 'التوريد المتبقي' : 'Remaining Supply',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    metrics.isSupplyDepleted
                        ? '00:00:00'
                        : formatCountdown(
                            Duration(seconds: metrics.remainingSupplySeconds),
                            isArabic: isArabic,
                          ),
                    key: const Key('operating_supply_remaining_value'),
                    style: AppTypography.tabular(
                      textTheme.labelLarge!.copyWith(
                        color: metrics.isSupplyDepleted
                            ? AppColors.statusDanger
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: LinearProgressIndicator(
                  value: supplyRatio,
                  minHeight: 7,
                  backgroundColor: AppColors.bgNightSky,
                  color: metrics.isSupplyDepleted
                      ? AppColors.statusDanger
                      : AppColors.neonTechAccent,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'تكلفة التوريد: ${NumberFormatter.full(metrics.supplyCostPerHour)} كاش/ساعة${hqState.worldMineDiscountBps > 0 ? ' (خصم المناجم -${(hqState.worldMineDiscountBps / 100).toStringAsFixed(0)}%)' : ''}'
                    : 'Supply Cost: ${NumberFormatter.full(metrics.supplyCostPerHour)} Cash/hr${hqState.worldMineDiscountBps > 0 ? ' (Mine bonus -${(hqState.worldMineDiscountBps / 100).toStringAsFixed(0)}%)' : ''}',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              KomResponsiveActionPair(
                stackBelowWidth: 290,
                first: KomSecondaryButton(
                  key: const Key('restock_6h_button'),
                  isExpanded: true,
                  label: restock6h.addedSeconds > 0
                      ? (isArabic
                          ? 'توريد +${hqState.economyGlobalConfig.defaultSupplyPackHours} ساعات'
                          : 'Supply +${hqState.economyGlobalConfig.defaultSupplyPackHours}h')
                      : (isArabic ? 'التوريد ممتلئ' : 'Supply Full'),
                  subtitle: restock6h.addedSeconds > 0
                      ? (isArabic
                          ? 'التكلفة: ${NumberFormatter.full(restock6h.cashCost)} كاش'
                          : 'Cost: ${NumberFormatter.full(restock6h.cashCost)} Cash')
                      : (isArabic ? 'وصل للسقف الأقصى' : 'At Max Cap'),
                  icon: LucideIcons.truck,
                  onPressed: !busy &&
                          restock6h.addedSeconds > 0 &&
                          playerCash >= restock6h.cashCost
                      ? () => unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .restockBuildingSupply(
                                  building,
                                  hqState.economyGlobalConfig
                                      .defaultSupplyPackHours,
                                ),
                          )
                      : null,
                ),
                second: KomSecondaryButton(
                  key: const Key('restock_full_button'),
                  isExpanded: true,
                  label: restockFull.addedSeconds > 0
                      ? (isArabic ? 'تعبئة كاملة' : 'Fill Max')
                      : (isArabic ? 'التوريد مكتمل' : 'Maxed'),
                  subtitle: restockFull.addedSeconds > 0
                      ? (isArabic
                          ? 'التكلفة: ${NumberFormatter.full(restockFull.cashCost)} كاش'
                          : 'Cost: ${NumberFormatter.full(restockFull.cashCost)} Cash')
                      : (isArabic ? 'وصل للسقف الأقصى' : 'Full'),
                  icon: LucideIcons.batteryCharging,
                  onPressed: !busy &&
                          restockFull.addedSeconds > 0 &&
                          playerCash >= restockFull.cashCost
                      ? () => unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .restockBuildingSupply(building, 0),
                          )
                      : null,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 3. Workers & Productivity Card
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.users,
                    size: 18,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'الكوادر العاملة ($roleLabel)'
                          : 'Workforce ($roleLabel)',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '${metrics.effectiveWorkers} / ${metrics.maxWorkers} ($multiplierText)',
                    key: const Key('operating_workers_count_value'),
                    style: AppTypography.tabular(
                      textTheme.labelLarge!.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: LinearProgressIndicator(
                  value: metrics.maxWorkers > 0
                      ? (metrics.effectiveWorkers / metrics.maxWorkers)
                          .clamp(0.0, 1.0)
                      : 0.0,
                  minHeight: 7,
                  backgroundColor: AppColors.bgNightSky,
                  color: AppColors.goldBright,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Builder(
                builder: (BuildContext context) {
                  final int perWorkerWage =
                      (config.workerWagePerHour * (1.0 + 0.08 * (building.level - 1)))
                          .round();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        isArabic
                            ? 'السقف يزيد بترقية المبنى ومكتب التوظيف (الحالي Lv.${hqState.hrOfficeLevel})'
                            : 'Cap scales with building & HR Office level (Lv.${hqState.hrOfficeLevel})',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isArabic
                            ? 'أجر العامل التشغيلي: ${perWorkerWage > 0 ? '${NumberFormatter.full(perWorkerWage)} كاش/ساعة' : 'تلقائي (بدون أجر)'}'
                            : 'Operating Wage: ${perWorkerWage > 0 ? '${NumberFormatter.full(perWorkerWage)} Cash/hr per worker' : 'Automated (No wage)'}',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: perWorkerWage > 0
                                ? AppColors.goldBright
                                : AppColors.statusSuccess,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              KomResponsiveActionPair(
                stackBelowWidth: 290,
                first: KomSecondaryButton(
                  key: const Key('hire_1_worker_button'),
                  isExpanded: true,
                  label: hire1Cost > 0
                      ? (isArabic ? 'توظيف +1 عامل' : 'Hire +1 Worker')
                      : (isArabic ? 'السقف مكتمل' : 'Max Cap'),
                  subtitle: hire1Cost > 0
                      ? (isArabic
                          ? 'التكلفة: ${NumberFormatter.full(hire1Cost)} كاش'
                          : 'Cost: ${NumberFormatter.full(hire1Cost)} Cash')
                      : (isArabic ? 'الحد الأقصى' : 'Maxed'),
                  icon: LucideIcons.userPlus,
                  onPressed: !busy &&
                          metrics.effectiveWorkers < metrics.maxWorkers &&
                          playerCash >= hire1Cost
                      ? () => unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .hireBuildingWorkers(building, 1),
                          )
                      : null,
                ),
                second: KomSecondaryButton(
                  key: const Key('hire_5_workers_button'),
                  isExpanded: true,
                  label: hire5Cost > 0
                      ? (isArabic ? 'توظيف +5 دفعة' : 'Hire +5 Batch')
                      : (isArabic ? 'السقف مكتمل' : 'Max Cap'),
                  subtitle: hire5Cost > 0
                      ? (isArabic
                          ? 'التكلفة: ${NumberFormatter.full(hire5Cost)} كاش'
                          : 'Cost: ${NumberFormatter.full(hire5Cost)} Cash')
                      : (isArabic ? 'الحد الأقصى' : 'Maxed'),
                  icon: LucideIcons.users,
                  onPressed: !busy &&
                          metrics.effectiveWorkers < metrics.maxWorkers &&
                          playerCash >= hire5Cost
                      ? () => unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .hireBuildingWorkers(building, 5),
                          )
                      : null,
                ),
              ),
            ],
          ),
        ),

        // 4. Contextual Franchise Card (ONLY shown on the 5 commercial buildings)
        if (metrics.franchiseEligible) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          KomPanelCard(
            borderColor: metrics.franchiseUnlocked
                ? AppColors.statusSuccess
                : AppColors.goldPrimary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      LucideIcons.award,
                      size: 18,
                      color: metrics.franchiseUnlocked
                          ? AppColors.statusSuccess
                          : AppColors.goldBright,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'الامتياز التجاري (+10% قوة التسعير)'
                            : 'Commercial Franchise (+10% Pricing)',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  metrics.franchiseUnlocked
                      ? (isArabic
                          ? 'مفعّل بالكامل — يرفع سعر بيع الوحدة بنسبة 10% بشكل دائم.'
                          : 'Active — permanently boosts unit selling price by 10%.')
                      : (building.level < metrics.franchiseUnlockLevel
                          ? (isArabic
                              ? 'يُفتح عند وصول المشروع إلى المستوى ${metrics.franchiseUnlockLevel} (التكلفة: ${NumberFormatter.full(metrics.franchiseCostCash)} كاش).'
                              : 'Unlocks at building level ${metrics.franchiseUnlockLevel} (Cost: ${NumberFormatter.full(metrics.franchiseCostCash)} Cash).')
                          : (isArabic
                              ? 'جاهز للتفعيل الآن مقابل ${NumberFormatter.full(metrics.franchiseCostCash)} كاش.'
                              : 'Ready to unlock for ${NumberFormatter.full(metrics.franchiseCostCash)} Cash.')),
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: metrics.franchiseUnlocked
                          ? AppColors.statusSuccess
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                if (!metrics.franchiseUnlocked) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  KomPrimaryButton(
                    key: const Key('unlock_franchise_button'),
                    label: isArabic
                        ? 'تفعيل الامتياز (${NumberFormatter.compact(metrics.franchiseCostCash)})'
                        : 'Unlock Franchise (${NumberFormatter.compact(metrics.franchiseCostCash)})',
                    icon: LucideIcons.sparkles,
                    isExpanded: true,
                    onPressed: !busy &&
                            building.level >= metrics.franchiseUnlockLevel &&
                            playerCash >= metrics.franchiseCostCash
                        ? () => unawaited(
                              ref
                                  .read(hqControllerProvider.notifier)
                                  .unlockBuildingFranchise(building),
                            )
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
