import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ResearchTrackConfig {
  const ResearchTrackConfig({
    required this.trackKey,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
    required this.bonusPerLevelPct,
    required this.icon,
    required this.accentColor,
  });

  final String trackKey;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final int bonusPerLevelPct;
  final IconData icon;
  final Color accentColor;

  String localizedName({required bool isArabic}) => isArabic ? nameAr : nameEn;
  String localizedDesc({required bool isArabic}) => isArabic ? descAr : descEn;

  int costForNextLevel(int currentLevel) => 12000 * (currentLevel + 1);
  int durationSecsForNextLevel(int currentLevel) => 300 * (currentLevel + 1);
}

class PlayerResearchTrack {
  const PlayerResearchTrack({
    required this.trackKey,
    required this.level,
    this.upgradingEndsAt,
  });

  final String trackKey;
  final int level;
  final DateTime? upgradingEndsAt;

  bool isUpgradingAt(DateTime nowUtc) =>
      upgradingEndsAt != null && upgradingEndsAt!.isAfter(nowUtc);

  bool get isMaxLevel => level >= 10;

  factory PlayerResearchTrack.fromJson(Map<String, Object?> json) {
    return PlayerResearchTrack(
      trackKey: (json['track_key'] as String?) ?? '',
      level: _readInt(json['level']).clamp(0, 10),
      upgradingEndsAt: _readDateTime(json['upgrading_ends_at']),
    );
  }
}

class SpecialtyContractOption {
  const SpecialtyContractOption({
    required this.contractKey,
    required this.titleAr,
    required this.titleEn,
    required this.durationLabelAr,
    required this.durationLabelEn,
    required this.baseMultiplier,
  });

  final String contractKey;
  final String titleAr;
  final String titleEn;
  final String durationLabelAr;
  final String durationLabelEn;
  final double baseMultiplier;
}

class ActiveSpecialtyContract {
  const ActiveSpecialtyContract({
    required this.buildingKey,
    required this.contractKey,
    required this.costCash,
    required this.rewardCash,
    required this.endsAt,
  });

  final String buildingKey;
  final String contractKey;
  final int costCash;
  final int rewardCash;
  final DateTime endsAt;

  bool isReadyAt(DateTime nowUtc) => !endsAt.isAfter(nowUtc);

  factory ActiveSpecialtyContract.fromJson(
    String buildingKey,
    Map<String, Object?> json,
  ) {
    return ActiveSpecialtyContract(
      buildingKey: buildingKey,
      contractKey: (json['contract_key'] as String?) ?? 'express',
      costCash: _readInt(json['cost_cash']),
      rewardCash: _readInt(json['reward_cash']),
      endsAt: _readDateTime(json['ends_at']) ?? DateTime.now().toUtc(),
    );
  }
}

class BuildingInteriorTheme {
  const BuildingInteriorTheme({
    required this.buildingKey,
    required this.tabTitleAr,
    required this.tabTitleEn,
    required this.taglineAr,
    required this.taglineEn,
    required this.accentColor,
    required this.icon,
    this.routePath,
    this.routeLabelAr,
    this.routeLabelEn,
  });

  final String buildingKey;
  final String tabTitleAr;
  final String tabTitleEn;
  final String taglineAr;
  final String taglineEn;
  final Color accentColor;
  final IconData icon;
  final String? routePath;
  final String? routeLabelAr;
  final String? routeLabelEn;
}

class PlayerBuildingSpecialties {
  const PlayerBuildingSpecialties({
    required this.userId,
    this.activeDecreeKey,
    this.decreeEndsAt,
    this.lastDailyTaxDate,
    this.vaultCash = 0,
    this.bankDepositCash = 0,
    this.bankDepositRatePct = 0,
    this.bankDepositMaturesAt,
    this.hrBoostEndsAt,
    this.activeSurges = const <String, DateTime>{},
    this.activeContracts = const <String, ActiveSpecialtyContract>{},
  });

