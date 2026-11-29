import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/resource_cost_strip.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/unit_tier_avatar.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class UnitTrainingTab extends StatefulWidget {
  const UnitTrainingTab({
    required this.combatState,
    required this.hqLevel,
    required this.cashBalance,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onTrainUnits,
    required this.onHealUnits,
    this.initialUnitType,
    this.barracksLevels = const <String, int>{},
    this.foodBalance = 0,
    this.ironBalance = 0,
    this.oilBalance = 0,
    this.bullionBalance = 0,
    this.economyConfig = EconomyGlobalConfig.defaults,
    this.onSpeedupTraining,
    this.onSpeedupHealing,
    this.onPromoteUnits,
    super.key,
  });

  final CombatState combatState;
  final int hqLevel;
  final int cashBalance;
  final UnitType? initialUnitType;
  final Map<String, int> barracksLevels;
  final int foodBalance;
  final int ironBalance;
  final int oilBalance;
  final int bullionBalance;
  final EconomyGlobalConfig economyConfig;
  final DateTime serverNowUtc;
  final bool isArabic;
  final Future<bool> Function(UnitType type, int tier, int quantity) onTrainUnits;
  final Future<bool> Function(UnitType type, int tier, int quantity) onHealUnits;
  final Future<bool> Function(UnitType type, int tier)? onSpeedupTraining;
  final Future<bool> Function(UnitType type, int tier)? onSpeedupHealing;
  final Future<bool> Function(UnitType type, int fromTier, int toTier, int quantity)?
      onPromoteUnits;

  @override
  State<UnitTrainingTab> createState() => _UnitTrainingTabState();
}

class _UnitTrainingTabState extends State<UnitTrainingTab> {
  late UnitType _selectedType;
  int _selectedTier = 1;
  final TextEditingController _qtyController = TextEditingController(text: '10');

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialUnitType ?? UnitType.infantry;
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  int get _quantity => (int.tryParse(_qtyController.text.trim()) ?? 0).clamp(0, 500);

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final UnitTierStats stats =
        CombatCatalog.statsFor(_selectedType, _selectedTier);
    final PlayerUnitStack? currentStack =
        widget.combatState.stackFor(_selectedType, _selectedTier);
    final int barracksLvl =
        widget.barracksLevels[_selectedType.barracksBuildingKey] ?? 0;
    final bool isUnlocked = barracksLvl >= stats.requiredBarracksLevel;
    final bool isTrainingActive =
        currentStack?.isTrainingActiveAt(widget.serverNowUtc) ?? false;
    final Duration trainingRemaining = isTrainingActive &&
            currentStack?.trainingEndsAtUtc != null
        ? currentStack!.trainingEndsAtUtc!
            .toUtc()
            .difference(widget.serverNowUtc.toUtc())
        : Duration.zero;
    final int qty = _quantity;
    final ResourceBundle balances = ResourceBundle(
      cash: widget.cashBalance,
      food: widget.foodBalance,
      iron: widget.ironBalance,
      oil: widget.oilBalance,
    );
    final ResourceBundle totalCostBundle = stats.trainCostBundle.scaledBy(qty);
    final int totalSeconds = (stats.trainSeconds * qty).clamp(5, 86400);
    final bool canTrain = !widget.combatState.isMutating &&
        isUnlocked &&
        !isTrainingActive &&
        qty > 0 &&
        balances.canAfford(totalCostBundle);

