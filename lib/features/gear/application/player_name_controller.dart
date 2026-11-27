import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/data/player_name_repository.dart';
import 'package:kom/features/gear/domain/player_name_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';

class PlayerNameState {
  const PlayerNameState({
    this.isChecking = false,
    this.isSubmitting = false,
    this.isOffline = false,
    this.availability,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isChecking;
  final bool isSubmitting;
  final bool isOffline;
  final NameAvailabilityResult? availability;
  final String? errorMessage;
  final String? feedbackMessage;

  PlayerNameState copyWith({
    bool? isChecking,
    bool? isSubmitting,
    bool? isOffline,
    NameAvailabilityResult? availability,
    bool clearAvailability = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return PlayerNameState(
      isChecking: isChecking ?? this.isChecking,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isOffline: isOffline ?? this.isOffline,
      availability:
          clearAvailability ? null : (availability ?? this.availability),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

class PlayerNameController extends StateNotifier<PlayerNameState> {
  PlayerNameController({
    required this._repository,
    this._onProfileUpdated,
  }) : super(const PlayerNameState());

  final PlayerNameRepository? _repository;
  final void Function(PlayerProfile profile)? _onProfileUpdated;

  int _checkNonce = 0;

  Future<NameAvailabilityResult?> checkAvailability(String rawName) async {
    final String clean = PlayerNameValidator.normalizeWhitespace(rawName);
    final PlayerNameRepository? repo = _repository;
    if (repo == null || clean.length < PlayerNameValidator.minLength) {
      state = state.copyWith(isChecking: false, clearAvailability: true);
      return null;
    }

    final int nonce = ++_checkNonce;
    state = state.copyWith(
      isChecking: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final NameAvailabilityResult res = await repo.checkAvailability(clean);
      if (!mounted || nonce != _checkNonce) {
        return null;
      }
      state = state.copyWith(
        isChecking: false,
        isOffline: false,
        availability: res,
      );
      return res;
    } on PlayerNameActionException catch (error) {
      if (!mounted || nonce != _checkNonce) {
        return null;
      }
      state = state.copyWith(
        isChecking: false,
        isOffline: error.isOffline,
        clearAvailability: true,
        errorMessage: error.message,
      );
      return null;
    } on Object {
      if (!mounted || nonce != _checkNonce) {
        return null;
      }
      state = state.copyWith(
        isChecking: false,
        clearAvailability: true,
      );
      return null;
    }
  }

  Future<PlayerNameUpdateResult?> submitPlayerName({
    required String newName,
    required bool isArabic,
  }) async {
    if (state.isSubmitting) {
      return null;
    }

    final String clean = PlayerNameValidator.normalizeWhitespace(newName);
    final String? validationError = PlayerNameValidator.validate(
      clean,
      isArabic: isArabic,
    );
    if (validationError != null) {
      state = state.copyWith(
        errorMessage: validationError,
        clearFeedbackMessage: true,
      );
      return null;
    }

    final PlayerNameRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        errorMessage: isArabic
            ? 'اتصال الخادم غير متاح حالياً لتحديث الاسم.'
            : 'Server connection is unavailable right now.',
      );
      return null;
    }

    state = state.copyWith(
      isSubmitting: true,
      isOffline: false,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final String idempotencyKey = UuidGenerator.v4();
      final PlayerNameUpdateResult res = await repo.updatePlayerName(
        newName: clean,
        idempotencyKey: idempotencyKey,
      );
      if (!mounted) {
        return null;
      }

      state = state.copyWith(
        isSubmitting: false,
        isOffline: false,
        clearAvailability: true,
        clearErrorMessage: true,
        feedbackMessage: isArabic
            ? 'تم اعتماد الاسم الجديد: ${res.displayName}'
            : 'Name confirmed: ${res.displayName}',
      );
      _onProfileUpdated?.call(res.profile);
      return res;
    } on PlayerNameActionException catch (error) {
      if (!mounted) {
        return null;
      }
      state = state.copyWith(
        isSubmitting: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return null;
    } on Object catch (error) {
      if (!mounted) {
        return null;
      }
      state = state.copyWith(
        isSubmitting: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return null;
    }
  }

  void clearMessages() {
    _checkNonce++;
    state = state.copyWith(
      isChecking: false,
      clearAvailability: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }
}

final StateNotifierProvider<PlayerNameController, PlayerNameState>
    playerNameControllerProvider =
    StateNotifierProvider<PlayerNameController, PlayerNameState>(
  (Ref ref) {
    return PlayerNameController(
      repository: ref.watch(playerNameRepositoryProvider),
      onProfileUpdated: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
        ref.read(gearControllerProvider.notifier).applyServerProfile(profile);
        ref.read(bootControllerProvider.notifier).applyServerProfile(profile);
      },
    );
  },
);
