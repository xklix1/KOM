import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart'
    show activeGearBonusesProvider;
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BuildingMegaHubPanel extends ConsumerWidget {
  const BuildingMegaHubPanel({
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
    final MegaHubConfig? config = hqState.megaHubConfigFor(
      building.buildingKey,
    );
    if (config == null) {
      return const SizedBox.shrink();
    }

    final PlayerMegaHub hub = hqState.megaHubFor(building.buildingKey) ??
        PlayerMegaHub(
          userId: building.userId,
          buildingKey: building.buildingKey,
        );
    final GearBonusSummary gearBonuses = ref.watch(activeGearBonusesProvider);
    final PlayerProfile? profile = hqState.profile;
    final int playerCash = profile?.cash ?? 0;
    final bool busy = hqState.isAnyMutationBusy;

    final int synergyBuildingLevel = building.buildingKey == 'farm'
        ? hqState.storageLevel
        : (building.buildingKey == 'airport'
            ? hqState.shippingCompanyLevel
            : hqState.satellitesLevel);

    final MegaHubMissionQuote quote = MegaHubCalculator.computeMissionQuote(
      config: config,
      hub: hub,
      buildingLevel: building.level,
      synergyBuildingLevel: synergyBuildingLevel,
      gearSpeedBonusBps: gearBonuses.buildSpeedBonusBps,
      gearCostReductionBps: gearBonuses.costReductionBps,
    );

    final bool missionActive = hub.isMissionActiveAt(serverNowUtc);
    final bool missionReady = hub.isMissionReadyAt(serverNowUtc);
    final Duration remaining =
        missionActive && hub.activeMissionEndsAt != null
            ? ref
                .read(serverTimeProvider.notifier)
                .remainingUntil(hub.activeMissionEndsAt!)
            : Duration.zero;

    final int displayCash = missionActive || missionReady
        ? hub.activeMissionCash
        : quote.rewardCash;
    final int displayBullion = missionActive || missionReady
        ? hub.activeMissionBullion
        : quote.rewardBullion;
    final int displayDarkMatter = missionActive || missionReady
        ? hub.activeMissionDarkMatter
        : quote.rewardDarkMatter;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. 3 Specialized Mega Hub Tracks
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.crown,
                    size: 18,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'مسارات ${config.hubNameAr}'
                          : '${config.hubNameEn} Modules',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              for (int trackIndex = 1; trackIndex <= 3; trackIndex++) ...<Widget>[
                _TrackUpgradeRow(
                  trackIndex: trackIndex,
                  title: config.trackTitle(trackIndex, isArabic: isArabic),
                  currentLevel: hub.trackLevel(trackIndex),
                  maxLevel: config.maxTrackLevel,
                  costCash: MegaHubCalculator.computeTrackUpgradeCost(
                    config: config,
                    trackIndex: trackIndex,
                    currentLevel: hub.trackLevel(trackIndex),
                    gearCostReductionBps: gearBonuses.costReductionBps,
                  ),
                  playerCash: playerCash,
                  isBusy: busy,
                  isArabic: isArabic,
                  onUpgrade: () => unawaited(
                    ref
                        .read(hqControllerProvider.notifier)
                        .upgradeMegaHubTrack(building.buildingKey, trackIndex),
                  ),
                ),
                if (trackIndex < 3) const SizedBox(height: AppSpacing.xs),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 2. Timed Imperial Mission Card
        KomPanelCard(
          borderColor: missionReady
              ? AppColors.statusSuccess
              : (missionActive
                  ? AppColors.neonTechAccent
                  : AppColors.goldPrimary),
          startAccentColor: missionReady
              ? AppColors.statusSuccess
              : (missionActive
                  ? AppColors.neonTechAccent
                  : AppColors.goldBright),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.rocket,
                    size: 18,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic ? config.missionNameAr : config.missionNameEn,
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    isArabic
                        ? 'المنجز: ${hub.missionsCompleted}'
                        : 'Done: ${hub.missionsCompleted}',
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
                    ? 'العوائد: ${NumberFormatter.full(displayCash)} كاش${displayBullion > 0 ? ' + $displayBullion سبائك' : ''}${displayDarkMatter > 0 ? ' + $displayDarkMatter مادة مظلمة' : ''}'
                    : 'Rewards: ${NumberFormatter.full(displayCash)} Cash${displayBullion > 0 ? ' + $displayBullion Bullion' : ''}${displayDarkMatter > 0 ? ' + $displayDarkMatter Dark Matter' : ''}',
                style: AppTypography.tabular(
                  textTheme.labelLarge!.copyWith(color: AppColors.statusSuccess),
                ),
              ),
              if (quote.supplySynergySeconds > 0) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  isArabic
                      ? 'تكامل التوريد: +${quote.supplySynergySeconds ~/ 3600} ساعات توريد مجاني للسوبرماركت ومصنع الأغذية'
                      : 'Synergy: +${quote.supplySynergySeconds ~/ 3600}h free supply to Supermarket & Food Factory',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.neonTechAccent,
                  ),
                ),
              ],
              const SizedBox(height: 2),
              Text(
                isArabic
                    ? 'المدة الفعلية: ${formatCountdown(Duration(seconds: quote.effectiveDurationSeconds), isArabic: isArabic)} (تسريع +${(quote.totalSpeedBps / 100).toStringAsFixed(0)}%)'
                    : 'Duration: ${formatCountdown(Duration(seconds: quote.effectiveDurationSeconds), isArabic: isArabic)} (Speed +${(quote.totalSpeedBps / 100).toStringAsFixed(0)}%)',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (missionActive) ...<Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      isArabic ? 'المهمة قيد التنفيذ...' : 'Mission active...',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.neonTechAccent,
                      ),
                    ),
                    Text(
                      formatCountdown(remaining, isArabic: isArabic),
                      key: const Key('mega_hub_mission_live_countdown'),
                      style: AppTypography.timer,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: AppRadii.pillRadius,
                  child: LinearProgressIndicator(
                    value: hub.missionProgressAt(serverNowUtc),
                    minHeight: 8,
                    backgroundColor: AppColors.bgNightSky,
                    color: AppColors.neonTechAccent,
                  ),
                ),
              ] else if (missionReady) ...<Widget>[
                KomPrimaryButton(
                  key: const Key('claim_mega_hub_mission_button'),
                  label: isArabic
                      ? 'تحصيل عوائد المركز (${NumberFormatter.compact(displayCash)})'
                      : 'Claim Rewards (${NumberFormatter.compact(displayCash)})',
                  icon: LucideIcons.circleCheck,
                  isExpanded: true,
                  onPressed: !busy
                      ? () => unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .claimMegaHubMission(building.buildingKey),
                          )
                      : null,
                ),
              ] else ...<Widget>[
                KomPrimaryButton(
                  key: const Key('start_mega_hub_mission_button'),
                  label: isArabic
                      ? 'بدء الدورة (${NumberFormatter.compact(quote.effectiveCostCash)})'
                      : 'Launch Cycle (${NumberFormatter.compact(quote.effectiveCostCash)})',
                  icon: LucideIcons.play,
                  isExpanded: true,
                  onPressed: !busy && playerCash >= quote.effectiveCostCash
                      ? () => unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .startMegaHubMission(building.buildingKey),
                          )
                      : null,
                ),
              ],
            ],
          ),
        ),

        // 3. Rare Dark Matter Refinery (ONLY rendered on space_station)
        if (building.buildingKey == 'space_station' && profile != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _DarkMatterRefineryCard(
            profile: profile,
            hqState: hqState,
            serverNowUtc: serverNowUtc,
            busy: busy,
            isArabic: isArabic,
          ),
        ],
      ],
    );
  }
}

