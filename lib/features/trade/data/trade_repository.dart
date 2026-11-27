import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/trade/domain/trade_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TradeActionException implements Exception {
  const TradeActionException({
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

class TradeSnapshot {
  const TradeSnapshot({
    required this.profile,
    required this.economyGlobalConfig,
    required this.globalConfig,
    required this.sectorsConfig,
    required this.goodsConfig,
    required this.buyersConfig,
    required this.company,
    required this.sectors,
    required this.warehouse,
    required this.dailyUsage,
    required this.shipments,
  });

  final PlayerProfile profile;
  final EconomyGlobalConfig economyGlobalConfig;
  final TradeGlobalConfig globalConfig;
  final List<TradeSectorConfig> sectorsConfig;
  final List<TradeGoodConfig> goodsConfig;
  final List<TradeBuyerConfig> buyersConfig;
  final PlayerTradeCompany company;
  final Map<String, PlayerTradeSector> sectors;
  final Map<String, int> warehouse;
  final Map<String, TradeDailyGoodUsage> dailyUsage;
  final List<TradeShipment> shipments;
}

abstract class TradeRepository {
  Future<TradeSnapshot> fetchTradeSnapshot({
    required String userId,
    required DateTime serverNowUtc,
    PlayerProfile? fallbackProfile,
  });

  Future<TradeMutationResult> activateTradeHub({
    required String idempotencyKey,
  });

  Future<TradeMutationResult> syncTradeHub();

  Future<TradeMutationResult> upgradeSectorLine({
    required String sectorKey,
    required int lineIndex,
    required String idempotencyKey,
  });

  Future<TradeMutationResult> sellIndustrialUnits({
    required String sectorKey,
    required int quantity,
    required String idempotencyKey,
  });

  Future<TradeMutationResult> convertToContainers({
    required String sectorKey,
    required int containers,
    required String idempotencyKey,
  });

  Future<TradeMutationResult> expandWarehouse({
    required String idempotencyKey,
  });

  Future<TradeMutationResult> startImport({
    required String goodKey,
    required int containers,
    required String idempotencyKey,
  });

  Future<TradeMutationResult> startExport({
    required String goodKey,
    required String buyerKey,
    required int containers,
    required String idempotencyKey,
  });

  Future<TradeMutationResult> speedupShipment({
    required String shipmentId,
    required String idempotencyKey,
  });

  Future<TradeMutationResult> claimShipment({
    required String shipmentId,
    required String idempotencyKey,
  });

  Stream<void> watchTradeChanges(String userId);

  Future<void> disposeRealtime();
}

class SupabaseTradeRepository implements TradeRepository {
  SupabaseTradeRepository(this._client);

  final SupabaseClient _client;
  RealtimeChannel? _tradeChannel;
  StreamController<void>? _tradeController;

  @override
  Future<TradeSnapshot> fetchTradeSnapshot({
    required String userId,
    required DateTime serverNowUtc,
    PlayerProfile? fallbackProfile,
  }) async {
    try {
      final DateTime cairoDay = TradeCalculator.cairoDateForUtc(serverNowUtc);
      final String cairoDateStr =
          '${cairoDay.year.toString().padLeft(4, '0')}-${cairoDay.month.toString().padLeft(2, '0')}-${cairoDay.day.toString().padLeft(2, '0')}';

      final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
        _fetchProfile(userId, fallbackProfile: fallbackProfile),
        _fetchEconomyGlobalConfig(),
        _fetchTradeGlobalConfig(),
        _fetchSectorsConfig(),
        _fetchGoodsConfig(),
        _fetchBuyersConfig(),
        _fetchCompany(userId),
        _fetchPlayerSectors(userId),
        _fetchWarehouse(userId),
        _fetchDailyUsage(userId, cairoDateStr),
        _fetchShipments(userId),
      ]);

      return TradeSnapshot(
        profile: results[0]! as PlayerProfile,
        economyGlobalConfig: results[1]! as EconomyGlobalConfig,
        globalConfig: results[2]! as TradeGlobalConfig,
        sectorsConfig: results[3]! as List<TradeSectorConfig>,
        goodsConfig: results[4]! as List<TradeGoodConfig>,
        buyersConfig: results[5]! as List<TradeBuyerConfig>,
        company: results[6]! as PlayerTradeCompany,
        sectors: results[7]! as Map<String, PlayerTradeSector>,
        warehouse: results[8]! as Map<String, int>,
        dailyUsage: results[9]! as Map<String, TradeDailyGoodUsage>,
        shipments: results[10]! as List<TradeShipment>,
      );
    } on TradeActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw TradeActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw TradeActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw TradeActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<TradeMutationResult> activateTradeHub({
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'activate_trade_hub',
        params: <String, Object?>{'p_idempotency_key': idempotencyKey},
        fallbackError: 'تعذر تفعيل شركة الاستيراد والتصدير وسلاسل الإمداد.',
      );

  @override
  Future<TradeMutationResult> syncTradeHub() => _invokeRpc(
        rpcName: 'sync_trade_hub',
        params: const <String, Object?>{},
        fallbackError: 'تعذر مزامنة الإنتاج الصناعي والتجارة.',
      );

  @override
  Future<TradeMutationResult> upgradeSectorLine({
    required String sectorKey,
    required int lineIndex,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'upgrade_trade_sector_line',
        params: <String, Object?>{
          'p_sector_key': sectorKey,
          'p_line_index': lineIndex,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تطوير خط الإنتاج الصناعي.',
      );

  @override
  Future<TradeMutationResult> sellIndustrialUnits({
    required String sectorKey,
    required int quantity,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'sell_industrial_units',
        params: <String, Object?>{
          'p_sector_key': sectorKey,
          'p_quantity': quantity,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر بيع الوحدات من المصنع.',
      );

  @override
  Future<TradeMutationResult> convertToContainers({
    required String sectorKey,
    required int containers,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'convert_industrial_to_containers',
        params: <String, Object?>{
          'p_sector_key': sectorKey,
          'p_containers': containers,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تحويل الوحدات لحاويات تصدير.',
      );

  @override
  Future<TradeMutationResult> expandWarehouse({
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'expand_trade_warehouse',
        params: <String, Object?>{'p_idempotency_key': idempotencyKey},
        fallbackError: 'تعذر توسعة مستودع الحاويات.',
      );

  @override
  Future<TradeMutationResult> startImport({
    required String goodKey,
    required int containers,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'start_trade_import',
        params: <String, Object?>{
          'p_good_key': goodKey,
          'p_containers': containers,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر إطلاق شحنة الاستيراد.',
      );

  @override
  Future<TradeMutationResult> startExport({
    required String goodKey,
    required String buyerKey,
    required int containers,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'start_trade_export',
        params: <String, Object?>{
          'p_good_key': goodKey,
          'p_buyer_key': buyerKey,
          'p_containers': containers,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر إرسال شحنة التصدير.',
      );

  @override
  Future<TradeMutationResult> speedupShipment({
    required String shipmentId,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'speedup_trade_shipment',
        params: <String, Object?>{
          'p_shipment_id': shipmentId,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تسريع الشحنة بالسبائك.',
      );

  @override
  Future<TradeMutationResult> claimShipment({
    required String shipmentId,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'claim_trade_shipment',
        params: <String, Object?>{
          'p_shipment_id': shipmentId,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر استلام الشحنة المكتملة.',
      );

  Future<TradeMutationResult> _invokeRpc({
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
        return TradeMutationResult.fromJson(response);
      }
      throw TradeActionException(message: fallbackError, isOffline: false);
    } on TradeActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw TradeActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw TradeActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw TradeActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Stream<void> watchTradeChanges(String userId) {
    unawaited(disposeRealtime());

    final StreamController<void> controller = StreamController<void>.broadcast();
    _tradeController = controller;

    final RealtimeChannel channel = _client
        .channel('trade_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_trade_companies',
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
          table: 'player_trade_shipments',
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
    _tradeChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _tradeChannel;
    final StreamController<void>? controller = _tradeController;

    _tradeChannel = null;
    _tradeController = null;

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
      throw const TradeActionException(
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

  Future<TradeGlobalConfig> _fetchTradeGlobalConfig() async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('trade_global_config')
          .select()
          .eq('id', 1)
          .maybeSingle();
      if (row != null) {
        return TradeGlobalConfig.fromJson(row);
      }
    } on Object {
      // Defaults.
    }
    return TradeGlobalConfig.defaults;
  }

  Future<List<TradeSectorConfig>> _fetchSectorsConfig() async {
    try {
      final List<Object?> rows = await _client
          .from('trade_sector_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<TradeSectorConfig> items = <TradeSectorConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final TradeSectorConfig parsed = TradeSectorConfig.fromJson(row);
          if (parsed.sectorKey.isNotEmpty) {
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
    return TradeCatalog.defaultSectors;
  }

  Future<List<TradeGoodConfig>> _fetchGoodsConfig() async {
    try {
      final List<Object?> rows = await _client
          .from('trade_good_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<TradeGoodConfig> items = <TradeGoodConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final TradeGoodConfig parsed = TradeGoodConfig.fromJson(row);
          if (parsed.goodKey.isNotEmpty) {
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
    return TradeCatalog.defaultGoods;
  }

  Future<List<TradeBuyerConfig>> _fetchBuyersConfig() async {
    try {
      final List<Object?> rows = await _client
          .from('trade_buyer_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<TradeBuyerConfig> items = <TradeBuyerConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final TradeBuyerConfig parsed = TradeBuyerConfig.fromJson(row);
          if (parsed.buyerKey.isNotEmpty) {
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
    return TradeCatalog.defaultBuyers;
  }

  Future<PlayerTradeCompany> _fetchCompany(String userId) async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('player_trade_companies')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (row != null) {
        return PlayerTradeCompany.fromJson(row);
      }
    } on PostgrestException catch (error) {
      if (error.message.contains('does not exist') ||
          error.message.contains('player_trade_companies')) {
        throw _mapPostgrestError(error);
      }
    }
    return PlayerTradeCompany(userId: userId, licenseActive: false);
  }

  Future<Map<String, PlayerTradeSector>> _fetchPlayerSectors(
    String userId,
  ) async {
    try {
      final List<Object?> rows = await _client
          .from('player_trade_sectors')
          .select()
          .eq('user_id', userId);
      final Map<String, PlayerTradeSector> map = <String, PlayerTradeSector>{};
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final PlayerTradeSector s = PlayerTradeSector.fromJson(row);
          if (s.sectorKey.isNotEmpty) {
            map[s.sectorKey] = s;
          }
        }
      }
      return map;
    } on Object {
      return const <String, PlayerTradeSector>{};
    }
  }

  Future<Map<String, int>> _fetchWarehouse(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('player_trade_warehouse')
          .select()
          .eq('user_id', userId);
      final Map<String, int> map = <String, int>{};
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final String key =
              (row['good_key'] ?? '').toString().trim().toLowerCase();
          final Object? rawQty = row['containers'];
          final int qty = rawQty is num ? rawQty.toInt() : 0;
          if (key.isNotEmpty && qty > 0) {
            map[key] = qty;
          }
        }
      }
      return map;
    } on Object {
      return const <String, int>{};
    }
  }

  Future<Map<String, TradeDailyGoodUsage>> _fetchDailyUsage(
    String userId,
    String cairoDateStr,
  ) async {
    try {
      final List<Object?> rows = await _client
          .from('player_trade_daily_usage')
          .select()
          .eq('user_id', userId)
          .eq('usage_date', cairoDateStr);
      final Map<String, TradeDailyGoodUsage> map =
          <String, TradeDailyGoodUsage>{};
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final TradeDailyGoodUsage u = TradeDailyGoodUsage.fromJson(row);
          if (u.goodKey.isNotEmpty) {
            map[u.goodKey] = u;
          }
        }
      }
      return map;
    } on Object {
      return const <String, TradeDailyGoodUsage>{};
    }
  }

  Future<List<TradeShipment>> _fetchShipments(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('player_trade_shipments')
          .select()
          .eq('user_id', userId)
          .eq('claimed', false)
          .order('arrives_at', ascending: true);
      final List<TradeShipment> list = <TradeShipment>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final TradeShipment s = TradeShipment.fromJson(row);
          if (s.id.isNotEmpty) {
            list.add(s);
          }
        }
      }
      return list;
    } on Object {
      return const <TradeShipment>[];
    }
  }

  static TradeActionException _mapPostgrestError(PostgrestException error) {
    return TradeActionException(
      message: _translateError(error.message),
      code: error.code,
      isOffline: false,
    );
  }

  static String _translateError(String raw) {
    final String msg = raw.trim();
    if (msg.startsWith('BUILDING_NOT_OWNED')) {
      return 'يجب بناء شركة الاستيراد والتصدير أو أحد المصانع في المدينة أولاً.';
    }
    if (msg.startsWith('LICENSE_NOT_ACTIVE')) {
      return 'يجب تفعيل رخصة التجارة العالمية وسلاسل الإمداد أولاً.';
    }
    if (msg.startsWith('MAX_ACTIVE_IMPORTS')) {
      return 'الحد الأقصى هو شحنتا استيراد نشطتان بالتوازي فقط (2/2).';
    }
    if (msg.startsWith('MAX_ACTIVE_EXPORTS')) {
      return 'الحد الأقصى هو شحنتا تصدير نشطتان بالتوازي فقط (2/2).';
    }
    if (msg.startsWith('BUYER_BUSY')) {
      return 'لديك شحنة تصدير نشطة بالفعل مع هذا المشتري الدولي (حد 1 لكل مشتري).';
    }
    if (msg.startsWith('WAREHOUSE_FULL')) {
      return 'مستودع الحاويات ممتلئ! صدّر بعض الحاويات أو قم بتوسعة المستودع.';
    }
    if (msg.startsWith('DAILY_CAP_REACHED')) {
      return 'وصلت إلى السقف اليومي الإجمالي بتوقيت القاهرة (يساوي سعة المستودع الحالية).';
    }
    if (msg.startsWith('GOOD_QUOTA_REACHED')) {
      return 'اكتملت الحصة الاستيرادية اليومية لهذه السلعة؛ تتجدد الساعة 12:00 منتصف الليل بتوقيت القاهرة.';
    }
    if (msg.startsWith('INSUFFICIENT_UNITS')) {
      return 'رصيد الوحدات المنتجة في المصنع لا يكفي لإتمام العملية.';
    }
    if (msg.startsWith('INSUFFICIENT_CONTAINERS')) {
      return 'عدد الحاويات المتاحة من هذه السلعة في المستودع غير كافٍ.';
    }
    if (msg.startsWith('INSUFFICIENT_CASH')) {
      return 'رصيد الكاش الحالي غير كافٍ شاملة الرسوم الجمركية (5%).';
    }
    if (msg.startsWith('INSUFFICIENT_BULLION')) {
      return 'رصيد السبائك الذهبية غير كافٍ لتسريع الشحنة.';
    }
    if (msg.startsWith('SHIPMENT_NOT_READY')) {
      return 'الشحنة لا تزال في البحر/الجو ولم تصل للميناء بعد.';
    }
    if (msg.startsWith('MAX_LEVEL')) {
      return 'تم الوصول للحد الأقصى للتطوير في هذا القسم.';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist')) {
      return 'نظام سلاسل الإمداد والتجارة غير محدث في قاعدة البيانات — يرجى تطبيق ملف ترقية Step 5.7 في Supabase.';
    }
    return msg;
  }
}

final Provider<TradeRepository?> tradeRepositoryProvider =
    Provider<TradeRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseTradeRepository(client);
  },
);
