import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:kom/features/store/domain/store_models.dart';

abstract class StoreBillingService {
  String get platformKey;

  Stream<List<StorePurchaseEvent>> get purchaseEvents;

  Future<bool> isAvailable();

  Future<Map<String, StoreProductListing>> queryProducts(
    Set<String> productIds,
  );

  Future<bool> buyConsumable({
    required String productId,
    required String obfuscatedUserId,
  });

  Future<void> completePurchase(StorePurchaseEvent event);

  Future<void> restorePurchases({String? applicationUserName});

  void dispose();
}

class NativeStoreBillingService implements StoreBillingService {
  NativeStoreBillingService({InAppPurchase? inAppPurchase})
      : _iap = inAppPurchase ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  final Map<String, ProductDetails> _cachedDetails = <String, ProductDetails>{};

  @override
  String get platformKey {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      return 'ios';
    }
    return 'android';
  }

  @override
  Stream<List<StorePurchaseEvent>> get purchaseEvents {
    return _iap.purchaseStream.map(
      (List<PurchaseDetails> items) =>
          items.map(_mapPurchaseDetails).toList(),
    );
  }

  @override
  Future<bool> isAvailable() async {
    try {
      return await _iap.isAvailable();
    } on Object {
      return false;
    }
  }

  @override
  Future<Map<String, StoreProductListing>> queryProducts(
    Set<String> productIds,
  ) async {
    if (productIds.isEmpty) {
      return const <String, StoreProductListing>{};
    }
    try {
      final ProductDetailsResponse response =
          await _iap.queryProductDetails(productIds);
      final Map<String, StoreProductListing> mapped =
          <String, StoreProductListing>{};
      for (final ProductDetails details in response.productDetails) {
        _cachedDetails[details.id] = details;
        mapped[details.id] = StoreProductListing(
          productId: details.id,
          title: details.title,
          description: details.description,
          localizedPrice: details.price,
          currencyCode: details.currencyCode,
        );
      }
      return mapped;
    } on Object {
      return const <String, StoreProductListing>{};
    }
  }

  @override
  Future<bool> buyConsumable({
    required String productId,
    required String obfuscatedUserId,
  }) async {
    final ProductDetails? details = _cachedDetails[productId];
    if (details == null) {
      return false;
    }
    final PurchaseParam param = PurchaseParam(
      productDetails: details,
      applicationUserName: obfuscatedUserId,
    );
    final bool isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return _iap.buyConsumable(
      purchaseParam: param,
      // On Android, defer consumption until after server verification succeeds.
      autoConsume: !isAndroid,
    );
  }

  @override
  Future<void> completePurchase(StorePurchaseEvent event) async {
    final Object? nativeHandle = event.nativeHandle;
    if (nativeHandle is! PurchaseDetails) {
      return;
    }

    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        (event.status == StorePurchaseStatus.purchased ||
            event.status == StorePurchaseStatus.restored)) {
      try {
        final InAppPurchaseAndroidPlatformAddition androidAddition =
            _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
        await androidAddition.consumePurchase(nativeHandle);
      } on Object {
        // Fall through to completePurchase if direct consume is unavailable.
      }
    }

    if (nativeHandle.pendingCompletePurchase) {
      await _iap.completePurchase(nativeHandle);
    }
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) {
    return _iap.restorePurchases(applicationUserName: applicationUserName);
  }

  @override
  void dispose() {
    _cachedDetails.clear();
  }

  StorePurchaseEvent _mapPurchaseDetails(PurchaseDetails details) {
    final StorePurchaseStatus mappedStatus;
    switch (details.status) {
      case PurchaseStatus.pending:
        mappedStatus = StorePurchaseStatus.pending;
      case PurchaseStatus.purchased:
        mappedStatus = StorePurchaseStatus.purchased;
      case PurchaseStatus.restored:
        mappedStatus = StorePurchaseStatus.restored;
      case PurchaseStatus.canceled:
        mappedStatus = StorePurchaseStatus.canceled;
      case PurchaseStatus.error:
        mappedStatus = StorePurchaseStatus.error;
    }

    final String rawPurchaseId = (details.purchaseID ?? '').trim();
    final String receipt = details.verificationData.serverVerificationData.trim();
    final String safeTxId = rawPurchaseId.isNotEmpty
        ? rawPurchaseId
        : (receipt.length > 64 ? receipt.substring(0, 64) : receipt);

    return StorePurchaseEvent(
      productId: details.productID,
      status: mappedStatus,
      storeTransactionId: safeTxId,
      receiptData: receipt,
      pendingCompletePurchase: details.pendingCompletePurchase,
      nativeHandle: details,
      errorMessage: details.error?.message,
    );
  }
}

final Provider<StoreBillingService> storeBillingServiceProvider =
    Provider<StoreBillingService>((Ref ref) {
  final NativeStoreBillingService service = NativeStoreBillingService();
  ref.onDispose(service.dispose);
  return service;
});