class _DarkMatterRefineryCard extends ConsumerWidget {
  const _DarkMatterRefineryCard({
    required this.profile,
    required this.hqState,
    required this.serverNowUtc,
    required this.busy,
    required this.isArabic,
  });

  final PlayerProfile profile;
  final HqState hqState;
  final DateTime serverNowUtc;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int remainingCap = MegaHubCalculator.remainingDailyDarkMatterCap(
      profile: profile,
      globalConfig: hqState.economyGlobalConfig,
      serverNowUtc: serverNowUtc,
    );
    final int cashBatchDm = 10;
    final int bullionBatchDm =
        hqState.economyGlobalConfig.darkMatterToBullionCost;

    final DarkMatterConvertQuote cashQuote =
        MegaHubCalculator.computeDarkMatterConvert(
      profile: profile,
      globalConfig: hqState.economyGlobalConfig,
      serverNowUtc: serverNowUtc,
      requestedAmount: cashBatchDm,
      target: 'cash',
    );
    final DarkMatterConvertQuote bullionQuote =
        MegaHubCalculator.computeDarkMatterConvert(
      profile: profile,
      globalConfig: hqState.economyGlobalConfig,
      serverNowUtc: serverNowUtc,
      requestedAmount: bullionBatchDm,
      target: 'bullion',
    );

