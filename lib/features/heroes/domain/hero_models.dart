import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';

class PlayerHero {
  const PlayerHero({
    required this.heroKey,
    this.isUnlocked = false,
    this.level = 1,
    this.xp = 0,
    this.stars = 1,
    this.shards = 0,
    this.skillLevels = const <String, int>{},
    this.garrisonSlot,
    this.serverXpToNext,
    this.serverNextStarShards,
  });

  final String heroKey;
  final bool isUnlocked;
  final int level;
  final int xp;
  final int stars;
  final int shards;
  final Map<String, int> skillLevels;
  final int? garrisonSlot;
  final int? serverXpToNext;
  final int? serverNextStarShards;

  int skillLevelFor(String skillKey) =>
      (skillLevels[skillKey] ?? 1).clamp(1, HeroCatalog.maxSkillLevel);

  HeroDefinition get definition => HeroCatalog.byKey(heroKey);

  bool get isGarrison => garrisonSlot != null && garrisonSlot! >= 1;

  bool get isMaxLevel => level >= HeroCatalog.maxLevel;

  bool get isMaxStars => stars >= HeroCatalog.maxStars;

  int get xpToNext => serverXpToNext ?? HeroCatalog.xpToNextLevel(level);

  int get nextStarShardCost =>
      serverNextStarShards ?? HeroCatalog.starUpShardCost(stars);

  int get requiredShardsForNextAction =>
      isUnlocked ? nextStarShardCost : definition.recruitShards;

  int availableShards(int genericShards) => shards + genericShards;

  bool canRecruit(int genericShards) =>
      !isUnlocked && availableShards(genericShards) >= definition.recruitShards;

  bool canStarUp(int genericShards) =>
      isUnlocked && !isMaxStars && availableShards(genericShards) >= nextStarShardCost;

  int get powerScore =>
      isUnlocked ? (level * 12500) + (stars * 50000) : 0;

  Map<String, int> activeBonusesMap() {
    if (!isUnlocked) {
      return const <String, int>{};
    }
    final Map<String, int> out = <String, int>{};
    for (final HeroSkillSpec skill in definition.skills) {
      final int val = skill.bpsAt(
        level: level,
        stars: stars,
        isUnlocked: isUnlocked,
        skillLevel: skillLevelFor(skill.key),
      );
      if (val != 0) {
        out[skill.statKey] = (out[skill.statKey] ?? 0) + val;
      }
    }
    return out;
  }

  PlayerHero copyWith({
    bool? isUnlocked,
    int? level,
    int? xp,
    int? stars,
    int? shards,
    Map<String, int>? skillLevels,
    int? garrisonSlot,
    bool clearGarrisonSlot = false,
  }) {
    return PlayerHero(
      heroKey: heroKey,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      level: level ?? this.level,
      xp: xp ?? this.xp,
      stars: stars ?? this.stars,
      shards: shards ?? this.shards,
      skillLevels: skillLevels ?? this.skillLevels,
      garrisonSlot: clearGarrisonSlot ? null : (garrisonSlot ?? this.garrisonSlot),
    );
  }

