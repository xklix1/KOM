import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CombatActionException implements Exception {
  const CombatActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class CombatRepository {
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  });

  Future<void> trainUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  });

  Future<void> claimCompletedTraining();

  Future<void> startHealUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  });

  Future<void> claimCompletedHealing();

  Future<void> speedupUnitTraining({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  });

  Future<void> speedupUnitHealing({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  });

  Future<void> upgradeDefenseStructure({
    required DefenseStructureType structure,
    required String idempotencyKey,
  });

  Future<void> buildTraps({
    required TrapType trapType,
    required int quantity,
    required String idempotencyKey,
  });

  Future<void> vaultTransferCash({
    required bool isDeposit,
    required int amount,
    required String idempotencyKey,
  });

  Future<void> updateHideoutShelter({
    required UnitType unitType,
    required int tier,
    required int shelteredCount,
  });

  Future<void> activatePeaceShield({
    required int durationHours,
    required String idempotencyKey,
  });

  Future<void> dispatchMarch({
    required MarchType marchType,
    required int targetX,
    required int targetY,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
    List<String> heroKeys = const <String>[],
  });

  Future<void> launchRally({
    required int targetX,
    required int targetY,
    required int prepMinutes,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  });

  Future<void> joinRally({
    required String rallyId,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  });

  Future<void> recallMarch({
    required String marchId,
    required String idempotencyKey,
  });

  Future<void> resolveDueMarches();

  Future<void> markReportRead(String reportId);

  Future<bool> toggleReportFavorite(String reportId);

  Future<void> deleteReport(String reportId);

  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  });

  Future<void> shareReportToChat({
    required String reportId,
    required String channel,
    required String idempotencyKey,
  });

  Stream<void> watchCombatChanges(String userId);

  Future<void> disposeRealtime();
}

abstract interface class InstantTrainingCombatRepository {
  Future<void> trainUnitsInstant({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
    int? maxBullionCost,
  });
}

abstract interface class Phase1CombatRepository {
  Future<void> promoteUnits({
    required UnitType unitType,
    required int fromTier,
    required int toTier,
    required int quantity,
    required String idempotencyKey,
  });

  Future<void> activateCityBuff({
    required String buffKey,
    required String idempotencyKey,
  });
}

abstract interface class MarchSpeedupCombatRepository {
  Future<void> speedupMarch({
    required String marchId,
    required String itemKey,
    required bool buyWithBullion,
    required String idempotencyKey,
  });
}

