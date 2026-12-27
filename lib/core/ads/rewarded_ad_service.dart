import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/quests/application/daily_quests_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unity_ads_plugin/unity_ads_plugin.dart';

class MonetizationStatus {
  const MonetizationStatus({
    this.totalSpentUsd = 0,
    this.tier1Unlocked = false,
    this.tier1Claimed = false,
    this.tier2Unlocked = false,
    this.tier2Claimed = false,
    this.claimedCumulativeTiers = const <int>[],
    this.adsEnabled = true,
    this.adsUsedToday = 0,
    this.adsMaxDaily = 5,
    this.adCooldownRemainingSecs = 0,
    this.unityAndroidGameId = '',
    this.unityIosGameId = '',
    this.unityTestMode = true,
  });

  factory MonetizationStatus.fromJson(Map<String, dynamic> j) {
    return MonetizationStatus(
      totalSpentUsd: (j['total_spent_usd'] as num?)?.toDouble() ?? 0,
      tier1Unlocked: j['tier1_unlocked'] == true,
      tier1Claimed: j['tier1_claimed'] == true,
      tier2Unlocked: j['tier2_unlocked'] == true,
      tier2Claimed: j['tier2_claimed'] == true,
      claimedCumulativeTiers:
          ((j['claimed_cumulative_tiers'] as List<dynamic>?) ??
                  const <dynamic>[])
              .map((dynamic e) => (e as num?)?.toInt() ?? 0)
              .where((int e) => e > 0)
              .toList(),
      adsEnabled: j['ads_enabled'] != false,
      adsUsedToday: (j['ads_used_today'] as num?)?.toInt() ?? 0,
      adsMaxDaily: (j['ads_max_daily'] as num?)?.toInt() ?? 5,
      adCooldownRemainingSecs:
          (j['ad_cooldown_remaining_secs'] as num?)?.toInt() ?? 0,
      unityAndroidGameId: (j['unity_android_game_id'] ?? '').toString(),
      unityIosGameId: (j['unity_ios_game_id'] ?? '').toString(),
      unityTestMode: j['unity_test_mode'] != false,
    );
  }

  final double totalSpentUsd;
  final bool tier1Unlocked;
  final bool tier1Claimed;
  final bool tier2Unlocked;
  final bool tier2Claimed;
  final List<int> claimedCumulativeTiers;
  final bool adsEnabled;
  final int adsUsedToday;
  final int adsMaxDaily;
  final int adCooldownRemainingSecs;
  final String unityAndroidGameId;
  final String unityIosGameId;
  final bool unityTestMode;

  bool get allFirstRechargeClaimed => tier1Claimed && tier2Claimed;
  bool get hasClaimableFirstRecharge =>
      (tier1Unlocked && !tier1Claimed) || (tier2Unlocked && !tier2Claimed);
  int get adsRemaining => (adsMaxDaily - adsUsedToday).clamp(0, adsMaxDaily);
}

