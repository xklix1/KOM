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

class AirportPassiveTab extends ConsumerWidget {
  const AirportPassiveTab({
    required this.state,
    required this.airport,
    required this.serverNowUtc,
    required this.isArabic,
    super.key,
  });

  final AirportState state;
  final PlayerAirportState airport;
  final DateTime serverNowUtc;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool busy = state.isSubmitting;
    final PassiveIncomeQuote quote = AirportCalculator.computePassiveQuote(
      airport: airport,
      serverNowUtc: serverNowUtc,
      globalConfig: state.globalConfig,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. Transit Control Tower
        KomPanelCard(
          borderColor: AppColors.neonTechAccent,
          startAccentColor: AppColors.neonTechAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.radar,
                    size: 20,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'برج مراقبة الترانزيت الدولي'
                          : 'Transit Control Tower',
                      style: textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '${NumberFormatter.compact(AirportCalculator.transitHourlyCash(airport.runwayLevel))}/h',
                    style: AppTypography.tabular(
                      textTheme.labelMedium!.copyWith(
                        color: AppColors.neonTechAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: LinearProgressIndicator(
                  value: quote.transitProgress,
                  minHeight: 8,
                  backgroundColor: AppColors.bgNightSky,
                  color: AppColors.neonTechAccent,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'المتراكم (بحد أقصى 8 ساعات): ${NumberFormatter.full(quote.transitCash)} كاش + ${quote.transitXp} XP طيران.'
                    : 'Accrued (8h max cap): ${NumberFormatter.full(quote.transitCash)} Cash + ${quote.transitXp} Aviation XP.',
                style: AppTypography.tabular(textTheme.bodySmall!),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 2. Duty Free Passive Income
        KomPanelCard(
          borderColor: airport.dutyFreeLevel > 0
              ? AppColors.goldPrimary
              : AppColors.borderGoldDark.withValues(alpha: 0.4),
          startAccentColor: airport.dutyFreeLevel > 0
              ? AppColors.goldBright
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.shoppingBag,
                    size: 20,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'السوق الحرة الدولية (Duty Free)'
                          : 'International Duty Free',
                      style: textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    airport.dutyFreeLevel == 0
                        ? (isArabic ? 'غير مفعّلة' : 'Locked')
                        : '${NumberFormatter.compact(AirportCalculator.dutyFreeHourlyCash(airport.dutyFreeLevel))}/h',
                    style: AppTypography.tabular(
                      textTheme.labelMedium!.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: LinearProgressIndicator(
                  value: quote.dutyFreeProgress,
                  minHeight: 8,
                  backgroundColor: AppColors.bgNightSky,
                  color: AppColors.goldBright,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                airport.dutyFreeLevel == 0
                    ? (isArabic
                        ? 'افتح السوق الحرة من تبويب المرافق لتوليد عائد إضافي (سقف 8 ساعات).'
                        : 'Unlock Duty Free in Facilities tab for additional 8h-capped revenue.')
                    : (isArabic
                        ? 'المتراكم (سقف 8 ساعات): ${NumberFormatter.full(quote.dutyFreeCash)} كاش.'
                        : 'Accrued (8h cap): ${NumberFormatter.full(quote.dutyFreeCash)} Cash.'),
                style: AppTypography.tabular(textTheme.bodySmall!),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        KomPrimaryButton(
          key: const Key('collect_airport_passive_button'),
          label: isArabic
              ? 'تحصيل عوائد الترانزيت والسوق الحرة (${NumberFormatter.compact(quote.totalCash)} كاش)'
              : 'Collect Passive Earnings (${NumberFormatter.compact(quote.totalCash)} Cash)',
          icon: LucideIcons.coins,
          isExpanded: true,
          onPressed: !busy && (quote.totalCash > 0 || quote.transitXp > 0)
              ? () => unawaited(
                    ref.read(airportControllerProvider.notifier).collectPassive(),
                  )
              : null,
        ),
      ],
    );
  }
}
