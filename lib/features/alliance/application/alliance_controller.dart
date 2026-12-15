import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/alliance/data/alliance_repository.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/alliance/domain/sovereign_projects.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';

class AllianceState {
  const AllianceState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.submittingProjectKey,
    this.isOffline = false,
    this.profile,
    this.myAlliance,
    this.members = const <AllianceMember>[],
    this.directory = const <AllianceInfo>[],
    this.projectConfigs = SovereignProjectCatalog.defaults,
    this.projects = const <String, AllianceSovereignProject>{},
    this.contributions = const <String, List<SovereignProjectContribution>>{},
    this.globalConfig = EconomyGlobalConfig.defaults,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isSubmitting;
  final String? submittingProjectKey;
  final bool isOffline;
  final PlayerProfile? profile;
  final AllianceInfo? myAlliance;
  final List<AllianceMember> members;
  final List<AllianceInfo> directory;
  final List<SovereignProjectConfig> projectConfigs;
  final Map<String, AllianceSovereignProject> projects;
  final Map<String, List<SovereignProjectContribution>> contributions;
  final EconomyGlobalConfig globalConfig;
  final String? errorMessage;
  final String? feedbackMessage;

  AllianceState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? submittingProjectKey,
    bool clearSubmittingProjectKey = false,
    bool? isOffline,
    PlayerProfile? profile,
    AllianceInfo? myAlliance,
    bool clearMyAlliance = false,
    List<AllianceMember>? members,
    List<AllianceInfo>? directory,
    List<SovereignProjectConfig>? projectConfigs,
    Map<String, AllianceSovereignProject>? projects,
    Map<String, List<SovereignProjectContribution>>? contributions,
    EconomyGlobalConfig? globalConfig,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return AllianceState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submittingProjectKey: clearSubmittingProjectKey
          ? null
          : (submittingProjectKey ?? this.submittingProjectKey),
      isOffline: isOffline ?? this.isOffline,
      profile: profile ?? this.profile,
      myAlliance: clearMyAlliance ? null : (myAlliance ?? this.myAlliance),
      members: members ?? this.members,
      directory: directory ?? this.directory,
      projectConfigs: projectConfigs ?? this.projectConfigs,
      projects: projects ?? this.projects,
      contributions: contributions ?? this.contributions,
      globalConfig: globalConfig ?? this.globalConfig,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

class AllianceController extends StateNotifier<AllianceState> {
  AllianceController({
    required this._repository,
    required this._serverTimeSync,
    this._onProfileUpdated,
  }) : super(const AllianceState());

  final AllianceRepository? _repository;
  final ServerTimeSync _serverTimeSync;
  final ValueChanged<PlayerProfile>? _onProfileUpdated;

  StreamSubscription<void>? _realtimeSubscription;
  String? _activeUserId;
  String? _watchedAllianceId;
  PlayerProfile? _fallbackProfile;
  bool _isInitializing = false;

  Future<void> initializeAlliance({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;
    _fallbackProfile = fallbackProfile;

    final AllianceRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        profile: fallbackProfile,
        errorMessage: 'اتصال الخادم غير مهيأ لتشغيل نظام التحالفات.',
      );
      _isInitializing = false;
      return;
    }

    state = state.copyWith(
      isLoading: true,
      isOffline: false,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final AllianceSnapshot snapshot = await repo.fetchAllianceSnapshot(
        userId: userId,
        fallbackProfile: fallbackProfile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot);
      _attachRealtime(repo, userId, snapshot.myAlliance?.id);
    } on AllianceActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> refreshAlliance({bool preserveFeedback = false}) async {
    final AllianceRepository? repo = _repository;
    final String? userId = _activeUserId;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final AllianceSnapshot snapshot = await repo.fetchAllianceSnapshot(
        userId: userId,
        fallbackProfile: _fallbackProfile ?? state.profile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot, preserveFeedback: preserveFeedback);
      if (_watchedAllianceId != snapshot.myAlliance?.id) {
        _attachRealtime(repo, userId, snapshot.myAlliance?.id);
      }
    } on AllianceActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object {
      // Keep cached state intact on transient refresh failure.
    }
  }

  Future<bool> createAlliance({
    required String name,
    required String tag,
    String description = '',
  }) async {
    return _runMutation(
      action: (AllianceRepository repo) => repo.createAlliance(
        name: name.trim(),
        tag: tag.trim().toUpperCase(),
        description: description.trim(),
        idempotencyKey: UuidGenerator.v4(),
      ),
      successFeedback: (AllianceMutationResult _) =>
          'تم تأسيس التحالف بنجاح وربطه بالشركة الأم.',
    );
  }

