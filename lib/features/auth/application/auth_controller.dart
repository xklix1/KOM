import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/auth/data/auth_repository.dart';
import 'package:kom/features/auth/domain/auth_models.dart';
import 'package:kom/features/bank/application/bank_controller.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/chat/application/chat_controller.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/application/player_name_controller.dart';
import 'package:kom/features/gear/data/player_name_repository.dart';
import 'package:kom/features/gear/domain/player_name_models.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/store/application/store_controller.dart';

class AuthState {
  const AuthState({
    this.isSubmitting = false,
    this.session,
    this.errorMessage,
    this.feedbackMessage,
    this.pendingEmailConfirmation = false,
    this.prefilledEmail,
  });

  final bool isSubmitting;
  final AuthSessionInfo? session;
  final String? errorMessage;
  final String? feedbackMessage;
  final bool pendingEmailConfirmation;
  final String? prefilledEmail;

  AuthState copyWith({
    bool? isSubmitting,
    AuthSessionInfo? session,
    bool clearSession = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
    bool? pendingEmailConfirmation,
    String? prefilledEmail,
  }) {
    return AuthState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      session: clearSession ? null : (session ?? this.session),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
      pendingEmailConfirmation:
          pendingEmailConfirmation ?? this.pendingEmailConfirmation,
      prefilledEmail: prefilledEmail ?? this.prefilledEmail,
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  AuthController({
    required this._repository,
    required this._onAuthenticated,
    required this._onSignedOut,
    this.onCheckNameAvailable,
  }) : super(AuthState(session: _repository?.getCurrentSession()));

  final AuthRepository? _repository;
  final Future<void> Function() _onAuthenticated;
  final VoidCallback _onSignedOut;
  final Future<NameAvailabilityResult?> Function(String name)?
      onCheckNameAvailable;

  void refreshSession() {
    state = state.copyWith(
      session: _repository?.getCurrentSession(),
      clearSession: _repository?.getCurrentSession() == null,
    );
  }

  Future<bool> signIn({
    required String email,
    required String password,
    required bool isArabic,
  }) async {
    final AuthRepository? repo = _repository;
    if (repo == null || state.isSubmitting) {
      return false;
    }

    final String? emailErr =
        AuthValidators.validateEmail(email, isArabic: isArabic);
    if (emailErr != null) {
      state = state.copyWith(errorMessage: emailErr, clearFeedbackMessage: true);
      return false;
    }
    final String? passErr =
        AuthValidators.validatePassword(password, isArabic: isArabic);
    if (passErr != null) {
      state = state.copyWith(errorMessage: passErr, clearFeedbackMessage: true);
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      pendingEmailConfirmation: false,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final AuthActionResult result = await repo.signInWithEmail(
        email: email,
        password: password,
      );
      if (!mounted) {
        return true;
      }
      state = state.copyWith(
        isSubmitting: false,
        session: AuthSessionInfo(
          userId: result.userId,
          email: result.email,
          isAnonymous: result.isAnonymous,
        ),
        clearErrorMessage: true,
      );
      await _onAuthenticated();
      return true;
    } on AuthActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> signUp({
    required String companyName,
    required String email,
    required String password,
    required String confirmPassword,
    required bool isArabic,
  }) async {
    final AuthRepository? repo = _repository;
    if (repo == null || state.isSubmitting) {
      return false;
    }

    final String? nameErr =
        AuthValidators.validateCompanyName(companyName, isArabic: isArabic);
    if (nameErr != null) {
      state = state.copyWith(errorMessage: nameErr, clearFeedbackMessage: true);
      return false;
    }
    final String? emailErr =
        AuthValidators.validateEmail(email, isArabic: isArabic);
    if (emailErr != null) {
      state = state.copyWith(errorMessage: emailErr, clearFeedbackMessage: true);
      return false;
    }
    final String? passErr =
        AuthValidators.validatePassword(password, isArabic: isArabic);
    if (passErr != null) {
      state = state.copyWith(errorMessage: passErr, clearFeedbackMessage: true);
      return false;
    }
    final String? confirmErr = AuthValidators.validateConfirmPassword(
      password,
      confirmPassword,
      isArabic: isArabic,
    );
    if (confirmErr != null) {
      state =
          state.copyWith(errorMessage: confirmErr, clearFeedbackMessage: true);
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      pendingEmailConfirmation: false,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    final String cleanName =
        PlayerNameValidator.normalizeWhitespace(companyName);
    if (onCheckNameAvailable != null) {
      final NameAvailabilityResult? avail =
          await onCheckNameAvailable!(cleanName);
      if (!mounted) {
        return false;
      }
      if (avail != null && !avail.available) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: avail.message,
        );
        return false;
      }
    }

    try {
      final AuthActionResult result = await repo.signUpWithEmail(
        email: email,
        password: password,
        companyName: cleanName,
      );
      if (!mounted) {
        return true;
      }

      if (result.requiresEmailConfirmation) {
        state = state.copyWith(
          isSubmitting: false,
          pendingEmailConfirmation: true,
          prefilledEmail: email.trim(),
          clearErrorMessage: true,
          feedbackMessage: isArabic
              ? 'تم إنشاء الحساب بنجاح. افتح بريدك الإلكتروني لتأكيد التفعيل ثم سجّل الدخول.'
              : 'Account created. Confirm your email via the inbox link, then sign in.',
        );
        return true;
      }

      state = state.copyWith(
        isSubmitting: false,
        pendingEmailConfirmation: false,
        session: AuthSessionInfo(
          userId: result.userId,
          email: result.email,
          isAnonymous: result.isAnonymous,
          companyName: companyName.trim(),
        ),
        clearErrorMessage: true,
      );
      await _onAuthenticated();
      return true;
    } on AuthActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> signInAsGuest() async {
    final AuthRepository? repo = _repository;
    if (repo == null || state.isSubmitting) {
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      pendingEmailConfirmation: false,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final AuthActionResult result = await repo.signInAsGuest();
      if (!mounted) {
        return true;
      }
      state = state.copyWith(
        isSubmitting: false,
        session: AuthSessionInfo(
          userId: result.userId,
          email: result.email,
          isAnonymous: true,
        ),
        clearErrorMessage: true,
      );
      await _onAuthenticated();
      return true;
    } on AuthActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> linkGuestAccount({
    required String email,
    required String password,
    required bool isArabic,
  }) async {
    final AuthRepository? repo = _repository;
    if (repo == null || state.isSubmitting) {
      return false;
    }

    final String? emailErr =
        AuthValidators.validateEmail(email, isArabic: isArabic);
    if (emailErr != null) {
      state = state.copyWith(errorMessage: emailErr, clearFeedbackMessage: true);
      return false;
    }
    final String? passErr =
        AuthValidators.validatePassword(password, isArabic: isArabic);
    if (passErr != null) {
      state = state.copyWith(errorMessage: passErr, clearFeedbackMessage: true);
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final AuthActionResult result = await repo.linkGuestAccount(
        email: email,
        password: password,
      );
      if (!mounted) {
        return true;
      }
      state = state.copyWith(
        isSubmitting: false,
        session: AuthSessionInfo(
          userId: result.userId,
          email: result.email ?? email.trim(),
          isAnonymous: false,
          companyName: state.session?.companyName,
        ),
        clearErrorMessage: true,
        feedbackMessage: isArabic
            ? 'تم ربط حسابك بالبريد الإلكتروني بنجاح.'
            : 'Guest account linked to your email successfully.',
      );
      return true;
    } on AuthActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> sendPasswordReset({
    required String email,
    required bool isArabic,
  }) async {
    final AuthRepository? repo = _repository;
    if (repo == null || state.isSubmitting) {
      return false;
    }

    final String? emailErr =
        AuthValidators.validateEmail(email, isArabic: isArabic);
    if (emailErr != null) {
      state = state.copyWith(errorMessage: emailErr, clearFeedbackMessage: true);
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      await repo.sendPasswordReset(email: email);
      if (!mounted) {
        return true;
      }
      state = state.copyWith(
        isSubmitting: false,
        clearErrorMessage: true,
        feedbackMessage: isArabic
            ? 'تم إرسال رابط استعادة كلمة المرور إلى بريدك الإلكتروني.'
            : 'Password reset link sent to your email address.',
      );
      return true;
    } on AuthActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> signOut() async {
    final AuthRepository? repo = _repository;
    if (repo == null || state.isSubmitting) {
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      await repo.signOut();
      if (!mounted) {
        return true;
      }
      state = state.copyWith(
        isSubmitting: false,
        clearSession: true,
        pendingEmailConfirmation: false,
        clearErrorMessage: true,
        clearFeedbackMessage: true,
      );
      _onSignedOut();
      return true;
    } on AuthActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }
}

final StateNotifierProvider<AuthController, AuthState> authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>(
  (Ref ref) {
    void resetUserScopedProviders() {
      ref.invalidate(hqControllerProvider);
      ref.invalidate(gearControllerProvider);
      ref.invalidate(heroControllerProvider);
      ref.invalidate(playerNameControllerProvider);
      ref.invalidate(combatControllerProvider);
      ref.invalidate(chatControllerProvider);
      ref.invalidate(bankControllerProvider);
      ref.invalidate(allianceControllerProvider);
      ref.invalidate(worldMapControllerProvider);
      ref.invalidate(storeControllerProvider);
    }

    return AuthController(
      repository: ref.watch(authRepositoryProvider),
      onCheckNameAvailable: (String name) async {
        final PlayerNameRepository? nameRepo =
            ref.read(playerNameRepositoryProvider);
        if (nameRepo == null) {
          return null;
        }
        try {
          return await nameRepo.checkAvailability(name);
        } on Object {
          return null;
        }
      },
      onAuthenticated: () async {
        resetUserScopedProviders();
        await ref.read(bootControllerProvider.notifier).completeAuthAndResumeBoot();
      },
      onSignedOut: () {
        resetUserScopedProviders();
        ref.read(bootControllerProvider.notifier).transitionToAuthRequired();
      },
    );
  },
);
