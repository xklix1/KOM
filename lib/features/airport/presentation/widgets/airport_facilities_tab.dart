import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/airport/application/airport_controller.dart';
import 'package:kom/features/airport/domain/airport_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AirportFacilitiesTab extends ConsumerWidget {
  const AirportFacilitiesTab({
    required this.state,
    required this.airport,
    required this.isArabic,
    super.key,
  });

  final AirportState state;
  final PlayerAirportState airport;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int playerCash = state.profile?.cash ?? 0;
    final bool busy = state.isSubmitting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _FacilityCard(
          facilityKey: 'runway',
          icon: LucideIcons.planeLanding,
          title: isArabic ? 'مدرج الطائرات (Runway)' : 'Airport Runway',
          level: airport.runwayLevel,
          desc: isArabic
              ? 'يفتح فئات الطائرات (الفئة ${airport.runwayLevel} من 4) ويرفع عائد برج الترانزيت إلى ${NumberFormatter.compact(AirportCalculator.transitHourlyCash(airport.runwayLevel))}/ساعة.'
              : 'Unlocks Tier ${airport.runwayLevel}/4 aircraft and scales Transit Control revenue to ${NumberFormatter.compact(AirportCalculator.transitHourlyCash(airport.runwayLevel))}/hr.',
          playerCash: playerCash,
          busy: busy,
          isArabic: isArabic,
        ),
        const SizedBox(height: AppSpacing.xs),
        _FacilityCard(
          facilityKey: 'terminal',
          icon: LucideIcons.building2,
          title: isArabic ? 'صالات الركاب (Terminals)' : 'Passenger Terminals',
          level: airport.terminalLevel,
          desc: isArabic
              ? 'مكافأة عائد التذاكر والشحن الحالية: +${AirportCalculator.terminalBonusPct(airport.terminalLevel)}% (المستوى الأقصى +35%).'
              : 'Current flight revenue bonus: +${AirportCalculator.terminalBonusPct(airport.terminalLevel)}% (Max +35%).',
          playerCash: playerCash,
          busy: busy,
          isArabic: isArabic,
        ),
        const SizedBox(height: AppSpacing.xs),
        _FacilityCard(
          facilityKey: 'hangar',
          icon: LucideIcons.fuel,
          title: isArabic
              ? 'حوض الصيانة والوقود (Hangar & Fuel)'
              : 'Hangar & Fuel Depot',
          level: airport.hangarLevel,
          desc: isArabic
              ? 'خصم زمن الرحلة وتكلفة الوقود الحالي: -${AirportCalculator.hangarReductionPct(airport.hangarLevel)}% (المستوى الأقصى -15%).'
              : 'Current flight duration & fuel cost reduction: -${AirportCalculator.hangarReductionPct(airport.hangarLevel)}% (Max -15%).',
          playerCash: playerCash,
          busy: busy,
          isArabic: isArabic,
        ),
        const SizedBox(height: AppSpacing.xs),
        _FacilityCard(
          facilityKey: 'duty_free',
          icon: LucideIcons.shoppingBag,
          title: isArabic
              ? 'السوق الحرة (Duty Free - اختياري)'
              : 'Duty Free Plaza (Optional)',
          level: airport.dutyFreeLevel,
          desc: airport.dutyFreeLevel == 0
              ? (isArabic
                  ? 'غير مفتوح بعد — افتح المستوى 1 لتشغيل دخل سلبي مستمر (بسقف تخزين 8 ساعات).'
                  : 'Locked — unlock Lv.1 for passive retail income (8h cap).')
              : (isArabic
                  ? 'دخل السوق الحرة الحالي: ${NumberFormatter.compact(AirportCalculator.dutyFreeHourlyCash(airport.dutyFreeLevel))}/ساعة (سقف 8 ساعات).'
                  : 'Current Duty Free income: ${NumberFormatter.compact(AirportCalculator.dutyFreeHourlyCash(airport.dutyFreeLevel))}/hr (8h cap).'),
          playerCash: playerCash,
          busy: busy,
          isArabic: isArabic,
        ),
      ],
    );
  }
}

class _FacilityCard extends ConsumerWidget {
  const _FacilityCard({
    required this.facilityKey,
    required this.icon,
    required this.title,
    required this.level,
    required this.desc,
    required this.playerCash,
    required this.busy,
    required this.isArabic,
  });

  final String facilityKey;
  final IconData icon;
  final String title;
  final int level;
  final String desc;
  final int playerCash;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isMax = level >= 4;
    final int cost =
        AirportCalculator.facilityUpgradeCost(facilityKey, level);

    return KomPanelCard(
      padding: AppSpacing.compactPadding,
      borderColor: isMax ? AppColors.statusSuccess : AppColors.borderGoldDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 18, color: AppColors.goldBright),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(title, style: Theme.of(context).textTheme.titleSmall),
              ),
              Text(
                'Lv $level / 4',
                style: AppTypography.tabular(
                  Theme.of(context).textTheme.labelMedium!.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(desc, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          KomSecondaryButton(
            key: Key('upgrade_facility_$facilityKey'),
            label: isMax
                ? (isArabic ? 'المستوى الأقصى' : 'MAX LEVEL')
                : (isArabic
                    ? 'ترقية إلى المستوى ${level + 1} (${NumberFormatter.compact(cost)} كاش)'
                    : 'Upgrade to Lv ${level + 1} (${NumberFormatter.compact(cost)} Cash)'),
            icon: isMax ? LucideIcons.circleCheck : LucideIcons.arrowUpRight,
            isExpanded: true,
            onPressed: !busy && !isMax && playerCash >= cost
                ? () => unawaited(
                      ref
                          .read(airportControllerProvider.notifier)
                          .upgradeFacility(facilityKey),
                    )
                : null,
          ),
        ],
      ),
    );
  }
}
