import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum HeroRarity {
  epic,
  legendary;

  Color get color =>
      this == HeroRarity.legendary ? AppColors.goldBright : const Color(0xFFA855F7);

  String label({required bool isArabic}) => this == HeroRarity.legendary
      ? (isArabic ? 'أسطوري' : 'Legendary')
      : (isArabic ? 'ملحمي' : 'Epic');
}

class HeroSkillSpec {
  const HeroSkillSpec({
    required this.key,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
    required this.statKey,
    required this.baseBps,
    required this.stepBps,
    required this.unlockStar,
    this.isTactical = false,
  });

  final String key;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final String statKey;
  final int baseBps;
  final int stepBps;
  final int unlockStar;
  final bool isTactical;

  bool get isDebuff => statKey.startsWith('debuff_');

  int bpsAt({
    required int level,
    required int stars,
    required bool isUnlocked,
    int skillLevel = 1,
  }) {
    if (!isUnlocked || stars < unlockStar) {
      return 0;
    }
    final int lvlBonus = unlockStar == 1 ? ((level - 1).clamp(0, 59) * 25) : 0;
    final int starSteps = (stars - unlockStar).clamp(0, 4);
    final int skillSteps = (skillLevel - 1).clamp(0, 9);
    return baseBps + (starSteps * stepBps) + lvlBonus + (skillSteps * 120);
  }

  int maxPotentialBps() =>
      baseBps + ((5 - unlockStar) * stepBps) + (unlockStar == 1 ? 59 * 25 : 0) + (9 * 120);

  static String formatBpsPct(int bps, {bool debuff = false}) {
    final String sign = debuff ? '-' : '+';
    final double pct = bps / 100.0;
    if (pct == pct.roundToDouble()) {
      return '$sign${pct.toInt()}%';
    }
    final String fixed = pct.toStringAsFixed(2);
    if (fixed.endsWith('0')) {
      return '$sign${fixed.substring(0, fixed.length - 1)}%';
    }
    return '$sign$fixed%';
  }
}

class HeroSynergySpec {
  const HeroSynergySpec({
    required this.key,
    required this.heroKeyA,
    required this.heroKeyB,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
    required this.bonusesBps,
  });

  final String key;
  final String heroKeyA;
  final String heroKeyB;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final Map<String, int> bonusesBps;

  bool matches(Set<String> selectedKeys) =>
      selectedKeys.contains(heroKeyA) && selectedKeys.contains(heroKeyB);
}

class HeroDefinition {
  const HeroDefinition({
    required this.heroKey,
    required this.unitClass,
    required this.rarity,
    required this.isStarter,
    required this.recruitShards,
    required this.nameAr,
    required this.nameEn,
    required this.titleAr,
    required this.titleEn,
    required this.loreAr,
    required this.loreEn,
    required this.icon,
    required this.skills,
    required this.sortOrder,
    required this.assetPath,
    required this.quoteAr,
    required this.quoteEn,
    required this.combatRoleAr,
    required this.combatRoleEn,
    this.recommendedPartnerKeys = const <String>[],
  });

  final String heroKey;
  final UnitType unitClass;
  final HeroRarity rarity;
  final bool isStarter;
  final int recruitShards;
  final String nameAr;
  final String nameEn;
  final String titleAr;
  final String titleEn;
  final String loreAr;
  final String loreEn;
  final IconData icon;
  final List<HeroSkillSpec> skills;
  final int sortOrder;
  final String assetPath;
  final String quoteAr;
  final String quoteEn;
  final String combatRoleAr;
  final String combatRoleEn;
  final List<String> recommendedPartnerKeys;

  Color get accentColor => unitClass.accentColor;
}

final class HeroCatalog {
  const HeroCatalog._();

  static const int maxLevel = 60;
  static const int maxStars = 5;
  static const int maxGarrisonSlots = 2;

  static String normalizeHeroKey(String heroKey) {
    final String clean = heroKey.trim().toLowerCase();
    switch (clean) {
      case 'hero_guards_tariq':
        return 'hero_infantry_tariq';
      case 'hero_guards_layla':
        return 'hero_infantry_layla';
      case 'hero_hackers_zaid':
        return 'hero_snipers_zaid';
      case 'hero_hackers_noor':
        return 'hero_snipers_noor';
      case 'hero_media_karim':
        return 'hero_war_machines_karim';
      case 'hero_media_salma':
        return 'hero_war_machines_salma';
      default:
        return clean;
    }
  }

