import 'package:flutter/material.dart';

class EventRewardEntry {
  const EventRewardEntry({
    required this.labelAr,
    required this.labelEn,
    required this.quantity,
    required this.assetPath,
    required this.rarityColor,
    this.itemKey,
    this.isBullion = false,
  });

  final String? itemKey;
  final String labelAr;
  final String labelEn;
  final int quantity;
  final String assetPath;
  final Color rarityColor;
  final bool isBullion;
}

class EventChestSpec {
  const EventChestSpec({
    required this.index,
    required this.requiredScore,
    required this.chestAssetPath,
    required this.fallbackAssetPath,
    required this.tierColor,
    required this.rewards,
  });

  final int index;
  final int requiredScore;
  final String chestAssetPath;
  final String fallbackAssetPath;
  final Color tierColor;
  final List<EventRewardEntry> rewards;
}

class EventRankTierSpec {
  const EventRankTierSpec({
    required this.rankLabelAr,
    required this.rankLabelEn,
    required this.minRank,
    required this.maxRank,
    required this.rewards,
  });

  final String rankLabelAr;
  final String rankLabelEn;
  final int minRank;
  final int maxRank;
  final List<EventRewardEntry> rewards;
}

class EventDefinition {
  const EventDefinition({
    required this.eventKey,
    required this.titleAr,
    required this.titleEn,
    required this.periodHours,
    required this.minRankScore,
    required this.bannerAssetPath,
    required this.fallbackBannerAssetPath,
    required this.ruleCardTitleAr,
    required this.ruleCardTitleEn,
    required this.ruleDescriptionAr,
    required this.ruleDescriptionEn,
    required this.chests,
    required this.rankTiers,
  });

  final String eventKey;
  final String titleAr;
  final String titleEn;
  final int periodHours;
  final int minRankScore;
  final String bannerAssetPath;
  final String fallbackBannerAssetPath;
  final String ruleCardTitleAr;
  final String ruleCardTitleEn;
  final String ruleDescriptionAr;
  final String ruleDescriptionEn;
  final List<EventChestSpec> chests;
  final List<EventRankTierSpec> rankTiers;

  int get periodSeconds => periodHours * 3600;
  int get maxChestScore => chests.isEmpty ? 1 : chests.last.requiredScore;
}

class EventLeaderboardEntry {
  const EventLeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.displayName,
    required this.score,
    this.allianceTag,
  });

  final int rank;
  final String userId;
  final String displayName;
  final String? allianceTag;
  final int score;

  factory EventLeaderboardEntry.fromJson(Map<Object?, Object?> json) {
    return EventLeaderboardEntry(
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] ?? '').toString(),
      displayName: (json['display_name'] ?? 'Commander').toString(),
      allianceTag: json['alliance_tag']?.toString(),
      score: (json['score'] as num?)?.toInt() ?? 0,
    );
  }
}

class ActiveEventStatus {
  const ActiveEventStatus({
    required this.eventKey,
    required this.cycleId,
    required this.periodSeconds,
    required this.endsAtUtc,
    required this.minRankScore,
    required this.myScore,
    required this.claimedChests,
    required this.leaderboard,
    this.myRank,
    this.previousCycleId,
    this.previousUnclaimedRank,
  });

  final String eventKey;
  final int cycleId;
  final int periodSeconds;
  final DateTime endsAtUtc;
  final int minRankScore;
  final int myScore;
  final int? myRank;
  final Set<int> claimedChests;
  final List<EventLeaderboardEntry> leaderboard;
  final int? previousCycleId;
  final int? previousUnclaimedRank;

  bool isChestClaimed(int index) => claimedChests.contains(index);

  int claimableCountFor(EventDefinition def) {
    int count = 0;
    for (final EventChestSpec c in def.chests) {
      if (myScore >= c.requiredScore && !claimedChests.contains(c.index)) {
        count++;
      }
    }
    if (previousUnclaimedRank != null && previousUnclaimedRank! <= 15) {
      count++;
    }
    return count;
  }

  ActiveEventStatus copyWith({
    int? myScore,
    Set<int>? claimedChests,
    int? previousUnclaimedRank,
    bool clearPreviousUnclaimedRank = false,
  }) {
    return ActiveEventStatus(
      eventKey: eventKey,
      cycleId: cycleId,
      periodSeconds: periodSeconds,
      endsAtUtc: endsAtUtc,
      minRankScore: minRankScore,
      myScore: myScore ?? this.myScore,
      myRank: myRank,
      claimedChests: claimedChests ?? this.claimedChests,
      leaderboard: leaderboard,
      previousCycleId: previousCycleId,
      previousUnclaimedRank: clearPreviousUnclaimedRank
          ? null
          : (previousUnclaimedRank ?? this.previousUnclaimedRank),
    );
  }

  factory ActiveEventStatus.fromJson(Map<Object?, Object?> json) {
    final List<Object?> rawClaimed =
        (json['claimed_chests'] as List<Object?>?) ?? const <Object?>[];
    final Set<int> claimed = <int>{
      for (final Object? item in rawClaimed)
        if (item is num) item.toInt(),
    };
    final List<Object?> rawBoard =
        (json['leaderboard'] as List<Object?>?) ?? const <Object?>[];
    final List<EventLeaderboardEntry> board = <EventLeaderboardEntry>[
      for (final Object? row in rawBoard)
        if (row is Map<Object?, Object?>) EventLeaderboardEntry.fromJson(row),
    ];
    final DateTime endsAt =
        DateTime.tryParse((json['ends_at'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc().add(const Duration(hours: 4));

    return ActiveEventStatus(
      eventKey: (json['event_key'] ?? 'construction_race').toString(),
      cycleId: (json['cycle_id'] as num?)?.toInt() ?? 0,
      periodSeconds: (json['period_seconds'] as num?)?.toInt() ?? 14400,
      endsAtUtc: endsAt,
      minRankScore: (json['min_rank_score'] as num?)?.toInt() ?? 3000,
      myScore: (json['my_score'] as num?)?.toInt() ?? 0,
      myRank: (json['my_rank'] as num?)?.toInt(),
      claimedChests: claimed,
      leaderboard: board,
      previousCycleId: (json['previous_cycle_id'] as num?)?.toInt(),
      previousUnclaimedRank: (json['previous_unclaimed_rank'] as num?)?.toInt(),
    );
  }
}
