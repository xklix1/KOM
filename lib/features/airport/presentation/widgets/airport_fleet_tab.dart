import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/airport/application/airport_controller.dart';
import 'package:kom/features/airport/domain/airport_models.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AirportFleetTab extends ConsumerWidget {
  const AirportFleetTab({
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
    final int playerCash = state.profile?.cash ?? 0;
    final int playerBullion = state.profile?.bullion ?? 0;
    final bool busy = state.isSubmitting;
    final AirportDestinationConfig selectedDest =
        state.destByKey(state.selectedDestKey);
    final AirportManagerConfig? activeMgr =
        state.managerByKey(airport.activeManagerKey);
    final int inFlightCount =
        state.fleet.where((PlayerAircraft a) => a.isInFlight).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Destination Selector (7 World Capitals)
        KomPanelCard(
          padding: AppSpacing.compactPadding,
          borderColor: AppColors.goldPrimary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic
                    ? 'اختر وجهة الرحلات الدولية (7 عواصم عالمية)'
                    : 'Select World Destination (7 Capitals)',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final AirportDestinationConfig dest
                        in state.destinations) ...<Widget>[
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          key: Key('dest_chip_${dest.destKey}'),
                          selected: dest.destKey == selectedDest.destKey,
                          label: Text(
                            '${dest.localizedName(isArabic: isArabic)} (${dest.multiplier.toStringAsFixed(2)}x | T${dest.minTier}+)',
                          ),
                          onSelected: (_) => ref
                              .read(airportControllerProvider.notifier)
                              .selectDestination(dest.destKey),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        Text(
          isArabic
              ? 'الأسطول الجوي (${state.fleet.length} / ${state.globalConfig.maxFleetSize})'
              : 'Active Aircraft Fleet (${state.fleet.length} / ${state.globalConfig.maxFleetSize})',
          style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
        ),
        const SizedBox(height: AppSpacing.xs),

        for (final PlayerAircraft ac in state.fleet) ...<Widget>[
          Builder(
            builder: (BuildContext _) {
              final AircraftModelConfig model = state.modelByKey(ac.modelKey);
              final bool ready = ac.isReadyAt(serverNowUtc);
              final bool inFlight = ac.isInFlight && !ready;
              final Duration remaining = inFlight && ac.flightArrivesAt != null
                  ? ref
                      .read(serverTimeProvider.notifier)
                      .remainingUntil(ac.flightArrivesAt!)
                  : Duration.zero;
              final int speedupCost =
                  BullionSpeedupCalculator.costForDuration(remaining);
              final FlightQuote quote = AirportCalculator.computeFlightQuote(
                model: model,
                destination: selectedDest,
                airport: airport,
                activeManager: activeMgr,
              );
              final bool tierOk = model.tier >= selectedDest.minTier;
              final bool canDispatch = !busy &&
                  ac.isIdle &&
                  inFlightCount < state.globalConfig.maxConcurrentFlights &&
                  tierOk &&
                  playerCash >= quote.fuelCostCash;
              final int sellRefund = AirportCalculator.sellRefundCash(
                ac,
                config: state.globalConfig,
              );

              return KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: ready
                    ? AppColors.statusSuccess
                    : (inFlight
                        ? AppColors.neonTechAccent
                        : AppColors.borderGoldDark),
                startAccentColor: ready
                    ? AppColors.statusSuccess
                    : (inFlight ? AppColors.neonTechAccent : AppColors.goldBright),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${model.localizedName(isArabic: isArabic)} (Tier ${model.tier})',
                            style: textTheme.titleSmall,
                          ),
                        ),
                        if (ac.isFreeGift)
                          Text(
                            isArabic ? 'طائرة البداية' : 'Starter',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.goldBright,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      model.localizedCapacity(isArabic: isArabic),
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (ready) ...<Widget>[
                      KomPrimaryButton(
                        key: Key('claim_flight_${ac.id}'),
                        label: isArabic
                            ? 'تحصيل الرحلة (+${NumberFormatter.compact(ac.flightRevenueCash)} كاش | +${ac.flightXpReward} XP)'
                            : 'Claim Flight (+${NumberFormatter.compact(ac.flightRevenueCash)} | +${ac.flightXpReward} XP)',
                        icon: LucideIcons.circleCheck,
                        isExpanded: true,
                        onPressed: !busy
                            ? () => unawaited(
                                  ref
                                      .read(airportControllerProvider.notifier)
                                      .claimFlight(ac.id),
                                )
                            : null,
                      ),
                    ] else if (inFlight) ...<Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            isArabic
                                ? 'في الجو -> ${state.destByKey(ac.destinationKey ?? '').nameAr}'
                                : 'En route -> ${state.destByKey(ac.destinationKey ?? '').nameEn}',
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.neonTechAccent,
                            ),
                          ),
                          Text(
                            formatCountdown(remaining, isArabic: isArabic),
                            style: AppTypography.timer,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: AppRadii.pillRadius,
                        child: LinearProgressIndicator(
                          value: ac.progressAt(serverNowUtc),
                          minHeight: 7,
                          backgroundColor: AppColors.bgNightSky,
                          color: AppColors.neonTechAccent,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      KomAccentButton(
                        key: Key('speedup_flight_${ac.id}'),
                        label: speedupCost == 0
                            ? (isArabic ? 'هبوط مجاني الآن' : 'Free Landing')
                            : (isArabic
                                ? 'إنهاء فوري ($speedupCost سبيكة)'
                                : 'Instant Finish ($speedupCost Bullion)'),
                        icon: LucideIcons.zap,
                        isExpanded: true,
                        onPressed: !busy && playerBullion >= speedupCost
                            ? () async {
                                final bool ok =
                                    await showBullionSpeedupConfirmDialog(
                                  context,
                                  isArabic: isArabic,
                                  actionTitle: isArabic
                                      ? 'إنهاء رحلة ${model.nameAr} فوراً.'
                                      : 'Finish ${model.nameEn} flight now.',
                                  bullionCost: speedupCost,
                                  bullionBalance: playerBullion,
                                );
                                if (ok && context.mounted) {
                                  unawaited(
                                    ref
                                        .read(airportControllerProvider.notifier)
                                        .speedupFlight(ac.id),
                                  );
                                }
                              }
                            : null,
                      ),
                    ] else ...<Widget>[
                      Text(
                        tierOk
                            ? (isArabic
                                ? 'الوجهة: ${selectedDest.nameAr} | الوقود: ${NumberFormatter.compact(quote.fuelCostCash)} | الربح: ${NumberFormatter.compact(quote.revenueCash)} | المدة: ${formatCountdown(Duration(seconds: quote.durationSecs), isArabic: true)}'
                                : 'Route: ${selectedDest.nameEn} | Fuel: ${NumberFormatter.compact(quote.fuelCostCash)} | Rev: ${NumberFormatter.compact(quote.revenueCash)} | Time: ${formatCountdown(Duration(seconds: quote.durationSecs), isArabic: false)}')
                            : (isArabic
                                ? '${selectedDest.nameAr} تتطلب طائرة من الفئة ${selectedDest.minTier}+'
                                : '${selectedDest.nameEn} requires Tier ${selectedDest.minTier}+ aircraft'),
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: tierOk
                                ? AppColors.neonTechAccent
                                : AppColors.statusWarning,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          Expanded(
                            flex: 2,
                            child: KomPrimaryButton(
                              key: Key('dispatch_aircraft_${ac.id}'),
                              label: isArabic ? 'إقلاع الرحلة' : 'Dispatch',
                              icon: LucideIcons.planeTakeoff,
                              isExpanded: true,
                              onPressed: canDispatch
                                  ? () => unawaited(
                                        ref
                                            .read(airportControllerProvider.notifier)
                                            .dispatchFlight(ac.id),
                                      )
                                  : null,
                            ),
                          ),
                          if (!ac.isFreeGift) ...<Widget>[
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: KomSecondaryButton(
                                key: Key('sell_aircraft_${ac.id}'),
                                label: isArabic
                                    ? 'بيع 50% (${NumberFormatter.compact(sellRefund)})'
                                    : 'Sell 50% (${NumberFormatter.compact(sellRefund)})',
                                isExpanded: true,
                                onPressed: !busy
                                    ? () => unawaited(
                                          ref
                                              .read(
                                                airportControllerProvider.notifier,
                                              )
                                              .sellAircraft(ac.id),
                                        )
                                    : null,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.xs),
        ],

        const SizedBox(height: AppSpacing.md),
        Text(
          isArabic
              ? 'معرض الطائرات (الشراء بحسب مستوى المدرج)'
              : 'Aircraft Hangar Store (Unlocked by Runway Tier)',
          style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final AircraftModelConfig model in state.aircraftModels) ...<Widget>[
          Builder(
            builder: (BuildContext _) {
              final bool runwayOk = airport.runwayLevel >= model.tier;
              final bool fleetOk =
                  state.fleet.length < state.globalConfig.maxFleetSize;
              final bool canBuy = !busy &&
                  runwayOk &&
                  fleetOk &&
                  playerCash >= model.purchaseCash;

              return KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: runwayOk
                    ? AppColors.borderGoldDark
                    : AppColors.borderGoldDark.withValues(alpha: 0.4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${model.localizedName(isArabic: isArabic)} (Tier ${model.tier})',
                            style: textTheme.labelLarge,
                          ),
                          Text(
                            isArabic
                                ? '${model.capacityLabelAr} | العائد الأساسي: ${NumberFormatter.compact(model.baseRevenueCash)} | +${model.baseXp} XP'
                                : '${model.capacityLabelEn} | Base Rev: ${NumberFormatter.compact(model.baseRevenueCash)} | +${model.baseXp} XP',
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    KomSecondaryButton(
                      key: Key('buy_aircraft_${model.modelKey}'),
                      label: runwayOk
                          ? NumberFormatter.compact(model.purchaseCash)
                          : (isArabic
                              ? 'مدرج Lv.${model.tier}'
                              : 'Runway Lv.${model.tier}'),
                      onPressed: canBuy
                          ? () => unawaited(
                                ref
                                    .read(airportControllerProvider.notifier)
                                    .buyAircraft(model.modelKey),
                              )
                          : null,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}
