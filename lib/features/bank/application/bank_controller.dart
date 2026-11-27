import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/bank/data/bank_repository.dart';
import 'package:kom/features/bank/domain/bank_models.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/chat/domain/chat_profanity_filter.dart';
import 'package:kom/features/hq/application/hq_controller.dart';

class BankController extends StateNotifier<BankState> {
  BankController({
    required this._repository,
    required this._deviceIdentityService,
    required this._serverTimeSync,
    this._onProfileUpdated,
  }) : super(const BankState());

  final BankRepository? _repository;
  final DeviceIdentityService _deviceIdentityService;
  final ServerTimeSync _serverTimeSync;
  final ValueChanged<PlayerProfile>? _onProfileUpdated;

  StreamSubscription<void>? _bankSubscription;
  String? _activeUserId;
  PlayerProfile? _fallbackProfile;
  String? _deviceId;
  String? _pendingIdempotencyKey;
  bool _isInitializing = false;

  Future<void> registerCurrentDeviceBestEffort() async {
    final BankRepository? repo = _repository;
    if (repo == null) {
      return;
    }
    try {
      final String deviceId = await _resolveDeviceId();
      await repo.registerDevice(deviceId);
    } on Object {
      // Device registration happens best-effort without blocking HQ usage.
    }
  }

  Future<void> initializeBank({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;
    _fallbackProfile = fallbackProfile;

    final BankRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'اتصال الخادم غير مهيأ لتشغيل البنك.',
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
      final String deviceId = await _resolveDeviceId();
      final BankAccountSummary summary = await repo.fetchBankSummary(
        userId: userId,
        deviceId: deviceId,
        fallbackProfile: fallbackProfile,
      );
      final List<BankTransferRecord> history = await repo.fetchTransferHistory(
        userId: userId,
      );
      if (!mounted) {
        return;
      }

      state = state.copyWith(
        isLoading: false,
        isOffline: false,
        summary: summary,
        history: history,
        clearErrorMessage: true,
      );
      _onProfileUpdated?.call(summary.profile);
      _attachRealtime(repo, userId);
    } on BankActionException catch (error) {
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

  Future<void> refreshBank() async {
    final BankRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.summary?.profile.id;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final String deviceId = await _resolveDeviceId();
      final BankAccountSummary summary = await repo.fetchBankSummary(
        userId: userId,
        deviceId: deviceId,
        fallbackProfile: state.summary?.profile ?? _fallbackProfile,
      );
      final List<BankTransferRecord> history = await repo.fetchTransferHistory(
        userId: userId,
      );
      if (!mounted) {
        return;
      }

      state = state.copyWith(
        isLoading: false,
        isOffline: false,
        summary: summary,
        history: history,
        clearErrorMessage: true,
      );
      _onProfileUpdated?.call(summary.profile);
    } on BankActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    }
  }

  Future<bool> lookupRecipient(String rawAccountCode) async {
    final BankRepository? repo = _repository;
    if (repo == null || state.isLookingUpRecipient) {
      return false;
    }

    final String cleanCode = rawAccountCode.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      state = state.copyWith(
        clearRecipientPreview: true,
        errorMessage: 'أدخل رقم الحساب المستلم أولاً.',
      );
      return false;
    }

    final String? ownCode = state.summary?.profile.accountCode.trim().toUpperCase();
    if (ownCode != null && ownCode.isNotEmpty && cleanCode == ownCode) {
      state = state.copyWith(
        clearRecipientPreview: true,
        errorMessage: 'لا يمكنك التحويل إلى حسابك الشخصي.',
      );
      return false;
    }

    state = state.copyWith(
      isLookingUpRecipient: true,
      clearRecipientPreview: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final String deviceId = await _resolveDeviceId();
      final BankRecipientPreview preview = await repo.lookupRecipient(
        accountCode: cleanCode,
        deviceId: deviceId,
      );
      if (!mounted) {
        return false;
      }

      state = state.copyWith(
        isLookingUpRecipient: false,
        isOffline: false,
        recipientPreview: preview,
        clearErrorMessage: true,
      );
      return true;
    } on BankActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isLookingUpRecipient: false,
        isOffline: error.isOffline,
        clearRecipientPreview: true,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isLookingUpRecipient: false,
        isOffline: true,
        clearRecipientPreview: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void onTransferInputChanged({bool clearRecipientPreview = false}) {
    _pendingIdempotencyKey = null;
    if (clearRecipientPreview ||
        state.errorMessage != null ||
        state.feedbackMessage != null) {
      state = state.copyWith(
        clearRecipientPreview: clearRecipientPreview,
        clearErrorMessage: true,
        clearFeedbackMessage: true,
      );
    }
  }

