import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/store/domain/store_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StoreActionException implements Exception {
  const StoreActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class StoreRepository {
  Future<StoreOverviewSnapshot> fetchStoreOverview({
    PlayerProfile? fallbackProfile,
  });

  Future<IapVerificationResult> verifyPurchaseReceipt({
    required String platform,
    required String productId,
    required String receiptData,
    required String storeTransactionId,
    required String idempotencyKey,
    required PlayerProfile fallbackProfile,
  });
}

abstract interface class BullionLedgerRepository {
  Future<List<BullionTransaction>> fetchBullionLedger({int limit = 50});
}

class SupabaseStoreRepository
    implements StoreRepository, BullionLedgerRepository {
  SupabaseStoreRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<StoreOverviewSnapshot> fetchStoreOverview({
    PlayerProfile? fallbackProfile,
  }) async {
    return _guard(() async {
      final Object? response =
          await _client.rpc<Object?>('get_iap_store_overview');
      if (response is Map<Object?, Object?>) {
        return StoreOverviewSnapshot.fromJson(
          response,
          fallbackProfile: fallbackProfile,
        );
      }
      throw const StoreActionException(
        message: 'استجابة غير متوقعة من خادم المتجر.',
      );
    });
  }

  @override
  Future<IapVerificationResult> verifyPurchaseReceipt({
    required String platform,
    required String productId,
    required String receiptData,
    required String storeTransactionId,
    required String idempotencyKey,
    required PlayerProfile fallbackProfile,
  }) async {
    return _guard(() async {
      final FunctionResponse response = await _client.functions.invoke(
        'verify-iap-receipt',
        body: <String, Object?>{
          'platform': platform,
          'product_id': productId,
          'receipt_data': receiptData,
          'store_transaction_id': storeTransactionId,
          'idempotency_key': idempotencyKey,
        },
      );

      final Object? data = response.data;
      if (data is Map<Object?, Object?>) {
        final Object? errObj = data['error'];
        if (response.status >= 400 || errObj != null) {
          throw StoreActionException(
            message: errObj?.toString() ?? 'فشل التحقق السيرفري من إيصال الشراء.',
          );
        }
        return IapVerificationResult.fromJson(
          data,
          fallbackProfile: fallbackProfile,
        );
      }

      throw const StoreActionException(
        message: 'لم يتم استلام تأكيد صالح من خادم التحقق.',
      );
    });
  }

  @override
  Future<List<BullionTransaction>> fetchBullionLedger({int limit = 50}) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'get_my_bullion_transactions',
        params: <String, Object?>{'p_limit': limit},
      );
      if (response is Map<Object?, Object?>) {
        final Object? listObj = response['transactions'];
        if (listObj is List<Object?>) {
          return listObj
              .whereType<Map<Object?, Object?>>()
              .map(BullionTransaction.fromJson)
              .toList();
        }
      }
      return const <BullionTransaction>[];
    } on PostgrestException catch (error) {
      final String msg = error.message;
      // Graceful fallback when step 6.8 migration has not yet been applied.
      if (msg.contains('PGRST202') ||
          msg.contains('Could not find the function') ||
          msg.contains('does not exist')) {
        return const <BullionTransaction>[];
      }
      throw StoreActionException(message: msg);
    } on Object {
      return const <BullionTransaction>[];
    }
  }

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } on StoreActionException {
      rethrow;
    } on FunctionException catch (error) {
      final Object? details = error.details;
      String message = error.reasonPhrase ?? 'تعذر التحقق من الإيصال لدى السيرفر.';
      if (details is Map<Object?, Object?> && details['error'] != null) {
        message = details['error'].toString();
      } else if (details != null) {
        message = details.toString();
      }
      throw StoreActionException(message: message);
    } on PostgrestException catch (error) {
      throw StoreActionException(message: error.message);
    } on AuthException catch (error) {
      throw StoreActionException(message: error.message);
    } on SocketException {
      throw const StoreActionException(
        message: 'لا يوجد اتصال بالإنترنت لإتمام التحقق من المتجر.',
        isOffline: true,
      );
    } on Object catch (error) {
      final String text = error.toString();
      final bool offline = text.contains('SocketException') ||
          text.contains('Failed host lookup') ||
          text.contains('ClientException');
      throw StoreActionException(
        message: offline ? 'تعذر الاتصال بخادم التحقق.' : text,
        isOffline: offline,
      );
    }
  }
}

final Provider<StoreRepository?> storeRepositoryProvider =
    Provider<StoreRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseStoreRepository(client);
  },
);
