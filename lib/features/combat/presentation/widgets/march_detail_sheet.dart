import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/unit_tier_avatar.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Displays full details of an active field march: sent heroes, unit breakdown
/// by tier/class, combat power, route coordinates, and recall action.
class MarchDetailSheet extends StatefulWidget {
  const MarchDetailSheet({
    required this.march,
    required this.initialServerNowUtc,
    required this.isArabic,
    this.playerHeroes = const <PlayerHero>[],
    this.onRecall,
    super.key,
  });

  final WorldMarch march;
  final DateTime initialServerNowUtc;
  final bool isArabic;
  final List<PlayerHero> playerHeroes;
  final VoidCallback? onRecall;

  static Future<void> show(
    BuildContext context, {
    required WorldMarch march,
    required DateTime serverNowUtc,
    required bool isArabic,
    List<PlayerHero> playerHeroes = const <PlayerHero>[],
    VoidCallback? onRecall,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext _) {
        return MarchDetailSheet(
          march: march,
          initialServerNowUtc: serverNowUtc,
          isArabic: isArabic,
          playerHeroes: playerHeroes,
          onRecall: onRecall,
        );
      },
    );
  }

  @override
  State<MarchDetailSheet> createState() => _MarchDetailSheetState();
}

class _MarchDetailSheetState extends State<MarchDetailSheet> {
  late final Duration _serverClockOffset;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _serverClockOffset =
        widget.initialServerNowUtc.toUtc().difference(DateTime.now().toUtc());
    if (!widget.march.isCamping) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
        if (mounted) {
          setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  DateTime get _currentServerNowUtc =>
      DateTime.now().toUtc().add(_serverClockOffset);

  PlayerHero? _findPlayerHero(String heroKey) {
    final String normalized = HeroCatalog.normalizeHeroKey(heroKey);
    for (final PlayerHero hero in widget.playerHeroes) {
      if (hero.heroKey == normalized) {
        return hero;
      }
    }
    return null;
  }

  String _statusLabel(WorldMarch march) {
    if (march.isGathering) {
      return widget.isArabic ? 'جاري الجمع' : 'Gathering';
    }
    if (march.isCamping) {
      return widget.isArabic ? 'معسكر متمركز' : 'Stationed Camp';
    }
    if (march.status == 'returning') {
      return widget.isArabic ? 'عائد إلى المقر' : 'Returning to HQ';
    }
    return widget.isArabic ? 'متجه نحو الهدف' : 'Marching to Target';
  }

  Color _statusAccent(WorldMarch march) {
    if (march.isGathering || march.isCamping) {
      return AppColors.statusSuccess;
    }
    return march.marchType.accentColor;
  }

  @override
  Widget build(BuildContext context) {
    final WorldMarch march = widget.march;
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime nowUtc = _currentServerNowUtc;
    final Duration remaining = march.remainingAt(nowUtc);
    final Color accent = _statusAccent(march);

    final List<UnitOrderEntry> sortedUnits = List<UnitOrderEntry>.from(
      march.units,
    )..sort((UnitOrderEntry a, UnitOrderEntry b) {
        final int byTier = b.tier.compareTo(a.tier);
        return byTier != 0 ? byTier : b.count.compareTo(a.count);
      });

    int totalUnits = 0;
    int totalTroopPower = 0;
    int totalLoad = 0;
    for (final UnitOrderEntry entry in sortedUnits) {
      final UnitTierStats stats =
          CombatCatalog.statsFor(entry.unitType, entry.tier);
      totalUnits += entry.count;
      totalTroopPower += entry.count * stats.power;
      totalLoad += entry.count * stats.loadCapacity;
    }

    int totalHeroPower = 0;
    for (final String key in march.heroKeys) {
      final PlayerHero? ph = _findPlayerHero(key);
      if (ph != null) {
        totalHeroPower += ph.powerScore;
      }
    }
    final int combinedPower = totalTroopPower + totalHeroPower;
    final int estGathered = march.estimatedGatheredAt(nowUtc);

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        decoration: const BoxDecoration(
          color: AppColors.hudPanelDark,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(
            top: BorderSide(color: AppColors.borderGoldDark, width: 1.5),
            left: BorderSide(color: AppColors.borderGoldDark, width: 1.2),
            right: BorderSide(color: AppColors.borderGoldDark, width: 1.2),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderGoldDark.withValues(alpha: 0.7),
                  borderRadius: AppRadii.pillRadius,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(color: accent.withValues(alpha: 0.55)),
                    ),
                    child: Icon(
                      march.isGathering
                          ? LucideIcons.pickaxe
                          : march.isCamping
                              ? LucideIcons.tent
                              : march.marchType.icon,
                      size: 20,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${march.marchType.label(isArabic: isArabic)}: ${march.targetLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            color: AppColors.goldBright,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              _statusLabel(march),
                              style: textTheme.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (!march.isCamping)
                              Text(
                                formatCountdown(remaining, isArabic: isArabic),
                                style: AppTypography.timer.copyWith(
                                  fontSize: 12.5,
                                  color: AppColors.goldBright,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('march_detail_close_button'),
                    tooltip: isArabic ? 'إغلاق' : 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.borderGoldDark),
            Flexible(
              child: SingleChildScrollView(
                padding: AppSpacing.pagePadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _SummaryGrid(
                      isArabic: isArabic,
                      originFormatted: march.origin.formatted,
                      targetFormatted: march.target.formatted,
                      totalUnits: totalUnits,
                      combinedPower: combinedPower,
                      loadOrProgressLabel: march.isGathering
                          ? (isArabic ? 'المُجمّع حالياً' : 'Gathered')
                          : march.lootBundle.total > 0
                              ? (isArabic ? 'الغنائم' : 'Loot')
                              : (isArabic ? 'سعة الحمولة' : 'Load Cap'),
                      loadOrProgressValue: march.isGathering
                          ? '${NumberFormatter.compact(estGathered)} / ${NumberFormatter.compact(march.targetResourceCap)}'
                          : march.lootBundle.total > 0
                              ? NumberFormatter.compact(march.lootBundle.total)
                              : NumberFormatter.compact(totalLoad),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isArabic
                          ? 'الأبطال المرسلون (${march.heroKeys.length})'
                          : 'Assigned Heroes (${march.heroKeys.length})',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (march.heroKeys.isEmpty)
                      KomPanelCard(
                        child: Text(
                          isArabic
                              ? 'لا يوجد أبطال مرافقون في هذه العملية.'
                              : 'No heroes assigned to this march.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      ...march.heroKeys.map((String key) {
                        final HeroDefinition def = HeroCatalog.byKey(key);
                        final PlayerHero? playerHero = _findPlayerHero(key);
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(
                            bottom: AppSpacing.xs,
                          ),
                          child: KomPanelCard(
                            key: Key('march_detail_hero_${def.heroKey}'),
                            startAccentColor: def.rarity.color,
                            child: Row(
                              children: <Widget>[
                                HeroPortraitAvatar(
                                  heroKey: def.heroKey,
                                  size: 50,
                                  isCircular: false,
                                  borderColor: def.rarity.color,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        isArabic ? def.nameAr : def.nameEn,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleSmall?.copyWith(
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isArabic ? def.titleAr : def.titleEn,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: def.rarity.color,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 2,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: <Widget>[
                                          Text(
                                            def.unitClass.label(
                                              isArabic: isArabic,
                                            ),
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          if (playerHero != null)
                                            Text(
                                              isArabic
                                                  ? 'المستوى ${playerHero.level}'
                                                  : 'Lv.${playerHero.level}',
                                              style: AppTypography.tabular(
                                                textTheme.labelSmall!.copyWith(
                                                  color: AppColors.goldBright,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          if (playerHero != null)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: List<Widget>.generate(
                                                playerHero.stars.clamp(1, 5),
                                                (int _) => const Icon(
                                                  Icons.star_rounded,
                                                  size: 13,
                                                  color: AppColors.goldBright,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isArabic
                          ? 'القوات المرسلة (${sortedUnits.length})'
                          : 'Sent Troops (${sortedUnits.length})',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (sortedUnits.isEmpty)
                      KomPanelCard(
                        child: Text(
                          isArabic
                              ? 'لا توجد تفاصيل وحدات مسجلة لهذه العملية.'
                              : 'No troop entries recorded for this march.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      ...sortedUnits.map((UnitOrderEntry entry) {
                        final UnitTierSpec spec = CombatCatalog.tierSpec(
                          entry.unitType,
                          entry.tier,
                        );
                        final UnitTierStats stats = CombatCatalog.statsFor(
                          entry.unitType,
                          entry.tier,
                        );
                        final int stackPower = entry.count * stats.power;
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(
                            bottom: AppSpacing.xs,
                          ),
                          child: KomPanelCard(
                            key: Key(
                              'march_detail_unit_${entry.unitType.key}_t${entry.tier}',
                            ),
                            startAccentColor: entry.unitType.accentColor,
                            child: Row(
                              children: <Widget>[
                                UnitTierAvatar(
                                  unitType: entry.unitType,
                                  tier: entry.tier,
                                  size: 48,
                                  showTierBadge: true,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        spec.localizedName(isArabic: isArabic),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleSmall?.copyWith(
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${entry.unitType.label(isArabic: isArabic)} · T${entry.tier} · ${isArabic ? 'القوة' : 'Power'}: ${NumberFormatter.compact(stackPower)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.tabular(
                                          textTheme.bodySmall!.copyWith(
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Container(
                                  padding:
                                      const EdgeInsetsDirectional.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.bgNightSky,
                                    borderRadius: AppRadii.chipRadius,
                                    border: Border.all(
                                      color: entry.unitType.accentColor
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Text(
                                    '×${NumberFormatter.full(entry.count)}',
                                    style: AppTypography.counterSmall.copyWith(
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    if (widget.onRecall != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      KomPrimaryButton(
                        key: Key('march_detail_recall_${march.id}'),
                        label: isArabic ? 'سحب القوات إلى المقر' : 'Recall Troops',
                        icon: LucideIcons.undo2,
                        isExpanded: true,
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.onRecall!();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({
    required this.isArabic,
    required this.originFormatted,
    required this.targetFormatted,
    required this.totalUnits,
    required this.combinedPower,
    required this.loadOrProgressLabel,
    required this.loadOrProgressValue,
  });

  final bool isArabic;
  final String originFormatted;
  final String targetFormatted;
  final int totalUnits;
  final int combinedPower;
  final String loadOrProgressLabel;
  final String loadOrProgressValue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.bgNightSky.withValues(alpha: 0.72),
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: AppColors.borderGoldDark.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricTile(
                  label: isArabic ? 'المسار' : 'Route',
                  value: '$originFormatted → $targetFormatted',
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _MetricTile(
                  label: isArabic ? 'إجمالي الجنود' : 'Total Troops',
                  value: NumberFormatter.full(totalUnits),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricTile(
                  label: isArabic ? 'إجمالي القوة' : 'Total Power',
                  value: NumberFormatter.compact(combinedPower),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _MetricTile(
                  label: loadOrProgressLabel,
                  value: loadOrProgressValue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.hudPanelElevated.withValues(alpha: 0.55),
        borderRadius: AppRadii.chipRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabular(
              textTheme.labelLarge!.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
