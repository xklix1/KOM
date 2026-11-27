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

class FarmLivestockTab extends ConsumerWidget {
  const FarmLivestockTab({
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
    final TextTheme textTheme = Theme.of(context).textTheme;
    final FarmGlobalConfig cfg = state.globalConfig;
    final int playerCash = state.profile?.cash ?? 0;
    final bool busy = state.isSubmitting;

    final int cowCost = FarmCalculator.cowCost(farm.cowsCount, config: cfg);
    final int henCost = FarmCalculator.henCost(farm.hensCount, config: cfg);
    final int compostRate = FarmCalculator.compostPerTickForCows(farm.cowsCount);
    final int milkOwned = state.inventory['milk'] ?? 0;
    final int eggsOwned = state.inventory['eggs'] ?? 0;
    final bool canBoost = !busy && farm.compostCount >= cfg.compostBoostCost;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomSecondaryButton(
          key: const Key('farm_sync_livestock_button'),
          label: isArabic
              ? 'مزامنة وتحصيل إنتاج الحظيرة والسماد الآن'
              : 'Sync Livestock & Compost Output Now',
          icon: LucideIcons.refreshCw,
          isExpanded: true,
          onPressed: !busy
              ? () => unawaited(
                    ref.read(farmControllerProvider.notifier).syncNow(),
                  )
              : null,
        ),
        const SizedBox(height: AppSpacing.md),

        // 1. Holstein Dairy Cows
        KomPanelCard(
          borderColor: AppColors.goldPrimary,
          startAccentColor: AppColors.goldBright,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.milk,
                    size: 20,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'حظيرة أبقار الهولشتاين الحلوب'
                          : 'Holstein Dairy Cows Barn',
                      style: textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '${farm.cowsCount} / ${cfg.cowMaxCount}',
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
                    ? 'تنتج كل بقرة ${cfg.cowMilkPerTick} زجاجات حليب كل ${cfg.cowIntervalSecs} ثانية، كما تغذي حفرة السماد العضوي تلقائياً. المخزون الحالي: $milkOwned زجاجة حليب.'
                    : 'Each cow yields ${cfg.cowMilkPerTick} milk every ${cfg.cowIntervalSecs}s and generates organic compost. Owned: $milkOwned milk.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              KomPrimaryButton(
                key: const Key('farm_buy_cow_button'),
                label: farm.cowsCount >= cfg.cowMaxCount
                    ? (isArabic ? 'اكتملت سعة الأبقار (8/8)' : 'Max Cows (8/8)')
                    : (isArabic
                        ? 'شراء بقرة هولشتاين (${NumberFormatter.compact(cowCost)} كاش)'
                        : 'Buy Holstein Cow (${NumberFormatter.compact(cowCost)} Cash)'),
                icon: LucideIcons.plus,
                isExpanded: true,
                onPressed: !busy &&
                        farm.cowsCount < cfg.cowMaxCount &&
                        playerCash >= cowCost
                    ? () => unawaited(
                          ref
                              .read(farmControllerProvider.notifier)
                              .buyLivestock('cow'),
                        )
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 2. Organic Compost Pit
        KomPanelCard(
          borderColor: AppColors.statusSuccess,
          startAccentColor: AppColors.statusSuccess,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.sparkles,
                    size: 20,
                    color: AppColors.statusSuccess,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'حفرة السماد العضوي (توربو الأحواض)'
                          : 'Organic Compost Pit',
                      style: textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '${farm.compostCount} / ${cfg.compostMaxPit}',
                    style: AppTypography.tabular(
                      textTheme.titleSmall!.copyWith(
                        color: AppColors.statusSuccess,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: LinearProgressIndicator(
                  value: (farm.compostCount / cfg.compostMaxPit).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: AppColors.bgNightSky,
                  color: AppColors.statusSuccess,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'الإنتاج الحالي من الأبقار: +$compostRate وحدة كل 4 دقائق (الحد الأقصى ${cfg.compostMaxPit}). صرف ${cfg.compostBoostCost} وحدات يقلّص الوقت المتبقي لكل الأحواض بنسبة -${cfg.compostReductionPct}%.'
                    : 'Current rate from cows: +$compostRate every 4 min (Cap ${cfg.compostMaxPit}). Spending ${cfg.compostBoostCost} units cuts active grow time by -${cfg.compostReductionPct}%.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              KomAccentButton(
                label: isArabic
                    ? 'تطبيق التسميد الفوري (-${cfg.compostReductionPct}% وقت)'
                    : 'Apply Compost Boost (-${cfg.compostReductionPct}% Time)',
                icon: LucideIcons.zap,
                isExpanded: true,
                onPressed: canBoost
                    ? () => unawaited(
                          ref
                              .read(farmControllerProvider.notifier)
                              .applyCompost(),
                        )
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 3. Laying Hen Coops
        KomPanelCard(
          borderColor: AppColors.neonTechAccent,
          startAccentColor: AppColors.neonTechAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.egg,
                    size: 20,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic ? 'عنابر الدجاج البياض' : 'Laying Hen Coops',
                      style: textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '${farm.hensCount} / ${cfg.henMaxCount}',
                    style: AppTypography.tabular(
                      textTheme.titleSmall!.copyWith(
                        color: AppColors.neonTechAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'تنتج كل حظيرة ${cfg.henEggsPerTick} كرتونة بيض مزارع كل دقيقتين داخل الصومعة. المخزون الحالي: $eggsOwned كرتونة بيض.'
                    : 'Each coop produces ${cfg.henEggsPerTick} egg carton every 2 min into your Silo. Owned: $eggsOwned cartons.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              KomPrimaryButton(
                key: const Key('farm_buy_hen_button'),
                label: farm.hensCount >= cfg.henMaxCount
                    ? (isArabic
                        ? 'اكتملت سعة العنابر (10/10)'
                        : 'Max Coops (10/10)')
                    : (isArabic
                        ? 'إضافة حظيرة دجاج (${NumberFormatter.compact(henCost)} كاش)'
                        : 'Add Hen Coop (${NumberFormatter.compact(henCost)} Cash)'),
                icon: LucideIcons.plus,
                isExpanded: true,
                onPressed: !busy &&
                        farm.hensCount < cfg.henMaxCount &&
                        playerCash >= henCost
                    ? () => unawaited(
                          ref
                              .read(farmControllerProvider.notifier)
                              .buyLivestock('hen'),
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
