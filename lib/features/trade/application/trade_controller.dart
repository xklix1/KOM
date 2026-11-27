import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/trade/data/trade_repository.dart';
import 'package:kom/features/trade/domain/trade_models.dart';

class TradeState {
  const TradeState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.activeActionKey,
    this.isOffline = false,
    this.profile,
    this.economyGlobalConfig = EconomyGlobalConfig.defaults,
    this.globalConfig = TradeGlobalConfig.defaults,
    this.sectorsConfig = TradeCatalog.defaultSectors,
    this.goodsConfig = TradeCatalog.defaultGoods,
    this.buyersConfig = TradeCatalog.defaultBuyers,
    this.company,
    this.sectors = const <String, PlayerTradeSector>{},
    this.warehouse = const <String, int>{},
    this.dailyUsage = const <String, TradeDailyGoodUsage>{},
    this.shipments = const <TradeShipment>[],
    this.importGoodKey = 'luxury_fashion',
    this.importContainers = 1,
    this.exportGoodKey = 'colombian_espresso',
    this.exportContainers = 1,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isSubmitting;
  final String? activeActionKey;
  final bool isOffline;
  final PlayerProfile? profile;
  final EconomyGlobalConfig economyGlobalConfig;
  final TradeGlobalConfig globalConfig;
  final List<TradeSectorConfig> sectorsConfig;
  final List<TradeGoodConfig> goodsConfig;
  final List<TradeBuyerConfig> buyersConfig;
  final PlayerTradeCompany? company;
  final Map<String, PlayerTradeSector> sectors;
  final Map<String, int> warehouse;
  final Map<String, TradeDailyGoodUsage> dailyUsage;
  final List<TradeShipment> shipments;
  final String importGoodKey;
  final int importContainers;
  final String exportGoodKey;
  final int exportContainers;
  final String? errorMessage;
  final String? feedbackMessage;

  TradeGoodConfig goodByKey(String key) {
    final String clean = key.trim().toLowerCase();
    for (final TradeGoodConfig g in goodsConfig) {
      if (g.goodKey == clean) {
        return g;
      }
    }
    return goodsConfig.isNotEmpty
        ? goodsConfig.first
        : TradeCatalog.defaultGoods.first;
  }

  TradeState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? activeActionKey,
    bool clearActiveActionKey = false,
    bool? isOffline,
    PlayerProfile? profile,
    EconomyGlobalConfig? economyGlobalConfig,
    TradeGlobalConfig? globalConfig,
    List<TradeSectorConfig>? sectorsConfig,
    List<TradeGoodConfig>? goodsConfig,
    List<TradeBuyerConfig>? buyersConfig,
    PlayerTradeCompany? company,
    Map<String, PlayerTradeSector>? sectors,
    Map<String, int>? warehouse,
    Map<String, TradeDailyGoodUsage>? dailyUsage,
    List<TradeShipment>? shipments,
    String? importGoodKey,
    int? importContainers,
    String? exportGoodKey,
    int? exportContainers,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return TradeState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      activeActionKey: clearActiveActionKey
          ? null
          : (activeActionKey ?? this.activeActionKey),
      isOffline: isOffline ?? this.isOffline,
      profile: profile ?? this.profile,
      economyGlobalConfig: economyGlobalConfig ?? this.economyGlobalConfig,
      globalConfig: globalConfig ?? this.globalConfig,
      sectorsConfig: sectorsConfig ?? this.sectorsConfig,
      goodsConfig: goodsConfig ?? this.goodsConfig,
      buyersConfig: buyersConfig ?? this.buyersConfig,
      company: company ?? this.company,
      sectors: sectors ?? this.sectors,
      warehouse: warehouse ?? this.warehouse,
      dailyUsage: dailyUsage ?? this.dailyUsage,
      shipments: shipments ?? this.shipments,
      importGoodKey: importGoodKey ?? this.importGoodKey,
      importContainers: importContainers ?? this.importContainers,
      exportGoodKey: exportGoodKey ?? this.exportGoodKey,
      exportContainers: exportContainers ?? this.exportContainers,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

class TradeController extends StateNotifier<TradeState> {
  TradeController({
    required this._repository,
    required this._serverTimeSync,
    this._onProfileUpdated,
  }) : super(const TradeState());

  final TradeRepository? _repository;
  final ServerTimeSync _serverTimeSync;
  final ValueChanged<PlayerProfile>? _onProfileUpdated;

  StreamSubscription<void>? _realtimeSub;
  String? _activeUserId;
  PlayerProfile? _fallbackProfile;
  bool _isInitializing = false;