  factory PlayerHero.fromJson(Map<Object?, Object?> raw) {
    final String key = HeroCatalog.normalizeHeroKey(
      _readString(raw, const <String>['hero_key']) ?? 'hero_infantry_tariq',
    );
    final int lvl = (_readInt(raw, const <String>['level']) ?? 1)
        .clamp(1, HeroCatalog.maxLevel);
    final int st = (_readInt(raw, const <String>['stars']) ?? 1)
        .clamp(1, HeroCatalog.maxStars);
    final Map<String, int> parsedSkillLevels = <String, int>{};
    final Object? rawSkills = raw['skill_levels'];
    if (rawSkills is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> e in rawSkills.entries) {
        final String sk = e.key?.toString().trim() ?? '';
        final int? lv = e.value is num
            ? (e.value! as num).toInt()
            : int.tryParse(e.value?.toString() ?? '');
        if (sk.isNotEmpty && lv != null) {
          parsedSkillLevels[sk] = lv.clamp(1, HeroCatalog.maxSkillLevel);
        }
      }
    }
    return PlayerHero(
      heroKey: key,
      isUnlocked: _readBool(raw, const <String>['is_unlocked']) ??
          HeroCatalog.byKey(key).isStarter,
      level: lvl,
      xp: (_readInt(raw, const <String>['xp']) ?? 0).clamp(0, 999999999),
      stars: st,
      shards: (_readInt(raw, const <String>['shards']) ?? 0).clamp(0, 999999),
      skillLevels: parsedSkillLevels,
      garrisonSlot: _readInt(raw, const <String>['garrison_slot']),
      serverXpToNext: _readInt(raw, const <String>['xp_to_next']),
      serverNextStarShards: _readInt(raw, const <String>['next_star_shards']),
    );
  }

  static List<PlayerHero> starterRoster() {
    return HeroCatalog.heroes.map((HeroDefinition def) {
      return PlayerHero(
        heroKey: def.heroKey,
        isUnlocked: def.isStarter,
        level: 1,
        xp: 0,
        stars: 1,
        shards: 0,
        garrisonSlot: def.isStarter ? 1 : null,
      );
    }).toList();
  }
}

final class HeroBonusesCalculator {
  const HeroBonusesCalculator._();

  static Map<String, int> aggregateForHeroes(List<PlayerHero> heroes) {
    final Map<String, int> totals = <String, int>{};
    final List<String> unlockedKeys = <String>[];
    for (final PlayerHero hero in heroes) {
      if (!hero.isUnlocked) {
        continue;
      }
      unlockedKeys.add(hero.heroKey);
      final Map<String, int> map = hero.activeBonusesMap();
      for (final MapEntry<String, int> entry in map.entries) {
        totals[entry.key] = (totals[entry.key] ?? 0) + entry.value;
      }
    }
    for (final HeroSynergySpec syn in HeroCatalog.activeSynergiesFor(unlockedKeys)) {
      for (final MapEntry<String, int> entry in syn.bonusesBps.entries) {
        totals[entry.key] = (totals[entry.key] ?? 0) + entry.value;
      }
    }
    return totals;
  }

  static List<PlayerHero> pickGarrisonHeroes(List<PlayerHero> heroes) {
    final List<PlayerHero> out = heroes
        .where((PlayerHero h) => h.isUnlocked && h.garrisonSlot != null)
        .toList();
    out.sort((PlayerHero a, PlayerHero b) {
      return (a.garrisonSlot ?? 9).compareTo(b.garrisonSlot ?? 9);
    });
    return out;
  }

  static int totalHeroesPower(List<PlayerHero> heroes) {
    int total = 0;
    for (final PlayerHero h in heroes) {
      total += h.powerScore;
    }
    return total;
  }
}

class HeroSummonEntry {
  const HeroSummonEntry({
    required this.heroKey,
    required this.heroNameAr,
    required this.heroNameEn,
    required this.unlockedNewHero,
    required this.heroShardsGranted,
    required this.genericShardsGranted,
    required this.xpBooksSmallGranted,
    required this.xpBooksLargeGranted,
  });

  final String heroKey;
  final String heroNameAr;
  final String heroNameEn;
  final bool unlockedNewHero;
  final int heroShardsGranted;
  final int genericShardsGranted;
  final int xpBooksSmallGranted;
  final int xpBooksLargeGranted;

