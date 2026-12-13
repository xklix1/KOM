import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HeroActionException implements Exception {
  const HeroActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class HeroRepository {
  Future<HeroesSnapshot> loadHeroes();
  Future<HeroesSnapshot> recruitOrStarUp({
    required String heroKey,
    required String idempotencyKey,
  });
  Future<HeroesSnapshot> grantHeroXp({
    required String heroKey,
    required String bookItemKey,
    required int quantity,
    required String idempotencyKey,
  });
  Future<HeroesSnapshot> assignGarrison({
    required List<String> heroKeys,
  });
}

abstract class Phase2HeroRepository {
  Future<HeroesSnapshot> summonHeroBox({
    required String mode,
    required String idempotencyKey,
  });
  Future<HeroesSnapshot> upgradeHeroSkill({
    required String heroKey,
    required String skillKey,
    required String idempotencyKey,
  });
}

class SupabaseHeroRepository implements HeroRepository, Phase2HeroRepository {
  const SupabaseHeroRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<HeroesSnapshot> loadHeroes() async {
    return _guard(() async {
      final Object? raw = await _client.rpc<Object?>('get_player_heroes');
      return _parseSnapshot(raw);
    });
  }

  @override
  Future<HeroesSnapshot> recruitOrStarUp({
    required String heroKey,
    required String idempotencyKey,
  }) async {
    return _guard(() async {
      final Object? raw = await _client.rpc<Object?>(
        'recruit_or_star_up_hero',
        params: <String, Object?>{
          'p_hero_key': heroKey,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return _parseSnapshot(raw);
    });
  }

  @override
  Future<HeroesSnapshot> grantHeroXp({
    required String heroKey,
    required String bookItemKey,
    required int quantity,
    required String idempotencyKey,
  }) async {
    return _guard(() async {
      final Object? raw = await _client.rpc<Object?>(
        'grant_hero_xp',
        params: <String, Object?>{
          'p_hero_key': heroKey,
          'p_book_item_key': bookItemKey,
          'p_quantity': quantity,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return _parseSnapshot(raw);
    });
  }

  @override
  Future<HeroesSnapshot> assignGarrison({
    required List<String> heroKeys,
  }) async {
    return _guard(() async {
      final Object? raw = await _client.rpc<Object?>(
        'assign_garrison_heroes',
        params: <String, Object?>{
          'p_hero_keys': heroKeys,
        },
      );
      return _parseSnapshot(raw);
    });
  }

  @override
  Future<HeroesSnapshot> summonHeroBox({
    required String mode,
    required String idempotencyKey,
  }) async {
    return _guard(() async {
      final Object? raw = await _client.rpc<Object?>(
        'summon_hero_box',
        params: <String, Object?>{
          'p_mode': mode,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return _parseSnapshot(raw);
    });
  }

  @override
  Future<HeroesSnapshot> upgradeHeroSkill({
    required String heroKey,
    required String skillKey,
    required String idempotencyKey,
  }) async {
    return _guard(() async {
      final Object? raw = await _client.rpc<Object?>(
        'upgrade_hero_skill',
        params: <String, Object?>{
          'p_hero_key': heroKey,
          'p_skill_key': skillKey,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return _parseSnapshot(raw);
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on HeroActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw HeroActionException(message: _translateError(error.message));
    } on SocketException {
      throw const HeroActionException(
        message: 'لا يوجد اتصال بالخادم لتحميل بيانات الأبطال.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const HeroActionException(
        message: 'انتهت مهلة الاتصال بخادم الأبطال.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw HeroActionException(message: error.toString(), isOffline: true);
    }
  }

  HeroesSnapshot _parseSnapshot(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      throw const HeroActionException(
        message: 'استجابة غير صالحة من خادم قاعة الأبطال.',
      );
    }
    return HeroesSnapshot.fromJson(raw);
  }

  String _translateError(String raw) {
    if (raw.contains('INSUFFICIENT_SHARDS')) {
      return 'عدد شظايا البطل غير كافٍ لتنفيذ هذه الترقية.';
    }
    if (raw.contains('INSUFFICIENT_XP_BOOKS')) {
      return 'لا توجد كتب خبرة كافية في الحقيبة حالياً.';
    }
    if (raw.contains('HERO_LOCKED')) {
      return 'يجب فتح وتجنيد البطل أولاً قبل تنفيذ هذا الإجراء.';
    }
    if (raw.contains('MAX_STARS_REACHED')) {
      return 'وصل البطل إلى الحد الأقصى من النجوم (5 نجوم).';
    }
    if (raw.contains('MAX_LEVEL_REACHED')) {
      return 'وصل البطل إلى المستوى الأقصى (60).';
    }
    if (raw.contains('MAX_GARRISON_HEROES')) {
      return 'الحد الأقصى لحامية المدينة هو بطلان اثنان فقط.';
    }
    if (raw.contains('FREE_SUMMON_COOLDOWN')) {
      return 'الاستدعاء المجاني اليومي قيد التهدئة حالياً.';
    }
    if (raw.contains('INSUFFICIENT_TICKETS')) {
      return 'لا تملك مفاتيح تجنيد أبطال كافية حالياً.';
    }
    if (raw.contains('INSUFFICIENT_BULLION')) {
      return 'رصيد السبائك غير كافٍ (1,000 سبيكة للسحب الفردي أو 9,000 سبيكة لـ 10 سحبات).';
    }
    return raw;
  }
}

final Provider<HeroRepository?> heroRepositoryProvider =
    Provider<HeroRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseHeroRepository(client);
  },
);
