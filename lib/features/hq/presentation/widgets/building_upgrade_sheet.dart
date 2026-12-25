import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/aaa_popup_frame.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/core/widgets/resource_cost_strip.dart';
import 'package:kom/features/gear/application/gear_controller.dart'
    show activeGearBonusesProvider;
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/building_specialty.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/building_industrial_panel.dart';
import 'package:kom/features/hq/presentation/widgets/building_mega_hub_panel.dart';
import 'package:kom/features/hq/presentation/widgets/building_operating_panel.dart';
import 'package:kom/features/hq/presentation/widgets/building_specialty_panel.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/hq/presentation/widgets/resource_vault_exchange_sheet.dart';
import 'package:kom/features/trade/domain/trade_models.dart';
import 'package:kom/features/vip/application/vip_controller.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BuildingUpgradeSheet extends ConsumerStatefulWidget {
  const BuildingUpgradeSheet({
    required this.buildingKey,
    this.initialTabIndex = 0,
    this.showLegacyTabs = true,
    super.key,
  });

  final String buildingKey;
  final int initialTabIndex;
  final bool showLegacyTabs;

  static Future<void> show(
    BuildContext context, {
    required String buildingKey,
    int initialTabIndex = 0,
    bool showLegacyTabs = false,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (BuildContext _) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
        child: BuildingUpgradeSheet(
          buildingKey: buildingKey,
          initialTabIndex: initialTabIndex,
          showLegacyTabs: showLegacyTabs,
        ),
      ),
    );
  }

  @override
  ConsumerState<BuildingUpgradeSheet> createState() =>
      _BuildingUpgradeSheetState();
}

class _BuildingUpgradeSheetState extends ConsumerState<BuildingUpgradeSheet> {
  Timer? _ticker;
  late int _selectedTabIndex;

