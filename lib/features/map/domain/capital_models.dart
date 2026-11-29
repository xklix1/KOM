enum ServerDecree {
  none('none'),
  devDecree('dev_decree'),
  warDecree('war_decree'),
  prosperityDecree('prosperity_decree');

  const ServerDecree(this.key);

  final String key;

  static ServerDecree fromKey(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    for (final ServerDecree d in ServerDecree.values) {
      if (d.key == clean) {
        return d;
      }
    }
    return ServerDecree.none;
  }

  String label({required bool isArabic}) => switch (this) {
        ServerDecree.none => isArabic ? 'لا توجد مخطوطة مفعّلة' : 'No Active Decree',
        ServerDecree.devDecree => isArabic ? 'مخطوطة التطوير' : 'Decree of Development',
        ServerDecree.warDecree => isArabic ? 'مخطوطة الحرب' : 'Decree of War',
        ServerDecree.prosperityDecree =>
          isArabic ? 'مخطوطة الازدهار' : 'Decree of Prosperity',
      };

  String effectSummary({required bool isArabic}) => switch (this) {
        ServerDecree.none =>
          isArabic ? 'يختارها ملك السيرفر لمدة 24 ساعة' : 'Chosen by the Server King for 24h',
        ServerDecree.devDecree =>
          isArabic ? 'تقليل وقت البناء والبحث 20% لجميع السيرفر' : '-20% Build & Research Time server-wide',
        ServerDecree.warDecree =>
          isArabic ? 'هجوم ودفاع القوات +15% لجميع السيرفر' : '+15% Troop Attack & Defense server-wide',
        ServerDecree.prosperityDecree =>
          isArabic ? 'إنتاج وسرعة جمع الموارد +25% لجميع السيرفر' : '+25% Production & Gather Speed server-wide',
      };
}

class RoyalTitleSlot {
  const RoyalTitleSlot({
    required this.titleKey,
    required this.titleAr,
    required this.titleEn,
    required this.buffSummaryAr,
    required this.buffSummaryEn,
    this.holderUserId,
    this.holderName,
  });

  final String titleKey;
  final String titleAr;
  final String titleEn;
  final String buffSummaryAr;
  final String buffSummaryEn;
  final String? holderUserId;
  final String? holderName;

  factory RoyalTitleSlot.fromJson(Map<Object?, Object?> raw) {
    return RoyalTitleSlot(
      titleKey: (raw['title_key'] ?? '').toString().trim(),
      titleAr: (raw['title_ar'] ?? '').toString().trim(),
      titleEn: (raw['title_en'] ?? '').toString().trim(),
      buffSummaryAr: (raw['buff_summary_ar'] ?? '').toString().trim(),
      buffSummaryEn: (raw['buff_summary_en'] ?? '').toString().trim(),
      holderUserId: raw['holder_user_id']?.toString().trim(),
      holderName: raw['holder_name']?.toString().trim(),
    );
  }
}

class CapitalOccupationEntry {
  const CapitalOccupationEntry({
    required this.allianceId,
    required this.allianceName,
    required this.allianceTag,
    required this.occupiedSeconds,
  });

  final String allianceId;
  final String allianceName;
  final String allianceTag;
  final int occupiedSeconds;

  factory CapitalOccupationEntry.fromJson(Map<Object?, Object?> raw) {
    final Object? sec = raw['occupied_seconds'];
    return CapitalOccupationEntry(
      allianceId: (raw['alliance_id'] ?? '').toString().trim(),
      allianceName: (raw['alliance_name'] ?? '').toString().trim(),
      allianceTag: (raw['alliance_tag'] ?? '').toString().trim(),
      occupiedSeconds: sec is num ? sec.toInt() : int.tryParse('$sec') ?? 0,
    );
  }
}

class CapitalSnapshot {
  const CapitalSnapshot({
    this.warActive = false,
    this.warEndsAt,
    this.nextWarAt,
    this.kingUserId,
    this.kingAllianceId,
    this.kingName,
    this.kingAllianceTag,
    this.activeDecree = ServerDecree.none,
    this.decreeEndsAt,
    this.royalTitles = const <RoyalTitleSlot>[],
    this.occupationLeaderboard = const <CapitalOccupationEntry>[],
  });

  final bool warActive;
  final DateTime? warEndsAt;
  final DateTime? nextWarAt;
  final String? kingUserId;
  final String? kingAllianceId;
  final String? kingName;
  final String? kingAllianceTag;
  final ServerDecree activeDecree;
  final DateTime? decreeEndsAt;
  final List<RoyalTitleSlot> royalTitles;
  final List<CapitalOccupationEntry> occupationLeaderboard;

  factory CapitalSnapshot.fromJson(Map<Object?, Object?> raw) {
    final Object? csObj = raw['capital_state'];
    final Map<Object?, Object?> cs =
        csObj is Map<Object?, Object?> ? csObj : const <Object?, Object?>{};

    final List<RoyalTitleSlot> titles = <RoyalTitleSlot>[];
    final Object? titlesObj = raw['royal_titles'];
    if (titlesObj is List<Object?>) {
      for (final Object? entry in titlesObj) {
        if (entry is Map<Object?, Object?>) {
          titles.add(RoyalTitleSlot.fromJson(entry));
        }
      }
    }

    final List<CapitalOccupationEntry> occ = <CapitalOccupationEntry>[];
    final Object? occObj = raw['occupation_leaderboard'];
    if (occObj is List<Object?>) {
      for (final Object? entry in occObj) {
        if (entry is Map<Object?, Object?>) {
          occ.add(CapitalOccupationEntry.fromJson(entry));
        }
      }
    }

    return CapitalSnapshot(
      warActive: cs['war_active'] == true,
      warEndsAt: DateTime.tryParse((cs['war_ends_at'] ?? '').toString()),
      nextWarAt: DateTime.tryParse((cs['next_war_at'] ?? '').toString()),
      kingUserId: _nonEmpty(cs['king_user_id']),
      kingAllianceId: _nonEmpty(cs['king_alliance_id']),
      kingName: _nonEmpty(cs['king_name']),
      kingAllianceTag: _nonEmpty(cs['king_alliance_tag']),
      activeDecree: ServerDecree.fromKey(cs['active_decree']?.toString()),
      decreeEndsAt: DateTime.tryParse((cs['decree_ends_at'] ?? '').toString()),
      royalTitles: titles,
      occupationLeaderboard: occ,
    );
  }

  static String? _nonEmpty(Object? val) {
    final String s = (val ?? '').toString().trim();
    return s.isEmpty || s == 'null' ? null : s;
  }
}