  static const List<HeroDefinition> heroes = <HeroDefinition>[
    HeroDefinition(
      heroKey: 'hero_infantry_tariq',
      unitClass: UnitType.infantry,
      rarity: HeroRarity.epic,
      isStarter: true,
      recruitShards: 10,
      nameAr: 'القائد طارق الحصين',
      nameEn: 'Commander Tariq',
      titleAr: 'قائد الطليعة الميداني',
      titleEn: 'Vanguard Field Commander',
      loreAr:
          'ضابط نخبوي صمد في قيادة كتائب المشاة المدرعة وحماية المقرات الحيوية عشرين عاماً دون انكسار.',
      loreEn:
          'An elite infantry commander who anchored frontline battalions across corporate warzones for two decades.',
      icon: LucideIcons.shield,
      sortOrder: 1,
      assetPath: GameAssets.heroInfantryTariq,
      quoteAr: 'لا يسقط خطٌّ يتقدمه جنود المشاة الأشداء بعتادهم الكامل.',
      quoteEn: 'No frontline breaks while seasoned Infantry hold the breach.',
      combatRoleAr:
          'درع حصين في الخط الأمامي وحامية المدينة؛ يرفع دفاع وحيوية المشاة ويثبت الصفوف أمام الهجمات المباشرة.',
      combatRoleEn:
          'Frontline city-garrison anchor who fortifies Infantry defense and absorbs heavy initial volleys.',
      recommendedPartnerKeys: <String>[
        'hero_infantry_layla',
        'hero_cargo_omar',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'tariq_iron_wall',
          nameAr: 'تشكيل الطليعة المصفح',
          nameEn: 'Vanguard Bastion',
          descAr:
              'يرفع دفاع فئة المشاة في المعارك والحامية (يزداد مع المستوى والنجوم).',
          descEn:
              'Boosts Infantry defense in battles and garrison (scales with Lv & Stars).',
          statKey: 'infantry_defense_bps',
          baseBps: 500,
          stepBps: 150,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'tariq_garrison_oath',
          nameAr: 'قسم الحامية',
          nameEn: 'Garrison Oath',
          descAr: 'يعزز دفاع كافة قوات الحامية أثناء الدفاع عن المدينة.',
          descEn: 'Increases all city garrison defense when defending HQ.',
          statKey: 'garrison_defense_bps',
          baseBps: 600,
          stepBps: 200,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'tariq_fortress_oath',
          nameAr: 'تكتيك خط النار',
          nameEn: 'Ironline Command',
          descAr: 'مهارة قيادة تكتيكية ترفع هجوم المشاة في الحامية والمسيرة.',
          descEn: 'Tactical command skill boosting Infantry attack in marches & garrison.',
          statKey: 'infantry_attack_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'tariq_unyielding_core',
          nameAr: 'صمود الكتيبة الأولى',
          nameEn: 'Unyielding Vitality',
          descAr: 'يرفع حيوية المشاة ويقلل الخسائر البشرية.',
          descEn: 'Increases Infantry vitality and reduces combat casualties.',
          statKey: 'infantry_vitality_bps',
          baseBps: 800,
          stepBps: 200,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_infantry_layla',
      unitClass: UnitType.infantry,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'العميدة ليلى الفولاذ',
      nameEn: 'Warden Layla',
      titleAr: 'حارسة الاقتحام التكتيكي',
      titleEn: 'Tactical Breach Captain',
      loreAr:
          'قائدة فرق الاقتحام السريع؛ حوّلت كتائب المشاة المسلحة بالدروع والرشاشات إلى رأس حربة لا يُقهر.',
      loreEn:
          'Commander of rapid assault squads who forged shielded Infantry brigades into an unstoppable spearhead.',
      icon: LucideIcons.shieldCheck,
      sortOrder: 2,
      assetPath: GameAssets.heroInfantryLayla,
      quoteAr: 'الاقتحام القريب لا ينتظر الإذن… نحن من يفرض إيقاع المعركة.',
      quoteEn: 'Close-quarters vanguard never waits—we dictate the tempo.',
      combatRoleAr:
          'قائدة اقتحام هجومية في الصف الأول؛ ترفع هجوم وحيوية المشاة مع درع شامل لكافة قوات الفيلق.',
      combatRoleEn:
          'Aggressive vanguard general boosting Infantry attack, vitality, and army-wide defense.',
      recommendedPartnerKeys: <String>[
        'hero_infantry_tariq',
        'hero_snipers_zaid',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'layla_steel_salvo',
          nameAr: 'تكتيك الاقتحام السريع',
          nameEn: 'Steel Salvo',
          descAr: 'يرفع قوة هجوم المشاة في الصف الأمامي.',
          descEn: 'Increases frontline Infantry attack firepower.',
          statKey: 'infantry_attack_bps',
          baseBps: 600,
          stepBps: 180,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'layla_titan_pulse',
          nameAr: 'دروع الصفوف المتقدمة',
          nameEn: 'Titan Vitality',
          descAr: 'يرفع حيوية المشاة وقدرة الصمود في الجولات الحاسمة.',
          descEn: 'Boosts Infantry vitality and frontline staying power.',
          statKey: 'infantry_vitality_bps',
          baseBps: 550,
          stepBps: 160,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'layla_breakthrough',
          nameAr: 'قيادة الاختراق الفولاذي',
          nameEn: 'Steel Breakthrough',
          descAr: 'مهارة قيادة تكتيكية توسّع سعة المسيرة وتعزز الاختراق.',
          descEn: 'Tactical command skill expanding march capacity in vanguard assaults.',
          statKey: 'march_capacity_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'layla_supreme_guard',
          nameAr: 'الدرع التكتيكي الشامل',
          nameEn: 'Imperial Bulwark',
          descAr: 'يعزز الدفاع الشامل لجميع فئات الجيش.',
          descEn: 'Boosts defense across all troop classes.',
          statKey: 'all_defense_bps',
          baseBps: 450,
          stepBps: 150,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_snipers_zaid',
      unitClass: UnitType.snipers,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'القناص زيد الصقر',
      nameEn: 'Falcon Zaid',
      titleAr: 'صقر السطوح والمدى البعيد',
      titleEn: 'Rooftop Master Marksman',
      loreAr:
          'مبتكر تكتيكات القنص بعيد المدى والذخائر الخارقة؛ يحسم الاشتباك بطلقة دقيقة قبل أن يلمحه الخصم.',
      loreEn:
          'Master of extreme-range ballistics and armor-piercing rounds who dismantles enemy ranks before contact.',
      icon: LucideIcons.crosshair,
      sortOrder: 3,
      assetPath: GameAssets.heroSnipersZaid,
      quoteAr: 'رصاصة واحدة من فوق الأفق كفيلة بتجميد كتيبة كاملة.',
      quoteEn: 'One precision shot from the skyline stops an entire battalion.',
      combatRoleAr:
          'ضارب بعيد المدى عالي السرعة؛ يعزز هجوم وسرعة القناصة ويكسر دفاع جيش الخصم بالكامل.',
      combatRoleEn:
          'High-velocity sharpshooter maximizing Snipers attack, strike speed, and enemy defense debuffs.',
      recommendedPartnerKeys: <String>[
        'hero_snipers_noor',
        'hero_infantry_layla',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'zaid_zero_day',
          nameAr: 'طلقة الصيد الدقيقة',
          nameEn: 'Precision Killshot',
          descAr: 'يزيد القوة الهجومية لوحدات القناصة.',
          descEn: 'Boosts Snipers attack firepower.',
          statKey: 'snipers_attack_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'zaid_overclock',
          nameAr: 'سرعة التلقيم والتصويب',
          nameEn: 'Rapid Sight Acquisition',
          descAr: 'يرفع سرعة الضربة القتالية لفئة القناصة.',
          descEn: 'Increases Snipers strike speed for earlier volleys.',
          statKey: 'snipers_speed_bps',
          baseBps: 500,
          stepBps: 150,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'zaid_killshot',
          nameAr: 'توقيت الطلقة القاضية',
          nameEn: 'Precision Killshot',
          descAr: 'مهارة قيادة تكتيكية ترفع سرعة ضرب القناصة في الجولة الأولى.',
          descEn: 'Tactical command skill accelerating Snipers strike speed.',
          statKey: 'snipers_speed_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'zaid_armor_breach',
          nameAr: 'ذخيرة خارقة للدروع',
          nameEn: 'Armor-Piercing Breach',
          descAr: 'يخفض دفاع جميع قوات الخصم (ديبف).',
          descEn: 'Reduces all enemy troop defense in combat.',
          statKey: 'debuff_enemy_all_defense_bps',
          baseBps: 400,
          stepBps: 120,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_snipers_noor',
      unitClass: UnitType.snipers,
      rarity: HeroRarity.epic,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'نور عين الصامت',
      nameEn: 'Ghost Noor',
      titleAr: 'خبيرة الرصد والتمويه',
      titleEn: 'Silent Thermal Spotter',
      loreAr:
          'قناصة استطلاع ليلي بارعة في التخفي الحراري وكشف الأهداف؛ تحمي وحداتها من نيران الرد المباشر.',
      loreEn:
          'Night-optic recon specialist in thermal camouflage who blinds hostile spotters under counterfire.',
      icon: LucideIcons.radar,
      sortOrder: 4,
      assetPath: GameAssets.heroSnipersNoor,
      quoteAr: 'في العتمة يرى القناص كل شيء، ولا يرى الخصم سوى صدى الضربة.',
      quoteEn: 'A ghost in thermal cover can never be pinned by enemy fire.',
      combatRoleAr:
          'مختصة تمويه وتفادٍ في الصف الخلفي؛ ترفع تفادي ودفاع القناصة وتمنح تفادياً عاماً لجميع الوحدات.',
      combatRoleEn:
          'Backline stealth specialist granting elite Snipers defense and army-wide evasion.',
      recommendedPartnerKeys: <String>[
        'hero_snipers_zaid',
        'hero_war_machines_salma',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'noor_phantom_mask',
          nameAr: 'تمويه الظل الحراري',
          nameEn: 'Thermal Shadow Veil',
          descAr: 'يرفع معدل تفادي القناصة لضربات العدو.',
          descEn: 'Increases Snipers evasion rate against enemy fire.',
          statKey: 'snipers_evasion_bps',
          baseBps: 550,
          stepBps: 160,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'noor_encrypted_aegis',
          nameAr: 'تغطية المرتفعات',
          nameEn: 'Ridge Overwatch Aegis',
          descAr: 'يعزز دفاع وحدات القناصة في المواجهات.',
          descEn: 'Strengthens Snipers defense in battle.',
          statKey: 'snipers_defense_bps',
          baseBps: 500,
          stepBps: 150,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'noor_shadow_veil',
          nameAr: 'ستار الظل التكتيكي',
          nameEn: 'Shadow Veil Protocol',
          descAr: 'مهارة قيادة تكتيكية ترفع تفادي القناصة أمام النيران المضادة.',
          descEn: 'Tactical command skill boosting Snipers evasion under fire.',
          statKey: 'snipers_evasion_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'noor_signal_mirage',
          nameAr: 'سراب التمويه الميداني',
          nameEn: 'Camo Field Mirage',
          descAr: 'يرفع معدل التفادي الشامل لجميع قوات المسيرة.',
          descEn: 'Boosts combat evasion across all troops.',
          statKey: 'all_evasion_bps',
          baseBps: 400,
          stepBps: 140,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_war_machines_karim',
      unitClass: UnitType.warMachines,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'اللواء كريم الدرع',
      nameEn: 'General Karim',
      titleAr: 'مهندس الدروع والقاذفات',
      titleEn: 'Armor & Ordnance General',
      loreAr:
          'خبير الدبابات والمدفعية الثقيلة؛ يقود ألوية آلات الحرب السريعة لسحق خطوط القناصة والتحرك الخاطف.',
      loreEn:
          'Heavy armor and ordnance tactician commanding rapid mechanized columns and long-range barrages.',
      icon: LucideIcons.rocket,
      sortOrder: 5,
      assetPath: GameAssets.heroWarMachinesKarim,
      quoteAr: 'حين تتحرك الدبابات والراجمات معاً، تنهار الخطوط قبل بدء الاشتباك.',
      quoteEn: 'When heavy armor rolls in formation, victory arrives before sunset.',
      combatRoleAr:
          'قائد مدرعات وغارات خاطفة؛ يسرّع حركة المسيرة على الخريطة ويرفع هجوم وسرعة آلات الحرب.',
      combatRoleEn:
          'Mechanized blitz commander accelerating world march travel plus War Machines attack and speed.',
      recommendedPartnerKeys: <String>[
        'hero_war_machines_salma',
        'hero_cargo_omar',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'karim_viral_strike',
          nameAr: 'قصف المدفعية الثقيل',
          nameEn: 'Heavy Ordnance Salvo',
          descAr: 'يعزز القوة الهجومية لآلات الحرب.',
          descEn: 'Boosts War Machines attack power.',
          statKey: 'war_machines_attack_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'karim_flash_tempo',
          nameAr: 'دفع المحركات المدرعة',
          nameEn: 'Turbine Overdrive',
          descAr: 'يزيد سرعة الضرب القتالية لآلات الحرب.',
          descEn: 'Accelerates War Machines combat strike speed.',
          statKey: 'war_machines_speed_bps',
          baseBps: 550,
          stepBps: 160,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'karim_armored_surge',
          nameAr: 'زحف المدرعات الصاعق',
          nameEn: 'Armored Surge Order',
          descAr: 'مهارة قيادة تكتيكية تعزز قوة هجوم آلات الحرب عند الالتحام.',
          descEn: 'Tactical command skill boosting War Machines attack on impact.',
          statKey: 'war_machines_attack_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'karim_swift_column',
          nameAr: 'رتل الاقتحام السريع',
          nameEn: 'Armored Blitz Column',
          descAr: 'يسرّع حركة المسيرة على خريطة العالم.',
          descEn: 'Increases march travel speed across the world map.',
          statKey: 'march_speed_bps',
          baseBps: 500,
          stepBps: 150,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_war_machines_salma',
      unitClass: UnitType.warMachines,
      rarity: HeroRarity.epic,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'الرائدة سلمى الصاعقة',
      nameEn: 'Commander Salma',
      titleAr: 'سيدة الجو والمدرعات',
      titleEn: 'Air & Armor Squadron Leader',
      loreAr:
          'قائدة أسراب المروحيات والمقاتلات النفاثة؛ تحمي الآليات بالتشويش الحراري وتشل قدرات خصومها الهجومية.',
      loreEn:
          'Veteran gunship and jet squadron commander whose countermeasure flares shield heavy armor from fire.',
      icon: LucideIcons.zap,
      sortOrder: 6,
      assetPath: GameAssets.heroWarMachinesSalma,
      quoteAr: 'السيطرة على السماء تفرض شروطها على كل شبر فوق الأرض.',
      quoteEn: 'Control the airspace once and ground forces lose their teeth.',
      combatRoleAr:
          'قائدة إسناد جوي وتدريع؛ ترفع تفادي وحيوية آلات الحرب وتخفض قوة هجوم جيش الخصم (ديبف).',
      combatRoleEn:
          'Air-support tactician combining War Machines evasion and vitality with enemy all-attack debuffs.',
      recommendedPartnerKeys: <String>[
        'hero_war_machines_karim',
        'hero_snipers_noor',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'salma_spark_dash',
          nameAr: 'شعلات التضليل الجوي',
          nameEn: 'Thermal Flare Screen',
          descAr: 'يزيد معدل تفادي آلات الحرب لهجمات الخصم.',
          descEn: 'Increases War Machines combat evasion.',
          statKey: 'war_machines_evasion_bps',
          baseBps: 550,
          stepBps: 150,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'salma_resilience',
          nameAr: 'تدريع الهيكل المركب',
          nameEn: 'Composite Hull Armor',
          descAr: 'يرفع حيوية وصلابة آلات الحرب أثناء الغارات.',
          descEn: 'Increases War Machines vitality.',
          statKey: 'war_machines_vitality_bps',
          baseBps: 500,
          stepBps: 150,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'salma_emp_storm',
          nameAr: 'عاصفة النبض الكهرومغناطيسي',
          nameEn: 'EMP Pulse Storm',
          descAr: 'مهارة قيادة تكتيكية تضعف دفاعات الخصم في المعركة (ديبف).',
          descEn: 'Tactical command skill reducing enemy defense across the battlefield.',
          statKey: 'debuff_enemy_all_defense_bps',
          baseBps: 500,
          stepBps: 150,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'salma_demoralize',
          nameAr: 'تشويش منظومات الخصم',
          nameEn: 'Targeting Disruption',
          descAr: 'يخفض قوة هجوم جيش الخصم بالكامل (ديبف).',
          descEn: 'Reduces all enemy troop attack in battle.',
          statKey: 'debuff_enemy_all_attack_bps',
          baseBps: 400,
          stepBps: 120,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_cargo_omar',
      unitClass: UnitType.cargo,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'المقدم عمر الجرار',
      nameEn: 'Marshal Omar',
      titleAr: 'عميد الإمداد والحصار',
      titleEn: 'Siege Convoy Brigader',
      loreAr:
          'قائد ألوية النقل الثقيل والحصار؛ صمم قوافل مصفحة تسحق أفخاخ المدن وتحمي الإمدادات في الميدان.',
      loreEn:
          'Commander of armored siege convoys built to crush perimeter mines and breach fortified walls.',
      icon: LucideIcons.truck,
      sortOrder: 7,
      assetPath: GameAssets.heroCargoOmar,
      quoteAr: 'الأسوار صُنعت لتُحطم… وما بداخل الخزائن لمن يقتحم أولاً.',
      quoteEn: 'Walls were forged to shatter before heavy siege convoys.',
      combatRoleAr:
          'قائد حصار مدرع؛ يسحق الأفخاخ والأسوار ويعزز هجوم وحيوية فرق الشحن في الاقتحامات.',
      combatRoleEn:
          'Armored siege breaker crushing perimeter traps while boosting Cargo Teams attack and vitality.',
      recommendedPartnerKeys: <String>[
        'hero_cargo_hana',
        'hero_infantry_tariq',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'omar_heavy_ram',
          nameAr: 'الكبش المدرع',
          nameEn: 'Armored Ram',
          descAr: 'يزيد القوة الهجومية لفرق الشحن.',
          descEn: 'Increases Cargo Teams attack power.',
          statKey: 'cargo_attack_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'omar_trap_crusher',
          nameAr: 'ساحق المتاريس والأفخاخ',
          nameEn: 'Siege Breacher',
          descAr: 'يعزز ضرر الحصار وتحييد دفاعات السور.',
          descEn: 'Boosts siege assault power & defense suppression.',
          statKey: 'siege_attack_bps',
          baseBps: 600,
          stepBps: 180,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'omar_fort_breaker',
          nameAr: 'مدكّ الأسوار الثقيل',
          nameEn: 'Wall Breaker Volley',
          descAr: 'مهارة قيادة تكتيكية تضعف دفاع أسوار الخصم أثناء الحصار (ديبف).',
          descEn: 'Tactical command skill weakening enemy perimeter walls during sieges.',
          statKey: 'debuff_enemy_wall_hp_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'omar_hull_plate',
          nameAr: 'تدريع القاطرات',
          nameEn: 'Reinforced Chassis',
          descAr: 'يرفع حيوية فرق الشحن أثناء الحصار.',
          descEn: 'Increases Cargo Teams combat vitality.',
          statKey: 'cargo_vitality_bps',
          baseBps: 550,
          stepBps: 150,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_cargo_hana',
      unitClass: UnitType.cargo,
      rarity: HeroRarity.epic,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'هناء القوافل',
      nameEn: 'Quartermaster Hana',
      titleAr: 'ملاحة خطوط الإمداد',
      titleEn: 'Supply Line Navigator',
      loreAr:
          'رائدة النقل والتنقيب السريع؛ تضاعف سرعة جمع الموارد وسعة قوافل فرق الشحن عبر خريطة العالم.',
      loreEn:
          'Master quartermaster whose armored convoys extract field nodes faster and haul record spoils.',
      icon: LucideIcons.packageCheck,
      sortOrder: 8,
      assetPath: GameAssets.heroCargoHana,
      quoteAr: 'الثروة لمن يصل إلى حقول الموارد أولاً ويعود بأكبر قافلة.',
      quoteEn: 'Fortune favors the fleet that extracts fastest and hauls the most.',
      combatRoleAr:
          'ملكة الإمداد والجمع الميداني؛ ترفع سرعة جمع الموارد وسعة القوافل ودفاع فرق الشحن.',
      combatRoleEn:
          'World-map logistics sovereign maximizing resource gather speed, cargo load, and convoy defense.',
      recommendedPartnerKeys: <String>[
        'hero_cargo_omar',
        'hero_infantry_tariq',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'hana_rapid_extract',
          nameAr: 'تعدين القوافل السريع',
          nameEn: 'Rapid Extraction',
          descAr: 'يسرّع جمع الموارد من خريطة العالم عند مرافقة المسيرة.',
          descEn: 'Boosts World Map gathering velocity when leading a march.',
          statKey: 'gather_speed_bps',
          baseBps: 700,
          stepBps: 200,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'hana_mega_freight',
          nameAr: 'حمولة الأسطول',
          nameEn: 'Mega Freight Load',
          descAr: 'يزيد سعة حمولة الغنائم والموارد في المسيرة.',
          descEn: 'Expands march cargo and loot carrying capacity.',
          statKey: 'cargo_load_bps',
          baseBps: 800,
          stepBps: 220,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'hana_golden_route',
          nameAr: 'مسار القافلة الذهبي',
          nameEn: 'Golden Supply Route',
          descAr: 'مهارة قيادة تكتيكية تسرّع حركة قوافل الجمع والعودة للمدينة.',
          descEn: 'Tactical command skill boosting convoy travel & return speed.',
          statKey: 'march_speed_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'hana_convoy_guard',
          nameAr: 'حراسة القافلة',
          nameEn: 'Convoy Escort Def',
          descAr: 'يرفع دفاع فرق الشحن لحماية النقاط المحتلة.',
          descEn: 'Increases Cargo Teams defense on resource nodes.',
          statKey: 'cargo_defense_bps',
          baseBps: 500,
          stepBps: 150,
          unlockStar: 4,
        ),
      ],
    ),

    // =========================================================================
    // NEW 8 HEROES (Step 6.21 — Total 16 Heroes, 4 per Military Class)
    // =========================================================================
    HeroDefinition(
      heroKey: 'hero_infantry_khalid',
      unitClass: UnitType.infantry,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'اللواء خالد الصاعقة',
      nameEn: 'Gen. Khalid Thunderbolt',
      titleAr: 'سيد الاقتحام الخاطف',
      titleEn: 'Master of Rapid Assault',
      loreAr:
          'قائد قوات الصاعقة المحمولة؛ يشتهر بمناوراته السريعة التي تربك خطوط القناصة وتقود الحشود الهجومية.',
      loreEn:
          'Commander of airborne shock infantry who overwhelms sniper lines with blazing strike tempo.',
      icon: LucideIcons.zap,
      sortOrder: 9,
      assetPath: GameAssets.heroInfantryKhalid,
      quoteAr: 'السرعة في الاقتحام تحسم المعركة قبل أن يطلق الخصم رصاصته الثانية.',
      quoteEn: 'Shock speed decides the battle before the enemy fires twice.',
      combatRoleAr: 'قائد صاعقة وسرعة مشاة؛ يرفع سرعة وتفادي المشاة ويقود الحشود.',
      combatRoleEn: 'High-tempo Infantry shock commander boosting speed, evasion, and rally attack.',
      recommendedPartnerKeys: <String>[
        'hero_infantry_amira',
        'hero_infantry_layla',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'khalid_shock_tempo',
          nameAr: 'إيقاع الصاعقة',
          nameEn: 'Thunderbolt Tempo',
          descAr: 'يرفع سرعة الضرب لدى المشاة في المعركة.',
          descEn: 'Boosts Infantry combat strike speed.',
          statKey: 'infantry_speed_bps',
          baseBps: 750,
          stepBps: 200,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'khalid_evasive_flank',
          nameAr: 'التفاف المناورة',
          nameEn: 'Evasive Flank',
          descAr: 'يرفع معدل تفادي المشاة أمام نيران الخصم.',
          descEn: 'Boosts Infantry combat evasion.',
          statKey: 'infantry_evasion_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'khalid_rally_charge',
          nameAr: 'قيادة حشد الاقتحام',
          nameEn: 'Shock Rally Charge',
          descAr: 'مهارة قيادة تكتيكية تضاعف هجوم الحشود المشتركة.',
          descEn: 'Tactical command skill boosting coalition rally attack power.',
          statKey: 'rally_attack_bps',
          baseBps: 700,
          stepBps: 200,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'khalid_suppress_snipers',
          nameAr: 'كبح نيران القناصة',
          nameEn: 'Sniper Suppression',
          descAr: 'يخفض قوة هجوم قناصة الخصم (ديبف).',
          descEn: 'Reduces enemy Snipers attack power in battle.',
          statKey: 'debuff_enemy_snipers_attack_bps',
          baseBps: 500,
          stepBps: 160,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_infantry_amira',
      unitClass: UnitType.infantry,
      rarity: HeroRarity.epic,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'العقيدة أميرة الحصن',
      nameEn: 'Col. Amira Bastion',
      titleAr: 'حارسة المستشفى والحامية',
      titleEn: 'Warden of Garrison & Triage',
      loreAr:
          'خبيرة الدفاع الطبي والميداني؛ ترفع صمود الحامية وتوسّع سعة المستشفى وتسرّع تعافي الجرحى بعد المعارك.',
      loreEn:
          'Combat triage strategist who fortifies city garrisons while expanding hospital capacity and healing.',
      icon: LucideIcons.heartPulse,
      sortOrder: 10,
      assetPath: GameAssets.heroInfantryAmira,
      quoteAr: 'كل جندي نعيده من المستشفى هو نصر جديد في الجولة القادمة.',
      quoteEn: 'Every soldier recovered is a victory forged for the next clash.',
      combatRoleAr: 'قائدة دفاع وحامية وعلاج؛ ترفع دفاع المشاة وسعة المستشفى وسرعة العلاج.',
      combatRoleEn: 'Garrison & medical commander enhancing Infantry defense, hospital capacity, and heal speed.',
      recommendedPartnerKeys: <String>[
        'hero_infantry_khalid',
        'hero_infantry_tariq',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'amira_bastion_wall',
          nameAr: 'تشكيل الحصن المنيع',
          nameEn: 'Bastion Formation',
          descAr: 'يرفع دفاع المشاة في الحامية والدفاع الميداني.',
          descEn: 'Boosts Infantry defense across garrison and field battles.',
          statKey: 'infantry_defense_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'amira_field_hospital',
          nameAr: 'توسعة المستشفى الميداني',
          nameEn: 'Field Triage Expansion',
          descAr: 'يزيد سعة المستشفى لاستيعاب الجرحى وتقليل القتلى.',
          descEn: 'Expands city Hospital wounded capacity.',
          statKey: 'hospital_capacity_bps',
          baseBps: 800,
          stepBps: 220,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'amira_rapid_recovery',
          nameAr: 'بروتوكول التعافي السريع',
          nameEn: 'Rapid Recovery Protocol',
          descAr: 'مهارة قيادة تكتيكية تسرّع علاج الجرحى في المستشفى.',
          descEn: 'Tactical command skill accelerating Hospital troop healing speed.',
          statKey: 'heal_speed_bps',
          baseBps: 750,
          stepBps: 200,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'amira_garrison_vitality',
          nameAr: 'صمود حامية العاصمة',
          nameEn: 'Capital Garrison Vitality',
          descAr: 'يرفع حيوية كافة قوات حامية المدينة.',
          descEn: 'Increases vitality of all city garrison troops.',
          statKey: 'garrison_vitality_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_snipers_rami',
      unitClass: UnitType.snipers,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'النقيب رامي الصقر',
      nameEn: 'Capt. Rami Falcon',
      titleAr: 'قناص المدى البعيد',
      titleEn: 'Long-Range Falcon Marksman',
      loreAr:
          'أدق قناص تكتيكي في القطاع؛ يخترق تشكيلات المشاة المدرعة ويقود مسيرات قنص خاطفة عالية السرعة.',
      loreEn:
          'Supreme long-range marksman specialized in dismantling enemy Infantry armor with rapid strike marches.',
      icon: LucideIcons.crosshair,
      sortOrder: 11,
      assetPath: GameAssets.heroSnipersRami,
      quoteAr: 'لا يوجد درع يصمد أمام رصاصة صقر من كيلومترين.',
      quoteEn: 'No armor holds against a Falcon shot from two kilometers out.',
      combatRoleAr: 'قناص هجومي مضاد للمشاة؛ يرفع هجوم وسرعة القناصة ويخفض دفاع مشاة الخصم.',
      combatRoleEn: 'Anti-Infantry Sniper specialist boosting attack, strike speed, and shredding enemy Infantry defense.',
      recommendedPartnerKeys: <String>[
        'hero_snipers_dina',
        'hero_snipers_zaid',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'rami_falcon_round',
          nameAr: 'طلقة الصقر الخارقة',
          nameEn: 'Falcon Piercing Round',
          descAr: 'يرفع القوة الهجومية للقناصة بشكل كبير.',
          descEn: 'Greatly boosts Snipers attack power.',
          statKey: 'snipers_attack_bps',
          baseBps: 800,
          stepBps: 220,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'rami_shred_infantry',
          nameAr: 'تفتيت دروع المشاة',
          nameEn: 'Infantry Armor Shred',
          descAr: 'يخفض دفاع مشاة الخصم في المعركة (ديبف).',
          descEn: 'Reduces enemy Infantry defense in battle.',
          statKey: 'debuff_enemy_infantry_defense_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'rami_swift_redeploy',
          nameAr: 'انتشار القنص الخاطف',
          nameEn: 'Rapid Overwatch',
          descAr: 'مهارة قيادة تكتيكية تسرّع حركة المسيرة على خريطة العالم.',
          descEn: 'Tactical command skill boosting march travel speed.',
          statKey: 'march_speed_bps',
          baseBps: 700,
          stepBps: 180,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'rami_overwatch_tempo',
          nameAr: 'تلقيم فائق السرعة',
          nameEn: 'Hyper Bolt Cycle',
          descAr: 'يرفع سرعة الضرب لدى القناصة.',
          descEn: 'Increases Snipers combat strike speed.',
          statKey: 'snipers_speed_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_snipers_dina',
      unitClass: UnitType.snipers,
      rarity: HeroRarity.epic,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'الخبيرة دينا الرصد',
      nameEn: 'Specialist Dina Recon',
      titleAr: 'سيدة الرصد الحراري',
      titleEn: 'Thermal Recon Director',
      loreAr:
          'متخصصة الاستطلاع الحراري وكشف الكمائن؛ تلغي تفادي قوات الخصم وتحمي القناصة أثناء الانتشار الميداني.',
      loreEn:
          'Thermal optics expert who strips enemy evasion and fortifies sniper squads on extended deployments.',
      icon: LucideIcons.eye,
      sortOrder: 12,
      assetPath: GameAssets.heroSnipersDina,
      quoteAr: 'في شاشة الرصد الحراري، لا أحد يستطيع الاختباء أو التفادي.',
      quoteEn: 'Under thermal optics, no enemy can hide or evade.',
      combatRoleAr: 'خبيرة رصد ودفاع قناصة؛ ترفع دفاع وحيوية القناصة وتخفض تفادي الخصم.',
      combatRoleEn: 'Recon & defense Sniper officer boosting survivability and stripping enemy evasion.',
      recommendedPartnerKeys: <String>[
        'hero_snipers_rami',
        'hero_snipers_noor',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'dina_thermal_cover',
          nameAr: 'ساتر الرصد الحراري',
          nameEn: 'Thermal Cover',
          descAr: 'يرفع دفاع القناصة في المعارك الميدانية.',
          descEn: 'Increases Snipers defense in field combat.',
          statKey: 'snipers_defense_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'dina_anti_evasion',
          nameAr: 'تعطيل تفادي الخصم',
          nameEn: 'Target Lock Override',
          descAr: 'يخفض معدل تفادي قوات الخصم (ديبف).',
          descEn: 'Reduces enemy troop combat evasion.',
          statKey: 'debuff_enemy_evasion_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'dina_field_optics',
          nameAr: 'تكتيك المسح الميداني',
          nameEn: 'Field Survey Optics',
          descAr: 'مهارة قيادة تكتيكية تسرّع جمع الموارد وكشف المواقع.',
          descEn: 'Tactical command skill boosting World Map gathering speed.',
          statKey: 'gather_speed_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'dina_sniper_endurance',
          nameAr: 'ثبات فرق القنص',
          nameEn: 'Sniper Endurance',
          descAr: 'يرفع حيوية القناصة ويقلل الخسائر.',
          descEn: 'Increases Snipers combat vitality.',
          statKey: 'snipers_vitality_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_war_machines_faisal',
      unitClass: UnitType.warMachines,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'المشير فيصل الجبار',
      nameEn: 'Marshal Faisal Titan',
      titleAr: 'سيد الدبابات الثقيلة',
      titleEn: 'Lord of Heavy Armor',
      loreAr:
          'قائد ألوية الدبابات والمدفعية الثقيلة؛ يقود أكبر الحشود المدرعة لتحطيم الحصون وإسقاط العواصم.',
      loreEn:
          'Supreme armored marshal leading colossal tank rallies capable of shattering fortified capitals.',
      icon: LucideIcons.flame,
      sortOrder: 13,
      assetPath: GameAssets.heroWarMachinesFaisal,
      quoteAr: 'عندما تتقدم ألوية الدبابات، تتهاوى كل الأسوار.',
      quoteEn: 'When heavy armor advances, every wall crumbles.',
      combatRoleAr: 'قائد حشود وآلات حرب ثقيلة؛ يرفع هجوم وحيوية آلات الحرب وسعة الحشد.',
      combatRoleEn: 'Heavy siege & rally War Machines commander maximizing armor attack, vitality, and rally cap.',
      recommendedPartnerKeys: <String>[
        'hero_war_machines_reem',
        'hero_war_machines_karim',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'faisal_titan_cannon',
          nameAr: 'مدفعية الجبار الثقيلة',
          nameEn: 'Titan Heavy Cannon',
          descAr: 'يرفع القوة الهجومية لآلات الحرب.',
          descEn: 'Increases War Machines attack power.',
          statKey: 'war_machines_attack_bps',
          baseBps: 850,
          stepBps: 220,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'faisal_composite_hull',
          nameAr: 'هياكل التيتانيوم الثقيلة',
          nameEn: 'Titan Chassis',
          descAr: 'يرفع حيوية آلات الحرب بشكل كبير.',
          descEn: 'Greatly boosts War Machines combat vitality.',
          statKey: 'war_machines_vitality_bps',
          baseBps: 700,
          stepBps: 200,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'faisal_grand_rally',
          nameAr: 'قيادة الحشد المدرع',
          nameEn: 'Grand Armored Rally',
          descAr: 'مهارة قيادة تكتيكية توسّع سعة الحشد العسكري.',
          descEn: 'Tactical command skill expanding coalition rally capacity.',
          statKey: 'rally_capacity_bps',
          baseBps: 800,
          stepBps: 220,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'faisal_siege_barrage',
          nameAr: 'قصف الحصار الساحق',
          nameEn: 'Crushing Siege Barrage',
          descAr: 'يرفع ضرر الحصار ضد المدن والحصون.',
          descEn: 'Increases siege damage against cities and forts.',
          statKey: 'siege_attack_bps',
          baseBps: 700,
          stepBps: 200,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_war_machines_reem',
      unitClass: UnitType.warMachines,
      rarity: HeroRarity.epic,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'المهندسة ريم الدرع',
      nameEn: 'Engineer Reem Aegis',
      titleAr: 'مهندسة التدريع والصيانة',
      titleEn: 'Chief Armor Engineer',
      loreAr:
          'عبقرية التصفيح الميداني؛ تسرّع تصنيع المدرعات وتزود آلات الحرب بدروع نشطة وتفادي تكتيكي.',
      loreEn:
          'Master armor engineer accelerating War Machines production while reinforcing active plating and evasion.',
      icon: LucideIcons.wrench,
      sortOrder: 14,
      assetPath: GameAssets.heroWarMachinesReem,
      quoteAr: 'المدرعة التي تصمد وتعود للخدمة بسرعة تساوي عشر مدرعات.',
      quoteEn: 'An armored unit that endures and repairs swiftly is worth ten.',
      combatRoleAr: 'مهندسة تدريع وإنتاج آلات حرب؛ ترفع الدفاع والتفادي وسرعة تصنيع آلات الحرب.',
      combatRoleEn: 'Armor defense & engineering officer boosting War Machines defense, evasion, and assembly speed.',
      recommendedPartnerKeys: <String>[
        'hero_war_machines_faisal',
        'hero_war_machines_salma',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'reem_aegis_plate',
          nameAr: 'تصفيح الدرع النشط',
          nameEn: 'Active Aegis Plating',
          descAr: 'يرفع دفاع آلات الحرب في القتال.',
          descEn: 'Increases War Machines combat defense.',
          statKey: 'war_machines_defense_bps',
          baseBps: 700,
          stepBps: 180,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'reem_reactive_dodge',
          nameAr: 'منظومة التفادي التفاعلي',
          nameEn: 'Reactive Counter-Dodge',
          descAr: 'يرفع معدل التفادي لدى آلات الحرب.',
          descEn: 'Increases War Machines combat evasion.',
          statKey: 'war_machines_evasion_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'reem_rapid_assembly',
          nameAr: 'تكتيك خط الإنتاج السريع',
          nameEn: 'Rapid Hangar Assembly',
          descAr: 'مهارة قيادة تكتيكية تسرّع تصنيع آلات الحرب في القاعدة.',
          descEn: 'Tactical command skill accelerating War Machines training speed.',
          statKey: 'war_machines_train_speed_bps',
          baseBps: 750,
          stepBps: 200,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'reem_field_repair',
          nameAr: 'صيانة الميدان السريعة',
          nameEn: 'Battlefield Repair',
          descAr: 'تسرّع علاج وإصلاح الوحدات الجريحة في المستشفى.',
          descEn: 'Accelerates recovery & healing speed in Hospital.',
          statKey: 'heal_speed_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_cargo_sami',
      unitClass: UnitType.cargo,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'الرائد سامي الممول',
      nameEn: 'Maj. Sami Financier',
      titleAr: 'مهندس الثروة والغنائم',
      titleEn: 'Architect of Wealth & Spoils',
      loreAr:
          'خبير التمويل الاستراتيجي والغنائم؛ يضاعف حمولة القوافل ويزيد عوائد البنك وجمع الموارد من الخريطة.',
      loreEn:
          'Strategic financier maximizing convoy haul capacity, World Map gathering, and city treasury revenue.',
      icon: LucideIcons.coins,
      sortOrder: 15,
      assetPath: GameAssets.heroCargoSami,
      quoteAr: 'المعارك تُكسب بالحديد، لكن الإمبراطوريات تُبنى بالسيولة والإمداد.',
      quoteEn: 'Battles are won with steel, but empires are built on liquidity.',
      combatRoleAr: 'قائد اقتصاد وجمع موارد؛ يضاعف حمولة الغنائم وسرعة الجمع ودخل المدينة.',
      combatRoleEn: 'Economy & logistics legend maximizing cargo load, gathering speed, and city cash revenue.',
      recommendedPartnerKeys: <String>[
        'hero_cargo_yara',
        'hero_cargo_hana',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'sami_imperial_haul',
          nameAr: 'قوافل الخزينة الملكية',
          nameEn: 'Imperial Treasury Haul',
          descAr: 'يضاعف سعة حمولة الموارد والغنائم للقوافل.',
          descEn: 'Greatly expands march cargo & loot capacity.',
          statKey: 'cargo_load_bps',
          baseBps: 900,
          stepBps: 240,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'sami_harvest_yield',
          nameAr: 'استخلاص الحقول الأقصى',
          nameEn: 'Peak Field Extraction',
          descAr: 'يرفع سرعة جمع الموارد من خريطة العالم.',
          descEn: 'Boosts World Map resource gathering speed.',
          statKey: 'gather_speed_bps',
          baseBps: 800,
          stepBps: 220,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'sami_bank_dividend',
          nameAr: 'تكتيك عوائد البنك',
          nameEn: 'Sovereign Dividend Order',
          descAr: 'مهارة قيادة تكتيكية ترفع صافي عوائد البنك والمدينة.',
          descEn: 'Tactical command skill boosting city bank cash revenue.',
          statKey: 'city_revenue_bps',
          baseBps: 750,
          stepBps: 200,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'sami_armed_escort',
          nameAr: 'حراسة الغنائم المسلحة',
          nameEn: 'Armed Spoils Escort',
          descAr: 'يرفع القوة الهجومية لفرق الشحن.',
          descEn: 'Increases Cargo Teams combat attack.',
          statKey: 'cargo_attack_bps',
          baseBps: 650,
          stepBps: 180,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_cargo_yara',
      unitClass: UnitType.cargo,
      rarity: HeroRarity.epic,
      isStarter: false,
      recruitShards: 10,
      nameAr: 'القائدة يارا السريعة',
      nameEn: 'Cmdr. Yara Swift',
      titleAr: 'سيدة القوافل الخاطفة',
      titleEn: 'Mistress of Swift Convoys',
      loreAr:
          'قائدة القوافل السريعة؛ تتفادى الكمائن بمهارة وتصل لحقول الموارد وتعود منها في زمن قياسي.',
      loreEn:
          'High-speed convoy commander evading ambushes and completing resource runs in record time.',
      icon: LucideIcons.truck,
      sortOrder: 16,
      assetPath: GameAssets.heroCargoYara,
      quoteAr: 'القافلة الأسرع لا يلحق بها أحد وتصل للمنجم قبل الجميع.',
      quoteEn: 'The swiftest convoy outruns every ambush and claims the node first.',
      combatRoleAr: 'قائدة سرعة وتفادي قوافل؛ ترفع سرعة المسير وتفادي وحيوية فرق الشحن.',
      combatRoleEn: 'High-mobility Cargo commander boosting convoy evasion, march speed, and vitality.',
      recommendedPartnerKeys: <String>[
        'hero_cargo_sami',
        'hero_cargo_omar',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'yara_evasive_route',
          nameAr: 'مناورة الإفلات السريع',
          nameEn: 'Evasive Convoy Maneuver',
          descAr: 'يرفع معدل التفادي لدى فرق الشحن.',
          descEn: 'Increases Cargo Teams combat evasion.',
          statKey: 'cargo_evasion_bps',
          baseBps: 700,
          stepBps: 180,
          unlockStar: 1,
        ),
        HeroSkillSpec(
          key: 'yara_turbo_convoy',
          nameAr: 'محركات القافلة الفائقة',
          nameEn: 'Turbo Convoy Drive',
          descAr: 'يسرّع حركة المسيرة على خريطة العالم.',
          descEn: 'Boosts World Map march travel speed.',
          statKey: 'march_speed_bps',
          baseBps: 750,
          stepBps: 200,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'yara_express_gather',
          nameAr: 'تكتيك التعبئة الفورية',
          nameEn: 'Express Field Loading',
          descAr: 'مهارة قيادة تكتيكية تسرّع جمع الموارد في الحقول.',
          descEn: 'Tactical command skill boosting resource gathering speed.',
          statKey: 'gather_speed_bps',
          baseBps: 700,
          stepBps: 180,
          unlockStar: 3,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'yara_reinforced_fleet',
          nameAr: 'تدريع الأسطول السريع',
          nameEn: 'Swift Fleet Vitality',
          descAr: 'يرفع حيوية فرق الشحن ضد الهجمات.',
          descEn: 'Increases Cargo Teams combat vitality.',
          statKey: 'cargo_vitality_bps',
          baseBps: 600,
          stepBps: 160,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_legend_infantry_salah',
      unitClass: UnitType.infantry,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 30,
      nameAr: 'صلاح الدين المدرّع',
      nameEn: 'Armored Salah Al-Din',
      titleAr: 'الدرع الحصين للحشود',
      titleEn: 'Iron Bulwark of Rallies',
      loreAr:
          'قائد مشاة أسطوري يمتلك قدرة فريدة تقلل خسائر المعارك وتحول الجنود المصابين للمستشفى بصلابة غير مسبوقة.',
      loreEn:
          'Legendary Infantry commander whose unique battlefield shield turns casualties into wounded and fortifies rallies.',
      icon: LucideIcons.shieldCheck,
      sortOrder: 17,
      assetPath: 'assets/images/heroes/hero_legend_infantry_salah.png',
      quoteAr: 'لا يسقط صفّي ما دمت في مقدمة الحشد.',
      quoteEn: 'My frontline never breaks while I lead the rally.',
      combatRoleAr: 'القدرة الفريدة: درع الميدان الحصين — دفاع مشاة استثنائي + قوة حشود.',
      combatRoleEn: 'Unique Ability: Iron Bulwark — massive Infantry defense & rally power.',
      recommendedPartnerKeys: <String>[
        'hero_warpass_sovereign',
        'hero_infantry_tariq',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'salah_iron_bulwark',
          nameAr: 'القدرة الفريدة: درع الميدان الحصين',
          nameEn: 'Unique: Iron Bulwark',
          descAr: 'يرفع دفاع وحيوية المشاة بشكل هائل ويقلل خسائر القتلى في الحشود.',
          descEn: 'Massively boosts Infantry defense and reduces fatal rally losses.',
          statKey: 'infantry_defense_bps',
          baseBps: 1200,
          stepBps: 260,
          unlockStar: 1,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'salah_rally_vanguard',
          nameAr: 'طليعة الحشد الحديدية',
          nameEn: 'Iron Rally Vanguard',
          descAr: 'يزيد هجوم المشاة بنسبة كبيرة في الهجمات والحشود.',
          descEn: 'Greatly increases Infantry attack in rallies and attacks.',
          statKey: 'infantry_attack_bps',
          baseBps: 1050,
          stepBps: 240,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'salah_vital_guard',
          nameAr: 'صمود الحرس الملكي',
          nameEn: 'Royal Guard Vitality',
          descAr: 'يرفع حيوية المشاة في الدفاع والهجوم.',
          descEn: 'Boosts Infantry vitality across offense and defense.',
          statKey: 'infantry_vitality_bps',
          baseBps: 1100,
          stepBps: 250,
          unlockStar: 3,
        ),
        HeroSkillSpec(
          key: 'salah_garrison_oath',
          nameAr: 'عهد الحامية المنيعة',
          nameEn: 'Unbreakable Garrison Oath',
          descAr: 'يرفع دفاع جميع القوات عند تعيينه في الحامية.',
          descEn: 'Boosts all troop defense when stationed in garrison.',
          statKey: 'all_defense_bps',
          baseBps: 900,
          stepBps: 220,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_legend_snipers_eagle',
      unitClass: UnitType.snipers,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 30,
      nameAr: 'الصقر الذهبي',
      nameEn: 'The Golden Falcon',
      titleAr: 'كاسر الأسوار التكتيكي',
      titleEn: 'Tactical Wall Breaker',
      loreAr:
          'قناص أسطوري متخصص في اختراق أسوار القلاع وإسقاط الخطوط الخلفية للعدو بطلقات كهرومغناطيسية دقيقة.',
      loreEn:
          'Legendary sniper specialist piercing fortress walls and neutralizing enemy backlines.',
      icon: LucideIcons.crosshair,
      sortOrder: 18,
      assetPath: 'assets/images/heroes/hero_legend_snipers_eagle.png',
      quoteAr: 'رصاصة واحدة في التوقيت الصحيح تحسم حرباً كاملة.',
      quoteEn: 'One decisive shot ends an entire war.',
      combatRoleAr: 'القدرة الفريدة: الضربة الحاسمة — اختراق أسوار + هجوم قناصة خارق.',
      combatRoleEn: 'Unique Ability: Decisive Strike — wall penetration & lethal sniper attack.',
      recommendedPartnerKeys: <String>[
        'hero_warpass_sovereign',
        'hero_snipers_zaid',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'eagle_decisive_strike',
          nameAr: 'القدرة الفريدة: الضربة الحاسمة',
          nameEn: 'Unique: Decisive Strike',
          descAr: 'يضاعف هجوم القناصة ويخترق دفاعات الأسوار المعادية.',
          descEn: 'Amplifies Sniper attack and pierces enemy wall defenses.',
          statKey: 'snipers_attack_bps',
          baseBps: 1300,
          stepBps: 280,
          unlockStar: 1,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'eagle_phantom_evasion',
          nameAr: 'تمويه الصقر الشبح',
          nameEn: 'Phantom Falcon Evasion',
          descAr: 'يرفع تفادي القناصة ضد نيران العدو.',
          descEn: 'Boosts Sniper combat evasion.',
          statKey: 'snipers_evasion_bps',
          baseBps: 1000,
          stepBps: 230,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'eagle_rapid_lock',
          nameAr: 'تحديد الهدف الفوري',
          nameEn: 'Instant Target Lock',
          descAr: 'يرفع سرعة القتال للقناصة لضرب العدو أولاً.',
          descEn: 'Boosts Sniper combat speed for first-strike advantage.',
          statKey: 'snipers_speed_bps',
          baseBps: 950,
          stepBps: 220,
          unlockStar: 3,
        ),
        HeroSkillSpec(
          key: 'eagle_all_precision',
          nameAr: 'تنسيق النيران الدقيق',
          nameEn: 'Precision Fire Coordination',
          descAr: 'يرفع هجوم جميع القوات في الحملة.',
          descEn: 'Increases attack power for all marching troops.',
          statKey: 'all_attack_bps',
          baseBps: 850,
          stepBps: 210,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_legend_machines_titan',
      unitClass: UnitType.warMachines,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 30,
      nameAr: 'العملاق الفولاذي',
      nameEn: 'Iron Titan',
      titleAr: 'سيد الحصار والمدفعية',
      titleEn: 'Lord of Siege & Artillery',
      loreAr:
          'مهندس حرب أسطوري يقود آلات الحرب الثقيلة لسحق التحصينات والفخاخ وإمطار معسكرات المتمردين بالنيران.',
      loreEn:
          'Legendary siege commander crushing fortifications, traps, and Rebel Camps with heavy war machines.',
      icon: LucideIcons.flame,
      sortOrder: 19,
      assetPath: 'assets/images/heroes/hero_legend_machines_titan.png',
      quoteAr: 'لا يوجد سور يصمد أمام مدفعية العملاق.',
      quoteEn: 'No fortress wall survives the Titan barrage.',
      combatRoleAr: 'القدرة الفريدة: قصف الحصار الساحق — قوة آلات حرب فائقة وتدمير الفخاخ.',
      combatRoleEn: 'Unique Ability: Titan Siege Barrage — overwhelming War Machines power.',
      recommendedPartnerKeys: <String>[
        'hero_warpass_sovereign',
        'hero_war_machines_karim',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'titan_siege_barrage',
          nameAr: 'القدرة الفريدة: قصف الحصار الساحق',
          nameEn: 'Unique: Titan Siege Barrage',
          descAr: 'يرفع هجوم آلات الحرب بنسبة ساحقة ضد القلاع ومعسكرات المتمردين.',
          descEn: 'Overwhelming War Machines attack against cities and Rebel Camps.',
          statKey: 'war_machines_attack_bps',
          baseBps: 1350,
          stepBps: 290,
          unlockStar: 1,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'titan_titanium_hull',
          nameAr: 'دروع التيتانيوم الثقيلة',
          nameEn: 'Heavy Titanium Hull',
          descAr: 'يرفع دفاع آلات الحرب بنسبة عالية.',
          descEn: 'Greatly boosts War Machines defense.',
          statKey: 'war_machines_defense_bps',
          baseBps: 1100,
          stepBps: 250,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'titan_core_overload',
          nameAr: 'شحن النواة الفائق',
          nameEn: 'Core Overload',
          descAr: 'يرفع حيوية آلات الحرب في المعارك الطويلة.',
          descEn: 'Boosts War Machines vitality.',
          statKey: 'war_machines_vitality_bps',
          baseBps: 1050,
          stepBps: 240,
          unlockStar: 3,
        ),
        HeroSkillSpec(
          key: 'titan_all_firepower',
          nameAr: 'دعم المدفعية الشامل',
          nameEn: 'Full Artillery Support',
          descAr: 'يرفع هجوم جميع القوات في الحشد.',
          descEn: 'Increases all-troop attack power.',
          statKey: 'all_attack_bps',
          baseBps: 900,
          stepBps: 220,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_legend_cargo_qasr',
      unitClass: UnitType.cargo,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 30,
      nameAr: 'قائد القوافل الملكي',
      nameEn: 'Royal Convoy Marshal',
      titleAr: 'سيد الإمدادات والثروة',
      titleEn: 'Master of Imperial Logistics',
      loreAr:
          'أبرع قائد لوجستي في الإمبراطورية؛ يضاعف سرعة جمع الموارد وحمولة القوافل ويزيد كفاءة الإنتاج.',
      loreEn:
          'Supreme logistics marshal doubling resource gathering efficiency, convoy load, and march speed.',
      icon: LucideIcons.truck,
      sortOrder: 20,
      assetPath: 'assets/images/heroes/hero_legend_cargo_qasr.png',
      quoteAr: 'الذهب والموارد هي وقود كل نصر عظيم.',
      quoteEn: 'Resources are the lifeblood of every empire.',
      combatRoleAr: 'القدرة الفريدة: قافلة الإمبراطورية — أسرع جمع موارد وأعلى حمولة شحن.',
      combatRoleEn: 'Unique Ability: Imperial Convoy — elite gathering speed & march speed.',
      recommendedPartnerKeys: <String>[
        'hero_cargo_omar',
        'hero_cargo_yara',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'qasr_imperial_convoy',
          nameAr: 'القدرة الفريدة: قافلة الإمبراطورية',
          nameEn: 'Unique: Imperial Convoy',
          descAr: 'يرفع سرعة جمع الموارد على خريطة العالم بشكل هائل.',
          descEn: 'Massively boosts World Map resource gathering speed.',
          statKey: 'gather_speed_bps',
          baseBps: 1400,
          stepBps: 300,
          unlockStar: 1,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'qasr_turbo_logistics',
          nameAr: 'خطوط الإمداد السريعة',
          nameEn: 'Express Supply Lines',
          descAr: 'يسرّع حركة جميع الحملات على الخريطة.',
          descEn: 'Boosts World Map march travel speed.',
          statKey: 'march_speed_bps',
          baseBps: 1100,
          stepBps: 250,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'qasr_armored_cargo',
          nameAr: 'تدريع القوافل الملكية',
          nameEn: 'Royal Armored Cargo',
          descAr: 'يرفع دفاع وحيوية فرق الشحن.',
          descEn: 'Boosts Cargo Teams defense.',
          statKey: 'cargo_defense_bps',
          baseBps: 1000,
          stepBps: 230,
          unlockStar: 3,
        ),
        HeroSkillSpec(
          key: 'qasr_war_economy',
          nameAr: 'اقتصاد الحرب المتكامل',
          nameEn: 'Total War Economy',
          descAr: 'يرفع حيوية جميع القوات أثناء حملات الجمع والغارات.',
          descEn: 'Increases all-troop vitality during raids and gathering.',
          statKey: 'all_vitality_bps',
          baseBps: 850,
          stepBps: 200,
          unlockStar: 4,
        ),
      ],
    ),
    HeroDefinition(
      heroKey: 'hero_warpass_sovereign',
      unitClass: UnitType.infantry,
      rarity: HeroRarity.legendary,
      isStarter: false,
      recruitShards: 50,
      nameAr: 'القائد الأعلى (بطل War Pass)',
      nameEn: 'Supreme Sovereign (War Pass)',
      titleAr: 'بطل الموسم الخارق الحصري',
      titleEn: 'Exclusive War Pass Mythic Hero',
      loreAr:
          'أقوى بطل في إمبراطورية العرب — يُفتح فوراً عند تفعيل الـ War Pass. يقود جميع فئات القوات بقوة سيادية خارقة ومضاعفة لحجم الحشود.',
      loreEn:
          'The strongest commander in Arab Empire — unlocked instantly with War Pass. Buffs all troop classes with unmatched sovereign power.',
      icon: LucideIcons.crown,
      sortOrder: 21,
      assetPath: 'assets/images/heroes/hero_warpass_sovereign.png',
      quoteAr: 'العاصمة الملكية لا تخضع إلا لمن يملك القوة والسيادة.',
      quoteEn: 'The Royal Capital bows only to supreme sovereignty.',
      combatRoleAr: 'القدرة الفريدة: السيادة المطلقة — تعزيز خارق لكل القوات (+18% هجوم ودفاع وحيوية).',
      combatRoleEn: 'Unique Ability: Absolute Sovereignty — massive all-troop combat buffs.',
      recommendedPartnerKeys: <String>[
        'hero_legend_infantry_salah',
        'hero_legend_snipers_eagle',
        'hero_legend_machines_titan',
      ],
      skills: <HeroSkillSpec>[
        HeroSkillSpec(
          key: 'sovereign_absolute_rule',
          nameAr: 'القدرة الفريدة: السيادة المطلقة',
          nameEn: 'Unique: Absolute Sovereignty',
          descAr: 'يرفع هجوم جميع فئات القوات بفرق واضح وساحق في كل المعارك.',
          descEn: 'Dramatically boosts Attack for ALL troop classes in every battle.',
          statKey: 'all_attack_bps',
          baseBps: 1800,
          stepBps: 380,
          unlockStar: 1,
          isTactical: true,
        ),
        HeroSkillSpec(
          key: 'sovereign_imperial_aegis',
          nameAr: 'درع السيادة الإمبراطوري',
          nameEn: 'Imperial Aegis',
          descAr: 'يرفع دفاع جميع فئات القوات في الهجوم والدفاع وحرب العاصمة.',
          descEn: 'Dramatically boosts Defense for ALL troop classes.',
          statKey: 'all_defense_bps',
          baseBps: 1700,
          stepBps: 360,
          unlockStar: 2,
        ),
        HeroSkillSpec(
          key: 'sovereign_immortal_will',
          nameAr: 'إرادة لا تُقهر',
          nameEn: 'Immortal Will',
          descAr: 'يرفع حيوية جميع القوات بشكل خارق.',
          descEn: 'Massively boosts Vitality for ALL troop classes.',
          statKey: 'all_vitality_bps',
          baseBps: 1650,
          stepBps: 350,
          unlockStar: 3,
        ),
        HeroSkillSpec(
          key: 'sovereign_lightning_command',
          nameAr: 'القيادة الصاعقة',
          nameEn: 'Lightning Sovereign Command',
          descAr: 'يسرّع المسيرة ويزيد قوة الحشود بشكل استثنائي.',
          descEn: 'Boosts march speed and rally command efficiency.',
          statKey: 'march_speed_bps',
          baseBps: 1400,
          stepBps: 300,
          unlockStar: 4,
        ),
      ],
    ),
  ];

  static const int maxSkillLevel = 10;

  static int skillUpgradeBookCost(int currentSkillLevel) {
    if (currentSkillLevel >= maxSkillLevel) {
      return 0;
    }
    return currentSkillLevel.clamp(1, maxSkillLevel - 1) * 2;
  }

  static const List<HeroSynergySpec> synergies = <HeroSynergySpec>[
    HeroSynergySpec(
      key: 'syn_infantry_vanguard',
      heroKeyA: 'hero_infantry_tariq',
      heroKeyB: 'hero_infantry_layla',
      nameAr: 'درع وسيف الطليعة',
      nameEn: 'Vanguard Shield & Sword',
      descAr: '+8% هجوم ودفاع المشاة عند قيادتهما معاً',
      descEn: '+8% Infantry Attack & Defense when paired together',
      bonusesBps: <String, int>{
        'infantry_attack_bps': 800,
        'infantry_defense_bps': 800,
      },
    ),
    HeroSynergySpec(
      key: 'syn_infantry_bastion',
      heroKeyA: 'hero_infantry_khalid',
      heroKeyB: 'hero_infantry_amira',
      nameAr: 'حصن الصاعقة',
      nameEn: 'Thunderbolt Bastion',
      descAr: '+10% سرعة وحيوية المشاة عند قيادتهما معاً',
      descEn: '+10% Infantry Speed & Vitality when paired together',
      bonusesBps: <String, int>{
        'infantry_speed_bps': 1000,
        'infantry_vitality_bps': 1000,
      },
    ),
    HeroSynergySpec(
      key: 'syn_snipers_phantom',
      heroKeyA: 'hero_snipers_zaid',
      heroKeyB: 'hero_snipers_noor',
      nameAr: 'عين الشبح',
      nameEn: 'Phantom Optics',
      descAr: '+8% هجوم وتفادي القناصة عند قيادتهما معاً',
      descEn: '+8% Snipers Attack & Evasion when paired together',
      bonusesBps: <String, int>{
        'snipers_attack_bps': 800,
        'snipers_evasion_bps': 800,
      },
    ),
    HeroSynergySpec(
      key: 'syn_snipers_falcon',
      heroKeyA: 'hero_snipers_rami',
      heroKeyB: 'hero_snipers_dina',
      nameAr: 'رصد الصقر',
      nameEn: 'Falcon Recon Lock',
      descAr: '+10% سرعة ودفاع القناصة عند قيادتهما معاً',
      descEn: '+10% Snipers Speed & Defense when paired together',
      bonusesBps: <String, int>{
        'snipers_speed_bps': 1000,
        'snipers_defense_bps': 1000,
      },
    ),
    HeroSynergySpec(
      key: 'syn_armor_storm',
      heroKeyA: 'hero_war_machines_karim',
      heroKeyB: 'hero_war_machines_salma',
      nameAr: 'عاصفة المدرعات',
      nameEn: 'Armored Blitz Storm',
      descAr: '+8% سرعة وتفادي آلات الحرب عند قيادتهما معاً',
      descEn: '+8% War Machines Speed & Evasion when paired together',
      bonusesBps: <String, int>{
        'war_machines_speed_bps': 800,
        'war_machines_evasion_bps': 800,
      },
    ),
    HeroSynergySpec(
      key: 'syn_armor_titan',
      heroKeyA: 'hero_war_machines_faisal',
      heroKeyB: 'hero_war_machines_reem',
      nameAr: 'درع الجبابرة',
      nameEn: 'Titan Aegis',
      descAr: '+10% هجوم وحيوية آلات الحرب عند قيادتهما معاً',
      descEn: '+10% War Machines Attack & Vitality when paired together',
      bonusesBps: <String, int>{
        'war_machines_attack_bps': 1000,
        'war_machines_vitality_bps': 1000,
      },
    ),
    HeroSynergySpec(
      key: 'syn_cargo_spoils',
      heroKeyA: 'hero_cargo_omar',
      heroKeyB: 'hero_cargo_hana',
      nameAr: 'قافلة الغنائم',
      nameEn: 'Spoils Convoy',
      descAr: '+12% سعة الحمولة وسرعة الجمع عند قيادتهما معاً',
      descEn: '+12% Cargo Load & Gathering Speed when paired together',
      bonusesBps: <String, int>{
        'cargo_load_bps': 1200,
        'gather_speed_bps': 1200,
      },
    ),
    HeroSynergySpec(
      key: 'syn_cargo_wealth',
      heroKeyA: 'hero_cargo_sami',
      heroKeyB: 'hero_cargo_yara',
      nameAr: 'شريان الثروة',
      nameEn: 'Artery of Wealth',
      descAr: '+12% سرعة المسير وجمع الموارد عند قيادتهما معاً',
      descEn: '+12% March Speed & Gathering Speed when paired together',
      bonusesBps: <String, int>{
        'march_speed_bps': 1200,
        'gather_speed_bps': 1200,
      },
    ),
  ];

  static List<HeroSynergySpec> activeSynergiesFor(Iterable<String> heroKeys) {
    final Set<String> normalized = heroKeys
        .map((String k) => normalizeHeroKey(k))
        .toSet();
    return synergies
        .where((HeroSynergySpec s) => s.matches(normalized))
        .toList();
  }

  static HeroDefinition byKey(String heroKey) {
    final String clean = normalizeHeroKey(heroKey);
    for (final HeroDefinition def in heroes) {
      if (def.heroKey == clean) {
        return def;
      }
    }
    return heroes.first;
  }

  static List<HeroDefinition> byClass(UnitType? unitClass) {
    if (unitClass == null) {
      return heroes;
    }
    return heroes
        .where((HeroDefinition h) => h.unitClass == unitClass)
        .toList();
  }

  static int xpToNextLevel(int level) {
    if (level >= maxLevel) {
      return 0;
    }
    final int clamped = level.clamp(1, maxLevel - 1);
    return (200 * clamped) + (50 * clamped * clamped);
  }

  static int starUpShardCost(int currentStars) {
    switch (currentStars) {
      case 1:
        return 15;
      case 2:
        return 30;
      case 3:
        return 50;
      case 4:
        return 80;
      default:
        return 0;
    }
  }

  /// Single source of truth for a single hero's march troop capacity across
  /// HeroDetailSheet and MarchDispatchSheet (~50K for a max Lv.60 5★ hero
  /// with Science march-capacity research; ~250K for a 5-hero march).
  static int heroCommandCapacity({
    required int level,
    required int stars,
    required int hqLevel,
    required int sciMarchPct,
  }) {
    final int lvl = level.clamp(1, maxLevel);
    final int st = stars.clamp(1, maxStars);
    final int hq = hqLevel.clamp(1, 30);
    final int base = 2500 + (lvl * 300) + (st * 900) + (hq * 50);
    return (base * (1.0 + (sciMarchPct / 10000.0))).round();
  }

  /// Maximum total ally heroes a player's HQ can host for EITHER defensive
  /// ally reinforcements OR outgoing alliance rallies:
  /// HQ 1–5 → 20 | HQ 6–15 → 40 | HQ 16–25 → 60 | HQ 26–30 → 80.
  static int maxAllyHeroCap(int hqLevel) {
    if (hqLevel <= 5) {
      return 20;
    }
    if (hqLevel <= 15) {
      return 40;
    }
    if (hqLevel <= 25) {
      return 60;
    }
    return 80;
  }
}
