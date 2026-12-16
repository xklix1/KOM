import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/notifications/local_notification_service.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/data/resource_economy_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';

class HqController extends StateNotifier<HqState> {
  HqController({
    required this._repository,
    required this._serverTimeSync,
    this._resourceEconomyRepository,
  }) : super(const HqState());

  final HqRepository? _repository;
  final ServerTimeSync _serverTimeSync;
  final ResourceEconomyRepository? _resourceEconomyRepository;

  StreamSubscription<void>? _citySubscription;
  String? _activeUserId;
  bool _isInitializing = false;
  bool _isFinalizingTimer = false;

  Future<void> initializeCity({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;

    final HqRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        isInitializingCity: false,
        profile: fallbackProfile,
        errorMessage: 'اتصال الخادم غير مهيأ لتحميل المدينة.',
      );
      _isInitializing = false;
      return;
    }

    state = state.copyWith(
      isLoading: true,
      isInitializingCity: true,
      profile: fallbackProfile ?? state.profile,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
      isOffline: false,
    );

    try {
      final CitySnapshot snapshot = await repo.loadAndEnsureInitialCity(userId);
      if (!mounted) {
        return;
      }

      state = state.copyWith(
        isLoading: false,
        isInitializingCity: false,
        profile: snapshot.profile,
        buildings: snapshot.buildings,
        economyGlobalConfig: snapshot.economyGlobalConfig,
        economyBuildingConfigs: snapshot.economyBuildingConfigs,
        worldMineDiscountBps: snapshot.worldMineDiscountBps,
        industrialConfigs: snapshot.industrialConfigs,
        industrialSectors: snapshot.industrialSectors,
        megaHubConfigs: snapshot.megaHubConfigs,
        megaHubs: snapshot.megaHubs,
        isOffline: false,
        clearErrorMessage: true,
      );

      final DateTime nowUtc = _serverTimeSync.nowUtc;
      for (final PlayerBuilding b in snapshot.buildings) {
        if (b.upgradeEndsAt != null && b.upgradeEndsAt!.isAfter(nowUtc)) {
          LocalNotificationService.scheduleBuildingUpgrade(
            buildingKey: b.buildingKey,
            buildingNameAr: b.definition.nameAr,
            endsAtUtc: b.upgradeEndsAt,
            nowUtc: nowUtc,
          );
        }
      }

      _attachRealtimeWatcher(repo, userId);
    } on HqActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isInitializingCity: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isInitializingCity: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> refreshCity() async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final CitySnapshot snapshot = await repo.refreshCity(userId);
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        profile: snapshot.profile,
        buildings: snapshot.buildings,
        economyGlobalConfig: snapshot.economyGlobalConfig,
        economyBuildingConfigs: snapshot.economyBuildingConfigs,
        worldMineDiscountBps: snapshot.worldMineDiscountBps,
        industrialConfigs: snapshot.industrialConfigs,
        industrialSectors: snapshot.industrialSectors,
        megaHubConfigs: snapshot.megaHubConfigs,
        megaHubs: snapshot.megaHubs,
        isOffline: false,
        clearErrorMessage: true,
      );
    } on HqActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    }
  }

  Future<bool> startUpgrade(PlayerBuilding building) async {
    final HqRepository? repo = _repository;
    if (repo == null || state.isAnyMutationBusy) {
      return false;
    }

    if (building.isMaxLevel) {
      state = state.copyWith(
        errorMessage: 'المبنى وصل إلى الحد الأقصى (المستوى 30).',
      );
      return false;
    }

    final int requiredHq = building.requiredHqLevelForUpgrade();
    if (!building.isParentHq && requiredHq > state.parentHqLevel) {
      state = state.copyWith(
        errorMessage:
            'لا يمكن تجاوز مستوى الشركة الأم — قم بترقية الشركة الأم أولاً.',
      );
      return false;
    }

    final DateTime nowUtc = _serverTimeSync.nowUtc;
    final PlayerBuilding? activeQueue = state.activeUpgradeAt(nowUtc);
    if (activeQueue != null) {
      state = state.copyWith(
        errorMessage: 'طابور البناء مشغول حالياً بترقية مبنى آخر.',
      );
      return false;
    }

    state = state.copyWith(
      isSubmittingUpgrade: true,
      upgradingBuildingKey: building.buildingKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final String idempotencyKey = UuidGenerator.v4();
      final UpgradeRpcResult result = await repo.startBuildingUpgrade(
        building: building,
        idempotencyKey: idempotencyKey,
      );

      if (result.serverNowUtc != null) {
        _serverTimeSync.syncWithServerUtc(result.serverNowUtc!);
      }

      if (!mounted) {
        return false;
      }

      final CitySnapshot snapshot =
          result.updatedSnapshot ?? await repo.refreshCity(building.userId);
      if (!mounted) {
        return false;
      }

      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        profile: snapshot.profile,
        buildings: snapshot.buildings,
        economyGlobalConfig: snapshot.economyGlobalConfig,
        economyBuildingConfigs: snapshot.economyBuildingConfigs,
        worldMineDiscountBps: snapshot.worldMineDiscountBps,
        industrialConfigs: snapshot.industrialConfigs,
        industrialSectors: snapshot.industrialSectors,
        megaHubConfigs: snapshot.megaHubConfigs,
        megaHubs: snapshot.megaHubs,
        isOffline: false,
        feedbackMessage: result.message ?? 'تم بدء الترقية بتأكيد الخادم.',
        clearErrorMessage: true,
      );
      return true;
    } on HqActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> speedupBuildingUpgrade(
    PlayerBuilding building, {
    int? maxBullionCost,
  }) async {
    final HqRepository? repo = _repository;
    if (repo == null || state.isAnyMutationBusy) {
      return false;
    }

    state = state.copyWith(
      isSubmittingUpgrade: true,
      upgradingBuildingKey: building.buildingKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final String idempotencyKey = UuidGenerator.v4();
      final UpgradeRpcResult result = repo is GuardedSpeedupHqRepository
          ? await (repo as GuardedSpeedupHqRepository)
              .speedupBuildingUpgradeWithBudget(
              building: building,
              idempotencyKey: idempotencyKey,
              maxBullionCost: maxBullionCost,
            )
          : await repo.speedupBuildingUpgrade(
              building: building,
              idempotencyKey: idempotencyKey,
            );

      if (result.serverNowUtc != null) {
        _serverTimeSync.syncWithServerUtc(result.serverNowUtc!);
      }

      if (!mounted) {
        return false;
      }

      final CitySnapshot snapshot =
          result.updatedSnapshot ?? await repo.refreshCity(building.userId);
      if (!mounted) {
        return false;
      }

      final String feedback = result.message ??
          (result.bullionSpent == 0
              ? 'تم إنهاء الترقية مجاناً الآن.'
              : (result.bullionSpent != null
                  ? 'تم إنهاء الترقية فورا مقابل ${result.bullionSpent} سبيكة ذهبية.'
                  : 'تم إنهاء الترقية فورا.'));

      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        profile: snapshot.profile,
        buildings: snapshot.buildings,
        economyGlobalConfig: snapshot.economyGlobalConfig,
        economyBuildingConfigs: snapshot.economyBuildingConfigs,
        worldMineDiscountBps: snapshot.worldMineDiscountBps,
        industrialConfigs: snapshot.industrialConfigs,
        industrialSectors: snapshot.industrialSectors,
        megaHubConfigs: snapshot.megaHubConfigs,
        megaHubs: snapshot.megaHubs,
        isOffline: false,
        feedbackMessage: feedback,
        clearErrorMessage: true,
      );
      return true;
    } on HqActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> constructBuilding(BuildingDefinition definition) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null ||
        userId == null ||
        userId.isEmpty ||
        state.isAnyMutationBusy) {
      return false;
    }

    if (state.buildingByKey(definition.buildingKey) != null) {
      state = state.copyWith(
        errorMessage: 'هذا المبنى مشيّد بالفعل في مدينتك.',
      );
      return false;
    }

    if (definition.requiredHqLevel > state.parentHqLevel) {
      state = state.copyWith(
        errorMessage:
            'يتطلب إنشاء ${definition.nameAr} ترقية الشركة الأم إلى المستوى ${definition.requiredHqLevel}.',
      );
      return false;
    }

    state = state.copyWith(
      isSubmittingUpgrade: true,
      upgradingBuildingKey: definition.buildingKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final String idempotencyKey = UuidGenerator.v4();
      final UpgradeRpcResult result = await repo.constructBuilding(
        userId: userId,
        buildingKey: definition.buildingKey,
        idempotencyKey: idempotencyKey,
      );

      if (result.serverNowUtc != null) {
        _serverTimeSync.syncWithServerUtc(result.serverNowUtc!);
      }
      if (!mounted) {
        return false;
      }

      final CitySnapshot snapshot =
          result.updatedSnapshot ?? await repo.refreshCity(userId);
      if (!mounted) {
        return false;
      }

      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        profile: snapshot.profile,
        buildings: snapshot.buildings,
        economyGlobalConfig: snapshot.economyGlobalConfig,
        economyBuildingConfigs: snapshot.economyBuildingConfigs,
        worldMineDiscountBps: snapshot.worldMineDiscountBps,
        industrialConfigs: snapshot.industrialConfigs,
        industrialSectors: snapshot.industrialSectors,
        megaHubConfigs: snapshot.megaHubConfigs,
        megaHubs: snapshot.megaHubs,
        isOffline: false,
        feedbackMessage:
            result.message ?? 'تم تشييد ${definition.nameAr} بتأكيد الخادم.',
        clearErrorMessage: true,
      );
      return true;
    } on HqActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSubmittingUpgrade: false,
        clearUpgradingBuildingKey: true,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<void> onActiveUpgradeTimerCompleted() async {
    if (_isFinalizingTimer) {
      return;
    }
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    _isFinalizingTimer = true;
    try {
      final CitySnapshot snapshot = await repo.syncCompletedUpgrades(userId);
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        profile: snapshot.profile,
        buildings: snapshot.buildings,
        economyGlobalConfig: snapshot.economyGlobalConfig,
        economyBuildingConfigs: snapshot.economyBuildingConfigs,
        worldMineDiscountBps: snapshot.worldMineDiscountBps,
        industrialConfigs: snapshot.industrialConfigs,
        industrialSectors: snapshot.industrialSectors,
        megaHubConfigs: snapshot.megaHubConfigs,
        megaHubs: snapshot.megaHubs,
        isOffline: false,
      );
    } on HqActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(isOffline: error.isOffline);
    } on Object {
      // Keep last known server state on transient sync hiccup.
    } finally {
      _isFinalizingTimer = false;
    }
  }

  Future<bool> collectBuildingIncome(PlayerBuilding building) async {
    final HqRepository? repo = _repository;
    if (repo == null || building.userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: building.userId,
      buildingKey: building.buildingKey,
      call: (String idempotencyKey) => repo.collectBuildingIncome(
        building: building,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult result) {
        final List<String> parts = _formatCollectedParts(result);
        return parts.isNotEmpty
            ? 'تم تحصيل ${parts.join(' + ')} من ${building.definition.nameAr}.'
            : 'تم تحديث أرباح ${building.definition.nameAr}.';
      },
    );
  }

  Future<bool> collectAllBuildingsIncome() async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: '_all',
      call: (String idempotencyKey) => repo.collectAllBuildingsIncome(
        userId: userId,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult result) {
        final List<String> parts = _formatCollectedParts(result);
        final int count = result.buildingsCollectedCount ?? 0;
        return parts.isNotEmpty
            ? 'تم تحصيل ${parts.join(' + ')} من ${count > 0 ? count : 'جميع'} منشآت.'
            : 'تم تحصيل عوائد المدينة بتأكيد الخادم.';
      },
    );
  }

  static List<String> _formatCollectedParts(UpgradeRpcResult result) {
    final List<String> parts = <String>[];
    if ((result.collectedCash ?? 0) > 0) {
      parts.add('${NumberFormatter.full(result.collectedCash!)} كاش');
    }
    if ((result.collectedFood ?? 0) > 0) {
      parts.add('${NumberFormatter.full(result.collectedFood!)} غذاء');
    }
    if ((result.collectedIron ?? 0) > 0) {
      parts.add('${NumberFormatter.full(result.collectedIron!)} حديد');
    }
    if ((result.collectedOil ?? 0) > 0) {
      parts.add('${NumberFormatter.full(result.collectedOil!)} بترول');
    }
    return parts;
  }

  Future<bool> exchangeResource({
    required String direction,
    required GameResourceType resourceType,
    required int amount,
  }) async {
    final ResourceEconomyRepository? exchangeRepo = _resourceEconomyRepository;
    if (exchangeRepo == null ||
        amount <= 0 ||
        resourceType == GameResourceType.cash ||
        state.isAnyMutationBusy) {
      return false;
    }

    state = state.copyWith(
      isOperatingActionBusy: true,
      operatingBuildingKey: '_exchange',
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final PlayerProfile? updatedProfile = await exchangeRepo.exchangeResource(
        direction: direction,
        resourceType: resourceType,
        amount: amount,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }

      final String verb = direction == 'buy' ? 'شراء' : 'بيع';
      state = state.copyWith(
        isOperatingActionBusy: false,
        clearOperatingBuildingKey: true,
        profile: updatedProfile ?? state.profile,
        isOffline: false,
        feedbackMessage:
            'تم $verb ${NumberFormatter.full(amount)} ${resourceType.label(isArabic: true)} بنجاح.',
        clearErrorMessage: true,
      );
      return true;
    } on HqActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isOperatingActionBusy: false,
        clearOperatingBuildingKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isOperatingActionBusy: false,
        clearOperatingBuildingKey: true,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> hireBuildingWorkers(PlayerBuilding building, int count) async {
    final HqRepository? repo = _repository;
    if (repo == null || building.userId.trim().isEmpty || count <= 0) {
      return false;
    }
    return _runOperatingMutation(
      userId: building.userId,
      buildingKey: building.buildingKey,
      call: (String idempotencyKey) => repo.hireBuildingWorkers(
        building: building,
        count: count,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult res) {
        final List<String> settled = <String>[];
        if ((res.collectedCash ?? 0) > 0) {
          settled.add('+${NumberFormatter.compact(res.collectedCash!)} كاش');
        }
        if ((res.collectedFood ?? 0) > 0) {
          settled.add('+${NumberFormatter.compact(res.collectedFood!)} غذاء');
        }
        if ((res.collectedIron ?? 0) > 0) {
          settled.add('+${NumberFormatter.compact(res.collectedIron!)} حديد');
        }
        if ((res.collectedOil ?? 0) > 0) {
          settled.add('+${NumberFormatter.compact(res.collectedOil!)} بترول');
        }
        final String suffix = settled.isEmpty
            ? ''
            : ' (تم تحصيل أرباح متراكمة: ${settled.join('، ')})';
        return 'تم توظيف $count في ${building.definition.nameAr}$suffix.';
      },
    );
  }

  Future<bool> restockBuildingSupply(PlayerBuilding building, int hours) async {
    final HqRepository? repo = _repository;
    if (repo == null || building.userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: building.userId,
      buildingKey: building.buildingKey,
      call: (String idempotencyKey) => repo.restockBuildingSupply(
        building: building,
        hours: hours,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult res) {
        final int settledCash = res.collectedCash ?? 0;
        final String suffix = settledCash > 0
            ? ' (تم تحصيل +${NumberFormatter.compact(settledCash)} كاش أرباح متراكمة)'
            : '';
        return 'تم شحن توريد ${building.definition.nameAr}$suffix.';
      },
    );
  }

  Future<bool> unlockBuildingFranchise(PlayerBuilding building) async {
    final HqRepository? repo = _repository;
    if (repo == null || building.userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: building.userId,
      buildingKey: building.buildingKey,
      call: (String idempotencyKey) => repo.unlockBuildingFranchise(
        building: building,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult _) =>
          'تم تفعيل الامتياز التجاري (+10%) لـ ${building.definition.nameAr}.',
    );
  }

  Future<bool> unlockIndustrialSector(String buildingKey) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: buildingKey,
      call: (String idempotencyKey) => repo.unlockIndustrialSector(
        userId: userId,
        buildingKey: buildingKey,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult _) =>
          'تم فتح ترخيص التصنيع والتصدير للقطاع بنجاح.',
    );
  }

  Future<bool> upgradeIndustrialStage(
    String buildingKey,
    int stageIndex,
  ) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: buildingKey,
      call: (String idempotencyKey) => repo.upgradeIndustrialStage(
        userId: userId,
        buildingKey: buildingKey,
        stageIndex: stageIndex,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult _) =>
          'تمت ترقية مرحلة التصنيع بتأكيد الخادم.',
    );
  }

  Future<bool> startIndustrialExportBatch(String buildingKey) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: buildingKey,
      call: (String idempotencyKey) => repo.startIndustrialExportBatch(
        userId: userId,
        buildingKey: buildingKey,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult _) =>
          'بدأ تجهيز وشحن حاوية التصدير بنجاح.',
    );
  }

  Future<bool> claimIndustrialExportBatch(String buildingKey) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: buildingKey,
      call: (String idempotencyKey) => repo.claimIndustrialExportBatch(
        userId: userId,
        buildingKey: buildingKey,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult result) {
        final int cash = result.collectedCash ?? 0;
        final int bullion = result.collectedBullion ?? 0;
        if (cash > 0) {
          return bullion > 0
              ? 'تم تحصيل شحنة التصدير: ${NumberFormatter.full(cash)} كاش + $bullion سبائك.'
              : 'تم تحصيل شحنة التصدير: ${NumberFormatter.full(cash)} كاش.';
        }
        return 'تم تحصيل عوائد شحنة التصدير بتأكيد الخادم.';
      },
    );
  }

  Future<bool> upgradeMegaHubTrack(String buildingKey, int trackIndex) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: buildingKey,
      call: (String idempotencyKey) => repo.upgradeMegaHubTrack(
        userId: userId,
        buildingKey: buildingKey,
        trackIndex: trackIndex,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult _) =>
          'تمت ترقية المسار الإمبراطوري بتأكيد الخادم.',
    );
  }

  Future<bool> startMegaHubMission(String buildingKey) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: buildingKey,
      call: (String idempotencyKey) => repo.startMegaHubMission(
        userId: userId,
        buildingKey: buildingKey,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult _) =>
          'انطلقت الدورة الإمبراطورية بتأكيد الخادم.',
    );
  }

  Future<bool> claimMegaHubMission(String buildingKey) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: buildingKey,
      call: (String idempotencyKey) => repo.claimMegaHubMission(
        userId: userId,
        buildingKey: buildingKey,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult result) {
        final int cash = result.collectedCash ?? 0;
        final int bullion = result.collectedBullion ?? 0;
        final int dm = result.collectedDarkMatter ?? 0;
        final String extra =
            '${bullion > 0 ? ' + $bullion سبائك' : ''}${dm > 0 ? ' + $dm مادة مظلمة' : ''}';
        return cash > 0
            ? 'تم تحصيل عوائد المركز: ${NumberFormatter.full(cash)} كاش$extra.'
            : 'تم تحصيل عوائد المركز الإمبراطوري.';
      },
    );
  }

  Future<bool> convertDarkMatter(int amount, String target) async {
    final HqRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.trim().isEmpty) {
      return false;
    }
    return _runOperatingMutation(
      userId: userId,
      buildingKey: 'space_station',
      call: (String idempotencyKey) => repo.convertDarkMatter(
        userId: userId,
        amount: amount,
        target: target,
        idempotencyKey: idempotencyKey,
      ),
      successMessageBuilder: (UpgradeRpcResult result) {
        final int cash = result.collectedCash ?? 0;
        final int bullion = result.collectedBullion ?? 0;
        if (bullion > 0) {
          return 'تم تكرير المادة المظلمة إلى $bullion سبائك.';
        }
        return cash > 0
            ? 'تم تحويل المادة المظلمة إلى ${NumberFormatter.full(cash)} كاش.'
            : 'تم تحويل المادة المظلمة بتأكيد الخادم.';
      },
    );
  }

  Future<bool> _runOperatingMutation({
    required String userId,
    required String buildingKey,
    required Future<UpgradeRpcResult> Function(String idempotencyKey) call,
    required String Function(UpgradeRpcResult result) successMessageBuilder,
  }) async {
    final HqRepository? repo = _repository;
    if (repo == null || state.isAnyMutationBusy) {
      return false;
    }

    state = state.copyWith(
      isOperatingActionBusy: true,
      operatingBuildingKey: buildingKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final String idempotencyKey = UuidGenerator.v4();
      final UpgradeRpcResult result = await call(idempotencyKey);

      if (result.serverNowUtc != null) {
        _serverTimeSync.syncWithServerUtc(result.serverNowUtc!);
      }
      if (!mounted) {
        return false;
      }

      final CitySnapshot snapshot =
          result.updatedSnapshot ?? await repo.refreshCity(userId);
      if (!mounted) {
        return false;
      }

      state = state.copyWith(
        isOperatingActionBusy: false,
        clearOperatingBuildingKey: true,
        profile: snapshot.profile,
        buildings: snapshot.buildings,
        economyGlobalConfig: snapshot.economyGlobalConfig,
        economyBuildingConfigs: snapshot.economyBuildingConfigs,
        worldMineDiscountBps: snapshot.worldMineDiscountBps,
        industrialConfigs: snapshot.industrialConfigs,
        industrialSectors: snapshot.industrialSectors,
        megaHubConfigs: snapshot.megaHubConfigs,
        megaHubs: snapshot.megaHubs,
        isOffline: false,
        feedbackMessage: result.message ?? successMessageBuilder(result),
        clearErrorMessage: true,
      );
      return true;
    } on HqActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isOperatingActionBusy: false,
        clearOperatingBuildingKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isOperatingActionBusy: false,
        clearOperatingBuildingKey: true,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void applyServerProfile(PlayerProfile profile) {
    state = state.copyWith(profile: profile);
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }

  void _attachRealtimeWatcher(HqRepository repo, String userId) {
    _detachRealtime();
    _citySubscription = repo.watchCityChanges(userId).listen(
      (void _) {
        unawaited(refreshCity());
      },
      onError: (Object _) {},
    );
  }

  void _detachRealtime() {
    final StreamSubscription<void>? sub = _citySubscription;
    _citySubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final HqRepository? repo = _repository;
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

final StateNotifierProvider<HqController, HqState> hqControllerProvider =
    StateNotifierProvider<HqController, HqState>(
  (Ref ref) {
    return HqController(
      repository: ref.watch(hqRepositoryProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
      resourceEconomyRepository: ref.watch(resourceEconomyRepositoryProvider),
    );
  },
);