  factory HeroSummonEntry.fromJson(Map<Object?, Object?> raw) {
    final String key = HeroCatalog.normalizeHeroKey(
      _readString(raw, const <String>['hero_key']) ?? 'hero_infantry_tariq',
    );
    final HeroDefinition def = HeroCatalog.byKey(key);
    return HeroSummonEntry(
      heroKey: key,
      heroNameAr: _readString(raw, const <String>['hero_name_ar']) ?? def.nameAr,
      heroNameEn: _readString(raw, const <String>['hero_name_en']) ?? def.nameEn,
      unlockedNewHero:
          _readBool(raw, const <String>['unlocked_new_hero']) ?? false,
      heroShardsGranted:
          _readInt(raw, const <String>['hero_shards_granted']) ?? 0,
      genericShardsGranted:
          _readInt(raw, const <String>['generic_shards_granted']) ?? 0,
      xpBooksSmallGranted:
          _readInt(raw, const <String>['xp_books_small_granted']) ?? 0,
      xpBooksLargeGranted:
          _readInt(raw, const <String>['xp_books_large_granted']) ?? 0,
    );
  }
}

class HeroSummonResult {
  const HeroSummonResult({
    required this.mode,
    required this.heroKey,
    required this.heroNameAr,
    required this.heroNameEn,
    required this.unlockedNewHero,
    required this.heroShardsGranted,
    required this.genericShardsGranted,
    required this.xpBooksSmallGranted,
    required this.xpBooksLargeGranted,
    this.drawCount = 1,
    this.bullionSpent = 0,
    this.draws = const <HeroSummonEntry>[],
  });

  final String mode;
  final String heroKey;
  final String heroNameAr;
  final String heroNameEn;
  final bool unlockedNewHero;
  final int heroShardsGranted;
  final int genericShardsGranted;
  final int xpBooksSmallGranted;
  final int xpBooksLargeGranted;
  final int drawCount;
  final int bullionSpent;
  final List<HeroSummonEntry> draws;

  List<HeroSummonEntry> get effectiveDraws => draws.isNotEmpty
      ? draws
      : <HeroSummonEntry>[
          HeroSummonEntry(
            heroKey: heroKey,
            heroNameAr: heroNameAr,
            heroNameEn: heroNameEn,
            unlockedNewHero: unlockedNewHero,
            heroShardsGranted: heroShardsGranted,
            genericShardsGranted: genericShardsGranted,
            xpBooksSmallGranted: xpBooksSmallGranted,
            xpBooksLargeGranted: xpBooksLargeGranted,
          ),
        ];

  factory HeroSummonResult.fromJson(Map<Object?, Object?> raw) {
    final String key = HeroCatalog.normalizeHeroKey(
      _readString(raw, const <String>['hero_key']) ?? 'hero_infantry_tariq',
    );
    final HeroDefinition def = HeroCatalog.byKey(key);
    final List<HeroSummonEntry> parsedDraws = <HeroSummonEntry>[];
    final Object? drawsObj = raw['draws'];
    if (drawsObj is List<Object?>) {
      for (final Object? item in drawsObj) {
        if (item is Map<Object?, Object?>) {
          parsedDraws.add(HeroSummonEntry.fromJson(item));
        }
      }
    }
    return HeroSummonResult(
      mode: _readString(raw, const <String>['mode']) ?? 'free_daily',
      heroKey: key,
      heroNameAr: _readString(raw, const <String>['hero_name_ar']) ?? def.nameAr,
      heroNameEn: _readString(raw, const <String>['hero_name_en']) ?? def.nameEn,
      unlockedNewHero:
          _readBool(raw, const <String>['unlocked_new_hero']) ?? false,
      heroShardsGranted:
          _readInt(raw, const <String>['hero_shards_granted']) ?? 0,
      genericShardsGranted:
          _readInt(raw, const <String>['generic_shards_granted']) ?? 0,
      xpBooksSmallGranted:
          _readInt(raw, const <String>['xp_books_small_granted']) ?? 0,
      xpBooksLargeGranted:
          _readInt(raw, const <String>['xp_books_large_granted']) ?? 0,
      drawCount: _readInt(raw, const <String>['draw_count']) ??
          (parsedDraws.isNotEmpty ? parsedDraws.length : 1),
      bullionSpent: _readInt(raw, const <String>['bullion_spent']) ?? 0,
      draws: parsedDraws,
    );
  }
}

