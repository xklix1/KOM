import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/heroes/data/hero_repository.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';

class HeroController extends StateNotifier<HeroesState> {
  HeroController({
    required this._repository,
    this._onMutationSynced,
  }) : super(const HeroesState());

  final HeroRepository? _repository;
  final Future<void> Function()? _onMutationSynced;

  Future<void> initializeHeroes() async {
    final HeroRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        heroes: state.heroes.isEmpty ? PlayerHero.starterRoster() : null,
      );
      return;
    }

    state = state.copyWith(
      isLoading: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
      isOffline: false,
    );

    try {
      final HeroesSnapshot snapshot = await repo.loadHeroes();
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot);
      state = state.copyWith(isLoading: false);
    } on HeroActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    }
  }

  /// Silent background sync so newly earned XP books, shards, and skill manuals
  /// from Rebels, Bag, Mail, Events, or War Pass appear immediately without
  /// restarting the app or flashing a loading spinner.
  Future<void> refreshHeroes() async {
    final HeroRepository? repo = _repository;
    if (repo == null || state.isLoading || state.isMutating) {
      return;
    }
    try {
      final HeroesSnapshot snapshot = await repo.loadHeroes();
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot);
    } on Object {
      // Quietly keep last known roster on background refresh error.
    }
  }

  Future<bool> recruitOrStarUp(String heroKey) async {
    final HeroRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }

    final PlayerHero? existing = state.heroByKey(heroKey);
    final bool wasUnlocked = existing?.isUnlocked ?? false;

    state = state.copyWith(
      isMutating: true,
      mutatingHeroKey: heroKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final HeroesSnapshot snapshot = await repo.recruitOrStarUp(
        heroKey: heroKey,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      _applySnapshot(
        snapshot,
        feedback: wasUnlocked
            ? 'تمت ترقية نجمة البطل ${HeroCatalog.byKey(heroKey).nameAr} بنجاح.'
            : 'تم فتح وتجنيد ${HeroCatalog.byKey(heroKey).nameAr} بنجاح.',
      );
      state = state.copyWith(isMutating: false, clearMutatingHeroKey: true);
      if (_onMutationSynced != null) {
        unawaited(_onMutationSynced());
      }
      return true;
    } on HeroActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        clearMutatingHeroKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  Future<bool> grantHeroXp({
    required String heroKey,
    required String bookItemKey,
    int quantity = 1,
  }) async {
    final HeroRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      mutatingHeroKey: heroKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final HeroesSnapshot snapshot = await repo.grantHeroXp(
        heroKey: heroKey,
        bookItemKey: bookItemKey,
        quantity: quantity,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      _applySnapshot(
        snapshot,
        feedback:
            'تم تعزيز خبرة ${HeroCatalog.byKey(heroKey).nameAr} بنجاح.',
      );
      state = state.copyWith(isMutating: false, clearMutatingHeroKey: true);
      if (_onMutationSynced != null) {
        unawaited(_onMutationSynced());
      }
      return true;
    } on HeroActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        clearMutatingHeroKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  Future<bool> setGarrisonSlot({
    required String heroKey,
    required int? targetSlot,
  }) async {
    final HeroRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }

    final List<String> slots = <String?>[
      _heroAtSlot(1),
      _heroAtSlot(2),
    ].whereType<String>().toList();

    final List<String?> pair = <String?>[
      _heroAtSlot(1),
      _heroAtSlot(2),
    ];

    for (int i = 0; i < 2; i++) {
      if (pair[i] == heroKey) {
        pair[i] = null;
      }
    }
    if (targetSlot != null && targetSlot >= 1 && targetSlot <= 2) {
      pair[targetSlot - 1] = heroKey;
    }

    final List<String> nextKeys = pair.whereType<String>().toList();
    if (nextKeys.length > 2) {
      return false;
    }
    if (slots.length == nextKeys.length &&
        slots.asMap().entries.every((MapEntry<int, String> e) => nextKeys[e.key] == e.value)) {
      // Allow swap between slot 1 and slot 2 cleanly.
    }

    state = state.copyWith(
      isMutating: true,
      mutatingHeroKey: heroKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final HeroesSnapshot snapshot = await repo.assignGarrison(
        heroKeys: nextKeys,
      );
      if (!mounted) {
        return false;
      }
      _applySnapshot(
        snapshot,
        feedback: targetSlot == null
            ? 'تم سحب البطل من حامية المدينة.'
            : 'تم تعيين ${HeroCatalog.byKey(heroKey).nameAr} في حامية المدينة.',
      );
      state = state.copyWith(isMutating: false, clearMutatingHeroKey: true);
      return true;
    } on HeroActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        clearMutatingHeroKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  String? _heroAtSlot(int slot) {
    for (final PlayerHero h in state.heroes) {
      if (h.garrisonSlot == slot && h.isUnlocked) {
        return h.heroKey;
      }
    }
    return null;
  }

  Future<HeroSummonResult?> summonHeroBox(String mode) async {
    final HeroRepository? repo = _repository;
    if (repo is! Phase2HeroRepository || state.isMutating) {
      return null;
    }

    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final HeroesSnapshot snapshot =
          await (repo as Phase2HeroRepository).summonHeroBox(
        mode: mode,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return null;
      }
      final HeroSummonResult? res = snapshot.summonResult;
      unawaited(SoundService.play(KomSfx.summon));
      _applySnapshot(
        snapshot,
        feedback: res == null
            ? 'تم سحب قاعدة تجنيد الأبطال بنجاح.'
            : res.drawCount > 1
                ? 'تم تنفيذ ${res.drawCount} سحبات بنجاح! (+${res.heroShardsGranted} شظايا أبطال)'
                : res.unlockedNewHero
                    ? 'تم فتح بطل كامل: ${res.heroNameAr}!'
                    : 'حصلت على +${res.heroShardsGranted} شظايا ${res.heroNameAr} و+${res.genericShardsGranted} شظايا عامة.',
      );
      state = state.copyWith(isMutating: false);
      if (_onMutationSynced != null) {
        unawaited(_onMutationSynced());
      }
      return res;
    } on HeroActionException catch (error) {
      if (!mounted) {
        return null;
      }
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return null;
    }
  }

  Future<bool> upgradeHeroSkill({
    required String heroKey,
    required String skillKey,
  }) async {
    final HeroRepository? repo = _repository;
    if (repo is! Phase2HeroRepository || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      mutatingHeroKey: heroKey,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final HeroesSnapshot snapshot =
          await (repo as Phase2HeroRepository).upgradeHeroSkill(
        heroKey: heroKey,
        skillKey: skillKey,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) {
        return false;
      }
      unawaited(SoundService.play(KomSfx.click));
      _applySnapshot(
        snapshot,
        feedback: 'تمت ترقية مستوى مهارة البطل بنجاح.',
      );
      state = state.copyWith(isMutating: false, clearMutatingHeroKey: true);
      if (_onMutationSynced != null) {
        unawaited(_onMutationSynced());
      }
      return true;
    } on HeroActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        clearMutatingHeroKey: true,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }

  void _applySnapshot(HeroesSnapshot snapshot, {String? feedback}) {
    state = state.copyWith(
      heroes: snapshot.heroes,
      maxMarchHeroes: snapshot.maxMarchHeroes,
      genericShards: snapshot.genericShards,
      xpBooksSmall: snapshot.xpBooksSmall,
      xpBooksLarge: snapshot.xpBooksLarge,
      skillBooks: snapshot.skillBooks,
      recruitTickets: snapshot.recruitTickets,
      freeSummonReady: snapshot.freeSummonReady,
      nextFreeHeroSummonAt: snapshot.nextFreeHeroSummonAt,
      lastSummonResult: snapshot.summonResult,
      busyHeroKeys: snapshot.busyHeroKeys,
      isOffline: false,
      clearErrorMessage: true,
      feedbackMessage: feedback,
    );
  }
}

final StateNotifierProvider<HeroController, HeroesState>
    heroControllerProvider = StateNotifierProvider<HeroController, HeroesState>(
  (Ref ref) {
    return HeroController(
      repository: ref.watch(heroRepositoryProvider),
      onMutationSynced: () =>
          ref.read(hqControllerProvider.notifier).refreshCity(),
    );
  },
);
