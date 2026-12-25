import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/events/domain/events_models.dart';

/// Tight hardcore economy catalog for the 4 recurring competitive events:
/// 1. Construction Race (every 4h)
/// 2. House of Wisdom / Research Race (every 6h)
/// 3. Troop Training Race (every 8h)
/// 4. PvP Kill Event (every 24h — player kills only, no NPC rebels)
final class EventsCatalog {
  const EventsCatalog._();

  static const Color _common = Color(0xFF64748B);
  static const Color _rare = AppColors.neonTechAccent;
  static const Color _epic = Color(0xFFB36BFF);
  static const Color _legendary = AppColors.goldBright;

  static EventRewardEntry _item(
    String key,
    int qty,
    String labelAr,
    String labelEn,
    Color rarity,
  ) =>
      EventRewardEntry(
        itemKey: key,
        labelAr: labelAr,
        labelEn: labelEn,
        quantity: qty,
        assetPath: GameAssets.bagItemAsset(key) ?? GameAssets.hudDockBag,
        rarityColor: rarity,
      );

  static List<EventChestSpec> _shortEventChests(
    List<int> thresholds, {
    EventRewardEntry? chest5Buff,
  }) {
    return <EventChestSpec>[
      EventChestSpec(
        index: 1,
        requiredScore: thresholds[0],
        chestAssetPath: GameAssets.eventChestTier1,
        fallbackAssetPath: 'assets/images/bag/crate_cash_25k.png',
        tierColor: const Color(0xFF22C55E),
        rewards: <EventRewardEntry>[
          _item('crate_cash_25k', 1, 'صندوق نقد 25K', '25K Cash Crate', _rare),
          _item('speedup_5m', 2, 'تسريع 5 د', '5m Speedup', _common),
        ],
      ),
      EventChestSpec(
        index: 2,
        requiredScore: thresholds[1],
        chestAssetPath: GameAssets.eventChestTier2,
        fallbackAssetPath: 'assets/images/bag/crate_food_5k.png',
        tierColor: AppColors.neonTechAccent,
        rewards: <EventRewardEntry>[
          _item('crate_food_5k', 2, 'صندوق غذاء 5K', '5K Food Crate', _common),
          _item('speedup_5m', 3, 'تسريع 5 د', '5m Speedup', _common),
        ],
      ),
      EventChestSpec(
        index: 3,
        requiredScore: thresholds[2],
        chestAssetPath: GameAssets.eventChestTier3,
        fallbackAssetPath: 'assets/images/bag/crate_iron_5k.png',
        tierColor: _epic,
        rewards: <EventRewardEntry>[
          _item('crate_iron_5k', 2, 'صندوق حديد 5K', '5K Iron Crate', _rare),
          _item('speedup_15m', 2, 'تسريع 15 د', '15m Speedup', _rare),
        ],
      ),
      EventChestSpec(
        index: 4,
        requiredScore: thresholds[3],
        chestAssetPath: GameAssets.eventChestTier4,
        fallbackAssetPath: 'assets/images/bag/vip_points_100.png',
        tierColor: const Color(0xFFEF4444),
        rewards: <EventRewardEntry>[
          _item('crate_oil_2k', 2, 'صندوق نفط 2K', '2K Oil Crate', _rare),
          _item('speedup_15m', 2, 'تسريع 15 د', '15m Speedup', _rare),
          _item('vip_points_100', 1, 'نقاط VIP 100', '100 VIP Pts', _epic),
        ],
      ),
      EventChestSpec(
        index: 5,
        requiredScore: thresholds[4],
        chestAssetPath: GameAssets.eventChestTier5,
        fallbackAssetPath: 'assets/images/bag/crate_cash_25k.png',
        tierColor: _legendary,
        rewards: <EventRewardEntry>[
          _item('crate_cash_100k', 1, 'خزينة نقد 100K', '100K Cash Treasury', _epic),
          _item('speedup_15m', 3, 'تسريع 15 د', '15m Speedup', _rare),
          _item(
            'hero_xp_book_small',
            1,
            'كتاب خبرة بطل',
            'Hero XP Book',
            _epic,
          ),
          ?chest5Buff,
        ],
      ),
    ];
  }