    final List<PlayerUnitStack> woundedStacks = widget.combatState.units
        .where(
          (PlayerUnitStack s) =>
              s.woundedCount > 0 || s.isHealingActiveAt(widget.serverNowUtc),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          elevated: true,
          startAccentColor: AppColors.goldPrimary,
          child: Row(
            children: <Widget>[
              Expanded(
                child: _MetricPair(
                  label: isArabic ? 'القوات الجاهزة' : 'Ready',
                  value: NumberFormatter.full(widget.combatState.totalReadyUnits),
                  color: AppColors.goldBright,
                ),
              ),
              Expanded(
                child: _MetricPair(
                  label: isArabic ? 'يتدرب الآن' : 'Training',
                  value:
                      NumberFormatter.full(widget.combatState.totalTrainingUnits),
                  color: AppColors.statusSuccess,
                ),
              ),
              Expanded(
                child: _MetricPair(
                  label: isArabic ? 'في المخبأ' : 'Sheltered',
                  value:
                      NumberFormatter.full(widget.combatState.totalShelteredUnits),
                  color: AppColors.neonTechAccent,
                ),
              ),
              Expanded(
                child: _MetricPair(
                  label: isArabic ? 'الجرحى' : 'Wounded',
                  value: NumberFormatter.full(widget.combatState.totalWoundedUnits),
                  color: AppColors.statusWarning,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.swords,
                    size: 16,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'مثلث التفوق التكتيكي'
                          : 'Tactical Counter Triangle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isArabic
                    ? 'المشاة > آلات الحرب > القناصة > المشاة (+15%) · فرق الشحن: +35% ضد السور والأفخاخ'
                    : 'Infantry > War Machines > Snipers > Infantry (+15%) · Cargo: +35% vs Wall & Traps',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.neonTechAccent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: AppSpacing.xs,
          mainAxisSpacing: AppSpacing.xs,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.85,
          children: UnitType.values.map((UnitType type) {
            final bool selected = _selectedType == type;
            final int readySum = widget.combatState.units
                .where((PlayerUnitStack s) => s.unitType == type)
                .fold<int>(0, (int sum, PlayerUnitStack s) => sum + s.readyCount);
            final int trainingSum = widget.combatState.units
                .where(
                  (PlayerUnitStack s) =>
                      s.unitType == type &&
                      s.isTrainingActiveAt(widget.serverNowUtc),
                )
                .fold<int>(
                  0,
                  (int sum, PlayerUnitStack s) => sum + s.trainingCount,
                );

            return Material(
              color: selected
                  ? type.accentColor.withValues(alpha: 0.18)
                  : AppColors.hudPanelDark,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.cardRadius,
                side: BorderSide(
                  color: selected
                      ? type.accentColor
                      : AppColors.borderGoldDark.withValues(alpha: 0.55),
                  width: selected ? 1.6 : 1.0,
                ),
              ),
              child: InkWell(
                key: Key('unit_type_${type.key}'),
                borderRadius: AppRadii.cardRadius,
                onTap: () => setState(() => _selectedType = type),
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                  child: Row(
                    children: <Widget>[
                      Icon(type.icon, size: 22, color: type.accentColor),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              type.label(isArabic: isArabic),
                              style: textTheme.labelLarge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              trainingSum > 0
                                  ? '${isArabic ? 'جاهز:' : 'Ready:'} ${NumberFormatter.compact(readySum)} (+${NumberFormatter.compact(trainingSum)})'
                                  : '${isArabic ? 'جاهز:' : 'Ready:'} ${NumberFormatter.compact(readySum)}',
                              style: AppTypography.tabular(textTheme.bodySmall!),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.xs),
        Builder(
          builder: (BuildContext context) {
            final int barracksLvl =
                widget.barracksLevels[_selectedType.barracksBuildingKey] ?? 0;
            final int speedBonusPct = barracksLvl * 2;
            return KomPanelCard(
              key: const Key('unit_barracks_banner'),
              startAccentColor: _selectedType.accentColor,
              padding: AppSpacing.compactPadding,
              child: Row(
                children: <Widget>[
                  Icon(
                    _selectedType.icon,
                    size: 20,
                    color: _selectedType.accentColor,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          barracksLvl > 0
                              ? '${_selectedType.barracksLabel(isArabic: isArabic)} (Lv.$barracksLvl · ${isArabic ? 'سرعة التدريب' : 'Train Speed'} +$speedBonusPct%)'
                              : '${_selectedType.barracksLabel(isArabic: isArabic)} · ${isArabic ? 'غير مشيد بعد' : 'Not built yet'}',
                          style: textTheme.labelLarge?.copyWith(
                            color: _selectedType.accentColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selectedType.tacticalRole(isArabic: isArabic),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic ? 'مستوى الفئة (T1 – T10)' : 'Unit Tier (T1 – T10)',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: List<Widget>.generate(10, (int idx) {
                  final int tier = idx + 1;
                  final UnitTierStats ts =
                      CombatCatalog.statsFor(_selectedType, tier);
                  final int barracksLvl =
                      widget.barracksLevels[_selectedType.barracksBuildingKey] ??
                          0;
                  final bool unlocked =
                      barracksLvl >= ts.requiredBarracksLevel;
                  final bool selected = _selectedTier == tier;

                  return Material(
                    color: selected
                        ? AppColors.goldPrimary.withValues(alpha: 0.24)
                        : AppColors.bgCityGround,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.chipRadius,
                      side: BorderSide(
                        color: selected
                            ? AppColors.goldBright
                            : (unlocked
                                ? AppColors.borderGoldDark.withValues(alpha: 0.65)
                                : AppColors.textSecondary.withValues(alpha: 0.3)),
                      ),
                    ),
                    child: InkWell(
                      key: Key('unit_tier_$tier'),
                      borderRadius: AppRadii.chipRadius,
                      onTap: () => setState(() => _selectedTier = tier),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.xs,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (!unlocked) ...<Widget>[
                                const Icon(
                                  LucideIcons.lock,
                                  size: 12,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 3),
                              ],
                              Text(
                                'T$tier',
                                style: AppTypography.tabular(
                                  textTheme.labelMedium!.copyWith(
                                    color: selected
                                        ? AppColors.goldBright
                                        : (unlocked
                                            ? AppColors.textPrimary
                                            : AppColors.textSecondary),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.md),
              Builder(
                builder: (BuildContext context) {
                  final UnitTierSpec spec =
                      CombatCatalog.tierSpec(_selectedType, _selectedTier);
                  return Container(
                    key: Key('unit_spec_card_${_selectedType.key}_$_selectedTier'),
                    padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: AppColors.hudPanelDark,
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: _selectedType.accentColor.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        UnitTierAvatar(
                          unitType: _selectedType,
                          tier: _selectedTier,
                          size: 68,
                          showTierBadge: true,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                spec.localizedName(isArabic: isArabic),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  color: _selectedType.accentColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                spec.localizedWeapon(isArabic: isArabic),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.bgCityGround,
                  borderRadius: AppRadii.chipRadius,
                  border: Border.all(
                    color: AppColors.borderGoldDark.withValues(alpha: 0.45),
                  ),
                ),
                child: Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    _MetricPair(
                      label: isArabic ? 'هجوم' : 'ATK',
                      value: NumberFormatter.full(stats.attack),
                      color: AppColors.statusDanger,
                    ),
                    _MetricPair(
                      label: isArabic ? 'دفاع' : 'DEF',
                      value: NumberFormatter.full(stats.defense),
                      color: AppColors.statusInfo,
                    ),
                    _MetricPair(
                      label: isArabic ? 'حيوية' : 'VIT',
                      value: NumberFormatter.full(stats.vitality),
                      color: AppColors.statusSuccess,
                    ),
                    _MetricPair(
                      label: isArabic ? 'سرعة' : 'SPD',
                      value: NumberFormatter.full(stats.speed),
                      color: AppColors.goldBright,
                    ),
                    _MetricPair(
                      label: isArabic ? 'تفادي' : 'EVA',
                      value: NumberFormatter.full(stats.evasion),
                      color: AppColors.neonTechAccent,
                    ),
                    _MetricPair(
                      label: isArabic ? 'حمولة' : 'Load',
                      value: NumberFormatter.full(stats.loadCapacity),
                      color: AppColors.textPrimary,
                    ),
                    _MetricPair(
                      label: isArabic ? 'قوة' : 'Power',
                      value: NumberFormatter.full(stats.power),
                      color: AppColors.goldPrimary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (!isUnlocked)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: AppSpacing.xs,
                  ),
                  child: Builder(
                    builder: (BuildContext context) {
                      final int barracksLvl =
                          widget.barracksLevels[
                                  _selectedType.barracksBuildingKey] ??
                              0;
                      return Text(
                        isArabic
                            ? 'مغلق — يتطلب ترقية ${_selectedType.barracksLabel(isArabic: true)} إلى المستوى ${stats.requiredBarracksLevel} (مستواك الحالي: $barracksLvl).'
                            : 'Locked — requires ${_selectedType.barracksLabel(isArabic: false)} Lv.${stats.requiredBarracksLevel} (Current: $barracksLvl).',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.statusWarning,
                        ),
                      );
                    },
                  ),
                ),
              if (isTrainingActive)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: AppSpacing.xs,
                  ),
                  child: Builder(
                    builder: (BuildContext context) {
                      final int trainSpeedupCost =
                          BullionSpeedupCalculator.costForDuration(
                        trainingRemaining,
                        config: widget.economyConfig,
                      );
                      final bool canSpeedupTrain =
                          widget.onSpeedupTraining != null &&
                          !widget.combatState.isMutating &&
                          widget.bullionBalance >= trainSpeedupCost;
                      return Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.timer,
                            size: 16,
                            color: AppColors.neonTechAccent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              isArabic
                                  ? 'قيد التدريب (${currentStack!.trainingCount}): ${formatCountdown(trainingRemaining, isArabic: true)}'
                                  : 'Training (${currentStack!.trainingCount}): ${formatCountdown(trainingRemaining, isArabic: false)}',
                              style: AppTypography.tabular(
                                textTheme.labelMedium!.copyWith(
                                  color: AppColors.neonTechAccent,
                                ),
                              ),
                            ),
                          ),
                          if (widget.onSpeedupTraining != null) ...<Widget>[
                            const SizedBox(width: AppSpacing.xs),
                            KomAccentButton(
                              key: const Key('speedup_training_button'),
                              label: trainSpeedupCost == 0
                                  ? (isArabic ? 'إنهاء مجاني' : 'Free')
                                  : (isArabic
                                      ? 'تسريع ($trainSpeedupCost سبيكة)'
                                      : 'Finish ($trainSpeedupCost)'),
                              icon: LucideIcons.zap,
                              onPressed: canSpeedupTrain
                                  ? () async {
                                      final bool ok =
                                          await showBullionSpeedupConfirmDialog(
                                        context,
                                        isArabic: isArabic,
                                        actionTitle: isArabic
                                            ? 'إنهاء تدريب ${currentStack.trainingCount} من ${_selectedType.label(isArabic: true)} T$_selectedTier فورا.'
                                            : 'Instantly finish training ${currentStack.trainingCount} ${_selectedType.label(isArabic: false)} T$_selectedTier.',
                                        bullionCost: trainSpeedupCost,
                                        bullionBalance: widget.bullionBalance,
                                      );
                                      if (ok) {
                                        unawaited(
                                          widget.onSpeedupTraining!(
                                            _selectedType,
                                            _selectedTier,
                                          ),
                                        );
                                      }
                                    }
                                  : null,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: const <int>[5, 10, 25, 50].map((int preset) {
                  return ChoiceChip(
                    key: Key('train_preset_$preset'),
                    label: Text(
                      '$preset',
                      style: AppTypography.tabular(textTheme.labelMedium!),
                    ),
                    selected: _quantity == preset,
                    onSelected: (bool _) {
                      _qtyController.text = preset.toString();
                      setState(() {});
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('train_quantity_field'),
                      controller: _qtyController,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      style: AppTypography.counterSmall,
                      onChanged: (String _) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: isArabic ? 'الكمية (1-500)' : 'Qty (1-500)',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  KomSecondaryButton(
                    label: '+10',
                    onPressed: () {
                      final int next = (_quantity + 10).clamp(1, 500);
                      _qtyController.text = next.toString();
                      setState(() {});
                    },
                  ),
                  const SizedBox(width: 6),
                  KomSecondaryButton(
                    label: '+50',
                    onPressed: () {
                      final int next = (_quantity + 50).clamp(1, 500);
                      _qtyController.text = next.toString();
                      setState(() {});
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      isArabic ? 'التكلفة المطلوبة' : 'Training Cost',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        color: balances.canAfford(totalCostBundle)
                            ? AppColors.goldBright
                            : AppColors.statusDanger,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    formatCountdown(
                      Duration(seconds: totalSeconds),
                      isArabic: isArabic,
                    ),
                    style: AppTypography.tabular(textTheme.labelMedium!),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ResourceCostStrip(
                key: const Key('train_resource_cost_strip'),
                cost: totalCostBundle,
                balance: balances,
                isArabic: isArabic,
              ),
              const SizedBox(height: AppSpacing.md),
              KomPrimaryButton(
                key: const Key('train_units_button'),
                label: isArabic
                    ? 'تدريب ${_selectedType.label(isArabic: true)} T$_selectedTier'
                    : 'Train ${_selectedType.label(isArabic: false)} T$_selectedTier',
                icon: _selectedType.icon,
                isExpanded: true,
                onPressed: canTrain
                    ? () => widget.onTrainUnits(_selectedType, _selectedTier, qty)
                    : null,
              ),
            ],
          ),
        ),
        ..._buildPromotionCards(context, isArabic: isArabic, textTheme: textTheme, balances: balances),
        if (woundedStacks.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          KomPanelCard(
            startAccentColor: AppColors.statusWarning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.heartPulse,
                      size: 18,
                      color: AppColors.statusWarning,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'مركز الطوارئ — علاج الجرحى'
                            : 'Emergency Center — Heal Wounded',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ...woundedStacks.map((PlayerUnitStack s) {
                  final bool healingNow =
                      s.isHealingActiveAt(widget.serverNowUtc);
                  final Duration healRem = healingNow && s.healingEndsAtUtc != null
                      ? s.healingEndsAtUtc!
                          .toUtc()
                          .difference(widget.serverNowUtc.toUtc())
                      : Duration.zero;
                  final ResourceBundle healCostBundle =
                      s.stats.healCostBundle.scaledBy(s.woundedCount);
                  final UnitTierSpec woundedSpec =
                      CombatCatalog.tierSpec(s.unitType, s.tier);
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
                    child: Row(
                      children: <Widget>[
                        UnitTierAvatar(
                          unitType: s.unitType,
                          tier: s.tier,
                          size: 42,
                          showTierBadge: true,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${woundedSpec.localizedName(isArabic: isArabic)} (${s.unitType.label(isArabic: isArabic)} T${s.tier})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelLarge,
                              ),
                              Text(
                                healingNow
                                    ? '${isArabic ? 'جاري العلاج:' : 'Healing:'} ${s.healingCount} (${formatCountdown(healRem, isArabic: isArabic)})'
                                    : '${isArabic ? 'جرحى:' : 'Wounded:'} ${s.woundedCount}',
                                style: AppTypography.tabular(textTheme.bodySmall!),
                              ),
                              if (!healingNow && s.woundedCount > 0) ...<Widget>[
                                const SizedBox(height: 4),
                                ResourceCostStrip(
                                  cost: healCostBundle,
                                  balance: balances,
                                  isArabic: isArabic,
                                  compact: true,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (healingNow && widget.onSpeedupHealing != null)
                          Builder(
                            builder: (BuildContext context) {
                              final int healSpeedupCost =
                                  BullionSpeedupCalculator.costForDuration(
                                healRem,
                                config: widget.economyConfig,
                              );
                              final bool canSpeedupHeal =
                                  !widget.combatState.isMutating &&
                                  widget.bullionBalance >= healSpeedupCost;
                              return KomAccentButton(
                                key: Key(
                                  'speedup_healing_${s.unitType.key}_${s.tier}',
                                ),
                                label: healSpeedupCost == 0
                                    ? (isArabic ? 'إنهاء مجاني' : 'Free')
                                    : (isArabic
                                        ? 'تسريع ($healSpeedupCost سبيكة)'
                                        : 'Finish ($healSpeedupCost)'),
                                icon: LucideIcons.zap,
                                onPressed: canSpeedupHeal
                                    ? () async {
                                        final bool ok =
                                            await showBullionSpeedupConfirmDialog(
                                          context,
                                          isArabic: isArabic,
                                          actionTitle: isArabic
                                              ? 'إنهاء علاج ${s.healingCount} من ${s.unitType.label(isArabic: true)} T${s.tier} فورا.'
                                              : 'Instantly finish healing ${s.healingCount} ${s.unitType.label(isArabic: false)} T${s.tier}.',
                                          bullionCost: healSpeedupCost,
                                          bullionBalance:
                                              widget.bullionBalance,
                                        );
                                        if (ok) {
                                          unawaited(
                                            widget.onSpeedupHealing!(
                                              s.unitType,
                                              s.tier,
                                            ),
                                          );
                                        }
                                      }
                                    : null,
                              );
                            },
                          )
                        else if (!healingNow && s.woundedCount > 0)
                          KomAccentButton(
                            key: Key('heal_units_${s.unitType.key}_${s.tier}'),
                            label: isArabic ? 'علاج' : 'Heal',
                            onPressed: widget.combatState.isMutating ||
                                    !balances.canAfford(healCostBundle)
                                ? null
                                : () => widget.onHealUnits(
                                      s.unitType,
                                      s.tier,
                                      s.woundedCount,
                                    ),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _buildPromotionCards(
    BuildContext context, {
    required bool isArabic,
    required TextTheme textTheme,
    required ResourceBundle balances,
  }) {
    if (widget.onPromoteUnits == null) {
      return const <Widget>[];
    }
    final List<({PlayerUnitStack stack, List<int> targets})> promotable =
        <({PlayerUnitStack stack, List<int> targets})>[];
    for (final PlayerUnitStack stack in widget.combatState.units) {
      if (stack.readyCount <= 0 || stack.tier >= 10) {
        continue;
      }
      final int barracksLevel =
          widget.barracksLevels[stack.unitType.barracksBuildingKey] ?? 0;
      final List<int> targets = <int>[
        for (int t = stack.tier + 1; t <= 10; t++)
          if (barracksLevel >=
              CombatCatalog.statsFor(stack.unitType, t).requiredBarracksLevel)
            t,
      ];
      if (targets.isNotEmpty) {
        promotable.add((stack: stack, targets: targets));
      }
    }
    if (promotable.isEmpty) {
      return const <Widget>[];
    }

    return <Widget>[
      const SizedBox(height: AppSpacing.md),
      KomPanelCard(
        key: const Key('troop_promotion_card'),
        startAccentColor: AppColors.goldBright,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.arrowBigUpDash,
                  size: 18,
                  color: AppColors.goldBright,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'ترقية مستوى القوات الجاهزة'
                        : 'Promote Ready Troops',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...promotable.map((({PlayerUnitStack stack, List<int> targets}) entry) {
              final PlayerUnitStack s = entry.stack;
              return Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
                child: Row(
                  children: <Widget>[
                    UnitTierAvatar(
                      unitType: s.unitType,
                      tier: s.tier,
                      size: 38,
                      showTierBadge: true,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${s.unitType.label(isArabic: isArabic)} T${s.tier}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelLarge,
                          ),
                          Text(
                            isArabic
                                ? 'جاهز: ${NumberFormatter.full(s.readyCount)} · متاح حتى T${entry.targets.last}'
                                : 'Ready: ${NumberFormatter.full(s.readyCount)} · Up to T${entry.targets.last}',
                            style: AppTypography.tabular(textTheme.bodySmall!),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    OutlinedButton.icon(
                      key: Key('promote_unit_${s.unitType.key}_t${s.tier}'),
                      onPressed: widget.combatState.isMutating
                          ? null
                          : () => _showPromoteUnitsDialog(
                                context,
                                stack: s,
                                unlockedTargets: entry.targets,
                                isArabic: isArabic,
                                balances: balances,
                              ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.goldPrimary),
                      ),
                      icon: const Icon(
                        LucideIcons.arrowBigUpDash,
                        size: 14,
                        color: AppColors.goldBright,
                      ),
                      label: Text(
                        isArabic ? 'ترقية' : 'Promote',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    ];
  }

  Future<void> _showPromoteUnitsDialog(
    BuildContext context, {
    required PlayerUnitStack stack,
    required List<int> unlockedTargets,
    required bool isArabic,
    required ResourceBundle balances,
  }) async {
    int selectedTarget = unlockedTargets.last;
    final int maxQty = stack.readyCount.clamp(1, 500);
    final TextEditingController qtyCtrl =
        TextEditingController(text: maxQty.toString());

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dlgCtx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDlgState) {
            final int qty =
                (int.tryParse(qtyCtrl.text.trim()) ?? 0).clamp(0, maxQty);
            final UnitTierStats fromStats =
                CombatCatalog.statsFor(stack.unitType, stack.tier);
            final UnitTierStats toStats =
                CombatCatalog.statsFor(stack.unitType, selectedTarget);
            final ResourceBundle diffCost = ResourceBundle(
              cash: (toStats.trainCashCost - fromStats.trainCashCost)
                  .clamp(0, 999999999),
              food: (toStats.trainFoodCost - fromStats.trainFoodCost)
                  .clamp(0, 999999999),
              iron: (toStats.trainIronCost - fromStats.trainIronCost)
                  .clamp(0, 999999999),
              oil: (toStats.trainOilCost - fromStats.trainOilCost)
                  .clamp(0, 999999999),
            ).scaledBy(qty);
            final int diffSecs = ((toStats.trainSeconds - fromStats.trainSeconds)
                        .clamp(1, 3600) *
                    qty)
                .clamp(5, 86400);
            final bool canAfford = qty >= 1 && balances.canAfford(diffCost);

            return AlertDialog(
              backgroundColor: AppColors.hudPanelElevated,
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadii.cardLargeRadius,
                side: BorderSide(color: AppColors.goldPrimary, width: 1.3),
              ),
              title: Text(
                isArabic
                    ? 'ترقية ${stack.unitType.label(isArabic: true)} T${stack.tier}'
                    : 'Promote ${stack.unitType.label(isArabic: false)} T${stack.tier}',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      isArabic ? 'المستوى المستهدف:' : 'Target Tier:',
                      style: Theme.of(ctx).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: unlockedTargets.map((int t) {
                        return ChoiceChip(
                          key: Key('promote_target_t$t'),
                          label: Text('T$t'),
                          selected: selectedTarget == t,
                          onSelected: (bool _) =>
                              setDlgState(() => selectedTarget = t),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            key: const Key('promote_qty_field'),
                            controller: qtyCtrl,
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.ltr,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (String _) => setDlgState(() {}),
                            decoration: InputDecoration(
                              labelText: isArabic
                                  ? 'الكمية (1-$maxQty)'
                                  : 'Qty (1-$maxQty)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        KomSecondaryButton(
                          label: 'MAX',
                          onPressed: () {
                            qtyCtrl.text = maxQty.toString();
                            setDlgState(() {});
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ResourceCostStrip(
                      cost: diffCost,
                      balance: balances,
                      isArabic: isArabic,
                      compact: true,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isArabic
                          ? 'الوقت التقديري (فرق الترقية): ${formatCountdown(Duration(seconds: diffSecs), isArabic: true)}'
                          : 'Est. Upgrade Time: ${formatCountdown(Duration(seconds: diffSecs), isArabic: false)}',
                      style: AppTypography.tabular(
                        Theme.of(ctx).textTheme.bodySmall!,
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dlgCtx).pop(false),
                  child: Text(isArabic ? 'إلغاء' : 'Cancel'),
                ),
                KomPrimaryButton(
                  key: const Key('confirm_promote_units_button'),
                  label: isArabic ? 'بدء الترقية' : 'Start Promotion',
                  onPressed: canAfford
                      ? () => Navigator.of(dlgCtx).pop(true)
                      : null,
                ),
              ],
            );
          },
        );
      },
    );

    final int finalQty =
        (int.tryParse(qtyCtrl.text.trim()) ?? 0).clamp(0, maxQty);
    qtyCtrl.dispose();
    if (confirmed == true && finalQty >= 1 && mounted) {
      await widget.onPromoteUnits!(
        stack.unitType,
        stack.tier,
        selectedTarget,
        finalQty,
      );
    }
  }
}

class _MetricPair extends StatelessWidget {
  const _MetricPair({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(
          value,
          style: AppTypography.counterSmall.copyWith(color: color),
        ),
      ],
    );
  }
}
