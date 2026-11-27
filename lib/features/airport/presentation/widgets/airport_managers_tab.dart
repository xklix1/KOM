import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/airport/application/airport_controller.dart';
import 'package:kom/features/airport/domain/airport_models.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AirportManagersTab extends ConsumerWidget {
  const AirportManagersTab({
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
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int playerCash = state.profile?.cash ?? 0;
    final int playerBullion = state.profile?.bullion ?? 0;
    final bool busy = state.isSubmitting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final AirportManagerConfig mgr in state.managers) ...<Widget>[
          Builder(
            builder: (BuildContext _) {
              final bool isActive = airport.activeManagerKey == mgr.managerKey;
              final bool isUnlocked =
                  airport.unlockedManagers.contains(mgr.managerKey);
              final bool canAfford = isUnlocked ||
                  (mgr.costCash > 0
                      ? playerCash >= mgr.costCash
                      : playerBullion >= mgr.costBullion);

              final String actionLabel = isActive
                  ? (isArabic ? 'نشط حالياً' : 'ACTIVE')
                  : (isUnlocked
                      ? (isArabic ? 'تفعيل مجاناً' : 'Activate')
                      : (mgr.costCash > 0
                          ? (isArabic
                              ? 'تعيين (${NumberFormatter.compact(mgr.costCash)} كاش)'
                              : 'Hire (${NumberFormatter.compact(mgr.costCash)} Cash)')
                          : (isArabic
                              ? 'تعيين VIP (${mgr.costBullion} سبيكة)'
                              : 'Hire VIP (${mgr.costBullion} Bullion)')));

              return KomPanelCard(
                borderColor: isActive
                    ? AppColors.statusSuccess
                    : (mgr.isVip ? AppColors.goldBright : AppColors.borderGoldDark),
                startAccentColor: isActive
                    ? AppColors.statusSuccess
                    : (mgr.isVip ? AppColors.goldBright : null),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          mgr.hasAutopilot
                              ? LucideIcons.crown
                              : LucideIcons.userCheck,
                          size: 20,
                          color: mgr.isVip
                              ? AppColors.goldBright
                              : AppColors.neonTechAccent,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            mgr.localizedName(isArabic: isArabic),
                            style: textTheme.titleSmall,
                          ),
                        ),
                        if (mgr.hasAutopilot)
                          Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.neonTechAccent.withValues(alpha: 0.16),
                              borderRadius: AppRadii.chipRadius,
                            ),
                            child: Text(
                              isArabic ? 'طيار آلي 72س' : 'Auto-Pilot 72h',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.neonTechAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      isArabic
                          ? '+${mgr.revenueBonusPct}% أرباح رحلات | -${mgr.opsCostReductionPct}% مصاريف وقود | +${mgr.xpBonusPct}% XP${mgr.hasAutopilot ? ' + إعادة إقلاع وتحصيل تلقائي حتى 72 ساعة!' : ''}'
                          : '+${mgr.revenueBonusPct}% flight revenue | -${mgr.opsCostReductionPct}% ops cost | +${mgr.xpBonusPct}% XP${mgr.hasAutopilot ? ' + 72h Smart Auto-Pilot!' : ''}',
                      style: AppTypography.tabular(textTheme.bodySmall!),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    KomPrimaryButton(
                      key: Key('hire_manager_${mgr.managerKey}'),
                      label: actionLabel,
                      icon: isActive ? LucideIcons.circleCheck : LucideIcons.zap,
                      isExpanded: true,
                      onPressed: !busy && !isActive && canAfford
                          ? () async {
                              if (!isUnlocked && mgr.costBullion > 0) {
                                final bool ok =
                                    await showBullionSpeedupConfirmDialog(
                                  context,
                                  isArabic: isArabic,
                                  dialogTitle: isArabic
                                      ? 'تأكيد تعيين المدير'
                                      : 'Confirm VIP Manager',
                                  actionTitle: isArabic
                                      ? 'تعيين ${mgr.localizedName(isArabic: true)} في المطار الدولي.'
                                      : 'Hire ${mgr.localizedName(isArabic: false)}.',
                                  bullionCost: mgr.costBullion,
                                  bullionBalance: playerBullion,
                                );
                                if (!ok || !context.mounted) {
                                  return;
                                }
                              }
                              unawaited(
                                ref
                                    .read(airportControllerProvider.notifier)
                                    .hireManager(mgr.managerKey),
                              );
                            }
                          : null,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}