  static List<EventRankTierSpec> _shortEventRankTiers() {
    return <EventRankTierSpec>[
      EventRankTierSpec(
        rankLabelAr: 'المركز 1',
        rankLabelEn: 'Rank 1',
        minRank: 1,
        maxRank: 1,
        rewards: <EventRewardEntry>[
          _item('crate_cash_100k', 2, 'خزينة نقد 100K', '100K Cash Treasury', _legendary),
          _item('speedup_60m', 2, 'تسريع 60 د', '60m Speedup', _epic),
          _item('crystal_pouch_lv1', 1, 'كيس كريستال', 'Crystal Pouch', _epic),
          _item('hero_xp_book_small', 2, 'كتاب خبرة بطل', 'Hero XP Book', _epic),
        ],
      ),
      EventRankTierSpec(
        rankLabelAr: 'المركز 2',
        rankLabelEn: 'Rank 2',
        minRank: 2,
        maxRank: 2,
        rewards: <EventRewardEntry>[
          _item('crate_cash_100k', 1, 'خزينة نقد 100K', '100K Cash Treasury', _epic),
          _item('speedup_60m', 1, 'تسريع 60 د', '60m Speedup', _epic),
          _item('speedup_15m', 2, 'تسريع 15 د', '15m Speedup', _rare),
          _item('hero_xp_book_small', 1, 'كتاب خبرة بطل', 'Hero XP Book', _epic),
        ],
      ),
      EventRankTierSpec(
        rankLabelAr: 'المركز 3',
        rankLabelEn: 'Rank 3',
        minRank: 3,
        maxRank: 3,
        rewards: <EventRewardEntry>[
          _item('crate_cash_25k', 2, 'صندوق نقد 25K', '25K Cash Crate', _rare),
          _item('speedup_15m', 3, 'تسريع 15 د', '15m Speedup', _rare),
          _item('vip_points_100', 1, 'نقاط VIP 100', '100 VIP Pts', _epic),
        ],
      ),
      EventRankTierSpec(
        rankLabelAr: 'المراكز 4 – 10',
        rankLabelEn: 'Ranks 4 - 10',
        minRank: 4,
        maxRank: 10,
        rewards: <EventRewardEntry>[
          _item('crate_cash_25k', 1, 'صندوق نقد 25K', '25K Cash Crate', _rare),
          _item('speedup_15m', 2, 'تسريع 15 د', '15m Speedup', _rare),
          _item('crate_food_5k', 2, 'صندوق غذاء 5K', '5K Food Crate', _common),
        ],
      ),
      EventRankTierSpec(
        rankLabelAr: 'المراكز 11 – 15',
        rankLabelEn: 'Ranks 11 - 15',
        minRank: 11,
        maxRank: 15,
        rewards: <EventRewardEntry>[
          _item('crate_cash_5k', 2, 'صندوق نقد 5K', '5K Cash Crate', _common),
          _item('speedup_5m', 2, 'تسريع 5 د', '5m Speedup', _common),
        ],
      ),
    ];
  }

