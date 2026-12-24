import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/aaa_popup_frame.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BuildingDetailsSheet extends ConsumerWidget {
  const BuildingDetailsSheet({
    required this.buildingKey,
    required this.onOpenUpgrade,
    super.key,
  });

  final String buildingKey;
  final VoidCallback onOpenUpgrade;

  static Future<void> show(
    BuildContext context, {
    required String buildingKey,
    required VoidCallback onOpenUpgrade,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (BuildContext _) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
        child: BuildingDetailsSheet(
          buildingKey: buildingKey,
          onOpenUpgrade: onOpenUpgrade,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HqState hqState = ref.watch(hqControllerProvider);
    final PlayerBuilding? building = hqState.buildingByKey(buildingKey);
    if (building == null) {
      return const SizedBox.shrink();
    }

    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BuildingDefinition def = building.definition;
    final CityIslandSpec? island =
        CityDistrictLayout.islandForBuilding(buildingKey);
    final BuildingOperatingMetrics metrics = hqState.metricsFor(
      building,
      DateTime.now().toUtc(),
    );

    return AaaPopupFrame(
      key: const Key('building_details_sheet'),
      title: isArabic ? def.nameAr : def.nameEn,
      subtitle: isArabic
          ? 'تفاصيل المبنى · المستوى ${building.level} / ${def.maxLevel}'
          : 'Building Details · Lv.${building.level} / ${def.maxLevel}',
      leadingIcon: def.icon,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 68,
                  height: 68,
                  padding: const EdgeInsetsDirectional.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.bgNightSky,
                    borderRadius: AppRadii.cardRadius,
                    border: Border.all(color: def.accentColor, width: 1.5),
                  ),
                  child: Image.asset(
                    def.assetPath,
                    fit: BoxFit.contain,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) {
                      return Icon(def.icon, color: def.accentColor, size: 28);
                    },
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
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: <Widget>[
                          _DetailBadge(
                            label: isArabic
                                ? 'المستوى ${building.level} / ${def.maxLevel}'
                                : 'Lv ${building.level} / ${def.maxLevel}',
                            color: AppColors.goldBright,
                          ),
                          if (island != null)
                            _DetailBadge(
                              label: isArabic ? island.nameAr : island.nameEn,
                              color: island.accentColor,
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
            const SizedBox(height: AppSpacing.md),
            KomPanelCard(
              borderColor: AppColors.borderGoldDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isArabic ? 'وصف المنشأة ووظيفتها' : 'Facility Overview',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.goldBright,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    isArabic ? def.descriptionAr : def.descriptionEn,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textPrimary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            KomPanelCard(
              borderColor: def.accentColor.withValues(alpha: 0.65),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isArabic ? 'القدرات والمؤشرات' : 'Stats & Capabilities',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.neonTechAccent,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _StatLine(
                    icon: LucideIcons.zap,
                    label: isArabic ? 'القوة المضافة' : 'City Power Added',
                    value:
                        '+${NumberFormatter.full(OperatingEconomyCalculator.computeBuildingPower(building.buildingKey, building.level))}',
                    color: AppColors.goldBright,
                  ),
                  if (metrics.isRevenueBuilding)
                    _StatLine(
                      icon: LucideIcons.trendingUp,
                      label:
                          isArabic ? 'صافي الإنتاج / ساعة' : 'Net Output / hr',
                      value:
                          '+${NumberFormatter.compact(metrics.netProfitPerHour)}',
                      color: AppColors.statusSuccess,
                    ),
                  if (def.isMilitary)
                    _StatLine(
                      icon: LucideIcons.swords,
                      label: isArabic
                          ? 'فئة التجنيد المخصصة'
                          : 'Dedicated Troop Class',
                      value: isArabic ? def.nameAr : def.nameEn,
                      color: def.accentColor,
                    ),
                  _StatLine(
                    icon: LucideIcons.shield,
                    label: isArabic ? 'متطلب الشركة الأم' : 'Unlock HQ Level',
                    value: 'HQ ${def.requiredHqLevel}',
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (def.isMilitary) ...<Widget>[
              KomAccentButton(
                key: const Key('details_sheet_recruit_button'),
                label: isArabic ? 'تجنيد في هذه الثكنة' : 'Recruit Troops',
                icon: LucideIcons.swords,
                isExpanded: true,
                onPressed: () {
                  final UnitType uType = UnitType.fromBarracksKey(buildingKey);
                  final GoRouter? router = GoRouter.maybeOf(context);
                  Navigator.of(context).pop();
                  router?.push('/recruit/${uType.key}');
                },
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            KomPrimaryButton(
              key: const Key('details_sheet_go_upgrade_button'),
              label: isArabic ? 'الانتقال إلى التطوير' : 'Open Upgrade',
              icon: LucideIcons.chevronsUp,
              isExpanded: true,
              onPressed: () {
                Navigator.of(context).pop();
                onOpenUpgrade();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailBadge extends StatelessWidget {
  const _DetailBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 8,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: AppTypography.tabular(
              textTheme.labelLarge!.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
