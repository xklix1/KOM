import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/data/gear_repository.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';

class GearController extends StateNotifier<GearState> {
  GearController({
    required this._repository,
    this._onProfileUpdated,
    this._onBagChanged,
  }) : super(const GearState());

  final GearRepository? _repository;
  final ValueChanged<PlayerProfile>? _onProfileUpdated;
  final VoidCallback? _onBagChanged;

  StreamSubscription<void>? _gearSubscription;
  String? _activeUserId;
  bool _isInitializing = false;

  Future<void> initializeGear({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;

    final GearRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        profile: fallbackProfile ?? state.profile,
        errorMessage: 'اتصال الخادم غير مهيأ لتحميل العتاد التنفيذي.',
      );
      _isInitializing = false;
      return;
    }

    state = state.copyWith(
      isLoading: true,
      profile: fallbackProfile ?? state.profile,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
      isOffline: false,
    );

    try {
      final GearSnapshot snapshot = await repo.loadAndEnsureInitialGear(userId);
      if (!mounted) {
        return;
      }

      _applySnapshot(snapshot);
      state = state.copyWith(isLoading: false);
      _onProfileUpdated?.call(snapshot.profile);
      _attachRealtime(repo, userId);
    } on GearActionException catch (error) {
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

  Future<void> refreshGear() async {
    final GearRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final GearSnapshot snapshot = await repo.refreshGear(userId);
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot);
      _onProfileUpdated?.call(snapshot.profile);
    } on GearActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    }
  }

  Future<bool> upgradeGear(GearSlot slot) async {
    final GearRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    final ExecutiveGearItem? item = state.itemBySlot(slot);
    if (repo == null ||
        userId == null ||
        userId.isEmpty ||
        item == null ||
        state.isMutating) {
      return false;
    }

    if (item.isMaxLevel) {
      state = state.copyWith(
        errorMessage: 'القطعة وصلت بالفعل إلى المستوى الأقصى (30).',
      );
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      mutatingSlot: slot,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final String idempotencyKey = UuidGenerator.v4();
      final GearSnapshot snapshot = await repo.upgradeGear(
        userId: userId,
        slot: slot,
        idempotencyKey: idempotencyKey,
      );
      if (!mounted) {
        return false;
      }

      unawaited(SoundService.play(KomSfx.upgrade));
      _applySnapshot(
        snapshot,
        feedback: 'تمت ترقية ${item.definition.nameAr} بتأكيد الخادم.',
      );
      state = state.copyWith(isMutating: false, clearMutatingSlot: true);
      _onProfileUpdated?.call(snapshot.profile);
      _onBagChanged?.call();
      return true;
    } on GearActionException catch (error) {
      if (!mounted) {
        return false;
      }
      if (error.message.contains('INSUFFICIENT_GEAR_MATERIALS')) {
        _onBagChanged?.call();
      }
      final String cleanMsg = error.message.contains('INSUFFICIENT_GEAR_MATERIALS')
          ? 'لا تملك مواد تطوير عتاد كافية — يمكنك الحصول عليها من مهاجمة المتمردين أو المتجر.'
          : error.message;
      state = state.copyWith(
        isMutating: false,
        clearMutatingSlot: true,
        isOffline: error.isOffline,
        errorMessage: cleanMsg,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        clearMutatingSlot: true,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> toggleEquipped(GearSlot slot, bool isEquipped) async {
    final GearRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      mutatingSlot: slot,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final GearSnapshot snapshot = await repo.toggleGearEquipped(
        userId: userId,
        slot: slot,
        isEquipped: isEquipped,
      );
      if (!mounted) {
        return false;
      }

      _applySnapshot(
        snapshot,
        feedback: isEquipped ? 'تم تجهيز القطعة.' : 'تم إلغاء التجهيز.',
      );
      state = state.copyWith(isMutating: false, clearMutatingSlot: true);
      _onProfileUpdated?.call(snapshot.profile);
      _onBagChanged?.call();
      return true;
    } on GearActionException catch (error) {
      if (!mounted) {
        return false;
      }
      if (error.message.contains('INSUFFICIENT_GEAR_MATERIALS')) {
        _onBagChanged?.call();
      }
      final String cleanMsg = error.message.contains('INSUFFICIENT_GEAR_MATERIALS')
          ? 'لا تملك مواد تطوير عتاد كافية — يمكنك الحصول عليها من مهاجمة المتمردين أو المتجر.'
          : error.message;
      state = state.copyWith(
        isMutating: false,
        clearMutatingSlot: true,
        isOffline: error.isOffline,
        errorMessage: cleanMsg,
      );
      return false;
    }
  }

  Future<bool> switchLoadout(GearLoadout loadout) async {
    final GearRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null ||
        userId == null ||
        userId.isEmpty ||
        state.isMutating ||
        state.activeLoadout == loadout) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      clearMutatingSlot: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final GearSnapshot snapshot = await repo.switchLoadout(
        userId: userId,
        loadout: loadout,
      );
      if (!mounted) {
        return false;
      }
      _applySnapshot(
        snapshot,
        feedback: 'تم تفعيل ${loadout.label(isArabic: true)} بنجاح.',
      );
      state = state.copyWith(isMutating: false);
      _onProfileUpdated?.call(snapshot.profile);
      return true;
    } on GearActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  Future<bool> socketCrystal({
    required GearSlot slot,
    required CrystalColor color,
    required int level,
  }) async {
    final GearRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      mutatingSlot: slot,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final GearSnapshot snapshot = await repo.socketCrystal(
        userId: userId,
        slot: slot,
        color: color,
        level: level,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      _applySnapshot(
        snapshot,
        feedback: 'تم تركيب كريستال ${color.label(isArabic: true)} Lv.$level.',
      );
      state = state.copyWith(isMutating: false, clearMutatingSlot: true);
      _onProfileUpdated?.call(snapshot.profile);
      _onBagChanged?.call();
      return true;
    } on GearActionException catch (error) {
      if (!mounted) {
        return false;
      }
      if (error.message.contains('INSUFFICIENT_GEAR_MATERIALS')) {
        _onBagChanged?.call();
      }
      final String cleanMsg = error.message.contains('INSUFFICIENT_GEAR_MATERIALS')
          ? 'لا تملك مواد تطوير عتاد كافية — يمكنك الحصول عليها من مهاجمة المتمردين أو المتجر.'
          : error.message;
      state = state.copyWith(
        isMutating: false,
        clearMutatingSlot: true,
        isOffline: error.isOffline,
        errorMessage: cleanMsg,
      );
      return false;
    }
  }

  Future<bool> unsocketCrystal({
    required GearSlot slot,
    required CrystalColor color,
  }) async {
    final GearRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      mutatingSlot: slot,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final GearSnapshot snapshot = await repo.unsocketCrystal(
        userId: userId,
        slot: slot,
        color: color,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      _applySnapshot(
        snapshot,
        feedback:
            'تم فك كريستال ${color.label(isArabic: true)} مجاناً وإعادته للحقيبة.',
      );
      state = state.copyWith(isMutating: false, clearMutatingSlot: true);
      _onProfileUpdated?.call(snapshot.profile);
      _onBagChanged?.call();
      return true;
    } on GearActionException catch (error) {
      if (!mounted) {
        return false;
      }
      if (error.message.contains('INSUFFICIENT_GEAR_MATERIALS')) {
        _onBagChanged?.call();
      }
      final String cleanMsg = error.message.contains('INSUFFICIENT_GEAR_MATERIALS')
          ? 'لا تملك مواد تطوير عتاد كافية — يمكنك الحصول عليها من مهاجمة المتمردين أو المتجر.'
          : error.message;
      state = state.copyWith(
        isMutating: false,
        clearMutatingSlot: true,
        isOffline: error.isOffline,
        errorMessage: cleanMsg,
      );
      return false;
    }
  }

  Future<bool> mergeCrystals({
    required CrystalColor color,
    required int fromLevel,
    int mergeCount = 1,
  }) async {
    final GearRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      clearMutatingSlot: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final GearSnapshot snapshot = await repo.mergeCrystals(
        userId: userId,
        color: color,
        fromLevel: fromLevel,
        mergeCount: mergeCount,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      _applySnapshot(
        snapshot,
        feedback:
            'تم دمج كريستال ${color.label(isArabic: true)} بنجاح إلى Lv.${fromLevel + 1}.',
      );
      state = state.copyWith(isMutating: false);
      return true;
    } on GearActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  Future<bool> updateCosmetics({
    required String avatarId,
    required String titleKey,
    required String frameKey,
  }) async {
    final GearRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      clearMutatingSlot: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final GearSnapshot snapshot = await repo.updateProfileCosmetics(
        userId: userId,
        avatarId: avatarId,
        titleKey: titleKey,
        frameKey: frameKey,
      );
      if (!mounted) {
        return false;
      }

      _applySnapshot(
        snapshot,
        feedback: 'تم تحديث مظهر البروفايل بنجاح.',
      );
      state = state.copyWith(isMutating: false);
      _onProfileUpdated?.call(snapshot.profile);
      return true;
    } on GearActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  void _applySnapshot(GearSnapshot snapshot, {String? feedback}) {
    state = state.copyWith(
      profile: snapshot.profile,
      items: snapshot.items,
      activeLoadout: snapshot.effectiveLoadout,
      crystalInventory: snapshot.crystalInventory,
      isOffline: false,
      clearErrorMessage: true,
      feedbackMessage: feedback,
    );
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }

  void applyServerProfile(PlayerProfile profile) {
    _activeUserId ??= profile.id;
    state = state.copyWith(
      profile: profile,
      activeLoadout: GearLoadout.fromKey(profile.activeGearLoadout),
    );
  }

  void _attachRealtime(GearRepository repo, String userId) {
    _detachRealtime();
    _gearSubscription = repo.watchGearChanges(userId).listen(
      (void _) {
        unawaited(refreshGear());
      },
      onError: (Object _) {},
    );
  }

  void _detachRealtime() {
    final StreamSubscription<void>? sub = _gearSubscription;
    _gearSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final GearRepository? repo = _repository;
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

typedef ValueChanged<T> = void Function(T value);

final StateNotifierProvider<GearController, GearState> gearControllerProvider =
    StateNotifierProvider<GearController, GearState>(
  (Ref ref) {
    return GearController(
      repository: ref.watch(gearRepositoryProvider),
      onProfileUpdated: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
      },
      onBagChanged: () {
        unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      },
    );
  },
);

final Provider<GearBonusSummary> activeGearBonusesProvider =
    Provider<GearBonusSummary>(
  (Ref ref) => ref.watch(gearControllerProvider).activeBonuses,
);