    return KomPanelCard(
      borderColor: AppColors.neonTechAccent,
      startAccentColor: AppColors.neonTechAccent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.atom,
                size: 18,
                color: AppColors.neonTechAccent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic ? 'مصفاة المادة المظلمة' : 'Dark Matter Refinery',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${NumberFormatter.full(profile.darkMatter)} DM',
                key: const Key('dark_matter_balance_value'),
                style: AppTypography.tabular(
                  textTheme.labelLarge!.copyWith(
                    color: AppColors.neonTechAccent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isArabic
                ? 'المتبقي من السقف اليومي: $remainingCap / ${hqState.economyGlobalConfig.darkMatterDailyConvertCap}'
                : 'Daily Cap Remaining: $remainingCap / ${hqState.economyGlobalConfig.darkMatterDailyConvertCap}',
            style: AppTypography.tabular(
              textTheme.labelSmall!.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          KomResponsiveActionPair(
            stackBelowWidth: 290,
            first: KomSecondaryButton(
              key: const Key('convert_dark_matter_cash_button'),
              isExpanded: true,
              label: isArabic ? 'تحويل إلى كاش' : 'Convert to Cash',
              subtitle:
                  '$cashBatchDm DM -> ${NumberFormatter.compact(cashBatchDm * hqState.economyGlobalConfig.darkMatterToCashRate)}',
              icon: LucideIcons.coins,
              onPressed: !busy && cashQuote.canConvert
                  ? () => unawaited(
                        ref
                            .read(hqControllerProvider.notifier)
                            .convertDarkMatter(cashBatchDm, 'cash'),
                      )
                  : null,
            ),
            second: KomPrimaryButton(
              key: const Key('convert_dark_matter_bullion_button'),
              isExpanded: true,
              label: isArabic ? 'تحويل إلى سبائك' : 'Convert to Bullion',
              subtitle: isArabic
                  ? '$bullionBatchDm DM -> 1 سبيكة'
                  : '$bullionBatchDm DM -> 1 Bullion',
              icon: LucideIcons.gem,
              onPressed: !busy && bullionQuote.canConvert
                  ? () => unawaited(
                        ref
                            .read(hqControllerProvider.notifier)
                            .convertDarkMatter(bullionBatchDm, 'bullion'),
                      )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackUpgradeRow extends StatelessWidget {
  const _TrackUpgradeRow({
    required this.trackIndex,
    required this.title,
    required this.currentLevel,
    required this.maxLevel,
    required this.costCash,
    required this.playerCash,
    required this.isBusy,
    required this.isArabic,
    required this.onUpgrade,
  });

  final int trackIndex;
  final String title;
  final int currentLevel;
  final int maxLevel;
  final int costCash;
  final int playerCash;
  final bool isBusy;
  final bool isArabic;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isMax = currentLevel >= maxLevel;
    final bool enabled = !isBusy && !isMax && playerCash >= costCash;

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
            trackIndex == 3 ? LucideIcons.zap : LucideIcons.sparkles,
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
                  '$trackIndex. $title',
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  isMax
                      ? (isArabic ? 'المستوى الأقصى' : 'Max Level')
                      : 'Lv.$currentLevel / $maxLevel',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: currentLevel > 0
                          ? AppColors.neonTechAccent
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          KomSecondaryButton(
            key: Key('upgrade_mega_hub_track_$trackIndex'),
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
