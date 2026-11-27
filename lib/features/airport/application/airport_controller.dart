import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/airport/data/airport_repository.dart';
import 'package:kom/features/airport/domain/airport_models.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';

class AirportState {
  const AirportState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.activeActionKey,
    this.isOffline = false,
    this.profile,
    this.economyGlobalConfig = EconomyGlobalConfig.defaults,
    this.globalConfig = AirportGlobalConfig.defaults,
    this.aircraftModels = AirportCatalog.defaultAircraft,
    this.destinations = AirportCatalog.defaultDestinations,
    this.managers = AirportCatalog.defaultManagers,
    this.airport,
    this.fleet = const <PlayerAircraft>[],
    this.selectedDestKey = 'dubai',
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isSubmitting;
  final String? activeActionKey;
  final bool isOffline;
  final PlayerProfile? profile;
  final EconomyGlobalConfig economyGlobalConfig;
  final AirportGlobalConfig globalConfig;
  final List<AircraftModelConfig> aircraftModels;
  final List<AirportDestinationConfig> destinations;
  final List<AirportManagerConfig> managers;
  final PlayerAirportState? airport;
  final List<PlayerAircraft> fleet;
  final String selectedDestKey;
  final String? errorMessage;
  final String? feedbackMessage;

  AircraftModelConfig modelByKey(String key) {
    final String clean = key.trim().toLowerCase();
    for (final AircraftModelConfig m in aircraftModels) {
      if (m.modelKey == clean) {
        return m;
      }
    }
    return aircraftModels.isNotEmpty
        ? aircraftModels.first
        : AirportCatalog.defaultAircraft.first;
  }

  AirportDestinationConfig destByKey(String key) {
    final String clean = key.trim().toLowerCase();
    for (final AirportDestinationConfig d in destinations) {
      if (d.destKey == clean) {
        return d;
      }
    }
    return destinations.isNotEmpty
        ? destinations.first
        : AirportCatalog.defaultDestinations.first;
  }

  AirportManagerConfig? managerByKey(String? key) {
    if (key == null || key.isEmpty) {
      return null;
    }
    final String clean = key.trim().toLowerCase();
    for (final AirportManagerConfig m in managers) {
      if (m.managerKey == clean) {
        return m;
      }
    }
    return null;
  }

  AirportState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? activeActionKey,
    bool clearActiveActionKey = false,
    bool? isOffline,
    PlayerProfile? profile,
    EconomyGlobalConfig? economyGlobalConfig,
    AirportGlobalConfig? globalConfig,
    List<AircraftModelConfig>? aircraftModels,
    List<AirportDestinationConfig>? destinations,
    List<AirportManagerConfig>? managers,
    PlayerAirportState? airport,
    List<PlayerAircraft>? fleet,
    String? selectedDestKey,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return AirportState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      activeActionKey: clearActiveActionKey
          ? null
          : (activeActionKey ?? this.activeActionKey),
      isOffline: isOffline ?? this.isOffline,
      profile: profile ?? this.profile,
      economyGlobalConfig: economyGlobalConfig ?? this.economyGlobalConfig,
      globalConfig: globalConfig ?? this.globalConfig,
      aircraftModels: aircraftModels ?? this.aircraftModels,
      destinations: destinations ?? this.destinations,
      managers: managers ?? this.managers,
      airport: airport ?? this.airport,
      fleet: fleet ?? this.fleet,
      selectedDestKey: selectedDestKey ?? this.selectedDestKey,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

class AirportController extends StateNotifier<AirportState> {
  AirportController({
    required this._repository,
    required this._serverTimeSync,
    this._onProfileUpdated,
  }) : super(const AirportState());

  final AirportRepository? _repository;
  final ServerTimeSync _serverTimeSync;
  final ValueChanged<PlayerProfile>? _onProfileUpdated;

  StreamSubscription<void>? _realtimeSub;
  String? _activeUserId;
  PlayerProfile? _fallbackProfile;
  bool _isInitializing = false;

  Future<void> initializeAirport({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;
    _fallbackProfile = fallbackProfile;

    final AirportRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        profile: fallbackProfile,
        errorMessage: 'اتصال الخادم غير مهيأ لتشغيل المطار الدولي.',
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
        final AirportMutationResult syncRes = await repo.syncAirportHub();
        if (syncRes.serverNowUtc != null) {
          _serverTimeSync.syncWithServerUtc(syncRes.serverNowUtc!);
        }
      } on Object {
        // Proceed to snapshot.
      }

      final AirportSnapshot snapshot = await repo.fetchAirportSnapshot(
        userId: userId,
        fallbackProfile: fallbackProfile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot);
      _attachRealtime(repo, userId);
    } on AirportActionException catch (error) {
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

  Future<void> refreshAirport({bool preserveFeedback = false}) async {
    final AirportRepository? repo = _repository;
    final String? userId = _activeUserId;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final AirportSnapshot snapshot = await repo.fetchAirportSnapshot(
        userId: userId,
        fallbackProfile: _fallbackProfile ?? state.profile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot, preserveFeedback: preserveFeedback);
    } on AirportActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object {
      // Keep current snapshot.
    }
  }

  void selectDestination(String destKey) {
    state = state.copyWith(selectedDestKey: destKey);
  }

  Future<bool> activateAirport(String airportName) => _runMutation(
        actionKey: 'activate_airport',
        action: (AirportRepository repo) => repo.activateAirport(
          airportName: airportName.trim(),
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult _) =>
            'تم افتتاح مطارك الدولي بنجاح مع طائرة Cessna Sky Courier مجانية!',
      );

