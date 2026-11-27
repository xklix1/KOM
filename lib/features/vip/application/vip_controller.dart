import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/vip/data/vip_repository.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';

class VipController extends StateNotifier<VipState> {
  VipController({
    required this._repository,
    this._onProfileSynced,
    this._onBagRewardGranted,
  }) : super(const VipState(tiers: VipCatalog.defaultTiers));

  final VipRepository? _repository;
  final void Function(PlayerProfile profile)? _onProfileSynced;
  final Future<void> Function()? _onBagRewardGranted;

  Future<void> initializeVip({PlayerProfile? fallbackProfile}) async {
    if (fallbackProfile != null && state.profile == null) {
      state = state.copyWith(profile: fallbackProfile);
    }

    final VipRepository? repo = _repository;
    if (repo == null) {
      return;
    }

    state = state.copyWith(
      isLoading: true,
      clearErrorMessage: true,
      isOffline: false,
    );

    try {
      final VipOverview overview = await repo.getVipOverview(
        fallbackProfile: fallbackProfile,
      );
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        profile: overview.profile,
        tiers: overview.tiers,
        canClaimDailyLogin: overview.canClaimDailyLogin,
        canClaimDailyChest: overview.canClaimDailyChest,
        isOffline: false,
        clearErrorMessage: true,
      );
      _onProfileSynced?.call(overview.profile);
    } on VipActionException catch (error) {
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

  Future<bool> claimDailyLogin() async {
    final VipRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final VipOverview overview = await repo.claimDailyVipLogin(
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      final int awarded = overview.pointsAwarded ?? 100;
      state = state.copyWith(
        isMutating: false,
        profile: overview.profile,
        tiers: overview.tiers,
        canClaimDailyLogin: overview.canClaimDailyLogin,
        canClaimDailyChest: overview.canClaimDailyChest,
        isOffline: false,
        feedbackMessage:
            'تمت إضافة +${NumberFormatter.full(awarded)} نقطة VIP (سلسلة الدخول: ${overview.profile.vipLoginStreak}).',
      );
      _onProfileSynced?.call(overview.profile);
      return true;
    } on VipActionException catch (error) {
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

  Future<bool> claimDailyChest() async {
    final VipRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final VipOverview overview = await repo.claimDailyVipChest(
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      final int cash = overview.cashGranted ?? 0;
      final int bullion = overview.bullionGranted ?? 0;
      state = state.copyWith(
        isMutating: false,
        profile: overview.profile,
        tiers: overview.tiers,
        canClaimDailyLogin: overview.canClaimDailyLogin,
        canClaimDailyChest: overview.canClaimDailyChest,
        isOffline: false,
        feedbackMessage:
            'تم فتح صندوق VIP: +${NumberFormatter.compact(cash)} كاش و +$bullion سبائك ومسرّع بالحقيبة.',
      );
      _onProfileSynced?.call(overview.profile);
      await _onBagRewardGranted?.call();
      return true;
    } on VipActionException catch (error) {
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

  Future<bool> buyVipPoints(int points) async {
    final VipRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final VipOverview overview = await repo.buyVipPointsWithBullion(
        points: points,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        profile: overview.profile,
        tiers: overview.tiers,
        canClaimDailyLogin: overview.canClaimDailyLogin,
        canClaimDailyChest: overview.canClaimDailyChest,
        isOffline: false,
        feedbackMessage:
            'تم شحن +${NumberFormatter.full(points)} نقطة VIP — المستوى الحالي VIP ${overview.profile.vipLevel}.',
      );
      _onProfileSynced?.call(overview.profile);
      return true;
    } on VipActionException catch (error) {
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

  void applyServerProfile(PlayerProfile profile) {
    state = state.copyWith(profile: profile);
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }
}

final StateNotifierProvider<VipController, VipState> vipControllerProvider =
    StateNotifierProvider<VipController, VipState>(
  (Ref ref) {
    return VipController(
      repository: ref.watch(vipRepositoryProvider),
      onProfileSynced: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
      },
      onBagRewardGranted: () =>
          ref.read(bagControllerProvider.notifier).refreshBag(),
    );
  },
);
