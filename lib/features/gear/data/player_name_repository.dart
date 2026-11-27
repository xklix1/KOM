import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/player_name_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class PlayerNameRepository {
  Future<NameAvailabilityResult> checkAvailability(String rawName);

  Future<PlayerNameUpdateResult> updatePlayerName({
    required String newName,
    required String idempotencyKey,
  });
}

class SupabasePlayerNameRepository implements PlayerNameRepository {
  SupabasePlayerNameRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<NameAvailabilityResult> checkAvailability(String rawName) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'check_player_name_available',
        params: <String, Object?>{
          'p_name': rawName,
        },
      );
      if (response is Map<Object?, Object?>) {
        return NameAvailabilityResult.fromJson(response);
      }
      return const NameAvailabilityResult(
        available: false,
        reason: 'INVALID_RESPONSE',
        message: 'تعذر التحقق من توفر الاسم حالياً.',
        cleanName: '',
      );
    } on PostgrestException catch (error) {
      throw PlayerNameActionException(
        message: _translateServerError(error.message),
        code: _extractErrorCode(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw PlayerNameActionException(
        message: error.message,
        isOffline: true,
      );
    } on TimeoutException catch (error) {
      throw PlayerNameActionException(
        message: error.message ?? 'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw PlayerNameActionException(
        message: error.toString(),
        isOffline: true,
      );
    }
  }

  @override
  Future<PlayerNameUpdateResult> updatePlayerName({
    required String newName,
    required String idempotencyKey,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'update_player_name',
        params: <String, Object?>{
          'p_new_name': newName,
          'p_idempotency_key': idempotencyKey,
        },
      );
      if (response is! Map<Object?, Object?>) {
        throw const PlayerNameActionException(
          message: 'استجابة غير متوقعة من الخادم عند حفظ الاسم.',
          isOffline: false,
        );
      }
      if (response['success'] == false) {
        final String rawMsg =
            response['message']?.toString() ?? response['error']?.toString() ?? '';
        throw PlayerNameActionException(
          message: _translateServerError(rawMsg),
          code: _extractErrorCode(rawMsg),
          isOffline: false,
        );
      }

      final Object? rawProfile = response['profile'];
      if (rawProfile is! Map<Object?, Object?>) {
        throw const PlayerNameActionException(
          message: 'تعذر قراءة بيانات الملف المحدثة من الخادم.',
          isOffline: false,
        );
      }

      final PlayerProfile profile = PlayerProfile.fromJson(rawProfile);
      final String displayName =
          response['display_name']?.toString().trim().isNotEmpty == true
              ? response['display_name']!.toString().trim()
              : profile.displayName;
      final int bullionSpent = _readInt(response['bullion_spent']) ?? 0;
      final bool isFirstChoice = response['is_first_choice'] is bool
          ? response['is_first_choice']! as bool
          : bullionSpent == 0;
      final int changeCount =
          _readInt(response['name_change_count']) ?? profile.nameChangeCount;
      final DateTime serverNowUtc =
          DateTime.tryParse(response['server_now_utc']?.toString() ?? '')
                  ?.toUtc() ??
              DateTime.now().toUtc();

      return PlayerNameUpdateResult(
        displayName: displayName,
        bullionSpent: bullionSpent,
        isFirstChoice: isFirstChoice,
        nameChangeCount: changeCount,
        profile: profile,
        serverNowUtc: serverNowUtc,
      );
    } on PlayerNameActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw PlayerNameActionException(
        message: _translateServerError(error.message),
        code: _extractErrorCode(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw PlayerNameActionException(
        message: error.message,
        isOffline: true,
      );
    } on TimeoutException catch (error) {
      throw PlayerNameActionException(
        message: error.message ?? 'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw PlayerNameActionException(
        message: error.toString(),
        isOffline: true,
      );
    }
  }

  static int? _readInt(Object? raw) {
    if (raw is int) {
      return raw;
    }
    if (raw is num) {
      return raw.toInt();
    }
    if (raw is String) {
      return int.tryParse(raw.trim());
    }
    return null;
  }

  static String? _extractErrorCode(String raw) {
    final int colon = raw.indexOf(':');
    if (colon <= 0) {
      return null;
    }
    final String prefix = raw.substring(0, colon).trim().toUpperCase();
    return RegExp(r'^[A-Z_]+$').hasMatch(prefix) ? prefix : null;
  }

  static String _translateServerError(String raw) {
    final String upper = raw.toUpperCase();
    if (upper.contains('NAME_TAKEN') || upper.contains('23505')) {
      return 'هذا الاسم مستخدم بالفعل من لاعب آخر. اختر اسماً مختلفاً.';
    }
    if (upper.contains('INSUFFICIENT_BULLION')) {
      return 'رصيد السبائك الذهبية غير كافٍ (يتطلب تغيير الاسم 100 سبيكة).';
    }
    if (upper.contains('PROFANITY')) {
      return 'هذا الاسم يحتوي على ألفاظ غير لائقة.';
    }
    if (upper.contains('RESERVED_NAME')) {
      return 'هذا الاسم محجوز للنظام ولا يمكن استخدامه.';
    }
    if (upper.contains('SAME_NAME')) {
      return 'الاسم الجديد مطابق لاسمك الحالي بالفعل.';
    }
    if (upper.contains('INVALID_CHARS')) {
      return 'يسمح فقط بالحروف العربية والإنجليزية والأرقام والشرطة والمسافات.';
    }
    if (upper.contains('NAME_TOO_SHORT')) {
      return 'يجب أن لا يقل الاسم عن 3 أحرف.';
    }
    if (upper.contains('NAME_TOO_LONG')) {
      return 'يجب أن لا يتجاوز الاسم 20 حرفاً.';
    }
    final int colon = raw.indexOf(':');
    if (colon > 0 && colon + 1 < raw.length) {
      return raw.substring(colon + 1).trim();
    }
    return raw.isEmpty ? 'تعذر تحديث اسم اللاعب في الخادم.' : raw;
  }
}

final Provider<PlayerNameRepository?> playerNameRepositoryProvider =
    Provider<PlayerNameRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabasePlayerNameRepository(client);
  },
);
