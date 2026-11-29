import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/features/alliance/data/alliance_repository.dart';
import 'package:kom/features/alliance/domain/alliance_war_models.dart';

class AllianceWarUiState {
  const AllianceWarUiState({
    this.isLoading = false,
    this.isMutating = false,
    this.hub = const AllianceWarHubSnapshot(),
    this.feedbackMessage,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isMutating;
  final AllianceWarHubSnapshot hub;
  final String? feedbackMessage;
  final String? errorMessage;

  AllianceWarUiState copyWith({
    bool? isLoading,
    bool? isMutating,
    AllianceWarHubSnapshot? hub,
    String? feedbackMessage,
    bool clearFeedback = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AllianceWarUiState(
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      hub: hub ?? this.hub,
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AllianceWarController extends StateNotifier<AllianceWarUiState> {
  AllianceWarController(this._repository) : super(const AllianceWarUiState());

  final AllianceRepository? _repository;

  Future<void> load() async {
    final AllianceRepository? repo = _repository;
    if (repo is! Phase3AllianceRepository) {
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final AllianceWarHubSnapshot hub =
          await (repo as Phase3AllianceRepository).fetchWarHub();
      if (!mounted) return;
      state = state.copyWith(isLoading: false, hub: hub);
    } on AllianceActionException catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }

  Future<bool> buildBase({required int x, required int y}) async {
    final AllianceRepository? repo = _repository;
    if (repo is! Phase3AllianceRepository || state.isMutating) {
      return false;
    }
    state = state.copyWith(
      isMutating: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      await (repo as Phase3AllianceRepository).buildAllianceBase(x: x, y: y);
      unawaited(SoundService.play(KomSfx.upgrade));
      final AllianceWarHubSnapshot hub =
          await (repo as Phase3AllianceRepository).fetchWarHub();
      if (!mounted) return false;
      state = state.copyWith(
        isMutating: false,
        hub: hub,
        feedbackMessage: 'تم بناء قاعدة التحالف بنجاح في ($x, $y)!',
      );
      return true;
    } on AllianceActionException catch (e) {
      if (!mounted) return false;
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> declareWar(String targetAllianceId) async {
    final AllianceRepository? repo = _repository;
    if (repo is! Phase3AllianceRepository || state.isMutating) {
      return false;
    }
    state = state.copyWith(
      isMutating: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      await (repo as Phase3AllianceRepository)
          .declareAllianceWar(targetAllianceId);
      unawaited(SoundService.play(KomSfx.battle));
      final AllianceWarHubSnapshot hub =
          await (repo as Phase3AllianceRepository).fetchWarHub();
      if (!mounted) return false;
      state = state.copyWith(
        isMutating: false,
        hub: hub,
        feedbackMessage: 'تم إعلان حرب التحالف لمدة 24 ساعة!',
      );
      return true;
    } on AllianceActionException catch (e) {
      if (!mounted) return false;
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> attackBase(String targetAllianceId) async {
    final AllianceRepository? repo = _repository;
    if (repo is! Phase3AllianceRepository || state.isMutating) {
      return false;
    }
    state = state.copyWith(
      isMutating: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final int dmg = await (repo as Phase3AllianceRepository)
          .attackAllianceBase(targetAllianceId);
      unawaited(SoundService.play(KomSfx.battle));
      final AllianceWarHubSnapshot hub =
          await (repo as Phase3AllianceRepository).fetchWarHub();
      if (!mounted) return false;
      state = state.copyWith(
        isMutating: false,
        hub: hub,
        feedbackMessage: 'تم الهجوم على قاعدة التحالف وإلحاق $dmg ضرر!',
      );
      return true;
    } on AllianceActionException catch (e) {
      if (!mounted) return false;
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }
}

final StateNotifierProvider<AllianceWarController, AllianceWarUiState>
    allianceWarControllerProvider =
    StateNotifierProvider<AllianceWarController, AllianceWarUiState>(
  (Ref ref) => AllianceWarController(ref.watch(allianceRepositoryProvider)),
);