  final String userId;
  final String? activeDecreeKey;
  final DateTime? decreeEndsAt;
  final String? lastDailyTaxDate;
  final int vaultCash;
  final int bankDepositCash;
  final int bankDepositRatePct;
  final DateTime? bankDepositMaturesAt;
  final DateTime? hrBoostEndsAt;
  final Map<String, DateTime> activeSurges;
  final Map<String, ActiveSpecialtyContract> activeContracts;

  bool hasActiveDecreeAt(DateTime nowUtc) =>
      activeDecreeKey != null &&
      decreeEndsAt != null &&
      decreeEndsAt!.isAfter(nowUtc);

  bool hasClaimedDailyTax(String cairoDate) => lastDailyTaxDate == cairoDate;

  bool hasActiveBankDeposit() => bankDepositCash > 0;

  bool isBankDepositReadyAt(DateTime nowUtc) =>
      bankDepositCash > 0 &&
      bankDepositMaturesAt != null &&
      !bankDepositMaturesAt!.isAfter(nowUtc);

  DateTime? surgeEndsAt(String buildingKey) => activeSurges[buildingKey];

  bool isSurgeActiveAt(String buildingKey, DateTime nowUtc) {
    final DateTime? end = activeSurges[buildingKey];
    return end != null && end.isAfter(nowUtc);
  }

  ActiveSpecialtyContract? contractFor(String buildingKey) =>
      activeContracts[buildingKey];

  factory PlayerBuildingSpecialties.empty(String userId) {
    return PlayerBuildingSpecialties(userId: userId);
  }

  factory PlayerBuildingSpecialties.fromJson(Map<String, Object?> json) {
    final Map<String, DateTime> surges = <String, DateTime>{};
    final Object? rawSurges = json['active_surges'];
    if (rawSurges is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawSurges.entries) {
        final String key = entry.key?.toString() ?? '';
        final DateTime? dt = _readDateTime(entry.value);
        if (key.isNotEmpty && dt != null) {
          surges[key] = dt;
        }
      }
    }

    final Map<String, ActiveSpecialtyContract> contracts =
        <String, ActiveSpecialtyContract>{};
    final Object? rawContracts = json['active_contracts'];
    if (rawContracts is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawContracts.entries) {
        final String key = entry.key?.toString() ?? '';
        if (key.isNotEmpty && entry.value is Map<Object?, Object?>) {
          contracts[key] = ActiveSpecialtyContract.fromJson(
            key,
            Map<String, Object?>.from(entry.value! as Map<Object?, Object?>),
          );
        }
      }
    }

    return PlayerBuildingSpecialties(
      userId: (json['user_id'] as String?) ?? '',
      activeDecreeKey: json['active_decree_key'] as String?,
      decreeEndsAt: _readDateTime(json['decree_ends_at']),
      lastDailyTaxDate: json['last_daily_tax_date'] as String?,
      vaultCash: _readInt(json['vault_cash']),
      bankDepositCash: _readInt(json['bank_deposit_cash']),
      bankDepositRatePct: _readInt(json['bank_deposit_rate_pct']),
      bankDepositMaturesAt: _readDateTime(json['bank_deposit_matures_at']),
      hrBoostEndsAt: _readDateTime(json['hr_boost_ends_at']),
      activeSurges: surges,
      activeContracts: contracts,
    );
  }
}

class BuildingSpecialtySnapshot {
  const BuildingSpecialtySnapshot({
    required this.specialty,
    required this.research,
    required this.cairoDate,
    required this.serverNowUtc,
    this.profile,
  });

  final PlayerBuildingSpecialties specialty;
  final List<PlayerResearchTrack> research;
  final String cairoDate;
  final DateTime serverNowUtc;
  final PlayerProfile? profile;
}

final class BuildingSpecialtyCatalog {
  const BuildingSpecialtyCatalog._();

