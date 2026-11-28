import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/march_detail_sheet.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class OperationsRalliesTab extends StatelessWidget {
  const OperationsRalliesTab({
    required this.combatState,
    required this.currentUserId,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onSyncDueMarches,
    required this.onJoinRallyTap,
    this.onRecallMarch,
    this.onTapMarch,
    this.playerHeroes = const <PlayerHero>[],
    super.key,
  });

  final CombatState combatState;
  final String currentUserId;
  final DateTime serverNowUtc;
  final bool isArabic;
  final VoidCallback onSyncDueMarches;
  final ValueChanged<WorldRally> onJoinRallyTap;
  final ValueChanged<WorldMarch>? onRecallMarch;
  final ValueChanged<WorldMarch>? onTapMarch;
  final List<PlayerHero> playerHeroes;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<WorldMarch> activeMarches = combatState.activeMarches;
    final List<WorldRally> rallies = combatState.rallies;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                isArabic
                    ? 'التحركات الميدانية (${activeMarches.length}/${combatState.maxMarches})'
                    : 'Active Marches (${activeMarches.length}/${combatState.maxMarches})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            KomAccentButton(
              key: const Key('sync_marches_button'),
              label: isArabic ? 'مزامنة النتائج' : 'Sync Results',
              icon: LucideIcons.activity,
              onPressed: combatState.isMutating ? null : onSyncDueMarches,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (activeMarches.isEmpty)
          KomPanelCard(
            child: Text(
              isArabic
                  ? 'لا توجد تحركات عسكرية نشطة حالياً — اختر هدفاً من خريطة العالم.'
                  : 'No active marches — select a target on the World Map.',
              style: textTheme.bodyMedium,
            ),
          )
        else
          ...activeMarches.map((WorldMarch march) {
            final int totalUnits = march.units.fold<int>(
              0,
              (int sum, UnitOrderEntry e) => sum + e.count,
            );
            final Duration remaining = march.remainingAt(serverNowUtc);
            final bool gathering = march.isGathering;
            final bool camping = march.isCamping;
            final bool returning = march.status == 'returning';
            final bool canRecall = onRecallMarch != null &&
                march.canRecall &&
                march.ownerUserId == currentUserId;
            final int estGathered = march.estimatedGatheredAt(serverNowUtc);
            final Color statusColor = gathering
                ? AppColors.statusSuccess
                : camping
                    ? const Color(0xFF10B981)
                    : march.marchType.accentColor;

            return Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
              child: InkWell(
                key: Key('march_card_${march.id}'),
                borderRadius: AppRadii.cardRadius,
                onTap: () {
                  if (onTapMarch != null) {
                    onTapMarch!(march);
                    return;
                  }
                  MarchDetailSheet.show(
                    context,
                    march: march,
                    serverNowUtc: serverNowUtc,
                    isArabic: isArabic,
                    playerHeroes: playerHeroes,
                    onRecall: canRecall ? () => onRecallMarch!(march) : null,
                  );
                },
                child: KomPanelCard(
                  startAccentColor: statusColor,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            gathering
                                ? LucideIcons.pickaxe
                                : camping
                                    ? LucideIcons.tent
                                    : march.marchType.icon,
                            size: 18,
                            color: statusColor,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              '${march.marchType.label(isArabic: isArabic)}: ${march.targetLabel} ${march.target.formatted}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            camping
                                ? (isArabic ? 'متمركز' : 'Camping')
                                : formatCountdown(remaining, isArabic: isArabic),
                            style: AppTypography.timer.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              gathering
                                  ? (isArabic
                                      ? 'جاري الجمع: ${NumberFormatter.compact(estGathered)} / ${NumberFormatter.compact(march.targetResourceCap)} · القوات: ${NumberFormatter.compact(totalUnits)}'
                                      : 'Gathering: ${NumberFormatter.compact(estGathered)} / ${NumberFormatter.compact(march.targetResourceCap)} · Units: ${NumberFormatter.compact(totalUnits)}')
                                  : camping
                                      ? (isArabic
                                          ? 'معسكر ميداني متمركز | القوات: ${NumberFormatter.full(totalUnits)}'
                                          : 'Stationed Field Camp | Units: ${NumberFormatter.full(totalUnits)}')
                                      : returning
                                          ? (isArabic
                                              ? 'عائد إلى المقر | القوات: ${NumberFormatter.full(totalUnits)} | الغنائم: ${NumberFormatter.full(march.lootBundle.total)}'
                                              : 'Returning | Units: ${NumberFormatter.full(totalUnits)} | Loot: ${NumberFormatter.full(march.lootBundle.total)}')
                                          : (isArabic
                                              ? 'متجه نحو الهدف | القوات: ${NumberFormatter.full(totalUnits)}'
                                              : 'Marching to target | Units: ${NumberFormatter.full(totalUnits)}'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.tabular(textTheme.bodySmall!),
                            ),
                          ),
                          if (canRecall) ...<Widget>[
                            const SizedBox(width: AppSpacing.xs),
                            OutlinedButton.icon(
                              key: Key('recall_march_${march.id}'),
                              onPressed: combatState.isMutating
                                  ? null
                                  : () => onRecallMarch!(march),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                side: const BorderSide(
                                  color: AppColors.goldPrimary,
                                ),
                              ),
                              icon: const Icon(
                                LucideIcons.undo2,
                                size: 14,
                                color: AppColors.goldBright,
                              ),
                              label: Text(
                                isArabic ? 'سحب' : 'Recall',
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: march.heroKeys.isEmpty
                                ? const SizedBox.shrink()
                                : Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: march.heroKeys.take(2).map((
                                      String key,
                                    ) {
                                      final HeroDefinition def =
                                          HeroCatalog.byKey(key);
                                      return Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          HeroPortraitAvatar(
                                            heroKey: def.heroKey,
                                            size: 22,
                                            borderWidth: 1.0,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              isArabic
                                                  ? def.nameAr
                                                  : def.nameEn,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    }).toList(),
                                  ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isArabic ? 'التفاصيل ◂' : 'Details ▸',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      if (gathering) ...<Widget>[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: AppRadii.pillRadius,
                          child: LinearProgressIndicator(
                            value: march.progressAt(serverNowUtc),
                            minHeight: 5,
                            backgroundColor: AppColors.bgNightSky,
                            color: AppColors.statusSuccess,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: AppSpacing.md),
        Text(
          isArabic ? 'الحشود المشتركة' : 'Active Rallies',
          style: textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        if (rallies.isEmpty)
          KomPanelCard(
            child: Text(
              isArabic
                  ? 'لا توجد حشود نشطة حالياً.'
                  : 'No active rallies right now.',
              style: textTheme.bodyMedium,
            ),
          )
        else
          ...rallies.map((WorldRally rally) {
            final Duration prepRemaining = rally.prepRemainingAt(serverNowUtc);
            final bool joined = rally.hasMember(currentUserId);
            final bool canJoin = rally.status == 'preparing' &&
                !joined &&
                prepRemaining > Duration.zero;
            return Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
              child: KomPanelCard(
                startAccentColor: AppColors.goldBright,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${rally.leaderName} -> ${rally.targetLabel} ${rally.target.formatted}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isArabic
                                ? 'المشاركون: ${rally.members.length} | التجهيز: ${formatCountdown(prepRemaining, isArabic: true)}'
                                : 'Members: ${rally.members.length} | Prep: ${formatCountdown(prepRemaining, isArabic: false)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.tabular(textTheme.bodySmall!),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    KomPrimaryButton(
                      key: Key('join_rally_${rally.id}'),
                      label: joined
                          ? (isArabic ? 'منضم' : 'Joined')
                          : (isArabic ? 'انضمام' : 'Join'),
                      onPressed: canJoin && !combatState.isMutating
                          ? () => onJoinRallyTap(rally)
                          : null,
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
