import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/battle_reports_tab.dart';
import 'package:kom/features/combat/presentation/widgets/defense_fortress_tab.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/combat/presentation/widgets/operations_rallies_tab.dart';
import 'package:kom/features/combat/presentation/widgets/unit_training_tab.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CombatCommandScreen extends ConsumerStatefulWidget {
  const CombatCommandScreen({
    this.initialTabIndex = 0,
    this.initialUnitType,
    super.key,
  });

  final int initialTabIndex;
  final UnitType? initialUnitType;

  @override
  ConsumerState<CombatCommandScreen> createState() =>
      _CombatCommandScreenState();
}

class _CombatCommandScreenState extends ConsumerState<CombatCommandScreen> {
  late int _selectedTabIndex;
  Timer? _ticker;
  bool _wasTicking = false;

  @override
  void initState() {
    super.initState();
    _selectedTabIndex = widget.initialTabIndex.clamp(0, 3);

    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final CombatState current = ref.read(combatControllerProvider);
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null && current.defense == null && !current.isLoading) {
        ref.read(combatControllerProvider.notifier).initializeCombat(
              userId: profile.id,
              fallbackProfile: profile,
            );
      }
    });

    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final CombatState combatState = ref.read(combatControllerProvider);
      final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

      final bool hasTimers = combatState.activeMarches.isNotEmpty ||
          combatState.rallies.isNotEmpty ||
          combatState.units.any(
            (PlayerUnitStack s) =>
                s.isTrainingActiveAt(nowUtc) || s.isHealingActiveAt(nowUtc),
          ) ||
          (combatState.defense?.isShieldActiveAt(nowUtc) ?? false);

      ref.read(combatControllerProvider.notifier).syncCompletedTimersIfDue();

      if (hasTimers || _wasTicking) {
        _wasTicking = hasTimers;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _retryCombat(PlayerProfile? profile) {
    final CombatState current = ref.read(combatControllerProvider);
    final CombatController notifier =
        ref.read(combatControllerProvider.notifier);
    if (current.defense == null && profile != null) {
      unawaited(
        notifier.initializeCombat(
          userId: profile.id,
          fallbackProfile: profile,
        ),
      );
      return;
    }
    unawaited(notifier.refreshCombat());
  }

  @override
  Widget build(BuildContext context) {
    final CombatState combatState = ref.watch(combatControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final PlayerProfile? profile = combatState.profile ??
        hqState.profile ??
        ref.watch(bootControllerProvider).playerProfile;
    final int hqLevel = math.max(
      profile?.hqLevel ?? 1,
      hqState.parentHqLevel,
    );
    final int cashBalance = profile?.cash ?? 0;
    final ResourceBundle resourceBalances =
        profile?.resources ?? ResourceBundle.zero;
    final int bullionBalance = profile?.bullion ?? 0;
    final bool showFullErrorRecovery =
        !combatState.isLoading &&
        combatState.defense == null &&
        combatState.errorMessage != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isArabic ? 'العمليات والدفاعات' : 'Combat & Defense',
        ),
        actions: <Widget>[
          IconButton(
            tooltip: isArabic ? 'تحديث' : 'Refresh',
            onPressed: () => _retryCombat(profile),
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          child: KomResponsiveBody(
            child: Column(
            children: <Widget>[
              if (combatState.isOffline) const KomOfflineBanner(),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: <Widget>[
                    _CombatTabBtn(
                      key: const Key('combat_tab_training'),
                      icon: LucideIcons.swords,
                      label: isArabic ? 'التدريب' : 'Train',
                      selected: _selectedTabIndex == 0,
                      onTap: () => setState(() => _selectedTabIndex = 0),
                    ),
                    const SizedBox(width: 6),
                    _CombatTabBtn(
                      key: const Key('combat_tab_defense'),
                      icon: LucideIcons.shield,
                      label: isArabic ? 'الدفاع' : 'Defense',
                      selected: _selectedTabIndex == 1,
                      onTap: () => setState(() => _selectedTabIndex = 1),
                    ),
                    const SizedBox(width: 6),
                    _CombatTabBtn(
                      key: const Key('combat_tab_ops'),
                      icon: LucideIcons.radar,
                      label: isArabic ? 'العمليات' : 'Ops',
                      selected: _selectedTabIndex == 2,
                      onTap: () => setState(() => _selectedTabIndex = 2),
                    ),
                    const SizedBox(width: 6),
                    _CombatTabBtn(
                      key: const Key('combat_tab_reports'),
                      icon: LucideIcons.mail,
                      label: isArabic
                          ? 'التقارير (${combatState.unreadReportsCount})'
                          : 'Reports (${combatState.unreadReportsCount})',
                      selected: _selectedTabIndex == 3,
                      onTap: () => setState(() => _selectedTabIndex = 3),
                    ),
                  ],
                ),
              ),
              if (!showFullErrorRecovery &&
                  (combatState.errorMessage != null ||
                      combatState.feedbackMessage != null))
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 4,
                  ),
                  child: Container(
                    padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: (combatState.errorMessage != null
                              ? AppColors.statusDanger
                              : AppColors.statusSuccess)
                          .withValues(alpha: 0.16),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: combatState.errorMessage != null
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            combatState.errorMessage ??
                                combatState.feedbackMessage!,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                          ),
                        ),
                        if (combatState.errorMessage != null) ...<Widget>[
                          const SizedBox(width: AppSpacing.xs),
                          TextButton(
                            key: const Key('combat_retry_button'),
                            onPressed: () => _retryCombat(profile),
                            child: Text(
                              isArabic ? 'إعادة المحاولة' : 'Retry',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: AppColors.goldBright),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: combatState.isLoading && combatState.defense == null
                    ? const Padding(
                        padding: AppSpacing.pagePadding,
                        child: Column(
                          children: <Widget>[
                            KomSkeletonCard(),
                            SizedBox(height: AppSpacing.md),
                            KomSkeletonCard(),
                          ],
                        ),
                      )
                    : showFullErrorRecovery
                        ? Center(
                            child: SingleChildScrollView(
                              padding: AppSpacing.pagePadding,
                              child: KomPanelCard(
                                elevated: true,
                                borderColor: AppColors.statusDanger,
                                startAccentColor: AppColors.statusDanger,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        const Icon(
                                          LucideIcons.triangleAlert,
                                          color: AppColors.statusDanger,
                                          size: 22,
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        Expanded(
                                          child: Text(
                                            isArabic
                                                ? 'تعذر تحميل بيانات القوات والعمليات'
                                                : 'Unable to Load Forces & Operations',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      combatState.errorMessage!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    KomPrimaryButton(
                                      key: const Key('combat_retry_button'),
                                      label: isArabic
                                          ? 'إعادة المحاولة'
                                          : 'Retry',
                                      icon: LucideIcons.refreshCw,
                                      isExpanded: true,
                                      onPressed: () => _retryCombat(profile),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: AppSpacing.pagePadding,
                            child: _buildActiveTab(
                              combatState: combatState,
                              profileId: profile?.id ?? '',
                              hqLevel: hqLevel,
                              cashBalance: cashBalance,
                              resourceBalances: resourceBalances,
                              bullionBalance: bullionBalance,
                              nowUtc: nowUtc,
                              isArabic: isArabic,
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

  Widget _buildActiveTab({
    required CombatState combatState,
    required String profileId,
    required int hqLevel,
    required int cashBalance,
    required ResourceBundle resourceBalances,
    required int bullionBalance,
    required DateTime nowUtc,
    required bool isArabic,
  }) {
    final CombatController notifier =
        ref.read(combatControllerProvider.notifier);
    final HqState hqState = ref.watch(hqControllerProvider);
    final Map<String, int> barracksLevels = <String, int>{
      for (final PlayerBuilding b in hqState.buildings) b.buildingKey: b.level,
    };

    switch (_selectedTabIndex) {
      case 0:
        return UnitTrainingTab(
          combatState: combatState,
          hqLevel: hqLevel,
          cashBalance: cashBalance,
          initialUnitType: widget.initialUnitType,
          barracksLevels: barracksLevels,
          foodBalance: resourceBalances.food,
          ironBalance: resourceBalances.iron,
          oilBalance: resourceBalances.oil,
          bullionBalance: bullionBalance,
          economyConfig: hqState.economyGlobalConfig,
          serverNowUtc: nowUtc,
          isArabic: isArabic,
          onTrainUnits: (UnitType type, int tier, int qty) =>
              notifier.trainUnits(unitType: type, tier: tier, quantity: qty),
          onHealUnits: (UnitType type, int tier, int qty) =>
              notifier.healWoundedUnits(
            unitType: type,
            tier: tier,
            quantity: qty,
          ),
          onSpeedupTraining: (UnitType type, int tier) =>
              notifier.speedupUnitTraining(unitType: type, tier: tier),
          onSpeedupHealing: (UnitType type, int tier) =>
              notifier.speedupUnitHealing(unitType: type, tier: tier),
          onPromoteUnits: (UnitType type, int fromTier, int toTier, int qty) =>
              notifier.promoteUnits(
            unitType: type,
            fromTier: fromTier,
            toTier: toTier,
            quantity: qty,
          ),
        );
      case 1:
        return DefenseFortressTab(
          combatState: combatState,
          hqLevel: hqLevel,
          cashBalance: cashBalance,
          foodBalance: resourceBalances.food,
          ironBalance: resourceBalances.iron,
          oilBalance: resourceBalances.oil,
          bullionBalance: bullionBalance,
          serverNowUtc: nowUtc,
          isArabic: isArabic,
          onActivateShield: (int hours) => notifier.activatePeaceShield(hours),
          onActivateCityBuff: (String buffKey) =>
              notifier.activateCityBuff(buffKey),
          onUpgradeStructure: (DefenseStructureType st) =>
              notifier.upgradeDefenseStructure(st),
          onBuildTraps: (TrapType t, int qty) =>
              notifier.buildTraps(trapType: t, quantity: qty),
          onVaultTransfer: (bool dep, int amt) =>
              notifier.vaultTransfer(isDeposit: dep, amount: amt),
          onUpdateShelter: (UnitType t, int tier, int count) =>
              notifier.updateHideoutShelter(
            unitType: t,
            tier: tier,
            shelteredCount: count,
          ),
        );
      case 2:
        final List<PlayerHero> playerHeroes =
            ref.watch(heroControllerProvider).heroes;
        return OperationsRalliesTab(
          combatState: combatState,
          currentUserId: profileId,
          serverNowUtc: nowUtc,
          isArabic: isArabic,
          playerHeroes: playerHeroes,
          onSyncDueMarches: () => notifier.resolveDueMarchesNow(),
          onRecallMarch: (WorldMarch march) => notifier.recallMarch(march.id),
          onJoinRallyTap: (WorldRally rally) {
            MarchDispatchSheet.show(
              context,
              marchType: MarchType.rally,
              targetCoord: rally.target,
              targetLabel: rally.targetLabel,
              joinRallyId: rally.id,
            );
          },
        );
      case 3:
      default:
        return BattleReportsTab(
          reports: combatState.reports,
          isArabic: isArabic,
          isMutating: combatState.isMutating,
          onMarkRead: (String reportId) => notifier.markReportRead(reportId),
          onToggleFavorite: (String reportId) =>
              notifier.toggleReportFavorite(reportId),
          onShareToChat: (String reportId, String channel) =>
              notifier.shareReportToChat(reportId: reportId, channel: channel),
          onDeleteReport: (String reportId) => notifier.deleteReport(reportId),
          onBulkDeleteReports: (String filter) =>
              notifier.deleteReportsBulk(filter: filter),
        );
    }
  }
}

class _CombatTabBtn extends StatelessWidget {
  const _CombatTabBtn({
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
    return Expanded(
      child: Material(
        color: selected
            ? AppColors.goldPrimary.withValues(alpha: 0.22)
            : AppColors.hudPanelDark,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.buttonRadius,
          side: BorderSide(
            color: selected
                ? AppColors.goldBright
                : AppColors.borderGoldDark.withValues(alpha: 0.55),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.buttonRadius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    icon,
                    size: 14,
                    color:
                        selected ? AppColors.goldBright : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      style: AppTypography.tabular(
                        Theme.of(context).textTheme.labelSmall!.copyWith(
                              color: selected
                                  ? AppColors.goldBright
                                  : AppColors.textPrimary,
                            ),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