  Future<void> initializeTrade({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;
    _fallbackProfile = fallbackProfile;

    final TradeRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        profile: fallbackProfile,
        errorMessage: 'اتصال الخادم غير مهيأ لتشغيل نظام التجارة.',
      );
      _isInitializing = false;
      return;
    }

    state = state.copyWith(
      isLoading: true,
      isOffline: false,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      try {
        final TradeMutationResult syncRes = await repo.syncTradeHub();
        if (syncRes.serverNowUtc != null) {
          _serverTimeSync.syncWithServerUtc(syncRes.serverNowUtc!);
        }
      } on Object {
        // Proceed to snapshot fetch.
      }

      final TradeSnapshot snapshot = await repo.fetchTradeSnapshot(
        userId: userId,
        serverNowUtc: _serverTimeSync.nowUtc,
        fallbackProfile: fallbackProfile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot);
      _attachRealtime(repo, userId);
    } on TradeActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> refreshTrade({bool preserveFeedback = false}) async {
    final TradeRepository? repo = _repository;
    final String? userId = _activeUserId;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final TradeSnapshot snapshot = await repo.fetchTradeSnapshot(
        userId: userId,
        serverNowUtc: _serverTimeSync.nowUtc,
        fallbackProfile: _fallbackProfile ?? state.profile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot, preserveFeedback: preserveFeedback);
    } on TradeActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object {
      // Preserve current snapshot on transient error.
    }
  }

  void selectImportGood(String goodKey) {
    state = state.copyWith(importGoodKey: goodKey);
  }

  void setImportContainers(int count) {
    state = state.copyWith(
      importContainers: count.clamp(1, state.globalConfig.maxContainersPerShip),
    );
  }

  void selectExportGood(String goodKey) {
    state = state.copyWith(exportGoodKey: goodKey);
  }

  void setExportContainers(int count) {
    state = state.copyWith(
      exportContainers: count.clamp(1, state.globalConfig.maxContainersPerShip),
    );
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }

  Future<bool> activateTradeHub() => _runMutation(
        actionKey: 'activate_trade',
        action: (TradeRepository repo) => repo.activateTradeHub(
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult _) =>
            'تم تفعيل شركة الاستيراد والتصدير وسلاسل الإمداد الصناعي بنجاح.',
      );

  Future<bool> syncNow() => _runMutation(
        actionKey: 'sync_trade',
        action: (TradeRepository repo) => repo.syncTradeHub(),
        successFeedback: (TradeMutationResult _) =>
            'تمت مزامنة خطوط الإنتاج الصناعي وحصة التصدير اليومية.',
      );

  Future<bool> upgradeSectorLine(String sectorKey, int lineIndex) =>
      _runMutation(
        actionKey: 'upgrade_${sectorKey}_$lineIndex',
        action: (TradeRepository repo) => repo.upgradeSectorLine(
          sectorKey: sectorKey,
          lineIndex: lineIndex,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult _) =>
            'تم تطوير خط الإنتاج بنجاح؛ راقب توازن السلسلة لتفادي عنق الزجاجة.',
      );

  Future<bool> sellIndustrialUnits(String sectorKey, int quantity) =>
      _runMutation(
        actionKey: 'sell_$sectorKey',
        action: (TradeRepository repo) => repo.sellIndustrialUnits(
          sectorKey: sectorKey,
          quantity: quantity,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult res) =>
            'تم البيع الفوري من المصنع (+${NumberFormatter.compact(res.collectedCash)} كاش بعد خصم -15% صيانة).',
      );

  Future<bool> convertToContainers(String sectorKey, int containers) =>
      _runMutation(
        actionKey: 'convert_$sectorKey',
        action: (TradeRepository repo) => repo.convertToContainers(
          sectorKey: sectorKey,
          containers: containers,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult res) =>
            'تم تحويل الإنتاج مجاناً (0% رسوم) إلى +${res.containersAdded} حاويات تصدير في المستودع.',
      );

  Future<bool> expandWarehouse() => _runMutation(
        actionKey: 'expand_warehouse',
        action: (TradeRepository repo) => repo.expandWarehouse(
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult _) =>
            'تمت توسعة مستودع الحاويات العالمي (+10 حاويات إضافية).',
      );

  Future<bool> startImport({String? goodKey, int? containers}) => _runMutation(
        actionKey: 'import_${goodKey ?? state.importGoodKey}',
        action: (TradeRepository repo) => repo.startImport(
          goodKey: goodKey ?? state.importGoodKey,
          containers: containers ?? state.importContainers,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult res) =>
            'انطلقت شحنة الاستيراد بنجاح (-${NumberFormatter.compact(res.cashSpent)} كاش شاملة 5% جمارك).',
      );

