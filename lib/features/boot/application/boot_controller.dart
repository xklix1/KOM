import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/network/supabase_config.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/semver_comparator.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';

class BootController extends StateNotifier<BootState> {
  BootController({
    required this._repository,
    required this._isBackendConfigured,
    required this._deviceIdentityService,
    required this._appEnvironmentService,
    required this._configCacheService,
    required this._serverTimeSync,
  }) : super(const BootState());

  final BootRepository? _repository;
  final bool _isBackendConfigured;
  final DeviceIdentityService _deviceIdentityService;
  final AppEnvironmentService _appEnvironmentService;
  final ConfigCacheService _configCacheService;
  final ServerTimeSync _serverTimeSync;

  StreamSubscription<SystemSettings>? _settingsSubscription;
  StreamSubscription<PlayerSanction>? _sanctionsSubscription;

  bool _isBootRunning = false;
  bool _optionalUpdateSkipped = false;
  int _bootGeneration = 0;

  SystemSettings? _pendingSettings;
  String? _pendingDeviceId;

  Future<void> startBoot() async {
    if (_isBootRunning) {
      return;
    }
    _isBootRunning = true;
    final int generation = ++_bootGeneration;

    try {
      _detachRealtimeListeners();
      if (!mounted || generation != _bootGeneration) {
        return;
      }

      if (!_isBackendConfigured || _repository == null) {
        final String? missing = SupabaseConfig.missingConfigSummary;
        state = state.copyWith(
          progress: 0.05,
          stage: BootStage.gatekeeper,
          gateStatus: BootGateStatus.configurationMissing,
          statusMessageAr: 'إعدادات الخادم غير مكتملة لتشغيل البوابة.',
          statusMessageEn: 'Server environment variables are not configured.',
          errorDetails: missing == null
              ? 'SUPABASE_URL / SUPABASE_ANON_KEY'
              : 'Missing: $missing',
          clearUpdateInfo: true,
          clearBanInfo: true,
        );
        return;
      }

      final BootRepository repo = _repository;

      state = state.copyWith(
        progress: 0.04,
        stage: BootStage.gatekeeper,
        gateStatus: BootGateStatus.loading,
        isOffline: false,
        liveKickTriggered: false,
        statusMessageAr: 'جارٍ فحص الاتصال وإعدادات النظام...',
        statusMessageEn: 'Checking connection and system settings...',
        clearUpdateInfo: true,
        clearBanInfo: true,
        clearErrorDetails: true,
      );

      final String deviceId = await _deviceIdentityService.getOrCreateDeviceId();
      final AppEnvironmentInfo env = await _appEnvironmentService.load();
      if (!mounted || generation != _bootGeneration) {
        return;
      }

      state = state.copyWith(
        progress: 0.09,
        deviceId: deviceId,
        appVersion: env.version,
      );

      final SystemSettings settings = await repo.fetchSystemSettings();
      if (!mounted || generation != _bootGeneration) {
        return;
      }

      if (settings.isMaintenance && !settings.isDeviceWhitelisted(deviceId)) {
        await _syncServerTimeBestEffort(repo);
        if (!mounted || generation != _bootGeneration) {
          return;
        }
        state = state.copyWith(
          progress: 0.12,
          stage: BootStage.gatekeeper,
          gateStatus: BootGateStatus.maintenance,
          systemSettings: settings,
          statusMessageAr: 'الخادم في وضع الصيانة المجدولة.',
          statusMessageEn: 'Server is currently under maintenance.',
        );
        return;
      }

      final String minVersion =
          env.isIos ? settings.iosMinVersion : settings.androidMinVersion;
      final String latestVersion =
          env.isIos ? settings.iosLatestVersion : settings.androidLatestVersion;
      final String? storeUrl =
          env.isIos ? settings.iosStoreUrl : settings.androidStoreUrl;

      final UpdateRequirement updateRequirement = SemverComparator.evaluate(
        currentVersion: env.version,
        minSupportedVersion: minVersion,
        latestVersion: latestVersion,
      );

      if (updateRequirement == UpdateRequirement.forced) {
        state = state.copyWith(
          progress: 0.15,
          stage: BootStage.gatekeeper,
          gateStatus: BootGateStatus.forceUpdate,
          systemSettings: settings,
          updateInfo: UpdateGateInfo(
            isForced: true,
            isIos: env.isIos,
            currentVersion: env.version,
            targetVersion: minVersion,
            storeUrl: storeUrl,
          ),
          statusMessageAr: 'يتطلب الاستمرار تحديث التطبيق إلى أحدث إصدار.',
          statusMessageEn: 'A required update is needed to continue.',
        );
        return;
      }

      if (updateRequirement == UpdateRequirement.optional &&
          !_optionalUpdateSkipped) {
        _pendingSettings = settings;
        _pendingDeviceId = deviceId;
        state = state.copyWith(
          progress: 0.15,
          stage: BootStage.gatekeeper,
          gateStatus: BootGateStatus.softUpdate,
          systemSettings: settings,
          updateInfo: UpdateGateInfo(
            isForced: false,
            isIos: env.isIos,
            currentVersion: env.version,
            targetVersion: latestVersion,
            storeUrl: storeUrl,
          ),
          statusMessageAr: 'يتوفر تحديث جديد يتضمن تحسينات مهمة.',
          statusMessageEn: 'An optional update is available.',
        );
        return;
      }

      _pendingSettings = settings;
      _pendingDeviceId = deviceId;
      state = state.copyWith(systemSettings: settings);

      await _runStagesTwoToFive(
        repo: repo,
        settings: settings,
        deviceId: deviceId,
        generation: generation,
      );
    } on BootAuthRequiredException {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        progress: 0.18,
        stage: BootStage.authAndSanctions,
        gateStatus: BootGateStatus.authRequired,
        isOffline: false,
        statusMessageAr: 'يرجى تسجيل الدخول أو إنشاء حساب للمتابعة.',
        statusMessageEn: 'Please sign in or create an account to continue.',
        clearErrorDetails: true,
      );
    } on BootNetworkException catch (error) {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        gateStatus: BootGateStatus.networkError,
        isOffline: error.isOffline,
        statusMessageAr: 'تعذر الوصول إلى خوادم اللعبة.',
        statusMessageEn: 'Unable to reach game servers.',
        errorDetails: error.message,
      );
    } on Object catch (error) {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        gateStatus: BootGateStatus.networkError,
        isOffline: true,
        statusMessageAr: 'حدث خطأ غير متوقع أثناء فحص البوابة.',
        statusMessageEn: 'Unexpected error while checking boot gatekeeper.',
        errorDetails: error.toString(),
      );
    } finally {
      _isBootRunning = false;
    }
  }

  Future<void> skipOptionalUpdate() async {
    if (_isBootRunning || state.gateStatus != BootGateStatus.softUpdate) {
      return;
    }
    final BootRepository? repo = _repository;
    final SystemSettings? settings = _pendingSettings ?? state.systemSettings;
    final String? deviceId = _pendingDeviceId ?? state.deviceId;
    if (repo == null || settings == null || deviceId == null) {
      await retryBoot();
      return;
    }

    _optionalUpdateSkipped = true;
    _isBootRunning = true;
    final int generation = ++_bootGeneration;

    try {
      await _runStagesTwoToFive(
        repo: repo,
        settings: settings,
        deviceId: deviceId,
        generation: generation,
      );
    } on BootAuthRequiredException {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        progress: 0.18,
        stage: BootStage.authAndSanctions,
        gateStatus: BootGateStatus.authRequired,
        isOffline: false,
        statusMessageAr: 'يرجى تسجيل الدخول أو إنشاء حساب للمتابعة.',
        statusMessageEn: 'Please sign in or create an account to continue.',
        clearErrorDetails: true,
      );
    } on BootNetworkException catch (error) {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        gateStatus: BootGateStatus.networkError,
        isOffline: error.isOffline,
        statusMessageAr: 'تعذر إكمال تشغيل الخادم.',
        statusMessageEn: 'Unable to complete boot sequence.',
        errorDetails: error.message,
      );
    } on Object catch (error) {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        gateStatus: BootGateStatus.networkError,
        isOffline: true,
        statusMessageAr: 'تعذر إكمال تشغيل الخادم.',
        statusMessageEn: 'Unable to complete boot sequence.',
        errorDetails: error.toString(),
      );
    } finally {
      _isBootRunning = false;
    }
  }

  Future<void> retryBoot() async {
    if (_isBootRunning) {
      return;
    }
    _pendingSettings = null;
    _pendingDeviceId = null;
    state = state.copyWith(
      progress: 0.0,
      stage: BootStage.idle,
      gateStatus: BootGateStatus.loading,
      isOffline: false,
      liveKickTriggered: false,
      clearUpdateInfo: true,
      clearBanInfo: true,
      clearErrorDetails: true,
    );
    await startBoot();
  }

  Future<void> completeAuthAndResumeBoot() async {
    if (_isBootRunning) {
      return;
    }
    final BootRepository? repo = _repository;
    final SystemSettings? settings = _pendingSettings ?? state.systemSettings;
    final String? deviceId = _pendingDeviceId ?? state.deviceId;
    if (repo == null || settings == null || deviceId == null) {
      await retryBoot();
      return;
    }

    _isBootRunning = true;
    final int generation = ++_bootGeneration;

    try {
      await _runStagesTwoToFive(
        repo: repo,
        settings: settings,
        deviceId: deviceId,
        generation: generation,
      );
    } on BootAuthRequiredException {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        progress: 0.18,
        stage: BootStage.authAndSanctions,
        gateStatus: BootGateStatus.authRequired,
        isOffline: false,
        statusMessageAr: 'يرجى تسجيل الدخول أو إنشاء حساب للمتابعة.',
        statusMessageEn: 'Please sign in or create an account to continue.',
        clearErrorDetails: true,
      );
    } on BootNetworkException catch (error) {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        gateStatus: BootGateStatus.networkError,
        isOffline: error.isOffline,
        statusMessageAr: 'تعذر إكمال تشغيل الخادم.',
        statusMessageEn: 'Unable to complete boot sequence.',
        errorDetails: error.message,
      );
    } on Object catch (error) {
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      state = state.copyWith(
        gateStatus: BootGateStatus.networkError,
        isOffline: true,
        statusMessageAr: 'تعذر إكمال تشغيل الخادم.',
        statusMessageEn: 'Unable to complete boot sequence.',
        errorDetails: error.toString(),
      );
    } finally {
      _isBootRunning = false;
    }
  }

  void transitionToAuthRequired() {
    _bootGeneration++;
    _isBootRunning = false;
    _detachRealtimeListeners();
    state = state.copyWith(
      progress: 0.18,
      stage: BootStage.authAndSanctions,
      gateStatus: BootGateStatus.authRequired,
      isOffline: false,
      liveKickTriggered: false,
      clearPlayerProfile: true,
      clearUpdateInfo: true,
      clearBanInfo: true,
      clearErrorDetails: true,
      statusMessageAr: 'تم تسجيل الخروج. سجّل الدخول للمتابعة.',
      statusMessageEn: 'Signed out. Sign in to continue.',
    );
  }

  void applyServerProfile(PlayerProfile profile) {
    state = state.copyWith(playerProfile: profile);
  }

  Future<void> _runStagesTwoToFive({
    required BootRepository repo,
    required SystemSettings settings,
    required String deviceId,
    required int generation,
  }) async {
    state = state.copyWith(
      progress: 0.15,
      stage: BootStage.authAndSanctions,
      gateStatus: BootGateStatus.loading,
      systemSettings: settings,
      clearUpdateInfo: true,
      clearBanInfo: true,
      clearErrorDetails: true,
      statusMessageAr: 'جارٍ توثيق الجلسة وفحص حالة الحساب...',
      statusMessageEn: 'Authenticating session and checking sanctions...',
    );

    final String userId = await repo.ensureAuthenticatedUserId();
    if (!mounted || generation != _bootGeneration) {
      return;
    }
    state = state.copyWith(progress: 0.25);

    final List<PlayerSanction> sanctions = await repo.fetchActiveSanctions(
      userId: userId,
      deviceId: deviceId,
    );
    if (!mounted || generation != _bootGeneration) {
      return;
    }

    if (sanctions.isNotEmpty) {
      await _syncServerTimeBestEffort(repo);
      if (!mounted || generation != _bootGeneration) {
        return;
      }
      final DateTime nowUtc = _serverTimeSync.nowUtc;
      for (final PlayerSanction sanction in sanctions) {
        if (sanction.isBlockingAt(nowUtc)) {
          state = state.copyWith(
            progress: 0.35,
            stage: BootStage.authAndSanctions,
            gateStatus: BootGateStatus.banned,
            banInfo: BanGateInfo(
              sanction: sanction,
              accountId: userId,
              accountCode: _formatFallbackAccountCode(userId),
              deviceId: deviceId,
            ),
            statusMessageAr: 'تم إيقاف الحساب من الدخول إلى اللعبة.',
            statusMessageEn: 'This account is currently suspended.',
          );
          return;
        }
      }
    }

    state = state.copyWith(
      progress: 0.35,
      stage: BootStage.configSync,
      statusMessageAr: 'جارٍ مزامنة بيانات الإعدادات الحية...',
      statusMessageEn: 'Syncing live configuration version...',
    );

    final String? cachedConfigVersion =
        await _configCacheService.readActiveConfigVersion();
    if (!mounted || generation != _bootGeneration) {
      return;
    }
    state = state.copyWith(progress: 0.48);

    if (cachedConfigVersion != settings.activeConfigVersion) {
      await _configCacheService.writeActiveConfigVersion(
        settings.activeConfigVersion,
      );
      if (!mounted || generation != _bootGeneration) {
        return;
      }
    }

    state = state.copyWith(
      progress: 0.60,
      stage: BootStage.timeAndProfile,
      syncedConfigVersion: settings.activeConfigVersion,
      statusMessageAr: 'جارٍ مزامنة توقيت الخادم وملف الشركة...',
      statusMessageEn: 'Syncing server UTC time and player profile...',
    );

    final DateTime serverNowUtc = await repo.fetchServerNowUtc();
    _serverTimeSync.syncWithServerUtc(serverNowUtc);
    if (!mounted || generation != _bootGeneration) {
      return;
    }

    state = state.copyWith(progress: 0.72);

    final PlayerProfile profile = await repo.fetchOrCreatePlayerProfile(userId);
    if (!mounted || generation != _bootGeneration) {
      return;
    }

    state = state.copyWith(
      progress: 0.85,
      stage: BootStage.realtimeAndPreload,
      playerProfile: profile,
      statusMessageAr: 'جارٍ تفعيل الحماية اللحظية وقنوات المراقبة...',
      statusMessageEn: 'Activating live protection and realtime channels...',
    );

    await _attachRealtimeListeners(
      repo: repo,
      userId: userId,
      accountCode: profile.accountCode,
      deviceId: deviceId,
      generation: generation,
    );
    if (!mounted || generation != _bootGeneration) {
      return;
    }

    state = state.copyWith(
      progress: 1.0,
      stage: BootStage.ready,
      gateStatus: BootGateStatus.ready,
      statusMessageAr: 'اكتمل التحقق — جارٍ الدخول إلى المقر الرئيسي.',
      statusMessageEn: 'Verification complete — entering headquarters.',
    );
  }

  Future<void> _attachRealtimeListeners({
    required BootRepository repo,
    required String userId,
    required String accountCode,
    required String deviceId,
    required int generation,
  }) async {
    _settingsSubscription = repo.watchSystemSettings().listen(
      (SystemSettings updated) {
        if (!mounted || generation != _bootGeneration) {
          return;
        }
        if (updated.activeConfigVersion != state.syncedConfigVersion) {
          unawaited(
            _configCacheService.writeActiveConfigVersion(
              updated.activeConfigVersion,
            ),
          );
        }
        if (updated.isMaintenance && !updated.isDeviceWhitelisted(deviceId)) {
          unawaited(_syncServerTimeBestEffort(repo));
          state = state.copyWith(
            gateStatus: BootGateStatus.maintenance,
            liveKickTriggered: true,
            systemSettings: updated,
            syncedConfigVersion: updated.activeConfigVersion,
            statusMessageAr: 'تم تفعيل وضع الصيانة الفورية على الخادم.',
            statusMessageEn: 'Server maintenance has just been activated.',
          );
          return;
        }
        state = state.copyWith(
          systemSettings: updated,
          syncedConfigVersion: updated.activeConfigVersion,
        );
      },
      onError: (Object _) {},
    );

    _sanctionsSubscription = repo
        .watchPlayerSanctions(userId: userId, deviceId: deviceId)
        .listen(
      (PlayerSanction sanction) {
        if (!mounted || generation != _bootGeneration) {
          return;
        }
        if (sanction.isBlockingAt(_serverTimeSync.nowUtc)) {
          state = state.copyWith(
            gateStatus: BootGateStatus.banned,
            liveKickTriggered: true,
            banInfo: BanGateInfo(
              sanction: sanction,
              accountId: userId,
              accountCode: accountCode,
              deviceId: deviceId,
            ),
            statusMessageAr: 'تم إيقاف هذا الحساب بقرار فوري من الإدارة.',
            statusMessageEn: 'Account has been suspended in real time.',
          );
        }
      },
      onError: (Object _) {},
    );
  }

  Future<void> _syncServerTimeBestEffort(BootRepository repo) async {
    try {
      final DateTime serverNow = await repo.fetchServerNowUtc();
      _serverTimeSync.syncWithServerUtc(serverNow);
    } on Object {
      // Fallback to existing offset if time RPC is unreachable during outage.
    }
  }

  void _detachRealtimeListeners() {
    final StreamSubscription<SystemSettings>? settingsSub =
        _settingsSubscription;
    final StreamSubscription<PlayerSanction>? sanctionsSub =
        _sanctionsSubscription;
    _settingsSubscription = null;
    _sanctionsSubscription = null;

    if (settingsSub != null) {
      unawaited(settingsSub.cancel());
    }
    if (sanctionsSub != null) {
      unawaited(sanctionsSub.cancel());
    }
    final BootRepository? repo = _repository;
    if (repo != null) {
      unawaited(repo.disposeRealtime());
    }
  }

  static String _formatFallbackAccountCode(String userId) {
    final String clean = userId.trim();
    if (clean.isEmpty) {
      return 'KOM-0000';
    }
    final String shortId = clean.length >= 8 ? clean.substring(0, 8) : clean;
    return 'KOM-${shortId.toUpperCase()}';
  }

  @override
  void dispose() {
    _bootGeneration++;
    _detachRealtimeListeners();
    super.dispose();
  }
}

final StateNotifierProvider<BootController, BootState> bootControllerProvider =
    StateNotifierProvider<BootController, BootState>(
  (Ref ref) {
    final BootRepository? repo = ref.watch(bootRepositoryProvider);
    final bool backendConfigured = ref.watch(supabaseInitializedProvider) &&
        SupabaseConfig.isConfigured;

    return BootController(
      repository: repo,
      isBackendConfigured: backendConfigured,
      deviceIdentityService: ref.watch(deviceIdentityServiceProvider),
      appEnvironmentService: ref.watch(appEnvironmentServiceProvider),
      configCacheService: ref.watch(configCacheServiceProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
    );
  },
);
