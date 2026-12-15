import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/events/data/events_repository.dart';
import 'package:kom/features/events/domain/events_catalog.dart';
import 'package:kom/features/events/domain/events_models.dart';

class EventsState {
  const EventsState({
    this.events = const <ActiveEventStatus>[],
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final List<ActiveEventStatus> events;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;
  final String? feedbackMessage;

  ActiveEventStatus? statusFor(String eventKey) {
    for (final ActiveEventStatus e in events) {
      if (e.eventKey == eventKey) {
        return e;
      }
    }
    return null;
  }

  int get totalClaimableBadges {
    int total = 0;
    for (final ActiveEventStatus e in events) {
      total += e.claimableCountFor(EventsCatalog.byKey(e.eventKey));
    }
    return total;
  }

  EventsState copyWith({
    List<ActiveEventStatus>? events,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return EventsState(
      events: events ?? this.events,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearMessages ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final Provider<EventsRepository> eventsRepositoryProvider =
    Provider<EventsRepository>(
  (Ref ref) => SupabaseEventsRepository(
    client: ref.watch(supabaseClientProvider),
  ),
);

final StateNotifierProvider<EventsController, EventsState>
    eventsControllerProvider =
    StateNotifierProvider<EventsController, EventsState>(
  (Ref ref) => EventsController(ref.watch(eventsRepositoryProvider)),
);

final Provider<int> eventsUnclaimedBadgeCountProvider = Provider<int>(
  (Ref ref) => ref.watch(eventsControllerProvider).totalClaimableBadges,
);

class EventsController extends StateNotifier<EventsState> {
  EventsController(this._repository)
      : super(
          EventsState(
            events: SupabaseEventsRepository.fallbackOfflineEvents(
              DateTime.now().toUtc(),
            ),
          ),
        );

  final EventsRepository _repository;

  Future<void> loadEvents() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      final List<ActiveEventStatus> list =
          await _repository.fetchActiveEvents();
      state = state.copyWith(events: list, isLoading: false);
    } on Object catch (_) {
      state = state.copyWith(
        events: state.events.isEmpty
            ? SupabaseEventsRepository.fallbackOfflineEvents(
                DateTime.now().toUtc(),
              )
            : state.events,
        isLoading: false,
      );
    }
  }

  Future<bool> claimChest({
    required String eventKey,
    required int chestIndex,
    required bool isArabic,
  }) async {
    if (state.isMutating) {
      return false;
    }
    state = state.copyWith(isMutating: true, clearMessages: true);
    try {
      await _repository.claimEventChest(
        eventKey: eventKey,
        chestIndex: chestIndex,
      );
      final List<ActiveEventStatus> updated =
          await _repository.fetchActiveEvents();
      state = state.copyWith(
        events: updated,
        isMutating: false,
        feedbackMessage: isArabic
            ? 'تم استلام صندوق المرحلة $chestIndex بنجاح.'
            : 'Milestone Chest $chestIndex claimed.',
      );
      return true;
    } on Object catch (e) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<bool> claimRankReward({
    required String eventKey,
    required int cycleId,
    required bool isArabic,
  }) async {
    if (state.isMutating) {
      return false;
    }
    state = state.copyWith(isMutating: true, clearMessages: true);
    try {
      await _repository.claimEventRankReward(
        eventKey: eventKey,
        cycleId: cycleId,
      );
      final List<ActiveEventStatus> updated =
          await _repository.fetchActiveEvents();
      state = state.copyWith(
        events: updated,
        isMutating: false,
        feedbackMessage: isArabic
            ? 'تم استلام جائزة الترتيب وإضافتها لحسابك.'
            : 'Leaderboard rank reward claimed.',
      );
      return true;
    } on Object catch (e) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<bool> speedupWithItems({
    required String targetType,
    required String targetKey,
    required String itemKey,
    required int quantity,
  }) async {
    if (state.isMutating) {
      return false;
    }
    state = state.copyWith(isMutating: true, clearMessages: true);
    try {
      await _repository.speedupActivityWithItems(
        targetType: targetType,
        targetKey: targetKey,
        itemKey: itemKey,
        quantity: quantity,
      );
      state = state.copyWith(isMutating: false);
      return true;
    } on Object catch (e) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }
}
