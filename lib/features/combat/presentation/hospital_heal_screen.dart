import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/aaa_vault_scaffold.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/core/widgets/resource_cost_strip.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_help_widgets.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/unit_tier_avatar.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Dedicated AAA Hospital & Healing screen opened when tapping "علاج الجرحى"
/// on the Hospital building, mounted on [AaaVaultScaffold] with SafeArea.
class HospitalHealScreen extends ConsumerStatefulWidget {
  const HospitalHealScreen({super.key});

  @override
  ConsumerState<HospitalHealScreen> createState() => _HospitalHealScreenState();
}

class _HospitalHealScreenState extends ConsumerState<HospitalHealScreen> {
  Timer? _ticker;
  final Map<String, int> _selectedHealCounts = <String, int>{};

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final CombatState combatState = ref.read(combatControllerProvider);
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null && combatState.units.isEmpty && !combatState.isLoading) {
        ref.read(combatControllerProvider.notifier).initializeCombat(
              userId: profile.id,
              fallbackProfile: profile,
            );
      } else if (!combatState.isLoading) {
        ref.read(combatControllerProvider.notifier).refreshCombat();
      }
      final HqState hqState = ref.read(hqControllerProvider);
      if (!hqState.isLoading) {
        ref.read(hqControllerProvider.notifier).refreshCity();
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _stackKey(PlayerUnitStack s) => '${s.unitType.key}_t${s.tier}';

  int _selectedQtyFor(PlayerUnitStack s) {
    final String key = _stackKey(s);
    final int stored = _selectedHealCounts[key] ?? s.woundedCount;
    return stored.clamp(1, math.max(1, s.woundedCount));
  }

  void _setQtyFor(PlayerUnitStack s, int qty) {
    setState(() {
      _selectedHealCounts[_stackKey(s)] =
          qty.clamp(1, math.max(1, s.woundedCount));
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final CombatState combatState = ref.watch(combatControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final PlayerProfile? profile = hqState.profile ?? combatState.profile;
    final ResourceBundle balances = profile != null
        ? ResourceBundle(
            cash: profile.cash,
            food: profile.food,
            iron: profile.iron,
            oil: profile.oil,
          )
        : ResourceBundle.zero;
    final int bullionBalance = profile?.bullion ?? 0;

    // Resolve Hospital building level
    int hospitalLevel = combatState.defense?.emergencyCenterLevel ?? 1;
    for (final PlayerBuilding b in hqState.buildings) {
      if (b.buildingKey == 'hospital') {
        hospitalLevel = math.max(hospitalLevel, b.level);
        break;
      }
    }
    final int hospitalCapacity =
        combatState.defense?.hospitalCapacity ?? (100 + hospitalLevel * 120);

    final List<PlayerUnitStack> healingStacks = combatState.units
        .where((PlayerUnitStack s) => s.isHealingActiveAt(serverNowUtc))
        .toList();
    final List<PlayerUnitStack> woundedStacks = combatState.units
        .where((PlayerUnitStack s) => s.woundedCount > 0)
        .toList()
      ..sort((PlayerUnitStack a, PlayerUnitStack b) {
        final int tierCmp = b.tier.compareTo(a.tier);
        if (tierCmp != 0) {
          return tierCmp;
        }
        return a.unitType.index.compareTo(b.unitType.index);
      });

    final int totalWounded = woundedStacks.fold<int>(
      0,
      (int sum, PlayerUnitStack s) => sum + s.woundedCount,
    );
    final int totalHealing = healingStacks.fold<int>(
      0,
      (int sum, PlayerUnitStack s) => sum + s.healingCount,
    );
    final int totalOccupied = totalWounded + totalHealing;
    final double occupancyRatio = hospitalCapacity <= 0
        ? 0
        : (totalOccupied / hospitalCapacity).clamp(0.0, 1.0);

    ref.listen<CombatState>(combatControllerProvider,
        (CombatState? prev, CombatState next) {
      if (!mounted) {
        return;
      }
      if (next.feedbackMessage != null &&
          next.feedbackMessage != prev?.feedbackMessage) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(next.feedbackMessage!)),
          );
      } else if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: AppColors.statusDanger,
              content: Text(next.errorMessage!),
            ),
          );
      }
    });

    return AaaVaultScaffold(
      title: isArabic ? 'المستشفى الميداني' : 'Field Hospital',
      leadingActions: <Widget>[
        IconButton(
          tooltip: isArabic ? 'تحديث' : 'Refresh',
          onPressed: combatState.isLoading
              ? null
              : () {
                  ref.read(combatControllerProvider.notifier).refreshCombat();
                  ref.read(hqControllerProvider.notifier).refreshCity();
                },
          icon: const Icon(
            LucideIcons.refreshCw,
            size: 18,
            color: Color(0xFFFFE59A),
          ),
        ),
      ],
      child: combatState.isLoading && combatState.units.isEmpty
          ? const KomLoadingCrest()
          : ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: <Widget>[
                // 1. Hospital Capacity & Status Header Card
                KomPanelCard(
                  elevated: true,
                  borderColor: AppColors.borderGoldDark,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              GameAssets.buildingHospital,
                              width: 54,
                              height: 54,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (BuildContext _, Object _, StackTrace? _) =>
                                      Container(
                                width: 54,
                                height: 54,
                                color: AppColors.bgCityGround,
                                child: const Icon(
                                  LucideIcons.heartPulse,
                                  color: AppColors.statusSuccess,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  isArabic
                                      ? 'المستشفى الميداني · مستوى $hospitalLevel'
                                      : 'Field Hospital · Lv.$hospitalLevel',
                                  style: textTheme.titleMedium?.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isArabic
                                      ? 'عالج قواتك المصابة لتعود فوراً إلى صفوف جيشك'
                                      : 'Heal wounded squads to return them to active duty',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            isArabic ? 'إشغال الأسِرّة' : 'Hospital Capacity',
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            '${NumberFormatter.full(totalOccupied)} / ${NumberFormatter.full(hospitalCapacity)}',
                            style: AppTypography.tabular(
                              textTheme.labelMedium!.copyWith(
                                color: occupancyRatio > 0.85
                                    ? AppColors.statusDanger
                                    : AppColors.statusSuccess,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: occupancyRatio,
                          minHeight: 8,
                          backgroundColor: Colors.white12,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            occupancyRatio > 0.85
                                ? AppColors.statusDanger
                                : AppColors.statusSuccess,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _HospitalStatChip(
                              label: isArabic ? 'بانتظار العلاج' : 'Wounded',
                              value: NumberFormatter.full(totalWounded),
                              color: totalWounded > 0
                                  ? AppColors.statusWarning
                                  : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: _HospitalStatChip(
                              label: isArabic ? 'قيد العلاج' : 'Healing',
                              value: NumberFormatter.full(totalHealing),
                              color: totalHealing > 0
                                  ? AppColors.statusSuccess
                                  : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: _HospitalStatChip(
                              label: isArabic ? 'متاح' : 'Free Beds',
                              value: NumberFormatter.full(
                                math.max(0, hospitalCapacity - totalOccupied),
                              ),
                              color: AppColors.neonTechAccent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('hospital_expand_capacity_button'),
                          onPressed: combatState.isLoading
                              ? null
                              : () {
                                  unawaited(
                                    ref
                                        .read(combatControllerProvider.notifier)
                                        .upgradeDefenseStructure(
                                          DefenseStructureType.emergencyCenter,
                                        ),
                                  );
                                },
                          icon: const Icon(
                            LucideIcons.chevronsUp,
                            size: 16,
                            color: AppColors.goldBright,
                          ),
                          label: Text(
                            isArabic
                                ? 'توسعة سعة المستشفى (المستوى ${combatState.defense?.emergencyCenterLevel ?? hospitalLevel})'
                                : 'Expand Hospital Capacity (Lv.${combatState.defense?.emergencyCenterLevel ?? hospitalLevel})',
                            style: const TextStyle(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: AppColors.goldPrimary,
                              width: 1.2,
                            ),
                            backgroundColor:
                                AppColors.goldPrimary.withValues(alpha: 0.12),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Active Healing Queue
                if (healingStacks.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          isArabic ? 'قيد العلاج الآن' : 'Currently Healing',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.statusSuccess,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (hqState.profile?.allianceId?.isNotEmpty ?? false)
                        ElevatedButton.icon(
                          onPressed: () async {
                            final String msg = await ref
                                .read(allianceHelpProvider.notifier)
                                .requestHelp(
                                  helpType: 'heal',
                                  targetId: healingStacks.first.id,
                                  targetLabel: isArabic
                                      ? 'علاج الجرحى ($totalHealing)'
                                      : 'Heal Wounded ($totalHealing)',
                                );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(content: Text(msg)));
                          },
                          icon: const Icon(LucideIcons.heartHandshake, size: 14),
                          label: Text(
                            isArabic ? 'مساعدة التحالف' : 'Ask Help',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E8E5A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ...healingStacks.map((PlayerUnitStack s) {
                    final Duration rem = s.healingEndsAtUtc != null
                        ? s.healingEndsAtUtc!
                            .toUtc()
                            .difference(serverNowUtc.toUtc())
                        : Duration.zero;
                    final Duration clampedRem =
                        rem.isNegative ? Duration.zero : rem;
                    final UnitTierSpec spec =
                        CombatCatalog.tierSpec(s.unitType, s.tier);
                    final int speedupCost =
                        BullionSpeedupCalculator.costForDuration(
                      clampedRem,
                      config: hqState.economyGlobalConfig,
                    );
                    final bool canSpeedup = !combatState.isMutating &&
                        bullionBalance >= speedupCost;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: KomPanelCard(
                        borderColor:
                            AppColors.statusSuccess.withValues(alpha: 0.65),
                        child: Row(
                          children: <Widget>[
                            UnitTierAvatar(
                              unitType: s.unitType,
                              tier: s.tier,
                              size: 46,
                              showTierBadge: true,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${spec.localizedName(isArabic: isArabic)} (${s.unitType.label(isArabic: isArabic)} T${s.tier})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${isArabic ? 'يعالج:' : 'Healing:'} ${NumberFormatter.full(s.healingCount)} · ${formatCountdown(clampedRem, isArabic: isArabic)}',
                                    style: AppTypography.tabular(
                                      textTheme.bodySmall!.copyWith(
                                        color: AppColors.statusSuccess,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            KomAccentButton(
                              key: Key(
                                'hospital_speedup_${s.unitType.key}_${s.tier}',
                              ),
                              label: speedupCost == 0
                                  ? (isArabic ? 'إنهاء مجاني' : 'Free')
                                  : (isArabic
                                      ? 'تسريع ($speedupCost)'
                                      : 'Finish ($speedupCost)'),
                              icon: LucideIcons.zap,
                              onPressed: canSpeedup
                                  ? () async {
                                      final bool ok =
                                          await showBullionSpeedupConfirmDialog(
                                        context,
                                        isArabic: isArabic,
                                        actionTitle: isArabic
                                            ? 'إنهاء علاج ${s.healingCount} من ${s.unitType.label(isArabic: true)} T${s.tier} فوراً.'
                                            : 'Instantly finish healing ${s.healingCount} ${s.unitType.label(isArabic: false)} T${s.tier}.',
                                        bullionCost: speedupCost,
                                        bullionBalance: bullionBalance,
                                      );
                                      if (ok && context.mounted) {
                                        unawaited(
                                          ref
                                              .read(
                                                combatControllerProvider
                                                    .notifier,
                                              )
                                              .speedupUnitHealing(
                                                unitType: s.unitType,
                                                tier: s.tier,
                                              ),
                                        );
                                      }
                                    }
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],

                // 3. Wounded Units Section
                const SizedBox(height: AppSpacing.md),
                Text(
                  isArabic ? 'الجرحى بانتظار العلاج' : 'Wounded Squads',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                if (woundedStacks.isEmpty)
                  KomPanelCard(
                    borderColor:
                        AppColors.statusSuccess.withValues(alpha: 0.45),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      child: Column(
                        children: <Widget>[
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.statusSuccess
                                  .withValues(alpha: 0.14),
                              border: Border.all(
                                color: AppColors.statusSuccess
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.heartHandshake,
                              color: AppColors.statusSuccess,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            isArabic
                                ? 'لا يوجد جرحى حالياً'
                                : 'No Wounded Troops',
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isArabic
                                ? 'جميع قواتك بصحة كاملة وجاهزة للقتال.'
                                : 'All your forces are healthy and battle-ready.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...woundedStacks.map((PlayerUnitStack s) {
                    final bool healingNow = s.isHealingActiveAt(serverNowUtc);
                    final int selectedQty = _selectedQtyFor(s);
                    final ResourceBundle cost =
                        s.stats.healCostBundle.scaledBy(selectedQty);
                    final bool canAfford = balances.canAfford(cost);
                    final UnitTierSpec spec =
                        CombatCatalog.tierSpec(s.unitType, s.tier);
                    final int estSeconds = math.max(
                      5,
                      (s.stats.trainSeconds * 0.35 * selectedQty).round(),
                    );

                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: KomPanelCard(
                        borderColor: AppColors.borderGoldDark,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                UnitTierAvatar(
                                  unitType: s.unitType,
                                  tier: s.tier,
                                  size: 48,
                                  showTierBadge: true,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '${spec.localizedName(isArabic: isArabic)} (${s.unitType.label(isArabic: isArabic)} T${s.tier})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isArabic
                                            ? 'إجمالي الجرحى: ${NumberFormatter.full(s.woundedCount)}'
                                            : 'Total Wounded: ${NumberFormatter.full(s.woundedCount)}',
                                        style: AppTypography.tabular(
                                          textTheme.bodySmall!.copyWith(
                                            color: AppColors.statusWarning,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  formatCountdown(
                                    Duration(seconds: estSeconds),
                                    isArabic: isArabic,
                                  ),
                                  style: AppTypography.tabular(
                                    textTheme.labelSmall!.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (s.woundedCount > 1) ...<Widget>[
                              const SizedBox(height: AppSpacing.xs),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Slider(
                                      value: selectedQty.toDouble(),
                                      min: 1,
                                      max: s.woundedCount.toDouble(),
                                      activeColor: AppColors.goldBright,
                                      inactiveColor: Colors.white12,
                                      onChanged: healingNow
                                          ? null
                                          : (double v) =>
                                              _setQtyFor(s, v.round()),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 64,
                                    child: Text(
                                      NumberFormatter.full(selectedQty),
                                      textAlign: TextAlign.end,
                                      style: AppTypography.tabular(
                                        textTheme.labelLarge!.copyWith(
                                          color: AppColors.goldBright,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: <Widget>[
                                  _QuickPctChip(
                                    label: '25%',
                                    onTap: healingNow
                                        ? null
                                        : () => _setQtyFor(
                                              s,
                                              math.max(
                                                1,
                                                (s.woundedCount * 0.25).round(),
                                              ),
                                            ),
                                  ),
                                  const SizedBox(width: 6),
                                  _QuickPctChip(
                                    label: '50%',
                                    onTap: healingNow
                                        ? null
                                        : () => _setQtyFor(
                                              s,
                                              math.max(
                                                1,
                                                (s.woundedCount * 0.5).round(),
                                              ),
                                            ),
                                  ),
                                  const SizedBox(width: 6),
                                  _QuickPctChip(
                                    label: isArabic ? 'الكل' : 'Max',
                                    onTap: healingNow
                                        ? null
                                        : () => _setQtyFor(s, s.woundedCount),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: AppSpacing.xs),
                            ResourceCostStrip(
                              cost: cost,
                              balance: balances,
                              isArabic: isArabic,
                              compact: true,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            KomPrimaryButton(
                              key: Key(
                                'hospital_heal_${s.unitType.key}_${s.tier}',
                              ),
                              label: healingNow
                                  ? (isArabic
                                      ? 'قيد العلاج حالياً...'
                                      : 'Healing in progress...')
                                  : (isArabic
                                      ? 'بدء علاج ${NumberFormatter.full(selectedQty)} جندي'
                                      : 'Heal ${NumberFormatter.full(selectedQty)} Troops'),
                              icon: LucideIcons.heartPulse,
                              onPressed: healingNow ||
                                      combatState.isMutating ||
                                      !canAfford
                                  ? null
                                  : () => ref
                                      .read(combatControllerProvider.notifier)
                                      .healWoundedUnits(
                                        unitType: s.unitType,
                                        tier: s.tier,
                                        quantity: selectedQty,
                                      ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}

class _HospitalStatChip extends StatelessWidget {
  const _HospitalStatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.bgCityGround.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelLarge!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
          ),
        ],
      ),
    );
  }
}

class _QuickPctChip extends StatelessWidget {
  const _QuickPctChip({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.bgCityGround,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: AppColors.borderGoldDark.withValues(alpha: 0.6),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.goldBright,
                fontWeight: FontWeight.w800,
              ),
        ),
      ),
    );
  }
}
