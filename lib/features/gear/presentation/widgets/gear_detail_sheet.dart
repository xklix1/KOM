import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class GearDetailSheet extends ConsumerStatefulWidget {
  const GearDetailSheet({
    required this.slot,
    super.key,
  });

  final GearSlot slot;

  static Future<void> show(
    BuildContext context, {
    required GearSlot slot,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => GearDetailSheet(slot: slot),
    );
  }

  @override
  ConsumerState<GearDetailSheet> createState() => _GearDetailSheetState();
}

class _GearDetailSheetState extends ConsumerState<GearDetailSheet> {
  late GearSlot _activeSlot;
  CrystalColor? _pickerColor;
  bool _pickerShowAll = false;

  @override
  void initState() {
    super.initState();
    _activeSlot = widget.slot;
  }

  @override
  Widget build(BuildContext context) {
    final GearState gearState = ref.watch(gearControllerProvider);
    final GearSlotDefinition def = GearCatalog.bySlot(_activeSlot);
    final ExecutiveGearItem item = gearState.itemBySlot(_activeSlot) ??
        ExecutiveGearItem.fromDefinition(
          userId: gearState.profile?.id ?? '',
          def: def,
        );

    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color rarityColor = GearCatalog.rarityColor(item.rarity);
    final int nextLevel = item.nextLevel;
    final int upgradeCost = item.effectiveUpgradeCost;
    final int playerCash = gearState.profile?.cash ?? 0;
    final bool hasEnoughCash = playerCash >= upgradeCost;
    final bool isMutatingThis =
        gearState.isMutating && gearState.mutatingSlot == _activeSlot;

    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.84,
        minChildSize: 0.55,
        maxChildSize: 0.94,
        builder: (BuildContext _, ScrollController scrollController) {
          return Column(
            children: <Widget>[
              const SizedBox(height: 8),
              Container(
                width: 44,
                height: 4,
                decoration: const BoxDecoration(
                  color: AppColors.borderGoldDark,
                  borderRadius: AppRadii.pillRadius,
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 8),
                child: Row(
                  children: <Widget>[
                    if (_pickerColor != null)
                      IconButton(
                        tooltip: isArabic ? 'رجوع' : 'Back',
                        onPressed: () => setState(() => _pickerColor = null),
                        icon: const Icon(
                          LucideIcons.arrowRight,
                          color: AppColors.goldBright,
                        ),
                      )
                    else
                      const Icon(
                        LucideIcons.shield,
                        size: 20,
                        color: AppColors.goldBright,
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _pickerColor != null
                            ? (isArabic ? 'استبدال الكريستال' : 'Swap Crystal')
                            : (isArabic ? 'تغيير المعدات' : 'Executive Gear'),
                        style: textTheme.titleLarge?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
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
              const Divider(height: 1, color: AppColors.borderGoldDark),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: AppSpacing.pagePadding,
                  child: _pickerColor != null
                      ? _buildCrystalPickerView(
                          context,
                          gearState: gearState,
                          isArabic: isArabic,
                          textTheme: textTheme,
                        )
                      : _buildGearInspectionView(
                          context,
                          gearState: gearState,
                          def: def,
                          item: item,
                          isArabic: isArabic,
                          textTheme: textTheme,
                          rarityColor: rarityColor,
                          nextLevel: nextLevel,
                          upgradeCost: upgradeCost,
                          hasEnoughCash: hasEnoughCash,
                          isMutatingThis: isMutatingThis,
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildGearInspectionView(
    BuildContext context, {
    required GearState gearState,
    required GearSlotDefinition def,
    required ExecutiveGearItem item,
    required bool isArabic,
    required TextTheme textTheme,
    required Color rarityColor,
    required int nextLevel,
    required int upgradeCost,
    required bool hasEnoughCash,
    required bool isMutatingThis,
  }) {
    final List<({String label, String current, String? next})> statRows =
        <({String label, String current, String? next})>[
      if (item.buildSpeedBonusBps > 0 || def.baseSpeedBps > 0)
        (
          label: isArabic ? 'تسريع البناء' : 'Build Speed',
          current:
              '+${GearBonusSummary.formatPercentFromBps(item.buildSpeedBonusBps)}',
          next: item.isMaxLevel
              ? null
              : '+${GearBonusSummary.formatPercentFromBps(def.speedBpsAt(nextLevel))}',
        ),
      if (item.profitBonusBps > 0 || def.baseProfitBps > 0)
        (
          label: isArabic ? 'نمو الأرباح' : 'Profit Boost',
          current:
              '+${GearBonusSummary.formatPercentFromBps(item.profitBonusBps)}',
          next: item.isMaxLevel
              ? null
              : '+${GearBonusSummary.formatPercentFromBps(def.profitBpsAt(nextLevel))}',
        ),
      if (item.attackBonusBps > 0 || def.baseAttackBps > 0)
        (
          label: isArabic ? 'قوة الهجوم' : 'Attack Power',
          current:
              '+${GearBonusSummary.formatPercentFromBps(item.attackBonusBps)}',
          next: item.isMaxLevel
              ? null
              : '+${GearBonusSummary.formatPercentFromBps(def.attackBpsAt(nextLevel))}',
        ),
      if (item.defenseBonusBps > 0 || def.baseDefenseBps > 0)
        (
          label: isArabic ? 'صلابة الدفاع' : 'Defense Armor',
          current:
              '+${GearBonusSummary.formatPercentFromBps(item.defenseBonusBps)}',
          next: item.isMaxLevel
              ? null
              : '+${GearBonusSummary.formatPercentFromBps(def.defenseBpsAt(nextLevel))}',
        ),
      if (item.vitalityBonusBps > 0 || def.baseVitalityBps > 0)
        (
          label: isArabic ? 'الحيوية والقدرة' : 'Combat Vitality',
          current:
              '+${GearBonusSummary.formatPercentFromBps(item.vitalityBonusBps)}',
          next: item.isMaxLevel
              ? null
              : '+${GearBonusSummary.formatPercentFromBps(def.vitalityBpsAt(nextLevel))}',
        ),
      if (item.speedBonusBps > 0 || def.baseCombatSpeedBps > 0)
        (
          label: isArabic ? 'سرعة القتال' : 'Combat Speed',
          current:
              '+${GearBonusSummary.formatPercentFromBps(item.speedBonusBps)}',
          next: item.isMaxLevel
              ? null
              : '+${GearBonusSummary.formatPercentFromBps(def.combatSpeedBpsAt(nextLevel))}',
        ),
      if (item.evasionBonusBps > 0 || def.baseEvasionBps > 0)
        (
          label: isArabic ? 'التفادي القتالي' : 'Combat Evasion',
          current:
              '+${GearBonusSummary.formatPercentFromBps(item.evasionBonusBps)}',
          next: item.isMaxLevel
              ? null
              : '+${GearBonusSummary.formatPercentFromBps(def.evasionBpsAt(nextLevel))}',
        ),
      (
        label: isArabic ? 'القوة المضافة' : 'Power Bonus',
        current: '+${NumberFormatter.full(item.powerBonus)}',
        next: item.isMaxLevel
            ? null
            : '+${NumberFormatter.full(def.powerAt(nextLevel))}',
      ),
    ];

    final List<GearSlot> sameCategorySlots = <GearSlot>[
      for (int i = 0; i < GearSlot.values.length; i++)
        if (i % 8 == _activeSlot.index % 8) GearSlot.values[i],
    ];
    final BagState bagState = ref.watch(bagControllerProvider);
    final int reqMatQty = ((item.level + 1) ~/ 2).clamp(1, 20);
    final bool isWarSlot = def.loadout == GearLoadout.war;
    final String mat1Key = isWarSlot ? 'gear_mat_titanium' : 'gear_mat_blueprint';
    final String mat2Key = isWarSlot ? 'gear_mat_power_core' : 'gear_mat_titanium';
    final String mat1Name = isWarSlot
        ? (isArabic ? 'سبائك التيتانيوم' : 'Titanium Alloy')
        : (isArabic ? 'مخططات تكتيكية' : 'Tactical Blueprint');
    final String mat2Name = isWarSlot
        ? (isArabic ? 'نواة طاقة عسكرية' : 'Power Core')
        : (isArabic ? 'سبائك التيتانيوم' : 'Titanium Alloy');
    final int mat1Owned = bagState.quantityOf(mat1Key);
    final int mat2Owned = bagState.quantityOf(mat2Key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Top Horizontal Slot-Filtered Gear Picker (shows ONLY pieces for this body slot)
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: sameCategorySlots.length,
            separatorBuilder: (BuildContext _, int _) =>
                const SizedBox(width: 8),
            itemBuilder: (BuildContext _, int index) {
              final GearSlot s = sameCategorySlots[index];
              final GearSlotDefinition sDef = GearCatalog.bySlot(s);
              final ExecutiveGearItem sItem = gearState.itemBySlot(s) ??
                  ExecutiveGearItem.fromDefinition(
                    userId: gearState.profile?.id ?? '',
                    def: sDef,
                  );
              final bool selected = s == _activeSlot;
              final Color sRarity = GearCatalog.rarityColor(sItem.rarity);
              return InkWell(
                onTap: () => setState(() {
                  _activeSlot = s;
                  _pickerColor = null;
                }),
                borderRadius: AppRadii.chipRadius,
                child: SizedBox(
                  width: 68,
                  child: Column(
                    children: <Widget>[
                      Container(
                        width: 64,
                        height: 64,
                        padding: const EdgeInsetsDirectional.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.bgNightSky,
                          borderRadius: AppRadii.chipRadius,
                          border: Border.all(
                            color: selected ? AppColors.goldBright : sRarity,
                            width: selected ? 2.0 : 1.1,
                          ),
                          boxShadow: selected
                              ? <BoxShadow>[
                                  BoxShadow(
                                    color: AppColors.goldBright
                                        .withValues(alpha: 0.25),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                        child: Stack(
                          children: <Widget>[
                            Center(
                              child: sDef.assetPath != null
                                  ? Image.asset(
                                      sDef.assetPath!,
                                      fit: BoxFit.contain,
                                      errorBuilder: (
                                        BuildContext _,
                                        Object _,
                                        StackTrace? _,
                                      ) =>
                                          Icon(sDef.icon, color: sRarity),
                                    )
                                  : Icon(sDef.icon, color: sRarity),
                            ),
                            PositionedDirectional(
                              top: 0,
                              end: 0,
                              child: Container(
                                padding:
                                    const EdgeInsetsDirectional.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '${sItem.level}',
                                  style: textTheme.labelSmall?.copyWith(
                                    fontSize: 9,
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      // 4 mini crystal preview squares
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: CrystalColor.values.map((CrystalColor c) {
                          final int lvl = sItem.socketLevelOf(c);
                          return Container(
                            width: 11,
                            height: 11,
                            margin: const EdgeInsetsDirectional.symmetric(
                              horizontal: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: lvl > 0
                                  ? c.color.withValues(alpha: 0.85)
                                  : AppColors.bgCityGround,
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(
                                color: lvl > 0
                                    ? c.color
                                    : AppColors.borderGoldDark
                                        .withValues(alpha: 0.4),
                                width: 0.8,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Central Conquerors Inspection Card
        Container(
          padding: const EdgeInsetsDirectional.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFF1D1A14),
                Color(0xFF12100C),
              ],
            ),
            borderRadius: AppRadii.cardRadius,
            border: Border.all(color: AppColors.borderGoldDark, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Title, Rarity/Level & Power
              Text(
                isArabic ? def.nameAr : def.nameEn,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  color: rarityColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isArabic
                    ? '${GearCatalog.rarityLabel(item.rarity, isArabic: true)} — المستوى ${item.level} / ${GearCatalog.maxGearLevel}'
                    : '${GearCatalog.rarityLabel(item.rarity, isArabic: false)} — Lv.${item.level} / ${GearCatalog.maxGearLevel}',
                textAlign: TextAlign.center,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isArabic
                    ? 'قوة القتال: +${NumberFormatter.full(item.powerBonus)}'
                    : 'Combat Power: +${NumberFormatter.full(item.powerBonus)}',
                textAlign: TextAlign.center,
                style: AppTypography.tabular(
                  textTheme.titleSmall!.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 4 Large Crystal Socket Squares (+ to open picker, red - to remove)
              Row(
                key: const Key('gear_crystal_slots_overview'),
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: CrystalColor.values.map((CrystalColor c) {
                  final int lvl = item.socketLevelOf(c);
                  final String? asset =
                      CrystalCatalog.assetPath(c, lvl > 0 ? lvl : 1);
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 4,
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: <Widget>[
                          InkWell(
                            key: Key('gear_socket_${c.key}'),
                            onTap: gearState.isMutating
                                ? null
                                : () => setState(() {
                                      _pickerColor = c;
                                      _pickerShowAll = false;
                                    }),
                            borderRadius: AppRadii.chipRadius,
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.bgNightSky,
                                  borderRadius: AppRadii.chipRadius,
                                  border: Border.all(
                                    color: lvl > 0
                                        ? c.color
                                        : AppColors.borderGoldDark
                                            .withValues(alpha: 0.65),
                                    width: lvl > 0 ? 1.5 : 1.0,
                                  ),
                                  boxShadow: lvl > 0
                                      ? <BoxShadow>[
                                          BoxShadow(
                                            color: c.color
                                                .withValues(alpha: 0.25),
                                            blurRadius: 10,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: lvl > 0
                                    ? Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: <Widget>[
                                          if (asset != null)
                                            Image.asset(
                                              asset,
                                              width: 34,
                                              height: 34,
                                              fit: BoxFit.contain,
                                              errorBuilder: (
                                                BuildContext _,
                                                Object _,
                                                StackTrace? _,
                                              ) =>
                                                  Icon(
                                                c.icon,
                                                size: 28,
                                                color: c.color,
                                              ),
                                            )
                                          else
                                            Icon(
                                              c.icon,
                                              size: 28,
                                              color: c.color,
                                            ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Lv.$lvl',
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              fontSize: 10,
                                              color: c.color,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      )
                                    : Center(
                                        child: Icon(
                                          LucideIcons.plus,
                                          size: 24,
                                          color: c.color.withValues(alpha: 0.85),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          if (lvl > 0)
                            PositionedDirectional(
                              bottom: -4,
                              end: -2,
                              child: InkWell(
                                key: Key('unsocket_crystal_${c.key}'),
                                onTap: gearState.isMutating
                                    ? null
                                    : () => ref
                                        .read(gearControllerProvider.notifier)
                                        .unsocketCrystal(
                                          slot: _activeSlot,
                                          color: c,
                                        ),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: AppColors.statusDanger,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.black,
                                      width: 1.2,
                                    ),
                                  ),
                                  child: const Icon(
                                    LucideIcons.minus,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Clean Military / Linked Stat Table
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 6),
                child: Text(
                  isArabic ? 'التعزيز العسكري والتأثيرات' : 'Stat Bonuses',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (int i = 0; i < statRows.length; i++)
                Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: i.isEven
                        ? Colors.white.withValues(alpha: 0.03)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          statRows[i].label,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        statRows[i].current,
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: AppColors.statusSuccess,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (statRows[i].next != null) ...<Widget>[
                        const SizedBox(width: 6),
                        Text(
                          '→ ${statRows[i].next}',
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: AppColors.goldBright,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              if (!item.isMaxLevel) ...<Widget>[
                const Divider(height: 18, color: AppColors.borderGoldDark),
                Row(
                  children: <Widget>[
                    Icon(
                      LucideIcons.coins,
                      size: 15,
                      color: hasEnoughCash
                          ? AppColors.goldBright
                          : AppColors.statusDanger,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isArabic ? 'تكلفة التطوير (كاش)' : 'Upgrade Cost',
                        style: textTheme.labelMedium,
                      ),
                    ),
                    Text(
                      NumberFormatter.full(upgradeCost),
                      style: AppTypography.tabular(
                        textTheme.labelLarge!.copyWith(
                          color: hasEnoughCash
                              ? AppColors.goldBright
                              : AppColors.statusDanger,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              if (gearState.errorMessage != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  gearState.errorMessage!,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusDanger,
                  ),
                ),
              ],

              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomPrimaryButton(
                      key: const Key('upgrade_gear_button'),
                      label: item.isMaxLevel
                          ? (isArabic ? 'الحد الأقصى' : 'Max Level')
                          : (isMutatingThis
                              ? (isArabic ? 'جارٍ...' : 'Upgrading...')
                              : (isArabic
                                  ? 'تطور Lv.$nextLevel'
                                  : 'Upgrade Lv.$nextLevel')),
                      icon: item.isMaxLevel ? null : LucideIcons.arrowUpRight,
                      isExpanded: true,
                      onPressed: (!item.isMaxLevel &&
                              hasEnoughCash &&
                              !gearState.isMutating)
                          ? () => ref
                              .read(gearControllerProvider.notifier)
                              .upgradeGear(_activeSlot)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KomSecondaryButton(
                      key: const Key('toggle_equip_gear_button'),
                      label: item.isEquipped
                          ? (isArabic ? 'تنزيل' : 'Unequip')
                          : (isArabic ? 'تجهيز' : 'Equip'),
                      icon: item.isEquipped
                          ? LucideIcons.x
                          : LucideIcons.circleCheck,
                      isExpanded: true,
                      onPressed: gearState.isMutating
                          ? null
                          : () => ref
                              .read(gearControllerProvider.notifier)
                              .toggleEquipped(_activeSlot, !item.isEquipped),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Required Rebel Camp Crafting Materials Strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1611),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.borderGoldDark.withValues(alpha: 0.7),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'مواد التطوير المطلوبة (من حشود المتمردين):'
                          : 'Required Upgrade Materials (Rebel Rallies):',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _MaterialProgressChip(
                            name: mat1Name,
                            itemKey: mat1Key,
                            owned: mat1Owned,
                            requiredQty: reqMatQty,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MaterialProgressChip(
                            name: mat2Name,
                            itemKey: mat2Key,
                            owned: mat2Owned,
                            requiredQty: reqMatQty,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCrystalPickerView(
    BuildContext context, {
    required GearState gearState,
    required bool isArabic,
    required TextTheme textTheme,
  }) {
    final CrystalColor activeColor = _pickerColor ?? CrystalColor.red;
    final List<({CrystalColor color, int level, int qty})> crystals =
        <({CrystalColor color, int level, int qty})>[];

    final List<CrystalColor> colorsToScan =
        _pickerShowAll ? CrystalColor.values : <CrystalColor>[activeColor];
    for (final CrystalColor c in colorsToScan) {
      for (int lvl = CrystalCatalog.maxLevel; lvl >= 1; lvl--) {
        final int qty = gearState.crystalCount(c, lvl);
        if (qty > 0) {
          crystals.add((color: c, level: lvl, qty: qty));
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Top Color Filter Bar (matching Screenshot 2)
        Row(
          children: <Widget>[
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _pickerShowAll = true),
                borderRadius: AppRadii.chipRadius,
                child: Container(
                  padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: _pickerShowAll
                        ? AppColors.goldPrimary.withValues(alpha: 0.22)
                        : AppColors.hudPanelDark,
                    borderRadius: AppRadii.chipRadius,
                    border: Border.all(
                      color: _pickerShowAll
                          ? AppColors.goldBright
                          : AppColors.borderGoldDark.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        LucideIcons.sparkles,
                        size: 18,
                        color: AppColors.goldBright,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isArabic ? 'الكل' : 'All',
                        style: textTheme.labelSmall?.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            for (final CrystalColor c in CrystalColor.values) ...<Widget>[
              Expanded(
                child: InkWell(
                  onTap: () => setState(() {
                    _pickerShowAll = false;
                    _pickerColor = c;
                  }),
                  borderRadius: AppRadii.chipRadius,
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: (!_pickerShowAll && activeColor == c)
                          ? c.color.withValues(alpha: 0.22)
                          : AppColors.hudPanelDark,
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: (!_pickerShowAll && activeColor == c)
                            ? c.color
                            : AppColors.borderGoldDark.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Builder(
                          builder: (BuildContext _) {
                            final String? p = CrystalCatalog.assetPath(c, 3);
                            if (p == null) {
                              return Icon(c.icon, size: 18, color: c.color);
                            }
                            return Image.asset(
                              p,
                              width: 20,
                              height: 20,
                              fit: BoxFit.contain,
                              errorBuilder: (
                                BuildContext _,
                                Object _,
                                StackTrace? _,
                              ) =>
                                  Icon(c.icon, size: 18, color: c.color),
                            );
                          },
                        ),
                        const SizedBox(height: 2),
                        Text(
                          c.label(isArabic: isArabic),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (c != CrystalColor.values.last) const SizedBox(width: 4),
            ],
          ],
        ),
        const SizedBox(height: 12),

        if (crystals.isEmpty)
          Container(
            padding: const EdgeInsetsDirectional.all(24),
            decoration: BoxDecoration(
              color: AppColors.bgNightSky,
              borderRadius: AppRadii.cardRadius,
              border: Border.all(color: AppColors.borderGoldDark),
            ),
            child: Column(
              children: <Widget>[
                Icon(
                  LucideIcons.gem,
                  size: 36,
                  color: activeColor.color.withValues(alpha: 0.55),
                ),
                const SizedBox(height: 8),
                Text(
                  isArabic
                      ? 'لا توجد كريستالات متاحة في هذا التصنيف حالياً.'
                      : 'No crystals available in this category.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.86,
            ),
            itemCount: crystals.length,
            itemBuilder: (BuildContext _, int index) {
              final ({CrystalColor color, int level, int qty}) entry =
                  crystals[index];
              final String? img =
                  CrystalCatalog.assetPath(entry.color, entry.level);
              return InkWell(
                key: Key(
                  'socket_crystal_${entry.color.key}_lv${entry.level}',
                ),
                onTap: gearState.isMutating
                    ? null
                    : () async {
                        final bool ok = await ref
                            .read(gearControllerProvider.notifier)
                            .socketCrystal(
                              slot: _activeSlot,
                              color: entry.color,
                              level: entry.level,
                            );
                        if (ok && mounted) {
                          setState(() => _pickerColor = null);
                        }
                      },
                borderRadius: AppRadii.chipRadius,
                child: Container(
                  padding: const EdgeInsetsDirectional.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.bgNightSky,
                    borderRadius: AppRadii.chipRadius,
                    border: Border.all(
                      color: entry.color.color.withValues(alpha: 0.85),
                      width: 1.4,
                    ),
                  ),
                  child: Stack(
                    children: <Widget>[
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          if (img != null)
                            Image.asset(
                              img,
                              width: 40,
                              height: 40,
                              fit: BoxFit.contain,
                              errorBuilder: (
                                BuildContext _,
                                Object _,
                                StackTrace? _,
                              ) =>
                                  Icon(
                                entry.color.icon,
                                size: 32,
                                color: entry.color.color,
                              ),
                            )
                          else
                            Icon(
                              entry.color.icon,
                              size: 32,
                              color: entry.color.color,
                            ),
                          const SizedBox(height: 4),
                          Text(
                            'Lv.${entry.level}',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: entry.color.color,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            CrystalCatalog.formatPct(entry.color, entry.level),
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 9,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      PositionedDirectional(
                        bottom: 0,
                        end: 0,
                        child: Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${entry.qty}',
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                fontSize: 10,
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _MaterialProgressChip extends StatelessWidget {
  const _MaterialProgressChip({
    required this.name,
    required this.itemKey,
    required this.owned,
    required this.requiredQty,
  });

  final String name;
  final String itemKey;
  final int owned;
  final int requiredQty;

  @override
  Widget build(BuildContext context) {
    final bool ok = owned >= requiredQty;
    final double ratio = (owned / requiredQty).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF241E16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ok
              ? AppColors.statusSuccess.withValues(alpha: 0.65)
              : AppColors.statusWarning.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              SizedBox(
                width: 22,
                height: 22,
                child: Image.asset(
                  'assets/images/bag/$itemKey.png',
                  fit: BoxFit.contain,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const Icon(
                    LucideIcons.wrench,
                    size: 14,
                    color: AppColors.goldBright,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFFF1E4CA),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 5,
              backgroundColor: Colors.white10,
              valueColor: AlwaysStoppedAnimation<Color>(
                ok ? AppColors.statusSuccess : AppColors.goldBright,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$owned / $requiredQty',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: ok ? AppColors.statusSuccess : AppColors.statusWarning,
            ),
          ),
        ],
      ),
    );
  }
}
