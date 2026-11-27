import 'dart:math' as math;

import 'package:kom/features/hq/domain/operating_economy.dart';

class SovereignProjectConfig {
  const SovereignProjectConfig({
    required this.projectKey,
    required this.sortOrder,
    required this.nameAr,
    required this.nameEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.minMembers,
    required this.minHqLevel,
    required this.targetCash,
    required this.targetDarkMatter,
    required this.cashYieldPerHour,
    required this.bullionYieldPerDay,
    this.dividendCapHours = 24,
    this.enabled = true,
  });

  final String projectKey;
  final int sortOrder;
  final String nameAr;
  final String nameEn;
  final String subtitleAr;
  final String subtitleEn;
  final int minMembers;
  final int minHqLevel;
  final int targetCash;
  final int targetDarkMatter;
  final int cashYieldPerHour;
  final int bullionYieldPerDay;
  final int dividendCapHours;
  final bool enabled;

  factory SovereignProjectConfig.fromJson(Map<Object?, Object?> raw) {
    return SovereignProjectConfig(
      projectKey: _readString(raw['project_key']) ?? '',
      sortOrder: _readInt(raw['sort_order']) ?? 1,
      nameAr: _readString(raw['name_ar']) ?? '',
      nameEn: _readString(raw['name_en']) ?? '',
      subtitleAr: _readString(raw['subtitle_ar']) ?? '',
      subtitleEn: _readString(raw['subtitle_en']) ?? '',
      minMembers: _readInt(raw['min_members']) ?? 1,
      minHqLevel: _readInt(raw['min_hq_level']) ?? 10,
      targetCash: _readInt(raw['target_cash']) ?? 1,
      targetDarkMatter: _readInt(raw['target_dark_matter']) ?? 0,
      cashYieldPerHour: _readInt(raw['cash_yield_per_hour']) ?? 0,
      bullionYieldPerDay: _readInt(raw['bullion_yield_per_day']) ?? 0,
      dividendCapHours: _readInt(raw['dividend_cap_hours']) ?? 24,
      enabled: raw['enabled'] is bool ? raw['enabled']! as bool : true,
    );
  }
}

final class SovereignProjectCatalog {
  const SovereignProjectCatalog._();

  static const SovereignProjectConfig gigafactory = SovereignProjectConfig(
    projectKey: 'gigafactory',
    sortOrder: 1,
    nameAr: 'مجمع أشباه الموصلات والرقائق',
    nameEn: 'Semiconductor Gigafactory',
    subtitleAr:
        'أول مشروع سيادي للتحالف ينتج عائدا مستمرا من الكاش والسبائك.',
    subtitleEn:
        'First sovereign alliance hub generating steady cash and bullion.',
    minMembers: 1,
    minHqLevel: 10,
    targetCash: 2500000,
    targetDarkMatter: 0,
    cashYieldPerHour: 180000,
    bullionYieldPerDay: 2,
    dividendCapHours: 24,
  );

  static const SovereignProjectConfig zohrField = SovereignProjectConfig(
    projectKey: 'zohr_field',
    sortOrder: 2,
    nameAr: 'امتياز حقل غاز ظهر الطبيعي',
    nameEn: 'Zohr Offshore Gas Field',
    subtitleAr: 'امتياز طاقة بحري يضاعف تدفقات السيولة الدورية للمساهمين.',
    subtitleEn:
        'Offshore energy concession multiplying periodic shareholder dividends.',
    minMembers: 1,
    minHqLevel: 14,
    targetCash: 8000000,
    targetDarkMatter: 0,
    cashYieldPerHour: 620000,
    bullionYieldPerDay: 4,
    dividendCapHours: 24,
  );

  static const SovereignProjectConfig asteroidMining = SovereignProjectConfig(
    projectKey: 'asteroid_mining',
    sortOrder: 3,
    nameAr: 'وكالة تعدين الكويكبات الفضائية',
    nameEn: 'Asteroid Mining Agency',
    subtitleAr: 'مشروع تعدين مداري يدمج تمويل الكاش والمادة المظلمة لعائد فضائي.',
    subtitleEn:
        'Orbital extraction project combining cash and dark matter funding.',
    minMembers: 1,
    minHqLevel: 18,
    targetCash: 22000000,
    targetDarkMatter: 150,
    cashYieldPerHour: 1850000,
    bullionYieldPerDay: 8,
    dividendCapHours: 24,
  );

  static const SovereignProjectConfig submarineCables = SovereignProjectConfig(
    projectKey: 'submarine_cables',
    sortOrder: 4,
    nameAr: 'شبكة الألياف البحرية العالمية',
    nameEn: 'Global Submarine Cable Grid',
    subtitleAr: 'شريان اتصالات عابر للقارات يتطلب تحالفا من عضوين على الأقل.',
    subtitleEn:
        'Intercontinental data backbone requiring an alliance with 2+ members.',
    minMembers: 2,
    minHqLevel: 22,
    targetCash: 55000000,
    targetDarkMatter: 400,
    cashYieldPerHour: 4800000,
    bullionYieldPerDay: 12,
    dividendCapHours: 24,
  );

