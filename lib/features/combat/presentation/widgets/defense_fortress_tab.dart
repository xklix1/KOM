import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/constants/game_assets.dart';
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
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class DefenseFortressTab extends StatefulWidget {
  const DefenseFortressTab({
    required this.combatState,
    required this.hqLevel,
    required this.cashBalance,
    required this.bullionBalance,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onActivateShield,
    required this.onUpgradeStructure,
    required this.onBuildTraps,
    required this.onVaultTransfer,
    required this.onUpdateShelter,
    this.onActivateCityBuff,
    this.foodBalance = 0,
    this.ironBalance = 0,
    this.oilBalance = 0,
    super.key,
  });

  final CombatState combatState;
  final int hqLevel;
  final int cashBalance;
  final int foodBalance;
  final int ironBalance;
  final int oilBalance;
  final int bullionBalance;
  final DateTime serverNowUtc;
  final bool isArabic;
  final Future<bool> Function(int hours) onActivateShield;
  final Future<bool> Function(String buffKey)? onActivateCityBuff;
  final Future<bool> Function(DefenseStructureType structure) onUpgradeStructure;
  final Future<bool> Function(TrapType trapType, int quantity) onBuildTraps;
  final Future<bool> Function(bool isDeposit, int amount) onVaultTransfer;
  final Future<bool> Function(UnitType unitType, int tier, int shelteredCount)
      onUpdateShelter;

  @override
  State<DefenseFortressTab> createState() => _DefenseFortressTabState();
}

class _DefenseFortressTabState extends State<DefenseFortressTab> {
  TrapType _selectedTrap = TrapType.antiArmorTrap;
  final TextEditingController _trapQtyController =
      TextEditingController(text: '10');
  final TextEditingController _vaultAmountController =
      TextEditingController(text: '5000');

