import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class ScienceRepository {
  Future<ScienceHubSnapshot> syncScienceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
    int fallbackCenterLevel = 1,
  });

  Future<ScienceHubSnapshot> startResearch({
    required String techKey,
    required String idempotencyKey,
  });

  Future<ScienceHubSnapshot> speedupResearch({
    required String techKey,
    required String idempotencyKey,
  });

  Future<ScienceHubSnapshot> cancelResearch({
    required String techKey,
    required String idempotencyKey,
  });
}

class SupabaseScienceRepository implements ScienceRepository {
  const SupabaseScienceRepository(this._client);

  final SupabaseClient? _client;

  SupabaseClient _requireClient() {
    final SupabaseClient? client = _client;
    if (client == null) {
      throw StateError('Supabase client is not initialized.');
    }
    return client;
  }

  @override
  Future<ScienceHubSnapshot> syncScienceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
    int fallbackCenterLevel = 1,
  }) async {
    final Object? raw = await _requireClient().rpc('sync_science_hub');
    return _snapshotFromRpc(
      raw,
      fallbackProfile: fallbackProfile,
      fallbackCenterLevel: fallbackCenterLevel,
    );
  }

  @override
  Future<ScienceHubSnapshot> startResearch({
    required String techKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'start_science_research',
      params: <String, Object?>{
        'p_tech_key': techKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  @override
  Future<ScienceHubSnapshot> speedupResearch({
    required String techKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'speedup_science_research',
      params: <String, Object?>{
        'p_tech_key': techKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  @override
  Future<ScienceHubSnapshot> cancelResearch({
    required String techKey,
    required String idempotencyKey,
  }) async {
    final Object? raw = await _requireClient().rpc(
      'cancel_science_research',
      params: <String, Object?>{
        'p_tech_key': techKey,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return _snapshotFromRpc(raw);
  }

  ScienceHubSnapshot _snapshotFromRpc(
    Object? raw, {
    PlayerProfile? fallbackProfile,
    int fallbackCenterLevel = 1,
  }) {
    final Map<String, Object?> map = raw is Map<Object?, Object?>
        ? Map<String, Object?>.from(raw)
        : <String, Object?>{};

    final DateTime nowUtc =
        DateTime.tryParse((map['server_now_utc'] as String?) ?? '')?.toUtc() ??
            DateTime.now().toUtc();

    final int centerLvl =
        (map['research_center_level'] as num?)?.toInt() ?? fallbackCenterLevel;

    final Map<String, PlayerScienceProgress> progressByKey =
        <String, PlayerScienceProgress>{};
    final Object? rawProg = map['progress'];
    if (rawProg is List<Object?>) {
      for (final Object? item in rawProg) {
        if (item is Map<Object?, Object?>) {
          final PlayerScienceProgress entry = PlayerScienceProgress.fromJson(
            Map<String, Object?>.from(item),
          );
          if (entry.techKey.isNotEmpty) {
            progressByKey[entry.techKey] = entry;
          }
        }
      }
    }

    final Object? rawBonuses = map['bonuses'];
    final ScienceBonusesSummary bonuses = rawBonuses is Map<Object?, Object?>
        ? ScienceBonusesSummary.fromJson(Map<String, Object?>.from(rawBonuses))
        : ScienceCalculator.aggregateBonuses(progressByKey);

    final Object? rawProfile = map['profile'];
    final PlayerProfile? profile = rawProfile is Map<Object?, Object?>
        ? PlayerProfile.fromJson(Map<String, Object?>.from(rawProfile))
        : fallbackProfile;

    final Map<String, int> serverNextDurations = <String, int>{};
    final Object? rawDurs = map['next_durations'];
    if (rawDurs is Map<Object?, Object?>) {
      rawDurs.forEach((Object? k, Object? v) {
        final String key = '$k'.trim();
        final int? secs = int.tryParse('$v');
        if (key.isNotEmpty && secs != null && secs >= 0) {
          serverNextDurations[key] = secs;
        }
      });
    }

    return ScienceHubSnapshot(
      researchCenterLevel: centerLvl,
      progressByKey: progressByKey,
      bonuses: bonuses,
      profile: profile,
      serverNowUtc: nowUtc,
      serverNextDurations: serverNextDurations,
    );
  }
}

final Provider<ScienceRepository> scienceRepositoryProvider =
    Provider<ScienceRepository>((Ref ref) {
  return SupabaseScienceRepository(ref.watch(supabaseClientProvider));
});