  static final List<EventDefinition> all = <EventDefinition>[
    EventDefinition(
      eventKey: 'construction_race',
      titleAr: 'سباق البناء',
      titleEn: 'Construction Race',
      periodHours: 4,
      minRankScore: 12000,
      bannerAssetPath: GameAssets.eventBannerConstruction,
      fallbackBannerAssetPath: GameAssets.modernCityBase,
      ruleCardTitleAr: 'أبنية المدينة والترقيات',
      ruleCardTitleEn: 'City Construction & Upgrades',
      ruleDescriptionAr:
          'تطوير وإنشاء أي مبنى داخل مدينتك يمنحك نقاطاً فور اكتمال الترقية (120 × مربع مستوى المبنى الجديد). يتكرر الحدث كل 4 ساعات. يجب بلوغ 12,000 نقطة للدخول في قائمة الترتيب.',
      ruleDescriptionEn:
          'Upgrading any building in your city awards points upon completion (120 x new level squared). Resets every 4 hours. Reach 12,000 points to qualify for Top 15 ranking rewards.',
      chests: _shortEventChests(
        const <int>[2500, 6000, 12000, 22000, 36000],
        chest5Buff: _item(
          'def_boost_15_8h',
          1,
          'تعزيز الدفاع +15% (8س)',
          'Defense Boost +15% (8h)',
          _epic,
        ),
      ),
      rankTiers: _shortEventRankTiers(),
    ),
    EventDefinition(
      eventKey: 'house_of_wisdom',
      titleAr: 'دار الحكمة',
      titleEn: 'House of Wisdom',
      periodHours: 6,
      minRankScore: 12000,
      bannerAssetPath: GameAssets.eventBannerWisdom,
      fallbackBannerAssetPath: GameAssets.buildingResearchCenter,
      ruleCardTitleAr: 'البحوث التقنية والعسكرية',
      ruleCardTitleEn: 'Technology & War Research',
      ruleDescriptionAr:
          'إتمام أي بحث في مركز الأبحاث يمنحك نقاطاً حسب مستوى البحث المكتمل (220 × مربع مستوى البحث). يتكرر الحدث كل 6 ساعات. يجب بلوغ 12,000 نقطة للدخول في الترتيب.',
      ruleDescriptionEn:
          'Completing any technology in the Research Center awards points based on the new level (220 x level squared). Resets every 6 hours. Reach 12,000 points to qualify for ranking rewards.',
      chests: _shortEventChests(
        const <int>[2500, 6000, 12000, 22000, 36000],
        chest5Buff: _item(
          'anti_spy_8h',
          1,
          'تشويش ضد التجسس (8س)',
          'Anti-Spy Jammer (8h)',
          _epic,
        ),
      ),
      rankTiers: _shortEventRankTiers(),
    ),
    EventDefinition(
      eventKey: 'troop_training',
      titleAr: 'سباق التجنيد',
      titleEn: 'Troop Mobilization',
      periodHours: 8,
      minRankScore: 16000,
      bannerAssetPath: GameAssets.eventBannerTraining,
      fallbackBannerAssetPath: GameAssets.buildingWarMachinesBarracks,
      ruleCardTitleAr: 'تجنيد الحراس والمخترقين والآليات',
      ruleCardTitleEn: 'Recruit Troops Across Barracks',
      ruleDescriptionAr:
          'تجنيد القوات في الثكنات يمنحك نقاطاً عن كل جندي جاهز حسب درجته (من 2 نقطة لـ T1 حتى 160 نقطة لـ T10). يتكرر الحدث كل 8 ساعات. يتطلب 16,000 نقطة لدخول الترتيب.',
      ruleDescriptionEn:
          'Recruiting troops across your barracks awards points per troop by tier (2 pts for T1 up to 160 pts for T10). Resets every 8 hours. Reach 16,000 points to qualify for Top 15.',
      chests: _shortEventChests(
        const <int>[3500, 8500, 16000, 30000, 50000],
        chest5Buff: _item(
          'atk_boost_15_8h',
          1,
          'تعزيز الهجوم +15% (8س)',
          'Attack Boost +15% (8h)',
          _epic,
        ),
      ),
      rankTiers: _shortEventRankTiers(),
    ),
    EventDefinition(
      eventKey: 'hero_development',
      titleAr: 'تطوير الأبطال',
      titleEn: 'Hero Ascension',
      periodHours: 12,
      minRankScore: 10000,
      bannerAssetPath: GameAssets.heroInfantryTariq,
      fallbackBannerAssetPath: GameAssets.heroInfantryTariq,
      ruleCardTitleAr: 'تجنيد وترقية الأبطال والمهارات',
      ruleCardTitleEn: 'Recruit & Upgrade Heroes & Skills',
      ruleDescriptionAr:
          'احصل على نقاط عند تجنيد بطل جديد (+1,500)، رفع مستوى بطل (+300/مستوى)، رفع نجوم بطل (+2,000/نجمة)، أو تطوير مهارة بطل (+800/مستوى). جوائز مخصصة بالكامل لكتب الخبرة والمهارات وشظايا ومفاتيح التجنيد! يتكرر كل 12 ساعة.',
      ruleDescriptionEn:
          'Earn points by recruiting a hero (+1,500), leveling up (+300/lv), star ascension (+2,000/star), or upgrading hero skills (+800/lv). Rewards include XP Books, Skill Books, Shards & Recruit Keys! Resets every 12 hours.',
      chests: <EventChestSpec>[
        EventChestSpec(
          index: 1,
          requiredScore: 2000,
          chestAssetPath: GameAssets.eventChestTier1,
          fallbackAssetPath: 'assets/images/bag/hero_xp_book_small.png',
          tierColor: const Color(0xFF22C55E),
          rewards: <EventRewardEntry>[
            _item('hero_xp_book_small', 2, 'كتاب خبرة بطل', 'Hero XP Book', _rare),
            _item('crate_cash_25k', 1, 'صندوق نقد 25K', '25K Cash Crate', _common),
          ],
        ),
        EventChestSpec(
          index: 2,
          requiredScore: 5000,
          chestAssetPath: GameAssets.eventChestTier2,
          fallbackAssetPath: 'assets/images/bag/hero_skill_book.png',
          tierColor: AppColors.neonTechAccent,
          rewards: <EventRewardEntry>[
            _item('hero_xp_book_small', 3, 'كتاب خبرة بطل', 'Hero XP Book', _rare),
            _item('hero_skill_book', 1, 'كتاب مهارة بطل', 'Hero Skill Book', _epic),
          ],
        ),
        EventChestSpec(
          index: 3,
          requiredScore: 10000,
          chestAssetPath: GameAssets.eventChestTier3,
          fallbackAssetPath: 'assets/images/bag/hero_shard_generic.png',
          tierColor: _epic,
          rewards: <EventRewardEntry>[
            _item('hero_xp_book_large', 1, 'كتاب خبرة كبير', 'Large XP Book', _epic),
            _item('hero_shard_generic', 2, 'شظية بطل', 'Hero Shard', _epic),
            _item('hero_skill_book', 1, 'كتاب مهارة بطل', 'Hero Skill Book', _epic),
          ],
        ),
        EventChestSpec(
          index: 4,
          requiredScore: 18000,
          chestAssetPath: GameAssets.eventChestTier4,
          fallbackAssetPath: 'assets/images/bag/hero_recruit_ticket.png',
          tierColor: const Color(0xFFEF4444),
          rewards: <EventRewardEntry>[
            _item('hero_xp_book_large', 2, 'كتاب خبرة كبير', 'Large XP Book', _epic),
            _item('hero_shard_generic', 3, 'شظية بطل', 'Hero Shard', _legendary),
            _item('hero_recruit_ticket', 1, 'مفتاح تجنيد بطل', 'Recruit Key', _legendary),
          ],
        ),
        EventChestSpec(
          index: 5,
          requiredScore: 30000,
          chestAssetPath: GameAssets.eventChestTier5,
          fallbackAssetPath: 'assets/images/bag/hero_recruit_ticket.png',
          tierColor: _legendary,
          rewards: <EventRewardEntry>[
            _item('hero_xp_book_large', 3, 'كتاب خبرة كبير', 'Large XP Book', _epic),
            _item('hero_shard_generic', 5, 'شظية بطل', 'Hero Shard', _legendary),
            _item('hero_skill_book', 2, 'كتاب مهارة بطل', 'Hero Skill Book', _epic),
            _item('hero_recruit_ticket', 2, 'مفتاح تجنيد بطل', 'Recruit Key', _legendary),
          ],
        ),
      ],
      rankTiers: _shortEventRankTiers(),
    ),
    EventDefinition(
      eventKey: 'rebel_hunt',
      titleAr: 'صيد المتمردين',
      titleEn: 'Rebel Hunt',
      periodHours: 8,
      minRankScore: 10000,
      bannerAssetPath: GameAssets.eventBannerKillPvp,
      fallbackBannerAssetPath: GameAssets.unitInfantryT10,
      ruleCardTitleAr: 'تطهير معسكرات المتمردين',
      ruleCardTitleEn: 'Defeat Rebel Camps on the Map',
      ruleDescriptionAr:
          'هاجم معسكرات المتمردين على خريطة العالم واحصل على 400 نقطة × مستوى المعسكر عن كل انتصار (بحد أدنى 500 نقطة). الصندوق الخامس يمنحك كتب خبرة وشظايا أبطال! يتكرر الحدث كل 8 ساعات.',
      ruleDescriptionEn:
          'Defeat Rebel Camps on the World Map to earn 400 pts x camp level per victory (min 500 pts). Chest 5 awards Large Hero XP Books & Hero Shards! Resets every 8 hours.',
      chests: _shortEventChests(
        const <int>[2000, 5000, 10000, 18000, 30000],
        chest5Buff: _item(
          'hero_shard_generic',
          2,
          'شظية بطل + كتاب كبير',
          'Hero Shards + XP Book',
          _legendary,
        ),
      ),
      rankTiers: _shortEventRankTiers(),
    ),
    EventDefinition(
      eventKey: 'resource_gathering',
      titleAr: 'حصد الموارد',
      titleEn: 'Resource Harvest',
      periodHours: 12,
      minRankScore: 15000,
      bannerAssetPath: GameAssets.eventBannerConstruction,
      fallbackBannerAssetPath: GameAssets.eventBannerConstruction,
      ruleCardTitleAr: 'جمع الموارد من خريطة العالم',
      ruleCardTitleEn: 'Gather Resources on World Map',
      ruleDescriptionAr:
          'أرسل قواتك لجمع الكاش والغذاء والحديد والنفط من حقول الموارد على الخريطة. كل 100 وحدة موارد تعود بها إلى مدينتك تمنحك نقطة واحدة. الصندوق الخامس يمنحك كتاب مهارة بطل! يتكرر كل 12 ساعة.',
      ruleDescriptionEn:
          'Gather Cash, Food, Iron, and Oil from World Map resource tiles. Every 100 resources returned awards 1 point. Chest 5 includes a Hero Skill Book! Resets every 12 hours.',
      chests: _shortEventChests(
        const <int>[3000, 7500, 15000, 28000, 45000],
        chest5Buff: _item(
          'hero_skill_book',
          1,
          'كتاب مهارة بطل',
          'Hero Skill Book',
          _epic,
        ),
      ),
      rankTiers: _shortEventRankTiers(),
    ),
    EventDefinition(
      eventKey: 'pvp_kill_event',
      titleAr: 'التحدي القتالي',
      titleEn: 'PvP Kill Event',
      periodHours: 24,
      minRankScore: 35000,
      bannerAssetPath: GameAssets.eventBannerKillPvp,
      fallbackBannerAssetPath: GameAssets.unitWarMachinesT10,
      ruleCardTitleAr: 'قتل قوات اللاعبين (PvP فقط)',
      ruleCardTitleEn: 'Eliminate Enemy Player Troops (PvP Only)',
      ruleDescriptionAr:
          'احصل على 18 نقطة عن كل جندي تقضي عليه من قوات اللاعبين المنافسين في الهجوم أو الحشد أو الدفاع. ملاحظة: قتال المتمردين (NPC) لا يُحتسب ضمن هذا الحدث. يتكرر الحدث كل 24 ساعة ويتطلب 35,000 نقطة لدخول الترتيب.',
      ruleDescriptionEn:
          'Earn 18 points for every enemy player troop eliminated in PvP attacks, rallies, or city defense. Note: NPC Rebels do not count. Resets every 24 hours; 35,000 points required for Top 15.',
      chests: <EventChestSpec>[
        EventChestSpec(
          index: 1,
          requiredScore: 7500,
          chestAssetPath: GameAssets.eventChestTier1,
          fallbackAssetPath: 'assets/images/bag/crate_cash_5k.png',
          tierColor: const Color(0xFF22C55E),
          rewards: <EventRewardEntry>[
            _item('crate_cash_25k', 2, 'صندوق نقد 25K', '25K Cash Crate', _rare),
            _item('speedup_5m', 2, 'تسريع 5 د', '5m Speedup', _common),
          ],
        ),
        EventChestSpec(
          index: 2,
          requiredScore: 18000,
          chestAssetPath: GameAssets.eventChestTier2,
          fallbackAssetPath: 'assets/images/bag/crate_food_5k.png',
          tierColor: AppColors.neonTechAccent,
          rewards: <EventRewardEntry>[
            _item('crate_food_5k', 3, 'صندوق غذاء 5K', '5K Food Crate', _common),
            _item('speedup_15m', 2, 'تسريع 15 د', '15m Speedup', _rare),
          ],
        ),
        EventChestSpec(
          index: 3,
          requiredScore: 35000,
          chestAssetPath: GameAssets.eventChestTier3,
          fallbackAssetPath: 'assets/images/bag/crate_iron_5k.png',
          tierColor: _epic,
          rewards: <EventRewardEntry>[
            _item('crate_iron_5k', 3, 'صندوق حديد 5K', '5K Iron Crate', _rare),
            _item('speedup_15m', 3, 'تسريع 15 د', '15m Speedup', _rare),
            _item('vip_points_100', 1, 'نقاط VIP 100', '100 VIP Pts', _epic),
          ],
        ),
        EventChestSpec(
          index: 4,
          requiredScore: 65000,
          chestAssetPath: GameAssets.eventChestTier4,
          fallbackAssetPath: 'assets/images/bag/shield_4h.png',
          tierColor: const Color(0xFFEF4444),
          rewards: <EventRewardEntry>[
            _item('crate_cash_100k', 1, 'خزينة نقد 100K', '100K Cash Treasury', _epic),
            _item('shield_4h', 1, 'درع سلام 4 س', '4h Peace Shield', _epic),
            _item('speedup_15m', 3, 'تسريع 15 د', '15m Speedup', _rare),
          ],
        ),
        EventChestSpec(
          index: 5,
          requiredScore: 100000,
          chestAssetPath: GameAssets.eventChestTier5,
          fallbackAssetPath: 'assets/images/bag/crystal_pouch_lv1.png',
          tierColor: _legendary,
          rewards: <EventRewardEntry>[
            _item('crate_oil_2k', 3, 'صندوق نفط 2K', '2K Oil Crate', _rare),
            _item('crystal_pouch_lv1', 1, 'كيس كريستال', 'Crystal Pouch', _epic),
            _item(
              'hero_xp_book_small',
              2,
              'كتاب خبرة بطل',
              'Hero XP Book',
              _epic,
            ),
            _item(
              'atk_boost_15_8h',
              1,
              'تعزيز الهجوم +15% (8س)',
              'Attack Boost +15% (8h)',
              _epic,
            ),
            _item(
              'def_boost_15_8h',
              1,
              'تعزيز الدفاع +15% (8س)',
              'Defense Boost +15% (8h)',
              _epic,
            ),
          ],
        ),
      ],
      rankTiers: <EventRankTierSpec>[
        EventRankTierSpec(
          rankLabelAr: 'المركز 1',
          rankLabelEn: 'Rank 1',
          minRank: 1,
          maxRank: 1,
          rewards: <EventRewardEntry>[
            _item('crate_cash_100k', 3, 'خزينة نقد 100K', '100K Cash Treasury', _legendary),
            _item('speedup_3h', 1, 'تسريع 3 س', '3h Speedup', _legendary),
            _item('hero_shard_generic', 2, 'شظايا بطل', 'Hero Shards', _epic),
            _item(
              'crystal_pouch_lv1',
              2,
              'كيس كريستال',
              'Crystal Pouch',
              _epic,
            ),
            _item('shield_8h', 1, 'درع سلام 8 س', '8h Peace Shield', _epic),
          ],
        ),
        EventRankTierSpec(
          rankLabelAr: 'المركز 2',
          rankLabelEn: 'Rank 2',
          minRank: 2,
          maxRank: 2,
          rewards: <EventRewardEntry>[
            _item('crate_cash_100k', 2, 'خزينة نقد 100K', '100K Cash Treasury', _epic),
            _item('speedup_60m', 2, 'تسريع 60 د', '60m Speedup', _epic),
            _item('hero_shard_generic', 1, 'شظية بطل', 'Hero Shard', _epic),
            _item(
              'crystal_pouch_lv1',
              1,
              'كيس كريستال',
              'Crystal Pouch',
              _epic,
            ),
          ],
        ),
        EventRankTierSpec(
          rankLabelAr: 'المركز 3',
          rankLabelEn: 'Rank 3',
          minRank: 3,
          maxRank: 3,
          rewards: <EventRewardEntry>[
            _item('crate_cash_100k', 1, 'خزينة نقد 100K', '100K Cash Treasury', _epic),
            _item('speedup_60m', 1, 'تسريع 60 د', '60m Speedup', _epic),
            _item('hero_shard_generic', 1, 'شظية بطل', 'Hero Shard', _epic),
            _item('march_speedup_50', 1, 'تسريع مسيرة 50%', '50% March Speedup', _epic),
          ],
        ),
        EventRankTierSpec(
          rankLabelAr: 'المراكز 4 – 10',
          rankLabelEn: 'Ranks 4 - 10',
          minRank: 4,
          maxRank: 10,
          rewards: <EventRewardEntry>[
            _item('crate_cash_25k', 2, 'صندوق نقد 25K', '25K Cash Crate', _rare),
            _item('speedup_15m', 2, 'تسريع 15 د', '15m Speedup', _rare),
            _item('march_speedup_25', 1, 'تسريع مسيرة 25%', '25% March Speedup', _rare),
          ],
        ),
        EventRankTierSpec(
          rankLabelAr: 'المراكز 11 – 15',
          rankLabelEn: 'Ranks 11 - 15',
          minRank: 11,
          maxRank: 15,
          rewards: <EventRewardEntry>[
            _item('crate_cash_25k', 1, 'صندوق نقد 25K', '25K Cash Crate', _rare),
            _item('speedup_5m', 3, 'تسريع 5 د', '5m Speedup', _common),
          ],
        ),
      ],
    ),
  ];

  static EventDefinition byKey(String key) {
    for (final EventDefinition def in all) {
      if (def.eventKey == key) {
        return def;
      }
    }
    return all.first;
  }
}