  Future<bool> startExport({
    required String buyerKey,
    String? goodKey,
    int? containers,
  }) =>
      _runMutation(
        actionKey: 'export_$buyerKey',
        action: (TradeRepository repo) => repo.startExport(
          goodKey: goodKey ?? state.exportGoodKey,
          buyerKey: buyerKey,
          containers: containers ?? state.exportContainers,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult _) =>
            'انطلقت شحنة التصدير الدولية بنجاح نحو المشتري المختار.',
      );

  Future<bool> speedupShipment(String shipmentId) => _runMutation(
        actionKey: 'speedup_$shipmentId',
        action: (TradeRepository repo) => repo.speedupShipment(
          shipmentId: shipmentId,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult res) => res.bullionSpent == 0
            ? 'وصلت الشحنة مجاناً وجاهزة للاستلام.'
            : 'تم تسريع الشحنة مقابل ${res.bullionSpent} سبيكة.',
      );

  Future<bool> claimShipment(String shipmentId) => _runMutation(
        actionKey: 'claim_$shipmentId',
        action: (TradeRepository repo) => repo.claimShipment(
          shipmentId: shipmentId,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (TradeMutationResult res) => res.collectedCash > 0
            ? 'تم تحصيل عوائد التصدير (+${NumberFormatter.compact(res.collectedCash)} كاش | +${res.reputationGained} سمعة).'
            : 'تم إدخال +${res.containersAdded} حاويات إلى مستودع التصدير.',
      );

  Future<bool> _runMutation({
    required String actionKey,
    required Future<TradeMutationResult> Function(TradeRepository repo) action,
    required String Function(TradeMutationResult res) successFeedback,
  }) async {
    final TradeRepository? repo = _repository;
    if (repo == null || state.isSubmitting) {
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      activeActionKey: actionKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final TradeMutationResult res = await action(repo);
      if (res.serverNowUtc != null) {
        _serverTimeSync.syncWithServerUtc(res.serverNowUtc!);
      }
      await refreshTrade(preserveFeedback: true);
      if (!mounted) {
        return true;
      }
      state = state.copyWith(
        isSubmitting: false,
        clearActiveActionKey: true,
        isOffline: false,
        clearErrorMessage: true,
        feedbackMessage: successFeedback(res),
      );
      return true;
    } on TradeActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        clearActiveActionKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        clearActiveActionKey: true,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void _applySnapshot(
    TradeSnapshot snapshot, {
    bool preserveFeedback = false,
  }) {
    String nextExportKey = state.exportGoodKey;
    if ((snapshot.warehouse[nextExportKey] ?? 0) <= 0) {
      for (final MapEntry<String, int> entry in snapshot.warehouse.entries) {
        if (entry.value > 0) {
          nextExportKey = entry.key;
          break;
        }
      }
    }

    state = state.copyWith(
      isLoading: false,
      isOffline: false,
      profile: snapshot.profile,
      economyGlobalConfig: snapshot.economyGlobalConfig,
      globalConfig: snapshot.globalConfig,
      sectorsConfig: snapshot.sectorsConfig,
      goodsConfig: snapshot.goodsConfig,
      buyersConfig: snapshot.buyersConfig,
      company: snapshot.company,
      sectors: snapshot.sectors,
      warehouse: snapshot.warehouse,
      dailyUsage: snapshot.dailyUsage,
      shipments: snapshot.shipments,
      exportGoodKey: nextExportKey,
      clearErrorMessage: true,
      clearFeedbackMessage: !preserveFeedback,
    );
    _onProfileUpdated?.call(snapshot.profile);
  }

  void _attachRealtime(TradeRepository repo, String userId) {
    _detachRealtime();
    _realtimeSub = repo.watchTradeChanges(userId).listen(
      (void _) {
        unawaited(refreshTrade(preserveFeedback: true));
      },
      onError: (Object _) {},
    );
  }

  void _detachRealtime() {
    final StreamSubscription<void>? sub = _realtimeSub;
    _realtimeSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final TradeRepository? repo = _repository;
    if (repo != null) {
      unawaited(repo.disposeRealtime());
    }
  }

  @override
  void dispose() {
    _detachRealtime();
    super.dispose();
  }
}

final StateNotifierProvider<TradeController, TradeState>
    tradeControllerProvider =
    StateNotifierProvider<TradeController, TradeState>(
  (Ref ref) {
    return TradeController(
      repository: ref.watch(tradeRepositoryProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
      onProfileUpdated: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
      },
    );
  },
);
