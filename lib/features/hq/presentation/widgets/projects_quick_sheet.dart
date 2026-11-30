import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/core/widgets/resource_cost_strip.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/gear/application/gear_controller.dart'
    show activeGearBonusesProvider;
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/industrial_supply.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/vip/application/vip_controller.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProjectsQuickSheet extends ConsumerStatefulWidget {
  const ProjectsQuickSheet({
    required this.onSelectBuilding,
    super.key,
  });

  final ValueChanged<PlayerBuilding> onSelectBuilding;

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<PlayerBuilding> onSelectBuilding,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => ProjectsQuickSheet(
        onSelectBuilding: onSelectBuilding,
      ),
    );
  }

  @override
  ConsumerState<ProjectsQuickSheet> createState() => _ProjectsQuickSheetState();
}

class _ProjectsQuickSheetState extends ConsumerState<ProjectsQuickSheet> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
      final HqState hqState = ref.read(hqControllerProvider);
      if (hqState.readyToFinalizeAt(nowUtc) != null) {
        unawaited(
          ref.read(hqControllerProvider.notifier).onActiveUpgradeTimerCompleted(),
        );
      }
      if (hqState.activeUpgradeAt(nowUtc) != null ||
          hqState.cityOperatingTotalsAt(nowUtc).totalAccruedCash > 0 ||
          hqState.industrialSectors.values.any(
            (PlayerIndustrialSector s) =>
                s.isBatchActiveAt(nowUtc) || s.isBatchReadyAt(nowUtc),
          ) ||
          hqState.megaHubs.values.any(
            (PlayerMegaHub h) =>
                h.isMissionActiveAt(nowUtc) || h.isMissionReadyAt(nowUtc),
          )) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final HqState hqState = ref.watch(hqControllerProvider);
    final GearBonusSummary bonuses = ref.watch(activeGearBonusesProvider);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int parentHqLevel = hqState.parentHqLevel;
    final int playerCash = hqState.profile?.cash ?? 0;
    final ResourceBundle playerResources =
        hqState.profile?.resources ?? ResourceBundle.zero;
    final int playerBullion = hqState.profile?.bullion ?? 0;
    final PlayerBuilding? activeUpgrade =
        hqState.activeUpgradeAt(serverNowUtc);
    final CityOperatingTotals cityTotals =
        hqState.cityOperatingTotalsAt(serverNowUtc);

    final List<BuildingDefinition> stage1to10 = BuildingCatalog
        .expansionBuildings
        .where((BuildingDefinition b) => b.requiredHqLevel <= 10)
        .toList();
    final List<BuildingDefinition> stage11to15 = BuildingCatalog
        .expansionBuildings
        .where((BuildingDefinition b) => b.tier == 3)
        .toList();
    final List<BuildingDefinition> stage16to20 = BuildingCatalog
        .expansionBuildings
        .where((BuildingDefinition b) => b.tier == 4)
        .toList();
    final List<BuildingDefinition> stage21to25 = BuildingCatalog
        .expansionBuildings
        .where((BuildingDefinition b) => b.tier == 5)
        .toList();
    final List<BuildingDefinition> stage26to30 = BuildingCatalog
        .expansionBuildings
        .where((BuildingDefinition b) => b.tier == 6)
        .toList();

    return KomResponsiveSheetContainer(
      maxHeightFactor: 0.86,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsetsDirectional.all(
            KomResponsive.isCompact(context) ? AppSpacing.xs : AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.briefcase,
                    color: AppColors.goldBright,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'البنك ومنشآت المدينة'
                          : 'Bank & City Facilities',
                      style: textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: isArabic ? 'إغلاق' : 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              if (hqState.errorMessage != null ||
                  hqState.feedbackMessage != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                KomPanelCard(
                  padding: AppSpacing.compactPadding,
                  borderColor: hqState.errorMessage != null
                      ? AppColors.statusDanger
                      : AppColors.statusSuccess,
                  startAccentColor: hqState.errorMessage != null
                      ? AppColors.statusDanger
                      : AppColors.statusSuccess,
                  child: Text(
                    hqState.errorMessage ?? hqState.feedbackMessage!,
                    style: textTheme.labelMedium,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    KomPanelCard(
                      key: const Key('projects_collect_all_banner'),
                      borderColor: cityTotals.totalAnyAccrued > 0
                          ? AppColors.goldBright
                          : AppColors.borderGoldDark,
                      startAccentColor: AppColors.goldBright,
                      padding: AppSpacing.compactPadding,
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  isArabic
                                      ? 'صافي دخل الإمبراطورية: +${NumberFormatter.compact(cityTotals.totalNetProfitPerHour)}/س${cityTotals.foodPerHour > 0 ? ' | غذاء +${NumberFormatter.compact(cityTotals.foodPerHour)}' : ''}${cityTotals.ironPerHour > 0 ? ' | حديد +${NumberFormatter.compact(cityTotals.ironPerHour)}' : ''}${cityTotals.oilPerHour > 0 ? ' | بترول +${NumberFormatter.compact(cityTotals.oilPerHour)}' : ''}'
                                      : 'Empire Income: +${NumberFormatter.compact(cityTotals.totalNetProfitPerHour)}/h${cityTotals.foodPerHour > 0 ? ' | Food +${NumberFormatter.compact(cityTotals.foodPerHour)}' : ''}${cityTotals.ironPerHour > 0 ? ' | Iron +${NumberFormatter.compact(cityTotals.ironPerHour)}' : ''}${cityTotals.oilPerHour > 0 ? ' | Oil +${NumberFormatter.compact(cityTotals.oilPerHour)}' : ''}',
                                  style: AppTypography.tabular(
                                    textTheme.labelMedium!.copyWith(
                                      color: AppColors.statusSuccess,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isArabic
                                      ? 'جاهز للتحصيل: ${NumberFormatter.full(cityTotals.totalAnyAccrued)}'
                                      : 'Ready: ${NumberFormatter.full(cityTotals.totalAnyAccrued)}',
                                  style: AppTypography.tabular(
                                    textTheme.titleSmall!.copyWith(
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          KomPrimaryButton(
                            key: const Key('collect_all_income_button'),
                            label: isArabic ? 'تحصيل الكل' : 'Collect All',
                            icon: LucideIcons.coins,
                            onPressed: !hqState.isAnyMutationBusy &&
                                    cityTotals.totalAnyAccrued > 0
                                ? () => unawaited(
                                      ref
                                          .read(hqControllerProvider.notifier)
                                          .collectAllBuildingsIncome(),
                                    )
                                : null,
                          ),
                        ],
                      ),
                    ),
                    if (activeUpgrade != null &&
                        activeUpgrade.upgradeEndsAt != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Builder(
                        builder: (BuildContext context) {
                          final Duration rem = ref
                              .read(serverTimeProvider.notifier)
                              .remainingUntil(activeUpgrade.upgradeEndsAt!);
                          final VipState vipState =
                              ref.watch(vipControllerProvider);
                          final VipTierConfig vipTier = VipCatalog.tierFor(
                            hqState.profile?.vipLevel ?? vipState.vipLevel,
                            tiers: vipState.tiers,
                          );
                          final int cost =
                              BullionSpeedupCalculator.costForDuration(
                            rem,
                            config: hqState.economyGlobalConfig,
                            vipFreeMinutes: vipTier.freeSpeedupMinutes,
                          );
                          final bool hasBullion = playerBullion >= cost;
                          final BuildingDefinition activeDef =
                              activeUpgrade.definition;
                          return KomPanelCard(
                            key: const Key('projects_active_upgrade_banner'),
                            borderColor: AppColors.neonTechAccent,
                            startAccentColor: AppColors.neonTechAccent,
                            padding: AppSpacing.compactPadding,
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        isArabic
                                            ? 'قيد الترقية: ${activeDef.nameAr}'
                                            : 'Upgrading: ${activeDef.nameEn}',
                                        style: textTheme.labelMedium?.copyWith(
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        formatCountdown(
                                          rem,
                                          isArabic: isArabic,
                                        ),
                                        style: AppTypography.timer,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                KomPrimaryButton(
                                  key: const Key('projects_speedup_button'),
                                  label: cost == 0
                                      ? (isArabic
                                          ? 'إنهاء مجاني'
                                          : 'Free Finish')
                                      : (isArabic
                                          ? 'إنهاء ($cost سبيكة)'
                                          : 'Finish ($cost)'),
                                  icon: LucideIcons.zap,
                                  onPressed: hasBullion &&
                                          !hqState.isAnyMutationBusy
                                      ? () async {
                                          final bool ok =
                                              await showBullionSpeedupConfirmDialog(
                                            context,
                                            isArabic: isArabic,
                                            actionTitle: isArabic
                                                ? 'إنهاء ترقية ${activeDef.nameAr} فورا.'
                                                : 'Instantly finish ${activeDef.nameEn} upgrade.',
                                            bullionCost: cost,
                                            bullionBalance: playerBullion,
                                          );
                                          if (ok && context.mounted) {
                                            unawaited(
                                              ref
                                                  .read(
                                                    hqControllerProvider
                                                        .notifier,
                                                  )
                                                  .speedupBuildingUpgrade(
                                                    activeUpgrade,
                                                    maxBullionCost: cost,
                                                  ),
                                            );
                                          }
                                        }
                                      : null,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _SectionHeader(
                      icon: LucideIcons.crown,
                      title: isArabic
                          ? 'المباني القائمة (${hqState.buildings.length})'
                          : 'Active City Buildings (${hqState.buildings.length})',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (final PlayerBuilding b in hqState.buildings) ...<Widget>[
                      _ActiveBuildingTile(
                        building: b,
                        parentHqLevel: parentHqLevel,
                        serverNowUtc: serverNowUtc,
                        netProfitPerHour: hqState.metricsFor(b, serverNowUtc).isRevenueBuilding
                            ? hqState.metricsFor(b, serverNowUtc).netProfitPerHour
                            : null,
                        readyExportBatch: hqState
                                .industrialSectorFor(b.buildingKey)
                                ?.isBatchReadyAt(serverNowUtc) ??
                            false,
                        readyMegaHubMission: hqState
                                .megaHubFor(b.buildingKey)
                                ?.isMissionReadyAt(serverNowUtc) ??
                            false,
                        remaining:
                            (b.isUpgradingAt(serverNowUtc) &&
                                    b.upgradeEndsAt != null)
                                ? ref
                                    .read(serverTimeProvider.notifier)
                                    .remainingUntil(b.upgradeEndsAt!)
                                : Duration.zero,
                        isArabic: isArabic,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onSelectBuilding(b);
                        },
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _SectionHeader(
                      icon: LucideIcons.swords,
                      title: isArabic
                          ? 'المنشآت العسكرية والتجنيد (4 ثكنات)'
                          : 'Military Barracks & Recruitment (4)',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (final BuildingDefinition def
                        in BuildingCatalog.militaryBuildings) ...<Widget>[
                      _CatalogFacilityTile(
                        cardKey: Key('military_building_${def.buildingKey}'),
                        def: def,
                        builtInstance: hqState.buildingByKey(def.buildingKey),
                        currentHqLevel: parentHqLevel,
                        playerCash: playerCash,
                        playerResources: playerResources,
                        bonuses: bonuses,
                        isSubmitting: hqState.isSubmittingUpgrade &&
                            hqState.upgradingBuildingKey == def.buildingKey,
                        isBusy: hqState.isSubmittingUpgrade,
                        isArabic: isArabic,
                        onConstructTap: () {
                          unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .constructBuilding(def),
                          );
                        },
                        onSelectBuilt: (PlayerBuilding built) {
                          Navigator.of(context).pop();
                          widget.onSelectBuilding(built);
                        },
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _SectionHeader(
                      icon: LucideIcons.wheat,
                      title: isArabic
                          ? 'منشآت الموارد الاستراتيجية (3 منشآت)'
                          : 'Strategic Resource Buildings (3)',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (final BuildingDefinition def
                        in BuildingCatalog.resourceBuildings) ...<Widget>[
                      _CatalogFacilityTile(
                        cardKey: Key('resource_building_${def.buildingKey}'),
                        def: def,
                        builtInstance: hqState.buildingByKey(def.buildingKey),
                        currentHqLevel: parentHqLevel,
                        playerCash: playerCash,
                        playerResources: playerResources,
                        bonuses: bonuses,
                        isSubmitting: hqState.isSubmittingUpgrade &&
                            hqState.upgradingBuildingKey == def.buildingKey,
                        isBusy: hqState.isSubmittingUpgrade,
                        isArabic: isArabic,
                        onConstructTap: () {
                          unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .constructBuilding(def),
                          );
                        },
                        onSelectBuilt: (PlayerBuilding built) {
                          Navigator.of(context).pop();
                          widget.onSelectBuilding(built);
                        },
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _SectionHeader(
                      icon: LucideIcons.layers,
                      title: isArabic
                          ? 'مباني الدعم والتوسع (5 منشآت)'
                          : 'Support Facilities (5)',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (final BuildingDefinition def
                        in BuildingCatalog.supportPlayableBuildings) ...<Widget>[
                      _CatalogFacilityTile(
                        cardKey: Key('support_building_${def.buildingKey}'),
                        def: def,
                        builtInstance: hqState.buildingByKey(def.buildingKey),
                        currentHqLevel: parentHqLevel,
                        playerCash: playerCash,
                        playerResources: playerResources,
                        bonuses: bonuses,
                        isSubmitting: hqState.isSubmittingUpgrade &&
                            hqState.upgradingBuildingKey == def.buildingKey,
                        isBusy: hqState.isSubmittingUpgrade,
                        isArabic: isArabic,
                        onConstructTap: () {
                          unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .constructBuilding(def),
                          );
                        },
                        onSelectBuilt: (PlayerBuilding built) {
                          Navigator.of(context).pop();
                          widget.onSelectBuilding(built);
                        },
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    if (stage1to10.isNotEmpty)
                      _StageGroupSection(
                        stageTitle: isArabic
                            ? 'البنك ومنشآت البداية (HQ 1–10)'
                            : 'Bank & Starter Facilities (HQ 1–10)',
                        items: stage1to10,
                        hqState: hqState,
                        playerCash: playerCash,
                        playerResources: playerResources,
                        bonuses: bonuses,
                        isArabic: isArabic,
                        onConstructTap: (BuildingDefinition def) {
                          unawaited(
                            ref
                                .read(hqControllerProvider.notifier)
                                .constructBuilding(def),
                          );
                        },
                        onSelectBuilt: (PlayerBuilding built) {
                          Navigator.of(context).pop();
                          widget.onSelectBuilding(built);
                        },
                      ),
                    _StageGroupSection(
                      stageTitle: isArabic
                          ? 'المشاريع التوسعية: مرحلة 11–15'
                          : 'Expansion Stage: HQ 11–15',
                      items: stage11to15,
                      hqState: hqState,
                      playerCash: playerCash,
                      playerResources: playerResources,
                      bonuses: bonuses,
                      isArabic: isArabic,
                      onConstructTap: (BuildingDefinition def) {
                        unawaited(
                          ref
                              .read(hqControllerProvider.notifier)
                              .constructBuilding(def),
                        );
                      },
                      onSelectBuilt: (PlayerBuilding built) {
                        Navigator.of(context).pop();
                        widget.onSelectBuilding(built);
                      },
                    ),
                    _StageGroupSection(
                      stageTitle: isArabic
                          ? 'المشاريع التوسعية: مرحلة 16–20'
                          : 'Expansion Stage: HQ 16–20',
                      items: stage16to20,
                      hqState: hqState,
                      playerCash: playerCash,
                      playerResources: playerResources,
                      bonuses: bonuses,
                      isArabic: isArabic,
                      onConstructTap: (BuildingDefinition def) {
                        unawaited(
                          ref
                              .read(hqControllerProvider.notifier)
                              .constructBuilding(def),
                        );
                      },
                      onSelectBuilt: (PlayerBuilding built) {
                        Navigator.of(context).pop();
                        widget.onSelectBuilding(built);
                      },
                    ),
                    _StageGroupSection(
                      stageTitle: isArabic
                          ? 'المشاريع التوسعية: مرحلة 21–25'
                          : 'Expansion Stage: HQ 21–25',
                      items: stage21to25,
                      hqState: hqState,
                      playerCash: playerCash,
                      playerResources: playerResources,
                      bonuses: bonuses,
                      isArabic: isArabic,
                      onConstructTap: (BuildingDefinition def) {
                        unawaited(
                          ref
                              .read(hqControllerProvider.notifier)
                              .constructBuilding(def),
                        );
                      },
                      onSelectBuilt: (PlayerBuilding built) {
                        Navigator.of(context).pop();
                        widget.onSelectBuilding(built);
                      },
                    ),
                    _StageGroupSection(
                      stageTitle: isArabic
                          ? 'المشاريع التوسعية: مرحلة 26–30'
                          : 'Expansion Stage: HQ 26–30',
                      items: stage26to30,
                      hqState: hqState,
                      playerCash: playerCash,
                      playerResources: playerResources,
                      bonuses: bonuses,
                      isArabic: isArabic,
                      onConstructTap: (BuildingDefinition def) {
                        unawaited(
                          ref
                              .read(hqControllerProvider.notifier)
                              .constructBuilding(def),
                        );
                      },
                      onSelectBuilt: (PlayerBuilding built) {
                        Navigator.of(context).pop();
                        widget.onSelectBuilding(built);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: AppColors.goldBright),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: AppColors.goldBright),
          ),
        ),
      ],
    );
  }
}

class _StageGroupSection extends StatelessWidget {
  const _StageGroupSection({
    required this.stageTitle,
    required this.items,
    required this.hqState,
    required this.playerCash,
    required this.bonuses,
    required this.isArabic,
    required this.onConstructTap,
    required this.onSelectBuilt,
    this.playerResources,
  });

  final String stageTitle;
  final List<BuildingDefinition> items;
  final HqState hqState;
  final int playerCash;
  final ResourceBundle? playerResources;
  final GearBonusSummary bonuses;
  final bool isArabic;
  final ValueChanged<BuildingDefinition> onConstructTap;
  final ValueChanged<PlayerBuilding> onSelectBuilt;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: AppSpacing.xs),
        _SectionHeader(icon: LucideIcons.building2, title: stageTitle),
        const SizedBox(height: AppSpacing.xs),
        for (final BuildingDefinition def in items) ...<Widget>[
          _CatalogFacilityTile(
            cardKey: Key('expansion_building_${def.buildingKey}'),
            def: def,
            builtInstance: hqState.buildingByKey(def.buildingKey),
            currentHqLevel: hqState.parentHqLevel,
            playerCash: playerCash,
            playerResources: playerResources,
            bonuses: bonuses,
            isSubmitting: hqState.isSubmittingUpgrade &&
                hqState.upgradingBuildingKey == def.buildingKey,
            isBusy: hqState.isSubmittingUpgrade,
            isArabic: isArabic,
            onConstructTap: () => onConstructTap(def),
            onSelectBuilt: onSelectBuilt,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _ActiveBuildingTile extends StatelessWidget {
  const _ActiveBuildingTile({
    required this.building,
    required this.parentHqLevel,
    required this.serverNowUtc,
    required this.remaining,
    required this.isArabic,
    required this.onTap,
    this.netProfitPerHour,
    this.readyExportBatch = false,
    this.readyMegaHubMission = false,
  });

  final PlayerBuilding building;
  final int parentHqLevel;
  final DateTime serverNowUtc;
  final Duration remaining;
  final bool isArabic;
  final VoidCallback onTap;
  final int? netProfitPerHour;
  final bool readyExportBatch;
  final bool readyMegaHubMission;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BuildingDefinition def = building.definition;
    final bool isUpgrading = building.isUpgradingAt(serverNowUtc);
    final int requiredHq = building.requiredHqLevelForUpgrade();
    final bool blockedByHq = !building.isParentHq && requiredHq > parentHqLevel;

    final String statusLabel;
    final Color statusColor;
    if (isUpgrading) {
      statusLabel = isArabic ? 'قيد الترقية' : 'Upgrading';
      statusColor = AppColors.neonTechAccent;
    } else if (readyExportBatch) {
      statusLabel = isArabic ? 'حاوية جاهزة' : 'Export Ready';
      statusColor = AppColors.goldBright;
    } else if (readyMegaHubMission) {
      statusLabel = isArabic ? 'مهمة جاهزة' : 'Mission Ready';
      statusColor = AppColors.neonTechAccent;
    } else if (building.isMaxLevel) {
      statusLabel = isArabic ? 'الحد الأقصى' : 'Max';
      statusColor = AppColors.goldBright;
    } else if (blockedByHq) {
      statusLabel = isArabic ? 'يتطلب مقر $requiredHq' : 'HQ $requiredHq';
      statusColor = AppColors.statusWarning;
    } else {
      statusLabel = isArabic ? 'جاهز' : 'Ready';
      statusColor = AppColors.statusSuccess;
    }

    return InkWell(
      key: Key('active_building_${building.buildingKey}'),
      onTap: onTap,
      borderRadius: AppRadii.cardLargeRadius,
      child: KomPanelCard(
        borderColor:
            isUpgrading ? AppColors.neonTechAccent : AppColors.borderGoldDark,
        padding: AppSpacing.compactPadding,
        child: Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              padding: const EdgeInsetsDirectional.all(3),
              decoration: BoxDecoration(
                color: AppColors.bgNightSky,
                borderRadius: AppRadii.cardRadius,
                border: Border.all(
                  color: def.accentColor.withValues(alpha: 0.75),
                ),
              ),
              child: Image.asset(
                def.assetPath,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                errorBuilder: (
                  BuildContext _,
                  Object _,
                  StackTrace? _,
                ) =>
                    Icon(
                  def.icon,
                  color: def.accentColor,
                  size: 22,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isArabic ? def.nameAr : def.nameEn,
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    isUpgrading
                        ? (isArabic
                            ? 'قيد الترقية: ${formatCountdown(remaining, isArabic: isArabic)}'
                            : 'Upgrading: ${formatCountdown(remaining, isArabic: isArabic)}')
                        : (isArabic
                            ? 'المستوى ${building.level} / ${def.maxLevel}${netProfitPerHour != null ? '  |  +${NumberFormatter.compact(netProfitPerHour!)}/س' : ''}'
                            : 'Level ${building.level} / ${def.maxLevel}${netProfitPerHour != null ? '  |  +${NumberFormatter.compact(netProfitPerHour!)}/h' : ''}'),
                    style: AppTypography.tabular(
                      textTheme.labelMedium!.copyWith(
                        color: isUpgrading
                            ? AppColors.neonTechAccent
                            : AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: AppRadii.chipRadius,
                border: Border.all(color: statusColor.withValues(alpha: 0.65)),
              ),
              child: Text(
                statusLabel,
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(color: statusColor),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            const Icon(
              LucideIcons.arrowUpRight,
              size: 18,
              color: AppColors.goldBright,
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogFacilityTile extends StatelessWidget {
  const _CatalogFacilityTile({
    required this.cardKey,
    required this.def,
    required this.builtInstance,
    required this.currentHqLevel,
    required this.playerCash,
    required this.bonuses,
    required this.isSubmitting,
    required this.isBusy,
    required this.isArabic,
    required this.onConstructTap,
    required this.onSelectBuilt,
    this.playerResources,
  });

  final Key cardKey;
  final BuildingDefinition def;
  final PlayerBuilding? builtInstance;
  final int currentHqLevel;
  final int playerCash;
  final ResourceBundle? playerResources;
  final GearBonusSummary bonuses;
  final bool isSubmitting;
  final bool isBusy;
  final bool isArabic;
  final VoidCallback onConstructTap;
  final ValueChanged<PlayerBuilding> onSelectBuilt;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool unlocked = currentHqLevel >= def.requiredHqLevel;
    final ResourceBundle resources =
        playerResources ?? ResourceBundle(cash: playerCash);
    final ResourceBundle buildCostBundle =
        ResourceEconomyCatalog.buildingUpgradeCost(
      buildingKey: def.buildingKey,
      targetLevel: 1,
      baseCashCost: def.baseCashCost,
      unlockHqLevel: def.requiredHqLevel,
    ).withReductionBps(bonuses.costReductionBps);
    final bool canAfford = resources.canAfford(buildCostBundle);

    return KomPanelCard(
      key: cardKey,
      borderColor: builtInstance != null
          ? AppColors.statusSuccess.withValues(alpha: 0.72)
          : (unlocked
              ? def.accentColor.withValues(alpha: 0.7)
              : AppColors.borderGoldDark.withValues(alpha: 0.45)),
      padding: AppSpacing.compactPadding,
      child: Row(
        children: <Widget>[
          Container(
            width: 50,
            height: 50,
            padding: const EdgeInsetsDirectional.all(3),
            decoration: BoxDecoration(
              color: AppColors.bgNightSky,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: def.accentColor.withValues(alpha: 0.65),
              ),
            ),
            child: Image.asset(
              def.assetPath,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              errorBuilder: (
                BuildContext _,
                Object _,
                StackTrace? _,
              ) =>
                  Icon(
                def.icon,
                color: def.accentColor,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  isArabic ? def.nameAr : def.nameEn,
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isArabic ? def.descriptionAr : def.descriptionEn,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (builtInstance == null && unlocked) ...<Widget>[
                  const SizedBox(height: 5),
                  ResourceCostStrip(
                    cost: buildCostBundle,
                    balance: resources,
                    isArabic: isArabic,
                    compact: true,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          if (builtInstance != null && def.isMilitary)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                KomPrimaryButton(
                  key: Key('projects_recruit_${def.buildingKey}'),
                  label: isArabic ? 'تجنيد' : 'Recruit',
                  onPressed: () {
                    final UnitType uType =
                        UnitType.fromBarracksKey(def.buildingKey);
                    Navigator.of(context).pop();
                    GoRouter.maybeOf(context)?.push('/recruit/${uType.key}');
                  },
                ),
                const SizedBox(height: 4),
                KomSecondaryButton(
                  label: 'Lv.${builtInstance!.level}',
                  onPressed: () => onSelectBuilt(builtInstance!),
                ),
              ],
            )
          else if (builtInstance != null)
            KomSecondaryButton(
              label: 'Lv.${builtInstance!.level}',
              onPressed: () => onSelectBuilt(builtInstance!),
            )
          else if (unlocked)
            KomPrimaryButton(
              key: Key('construct_${def.buildingKey}'),
              label: isSubmitting
                  ? (isArabic ? 'إنشاء...' : 'Build...')
                  : (isArabic ? 'إنشاء' : 'Build'),
              onPressed: !isBusy && canAfford ? onConstructTap : null,
            )
          else
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: AppColors.bgCityGround,
                borderRadius: AppRadii.chipRadius,
                border: Border.all(color: AppColors.borderGoldDark),
              ),
              child: Text(
                isArabic
                    ? 'مقر ${def.requiredHqLevel}+'
                    : 'HQ ${def.requiredHqLevel}+',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(color: AppColors.goldBright),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
