import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BagActionException implements Exception {
  const BagActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class BagRepository {
  Future<BagSnapshot> loadBag({PlayerProfile? fallbackProfile});
  Future<BagSnapshot> useItem({
    required String itemKey,
    required int quantity,
    required String idempotencyKey,
    String? targetType,
    String? targetId,
  });
}

class SupabaseBagRepository implements BagRepository {
  const SupabaseBagRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<BagSnapshot> loadBag({PlayerProfile? fallbackProfile}) async {
    try {
      final Object? raw = await _client.rpc('get_player_bag');
      return _parseSnapshot(raw, fallbackProfile: fallbackProfile);
    } on PostgrestException catch (error) {
      throw BagActionException(message: _translateError(error.message));
    } on SocketException {
      throw const BagActionException(
        message: 'لا يوجد اتصال بالخادم لتحميل الحقيبة.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const BagActionException(
        message: 'انتهت مهلة الاتصال عند تحميل الحقيبة.',
        isOffline: true,
      );
    }
  }

  @override
  Future<BagSnapshot> useItem({
    required String itemKey,
    required int quantity,
    required String idempotencyKey,
    String? targetType,
    String? targetId,
  }) async {
    try {
      final Object? raw = await _client.rpc(
        'use_bag_item',
        params: <String, Object?>{
          'p_item_key': itemKey,
          'p_quantity': quantity,
          'p_target_type': targetType,
          'p_target_id': targetId,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return _parseSnapshot(raw);
    } on PostgrestException catch (error) {
      throw BagActionException(message: _translateError(error.message));
    } on SocketException {
      throw const BagActionException(
        message: 'تعذر استخدام العنصر بسبب انقطاع الاتصال.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const BagActionException(
        message: 'انتهت مهلة استخدام العنصر من الحقيبة.',
        isOffline: true,
      );
    }
  }

  BagSnapshot _parseSnapshot(
    Object? raw, {
    PlayerProfile? fallbackProfile,
  }) {
    if (raw is! Map<Object?, Object?>) {
      throw const BagActionException(
        message: 'استجابة غير متوقعة من خادم الحقيبة.',
      );
    }

    final Object? profileObj = raw['profile'];
    final PlayerProfile profile = profileObj is Map<Object?, Object?>
        ? PlayerProfile.fromJson(profileObj)
        : (fallbackProfile ?? PlayerProfile.fromJson(raw));

    final List<PlayerBagItem> items = <PlayerBagItem>[];
    final Object? itemsRaw = raw['items'];
    if (itemsRaw is List<Object?>) {
      for (final Object? entry in itemsRaw) {
        if (entry is Map<Object?, Object?>) {
          final PlayerBagItem parsed = PlayerBagItem.fromJson(entry);
          if (parsed.itemKey.isNotEmpty && parsed.quantity > 0) {
            items.add(parsed);
          }
        }
      }
    }

    final List<BagItemDefinition> catalog = <BagItemDefinition>[];
    final Object? catalogRaw = raw['catalog'];
    if (catalogRaw is List<Object?>) {
      for (final Object? entry in catalogRaw) {
        if (entry is Map<Object?, Object?>) {
          final BagItemDefinition def = BagItemDefinition.fromJson(entry);
          if (def.itemKey.isNotEmpty) {
            catalog.add(def);
          }
        }
      }
    }

    bool completed = false;
    final Object? effectObj = raw['effect'];
    if (effectObj is Map<Object?, Object?>) {
      completed = effectObj['completed'] == true;
    }

    return BagSnapshot(
      profile: profile,
      items: items,
      catalog: catalog.isEmpty ? BagCatalog.defaultDefinitions : catalog,
      usedItemKey: raw['used_item_key']?.toString(),
      usedQuantity: raw['used_quantity'] is num
          ? (raw['used_quantity'] as num).toInt()
          : null,
      completedTarget: completed,
    );
  }

  String _translateError(String rawMessage) {
    final String msg = rawMessage.trim();
    if (msg.contains('INSUFFICIENT_BAG_ITEM')) {
      return 'الكمية المتوفرة في الحقيبة غير كافية.';
    }
    if (msg.contains('ITEM_LOCKED_FUTURE')) {
      return 'هذا العنصر سيتاح استخدامه في المرحلة 4 من التطوير.';
    }
    if (msg.contains('NO_ACTIVE_UPGRADE')) {
      return 'لا توجد ترقية مبنى نشطة لتسريعها حالياً.';
    }
    if (msg.contains('NO_ACTIVE_RESEARCH')) {
      return 'لا يوجد بحث علمي نشط لتسريعه حالياً.';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist')) {
      return 'نظام الحقيبة غير محدث في قاعدة البيانات — يرجى تطبيق ترقية 6.1 في Supabase.';
    }
    return msg;
  }
}

final Provider<BagRepository?> bagRepositoryProvider = Provider<BagRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseBagRepository(client);
  },
);
