import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GearActionException implements Exception {
  const GearActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class GearRepository {
  Future<GearSnapshot> loadAndEnsureInitialGear(String userId);
  Future<GearSnapshot> refreshGear(String userId);
  Future<GearSnapshot> updateProfileCosmetics({
    required String userId,
    required String avatarId,
    required String titleKey,
    required String frameKey,
  });
  Future<GearSnapshot> upgradeGear({
    required String userId,
    required GearSlot slot,
    required String idempotencyKey,
  });
  Future<GearSnapshot> toggleGearEquipped({
    required String userId,
    required GearSlot slot,
    required bool isEquipped,
  });
  Future<GearSnapshot> switchLoadout({
    required String userId,
    required GearLoadout loadout,
  });
  Future<GearSnapshot> socketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required int level,
    required String idempotencyKey,
  });
  Future<GearSnapshot> unsocketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required String idempotencyKey,
  });
  Future<GearSnapshot> mergeCrystals({
    required String userId,
    required CrystalColor color,
    required int fromLevel,
    required int mergeCount,
    required String idempotencyKey,
  });
  Stream<void> watchGearChanges(String userId);
  Future<void> disposeRealtime();
}

class SupabaseGearRepository implements GearRepository {
  SupabaseGearRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel? _gearChannel;
  StreamController<void>? _gearController;

  @override
  Future<GearSnapshot> loadAndEnsureInitialGear(String userId) async {
    return _guard(() async {
      final List<ExecutiveGearItem> existing = await _fetchGearItems(userId);
      if (existing.length < GearCatalog.allSlots.length) {
        await _tryInitializeGearRpc();
      }
      return refreshGear(userId);
    });
  }

  @override
  Future<GearSnapshot> refreshGear(String userId) async {
    return _guard(() async {
      final PlayerProfile profile = await _fetchProfile(userId);
      final List<ExecutiveGearItem> items = await _fetchGearItems(userId);
      final Map<String, int> crystals = await _fetchCrystalInventory(userId);
      items.sort((ExecutiveGearItem a, ExecutiveGearItem b) {
        return a.slot.index.compareTo(b.slot.index);
      });
      return GearSnapshot(
        profile: profile,
        items: items,
        activeLoadout: GearLoadout.fromKey(profile.activeGearLoadout),
        crystalInventory: crystals,
      );
    });
  }

  @override
  Future<GearSnapshot> updateProfileCosmetics({
    required String userId,
    required String avatarId,
    required String titleKey,
    required String frameKey,
  }) async {
    return _guard(() async {
      await _client.rpc<Object?>(
        'update_player_profile_cosmetics',
        params: <String, Object?>{
          'p_avatar_id': avatarId,
          'p_title_key': titleKey,
          'p_frame_key': frameKey,
        },
      );
      return refreshGear(userId);
    });
  }

  @override
  Future<GearSnapshot> upgradeGear({
    required String userId,
    required GearSlot slot,
    required String idempotencyKey,
  }) async {
    final String slotKey = GearCatalog.bySlot(slot).slotKey;
    return _guard(() async {
      final Object? response = await _client.rpc<Object?>(
        'upgrade_executive_gear',
        params: <String, Object?>{
          'p_slot': slotKey,
          'p_idempotency_key': idempotencyKey,
        },
      );

      if (response is Map<Object?, Object?> && response['success'] == false) {
        final Object? msg = response['message'] ?? response['error'];
        throw GearActionException(
          message: msg?.toString() ?? 'تعذر تطوير القطعة من الخادم.',
          isOffline: false,
        );
      }

      return refreshGear(userId);
    });
  }

  @override
  Future<GearSnapshot> toggleGearEquipped({
    required String userId,
    required GearSlot slot,
    required bool isEquipped,
  }) async {
    final String slotKey = GearCatalog.bySlot(slot).slotKey;
    return _guard(() async {
      await _client.rpc<Object?>(
        'toggle_gear_equipped',
        params: <String, Object?>{
          'p_slot': slotKey,
          'p_equipped': isEquipped,
        },
      );
      return refreshGear(userId);
    });
  }

  @override
  Future<GearSnapshot> switchLoadout({
    required String userId,
    required GearLoadout loadout,
  }) async {
    return _guard(() async {
      await _client.rpc<Object?>(
        'switch_gear_loadout',
        params: <String, Object?>{
          'p_loadout': loadout.key,
        },
      );
      return refreshGear(userId);
    });
  }