  Future<bool> syncNow() => _runMutation(
        actionKey: 'sync_airport',
        action: (AirportRepository repo) => repo.syncAirportHub(),
        successFeedback: (AirportMutationResult res) =>
            res.autopilotClaimedFlights > 0
                ? 'الطيار الآلي أنجز ${res.autopilotClaimedFlights} رحلات (+${NumberFormatter.compact(res.collectedCash)} كاش).'
                : 'تمت مزامنة حركة الطيران والأسطول.',
      );

  Future<bool> upgradeFacility(String facility) => _runMutation(
        actionKey: 'upgrade_$facility',
        action: (AirportRepository repo) => repo.upgradeFacility(
          facility: facility,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult _) =>
            'تم تطوير مرفق المطار بنجاح.',
      );

  Future<bool> buyAircraft(String modelKey) => _runMutation(
        actionKey: 'buy_$modelKey',
        action: (AirportRepository repo) => repo.buyAircraft(
          modelKey: modelKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult _) =>
            'انضمت الطائرة الجديدة لأسطول المطار وجاهزة للإقلاع.',
      );

  Future<bool> sellAircraft(String aircraftId) => _runMutation(
        actionKey: 'sell_$aircraftId',
        action: (AirportRepository repo) => repo.sellAircraft(
          aircraftId: aircraftId,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult res) =>
            'تم بيع الطائرة واسترداد ${NumberFormatter.compact(res.collectedCash)} كاش.',
      );

  Future<bool> dispatchFlight(String aircraftId, {String? destKey}) =>
      _runMutation(
        actionKey: 'dispatch_$aircraftId',
        action: (AirportRepository repo) => repo.dispatchFlight(
          aircraftId: aircraftId,
          destinationKey: destKey ?? state.selectedDestKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult _) =>
            'أقلعت الرحلة الدولية بنجاح نحو الوجهة المختارة.',
      );

  Future<bool> speedupFlight(String aircraftId) => _runMutation(
        actionKey: 'speedup_$aircraftId',
        action: (AirportRepository repo) => repo.speedupFlight(
          aircraftId: aircraftId,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult res) => res.bullionSpent == 0
            ? 'هبطت الطائرة مجاناً وجاهزة لتحصيل الأرباح.'
            : 'تم إنهاء الرحلة فوراً مقابل ${res.bullionSpent} سبيكة.',
      );

  Future<bool> claimFlight(String aircraftId) => _runMutation(
        actionKey: 'claim_$aircraftId',
        action: (AirportRepository repo) => repo.claimFlight(
          aircraftId: aircraftId,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult res) =>
            'تم استلام أرباح الرحلة (+${NumberFormatter.compact(res.collectedCash)} كاش | +${res.xpGained} XP).',
      );

  Future<bool> collectPassive({String stream = 'all'}) => _runMutation(
        actionKey: 'collect_passive_$stream',
        action: (AirportRepository repo) => repo.collectPassive(
          stream: stream,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult res) =>
            'تم تحصيل دخل الترانزيت والسوق الحرة (+${NumberFormatter.compact(res.collectedCash)} كاش | +${res.xpGained} XP).',
      );

  Future<bool> hireManager(String managerKey) => _runMutation(
        actionKey: 'manager_$managerKey',
        action: (AirportRepository repo) => repo.hireManager(
          managerKey: managerKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        successFeedback: (AirportMutationResult _) =>
            'تم تعيين وتفعيل مدير المطار الجديد بنجاح.',
      );

  Future<bool> _runMutation({
    required String actionKey,
    required Future<AirportMutationResult> Function(AirportRepository repo)
        action,
    required String Function(AirportMutationResult res) successFeedback,
  }) async {
    final AirportRepository? repo = _repository;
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
      final AirportMutationResult res = await action(repo);
      if (res.serverNowUtc != null) {
        _serverTimeSync.syncWithServerUtc(res.serverNowUtc!);
      }
      await refreshAirport(preserveFeedback: true);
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
    } on AirportActionException catch (error) {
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
    AirportSnapshot snapshot, {
    bool preserveFeedback = false,
  }) {
    state = state.copyWith(
      isLoading: false,
      isOffline: false,
      profile: snapshot.profile,
      economyGlobalConfig: snapshot.economyGlobalConfig,
      globalConfig: snapshot.globalConfig,
      aircraftModels: snapshot.aircraftModels,
      destinations: snapshot.destinations,
      managers: snapshot.managers,
      airport: snapshot.airport,
      fleet: snapshot.fleet,
      clearErrorMessage: true,
      clearFeedbackMessage: !preserveFeedback,
    );
    _onProfileUpdated?.call(snapshot.profile);
  }

  void _attachRealtime(AirportRepository repo, String userId) {
    _detachRealtime();
    _realtimeSub = repo.watchAirportChanges(userId).listen(
      (void _) {
        unawaited(refreshAirport(preserveFeedback: true));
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
    final AirportRepository? repo = _repository;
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

final StateNotifierProvider<AirportController, AirportState>
    airportControllerProvider =
    StateNotifierProvider<AirportController, AirportState>(
  (Ref ref) {
    return AirportController(
      repository: ref.watch(airportRepositoryProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
      onProfileUpdated: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
      },
    );
  },
);
