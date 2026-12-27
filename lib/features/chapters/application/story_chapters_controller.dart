import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChapterMissionItem {
  const ChapterMissionItem({
    required this.missionKey,
    required this.titleAr,
    required this.guideTextAr,
    required this.progress,
    required this.target,
    required this.claimed,
    required this.rewardBullion,
    required this.rewardCash,
    required this.rewardItemKey,
    required this.rewardItemQty,
    required this.navAction,
    required this.swordTarget,
  });

  factory ChapterMissionItem.fromJson(Map<String, dynamic> j) {
    return ChapterMissionItem(
      missionKey: (j['mission_key'] ?? '').toString(),
      titleAr: (j['title_ar'] ?? '').toString(),
      guideTextAr: (j['guide_text_ar'] ?? '').toString(),
      progress: (j['progress'] as num?)?.toInt() ?? 0,
      target: (j['target'] as num?)?.toInt() ?? 1,
      claimed: j['claimed'] == true,
      rewardBullion: (j['reward_bullion'] as num?)?.toInt() ?? 0,
      rewardCash: (j['reward_cash'] as num?)?.toInt() ?? 0,
      rewardItemKey: (j['reward_item_key'] ?? '').toString(),
      rewardItemQty: (j['reward_item_qty'] as num?)?.toInt() ?? 0,
      navAction: (j['nav_action'] ?? '').toString(),
      swordTarget: (j['sword_target'] ?? 'hq_center').toString(),
    );
  }

  final String missionKey;
  final String titleAr;
  final String guideTextAr;
  final int progress;
  final int target;
  final bool claimed;
  final int rewardBullion;
  final int rewardCash;
  final String rewardItemKey;
  final int rewardItemQty;
  final String navAction;
  final String swordTarget;

  bool get isCompleted => progress >= target;
  bool get canClaim => isCompleted && !claimed;
  double get ratio => target <= 0 ? 0 : (progress / target).clamp(0.0, 1.0);
}

class StoryChaptersState {
  const StoryChaptersState({
    this.loaded = false,
    this.isLoading = false,
    this.isSubmitting = false,
    this.currentChapter = 1,
    this.chapterTitleAr = 'الفصل 1: فجر الإمبراطورية',
    this.grandRewardAr = '',
    this.ftueWelcomeSeen = true,
    this.isMandatoryChapter = false,
    this.allChaptersCompleted = false,
    this.claimedMissionsCount = 0,
    this.totalMissionsCount = 6,
    this.canClaimChapterReward = false,
    this.missions = const <ChapterMissionItem>[],
    this.isPanelExpanded = false,
    this.showSwordGuide = false,
    this.activeSwordTarget,
    this.activeGuideMessage,
  });

  final bool loaded;
  final bool isLoading;
  final bool isSubmitting;
  final int currentChapter;
  final String chapterTitleAr;
  final String grandRewardAr;
  final bool ftueWelcomeSeen;
  final bool isMandatoryChapter;
  final bool allChaptersCompleted;
  final int claimedMissionsCount;
  final int totalMissionsCount;
  final bool canClaimChapterReward;
  final List<ChapterMissionItem> missions;
  final bool isPanelExpanded;
  final bool showSwordGuide;
  final String? activeSwordTarget;
  final String? activeGuideMessage;

  ChapterMissionItem? get nextPendingMission {
    for (final ChapterMissionItem m in missions) {
      if (!m.claimed) return m;
    }
    return null;
  }

  int get claimableCount {
    final int mCount = missions.where((ChapterMissionItem m) => m.canClaim).length;
    return mCount + (canClaimChapterReward ? 1 : 0);
  }

  StoryChaptersState copyWith({
    bool? loaded,
    bool? isLoading,
    bool? isSubmitting,
    int? currentChapter,
    String? chapterTitleAr,
    String? grandRewardAr,
    bool? ftueWelcomeSeen,
    bool? isMandatoryChapter,
    bool? allChaptersCompleted,
    int? claimedMissionsCount,
    int? totalMissionsCount,
    bool? canClaimChapterReward,
    List<ChapterMissionItem>? missions,
    bool? isPanelExpanded,
    bool? showSwordGuide,
    String? activeSwordTarget,
    String? activeGuideMessage,
    bool clearSwordGuide = false,
  }) {
    return StoryChaptersState(
      loaded: loaded ?? this.loaded,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      currentChapter: currentChapter ?? this.currentChapter,
      chapterTitleAr: chapterTitleAr ?? this.chapterTitleAr,
      grandRewardAr: grandRewardAr ?? this.grandRewardAr,
      ftueWelcomeSeen: ftueWelcomeSeen ?? this.ftueWelcomeSeen,
      isMandatoryChapter: isMandatoryChapter ?? this.isMandatoryChapter,
      allChaptersCompleted: allChaptersCompleted ?? this.allChaptersCompleted,
      claimedMissionsCount: claimedMissionsCount ?? this.claimedMissionsCount,
      totalMissionsCount: totalMissionsCount ?? this.totalMissionsCount,
      canClaimChapterReward:
          canClaimChapterReward ?? this.canClaimChapterReward,
      missions: missions ?? this.missions,
      isPanelExpanded: isPanelExpanded ?? this.isPanelExpanded,
      showSwordGuide:
          clearSwordGuide ? false : (showSwordGuide ?? this.showSwordGuide),
      activeSwordTarget: clearSwordGuide
          ? null
          : (activeSwordTarget ?? this.activeSwordTarget),
      activeGuideMessage: clearSwordGuide
          ? null
          : (activeGuideMessage ?? this.activeGuideMessage),
    );
  }
}