  static const List<ResearchTrackConfig> researchTracks = <ResearchTrackConfig>[
    ResearchTrackConfig(
      trackKey: 'construction_speed',
      nameAr: 'هندسة التشييد السريع',
      nameEn: 'Rapid Construction Tech',
      descAr: 'يرفع كفاءة وسرعة التطوير +3% لكل مستوى (+250 قوة)',
      descEn: 'Boosts city upgrade speed +3% per level (+250 Power)',
      bonusPerLevelPct: 3,
      icon: LucideIcons.hammer,
      accentColor: AppColors.neonTechAccent,
    ),
    ResearchTrackConfig(
      trackKey: 'operating_efficiency',
      nameAr: 'إدارة التدفق النقدي',
      nameEn: 'Cashflow Optimization',
      descAr: 'يزيد عائدات التشغيل اليومية +4% لكل مستوى (+250 قوة)',
      descEn: 'Boosts operating revenues +4% per level (+250 Power)',
      bonusPerLevelPct: 4,
      icon: LucideIcons.trendingUp,
      accentColor: AppColors.goldBright,
    ),
    ResearchTrackConfig(
      trackKey: 'global_logistics',
      nameAr: 'اللوجستيات العابرة للقارات',
      nameEn: 'Global Logistics AI',
      descAr: 'يعزز كفاءة سلاسل الإمداد والشحن +4% لكل مستوى (+250 قوة)',
      descEn: 'Enhances trade & freight efficiency +4% per level (+250 Power)',
      bonusPerLevelPct: 4,
      icon: LucideIcons.ship,
      accentColor: AppColors.statusInfo,
    ),
    ResearchTrackConfig(
      trackKey: 'corporate_security',
      nameAr: 'بروتوكول التحصين المؤسسي',
      nameEn: 'Corporate Security Protocol',
      descAr: 'يرفع الدفاع والأمن المؤسسي +5% لكل مستوى (+250 قوة)',
      descEn: 'Strengthens defense & vault armor +5% per level (+250 Power)',
      bonusPerLevelPct: 5,
      icon: LucideIcons.shield,
      accentColor: AppColors.statusSuccess,
    ),
  ];

  static const List<({String key, String titleAr, String titleEn, String buffAr, String buffEn, IconData icon})>
      decrees = <({String key, String titleAr, String titleEn, String buffAr, String buffEn, IconData icon})>[
    (
      key: 'build_surge',
      titleAr: 'مرسوم النهضة العمرانية',
      titleEn: 'Urban Construction Decree',
      buffAr: '6 ساعات من تسريع وتيرة المشاريع الإمبراطورية',
      buffEn: '6h Empire-wide construction momentum boost',
      icon: LucideIcons.hammer,
    ),
    (
      key: 'profit_boom',
      titleAr: 'مرسوم الرواج التجاري',
      titleEn: 'Commercial Boom Decree',
      buffAr: '6 ساعات من تعظيم عائدات المحلات والشركات',
      buffEn: '6h Commercial liquidity and market boost',
      icon: LucideIcons.banknote,
    ),
    (
      key: 'cost_shield',
      titleAr: 'مرسوم الإعفاء الضريبي',
      titleEn: 'Tax Shield Decree',
      buffAr: '6 ساعات من خفض الأعباء وتكاليف التشغيل',
      buffEn: '6h Operating expense protection decree',
      icon: LucideIcons.shield,
    ),
  ];

  static const List<SpecialtyContractOption> contractTiers =
      <SpecialtyContractOption>[
    SpecialtyContractOption(
      contractKey: 'express',
      titleAr: 'عقد سريع (30 دقيقة)',
      titleEn: 'Express Contract (30m)',
      durationLabelAr: '30 دقيقة | عائد 2.25x',
      durationLabelEn: '30m | 2.25x Payout',
      baseMultiplier: 2.25,
    ),
    SpecialtyContractOption(
      contractKey: 'standard',
      titleAr: 'عقد استراتيجي (ساعة)',
      titleEn: 'Strategic Contract (1h)',
      durationLabelAr: '60 دقيقة | عائد 2.25x',
      durationLabelEn: '60m | 2.25x Payout',
      baseMultiplier: 2.25,
    ),
    SpecialtyContractOption(
      contractKey: 'enterprise',
      titleAr: 'عقد مؤسسي ضخم (ساعتان)',
      titleEn: 'Enterprise Contract (2h)',
      durationLabelAr: '120 دقيقة | تكلفة 2x — عائد 2.5x',
      durationLabelEn: '120m | 2x Cost — 2.5x Payout',
      baseMultiplier: 2.5,
    ),
  ];