  Future<bool> joinAlliance(String allianceId) async {
    return _runMutation(
      action: (AllianceRepository repo) => repo.joinAlliance(
        allianceId: allianceId,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successFeedback: (AllianceMutationResult _) =>
          'تم الانضمام إلى التحالف بنجاح.',
    );
  }

  Future<bool> leaveAlliance() async {
    return _runMutation(
      action: (AllianceRepository repo) => repo.leaveAlliance(
        idempotencyKey: UuidGenerator.v4(),
      ),
      successFeedback: (AllianceMutationResult res) => res.disbanded
          ? 'تم حل التحالف ومغادرة المقر.'
          : 'تمت مغادرة التحالف بنجاح.',
    );
  }

  Future<bool> donateToTreasury({
    required int cashAmount,
    required int darkMatterAmount,
  }) async {
    return _runMutation(
      action: (AllianceRepository repo) => repo.donateToTreasury(
        cashAmount: cashAmount,
        darkMatterAmount: darkMatterAmount,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successFeedback: (AllianceMutationResult _) =>
          'تمت إضافة مساهمتك إلى خزينة التحالف بنجاح.',
    );
  }

  Future<bool> contributeToProject({
    required String projectKey,
    required int cashAmount,
    required int darkMatterAmount,
  }) async {
    return _runMutation(
      projectKey: projectKey,
      action: (AllianceRepository repo) => repo.contributeSovereignProject(
        projectKey: projectKey,
        cashAmount: cashAmount,
        darkMatterAmount: darkMatterAmount,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successFeedback: (AllianceMutationResult res) => res.activated
          ? 'اكتمل تمويل المشروع السيادي وتم تفعيل الأرباح الدورية للتحالف!'
          : 'تم تسجيل مساهمتك في المشروع السيادي بنجاح.',
    );
  }

  Future<bool> claimProjectDividend(String projectKey) async {
    return _runMutation(
      projectKey: projectKey,
      action: (AllianceRepository repo) => repo.claimSovereignDividend(
        projectKey: projectKey,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successFeedback: (AllianceMutationResult res) {
        final List<String> parts = <String>[];
        if (res.collectedCash > 0) {
          parts.add('+${NumberFormatter.compact(res.collectedCash)} كاش');
        }
        if (res.collectedBullion > 0) {
          parts.add('+${res.collectedBullion} سبيكة');
        }
        return 'تم تحصيل أرباحك السيادية (${parts.join(' | ')}).';
      },
    );
  }

  Future<bool> setMemberRank({
    required String targetUserId,
    required AllianceRole newRank,
  }) async {
    return _runMutation(
      action: (AllianceRepository repo) => repo.setMemberRank(
        targetUserId: targetUserId,
        newRank: newRank,
      ),
      successFeedback: (AllianceMutationResult _) =>
          'تم تعديل رتبة العضو إلى ${newRank.code} بنجاح.',
    );
  }

  Future<bool> transferLeadership(String targetUserId) async {
    return _runMutation(
      action: (AllianceRepository repo) => repo.transferLeadership(
        targetUserId: targetUserId,
      ),
      successFeedback: (AllianceMutationResult _) =>
          'تم نقل قيادة التحالف (R5) بنجاح وأصبحت رتبتك R4.',
    );
  }

  Future<bool> kickMember(String targetUserId) async {
    return _runMutation(
      action: (AllianceRepository repo) => repo.kickMember(
        targetUserId: targetUserId,
      ),
      successFeedback: (AllianceMutationResult _) =>
          'تمت إزالة العضو من التحالف بنجاح.',
    );
  }

  Future<bool> updateAnnouncement(String description) async {
    return _runMutation(
      action: (AllianceRepository repo) => repo.updateAnnouncement(
        description: description.trim(),
      ),
      successFeedback: (AllianceMutationResult _) =>
          'تم تحديث إعلان التحالف بنجاح.',
    );
  }

  Future<bool> _runMutation({
    required Future<AllianceMutationResult> Function(AllianceRepository repo)
        action,
    required String Function(AllianceMutationResult result) successFeedback,
    String? projectKey,
  }) async {
    final AllianceRepository? repo = _repository;
    if (repo == null || state.isSubmitting) {
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      submittingProjectKey: projectKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final AllianceMutationResult result = await action(repo);
      if (result.serverNowUtc != null) {
        _serverTimeSync.syncWithServerUtc(result.serverNowUtc!);
      }
      await refreshAlliance(preserveFeedback: true);
      if (!mounted) {
        return true;
      }
      state = state.copyWith(
        isSubmitting: false,
        clearSubmittingProjectKey: true,
        isOffline: false,
        clearErrorMessage: true,
        feedbackMessage: successFeedback(result),
      );
      return true;
    } on AllianceActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        clearSubmittingProjectKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        clearSubmittingProjectKey: true,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void _applySnapshot(
    AllianceSnapshot snapshot, {
    bool preserveFeedback = false,
  }) {
    state = state.copyWith(
      isLoading: false,
      isOffline: false,
      profile: snapshot.profile,
      myAlliance: snapshot.myAlliance,
      clearMyAlliance: snapshot.myAlliance == null,
      members: snapshot.members,
      directory: snapshot.directory,
      projectConfigs: snapshot.projectConfigs,
      projects: snapshot.projects,
      contributions: snapshot.contributions,
      globalConfig: snapshot.globalConfig,
      clearErrorMessage: true,
      clearFeedbackMessage: !preserveFeedback,
    );
    _onProfileUpdated?.call(snapshot.profile);
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }

  void _attachRealtime(
    AllianceRepository repo,
    String userId,
    String? allianceId,
  ) {
    _detachRealtime();
    _watchedAllianceId = allianceId;
    _realtimeSubscription = repo.watchAllianceChanges(userId, allianceId).listen(
      (void _) {
        unawaited(refreshAlliance(preserveFeedback: true));
      },
      onError: (Object _) {},
    );
  }

  void _detachRealtime() {
    final StreamSubscription<void>? sub = _realtimeSubscription;
    _realtimeSubscription = null;
    _watchedAllianceId = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final AllianceRepository? repo = _repository;
    if (repo != null) {
      unawaited(repo.disposeRealtime());
    }
  }

  @override
  void dispose() {
    _detachRealtime();
    super.dispose();
  }
}

final StateNotifierProvider<AllianceController, AllianceState>
    allianceControllerProvider =
    StateNotifierProvider<AllianceController, AllianceState>(
  (Ref ref) {
    return AllianceController(
      repository: ref.watch(allianceRepositoryProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
      onProfileUpdated: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
      },
    );
  },
);
