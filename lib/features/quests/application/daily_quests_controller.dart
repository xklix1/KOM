import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DailyQuestItem {
  const DailyQuestItem({
    required this.questKey,
    required this.titleAr,
    required this.progress,
    required this.target,
    required this.points,
    required this.claimed,
    required this.rewardBullion,
    required this.rewardCash,
    required this.rewardItemKey,
    required this.rewardItemQty,
    required this.navAction,
  });

  factory DailyQuestItem.fromJson(Map<String, dynamic> j) {
    return DailyQuestItem(
      questKey: (j['quest_key'] ?? '').toString(),
      titleAr: (j['title_ar'] ?? '').toString(),
      progress: (j['progress'] as num?)?.toInt() ?? 0,
      target: (j['target'] as num?)?.toInt() ?? 1,
      points: (j['points'] as num?)?.toInt() ?? 10,
      claimed: j['claimed'] == true,
      rewardBullion: (j['reward_bullion'] as num?)?.toInt() ?? 0,
      rewardCash: (j['reward_cash'] as num?)?.toInt() ?? 0,
      rewardItemKey: (j['reward_item_key'] ?? '').toString(),
      rewardItemQty: (j['reward_item_qty'] as num?)?.toInt() ?? 0,
      navAction: (j['nav_action'] ?? '').toString(),
    );
  }

  final String questKey;
  final String titleAr;
  final int progress;
  final int target;
  final int points;
  final bool claimed;
  final int rewardBullion;
  final int rewardCash;
  final String rewardItemKey;
  final int rewardItemQty;
  final String navAction;

  bool get isCompleted => progress >= target;
  bool get canClaim => isCompleted && !claimed;
  double get ratio => target <= 0 ? 0 : (progress / target).clamp(0.0, 1.0);
}

class DailyQuestsState {
  const DailyQuestsState({
    this.quests = const <DailyQuestItem>[],
    this.totalPoints = 0,
    this.maxPoints = 160,
    this.claimedChests = const <int>[],
    this.isLoading = false,
    this.isSubmitting = false,
  });

  final List<DailyQuestItem> quests;
  final int totalPoints;
  final int maxPoints;
  final List<int> claimedChests;
  final bool isLoading;
  final bool isSubmitting;

  static const List<int> chestMilestones = <int>[40, 80, 120, 160];

  int get claimableCount {
    final int qCount = quests.where((DailyQuestItem q) => q.canClaim).length;
    final int cCount = chestMilestones
        .where((int m) => totalPoints >= m && !claimedChests.contains(m))
        .length;
    return qCount + cCount;
  }

  DailyQuestsState copyWith({
    List<DailyQuestItem>? quests,
    int? totalPoints,
    int? maxPoints,
    List<int>? claimedChests,
    bool? isLoading,
    bool? isSubmitting,
  }) {
    return DailyQuestsState(
      quests: quests ?? this.quests,
      totalPoints: totalPoints ?? this.totalPoints,
      maxPoints: maxPoints ?? this.maxPoints,
      claimedChests: claimedChests ?? this.claimedChests,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}

class DailyQuestsController extends Notifier<DailyQuestsState> {
  @override
  DailyQuestsState build() => const DailyQuestsState();

  SupabaseClient? _safeClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> refresh() async {
    final SupabaseClient? client = _safeClient();
    if (client == null || client.auth.currentUser == null) return;
    state = state.copyWith(isLoading: true);
    try {
      final dynamic res = await client.rpc<dynamic>('get_daily_quests_state');
      if (res is Map<String, dynamic>) {
        final List<dynamic> rawQuests =
            (res['quests'] as List<dynamic>?) ?? const <dynamic>[];
        final List<DailyQuestItem> parsed = rawQuests
            .whereType<Map<String, dynamic>>()
            .map(DailyQuestItem.fromJson)
            .toList();
        final List<int> chests = ((res['claimed_chests'] as List<dynamic>?) ??
                const <dynamic>[])
            .map((dynamic e) => (e as num?)?.toInt() ?? 0)
            .where((int e) => e > 0)
            .toList();
        state = state.copyWith(
          quests: parsed,
          totalPoints: (res['total_points'] as num?)?.toInt() ?? 0,
          maxPoints: (res['max_points'] as num?)?.toInt() ?? 160,
          claimedChests: chests,
          isLoading: false,
        );
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<String> claimQuest(String questKey) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return 'غير متصل بالسيرفر حالياً.';
    state = state.copyWith(isSubmitting: true);
    try {
      final dynamic res = await client.rpc<dynamic>(
        'claim_daily_quest',
        params: <String, dynamic>{'p_quest_key': questKey},
      );
      await refresh();
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      final int pts = res is Map ? ((res['points_awarded'] as num?)?.toInt() ?? 0) : 0;
      final int gold = res is Map ? ((res['bullion_awarded'] as num?)?.toInt() ?? 0) : 0;
      state = state.copyWith(isSubmitting: false);
      return '✅ تم استلام مكافأة المهمة! (+$gold ذهب، +$pts نقطة نشاط)';
    } catch (e) {
      state = state.copyWith(isSubmitting: false);
      if (e is PostgrestException) return e.message;
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<String> claimChest(int milestonePoints) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return 'غير متصل بالسيرفر حالياً.';
    state = state.copyWith(isSubmitting: true);
    try {
      final dynamic res = await client.rpc<dynamic>(
        'claim_daily_activity_chest',
        params: <String, dynamic>{'p_milestone_points': milestonePoints},
      );
      await refresh();
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      final int gold = res is Map ? ((res['bullion_awarded'] as num?)?.toInt() ?? 0) : 0;
      state = state.copyWith(isSubmitting: false);
      return '🎁 تم فتح صندوق النشاط ($milestonePoints نقطة)! (+$gold ذهب وهدايا)';
    } catch (e) {
      state = state.copyWith(isSubmitting: false);
      if (e is PostgrestException) return e.message;
      return e.toString().replaceFirst('Exception: ', '');
    }
  }
}

final NotifierProvider<DailyQuestsController, DailyQuestsState>
    dailyQuestsProvider =
    NotifierProvider<DailyQuestsController, DailyQuestsState>(
  DailyQuestsController.new,
);
