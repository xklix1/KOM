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

class TradeFactoriesTab extends ConsumerWidget {
  const TradeFactoriesTab({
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
    final int whUsed = TradeCalculator.warehouseUsed(state.warehouse) +
        TradeCalculator.inTransitImportContainers(state.shipments);
    final int whFree = (company.warehouseCapacity - whUsed).clamp(0, 50);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          padding: AppSpacing.compactPadding,
          borderColor: AppColors.neonTechAccent,
          startAccentColor: AppColors.neonTechAccent,
          child: Text(
            isArabic
                ? 'قانون عنق الزجاجة: سرعة المصنع تعتمد على أقل خط من الخطوط الثلاثة الأولى، ويُخصم -5% كفاءة لكل مستوى فارق (حتى -35% كحد أقصى). تحويل الإنتاج لحاويات تصدير مجاني 100%، بينما البيع الفوري يخصم -15% صيانة.'
                : 'Bottleneck Law: Output scales by min(S1, S2, S3) with -5% efficiency penalty per level gap (65% floor). Converting to export containers is 100% FREE; instant factory sell incurs a -15% fee.',
            style: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final TradeSectorConfig cfg in state.sectorsConfig) ...<Widget>[
          _SectorCard(
            config: cfg,
            sector: state.sectors[cfg.sectorKey],
            globalConfig: state.globalConfig,
            goodsConfig: state.goodsConfig,
            whFreeContainers: whFree,
            playerCash: playerCash,
            busy: busy,
            isArabic: isArabic,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

class _SectorCard extends ConsumerWidget {
  const _SectorCard({
    required this.config,
    required this.sector,
    required this.globalConfig,
    required this.goodsConfig,
    required this.whFreeContainers,
    required this.playerCash,
    required this.busy,
    required this.isArabic,
  });

  final TradeSectorConfig config;
  final PlayerTradeSector? sector;
  final TradeGlobalConfig globalConfig;
  final List<TradeGoodConfig> goodsConfig;
  final int whFreeContainers;
  final int playerCash;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (sector == null) {
      return KomPanelCard(
        padding: AppSpacing.compactPadding,
        borderColor: AppColors.borderGoldDark.withValues(alpha: 0.45),
        child: Row(
          children: <Widget>[
            const Icon(
              LucideIcons.lock,
              size: 18,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                isArabic
                    ? '${config.sectorNameAr}: قم ببناء هذا المصنع على خريطة المدينة لتفعيل خطوطه الأربعة.'
                    : '${config.sectorNameEn}: Construct this factory in your city to activate its 4 supply lines.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final PlayerTradeSector s = sector!;
    final int effPct = TradeCalculator.bottleneckEfficiencyPct(
      s.stage1Level,
      s.stage2Level,
      s.stage3Level,
      config: globalConfig,
    );
    final int cap = TradeCalculator.sectorStorageCap(
      s.logisticsLevel,
      config: globalConfig,
    );
    final double rate = TradeCalculator.sectorHourlyRate(
      config,
      s,
      globalConfig: globalConfig,
    );
    final int stored = s.wholeUnitsStored;
    final int convertableContainers = stored ~/ config.unitsPerContainer;
    final int sellPayout = TradeCalculator.factoryInstantSellPayout(
      config,
      stored,
      globalConfig: globalConfig,
    );
    final String outGoodName = TradeCalculator.goodDisplayName(
      config.outputGoodKey,
      isArabic: isArabic,
      goods: goodsConfig,
    );

    return KomPanelCard(
      borderColor: effPct < 100 ? AppColors.statusWarning : AppColors.goldPrimary,
      startAccentColor:
          effPct < 100 ? AppColors.statusWarning : AppColors.goldBright,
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
                  config.localizedName(isArabic: isArabic),
                  style: textTheme.titleSmall,
                ),
              ),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: (effPct == 100
                          ? AppColors.statusSuccess
                          : AppColors.statusWarning)
                      .withValues(alpha: 0.16),
                  borderRadius: AppRadii.chipRadius,
                ),
                child: Text(
                  isArabic ? 'الكفاءة $effPct%' : 'Eff $effPct%',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: effPct == 100
                          ? AppColors.statusSuccess
                          : AppColors.statusWarning,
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
                ? 'المعدل: ${rate.toStringAsFixed(1)} وحدة/ساعة | المخزن: $stored / $cap | التحويل: ${config.unitsPerContainer} وحدة -> 1 حاوية $outGoodName'
                : 'Rate: ${rate.toStringAsFixed(1)}/hr | Stock: $stored/$cap | Pack: ${config.unitsPerContainer} units -> 1 $outGoodName',
            style: AppTypography.tabular(
              textTheme.labelSmall!.copyWith(color: AppColors.neonTechAccent),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (int lineIdx = 1; lineIdx <= 4; lineIdx++) ...<Widget>[
            Builder(
              builder: (BuildContext _) {
                final int lvl = s.lineLevel(lineIdx);
                final int cost =
                    TradeCalculator.sectorLineUpgradeCost(config, lvl);
                final bool isMax = lvl >= config.maxLineLevel;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 4),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '$lineIdx. ${config.lineTitle(lineIdx, isArabic: isArabic)} (Lv.$lvl)',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      KomSecondaryButton(
                        key: Key('upgrade_line_${config.sectorKey}_$lineIdx'),
                        label: isMax
                            ? 'MAX'
                            : NumberFormatter.compact(cost),
                        onPressed: !busy && !isMax && playerCash >= cost
                            ? () => unawaited(
                                  ref
                                      .read(tradeControllerProvider.notifier)
                                      .upgradeSectorLine(
                                        config.sectorKey,
                                        lineIdx,
                                      ),
                                )
                            : null,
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
                child: KomPrimaryButton(
                  key: Key('convert_container_${config.sectorKey}'),
                  label: isArabic
                      ? 'تعبئة حاوية مجاناً (0%)'
                      : 'Pack Container (0%)',
                  icon: LucideIcons.packagePlus,
                  isExpanded: true,
                  onPressed: !busy &&
                          convertableContainers >= 1 &&
                          whFreeContainers >= 1
                      ? () => unawaited(
                            ref
                                .read(tradeControllerProvider.notifier)
                                .convertToContainers(config.sectorKey, 1),
                          )
                      : null,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: KomSecondaryButton(
                  key: Key('sell_factory_units_${config.sectorKey}'),
                  label: isArabic
                      ? 'بيع فوري -15% (${NumberFormatter.compact(sellPayout)})'
                      : 'Instant Sell -15% (${NumberFormatter.compact(sellPayout)})',
                  isExpanded: true,
                  onPressed: !busy && stored >= 1
                      ? () => unawaited(
                            ref
                                .read(tradeControllerProvider.notifier)
                                .sellIndustrialUnits(config.sectorKey, stored),
                          )
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
