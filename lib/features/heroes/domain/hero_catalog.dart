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

  bool get isDebuff => statKey.startsWith('debuff_');

  int bpsAt({
    required int level,
    required int stars,
    required bool isUnlocked,
  }) {
    if (!isUnlocked || stars < unlockStar) {
      return 0;
    }
    final int lvlBonus = unlockStar == 1 ? ((level - 1).clamp(0, 59) * 25) : 0;
    final int starSteps = (stars - unlockStar).clamp(0, 4);
    return baseBps + (starSteps * stepBps) + lvlBonus;
  }

  int maxPotentialBps() =>
      baseBps + ((5 - unlockStar) * stepBps) + (unlockStar == 1 ? 59 * 25 : 0);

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
  ];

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
}
