import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/aaa_popup_frame.dart';
import 'package:kom/features/quests/application/daily_quests_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class DailyQuestsSheet extends ConsumerStatefulWidget {
  const DailyQuestsSheet({
    required this.isArabic,
    required this.onNavigateAction,
    super.key,
  });

  final bool isArabic;
  final void Function(String navAction) onNavigateAction;

  static Future<void> show(
    BuildContext context, {
    required bool isArabic,
    required void Function(String navAction) onNavigateAction,
  }) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext _) => DailyQuestsSheet(
        isArabic: isArabic,
        onNavigateAction: onNavigateAction,
      ),
    );
  }

  @override
  ConsumerState<DailyQuestsSheet> createState() => _DailyQuestsSheetState();
}

class _DailyQuestsSheetState extends ConsumerState<DailyQuestsSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(dailyQuestsProvider.notifier).refresh());
      }
    });
  }

  String _itemLabel(String key) {
    return switch (key) {
      'speedup_15m' => 'مسرّع 15د',
      'speedup_train_15m' => 'مسرّع تدريب 15د',
      'speedup_60m' => 'مسرّع 60د',
      'hero_shard_generic' => 'شظية بطل',
      'hero_recruit_ticket' => 'مفتاح تجنيد',
      _ => key,
    };
  }

  IconData _questIcon(String navAction) {
    return switch (navAction) {
      'upgrade_building' => LucideIcons.hammer,
      'open_heroes' => LucideIcons.userPlus,
      'watch_ad' => LucideIcons.clapperboard,
      'train_infantry' => LucideIcons.shield,
      'train_snipers' => LucideIcons.crosshair,
      'train_war_machines' => LucideIcons.rocket,
      'train_cargo' => LucideIcons.truck,
      'collect_resources' => LucideIcons.coins,
      'send_ally_supply' => LucideIcons.handshake,
      'attack_rebels' => LucideIcons.swords,
      _ => LucideIcons.scrollText,
    };
  }

  String _chestRewardsHint(int pts) {
    return switch (pts) {
      40 => '25 ذهب • 100K كاش • 2× مسرّع 15د',
      80 => '40 ذهب • 200K كاش • 1× مسرّع 60د • 2 شظية',
      120 => '65 ذهب • 350K كاش • 2× مسرّع 60د • مفتاح تجنيد',
      160 => '100 ذهب • 500K كاش • 2× مسرّع 60د • 2 مفتاح • 3 شظايا',
      _ => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final DailyQuestsState st = ref.watch(dailyQuestsProvider);
    final List<DailyQuestItem> sorted = List<DailyQuestItem>.from(st.quests)
      ..sort((DailyQuestItem a, DailyQuestItem b) {
        int rank(DailyQuestItem q) {
          if (q.canClaim) return 0;
          if (!q.claimed) return 1;
          return 2;
        }
        return rank(a).compareTo(rank(b));
      });

    return AaaPopupFrame(
      title: widget.isArabic ? 'المهام اليومية' : 'Daily Quests',
      maxWidth: 480,
      onClose: () => Navigator.of(context).pop(),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. Daily Activity Chests Strip
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF1D2C49), Color(0xFF0E1626)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.goldPrimary.withValues(alpha: 0.65),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      const Row(
                        children: <Widget>[
                          Icon(LucideIcons.flame, color: AppColors.goldBright, size: 16),
                          SizedBox(width: 6),
                          Text(
                            'نقاط النشاط اليومي',
                            style: TextStyle(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w900,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${st.totalPoints} / ${st.maxPoints}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (st.totalPoints / st.maxPoints).clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: const Color(0xFF0A101C),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.goldBright,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: DailyQuestsState.chestMilestones.map((int pts) {
                      final bool claimed = st.claimedChests.contains(pts);
                      final bool ready = st.totalPoints >= pts && !claimed;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            onTap: st.isSubmitting
                                ? null
                                : () async {
                                    if (!ready) {
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              claimed
                                                  ? 'تم استلام صندوق $pts نقطة اليوم.'
                                                  : 'صندوق $pts نقطة: ${_chestRewardsHint(pts)}',
                                            ),
                                          ),
                                        );
                                      return;
                                    }
                                    final String msg = await ref
                                        .read(dailyQuestsProvider.notifier)
                                        .claimChest(pts);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(SnackBar(content: Text(msg)));
                                  },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: claimed
                                    ? const Color(0xFF152033)
                                    : ready
                                        ? const Color(0xFF144526)
                                        : const Color(0xFF0C1322),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: claimed
                                      ? const Color(0xFF334155)
                                      : ready
                                          ? const Color(0xFF22C55E)
                                          : const Color(0xFF7B5D2E),
                                  width: ready ? 1.5 : 1,
                                ),
                              ),
                              child: Column(
                                children: <Widget>[
                                  Icon(
                                    claimed
                                        ? LucideIcons.check
                                        : LucideIcons.gift,
                                    size: 17,
                                    color: claimed
                                        ? Colors.white38
                                        : ready
                                            ? const Color(0xFF4ADE80)
                                            : AppColors.goldBright,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    claimed ? 'تم' : '$pts نقطة',
                                    style: TextStyle(
                                      color: claimed
                                          ? Colors.white38
                                          : ready
                                              ? const Color(0xFF86EFAC)
                                              : Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 2. Scrollable Daily Quests List
            Flexible(
              child: st.isLoading && sorted.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: AppColors.goldBright,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: sorted.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 7),
                      itemBuilder: (BuildContext _, int i) {
                        final DailyQuestItem q = sorted[i];
                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: q.claimed
                                ? const Color(0xFF0C121D)
                                : const Color(0xFF131D30),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: q.canClaim
                                  ? const Color(0xFF22C55E)
                                  : q.claimed
                                      ? const Color(0xFF1F2A3E)
                                      : const Color(0xFF33476A),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0B1322),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: q.canClaim
                                        ? const Color(0xFF22C55E)
                                        : AppColors.goldPrimary.withValues(alpha: 0.6),
                                  ),
                                ),
                                child: Icon(
                                  _questIcon(q.navAction),
                                  size: 18,
                                  color: q.claimed
                                      ? Colors.white38
                                      : AppColors.goldBright,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            q.titleAr,
                                            style: TextStyle(
                                              color: q.claimed
                                                  ? Colors.white54
                                                  : Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '+${q.points}★',
                                          style: const TextStyle(
                                            color: AppColors.goldBright,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${q.rewardBullion} ذهب • ${NumberFormatter.compact(q.rewardCash)} كاش${q.rewardItemQty > 0 ? ' • ${q.rewardItemQty}× ${_itemLabel(q.rewardItemKey)}' : ''}',
                                      style: const TextStyle(
                                        color: Color(0xFFB8C7E0),
                                        fontSize: 10,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(99),
                                            child: LinearProgressIndicator(
                                              value: q.ratio,
                                              minHeight: 5,
                                              backgroundColor: const Color(0xFF090F1A),
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                q.isCompleted
                                                    ? const Color(0xFF22C55E)
                                                    : AppColors.goldPrimary,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${NumberFormatter.compact(q.progress)}/${NumberFormatter.compact(q.target)}',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (q.claimed)
                                const Icon(
                                  LucideIcons.check,
                                  color: Color(0xFF22C55E),
                                  size: 20,
                                )
                              else if (q.canClaim)
                                ElevatedButton(
                                  onPressed: st.isSubmitting
                                      ? null
                                      : () async {
                                          final String msg = await ref
                                              .read(dailyQuestsProvider.notifier)
                                              .claimQuest(q.questKey);
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              SnackBar(content: Text(msg)),
                                            );
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF16A34A),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    minimumSize: const Size(60, 32),
                                  ),
                                  child: const Text(
                                    'استلام',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                )
                              else
                                OutlinedButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onNavigateAction(q.navAction);
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.goldBright,
                                    side: const BorderSide(
                                      color: AppColors.goldPrimary,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    minimumSize: const Size(60, 32),
                                  ),
                                  child: const Text(
                                    'انتقال',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