class SupabaseCombatRepository
    implements
        CombatRepository,
        InstantTrainingCombatRepository,
        Phase1CombatRepository,
        MarchSpeedupCombatRepository {
  SupabaseCombatRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel? _combatChannel;
  StreamController<void>? _combatController;

  @override
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return _guard(() async {
      final Object? response =
          await _client.rpc<Object?>('get_combat_overview');
      if (response is Map<Object?, Object?>) {
        return CombatSnapshot.fromJson(
          response,
          fallbackProfile: fallbackProfile,
        );
      }
      throw const CombatActionException(
        message: 'استجابة غير متوقعة من خادم العمليات.',
      );
    });
  }

  @override
  Future<void> trainUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'train_units',
        params: <String, Object?>{
          'p_unit_type': unitType.key,
          'p_tier': tier,
          'p_quantity': quantity,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> trainUnitsInstant({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
    int? maxBullionCost,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'train_units_instant',
        params: <String, Object?>{
          'p_unit_type': unitType.key,
          'p_tier': tier,
          'p_quantity': quantity,
          'p_idempotency_key': idempotencyKey,
          'p_max_bullion_cost': ?maxBullionCost,
        },
      );
    });
  }

  @override
  Future<void> claimCompletedTraining() async {
    await _guard(() async {
      await _client.rpc<Object?>('claim_completed_training');
    });
  }

  @override
  Future<void> startHealUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'start_heal_wounded_units',
        params: <String, Object?>{
          'p_unit_type': unitType.key,
          'p_tier': tier,
          'p_quantity': quantity,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> claimCompletedHealing() async {
    await _guard(() async {
      await _client.rpc<Object?>('claim_completed_healing');
    });
  }

  @override
  Future<void> speedupUnitTraining({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'speedup_unit_training',
        params: <String, Object?>{
          'p_unit_type': unitType.key,
          'p_tier': tier,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> speedupUnitHealing({
    required UnitType unitType,
    required int tier,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'speedup_unit_healing',
        params: <String, Object?>{
          'p_unit_type': unitType.key,
          'p_tier': tier,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> upgradeDefenseStructure({
    required DefenseStructureType structure,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'upgrade_defense_structure',
        params: <String, Object?>{
          'p_structure_key': structure.key,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> buildTraps({
    required TrapType trapType,
    required int quantity,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'build_defense_traps',
        params: <String, Object?>{
          'p_trap_type': trapType.key,
          'p_quantity': quantity,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> vaultTransferCash({
    required bool isDeposit,
    required int amount,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'vault_transfer_cash',
        params: <String, Object?>{
          'p_direction': isDeposit ? 'deposit' : 'withdraw',
          'p_amount': amount,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> updateHideoutShelter({
    required UnitType unitType,
    required int tier,
    required int shelteredCount,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'update_hideout_shelter',
        params: <String, Object?>{
          'p_unit_type': unitType.key,
          'p_tier': tier,
          'p_sheltered_count': shelteredCount,
        },
      );
    });
  }

  @override
  Future<void> activatePeaceShield({
    required int durationHours,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'activate_peace_shield',
        params: <String, Object?>{
          'p_duration_hours': durationHours,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> activateCityBuff({
    required String buffKey,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'activate_city_buff',
        params: <String, Object?>{
          'p_buff_key': buffKey,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> promoteUnits({
    required UnitType unitType,
    required int fromTier,
    required int toTier,
    required int quantity,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'promote_units',
        params: <String, Object?>{
          'p_unit_type': unitType.key,
          'p_from_tier': fromTier,
          'p_to_tier': toTier,
          'p_quantity': quantity,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> dispatchMarch({
    required MarchType marchType,
    required int targetX,
    required int targetY,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
    List<String> heroKeys = const <String>[],
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'dispatch_world_march',
        params: <String, Object?>{
          'p_march_type': marchType.key,
          'p_target_x': targetX,
          'p_target_y': targetY,
          'p_units': units.map((UnitOrderEntry e) => e.toJson()).toList(),
          'p_idempotency_key': idempotencyKey,
          'p_hero_keys': heroKeys,
        },
      );
    });
  }

  @override
  Future<void> launchRally({
    required int targetX,
    required int targetY,
    required int prepMinutes,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'launch_world_rally',
        params: <String, Object?>{
          'p_target_x': targetX,
          'p_target_y': targetY,
          'p_prep_minutes': prepMinutes,
          'p_units': units.map((UnitOrderEntry e) => e.toJson()).toList(),
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> joinRally({
    required String rallyId,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'join_world_rally',
        params: <String, Object?>{
          'p_rally_id': rallyId,
          'p_units': units.map((UnitOrderEntry e) => e.toJson()).toList(),
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> recallMarch({
    required String marchId,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'recall_world_march',
        params: <String, Object?>{
          'p_march_id': marchId,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> speedupMarch({
    required String marchId,
    required String itemKey,
    required bool buyWithBullion,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'speedup_world_march',
        params: <String, Object?>{
          'p_march_id': marchId,
          'p_item_key': itemKey,
          'p_buy_with_bullion': buyWithBullion,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Future<void> resolveDueMarches() async {
    await _guard(() async {
      await _client.rpc<Object?>('resolve_due_marches');
    });
  }

  @override
  Future<void> markReportRead(String reportId) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'mark_battle_report_read',
        params: <String, Object?>{'p_report_id': reportId},
      );
    });
  }

  @override
  Future<bool> toggleReportFavorite(String reportId) async {
    return _guard(() async {
      final Object? response = await _client.rpc<Object?>(
        'toggle_battle_report_favorite',
        params: <String, Object?>{'p_report_id': reportId},
      );
      if (response is Map<Object?, Object?> &&
          response['is_favorite'] is bool) {
        return response['is_favorite']! as bool;
      }
      throw const CombatActionException(
        message: 'تعذر تحديث حالة المفضلة للتقرير.',
      );
    });
  }

  @override
  Future<void> deleteReport(String reportId) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'delete_battle_report',
        params: <String, Object?>{'p_report_id': reportId},
      );
    });
  }

  @override
  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async {
    return _guard(() async {
      final Object? response = await _client.rpc<Object?>(
        'delete_battle_reports_bulk',
        params: <String, Object?>{
          'p_filter': filter,
          'p_include_favorites': includeFavorites,
        },
      );
      if (response is Map<Object?, Object?>) {
        final Object? rawCount = response['deleted_count'];
        if (rawCount is int) return rawCount;
        if (rawCount is num) return rawCount.toInt();
        if (rawCount is String) return int.tryParse(rawCount.trim()) ?? 0;
      }
      return 0;
    });
  }

  @override
  Future<void> shareReportToChat({
    required String reportId,
    required String channel,
    required String idempotencyKey,
  }) async {
    await _guard(() async {
      await _client.rpc<Object?>(
        'share_battle_report_to_chat',
        params: <String, Object?>{
          'p_report_id': reportId,
          'p_channel': channel,
          'p_idempotency_key': idempotencyKey,
        },
      );
    });
  }

  @override
  Stream<void> watchCombatChanges(String userId) {
    unawaited(disposeRealtime());

    final StreamController<void> controller = StreamController<void>.broadcast();
    _combatController = controller;

    final RealtimeChannel channel = _client.channel('kom_combat_live_$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'world_marches',
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'world_rallies',
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'battle_reports',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .subscribe();

    _combatChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _combatChannel;
    final StreamController<void>? controller = _combatController;

    _combatChannel = null;
    _combatController = null;

    if (channel != null) {
      await _client.removeChannel(channel);
    }
    await controller?.close();
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on CombatActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw CombatActionException(
        message: _translateError(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw CombatActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw CombatActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw CombatActionException(message: error.toString(), isOffline: true);
    }
  }

  static String _translateError(String raw) {
    final String msg = raw.trim();
    if (msg.startsWith('INSUFFICIENT_CASH')) {
      return 'رصيد الكاش الحالي لا يكفي لإتمام العملية.';
    }
    if (msg.startsWith('INSUFFICIENT_RESOURCES')) {
      return 'الموارد المتاحة (غذاء / حديد / بترول) غير كافية لإتمام العملية.';
    }
    if (msg.startsWith('TARGET_SHIELDED')) {
      return 'المقر المستهدف محمي بدرع حماية نشط حالياً.';
    }
    if (msg.startsWith('TRAP_CAPACITY_EXCEEDED')) {
      return 'بلغت السعة القصوى للفخاخ حسب مستوى السور الأمني.';
    }
    if (msg.startsWith('VAULT_CAPACITY_EXCEEDED')) {
      return 'المبلغ يتجاوز السعة التخزينية للخزنة.';
    }
    if (msg.startsWith('HIDEOUT_CAPACITY_EXCEEDED')) {
      return 'بلغت السعة الاستيعابية للمخبأ.';
    }
    if (msg.startsWith('INSUFFICIENT_UNITS')) {
      return 'لا توجد وحدات جاهزة كافية لتنفيذ التحرك.';
    }
    if (msg.startsWith('HQ_TOO_LOW:')) {
      return 'يتطلب هذا المستوى ترقية الشركة الأم أولاً.';
    }
    if (msg.startsWith('BARRACKS_TOO_LOW:')) {
      return 'يتطلب هذا المستوى ترقية مبنى التجنيد المختص لهذه الفئة أولاً.';
    }
    if (msg.startsWith('INVALID_PROMOTION_TIER')) {
      return 'يجب أن يكون المستوى المستهدف أعلى من المستوى الحالي.';
    }
    if (msg.startsWith('TRAINING_QUEUE_BUSY')) {
      return 'يوجد تدريب نشط بالفعل لهذا المستوى — أنهِ التدريب أولاً.';
    }
    if (msg.startsWith('INVALID_BUFF_KEY')) {
      return 'معزّز المدينة المحدد غير صالح.';
    }
    if (msg.startsWith('INSUFFICIENT_BULLION')) {
      return 'رصيد السبائك الذهبية غير كافٍ لإتمام الإنهاء الفوري.';
    }
    if (msg.startsWith('NO_ACTIVE_TRAINING')) {
      return 'لا يوجد تدريب نشط لهذه الفئة حالياً.';
    }
    if (msg.startsWith('NO_ACTIVE_HEALING')) {
      return 'لا يوجد علاج نشط لهذه الفئة حالياً.';
    }
    if (msg.startsWith('REPORT_NOT_FOUND')) {
      return 'التقرير المطلوب غير موجود أو تم حذفه.';
    }
    if (msg.startsWith('MAX_MARCHES_REACHED')) {
      return 'بلغت الحد الأقصى للمسيرات النشطة في نفس الوقت — طوّر أبحاث قيادة المسيرة أو مستوى VIP.';
    }
    if (msg.startsWith('REBEL_LEVEL_LOCKED')) {
      return 'يجب هزيمة مستوى المتمردين السابق أولاً قبل فتح هذا المعسكر.';
    }
    if (msg.startsWith('INSUFFICIENT_STAMINA')) {
      return 'طاقة القائد غير كافية (يتطلب الهجوم 10 طاقة).';
    }
    if (msg.startsWith('MARCH_NOT_RECALLABLE')) {
      return 'هذه المسيرة عادت بالفعل أو لا يمكن سحبها حالياً.';
    }
    if (msg.startsWith('NODE_OCCUPIED')) {
      return 'نقطة الموارد مشغولة بقائد آخر حالياً.';
    }
    if (msg.startsWith('HERO_LOCKED')) {
      return 'أحد الأبطال المختارين غير مفتوح بعد.';
    }
    if (msg.startsWith('HERO_BUSY_ON_MARCH')) {
      return 'أحد الأبطال المختارين يقود مسيرة أخرى حالياً.';
    }
    if (msg.startsWith('MAX_MARCH_HEROES_EXCEEDED')) {
      return 'تجاوزت الحد المسموح به للأبطال في المسيرة الواحدة.';
    }
    if (msg.startsWith('NOT_IN_ALLIANCE')) {
      return 'يجب الانضمام إلى تحالف قبل مشاركة التقرير في دردشة التحالف.';
    }
    if (msg.startsWith('MUTED')) {
      return 'الحساب مقيد من النشر في الدردشة حالياً.';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist') ||
        msg.contains('schema cache')) {
      return 'خدمة العمليات والقوات غير مفعّلة في قاعدة البيانات بعد — تأكد من تطبيق ملفات الترقية (Step 4.2 و Step 4.6) في Supabase ثم أعد المحاولة.';
    }
    if (msg.contains('Unauthenticated')) {
      return 'انتهت جلسة الدخول — يرجى إعادة المحاولة لتجديد الاتصال.';
    }
    return msg;
  }
}

final Provider<CombatRepository?> combatRepositoryProvider =
    Provider<CombatRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseCombatRepository(client);
  },
);