class MonetizationState {
  const MonetizationState({
    this.status = const MonetizationStatus(),
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final MonetizationStatus status;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? feedbackMessage;

  MonetizationState copyWith({
    MonetizationStatus? status,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return MonetizationState(
      status: status ?? this.status,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearMessages ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

class MonetizationController extends Notifier<MonetizationState> {
  static const String _defaultAndroidGameId = '800561291';
  static const String _defaultIosGameId = '800561296';
  static const String _androidPlacementId = 'Rewarded_Android';
  static const String _iosPlacementId = 'Rewarded_iOS';

  bool _unityInitialized = false;
  bool _adPreloaded = false;
  String? _initializedGameId;
  bool? _initializedTestMode;

  @override
  MonetizationState build() => const MonetizationState();

  bool get _isMobileUnitySupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  String _activeGameId(MonetizationStatus s) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return s.unityIosGameId.trim().isNotEmpty
          ? s.unityIosGameId.trim()
          : _defaultIosGameId;
    }
    return s.unityAndroidGameId.trim().isNotEmpty
        ? s.unityAndroidGameId.trim()
        : _defaultAndroidGameId;
  }

  String get _activePlacementId =>
      defaultTargetPlatform == TargetPlatform.iOS
          ? _iosPlacementId
          : _androidPlacementId;

  SupabaseClient? _safeClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _ensureUnityInitialized(MonetizationStatus s) async {
    if (!_isMobileUnitySupported) return false;
    final String gameId = _activeGameId(s);
    if (gameId.isEmpty) return false;
    if (_unityInitialized &&
        _initializedGameId == gameId &&
        _initializedTestMode == s.unityTestMode) {
      return true;
    }

    final Completer<bool> completer = Completer<bool>();
    try {
      await UnityAds.init(
        gameId: gameId,
        testMode: s.unityTestMode,
        onComplete: () {
          _unityInitialized = true;
          _initializedGameId = gameId;
          _initializedTestMode = s.unityTestMode;
          if (!completer.isCompleted) completer.complete(true);
        },
        onFailed: (UnityAdsInitializationError error, String message) {
          debugPrint('UnityAds init failed ($error): $message');
          if (!completer.isCompleted) completer.complete(false);
        },
      );
    } catch (e) {
      debugPrint('UnityAds init exception: $e');
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => _unityInitialized,
    );
  }

  Future<bool> _loadUnityRewardedAd() async {
    if (!_isMobileUnitySupported || !_unityInitialized) return false;
    if (_adPreloaded) return true;

    final Completer<bool> completer = Completer<bool>();
    try {
      await UnityAds.load(
        placementId: _activePlacementId,
        onComplete: (String placementId) {
          _adPreloaded = true;
          if (!completer.isCompleted) completer.complete(true);
        },
        onFailed: (String placementId, UnityAdsLoadError error, String msg) {
          _adPreloaded = false;
          debugPrint('UnityAds load failed ($placementId, $error): $msg');
          if (!completer.isCompleted) completer.complete(false);
        },
      );
    } catch (e) {
      _adPreloaded = false;
      debugPrint('UnityAds load exception: $e');
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => _adPreloaded,
    );
  }

  Future<void> _preloadUnityAdBestEffort(MonetizationStatus s) async {
    if (!_isMobileUnitySupported || !s.adsEnabled) return;
    final bool ok = await _ensureUnityInitialized(s);
    if (ok && !_adPreloaded) {
      await _loadUnityRewardedAd();
    }
  }

  Future<void> refresh() async {
    final SupabaseClient? client = _safeClient();
    if (client == null || client.auth.currentUser == null) return;
    state = state.copyWith(isLoading: true);
    try {
      final dynamic res = await client.rpc<dynamic>('get_monetization_status');
      if (res is Map<String, dynamic>) {
        final MonetizationStatus parsed = MonetizationStatus.fromJson(res);
        state = state.copyWith(
          status: parsed,
          isLoading: false,
        );
        unawaited(_preloadUnityAdBestEffort(parsed));
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<String> claimCumulativeTier(int tierUsd) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return 'غير متصل بالسيرفر حالياً.';
    state = state.copyWith(isSubmitting: true, clearMessages: true);
    try {
      final dynamic res = await client.rpc<dynamic>(
        'claim_cumulative_topup_tier',
        params: <String, dynamic>{'p_tier_usd': tierUsd},
      );
      await refresh();
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      final int gold =
          res is Map ? ((res['bullion_awarded'] as num?)?.toInt() ?? 0) : 0;
      final String msg =
          '🎁 تم استلام مكافأة الشحن التراكمي (\$$tierUsd) بنجاح! (+$gold ذهب وهدايا)';
      state = state.copyWith(isSubmitting: false, feedbackMessage: msg);
      return msg;
    } catch (e) {
      final String err = _cleanErr(e);
      state = state.copyWith(isSubmitting: false, errorMessage: err);
      return err;
    }
  }

  Future<String> claimFirstRecharge(int tier) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return 'غير متصل بالسيرفر حالياً.';
    state = state.copyWith(isSubmitting: true, clearMessages: true);
    try {
      await client.rpc<dynamic>(
        'claim_first_recharge_tier',
        params: <String, dynamic>{'p_tier': tier},
      );
      await refresh();
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      final String msg = tier == 1
          ? '🎁 تم استلام هدية الشحن الأول بنجاح! (+300 ذهب، 15 شظية، 3 مفاتيح، درع 24س)'
          : '👑 تم استلام هدية الشحن الملكي بنجاح! (+1,000 ذهب، 40 شظية، 10 مفاتيح، 5 كتب مهارة)';
      state = state.copyWith(isSubmitting: false, feedbackMessage: msg);
      return msg;
    } catch (e) {
      final String err = _cleanErr(e);
      state = state.copyWith(isSubmitting: false, errorMessage: err);
      return err;
    }
  }

  /// Displays an opt-in Unity Ads Rewarded Video on Android/iOS (falling back
  /// to an interactive sponsor countdown on desktop/web) and credits the
  /// server-authoritative reward (+30 Bullion + 1x 15m Speedup + 50K Cash).
  Future<String> watchRewardedAdAndClaim(BuildContext context) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) return 'غير متصل بالسيرفر حالياً.';

    if (!state.status.adsEnabled) {
      return 'الإعلانات المجانية متوقفة مؤقتاً من الإدارة.';
    }
    if (state.status.adsRemaining <= 0) {
      return 'لقد استنفدت الحد اليومي للإعلانات (5/5). يعاد التحديث منتصف الليل UTC.';
    }

    bool completed = false;
    if (_isMobileUnitySupported) {
      state = state.copyWith(isSubmitting: true, clearMessages: true);
      final bool initOk = await _ensureUnityInitialized(state.status);
      if (!initOk) {
        state = state.copyWith(isSubmitting: false);
        return 'تعذر تهيئة خدمة إعلانات Unity Ads حالياً. تأكد من اتصالك بالإنترنت وحاول مجدداً.';
      }
      final bool loaded = await _loadUnityRewardedAd();
      if (!loaded) {
        state = state.copyWith(isSubmitting: false);
        return 'لا يوجد إعلان متاح للعرض حالياً، يرجى المحاولة بعد قليل.';
      }

      final Completer<bool> showCompleter = Completer<bool>();
      _adPreloaded = false;
      try {
        await UnityAds.showVideoAd(
          placementId: _activePlacementId,
          serverId: client.auth.currentUser?.id,
          onComplete: (String placementId) {
            if (!showCompleter.isCompleted) showCompleter.complete(true);
          },
          onSkipped: (String placementId) {
            if (!showCompleter.isCompleted) showCompleter.complete(false);
          },
          onFailed: (String placementId, UnityAdsShowError error, String msg) {
            debugPrint('UnityAds show failed ($placementId, $error): $msg');
            if (!showCompleter.isCompleted) showCompleter.complete(false);
          },
        );
      } catch (e) {
        debugPrint('UnityAds show exception: $e');
        if (!showCompleter.isCompleted) showCompleter.complete(false);
      }

      completed = await showCompleter.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () => false,
      );
      unawaited(_preloadUnityAdBestEffort(state.status));
      if (!completed) {
        state = state.copyWith(isSubmitting: false);
        return 'تم تخطي الإعلان أو لم يكتمل العرض — أكمل الفيديو لاستلام المكافأة.';
      }
    } else {
      final bool? dialogDone = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext _) => _RewardedAdCountdownDialog(
          isArabic: Localizations.localeOf(context).languageCode == 'ar',
        ),
      );
      completed = dialogDone == true;
      if (!completed) {
        return 'تم إلغاء مشاهدة الإعلان قبل اكتمال المكافأة.';
      }
    }

    state = state.copyWith(isSubmitting: true, clearMessages: true);
    try {
      await client.rpc<dynamic>('claim_rewarded_ad_bonus');
      await refresh();
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      unawaited(ref.read(dailyQuestsProvider.notifier).refresh());
      const String msg =
          '🎬 تم استلام مكافأة الإعلان: +30 ذهب، 1× مسرّع 15د، و50K كاش!';
      state = state.copyWith(isSubmitting: false, feedbackMessage: msg);
      return msg;
    } catch (e) {
      final String err = _cleanErr(e);
      state = state.copyWith(isSubmitting: false, errorMessage: err);
      return err;
    }
  }