  @override
  void initState() {
    super.initState();
    _selectedTabIndex = widget.initialTabIndex;
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
      final HqState hqState = ref.read(hqControllerProvider);
      final PlayerBuilding? building =
          hqState.buildingByKey(widget.buildingKey);
      if (building == null) {
        return;
      }
      if (building.isUpgradeReadyToFinalizeAt(nowUtc)) {
        unawaited(
          ref.read(hqControllerProvider.notifier).onActiveUpgradeTimerCompleted(),
        );
      }
      final bool isRevenueBuilding =
          !building.isParentHq && !building.definition.isSupport;
      final bool isIndustrialBuilding =
          hqState.isIndustrialBuilding(building.buildingKey);
      final bool isMegaHubBuilding =
          hqState.isMegaHubBuilding(building.buildingKey);
      final bool hasSpecialty =
          BuildingSpecialtyCatalog.hasSpecialtyTab(building.buildingKey);
      if (building.isUpgradingAt(nowUtc) ||
          (_selectedTabIndex == 1 && isRevenueBuilding) ||
          (_selectedTabIndex == 2 &&
              (isIndustrialBuilding || isMegaHubBuilding)) ||
          (_selectedTabIndex == 3 && hasSpecialty)) {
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
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final PlayerBuilding? building = hqState.buildingByKey(widget.buildingKey);
    if (building == null) {
      return const SizedBox.shrink();
    }

    final BuildingDefinition def = building.definition;
    final bool isRevenueBuilding =
        !building.isParentHq &&
        !def.isSupport &&
        hqState.configFor(building.buildingKey) != null;
    final bool hasIndustrialTab =
        hqState.isIndustrialBuilding(building.buildingKey);
    final bool hasMegaHubTab = !hasIndustrialTab &&
        building.buildingKey != 'farm' &&
        building.buildingKey != 'airport' &&
        hqState.isMegaHubBuilding(building.buildingKey);
    final BuildingInteriorTheme? specialtyTheme =
        BuildingSpecialtyCatalog.themeFor(building.buildingKey);
    final bool hasSpecialtyTab = specialtyTheme != null;
    final int maxTab = hasSpecialtyTab
        ? 3
        : ((hasIndustrialTab || hasMegaHubTab)
            ? 2
            : (isRevenueBuilding ? 1 : 0));
    final int activeTab = _selectedTabIndex.clamp(0, maxTab);
    final UpgradePreview preview = building.effectiveUpgradePreview();
    final GearBonusSummary bonuses = ref.watch(activeGearBonusesProvider);
    final ResourceBundle effectiveCostBundle = building.hasServerUpgradeQuote
        ? preview.costBundle
        : preview.costBundle.withReductionBps(bonuses.costReductionBps);
    final int effectiveDurationSeconds = building.hasServerUpgradeQuote
        ? preview.durationSeconds
        : GearBonusCalculator.applyBuildSpeedFormula(
            preview.durationSeconds,
            bonuses.buildSpeedBonusPct,
          );

    final int parentHqLevel = hqState.parentHqLevel;
    final int requiredHqLevel = building.requiredHqLevelForUpgrade();
    final bool blockedByHq =
        !building.isParentHq && requiredHqLevel > parentHqLevel;

    final PlayerBuilding? activeQueue = hqState.activeUpgradeAt(serverNowUtc);
    final bool isUpgradingThis = building.isUpgradingAt(serverNowUtc);
    final bool isOtherBuildingUpgrading =
        activeQueue != null && activeQueue.buildingKey != building.buildingKey;
    final ResourceBundle balances =
        hqState.profile?.resources ?? ResourceBundle.zero;
    final bool hasEnoughResources = balances.canAfford(effectiveCostBundle);
    final bool isSubmitting = hqState.isSubmittingUpgrade &&
        hqState.upgradingBuildingKey == building.buildingKey;

    final bool canUpgrade = !building.isMaxLevel &&
        !isUpgradingThis &&
        !isOtherBuildingUpgrading &&
        !blockedByHq &&
        hasEnoughResources &&
        !hqState.isSubmittingUpgrade;

    final Duration remaining = isUpgradingThis && building.upgradeEndsAt != null
        ? ref
            .read(serverTimeProvider.notifier)
            .remainingUntil(building.upgradeEndsAt!)
        : Duration.zero;

    return AaaPopupFrame(
      title: isArabic ? def.nameAr : def.nameEn,
      leadingIcon: def.icon,
      contentPadding: EdgeInsetsDirectional.all(
        KomResponsive.isCompact(context) ? AppSpacing.xs : AppSpacing.md,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  colors: <Color>[
                    def.accentColor.withValues(alpha: 0.16),
                    AppColors.hudPanelDark,
                  ],
                ),
                borderRadius: AppRadii.cardRadius,
                border: Border.all(
                  color: def.accentColor.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 60,
                    height: 60,
                    padding: const EdgeInsetsDirectional.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.bgNightSky,
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(color: def.accentColor, width: 1.4),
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
                          Icon(def.icon, color: def.accentColor, size: 26),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          isArabic ? def.nameAr : def.nameEn,
                          style: textTheme.titleLarge,
                        ),
                        if (specialtyTheme != null) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            isArabic
                                ? specialtyTheme.taglineAr
                                : specialtyTheme.taglineEn,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: def.accentColor,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          children: <Widget>[
                            _BadgeChip(
                              label: isArabic
                                  ? 'المستوى ${building.level} / ${def.maxLevel}'
                                  : 'Lv ${building.level} / ${def.maxLevel}',
                              color: AppColors.goldBright,
                            ),
                            _BadgeChip(
                              label: isArabic
                                  ? 'الفئة ${def.tier}'
                                  : 'Tier ${def.tier}',
                              color: AppColors.neonTechAccent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isArabic ? 'إغلاق' : 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              isArabic ? def.descriptionAr : def.descriptionEn,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            if (building.buildingKey == 'farm') ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('open_farm_hub_button'),
                label: isArabic
                    ? 'إدارة المزرعة الاستثمارية ومعمل الإنتاج'
                    : 'Open Agro Farm Tycoon Hub',
                icon: LucideIcons.sprout,
                isExpanded: true,
                onPressed: () {
                  final GoRouter? router = GoRouter.maybeOf(context);
                  Navigator.of(context).pop();
                  router?.push('/farm-hub');
                },
              ),
            ],
            if (building.buildingKey == 'airport') ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('open_airport_hub_button'),
                label: isArabic
                    ? 'إدارة المطار الدولي والأسطول الجوي'
                    : 'Open International Airport Hub',
                icon: LucideIcons.plane,
                isExpanded: true,
                onPressed: () {
                  final GoRouter? router = GoRouter.maybeOf(context);
                  Navigator.of(context).pop();
                  router?.push('/airport-hub');
                },
              ),
            ],
            if (building.buildingKey == 'space_station') ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('open_space_hub_button'),
                label: isArabic
                    ? 'إدارة محطة الفضاء والبورصة الكونية'
                    : 'Open Space Exploration Hub',
                icon: LucideIcons.rocket,
                isExpanded: true,
                onPressed: () {
                  final GoRouter? router = GoRouter.maybeOf(context);
                  Navigator.of(context).pop();
                  router?.push('/space-hub');
                },
              ),
            ],
            if (building.buildingKey == 'research_center') ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('open_research_hub_button'),
                label: isArabic
                    ? 'دخول شجرة الأبحاث والعلوم (4 فروع)'
                    : 'Open Science & Research Tree',
                icon: LucideIcons.cpu,
                isExpanded: true,
                onPressed: () {
                  final GoRouter? router = GoRouter.maybeOf(context);
                  Navigator.of(context).pop();
                  router?.push('/research-hub');
                },
              ),
            ],
            if (TradeCatalog.isTradeOrFactoryKey(building.buildingKey)) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('open_trade_hub_button'),
                label: isArabic
                    ? 'فتح مركز سلاسل الإمداد والاستيراد والتصدير'
                    : 'Open Supply Chains & Trade Hub',
                icon: LucideIcons.globe,
                isExpanded: true,
                onPressed: () {
                  final GoRouter? router = GoRouter.maybeOf(context);
                  Navigator.of(context).pop();
                  router?.push('/trade-hub');
                },
              ),
            ],
            if (building.buildingKey == 'hr_office' ||
                building.buildingKey == 'storage' ||
                building.buildingKey == 'alliance_hq') ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                building.buildingKey == 'hr_office'
                    ? (isArabic
                        ? 'مكافأة المبنى الحالية: +${(building.level * hqState.economyGlobalConfig.workerCapPerHrLevel).floor()} سقف عمال إضافي لجميع المشاريع.'
                        : 'Active Bonus: +${(building.level * hqState.economyGlobalConfig.workerCapPerHrLevel).floor()} worker cap across all projects.')
                    : (building.buildingKey == 'storage'
                        ? (isArabic
                            ? 'مكافأة المبنى الحالية: +${(building.level * hqState.economyGlobalConfig.storageHoursPerLevel).toStringAsFixed(1)} ساعة لسقف تخزين الأرباح والتوريد.'
                            : 'Active Bonus: +${(building.level * hqState.economyGlobalConfig.storageHoursPerLevel).toStringAsFixed(1)}h earnings & supply storage cap.')
                        : (isArabic
                            ? 'مكافأة المبنى الحالية: +${building.level * hqState.economyGlobalConfig.allianceMaxMembersPerHq} مقعد إضافي لسعة أعضاء التحالف.'
                            : 'Active Bonus: +${building.level * hqState.economyGlobalConfig.allianceMaxMembersPerHq} extra alliance member capacity.')),
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: AppColors.neonTechAccent,
                  ),
                ),
              ),
              if (building.buildingKey == 'alliance_hq') ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                KomSecondaryButton(
                  key: const Key('open_alliance_hub_button'),
                  label: isArabic
                      ? 'فتح مقر التحالف والمشاريع السيادية'
                      : 'Open Alliance & Sovereign Hub',
                  icon: LucideIcons.shieldCheck,
                  isExpanded: true,
                  onPressed: () {
                    final GoRouter? router = GoRouter.maybeOf(context);
                    Navigator.of(context).pop();
                    router?.push('/alliance');
                  },
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.md),
            if (widget.showLegacyTabs &&
                (isRevenueBuilding || hasSpecialtyTab)) ...<Widget>[
              _SheetTabSelector(
                selectedIndex: activeTab,
                hasOperationsTab: isRevenueBuilding,
                hasIndustrialTab: hasIndustrialTab,
                hasMegaHubTab: hasMegaHubTab,
                specialtyTheme: specialtyTheme,
                isArabic: isArabic,
                onSelect: (int index) {
                  setState(() {
                    _selectedTabIndex = index;
                  });
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (hqState.feedbackMessage != null && activeTab > 0) ...<Widget>[
              KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: AppColors.statusSuccess,
                startAccentColor: AppColors.statusSuccess,
                child: Text(
                  hqState.feedbackMessage!,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusSuccess,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (hqState.errorMessage != null && activeTab > 0) ...<Widget>[
              KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: AppColors.statusDanger,
                startAccentColor: AppColors.statusDanger,
                child: Text(
                  hqState.errorMessage!,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusDanger,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (activeTab == 3 && hasSpecialtyTab) ...<Widget>[
              BuildingSpecialtyPanel(
                building: building,
                serverNowUtc: serverNowUtc,
                isArabic: isArabic,
              ),
            ] else if (activeTab == 2 && hasIndustrialTab) ...<Widget>[
              BuildingIndustrialPanel(
                building: building,
                hqState: hqState,
                serverNowUtc: serverNowUtc,
                isArabic: isArabic,
              ),
            ] else if (activeTab == 2 && hasMegaHubTab) ...<Widget>[
              BuildingMegaHubPanel(
                building: building,
                hqState: hqState,
                serverNowUtc: serverNowUtc,
                isArabic: isArabic,
              ),
            ] else if (activeTab == 1 && isRevenueBuilding) ...<Widget>[
              BuildingOperatingPanel(
                building: building,
                hqState: hqState,
                serverNowUtc: serverNowUtc,
                isArabic: isArabic,
              ),
            ] else if (isUpgradingThis) ...<Widget>[
              KomPanelCard(
                borderColor: AppColors.neonTechAccent,
                startAccentColor: AppColors.neonTechAccent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          LucideIcons.hammer,
                          size: 18,
                          color: AppColors.neonTechAccent,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            isArabic
                                ? 'قيد الترقية إلى المستوى ${preview.targetLevel}'
                                : 'Upgrading to Level ${preview.targetLevel}',
                            style: textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          formatCountdown(remaining, isArabic: isArabic),
                          key: const Key('upgrade_sheet_live_countdown'),
                          style: AppTypography.timer,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ClipRRect(
                      borderRadius: AppRadii.pillRadius,
                      child: LinearProgressIndicator(
                        value: building.upgradeProgressAt(serverNowUtc),
                        minHeight: 8,
                        backgroundColor: AppColors.bgNightSky,
                        color: AppColors.neonTechAccent,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Builder(
                      builder: (BuildContext context) {
                        final int playerBullion = hqState.profile?.bullion ?? 0;
                        final VipState vipState =
                            ref.watch(vipControllerProvider);
                        final VipTierConfig vipTier = VipCatalog.tierFor(
                          hqState.profile?.vipLevel ?? vipState.vipLevel,
                          tiers: vipState.tiers,
                        );
                        final int speedupCost =
                            BullionSpeedupCalculator.costForDuration(
                          remaining,
                          config: hqState.economyGlobalConfig,
                          vipFreeMinutes: vipTier.freeSpeedupMinutes,
                        );
                        final bool hasBullion = playerBullion >= speedupCost;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            KomPrimaryButton(
                              key: const Key('building_speedup_button'),
                              label: isSubmitting
                                  ? (isArabic
                                      ? 'جارٍ التسريع...'
                                      : 'Finishing...')
                                  : (speedupCost == 0
                                      ? (isArabic
                                          ? 'إنهاء مجاني الآن'
                                          : 'Free Finish Now')
                                      : (isArabic
                                          ? 'إنهاء فوري ($speedupCost سبيكة)'
                                          : 'Instant Finish ($speedupCost Bullion)')),
                              icon: LucideIcons.zap,
                              isExpanded: true,
                              onPressed: hasBullion &&
                                      !hqState.isAnyMutationBusy
                                  ? () async {
                                      final bool ok =
                                          await showBullionSpeedupConfirmDialog(
                                        context,
                                        isArabic: isArabic,
                                        actionTitle: isArabic
                                            ? 'إنهاء ترقية ${def.nameAr} إلى المستوى ${preview.targetLevel} فورا.'
                                            : 'Instantly finish ${def.nameEn} Lv.${preview.targetLevel}.',
                                        bullionCost: speedupCost,
                                        bullionBalance: playerBullion,
                                      );
                                      if (ok && context.mounted) {
                                        unawaited(
                                          ref
                                              .read(
                                                hqControllerProvider.notifier,
                                              )
                                              .speedupBuildingUpgrade(
                                                building,
                                                maxBullionCost: speedupCost,
                                              ),
                                        );
                                      }
                                    }
                                  : null,
                            ),
                            if (!hasBullion) ...<Widget>[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                isArabic
                                    ? 'رصيد السبائك غير كافٍ (المتاح: ${NumberFormatter.full(playerBullion)} | المطلوب: $speedupCost).'
                                    : 'Insufficient Bullion (Have: ${NumberFormatter.full(playerBullion)} | Need: $speedupCost).',
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.statusWarning,
                                ),
                              ),
                            ],
                            if (hqState.errorMessage != null) ...<Widget>[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                hqState.errorMessage!,
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.statusDanger,
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ] else if (building.isMaxLevel) ...<Widget>[
              KomPanelCard(
                borderColor: AppColors.goldPrimary,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.circleCheck,
                      color: AppColors.statusSuccess,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'تم الوصول إلى الحد الأقصى لهذا المبنى (المستوى 30).'
                            : 'This building has reached max level (30).',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ] else ...<Widget>[
              KomPanelCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'متطلبات الترقية إلى المستوى ${preview.targetLevel}'
                          : 'Upgrade Requirements (Lv ${preview.targetLevel})',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (!building.isParentHq)
                      _RequirementRow(
                        icon: blockedByHq
                            ? LucideIcons.lock
                            : LucideIcons.circleCheck,
                        color: blockedByHq
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess,
                        label: isArabic
                            ? 'الشركة الأم المطلوبة'
                            : 'Required Parent HQ',
                        value: isArabic
                            ? 'المستوى $requiredHqLevel (الحالي: $parentHqLevel)'
                            : 'Lv $requiredHqLevel (Current: $parentHqLevel)',
                      ),
                    _RequirementRow(
                      icon: isOtherBuildingUpgrading
                          ? LucideIcons.triangleAlert
                          : LucideIcons.hammer,
                      color: isOtherBuildingUpgrading
                          ? AppColors.statusWarning
                          : AppColors.neonTechAccent,
                      label: isArabic ? 'طابور البناء' : 'Build Queue',
                      value: isOtherBuildingUpgrading
                          ? (isArabic
                              ? 'مشغول (${activeQueue.definition.nameAr})'
                              : 'Busy (${activeQueue.definition.nameEn})')
                          : (isArabic ? 'متاح الآن' : 'Available'),
                    ),
                    _RequirementRow(
                      icon: LucideIcons.coins,
                      color: hasEnoughResources
                          ? AppColors.goldBright
                          : AppColors.statusDanger,
                      label: isArabic ? 'الموارد المطلوبة' : 'Resource Cost',
                      value: hasEnoughResources
                          ? (isArabic ? 'متوفر' : 'Ready')
                          : (isArabic ? 'رصيد ناقص' : 'Shortfall'),
                    ),
                    const SizedBox(height: 6),
                    ResourceCostStrip(
                      key: const Key('upgrade_resource_cost_strip'),
                      cost: effectiveCostBundle,
                      balance: balances,
                      isArabic: isArabic,
                    ),
                    const SizedBox(height: 6),
                    _RequirementRow(
                      icon: LucideIcons.clock,
                      color: AppColors.textPrimary,
                      label: isArabic ? 'مدة التنفيذ' : 'Build Time',
                      value: formatCountdown(
                        Duration(seconds: effectiveDurationSeconds),
                        isArabic: isArabic,
                      ),
                    ),
                    if (bonuses.buildSpeedBonusBps > 0 ||
                        bonuses.costReductionBps > 0)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(top: 4),
                        child: Text(
                          isArabic
                              ? 'مكافآت العتاد المفعلة: تسريع +${GearBonusSummary.formatPercentFromBps(bonuses.buildSpeedBonusBps)} | خصم -${GearBonusSummary.formatPercentFromBps(bonuses.costReductionBps)}'
                              : 'Active Gear Bonuses: Speed +${GearBonusSummary.formatPercentFromBps(bonuses.buildSpeedBonusBps)} | Cost -${GearBonusSummary.formatPercentFromBps(bonuses.costReductionBps)}',
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: AppColors.neonTechAccent,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (blockedByHq) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  isArabic
                      ? 'لا يمكن تجاوز مستوى الشركة الأم — قم بترقية الشركة الأم أولاً.'
                      : 'Cannot exceed Parent HQ level — upgrade Parent HQ first.',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusDanger,
                  ),
                ),
              ],
              if (!hasEnoughResources && !blockedByHq) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'الموارد الحالية غير كافية لإتمام هذه الترقية.'
                            : 'Insufficient resources for this upgrade.',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.statusDanger,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('upgrade_open_exchange_button'),
                      onPressed: () => unawaited(
                        ResourceVaultExchangeSheet.show(context),
                      ),
                      icon: const Icon(LucideIcons.arrowLeftRight, size: 15),
                      label: Text(isArabic ? 'تبادل' : 'Exchange'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              if (hqState.errorMessage != null) ...<Widget>[
                Container(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: AppColors.statusDanger.withValues(alpha: 0.14),
                    borderRadius: AppRadii.chipRadius,
                    border: Border.all(
                      color: AppColors.statusDanger.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        hqState.errorMessage!,
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.statusDanger,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      KomSecondaryButton(
                        key: const Key('upgrade_sheet_retry_button'),
                        label: isArabic ? 'تحديث الحالة والمحاولة' : 'Refresh & Retry',
                        icon: LucideIcons.refreshCw,
                        onPressed: () {
                          ref.read(hqControllerProvider.notifier).clearMessages();
                          unawaited(
                            ref.read(hqControllerProvider.notifier).refreshCity(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              KomPrimaryButton(
                key: const Key('confirm_upgrade_button'),
                label: isSubmitting
                    ? (isArabic ? 'جارٍ التأكيد من الخادم...' : 'Confirming...')
                    : (isArabic
                        ? 'ترقية إلى المستوى ${preview.targetLevel}'
                        : 'Upgrade to Level ${preview.targetLevel}'),
                icon: isSubmitting ? null : LucideIcons.arrowUpRight,
                isExpanded: true,
                onPressed: canUpgrade
                    ? () => ref
                        .read(hqControllerProvider.notifier)
                        .startUpgrade(building)
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Text(
        label,
        style: AppTypography.tabular(
          Theme.of(context).textTheme.labelSmall!.copyWith(color: color),
        ),
      ),
    );
  }
}

class _RequirementRow extends StatelessWidget {
  const _RequirementRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            value,
            style: AppTypography.tabular(
              textTheme.labelLarge!.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetTabSelector extends StatelessWidget {
  const _SheetTabSelector({
    required this.selectedIndex,
    required this.hasOperationsTab,
    required this.hasIndustrialTab,
    required this.hasMegaHubTab,
    required this.specialtyTheme,
    required this.isArabic,
    required this.onSelect,
  });

  final int selectedIndex;
  final bool hasOperationsTab;
  final bool hasIndustrialTab;
  final bool hasMegaHubTab;
  final BuildingInteriorTheme? specialtyTheme;
  final bool isArabic;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.all(4),
      decoration: BoxDecoration(
        color: AppColors.bgNightSky,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: AppColors.borderGoldDark),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SheetTabPill(
              key: const Key('building_tab_upgrade'),
              icon: LucideIcons.arrowUpRight,
              label: isArabic ? 'الترقية' : 'Upgrade',
              selected: selectedIndex == 0,
              onTap: () => onSelect(0),
            ),
          ),
          if (hasOperationsTab) ...<Widget>[
            const SizedBox(width: 4),
            Expanded(
              child: _SheetTabPill(
                key: const Key('building_tab_operations'),
                icon: LucideIcons.briefcase,
                label: isArabic ? 'التشغيل والعمالة' : 'Operations',
                selected: selectedIndex == 1,
                onTap: () => onSelect(1),
              ),
            ),
          ],
          if (hasIndustrialTab) ...<Widget>[
            const SizedBox(width: 4),
            Expanded(
              child: _SheetTabPill(
                key: const Key('building_tab_industrial'),
                icon: LucideIcons.factory,
                label: isArabic ? 'التصنيع والتصدير' : 'Export',
                selected: selectedIndex == 2,
                onTap: () => onSelect(2),
              ),
            ),
          ] else if (hasMegaHubTab) ...<Widget>[
            const SizedBox(width: 4),
            Expanded(
              child: _SheetTabPill(
                key: const Key('building_tab_mega_hub'),
                icon: LucideIcons.crown,
                label: isArabic ? 'المركز الإمبراطوري' : 'Mega Hub',
                selected: selectedIndex == 2,
                onTap: () => onSelect(2),
              ),
            ),
          ],
          if (specialtyTheme != null) ...<Widget>[
            const SizedBox(width: 4),
            Expanded(
              child: _SheetTabPill(
                key: const Key('building_tab_specialty'),
                icon: specialtyTheme!.icon,
                label: isArabic
                    ? specialtyTheme!.tabTitleAr
                    : specialtyTheme!.tabTitleEn,
                selected: selectedIndex == 3,
                onTap: () => onSelect(3),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SheetTabPill extends StatelessWidget {
  const _SheetTabPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? AppColors.bgNightSky : AppColors.textPrimary;
    return Material(
      color: selected ? AppColors.goldBright : Colors.transparent,
      borderRadius: AppRadii.chipRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget - 4,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
