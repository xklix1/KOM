import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/quests/application/daily_quests_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Full AAA Painted Daily Quests Window (backed by daily_quests_template.jpg,
/// painted treasure chests, painted bag reward icons, and beveled metallic buttons).
class DailyQuestsSheet extends ConsumerStatefulWidget {
  const DailyQuestsSheet({
    required this.isArabic,
    required this.onNavigateAction,
    super.key,
  });

  final bool isArabic;
  final void Function(String navAction) onNavigateAction;

  static const String templateAsset = 'assets/images/ui/daily_quests_template.jpg';
  static const String chestAsset = 'assets/images/ui/quest_chest_icon.png';

  static Future<void> show(
    BuildContext context, {
    required bool isArabic,
    required void Function(String navAction) onNavigateAction,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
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

  String _questAsset(String navAction, String itemKey) {
    return switch (navAction) {
      'open_heroes' => 'assets/images/bag/hero_recruit_ticket.png',
      'watch_ad' => 'assets/images/ui/hud_free_gold_ad_icon.png',
      'train_infantry' => 'assets/images/bag/speedup_train_15m.png',
      'train_snipers' => 'assets/images/bag/speedup_train_15m.png',
      'train_war_machines' => 'assets/images/bag/speedup_train_15m.png',
      'train_cargo' => 'assets/images/bag/speedup_train_15m.png',
      'attack_rebels' => 'assets/images/bag/atk_boost_15_8h.png',
      'send_ally_supply' => 'assets/images/bag/gather_boost_50_8h.png',
      _ => itemKey.isNotEmpty
          ? 'assets/images/bag/$itemKey.png'
          : 'assets/images/bag/speedup_15m.png',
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

    final Size sz = MediaQuery.sizeOf(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: sz.height * 0.86,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // AAA Painted Full-Screen Template Background
              Image.asset(
                DailyQuestsSheet.templateAsset,
                fit: BoxFit.fill,
                errorBuilder: (_, _, _) => const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[Color(0xFF14233F), Color(0xFF0A1120)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.goldBright, width: 1.8),
                  color: const Color(0x55060D1A),
                ),
              ),

              // Foreground Content
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Top Ornate Header Row
                    Row(
                      children: <Widget>[
                        const SizedBox(width: 34),
                        Expanded(
                          child: Text(
                            widget.isArabic ? 'المهام اليومية' : 'Daily Quests',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFFFF2C6),
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              shadows: <Shadow>[
                                Shadow(color: Colors.black, blurRadius: 8),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.of(context).pop(),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: <Color>[
                                  Color(0xFF8B1D1D),
                                  Color(0xFF4A0D0D),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.goldBright),
                            ),
                            child: const Icon(
                              LucideIcons.x,
                              color: Color(0xFFFFF2C6),
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Painted Daily Activity Chests Showcase Shelf
                    Container(
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: <Color>[Color(0xDD1A2C4D), Color(0xDD0C1527)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.goldPrimary.withValues(alpha: 0.85),
                          width: 1.3,
                        ),
                      ),
                      child: Column(
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              const Text(
                                '🔥 صناديق النشاط اليومي',
                                style: TextStyle(
                                  color: AppColors.goldBright,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A1220),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: AppColors.goldPrimary),
                                ),
                                child: Text(
                                  '${st.totalPoints} / ${st.maxPoints}',
                                  style: const TextStyle(
                                    color: AppColors.goldBright,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: (st.totalPoints / st.maxPoints)
                                  .clamp(0.0, 1.0),
                              minHeight: 8,
                              backgroundColor: const Color(0xFF080E1A),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppColors.goldBright,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: DailyQuestsState.chestMilestones
                                .map((int pts) {
                              final bool claimed =
                                  st.claimedChests.contains(pts);
                              final bool ready =
                                  st.totalPoints >= pts && !claimed;
                              return Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 3),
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
                                                .read(
                                                  dailyQuestsProvider.notifier,
                                                )
                                                .claimChest(pts);
                                            if (!context.mounted) return;
                                            ScaffoldMessenger.of(context)
                                              ..hideCurrentSnackBar()
                                              ..showSnackBar(
                                                SnackBar(content: Text(msg)),
                                              );
                                          },
                                    borderRadius: BorderRadius.circular(11),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: claimed
                                              ? const <Color>[
                                                  Color(0xFF101829),
                                                  Color(0xFF0A101C),
                                                ]
                                              : ready
                                                  ? const <Color>[
                                                      Color(0xFF165B33),
                                                      Color(0xFF0C2E1B),
                                                    ]
                                                  : const <Color>[
                                                      Color(0xFF182846),
                                                      Color(0xFF0D1629),
                                                    ],
                                        ),
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                          color: claimed
                                              ? const Color(0xFF283752)
                                              : ready
                                                  ? const Color(0xFF4ADE80)
                                                  : AppColors.goldPrimary,
                                          width: ready ? 1.6 : 1.1,
                                        ),
                                      ),
                                      child: Column(
                                        children: <Widget>[
                                          Opacity(
                                            opacity: claimed ? 0.35 : 1.0,
                                            child: SizedBox(
                                              width: 34,
                                              height: 34,
                                              child: Image.asset(
                                                DailyQuestsSheet.chestAsset,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, _, _) => Icon(
                                                  LucideIcons.gift,
                                                  size: 22,
                                                  color: ready
                                                      ? const Color(0xFF4ADE80)
                                                      : AppColors.goldBright,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            claimed ? 'تم ✓' : '$pts نقطة',
                                            style: TextStyle(
                                              color: claimed
                                                  ? Colors.white54
                                                  : ready
                                                      ? const Color(0xFF86EFAC)
                                                      : const Color(0xFFFFEEB8),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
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

                    // Scrollable AAA Quest Rows
                    Expanded(
                      child: st.isLoading && sorted.isEmpty
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.goldBright,
                              ),
                            )
                          : ListView.separated(
                              itemCount: sorted.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (BuildContext _, int i) {
                                final DailyQuestItem q = sorted[i];
                                return Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: q.claimed
                                          ? const <Color>[
                                              Color(0xBB0A111D),
                                              Color(0xBB070C15),
                                            ]
                                          : const <Color>[
                                              Color(0xE0162745),
                                              Color(0xE00C172C),
                                            ],
                                    ),
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: q.canClaim
                                          ? const Color(0xFF4ADE80)
                                          : q.claimed
                                              ? const Color(0xFF202D44)
                                              : const Color(0xFF8C6D32),
                                      width: q.canClaim ? 1.5 : 1.1,
                                    ),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      // Painted Quest Icon Plaque
                                      Container(
                                        width: 44,
                                        height: 44,
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF091120),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: q.canClaim
                                                ? const Color(0xFF4ADE80)
                                                : AppColors.goldBright,
                                            width: 1.2,
                                          ),
                                        ),
                                        child: Image.asset(
                                          _questAsset(
                                            q.navAction,
                                            q.rewardItemKey,
                                          ),
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, _, _) => const Icon(
                                            LucideIcons.scrollText,
                                            color: AppColors.goldBright,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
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
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 1.5,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFF2B200B,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      99,
                                                    ),
                                                    border: Border.all(
                                                      color:
                                                          AppColors.goldPrimary,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    '+${q.points}★',
                                                    style: const TextStyle(
                                                      color:
                                                          AppColors.goldBright,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '🪙 ${q.rewardBullion} ذهب  •  ${NumberFormatter.compact(q.rewardCash)} كاش${q.rewardItemQty > 0 ? '  •  ${q.rewardItemQty}× ${_itemLabel(q.rewardItemKey)}' : ''}',
                                              style: const TextStyle(
                                                color: Color(0xFFD0DFF5),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            Row(
                                              children: <Widget>[
                                                Expanded(
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      99,
                                                    ),
                                                    child:
                                                        LinearProgressIndicator(
                                                      value: q.ratio,
                                                      minHeight: 6,
                                                      backgroundColor:
                                                          const Color(
                                                        0xFF070D18,
                                                      ),
                                                      valueColor:
                                                          AlwaysStoppedAnimation<
                                                              Color>(
                                                        q.isCompleted
                                                            ? const Color(
                                                                0xFF4ADE80,
                                                              )
                                                            : AppColors
                                                                .goldBright,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  '${NumberFormatter.compact(q.progress)}/${NumberFormatter.compact(q.target)}',
                                                  style: const TextStyle(
                                                    color: Color(0xFFFFEEB8),
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w800,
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
                                          color: Color(0xFF4ADE80),
                                          size: 22,
                                        )
                                      else if (q.canClaim)
                                        _QuestBeveledBtn(
                                          label: 'استلام',
                                          isGreen: true,
                                          onTap: st.isSubmitting
                                              ? null
                                              : () async {
                                                  final String msg = await ref
                                                      .read(
                                                        dailyQuestsProvider
                                                            .notifier,
                                                      )
                                                      .claimQuest(q.questKey);
                                                  if (!context.mounted) return;
                                                  ScaffoldMessenger.of(context)
                                                    ..hideCurrentSnackBar()
                                                    ..showSnackBar(
                                                      SnackBar(
                                                        content: Text(msg),
                                                      ),
                                                    );
                                                },
                                        )
                                      else
                                        _QuestBeveledBtn(
                                          label: 'انتقال',
                                          isGreen: false,
                                          onTap: () {
                                            Navigator.of(context).pop();
                                            widget.onNavigateAction(
                                              q.navAction,
                                            );
                                          },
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
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestBeveledBtn extends StatelessWidget {
  const _QuestBeveledBtn({
    required this.label,
    required this.isGreen,
    required this.onTap,
  });

  final String label;
  final bool isGreen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        constraints: const BoxConstraints(minWidth: 66),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isGreen
                ? const <Color>[
                    Color(0xFF4ADE80),
                    Color(0xFF16A34A),
                    Color(0xFF14532D),
                  ]
                : const <Color>[
                    Color(0xFFF6D97C),
                    Color(0xFFC9952C),
                    Color(0xFF8C5D11),
                  ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isGreen ? const Color(0xFFBBF7D0) : const Color(0xFFFFF3C4),
            width: 1.2,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x88000000),
              blurRadius: 5,
              offset: Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isGreen ? Colors.white : const Color(0xFF1D1203),
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