  static const SovereignProjectConfig medicalCity = SovereignProjectConfig(
    projectKey: 'medical_city',
    sortOrder: 5,
    nameAr: 'المدينة الطبية العالمية المتكاملة',
    nameEn: 'Global Integrated Medical City',
    subtitleAr:
        'قمة المشاريع السيادية في KOM ويتطلب تحالفا من 3 أعضاء على الأقل.',
    subtitleEn:
        'Apex sovereign KOM project requiring an alliance with 3+ members.',
    minMembers: 3,
    minHqLevel: 26,
    targetCash: 120000000,
    targetDarkMatter: 900,
    cashYieldPerHour: 11000000,
    bullionYieldPerDay: 20,
    dividendCapHours: 24,
  );

  static const List<SovereignProjectConfig> defaults = <SovereignProjectConfig>[
    gigafactory,
    zohrField,
    asteroidMining,
    submarineCables,
    medicalCity,
  ];
}

class AllianceSovereignProject {
  const AllianceSovereignProject({
    required this.allianceId,
    required this.projectKey,
    this.fundedCash = 0,
    this.fundedDarkMatter = 0,
    this.status = 'funding',
    this.activatedAt,
    this.updatedAt,
  });

  final String allianceId;
  final String projectKey;
  final int fundedCash;
  final int fundedDarkMatter;
  final String status;
  final DateTime? activatedAt;
  final DateTime? updatedAt;

  bool get isActive => status == 'active';

