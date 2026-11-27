import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/store/data/store_billing_service.dart';
import 'package:kom/features/store/data/store_repository.dart';
import 'package:kom/features/store/domain/store_models.dart';

class StoreController extends StateNotifier<StoreState> {
  StoreController({
    required this._repository,
    required this._billingService,
    this._onProfileUpdated,
  }) : super(const StoreState());

  final StoreRepository? _repository;
  final StoreBillingService _billingService;
  final ValueChanged<PlayerProfile>? _onProfileUpdated;

  StreamSubscription<List<StorePurchaseEvent>>? _purchaseSub;
  final Map<String, String> _pendingIdempotencyByProduct = <String, String>{};
  final Set<String> _sessionVerifiedTxIds = <String>{};
  bool _isInitializing = false;
  String? _activeUserId;
  PlayerProfile? _fallbackProfile;

  Future<void> initializeStore({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;
    _fallbackProfile = fallbackProfile;
    _attachPurchaseStream();

    final StoreRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        profile: fallbackProfile ?? state.profile,
        errorMessage: 'اتصال الخادم غير مهيأ لتحميل المتجر.',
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
      await _loadOverviewWithStoreListings(repo);
    } on StoreActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        profile: fallbackProfile ?? state.profile,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: true,
        profile: fallbackProfile ?? state.profile,
        errorMessage: error.toString(),
      );
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> refreshStore() async {
    final StoreRepository? repo = _repository;
    if (repo == null) {
      return;
    }
    try {
      await _loadOverviewWithStoreListings(repo);
    } on StoreActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    }
  }

  Future<bool> purchasePack(IapProduct product) async {
    if (state.isBusy) {
      return false;
    }
    if (!state.isStoreAvailable || !product.storeAvailable) {
      state = state.copyWith(
        errorMessage: 'هذه الحزمة غير متاحة للشراء من المتجر على هذا الجهاز حالياً.',
      );
      return false;
    }

    final String userId = _activeUserId ?? state.profile?.id ?? '';
    final String idempotencyKey = UuidGenerator.v4();
    _pendingIdempotencyByProduct[product.productId] = idempotencyKey;

    state = state.copyWith(
      activeProductPurchaseId: product.productId,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final bool launched = await _billingService.buyConsumable(
        productId: product.productId,
        obfuscatedUserId: userId,
      );
      if (!launched && mounted) {
        _pendingIdempotencyByProduct.remove(product.productId);
        state = state.copyWith(
          clearActiveProductPurchaseId: true,
          errorMessage: 'تعذر فتح نافذة الدفع الخاصة بالمتجر.',
        );
      }
      return launched;
    } on Object catch (error) {
      _pendingIdempotencyByProduct.remove(product.productId);
      if (mounted) {
        state = state.copyWith(
          clearActiveProductPurchaseId: true,
          errorMessage: error.toString(),
        );
      }
      return false;
    }
  }

  Future<void> restorePurchases() async {
    if (state.isBusy) {
      return;
    }
    if (!state.isStoreAvailable) {
      state = state.copyWith(
        errorMessage: 'خدمة المتجر غير متاحة للاستعادة حالياً.',
      );
      return;
    }
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
    try {
      await _billingService.restorePurchases(
        applicationUserName: _activeUserId ?? state.profile?.id,
      );
    } on Object catch (error) {
      if (mounted) {
        state = state.copyWith(errorMessage: error.toString());
      }
    }
  }

  Future<void> _loadOverviewWithStoreListings(StoreRepository repo) async {
    final StoreOverviewSnapshot overview = await repo.fetchStoreOverview(
      fallbackProfile: state.profile ?? _fallbackProfile,
    );

    final bool available = await _billingService.isAvailable();
    Map<String, StoreProductListing> listings =
        const <String, StoreProductListing>{};
    if (available && overview.products.isNotEmpty) {
      listings = await _billingService.queryProducts(
        overview.products.map((IapProduct p) => p.productId).toSet(),
      );
    }

    if (!mounted) {
      return;
    }

    final List<IapProduct> mergedProducts = overview.products.map((IapProduct p) {
      final StoreProductListing? listing = listings[p.productId];
      if (listing == null) {
        return p.copyWith(storeAvailable: false);
      }
      return p.copyWith(
        storeLocalizedPrice: listing.localizedPrice,
        storeCurrencyCode: listing.currencyCode,
        storeAvailable: true,
      );
    }).toList();

    final List<BullionTransaction> ledger = repo is BullionLedgerRepository
        ? await (repo as BullionLedgerRepository).fetchBullionLedger()
        : state.bullionLedger;

    if (!mounted) {
      return;
    }

    state = state.copyWith(
      isLoading: false,
      isOffline: false,
      isStoreAvailable: available,
      profile: overview.profile,
      products: mergedProducts,
      recentTransactions: overview.recentTransactions,
      bullionLedger: ledger,
      clearErrorMessage: true,
    );
  }

  void _attachPurchaseStream() {
    if (_purchaseSub != null) {
      return;
    }
    _purchaseSub = _billingService.purchaseEvents.listen(
      (List<StorePurchaseEvent> events) {
        unawaited(_handlePurchaseEvents(events));
      },
      onError: (Object error) {
        if (!mounted) {
          return;
        }
        state = state.copyWith(
          clearActiveProductPurchaseId: true,
          isVerifyingReceipt: false,
          errorMessage: error.toString(),
        );
      },
    );
  }

  Future<void> _handlePurchaseEvents(List<StorePurchaseEvent> events) async {
    for (final StorePurchaseEvent event in events) {
      if (!mounted) {
        return;
      }

      switch (event.status) {
        case StorePurchaseStatus.pending:
          state = state.copyWith(
            activeProductPurchaseId: event.productId,
            clearErrorMessage: true,
            clearFeedbackMessage: true,
          );
        case StorePurchaseStatus.canceled:
          _pendingIdempotencyByProduct.remove(event.productId);
          state = state.copyWith(
            clearActiveProductPurchaseId: true,
            isVerifyingReceipt: false,
            errorMessage: 'تم إلغاء عملية الشراء من قبل المستخدم.',
          );
        case StorePurchaseStatus.error:
          _pendingIdempotencyByProduct.remove(event.productId);
          if (event.pendingCompletePurchase) {
            await _billingService.completePurchase(event);
          }
          if (!mounted) {
            return;
          }
          state = state.copyWith(
            clearActiveProductPurchaseId: true,
            isVerifyingReceipt: false,
            errorMessage: event.errorMessage ?? 'حدث خطأ أثناء الدفع في المتجر.',
          );
        case StorePurchaseStatus.purchased:
        case StorePurchaseStatus.restored:
          await _verifyAndCompletePurchase(event);
      }
    }
  }

  Future<void> _verifyAndCompletePurchase(StorePurchaseEvent event) async {
    final String dedupKey = '${event.productId}::${event.storeTransactionId}';
    if (_sessionVerifiedTxIds.contains(dedupKey)) {
      await _billingService.completePurchase(event);
      return;
    }

    final StoreRepository? repo = _repository;
    final PlayerProfile? fallbackProfile = state.profile ?? _fallbackProfile;
    if (repo == null || fallbackProfile == null) {
      state = state.copyWith(
        clearActiveProductPurchaseId: true,
        isVerifyingReceipt: false,
        errorMessage: 'تعذر التحقق من الإيصال لعدم توفر الجلسة.',
      );
      return;
    }

    if (event.receiptData.trim().isEmpty ||
        event.storeTransactionId.trim().isEmpty) {
      state = state.copyWith(
        clearActiveProductPurchaseId: true,
        isVerifyingReceipt: false,
        errorMessage: 'بيانات إيصال الشراء غير مكتملة للتحقق السيرفري.',
      );
      return;
    }

    final String idempotencyKey =
        _pendingIdempotencyByProduct.remove(event.productId) ??
            UuidGenerator.v4();

    state = state.copyWith(
      isVerifyingReceipt: true,
      activeProductPurchaseId: event.productId,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final IapVerificationResult verified = await repo.verifyPurchaseReceipt(
        platform: _billingService.platformKey,
        productId: event.productId,
        receiptData: event.receiptData,
        storeTransactionId: event.storeTransactionId,
        idempotencyKey: idempotencyKey,
        fallbackProfile: fallbackProfile,
      );

      _sessionVerifiedTxIds.add(dedupKey);
      await _billingService.completePurchase(event);

      if (!mounted) {
        return;
      }

      _onProfileUpdated?.call(verified.profile);
      await _loadOverviewWithStoreListings(repo);
      if (!mounted) {
        return;
      }

      final String message = verified.alreadyProcessed
          ? 'تم التحقق مسبقاً من هذه المعاملة وتأكيد رصيد السبائك.'
          : 'تم التحقق سيرفرياً وإضافة ${verified.bullionCredited} سبيكة إلى رصيدك.';

      state = state.copyWith(
        isVerifyingReceipt: false,
        clearActiveProductPurchaseId: true,
        profile: verified.profile,
        feedbackMessage: message,
      );
    } on StoreActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isVerifyingReceipt: false,
        clearActiveProductPurchaseId: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isVerifyingReceipt: false,
        clearActiveProductPurchaseId: true,
        errorMessage: error.toString(),
      );
    }
  }

  @override
  void dispose() {
    final StreamSubscription<List<StorePurchaseEvent>>? sub = _purchaseSub;
    _purchaseSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }
}

final StateNotifierProvider<StoreController, StoreState> storeControllerProvider =
    StateNotifierProvider<StoreController, StoreState>(
  (Ref ref) => StoreController(
    repository: ref.watch(storeRepositoryProvider),
    billingService: ref.watch(storeBillingServiceProvider),
    onProfileUpdated: (PlayerProfile profile) {
      ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
    },
  ),
);