  Future<bool> submitTransfer({
    required String recipientAccountCode,
    required int grossAmount,
    String? note,
  }) async {
    final BankRepository? repo = _repository;
    final BankAccountSummary? summary = state.summary;
    if (repo == null || summary == null || state.isSubmitting) {
      return false;
    }

    final String cleanCode = recipientAccountCode.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      state = state.copyWith(errorMessage: 'حدد رقم حساب المستلم قبل التأكيد.');
      return false;
    }

    if (cleanCode == summary.profile.accountCode.trim().toUpperCase()) {
      state = state.copyWith(errorMessage: 'لا يمكنك التحويل إلى حسابك الشخصي.');
      return false;
    }

    if (!summary.rules.isEnabled) {
      state = state.copyWith(
        errorMessage: 'خدمة التحويلات البنكية متوقفة مؤقتاً من الإدارة.',
      );
      return false;
    }

    if (summary.isFrozen) {
      state = state.copyWith(
        errorMessage:
            summary.freezeReason ?? 'تم تجميد التحويلات البنكية لهذا الحساب.',
      );
      return false;
    }

    if (!summary.meetsAgeRequirement) {
      state = state.copyWith(
        errorMessage:
            'يتطلب التحويل مرور ${summary.rules.minAccountAgeHours} ساعة على إنشاء الحساب.',
      );
      return false;
    }

    if (!summary.meetsHqRequirement) {
      state = state.copyWith(
        errorMessage:
            'يتطلب التحويل وصول الشركة الأم إلى المستوى ${summary.rules.minHqLevel} على الأقل.',
      );
      return false;
    }

    final DateTime nowUtc = _serverTimeSync.nowUtc;
    final Duration cooldownRemaining = summary.cooldownRemainingAt(nowUtc);
    if (cooldownRemaining > Duration.zero) {
      final int secs = cooldownRemaining.inSeconds.clamp(1, 86400);
      state = state.copyWith(
        errorMessage: 'يرجى الانتظار $secs ثانية قبل تنفيذ تحويل جديد.',
      );
      return false;
    }

    if (summary.dailyCountRemaining <= 0) {
      state = state.copyWith(
        errorMessage:
            'بلغت الحد اليومي للعمليات (${summary.rules.dailyTransferCountLimit} تحويلات يومياً).',
      );
      return false;
    }

    if (grossAmount < summary.rules.minTransferAmount) {
      state = state.copyWith(
        errorMessage:
            'الحد الأدنى للتحويل هو ${NumberFormatter.full(summary.rules.minTransferAmount)} كاش.',
      );
      return false;
    }

    if (grossAmount > summary.rules.maxSingleTransferAmount) {
      state = state.copyWith(
        errorMessage:
            'الحد الأقصى للعملية الواحدة هو ${NumberFormatter.full(summary.rules.maxSingleTransferAmount)} كاش.',
      );
      return false;
    }

    if (grossAmount > summary.profile.cash) {
      state = state.copyWith(
        errorMessage: 'رصيد الكاش الحالي لا يكفي لإتمام هذا التحويل.',
      );
      return false;
    }

    if (grossAmount > summary.dailySendRemaining) {
      state = state.copyWith(
        errorMessage:
            'المتبقي من حد الإرسال اليومي هو ${NumberFormatter.full(summary.dailySendRemaining)} كاش.',
      );
      return false;
    }

    final BankTaxBreakdown breakdown =
        summary.rules.calculateBreakdown(grossAmount);
    if (breakdown.netAmount <= 0) {
      state = state.copyWith(
        errorMessage: 'المبلغ الصافي بعد الضريبة يجب أن يكون موجباً.',
      );
      return false;
    }

    final BankRecipientPreview? preview = state.recipientPreview;
    if (preview != null && preview.accountCode.toUpperCase() == cleanCode) {
      if (preview.isSameDevice) {
        state = state.copyWith(
          errorMessage: 'يُمنع التحويل بين الحسابات المرتبطة بنفس الجهاز.',
        );
        return false;
      }
      if (preview.isRecipientFrozen) {
        state = state.copyWith(
          errorMessage: 'حساب المستلم مجمد عن استلام التحويلات حالياً.',
        );
        return false;
      }
      if (breakdown.netAmount > preview.dailyReceiveRemaining) {
        state = state.copyWith(
          errorMessage:
              'المتبقي من حد استلام المستلم اليومي هو ${NumberFormatter.full(preview.dailyReceiveRemaining)} كاش.',
        );
        return false;
      }
    }

