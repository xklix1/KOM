import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WorldMapActionException implements Exception {
  const WorldMapActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class WorldMapRepository {
  Future<WorldMapTile> ensurePlayerMapHq();

  Future<List<WorldMapTile>> fetchViewportTiles(MapViewportBounds bounds);

  Future<List<WorldMapBookmark>> fetchBookmarks(String userId);

  Future<WorldMapBookmark> saveBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'favorite',
  });

  Future<void> deleteBookmark({required int x, required int y});

  Stream<WorldMapTile> watchTileUpdates();

  Future<void> disposeRealtime();
}

abstract interface class RelocatableWorldMapRepository {
  Future<WorldMapTile> relocateCity({
    required int targetX,
    required int targetY,
    required String idempotencyKey,
    int? maxBullionCost,
  });
}

abstract interface class SearchableWorldMapRepository {
  Future<WorldMapTile?> searchNearestTile({
    required WorldTileType targetType,
    int minLevel = 1,
    required MapCoord origin,
  });
}

class SupabaseWorldMapRepository
    implements
        WorldMapRepository,
        RelocatableWorldMapRepository,
        SearchableWorldMapRepository {
  SupabaseWorldMapRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel? _tilesChannel;
  StreamController<WorldMapTile>? _tilesController;

  @override
  Future<WorldMapTile> ensurePlayerMapHq() async {
    try {
      final Object? response = await _client.rpc<Object?>('ensure_player_map_hq');
      if (response is Map<Object?, Object?>) {
        return WorldMapTile.fromJson(response);
      }
      throw const WorldMapActionException(
        message: 'استجابة غير متوقعة أثناء تحديد موقع المقر على الخريطة.',
        isOffline: false,
      );
    } on WorldMapActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw WorldMapActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw WorldMapActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<List<WorldMapTile>> fetchViewportTiles(
    MapViewportBounds bounds,
  ) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'get_world_map_viewport',
        params: <String, Object?>{
          'p_min_x': bounds.minX,
          'p_max_x': bounds.maxX,
          'p_min_y': bounds.minY,
          'p_max_y': bounds.maxY,
        },
      );

      if (response is Map<Object?, Object?>) {
        final Object? tilesRaw = response['tiles'];
        if (tilesRaw is List<Object?>) {
          final List<WorldMapTile> parsed = <WorldMapTile>[];
          for (final Object? item in tilesRaw) {
            if (item is Map<Object?, Object?>) {
              parsed.add(WorldMapTile.fromJson(item));
            }
          }
          return parsed;
        }
      }
      return const <WorldMapTile>[];
    } on PostgrestException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw WorldMapActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw WorldMapActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<List<WorldMapBookmark>> fetchBookmarks(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('world_map_bookmarks')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      final List<WorldMapBookmark> result = <WorldMapBookmark>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          result.add(WorldMapBookmark.fromJson(row));
        }
      }
      return result;
    } on PostgrestException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw WorldMapActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<WorldMapBookmark> saveBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'favorite',
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'save_map_bookmark',
        params: <String, Object?>{
          'p_x': x,
          'p_y': y,
          'p_label': label,
          'p_category': category,
        },
      );
      if (response is Map<Object?, Object?>) {
        return WorldMapBookmark.fromJson(response);
      }
      throw const WorldMapActionException(
        message: 'تعذر حفظ الإشارة المرجعية.',
        isOffline: false,
      );
    } on WorldMapActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw WorldMapActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<WorldMapTile> relocateCity({
    required int targetX,
    required int targetY,
    required String idempotencyKey,
    int? maxBullionCost,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'relocate_city',
        params: <String, Object?>{
          'p_target_x': targetX,
          'p_target_y': targetY,
          'p_idempotency_key': idempotencyKey,
          'p_max_bullion_cost': ?maxBullionCost,
        },
      );
      if (response is Map<Object?, Object?>) {
        final Object? tileObj = response['tile'];
        if (tileObj is Map<Object?, Object?>) {
          return WorldMapTile.fromJson(tileObj);
        }
      }
      return WorldMapTile(
        x: targetX,
        y: targetY,
        tileType: WorldTileType.playerHq,
      );
    } on WorldMapActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw WorldMapActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw WorldMapActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<void> deleteBookmark({required int x, required int y}) async {
    try {
      await _client.rpc<Object?>(
        'delete_map_bookmark',
        params: <String, Object?>{'p_x': x, 'p_y': y},
      );
    } on PostgrestException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw WorldMapActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<WorldMapTile?> searchNearestTile({
    required WorldTileType targetType,
    int minLevel = 1,
    required MapCoord origin,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'search_world_map_tile',
        params: <String, Object?>{
          'p_tile_type': targetType.key,
          'p_min_level': minLevel,
          'p_origin_x': origin.x,
          'p_origin_y': origin.y,
        },
      );
      if (response is Map<Object?, Object?> && response.isNotEmpty) {
        return WorldMapTile.fromJson(response);
      }
      return null;
    } on PostgrestException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw WorldMapActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw WorldMapActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw WorldMapActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Stream<WorldMapTile> watchTileUpdates() {
    unawaited(disposeRealtime());

    final StreamController<WorldMapTile> controller =
        StreamController<WorldMapTile>.broadcast();
    _tilesController = controller;

    final RealtimeChannel channel = _client.channel('kom_world_map_live');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'world_map_tiles',
          callback: (PostgresChangePayload payload) {
            if (controller.isClosed) {
              return;
            }
            if (payload.eventType == PostgresChangeEvent.delete) {
              final Object? rawX = payload.oldRecord['x'];
              final Object? rawY = payload.oldRecord['y'];
              final int? x = rawX is int
                  ? rawX
                  : (rawX is num
                      ? rawX.toInt()
                      : int.tryParse(rawX?.toString() ?? ''));
              final int? y = rawY is int
                  ? rawY
                  : (rawY is num
                      ? rawY.toInt()
                      : int.tryParse(rawY?.toString() ?? ''));
              if (x != null && y != null) {
                controller.add(WorldMapTile.emptyAt(x, y));
              }
              return;
            }
            if (payload.newRecord.isEmpty) {
              return;
            }
            controller.add(WorldMapTile.fromJson(payload.newRecord));
          },
        )
        .subscribe();

    _tilesChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _tilesChannel;
    final StreamController<WorldMapTile>? controller = _tilesController;

    _tilesChannel = null;
    _tilesController = null;

    if (channel != null) {
      await _client.removeChannel(channel);
    }
    await controller?.close();
  }
}

final Provider<WorldMapRepository?> worldMapRepositoryProvider =
    Provider<WorldMapRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseWorldMapRepository(client);
  },
);