class HeroesSnapshot {
  const HeroesSnapshot({
    required this.heroes,
    this.maxMarchHeroes = 2,
    this.genericShards = 0,
    this.xpBooksSmall = 0,
    this.xpBooksLarge = 0,
    this.skillBooks = 0,
    this.recruitTickets = 0,
    this.freeSummonReady = true,
    this.nextFreeHeroSummonAt,
    this.summonResult,
    this.busyHeroKeys = const <String>[],
  });

  final List<PlayerHero> heroes;
  final int maxMarchHeroes;
  final int genericShards;
  final int xpBooksSmall;
  final int xpBooksLarge;
  final int skillBooks;
  final int recruitTickets;
  final bool freeSummonReady;
  final DateTime? nextFreeHeroSummonAt;
  final HeroSummonResult? summonResult;
  final List<String> busyHeroKeys;

  factory HeroesSnapshot.fromJson(Map<Object?, Object?> raw) {
    final List<PlayerHero> parsed = <PlayerHero>[];
    final Object? heroesObj = raw['heroes'];
    if (heroesObj is List<Object?>) {
      for (final Object? entry in heroesObj) {
        if (entry is Map<Object?, Object?>) {
          parsed.add(PlayerHero.fromJson(entry));
        }
      }
    }
    parsed.sort((PlayerHero a, PlayerHero b) {
      return a.definition.sortOrder.compareTo(b.definition.sortOrder);
    });

    final List<String> busy = <String>[];
    final Object? busyObj = raw['busy_hero_keys'];
    if (busyObj is List<Object?>) {
      for (final Object? item in busyObj) {
        if (item != null) {
          final String clean = item.toString().trim().toLowerCase();
          if (clean.isNotEmpty) {
            busy.add(clean);
          }
        }
      }
    }

    final Object? summonObj = raw['summon_result'];
    final HeroSummonResult? summonResult = summonObj is Map<Object?, Object?>
        ? HeroSummonResult.fromJson(summonObj)
        : null;
    final String? nextFreeStr =
        _readString(raw, const <String>['next_free_hero_summon_at']);
    final DateTime? nextFreeAt =
        nextFreeStr != null ? DateTime.tryParse(nextFreeStr) : null;

    return HeroesSnapshot(
      heroes: parsed.isEmpty ? PlayerHero.starterRoster() : parsed,
      maxMarchHeroes:
          (_readInt(raw, const <String>['max_march_heroes']) ?? 2).clamp(2, 5),
      genericShards:
          (_readInt(raw, const <String>['generic_shards']) ?? 0).clamp(0, 999999),
      xpBooksSmall:
          (_readInt(raw, const <String>['xp_books_small']) ?? 0).clamp(0, 999999),
      xpBooksLarge:
          (_readInt(raw, const <String>['xp_books_large']) ?? 0).clamp(0, 999999),
      skillBooks:
          (_readInt(raw, const <String>['skill_books']) ?? 0).clamp(0, 999999),
      recruitTickets:
          (_readInt(raw, const <String>['recruit_tickets']) ?? 0).clamp(0, 999999),
      freeSummonReady:
          _readBool(raw, const <String>['free_summon_ready']) ?? true,
      nextFreeHeroSummonAt: nextFreeAt,
      summonResult: summonResult,
      busyHeroKeys: busy,
    );
  }
}

class HeroesState {
  const HeroesState({
    this.isLoading = false,
    this.isMutating = false,
    this.mutatingHeroKey,
    this.heroes = const <PlayerHero>[],
    this.maxMarchHeroes = 2,
    this.genericShards = 0,
    this.xpBooksSmall = 0,
    this.xpBooksLarge = 0,
    this.skillBooks = 0,
    this.recruitTickets = 0,
    this.freeSummonReady = true,
    this.nextFreeHeroSummonAt,
    this.lastSummonResult,
    this.busyHeroKeys = const <String>[],
    this.errorMessage,
    this.feedbackMessage,
    this.isOffline = false,
  });

