enum ServerDecree {
  none('none'),
  devDecree('dev_decree'),
  warDecree('war_decree'),
  prosperityDecree('prosperity_decree'),
  marchDecree('march_decree');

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
        ServerDecree.none => isArabic ? 'لا توجد استراتيجية مفعّلة' : 'No Active Strategy',
        ServerDecree.devDecree => isArabic ? 'استراتيجية البناء والتطوير' : 'Development Strategy',
        ServerDecree.warDecree => isArabic ? 'استراتيجية الحرب والفتح' : 'Warfare Strategy',
        ServerDecree.prosperityDecree =>
          isArabic ? 'استراتيجية الازدهار والموارد' : 'Prosperity Strategy',
        ServerDecree.marchDecree =>
          isArabic ? 'استراتيجية التعبئة السريعة' : 'Rapid Mobilization',
      };

  String effectSummary({required bool isArabic}) => switch (this) {
        ServerDecree.none =>
          isArabic ? 'يفعّلها ملك السيرفر لمدة 24 ساعة' : 'Activated by the King for 24h',
        ServerDecree.devDecree =>
          isArabic ? 'تقليل وقت البناء والبحث 20% لجميع السيرفر' : '-20% Build & Research Time server-wide',
        ServerDecree.warDecree =>
          isArabic ? 'هجوم ودفاع القوات +15% لجميع السيرفر' : '+15% Troop Attack & Defense server-wide',
        ServerDecree.prosperityDecree =>
          isArabic ? 'إنتاج وسرعة جمع الموارد +25% لجميع السيرفر' : '+25% Production & Gather Speed server-wide',
        ServerDecree.marchDecree =>
          isArabic ? 'سرعة المسيرة والتعزيز +20% لجميع السيرفر' : '+20% March Speed server-wide',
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

extension RoyalTitleSlotX on RoyalTitleSlot {
  bool get isPunishment => titleKey.startsWith('punish_');
  bool get hasHolder => holderName != null && holderName!.isNotEmpty;
}

final class RoyalTitleCatalog {
  const RoyalTitleCatalog._();

  static const List<RoyalTitleSlot> defaultSlots = <RoyalTitleSlot>[
    // Row 1: Top 3 Royal Positions
    RoyalTitleSlot(
      titleKey: 'counselor',
      titleAr: 'المستشار',
      titleEn: 'Counselor',
      buffSummaryAr: 'دفاع القوات +10% • سرعة البحث +8%',
      buffSummaryEn: 'Troop Defense +10% • Research Speed +8%',
    ),
    RoyalTitleSlot(
      titleKey: 'grand_vizier',
      titleAr: 'الوزير',
      titleEn: 'Grand Vizier',
      buffSummaryAr: 'سرعة البناء +12% • سرعة البحث +10%',
      buffSummaryEn: 'Build Speed +12% • Research Speed +10%',
    ),
    RoyalTitleSlot(
      titleKey: 'marshal',
      titleAr: 'المارشال',
      titleEn: 'Field Marshal',
      buffSummaryAr: 'هجوم القوات +12% • سعة المسيرة +8%',
      buffSummaryEn: 'Troop Attack +12% • March Capacity +8%',
    ),
    // Row 2: 4 Royal Positions
    RoyalTitleSlot(
      titleKey: 'treasurer',
      titleAr: 'أمين الخزينة',
      titleEn: 'Royal Treasurer',
      buffSummaryAr: 'إنتاج الكاش والموارد +15%',
      buffSummaryEn: 'Cash & Resource Production +15%',
    ),
    RoyalTitleSlot(
      titleKey: 'chief_justice',
      titleAr: 'قاضي القضاة',
      titleEn: 'Chief Justice',
      buffSummaryAr: 'سرعة التدريب +12% • نقاط القوة +5%',
      buffSummaryEn: 'Training Speed +12% • Troop HP +5%',
    ),
    RoyalTitleSlot(
      titleKey: 'mufti',
      titleAr: 'المفتي',
      titleEn: 'Grand Mufti',
      buffSummaryAr: 'سرعة علاج الجرحى +18% • سعة المستشفى +10%',
      buffSummaryEn: 'Healing Speed +18% • Hospital Capacity +10%',
    ),
    RoyalTitleSlot(
      titleKey: 'queen',
      titleAr: 'الملكة',
      titleEn: 'The Queen',
      buffSummaryAr: 'سرعة المسيرة +15% • جمع الموارد +15%',
      buffSummaryEn: 'March Speed +15% • Gather Speed +15%',
    ),
    // Enemy Punishments Row 1
    RoyalTitleSlot(
      titleKey: 'punish_lazy',
      titleAr: 'كسول',
      titleEn: 'Slacker',
      buffSummaryAr: 'سرعة البناء -15% • إنتاج الموارد -10%',
      buffSummaryEn: 'Build Speed -15% • Production -10%',
    ),
    RoyalTitleSlot(
      titleKey: 'punish_coward',
      titleAr: 'جبان',
      titleEn: 'Coward',
      buffSummaryAr: 'هجوم القوات -15%',
      buffSummaryEn: 'Troop Attack -15%',
    ),
    RoyalTitleSlot(
      titleKey: 'punish_fool',
      titleAr: 'غبي',
      titleEn: 'Fool',
      buffSummaryAr: 'سرعة البحث -15%',
      buffSummaryEn: 'Research Speed -15%',
    ),
    RoyalTitleSlot(
      titleKey: 'punish_jester',
      titleAr: 'مهرج',
      titleEn: 'Jester',
      buffSummaryAr: 'دفاع القوات -12%',
      buffSummaryEn: 'Troop Defense -12%',
    ),
    // Enemy Punishments Row 2
    RoyalTitleSlot(
      titleKey: 'punish_prisoner',
      titleAr: 'أسير',
      titleEn: 'Prisoner',
      buffSummaryAr: 'سرعة التدريب -20%',
      buffSummaryEn: 'Training Speed -20%',
    ),
    RoyalTitleSlot(
      titleKey: 'punish_mad',
      titleAr: 'مجنون',
      titleEn: 'Madman',
      buffSummaryAr: 'سرعة المسيرة -15%',
      buffSummaryEn: 'March Speed -15%',
    ),
    RoyalTitleSlot(
      titleKey: 'punish_thief',
      titleAr: 'لص',
      titleEn: 'Thief',
      buffSummaryAr: 'إنتاج الكاش والموارد -20%',
      buffSummaryEn: 'Cash & Resource Production -20%',
    ),
    RoyalTitleSlot(
      titleKey: 'punish_spy',
      titleAr: 'جاسوس',
      titleEn: 'Spy',
      buffSummaryAr: 'سعة الحمولة والجمع -15%',
      buffSummaryEn: 'Load & Gather Speed -15%',
    ),
  ];

  static List<RoyalTitleSlot> mergeWithServer(List<RoyalTitleSlot> serverSlots) {
    final Map<String, RoyalTitleSlot> byKey = <String, RoyalTitleSlot>{
      for (final RoyalTitleSlot s in serverSlots) s.titleKey: s,
    };
    final List<RoyalTitleSlot> merged = <RoyalTitleSlot>[];
    final Set<String> seen = <String>{};
    for (final RoyalTitleSlot def in defaultSlots) {
      seen.add(def.titleKey);
      merged.add(byKey[def.titleKey] ?? def);
    }
    for (final RoyalTitleSlot extra in serverSlots) {
      if (!seen.contains(extra.titleKey)) {
        merged.add(extra);
      }
    }
    return merged;
  }
}
