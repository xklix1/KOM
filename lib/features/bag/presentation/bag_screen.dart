import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BagScreen extends ConsumerStatefulWidget {
  const BagScreen({super.key});

  @override
  ConsumerState<BagScreen> createState() => _BagScreenState();
}

class _BagScreenState extends ConsumerState<BagScreen> {
  int _selectedFilterIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      unawaited(
        ref.read(bagControllerProvider.notifier).initializeBag(
              fallbackProfile: profile,
            ),
      );
    });
  }

  List<PlayerBagItem> _filteredItems(BagState bagState) {
    final Map<String, BagItemDefinition> defs = <String, BagItemDefinition>{
      for (final BagItemDefinition d in bagState.catalog) d.itemKey: d,
    };
    return bagState.items.where((PlayerBagItem item) {
      if (item.quantity <= 0) return false;
      final BagItemDefinition def =
          defs[item.itemKey] ?? BagCatalog.byKey(item.itemKey);
      switch (_selectedFilterIndex) {
        case 1:
          return def.category == BagItemCategory.speedup;
        case 2:
          return def.category == BagItemCategory.resource;
        case 3:
          return def.category == BagItemCategory.shield ||
              def.category == BagItemCategory.vip;
        case 4:
          return def.category == BagItemCategory.hero ||
              def.category == BagItemCategory.crystal;
        case 0:
        default:
          return true;
      }
    }).toList();
  }

  Future<void> _openItemSheet(
    PlayerBagItem item,
    BagItemDefinition def,
    bool isArabic,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => _BagItemUseSheet(
        item: item,
        definition: def,
        isArabic: isArabic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BagState bagState = ref.watch(bagControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<PlayerBagItem> visibleItems = _filteredItems(bagState);
    final List<String> tabLabels = <String>[
      isArabic ? 'الكل' : 'All',
      isArabic ? 'المسرعات' : 'Speedups',
      isArabic ? 'الموارد' : 'Resources',
      isArabic ? 'الدروع وVIP' : 'Shield & VIP',
      isArabic ? 'أبطال وكريستال' : 'Hero & Crystal',
    ];

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      appBar: AppBar(
        backgroundColor: AppColors.hudPanelDark,
        title: Text(
          isArabic ? 'الحقيبة والمخزون' : 'Commander Bag',
          style: textTheme.titleLarge?.copyWith(color: AppColors.goldBright),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 50,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 8,
                ),
                itemCount: tabLabels.length,
                separatorBuilder: (BuildContext _, int _) =>
                    const SizedBox(width: 8),
                itemBuilder: (BuildContext context, int index) {
                  final bool selected = _selectedFilterIndex == index;
                  return InkWell(
                    key: Key('bag_filter_tab_$index'),
                    onTap: () => setState(() => _selectedFilterIndex = index),
                    borderRadius: AppRadii.pillRadius,
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.goldBright
                            : AppColors.hudPanelDark,
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: selected
                              ? AppColors.goldBright
                              : AppColors.borderGoldDark,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          tabLabels[index],
                          style: textTheme.labelMedium?.copyWith(
                            color: selected
                                ? AppColors.bgNightSky
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (bagState.feedbackMessage != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  8,
                ),
                child: KomPanelCard(
                  borderColor: AppColors.statusSuccess,
                  startAccentColor: AppColors.statusSuccess,
                  padding: AppSpacing.compactPadding,
                  child: Text(
                    bagState.feedbackMessage!,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.statusSuccess,
                    ),
                  ),
                ),
              ),
            if (bagState.errorMessage != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  8,
                ),
                child: KomPanelCard(
                  borderColor: AppColors.statusDanger,
                  startAccentColor: AppColors.statusDanger,
                  padding: AppSpacing.compactPadding,
                  child: Text(
                    bagState.errorMessage!,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.statusDanger,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: visibleItems.isEmpty
                  ? Center(
                      child: KomPanelCard(
                        padding: AppSpacing.pagePadding,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              LucideIcons.backpack,
                              size: 36,
                              color: AppColors.goldPrimary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isArabic
                                  ? 'لا توجد عناصر في هذا التصنيف حالياً.'
                                  : 'No items in this category yet.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: AppSpacing.pagePadding,
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 86,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 0.96,
                      ),
                      itemCount: visibleItems.length,
                      itemBuilder: (BuildContext context, int index) {
                        final PlayerBagItem item = visibleItems[index];
                        final BagItemDefinition def = BagCatalog.byKey(
                          item.itemKey,
                          catalog: bagState.catalog,
                        );
                        return _BagGridCard(
                          key: Key('bag_item_card_${item.itemKey}'),
                          item: item,
                          definition: def,
                          isArabic: isArabic,
                          onTap: () => unawaited(
                            _openItemSheet(item, def, isArabic),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BagGridCard extends StatelessWidget {
  const _BagGridCard({
    required this.item,
    required this.definition,
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final PlayerBagItem item;
  final BagItemDefinition definition;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color rarityColor = definition.rarity.borderColor;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Material(
      color: AppColors.hudPanelDark,
      borderRadius: AppRadii.cardRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardRadius,
        child: Tooltip(
          message: isArabic ? definition.nameAr : definition.nameEn,
          child: Container(
            padding: const EdgeInsetsDirectional.all(5),
            decoration: BoxDecoration(
              borderRadius: AppRadii.cardRadius,
              border: Border.all(color: rarityColor, width: 1.4),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  rarityColor.withValues(alpha: 0.22),
                  AppColors.hudPanelDark,
                ],
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: rarityColor.withValues(alpha: 0.16),
                  blurRadius: 6,
                ),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.all(5),
                  child: definition.assetPath != null
                      ? Image.asset(
                          definition.assetPath!,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder:
                              (BuildContext _, Object _, StackTrace? _) => Icon(
                            definition.icon,
                            size: 26,
                            color: definition.accentColor,
                          ),
                        )
                      : Icon(
                          definition.icon,
                          size: 26,
                          color: definition.accentColor,
                        ),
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
                      color: AppColors.bgNightSky.withValues(alpha: 0.92),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: AppColors.borderGoldDark.withValues(alpha: 0.85),
                        width: 0.85,
                      ),
                    ),
                    child: Text(
                      'x${item.quantity}',
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w900,
                          fontSize: 9.5,
                        ),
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

class _BagItemUseSheet extends ConsumerStatefulWidget {
  const _BagItemUseSheet({
    required this.item,
    required this.definition,
    required this.isArabic,
  });

  final PlayerBagItem item;
  final BagItemDefinition definition;
  final bool isArabic;

  @override
  ConsumerState<_BagItemUseSheet> createState() => _BagItemUseSheetState();
}

class _BagItemUseSheetState extends ConsumerState<_BagItemUseSheet> {
  int _qty = 1;
  String _speedupTargetType = 'building';

  @override
  Widget build(BuildContext context) {
    final BagState bagState = ref.watch(bagControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    final CombatState combatState = ref.watch(combatControllerProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final PlayerBuilding? activeBuild = hqState.activeUpgradeAt(nowUtc);
    PlayerUnitStack? activeTraining;
    for (final PlayerUnitStack u in combatState.units) {
      if (u.trainingCount > 0 &&
          u.trainingEndsAtUtc != null &&
          u.trainingEndsAtUtc!.isAfter(nowUtc)) {
        activeTraining = u;
        break;
      }
    }
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BagItemDefinition def = widget.definition;
    final bool isArabic = widget.isArabic;
    final int maxQty = math.max(1, widget.item.quantity);
    final bool isSpeedup = def.effectType == 'speedup_seconds';

    return SafeArea(
      top: false,
      child: Padding(
        padding: AppSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsetsDirectional.all(4),
                  decoration: BoxDecoration(
                    color: def.accentColor.withValues(alpha: 0.16),
                    borderRadius: AppRadii.cardRadius,
                    border: Border.all(color: def.rarity.borderColor, width: 1.5),
                  ),
                  child: def.assetPath != null
                      ? Image.asset(
                          def.assetPath!,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder:
                              (BuildContext _, Object _, StackTrace? _) => Icon(
                            def.icon,
                            color: def.accentColor,
                            size: 26,
                          ),
                        )
                      : Icon(def.icon, color: def.accentColor, size: 26),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic ? def.nameAr : def.nameEn,
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${def.rarity.label(isArabic: isArabic)} · x${widget.item.quantity}',
                        style: textTheme.labelSmall?.copyWith(
                          color: def.rarity.borderColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              isArabic ? def.descriptionAr : def.descriptionEn,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            if (!def.isUsable) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              KomPanelCard(
                borderColor: AppColors.goldPrimary,
                padding: AppSpacing.compactPadding,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.sparkles,
                      size: 16,
                      color: AppColors.goldBright,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        def.category == BagItemCategory.hero
                            ? (isArabic
                                ? 'تُستخدم هذه الموارد مباشرة داخل قاعة الأبطال.'
                                : 'Use this item directly inside Heroes Hall.')
                            : def.category == BagItemCategory.utility
                                ? (isArabic
                                    ? 'استخدم هذه البطاقة بالضغط على أي موقع فارغ في خريطة العالم.'
                                    : 'Tap any empty tile on the World Map to relocate your City HQ.')
                                : (isArabic
                                    ? 'تُركّب هذه الكريستالات في منافذ غرفة القائد والعتاد.'
                                    : 'Socket or merge this crystal inside Commander Gear.'),
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('bag_open_target_feature_button'),
                label: def.category == BagItemCategory.hero
                    ? (isArabic ? 'فتح قاعة الأبطال' : 'Open Heroes Hall')
                    : def.category == BagItemCategory.utility
                        ? (isArabic ? 'فتح خريطة العالم' : 'Open World Map')
                        : (isArabic ? 'فتح غرفة القائد والعتاد' : 'Open Commander Gear'),
                icon: def.category == BagItemCategory.hero
                    ? LucideIcons.users
                    : def.category == BagItemCategory.utility
                        ? LucideIcons.compass
                        : LucideIcons.gem,
                isExpanded: true,
                onPressed: () {
                  final String path = def.category == BagItemCategory.hero
                      ? '/heroes'
                      : def.category == BagItemCategory.utility
                          ? '/world-map'
                          : '/profile-gear';
                  Navigator.of(context).pop();
                  GoRouter.maybeOf(context)?.push(path);
                },
              ),
            ] else ...<Widget>[
              if (isSpeedup) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Text(
                  isArabic ? 'وجهة التسريع' : 'Speedup Target',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.goldBright,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ChoiceChip(
                      label: Text(
                        activeBuild != null
                            ? (isArabic
                                ? 'تطوير (${activeBuild.definition.nameAr})'
                                : 'Build (${activeBuild.definition.nameEn})')
                            : (isArabic ? 'ترقية المباني' : 'Building'),
                      ),
                      selected: _speedupTargetType == 'building',
                      selectedColor: AppColors.goldBright.withValues(alpha: 0.25),
                      onSelected: (_) => setState(
                        () => _speedupTargetType = 'building',
                      ),
                    ),
                    ChoiceChip(
                      label: Text(isArabic ? 'البحث العلمي' : 'Research'),
                      selected: _speedupTargetType == 'science',
                      selectedColor: AppColors.neonTechAccent.withValues(alpha: 0.25),
                      onSelected: (_) => setState(
                        () => _speedupTargetType = 'science',
                      ),
                    ),
                    ChoiceChip(
                      label: Text(
                        activeTraining != null
                            ? (isArabic
                                ? 'تدريب (${activeTraining.unitType.label(isArabic: true)})'
                                : 'Train (${activeTraining.unitType.label(isArabic: false)})')
                            : (isArabic ? 'تدريب القوات' : 'Training'),
                      ),
                      selected: _speedupTargetType == 'training',
                      selectedColor: AppColors.statusSuccess.withValues(alpha: 0.25),
                      onSelected: (_) => setState(
                        () => _speedupTargetType = 'training',
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Text(
                    isArabic ? 'الكمية:' : 'Quantity:',
                    style: textTheme.titleSmall,
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _qty > 1
                        ? () => setState(() => _qty--)
                        : null,
                    icon: const Icon(LucideIcons.minus),
                  ),
                  Text(
                    '$_qty / $maxQty',
                    style: AppTypography.tabular(
                      textTheme.titleMedium!.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _qty < maxQty
                        ? () => setState(() => _qty++)
                        : null,
                    icon: const Icon(LucideIcons.plus),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _qty = maxQty),
                    child: Text(isArabic ? 'الكل' : 'Max'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              KomPrimaryButton(
                key: const Key('bag_use_item_confirm_button'),
                label: isArabic ? 'استخدام (×$_qty)' : 'Use (x$_qty)',
                icon: LucideIcons.sparkles,
                isExpanded: true,
                onPressed: bagState.isMutating
                    ? null
                    : () async {
                        final String? resolvedTargetId = !isSpeedup
                            ? null
                            : switch (_speedupTargetType) {
                                'building' => activeBuild?.id,
                                'training' => activeTraining?.id,
                                _ => null,
                              };
                        final bool ok = await ref
                            .read(bagControllerProvider.notifier)
                            .useItem(
                              itemKey: widget.item.itemKey,
                              quantity: _qty,
                              targetType: isSpeedup ? _speedupTargetType : null,
                              targetId: resolvedTargetId,
                            );
                        if (ok && mounted) {
                          if (isSpeedup) {
                            if (_speedupTargetType == 'training') {
                              unawaited(
                                ref
                                    .read(combatControllerProvider.notifier)
                                    .refreshCombat(),
                              );
                            } else if (_speedupTargetType == 'science') {
                              unawaited(
                                ref
                                    .read(scienceControllerProvider.notifier)
                                    .syncNow(),
                              );
                            }
                          }
                          if (context.mounted) {
                            Navigator.of(context).pop();
                          }
                        }
                      },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
