import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/features/map/data/capital_repository.dart';
import 'package:kom/features/map/domain/capital_models.dart';

class CapitalUiState {
  const CapitalUiState({
    this.isLoading = false,
    this.isMutating = false,
    this.snapshot = const CapitalSnapshot(),
    this.feedbackMessage,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isMutating;
  final CapitalSnapshot snapshot;
  final String? feedbackMessage;
  final String? errorMessage;

  CapitalUiState copyWith({
    bool? isLoading,
    bool? isMutating,
    CapitalSnapshot? snapshot,
    String? feedbackMessage,
    bool clearFeedback = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CapitalUiState(
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      snapshot: snapshot ?? this.snapshot,
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CapitalController extends StateNotifier<CapitalUiState> {
  CapitalController(this._repository) : super(const CapitalUiState());

  final CapitalRepository? _repository;

  Future<void> load() async {
    final CapitalRepository? repo = _repository;
    if (repo == null) {
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final CapitalSnapshot snap = await repo.fetchCapitalState();
      if (!mounted) return;
      state = state.copyWith(isLoading: false, snapshot: snap);
    } on CapitalActionException catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }

  Future<bool> triggerCapitalWar({int durationMinutes = 30}) => _mutate(
        () => _repository!.triggerCapitalWar(durationMinutes: durationMinutes),
        'تم إطلاق حرب العاصمة الملكية!',
        sfx: KomSfx.battle,
      );

  Future<bool> occupyCheckpoint() => _mutate(
        () => _repository!.occupyCapitalCheckpoint(),
        'تم تسجيل نقطة سيطرة لتحالفك في العاصمة!',
        sfx: KomSfx.march,
      );

  Future<bool> finalizeWar() => _mutate(
        () => _repository!.finalizeCapitalWar(),
        'تم حسم حرب العاصمة وتتويج ملك السيرفر!',
        sfx: KomSfx.summon,
      );

  Future<bool> activateDecree(ServerDecree decree) => _mutate(
        () => _repository!.activateServerDecree(decree),
        'تم تفعيل ${decree.label(isArabic: true)} على مستوى السيرفر!',
        sfx: KomSfx.upgrade,
      );

  Future<bool> appointTitle({
    required String titleKey,
    required String targetUserId,
  }) =>
      _mutate(
        () => _repository!.appointRoyalTitle(
          titleKey: titleKey,
          targetUserId: targetUserId,
        ),
        'تم تعيين المنصب الملكي بنجاح!',
        sfx: KomSfx.upgrade,
      );

  Future<bool> _mutate(
    Future<CapitalSnapshot> Function() action,
    String feedback, {
    KomSfx? sfx,
  }) async {
    if (_repository == null || state.isMutating) {
      return false;
    }
    state = state.copyWith(
      isMutating: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final CapitalSnapshot snap = await action();
      if (!mounted) return false;
      if (sfx != null) {
        unawaited(SoundService.play(sfx));
      }
      state = state.copyWith(
        isMutating: false,
        snapshot: snap,
        feedbackMessage: feedback,
      );
      return true;
    } on CapitalActionException catch (e) {
      if (!mounted) return false;
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }
}

final StateNotifierProvider<CapitalController, CapitalUiState>
    capitalControllerProvider =
    StateNotifierProvider<CapitalController, CapitalUiState>(
  (Ref ref) => CapitalController(ref.watch(capitalRepositoryProvider)),
);
