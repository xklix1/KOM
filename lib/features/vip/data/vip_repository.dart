import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class VipActionException implements Exception {
  const VipActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class VipRepository {
  Future<VipOverview> getVipOverview({PlayerProfile? fallbackProfile});
  Future<VipOverview> claimDailyVipLogin({required String idempotencyKey});
  Future<VipOverview> claimDailyVipChest({required String idempotencyKey});
  Future<VipOverview> buyVipPointsWithBullion({
    required int points,
    required String idempotencyKey,
  });
}

class SupabaseVipRepository implements VipRepository {
  const SupabaseVipRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<VipOverview> getVipOverview({PlayerProfile? fallbackProfile}) async {
    try {
      final Object? raw = await _client.rpc('get_vip_overview');
      return _parseOverview(raw, fallbackProfile: fallbackProfile);
    } on PostgrestException catch (error) {
      throw VipActionException(message: _translateError(error.message));
    } on SocketException {
      throw const VipActionException(
        message: 'لا يوجد اتصال بالخادم لتحديث بيانات VIP.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const VipActionException(
        message: 'انتهت مهلة الاتصال عند تحميل نظام VIP.',
        isOffline: true,
      );
    }
  }

  @override
  Future<VipOverview> claimDailyVipLogin({
    required String idempotencyKey,
  }) async {
    try {
      final Object? raw = await _client.rpc(
        'claim_daily_vip_login',
        params: <String, Object?>{'p_idempotency_key': idempotencyKey},
      );
      return _parseOverview(raw);
    } on PostgrestException catch (error) {
      throw VipActionException(message: _translateError(error.message));
    } on SocketException {
      throw const VipActionException(
        message: 'تعذر استلام نقاط الدخول اليومي بسبب انقطاع الاتصال.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const VipActionException(
        message: 'انتهت مهلة استلام نقاط VIP اليومية.',
        isOffline: true,
      );
    }
  }

  @override
  Future<VipOverview> claimDailyVipChest({
    required String idempotencyKey,
  }) async {
    try {
      final Object? raw = await _client.rpc(
        'claim_daily_vip_chest',
        params: <String, Object?>{'p_idempotency_key': idempotencyKey},
      );
      return _parseOverview(raw);
    } on PostgrestException catch (error) {
      throw VipActionException(message: _translateError(error.message));
    } on SocketException {
      throw const VipActionException(
        message: 'تعذر استلام صندوق VIP اليومي بسبب انقطاع الاتصال.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const VipActionException(
        message: 'انتهت مهلة استلام صندوق VIP اليومي.',
        isOffline: true,
      );
    }
  }

  @override
  Future<VipOverview> buyVipPointsWithBullion({
    required int points,
    required String idempotencyKey,
  }) async {
    try {
      final Object? raw = await _client.rpc(
        'buy_vip_points_with_bullion',
        params: <String, Object?>{
          'p_points': points,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return _parseOverview(raw);
    } on PostgrestException catch (error) {
      throw VipActionException(message: _translateError(error.message));
    } on SocketException {
      throw const VipActionException(
        message: 'تعذر ترقية نقاط VIP بسبب انقطاع الاتصال.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const VipActionException(
        message: 'انتهت مهلة عملية ترقية نقاط VIP.',
        isOffline: true,
      );
    }
  }

  VipOverview _parseOverview(
    Object? raw, {
    PlayerProfile? fallbackProfile,
  }) {
    if (raw is! Map<Object?, Object?>) {
      throw const VipActionException(
        message: 'استجابة غير متوقعة من خادم نظام VIP.',
      );
    }

    final Object? profileObj = raw['profile'];
    final PlayerProfile profile = profileObj is Map<Object?, Object?>
        ? PlayerProfile.fromJson(profileObj)
        : (fallbackProfile ?? PlayerProfile.fromJson(raw));

    final List<VipTierConfig> tiers = <VipTierConfig>[];
    final Object? tiersRaw = raw['tiers'];
    if (tiersRaw is List<Object?>) {
      for (final Object? row in tiersRaw) {
        if (row is Map<Object?, Object?>) {
          tiers.add(VipTierConfig.fromJson(row));
        }
      }
    }

    return VipOverview(
      profile: profile,
      tiers: tiers.isEmpty ? VipCatalog.defaultTiers : tiers,
      canClaimDailyLogin: raw['can_claim_daily_login'] == true,
      canClaimDailyChest: raw['can_claim_daily_chest'] == true,
      pointsAwarded: _toInt(raw['points_awarded']),
      cashGranted: _toInt(raw['cash_granted']),
      bullionGranted: _toInt(raw['bullion_granted']),
      speedupItemKey: raw['speedup_item_key']?.toString(),
      speedupQty: _toInt(raw['speedup_qty']),
    );
  }

  int? _toInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  String _translateError(String rawMessage) {
    final String msg = rawMessage.trim();
    if (msg.contains('VIP_DAILY_ALREADY_CLAIMED')) {
      return 'تم استلام نقاط الدخول اليومي لنظام VIP اليوم بالفعل.';
    }
    if (msg.contains('VIP_CHEST_ALREADY_CLAIMED')) {
      return 'تم فتح صندوق VIP اليومي اليوم بالفعل.';
    }
    if (msg.contains('INSUFFICIENT_BULLION')) {
      return 'رصيد السبائك غير كافٍ لشراء حزمة VIP.';
    }
    if (msg.contains('INVALID_VIP_PACK')) {
      return 'حزمة نقاط VIP المحددة غير صالحة.';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist')) {
      return 'نظام VIP غير محدث في قاعدة البيانات — يرجى تطبيق ترقية 6.1 في Supabase.';
    }
    return msg;
  }
}

final Provider<VipRepository?> vipRepositoryProvider = Provider<VipRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseVipRepository(client);
  },
);
