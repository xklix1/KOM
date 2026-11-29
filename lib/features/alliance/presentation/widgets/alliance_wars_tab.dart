import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/alliance/application/alliance_war_controller.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/alliance/domain/alliance_war_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AllianceWarsTab extends ConsumerStatefulWidget {
  const AllianceWarsTab({
    required this.myAlliance,
    required this.canManageWar,
    required this.directory,
    required this.isArabic,
    super.key,
  });

  final AllianceInfo myAlliance;
  final bool canManageWar;
  final List<AllianceInfo> directory;
  final bool isArabic;

  @override
  ConsumerState<AllianceWarsTab> createState() => _AllianceWarsTabState();
}

class _AllianceWarsTabState extends ConsumerState<AllianceWarsTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(allianceWarControllerProvider.notifier).load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AllianceWarUiState warState = ref.watch(allianceWarControllerProvider);
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final AllianceBaseInfo? myBase = warState.hub.myBase;

    final List<AllianceInfo> rivals = widget.directory
        .where((AllianceInfo a) => a.id != widget.myAlliance.id)
        .toList();

    return Column(
      key: const Key('alliance_wars_tab_root'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (warState.feedbackMessage != null || warState.errorMessage != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 8),
            child: KomPanelCard(
              borderColor: warState.errorMessage != null
                  ? AppColors.statusDanger
                  : AppColors.statusSuccess,
              padding: AppSpacing.compactPadding,
              child: Text(
                warState.errorMessage ?? warState.feedbackMessage!,
                style: textTheme.labelMedium?.copyWith(
                  color: warState.errorMessage != null
                      ? AppColors.statusDanger
                      : AppColors.statusSuccess,
                ),
              ),
            ),
          ),

        // 1. Alliance Base Card
        KomPanelCard(
          key: const Key('alliance_base_status_card'),
          borderColor: AppColors.neonTechAccent,
          startAccentColor: AppColors.neonTechAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.flag,
                    size: 18,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isArabic ? 'قاعدة التحالف' : 'Alliance Base',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (myBase != null) ...<Widget>[
                Text(
                  isArabic
                      ? 'الإحداثيات: (${myBase.x}, ${myBase.y}) • المستوى ${myBase.level}'
                      : 'Coordinates: (${myBase.x}, ${myBase.y}) • Lv.${myBase.level}',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: myBase.hpRatio,
                  minHeight: 7,
                  backgroundColor: AppColors.bgCityGround,
                  color: AppColors.neonTechAccent,
                ),
                const SizedBox(height: 4),
                Text(
                  'HP: ${NumberFormatter.full(myBase.hp)} / ${NumberFormatter.full(myBase.maxHp)}',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ] else ...<Widget>[
                Text(
                  isArabic
                      ? 'لم يتم بناء قاعدة التحالف بعد. يمكن لقائد التحالف أو نائبه تحديد أي أرض شاغرة على الخريطة وبناء القاعدة عليها.'
                      : 'No Alliance Base built yet. Leaders & Officers can construct one on any empty World Map tile.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 2. Active Wars Scoreboard
        KomPanelCard(
          key: const Key('alliance_active_wars_card'),
          borderColor: AppColors.statusDanger,
          startAccentColor: AppColors.statusDanger,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.swords,
                    size: 18,
                    color: AppColors.statusDanger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'حروب التحالف الجارية (${warState.hub.activeWars.length})'
                          : 'Active Alliance Wars (${warState.hub.activeWars.length})',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (warState.hub.activeWars.isEmpty)
                Text(
                  isArabic
                      ? 'لا توجد حروب نشطة حالياً.'
                      : 'No active alliance wars.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                )
              else
                for (final AllianceWarInfo war in warState.hub.activeWars)
                  Container(
                    margin: const EdgeInsetsDirectional.only(bottom: 6),
                    padding: const EdgeInsetsDirectional.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.bgCityGround,
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: AppColors.statusDanger.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '[${war.attackerTag}] ${war.attackerPoints} vs ${war.defenderPoints} [${war.defenderTag}]',
                            style: textTheme.labelLarge?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 3. Rival Alliances (Declare War / Attack Base)
        KomPanelCard(
          key: const Key('alliance_rivals_war_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic
                    ? 'التحالفات المنافسة وإعلان الحرب'
                    : 'Rival Alliances & War Actions',
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.goldBright,
                ),
              ),
              const SizedBox(height: 8),
              if (rivals.isEmpty)
                Text(
                  isArabic
                      ? 'لا توجد تحالفات منافسة مسجلة بعد.'
                      : 'No rival alliances found.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                )
              else
                for (final AllianceInfo rival in rivals)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsetsDirectional.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.bgCityGround,
                        borderRadius: AppRadii.chipRadius,
                        border: Border.all(
                          color: AppColors.borderGoldDark.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '[${rival.tag}] ${rival.name}',
                                  style: textTheme.labelLarge,
                                ),
                                Text(
                                  isArabic
                                      ? 'القوة: ${NumberFormatter.compact(rival.totalPower)}'
                                      : 'Power: ${NumberFormatter.compact(rival.totalPower)}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.canManageWar)
                            KomSecondaryButton(
                              key: Key('declare_war_${rival.id}'),
                              label: isArabic ? 'إعلان حرب' : 'Declare War',
                              onPressed: warState.isMutating
                                  ? null
                                  : () => ref
                                      .read(allianceWarControllerProvider
                                          .notifier)
                                      .declareWar(rival.id),
                            ),
                          const SizedBox(width: 6),
                          KomPrimaryButton(
                            key: Key('attack_base_${rival.id}'),
                            label: isArabic ? 'هجوم' : 'Attack',
                            onPressed: warState.isMutating
                                ? null
                                : () => ref
                                    .read(allianceWarControllerProvider
                                        .notifier)
                                    .attackBase(rival.id),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