  final bool isLoading;
  final bool isMutating;
  final String? mutatingHeroKey;
  final List<PlayerHero> heroes;
  final int maxMarchHeroes;
  final int genericShards;
  final int xpBooksSmall;
  final int xpBooksLarge;
  final int skillBooks;
  final int recruitTickets;
  final bool freeSummonReady;
  final DateTime? nextFreeHeroSummonAt;
  final HeroSummonResult? lastSummonResult;
  final List<String> busyHeroKeys;
  final String? errorMessage;
  final String? feedbackMessage;
  final bool isOffline;

  List<PlayerHero> get unlockedHeroes =>
      heroes.where((PlayerHero h) => h.isUnlocked).toList();

  List<PlayerHero> get garrisonHeroes =>
      HeroBonusesCalculator.pickGarrisonHeroes(heroes);

  int get totalPower => HeroBonusesCalculator.totalHeroesPower(heroes);

  bool isHeroBusy(String heroKey) =>
      busyHeroKeys.contains(heroKey.trim().toLowerCase());

  PlayerHero? heroByKey(String heroKey) {
    final String clean = heroKey.trim().toLowerCase();
    for (final PlayerHero h in heroes) {
      if (h.heroKey == clean) {
        return h;
      }
    }
    return null;
  }

  List<PlayerHero> filteredByClass(UnitType? unitClass) {
    if (unitClass == null) {
      return heroes;
    }
    return heroes
        .where((PlayerHero h) => h.definition.unitClass == unitClass)
        .toList();
  }

  HeroesState copyWith({
    bool? isLoading,
    bool? isMutating,
    String? mutatingHeroKey,
    bool clearMutatingHeroKey = false,
    List<PlayerHero>? heroes,
    int? maxMarchHeroes,
    int? genericShards,
    int? xpBooksSmall,
    int? xpBooksLarge,
    int? skillBooks,
    int? recruitTickets,
    bool? freeSummonReady,
    DateTime? nextFreeHeroSummonAt,
    HeroSummonResult? lastSummonResult,
    List<String>? busyHeroKeys,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
    bool? isOffline,
  }) {
    return HeroesState(
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      mutatingHeroKey:
          clearMutatingHeroKey ? null : (mutatingHeroKey ?? this.mutatingHeroKey),
      heroes: heroes ?? this.heroes,
      maxMarchHeroes: maxMarchHeroes ?? this.maxMarchHeroes,
      genericShards: genericShards ?? this.genericShards,
      xpBooksSmall: xpBooksSmall ?? this.xpBooksSmall,
      xpBooksLarge: xpBooksLarge ?? this.xpBooksLarge,
      skillBooks: skillBooks ?? this.skillBooks,
      recruitTickets: recruitTickets ?? this.recruitTickets,
      freeSummonReady: freeSummonReady ?? this.freeSummonReady,
      nextFreeHeroSummonAt: nextFreeHeroSummonAt ?? this.nextFreeHeroSummonAt,
      lastSummonResult: lastSummonResult ?? this.lastSummonResult,
      busyHeroKeys: busyHeroKeys ?? this.busyHeroKeys,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedbackMessage ? null : (feedbackMessage ?? this.feedbackMessage),
      isOffline: isOffline ?? this.isOffline,
    );
  }
}

Object? _firstPresent(Map<Object?, Object?> raw, List<String> keys) {
  for (final String key in keys) {
    if (raw.containsKey(key) && raw[key] != null) {
      return raw[key];
    }
  }
  return null;
}

String? _readString(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value == null) {
    return null;
  }
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}

bool? _readBool(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final String lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') {
      return true;
    }
    if (lower == 'false' || lower == '0') {
      return false;
    }
  }
  return null;
}

int? _readInt(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}