  static const Map<String, BuildingInteriorTheme> _themes =
      <String, BuildingInteriorTheme>{
    'parent_hq': BuildingInteriorTheme(
      buildingKey: 'parent_hq',
      tabTitleAr: 'قاعة المراسيم',
      tabTitleEn: 'Decrees Hall',
      taglineAr: 'إصدار المراسيم السيادية وتحصيل الضريبة اليومية للإمبراطورية',
      taglineEn: 'Issue imperial decrees and claim daily Cairo treasury tax',
      accentColor: AppColors.goldBright,
      icon: LucideIcons.crown,
    ),
    'research_center': BuildingInteriorTheme(
      buildingKey: 'research_center',
      tabTitleAr: 'شجرة الأبحاث',
      tabTitleEn: 'R&D Tree',
      taglineAr: 'تطوير التقنيات المؤسسية في البناء واللوجستيات والأمن',
      taglineEn: 'Advance corporate R&D tracks across speed, profit & security',
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.cpu,
    ),
    'hr_office': BuildingInteriorTheme(
      buildingKey: 'hr_office',
      tabTitleAr: 'الكوادر والحوافز',
      tabTitleEn: 'HR Training',
      taglineAr: 'تنظيم حملات تحفيز الموظفين ورفع الكفاءة التشغيلية للفرق',
      taglineEn: 'Launch staff training drives to maximize workforce output',
      accentColor: AppColors.goldBright,
      icon: LucideIcons.users,
    ),
    'storage': BuildingInteriorTheme(
      buildingKey: 'storage',
      tabTitleAr: 'الخزنة المحصّنة',
      tabTitleEn: 'Safe Vault',
      taglineAr: 'تأمين الاحتياطي النقدي داخل الخزائن الحديدية للإمبراطورية',
      taglineEn: 'Lock reserve cash securely inside reinforced storage vaults',
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.vault,
    ),
    'alliance_hq': BuildingInteriorTheme(
      buildingKey: 'alliance_hq',
      tabTitleAr: 'غرفة التحالف',
      tabTitleEn: 'Alliance Ops',
      taglineAr: 'إدارة التحالف والتبرعات والحشد المشترك مع الحلفاء',
      taglineEn: 'Coordinate alliance treasury, tech & joint rallies',
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.shield,
      routePath: '/alliance',
      routeLabelAr: 'فتح مقر التحالف الكامل',
      routeLabelEn: 'Open Alliance Citadel',
    ),
    'gear_workshop': BuildingInteriorTheme(
      buildingKey: 'gear_workshop',
      tabTitleAr: 'مصنع العتاد',
      tabTitleEn: 'Gear Forge',
      taglineAr: 'تصنيع وترقية قطع العتاد التنفيذي الستة لقائد المجموعة',
      taglineEn: 'Forge and upgrade all 6 commander executive gear pieces',
      accentColor: AppColors.goldBright,
      icon: LucideIcons.wrench,
      routePath: '/profile-gear',
      routeLabelAr: 'دخول غرفة القائد والعتاد',
      routeLabelEn: 'Open Commander Chamber',
    ),
    'kiosk': BuildingInteriorTheme(
      buildingKey: 'kiosk',
      tabTitleAr: 'عروض الذروة',
      tabTitleEn: 'Rush Promos',
      taglineAr: 'تشغيل ساعة الذروة الليلية لمضاعفة حركة البيع السريع',
      taglineEn: 'Trigger night rush promos for rapid street liquidity',
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.store,
    ),
    'coffee_cart': BuildingInteriorTheme(
      buildingKey: 'coffee_cart',
      tabTitleAr: 'ساعة الإسبريسو',
      tabTitleEn: 'Happy Hour',
      taglineAr: 'تفعيل ساعة الذروة الذهبية لروّاد الأعمال في المتروبوليس',
      taglineEn: 'Serve executive happy hour blends across the plaza',
      accentColor: AppColors.goldBright,
      icon: LucideIcons.coffee,
    ),
    'supermarket': BuildingInteriorTheme(
      buildingKey: 'supermarket',
      tabTitleAr: 'تخفيضات الكبرى',
      tabTitleEn: 'Mega Sale',
      taglineAr: 'إطلاق حملة التخفيضات الموسمية لزيادة مبيعات التجزئة',
      taglineEn: 'Activate seasonal mega-sale campaigns for store turnover',
      accentColor: AppColors.goldPrimary,
      icon: LucideIcons.shoppingCart,
    ),
    'solar_power': BuildingInteriorTheme(
      buildingKey: 'solar_power',
      tabTitleAr: 'تعزيز الشبكة',
      tabTitleEn: 'Grid Boost',
      taglineAr: 'شحن البطاريات الشمسية وضخ فائض الطاقة للمنطقة الصناعية',
      taglineEn: 'Boost photovoltaic grid storage to power industrial surges',
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.sun,
    ),
    'hospital': BuildingInteriorTheme(
      buildingKey: 'hospital',
      tabTitleAr: 'الطوارئ والتعافي',
      tabTitleEn: 'Medical Wing',
      taglineAr: 'تجهيز فرق الطوارئ والاستشفاء السريع لقوات المدينة',
      taglineEn: 'Prepare trauma teams & rapid troop recovery wards',
      accentColor: AppColors.statusSuccess,
      icon: LucideIcons.heartPulse,
      routePath: '/combat',
      routeLabelAr: 'فتح غرفة القوات والمستشفى',
      routeLabelEn: 'Open Troops & Medical Hub',
    ),
    'corporate_bank': BuildingInteriorTheme(
      buildingKey: 'corporate_bank',
      tabTitleAr: 'ودائع الاستثمار',
      tabTitleEn: 'Treasury Bonds',
      taglineAr: 'ربط ودائع لأجل بعوائد مضمونة (+8% إلى +22%) أو تحويل الأموال',
      taglineEn: 'Lock fixed-term deposits (+8% to +22%) or wire transfers',
      accentColor: AppColors.goldBright,
      icon: LucideIcons.landmark,
      routePath: '/bank',
      routeLabelAr: 'فتح نافذة البنك والتحويلات',
      routeLabelEn: 'Open Corporate Bank Transfers',
    ),
    'software_company': BuildingInteriorTheme(
      buildingKey: 'software_company',
      tabTitleAr: 'عقود البرمجة',
      tabTitleEn: 'SaaS Contracts',
      taglineAr: 'تنفيذ عقود تطوير الأنظمة السحابية والذكاء الاصطناعي للشركات',
      taglineEn: 'Deliver enterprise SaaS & AI contracts for high cashflow',
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.code,
    ),
    'shipping_company': BuildingInteriorTheme(
      buildingKey: 'shipping_company',
      tabTitleAr: 'عقود اللوجستيات',
      tabTitleEn: 'Charter Routes',
      taglineAr: 'تسيير سفن حاويات مستأجرة ودعم شبكة الاستيراد والتصدير',
      taglineEn: 'Run charter sea freight contracts & harbor trade routes',
      accentColor: AppColors.statusInfo,
      icon: LucideIcons.ship,
      routePath: '/trade-hub',
      routeLabelAr: 'فتح مركز التجارة الدولية',
      routeLabelEn: 'Open Global Trade Hub',
    ),
    'production_studio': BuildingInteriorTheme(
      buildingKey: 'production_studio',
      tabTitleAr: 'الحملات الإعلامية',
      tabTitleEn: 'Media Campaigns',
      taglineAr: 'إنتاج إعلانات وبثوث ضخمة ترفع شهرة وعوائد المجموعة',
      taglineEn: 'Produce viral campaigns & prime-time corporate broadcasts',
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.film,
    ),
    'rocket_factory': BuildingInteriorTheme(
      buildingKey: 'rocket_factory',
      tabTitleAr: 'تجميع المعززات',
      tabTitleEn: 'Booster Assembly',
      taglineAr: 'تصنيع محركات الدفع المدارية وتوريدها لمنصات محطة الفضاء',
      taglineEn: 'Assemble heavy orbital boosters & supply Space Station pads',
      accentColor: AppColors.goldBright,
      icon: LucideIcons.rocket,
      routePath: '/space-hub',
      routeLabelAr: 'فتح مركز استكشاف الفضاء',
      routeLabelEn: 'Open Space Exploration Hub',
    ),
    'satellites': BuildingInteriorTheme(
      buildingKey: 'satellites',
      tabTitleAr: 'المسح المداري',
      tabTitleEn: 'Orbital Scans',
      taglineAr: 'تأجير قنوات البث الفضائي والمسح الجيولوجي للكويكبات',
      taglineEn: 'Lease orbital telemetry & asteroid mineral scouting beams',
      accentColor: AppColors.neonTechAccent,
      icon: LucideIcons.radar,
      routePath: '/space-hub',
      routeLabelAr: 'فتح مركز استكشاف الفضاء',
      routeLabelEn: 'Open Space Exploration Hub',
    ),
  };

