import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/farm/data/farm_repository.dart';
import 'package:kom/features/farm/domain/farm_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';

enum FarmContractFilter {
  all,
  ready,
  saffron,
}

class FarmState {
  const FarmState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.activeActionKey,
    this.isOffline = false,
    this.profile,
    this.farmBuildingLevel = 1,
    this.economyGlobalConfig = EconomyGlobalConfig.defaults,
    this.globalConfig = FarmGlobalConfig.defaults,
    this.crops = FarmCatalog.defaultCrops,
    this.recipes = FarmCatalog.defaultRecipes,
    this.clients = FarmCatalog.defaultClients,
    this.farm,
    this.plots = const <FarmPlot>[],
    this.inventory = const <String, int>{},
    this.contracts = const <FarmContract>[],
    this.selectedCropKey = 'wheat',
    this.contractFilter = FarmContractFilter.all,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isSubmitting;
  final String? activeActionKey;
  final bool isOffline;
  final PlayerProfile? profile;
  final int farmBuildingLevel;
  final EconomyGlobalConfig economyGlobalConfig;
  final FarmGlobalConfig globalConfig;
  final List<FarmCropConfig> crops;
  final List<FarmRecipeConfig> recipes;
  final List<FarmClientConfig> clients;
  final PlayerFarmState? farm;
  final List<FarmPlot> plots;
  final Map<String, int> inventory;
  final List<FarmContract> contracts;
  final String selectedCropKey;
  final FarmContractFilter contractFilter;
  final String? errorMessage;
  final String? feedbackMessage;

  FarmCropConfig get selectedCrop {
    for (final FarmCropConfig c in crops) {
      if (c.cropKey == selectedCropKey) {
        return c;
      }
    }
    return crops.isNotEmpty ? crops.first : FarmCatalog.defaultCrops.first;
  }

  FarmState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? activeActionKey,
    bool clearActiveActionKey = false,
    bool? isOffline,
    PlayerProfile? profile,
    int? farmBuildingLevel,
    EconomyGlobalConfig? economyGlobalConfig,
    FarmGlobalConfig? globalConfig,
    List<FarmCropConfig>? crops,
    List<FarmRecipeConfig>? recipes,
    List<FarmClientConfig>? clients,
    PlayerFarmState? farm,
    List<FarmPlot>? plots,
    Map<String, int>? inventory,
    List<FarmContract>? contracts,
    String? selectedCropKey,
    FarmContractFilter? contractFilter,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return FarmState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      activeActionKey: clearActiveActionKey
          ? null
          : (activeActionKey ?? this.activeActionKey),
      isOffline: isOffline ?? this.isOffline,
      profile: profile ?? this.profile,
      farmBuildingLevel: farmBuildingLevel ?? this.farmBuildingLevel,
      economyGlobalConfig: economyGlobalConfig ?? this.economyGlobalConfig,
      globalConfig: globalConfig ?? this.globalConfig,
      crops: crops ?? this.crops,
      recipes: recipes ?? this.recipes,
      clients: clients ?? this.clients,
      farm: farm ?? this.farm,
      plots: plots ?? this.plots,
      inventory: inventory ?? this.inventory,
      contracts: contracts ?? this.contracts,
      selectedCropKey: selectedCropKey ?? this.selectedCropKey,
      contractFilter: contractFilter ?? this.contractFilter,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

class FarmController extends StateNotifier<FarmState> {
  FarmController({
    required this._repository,
    required this._serverTimeSync,
    this._onProfileUpdated,
  }) : super(const FarmState());

  final FarmRepository? _repository;
  final ServerTimeSync _serverTimeSync;
  final ValueChanged<PlayerProfile>? _onProfileUpdated;

  StreamSubscription<void>? _realtimeSub;
  String? _activeUserId;
  PlayerProfile? _fallbackProfile;
  bool _isInitializing = false;