  String _cleanErr(Object e) {
    if (e is PostgrestException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }
}

final NotifierProvider<MonetizationController, MonetizationState>
    monetizationProvider =
    NotifierProvider<MonetizationController, MonetizationState>(
  MonetizationController.new,
);

class _RewardedAdCountdownDialog extends StatefulWidget {
  const _RewardedAdCountdownDialog({required this.isArabic});

  final bool isArabic;

  @override
  State<_RewardedAdCountdownDialog> createState() =>
      _RewardedAdCountdownDialogState();
}

class _RewardedAdCountdownDialogState
    extends State<_RewardedAdCountdownDialog> {
  int _secondsLeft = 10;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = widget.isArabic;
    final bool done = _secondsLeft == 0;
    return AlertDialog(
      backgroundColor: const Color(0xFF101827),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.goldBright, width: 1.5),
      ),
      title: Row(
        children: <Widget>[
          const Icon(LucideIcons.clapperboard, color: AppColors.goldBright),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isAr ? 'مكافأة الإعلان المجاني' : 'Free Rewarded Ad',
              style: const TextStyle(
                color: AppColors.goldBright,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFF281F0E), Color(0xFF121824)],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.goldPrimary.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              children: <Widget>[
                const Icon(
                  LucideIcons.crown,
                  color: AppColors.goldBright,
                  size: 36,
                ),
                const SizedBox(height: 8),
                Text(
                  isAr
                      ? 'إمبراطورية العرب — مكافأة القادة'
                      : 'Arab Empire — Commander Reward',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isAr
                      ? '+30 سبائك ذهب  •  1× مسرّع 15د  •  50K كاش'
                      : '+30 Bullion  •  1x 15m Speedup  •  50K Cash',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            done
                ? (isAr
                    ? 'اكتمل العرض! اضغط لاستلام المكافأة الآن.'
                    : 'Reward ready! Tap Claim now.')
                : (isAr
                    ? 'استلام المكافأة خلال $_secondsLeft ثانية...'
                    : 'Reward available in ${_secondsLeft}s...'),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(isAr ? 'إلغاء' : 'Cancel'),
        ),
        ElevatedButton(
          onPressed: done ? () => Navigator.of(context).pop(true) : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.goldPrimary,
            foregroundColor: const Color(0xFF120E06),
          ),
          child: Text(
            done
                ? (isAr ? 'استلام المكافأة 🎁' : 'Claim Reward 🎁')
                : '$_secondsLeft s',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}
