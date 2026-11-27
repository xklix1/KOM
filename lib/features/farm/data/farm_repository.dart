import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/farm/domain/farm_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FarmActionException implements Exception {
  const FarmActionException({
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

class FarmSnapshot {
  const FarmSnapshot({
    required this.profile,
    required this.farmBuildingLevel,
    required this.economyGlobalConfig,
    required this.globalConfig,
    required this.crops,
    required this.recipes,
    required this.clients,
    required this.farm,
    required this.plots,
    required this.inventory,
    required this.contracts,
  });

  final PlayerProfile profile;
  final int farmBuildingLevel;
  final EconomyGlobalConfig economyGlobalConfig;
  final FarmGlobalConfig globalConfig;
  final List<FarmCropConfig> crops;
  final List<FarmRecipeConfig> recipes;
  final List<FarmClientConfig> clients;
  final PlayerFarmState farm;
  final List<FarmPlot> plots;
  final Map<String, int> inventory;
  final List<FarmContract> contracts;
}

abstract class FarmRepository {
  Future<FarmSnapshot> fetchFarmSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  });

  Future<FarmMutationResult> activateLicense({
    required String idempotencyKey,
  });

  Future<FarmMutationResult> syncFarmState();

  Future<FarmMutationResult> plantPlot({
    required int plotIndex,
    required String cropKey,
    required String idempotencyKey,
  });

  Future<FarmMutationResult> plantAllPlots({
    required String cropKey,
    required String idempotencyKey,
  });

  Future<FarmMutationResult> applyCompost({
    required String idempotencyKey,
  });

  Future<FarmMutationResult> harvestPlot({
    required int plotIndex,
    required String idempotencyKey,
  });

  Future<FarmMutationResult> harvestAllPlots({
    required String idempotencyKey,
  });

  Future<FarmMutationResult> speedupPlot({
    required int plotIndex,
    required String idempotencyKey,
  });

  Future<FarmMutationResult> upgradeTrack({
    required String track,
    required String idempotencyKey,
  });

  Future<FarmMutationResult> hireWorker({
    required String idempotencyKey,
  });

  Future<FarmMutationResult> buyLivestock({
    required String animalType,
    required String idempotencyKey,
  });

  Future<FarmMutationResult> processRecipe({
    required String recipeKey,
    required int batches,
    required String idempotencyKey,
  });

  Future<FarmMutationResult> deliverContract({
    required String contractId,
    required String idempotencyKey,
  });

  Future<FarmMutationResult> liquidateItem({
    required String itemKey,
    required int quantity,
    required String idempotencyKey,
  });

  Stream<void> watchFarmChanges(String userId);

  Future<void> disposeRealtime();
}

class SupabaseFarmRepository implements FarmRepository {
  SupabaseFarmRepository(this._client);

  final SupabaseClient _client;
  RealtimeChannel? _farmChannel;
  StreamController<void>? _farmController;

  @override
  Future<FarmSnapshot> fetchFarmSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    try {
      final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
        _fetchProfile(userId, fallbackProfile: fallbackProfile),
        _fetchFarmBuildingLevel(userId),
        _fetchEconomyGlobalConfig(),
        _fetchFarmGlobalConfig(),
        _fetchCrops(),
        _fetchRecipes(),
        _fetchClients(),
        _fetchPlayerFarm(userId),
        _fetchPlots(userId),
        _fetchInventory(userId),
        _fetchContracts(userId),
      ]);

      return FarmSnapshot(
        profile: results[0]! as PlayerProfile,
        farmBuildingLevel: results[1]! as int,
        economyGlobalConfig: results[2]! as EconomyGlobalConfig,
        globalConfig: results[3]! as FarmGlobalConfig,
        crops: results[4]! as List<FarmCropConfig>,
        recipes: results[5]! as List<FarmRecipeConfig>,
        clients: results[6]! as List<FarmClientConfig>,
        farm: results[7]! as PlayerFarmState,
        plots: results[8]! as List<FarmPlot>,
        inventory: results[9]! as Map<String, int>,
        contracts: results[10]! as List<FarmContract>,
      );
    } on FarmActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw FarmActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw FarmActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw FarmActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<FarmMutationResult> activateLicense({
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'activate_farm_license',
        params: <String, Object?>{'p_idempotency_key': idempotencyKey},
        fallbackError: 'تعذر تفعيل رخصة استصلاح المزرعة.',
      );

  @override
  Future<FarmMutationResult> syncFarmState() => _invokeRpc(
        rpcName: 'sync_farm_state',
        params: const <String, Object?>{},
        fallbackError: 'تعذر مزامنة إنتاج المزرعة.',
      );

  @override
  Future<FarmMutationResult> plantPlot({
    required int plotIndex,
    required String cropKey,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'plant_farm_plot',
        params: <String, Object?>{
          'p_plot_index': plotIndex,
          'p_crop_key': cropKey,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر زراعة الحوض.',
      );

  @override
  Future<FarmMutationResult> plantAllPlots({
    required String cropKey,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'plant_all_farm_plots',
        params: <String, Object?>{
          'p_crop_key': cropKey,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر زراعة كل الأحواض.',
      );

  @override
  Future<FarmMutationResult> applyCompost({
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'apply_farm_compost',
        params: <String, Object?>{'p_idempotency_key': idempotencyKey},
        fallbackError: 'تعذر استخدام السماد العضوي.',
      );

  @override
  Future<FarmMutationResult> harvestPlot({
    required int plotIndex,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'harvest_farm_plot',
        params: <String, Object?>{
          'p_plot_index': plotIndex,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر حصاد الحوض.',
      );

  @override
  Future<FarmMutationResult> harvestAllPlots({
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'harvest_all_farm_plots',
        params: <String, Object?>{'p_idempotency_key': idempotencyKey},
        fallbackError: 'تعذر حصاد المحاصيل الجاهزة.',
      );

  @override
  Future<FarmMutationResult> speedupPlot({
    required int plotIndex,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'speedup_farm_plot',
        params: <String, Object?>{
          'p_plot_index': plotIndex,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تسريع الحوض بالسبائك.',
      );

  @override
  Future<FarmMutationResult> upgradeTrack({
    required String track,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'upgrade_farm_track',
        params: <String, Object?>{
          'p_track': track,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر ترقية مسار المزرعة.',
      );

  @override
  Future<FarmMutationResult> hireWorker({
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'hire_farm_worker',
        params: <String, Object?>{'p_idempotency_key': idempotencyKey},
        fallbackError: 'تعذر توظيف عامل حصاد آلي.',
      );

  @override
  Future<FarmMutationResult> buyLivestock({
    required String animalType,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'buy_farm_livestock',
        params: <String, Object?>{
          'p_animal_type': animalType,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر شراء الثروة الحيوانية.',
      );

  @override
  Future<FarmMutationResult> processRecipe({
    required String recipeKey,
    required int batches,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'process_farm_recipe',
        params: <String, Object?>{
          'p_recipe_key': recipeKey,
          'p_batches': batches,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تشغيل وصفة المعمل.',
      );

  @override
  Future<FarmMutationResult> deliverContract({
    required String contractId,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'deliver_farm_contract',
        params: <String, Object?>{
          'p_contract_id': contractId,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تسليم عقد التوريد.',
      );

  @override
  Future<FarmMutationResult> liquidateItem({
    required String itemKey,
    required int quantity,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'liquidate_farm_item',
        params: <String, Object?>{
          'p_item_key': itemKey,
          'p_quantity': quantity,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر البيع المباشر من الصومعة.',
      );

  Future<FarmMutationResult> _invokeRpc({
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
        return FarmMutationResult.fromJson(response);
      }
      throw FarmActionException(message: fallbackError, isOffline: false);
    } on FarmActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw FarmActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw FarmActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw FarmActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Stream<void> watchFarmChanges(String userId) {
    unawaited(disposeRealtime());

    final StreamController<void> controller = StreamController<void>.broadcast();
    _farmController = controller;

    final RealtimeChannel channel = _client
        .channel('farm_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_farms',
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
          table: 'player_farm_plots',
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
          table: 'player_farm_inventory',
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
    _farmChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _farmChannel;
    final StreamController<void>? controller = _farmController;

    _farmChannel = null;
    _farmController = null;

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
      throw const FarmActionException(
        message: 'تعذر العثور على ملف اللاعب.',
        isOffline: false,
      );
    }
    return PlayerProfile.fromJson(row);
  }

  Future<int> _fetchFarmBuildingLevel(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('player_buildings')
          .select('level')
          .eq('user_id', userId)
          .eq('building_key', 'farm')
          .limit(1);
      if (rows.isNotEmpty && rows.first is Map<Object?, Object?>) {
        final Object? lvl = (rows.first! as Map<Object?, Object?>)['level'];
        if (lvl is num) {
          return lvl.toInt();
        }
      }
    } on Object {
      // Fallback check below.
    }
    return 1;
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

  Future<FarmGlobalConfig> _fetchFarmGlobalConfig() async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('farm_global_config')
          .select()
          .eq('id', 1)
          .maybeSingle();
      if (row != null) {
        return FarmGlobalConfig.fromJson(row);
      }
    } on Object {
      // Defaults.
    }
    return FarmGlobalConfig.defaults;
  }

  Future<List<FarmCropConfig>> _fetchCrops() async {
    try {
      final List<Object?> rows = await _client
          .from('farm_crop_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<FarmCropConfig> items = <FarmCropConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final FarmCropConfig parsed = FarmCropConfig.fromJson(row);
          if (parsed.cropKey.isNotEmpty) {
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
    return FarmCatalog.defaultCrops;
  }

  Future<List<FarmRecipeConfig>> _fetchRecipes() async {
    try {
      final List<Object?> rows = await _client
          .from('farm_recipe_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<FarmRecipeConfig> items = <FarmRecipeConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final FarmRecipeConfig parsed = FarmRecipeConfig.fromJson(row);
          if (parsed.recipeKey.isNotEmpty) {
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
    return FarmCatalog.defaultRecipes;
  }

  Future<List<FarmClientConfig>> _fetchClients() async {
    try {
      final List<Object?> rows = await _client
          .from('farm_client_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<FarmClientConfig> items = <FarmClientConfig>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final FarmClientConfig parsed = FarmClientConfig.fromJson(row);
          if (parsed.clientKey.isNotEmpty) {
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
    return FarmCatalog.defaultClients;
  }

  Future<PlayerFarmState> _fetchPlayerFarm(String userId) async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('player_farms')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (row != null) {
        return PlayerFarmState.fromJson(row);
      }
    } on PostgrestException catch (error) {
      if (error.message.contains('does not exist') ||
          error.message.contains('player_farms')) {
        throw _mapPostgrestError(error);
      }
    }
    return PlayerFarmState(userId: userId, licenseActive: false);
  }

  Future<List<FarmPlot>> _fetchPlots(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('player_farm_plots')
          .select()
          .eq('user_id', userId)
          .order('plot_index', ascending: true);
      final List<FarmPlot> plots = <FarmPlot>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          plots.add(FarmPlot.fromJson(row));
        }
      }
      return plots;
    } on Object {
      return const <FarmPlot>[];
    }
  }

  Future<Map<String, int>> _fetchInventory(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('player_farm_inventory')
          .select()
          .eq('user_id', userId);
      final Map<String, int> map = <String, int>{};
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final String key =
              (row['item_key'] ?? '').toString().trim().toLowerCase();
          final Object? rawQty = row['quantity'];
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

  Future<List<FarmContract>> _fetchContracts(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('player_farm_contracts')
          .select()
          .eq('user_id', userId)
          .order('slot_index', ascending: true);
      final List<FarmContract> contracts = <FarmContract>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final FarmContract c = FarmContract.fromJson(row);
          if (c.id.isNotEmpty) {
            contracts.add(c);
          }
        }
      }
      return contracts;
    } on Object {
      return const <FarmContract>[];
    }
  }

  static FarmActionException _mapPostgrestError(PostgrestException error) {
    return FarmActionException(
      message: _translateError(error.message),
      code: error.code,
      isOffline: false,
    );
  }

  static String _translateError(String raw) {
    final String msg = raw.trim();
    if (msg.startsWith('BUILDING_NOT_OWNED')) {
      return 'يجب بناء المزرعة على خريطة المدينة أولاً.';
    }
    if (msg.startsWith('LICENSE_NOT_ACTIVE')) {
      return 'يجب تفعيل رخصة استصلاح الأراضي للمزرعة أولاً.';
    }
    if (msg.startsWith('INSUFFICIENT_CASH')) {
      return 'رصيد الكاش الحالي غير كافٍ لإتمام هذه العملية.';
    }
    if (msg.startsWith('INSUFFICIENT_BULLION')) {
      return 'رصيد السبائك الذهبية غير كافٍ للتسريع الفوري.';
    }
    if (msg.startsWith('INSUFFICIENT_COMPOST')) {
      return 'السماد العضوي غير كافٍ (المطلوب 5 وحدات من الحفرة).';
    }
    if (msg.startsWith('NO_GROWING_PLOTS')) {
      return 'لا توجد أحواض مزروعة حالياً لتسريعها.';
    }
    if (msg.startsWith('NO_EMPTY_PLOTS')) {
      return 'جميع الأحواض المفتوحة مزروعة بالفعل.';
    }
    if (msg.startsWith('SILO_FULL')) {
      return 'الصومعة ممتلئة بالكامل! حوّل المحاصيل في المعمل أو سلّم عقود B2B لتفريغ مساحة.';
    }
    if (msg.startsWith('DAILY_SALES_CAP_REACHED')) {
      return 'وصلت إلى سقف السيولة اليومي بتوقيت القاهرة؛ يتجدد السقف الساعة 12:00 منتصف الليل وتبقى العقود والمخزون كما هما.';
    }
    if (msg.startsWith('INSUFFICIENT_INVENTORY')) {
      return 'الكمية المتاحة في الصومعة غير كافية لإتمام العملية.';
    }
    if (msg.startsWith('MAX_LEVEL')) {
      return 'هذا المسار وصل إلى المستوى الأقصى (4).';
    }
    if (msg.startsWith('MAX_WORKERS')) {
      return 'وصلت للحد الأقصى من عمال الحصاد الآلي (4 عمال).';
    }
    if (msg.startsWith('MAX_LIVESTOCK')) {
      return 'وصلت للحد الأقصى للسعة في هذه الحظيرة.';
    }
    if (msg.startsWith('CROP_NOT_READY')) {
      return 'المحصول لا يزال قيد النمو.';
    }
    if (msg.startsWith('CONTRACT_NOT_FOUND')) {
      return 'تعذر العثور على هذا العقد أو تم تسليمه بالفعل.';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist')) {
      return 'نظام المزرعة غير محدث في قاعدة البيانات — يرجى تطبيق ملف ترقية Step 5.6 في Supabase.';
    }
    return msg;
  }
}

final Provider<FarmRepository?> farmRepositoryProvider =
    Provider<FarmRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseFarmRepository(client);
  },
);
