import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/domain/building_specialty.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class BuildingSpecialtyRepository {
  Future<BuildingSpecialtySnapshot> syncSpecialties({
    required String userId,
    PlayerProfile? fallbackProfile,
  });

  Future<BuildingSpecialtySnapshot> claimHqDailyTax({
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> activateHqDecree({
    required String decreeKey,
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> startResearch({
    required String trackKey,
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> speedupResearch({
    required String trackKey,
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> manageStorageVault({
    required String action,
    required int amount,
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> startBankDeposit({
    required int termHours,
    required int amount,
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> claimBankDeposit({
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> triggerBuildingSurge({
    required String buildingKey,
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> startSpecialtyContract({
    required String buildingKey,
    required String contractKey,
    required String idempotencyKey,
  });

  Future<BuildingSpecialtySnapshot> claimSpecialtyContract({
    required String buildingKey,
    required String idempotencyKey,
  });
}

class SupabaseBuildingSpecialtyRepository
    implements BuildingSpecialtyRepository {
  const SupabaseBuildingSpecialtyRepository(this._client);

  final SupabaseClient? _client;

  SupabaseClient _requireClient() {
    final SupabaseClient? client = _client;
    if (client == null) {
      throw StateError('Supabase client is not initialized.');
    }
    return client;
  }

  @override
  Future<BuildingSpecialtySnapshot> syncSpecialties({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    final Object? raw = await _requireClient().rpc('sync_building_specialties');
    return _fromRpc(
      raw,
      fallbackUserId: userId,
      fallbackProfile: fallbackProfile,
    );
  }

  @override
  Future<BuildingSpecialtySnapshot> claimHqDailyTax({
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'claim_hq_daily_tax',
      params: <String, Object?>{'p_idempotency_key': idempotencyKey},
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> activateHqDecree({
    required String decreeKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'activate_hq_decree',
      params: <String, Object?>{
        'p_decree_key': decreeKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> startResearch({
    required String trackKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'start_building_research',
      params: <String, Object?>{
        'p_track_key': trackKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> speedupResearch({
    required String trackKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'speedup_building_research',
      params: <String, Object?>{
        'p_track_key': trackKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> manageStorageVault({
    required String action,
    required int amount,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'manage_storage_vault',
      params: <String, Object?>{
        'p_action': action,
        'p_amount': amount,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> startBankDeposit({
    required int termHours,
    required int amount,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'start_bank_deposit',
      params: <String, Object?>{
        'p_term_hours': termHours,
        'p_amount': amount,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> claimBankDeposit({
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'claim_bank_deposit',
      params: <String, Object?>{'p_idempotency_key': idempotencyKey},
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> triggerBuildingSurge({
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'trigger_building_surge',
      params: <String, Object?>{
        'p_building_key': buildingKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> startSpecialtyContract({
    required String buildingKey,
    required String contractKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'start_specialty_contract',
      params: <String, Object?>{
        'p_building_key': buildingKey,
        'p_contract_key': contractKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _fromRpc(raw);
  }

  @override
  Future<BuildingSpecialtySnapshot> claimSpecialtyContract({
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'claim_specialty_contract',
      params: <String, Object?>{
        'p_building_key': buildingKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _fromRpc(raw);
  }

  BuildingSpecialtySnapshot _fromRpc(
    Object? raw, {
    String fallbackUserId = '',
    PlayerProfile? fallbackProfile,
  }) {
    final Map<String, Object?> map = raw is Map<Object?, Object?>
        ? Map<String, Object?>.from(raw)
        : <String, Object?>{};

    final DateTime nowUtc =
        DateTime.tryParse((map['server_now_utc'] as String?) ?? '')?.toUtc() ??
            DateTime.now().toUtc();
    final String cairoDate = (map['cairo_date'] as String?) ?? '';

    final Object? rawSpec = map['specialty'];
    final PlayerBuildingSpecialties spec = rawSpec is Map<Object?, Object?>
        ? PlayerBuildingSpecialties.fromJson(
            Map<String, Object?>.from(rawSpec),
          )
        : PlayerBuildingSpecialties.empty(fallbackUserId);

    final List<PlayerResearchTrack> research = <PlayerResearchTrack>[];
    final Object? rawResearch = map['research'];
    if (rawResearch is List<Object?>) {
      for (final Object? item in rawResearch) {
        if (item is Map<Object?, Object?>) {
          research.add(
            PlayerResearchTrack.fromJson(Map<String, Object?>.from(item)),
          );
        }
      }
    }

    final Object? rawProfile = map['profile'];
    final PlayerProfile? profile = rawProfile is Map<Object?, Object?>
        ? PlayerProfile.fromJson(Map<String, Object?>.from(rawProfile))
        : fallbackProfile;

    return BuildingSpecialtySnapshot(
      specialty: spec,
      research: research,
      cairoDate: cairoDate,
      serverNowUtc: nowUtc,
      profile: profile,
    );
  }
}

final Provider<BuildingSpecialtyRepository>
    buildingSpecialtyRepositoryProvider =
    Provider<BuildingSpecialtyRepository>((Ref ref) {
  return SupabaseBuildingSpecialtyRepository(ref.watch(supabaseClientProvider));
});
