import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class ConfigCacheService {
  Future<String?> readActiveConfigVersion();
  Future<void> writeActiveConfigVersion(String version);
}

class SharedPreferencesConfigCache implements ConfigCacheService {
  SharedPreferencesConfigCache({this._prefsFuture});

  static const String _configVersionKey = 'kom_active_config_version';
  static const String _configSyncedAtKey = 'kom_active_config_synced_at_utc';

  final Future<SharedPreferences>? _prefsFuture;

  Future<SharedPreferences> get _prefs =>
      _prefsFuture ?? SharedPreferences.getInstance();

  @override
  Future<String?> readActiveConfigVersion() async {
    final SharedPreferences prefs = await _prefs;
    return prefs.getString(_configVersionKey);
  }

  @override
  Future<void> writeActiveConfigVersion(String version) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_configVersionKey, version);
    await prefs.setString(
      _configSyncedAtKey,
      DateTime.now().toUtc().toIso8601String(),
    );
  }
}

final Provider<ConfigCacheService> configCacheServiceProvider =
    Provider<ConfigCacheService>(
  (Ref ref) => SharedPreferencesConfigCache(),
);