  AllianceSovereignProject copyWith({
    String? allianceId,
    String? projectKey,
    int? fundedCash,
    int? fundedDarkMatter,
    String? status,
    DateTime? activatedAt,
    DateTime? updatedAt,
  }) {
    return AllianceSovereignProject(
      allianceId: allianceId ?? this.allianceId,
      projectKey: projectKey ?? this.projectKey,
      fundedCash: fundedCash ?? this.fundedCash,
      fundedDarkMatter: fundedDarkMatter ?? this.fundedDarkMatter,
      status: status ?? this.status,
      activatedAt: activatedAt ?? this.activatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory AllianceSovereignProject.fromJson(Map<Object?, Object?> raw) {
    return AllianceSovereignProject(
      allianceId: _readString(raw['alliance_id']) ?? '',
      projectKey: _readString(raw['project_key']) ?? '',
      fundedCash: _readInt(raw['funded_cash']) ?? 0,
      fundedDarkMatter: _readInt(raw['funded_dark_matter']) ?? 0,
      status: _readString(raw['status']) ?? 'funding',
      activatedAt: _readDateTime(raw['activated_at']),
      updatedAt: _readDateTime(raw['updated_at']),
    );
  }
}

class SovereignProjectContribution {
  const SovereignProjectContribution({
    required this.allianceId,
    required this.projectKey,
    required this.userId,
    this.contributedCash = 0,
    this.contributedDarkMatter = 0,
    this.lastClaimedAt,
    this.lastBullionClaimedAt,
    this.totalClaimedCash = 0,
    this.totalClaimedBullion = 0,
  });

  final String allianceId;
  final String projectKey;
  final String userId;
  final int contributedCash;
  final int contributedDarkMatter;
  final DateTime? lastClaimedAt;
  final DateTime? lastBullionClaimedAt;
  final int totalClaimedCash;
  final int totalClaimedBullion;

  factory SovereignProjectContribution.fromJson(Map<Object?, Object?> raw) {
    return SovereignProjectContribution(
      allianceId: _readString(raw['alliance_id']) ?? '',
      projectKey: _readString(raw['project_key']) ?? '',
      userId: _readString(raw['user_id']) ?? '',
      contributedCash: _readInt(raw['contributed_cash']) ?? 0,
      contributedDarkMatter: _readInt(raw['contributed_dark_matter']) ?? 0,
      lastClaimedAt: _readDateTime(raw['last_claimed_at']),
      lastBullionClaimedAt: _readDateTime(raw['last_bullion_claimed_at']),
      totalClaimedCash: _readInt(raw['total_claimed_cash']) ?? 0,
      totalClaimedBullion: _readInt(raw['total_claimed_bullion']) ?? 0,
    );
  }
}

class SovereignDividendQuote {
  const SovereignDividendQuote({
    required this.shareRatio,
    required this.sharePercent,
    required this.accruedCash,
    required this.accruedBullion,
    required this.memberCashPerHour,
    required this.memberBullionPerDay,
    required this.capHours,
    required this.isCapReached,
    required this.canClaim,
    required this.meetsMemberRequirement,
    required this.meetsHqRequirement,
    required this.remainingCashNeeded,
    required this.remainingDarkMatterNeeded,
    required this.fundingProgress,
  });

  final double shareRatio;
  final double sharePercent;
  final int accruedCash;
  final int accruedBullion;
  final int memberCashPerHour;
  final double memberBullionPerDay;
  final int capHours;
  final bool isCapReached;
  final bool canClaim;
  final bool meetsMemberRequirement;
  final bool meetsHqRequirement;
  final int remainingCashNeeded;
  final int remainingDarkMatterNeeded;
  final double fundingProgress;
}

final class SovereignProjectCalculator {
  const SovereignProjectCalculator._();

  static SovereignDividendQuote evaluate({
    required SovereignProjectConfig config,
    required AllianceSovereignProject? project,
    required List<SovereignProjectContribution> projectContributions,
    required String userId,
    required int allianceMemberCount,
    required int playerHqLevel,
    required DateTime serverNowUtc,
    EconomyGlobalConfig globalConfig = EconomyGlobalConfig.defaults,
  }) {
    final int dmRate = math.max(1, globalConfig.darkMatterToCashRate);
    final int fundedCash = project?.fundedCash ?? 0;
    final int fundedDm = project?.fundedDarkMatter ?? 0;
    final int remCash = math.max(0, config.targetCash - fundedCash);
    final int remDm = math.max(0, config.targetDarkMatter - fundedDm);

    final double totalTargetWeight =
        config.targetCash.toDouble() + config.targetDarkMatter.toDouble() * dmRate;
    final double fundedWeight =
        fundedCash.toDouble() + fundedDm.toDouble() * dmRate;
    final double fundingProgress = totalTargetWeight <= 0
        ? 1.0
        : (fundedWeight / totalTargetWeight).clamp(0.0, 1.0);

    final bool meetsMembers = allianceMemberCount >= config.minMembers;
    final bool meetsHq = playerHqLevel >= config.minHqLevel;

    double totalWeight = 0.0;
    SovereignProjectContribution? mine;
    for (final SovereignProjectContribution c in projectContributions) {
      final double w =
          c.contributedCash.toDouble() + c.contributedDarkMatter.toDouble() * dmRate;
      totalWeight += w;
      if (c.userId == userId) {
        mine = c;
      }
    }

    final double myWeight = mine == null
        ? 0.0
        : mine.contributedCash.toDouble() +
            mine.contributedDarkMatter.toDouble() * dmRate;
    final double shareRatio =
        (totalWeight > 0 && myWeight > 0) ? (myWeight / totalWeight) : 0.0;
    final int capHours = math.min(
      math.max(1, config.dividendCapHours),
      math.max(1, globalConfig.sovereignDividendCapHours),
    );
    final double capSeconds = capHours * 3600.0;

    int accruedCash = 0;
    int accruedBullion = 0;
    bool isCapReached = false;

    if (project != null && project.isActive && shareRatio > 0 && meetsMembers) {
      final DateTime nowUtc = serverNowUtc.toUtc();
      final DateTime cashAnchor =
          (mine?.lastClaimedAt ?? project.activatedAt ?? nowUtc).toUtc();
      final DateTime bullionAnchor = (mine?.lastBullionClaimedAt ??
              mine?.lastClaimedAt ??
              project.activatedAt ??
              nowUtc)
          .toUtc();

      final double rawCashSec =
          math.max(0, nowUtc.difference(cashAnchor).inSeconds).toDouble();
      final double rawBullionSec =
          math.max(0, nowUtc.difference(bullionAnchor).inSeconds).toDouble();

      final double cashElapsed = math.min(capSeconds, rawCashSec);
      final double bullionElapsed = math.min(capSeconds, rawBullionSec);
      isCapReached = rawCashSec >= capSeconds;

      accruedCash =
          (config.cashYieldPerHour * shareRatio * cashElapsed / 3600.0).floor();
      accruedBullion =
          (config.bullionYieldPerDay * shareRatio * bullionElapsed / 86400.0)
              .floor();
    }

    return SovereignDividendQuote(
      shareRatio: shareRatio,
      sharePercent: shareRatio * 100.0,
      accruedCash: accruedCash,
      accruedBullion: accruedBullion,
      memberCashPerHour: (config.cashYieldPerHour * shareRatio).round(),
      memberBullionPerDay: config.bullionYieldPerDay * shareRatio,
      capHours: capHours,
      isCapReached: isCapReached,
      canClaim:
          (project?.isActive ?? false) && meetsMembers && (accruedCash > 0 || accruedBullion > 0),
      meetsMemberRequirement: meetsMembers,
      meetsHqRequirement: meetsHq,
      remainingCashNeeded: remCash,
      remainingDarkMatterNeeded: remDm,
      fundingProgress: fundingProgress,
    );
  }
}

String? _readString(Object? value) {
  if (value is String) {
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return null;
}

int? _readInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

DateTime? _readDateTime(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim())?.toUtc();
  }
  return null;
}
