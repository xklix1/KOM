import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class ResourceEconomyRepository {
  Future<PlayerProfile?> exchangeResource({
    required String direction,
    required GameResourceType resourceType,
    required int amount,
    required String idempotencyKey,
  });
}

class SupabaseResourceEconomyRepository implements ResourceEconomyRepository {
  SupabaseResourceEconomyRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<PlayerProfile?> exchangeResource({
    required String direction,
    required GameResourceType resourceType,
    required int amount,
    required String idempotencyKey,
  }) async {
    try {
      final Object? raw = await _client.rpc<Object?>(
        'exchange_resource',
        params: <String, Object?>{
          'p_direction': direction,
          'p_resource_type': resourceType.key,
          'p_amount': amount,
          'p_idempotency_key': idempotencyKey,
        },
      );
      if (raw is Map<Object?, Object?>) {
        final Object? profileObj = raw['profile'];
        if (profileObj is Map<Object?, Object?>) {
          return PlayerProfile.fromJson(profileObj);
        }
      }
      return null;
    } on PostgrestException catch (error) {
      throw HqActionException(
        message: _translateExchangeError(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw HqActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw HqActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw HqActionException(message: error.toString(), isOffline: true);
    }
  }

  static String _translateExchangeError(String raw) {
    final String msg = raw.trim();
    if (msg.startsWith('INSUFFICIENT_CASH')) {
      return 'رصيد الكاش الحالي غير كافٍ لشراء هذه الكمية.';
    }
    if (msg.startsWith('INSUFFICIENT_RESOURCES')) {
      return 'الكمية المتوفرة من هذا المورد لا تكفي لإتمام البيع.';
    }
    if (msg.startsWith('INVALID_AMOUNT')) {
      return 'يرجى إدخال كمية صحيحة لتنفيذ التبديل.';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist')) {
      return 'سوق تبديل الموارد غير مفعّل بعد — يرجى تطبيق تحديث المرحلة 5.14 في قاعدة البيانات.';
    }
    return msg;
  }
}

final Provider<ResourceEconomyRepository?> resourceEconomyRepositoryProvider =
    Provider<ResourceEconomyRepository?>((Ref ref) {
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  if (client == null) {
    return null;
  }
  return SupabaseResourceEconomyRepository(client);
});
