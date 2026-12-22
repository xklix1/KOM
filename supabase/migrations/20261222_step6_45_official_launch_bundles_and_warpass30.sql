-- =============================================================================
-- Arab Empire (إمبراطورية العرب) — Step 6.45: Official Launch Bundles & $30 War Pass
-- =============================================================================
-- 1. Sets War Pass price to $30.00 (unlocks exclusive Mythic hero
--    `hero_warpass_sovereign` + balanced 30-tier Gold, Speedups, Hero Shards).
-- 2. Seeds 6 real Official Launch Store Bundles across all 3 categories:
--      - Value (القيمة): Building Pack, Troop Training Pack
--      - Offer (العرض): Hospital Healing Pack, Elite Gear Forge Pack, War Shields Pack
--      - Hero (عرض البطل): Legendary Commanders & Shards Pack
-- Safe to run multiple times (idempotent).
-- =============================================================================

-- 1. Set Official Launch War Pass price = $30.00 USD
UPDATE public.app_payment_settings
SET war_pass_price = 30.00,
    currency_label = 'USD',
    usd_to_egp_rate = COALESCE(NULLIF(usd_to_egp_rate, 0), 50.00),
    updated_at = timezone('utc', now())
WHERE id = 1;

-- 2. Clear placeholder starter bundles & seed Official Launch Bundles
DELETE FROM public.store_bundles
WHERE title_en IN (
  'Royal Speedup Pack',
  'Elite Gear Forge Pack',
  'Castle Shields & Buffs Pack',
  'Royal Building & Upgrade Pack',
  'Grand Army Training Pack',
  'Emergency Hospital Healing Pack',
  'War Shields & Boosts Pack',
  'Legendary Heroes & Shards Pack'
);

INSERT INTO public.store_bundles (
  title_ar, title_en, description_ar, price_topup, value_pct, badge_text,
  purchase_limit_type, max_purchases, category, bonus_bullion, bonus_pct,
  rewards_json, is_active, sort_order
)
VALUES
  -- 1. حزمة البناء والتطوير (القيمة)
  (
    'حزمة البناء والتطوير الملكية',
    'Royal Building & Upgrade Pack',
    'مسرّعات بناء ضخمة وموارد أساسية لرفع المقر والمباني بسرعة.',
    4.99, 500, 'البناء',
    'total', 3, 'value', 600, 50,
    '{
      "bullion": 1200,
      "cash": 500000,
      "food": 300000,
      "iron": 300000,
      "oil": 150000,
      "vip_points": 500,
      "items": {
        "speedup_60m": 20,
        "speedup_3h": 10,
        "speedup_8h": 4,
        "crate_cash_100k": 5,
        "crate_iron_25k": 10
      }
    }'::jsonb,
    true, 1
  ),

  -- 2. حزمة تدريب الجنود (القيمة)
  (
    'حزمة تدريب الجيوش الجرارة',
    'Grand Army Training Pack',
    'تسريعات تدريب وموارد ضخمة وتعزيز سرعة التدريب لبناء جيشك فوراً.',
    9.99, 600, 'تدريب الجنود',
    'daily', 3, 'value', 1200, 50,
    '{
      "bullion": 2400,
      "cash": 1000000,
      "food": 1200000,
      "iron": 800000,
      "oil": 400000,
      "vip_points": 1000,
      "items": {
        "speedup_60m": 30,
        "speedup_3h": 15,
        "speedup_8h": 6,
        "training_boost_25_4h": 4,
        "crate_food_25k": 20,
        "crate_iron_25k": 15
      }
    }'::jsonb,
    true, 2
  ),

  -- 3. حزمة العلاج والمستشفى (العرض)
  (
    'حزمة العلاج والمستشفى العاجلة',
    'Emergency Hospital Healing Pack',
    'تسريعات علاج وموارد فورية لإعادة الجرحى إلى ساحة المعركة فوراً.',
    4.99, 550, 'علاج فوري',
    'daily', 5, 'offer', 500, 50,
    '{
      "bullion": 1000,
      "cash": 600000,
      "food": 800000,
      "iron": 400000,
      "vip_points": 400,
      "items": {
        "speedup_15m": 40,
        "speedup_60m": 25,
        "speedup_3h": 8,
        "crate_food_25k": 15
      }
    }'::jsonb,
    true, 3
  ),

  -- 4. حزمة حدادة العتاد النخبوية (العرض)
  (
    'حزمة حدادة العتاد النخبوية',
    'Elite Gear Forge Pack',
    'مواد تصنيع العتاد الأربعة وحافظات كريستالات لرفع قوة قائدك.',
    14.99, 650, 'عتاد الحرب',
    'weekly', 2, 'offer', 1800, 50,
    '{
      "bullion": 3600,
      "vip_points": 1500,
      "items": {
        "gear_mat_titanium": 40,
        "gear_mat_blueprint": 40,
        "gear_mat_microchip": 40,
        "gear_mat_power_core": 40,
        "crystal_pouch_lv1": 15
      }
    }'::jsonb,
    true, 4
  ),

  -- 5. حزمة دروع وتعزيزات الحرب (العرض)
  (
    'حزمة دروع وتعزيزات الحرب',
    'War Shields & Boosts Pack',
    'دروع سلام ومضاد تجسس وتوسعة قوات وتعزيزات هجوم ودفاع جاهزة للحرب.',
    7.99, 500, 'عرض حرب',
    'daily', 3, 'offer', 900, 50,
    '{
      "bullion": 1800,
      "vip_points": 800,
      "items": {
        "shield_24h": 4,
        "anti_spy_24h": 4,
        "march_size_25_4h": 4,
        "atk_boost_25_24h": 3,
        "def_boost_25_24h": 3,
        "recall_all_marches": 2
      }
    }'::jsonb,
    true, 5
  ),

  -- 6. حزمة الأبطال والشظايا الأسطورية (عرض البطل)
  (
    'حزمة القادة والأبطال الأسطورية',
    'Legendary Heroes & Shards Pack',
    'شظايا أبطال ومفاتيح تجنيد وكتب خبرة ومهارات لتقوية أبطالك للحد الأقصى.',
    19.99, 700, 'عرض البطل',
    'total', 2, 'hero', 2500, 50,
    '{
      "bullion": 5000,
      "vip_points": 2000,
      "items": {
        "hero_shard_generic": 60,
        "hero_recruit_ticket": 25,
        "hero_xp_book_large": 40,
        "hero_skill_book": 30
      }
    }'::jsonb,
    true, 6
  );