  static BuildingInteriorTheme? themeFor(String buildingKey) =>
      _themes[buildingKey.trim().toLowerCase()];

  static bool hasSpecialtyTab(String buildingKey) =>
      _themes.containsKey(buildingKey.trim().toLowerCase());

  static bool isContractBuilding(String buildingKey) {
    switch (buildingKey.trim().toLowerCase()) {
      case 'software_company':
      case 'shipping_company':
      case 'production_studio':
      case 'rocket_factory':
      case 'satellites':
        return true;
      default:
        return false;
    }
  }

  static bool isSurgeBuilding(String buildingKey) {
    switch (buildingKey.trim().toLowerCase()) {
      case 'hr_office':
      case 'kiosk':
      case 'coffee_cart':
      case 'supermarket':
      case 'solar_power':
      case 'hospital':
        return true;
      default:
        return false;
    }
  }

  static int surgeCostCash(String buildingKey) {
    switch (buildingKey.trim().toLowerCase()) {
      case 'kiosk':
        return 2000;
      case 'coffee_cart':
        return 2500;
      case 'supermarket':
        return 4500;
      case 'hr_office':
        return 5000;
      case 'solar_power':
        return 12000;
      case 'hospital':
        return 15000;
      default:
        return 3000;
    }
  }

  static int contractStartupCost(String buildingKey, String contractKey) {
    int base = 8000;
    switch (buildingKey.trim().toLowerCase()) {
      case 'software_company':
        base = 8000;
      case 'shipping_company':
        base = 12000;
      case 'production_studio':
        base = 18000;
      case 'rocket_factory':
        base = 45000;
      case 'satellites':
        base = 60000;
    }
    return contractKey == 'enterprise' ? base * 2 : base;
  }

  static int contractRewardCash(String buildingKey, String contractKey) {
    final int cost = contractStartupCost(buildingKey, contractKey);
    final double mult = contractKey == 'enterprise' ? 2.5 : 2.25;
    return (cost * mult).round();
  }

  static int storageVaultCapacity(int storageLevel) =>
      math.max(1, storageLevel) * 50000;

  static int hqDailyTaxReward(int hqLevel) => math.max(1, hqLevel) * 4000;
}

int _readInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw) ?? 0;
  return 0;
}

DateTime? _readDateTime(Object? raw) {
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw)?.toUtc();
  }
  return null;
}