  Future<void> initializeFarm({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;
    _fallbackProfile = fallbackProfile;

    final FarmRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        profile: fallbackProfile,
        errorMessage: 'اتصال الخادم غير مهيأ لتشغيل المزرعة الاستثمارية.',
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
      // Trigger server sync if license is already active; ignore if not activated yet.
      try {
        final FarmMutationResult syncRes = await repo.syncFarmState();
        if (syncRes.serverNowUtc != null) {
          _serverTimeSync.syncWithServerUtc(syncRes.serverNowUtc!);
        }
      } on Object {
        // Proceed cleanly to fetch snapshot.
      }

      final FarmSnapshot snapshot = await repo.fetchFarmSnapshot(
        userId: userId,
        fallbackProfile: fallbackProfile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot);
      _attachRealtime(repo, userId);
    } on FarmActionException catch (error) {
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

  Future<void> refreshFarm({bool preserveFeedback = false}) async {
    final FarmRepository? repo = _repository;
    final String? userId = _activeUserId;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final FarmSnapshot snapshot = await repo.fetchFarmSnapshot(
        userId: userId,
        fallbackProfile: _fallbackProfile ?? state.profile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot, preserveFeedback: preserveFeedback);
    } on FarmActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object {
      // Keep cached state on transient failure.
    }
  }

  void selectCrop(String cropKey) {
    state = state.copyWith(selectedCropKey: cropKey);
  }

  void setContractFilter(FarmContractFilter filter) {
    state = state.copyWith(contractFilter: filter);
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }

  Future<bool> activateLicense() => _runMutation(
        actionKey: 'activate_license',
        action: (FarmRepository repo) => repo.activateLicense(
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult _) =>
            'تم تفعيل رخصة استصلاح الأراضي وفتح 4 أحواض و50 عقد توريد B2B.',
      );

  Future<bool> syncNow() => _runMutation(
        actionKey: 'sync',
        action: (FarmRepository repo) => repo.syncFarmState(),
        successFeedback: (FarmMutationResult res) {
          final List<String> parts = <String>[];
          if (res.autoHarvestedPlots > 0) {
            parts.add('${res.autoHarvestedPlots} أحواض بالحصاد الآلي');
          }
          if (res.milkAdded > 0) {
            parts.add('+${res.milkAdded} حليب');
          }
          if (res.eggsAdded > 0) {
            parts.add('+${res.eggsAdded} بيض');
          }
          if (res.compostAdded > 0) {
            parts.add('+${res.compostAdded} سماد');
          }
          return parts.isEmpty
              ? 'تمت مزامنة حالة المزرعة بنجاح.'
              : 'مزامنة ناجحة: ${parts.join(' | ')}.';
        },
      );

  Future<bool> plantPlot(int plotIndex, {String? cropKey}) {
    final String key = cropKey ?? state.selectedCropKey;
    return _runMutation(
      actionKey: 'plant_$plotIndex',
      action: (FarmRepository repo) => repo.plantPlot(
        plotIndex: plotIndex,
        cropKey: key,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successFeedback: (FarmMutationResult _) =>
          'تمت زراعة الحوض #$plotIndex بنجاح.',
    );
  }

  Future<bool> plantAll({String? cropKey}) {
    final String key = cropKey ?? state.selectedCropKey;
    return _runMutation(
      actionKey: 'plant_all',
      action: (FarmRepository repo) => repo.plantAllPlots(
        cropKey: key,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successFeedback: (FarmMutationResult res) =>
          'تمت زراعة ${res.plantedCount} أحواض فارغة بنجاح.',
    );
  }

  Future<bool> applyCompost() => _runMutation(
        actionKey: 'apply_compost',
        action: (FarmRepository repo) => repo.applyCompost(
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult res) =>
            'تم استخدام 5 سماد عضوي وتقليص وقت النمو -35% لـ ${res.boostedPlots} أحواض.',
      );

  Future<bool> harvestPlot(int plotIndex) => _runMutation(
        actionKey: 'harvest_$plotIndex',
        action: (FarmRepository repo) => repo.harvestPlot(
          plotIndex: plotIndex,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult res) =>
            'تم حصاد +${res.harvestedUnits} وحدة إلى الصومعة.',
      );

  Future<bool> harvestAll() => _runMutation(
        actionKey: 'harvest_all',
        action: (FarmRepository repo) => repo.harvestAllPlots(
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult res) => res.harvestedPlots == 0
            ? 'لا توجد أحواض جاهزة للحصاد حالياً.'
            : 'تم حصاد ${res.harvestedPlots} أحواض (+${res.harvestedUnits} وحدة) إلى الصومعة.',
      );

  Future<bool> speedupPlot(int plotIndex) => _runMutation(
        actionKey: 'speedup_$plotIndex',
        action: (FarmRepository repo) => repo.speedupPlot(
          plotIndex: plotIndex,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult res) => res.bullionSpent == 0
            ? 'اكتمل نمو الحوض #$plotIndex مجاناً وجاهز للحصاد.'
            : 'تم تسريع الحوض #$plotIndex مقابل ${res.bullionSpent} سبيكة.',
      );

  Future<bool> upgradeTrack(String track) => _runMutation(
        actionKey: 'upgrade_$track',
        action: (FarmRepository repo) => repo.upgradeTrack(
          track: track,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult _) =>
            'تمت ترقية مسار المزرعة بنجاح.',
      );

  Future<bool> hireWorker() => _runMutation(
        actionKey: 'hire_worker',
        action: (FarmRepository repo) => repo.hireWorker(
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult _) =>
            'تم توظيف عامل حصاد آلي (+4 أحواض إضافية).',
      );

  Future<bool> buyLivestock(String animalType) => _runMutation(
        actionKey: 'buy_$animalType',
        action: (FarmRepository repo) => repo.buyLivestock(
          animalType: animalType,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult _) => animalType == 'cow'
            ? 'تم شراء بقرة هولشتاين جديدة (+2 حليب/90ث وسماد).'
            : 'تم إنشاء حظيرة دجاج بياض جديدة (+1 كرتونة/دقيقتين).',
      );

  Future<bool> processRecipe(String recipeKey, {int batches = 1}) =>
      _runMutation(
        actionKey: 'recipe_$recipeKey',
        action: (FarmRepository repo) => repo.processRecipe(
          recipeKey: recipeKey,
          batches: batches,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult res) =>
            'تم التصنيع الفوري: +${res.producedQty} منتج جاهز (+قيمة مضافة وتوفير مساحة).',
      );

  Future<bool> deliverContract(String contractId) => _runMutation(
        actionKey: 'contract_$contractId',
        action: (FarmRepository repo) => repo.deliverContract(
          contractId: contractId,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult res) =>
            'تم تسليم العقد (+${NumberFormatter.compact(res.collectedCash)} كاش | +${res.reputationGained} سمعة) وصدر عقد بديل فوراً.',
      );

  Future<bool> liquidateItem(String itemKey, int quantity) => _runMutation(
        actionKey: 'liquidate_$itemKey',
        action: (FarmRepository repo) => repo.liquidateItem(
          itemKey: itemKey,
          quantity: quantity,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (FarmMutationResult res) =>
            'تم بيع ${res.consumedQty == 0 ? quantity : res.consumedQty} وحدة (+${NumberFormatter.compact(res.collectedCash)} كاش).',
      );

  Future<bool> _runMutation({
    required String actionKey,
    required Future<FarmMutationResult> Function(FarmRepository repo) action,
    required String Function(FarmMutationResult res) successFeedback,
  }) async {
    final FarmRepository? repo = _repository;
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
      final FarmMutationResult res = await action(repo);
      if (res.serverNowUtc != null) {
        _serverTimeSync.syncWithServerUtc(res.serverNowUtc!);
      }
      await refreshFarm(preserveFeedback: true);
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
    } on FarmActionException catch (error) {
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
    FarmSnapshot snapshot, {
    bool preserveFeedback = false,
  }) {
    state = state.copyWith(
      isLoading: false,
      isOffline: false,
      profile: snapshot.profile,
      farmBuildingLevel: snapshot.farmBuildingLevel,
      economyGlobalConfig: snapshot.economyGlobalConfig,
      globalConfig: snapshot.globalConfig,
      crops: snapshot.crops,
      recipes: snapshot.recipes,
      clients: snapshot.clients,
      farm: snapshot.farm,
      plots: snapshot.plots,
      inventory: snapshot.inventory,
      contracts: snapshot.contracts,
      clearErrorMessage: true,
      clearFeedbackMessage: !preserveFeedback,
    );
    _onProfileUpdated?.call(snapshot.profile);
  }

  void _attachRealtime(FarmRepository repo, String userId) {
    _detachRealtime();
    _realtimeSub = repo.watchFarmChanges(userId).listen(
      (void _) {
        unawaited(refreshFarm(preserveFeedback: true));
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
    final FarmRepository? repo = _repository;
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

final StateNotifierProvider<FarmController, FarmState> farmControllerProvider =
    StateNotifierProvider<FarmController, FarmState>(
  (Ref ref) {
    return FarmController(
      repository: ref.watch(farmRepositoryProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
      onProfileUpdated: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
      },
    );
  },
);
