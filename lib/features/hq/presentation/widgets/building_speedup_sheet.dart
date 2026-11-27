import 'dart:async';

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
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/vip/application/vip_controller.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BuildingSpeedupSheet extends ConsumerStatefulWidget {
  const BuildingSpeedupSheet({
    required this.buildingKey,
    super.key,
  });

  final String buildingKey;

  static Future<void> show(
    BuildContext context, {
    required String buildingKey,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => BuildingSpeedupSheet(
        buildingKey: buildingKey,
      ),
    );
  }

  @override
  ConsumerState<BuildingSpeedupSheet> createState() =>
      _BuildingSpeedupSheetState();
}

class _BuildingSpeedupSheetState extends ConsumerState<BuildingSpeedupSheet> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final HqState hqState = ref.watch(hqControllerProvider);
    final BagState bagState = ref.watch(bagControllerProvider);
    final VipState vipState = ref.watch(vipControllerProvider);
    ref.watch(serverTimeProvider);

    final PlayerBuilding? building = hqState.buildingByKey(widget.buildingKey);
    if (building == null || building.upgradeEndsAt == null) {
      return const SizedBox.shrink();
    }

    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isUpgrading = building.isUpgradingAt(nowUtc);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BuildingDefinition def = building.definition;

    if (!isUpgrading) {
      return const SizedBox.shrink();
    }

    final Duration remaining =
        ref.read(serverTimeProvider.notifier).remainingUntil(
              building.upgradeEndsAt!,
            );
    final VipTierConfig vipTier = VipCatalog.tierFor(
      hqState.profile?.vipLevel ?? vipState.vipLevel,
      tiers: vipState.tiers,
    );
    final int bullionCost = BullionSpeedupCalculator.costForDuration(
      remaining,
      config: hqState.economyGlobalConfig,
      vipFreeMinutes: vipTier.freeSpeedupMinutes,
    );
    final bool isVipFree = bullionCost == 0;
    final int playerBullion = hqState.profile?.bullion ?? 0;
    final List<PlayerBagItem> speedups = bagState.speedupItems;

    return SafeArea(
      key: const Key('building_speedup_sheet'),
      top: false,
      child: SingleChildScrollView(
        padding: AppSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.zap,
                  color: AppColors.neonTechAccent,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'تسريع ترقية ${def.nameAr}'
                        : 'Speed Up ${def.nameEn}',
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
            const SizedBox(height: AppSpacing.xs),
            KomPanelCard(
              borderColor: AppColors.neonTechAccent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          isArabic ? 'الوقت المتبقي' : 'Remaining Time',
                          style: textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        formatCountdown(remaining, isArabic: isArabic),
                        style: AppTypography.timer,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: AppRadii.pillRadius,
                    child: LinearProgressIndicator(
                      value: building.upgradeProgressAt(nowUtc),
                      minHeight: 8,
                      backgroundColor: AppColors.bgNightSky,
                      color: AppColors.neonTechAccent,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isArabic
                        ? 'ميزة VIP ${vipTier.vipLevel}: إنهاء مجاني لآخر ${vipTier.freeSpeedupMinutes} دقيقة'
                        : 'VIP ${vipTier.vipLevel} Perk: Free finish for last ${vipTier.freeSpeedupMinutes}m',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.goldBright,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            KomPrimaryButton(
              key: const Key('speedup_sheet_instant_finish_button'),
              label: isVipFree
                  ? (isArabic ? 'إنهاء مجاني (VIP)' : 'Free Finish (VIP)')
                  : (isArabic
                      ? 'إنهاء فوري ($bullionCost سبيكة)'
                      : 'Instant Finish ($bullionCost Bullion)'),
              icon: LucideIcons.zap,
              isExpanded: true,
              onPressed: (isVipFree || playerBullion >= bullionCost) &&
                      !hqState.isAnyMutationBusy
                  ? () async {
                      final bool ok = isVipFree
                          ? true
                          : await showBullionSpeedupConfirmDialog(
                              context,
                              isArabic: isArabic,
                              actionTitle: isArabic
                                  ? 'إنهاء ترقية ${def.nameAr} فورا.'
                                  : 'Instantly finish ${def.nameEn}.',
                              bullionCost: bullionCost,
                              bullionBalance: playerBullion,
                            );
                      if (ok && context.mounted) {
                        final bool done = await ref
                            .read(hqControllerProvider.notifier)
                            .speedupBuildingUpgrade(
                              building,
                              maxBullionCost: bullionCost,
                            );
                        if (done && context.mounted) {
                          Navigator.of(context).pop();
                        }
                      }
                    }
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              isArabic ? 'مسرّعات الحقيبة المتوفرة' : 'Owned Speedups in Bag',
              style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (speedups.isEmpty)
              KomPanelCard(
                padding: AppSpacing.compactPadding,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.package,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'لا توجد مسرعات حالياً في الحقيبة.'
                            : 'No speedups available in your Bag.',
                        style: textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/bag');
                      },
                      child: Text(isArabic ? 'الحقيبة' : 'Open Bag'),
                    ),
                  ],
                ),
              )
            else
              for (final PlayerBagItem item in speedups) ...<Widget>[
                Builder(
                  builder: (BuildContext context) {
                    final BagItemDefinition itemDef = BagCatalog.byKey(
                      item.itemKey,
                      catalog: bagState.catalog,
                    );
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 6),
                      child: KomPanelCard(
                        padding: AppSpacing.compactPadding,
                        borderColor:
                            itemDef.rarity.borderColor.withValues(alpha: 0.7),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              itemDef.icon,
                              size: 20,
                              color: itemDef.accentColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${isArabic ? itemDef.nameAr : itemDef.nameEn} (×${item.quantity})',
                                    style: textTheme.labelLarge?.copyWith(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    isArabic
                                        ? itemDef.descriptionAr
                                        : itemDef.descriptionEn,
                                    style: textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            KomSecondaryButton(
                              key: Key('speedup_bag_use_${item.itemKey}'),
                              label: isArabic ? 'استخدام' : 'Use',
                              onPressed: bagState.isMutating
                                  ? null
                                  : () => unawaited(
                                        ref
                                            .read(
                                                bagControllerProvider.notifier)
                                            .useItem(
                                              itemKey: item.itemKey,
                                              targetType: 'building',
                                              targetId: building.id,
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
          ],
        ),
      ),
    );
  }
}