class StoryChaptersController extends Notifier<StoryChaptersState> {
  @override
  StoryChaptersState build() => const StoryChaptersState();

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
      final dynamic res = await client.rpc<dynamic>('get_story_chapters_state');
      if (res is Map<String, dynamic>) {
        final List<ChapterMissionItem> parsed =
            ((res['missions'] as List<dynamic>?) ?? const <dynamic>[])
                .whereType<Map<String, dynamic>>()
                .map(ChapterMissionItem.fromJson)
                .toList();
        final bool isMandatory = res['is_mandatory_chapter'] == true;
        final bool welcomeSeen = res['ftue_welcome_seen'] == true;
        final bool wasLoaded = state.loaded;

        // On first load of mandatory Chapter 1, auto-open panel after welcome.
        final bool expanded = !wasLoaded
            ? (isMandatory && welcomeSeen)
            : (isMandatory ? state.isPanelExpanded : state.isPanelExpanded);

        state = state.copyWith(
          loaded: true,
          isLoading: false,
          currentChapter: (res['current_chapter'] as num?)?.toInt() ?? 1,
          chapterTitleAr: (res['chapter_title_ar'] ?? '').toString(),
          grandRewardAr: (res['grand_reward_ar'] ?? '').toString(),
          ftueWelcomeSeen: welcomeSeen,
          isMandatoryChapter: isMandatory,
          allChaptersCompleted: res['all_chapters_completed'] == true,
          claimedMissionsCount:
              (res['claimed_missions_count'] as num?)?.toInt() ?? 0,
          totalMissionsCount:
              (res['total_missions_count'] as num?)?.toInt() ?? parsed.length,
          canClaimChapterReward: res['can_claim_chapter_reward'] == true,
          missions: parsed,
          isPanelExpanded: expanded,
        );
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  void togglePanelExpanded() {
    final bool nextExpanded = !state.isPanelExpanded;
    state = state.copyWith(isPanelExpanded: nextExpanded);
    if (nextExpanded) {
      unawaited(refresh());
    }
  }

  void setPanelExpanded(bool expanded) {
    state = state.copyWith(isPanelExpanded: expanded);
    if (expanded) {
      unawaited(refresh());
    }
  }

  void startSwordGuideForMission(ChapterMissionItem mission) {
    state = state.copyWith(
      isPanelExpanded: false,
      showSwordGuide: true,
      activeSwordTarget: mission.swordTarget,
      activeGuideMessage: mission.guideTextAr,
    );
  }

  void clearSwordGuide() {
    state = state.copyWith(clearSwordGuide: true);
  }

  Future<void> completeWelcomeBriefing() async {
    final ChapterMissionItem? first = state.nextPendingMission;
    state = state.copyWith(
      ftueWelcomeSeen: true,
      isPanelExpanded: first == null,
      showSwordGuide: first != null && !first.canClaim,
      activeSwordTarget: first?.swordTarget,
      activeGuideMessage: first?.guideTextAr,
    );
    final SupabaseClient? client = _safeClient();
    if (client != null && client.auth.currentUser != null) {
      try {
        await client.rpc<dynamic>('mark_ftue_welcome_seen');
      } catch (_) {}
    }
  }

  Future<void> markAvatarCustomizedBestEffort() async {
    final SupabaseClient? client = _safeClient();
    if (client == null || client.auth.currentUser == null) return;
    try {
      await client.rpc<dynamic>('mark_chapter_avatar_customized');
      unawaited(refresh());
    } catch (_) {}
  }

  Future<String> claimMission(ChapterMissionItem mission) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return 'غير متصل بالسيرفر حالياً.';
    state = state.copyWith(isSubmitting: true);
    try {
      final dynamic res = await client.rpc<dynamic>(
        'claim_chapter_mission',
        params: <String, dynamic>{
          'p_chapter_no': state.currentChapter,
          'p_mission_key': mission.missionKey,
        },
      );
      await refresh();
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      final int gold =
          res is Map ? ((res['bullion_awarded'] as num?)?.toInt() ?? 0) : 0;
      state = state.copyWith(isSubmitting: false);
      return '✅ تم استلام مكافأة المهمة! (+$gold ذهب وهدايا)';
    } catch (e) {
      state = state.copyWith(isSubmitting: false);
      if (e is PostgrestException) return e.message;
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<String> claimChapterCompletion() async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return 'غير متصل بالسيرفر حالياً.';
    final int chNo = state.currentChapter;
    state = state.copyWith(isSubmitting: true);
    try {
      final dynamic res = await client.rpc<dynamic>(
        'claim_chapter_completion',
        params: <String, dynamic>{'p_chapter_no': chNo},
      );
      await refresh();
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      final int gold =
          res is Map ? ((res['bullion_awarded'] as num?)?.toInt() ?? 0) : 0;
      state = state.copyWith(
        isSubmitting: false,
        isPanelExpanded: false,
        clearSwordGuide: true,
      );
      return '👑 مبروك إكمال الفصل $chNo! تم استلام الجائزة الكبرى (+$gold ذهب وهدايا)!';
    } catch (e) {
      state = state.copyWith(isSubmitting: false);
      if (e is PostgrestException) return e.message;
      return e.toString().replaceFirst('Exception: ', '');
    }
  }
}

final NotifierProvider<StoryChaptersController, StoryChaptersState>
    storyChaptersProvider =
    NotifierProvider<StoryChaptersController, StoryChaptersState>(
  StoryChaptersController.new,
);
