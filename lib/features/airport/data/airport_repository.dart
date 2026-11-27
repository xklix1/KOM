import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/airport/domain/airport_models.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AirportActionException implements Exception {
  const AirportActionException({
    required this.message,
    this.code,
    this.isOffline = false,
  });

  final String message;
  final String? code;
  final bool isOffline;

  @override
  String toString() => message;
}

class AirportSnapshot {
  const AirportSnapshot({
    required this.profile,
    required this.economyGlobalConfig,
    required this.globalConfig,
    required this.aircraftModels,
    required this.destinations,
    required this.managers,
    required this.airport,
    required this.fleet,
  });

  final PlayerProfile profile;
  final EconomyGlobalConfig economyGlobalConfig;
  final AirportGlobalConfig globalConfig;
  final List<AircraftModelConfig> aircraftModels;
  final List<AirportDestinationConfig> destinations;
  final List<AirportManagerConfig> managers;
  final PlayerAirportState airport;
  final List<PlayerAircraft> fleet;
}

abstract class AirportRepository {
  Future<AirportSnapshot> fetchAirportSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  });

  Future<AirportMutationResult> activateAirport({
    required String airportName,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> renameAirport({
    required String airportName,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> syncAirportHub();

  Future<AirportMutationResult> upgradeFacility({
    required String facility,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> buyAircraft({
    required String modelKey,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> sellAircraft({
    required String aircraftId,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> dispatchFlight({
    required String aircraftId,
    required String destinationKey,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> speedupFlight({
    required String aircraftId,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> claimFlight({
    required String aircraftId,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> collectPassive({
    required String stream,
    required String idempotencyKey,
  });

  Future<AirportMutationResult> hireManager({
    required String managerKey,
    required String idempotencyKey,
  });

  Stream<void> watchAirportChanges(String userId);

  Future<void> disposeRealtime();
}

class SupabaseAirportRepository implements AirportRepository {
  SupabaseAirportRepository(this._client);

  final SupabaseClient _client;
  RealtimeChannel? _channel;
  StreamController<void>? _controller;

  @override
  Future<AirportSnapshot> fetchAirportSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    try {
      final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
        _fetchProfile(userId, fallbackProfile: fallbackProfile),
        _fetchEconomyGlobalConfig(),
        _fetchAirportGlobalConfig(),
        _fetchAircraftModels(),
        _fetchDestinations(),
        _fetchManagers(),
        _fetchPlayerAirport(userId),
        _fetchFleet(userId),
      ]);

      return AirportSnapshot(
        profile: results[0]! as PlayerProfile,
        economyGlobalConfig: results[1]! as EconomyGlobalConfig,
        globalConfig: results[2]! as AirportGlobalConfig,
        aircraftModels: results[3]! as List<AircraftModelConfig>,
        destinations: results[4]! as List<AirportDestinationConfig>,
        managers: results[5]! as List<AirportManagerConfig>,
        airport: results[6]! as PlayerAirportState,
        fleet: results[7]! as List<PlayerAircraft>,
      );
    } on AirportActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw AirportActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AirportActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AirportActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<AirportMutationResult> activateAirport({
    required String airportName,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'activate_airport_hub',
        params: <String, Object?>{
          'p_airport_name': airportName,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تفعيل مطار الطيران الدولي.',
      );

  @override
  Future<AirportMutationResult> renameAirport({
    required String airportName,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'rename_airport_hub',
        params: <String, Object?>{
          'p_airport_name': airportName,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تعديل اسم المطار.',
      );

  @override
  Future<AirportMutationResult> syncAirportHub() => _invokeRpc(
        rpcName: 'sync_airport_hub',
        params: const <String, Object?>{},
        fallbackError: 'تعذر مزامنة حركة الطيران.',
      );

  @override
  Future<AirportMutationResult> upgradeFacility({
    required String facility,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'upgrade_airport_facility',
        params: <String, Object?>{
          'p_facility': facility,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تطوير مرفق المطار.',
      );

  @override
  Future<AirportMutationResult> buyAircraft({
    required String modelKey,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'buy_aircraft',
        params: <String, Object?>{
          'p_model_key': modelKey,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر شراء الطائرة الجديدة.',
      );

  @override
  Future<AirportMutationResult> sellAircraft({
    required String aircraftId,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'sell_aircraft',
        params: <String, Object?>{
          'p_aircraft_id': aircraftId,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر بيع الطائرة.',
      );

  @override
  Future<AirportMutationResult> dispatchFlight({
    required String aircraftId,
    required String destinationKey,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'dispatch_airport_flight',
        params: <String, Object?>{
          'p_aircraft_id': aircraftId,
          'p_destination_key': destinationKey,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر إقلاع الرحلة الدولية.',
      );

  @override
  Future<AirportMutationResult> speedupFlight({
    required String aircraftId,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'speedup_airport_flight',
        params: <String, Object?>{
          'p_aircraft_id': aircraftId,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تسريع الرحلة بالسبائك.',
      );

  @override
  Future<AirportMutationResult> claimFlight({
    required String aircraftId,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'claim_airport_flight',
        params: <String, Object?>{
          'p_aircraft_id': aircraftId,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر استلام عوائد الرحلة.',
      );

  @override
  Future<AirportMutationResult> collectPassive({
    required String stream,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'collect_airport_passive',
        params: <String, Object?>{
          'p_stream': stream,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تحصيل أرباح الترانزيت والسوق الحرة.',
      );

  @override
  Future<AirportMutationResult> hireManager({
    required String managerKey,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'hire_airport_manager',
        params: <String, Object?>{
          'p_manager_key': managerKey,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تعيين مدير المطار.',
      );

  Future<AirportMutationResult> _invokeRpc({
    required String rpcName,
    required Map<String, Object?> params,
    required String fallbackError,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        rpcName,
        params: params,
      );
      if (response is Map<Object?, Object?>) {
        return AirportMutationResult.fromJson(response);
      }
      throw AirportActionException(message: fallbackError, isOffline: false);
    } on AirportActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw AirportActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AirportActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AirportActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Stream<void> watchAirportChanges(String userId) {
    unawaited(disposeRealtime());
    final StreamController<void> controller = StreamController<void>.broadcast();
    _controller = controller;

    final RealtimeChannel channel = _client
        .channel('airport_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_airports',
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
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_aircraft',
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
        );

    channel.subscribe();
    _channel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _channel;
    final StreamController<void>? controller = _controller;
    _channel = null;
    _controller = null;
    if (channel != null) {
      await _client.removeChannel(channel);
    }
    await controller?.close();
  }

  Future<PlayerProfile> _fetchProfile(
    String userId, {
    PlayerProfile? fallbackProfile,
  }) async {
    Map<Object?, Object?>? row;
    try {
      row = await _client
          .from('player_profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
    } on PostgrestException {
      row = await _client
          .from('player_profiles')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
    }
    if (row == null) {
      if (fallbackProfile != null) {
        return fallbackProfile;
      }
      throw const AirportActionException(
        message: 'تعذر العثور على ملف اللاعب.',
        isOffline: false,
      );
    }
    return PlayerProfile.fromJson(row);
  }

  Future<EconomyGlobalConfig> _fetchEconomyGlobalConfig() async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('economy_global_config')
          .select()
          .eq('id', 1)
          .maybeSingle();
      if (row != null) {
        return EconomyGlobalConfig.fromJson(row);
      }
    } on Object {
      // Defaults.
    }
    return EconomyGlobalConfig.defaults;
  }

  Future<AirportGlobalConfig> _fetchAirportGlobalConfig() async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('airport_global_config')
          .select()
          .eq('id', 1)
          .maybeSingle();
      if (row != null) {
        return AirportGlobalConfig.fromJson(row);
      }
    } on Object {
      // Defaults.
    }
    return AirportGlobalConfig.defaults;
  }

  Future<List<AircraftModelConfig>> _fetchAircraftModels() async {
    try {
      final List<Object?> rows = await _client
          .from('airport_aircraft_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<AircraftModelConfig> items = <AircraftModelConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final AircraftModelConfig parsed = AircraftModelConfig.fromJson(row);
          if (parsed.modelKey.isNotEmpty) {
            items.add(parsed);
          }
        }
      }
      if (items.isNotEmpty) {
        return items;
      }
    } on Object {
      // Defaults.
    }
    return AirportCatalog.defaultAircraft;
  }

  Future<List<AirportDestinationConfig>> _fetchDestinations() async {
    try {
      final List<Object?> rows = await _client
          .from('airport_destination_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<AirportDestinationConfig> items =
          <AirportDestinationConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final AirportDestinationConfig parsed =
              AirportDestinationConfig.fromJson(row);
          if (parsed.destKey.isNotEmpty) {
            items.add(parsed);
          }
        }
      }
      if (items.isNotEmpty) {
        return items;
      }
    } on Object {
      // Defaults.
    }
    return AirportCatalog.defaultDestinations;
  }

  Future<List<AirportManagerConfig>> _fetchManagers() async {
    try {
      final List<Object?> rows = await _client
          .from('airport_manager_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<AirportManagerConfig> items = <AirportManagerConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final AirportManagerConfig parsed =
              AirportManagerConfig.fromJson(row);
          if (parsed.managerKey.isNotEmpty) {
            items.add(parsed);
          }
        }
      }
      if (items.isNotEmpty) {
        return items;
      }
    } on Object {
      // Defaults.
    }
    return AirportCatalog.defaultManagers;
  }

  Future<PlayerAirportState> _fetchPlayerAirport(String userId) async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('player_airports')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (row != null) {
        return PlayerAirportState.fromJson(row);
      }
    } on PostgrestException catch (error) {
      if (error.message.contains('does not exist') ||
          error.message.contains('player_airports')) {
        throw _mapPostgrestError(error);
      }
    }
    return PlayerAirportState(userId: userId, licenseActive: false);
  }

  Future<List<PlayerAircraft>> _fetchFleet(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('player_aircraft')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: true);
      final List<PlayerAircraft> list = <PlayerAircraft>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final PlayerAircraft parsed = PlayerAircraft.fromJson(row);
          if (parsed.id.isNotEmpty) {
            list.add(parsed);
          }
        }
      }
      return list;
    } on Object {
      return const <PlayerAircraft>[];
    }
  }

  static AirportActionException _mapPostgrestError(PostgrestException error) {
    return AirportActionException(
      message: _translateError(error.message),
      code: error.code,
      isOffline: false,
    );
  }

  static String _translateError(String raw) {
    final String msg = raw.trim();
    if (msg.startsWith('BUILDING_NOT_OWNED')) {
      return 'يجب بناء المطار الدولي على خريطة المدينة أولاً.';
    }
    if (msg.startsWith('LICENSE_NOT_ACTIVE')) {
      return 'يجب تفعيل رخصة المطار الدولي أولاً.';
    }
    if (msg.startsWith('MAX_FLEET_SIZE')) {
      return 'اكتمل الحد الأقصى لأسطول الطائرات (12 طائرة).';
    }
    if (msg.startsWith('RUNWAY_TIER_REQUIRED')) {
      return 'يجب تطوير مدرج الطائرات لفتح هذه الفئة من الطائرات.';
    }
    if (msg.startsWith('MAX_CONCURRENT_FLIGHTS')) {
      return 'الحد الأقصى للرحلات المتزامنة هو 5 طائرات في الجو.';
    }
    if (msg.startsWith('AIRCRAFT_TIER_TOO_LOW')) {
      return 'فئة هذه الطائرة لا تسمح بالوصول إلى هذه العاصمة العالمية.';
    }
    if (msg.startsWith('AIRCRAFT_NOT_IDLE')) {
      return 'الطائرة في رحلة حالياً؛ انتظر هبوطها أولاً.';
    }
    if (msg.startsWith('FLIGHT_NOT_READY')) {
      return 'الرحلة لا تزال في الجو ولم تهبط بعد.';
    }
    if (msg.startsWith('NOTHING_TO_COLLECT')) {
      return 'لا توجد عوائد ترانزيت أو سوق حرة متراكمة للتحصيل بعد.';
    }
    if (msg.startsWith('INSUFFICIENT_CASH')) {
      return 'رصيد الكاش غير كافٍ لإتمام هذه العملية.';
    }
    if (msg.startsWith('INSUFFICIENT_BULLION')) {
      return 'رصيد السبائك الذهبية غير كافٍ.';
    }
    if (msg.startsWith('MAX_LEVEL')) {
      return 'وصل هذا المرفق إلى الحد الأقصى (المستوى 4).';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist')) {
      return 'نظام المطار الدولي غير محدث في قاعدة البيانات — يرجى تطبيق ملف ترقية Step 5.8 في Supabase.';
    }
    return msg;
  }
}

final Provider<AirportRepository?> airportRepositoryProvider =
    Provider<AirportRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseAirportRepository(client);
  },
);
