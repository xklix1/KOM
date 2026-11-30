import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum KomSfx {
  click('audio/click.wav'),
  upgrade('audio/upgrade.wav'),
  train('audio/train.wav'),
  march('audio/march.wav'),
  battle('audio/battle.wav'),
  summon('audio/summon.wav'),
  collect('audio/collect.wav');

  const KomSfx(this.assetPath);

  final String assetPath;
}

class SoundService {
  SoundService._();

  static const String prefsKey = 'kom_sfx_enabled';
  static bool _enabled = true;
  static final Map<KomSfx, DateTime> _lastPlayedAt = <KomSfx, DateTime>{};

  static bool get isEnabled => _enabled;

  static void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  static Future<void> play(KomSfx sfx) async {
    if (!_enabled) {
      return;
    }
    final DateTime now = DateTime.now();
    final DateTime? prev = _lastPlayedAt[sfx];
    if (prev != null && now.difference(prev).inMilliseconds < 80) {
      return;
    }
    _lastPlayedAt[sfx] = now;
    try {
      final AudioPlayer player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.release);
      await player.play(AssetSource(sfx.assetPath), volume: 0.85);
      player.onPlayerComplete.first
          .then((_) => player.dispose())
          .catchError((_) {});
    } on MissingPluginException {
      // Headless widget/unit tests have no platform audio channel.
    } on PlatformException {
      // Ignore platform audio playback failures gracefully.
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SoundService.play(${sfx.name}) skipped: $e');
      }
    }
  }
}

class SoundSettingsNotifier extends StateNotifier<bool> {
  SoundSettingsNotifier() : super(true) {
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final bool saved = prefs.getBool(SoundService.prefsKey) ?? true;
      SoundService.setEnabled(saved);
      if (mounted) {
        state = saved;
      }
    } on MissingPluginException {
      // Headless tests default to enabled without SharedPreferences channel.
    } catch (_) {}
  }

  Future<void> setSfxEnabled(bool enabled) async {
    SoundService.setEnabled(enabled);
    if (mounted) {
      state = enabled;
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(SoundService.prefsKey, enabled);
    } on MissingPluginException {
      // Safe no-op in headless tests.
    } catch (_) {}
  }

  Future<void> toggle() => setSfxEnabled(!state);
}

final StateNotifierProvider<SoundSettingsNotifier, bool>
    soundEnabledProvider = StateNotifierProvider<SoundSettingsNotifier, bool>(
  (Ref ref) => SoundSettingsNotifier(),
);