    String? cleanNote;
    if (note != null && note.trim().isNotEmpty) {
      final ProfanityCheckResult noteCheck = ChatProfanityFilter.evaluate(note);
      if (noteCheck.hasDisallowedEmoji) {
        state = state.copyWith(
          errorMessage: 'لا يُسمح باستخدام الرموز التعبيرية في ملاحظات التحويل.',
        );
        return false;
      }
      if (noteCheck.hasProfanity) {
        state = state.copyWith(
          errorMessage: 'تم رفض الملاحظة لاحتوائها على كلمات غير مسموحة.',
        );
        return false;
      }
      if (noteCheck.sanitizedText.length > 120) {
        state = state.copyWith(
          errorMessage: 'ملاحظة التحويل يجب ألا تتجاوز 120 حرفاً.',
        );
        return false;
      }
      cleanNote = noteCheck.sanitizedText;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    final String idempotencyKey =
        _pendingIdempotencyKey ??= UuidGenerator.v4();

    try {
      final String deviceId = await _resolveDeviceId();
      final BankTransferResult result = await repo.executeTransfer(
        recipientAccountCode: cleanCode,
        grossAmount: grossAmount,
        idempotencyKey: idempotencyKey,
        deviceId: deviceId,
        note: cleanNote,
      );
      if (!mounted) {
        return false;
      }

      _pendingIdempotencyKey = null;

      final BankAccountSummary refreshedSummary = await repo.fetchBankSummary(
        userId: summary.profile.id,
        deviceId: deviceId,
        fallbackProfile: summary.profile.copyWith(cash: result.senderCashAfter),
      );
      final List<BankTransferRecord> refreshedHistory =
          await repo.fetchTransferHistory(userId: summary.profile.id);
      if (!mounted) {
        return false;
      }

      state = state.copyWith(
        isSubmitting: false,
        isOffline: false,
        summary: refreshedSummary,
        history: refreshedHistory,
        clearRecipientPreview: true,
        clearErrorMessage: true,
        feedbackMessage:
            'تم تحويل ${NumberFormatter.full(result.netAmount)} كاش بنجاح (حرق ضريبي ${NumberFormatter.full(result.taxBurned)}).',
      );
      _onProfileUpdated?.call(refreshedSummary.profile);
      return true;
    } on BankActionException catch (error) {
      if (!mounted) {
        return false;
      }
      if (!error.isOffline) {
        _pendingIdempotencyKey = null;
      }
      BankAccountSummary? updatedSummary = state.summary;
      if (updatedSummary != null &&
          error.cooldownSeconds != null &&
          error.cooldownSeconds! > 0) {
        updatedSummary = updatedSummary.copyWith(
          cooldownEndsAtUtc: _serverTimeSync.nowUtc.add(
            Duration(seconds: error.cooldownSeconds!),
          ),
        );
      } else if (updatedSummary != null && error.isFrozen) {
        updatedSummary = updatedSummary.copyWith(
          isFrozen: true,
          freezeReason: error.message,
        );
      }

      state = state.copyWith(
        isSubmitting: false,
        isOffline: error.isOffline,
        summary: updatedSummary,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        isOffline: true,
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

  Future<String> _resolveDeviceId() async {
    final String? cached = _deviceId;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    final String loaded = await _deviceIdentityService.getOrCreateDeviceId();
    _deviceId = loaded;
    return loaded;
  }

  void _attachRealtime(BankRepository repo, String userId) {
    _detachRealtime();
    _bankSubscription = repo.watchBankChanges(userId).listen(
      (void _) {
        unawaited(refreshBank());
      },
      onError: (Object _) {},
    );
  }

  void _detachRealtime() {
    final StreamSubscription<void>? sub = _bankSubscription;
    _bankSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final BankRepository? repo = _repository;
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

final StateNotifierProvider<BankController, BankState> bankControllerProvider =
    StateNotifierProvider<BankController, BankState>(
  (Ref ref) {
    return BankController(
      repository: ref.watch(bankRepositoryProvider),
      deviceIdentityService: ref.watch(deviceIdentityServiceProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
      onProfileUpdated: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
      },
    );
  },
);
