import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum RankingCategory {
  power('power'),
  science('science');

  const RankingCategory(this.key);

  final String key;

  String label({required bool isArabic}) {
    switch (this) {
      case RankingCategory.power:
        return isArabic ? 'إجمالي القوة' : 'Total Power';
      case RankingCategory.science:
        return isArabic ? 'قوة العلوم' : 'Science Power';
    }
  }

  String scoreLabel({required bool isArabic}) {
    switch (this) {
      case RankingCategory.power:
        return isArabic ? 'القوة' : 'Power';
      case RankingCategory.science:
        return isArabic ? 'العلوم' : 'Science';
    }
  }

  IconData get icon {
    switch (this) {
      case RankingCategory.power:
        return LucideIcons.shield;
      case RankingCategory.science:
        return LucideIcons.atom;
    }
  }

  Color get accentColor {
    switch (this) {
      case RankingCategory.power:
        return AppColors.goldBright;
      case RankingCategory.science:
        return AppColors.neonTechAccent;
    }
  }

  static RankingCategory fromKey(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    if (clean == RankingCategory.science.key) {
      return RankingCategory.science;
    }
    return RankingCategory.power;
  }
}

/// Privacy-safe public leaderboard entry (deliberately excludes HQ coordinates).
class RankedPlayerEntry {
  const RankedPlayerEntry({
    required this.rank,
    required this.playerId,
    required this.displayName,
    required this.accountCode,
    required this.avatarId,
    required this.titleKey,
    required this.frameKey,
    required this.hqLevel,
    required this.commanderLevel,
    required this.vipLevel,
    required this.totalPower,
    required this.sciencePower,
    required this.score,
    required this.isSelf,
    this.allianceTag,
    this.allianceName,
  });

  final int rank;
  final String playerId;
  final String displayName;
  final String accountCode;
  final String avatarId;
  final String titleKey;
  final String frameKey;
  final String? allianceTag;
  final String? allianceName;
  final int hqLevel;
  final int commanderLevel;
  final int vipLevel;
  final int totalPower;
  final int sciencePower;
  final int score;
  final bool isSelf;

  factory RankedPlayerEntry.fromJson(Map<Object?, Object?> raw) {
    return RankedPlayerEntry(
      rank: _readInt(raw['rank']) ?? 0,
      playerId: (raw['player_id'] ?? '').toString().trim(),
      displayName: _nonEmpty(raw['display_name']) ?? 'قائد',
      accountCode: _nonEmpty(raw['account_code']) ?? 'KOM-PLAYER',
      avatarId: _nonEmpty(raw['avatar_id']) ?? 'exec_gold',
      titleKey: _nonEmpty(raw['title_key']) ?? 'founder',
      frameKey: _nonEmpty(raw['frame_key']) ?? 'bronze_edge',
      allianceTag: _nonEmpty(raw['alliance_tag']),
      allianceName: _nonEmpty(raw['alliance_name']),
      hqLevel: (_readInt(raw['hq_level']) ?? 1).clamp(1, 30),
      commanderLevel: (_readInt(raw['commander_level']) ?? 1).clamp(1, 100),
      vipLevel: (_readInt(raw['vip_level']) ?? 1).clamp(1, 15),
      totalPower: _readInt(raw['total_power']) ?? 0,
      sciencePower: _readInt(raw['science_power']) ?? 0,
      score: _readInt(raw['score']) ?? 0,
      isSelf: raw['is_self'] == true,
    );
  }
}

class RankingsSnapshot {
  const RankingsSnapshot({
    required this.category,
    required this.totalPlayers,
    required this.entries,
    this.myEntry,
  });

  final RankingCategory category;
  final int totalPlayers;
  final List<RankedPlayerEntry> entries;
  final RankedPlayerEntry? myEntry;

  factory RankingsSnapshot.fromJson(Map<Object?, Object?> raw) {
    final List<RankedPlayerEntry> parsedEntries = <RankedPlayerEntry>[];
    final Object? entriesObj = raw['entries'];
    if (entriesObj is List<Object?>) {
      for (final Object? item in entriesObj) {
        if (item is Map<Object?, Object?>) {
          parsedEntries.add(RankedPlayerEntry.fromJson(item));
        }
      }
    }
    final Object? myObj = raw['my_entry'];
    return RankingsSnapshot(
      category: RankingCategory.fromKey(raw['category']?.toString()),
      totalPlayers: _readInt(raw['total_players']) ?? parsedEntries.length,
      entries: parsedEntries,
      myEntry:
          myObj is Map<Object?, Object?> ? RankedPlayerEntry.fromJson(myObj) : null,
    );
  }
}

class RankingsState {
  const RankingsState({
    this.selectedCategory = RankingCategory.power,
    this.isLoading = false,
    this.isOffline = false,
    this.errorMessage,
    this.totalPlayersByCategory = const <RankingCategory, int>{},
    this.entriesByCategory = const <RankingCategory, List<RankedPlayerEntry>>{},
    this.myEntryByCategory = const <RankingCategory, RankedPlayerEntry?>{},
  });

  final RankingCategory selectedCategory;
  final bool isLoading;
  final bool isOffline;
  final String? errorMessage;
  final Map<RankingCategory, int> totalPlayersByCategory;
  final Map<RankingCategory, List<RankedPlayerEntry>> entriesByCategory;
  final Map<RankingCategory, RankedPlayerEntry?> myEntryByCategory;

  List<RankedPlayerEntry> get activeEntries =>
      entriesByCategory[selectedCategory] ?? const <RankedPlayerEntry>[];

  RankedPlayerEntry? get activeMyEntry => myEntryByCategory[selectedCategory];

  int get activeTotalPlayers =>
      totalPlayersByCategory[selectedCategory] ?? activeEntries.length;

  bool hasLoadedCategory(RankingCategory category) =>
      entriesByCategory.containsKey(category);

  RankingsState copyWith({
    RankingCategory? selectedCategory,
    bool? isLoading,
    bool? isOffline,
    String? errorMessage,
    bool clearErrorMessage = false,
    Map<RankingCategory, int>? totalPlayersByCategory,
    Map<RankingCategory, List<RankedPlayerEntry>>? entriesByCategory,
    Map<RankingCategory, RankedPlayerEntry?>? myEntryByCategory,
  }) {
    return RankingsState(
      selectedCategory: selectedCategory ?? this.selectedCategory,
      isLoading: isLoading ?? this.isLoading,
      isOffline: isOffline ?? this.isOffline,
      errorMessage: clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      totalPlayersByCategory:
          totalPlayersByCategory ?? this.totalPlayersByCategory,
      entriesByCategory: entriesByCategory ?? this.entriesByCategory,
      myEntryByCategory: myEntryByCategory ?? this.myEntryByCategory,
    );
  }
}

int? _readInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

String? _nonEmpty(Object? raw) {
  if (raw == null) return null;
  final String trimmed = raw.toString().trim();
  return trimmed.isEmpty ? null : trimmed;
}
