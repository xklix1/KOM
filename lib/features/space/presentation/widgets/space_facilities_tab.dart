import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/space/application/space_controller.dart';
import 'package:kom/features/space/domain/space_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SpaceFacilitiesTab extends StatelessWidget {
  const SpaceFacilitiesTab({
    required this.state,
    required this.controller,
    super.key,
  });

  final SpaceState state;
  final SpaceController controller;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final PlayerSpaceStation station =
        state.station ?? PlayerSpaceStation.empty(state.userId);

    final List<({String key, String titleAr, String titleEn, String descAr, String descEn, int level, int maxLevel, IconData icon})>
        items = <({String key, String titleAr, String titleEn, String descAr, String descEn, int level, int maxLevel, IconData icon})>[
      (
        key: 'launch_pads',
        titleAr: 'منصات الإطلاق الفضائية',
        titleEn: 'Launch Pads',
        descAr:
            'الحد الأقصى 3 منصات. تزيد عدد البعثات المتزامنة (${station.launchPadsLevel}/3) وسعة الحظيرة (${SpaceCalculator.hangarCapacity(station.launchPadsLevel)} مركبة).',
        descEn:
            'Max 3 pads. Increases concurrent launches (${station.launchPadsLevel}/3) and hangar capacity (${SpaceCalculator.hangarCapacity(station.launchPadsLevel)} crafts).',
        level: station.launchPadsLevel,
        maxLevel: 3,
        icon: LucideIcons.rocket,
      ),
      (
        key: 'mission_control',
        titleAr: 'مركز التحكم بالبعثات',
        titleEn: 'Mission Control Center',
        descAr:
            'تقليص زمن البعثات بمقدار ${SpaceCalculator.controlReductionPct(station.missionControlLevel)}% (سقف التقليص الإجمالي 75%).',
        descEn:
            'Cuts mission duration by ${SpaceCalculator.controlReductionPct(station.missionControlLevel)}% (75% total reduction cap).',
        level: station.missionControlLevel,
        maxLevel: 4,
        icon: LucideIcons.radar,
      ),
      (
        key: 'warehouse',
        titleAr: 'مستودع الخامات الفضائية',
        titleEn: 'Space Ore Warehouse',
        descAr:
            'السعة الحالية: ${NumberFormatter.full(SpaceCalculator.warehouseCapacityKg(station.warehouseLevel))} كجم (1,000 -> 5,000 -> 20,000 -> 100,000 كجم).',
        descEn:
            'Current capacity: ${NumberFormatter.full(SpaceCalculator.warehouseCapacityKg(station.warehouseLevel))} kg (1,000 -> 5,000 -> 20,000 -> 100,000 kg).',
        level: station.warehouseLevel,
        maxLevel: 4,
        icon: LucideIcons.warehouse,
      ),
      (
        key: 'refinery',
        titleAr: 'المصفاة الكمومية',
        titleEn: 'Quantum Refinery',
        descAr:
            'زيادة كمية المعادن والمادة المظلمة بنسبة +${SpaceCalculator.refineryBonusPct(station.refineryLevel)}%.',
        descEn:
            'Boosts mined ore & Dark Matter yield by +${SpaceCalculator.refineryBonusPct(station.refineryLevel)}%.',
        level: station.refineryLevel,
        maxLevel: 4,
        icon: LucideIcons.atom,
      ),
    ];

    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpacing.md),
      children: items.map((item) {
        final bool isMax = item.level >= item.maxLevel;
        final int cost =
            SpaceCalculator.facilityUpgradeCostCash(item.key, item.level);
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
          child: KomPanelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(item.icon, color: AppColors.neonTechAccent, size: 20),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        '${isArabic ? item.titleAr : item.titleEn} (Lv ${item.level}/${item.maxLevel})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  isArabic ? item.descAr : item.descEn,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                KomPrimaryButton(
                  key: Key('upgrade_space_facility_${item.key}'),
                  label: isMax
                      ? (isArabic ? 'الحد الأقصى' : 'Max Level')
                      : (isArabic
                          ? 'ترقية إلى Lv ${item.level + 1} (${NumberFormatter.compact(cost)})'
                          : 'Upgrade to Lv ${item.level + 1} (${NumberFormatter.compact(cost)})'),
                  icon: LucideIcons.arrowUp,
                  isExpanded: true,
                  onPressed: state.isSubmitting || isMax
                      ? null
                      : () => controller.upgradeFacility(item.key),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
