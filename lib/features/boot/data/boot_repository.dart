import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_config.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/player_name_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BootNetworkException implements Exception {
  const BootNetworkException({
    required this.message,
    this.isOffline = true,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

class BootAuthRequiredException implements Exception {
  const BootAuthRequiredException();
}

abstract class BootRepository {
  Future<SystemSettings> fetchSystemSettings();
  Future<String> ensureAuthenticatedUserId();
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  });
  Future<DateTime> fetchServerNowUtc();
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId);
  Stream<SystemSettings> watchSystemSettings();
  Stream<PlayerSanction> watchPlayerSanctions({
    required String userId,
    required String deviceId,
  });
  Future<void> disposeRealtime();
}

class SupabaseBootRepository implements BootRepository {
  SupabaseBootRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel? _settingsChannel;
  RealtimeChannel? _sanctionsChannel;
  StreamController<SystemSettings>? _settingsController;
  StreamController<PlayerSanction>? _sanctionsController;

  @override
  Future<SystemSettings> fetchSystemSettings() async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('system_settings')
          .select()
          .limit(1)
          .maybeSingle();

      if (row == null) {
        throw const BootNetworkException(
          message: 'system_settings row not found',
          isOffline: false,
        );
      }
      return SystemSettings.fromJson(row);
    } on BootNetworkException {
      rethrow;
    } on PostgrestException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: true,
      );
    } on TimeoutException catch (error) {
      throw BootNetworkException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw BootNetworkException(
        message: error.toString(),
        isOffline: true,
      );
    }
  }

  @override
  Future<String> ensureAuthenticatedUserId() async {
    try {
      final Session? current = _client.auth.currentSession;
      if (current != null && !current.isExpired) {
        return current.user.id;
      }

      if (current != null && current.isExpired) {
        try {
          final AuthResponse refreshed = await _client.auth.refreshSession();
          final User? refreshedUser = refreshed.user;
          if (refreshedUser != null) {
            return refreshedUser.id;
          }
        } on AuthException {
          // Require interactive sign-in if the expired session cannot refresh.
        }
      }

      throw const BootAuthRequiredException();
    } on BootAuthRequiredException {
      rethrow;
    } on BootNetworkException {
      rethrow;
    } on AuthException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: true,
      );
    } on Object catch (error) {
      throw BootNetworkException(
        message: error.toString(),
        isOffline: true,
      );
    }
  }

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async {
    try {
      List<Object?> rows;
      try {
        rows = await _client
            .from('player_sanctions')
            .select()
            .or('user_id.eq.$userId,device_id.eq.$deviceId');
      } on PostgrestException {
        rows = await _client
            .from('player_sanctions')
            .select()
            .eq('user_id', userId);
      }

      final List<PlayerSanction> sanctions = <PlayerSanction>[];
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          sanctions.add(PlayerSanction.fromJson(item));
        }
      }
      return sanctions;
    } on PostgrestException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: true,
      );
    } on Object catch (error) {
      throw BootNetworkException(
        message: error.toString(),
        isOffline: true,
      );
    }
  }

  @override
  Future<DateTime> fetchServerNowUtc() async {
    for (final String fn in const <String>['server_now', 'get_server_time']) {
      try {
        final Object? result = await _client.rpc<Object?>(fn);
        final DateTime? parsed = _parseServerTimeValue(result);
        if (parsed != null) {
          return parsed;
        }
      } on PostgrestException {
        // Try next time source.
      } on Object {
        // Try next time source.
      }
    }

    final HttpClient httpClient = HttpClient();
    httpClient.connectionTimeout = const Duration(seconds: 6);
    try {
      final Uri uri = Uri.parse(SupabaseConfig.supabaseUrl);
      final HttpClientRequest request = await httpClient.headUrl(uri);
      final HttpClientResponse response = await request.close();
      await response.drain<void>();
      final String? dateHeader = response.headers.value(HttpHeaders.dateHeader);
      if (dateHeader != null && dateHeader.trim().isNotEmpty) {
        return HttpDate.parse(dateHeader).toUtc();
      }
      throw const BootNetworkException(
        message: 'Server UTC date header missing',
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: true,
      );
    } finally {
      httpClient.close(force: true);
    }
  }

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async {
    try {
      Map<Object?, Object?>? existing;
      try {
        existing = await _client
            .from('player_profiles')
            .select()
            .eq('id', userId)
            .maybeSingle();
      } on PostgrestException {
        existing = await _client
            .from('player_profiles')
            .select()
            .eq('user_id', userId)
            .maybeSingle();
      }

      if (existing != null) {
        return PlayerProfile.fromJson(existing);
      }

      final Object? rawMetaName =
          _client.auth.currentUser?.userMetadata?['company_name'];
      final String? cleanMeta = rawMetaName is String
          ? PlayerNameValidator.normalizeWhitespace(rawMetaName)
          : null;
      final String? companyName = cleanMeta != null &&
              PlayerNameValidator.validate(cleanMeta, isArabic: true) == null
          ? cleanMeta
          : null;
      final String? chosenAt =
          companyName != null ? DateTime.now().toUtc().toIso8601String() : null;

      Map<Object?, Object?> created;
      try {
        created = await _client
            .from('player_profiles')
            .insert(<String, Object?>{
              'id': userId,
              'company_name': ?companyName,
              'name_chosen_at': ?chosenAt,
            })
            .select()
            .single();
      } on PostgrestException {
        try {
          created = await _client
              .from('player_profiles')
              .insert(<String, Object?>{'id': userId})
              .select()
              .single();
        } on PostgrestException {
          created = await _client
              .from('player_profiles')
              .insert(<String, Object?>{'user_id': userId})
              .select()
              .single();
        }
      }

      return PlayerProfile.fromJson(created);
    } on PostgrestException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw BootNetworkException(
        message: error.message,
        isOffline: true,
      );
    } on Object catch (error) {
      throw BootNetworkException(
        message: error.toString(),
        isOffline: true,
      );
    }
  }

  @override
  Stream<SystemSettings> watchSystemSettings() {
    unawaited(_removeChannel(_settingsChannel));
    unawaited(_settingsController?.close());

    final StreamController<SystemSettings> controller =
        StreamController<SystemSettings>.broadcast();
    _settingsController = controller;

    final RealtimeChannel channel = _client.channel('kom_boot_system_settings');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'system_settings',
          callback: (PostgresChangePayload payload) {
            if (!controller.isClosed && payload.newRecord.isNotEmpty) {
              controller.add(SystemSettings.fromJson(payload.newRecord));
            }
          },
        )
        .subscribe();

    _settingsChannel = channel;
    return controller.stream;
  }

  @override
  Stream<PlayerSanction> watchPlayerSanctions({
    required String userId,
    required String deviceId,
  }) {
    unawaited(_removeChannel(_sanctionsChannel));
    unawaited(_sanctionsController?.close());

    final StreamController<PlayerSanction> controller =
        StreamController<PlayerSanction>.broadcast();
    _sanctionsController = controller;

    final RealtimeChannel channel = _client.channel(
      'kom_boot_sanctions_$userId',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_sanctions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (PostgresChangePayload payload) {
            if (!controller.isClosed && payload.newRecord.isNotEmpty) {
              controller.add(PlayerSanction.fromJson(payload.newRecord));
            }
          },
        )
        .subscribe();

    _sanctionsChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? settingsChannel = _settingsChannel;
    final RealtimeChannel? sanctionsChannel = _sanctionsChannel;
    final StreamController<SystemSettings>? settingsController =
        _settingsController;
    final StreamController<PlayerSanction>? sanctionsController =
        _sanctionsController;

    _settingsChannel = null;
    _sanctionsChannel = null;
    _settingsController = null;
    _sanctionsController = null;

    await _removeChannel(settingsChannel);
    await _removeChannel(sanctionsChannel);
    await settingsController?.close();
    await sanctionsController?.close();
  }

  Future<void> _removeChannel(RealtimeChannel? channel) async {
    if (channel != null) {
      await _client.removeChannel(channel);
    }
  }

  static DateTime? _parseServerTimeValue(Object? raw) {
    if (raw is String) {
      return DateTime.tryParse(raw.trim())?.toUtc();
    }
    if (raw is DateTime) {
      return raw.toUtc();
    }
    if (raw is Map<Object?, Object?>) {
      for (final String key in const <String>[
        'server_now',
        'now',
        'utc_now',
        'timestamp',
      ]) {
        final Object? nested = raw[key];
        if (nested is String) {
          final DateTime? parsed = DateTime.tryParse(nested.trim())?.toUtc();
          if (parsed != null) {
            return parsed;
          }
        }
      }
    }
    return null;
  }
}

final Provider<BootRepository?> bootRepositoryProvider =
    Provider<BootRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseBootRepository(client);
  },
);
