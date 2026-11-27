import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/space/application/space_controller.dart';
import 'package:kom/features/space/domain/space_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SpaceManagersTab extends StatelessWidget {
  const SpaceManagersTab({
    required this.state,
    required this.controller,
    required this.serverNowUtc,
    super.key,
  });

  final SpaceState state;
  final SpaceController controller;
  final DateTime serverNowUtc;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerSpaceStation station =
        state.station ?? PlayerSpaceStation.empty(state.userId);
    final DateTime? apUntil = station.autopilotUntil;
    final Duration apRemaining = apUntil != null && apUntil.isAfter(serverNowUtc)
        ? apUntil.difference(serverNowUtc)
        : Duration.zero;

    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpacing.md),
      children: SpaceCatalog.managers.map((SpaceManagerConfig mgr) {
        final bool isActive = station.activeManagerKey == mgr.managerKey;
        final bool isUnlocked = station.unlockedManagers.contains(mgr.managerKey);
        final String perks = _perksLabel(mgr, isArabic: isArabic);
        final String costLabel = isUnlocked
            ? (isArabic ? 'تم الفتح — تفعيل مجاني' : 'Unlocked — Activate Free')
            : (mgr.costBullion > 0
                ? (isArabic
                    ? '${NumberFormatter.full(mgr.costBullion)} سبيكة VIP'
                    : '${NumberFormatter.full(mgr.costBullion)} VIP Bullion')
                : NumberFormatter.compact(mgr.costCash));

        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
          child: KomPanelCard(
            elevated: mgr.isVip,
            borderColor: isActive
                ? AppColors.statusSuccess
                : (mgr.isVip ? AppColors.goldPrimary : null),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      mgr.isVip ? LucideIcons.crown : LucideIcons.userCheck,
                      color: mgr.isVip
                          ? AppColors.goldBright
                          : AppColors.neonTechAccent,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        mgr.localizedName(isArabic: isArabic),
                        style: textTheme.titleSmall,
                      ),
                    ),
                    if (isActive)
                      Text(
                        isArabic ? 'نشط' : 'Active',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.statusSuccess,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  perks,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                if (mgr.hasAutopilot && isActive && apRemaining > Duration.zero)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: AppSpacing.xxs),
                    child: Text(
                      isArabic
                          ? 'الطيار الآلي يعمل: ${formatCountdown(apRemaining, isArabic: true)}'
                          : 'Auto-Pilot Active: ${formatCountdown(apRemaining, isArabic: false)}',
                      style: AppTypography.tabular(
                        textTheme.labelMedium!.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.xs),
                Builder(
                  builder: (BuildContext context) {
                    final VoidCallback? onHirePressed =
                        state.isSubmitting || isActive
                            ? null
                            : () => _handleHirePressed(
                                  context,
                                  mgr,
                                  isUnlocked: isUnlocked,
                                  isArabic: isArabic,
                                );
                    if (mgr.isVip) {
                      return KomAccentButton(
                        key: Key('hire_space_manager_${mgr.managerKey}'),
                        label: isActive
                            ? (isArabic ? 'القائد النشط' : 'Active Commander')
                            : costLabel,
                        icon: LucideIcons.sparkles,
                        isExpanded: true,
                        onPressed: onHirePressed,
                      );
                    }
                    return KomPrimaryButton(
                      key: Key('hire_space_manager_${mgr.managerKey}'),
                      label: isActive
                          ? (isArabic ? 'القائد النشط' : 'Active Commander')
                          : costLabel,
                      icon: LucideIcons.userPlus,
                      isExpanded: true,
                      onPressed: onHirePressed,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _handleHirePressed(
    BuildContext context,
    SpaceManagerConfig mgr, {
    required bool isUnlocked,
    required bool isArabic,
  }) async {
    if (!isUnlocked && mgr.costBullion > 0) {
      final bool ok = await showBullionSpeedupConfirmDialog(
        context,
        isArabic: isArabic,
        dialogTitle:
            isArabic ? 'تأكيد تعيين القائد' : 'Confirm VIP Commander',
        actionTitle: isArabic
            ? 'تعيين ${mgr.localizedName(isArabic: true)} لمحطة الفضاء.'
            : 'Hire ${mgr.localizedName(isArabic: false)}.',
        bullionCost: mgr.costBullion,
        bullionBalance: state.profile?.bullion ?? 0,
      );
      if (!ok || !context.mounted) {
        return;
      }
    }
    unawaited(controller.hireManager(mgr.managerKey));
  }

  String _perksLabel(SpaceManagerConfig mgr, {required bool isArabic}) {
    final List<String> parts = <String>[];
    if (mgr.durationReductionPct > 0) {
      parts.add(
        isArabic
            ? '-${mgr.durationReductionPct}% زمن البعثات'
            : '-${mgr.durationReductionPct}% Mission Time',
      );
    }
    if (mgr.yieldBonusPct > 0) {
      parts.add(
        isArabic
            ? '+${mgr.yieldBonusPct}% إنتاج الخامات والمادة المظلمة'
            : '+${mgr.yieldBonusPct}% Ore & Dark Matter Yield',
      );
    }
    if (mgr.sellBonusPct > 0) {
      parts.add(
        isArabic
            ? '+${mgr.sellBonusPct}% سعر بيع البورصة'
            : '+${mgr.sellBonusPct}% Exchange Sell Bonus',
      );
    }
    if (mgr.hasAutopilot) {
      parts.add(
        isArabic
            ? 'طيار آلي ذكي لمدة 72 ساعة'
            : '72h Smart Auto-Pilot',
      );
    }
    return parts.join(' | ');
  }
}