  @override
  void dispose() {
    _trapQtyController.dispose();
    _vaultAmountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final CityDefenseState defense = widget.combatState.defense ??
        CityDefenseState(userId: widget.combatState.profile?.id ?? '');
    final Duration shieldRem = defense.shieldRemainingAt(widget.serverNowUtc);
    final bool shieldActive = shieldRem > Duration.zero;
    final int trapQty =
        (int.tryParse(_trapQtyController.text.trim()) ?? 0).clamp(0, 500);
    final ResourceBundle balances = ResourceBundle(
      cash: widget.cashBalance,
      food: widget.foodBalance,
      iron: widget.ironBalance,
      oil: widget.oilBalance,
    );
    final ResourceBundle trapCostBundle =
        TrapType.unitCostBundle.scaledBy(trapQty);
    final int trapCost = trapCostBundle.cash;
    final int vaultInput =
        (int.tryParse(_vaultAmountController.text.trim()) ?? 0).clamp(0, 999999999);
    final List<PlayerUnitStack> shelterableStacks = widget.combatState.units
        .where((PlayerUnitStack s) => (s.readyCount + s.shelteredCount) > 0)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          elevated: true,
          startAccentColor:
              shieldActive ? AppColors.statusInfo : AppColors.goldPrimary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _DefenseSpriteBadge(
                    assetPath: GameAssets.defensePeaceShield,
                    fallbackIcon: LucideIcons.shieldCheck,
                    fallbackColor: shieldActive
                        ? AppColors.statusInfo
                        : AppColors.goldBright,
                    size: 28,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic ? 'درع الحماية الميداني' : 'Peace Shield',
                      style: textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    shieldActive
                        ? formatCountdown(shieldRem, isArabic: isArabic)
                        : (isArabic ? 'غير مفعل' : 'Inactive'),
                    style: AppTypography.tabular(
                      textTheme.labelLarge!.copyWith(
                        color: shieldActive
                            ? AppColors.statusInfo
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'يمنع الهجمات والتجسس ضد مقرك (يُلغى تلقائياً إذا شننت هجوماً أو تجسساً).'
                    : 'Blocks incoming attacks and spying (dropped immediately if you spy/attack).',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: CombatCatalog.peaceShieldOptions
                    .map((PeaceShieldOption opt) {
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 3,
                      ),
                      child: KomSecondaryButton(
                        key: Key('shield_option_${opt.hours}'),
                        label: '${opt.hours}h (${opt.bullionCost})',
                        onPressed: widget.combatState.isMutating ||
                                widget.bullionBalance < opt.bullionCost
                            ? null
                            : () async {
                                final bool ok =
                                    await showBullionSpeedupConfirmDialog(
                                  context,
                                  isArabic: isArabic,
                                  dialogTitle: isArabic
                                      ? 'تأكيد تفعيل الدرع'
                                      : 'Confirm Peace Shield',
                                  actionTitle: isArabic
                                      ? 'تفعيل درع الحماية الميداني لمدة ${opt.hours} ساعة.'
                                      : 'Activate ${opt.hours}h Peace Shield.',
                                  bullionCost: opt.bullionCost,
                                  bullionBalance: widget.bullionBalance,
                                );
                                if (ok && mounted) {
                                  await widget.onActivateShield(opt.hours);
                                }
                              },
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _buildCityBuffsCard(context, isArabic: isArabic, textTheme: textTheme),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic ? 'منشآت الدفاع والحماية' : 'Defense & Support Structures',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              ...DefenseStructureType.values.map((DefenseStructureType st) {
                final int lvl = defense.levelOf(st);
                final int nextCost = st.nextUpgradeCost(lvl);
                final ResourceBundle nextCostBundle =
                    st.nextUpgradeResourceCost(lvl);
                final bool capped = lvl >= widget.hqLevel;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
                  child: Row(
                    children: <Widget>[
                      _DefenseSpriteBadge(
                        assetPath: st.assetPath,
                        fallbackIcon: st.icon,
                        fallbackColor: AppColors.goldBright,
                        size: 26,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${st.label(isArabic: isArabic)} (Lv.$lvl)',
                              style: AppTypography.tabular(textTheme.labelLarge!),
                            ),
                            Text(
                              _structureMeta(st, defense, isArabic),
                              style: AppTypography.tabular(textTheme.bodySmall!),
                            ),
                            if (!capped) ...<Widget>[
                              const SizedBox(height: 4),
                              ResourceCostStrip(
                                cost: nextCostBundle,
                                balance: balances,
                                isArabic: isArabic,
                                compact: true,
                              ),
                            ],
                          ],
                        ),
                      ),
                      KomSecondaryButton(
                        key: Key('upgrade_${st.key}_btn'),
                        label: capped
                            ? (isArabic ? 'حد المقر' : 'HQ Cap')
                            : NumberFormatter.compact(nextCost),
                        onPressed: widget.combatState.isMutating ||
                                capped ||
                                !balances.canAfford(nextCostBundle)
                            ? null
                            : () => widget.onUpgradeStructure(st),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    isArabic ? 'الفخاخ الأمنية الثلاثة' : 'Security Traps (3 Types)',
                    style: textTheme.titleMedium,
                  ),
                  Text(
                    '${defense.totalTraps} / ${defense.trapCapacity}',
                    style: AppTypography.tabular(
                      textTheme.labelLarge!.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: TrapType.values.map((TrapType t) {
                  final bool selected = _selectedTrap == t;
                  return Material(
                    color: selected
                        ? t.accentColor.withValues(alpha: 0.2)
                        : AppColors.bgCityGround,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.chipRadius,
                      side: BorderSide(
                        color: selected
                            ? t.accentColor
                            : AppColors.borderGoldDark.withValues(alpha: 0.6),
                      ),
                    ),
                    child: InkWell(
                      key: Key('trap_select_${t.key}'),
                      borderRadius: AppRadii.chipRadius,
                      onTap: () => setState(() => _selectedTrap = t),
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
                              _DefenseSpriteBadge(
                                assetPath: t.assetPath,
                                fallbackIcon: t.icon,
                                fallbackColor: t.accentColor,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${t.label(isArabic: isArabic)} (${defense.trapCount(t)})',
                                style: AppTypography.tabular(
                                  textTheme.labelMedium!.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'فعّال ضد ${_selectedTrap.effectiveAgainst.label(isArabic: true)}'
                    : 'Counters ${_selectedTrap.effectiveAgainst.label(isArabic: false)}',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              ResourceCostStrip(
                key: const Key('trap_resource_cost_strip'),
                cost: trapCostBundle,
                balance: balances,
                isArabic: isArabic,
                compact: true,
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('trap_quantity_field'),
                      controller: _trapQtyController,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      style: AppTypography.counterSmall,
                      onChanged: (String _) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: isArabic ? 'العدد' : 'Count',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    flex: 2,
                    child: KomPrimaryButton(
                      key: const Key('build_traps_button'),
                      label: isArabic
                          ? 'نشر (${NumberFormatter.compact(trapCost)})'
                          : 'Deploy (${NumberFormatter.compact(trapCost)})',
                      isExpanded: true,
                      onPressed: widget.combatState.isMutating ||
                              trapQty <= 0 ||
                              (defense.totalTraps + trapQty) >
                                  defense.trapCapacity ||
                              !balances.canAfford(trapCostBundle)
                          ? null
                          : () => widget.onBuildTraps(_selectedTrap, trapQty),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          startAccentColor: AppColors.statusSuccess,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    isArabic ? 'الخزنة المحمية من النهب' : 'Protected Vault',
                    style: textTheme.titleMedium,
                  ),
                  Text(
                    '${NumberFormatter.full(defense.vaultCash)} / ${NumberFormatter.full(defense.vaultCapacity)}',
                    style: AppTypography.tabular(
                      textTheme.labelLarge!.copyWith(
                        color: AppColors.statusSuccess,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                key: const Key('vault_amount_field'),
                controller: _vaultAmountController,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: AppTypography.counterSmall,
                onChanged: (String _) => setState(() {}),
                decoration: InputDecoration(
                  labelText: isArabic ? 'مبلغ الإيداع / السحب' : 'Amount',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomPrimaryButton(
                      key: const Key('vault_deposit_button'),
                      label: isArabic ? 'إيداع في الخزنة' : 'Deposit',
                      isExpanded: true,
                      onPressed: widget.combatState.isMutating ||
                              vaultInput <= 0 ||
                              widget.cashBalance < vaultInput ||
                              (defense.vaultCash + vaultInput) >
                                  defense.vaultCapacity
                          ? null
                          : () => widget.onVaultTransfer(true, vaultInput),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: KomSecondaryButton(
                      key: const Key('vault_withdraw_button'),
                      label: isArabic ? 'سحب للرصيد' : 'Withdraw',
                      isExpanded: true,
                      onPressed: widget.combatState.isMutating ||
                              vaultInput <= 0 ||
                              defense.vaultCash < vaultInput
                          ? null
                          : () => widget.onVaultTransfer(false, vaultInput),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    isArabic ? 'المخبأ (تخبئة القوات)' : 'Hideout Shelter',
                    style: textTheme.titleMedium,
                  ),
                  Text(
                    '${widget.combatState.totalShelteredUnits} / ${defense.hideoutCapacity}',
                    style: AppTypography.tabular(
                      textTheme.labelLarge!.copyWith(
                        color: AppColors.neonTechAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              if (shelterableStacks.isEmpty)
                Text(
                  isArabic
                      ? 'درّب قوات أولاً لحمايتها داخل المخبأ.'
                      : 'Train troops first to shelter them here.',
                  style: textTheme.bodySmall,
                )
              else
                ...shelterableStacks.map((PlayerUnitStack s) {
                  final int pool = s.readyCount + s.shelteredCount;
                  final int remainingCap =
                      defense.hideoutCapacity - widget.combatState.totalShelteredUnits;
                  final int addTarget =
                      (s.shelteredCount + 5).clamp(0, pool).clamp(0, s.shelteredCount + remainingCap);
                  final int subTarget = (s.shelteredCount - 5).clamp(0, pool);
                  final UnitTierSpec spec =
                      CombatCatalog.tierSpec(s.unitType, s.tier);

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
                                spec.localizedName(isArabic: isArabic),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelLarge,
                              ),
                              Text(
                                '${s.unitType.label(isArabic: isArabic)} T${s.tier}: ${s.shelteredCount}/$pool',
                                style: AppTypography.tabular(
                                  textTheme.bodySmall!.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: Key('shelter_dec_${s.unitType.key}_${s.tier}'),
                          tooltip: isArabic ? 'إخراج' : 'Release',
                          onPressed: widget.combatState.isMutating ||
                                  s.shelteredCount <= 0
                              ? null
                              : () => widget.onUpdateShelter(
                                    s.unitType,
                                    s.tier,
                                    subTarget,
                                  ),
                          icon: const Icon(LucideIcons.minus, size: 16),
                        ),
                        IconButton(
                          key: Key('shelter_inc_${s.unitType.key}_${s.tier}'),
                          tooltip: isArabic ? 'تخبئة' : 'Shelter',
                          onPressed: widget.combatState.isMutating ||
                                  addTarget <= s.shelteredCount
                              ? null
                              : () => widget.onUpdateShelter(
                                    s.unitType,
                                    s.tier,
                                    addTarget,
                                  ),
                          icon: const Icon(LucideIcons.plus, size: 16),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  String _structureMeta(
    DefenseStructureType st,
    CityDefenseState defense,
    bool isArabic,
  ) {
    switch (st) {
      case DefenseStructureType.securityWall:
        return isArabic
            ? 'صلابة ${NumberFormatter.full(defense.wallHp)} | سعة الفخاخ ${defense.trapCapacity}'
            : 'HP ${NumberFormatter.full(defense.wallHp)} | Trap Cap ${defense.trapCapacity}';
      case DefenseStructureType.emergencyCenter:
        return isArabic
            ? 'سعة المستشفى ${NumberFormatter.full(defense.hospitalCapacity)} جريح'
            : 'Hospital Cap ${NumberFormatter.full(defense.hospitalCapacity)}';
      case DefenseStructureType.vault:
        return isArabic
            ? 'سعة الحماية ${NumberFormatter.full(defense.vaultCapacity)} كاش'
            : 'Vault Cap ${NumberFormatter.full(defense.vaultCapacity)} Cash';
      case DefenseStructureType.hideout:
        return isArabic
            ? 'سعة المخبأ ${NumberFormatter.full(defense.hideoutCapacity)} وحدة'
            : 'Hideout Cap ${NumberFormatter.full(defense.hideoutCapacity)} units';
    }
  }

  Widget _buildCityBuffsCard(
    BuildContext context, {
    required bool isArabic,
    required TextTheme textTheme,
  }) {
    final profile = widget.combatState.profile;
    final Duration antiSpyRem =
        profile?.antiSpyRemainingAt(widget.serverNowUtc) ?? Duration.zero;
    final Duration atkRem =
        profile?.attackBoostRemainingAt(widget.serverNowUtc) ?? Duration.zero;
    final Duration defRem =
        profile?.defenseBoostRemainingAt(widget.serverNowUtc) ?? Duration.zero;
    final int atkPct =
        (profile?.effectiveAttackBoostBpsAt(widget.serverNowUtc) ?? 0) ~/ 100;
    final int defPct =
        (profile?.effectiveDefenseBoostBpsAt(widget.serverNowUtc) ?? 0) ~/ 100;

    return KomPanelCard(
      key: const Key('city_buffs_card'),
      startAccentColor: AppColors.neonTechAccent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.sparkles,
                size: 18,
                color: AppColors.neonTechAccent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic
                      ? 'معزّزات المدينة العامة (مضاد التجسس / هجوم / دفاع)'
                      : 'City-Wide Buffs (Anti-Spy / Attack / Defense)',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              _BuffStatusChip(
                label: antiSpyRem > Duration.zero
                    ? (isArabic
                        ? 'مضاد تجسس: ${formatCountdown(antiSpyRem, isArabic: true)}'
                        : 'Anti-Spy: ${formatCountdown(antiSpyRem, isArabic: false)}')
                    : (isArabic ? 'مضاد تجسس: غير نشط' : 'Anti-Spy: Off'),
                active: antiSpyRem > Duration.zero,
                color: AppColors.statusInfo,
              ),
              _BuffStatusChip(
                label: atkRem > Duration.zero
                    ? (isArabic
                        ? 'هجوم +$atkPct%: ${formatCountdown(atkRem, isArabic: true)}'
                        : 'ATK +$atkPct%: ${formatCountdown(atkRem, isArabic: false)}')
                    : (isArabic ? 'بف الهجوم: غير نشط' : 'ATK Boost: Off'),
                active: atkRem > Duration.zero,
                color: AppColors.statusDanger,
              ),
              _BuffStatusChip(
                label: defRem > Duration.zero
                    ? (isArabic
                        ? 'دفاع +$defPct%: ${formatCountdown(defRem, isArabic: true)}'
                        : 'DEF +$defPct%: ${formatCountdown(defRem, isArabic: false)}')
                    : (isArabic ? 'بف الدفاع: غير نشط' : 'DEF Boost: Off'),
                active: defRem > Duration.zero,
                color: AppColors.statusSuccess,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: CombatCatalog.cityBuffOptions.map((CityBuffOption opt) {
              return OutlinedButton(
                key: Key('city_buff_${opt.buffKey}'),
                onPressed: widget.onActivateCityBuff == null ||
                        widget.combatState.isMutating ||
                        widget.bullionBalance < opt.bullionCost
                    ? null
                    : () async {
                        final bool ok = await showBullionSpeedupConfirmDialog(
                          context,
                          isArabic: isArabic,
                          dialogTitle: isArabic
                              ? 'تفعيل معزّز المدينة'
                              : 'Activate City Buff',
                          actionTitle: isArabic
                              ? 'تفعيل ${opt.titleAr} (أو استخدامه من الحقيبة إن وُجد).'
                              : 'Activate ${opt.titleEn} (uses Bag item first if owned).',
                          bullionCost: opt.bullionCost,
                          bullionBalance: widget.bullionBalance,
                        );
                        if (ok && mounted) {
                          await widget.onActivateCityBuff!(opt.buffKey);
                        }
                      },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  side: BorderSide(
                    color: AppColors.borderGoldDark.withValues(alpha: 0.75),
                  ),
                ),
                child: Text(
                  '${isArabic ? opt.titleAr : opt.titleEn} (${opt.bullionCost})',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _BuffStatusChip extends StatelessWidget {
  const _BuffStatusChip({
    required this.label,
    required this.active,
    required this.color,
  });

  final String label;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.16) : AppColors.bgCityGround,
        borderRadius: AppRadii.pillRadius,
        border: Border.all(
          color: active ? color : AppColors.borderGoldDark.withValues(alpha: 0.45),
        ),
      ),
      child: Text(
        label,
        style: AppTypography.tabular(
          Theme.of(context).textTheme.labelSmall!.copyWith(
                color: active ? color : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _DefenseSpriteBadge extends StatelessWidget {
  const _DefenseSpriteBadge({
    required this.assetPath,
    required this.fallbackIcon,
    required this.fallbackColor,
    required this.size,
  });

  final String assetPath;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (
        BuildContext context,
        Object error,
        StackTrace? stackTrace,
      ) =>
          Icon(
        fallbackIcon,
        size: size * 0.72,
        color: fallbackColor,
      ),
    );
  }
}