  @override
  Future<GearSnapshot> socketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required int level,
    required String idempotencyKey,
  }) async {
    final String slotKey = GearCatalog.bySlot(slot).slotKey;
    return _guard(() async {
      await _client.rpc<Object?>(
        'socket_gear_crystal',
        params: <String, Object?>{
          'p_slot': slotKey,
          'p_color': color.key,
          'p_level': level,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return refreshGear(userId);
    });
  }

  @override
  Future<GearSnapshot> unsocketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required String idempotencyKey,
  }) async {
    final String slotKey = GearCatalog.bySlot(slot).slotKey;
    return _guard(() async {
      await _client.rpc<Object?>(
        'unsocket_gear_crystal',
        params: <String, Object?>{
          'p_slot': slotKey,
          'p_color': color.key,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return refreshGear(userId);
    });
  }

  @override
  Future<GearSnapshot> mergeCrystals({
    required String userId,
    required CrystalColor color,
    required int fromLevel,
    required int mergeCount,
    required String idempotencyKey,
  }) async {
    return _guard(() async {
      await _client.rpc<Object?>(
        'merge_crystals',
        params: <String, Object?>{
          'p_color': color.key,
          'p_from_level': fromLevel,
          'p_merge_count': mergeCount,
          'p_idempotency_key': idempotencyKey,
        },
      );
      return refreshGear(userId);
    });
  }

  @override
  Stream<void> watchGearChanges(String userId) {
    unawaited(disposeRealtime());

    final StreamController<void> controller =
        StreamController<void>.broadcast();
    _gearController = controller;

    final RealtimeChannel channel = _client.channel('kom_player_gear_$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_gear',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .subscribe();

    _gearChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _gearChannel;
    final StreamController<void>? controller = _gearController;

    _gearChannel = null;
    _gearController = null;

    if (channel != null) {
      await _client.removeChannel(channel);
    }
    await controller?.close();
  }

  Future<void> _tryInitializeGearRpc() async {
    try {
      await _client.rpc<Object?>('initialize_player_gear');
    } on PostgrestException {
      // Allow graceful load of existing items if RPC is pending deployment.
    }
  }

  Future<List<ExecutiveGearItem>> _fetchGearItems(String userId) async {
    final List<Object?> rows = await _client
        .from('player_gear')
        .select()
        .eq('user_id', userId);

    final List<ExecutiveGearItem> items = <ExecutiveGearItem>[];
    for (final Object? row in rows) {
      if (row is Map<Object?, Object?>) {
        items.add(ExecutiveGearItem.fromJson(row));
      }
    }
    return items;
  }

  Future<Map<String, int>> _fetchCrystalInventory(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('player_bag_items')
          .select('item_key, quantity')
          .eq('user_id', userId)
          .like('item_key', 'crystal_%');

      final Map<String, int> out = <String, int>{};
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          final String? key = row['item_key']?.toString().trim().toLowerCase();
          final Object? qRaw = row['quantity'];
          final int qty = qRaw is num ? qRaw.toInt() : 0;
          if (key != null && key.isNotEmpty && qty > 0) {
            out[key] = qty;
          }
        }
      }
      return out;
    } on Object {
      return const <String, int>{};
    }
  }

  Future<PlayerProfile> _fetchProfile(String userId) async {
    Map<Object?, Object?>? row;
    try {
      row = await _client
          .from('player_profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
    } on PostgrestException {
      row = await _client
          .from('player_profiles')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
    }

    if (row == null) {
      throw const GearActionException(
        message: 'Player profile not found',
        isOffline: false,
      );
    }
    return PlayerProfile.fromJson(row);
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on GearActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw GearActionException(
        message: _translateError(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw GearActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw GearActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw GearActionException(message: error.toString(), isOffline: true);
    }
  }

  String _translateError(String raw) {
    if (raw.contains('INSUFFICIENT_CRYSTAL:')) {
      return 'لا تملك هذا الكريستال في الحقيبة حالياً.';
    }
    if (raw.contains('INSUFFICIENT_CRYSTALS_FOR_MERGE')) {
      return 'تحتاج إلى 3 كريستالات متطابقة للدمج والترقية.';
    }
    if (raw.contains('SOCKET_EMPTY')) {
      return 'هذا المنفذ فارغ بالفعل.';
    }
    if (raw.contains('INVALID_MERGE_LEVEL')) {
      return 'الحد الأقصى لدمج الكريستال هو المستوى 6.';
    }
    return raw;
  }
}

final Provider<GearRepository?> gearRepositoryProvider =
    Provider<GearRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseGearRepository(client);
  },
);
