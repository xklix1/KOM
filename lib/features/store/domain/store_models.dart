import 'package:kom/features/boot/domain/boot_models.dart';

enum StorePurchaseStatus {
  pending,
  purchased,
  restored,
  canceled,
  error,
}

class IapProduct {
  const IapProduct({
    required this.productId,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.bullionAmount,
    required this.bonusBullion,
    required this.priceUsdCents,
    required this.sortOrder,
    required this.firstPurchaseEligible,
    this.isPopular = false,
    this.isBestValue = false,
    this.storeLocalizedPrice,
    this.storeCurrencyCode,
    this.storeAvailable = false,
  });

  final String productId;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final int bullionAmount;
  final int bonusBullion;
  final int priceUsdCents;
  final int sortOrder;
  final bool firstPurchaseEligible;
  final bool isPopular;
  final bool isBestValue;
  final String? storeLocalizedPrice;
  final String? storeCurrencyCode;
  final bool storeAvailable;

  int get effectiveBullion =>
      firstPurchaseEligible ? (bullionAmount + bonusBullion) : bullionAmount;

  String displayTitle({required bool isArabic}) => isArabic ? titleAr : titleEn;

  String displaySubtitle({required bool isArabic}) =>
      isArabic ? subtitleAr : subtitleEn;

  String get formattedFallbackPrice {
    final double dollars = priceUsdCents / 100.0;
    return '\$${dollars.toStringAsFixed(2)}';
  }

  String get displayPrice =>
      (storeLocalizedPrice != null && storeLocalizedPrice!.trim().isNotEmpty)
          ? storeLocalizedPrice!.trim()
          : formattedFallbackPrice;

  IapProduct copyWith({
    bool? firstPurchaseEligible,
    String? storeLocalizedPrice,
    String? storeCurrencyCode,
    bool? storeAvailable,
  }) {
    return IapProduct(
      productId: productId,
      titleAr: titleAr,
      titleEn: titleEn,
      subtitleAr: subtitleAr,
      subtitleEn: subtitleEn,
      bullionAmount: bullionAmount,
      bonusBullion: bonusBullion,
      priceUsdCents: priceUsdCents,
      sortOrder: sortOrder,
      firstPurchaseEligible:
          firstPurchaseEligible ?? this.firstPurchaseEligible,
      isPopular: isPopular,
      isBestValue: isBestValue,
      storeLocalizedPrice: storeLocalizedPrice ?? this.storeLocalizedPrice,
      storeCurrencyCode: storeCurrencyCode ?? this.storeCurrencyCode,
      storeAvailable: storeAvailable ?? this.storeAvailable,
    );
  }

  factory IapProduct.fromJson(Map<Object?, Object?> raw) {
    return IapProduct(
      productId: _readString(raw, const <String>['product_id']) ?? '',
      titleAr: _readString(raw, const <String>['title_ar']) ?? 'حزمة سبائك',
      titleEn: _readString(raw, const <String>['title_en']) ?? 'Bullion Pack',
      subtitleAr: _readString(raw, const <String>['subtitle_ar']) ?? '',
      subtitleEn: _readString(raw, const <String>['subtitle_en']) ?? '',
      bullionAmount: _readInt(raw, const <String>['bullion_amount']) ?? 0,
      bonusBullion: _readInt(raw, const <String>['bonus_bullion']) ?? 0,
      priceUsdCents: _readInt(raw, const <String>['price_usd_cents']) ?? 99,
      sortOrder: _readInt(raw, const <String>['sort_order']) ?? 0,
      firstPurchaseEligible:
          _readBool(raw, const <String>['first_purchase_eligible']) ?? false,
      isPopular: _readBool(raw, const <String>['is_popular']) ?? false,
      isBestValue: _readBool(raw, const <String>['is_best_value']) ?? false,
    );
  }
}

class IapTransaction {
  const IapTransaction({
    required this.id,
    required this.productId,
    required this.platform,
    required this.storeTransactionId,
    required this.environment,
    required this.bullionCredited,
    required this.firstPurchaseBonusApplied,
    required this.verificationStatus,
    required this.createdAtUtc,
  });

  final String id;
  final String productId;
  final String platform;
  final String storeTransactionId;
  final String environment;
  final int bullionCredited;
  final bool firstPurchaseBonusApplied;
  final String verificationStatus;
  final DateTime createdAtUtc;

