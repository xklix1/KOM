import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/audio/sound_service.dart';

/// Zero-dependency native local notifications & tactical audio alerts
/// backed by Android AlarmManager/NotificationManager & iOS UNUserNotificationCenter.
final class LocalNotificationService {
  LocalNotificationService._();

  static const MethodChannel _channel =
      MethodChannel('com.kom.kom/notifications');

  static bool _permissionRequested = false;
  static final Set<String> _alertedAttackMarchIds = <String>{};

  /// Deterministic FNV-1a 32-bit hash so notification IDs remain identical
  /// across app restarts (unlike Dart's salted String.hashCode).
  static int _stableId(int base, int modulo, String key) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < key.length; i++) {
      hash ^= key.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return base + (hash % modulo);
  }

  static bool get _isSupportedPlatform {
    if (kIsWeb) {
      return false;
    }
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static Future<void> requestPermissionOnce() async {
    if (_permissionRequested || !_isSupportedPlatform) {
      return;
    }
    _permissionRequested = true;
    try {
      await _channel.invokeMethod<bool>('requestPermission');
    } on Object {
      // Safe no-op in tests or unsupported environments.
    }
  }

  static Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required Duration delay,
  }) async {
    if (!_isSupportedPlatform || delay.inSeconds < 5) {
      return;
    }
    await requestPermissionOnce();
    try {
      await _channel.invokeMethod<bool>('schedule', <String, Object?>{
        'id': id,
        'title': title,
        'body': body,
        'delaySeconds': delay.inSeconds,
      });
    } on Object {
      // Safe no-op in tests or unsupported environments.
    }
  }

  static Future<void> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_isSupportedPlatform) {
      return;
    }
    await requestPermissionOnce();
    try {
      await _channel.invokeMethod<bool>('showNow', <String, Object?>{
        'id': id,
        'title': title,
        'body': body,
      });
    } on Object {
      // Safe no-op in tests or unsupported environments.
    }
  }

  static Future<void> cancel(int id) async {
    if (!_isSupportedPlatform) {
      return;
    }
    try {
      await _channel.invokeMethod<bool>('cancel', <String, Object?>{'id': id});
    } on Object {
      // Safe no-op.
    }
  }

  static void scheduleBuildingUpgrade({
    required String buildingKey,
    required String buildingNameAr,
    required DateTime? endsAtUtc,
    required DateTime nowUtc,
  }) {
    if (endsAtUtc == null) {
      return;
    }
    final Duration delay = endsAtUtc.difference(nowUtc);
    if (delay.inSeconds < 5) {
      return;
    }
    final int id = _stableId(2000, 500, buildingKey);
    unawaited(
      schedule(
        id: id,
        title: 'اكتمل البناء',
        body: 'انتهى تطوير $buildingNameAr في مدينتك بنجاح.',
        delay: delay,
      ),
    );
  }

  static void scheduleResearchComplete({
    required String techKey,
    required String techNameAr,
    required DateTime? endsAtUtc,
    required DateTime nowUtc,
  }) {
    if (endsAtUtc == null) {
      return;
    }
    final Duration delay = endsAtUtc.difference(nowUtc);
    if (delay.inSeconds < 5) {
      return;
    }
    final int id = _stableId(3000, 500, techKey);
    unawaited(
      schedule(
        id: id,
        title: 'اكتمل البحث العلمي',
        body: 'أصبح بحث "$techNameAr" جاهزاً الآن في مركز الأبحاث.',
        delay: delay,
      ),
    );
  }

  static void scheduleTrainingComplete({
    required String unitKey,
    required String unitNameAr,
    required DateTime? endsAtUtc,
    required DateTime nowUtc,
  }) {
    final int id = _stableId(4000, 500, unitKey);
    if (endsAtUtc == null) {
      unawaited(cancel(id));
      return;
    }
    final Duration delay = endsAtUtc.difference(nowUtc);
    if (delay.inSeconds < 5) {
      unawaited(cancel(id));
      return;
    }
    unawaited(
      schedule(
        id: id,
        title: 'اكتمل التجنيد',
        body: 'قوات $unitNameAr الجديدة جاهزة في ثكنات المدينة.',
        delay: delay,
      ),
    );
  }

  static void scheduleGatheringComplete({
    required String marchId,
    required String targetLabel,
    required DateTime? endsAtUtc,
    required DateTime nowUtc,
  }) {
    final int id = _stableId(5000, 900, marchId);
    if (endsAtUtc == null) {
      unawaited(cancel(id));
      return;
    }
    final Duration delay = endsAtUtc.difference(nowUtc);
    if (delay.inSeconds < 5) {
      unawaited(cancel(id));
      return;
    }
    unawaited(
      schedule(
        id: id,
        title: 'انتهى جمع الموارد',
        body: 'أنهت حملتك الاستخراج من $targetLabel وهي في طريق العودة.',
        delay: delay,
      ),
    );
  }

  static void cancelGatheringComplete(String marchId) {
    final int id = _stableId(5000, 900, marchId);
    unawaited(cancel(id));
  }

  static void alertIncomingAttack({
    required String marchId,
    required String attackerName,
  }) {
    if (!_alertedAttackMarchIds.add(marchId)) {
      return;
    }
    unawaited(SoundService.play(KomSfx.battle));
    final int id = _stableId(6000, 900, marchId);
    unawaited(
      showNow(
        id: id,
        title: 'تحذير هجوم قادم!',
        body: 'حملة معادية من القائد $attackerName تتجه نحو مدينتك الآن!',
      ),
    );
  }
}
