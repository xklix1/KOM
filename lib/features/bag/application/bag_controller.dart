import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/bag/data/bag_repository.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/vip/application/vip_controller.dart';

class BagController extends StateNotifier<BagState> {
  BagController({
    required this._repository,
    this._onProfileSynced,
    this._onCityNeedsRefresh,
  }) : super(const BagState(catalog: BagCatalog.defaultDefinitions));

  final BagRepository? _repository;
  final void Function(PlayerProfile profile)? _onProfileSynced;
  final Future<void> Function()? _onCityNeedsRefresh;

  Future<void> initializeBag({PlayerProfile? fallbackProfile}) async {
    if (fallbackProfile != null && state.profile == null) {
      state = state.copyWith(profile: fallbackProfile);
    }
    final BagRepository? repo = _repository;
    if (repo == null) {
      return;
    }

    state = state.copyWith(
      isLoading: true,
      clearErrorMessage: true,
      isOffline: false,
    );

    try {
      final BagSnapshot snapshot = await repo.loadBag(
        fallbackProfile: fallbackProfile,
      );
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        profile: snapshot.profile,
        items: snapshot.items,
        catalog: snapshot.catalog,
        isOffline: false,
        clearErrorMessage: true,
      );
      _onProfileSynced?.call(snapshot.profile);
    } on BagActionException catch (error) {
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
    }
  }

  Future<void> refreshBag() async {
    final BagRepository? repo = _repository;
    if (repo == null) {
      return;
    }
    try {
      final BagSnapshot snapshot = await repo.loadBag(
        fallbackProfile: state.profile,
      );
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        profile: snapshot.profile,
        items: snapshot.items,
        catalog: snapshot.catalog,
        isOffline: false,
        clearErrorMessage: true,
      );
      _onProfileSynced?.call(snapshot.profile);
    } on Object {
      // Quietly preserve last known inventory on background refresh failure.
    }
  }

  Future<bool> useItem({
    required String itemKey,
    int quantity = 1,
    String? targetType,
    String? targetId,
  }) async {
    final BagRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final BagSnapshot snapshot = await repo.useItem(
        itemKey: itemKey,
        quantity: quantity,
        idempotencyKey: UuidGenerator.v4(),
        targetType: targetType,
        targetId: targetId,
      );
      if (!mounted) {
        return false;
      }
      final BagItemDefinition def =
          BagCatalog.byKey(itemKey, catalog: snapshot.catalog);
      state = state.copyWith(
        isMutating: false,
        profile: snapshot.profile,
        items: snapshot.items,
        catalog: snapshot.catalog,
        isOffline: false,
        feedbackMessage: 'تم استخدام ${def.nameAr} (×$quantity) بنجاح.',
      );
      _onProfileSynced?.call(snapshot.profile);
      if (def.effectType == 'speedup_seconds' &&
          (targetType == null || targetType == 'building')) {
        await _onCityNeedsRefresh?.call();
      }
      return true;
    } on BagActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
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
}

final StateNotifierProvider<BagController, BagState> bagControllerProvider =
    StateNotifierProvider<BagController, BagState>(
  (Ref ref) {
    return BagController(
      repository: ref.watch(bagRepositoryProvider),
      onProfileSynced: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
        ref.read(vipControllerProvider.notifier).applyServerProfile(profile);
      },
      onCityNeedsRefresh: () =>
          ref.read(hqControllerProvider.notifier).refreshCity(),
    );
  },
);