  factory IapTransaction.fromJson(Map<Object?, Object?> raw) {
    return IapTransaction(
      id: _readString(raw, const <String>['id']) ?? '',
      productId: _readString(raw, const <String>['product_id']) ?? '',
      platform: _readString(raw, const <String>['platform']) ?? 'android',
      storeTransactionId:
          _readString(raw, const <String>['store_transaction_id']) ?? '',
      environment:
          _readString(raw, const <String>['environment']) ?? 'production',
      bullionCredited: _readInt(raw, const <String>['bullion_credited']) ?? 0,
      firstPurchaseBonusApplied:
          _readBool(raw, const <String>['first_purchase_bonus_applied']) ??
              false,
      verificationStatus:
          _readString(raw, const <String>['verification_status']) ?? 'verified',
      createdAtUtc: _readDateTime(raw, const <String>['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

class StoreOverviewSnapshot {
  const StoreOverviewSnapshot({
    required this.profile,
    required this.products,
    required this.recentTransactions,
  });

  final PlayerProfile profile;
  final List<IapProduct> products;
  final List<IapTransaction> recentTransactions;

  factory StoreOverviewSnapshot.fromJson(
    Map<Object?, Object?> raw, {
    PlayerProfile? fallbackProfile,
  }) {
    final Object? profileObj = raw['profile'];
    final Map<Object?, Object?> profileMap = profileObj is Map<Object?, Object?>
        ? profileObj
        : const <Object?, Object?>{};
    final PlayerProfile profile = profileMap.isNotEmpty
        ? PlayerProfile.fromJson(profileMap)
        : (fallbackProfile ??
            const PlayerProfile(
              id: '',
              accountCode: 'KOM-0000',
              displayName: 'شركة ناشئة',
              hqLevel: 1,
              cash: 0,
              bullion: 0,
              powerScore: 0,
            ));

    final List<IapProduct> products = <IapProduct>[];
    final Object? prodObj = raw['products'];
    if (prodObj is List<Object?>) {
      for (final Object? entry in prodObj) {
        if (entry is Map<Object?, Object?>) {
          products.add(IapProduct.fromJson(entry));
        }
      }
    }

    final List<IapTransaction> transactions = <IapTransaction>[];
    final Object? txObj = raw['recent_transactions'];
    if (txObj is List<Object?>) {
      for (final Object? entry in txObj) {
        if (entry is Map<Object?, Object?>) {
          transactions.add(IapTransaction.fromJson(entry));
        }
      }
    }

    return StoreOverviewSnapshot(
      profile: profile,
      products: products,
      recentTransactions: transactions,
    );
  }
}

class IapVerificationResult {
  const IapVerificationResult({
    required this.alreadyProcessed,
    required this.transactionId,
    required this.bullionCredited,
    required this.firstPurchaseBonusApplied,
    required this.profile,
  });

  final bool alreadyProcessed;
  final String transactionId;
  final int bullionCredited;
  final bool firstPurchaseBonusApplied;
  final PlayerProfile profile;

  factory IapVerificationResult.fromJson(
    Map<Object?, Object?> raw, {
    required PlayerProfile fallbackProfile,
  }) {
    final Object? profileObj = raw['profile'];
    final Map<Object?, Object?> profileMap = profileObj is Map<Object?, Object?>
        ? profileObj
        : const <Object?, Object?>{};
    final PlayerProfile profile = profileMap.isNotEmpty
        ? PlayerProfile.fromJson(profileMap)
        : fallbackProfile;

    return IapVerificationResult(
      alreadyProcessed:
          _readBool(raw, const <String>['already_processed']) ?? false,
      transactionId: _readString(raw, const <String>['transaction_id']) ?? '',
      bullionCredited: _readInt(raw, const <String>['bullion_credited']) ?? 0,
      firstPurchaseBonusApplied:
          _readBool(raw, const <String>['first_purchase_bonus_applied']) ??
              false,
      profile: profile,
    );
  }
}

class StoreProductListing {
  const StoreProductListing({
    required this.productId,
    required this.title,
    required this.description,
    required this.localizedPrice,
    required this.currencyCode,
  });

  final String productId;
  final String title;
  final String description;
  final String localizedPrice;
  final String currencyCode;
}

class StorePurchaseEvent {
  const StorePurchaseEvent({
    required this.productId,
    required this.status,
    required this.storeTransactionId,
    required this.receiptData,
    required this.pendingCompletePurchase,
    required this.nativeHandle,
    this.errorMessage,
  });

  final String productId;
  final StorePurchaseStatus status;
  final String storeTransactionId;
  final String receiptData;
  final bool pendingCompletePurchase;
  final Object? nativeHandle;
  final String? errorMessage;
}

class BullionTransaction {
  const BullionTransaction({
    required this.id,
    required this.delta,
    required this.balanceBefore,
    required this.balanceAfter,
    required this.reasonCode,
    required this.reasonAr,
    required this.reasonEn,
    required this.createdAtUtc,
    this.refId,
  });

  final String id;
  final int delta;
  final int balanceBefore;
  final int balanceAfter;
  final String reasonCode;
  final String reasonAr;
  final String reasonEn;
  final DateTime createdAtUtc;
  final String? refId;

  bool get isCredit => delta > 0;

  String localizedReason({required bool isArabic}) =>
      isArabic ? reasonAr : reasonEn;

  factory BullionTransaction.fromJson(Map<Object?, Object?> raw) {
    final int delta = _readInt(raw, const <String>['delta']) ?? 0;
    return BullionTransaction(
      id: _readString(raw, const <String>['id']) ?? '',
      delta: delta,
      balanceBefore: _readInt(raw, const <String>['balance_before']) ?? 0,
      balanceAfter: _readInt(raw, const <String>['balance_after']) ?? 0,
      reasonCode: _readString(raw, const <String>['reason_code']) ?? 'system',
      reasonAr: _readString(raw, const <String>['reason_ar']) ??
          (delta >= 0 ? 'إضافة سبائك' : 'صرف سبائك'),
      reasonEn: _readString(raw, const <String>['reason_en']) ??
          (delta >= 0 ? 'Bullion added' : 'Bullion spent'),
      createdAtUtc: _readDateTime(raw, const <String>['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      refId: _readString(raw, const <String>['ref_id']),
    );
  }
}

class StoreState {
  const StoreState({
    this.isLoading = false,
    this.isStoreAvailable = false,
    this.activeProductPurchaseId,
    this.isVerifyingReceipt = false,
    this.isOffline = false,
    this.profile,
    this.products = const <IapProduct>[],
    this.recentTransactions = const <IapTransaction>[],
    this.bullionLedger = const <BullionTransaction>[],
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isStoreAvailable;
  final String? activeProductPurchaseId;
  final bool isVerifyingReceipt;
  final bool isOffline;
  final PlayerProfile? profile;
  final List<IapProduct> products;
  final List<IapTransaction> recentTransactions;
  final List<BullionTransaction> bullionLedger;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get isBusy =>
      isVerifyingReceipt || activeProductPurchaseId != null;

  StoreState copyWith({
    bool? isLoading,
    bool? isStoreAvailable,
    String? activeProductPurchaseId,
    bool clearActiveProductPurchaseId = false,
    bool? isVerifyingReceipt,
    bool? isOffline,
    PlayerProfile? profile,
    List<IapProduct>? products,
    List<IapTransaction>? recentTransactions,
    List<BullionTransaction>? bullionLedger,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return StoreState(
      isLoading: isLoading ?? this.isLoading,
      isStoreAvailable: isStoreAvailable ?? this.isStoreAvailable,
      activeProductPurchaseId: clearActiveProductPurchaseId
          ? null
          : (activeProductPurchaseId ?? this.activeProductPurchaseId),
      isVerifyingReceipt: isVerifyingReceipt ?? this.isVerifyingReceipt,
      isOffline: isOffline ?? this.isOffline,
      profile: profile ?? this.profile,
      products: products ?? this.products,
      recentTransactions: recentTransactions ?? this.recentTransactions,
      bullionLedger: bullionLedger ?? this.bullionLedger,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

Object? _firstPresent(Map<Object?, Object?> raw, List<String> keys) {
  for (final String key in keys) {
    if (raw.containsKey(key) && raw[key] != null) {
      return raw[key];
    }
  }
  return null;
}

String? _readString(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value == null) {
    return null;
  }
  final String trimmed = value.toString().trim();
  return trimmed.isEmpty ? null : trimmed;
}

bool? _readBool(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final String lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') {
      return true;
    }
    if (lower == 'false' || lower == '0') {
      return false;
    }
  }
  return null;
}

int? _readInt(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

DateTime? _readDateTime(Map<Object?, Object?> raw, List<String> keys) {
  final String? text = _readString(raw, keys);
  if (text == null) {
    return null;
  }
  return DateTime.tryParse(text)?.toUtc();
}
