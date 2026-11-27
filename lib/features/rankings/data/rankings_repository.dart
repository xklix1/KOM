import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/rankings/domain/rankings_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RankingsActionException implements Exception {
  const RankingsActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class RankingsRepository {
  Future<RankingsSnapshot> fetchRankings({
    required RankingCategory category,
    int limit = 100,
  });
}

class SupabaseRankingsRepository implements RankingsRepository {
  SupabaseRankingsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<RankingsSnapshot> fetchRankings({
    required RankingCategory category,
    int limit = 100,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'get_server_rankings',
        params: <String, Object?>{
          'p_category': category.key,
          'p_limit': limit,
        },
      );
      if (response is Map<Object?, Object?>) {
        return RankingsSnapshot.fromJson(response);
      }
      throw const RankingsActionException(
        message: 'استجابة غير متوقعة من خادم التصنيفات.',
      );
    } on RankingsActionException {
      rethrow;
    } on PostgrestException catch (error) {
      final String msg = error.message.trim();
      if (msg.contains('PGRST202') ||
          msg.contains('Could not find the function') ||
          msg.contains('does not exist') ||
          msg.contains('schema cache')) {
        throw const RankingsActionException(
          message:
              'خدمة تصنيفات السيرفر غير مفعلة في قاعدة البيانات بعد — تأكد من تطبيق التحديث (Step 6.7) في Supabase ثم أعد المحاولة.',
        );
      }
      if (msg.contains('Unauthenticated')) {
        throw const RankingsActionException(
          message: 'انتهت جلسة الدخول — يرجى إعادة المحاولة لتجديد الاتصال.',
        );
      }
      throw RankingsActionException(message: msg);
    } on SocketException catch (error) {
      throw RankingsActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw RankingsActionException(
        message: error.message ?? 'انتهت مهلة الاتصال بخادم التصنيفات.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw RankingsActionException(message: error.toString(), isOffline: true);
    }
  }
}

final Provider<RankingsRepository?> rankingsRepositoryProvider =
    Provider<RankingsRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseRankingsRepository(client);
  },
);
