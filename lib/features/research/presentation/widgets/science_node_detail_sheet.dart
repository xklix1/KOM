import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/resource_cost_strip.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ScienceNodeDetailSheet extends ConsumerWidget {
  const ScienceNodeDetailSheet({
    required this.techKey,
    super.key,
  });

  final String techKey;

  static Future<void> show(
    BuildContext context, {
    required String techKey,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => ScienceNodeDetailSheet(techKey: techKey),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScienceState state = ref.watch(scienceControllerProvider);
    final ScienceController controller =
        ref.read(scienceControllerProvider.notifier);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final ScienceTechNode? node = ScienceCatalog.byKey(techKey);
    if (node == null) {
      return const SizedBox.shrink();
    }

    final PlayerScienceProgress? prog = state.progressByKey[node.techKey];
    final int currentLevel = prog?.level ?? 0;
    final bool isMax = currentLevel >= node.maxLevel;
    final bool isActiveThis = prog?.hasPendingTimer ?? false;
    final PlayerScienceProgress? otherActive =
        state.activeResearchAt(serverNowUtc);
    final bool queueBusy =
        otherActive != null && otherActive.techKey != node.techKey;

    final bool centerMet = ScienceCalculator.isCenterRequirementMet(
      node,
      state.researchCenterLevel,
    );
    final bool prereqMet = ScienceCalculator.isPrereqMet(
      node,
      state.progressByKey,
    );
    final ScienceTechNode? prereqNode =
        ScienceCatalog.byKey(node.prereqTechKey);
    final int prereqCurLvl =
        prereqNode != null ? (state.progressByKey[prereqNode.techKey]?.level ?? 0) : 0;

    final int resSpeedBps = state.bonuses.bps('dev_research_speed_bps');
    final ResourceBundle nextCostBundle =
        ScienceCalculator.costBundleForNextLevel(node, currentLevel);
    final int effDurSecs = state.serverNextDurations[node.techKey] ??
        ScienceCalculator.durationSecsForNextLevel(
          node,
          currentLevel,
          researchSpeedBonusBps: resSpeedBps,
        );

    final ResourceBundle balances =
        state.profile?.resources ?? ResourceBundle.zero;
    final int bullion = state.profile?.bullion ?? 0;
    final bool hasResources = balances.canAfford(nextCostBundle);

    final Duration rem = isActiveThis && prog?.upgradingEndsAt != null
        ? (prog!.upgradingEndsAt!.isAfter(serverNowUtc)
            ? prog.upgradingEndsAt!.difference(serverNowUtc)
            : Duration.zero)
        : Duration.zero;
    final int speedupCost = BullionSpeedupCalculator.costForDuration(rem);
    final ResourceBundle refundBundle = prog != null
        ? ScienceCalculator.cancelRefundBundle(prog)
        : ResourceBundle.zero;
    final String refundSummary = refundBundle.nonZeroEntries.isEmpty
        ? NumberFormatter.compact(0)
        : refundBundle.nonZeroEntries
            .map(
              (({GameResourceType type, int amount}) e) =>
                  '${NumberFormatter.compact(e.amount)} ${e.type.label(isArabic: isArabic)}',
            )
            .join(' + ');

    final double curBonusPct = (currentLevel * node.bonusBpsPerLevel) / 100.0;
    final double nextBonusPct =
        ((currentLevel + 1).clamp(0, node.maxLevel) * node.bonusBpsPerLevel) /
            100.0;
    final bool isMarchGate = node.techKey.startsWith('mil_leadership_');
    final bool isDebuff = node.branch == ScienceBranch.artOfWar;
    final String effectText = isMarchGate
        ? (isMax
            ? (isArabic ? '+1 مسيرة متزامنة (مفعل)' : '+1 Concurrent March')
            : (isArabic ? 'يفتح +1 مسيرة متزامنة' : 'Unlocks +1 Concurrent March'))
        : isDebuff
            ? (isMax
                ? '-${curBonusPct.toStringAsFixed(1)}%'
                : '-${curBonusPct.toStringAsFixed(1)}% -> -${nextBonusPct.toStringAsFixed(1)}%')
            : (isMax
                ? '+${curBonusPct.toStringAsFixed(1)}%'
                : '+${curBonusPct.toStringAsFixed(1)}% -> +${nextBonusPct.toStringAsFixed(1)}%');

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: AppSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: node.branch.accentColor.withValues(alpha: 0.16),
                    borderRadius: AppRadii.cardRadius,
                    border: Border.all(color: node.branch.accentColor),
                  ),
                  child: Icon(
                    node.icon,
                    color: node.branch.accentColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        node.localizedName(isArabic: isArabic),
                        style: textTheme.titleLarge,
                      ),
                      Text(
                        '${node.branch.localizedTitle(isArabic: isArabic)} | Lv $currentLevel / ${node.maxLevel}',
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: node.branch.accentColor,
                          ),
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
              node.localizedDesc(isArabic: isArabic),
              style: textTheme.bodyMedium?.copyWith(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.md),
            KomPanelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _infoRow(
                    context,
                    label: isArabic ? 'التأثير الحالي -> التالي' : 'Current -> Next',
                    value: effectText,
                    color: AppColors.goldBright,
                  ),
                  _infoRow(
                    context,
                    label: isArabic ? 'القوة العلمية للمستوى' : 'Power per Level',
                    value:
                        '+${NumberFormatter.full(ScienceCalculator.powerForSingleLevel(node, isMax ? currentLevel : (currentLevel + 1).clamp(1, node.maxLevel)))}',
                    color: AppColors.neonTechAccent,
                  ),
                  _infoRow(
                    context,
                    label: isArabic ? 'متطلب مركز الأبحاث' : 'Research Center',
                    value: 'Lv ${node.requiredCenterLevel} (${isArabic ? 'الحالي' : 'Now'}: ${state.researchCenterLevel})',
                    color:
                        centerMet ? AppColors.statusSuccess : AppColors.statusDanger,
                  ),
                  if (prereqNode != null)
                    _infoRow(
                      context,
                      label: prereqNode.localizedName(isArabic: isArabic),
                      value: 'Lv ${node.prereqMinLevel} (${isArabic ? 'الحالي' : 'Now'}: $prereqCurLvl)',
                      color: prereqMet
                          ? AppColors.statusSuccess
                          : AppColors.statusDanger,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (isActiveThis) ...<Widget>[
              KomPanelCard(
                borderColor: AppColors.neonTechAccent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'جارٍ البحث: ${formatCountdown(rem, isArabic: true)}'
                          : 'Researching: ${formatCountdown(rem, isArabic: false)}',
                      style: AppTypography.tabular(
                        textTheme.titleSmall!.copyWith(
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    KomAccentButton(
                      key: const Key('speedup_science_research_button'),
                      label: isArabic
                          ? 'إنهاء فوري ($speedupCost سبيكة)'
                          : 'Speed Up ($speedupCost Bullion)',
                      icon: LucideIcons.zap,
                      isExpanded: true,
                      onPressed: state.isSubmitting
                          ? null
                          : () async {
                              final bool ok =
                                  await showBullionSpeedupConfirmDialog(
                                context,
                                isArabic: isArabic,
                                actionTitle: node.localizedName(isArabic: isArabic),
                                bullionCost: speedupCost,
                                bullionBalance: bullion,
                              );
                              if (ok && context.mounted) {
                                final bool done =
                                    await controller.speedupResearch(node.techKey);
                                if (done && context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              }
                            },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    KomDangerButton(
                      key: const Key('cancel_science_research_button'),
                      label: isArabic
                          ? 'إلغاء البحث (استرداد 50%: $refundSummary)'
                          : 'Cancel Research (50% Refund: $refundSummary)',
                      icon: LucideIcons.xCircle,
                      isExpanded: true,
                      onPressed: state.isSubmitting
                          ? null
                          : () async {
                              final bool done =
                                  await controller.cancelResearch(node.techKey);
                              if (done && context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                    ),
                  ],
                ),
              ),
            ] else if (isMax) ...<Widget>[
              KomPrimaryButton(
                key: const Key('start_science_research_button'),
                label: isArabic ? 'وصل للحد الأقصى' : 'Max Level Reached',
                icon: LucideIcons.check,
                isExpanded: true,
                onPressed: null,
              ),
            ] else ...<Widget>[
              KomPanelCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _infoRow(
                      context,
                      label: isArabic ? 'الموارد المطلوبة' : 'Research Cost',
                      value: hasResources
                          ? (isArabic ? 'متوفر' : 'Ready')
                          : (isArabic ? 'رصيد ناقص' : 'Shortfall'),
                      color: hasResources
                          ? AppColors.goldBright
                          : AppColors.statusDanger,
                    ),
                    const SizedBox(height: 6),
                    ResourceCostStrip(
                      key: const Key('science_resource_cost_strip'),
                      cost: nextCostBundle,
                      balance: balances,
                      isArabic: isArabic,
                    ),
                    const SizedBox(height: 6),
                    _infoRow(
                      context,
                      label: isArabic ? 'مدة البحث' : 'Duration',
                      value: formatCountdown(
                        Duration(seconds: effDurSecs),
                        isArabic: isArabic,
                      ),
                      color: AppColors.neonTechAccent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              KomPrimaryButton(
                key: const Key('start_science_research_button'),
                label: queueBusy
                    ? (isArabic ? 'يوجد بحث نشط آخر' : 'Research Queue Busy')
                    : (!centerMet || !prereqMet)
                        ? (isArabic ? 'المتطلبات غير مكتملة' : 'Requirements Not Met')
                        : (isArabic ? 'بدء البحث الآن' : 'Start Research'),
                icon: LucideIcons.flaskConical,
                isExpanded: true,
                onPressed: state.isSubmitting ||
                        queueBusy ||
                        !centerMet ||
                        !prereqMet ||
                        !hasResources
                    ? null
                    : () async {
                        final bool done =
                            await controller.startResearch(node.techKey);
                        if (done && context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoRow(
    BuildContext context, {
    required String label,
    required String value,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: AppTypography.tabular(
                Theme.of(context).textTheme.labelMedium!.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
