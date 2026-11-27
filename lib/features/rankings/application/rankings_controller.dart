import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/features/rankings/data/rankings_repository.dart';
import 'package:kom/features/rankings/domain/rankings_models.dart';

class RankingsController extends StateNotifier<RankingsState> {
  RankingsController({required this._repository})
      : super(const RankingsState());

  final RankingsRepository? _repository;
  int _requestGeneration = 0;

  Future<void> initialize() async {
    await loadCategory(state.selectedCategory, forceRefresh: true);
  }

  Future<void> selectCategory(RankingCategory category) async {
    if (state.selectedCategory == category && state.hasLoadedCategory(category)) {
      return;
    }
    state = state.copyWith(
      selectedCategory: category,
      clearErrorMessage: true,
    );
    if (!state.hasLoadedCategory(category)) {
      await loadCategory(category, forceRefresh: true);
    }
  }

  Future<void> refreshActive() async {
    await loadCategory(state.selectedCategory, forceRefresh: true);
  }

  Future<void> loadCategory(
    RankingCategory category, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && state.hasLoadedCategory(category)) {
      return;
    }

    final RankingsRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        selectedCategory: category,
        isLoading: false,
        errorMessage: 'اتصال الخادم غير مهيأ لتحميل تصنيفات السيرفر.',
      );
      return;
    }

    final int requestId = ++_requestGeneration;
    state = state.copyWith(
      selectedCategory: category,
      isLoading: true,
      isOffline: false,
      clearErrorMessage: true,
    );

    try {
      final RankingsSnapshot snapshot = await repo.fetchRankings(
        category: category,
        limit: 100,
      );
      if (!mounted || requestId != _requestGeneration) {
        return;
      }

      final Map<RankingCategory, List<RankedPlayerEntry>> nextEntries =
          Map<RankingCategory, List<RankedPlayerEntry>>.of(
        state.entriesByCategory,
      );
      nextEntries[category] = snapshot.entries;

      final Map<RankingCategory, RankedPlayerEntry?> nextMyEntries =
          Map<RankingCategory, RankedPlayerEntry?>.of(
        state.myEntryByCategory,
      );
      nextMyEntries[category] = snapshot.myEntry;

      final Map<RankingCategory, int> nextTotals =
          Map<RankingCategory, int>.of(state.totalPlayersByCategory);
      nextTotals[category] = snapshot.totalPlayers;

      state = state.copyWith(
        isLoading: false,
        isOffline: false,
        entriesByCategory: nextEntries,
        myEntryByCategory: nextMyEntries,
        totalPlayersByCategory: nextTotals,
        clearErrorMessage: true,
      );
    } on RankingsActionException catch (error) {
      if (!mounted || requestId != _requestGeneration) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted || requestId != _requestGeneration) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
    }
  }
}

final StateNotifierProvider<RankingsController, RankingsState>
    rankingsControllerProvider =
    StateNotifierProvider<RankingsController, RankingsState>(
  (Ref ref) {
    return RankingsController(
      repository: ref.watch(rankingsRepositoryProvider),
    );
  },
);
