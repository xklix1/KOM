import 'package:kom/features/events/domain/events_catalog.dart';
import 'package:kom/features/events/domain/events_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class EventsRepository {
  Future<List<ActiveEventStatus>> fetchActiveEvents();

  Future<void> claimEventChest({
    required String eventKey,
    required int chestIndex,
  });

  Future<void> claimEventRankReward({
    required String eventKey,
    required int cycleId,
  });

  Future<void> speedupActivityWithItems({
    required String targetType,
    required String targetKey,
    required String itemKey,
    required int quantity,
  });
}

class SupabaseEventsRepository implements EventsRepository {
  SupabaseEventsRepository({this.client});

  final SupabaseClient? client;

  @override
  Future<List<ActiveEventStatus>> fetchActiveEvents() async {
    final SupabaseClient? activeClient = client;
    if (activeClient == null) {
      return fallbackOfflineEvents(DateTime.now().toUtc());
    }
    final Object? raw =
        await activeClient.rpc<Object?>('get_active_events_status');
    if (raw is! Map<Object?, Object?>) {
      return fallbackOfflineEvents(DateTime.now().toUtc());
    }
    final List<Object?> list =
        (raw['events'] as List<Object?>?) ?? const <Object?>[];
    final List<ActiveEventStatus> parsed = <ActiveEventStatus>[
      for (final Object? entry in list)
        if (entry is Map<Object?, Object?>) ActiveEventStatus.fromJson(entry),
    ];
    if (parsed.isEmpty) {
      return fallbackOfflineEvents(DateTime.now().toUtc());
    }
    return parsed;
  }

  @override
  Future<void> claimEventChest({
    required String eventKey,
    required int chestIndex,
  }) async {
    final SupabaseClient? activeClient = client;
    if (activeClient == null) {
      return;
    }
    await activeClient.rpc<Object?>(
      'claim_event_chest',
      params: <String, Object?>{
        'p_event_key': eventKey,
        'p_chest_index': chestIndex,
      },
    );
  }

  @override
  Future<void> claimEventRankReward({
    required String eventKey,
    required int cycleId,
  }) async {
    final SupabaseClient? activeClient = client;
    if (activeClient == null) {
      return;
    }
    await activeClient.rpc<Object?>(
      'claim_event_rank_reward',
      params: <String, Object?>{
        'p_event_key': eventKey,
        'p_cycle_id': cycleId,
      },
    );
  }

  @override
  Future<void> speedupActivityWithItems({
    required String targetType,
    required String targetKey,
    required String itemKey,
    required int quantity,
  }) async {
    final SupabaseClient? activeClient = client;
    if (activeClient == null) {
      return;
    }
    await activeClient.rpc<Object?>(
      'speedup_activity_with_items',
      params: <String, Object?>{
        'p_target_type': targetType,
        'p_target_key': targetKey,
        'p_item_key': itemKey,
        'p_quantity': quantity,
      },
    );
  }

  /// Deterministic UTC fallback if backend migration hasn't been applied yet.
  static List<ActiveEventStatus> fallbackOfflineEvents(DateTime nowUtc) {
    final int epochSec = nowUtc.millisecondsSinceEpoch ~/ 1000;
    return <ActiveEventStatus>[
      for (final EventDefinition def in EventsCatalog.all)
        ActiveEventStatus(
          eventKey: def.eventKey,
          cycleId: epochSec ~/ def.periodSeconds,
          periodSeconds: def.periodSeconds,
          endsAtUtc: DateTime.fromMillisecondsSinceEpoch(
            ((epochSec ~/ def.periodSeconds) + 1) * def.periodSeconds * 1000,
            isUtc: true,
          ),
          minRankScore: def.minRankScore,
          myScore: 0,
          claimedChests: const <int>{},
          leaderboard: const <EventLeaderboardEntry>[],
        ),
    ];
  }
}
