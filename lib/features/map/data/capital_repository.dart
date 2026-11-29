import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/map/domain/capital_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CapitalActionException implements Exception {
  const CapitalActionException(this.message, {this.isOffline = false});

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class CapitalRepository {
  Future<CapitalSnapshot> fetchCapitalState();
  Future<CapitalSnapshot> triggerCapitalWar({int durationMinutes = 30});
  Future<CapitalSnapshot> occupyCapitalCheckpoint();
  Future<CapitalSnapshot> finalizeCapitalWar();
  Future<CapitalSnapshot> activateServerDecree(ServerDecree decree);
  Future<CapitalSnapshot> appointRoyalTitle({
    required String titleKey,
    required String targetUserId,
  });
}

class SupabaseCapitalRepository implements CapitalRepository {
  const SupabaseCapitalRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<CapitalSnapshot> fetchCapitalState() => _rpc('get_capital_state');

  @override
  Future<CapitalSnapshot> triggerCapitalWar({int durationMinutes = 30}) => _rpc(
        'trigger_capital_war',
        params: <String, Object?>{'p_duration_minutes': durationMinutes},
      );

  @override
  Future<CapitalSnapshot> occupyCapitalCheckpoint() =>
      _rpc('occupy_capital_checkpoint');

  @override
  Future<CapitalSnapshot> finalizeCapitalWar() => _rpc('finalize_capital_war');

  @override
  Future<CapitalSnapshot> activateServerDecree(ServerDecree decree) => _rpc(
        'activate_server_decree',
        params: <String, Object?>{'p_decree_key': decree.key},
      );

  @override
  Future<CapitalSnapshot> appointRoyalTitle({
    required String titleKey,
    required String targetUserId,
  }) =>
      _rpc(
        'appoint_royal_title',
        params: <String, Object?>{
          'p_title_key': titleKey,
          'p_target_user_id': targetUserId,
        },
      );

  Future<CapitalSnapshot> _rpc(
    String fn, {
    Map<String, Object?>? params,
  }) async {
    try {
      final Object? raw = await _client.rpc<Object?>(fn, params: params);
      if (raw is! Map<Object?, Object?>) {
        throw const CapitalActionException('استجابة غير صالحة من ديوان العاصمة.');
      }
      return CapitalSnapshot.fromJson(raw);
    } on CapitalActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw CapitalActionException(_translate(error.message));
    } on SocketException {
      throw const CapitalActionException(
        'لا يوجد اتصال بالخادم.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const CapitalActionException(
        'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw CapitalActionException(error.toString());
    }
  }

  String _translate(String msg) {
    if (msg.contains('KING_ONLY')) {
      return 'هذا الإجراء متاح لملك السيرفر فقط.';
    }
    if (msg.contains('CAPITAL_WAR_NOT_ACTIVE')) {
      return 'حرب العاصمة غير نشطة حالياً.';
    }
    if (msg.contains('NO_ALLIANCE')) {
      return 'يجب الانضمام إلى تحالف للمنافسة على العاصمة.';
    }
    return msg;
  }
}

final Provider<CapitalRepository?> capitalRepositoryProvider =
    Provider<CapitalRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseCapitalRepository(client);
  },
);
