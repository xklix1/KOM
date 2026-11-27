-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.4 (Milestone 4)
-- 1. 8 Heroes System (2 per Troop Class x lore, 3 skills, 1-5 stars, Lv 1-60)
--    - Shard Recruitment & Star Promotion + XP Books + 2-Slot City Garrison
--    - Up to 2..5 March Heroes (expanded by Military March Leadership Gates)
-- 2. Dual Equipment System (2 x 8 Slots = 16 Slots total)
--    - Dev Loadout: 8 slots (watch, suit, phone, tablet, car, office, ring, jet)
--    - War Loadout: 8 slots (war_helm, war_armor, war_weapon, war_insignia,
--                            war_gloves, war_boots, war_comms, war_banner)
--    - One-tap switch_gear_loadout('dev' | 'war')
-- 3. 4-Socket Crystal System (Red=Atk, Blue=Def, Green=Vit, Purple=Spd/Eva)
--    - Crystal Levels 1-6 in bag_item_catalog + Free Socket/Unsocket
--    - 3-to-1 Merge Forge (merge_crystals) + Crystal Pouch Opening
-- 4. Full Server-Authoritative Integration into Combat, Gathering & Research
-- ============================================================================

-- 1. Extend player_profiles with Dual Gear Loadout & Milestone 4 Starter Flags
ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS active_gear_loadout text NOT NULL DEFAULT 'dev'
    CHECK (active_gear_loadout IN ('dev', 'war')),
  ADD COLUMN IF NOT EXISTS heroes_initialized boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS crystal_starter_granted boolean NOT NULL DEFAULT false;

-- 2. Hero Catalog & Player Heroes Tables (Strict RLS, Zero Client Writes)
CREATE TABLE IF NOT EXISTS public.hero_configs (
  hero_key text PRIMARY KEY,
  unit_class text NOT NULL CHECK (unit_class IN ('guards', 'hackers', 'media', 'cargo')),
  rarity text NOT NULL CHECK (rarity IN ('epic', 'legendary')),
  is_starter boolean NOT NULL DEFAULT false,
  recruit_shards int NOT NULL DEFAULT 10 CHECK (recruit_shards >= 1),
  name_ar text NOT NULL,
  name_en text NOT NULL,
  title_ar text NOT NULL,
  title_en text NOT NULL,
  lore_ar text NOT NULL,
  lore_en text NOT NULL,
  skill1_key text NOT NULL,
  skill1_name_ar text NOT NULL,
  skill1_name_en text NOT NULL,
  skill1_stat text NOT NULL,
  skill1_base_bps int NOT NULL,
  skill1_step_bps int NOT NULL,
  skill2_key text NOT NULL,
  skill2_name_ar text NOT NULL,
  skill2_name_en text NOT NULL,
  skill2_stat text NOT NULL,
  skill2_base_bps int NOT NULL,
  skill2_step_bps int NOT NULL,
  skill3_key text NOT NULL,
  skill3_name_ar text NOT NULL,
  skill3_name_en text NOT NULL,
  skill3_stat text NOT NULL,
  skill3_base_bps int NOT NULL,
  skill3_step_bps int NOT NULL,
  sort_order int NOT NULL DEFAULT 1
);

ALTER TABLE public.hero_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'hero_configs' AND policyname = 'hero_configs_select_auth'
  ) THEN
    CREATE POLICY hero_configs_select_auth
      ON public.hero_configs FOR SELECT TO authenticated USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.hero_configs TO authenticated;

INSERT INTO public.hero_configs (
  hero_key, unit_class, rarity, is_starter, recruit_shards,
  name_ar, name_en, title_ar, title_en, lore_ar, lore_en,
  skill1_key, skill1_name_ar, skill1_name_en, skill1_stat, skill1_base_bps, skill1_step_bps,
  skill2_key, skill2_name_ar, skill2_name_en, skill2_stat, skill2_base_bps, skill2_step_bps,
  skill3_key, skill3_name_ar, skill3_name_en, skill3_stat, skill3_base_bps, skill3_step_bps,
  sort_order
) VALUES
  (
    'hero_guards_tariq', 'guards', 'epic', true, 10,
    'القائد طارق الحصين', 'Commander Tariq',
    'حارس البوابة الأولى', 'Warden of the First Gate',
    'ضابط نخبوي صمد في الدفاع عن المقرات المالية الكبرى عشرين عاماً دون أن يُخترق صفه.',
    'An elite security commander who held corporate citadels unbroken for two decades.',
    'tariq_iron_wall', 'درع الصمود', 'Bastion Shield', 'guards_defense_bps', 500, 150,
    'tariq_garrison_oath', 'قسم الحامية', 'Garrison Oath', 'garrison_defense_bps', 600, 200,
    'tariq_unyielding_core', 'عزيمة الحراس', 'Unyielding Vitality', 'guards_vitality_bps', 800, 200,
    1
  ),
  (
    'hero_guards_layla', 'guards', 'legendary', false, 10,
    'العميدة ليلى الفولاذ', 'Warden Layla',
    'سيف الطليعة المدرعة', 'Blade of the Vanguard',
    'قائدة فرق الاقتحام الدفاعي؛ حوّلت خطوط الحراس إلى جدار هجومي كاسح في حروب الأسواق.',
    'Commander of heavy vanguard brigades who forged defensive shields into a relentless spearhead.',
    'layla_steel_salvo', 'وثبة الفولاذ', 'Steel Salvo', 'guards_attack_bps', 600, 180,
    'layla_titan_pulse', 'نبض العملاق', 'Titan Vitality', 'guards_vitality_bps', 550, 160,
    'layla_supreme_guard', 'الدرع الإمبراطوري', 'Imperial Bulwark', 'all_defense_bps', 450, 150,
    2
  ),
  (
    'hero_hackers_zaid', 'hackers', 'legendary', false, 10,
    'المهندس زيد السيبراني', 'Architect Zaid',
    'مهندس الصفر والشفرة', 'Zero-Day Architect',
    'مبتكر أنظمة الاختراق الدقيق؛ يخترق أنظمة الخصم الدفاعية قبل إطلاق أول هجمة في الميدان.',
    'Mastermind of precision intrusion suites capable of shattering rival firewalls before impact.',
    'zaid_zero_day', 'ثغرة اليوم الصفر', 'Zero-Day Strike', 'hackers_attack_bps', 650, 180,
    'zaid_overclock', 'تسريع المعالجات', 'Neural Overclock', 'hackers_speed_bps', 500, 150,
    'zaid_armor_breach', 'كسر التشفير الدفاعي', 'Protocol Breach', 'debuff_enemy_all_defense_bps', 400, 120,
    3
  ),
  (
    'hero_hackers_noor', 'hackers', 'epic', false, 10,
    'الشبح نور الشفرة', 'Cipher Noor',
    'شبح الشبكات المظلمة', 'Darknet Phantom',
    'خبيرة التخفي والمراوغة الرقمية؛ تضلل أجهزة استهداف العدو وتُخرج فرقها بأقل الخسائر.',
    'Master of digital ghosting and evasion who blinds hostile targeting grids under fire.',
    'noor_phantom_mask', 'قناع الشبح', 'Phantom Mask', 'hackers_evasion_bps', 550, 160,
    'noor_encrypted_aegis', 'درع التشفير', 'Encrypted Aegis', 'hackers_defense_bps', 500, 150,
    'noor_signal_mirage', 'سراب الإشارة', 'Signal Mirage', 'all_evasion_bps', 400, 140,
    4
  ),
  (
    'hero_media_karim', 'media', 'legendary', false, 10,
    'المنسق كريم الصدى', 'Director Karim',
    'عقل الحملات الخاطفة', 'Blitz Tactician',
    'مهندس الحروب الإعلامية الخاطفة؛ يقود الغارات السريعة ويقلب معنويات الأسواق في لحظات.',
    'Architect of lightning information raids who strikes before rivals can mobilize a defense.',
    'karim_viral_strike', 'ضربة الصدى', 'Viral Strike', 'media_attack_bps', 650, 180,
    'karim_flash_tempo', 'إيقاع الصاعقة', 'Flash Tempo', 'media_speed_bps', 550, 160,
    'karim_swift_column', 'مسيرة البرق', 'Lightning March', 'march_speed_bps', 500, 150,
    5
  ),
  (
    'hero_media_salma', 'media', 'epic', false, 10,
    'سلمى الشرارة', 'Salma Spark',
    'سيدة التشويش الميداني', 'Master of Interference',
    'مختصة في حرب السمعة والتعطيل الميداني؛ تربك قادة الخصم وتخفض فعالية هجماتهم المباشرة.',
    'Veteran field disruptor whose counter-narratives scatter enemy command cohesion mid-battle.',
    'salma_spark_dash', 'مراوغة الشرارة', 'Spark Evasion', 'media_evasion_bps', 550, 150,
    'salma_resilience', 'ثبات الصدى', 'Broadcast Endurance', 'media_vitality_bps', 500, 150,
    'salma_demoralize', 'إرباك الهجوم', 'Morale Disruptor', 'debuff_enemy_all_attack_bps', 400, 120,
    6
  ),
  (
    'hero_cargo_omar', 'cargo', 'legendary', false, 10,
    'المقدم عمر الجرار', 'Marshal Omar',
    'كاسر الأسوار والحصون', 'Siege Wallbreaker',
    'قائد ألوية النقل الثقيل والحصار؛ صمم قوافل مدرعة تسحق أفخاخ المدن وتحمي الإمدادات.',
    'Commander of armored siege convoys built to crush perimeter traps and breach fortified walls.',
    'omar_heavy_ram', 'الكبش المدرع', 'Armored Ram', 'cargo_attack_bps', 650, 180,
    'omar_trap_crusher', 'ساحق الأفخاخ', 'Siege Breacher', 'siege_attack_bps', 600, 180,
    'omar_hull_plate', 'تدريع القاطرات', 'Reinforced Chassis', 'cargo_vitality_bps', 550, 150,
    7
  ),
  (
    'hero_cargo_hana', 'cargo', 'epic', false, 10,
    'هناء القوافل', 'Quartermaster Hana',
    'ملكة سلاسل الإمداد', 'Sovereign of Logistics',
    'رائدة النقل والتنقيب السريع؛ تضاعف سرعة جمع الموارد وسعة القوافل عبر خريطة العالم.',
    'Master quartermaster whose precision convoys extract field nodes faster and haul record spoils.',
    'hana_rapid_extract', 'تعدين القوافل السريع', 'Rapid Extraction', 'gather_speed_bps', 700, 200,
    'hana_mega_freight', 'حمولة الأسطول', 'Mega Freight Load', 'cargo_load_bps', 800, 220,
    'hana_convoy_guard', 'حراسة القافلة', 'Convoy Escort Def', 'cargo_defense_bps', 500, 150,
    8
  )
ON CONFLICT (hero_key) DO UPDATE SET
  unit_class = EXCLUDED.unit_class,
  rarity = EXCLUDED.rarity,
  is_starter = EXCLUDED.is_starter,
  recruit_shards = EXCLUDED.recruit_shards,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  title_ar = EXCLUDED.title_ar,
  title_en = EXCLUDED.title_en,
  lore_ar = EXCLUDED.lore_ar,
  lore_en = EXCLUDED.lore_en,
  skill1_key = EXCLUDED.skill1_key,
  skill1_name_ar = EXCLUDED.skill1_name_ar,
  skill1_name_en = EXCLUDED.skill1_name_en,
  skill1_stat = EXCLUDED.skill1_stat,
  skill1_base_bps = EXCLUDED.skill1_base_bps,
  skill1_step_bps = EXCLUDED.skill1_step_bps,
  skill2_key = EXCLUDED.skill2_key,
  skill2_name_ar = EXCLUDED.skill2_name_ar,
  skill2_name_en = EXCLUDED.skill2_name_en,
  skill2_stat = EXCLUDED.skill2_stat,
  skill2_base_bps = EXCLUDED.skill2_base_bps,
  skill2_step_bps = EXCLUDED.skill2_step_bps,
  skill3_key = EXCLUDED.skill3_key,
  skill3_name_ar = EXCLUDED.skill3_name_ar,
  skill3_name_en = EXCLUDED.skill3_name_en,
  skill3_stat = EXCLUDED.skill3_stat,
  skill3_base_bps = EXCLUDED.skill3_base_bps,
  skill3_step_bps = EXCLUDED.skill3_step_bps,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.player_heroes (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  hero_key text NOT NULL REFERENCES public.hero_configs(hero_key) ON DELETE CASCADE,
  is_unlocked boolean NOT NULL DEFAULT false,
  level int NOT NULL DEFAULT 1 CHECK (level BETWEEN 1 AND 60),
  xp bigint NOT NULL DEFAULT 0 CHECK (xp >= 0),
  stars int NOT NULL DEFAULT 1 CHECK (stars BETWEEN 1 AND 5),
  shards int NOT NULL DEFAULT 0 CHECK (shards >= 0),
  garrison_slot int NULL CHECK (garrison_slot IS NULL OR garrison_slot IN (1, 2)),
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (user_id, hero_key)
);

CREATE INDEX IF NOT EXISTS idx_player_heroes_user ON public.player_heroes (user_id);

ALTER TABLE public.player_heroes ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'player_heroes' AND policyname = 'player_heroes_select_own'
  ) THEN
    CREATE POLICY player_heroes_select_own
      ON public.player_heroes FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_heroes TO authenticated;

