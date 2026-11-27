import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/space/domain/space_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class SpaceRepository {
  Future<SpaceHubSnapshot> syncSpaceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
  });

  Future<SpaceHubSnapshot> activateSpaceHub({
    required String userId,
    required String stationName,
    required String idempotencyKey,
  });

  Future<SpaceHubSnapshot> upgradeFacility({
    required String facilityKey,
    required String idempotencyKey,
  });

  Future<SpaceHubSnapshot> buySpacecraft({
    required String craftKey,
    required String idempotencyKey,
  });

  Future<SpaceHubSnapshot> launchMission({
    required String craftId,
    required String planetKey,
    required String idempotencyKey,
  });

  Future<SpaceHubSnapshot> speedupMission({
    required String craftId,
    required String idempotencyKey,
  });

  Future<SpaceHubSnapshot> claimMission({
    required String craftId,
    required String idempotencyKey,
  });

  Future<SpaceHubSnapshot> sellResource({
    required String resourceKey,
    required int quantity,
    required String idempotencyKey,
  });

  Future<SpaceHubSnapshot> hireManager({
    required String managerKey,
    required String idempotencyKey,
  });
}

class SupabaseSpaceRepository implements SpaceRepository {
  const SupabaseSpaceRepository(this._client);

  final SupabaseClient? _client;

  SupabaseClient _requireClient() {
    final SupabaseClient? client = _client;
    if (client == null) {
      throw StateError('Supabase client is not initialized.');
    }
    return client;
  }

  @override
  Future<SpaceHubSnapshot> syncSpaceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc('sync_space_hub');
    return _snapshotFromRpc(
      raw,
      fallbackUserId: userId,
      fallbackProfile: fallbackProfile,
    );
  }

  @override
  Future<SpaceHubSnapshot> activateSpaceHub({
    required String userId,
    required String stationName,
    required String idempotencyKey,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc(
      'activate_space_hub',
      params: <String, Object?>{
        'p_station_name': stationName,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw, fallbackUserId: userId);
  }

  @override
  Future<SpaceHubSnapshot> upgradeFacility({
    required String facilityKey,
    required String idempotencyKey,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc(
      'upgrade_space_facility',
      params: <String, Object?>{
        'p_facility_key': facilityKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  @override
  Future<SpaceHubSnapshot> buySpacecraft({
    required String craftKey,
    required String idempotencyKey,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc(
      'buy_spacecraft',
      params: <String, Object?>{
        'p_craft_key': craftKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  @override
  Future<SpaceHubSnapshot> launchMission({
    required String craftId,
    required String planetKey,
    required String idempotencyKey,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc(
      'launch_space_mission',
      params: <String, Object?>{
        'p_craft_id': craftId,
        'p_planet_key': planetKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  @override
  Future<SpaceHubSnapshot> speedupMission({
    required String craftId,
    required String idempotencyKey,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc(
      'speedup_space_mission',
      params: <String, Object?>{
        'p_craft_id': craftId,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  @override
  Future<SpaceHubSnapshot> claimMission({
    required String craftId,
    required String idempotencyKey,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc(
      'claim_space_mission',
      params: <String, Object?>{
        'p_craft_id': craftId,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  @override
  Future<SpaceHubSnapshot> sellResource({
    required String resourceKey,
    required int quantity,
    required String idempotencyKey,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc(
      'sell_space_resource',
      params: <String, Object?>{
        'p_resource_key': resourceKey,
        'p_quantity': quantity,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  @override
  Future<SpaceHubSnapshot> hireManager({
    required String managerKey,
    required String idempotencyKey,
  }) async {
    final SupabaseClient client = _requireClient();
    final Object? raw = await client.rpc(
      'hire_space_manager',
      params: <String, Object?>{
        'p_manager_key': managerKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  SpaceHubSnapshot _snapshotFromRpc(
    Object? raw, {
    String fallbackUserId = '',
    PlayerProfile? fallbackProfile,
  }) {
    final Map<String, Object?> map = raw is Map<Object?, Object?>
        ? Map<String, Object?>.from(raw)
        : <String, Object?>{};

    final DateTime serverNow =
        DateTime.tryParse((map['server_now_utc'] as String?) ?? '')?.toUtc() ??
            DateTime.now().toUtc();

    final Object? rawStation = map['station'];
    final PlayerSpaceStation station = rawStation is Map<Object?, Object?>
        ? PlayerSpaceStation.fromJson(Map<String, Object?>.from(rawStation))
        : PlayerSpaceStation.empty(fallbackUserId);

    final List<PlayerSpacecraft> fleet = <PlayerSpacecraft>[];
    final Object? rawFleet = map['fleet'];
    if (rawFleet is List<Object?>) {
      for (final Object? item in rawFleet) {
        if (item is Map<Object?, Object?>) {
          fleet.add(PlayerSpacecraft.fromJson(Map<String, Object?>.from(item)));
        }
      }
    }

    final Map<String, int> inventory = <String, int>{};
    final Object? rawInv = map['inventory'];
    if (rawInv is List<Object?>) {
      for (final Object? item in rawInv) {
        if (item is Map<Object?, Object?>) {
          final Map<String, Object?> row = Map<String, Object?>.from(item);
          final String key = (row['resource_key'] as String?) ?? '';
          final Object? rawQty = row['quantity'];
          final int qty = rawQty is int
              ? rawQty
              : (rawQty is num ? rawQty.toInt() : 0);
          if (key.isNotEmpty && qty > 0) {
            inventory[key] = qty;
          }
        }
      }
    }

    final List<SpaceExchangeQuote> quotes = <SpaceExchangeQuote>[];
    final Object? rawQuotes = map['exchange_quotes'];
    if (rawQuotes is List<Object?>) {
      for (final Object? item in rawQuotes) {
        if (item is Map<Object?, Object?>) {
          quotes.add(
            SpaceExchangeQuote.fromJson(Map<String, Object?>.from(item)),
          );
        }
      }
    }

    final Object? rawProfile = map['profile'];
    final PlayerProfile? profile = rawProfile is Map<Object?, Object?>
        ? PlayerProfile.fromJson(Map<String, Object?>.from(rawProfile))
        : fallbackProfile;

    final Object? rawAp = map['autopilot'];
    int apMissions = 0;
    int apDm = 0;
    if (rawAp is Map<Object?, Object?>) {
      final Map<String, Object?> ap = Map<String, Object?>.from(rawAp);
      apMissions = (ap['autopilot_claimed_missions'] as num?)?.toInt() ?? 0;
      apDm = (ap['autopilot_dark_matter'] as num?)?.toInt() ?? 0;
    }

    return SpaceHubSnapshot(
      station: station,
      fleet: fleet,
      inventory: inventory,
      exchangeQuotes: quotes,
      profile: profile,
      serverNowUtc: serverNow,
      autopilotClaimedMissions: apMissions,
      autopilotDarkMatter: apDm,
    );
  }
}

final Provider<SpaceRepository> spaceRepositoryProvider =
    Provider<SpaceRepository>((Ref ref) {
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  return SupabaseSpaceRepository(client);
});