-- 3. Hero Pure Helpers & Initialization
CREATE OR REPLACE FUNCTION public.compute_hero_xp_to_next(p_level int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN COALESCE(p_level, 1) >= 60 THEN 0::bigint
    ELSE (200::bigint * GREATEST(1, COALESCE(p_level, 1))::bigint)
       + (50::bigint * POWER(GREATEST(1, COALESCE(p_level, 1)), 2)::bigint)
  END;
$$;

CREATE OR REPLACE FUNCTION public.compute_hero_star_cost(p_current_stars int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_current_stars, 1)
    WHEN 1 THEN 15
    WHEN 2 THEN 30
    WHEN 3 THEN 50
    WHEN 4 THEN 80
    ELSE 0
  END;
$$;

CREATE OR REPLACE FUNCTION public.compute_player_max_march_heroes(p_user_id uuid)
RETURNS int
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_extra int := 0;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN 2;
  END IF;
  IF to_regclass('public.player_science_research') IS NOT NULL THEN
    SELECT COUNT(*)::int
    INTO v_extra
    FROM public.player_science_research r
    WHERE r.user_id = p_user_id
      AND r.tech_key IN ('mil_leadership_1', 'mil_leadership_2', 'mil_leadership_3')
      AND r.level >= 1;
  END IF;
  RETURN LEAST(5, GREATEST(2, 2 + COALESCE(v_extra, 0)));
END;
$$;

CREATE OR REPLACE FUNCTION public.ensure_player_heroes_locked(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cfg record;
  v_has_garrison boolean := false;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN;
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.player_heroes
    WHERE user_id = p_user_id AND garrison_slot IS NOT NULL
  ) INTO v_has_garrison;

  FOR v_cfg IN SELECT * FROM public.hero_configs ORDER BY sort_order ASC LOOP
    INSERT INTO public.player_heroes (
      user_id, hero_key, is_unlocked, level, xp, stars, shards, garrison_slot, updated_at
    )
    VALUES (
      p_user_id,
      v_cfg.hero_key,
      v_cfg.is_starter,
      1,
      0,
      1,
      0,
      CASE WHEN v_cfg.is_starter AND NOT v_has_garrison THEN 1 ELSE NULL END,
      timezone('utc', now())
    )
    ON CONFLICT (user_id, hero_key) DO NOTHING;

    IF v_cfg.is_starter THEN
      UPDATE public.player_heroes
      SET is_unlocked = true
      WHERE user_id = p_user_id AND hero_key = v_cfg.hero_key AND is_unlocked = false;
    END IF;
  END LOOP;

  UPDATE public.player_profiles
  SET heroes_initialized = true
  WHERE (id = p_user_id OR user_id = p_user_id)
    AND heroes_initialized = false;
END;
$$;

CREATE OR REPLACE FUNCTION public.award_hero_xp_locked(
  p_user_id uuid,
  p_hero_key text,
  p_xp_gain bigint
)
RETURNS TABLE (
  new_level int,
  new_xp bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row public.player_heroes%ROWTYPE;
  v_lvl int;
  v_xp bigint;
  v_req bigint;
BEGIN
  SELECT * INTO v_row
  FROM public.player_heroes
  WHERE user_id = p_user_id AND hero_key = p_hero_key
  FOR UPDATE;

  IF NOT FOUND OR NOT v_row.is_unlocked THEN
    new_level := 1;
    new_xp := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  v_lvl := v_row.level;
  v_xp := v_row.xp + GREATEST(0::bigint, COALESCE(p_xp_gain, 0::bigint));

  WHILE v_lvl < 60 LOOP
    v_req := public.compute_hero_xp_to_next(v_lvl);
    EXIT WHEN v_xp < v_req;
    v_xp := v_xp - v_req;
    v_lvl := v_lvl + 1;
  END LOOP;

  IF v_lvl >= 60 THEN
    v_lvl := 60;
    v_xp := 0;
  END IF;

  UPDATE public.player_heroes
  SET level = v_lvl,
      xp = v_xp,
      updated_at = timezone('utc', now())
  WHERE user_id = p_user_id AND hero_key = p_hero_key;

  new_level := v_lvl;
  new_xp := v_xp;
  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public._build_heroes_payload_locked(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_max_march_heroes int := 2;
  v_generic_shards int := 0;
  v_small_books int := 0;
  v_large_books int := 0;
  v_busy jsonb := '[]'::jsonb;
  v_catalog jsonb := '[]'::jsonb;
  v_heroes jsonb := '[]'::jsonb;
BEGIN
  v_max_march_heroes := public.compute_player_max_march_heroes(p_user_id);

  IF to_regclass('public.player_bag_items') IS NOT NULL THEN
    SELECT
      COALESCE(MAX(CASE WHEN item_key = 'hero_shard_generic' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_xp_book_small' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_xp_book_large' THEN quantity END), 0)::int
    INTO v_generic_shards, v_small_books, v_large_books
    FROM public.player_bag_items
    WHERE user_id = p_user_id
      AND item_key IN ('hero_shard_generic', 'hero_xp_book_small', 'hero_xp_book_large');
  END IF;

  IF to_regclass('public.world_marches') IS NOT NULL THEN
    SELECT COALESCE(jsonb_agg(DISTINCT hk), '[]'::jsonb)
    INTO v_busy
    FROM public.world_marches m,
         LATERAL jsonb_array_elements_text(COALESCE(m.hero_keys, '[]'::jsonb)) hk
    WHERE m.owner_user_id = p_user_id
      AND m.status IN ('marching', 'gathering', 'returning');
  END IF;

  SELECT COALESCE(jsonb_agg(to_jsonb(c) ORDER BY c.sort_order ASC), '[]'::jsonb)
  INTO v_catalog
  FROM public.hero_configs c;

  SELECT COALESCE(jsonb_agg(
    to_jsonb(h) || jsonb_build_object(
      'xp_to_next', public.compute_hero_xp_to_next(h.level),
      'next_star_shards', public.compute_hero_star_cost(h.stars),
      'sort_order', c.sort_order
    ) ORDER BY c.sort_order ASC
  ), '[]'::jsonb)
  INTO v_heroes
  FROM public.player_heroes h
  JOIN public.hero_configs c ON c.hero_key = h.hero_key
  WHERE h.user_id = p_user_id;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'max_march_heroes', v_max_march_heroes,
    'generic_shards', v_generic_shards,
    'xp_books_small', v_small_books,
    'xp_books_large', v_large_books,
    'busy_hero_keys', v_busy,
    'catalog', v_catalog,
    'heroes', v_heroes
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_heroes_combat_bonuses(
  p_user_id uuid,
  p_hero_keys jsonb DEFAULT NULL,
  p_for_garrison boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row record;
  v_lvl_bonus int;
  v_s1 int;
  v_s2 int;
  v_s3 int;
  v_stats jsonb := jsonb_build_object(
    'all_attack_bps', 0,
    'all_defense_bps', 0,
    'all_vitality_bps', 0,
    'all_speed_bps', 0,
    'all_evasion_bps', 0,
    'guards_attack_bps', 0,
    'guards_defense_bps', 0,
    'guards_vitality_bps', 0,
    'guards_speed_bps', 0,
    'guards_evasion_bps', 0,
    'hackers_attack_bps', 0,
    'hackers_defense_bps', 0,
    'hackers_vitality_bps', 0,
    'hackers_speed_bps', 0,
    'hackers_evasion_bps', 0,
    'media_attack_bps', 0,
    'media_defense_bps', 0,
    'media_vitality_bps', 0,
    'media_speed_bps', 0,
    'media_evasion_bps', 0,
    'cargo_attack_bps', 0,
    'cargo_defense_bps', 0,
    'cargo_vitality_bps', 0,
    'cargo_speed_bps', 0,
    'cargo_evasion_bps', 0,
    'garrison_defense_bps', 0,
    'siege_attack_bps', 0,
    'march_speed_bps', 0,
    'gather_speed_bps', 0,
    'cargo_load_bps', 0,
    'debuff_enemy_all_attack_bps', 0,
    'debuff_enemy_all_defense_bps', 0
  );
  v_key text;
  v_cur int;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN v_stats;
  END IF;

  FOR v_row IN
    SELECT h.hero_key, h.level, h.stars, c.*
    FROM public.player_heroes h
    JOIN public.hero_configs c ON c.hero_key = h.hero_key
    WHERE h.user_id = p_user_id
      AND h.is_unlocked = true
      AND (
        (p_for_garrison = true AND h.garrison_slot IS NOT NULL)
        OR (
          p_for_garrison = false
          AND p_hero_keys IS NOT NULL
          AND jsonb_typeof(p_hero_keys) = 'array'
          AND h.hero_key = ANY (
            ARRAY(SELECT jsonb_array_elements_text(p_hero_keys))
          )
        )
      )
  LOOP
    v_lvl_bonus := GREATEST(0, v_row.level - 1) * 25;
    v_s1 := v_row.skill1_base_bps + GREATEST(0, v_row.stars - 1) * v_row.skill1_step_bps + v_lvl_bonus;
    v_key := v_row.skill1_stat;
    IF v_stats ? v_key THEN
      v_cur := COALESCE((v_stats->>v_key)::int, 0);
      v_stats := jsonb_set(v_stats, ARRAY[v_key], to_jsonb(v_cur + v_s1), true);
    END IF;

    IF v_row.stars >= 2 THEN
      v_s2 := v_row.skill2_base_bps + GREATEST(0, v_row.stars - 2) * v_row.skill2_step_bps;
      v_key := v_row.skill2_stat;
      IF v_stats ? v_key THEN
        v_cur := COALESCE((v_stats->>v_key)::int, 0);
        v_stats := jsonb_set(v_stats, ARRAY[v_key], to_jsonb(v_cur + v_s2), true);
      END IF;
    END IF;

    IF v_row.stars >= 4 THEN
      v_s3 := v_row.skill3_base_bps + GREATEST(0, v_row.stars - 4) * v_row.skill3_step_bps;
      v_key := v_row.skill3_stat;
      IF v_stats ? v_key THEN
        v_cur := COALESCE((v_stats->>v_key)::int, 0);
        v_stats := jsonb_set(v_stats, ARRAY[v_key], to_jsonb(v_cur + v_s3), true);
      END IF;
    END IF;
  END LOOP;

  RETURN v_stats;
END;
$$;

-- 4. Hero RPCs (Load, Recruit/Star-Up, Grant XP, Assign Garrison)
CREATE OR REPLACE FUNCTION public.get_player_heroes()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.ensure_player_heroes_locked(v_user_id);
  RETURN public._build_heroes_payload_locked(v_user_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.recruit_or_star_up_hero(
  p_hero_key text,
  p_idempotency_key uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_key text := lower(trim(COALESCE(p_hero_key, '')));
  v_existing jsonb;
  v_cfg public.hero_configs%ROWTYPE;
  v_hero public.player_heroes%ROWTYPE;
  v_bag_generic int := 0;
  v_cost int := 0;
  v_use_specific int := 0;
  v_use_generic int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.hero_configs WHERE hero_key = v_clean_key;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_HERO_KEY:Unknown hero %', v_clean_key;
  END IF;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_hero
  FROM public.player_heroes
  WHERE user_id = v_user_id AND hero_key = v_clean_key
  FOR UPDATE;

  IF v_hero.is_unlocked AND v_hero.stars >= 5 THEN
    RAISE EXCEPTION 'MAX_STARS_REACHED:Hero has reached maximum 5 stars';
  END IF;

  v_cost := CASE
    WHEN NOT v_hero.is_unlocked THEN v_cfg.recruit_shards
    ELSE public.compute_hero_star_cost(v_hero.stars)
  END;

  IF to_regclass('public.player_bag_items') IS NOT NULL THEN
    SELECT COALESCE(b.quantity, 0)::int INTO v_bag_generic
    FROM public.player_bag_items b
    WHERE b.user_id = v_user_id AND b.item_key = 'hero_shard_generic'
    FOR UPDATE;
  END IF;
  v_bag_generic := COALESCE(v_bag_generic, 0);

  IF (v_hero.shards + v_bag_generic) < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_SHARDS:Requires % shards (have %)', v_cost, (v_hero.shards + v_bag_generic);
  END IF;

  v_use_specific := LEAST(v_hero.shards, v_cost);
  v_use_generic := v_cost - v_use_specific;

  IF v_use_generic > 0 THEN
    UPDATE public.player_bag_items
    SET quantity = quantity - v_use_generic,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = 'hero_shard_generic';
  END IF;

  IF NOT v_hero.is_unlocked THEN
    UPDATE public.player_heroes
    SET is_unlocked = true,
        shards = shards - v_use_specific,
        stars = 1,
        level = GREATEST(1, level),
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_clean_key;
  ELSE
    UPDATE public.player_heroes
    SET stars = LEAST(5, stars + 1),
        shards = shards - v_use_specific,
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_clean_key;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'hero_key', v_clean_key
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'recruit_or_star_up_hero', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.grant_hero_xp(
  p_hero_key text,
  p_book_item_key text,
  p_quantity int DEFAULT 1,
  p_idempotency_key uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_hero text := lower(trim(COALESCE(p_hero_key, '')));
  v_clean_book text := lower(trim(COALESCE(p_book_item_key, '')));
  v_qty int := GREATEST(1, LEAST(99, COALESCE(p_quantity, 1)));
  v_existing jsonb;
  v_hero public.player_heroes%ROWTYPE;
  v_bag_qty int := 0;
  v_xp_per_book bigint := 500;
  v_awarded record;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  IF v_clean_book NOT IN ('hero_xp_book_small', 'hero_xp_book_large') THEN
    RAISE EXCEPTION 'INVALID_XP_BOOK:Unsupported book item %', v_clean_book;
  END IF;
  v_xp_per_book := CASE WHEN v_clean_book = 'hero_xp_book_large' THEN 2500::bigint ELSE 500::bigint END;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_hero
  FROM public.player_heroes
  WHERE user_id = v_user_id AND hero_key = v_clean_hero
  FOR UPDATE;

  IF NOT FOUND OR NOT v_hero.is_unlocked THEN
    RAISE EXCEPTION 'HERO_LOCKED:Recruit hero before granting XP';
  END IF;
  IF v_hero.level >= 60 THEN
    RAISE EXCEPTION 'MAX_LEVEL_REACHED:Hero is already at max level 60';
  END IF;

  SELECT COALESCE(b.quantity, 0)::int INTO v_bag_qty
  FROM public.player_bag_items b
  WHERE b.user_id = v_user_id AND b.item_key = v_clean_book
  FOR UPDATE;

  IF COALESCE(v_bag_qty, 0) < v_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_XP_BOOKS:Need % of % (have %)', v_qty, v_clean_book, COALESCE(v_bag_qty, 0);
  END IF;

  UPDATE public.player_bag_items
  SET quantity = quantity - v_qty,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_clean_book;

  SELECT * INTO v_awarded
  FROM public.award_hero_xp_locked(v_user_id, v_clean_hero, v_xp_per_book * v_qty::bigint);

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'hero_key', v_clean_hero,
    'new_level', v_awarded.new_level,
    'new_xp', v_awarded.new_xp
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'grant_hero_xp', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.assign_garrison_heroes(
  p_hero_keys text[]
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean text[] := ARRAY[]::text[];
  v_key text;
  v_unlocked boolean;
  v_idx int := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  IF p_hero_keys IS NOT NULL THEN
    FOREACH v_key IN ARRAY p_hero_keys LOOP
      v_key := lower(trim(COALESCE(v_key, '')));
      IF v_key = '' OR v_key = ANY (v_clean) THEN
        CONTINUE;
      END IF;
      v_clean := array_append(v_clean, v_key);
    END LOOP;
  END IF;

  IF COALESCE(array_length(v_clean, 1), 0) > 2 THEN
    RAISE EXCEPTION 'MAX_GARRISON_HEROES:Maximum 2 city garrison heroes allowed';
  END IF;

  FOREACH v_key IN ARRAY v_clean LOOP
    SELECT h.is_unlocked INTO v_unlocked
    FROM public.player_heroes h
    WHERE h.user_id = v_user_id AND h.hero_key = v_key
    FOR UPDATE;
    IF NOT FOUND OR NOT COALESCE(v_unlocked, false) THEN
      RAISE EXCEPTION 'HERO_LOCKED:Cannot assign locked hero % to garrison', v_key;
    END IF;
  END LOOP;

  UPDATE public.player_heroes
  SET garrison_slot = NULL,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_idx := 0;
  FOREACH v_key IN ARRAY v_clean LOOP
    v_idx := v_idx + 1;
    UPDATE public.player_heroes
    SET garrison_slot = v_idx,
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_key;
  END LOOP;

  RETURN public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'garrison_hero_keys', v_clean
  );
END;
$$;

-- 5. Expand bag_item_catalog with All 24 Crystals (Lv.1-6) & Active Crystal Pouch
INSERT INTO public.bag_item_catalog (
  item_key, category, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, rarity, sort_order, is_usable
) VALUES
  ('hero_xp_book_small', 'hero', 'كتاب خبرة قتالية (500)', 'Hero XP Manual (500)', 'يمنح 500 خبرة مباشرة لأي بطل مفتوح في قاعة الأبطال.', 'Grants 500 Hero XP directly inside Heroes Hall.', 'hero_xp_book', 500, 'common', 50, false),
  ('hero_xp_book_large', 'hero', 'مخطوطة القيادة (2,500)', 'Commander Tome (2.5K)', 'يمنح 2,500 خبرة مباشرة لتسريع ترقية الأبطال.', 'Grants 2,500 Hero XP inside Heroes Hall.', 'hero_xp_book', 2500, 'epic', 51, false),
  ('hero_shard_generic', 'hero', 'شظايا بطل عامة', 'Hero Shard', 'تُستخدم لفتح الأبطال الثمانية وترقية نجومهم (1 إلى 5 نجوم).', 'Used in Heroes Hall to recruit heroes and upgrade stars (1-5).', 'hero_shard', 1, 'rare', 52, false),
  ('crystal_pouch_lv1', 'crystal', 'حافظة كريستالات Lv.1', 'Crystal Pouch Lv.1', 'تُفتح للحصول على طقم كامل من 4 كريستالات Lv.1 (أحمر، أزرق، أخضر، بنفسجي).', 'Open to receive 4 Lv.1 crystals (Red, Blue, Green, Purple).', 'open_crystal_pouch', 1, 'rare', 60, true),

  ('crystal_red_lv1', 'crystal', 'كريستال أحمر Lv.1 (هجوم)', 'Red Crystal Lv.1 (Attack)', 'يركّب في منافذ العتاد لزيادة الهجوم +1.5%.', 'Gear socket crystal granting +1.5% Attack.', 'crystal_socket', 1, 'common', 61, false),
  ('crystal_red_lv2', 'crystal', 'كريستال أحمر Lv.2 (هجوم)', 'Red Crystal Lv.2 (Attack)', 'يركّب في منافذ العتاد لزيادة الهجوم +3%.', 'Gear socket crystal granting +3% Attack.', 'crystal_socket', 2, 'rare', 62, false),
  ('crystal_red_lv3', 'crystal', 'كريستال أحمر Lv.3 (هجوم)', 'Red Crystal Lv.3 (Attack)', 'يركّب في منافذ العتاد لزيادة الهجوم +5%.', 'Gear socket crystal granting +5% Attack.', 'crystal_socket', 3, 'rare', 63, false),
  ('crystal_red_lv4', 'crystal', 'كريستال أحمر Lv.4 (هجوم)', 'Red Crystal Lv.4 (Attack)', 'يركّب في منافذ العتاد لزيادة الهجوم +8%.', 'Gear socket crystal granting +8% Attack.', 'crystal_socket', 4, 'epic', 64, false),
  ('crystal_red_lv5', 'crystal', 'كريستال أحمر Lv.5 (هجوم)', 'Red Crystal Lv.5 (Attack)', 'يركّب في منافذ العتاد لزيادة الهجوم +12%.', 'Gear socket crystal granting +12% Attack.', 'crystal_socket', 5, 'epic', 65, false),
  ('crystal_red_lv6', 'crystal', 'كريستال أحمر Lv.6 (هجوم)', 'Red Crystal Lv.6 (Attack)', 'كريستال أسطوري يزيد الهجوم +18%.', 'Legendary gear crystal granting +18% Attack.', 'crystal_socket', 6, 'legendary', 66, false),

  ('crystal_blue_lv1', 'crystal', 'كريستال أزرق Lv.1 (دفاع)', 'Blue Crystal Lv.1 (Defense)', 'يركّب في منافذ العتاد لزيادة الدفاع +1.5%.', 'Gear socket crystal granting +1.5% Defense.', 'crystal_socket', 1, 'common', 71, false),
  ('crystal_blue_lv2', 'crystal', 'كريستال أزرق Lv.2 (دفاع)', 'Blue Crystal Lv.2 (Defense)', 'يركّب في منافذ العتاد لزيادة الدفاع +3%.', 'Gear socket crystal granting +3% Defense.', 'crystal_socket', 2, 'rare', 72, false),
  ('crystal_blue_lv3', 'crystal', 'كريستال أزرق Lv.3 (دفاع)', 'Blue Crystal Lv.3 (Defense)', 'يركّب في منافذ العتاد لزيادة الدفاع +5%.', 'Gear socket crystal granting +5% Defense.', 'crystal_socket', 3, 'rare', 73, false),
  ('crystal_blue_lv4', 'crystal', 'كريستال أزرق Lv.4 (دفاع)', 'Blue Crystal Lv.4 (Defense)', 'يركّب في منافذ العتاد لزيادة الدفاع +8%.', 'Gear socket crystal granting +8% Defense.', 'crystal_socket', 4, 'epic', 74, false),
  ('crystal_blue_lv5', 'crystal', 'كريستال أزرق Lv.5 (دفاع)', 'Blue Crystal Lv.5 (Defense)', 'يركّب في منافذ العتاد لزيادة الدفاع +12%.', 'Gear socket crystal granting +12% Defense.', 'crystal_socket', 5, 'epic', 75, false),
  ('crystal_blue_lv6', 'crystal', 'كريستال أزرق Lv.6 (دفاع)', 'Blue Crystal Lv.6 (Defense)', 'كريستال أسطوري يزيد الدفاع +18%.', 'Legendary gear crystal granting +18% Defense.', 'crystal_socket', 6, 'legendary', 76, false),

  ('crystal_green_lv1', 'crystal', 'كريستال أخضر Lv.1 (حيوية)', 'Green Crystal Lv.1 (Vitality)', 'يركّب في منافذ العتاد لزيادة الحيوية +1.5%.', 'Gear socket crystal granting +1.5% Vitality.', 'crystal_socket', 1, 'common', 81, false),
  ('crystal_green_lv2', 'crystal', 'كريستال أخضر Lv.2 (حيوية)', 'Green Crystal Lv.2 (Vitality)', 'يركّب في منافذ العتاد لزيادة الحيوية +3%.', 'Gear socket crystal granting +3% Vitality.', 'crystal_socket', 2, 'rare', 82, false),
  ('crystal_green_lv3', 'crystal', 'كريستال أخضر Lv.3 (حيوية)', 'Green Crystal Lv.3 (Vitality)', 'يركّب في منافذ العتاد لزيادة الحيوية +5%.', 'Gear socket crystal granting +5% Vitality.', 'crystal_socket', 3, 'rare', 83, false),
  ('crystal_green_lv4', 'crystal', 'كريستال أخضر Lv.4 (حيوية)', 'Green Crystal Lv.4 (Vitality)', 'يركّب في منافذ العتاد لزيادة الحيوية +8%.', 'Gear socket crystal granting +8% Vitality.', 'crystal_socket', 4, 'epic', 84, false),
  ('crystal_green_lv5', 'crystal', 'كريستال أخضر Lv.5 (حيوية)', 'Green Crystal Lv.5 (Vitality)', 'يركّب في منافذ العتاد لزيادة الحيوية +12%.', 'Gear socket crystal granting +12% Vitality.', 'crystal_socket', 5, 'epic', 85, false),
  ('crystal_green_lv6', 'crystal', 'كريستال أخضر Lv.6 (حيوية)', 'Green Crystal Lv.6 (Vitality)', 'كريستال أسطوري يزيد الحيوية +18%.', 'Legendary gear crystal granting +18% Vitality.', 'crystal_socket', 6, 'legendary', 86, false),

  ('crystal_purple_lv1', 'crystal', 'كريستال بنفسجي Lv.1 (سرعة وتفادي)', 'Purple Crystal Lv.1 (Spd/Eva)', 'يركّب لزيادة السرعة والتفادي +1% لكلٍ منهما.', 'Grants +1% Speed & +1% Evasion.', 'crystal_socket', 1, 'common', 91, false),
  ('crystal_purple_lv2', 'crystal', 'كريستال بنفسجي Lv.2 (سرعة وتفادي)', 'Purple Crystal Lv.2 (Spd/Eva)', 'يركّب لزيادة السرعة والتفادي +2% لكلٍ منهما.', 'Grants +2% Speed & +2% Evasion.', 'crystal_socket', 2, 'rare', 92, false),
  ('crystal_purple_lv3', 'crystal', 'كريستال بنفسجي Lv.3 (سرعة وتفادي)', 'Purple Crystal Lv.3 (Spd/Eva)', 'يركّب لزيادة السرعة والتفادي +3.5% لكلٍ منهما.', 'Grants +3.5% Speed & +3.5% Evasion.', 'crystal_socket', 3, 'rare', 93, false),
  ('crystal_purple_lv4', 'crystal', 'كريستال بنفسجي Lv.4 (سرعة وتفادي)', 'Purple Crystal Lv.4 (Spd/Eva)', 'يركّب لزيادة السرعة والتفادي +5.5% لكلٍ منهما.', 'Grants +5.5% Speed & +5.5% Evasion.', 'crystal_socket', 4, 'epic', 94, false),
  ('crystal_purple_lv5', 'crystal', 'كريستال بنفسجي Lv.5 (سرعة وتفادي)', 'Purple Crystal Lv.5 (Spd/Eva)', 'يركّب لزيادة السرعة والتفادي +8% لكلٍ منهما.', 'Grants +8% Speed & +8% Evasion.', 'crystal_socket', 5, 'epic', 95, false),
  ('crystal_purple_lv6', 'crystal', 'كريستال بنفسجي Lv.6 (سرعة وتفادي)', 'Purple Crystal Lv.6 (Spd/Eva)', 'كريستال أسطوري يزيد السرعة والتفادي +12% لكلٍ منهما.', 'Legendary crystal granting +12% Speed & +12% Evasion.', 'crystal_socket', 6, 'legendary', 96, false)
ON CONFLICT (item_key) DO UPDATE SET
  category = EXCLUDED.category,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  description_ar = EXCLUDED.description_ar,
  description_en = EXCLUDED.description_en,
  effect_type = EXCLUDED.effect_type,
  effect_value = EXCLUDED.effect_value,
  rarity = EXCLUDED.rarity,
  sort_order = EXCLUDED.sort_order,
  is_usable = EXCLUDED.is_usable;

-- Update use_bag_item to support opening crystal_pouch_lv1
CREATE OR REPLACE FUNCTION public.use_bag_item(
  p_item_key text,
  p_quantity int DEFAULT 1,
  p_target_type text DEFAULT NULL,
  p_target_id uuid DEFAULT NULL,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_key text := lower(trim(COALESCE(p_item_key, '')));
  v_clean_target text := lower(trim(COALESCE(p_target_type, '')));
  v_qty int := GREATEST(1, LEAST(999, COALESCE(p_quantity, 1)));
  v_idem_uuid uuid;
  v_existing jsonb;
  v_cat public.bag_item_catalog%ROWTYPE;
  v_bag public.player_bag_items%ROWTYPE;
  v_profile_json jsonb;
  v_total_val bigint := 0;
  v_new_vip_points bigint := 0;
  v_new_vip_level int := 1;
  v_shield_ends timestamptz;
  v_owner_col text;
  v_bldg_json jsonb;
  v_bldg_id uuid;
  v_new_ends timestamptz;
  v_sci_row public.player_science_research%ROWTYPE;
  v_effect_summary jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  PERFORM public._grant_welcome_bag_locked(v_user_id);

  SELECT * INTO v_cat FROM public.bag_item_catalog WHERE item_key = v_clean_key;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_BAG_ITEM:Unknown bag item %', v_clean_key;
  END IF;
  IF NOT v_cat.is_usable THEN
    RAISE EXCEPTION 'ITEM_USE_IN_SCREEN:Use this item inside Heroes Hall or Commander Gear';
  END IF;

  SELECT * INTO v_bag
  FROM public.player_bag_items
  WHERE user_id = v_user_id AND item_key = v_clean_key
  FOR UPDATE;

  IF NOT FOUND OR v_bag.quantity < v_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_BAG_ITEM:Not enough % in your bag', v_clean_key;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  v_total_val := v_cat.effect_value * v_qty::bigint;

  IF v_cat.effect_type = 'grant_cash' THEN
    UPDATE public.player_profiles SET cash = cash + v_total_val WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('cash_added', v_total_val);
  ELSIF v_cat.effect_type = 'grant_food' THEN
    UPDATE public.player_profiles SET food = food + v_total_val WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('food_added', v_total_val);
  ELSIF v_cat.effect_type = 'grant_iron' THEN
    UPDATE public.player_profiles SET iron = iron + v_total_val WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('iron_added', v_total_val);
  ELSIF v_cat.effect_type = 'grant_oil' THEN
    UPDATE public.player_profiles SET oil = oil + v_total_val WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('oil_added', v_total_val);
  ELSIF v_cat.effect_type = 'vip_points' THEN
    v_new_vip_points := COALESCE(NULLIF(v_profile_json->>'vip_points', '')::bigint, 0) + v_total_val;
    v_new_vip_level := public.compute_vip_level_for_points(v_new_vip_points);
    UPDATE public.player_profiles
    SET vip_points = v_new_vip_points,
        vip_level = GREATEST(COALESCE(vip_level, 1), v_new_vip_level),
        updated_at = v_now
    WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('vip_points_added', v_total_val, 'vip_level', v_new_vip_level);
  ELSIF v_cat.effect_type = 'open_crystal_pouch' THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES
      (v_user_id, 'crystal_red_lv1', v_qty, v_now),
      (v_user_id, 'crystal_blue_lv1', v_qty, v_now),
      (v_user_id, 'crystal_green_lv1', v_qty, v_now),
      (v_user_id, 'crystal_purple_lv1', v_qty, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET
      quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
      updated_at = v_now;
    v_effect_summary := jsonb_build_object('crystals_per_color', v_qty, 'level', 1);
  ELSIF v_cat.effect_type = 'peace_shield_hours' THEN
    v_shield_ends := GREATEST(
      COALESCE(NULLIF(v_profile_json->>'shield_ends_at', '')::timestamptz, v_now),
      v_now
    ) + make_interval(hours => v_total_val::int);

    UPDATE public.player_profiles
    SET shield_ends_at = v_shield_ends,
        updated_at = v_now
    WHERE id = v_user_id OR user_id = v_user_id;

    IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
      UPDATE public.world_map_tiles
      SET shield_ends_at = v_shield_ends,
          updated_at = v_now
      WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
    END IF;
    v_effect_summary := jsonb_build_object('shield_ends_at', v_shield_ends);
  ELSIF v_cat.effect_type = 'speedup_seconds' THEN
    IF v_clean_target = 'science' THEN
      IF to_regclass('public.player_science_research') IS NULL THEN
        RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research found';
      END IF;
      SELECT * INTO v_sci_row
      FROM public.player_science_research
      WHERE user_id = v_user_id AND upgrading_ends_at IS NOT NULL
      ORDER BY upgrading_ends_at ASC
      LIMIT 1 FOR UPDATE;

      IF NOT FOUND OR v_sci_row.upgrading_ends_at IS NULL THEN
        RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to speed up';
      END IF;

      v_new_ends := v_sci_row.upgrading_ends_at - make_interval(secs => v_total_val::int);
      UPDATE public.player_science_research
      SET upgrading_ends_at = v_new_ends,
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci_row.tech_key;

      IF v_new_ends <= v_now AND to_regprocedure('public._science_finalize_due_locked(uuid,timestamptz)') IS NOT NULL THEN
        PERFORM public._science_finalize_due_locked(v_user_id, v_now);
      END IF;
      v_effect_summary := jsonb_build_object('target', 'science', 'tech_key', v_sci_row.tech_key, 'seconds_reduced', v_total_val, 'completed', v_new_ends <= v_now);
    ELSE
      v_owner_col := public.resolve_player_buildings_owner_col();
      IF p_target_id IS NOT NULL THEN
        EXECUTE format(
          'SELECT to_jsonb(b) FROM public.player_buildings b
           WHERE b.id = $1 AND b.%I = $2 AND b.upgrade_ends_at IS NOT NULL
           FOR UPDATE',
          v_owner_col
        ) INTO v_bldg_json USING p_target_id, v_user_id;
      ELSE
        EXECUTE format(
          'SELECT to_jsonb(b) FROM public.player_buildings b
           WHERE b.%I = $1 AND b.upgrade_ends_at IS NOT NULL
           ORDER BY b.upgrade_ends_at ASC
           LIMIT 1 FOR UPDATE',
          v_owner_col
        ) INTO v_bldg_json USING v_user_id;
      END IF;

      IF v_bldg_json IS NULL THEN
        RAISE EXCEPTION 'NO_ACTIVE_UPGRADE:No active building upgrade to speed up';
      END IF;

      v_bldg_id := (v_bldg_json->>'id')::uuid;
      v_new_ends := (v_bldg_json->>'upgrade_ends_at')::timestamptz - make_interval(secs => v_total_val::int);

      EXECUTE format(
        'UPDATE public.player_buildings SET upgrade_ends_at = $1, updated_at = $2 WHERE id = $3 AND %I = $4',
        v_owner_col
      ) USING v_new_ends, v_now, v_bldg_id, v_user_id;

      IF v_new_ends <= v_now THEN
        PERFORM public.complete_building_upgrades();
      END IF;
      v_effect_summary := jsonb_build_object('target', 'building', 'building_id', v_bldg_id, 'seconds_reduced', v_total_val, 'completed', v_new_ends <= v_now);
    END IF;
  ELSE
    RAISE EXCEPTION 'UNSUPPORTED_BAG_EFFECT:Unsupported item effect %', v_cat.effect_type;
  END IF;

  UPDATE public.player_bag_items
  SET quantity = quantity - v_qty,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_clean_key;

  v_result := public._build_player_bag_payload(v_user_id, v_now) || jsonb_build_object(
    'success', true,
    'used_item_key', v_clean_key,
    'used_quantity', v_qty,
    'effect', COALESCE(v_effect_summary, '{}'::jsonb)
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'use_bag_item', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 6. Upgrade player_gear to Dual Loadouts (8 Dev + 8 War) & 4 Crystal Sockets
DO $$
DECLARE
  v_con record;
BEGIN
  FOR v_con IN
    SELECT c.conname
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'player_gear'
      AND c.contype = 'c'
      AND (
        pg_get_constraintdef(c.oid) ILIKE '%slot%'
        OR pg_get_constraintdef(c.oid) ILIKE '%loadout_type%'
      )
  LOOP
    EXECUTE format('ALTER TABLE public.player_gear DROP CONSTRAINT IF EXISTS %I', v_con.conname);
  END LOOP;
END
$$;

ALTER TABLE IF EXISTS public.player_gear
  ADD COLUMN IF NOT EXISTS loadout_type text NOT NULL DEFAULT 'dev',
  ADD COLUMN IF NOT EXISTS research_speed_bps int NOT NULL DEFAULT 0 CHECK (research_speed_bps >= 0),
  ADD COLUMN IF NOT EXISTS gather_speed_bps int NOT NULL DEFAULT 0 CHECK (gather_speed_bps >= 0),
  ADD COLUMN IF NOT EXISTS attack_bonus_bps int NOT NULL DEFAULT 0 CHECK (attack_bonus_bps >= 0),
  ADD COLUMN IF NOT EXISTS defense_bonus_bps int NOT NULL DEFAULT 0 CHECK (defense_bonus_bps >= 0),
  ADD COLUMN IF NOT EXISTS vitality_bonus_bps int NOT NULL DEFAULT 0 CHECK (vitality_bonus_bps >= 0),
  ADD COLUMN IF NOT EXISTS speed_bonus_bps int NOT NULL DEFAULT 0 CHECK (speed_bonus_bps >= 0),
  ADD COLUMN IF NOT EXISTS evasion_bonus_bps int NOT NULL DEFAULT 0 CHECK (evasion_bonus_bps >= 0),
  ADD COLUMN IF NOT EXISTS socket_red_level int NOT NULL DEFAULT 0 CHECK (socket_red_level BETWEEN 0 AND 6),
  ADD COLUMN IF NOT EXISTS socket_blue_level int NOT NULL DEFAULT 0 CHECK (socket_blue_level BETWEEN 0 AND 6),
  ADD COLUMN IF NOT EXISTS socket_green_level int NOT NULL DEFAULT 0 CHECK (socket_green_level BETWEEN 0 AND 6),
  ADD COLUMN IF NOT EXISTS socket_purple_level int NOT NULL DEFAULT 0 CHECK (socket_purple_level BETWEEN 0 AND 6);

UPDATE public.player_gear
SET loadout_type = CASE
  WHEN slot LIKE 'war_%' THEN 'war'
  ELSE 'dev'
END;

ALTER TABLE public.player_gear
  ADD CONSTRAINT player_gear_slot_check CHECK (
    slot IN (
      'watch', 'suit', 'phone', 'tablet', 'car', 'office', 'ring', 'jet',
      'war_helm', 'war_armor', 'war_weapon', 'war_insignia',
      'war_gloves', 'war_boots', 'war_comms', 'war_banner'
    )
  ),
  ADD CONSTRAINT player_gear_loadout_type_check CHECK (
    loadout_type IN ('dev', 'war')
  );

CREATE OR REPLACE FUNCTION public.compute_crystal_bonus_bps(
  p_color text,
  p_level int
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN COALESCE(p_level, 0) <= 0 THEN 0
    WHEN lower(trim(COALESCE(p_color, ''))) = 'purple' THEN
      CASE LEAST(6, GREATEST(1, p_level))
        WHEN 1 THEN 100
        WHEN 2 THEN 200
        WHEN 3 THEN 350
        WHEN 4 THEN 550
        WHEN 5 THEN 800
        ELSE 1200
      END
    ELSE
      CASE LEAST(6, GREATEST(1, p_level))
        WHEN 1 THEN 150
        WHEN 2 THEN 300
        WHEN 3 THEN 500
        WHEN 4 THEN 800
        WHEN 5 THEN 1200
        ELSE 1800
      END
  END;
$$;

DROP FUNCTION IF EXISTS public.compute_gear_stats(text, int);
CREATE OR REPLACE FUNCTION public.compute_gear_stats(p_slot text, p_level int)
RETURNS TABLE (
  loadout_type text,
  rarity text,
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  profit_bonus_bps int,
  research_speed_bps int,
  gather_speed_bps int,
  attack_bonus_bps int,
  defense_bonus_bps int,
  vitality_bonus_bps int,
  speed_bonus_bps int,
  evasion_bonus_bps int,
  power_bonus int,
  next_upgrade_cost int
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_lvl int := GREATEST(1, LEAST(30, p_level));
  v_base_cost int;
BEGIN
  rarity := public.compute_gear_rarity(v_lvl);
  build_speed_bonus_bps := 0;
  cost_reduction_bps := 0;
  profit_bonus_bps := 0;
  research_speed_bps := 0;
  gather_speed_bps := 0;
  attack_bonus_bps := 0;
  defense_bonus_bps := 0;
  vitality_bonus_bps := 0;
  speed_bonus_bps := 0;
  evasion_bonus_bps := 0;

  CASE p_slot
    WHEN 'watch' THEN
      loadout_type := 'dev';
      build_speed_bonus_bps := 150 + (v_lvl - 1) * 55;
      power_bonus := 40 * v_lvl;
      v_base_cost := 400;
    WHEN 'suit' THEN
      loadout_type := 'dev';
      cost_reduction_bps := 120 + (v_lvl - 1) * 45;
      power_bonus := 45 * v_lvl;
      v_base_cost := 500;
    WHEN 'phone' THEN
      loadout_type := 'dev';
      build_speed_bonus_bps := 60 + (v_lvl - 1) * 25;
      profit_bonus_bps := 100 + (v_lvl - 1) * 40;
      power_bonus := 40 * v_lvl;
      v_base_cost := 450;
    WHEN 'tablet' THEN
      loadout_type := 'dev';
      research_speed_bps := 140 + (v_lvl - 1) * 50;
      power_bonus := 45 * v_lvl;
      v_base_cost := 600;
    WHEN 'car' THEN
      loadout_type := 'dev';
      build_speed_bonus_bps := 80 + (v_lvl - 1) * 35;
      power_bonus := 65 * v_lvl;
      v_base_cost := 650;
    WHEN 'office' THEN
      loadout_type := 'dev';
      cost_reduction_bps := 90 + (v_lvl - 1) * 35;
      profit_bonus_bps := 140 + (v_lvl - 1) * 50;
      power_bonus := 55 * v_lvl;
      v_base_cost := 750;
    WHEN 'ring' THEN
      loadout_type := 'dev';
      profit_bonus_bps := 180 + (v_lvl - 1) * 65;
      power_bonus := 85 * v_lvl;
      v_base_cost := 900;
    WHEN 'jet' THEN
      loadout_type := 'dev';
      gather_speed_bps := 160 + (v_lvl - 1) * 55;
      power_bonus := 60 * v_lvl;
      v_base_cost := 800;

    WHEN 'war_helm' THEN
      loadout_type := 'war';
      defense_bonus_bps := 160 + (v_lvl - 1) * 50;
      vitality_bonus_bps := 100 + (v_lvl - 1) * 35;
      power_bonus := 60 * v_lvl;
      v_base_cost := 600;
    WHEN 'war_armor' THEN
      loadout_type := 'war';
      defense_bonus_bps := 190 + (v_lvl - 1) * 60;
      vitality_bonus_bps := 140 + (v_lvl - 1) * 45;
      power_bonus := 70 * v_lvl;
      v_base_cost := 720;
    WHEN 'war_weapon' THEN
      loadout_type := 'war';
      attack_bonus_bps := 220 + (v_lvl - 1) * 65;
      speed_bonus_bps := 80 + (v_lvl - 1) * 25;
      power_bonus := 85 * v_lvl;
      v_base_cost := 850;
    WHEN 'war_insignia' THEN
      loadout_type := 'war';
      attack_bonus_bps := 130 + (v_lvl - 1) * 45;
      defense_bonus_bps := 130 + (v_lvl - 1) * 45;
      power_bonus := 75 * v_lvl;
      v_base_cost := 780;
    WHEN 'war_gloves' THEN
      loadout_type := 'war';
      attack_bonus_bps := 150 + (v_lvl - 1) * 45;
      speed_bonus_bps := 110 + (v_lvl - 1) * 35;
      power_bonus := 55 * v_lvl;
      v_base_cost := 550;
    WHEN 'war_boots' THEN
      loadout_type := 'war';
      speed_bonus_bps := 160 + (v_lvl - 1) * 50;
      evasion_bonus_bps := 140 + (v_lvl - 1) * 45;
      power_bonus := 60 * v_lvl;
      v_base_cost := 620;
    WHEN 'war_comms' THEN
      loadout_type := 'war';
      evasion_bonus_bps := 150 + (v_lvl - 1) * 50;
      vitality_bonus_bps := 120 + (v_lvl - 1) * 40;
      power_bonus := 65 * v_lvl;
      v_base_cost := 680;
    WHEN 'war_banner' THEN
      loadout_type := 'war';
      attack_bonus_bps := 150 + (v_lvl - 1) * 45;
      defense_bonus_bps := 150 + (v_lvl - 1) * 45;
      vitality_bonus_bps := 150 + (v_lvl - 1) * 45;
      power_bonus := 90 * v_lvl;
      v_base_cost := 950;
    ELSE
      RAISE EXCEPTION 'Invalid gear slot: %', p_slot;
  END CASE;

  IF v_lvl >= 30 THEN
    next_upgrade_cost := 0;
  ELSE
    next_upgrade_cost := ROUND(v_base_cost * POWER(1.38::numeric, v_lvl - 1))::int;
  END IF;

  RETURN NEXT;
END;
$$;

-- Keep get_player_gear_bonuses return columns exact for existing economy callers; filter by active_gear_loadout
CREATE OR REPLACE FUNCTION public.get_player_gear_bonuses(p_user_id uuid)
RETURNS TABLE (
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  profit_bonus_bps int,
  total_gear_power int
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_active text := 'dev';
BEGIN
  SELECT COALESCE(p.active_gear_loadout, 'dev') INTO v_active
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;
  v_active := COALESCE(v_active, 'dev');

  RETURN QUERY
  SELECT
    COALESCE(SUM(CASE WHEN v_active = 'dev' THEN g.build_speed_bonus_bps ELSE 0 END), 0)::int AS build_speed_bonus_bps,
    LEAST(5000, COALESCE(SUM(CASE WHEN v_active = 'dev' THEN g.cost_reduction_bps ELSE 0 END), 0))::int AS cost_reduction_bps,
    COALESCE(SUM(CASE WHEN v_active = 'dev' THEN g.profit_bonus_bps ELSE 0 END), 0)::int AS profit_bonus_bps,
    COALESCE(SUM(
      g.power_bonus
      + (g.socket_red_level + g.socket_blue_level + g.socket_green_level + g.socket_purple_level) * 120
    ), 0)::int AS total_gear_power
  FROM public.player_gear g
  WHERE g.user_id = p_user_id
    AND g.loadout_type = v_active
    AND g.is_equipped = true;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_player_combat_gear_bonuses(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_active text := 'dev';
  v_rec record;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN jsonb_build_object(
      'active_loadout', 'dev',
      'research_speed_bps', 0,
      'gather_speed_bps', 0,
      'attack_bps', 0,
      'defense_bps', 0,
      'vitality_bps', 0,
      'speed_bps', 0,
      'evasion_bps', 0,
      'total_gear_power', 0
    );
  END IF;

  SELECT COALESCE(p.active_gear_loadout, 'dev') INTO v_active
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;
  v_active := COALESCE(v_active, 'dev');

  SELECT
    COALESCE(SUM(CASE WHEN v_active = 'dev' THEN g.research_speed_bps ELSE 0 END), 0)::int AS research_speed_bps,
    COALESCE(SUM(CASE WHEN v_active = 'dev' THEN g.gather_speed_bps ELSE 0 END), 0)::int AS gather_speed_bps,
    COALESCE(SUM(
      (CASE WHEN v_active = 'war' THEN g.attack_bonus_bps ELSE 0 END)
      + public.compute_crystal_bonus_bps('red', g.socket_red_level)
    ), 0)::int AS attack_bps,
    COALESCE(SUM(
      (CASE WHEN v_active = 'war' THEN g.defense_bonus_bps ELSE 0 END)
      + public.compute_crystal_bonus_bps('blue', g.socket_blue_level)
    ), 0)::int AS defense_bps,
    COALESCE(SUM(
      (CASE WHEN v_active = 'war' THEN g.vitality_bonus_bps ELSE 0 END)
      + public.compute_crystal_bonus_bps('green', g.socket_green_level)
    ), 0)::int AS vitality_bps,
    COALESCE(SUM(
      (CASE WHEN v_active = 'war' THEN g.speed_bonus_bps ELSE 0 END)
      + public.compute_crystal_bonus_bps('purple', g.socket_purple_level)
    ), 0)::int AS speed_bps,
    COALESCE(SUM(
      (CASE WHEN v_active = 'war' THEN g.evasion_bonus_bps ELSE 0 END)
      + public.compute_crystal_bonus_bps('purple', g.socket_purple_level)
    ), 0)::int AS evasion_bps,
    COALESCE(SUM(
      g.power_bonus
      + (g.socket_red_level + g.socket_blue_level + g.socket_green_level + g.socket_purple_level) * 120
    ), 0)::int AS total_gear_power
  INTO v_rec
  FROM public.player_gear g
  WHERE g.user_id = p_user_id
    AND g.loadout_type = v_active
    AND g.is_equipped = true;

  RETURN jsonb_build_object(
    'active_loadout', v_active,
    'research_speed_bps', COALESCE(v_rec.research_speed_bps, 0),
    'gather_speed_bps', COALESCE(v_rec.gather_speed_bps, 0),
    'attack_bps', COALESCE(v_rec.attack_bps, 0),
    'defense_bps', COALESCE(v_rec.defense_bps, 0),
    'vitality_bps', COALESCE(v_rec.vitality_bps, 0),
    'speed_bps', COALESCE(v_rec.speed_bps, 0),
    'evasion_bps', COALESCE(v_rec.evasion_bps, 0),
    'total_gear_power', COALESCE(v_rec.total_gear_power, 0)
  );
END;
$$;

-- Extend recalculate_player_power_score to preserve all prior domains + add Heroes Power
CREATE OR REPLACE FUNCTION public.recalculate_player_power_score(p_user_id uuid)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_gear_power int := 0;
  v_building_power int := 0;
  v_troop_power int := 0;
  v_farm_power int := 0;
  v_trade_power int := 0;
  v_airport_power int := 0;
  v_space_power int := 0;
  v_research_power int := 0;
  v_science_tree_power int := 0;
  v_heroes_power int := 0;
  v_total_power int := 0;
BEGIN
  IF to_regprocedure('public.get_player_gear_bonuses(uuid)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(total_gear_power, 0)::int INTO v_gear_power
      FROM public.get_player_gear_bonuses(p_user_id);
    EXCEPTION WHEN OTHERS THEN
      v_gear_power := 0;
    END;
  END IF;

  SELECT COALESCE(SUM(b.level * 100), 0)::int
  INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = p_user_id;

  IF to_regclass('public.player_units') IS NOT NULL
     AND to_regprocedure('public.compute_unit_tier_stats(text,int)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(
        SUM((u.ready_count + u.sheltered_count + u.marching_count) * st.power),
        0
      )::int
      INTO v_troop_power
      FROM public.player_units u
      CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
      WHERE u.user_id = p_user_id;
    EXCEPTION WHEN OTHERS THEN
      v_troop_power := 0;
    END;
  END IF;

  IF to_regclass('public.player_farms') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN f.license_active THEN
        f.reputation
        + ((f.land_level - 1) * 250)
        + ((f.irrigation_level - 1) * 200)
        + ((f.fertilizer_level - 1) * 200)
        + ((f.silo_level - 1) * 200)
        + (f.workers_count * 150)
        + (f.cows_count * 100)
        + (f.hens_count * 60)
      ELSE 0 END,
      0
    )::int
    INTO v_farm_power
    FROM public.player_farms f
    WHERE f.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_trade_companies') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN c.license_active THEN
        c.trade_reputation + ((c.warehouse_capacity - 10) * 30)
      ELSE 0 END,
      0
    )::int
    INTO v_trade_power
    FROM public.player_trade_companies c
    WHERE c.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_trade_sectors') IS NOT NULL THEN
    v_trade_power := v_trade_power + COALESCE((
      SELECT SUM(((s.stage1_level - 1) + (s.stage2_level - 1) + (s.stage3_level - 1) + (s.logistics_level - 1)) * 40)::int
      FROM public.player_trade_sectors s
      WHERE s.user_id = p_user_id
    ), 0);
  END IF;

  IF to_regclass('public.player_airports') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN a.license_active THEN
        a.aviation_xp
        + ((a.runway_level - 1) * 350)
        + ((a.terminal_level - 1) * 300)
        + ((a.hangar_level - 1) * 300)
        + (a.duty_free_level * 250)
      ELSE 0 END,
      0
    )::int
    INTO v_airport_power
    FROM public.player_airports a
    WHERE a.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_aircraft') IS NOT NULL THEN
    v_airport_power := v_airport_power + COALESCE((
      SELECT (COUNT(*)::int * 200)
      FROM public.player_aircraft ac
      WHERE ac.user_id = p_user_id
    ), 0);
  END IF;

  IF to_regclass('public.player_space_stations') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN s.license_active THEN
        s.space_xp
        + ((s.launch_pads_level - 1) * 450)
        + ((s.mission_control_level - 1) * 350)
        + ((s.warehouse_level - 1) * 300)
        + ((s.refinery_level - 1) * 350)
      ELSE 0 END,
      0
    )::int
    INTO v_space_power
    FROM public.player_space_stations s
    WHERE s.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_spacecraft') IS NOT NULL THEN
    v_space_power := v_space_power + COALESCE((
      SELECT (COUNT(*)::int * 300)
      FROM public.player_spacecraft sc
      WHERE sc.user_id = p_user_id
    ), 0);
  END IF;

  IF to_regclass('public.player_research_progress') IS NOT NULL THEN
    SELECT COALESCE(SUM(r.level * 250), 0)::int
    INTO v_research_power
    FROM public.player_research_progress r
    WHERE r.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_science_research') IS NOT NULL
     AND to_regclass('public.science_tech_configs') IS NOT NULL THEN
    SELECT COALESCE(SUM(r.level * c.power_per_level), 0)::int
    INTO v_science_tree_power
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    SELECT COALESCE(SUM((h.level * 45) + (h.stars * 180)), 0)::int
    INTO v_heroes_power
    FROM public.player_heroes h
    WHERE h.user_id = p_user_id
      AND h.is_unlocked = true;
  END IF;

  v_total_power := GREATEST(
    0,
    COALESCE(v_gear_power, 0)
    + COALESCE(v_building_power, 0)
    + COALESCE(v_troop_power, 0)
    + COALESCE(v_farm_power, 0)
    + COALESCE(v_trade_power, 0)
    + COALESCE(v_airport_power, 0)
    + COALESCE(v_space_power, 0)
    + COALESCE(v_research_power, 0)
    + COALESCE(v_science_tree_power, 0)
    + COALESCE(v_heroes_power, 0)
  );

  UPDATE public.player_profiles
  SET power_score = v_total_power
  WHERE id = p_user_id OR user_id = p_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET owner_power = v_total_power,
        updated_at = timezone('utc', now())
    WHERE owner_user_id = p_user_id
      AND tile_type = 'player_hq';
  END IF;

  RETURN v_total_power;
END;
$$;

CREATE OR REPLACE FUNCTION public._ensure_all_16_gear_slots_locked(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slot text;
  v_stats record;
  v_starter_granted boolean := false;
  v_all_slots text[] := ARRAY[
    'watch', 'suit', 'phone', 'tablet', 'car', 'office', 'ring', 'jet',
    'war_helm', 'war_armor', 'war_weapon', 'war_insignia',
    'war_gloves', 'war_boots', 'war_comms', 'war_banner'
  ];
BEGIN
  IF p_user_id IS NULL THEN
    RETURN;
  END IF;

  FOREACH v_slot IN ARRAY v_all_slots LOOP
    SELECT * INTO v_stats FROM public.compute_gear_stats(v_slot, 1);
    INSERT INTO public.player_gear (
      user_id, slot, loadout_type, level, rarity,
      build_speed_bonus_bps, cost_reduction_bps, profit_bonus_bps,
      research_speed_bps, gather_speed_bps,
      attack_bonus_bps, defense_bonus_bps, vitality_bonus_bps,
      speed_bonus_bps, evasion_bonus_bps, power_bonus, is_equipped
    )
    VALUES (
      p_user_id, v_slot, v_stats.loadout_type, 1, v_stats.rarity,
      v_stats.build_speed_bonus_bps, v_stats.cost_reduction_bps, v_stats.profit_bonus_bps,
      v_stats.research_speed_bps, v_stats.gather_speed_bps,
      v_stats.attack_bonus_bps, v_stats.defense_bonus_bps, v_stats.vitality_bonus_bps,
      v_stats.speed_bonus_bps, v_stats.evasion_bonus_bps, v_stats.power_bonus, true
    )
    ON CONFLICT (user_id, slot) DO NOTHING;
  END LOOP;

  SELECT COALESCE(p.crystal_starter_granted, false)
  INTO v_starter_granted
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  IF NOT COALESCE(v_starter_granted, false) AND to_regclass('public.player_bag_items') IS NOT NULL THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES
      (p_user_id, 'crystal_red_lv1', 3, timezone('utc', now())),
      (p_user_id, 'crystal_blue_lv1', 3, timezone('utc', now())),
      (p_user_id, 'crystal_green_lv1', 3, timezone('utc', now())),
      (p_user_id, 'crystal_purple_lv1', 3, timezone('utc', now()))
    ON CONFLICT (user_id, item_key) DO UPDATE SET
      quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
      updated_at = timezone('utc', now());

    UPDATE public.player_profiles
    SET crystal_starter_granted = true
    WHERE id = p_user_id OR user_id = p_user_id;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.initialize_player_gear()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_power int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  PERFORM public._ensure_all_16_gear_slots_locked(v_user_id);
  PERFORM public.ensure_player_heroes_locked(v_user_id);
  v_power := public.recalculate_player_power_score(v_user_id);

  RETURN jsonb_build_object(
    'success', true,
    'power_score', v_power
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.upgrade_executive_gear(
  p_slot text,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_existing_response jsonb;
  v_profile public.player_profiles%ROWTYPE;
  v_gear public.player_gear%ROWTYPE;
  v_current_stats record;
  v_next_stats record;
  v_cost int;
  v_new_level int;
  v_new_power int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;

  SELECT m.response INTO v_existing_response
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_response; END IF;

  SELECT * INTO v_profile FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  PERFORM public._ensure_all_16_gear_slots_locked(v_user_id);

  SELECT * INTO v_gear
  FROM public.player_gear
  WHERE user_id = v_user_id AND slot = p_slot
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Gear slot not initialized: %', p_slot; END IF;
  IF v_gear.level >= 30 THEN RAISE EXCEPTION 'Gear slot already at max level 30'; END IF;

  SELECT * INTO v_current_stats FROM public.compute_gear_stats(p_slot, v_gear.level);
  v_cost := v_current_stats.next_upgrade_cost;
  IF COALESCE(v_profile.cash, 0) < v_cost THEN
    RAISE EXCEPTION 'Insufficient cash balance';
  END IF;

  v_new_level := v_gear.level + 1;
  SELECT * INTO v_next_stats FROM public.compute_gear_stats(p_slot, v_new_level);

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_gear
  SET level = v_new_level,
      loadout_type = v_next_stats.loadout_type,
      rarity = v_next_stats.rarity,
      build_speed_bonus_bps = v_next_stats.build_speed_bonus_bps,
      cost_reduction_bps = v_next_stats.cost_reduction_bps,
      profit_bonus_bps = v_next_stats.profit_bonus_bps,
      research_speed_bps = v_next_stats.research_speed_bps,
      gather_speed_bps = v_next_stats.gather_speed_bps,
      attack_bonus_bps = v_next_stats.attack_bonus_bps,
      defense_bonus_bps = v_next_stats.defense_bonus_bps,
      vitality_bonus_bps = v_next_stats.vitality_bonus_bps,
      speed_bonus_bps = v_next_stats.speed_bonus_bps,
      evasion_bonus_bps = v_next_stats.evasion_bonus_bps,
      power_bonus = v_next_stats.power_bonus,
      updated_at = timezone('utc', now())
  WHERE id = v_gear.id;

  v_new_power := public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'slot', p_slot,
    'new_level', v_new_level,
    'rarity', v_next_stats.rarity,
    'cash_spent', v_cost,
    'power_score', v_new_power
  );

  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'upgrade_executive_gear', v_result)
  ON CONFLICT (idempotency_key) DO NOTHING;

  RETURN v_result;
END;
$$;

-- 7. Dual Loadout Switcher & 4-Socket Crystal System RPCs
CREATE OR REPLACE FUNCTION public.switch_gear_loadout(
  p_loadout text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_clean text := lower(trim(COALESCE(p_loadout, '')));
  v_power int := 0;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_clean NOT IN ('dev', 'war') THEN
    RAISE EXCEPTION 'INVALID_LOADOUT:Loadout must be dev or war';
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  PERFORM public._ensure_all_16_gear_slots_locked(v_user_id);

  UPDATE public.player_profiles
  SET active_gear_loadout = v_clean
  WHERE id = v_user_id OR user_id = v_user_id;

  v_power := public.recalculate_player_power_score(v_user_id);

  RETURN jsonb_build_object(
    'success', true,
    'active_gear_loadout', v_clean,
    'power_score', v_power
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.socket_gear_crystal(
  p_slot text,
  p_color text,
  p_level int,
  p_idempotency_key uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_slot text := lower(trim(COALESCE(p_slot, '')));
  v_color text := lower(trim(COALESCE(p_color, '')));
  v_lvl int := GREATEST(1, LEAST(6, COALESCE(p_level, 1)));
  v_existing jsonb;
  v_gear public.player_gear%ROWTYPE;
  v_item_key text;
  v_bag_qty int := 0;
  v_prev_lvl int := 0;
  v_prev_key text;
  v_new_power int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_color NOT IN ('red', 'blue', 'green', 'purple') THEN
    RAISE EXCEPTION 'INVALID_CRYSTAL_COLOR:Unknown crystal color %', v_color;
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing; END IF;
  END IF;

  PERFORM public._ensure_all_16_gear_slots_locked(v_user_id);

  SELECT * INTO v_gear
  FROM public.player_gear
  WHERE user_id = v_user_id AND slot = v_slot
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'GEAR_SLOT_NOT_FOUND:Gear slot % not found', v_slot;
  END IF;

  v_item_key := 'crystal_' || v_color || '_lv' || v_lvl::text;
  SELECT COALESCE(b.quantity, 0)::int INTO v_bag_qty
  FROM public.player_bag_items b
  WHERE b.user_id = v_user_id AND b.item_key = v_item_key
  FOR UPDATE;

  IF COALESCE(v_bag_qty, 0) < 1 THEN
    RAISE EXCEPTION 'INSUFFICIENT_CRYSTAL:You do not own %', v_item_key;
  END IF;

  v_prev_lvl := CASE v_color
    WHEN 'red' THEN v_gear.socket_red_level
    WHEN 'blue' THEN v_gear.socket_blue_level
    WHEN 'green' THEN v_gear.socket_green_level
    ELSE v_gear.socket_purple_level
  END;

  UPDATE public.player_bag_items
  SET quantity = quantity - 1,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_item_key;

  IF v_prev_lvl BETWEEN 1 AND 6 THEN
    v_prev_key := 'crystal_' || v_color || '_lv' || v_prev_lvl::text;
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (v_user_id, v_prev_key, 1, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET
      quantity = public.player_bag_items.quantity + 1,
      updated_at = v_now;
  END IF;

  UPDATE public.player_gear
  SET socket_red_level = CASE WHEN v_color = 'red' THEN v_lvl ELSE socket_red_level END,
      socket_blue_level = CASE WHEN v_color = 'blue' THEN v_lvl ELSE socket_blue_level END,
      socket_green_level = CASE WHEN v_color = 'green' THEN v_lvl ELSE socket_green_level END,
      socket_purple_level = CASE WHEN v_color = 'purple' THEN v_lvl ELSE socket_purple_level END,
      updated_at = v_now
  WHERE id = v_gear.id;

  v_new_power := public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'slot', v_slot,
    'color', v_color,
    'level', v_lvl,
    'power_score', v_new_power
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'socket_gear_crystal', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.unsocket_gear_crystal(
  p_slot text,
  p_color text,
  p_idempotency_key uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_slot text := lower(trim(COALESCE(p_slot, '')));
  v_color text := lower(trim(COALESCE(p_color, '')));
  v_existing jsonb;
  v_gear public.player_gear%ROWTYPE;
  v_prev_lvl int := 0;
  v_prev_key text;
  v_new_power int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_color NOT IN ('red', 'blue', 'green', 'purple') THEN
    RAISE EXCEPTION 'INVALID_CRYSTAL_COLOR:Unknown crystal color %', v_color;
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing; END IF;
  END IF;

  SELECT * INTO v_gear
  FROM public.player_gear
  WHERE user_id = v_user_id AND slot = v_slot
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'GEAR_SLOT_NOT_FOUND:Gear slot % not found', v_slot;
  END IF;

  v_prev_lvl := CASE v_color
    WHEN 'red' THEN v_gear.socket_red_level
    WHEN 'blue' THEN v_gear.socket_blue_level
    WHEN 'green' THEN v_gear.socket_green_level
    ELSE v_gear.socket_purple_level
  END;

  IF v_prev_lvl <= 0 THEN
    RAISE EXCEPTION 'SOCKET_EMPTY:Crystal socket is already empty';
  END IF;

  UPDATE public.player_gear
  SET socket_red_level = CASE WHEN v_color = 'red' THEN 0 ELSE socket_red_level END,
      socket_blue_level = CASE WHEN v_color = 'blue' THEN 0 ELSE socket_blue_level END,
      socket_green_level = CASE WHEN v_color = 'green' THEN 0 ELSE socket_green_level END,
      socket_purple_level = CASE WHEN v_color = 'purple' THEN 0 ELSE socket_purple_level END,
      updated_at = v_now
  WHERE id = v_gear.id;

  v_prev_key := 'crystal_' || v_color || '_lv' || v_prev_lvl::text;
  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES (v_user_id, v_prev_key, 1, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + 1,
    updated_at = v_now;

  v_new_power := public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'slot', v_slot,
    'color', v_color,
    'returned_level', v_prev_lvl,
    'power_score', v_new_power
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'unsocket_gear_crystal', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.merge_crystals(
  p_color text,
  p_from_level int,
  p_merge_count int DEFAULT 1,
  p_idempotency_key uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_color text := lower(trim(COALESCE(p_color, '')));
  v_from_lvl int := COALESCE(p_from_level, 1);
  v_count int := GREATEST(1, LEAST(99, COALESCE(p_merge_count, 1)));
  v_need int := 3 * v_count;
  v_src_key text;
  v_dst_key text;
  v_have int := 0;
  v_existing jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_color NOT IN ('red', 'blue', 'green', 'purple') THEN
    RAISE EXCEPTION 'INVALID_CRYSTAL_COLOR:Unknown crystal color %', v_color;
  END IF;
  IF v_from_lvl < 1 OR v_from_lvl > 5 THEN
    RAISE EXCEPTION 'INVALID_MERGE_LEVEL:Crystals can only merge from Lv.1..5';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing; END IF;
  END IF;

  v_src_key := 'crystal_' || v_color || '_lv' || v_from_lvl::text;
  v_dst_key := 'crystal_' || v_color || '_lv' || (v_from_lvl + 1)::text;

  SELECT COALESCE(b.quantity, 0)::int INTO v_have
  FROM public.player_bag_items b
  WHERE b.user_id = v_user_id AND b.item_key = v_src_key
  FOR UPDATE;

  IF COALESCE(v_have, 0) < v_need THEN
    RAISE EXCEPTION 'INSUFFICIENT_CRYSTALS_FOR_MERGE:Need % of % (have %)', v_need, v_src_key, COALESCE(v_have, 0);
  END IF;

  UPDATE public.player_bag_items
  SET quantity = quantity - v_need,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_src_key;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES (v_user_id, v_dst_key, v_count, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  v_result := jsonb_build_object(
    'success', true,
    'color', v_color,
    'from_level', v_from_lvl,
    'to_level', v_from_lvl + 1,
    'merged_count', v_count,
    'consumed', v_need
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'merge_crystals', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- One-time Idempotent Backfill for Existing Players (8 Heroes + 16 Gear Slots + Starter Crystals)
DO $$
DECLARE
  v_rec record;
BEGIN
  IF to_regclass('public.player_profiles') IS NULL THEN
    RETURN;
  END IF;
  FOR v_rec IN
    SELECT COALESCE(p.user_id, p.id) AS uid
    FROM public.player_profiles p
    WHERE COALESCE(p.user_id, p.id) IS NOT NULL
  LOOP
    PERFORM public.ensure_player_heroes_locked(v_rec.uid);
    PERFORM public._ensure_all_16_gear_slots_locked(v_rec.uid);
  END LOOP;
END
$$;

-- 8. Wire Dev Gear Research Speed into start_science_research
CREATE OR REPLACE FUNCTION public.start_science_research(
  p_tech_key text,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean text := lower(trim(COALESCE(p_tech_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_cfg public.science_tech_configs%ROWTYPE;
  v_prog public.player_science_research%ROWTYPE;
  v_center_lvl int := 0;
  v_prereq_lvl int := 0;
  v_busy_count int := 0;
  v_sci_bonuses jsonb;
  v_gear_bonuses jsonb := '{}'::jsonb;
  v_res_speed_bps int := 0;
  v_cost_cash bigint := 0;
  v_cost_food bigint := 0;
  v_cost_iron bigint := 0;
  v_cost_oil bigint := 0;
  v_w_food numeric;
  v_w_iron numeric;
  v_w_oil numeric;
  v_unlock_oil boolean := false;
  v_dur_secs int := 60;
  v_profile_json jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean AND enabled = true;
  IF NOT FOUND THEN RAISE EXCEPTION 'INVALID_TECH_KEY:Unknown technology %', v_clean; END IF;

  PERFORM public._science_finalize_due_locked(v_user_id, v_now);

  v_center_lvl := public._science_research_center_level(v_user_id);
  IF v_center_lvl < v_cfg.required_center_level THEN
    RAISE EXCEPTION 'CENTER_LEVEL_TOO_LOW:Requires Research Center Lv %', v_cfg.required_center_level;
  END IF;

  IF v_cfg.prereq_tech_key IS NOT NULL AND v_cfg.prereq_min_level > 0 THEN
    SELECT COALESCE(r.level, 0) INTO v_prereq_lvl
    FROM public.player_science_research r
    WHERE r.user_id = v_user_id AND r.tech_key = v_cfg.prereq_tech_key;
    IF COALESCE(v_prereq_lvl, 0) < v_cfg.prereq_min_level THEN
      RAISE EXCEPTION 'PREREQ_NOT_MET:Requires % Lv % first', v_cfg.prereq_tech_key, v_cfg.prereq_min_level;
    END IF;
  END IF;

  SELECT COUNT(*)::int INTO v_busy_count
  FROM public.player_science_research
  WHERE user_id = v_user_id AND upgrading_ends_at IS NOT NULL;
  IF v_busy_count > 0 THEN
    RAISE EXCEPTION 'SCIENCE_QUEUE_BUSY:Another research project is already active';
  END IF;

  INSERT INTO public.player_science_research (user_id, tech_key, level, updated_at)
  VALUES (v_user_id, v_clean, 0, v_now)
  ON CONFLICT (user_id, tech_key) DO NOTHING;

  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF v_prog.level >= v_cfg.max_level THEN
    RAISE EXCEPTION 'TECH_MAX_LEVEL:Technology has reached max level';
  END IF;

  v_sci_bonuses := public.get_player_research_bonuses(v_user_id);
  v_gear_bonuses := public.get_player_combat_gear_bonuses(v_user_id);
  v_res_speed_bps := COALESCE(NULLIF(v_sci_bonuses->>'dev_research_speed_bps', '')::int, 0)
                   + COALESCE(NULLIF(v_gear_bonuses->>'research_speed_bps', '')::int, 0);

  v_cost_cash := ROUND(v_cfg.base_cost_cash::numeric * POWER(1.55::numeric, v_prog.level))::bigint;
  v_unlock_oil := (v_cfg.required_center_level >= 6 OR v_prog.level >= 3);

  CASE v_cfg.branch_key
    WHEN 'military' THEN v_w_food := 0.45; v_w_iron := 0.35; v_w_oil := 0.20;
    WHEN 'defense' THEN v_w_food := 0.25; v_w_iron := 0.45; v_w_oil := 0.18;
    WHEN 'art_of_war' THEN v_w_food := 0.35; v_w_iron := 0.35; v_w_oil := 0.25;
    WHEN 'support' THEN v_w_food := 0.45; v_w_iron := 0.15; v_w_oil := 0.12;
    ELSE v_w_food := 0.20; v_w_iron := 0.30; v_w_oil := 0.22;
  END CASE;

  v_cost_food := ROUND(v_cost_cash::numeric * v_w_food)::bigint;
  v_cost_iron := ROUND(v_cost_cash::numeric * v_w_iron)::bigint;
  v_cost_oil := CASE WHEN v_unlock_oil THEN ROUND(v_cost_cash::numeric * v_w_oil)::bigint ELSE 0::bigint END;

  v_dur_secs := GREATEST(
    15,
    ROUND(
      (v_cfg.base_duration_secs::numeric * POWER(1.5::numeric, v_prog.level))
      / (1.0::numeric + (v_res_speed_bps::numeric / 10000.0::numeric))
    )::int
  );

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0) < v_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'food', '')::bigint, 0) < v_cost_food THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'iron', '')::bigint, 0) < v_cost_iron THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'oil', '')::bigint, 0) < v_cost_oil THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for research';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost_cash,
      food = food - v_cost_food,
      iron = iron - v_cost_iron,
      oil = oil - v_cost_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_science_research
  SET upgrading_ends_at = v_now + make_interval(secs => v_dur_secs),
      upgrading_cost_cash = v_cost_cash,
      upgrading_cost_food = v_cost_food,
      upgrading_cost_iron = v_cost_iron,
      upgrading_cost_oil = v_cost_oil,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  v_result := public._science_build_payload(v_user_id, v_now) || jsonb_build_object(
    'cash_spent', v_cost_cash,
    'food_spent', v_cost_food,
    'iron_spent', v_cost_iron,
    'oil_spent', v_cost_oil,
    'tech_key', v_clean,
    'duration_secs', v_dur_secs
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 9. Extend world_marches & dispatch_world_march with March Heroes
ALTER TABLE IF EXISTS public.world_marches
  ADD COLUMN IF NOT EXISTS hero_keys jsonb NOT NULL DEFAULT '[]'::jsonb;

DROP FUNCTION IF EXISTS public.dispatch_world_march(text, int, int, jsonb, uuid);
DROP FUNCTION IF EXISTS public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb);

CREATE OR REPLACE FUNCTION public.dispatch_world_march(
  p_march_type text,
  p_target_x int,
  p_target_y int,
  p_units jsonb,
  p_idempotency_key uuid,
  p_hero_keys jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_march_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_origin_x int;
  v_origin_y int;
  v_owner_name text;
  v_target public.world_map_tiles%ROWTYPE;
  v_active_count int := 0;
  v_max_marches int := 2;
  v_max_heroes int := 2;
  v_clean_heroes jsonb := '[]'::jsonb;
  v_hero_seen text[] := ARRAY[]::text[];
  v_hkey text;
  v_hero_unlocked boolean;
  v_busy_count int := 0;
  v_hero_bonuses jsonb := '{}'::jsonb;
  v_max_rebel_defeated int := 0;
  v_cur_stamina int := 120;
  v_max_stamina int := 120;
  v_stam_updated timestamptz;
  v_stam_gained int := 0;
  v_eff_stamina int := 120;
  v_new_stam_updated timestamptz;
  v_normalized_units jsonb;
  v_distance double precision;
  v_speed_per_tile int;
  v_sci jsonb;
  v_march_speed_bps int := 0;
  v_return_speed_bps int := 0;
  v_travel_secs int;
  v_return_secs int;
  v_arrives_at timestamptz;
  v_returns_at timestamptz;
  v_inserted public.world_marches%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('spy', 'attack', 'gather') THEN RAISE EXCEPTION 'Invalid march type'; END IF;

  SELECT m.response INTO v_existing FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  -- Validate requested March Heroes
  IF p_hero_keys IS NOT NULL AND jsonb_typeof(p_hero_keys) = 'array' THEN
    FOR v_hkey IN SELECT jsonb_array_elements_text(p_hero_keys) LOOP
      v_hkey := lower(trim(COALESCE(v_hkey, '')));
      IF v_hkey = '' OR v_hkey = ANY (v_hero_seen) THEN
        CONTINUE;
      END IF;
      SELECT h.is_unlocked INTO v_hero_unlocked
      FROM public.player_heroes h
      WHERE h.user_id = v_user_id AND h.hero_key = v_hkey
      FOR UPDATE;
      IF NOT FOUND OR NOT COALESCE(v_hero_unlocked, false) THEN
        RAISE EXCEPTION 'HERO_LOCKED:Hero % is not unlocked', v_hkey;
      END IF;

      SELECT COUNT(*)::int INTO v_busy_count
      FROM public.world_marches m
      WHERE m.owner_user_id = v_user_id
        AND m.status IN ('marching', 'gathering', 'returning')
        AND COALESCE(m.hero_keys, '[]'::jsonb) ? v_hkey;
      IF v_busy_count > 0 THEN
        RAISE EXCEPTION 'HERO_BUSY_ON_MARCH:Hero % is already leading another active march', v_hkey;
      END IF;

      v_hero_seen := array_append(v_hero_seen, v_hkey);
      v_clean_heroes := v_clean_heroes || to_jsonb(v_hkey);
    END LOOP;
  END IF;

  v_max_heroes := public.compute_player_max_march_heroes(v_user_id);
  IF COALESCE(array_length(v_hero_seen, 1), 0) > v_max_heroes THEN
    RAISE EXCEPTION 'MAX_MARCH_HEROES_EXCEEDED:Maximum % heroes per march', v_max_heroes;
  END IF;

  v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
  v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  IF v_origin_x IS NULL OR v_origin_y IS NULL THEN
    PERFORM public.ensure_player_map_hq();
    SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
    v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
    v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  END IF;

  v_owner_name := COALESCE(NULLIF(v_profile->>'company_name', ''), NULLIF(v_profile->>'display_name', ''), 'شركة ناشئة');

  SELECT COUNT(*)::int INTO v_active_count
  FROM public.world_marches
  WHERE owner_user_id = v_user_id
    AND status IN ('marching', 'gathering', 'returning');

  v_max_marches := public.compute_player_max_marches(v_user_id);
  IF v_active_count >= v_max_marches THEN
    RAISE EXCEPTION 'MAX_MARCHES_REACHED:Maximum active marches reached (%)', v_max_marches;
  END IF;

  SELECT * INTO v_target FROM public.world_map_tiles t WHERE t.x = p_target_x AND t.y = p_target_y;
  IF NOT FOUND THEN RAISE EXCEPTION 'Target coordinate has no active node'; END IF;
  IF v_target.owner_user_id = v_user_id OR v_target.occupying_user_id = v_user_id THEN
    RAISE EXCEPTION 'Cannot march against your own headquarters or occupied node';
  END IF;
  IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type = 'player_hq' AND v_target.shield_ends_at IS NOT NULL AND v_target.shield_ends_at > v_now THEN
    RAISE EXCEPTION 'TARGET_SHIELDED:Target player has an active peace shield';
  END IF;
  IF v_clean_type = 'gather' AND v_target.tile_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
    RAISE EXCEPTION 'Gather marches can only target resource mines';
  END IF;
  IF v_clean_type = 'gather' AND v_target.occupying_user_id IS NOT NULL AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now) THEN
    RAISE EXCEPTION 'NODE_OCCUPIED:Resource node is currently occupied';
  END IF;

  IF v_clean_type = 'attack' AND v_target.tile_type = 'rebel_camp' THEN
    v_max_rebel_defeated := COALESCE(NULLIF(v_profile->>'max_rebel_level_defeated', '')::int, 0);
    IF v_target.level > (v_max_rebel_defeated + 1) THEN
      RAISE EXCEPTION 'REBEL_LEVEL_LOCKED:Defeat rebel Lv.% before attacking Lv.%', v_max_rebel_defeated + 1, v_target.level;
    END IF;

    v_cur_stamina := COALESCE(NULLIF(v_profile->>'stamina', '')::int, 120);
    v_max_stamina := COALESCE(NULLIF(v_profile->>'stamina_max', '')::int, 120);
    v_stam_updated := COALESCE(NULLIF(v_profile->>'stamina_updated_at', '')::timestamptz, v_now);
    v_eff_stamina := public.compute_effective_stamina(v_cur_stamina, v_max_stamina, v_stam_updated, v_now);

    IF v_eff_stamina < 10 THEN
      RAISE EXCEPTION 'INSUFFICIENT_STAMINA:Requires 10 stamina (have %)', v_eff_stamina;
    END IF;

    v_stam_gained := GREATEST(0, v_eff_stamina - v_cur_stamina);
    v_new_stam_updated := CASE
      WHEN v_cur_stamina >= v_max_stamina THEN v_now
      ELSE v_stam_updated + make_interval(secs => v_stam_gained * 300)
    END;

    UPDATE public.player_profiles
    SET stamina = v_eff_stamina - 10,
        stamina_updated_at = v_new_stam_updated
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type NOT IN ('rebel_camp', 'pve_firm') THEN
    UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id OR user_id = v_user_id;
    UPDATE public.world_map_tiles SET shield_ends_at = NULL WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_normalized_units := public.reserve_units_for_march(v_user_id, p_units);

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_hero_bonuses := public.compute_heroes_combat_bonuses(v_user_id, v_clean_heroes, false);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_hero_bonuses->>'march_speed_bps', '')::int, 0);
  v_return_speed_bps := COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0);

  v_distance := GREATEST(1.0, sqrt(power(p_target_x - v_origin_x, 2) + power(p_target_y - v_origin_y, 2)));
  v_speed_per_tile := CASE v_clean_type WHEN 'spy' THEN 3 WHEN 'attack' THEN 6 ELSE 7 END;
  v_travel_secs := GREATEST(5, LEAST(600, ROUND((v_distance * v_speed_per_tile) / (1.0 + (v_march_speed_bps::numeric / 10000.0)))::int));
  v_return_secs := GREATEST(5, LEAST(600, ROUND((v_distance * v_speed_per_tile) / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0)))::int));

  v_arrives_at := v_now + make_interval(secs => v_travel_secs);
  v_returns_at := v_arrives_at + make_interval(secs => v_return_secs);

  INSERT INTO public.world_marches (
    idempotency_key, owner_user_id, owner_name, march_type,
    origin_x, origin_y, target_x, target_y, target_label,
    units, hero_keys, departed_at, arrives_at, returns_at, status
  )
  VALUES (
    p_idempotency_key, v_user_id, v_owner_name, v_clean_type,
    v_origin_x, v_origin_y, p_target_x, p_target_y,
    COALESCE(v_target.owner_name, v_target.tile_type),
    v_normalized_units, v_clean_heroes, v_now, v_arrives_at, v_returns_at, 'marching'
  )
  RETURNING * INTO v_inserted;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_inserted), 'max_marches', v_max_marches);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'dispatch_world_march', v_result)
  ON CONFLICT (idempotency_key) DO NOTHING;

  RETURN v_result;
END;
$$;

-- 10. Helper to Resolve Hero Squad Attribution for Battle Reports
CREATE OR REPLACE FUNCTION public._resolve_hero_for_unit_class(
  p_user_id uuid,
  p_unit_type text,
  p_hero_keys jsonb DEFAULT NULL,
  p_for_garrison boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_pick record;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT h.hero_key, h.level, h.stars, c.name_ar, c.unit_class
  INTO v_pick
  FROM public.player_heroes h
  JOIN public.hero_configs c ON c.hero_key = h.hero_key
  WHERE h.user_id = p_user_id
    AND h.is_unlocked = true
    AND (
      (p_for_garrison = true AND h.garrison_slot IS NOT NULL)
      OR (
        p_for_garrison = false
        AND p_hero_keys IS NOT NULL
        AND jsonb_typeof(p_hero_keys) = 'array'
        AND h.hero_key = ANY (ARRAY(SELECT jsonb_array_elements_text(p_hero_keys)))
      )
    )
  ORDER BY
    CASE WHEN c.unit_class = p_unit_type THEN 0 ELSE 1 END ASC,
    COALESCE(h.garrison_slot, 9) ASC,
    h.level DESC,
    h.stars DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN jsonb_build_object(
    'hero_key', v_pick.hero_key,
    'hero_name', v_pick.name_ar,
    'hero_level', v_pick.level,
    'hero_stars', v_pick.stars
  );
END;
$$;

-- 11. Upgrade resolve_due_marches() with Active Gear + Crystals + Heroes (Attack, Garrison, Rebels XP, Gathering, Reports)
CREATE OR REPLACE FUNCTION public.resolve_due_marches()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_rally public.world_rallies%ROWTYPE;
  v_march public.world_marches%ROWTYPE;
  v_occ_march public.world_marches%ROWTYPE;
  v_merged_units jsonb;
  v_leader_profile jsonb;
  v_att_profile jsonb;
  v_ox int;
  v_oy int;
  v_dist double precision;
  v_travel_secs int;
  v_return_secs int;
  v_target public.world_map_tiles%ROWTYPE;
  v_entry jsonb;
  v_ut text;
  v_tier int;
  v_cnt int;
  v_st record;
  v_att_sci jsonb;
  v_att_vip jsonb;
  v_att_gear jsonb := '{}'::jsonb;
  v_att_hero jsonb := '{}'::jsonb;
  v_def_sci jsonb := '{}'::jsonb;
  v_def_gear jsonb := '{}'::jsonb;
  v_def_hero jsonb := '{}'::jsonb;
  v_att_power numeric := 0;
  v_att_power_lost bigint := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_power_lost bigint := 0;
  v_def_dominant_type text := 'guards';
  v_att_dominant_type text := 'guards';
  v_att_max_cnt int := -1;
  v_def_max_cnt int := -1;
  v_def_stack record;
  v_trap_power numeric := 0;
  v_traps_triggered int := 0;
  v_traps_lost int := 0;
  v_def_defense public.player_city_defenses%ROWTYPE;
  v_def_profile jsonb;
  v_def_storage_lvl int := 0;
  v_caps record;
  v_def_cash bigint := 0;
  v_def_food bigint := 0;
  v_def_iron bigint := 0;
  v_def_oil bigint := 0;
  v_avail_cash bigint := 0;
  v_avail_food bigint := 0;
  v_avail_iron bigint := 0;
  v_avail_oil bigint := 0;
  v_avail_sum bigint := 0;
  v_loot_cash bigint := 0;
  v_loot_food bigint := 0;
  v_loot_iron bigint := 0;
  v_loot_oil bigint := 0;
  v_gather_amt bigint := 0;
  v_gather_cap bigint := 0;
  v_gather_spd_bps int := 0;
  v_gather_rate numeric := 10;
  v_gather_secs int := 30;
  v_def_keep bigint := 0;
  v_plunder bigint := 0;
  v_outcome text;
  v_att_loss_ratio double precision;
  v_def_loss_ratio double precision;
  v_surviving jsonb;
  v_def_surviving jsonb;
  v_att_sent int := 0;
  v_att_survived int := 0;
  v_att_wounded int := 0;
  v_att_dead int := 0;
  v_def_sent int := 0;
  v_def_survived int := 0;
  v_def_wounded int := 0;
  v_def_dead int := 0;
  v_att_hosp_cap int := 220;
  v_att_hosp_used int := 0;
  v_def_hosp_cap int := 220;
  v_def_hosp_used int := 0;
  v_def_hosp_bps int := 0;
  v_att_hosp_bps int := 0;
  v_wounded_add int;
  v_att_eff_atk numeric := 0;
  v_att_eff_def numeric := 0;
  v_att_eff_vit numeric := 0;
  v_att_spd_sum numeric := 0;
  v_att_eva_sum numeric := 0;
  v_att_siege_share numeric := 0;
  v_def_eff_atk numeric := 0;
  v_def_eff_def numeric := 0;
  v_def_eff_vit numeric := 0;
  v_def_spd_sum numeric := 0;
  v_def_eva_sum numeric := 0;
  v_att_avg_spd double precision := 20.0;
  v_att_avg_eva double precision := 15.0;
  v_def_avg_spd double precision := 18.0;
  v_def_avg_eva double precision := 12.0;
  v_att_atk_vs_def double precision := 1.0;
  v_def_atk_vs_def double precision := 1.0;
  v_first_strike_side text := 'attacker';
  v_att_first_mult double precision := 1.0;
  v_def_first_mult double precision := 1.0;
  v_def_dodge_pct double precision := 0.0;
  v_att_dodge_pct double precision := 0.0;
  v_att_volley numeric := 0;
  v_def_volley numeric := 0;
  v_att_squads jsonb := '[]'::jsonb;
  v_def_squads jsonb := '[]'::jsonb;
  v_hero_meta jsonb;
  v_sq_obj jsonb;
  v_att_classes jsonb := '[]'::jsonb;
  v_def_classes jsonb := '[]'::jsonb;
  v_att_cls_sent int[] := ARRAY[0, 0, 0, 0];
  v_att_cls_surv int[] := ARRAY[0, 0, 0, 0];
  v_att_cls_wounded int[] := ARRAY[0, 0, 0, 0];
  v_att_cls_dead int[] := ARRAY[0, 0, 0, 0];
  v_def_cls_sent int[] := ARRAY[0, 0, 0, 0];
  v_def_cls_surv int[] := ARRAY[0, 0, 0, 0];
  v_def_cls_wounded int[] := ARRAY[0, 0, 0, 0];
  v_def_cls_dead int[] := ARRAY[0, 0, 0, 0];
  v_cls_names text[] := ARRAY['guards', 'hackers', 'media', 'cargo'];
  v_cls_idx int;
  v_att_buffs jsonb;
  v_def_buffs jsonb;
  v_rebel_rewards jsonb := NULL;
  v_xp_gain int := 0;
  v_hero_xp_gain bigint := 0;
  v_hkey text;
  v_new_xp bigint := 0;
  v_new_cmd_lvl int := 1;
  v_crystal_keys text[] := ARRAY['crystal_red_lv1', 'crystal_blue_lv1', 'crystal_green_lv1', 'crystal_purple_lv1'];
  v_drop_crystal text;
  v_details jsonb;
  v_def_details jsonb;
  v_alliance_tag text;
  v_resolved_count int := 0;
  i int;
BEGIN
  -- 1. Launch rallies whose prep window ended
  FOR v_rally IN
    SELECT * FROM public.world_rallies
    WHERE status = 'preparing' AND prep_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    SELECT COALESCE(jsonb_agg(elem), '[]'::jsonb)
    INTO v_merged_units
    FROM public.world_rally_members rm,
         LATERAL jsonb_array_elements(rm.units) elem
    WHERE rm.rally_id = v_rally.id;

    SELECT to_jsonb(p) INTO v_leader_profile
    FROM public.player_profiles p WHERE p.id = v_rally.leader_user_id OR p.user_id = v_rally.leader_user_id LIMIT 1;
    v_ox := COALESCE(NULLIF(v_leader_profile->>'map_x', '')::int, 100);
    v_oy := COALESCE(NULLIF(v_leader_profile->>'map_y', '')::int, 100);
    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_rally.leader_user_id) ELSE '{}'::jsonb END;
    v_dist := GREATEST(1.0, sqrt(power(v_rally.target_x - v_ox, 2) + power(v_rally.target_y - v_oy, 2)));
    v_travel_secs := GREATEST(8, LEAST(600, ROUND((v_dist * 6) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_rally_logistics_bps', '')::int, 0))::numeric / 10000.0)))::int));

    UPDATE public.world_rallies SET status = 'marching' WHERE id = v_rally.id;

    INSERT INTO public.world_marches (
      idempotency_key, owner_user_id, owner_name, march_type,
      origin_x, origin_y, target_x, target_y, target_label,
      units, hero_keys, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, '[]'::jsonb, v_now, v_now + make_interval(secs => v_travel_secs),
      v_now + make_interval(secs => v_travel_secs * 2), 'marching', v_rally.id
    );
  END LOOP;

  -- 2A. Finalize completed timed gathering marches -> 'returning'
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'gathering' AND gathering_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;

    v_gather_amt := LEAST(
      GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
      GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0))
    );

    v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
    IF FOUND THEN
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gather_amt),
          occupying_march_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_march_id END,
          occupying_user_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_user_id END,
          occupying_owner_name = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_owner_name END,
          occupying_alliance_tag = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_alliance_tag END,
          occupying_ends_at = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_ends_at END,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF v_target.tile_type = 'farmland' THEN v_loot_food := v_gather_amt;
      ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_gather_amt;
      ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_gather_amt;
      ELSE v_loot_cash := v_gather_amt;
      END IF;
    END IF;

    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_hero := public.compute_heroes_combat_bonuses(v_march.owner_user_id, v_march.hero_keys, false);
    v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
    v_return_secs := GREATEST(5, LEAST(600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, loot_food, loot_iron, loot_oil, details
    )
    VALUES (
      v_march.owner_user_id, 'gather',
      'تقرير استخراج موارد: ' || v_march.target_label,
      v_march.target_x, v_march.target_y,
      v_march.owner_name, v_march.target_label, 'gathered',
      v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
      jsonb_build_object(
        'kingdom_code', 'K1',
        'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
        'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
        'tile_type', COALESCE(v_target.tile_type, 'oil_well'),
        'tile_level', COALESCE(v_target.level, 1)
      )
    );

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs),
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil
    WHERE id = v_march.id;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 2B. Resolve arriving 'marching' marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'marching' AND arrives_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    v_att_power := 0; v_att_power_lost := 0; v_att_load := 0;
    v_def_power := 0; v_def_power_lost := 0;
    v_att_sent := 0; v_att_survived := 0; v_att_wounded := 0; v_att_dead := 0;
    v_def_sent := 0; v_def_survived := 0; v_def_wounded := 0; v_def_dead := 0;
    v_traps_triggered := 0; v_traps_lost := 0;
    v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
    v_att_eff_atk := 0; v_att_eff_def := 0; v_att_eff_vit := 0;
    v_att_spd_sum := 0; v_att_eva_sum := 0; v_att_siege_share := 0;
    v_def_eff_atk := 0; v_def_eff_def := 0; v_def_eff_vit := 0;
    v_def_spd_sum := 0; v_def_eva_sum := 0;
    v_att_max_cnt := -1; v_att_dominant_type := 'guards';
    v_def_max_cnt := -1; v_def_dominant_type := 'guards';
    v_att_squads := '[]'::jsonb; v_def_squads := '[]'::jsonb;
    v_att_classes := '[]'::jsonb; v_def_classes := '[]'::jsonb;
    v_att_cls_sent := ARRAY[0, 0, 0, 0]; v_att_cls_surv := ARRAY[0, 0, 0, 0];
    v_att_cls_wounded := ARRAY[0, 0, 0, 0]; v_att_cls_dead := ARRAY[0, 0, 0, 0];
    v_def_cls_sent := ARRAY[0, 0, 0, 0]; v_def_cls_surv := ARRAY[0, 0, 0, 0];
    v_def_cls_wounded := ARRAY[0, 0, 0, 0]; v_def_cls_dead := ARRAY[0, 0, 0, 0];
    v_rebel_rewards := NULL;
    v_def_profile := NULL;
    v_occ_march := NULL;
    v_def_defense := NULL;

    SELECT to_jsonb(p) INTO v_att_profile
    FROM public.player_profiles p WHERE p.id = v_march.owner_user_id OR p.user_id = v_march.owner_user_id LIMIT 1;

    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_vip := CASE WHEN to_regprocedure('public.get_player_vip_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_vip_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_gear := public.get_player_combat_gear_bonuses(v_march.owner_user_id);
    v_att_hero := public.compute_heroes_combat_bonuses(v_march.owner_user_id, v_march.hero_keys, false);

    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;

    -- Spy march branch
    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0; v_def_food := 0; v_def_iron := 0; v_def_oil := 0;
      v_def_storage_lvl := 0;
      IF v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
        SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
        FROM public.player_buildings b
        WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);
        v_def_cash := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0) - v_caps.safe_cash);
        v_def_food := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0) - v_caps.safe_food);
        v_def_iron := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0) - v_caps.safe_iron);
        v_def_oil := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0) - v_caps.safe_oil);
        v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      ELSE
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(0);
      END IF;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome, details
      )
      VALUES (
        v_march.owner_user_id, 'spy',
        'تقرير استطلاع: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'intel',
        jsonb_build_object(
          'kingdom_code', 'K1',
          'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
          'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
          'tile_type', v_target.tile_type,
          'level', v_target.level,
          'unvaulted_cash', v_def_cash,
          'exposed_food', v_def_food,
          'exposed_iron', v_def_iron,
          'exposed_oil', v_def_oil,
          'safe_cash', v_caps.safe_cash,
          'safe_food', v_caps.safe_food,
          'safe_iron', v_caps.safe_iron,
          'safe_oil', v_caps.safe_oil,
          'vault_cash', COALESCE(v_def_defense.vault_cash, 0),
          'wall_level', COALESCE(v_def_defense.wall_level, 1),
          'traps_total', COALESCE(v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps, 0)
        )
      );

      UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Gather march branch -> transition into TIMED 'gathering' status!
    IF v_march.march_type = 'gather' THEN
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
      LOOP
        v_ut := v_entry->>'unit_type';
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + (COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_load_bps', '')::int, 0))::numeric / 10000.0))::bigint;
      END LOOP;

      IF v_target.occupying_user_id IS NOT NULL AND v_target.occupying_user_id <> v_march.owner_user_id
         AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now) THEN
        UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_gather_cap := LEAST(v_att_load, GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)));
      IF v_gather_cap <= 0 THEN
        UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_gather_spd_bps := COALESCE(NULLIF(v_att_sci->>'sup_gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_vip->>'gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_gear->>'gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_hero->>'gather_speed_bps', '')::int, 0);
      v_gather_rate := (8.0 + (v_target.level::numeric * 4.0)) * (1.0 + v_gather_spd_bps::numeric / 10000.0);
      v_gather_secs := GREATEST(15, LEAST(1800, CEIL(v_gather_cap::numeric / GREATEST(1.0, v_gather_rate))::int));
      v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
      v_return_secs := GREATEST(5, LEAST(600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));

      v_alliance_tag := NULL;
      IF NULLIF(v_att_profile->>'alliance_id', '') IS NOT NULL AND to_regclass('public.alliances') IS NOT NULL THEN
        EXECUTE 'SELECT a.tag FROM public.alliances a WHERE a.id = $1 LIMIT 1'
          INTO v_alliance_tag USING (v_att_profile->>'alliance_id')::uuid;
      END IF;

      UPDATE public.world_map_tiles
      SET occupying_march_id = v_march.id,
          occupying_user_id = v_march.owner_user_id,
          occupying_owner_name = v_march.owner_name,
          occupying_alliance_tag = v_alliance_tag,
          occupying_ends_at = v_now + make_interval(secs => v_gather_secs),
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      UPDATE public.world_marches
      SET status = 'gathering',
          gathering_started_at = v_now,
          gathering_ends_at = v_now + make_interval(secs => v_gather_secs),
          gather_rate_per_sec = ROUND(v_gather_rate, 3),
          target_resource_cap = v_gather_cap,
          returns_at = v_now + make_interval(secs => v_gather_secs + v_return_secs)
      WHERE id = v_march.id;

      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Fetch defender research, active gear + crystals, and Garrison/March heroes upfront
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;
      v_def_gear := public.get_player_combat_gear_bonuses(v_target.owner_user_id);
      v_def_hero := public.compute_heroes_combat_bonuses(v_target.owner_user_id, NULL, true);
    ELSIF v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      SELECT * INTO v_occ_march
      FROM public.world_marches
      WHERE id = v_target.occupying_march_id AND status = 'gathering'
      FOR UPDATE;
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.occupying_user_id) ELSE '{}'::jsonb END;
      v_def_gear := public.get_player_combat_gear_bonuses(v_target.occupying_user_id);
      v_def_hero := CASE WHEN v_occ_march.id IS NOT NULL
        THEN public.compute_heroes_combat_bonuses(v_occ_march.owner_user_id, v_occ_march.hero_keys, false)
        ELSE '{}'::jsonb END;
    ELSE
      v_def_sci := '{}'::jsonb;
      v_def_gear := '{}'::jsonb;
      v_def_hero := '{}'::jsonb;
    END IF;

    -- Compute attacker 5-stat totals (Research + Active Gear/Crystals + March Heroes - Defender Art of War/Hero Debuffs)
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);

      v_att_sent := v_att_sent + v_cnt;
      IF v_cnt > v_att_max_cnt THEN
        v_att_max_cnt := v_cnt;
        v_att_dominant_type := v_ut;
      END IF;
      IF v_ut = 'cargo' THEN
        v_att_siege_share := v_att_siege_share + v_cnt;
      END IF;

      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + (COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_load_bps', '')::int, 0))::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (v_st.power::numeric * v_cnt);

      DECLARE
        v_a_atk_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_attack_bps'), '')::int, 0)
                         + (CASE WHEN v_ut = 'cargo' THEN COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0) ELSE 0 END)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_attack_bps'), '')::int, 0);
        v_a_def_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_defense_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_defense_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_defense_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
        v_a_vit_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_vitality_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
        v_a_spd_bps int := COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_speed_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_speed_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0);
        v_a_eva_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_evasion_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_evasion_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
      BEGIN
        v_att_eff_atk := v_att_eff_atk + (v_st.attack * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_atk_bps::numeric / 10000.0);
        v_att_eff_def := v_att_eff_def + (v_st.defense * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_def_bps::numeric / 10000.0);
        v_att_eff_vit := v_att_eff_vit + (v_st.vitality * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_vit_bps::numeric / 10000.0);
        v_att_spd_sum := v_att_spd_sum + (v_st.speed * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_a_spd_bps::numeric / 10000.0);
        v_att_eva_sum := v_att_eva_sum + (v_st.evasion * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_a_eva_bps::numeric / 10000.0);
      END;
    END LOOP;

    v_att_avg_spd := CASE WHEN v_att_sent > 0 THEN (v_att_spd_sum / v_att_sent)::double precision ELSE 18.0 END;
    v_att_avg_eva := CASE WHEN v_att_sent > 0 THEN (v_att_eva_sum / v_att_sent)::double precision ELSE 12.0 END;

    -- Case 1: PvP Player HQ Battle
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1 FOR UPDATE;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      SELECT * INTO v_def_defense FROM public.player_city_defenses WHERE user_id = v_target.owner_user_id FOR UPDATE;

      SELECT COALESCE((
        SELECT u.unit_type FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        ORDER BY u.ready_count DESC LIMIT 1
      ), 'guards') INTO v_def_dominant_type;

      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.tier, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_def_sent := v_def_sent + v_def_stack.ready_count;
        v_def_power := v_def_power + (v_st.power::numeric * v_def_stack.ready_count);
        DECLARE
          v_da_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_attack_bps'), '')::int, 0);
          v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_defense_bps'), '')::int, 0);
          v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_vitality_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_da_bps::numeric / 10000.0);
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_dd_bps::numeric / 10000.0);
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_dv_bps::numeric / 10000.0);
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_ds_bps::numeric / 10000.0);
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_de_bps::numeric / 10000.0);
        END;
      END LOOP;

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 12.0 END;

      v_traps_triggered := v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps;
      v_trap_power :=
        ((v_def_defense.legal_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_legal_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.media_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_media_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.financial_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_financial_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.wall_level * 95)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_wall_hp_bps', '')::int, 0)::numeric / 10000.0));

      IF v_att_sent > 0 AND v_att_siege_share > 0 THEN
        v_trap_power := v_trap_power * GREATEST(0.35, 1.0 - LEAST(0.65, (v_att_siege_share / v_att_sent::numeric) * (0.35 + COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0)::numeric / 30000.0)));
      END IF;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, (GREATEST(120.0, v_def_eff_atk::double precision + v_trap_power::double precision) / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker'; v_att_first_mult := 1.08; v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender'; v_att_first_mult := 0.94; v_def_first_mult := 1.08;
      END IF;

      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_att_avg_eva / GREATEST(1.0, v_att_avg_eva + v_def_avg_spd * 1.45)) * 0.65));

      v_att_volley := (v_att_eff_atk * public.compute_counter_multiplier(v_att_dominant_type, v_def_dominant_type) * v_att_atk_vs_def::numeric * v_att_first_mult::numeric * (1.0 - v_def_dodge_pct)::numeric);
      v_def_volley := ((v_def_eff_atk + v_trap_power) * public.compute_counter_multiplier(v_def_dominant_type, v_att_dominant_type) * v_def_atk_vs_def::numeric * v_def_first_mult::numeric * (1.0 - v_att_dodge_pct)::numeric);

      v_def_power := GREATEST(100, v_def_power + v_trap_power);
      v_att_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_def_volley::double precision / GREATEST(100.0, v_att_eff_vit::double precision * 1.35)) * 0.42));
      v_def_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_att_volley::double precision / GREATEST(100.0, v_def_eff_vit::double precision * 1.35)) * 0.42));

      IF v_att_volley >= v_def_volley THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(v_att_loss_ratio, 0.35);
        v_def_loss_ratio := GREATEST(v_def_loss_ratio, 0.25);

        SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
        FROM public.player_buildings b WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);

        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_def_food := COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0);
        v_def_iron := COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0);
        v_def_oil := COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0);

        v_avail_cash := FLOOR(GREATEST(0, v_def_cash - v_caps.safe_cash)::numeric * 0.25::numeric)::bigint;
        v_avail_food := FLOOR(GREATEST(0, v_def_food - v_caps.safe_food)::numeric * 0.25::numeric)::bigint;
        v_avail_iron := FLOOR(GREATEST(0, v_def_iron - v_caps.safe_iron)::numeric * 0.25::numeric)::bigint;
        v_avail_oil := FLOOR(GREATEST(0, v_def_oil - v_caps.safe_oil)::numeric * 0.25::numeric)::bigint;
        v_avail_sum := v_avail_cash + v_avail_food + v_avail_iron + v_avail_oil;

        IF v_avail_sum <= 0 OR v_att_load <= 0 THEN
          v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
        ELSIF v_avail_sum <= v_att_load THEN
          v_loot_cash := v_avail_cash; v_loot_food := v_avail_food; v_loot_iron := v_avail_iron; v_loot_oil := v_avail_oil;
        ELSE
          v_loot_cash := FLOOR((v_avail_cash::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_food := FLOOR((v_avail_food::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_iron := FLOOR((v_avail_iron::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_oil := FLOOR((v_avail_oil::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
        END IF;

        IF (v_loot_cash + v_loot_food + v_loot_iron + v_loot_oil) > 0 THEN
          UPDATE public.player_profiles
          SET cash = GREATEST(0, cash - v_loot_cash),
              food = GREATEST(0, food - v_loot_food),
              iron = GREATEST(0, iron - v_loot_iron),
              oil = GREATEST(0, oil - v_loot_oil)
          WHERE id = v_target.owner_user_id OR user_id = v_target.owner_user_id;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := GREATEST(v_att_loss_ratio, 0.30);
        v_def_loss_ratio := LEAST(v_def_loss_ratio, 0.30);
      END IF;

      v_traps_lost :=
        (v_def_defense.legal_traps - FLOOR(v_def_defense.legal_traps * 0.8)::int)
        + (v_def_defense.media_traps - FLOOR(v_def_defense.media_traps * 0.8)::int)
        + (v_def_defense.financial_traps - FLOOR(v_def_defense.financial_traps * 0.8)::int);

      UPDATE public.player_city_defenses
      SET legal_traps = FLOOR(legal_traps * 0.8)::int,
          media_traps = FLOOR(media_traps * 0.8)::int,
          financial_traps = FLOOR(financial_traps * 0.8)::int,
          updated_at = v_now
      WHERE user_id = v_target.owner_user_id;

      v_def_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      v_def_hosp_cap := ROUND((100 + v_def_defense.emergency_center_level * 120)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int;
      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.tier, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_cls_idx := CASE v_def_stack.unit_type WHEN 'guards' THEN 1 WHEN 'hackers' THEN 2 WHEN 'media' THEN 3 ELSE 4 END;
        DECLARE
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0);
          v_eff_dl double precision := v_def_loss_ratio / (1.0 + v_dhp::double precision / 10000.0);
          v_lost_d int := LEAST(v_def_stack.ready_count, FLOOR(v_def_stack.ready_count * v_eff_dl)::int);
          v_surv_d int := GREATEST(0, v_def_stack.ready_count - v_lost_d);
          v_dead_d int := GREATEST(0, v_lost_d - LEAST(FLOOR(v_lost_d * 0.72)::int, GREATEST(0, v_def_hosp_cap - v_def_stack.wounded_count)));
        BEGIN
          v_wounded_add := v_lost_d - v_dead_d;
          IF v_lost_d > 0 THEN
            UPDATE public.player_units
            SET ready_count = ready_count - v_lost_d,
                wounded_count = wounded_count + v_wounded_add,
                updated_at = v_now
            WHERE id = v_def_stack.id;
            v_def_power_lost := v_def_power_lost + (v_st.power::bigint * v_lost_d);
          END IF;
          v_def_wounded := v_def_wounded + v_wounded_add;
          v_def_dead := v_def_dead + v_dead_d;
          v_def_survived := v_def_survived + v_surv_d;

          v_def_cls_sent[v_cls_idx] := v_def_cls_sent[v_cls_idx] + v_def_stack.ready_count;
          v_def_cls_surv[v_cls_idx] := v_def_cls_surv[v_cls_idx] + v_surv_d;
          v_def_cls_wounded[v_cls_idx] := v_def_cls_wounded[v_cls_idx] + v_wounded_add;
          v_def_cls_dead[v_cls_idx] := v_def_cls_dead[v_cls_idx] + v_dead_d;

          v_hero_meta := public._resolve_hero_for_unit_class(v_target.owner_user_id, v_def_stack.unit_type, NULL, true);
          v_sq_obj := jsonb_build_object('unit_type', v_def_stack.unit_type, 'tier', v_def_stack.tier, 'sent', v_def_stack.ready_count, 'survived', v_surv_d, 'wounded', v_wounded_add, 'dead', v_dead_d, 'kills', 0);
          IF v_hero_meta IS NOT NULL THEN
            v_sq_obj := v_sq_obj || v_hero_meta;
          END IF;
          v_def_squads := v_def_squads || jsonb_build_array(v_sq_obj);
        END;
      END LOOP;

    -- Case 2: Occupied Resource Tile PvP Field Raid
    ELSIF v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
          AND v_occ_march.id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_occ_march.owner_user_id OR p.user_id = v_occ_march.owner_user_id LIMIT 1;

      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
      LOOP
        v_ut := v_entry->>'unit_type';
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_def_sent := v_def_sent + v_cnt;
        IF v_cnt > v_def_max_cnt THEN v_def_max_cnt := v_cnt; v_def_dominant_type := v_ut; END IF;
        v_def_power := v_def_power + (v_st.power::numeric * v_cnt);

        DECLARE
          v_da_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_attack_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_attack_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0);
          v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_defense_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_defense_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
          v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_vitality_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_speed_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_speed_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_evasion_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_evasion_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_da_bps::numeric / 10000.0);
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_dd_bps::numeric / 10000.0);
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_dv_bps::numeric / 10000.0);
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_ds_bps::numeric / 10000.0);
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_de_bps::numeric / 10000.0);
        END;
      END LOOP;

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 12.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_def_eff_atk::double precision / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker'; v_att_first_mult := 1.08; v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender'; v_att_first_mult := 0.94; v_def_first_mult := 1.08;
      END IF;

      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_att_avg_eva / GREATEST(1.0, v_att_avg_eva + v_def_avg_spd * 1.45)) * 0.65));

      v_att_volley := (v_att_eff_atk * public.compute_counter_multiplier(v_att_dominant_type, v_def_dominant_type) * v_att_atk_vs_def::numeric * v_att_first_mult::numeric * (1.0 - v_def_dodge_pct)::numeric);
      v_def_volley := (v_def_eff_atk * public.compute_counter_multiplier(v_def_dominant_type, v_att_dominant_type) * v_def_atk_vs_def::numeric * v_def_first_mult::numeric * (1.0 - v_att_dodge_pct)::numeric);

      v_att_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_def_volley::double precision / GREATEST(100.0, v_att_eff_vit::double precision * 1.35)) * 0.42));
      v_def_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_att_volley::double precision / GREATEST(100.0, v_def_eff_vit::double precision * 1.35)) * 0.42));

      IF v_att_volley >= v_def_volley THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(v_att_loss_ratio, 0.35);
        v_def_loss_ratio := GREATEST(v_def_loss_ratio, 0.28);
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := GREATEST(v_att_loss_ratio, 0.30);
        v_def_loss_ratio := LEAST(v_def_loss_ratio, 0.25);
      END IF;

      v_def_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      SELECT COALESCE(ROUND((100 + COALESCE(d.emergency_center_level, 1) * 120)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int, 220)
      INTO v_def_hosp_cap FROM public.player_city_defenses d WHERE d.user_id = v_occ_march.owner_user_id;
      v_def_hosp_cap := COALESCE(v_def_hosp_cap, 220);
      SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_def_hosp_used FROM public.player_units WHERE user_id = v_occ_march.owner_user_id;

      v_def_surviving := '[]'::jsonb;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
      LOOP
        v_ut := v_entry->>'unit_type';
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_cls_idx := CASE v_ut WHEN 'guards' THEN 1 WHEN 'hackers' THEN 2 WHEN 'media' THEN 3 ELSE 4 END;

        DECLARE
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0);
          v_eff_dl double precision := v_def_loss_ratio / (1.0 + v_dhp::double precision / 10000.0);
          v_lost_d int := LEAST(v_cnt, FLOOR(v_cnt * v_eff_dl)::int);
          v_surv_d int := GREATEST(0, v_cnt - v_lost_d);
          v_w_room int := GREATEST(0, v_def_hosp_cap - v_def_hosp_used);
          v_w int := LEAST(FLOOR(v_lost_d * 0.65)::int, v_w_room);
          v_d int := GREATEST(0, v_lost_d - v_w);
        BEGIN
          v_def_hosp_used := v_def_hosp_used + v_w;
          v_def_wounded := v_def_wounded + v_w;
          v_def_dead := v_def_dead + v_d;
          v_def_survived := v_def_survived + v_surv_d;
          v_def_power_lost := v_def_power_lost + (v_st.power::bigint * v_lost_d);

          v_def_cls_sent[v_cls_idx] := v_def_cls_sent[v_cls_idx] + v_cnt;
          v_def_cls_surv[v_cls_idx] := v_def_cls_surv[v_cls_idx] + v_surv_d;
          v_def_cls_wounded[v_cls_idx] := v_def_cls_wounded[v_cls_idx] + v_w;
          v_def_cls_dead[v_cls_idx] := v_def_cls_dead[v_cls_idx] + v_d;

          v_hero_meta := public._resolve_hero_for_unit_class(v_occ_march.owner_user_id, v_ut, v_occ_march.hero_keys, false);
          v_sq_obj := jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_surv_d, 'wounded', v_w, 'dead', v_d, 'kills', 0);
          IF v_hero_meta IS NOT NULL THEN
            v_sq_obj := v_sq_obj || v_hero_meta;
          END IF;
          v_def_squads := v_def_squads || jsonb_build_array(v_sq_obj);

          UPDATE public.player_units
          SET marching_count = GREATEST(0, marching_count - v_lost_d),
              wounded_count = wounded_count + v_w,
              updated_at = v_now
          WHERE user_id = v_occ_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

          IF v_surv_d > 0 THEN
            v_def_surviving := v_def_surviving || jsonb_build_array(
              jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_surv_d)
            );
          END IF;
        END;
      END LOOP;

      IF v_outcome = 'victory' THEN
        v_gather_amt := LEAST(
          GREATEST(0::bigint, COALESCE(v_occ_march.target_resource_cap, 0)),
          GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)),
          GREATEST(0::bigint, FLOOR(EXTRACT(EPOCH FROM (v_now - COALESCE(v_occ_march.gathering_started_at, v_now))) * COALESCE(v_occ_march.gather_rate_per_sec, 0))::bigint)
        );
        v_def_keep := FLOOR(v_gather_amt::numeric * 0.5)::bigint;
        v_plunder := LEAST(v_att_load, GREATEST(0::bigint, v_gather_amt - v_def_keep));

        IF v_target.tile_type = 'farmland' THEN v_loot_food := v_plunder;
        ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_plunder;
        ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_plunder;
        ELSE v_loot_cash := v_plunder;
        END IF;

        UPDATE public.world_map_tiles
        SET resource_remaining = GREATEST(0, resource_remaining - (v_def_keep + v_plunder)),
            occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL,
            occupying_alliance_tag = NULL, occupying_ends_at = NULL, updated_at = v_now
        WHERE x = v_target.x AND y = v_target.y;

        v_return_secs := GREATEST(5, LEAST(600, ROUND((GREATEST(1.0, sqrt(power(v_occ_march.target_x - v_occ_march.origin_x, 2) + power(v_occ_march.target_y - v_occ_march.origin_y, 2))) * 7) / (1.0 + ((COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
        UPDATE public.world_marches
        SET status = 'returning',
            arrives_at = v_now,
            returns_at = v_now + make_interval(secs => v_return_secs),
            units = v_def_surviving,
            loot_cash = CASE WHEN v_target.tile_type = 'power_plant' THEN v_def_keep ELSE 0 END,
            loot_food = CASE WHEN v_target.tile_type = 'farmland' THEN v_def_keep ELSE 0 END,
            loot_iron = CASE WHEN v_target.tile_type = 'mineral_mine' THEN v_def_keep ELSE 0 END,
            loot_oil = CASE WHEN v_target.tile_type = 'oil_well' THEN v_def_keep ELSE 0 END
        WHERE id = v_occ_march.id;
      ELSE
        IF v_def_survived > 0 THEN
          UPDATE public.world_marches SET units = v_def_surviving WHERE id = v_occ_march.id;
        ELSE
          UPDATE public.world_map_tiles
          SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
          WHERE x = v_target.x AND y = v_target.y;
          UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
        END IF;
      END IF;

    -- Case 3: NPC Rebel Camp Lv.1-30 / PvE Firm / Global Exchange / Empty Node
    ELSE
      v_def_power := CASE
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        WHEN v_target.tile_type = 'rebel_camp' THEN GREATEST(400, (250 * v_target.level + 95 * v_target.level * v_target.level))
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;
      v_def_eff_atk := v_def_power * 0.55;
      v_def_eff_def := v_def_power * 0.65;
      v_def_eff_vit := v_def_power * 1.40;
      v_def_sent := GREATEST(10, (v_def_power / 12)::int);
      v_def_avg_spd := CASE WHEN v_target.tile_type = 'rebel_camp' THEN (14.0 + v_target.level * 0.4) ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_target.tile_type = 'rebel_camp' THEN (8.0 + v_target.level * 0.3) ELSE 10.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_volley := v_att_eff_atk * v_att_atk_vs_def::numeric * (1.0 - v_def_dodge_pct)::numeric;

      IF v_att_power >= v_def_power OR v_att_volley >= v_def_eff_def THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(0.25, GREATEST(0.04, (v_def_power::double precision / GREATEST(1.0, v_att_power::double precision)) * 0.16));
        v_def_wounded := FLOOR(v_def_sent * 0.35)::int;
        v_def_dead := GREATEST(1, v_def_sent - v_def_wounded);
        v_def_survived := 0;
        v_def_power_lost := ROUND(v_def_power)::bigint;

        IF v_target.tile_type = 'rebel_camp' THEN
          v_gather_amt := LEAST(v_att_load, (2000::bigint + v_target.level::bigint * 1800::bigint));
          v_loot_cash := FLOOR(v_gather_amt::numeric * 0.40::numeric)::bigint;
          v_loot_food := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_iron := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_oil := GREATEST(0::bigint, v_gather_amt - v_loot_cash - v_loot_food - v_loot_iron);

          v_xp_gain := 40 + (v_target.level * 25);
          v_hero_xp_gain := (30 + (v_target.level * 20))::bigint;
          v_new_xp := COALESCE(NULLIF(v_att_profile->>'commander_xp', '')::bigint, 0) + v_xp_gain;
          v_new_cmd_lvl := GREATEST(1, COALESCE(NULLIF(v_att_profile->>'commander_level', '')::int, 1));
          WHILE v_new_xp >= (v_new_cmd_lvl::bigint * 100) AND v_new_cmd_lvl < 100 LOOP
            v_new_xp := v_new_xp - (v_new_cmd_lvl::bigint * 100);
            v_new_cmd_lvl := v_new_cmd_lvl + 1;
          END LOOP;

          UPDATE public.player_profiles
          SET max_rebel_level_defeated = GREATEST(COALESCE(max_rebel_level_defeated, 0), v_target.level),
              commander_xp = v_new_xp,
              commander_level = v_new_cmd_lvl
          WHERE id = v_march.owner_user_id OR user_id = v_march.owner_user_id;

          -- Award Hero XP to participating March Heroes
          IF v_march.hero_keys IS NOT NULL AND jsonb_typeof(v_march.hero_keys) = 'array' THEN
            FOR v_hkey IN SELECT jsonb_array_elements_text(v_march.hero_keys) LOOP
              PERFORM public.award_hero_xp_locked(v_march.owner_user_id, v_hkey, v_hero_xp_gain);
            END LOOP;
          END IF;

          INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
          VALUES
            (v_march.owner_user_id, 'speedup_5m', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END, v_now),
            (v_march.owner_user_id, 'hero_xp_book_small', CASE WHEN v_target.level >= 10 THEN 2 ELSE 1 END, v_now)
          ON CONFLICT (user_id, item_key) DO UPDATE SET
            quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
            updated_at = v_now;

          IF v_target.level >= 3 THEN
            INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
            VALUES (v_march.owner_user_id, 'hero_shard_generic', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END, v_now)
            ON CONFLICT (user_id, item_key) DO UPDATE SET
              quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
              updated_at = v_now;
          END IF;

          v_drop_crystal := NULL;
          IF v_target.level >= 15 THEN
            v_drop_crystal := CASE WHEN (v_target.level % 2) = 0 THEN 'crystal_red_lv2' ELSE 'crystal_blue_lv2' END;
          ELSIF v_target.level >= 5 THEN
            v_drop_crystal := v_crystal_keys[1 + ((v_target.x + v_target.y + v_target.level) % 4)];
          END IF;

          IF v_drop_crystal IS NOT NULL THEN
            INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
            VALUES (v_march.owner_user_id, v_drop_crystal, 1, v_now)
            ON CONFLICT (user_id, item_key) DO UPDATE SET
              quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
              updated_at = v_now;
          END IF;

          v_rebel_rewards := jsonb_build_object(
            'rebel_level', v_target.level,
            'commander_xp', v_xp_gain,
            'hero_xp', CASE WHEN jsonb_array_length(COALESCE(v_march.hero_keys, '[]'::jsonb)) > 0 THEN v_hero_xp_gain ELSE 0 END,
            'speedup_5m', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END,
            'hero_xp_book_small', CASE WHEN v_target.level >= 10 THEN 2 ELSE 1 END,
            'hero_shard_generic', CASE WHEN v_target.level >= 15 THEN 2 WHEN v_target.level >= 3 THEN 1 ELSE 0 END,
            'crystal_key', v_drop_crystal
          );
        ELSE
          v_gather_amt := LEAST(v_att_load, (v_target.level::bigint * 2500));
          v_loot_cash := FLOOR(v_gather_amt::numeric * 0.50::numeric)::bigint;
          v_loot_food := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_iron := FLOOR(v_gather_amt::numeric * 0.15::numeric)::bigint;
          v_loot_oil := GREATEST(0::bigint, v_gather_amt - v_loot_cash - v_loot_food - v_loot_iron);
          IF v_target.tile_type = 'global_exchange' THEN
            UPDATE public.world_map_tiles
            SET owner_user_id = v_march.owner_user_id, owner_name = v_march.owner_name,
                occupant_title = 'ملك المال', updated_at = v_now
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.42;
        v_def_wounded := FLOOR(v_def_sent * 0.12)::int;
        v_def_dead := FLOOR(v_def_sent * 0.08)::int;
        v_def_survived := GREATEST(0, v_def_sent - v_def_wounded - v_def_dead);
        v_def_power_lost := FLOOR(v_def_power * 0.20)::bigint;
      END IF;
      v_def_cls_sent[1] := v_def_sent;
      v_def_cls_surv[1] := v_def_survived;
      v_def_cls_wounded[1] := v_def_wounded;
      v_def_cls_dead[1] := v_def_dead;
    END IF;

    -- Apply attacker casualties with hospital cap check & update player_units
    v_att_hosp_bps := COALESCE(NULLIF(v_att_sci->>'sup_hospital_cap_bps', '')::int, 0);
    SELECT COALESCE(ROUND((100 + COALESCE(d.emergency_center_level, 1) * 120)::numeric * (1.0 + v_att_hosp_bps::numeric / 10000.0))::int, 220)
    INTO v_att_hosp_cap FROM public.player_city_defenses d WHERE d.user_id = v_march.owner_user_id;
    v_att_hosp_cap := COALESCE(v_att_hosp_cap, 220);

    SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_att_hosp_used FROM public.player_units WHERE user_id = v_march.owner_user_id;

    v_surviving := '[]'::jsonb;
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_cls_idx := CASE v_ut WHEN 'guards' THEN 1 WHEN 'hackers' THEN 2 WHEN 'media' THEN 3 ELSE 4 END;

      DECLARE
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0);
        v_eff_att_loss double precision := v_att_loss_ratio / (1.0 + v_att_hp_bps::double precision / 10000.0);
        v_lost int := LEAST(v_cnt, FLOOR(v_cnt * v_eff_att_loss)::int);
        v_rem int := GREATEST(0, v_cnt - v_lost);
        v_w_room int := GREATEST(0, v_att_hosp_cap - v_att_hosp_used);
        v_w int := LEAST(FLOOR(v_lost * 0.65)::int, v_w_room);
        v_d int := GREATEST(0, v_lost - v_w);
      BEGIN
        v_att_hosp_used := v_att_hosp_used + v_w;
        v_att_wounded := v_att_wounded + v_w;
        v_att_dead := v_att_dead + v_d;
        v_att_survived := v_att_survived + v_rem;
        v_att_power_lost := v_att_power_lost + (v_st.power::bigint * v_lost);

        v_att_cls_sent[v_cls_idx] := v_att_cls_sent[v_cls_idx] + v_cnt;
        v_att_cls_surv[v_cls_idx] := v_att_cls_surv[v_cls_idx] + v_rem;
        v_att_cls_wounded[v_cls_idx] := v_att_cls_wounded[v_cls_idx] + v_w;
        v_att_cls_dead[v_cls_idx] := v_att_cls_dead[v_cls_idx] + v_d;

        v_hero_meta := public._resolve_hero_for_unit_class(v_march.owner_user_id, v_ut, v_march.hero_keys, false);
        v_sq_obj := jsonb_build_object(
          'unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_rem, 'wounded', v_w, 'dead', v_d,
          'kills', CASE WHEN v_att_sent > 0 THEN ROUND((v_def_wounded + v_def_dead)::numeric * (v_cnt::numeric / v_att_sent::numeric))::int ELSE 0 END
        );
        IF v_hero_meta IS NOT NULL THEN
          v_sq_obj := v_sq_obj || v_hero_meta;
        END IF;
        v_att_squads := v_att_squads || jsonb_build_array(v_sq_obj);

        UPDATE public.player_units
        SET marching_count = GREATEST(0, marching_count - v_lost),
            wounded_count = wounded_count + v_w,
            updated_at = v_now
        WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

        IF v_rem > 0 THEN
          v_surviving := v_surviving || jsonb_build_array(jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_rem));
        END IF;
      END;
    END LOOP;

    FOR i IN 1..4 LOOP
      v_att_classes := v_att_classes || jsonb_build_array(jsonb_build_object('unit_type', v_cls_names[i], 'sent', v_att_cls_sent[i], 'survived', v_att_cls_surv[i], 'wounded', v_att_cls_wounded[i], 'dead', v_att_cls_dead[i]));
      v_def_classes := v_def_classes || jsonb_build_array(jsonb_build_object('unit_type', v_cls_names[i], 'sent', v_def_cls_sent[i], 'survived', v_def_cls_surv[i], 'wounded', v_def_cls_wounded[i], 'dead', v_def_cls_dead[i]));
    END LOOP;

    v_att_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'guards_attack_bps', COALESCE(NULLIF(v_att_sci->>'guards_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'guards_attack_bps', '')::int, 0),
      'guards_defense_bps', COALESCE(NULLIF(v_att_sci->>'guards_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'guards_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_guards_defense_bps', '')::int, 0),
      'guards_vitality_bps', COALESCE(NULLIF(v_att_sci->>'guards_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'guards_vitality_bps', '')::int, 0),
      'hackers_attack_bps', COALESCE(NULLIF(v_att_sci->>'hackers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'hackers_attack_bps', '')::int, 0),
      'hackers_defense_bps', COALESCE(NULLIF(v_att_sci->>'hackers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'hackers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_hackers_defense_bps', '')::int, 0),
      'hackers_vitality_bps', COALESCE(NULLIF(v_att_sci->>'hackers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'hackers_vitality_bps', '')::int, 0),
      'media_attack_bps', COALESCE(NULLIF(v_att_sci->>'media_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'media_attack_bps', '')::int, 0),
      'media_defense_bps', COALESCE(NULLIF(v_att_sci->>'media_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'media_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_media_defense_bps', '')::int, 0),
      'media_vitality_bps', COALESCE(NULLIF(v_att_sci->>'media_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'media_vitality_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_att_sci->>'cargo_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_att_sci->>'cargo_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_att_sci->>'cargo_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_vitality_bps', '')::int, 0),
      'siege_attack_bps', COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0)
    );

    v_def_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'guards_attack_bps', COALESCE(NULLIF(v_def_sci->>'guards_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'guards_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_guards_attack_bps', '')::int, 0),
      'guards_defense_bps', COALESCE(NULLIF(v_def_sci->>'guards_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'guards_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_guards_defense_bps', '')::int, 0),
      'guards_vitality_bps', COALESCE(NULLIF(v_def_sci->>'guards_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'guards_vitality_bps', '')::int, 0),
      'hackers_attack_bps', COALESCE(NULLIF(v_def_sci->>'hackers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'hackers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_hackers_attack_bps', '')::int, 0),
      'hackers_defense_bps', COALESCE(NULLIF(v_def_sci->>'hackers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'hackers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_hackers_defense_bps', '')::int, 0),
      'hackers_vitality_bps', COALESCE(NULLIF(v_def_sci->>'hackers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'hackers_vitality_bps', '')::int, 0),
      'media_attack_bps', COALESCE(NULLIF(v_def_sci->>'media_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'media_attack_bps', '')::int, 0),
      'media_defense_bps', COALESCE(NULLIF(v_def_sci->>'media_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'media_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_media_defense_bps', '')::int, 0),
      'media_vitality_bps', COALESCE(NULLIF(v_def_sci->>'media_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'media_vitality_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_def_sci->>'cargo_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_def_sci->>'cargo_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_def_sci->>'cargo_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_vitality_bps', '')::int, 0)
    );

    v_details := jsonb_build_object(
      'kingdom_code', 'K1',
      'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
      'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
      'attacker_avatar_id', COALESCE(NULLIF(v_att_profile->>'avatar_id', ''), 'exec_gold'),
      'defender_avatar_id', COALESCE(NULLIF(v_def_profile->>'avatar_id', ''), 'exec_gold'),
      'attacker_power_before', ROUND(v_att_power)::bigint,
      'attacker_power_lost', v_att_power_lost,
      'defender_power_before', ROUND(v_def_power)::bigint,
      'defender_power_lost', v_def_power_lost,
      'attacker_totals', jsonb_build_object('sent', v_att_sent, 'survived', v_att_survived, 'wounded', v_att_wounded, 'dead', v_att_dead, 'kills', v_def_wounded + v_def_dead, 'traps_lost', 0, 'wall_level', 0),
      'defender_totals', jsonb_build_object('sent', v_def_sent, 'survived', v_def_survived, 'wounded', v_def_wounded, 'dead', v_def_dead, 'kills', v_att_wounded + v_att_dead, 'traps_lost', v_traps_lost, 'wall_level', COALESCE(v_def_defense.wall_level, 0)),
      'attacker_buffs', v_att_buffs,
      'defender_buffs', v_def_buffs,
      'attacker_classes', v_att_classes,
      'defender_classes', v_def_classes,
      'attacker_squads', v_att_squads,
      'defender_squads', v_def_squads,
      'combat_highlights', jsonb_build_object(
        'first_strike_side', v_first_strike_side,
        'avg_attacker_speed', ROUND(v_att_avg_spd::numeric, 1),
        'avg_defender_speed', ROUND(v_def_avg_spd::numeric, 1),
        'avg_attacker_evasion', ROUND(v_att_avg_eva::numeric, 1),
        'avg_defender_evasion', ROUND(v_def_avg_eva::numeric, 1),
        'avg_dodge_pct', ROUND((v_def_dodge_pct * 100)::numeric, 1),
        'rounds_fought', 3
      )
    );

    IF v_rebel_rewards IS NOT NULL THEN
      v_details := v_details || jsonb_build_object('rebel_rewards', v_rebel_rewards);
    END IF;

    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_details := v_details || jsonb_build_object('viewer_side', 'defender');
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil,
        attacker_losses, defender_losses, traps_triggered, details
      )
      VALUES (
        v_target.owner_user_id, 'defense',
        'تقرير دفاع عن المقر ضد ' || v_march.owner_name,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, v_traps_triggered, v_def_details
      );
    ELSIF v_occ_march.id IS NOT NULL THEN
      v_def_details := v_details || jsonb_build_object('viewer_side', 'defender');
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil,
        attacker_losses, defender_losses, traps_triggered, details
      )
      VALUES (
        v_occ_march.owner_user_id, 'defense',
        'دفاع عن نقطة الجمع ضد ' || v_march.owner_name,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_occ_march.owner_name,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, 0, v_def_details
      );
    END IF;

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, loot_food, loot_iron, loot_oil,
      attacker_losses, defender_losses, traps_triggered, details
    )
    VALUES (
      v_march.owner_user_id,
      CASE WHEN v_march.march_type = 'rally' THEN 'rally' ELSE 'attack' END,
      CASE
        WHEN v_target.tile_type = 'rebel_camp' THEN 'تقرير معركة متمردين Lv.' || v_target.level::text
        WHEN v_march.march_type = 'rally' THEN 'تقرير حشد: ' || v_march.target_label
        ELSE 'تقرير هجوم: ' || v_march.target_label
      END,
      v_march.target_x, v_march.target_y,
      v_march.owner_name,
      COALESCE(v_occ_march.owner_name, v_march.target_label),
      v_outcome,
      v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
      v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, v_traps_triggered,
      v_details || jsonb_build_object('viewer_side', 'attacker')
    );

    UPDATE public.world_marches
    SET status = 'returning',
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil,
        units = v_surviving
    WHERE id = v_march.id;
    IF v_march.rally_id IS NOT NULL THEN
      UPDATE public.world_rallies SET status = 'completed' WHERE id = v_march.rally_id;
    END IF;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 3. Complete returning marches & credit resources
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'returning' AND returns_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      UPDATE public.player_units
      SET marching_count = GREATEST(0, marching_count - v_cnt),
          ready_count = ready_count + v_cnt,
          updated_at = v_now
      WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;
    END LOOP;

    IF (COALESCE(v_march.loot_cash, 0) + COALESCE(v_march.loot_food, 0) + COALESCE(v_march.loot_iron, 0) + COALESCE(v_march.loot_oil, 0)) > 0 THEN
      UPDATE public.player_profiles
      SET cash = cash + COALESCE(v_march.loot_cash, 0),
          food = food + COALESCE(v_march.loot_food, 0),
          iron = iron + COALESCE(v_march.loot_iron, 0),
          oil = oil + COALESCE(v_march.loot_oil, 0)
      WHERE id = v_march.owner_user_id OR user_id = v_march.owner_user_id;
    END IF;

    UPDATE public.world_marches SET status = 'completed' WHERE id = v_march.id;
    PERFORM public.recalculate_player_power_score(v_march.owner_user_id);
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'resolved_count', v_resolved_count, 'server_now_utc', v_now);
END;
$$;

-- 12. Explicit Security Grants for All Step 6.4 Functions
REVOKE ALL ON FUNCTION public.compute_hero_xp_to_next(int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_hero_xp_to_next(int) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_hero_star_cost(int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_hero_star_cost(int) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_player_max_march_heroes(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_player_max_march_heroes(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.ensure_player_heroes_locked(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ensure_player_heroes_locked(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.award_hero_xp_locked(uuid, text, bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.award_hero_xp_locked(uuid, text, bigint) TO authenticated;

REVOKE ALL ON FUNCTION public._build_heroes_payload_locked(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._build_heroes_payload_locked(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_heroes_combat_bonuses(uuid, jsonb, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_heroes_combat_bonuses(uuid, jsonb, boolean) TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_heroes() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_heroes() TO authenticated;

REVOKE ALL ON FUNCTION public.recruit_or_star_up_hero(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recruit_or_star_up_hero(text, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.grant_hero_xp(text, text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.grant_hero_xp(text, text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.assign_garrison_heroes(text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_garrison_heroes(text[]) TO authenticated;

REVOKE ALL ON FUNCTION public.use_bag_item(text, int, text, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.use_bag_item(text, int, text, uuid, text) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_crystal_bonus_bps(text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_crystal_bonus_bps(text, int) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_gear_stats(text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_gear_stats(text, int) TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_gear_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_gear_bonuses(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_combat_gear_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_combat_gear_bonuses(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.recalculate_player_power_score(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public._ensure_all_16_gear_slots_locked(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._ensure_all_16_gear_slots_locked(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.initialize_player_gear() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.initialize_player_gear() TO authenticated;

REVOKE ALL ON FUNCTION public.upgrade_executive_gear(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.upgrade_executive_gear(text, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.switch_gear_loadout(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.switch_gear_loadout(text) TO authenticated;

REVOKE ALL ON FUNCTION public.socket_gear_crystal(text, text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.socket_gear_crystal(text, text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.unsocket_gear_crystal(text, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.unsocket_gear_crystal(text, text, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.merge_crystals(text, int, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.merge_crystals(text, int, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.start_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public._resolve_hero_for_unit_class(uuid, text, jsonb, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._resolve_hero_for_unit_class(uuid, text, jsonb, boolean) TO authenticated;

REVOKE ALL ON FUNCTION public.resolve_due_marches() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;
