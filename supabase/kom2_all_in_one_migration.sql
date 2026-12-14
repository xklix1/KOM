-- =============================================================================
-- Kings of Money (KOM) 2.0 — Combined All-in-One Migration (Steps 6.1 -> 6.4 + 6.5 Fix)
-- Execute ONCE in Supabase SQL Editor. Covers:
--   1) Step 6.1: 3-Island City, 4 Military Barracks, VIP 1-15, Bag & Speedups
--   2) Step 6.2: 4 Troop Classes, 5 Combat Stats, Combat Engine & Battle Reports
--   3) Step 6.3: 5-Branch Research (with <=100-arg JSONB split fix), World Map & Rebels
--   4) Step 6.4: 8 Heroes, Dual Gear (2x8 = 16 Slots) & 4-Socket Crystals
--   5) Step 6.5: RPC 100-Arg Hotfix (Research Bonus Split)
--   6) Step 6.6: Military Units, Snipers, War Machines, Traps & Heroes Overhaul
-- =============================================================================

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- BEGIN SECTION: 20261125_step6_1_kom2_city_hud_vip_bag.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- ============================================================================
-- Kings of Money (KOM) - Step 6.1 (KOM 2.0 Milestone 1)
-- 3-Island City & 4 Military Barracks + VIP 1-15 + Bag Inventory + Speedups
-- 100% Idempotent & Server-Authoritative with Row Locks & UUID v4 Idempotency
-- ============================================================================

-- 1. Extend player_profiles with VIP 1-15, Bag starter flag, Commander XP & Stamina
ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS vip_level int NOT NULL DEFAULT 1 CHECK (vip_level BETWEEN 1 AND 15),
  ADD COLUMN IF NOT EXISTS vip_points bigint NOT NULL DEFAULT 0 CHECK (vip_points >= 0),
  ADD COLUMN IF NOT EXISTS vip_login_streak int NOT NULL DEFAULT 0 CHECK (vip_login_streak >= 0),
  ADD COLUMN IF NOT EXISTS vip_last_daily_claim_date date NULL,
  ADD COLUMN IF NOT EXISTS vip_last_chest_claim_date date NULL,
  ADD COLUMN IF NOT EXISTS bag_welcome_granted boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS commander_level int NOT NULL DEFAULT 1 CHECK (commander_level >= 1),
  ADD COLUMN IF NOT EXISTS commander_xp bigint NOT NULL DEFAULT 0 CHECK (commander_xp >= 0),
  ADD COLUMN IF NOT EXISTS stamina int NOT NULL DEFAULT 120 CHECK (stamina BETWEEN 0 AND 999),
  ADD COLUMN IF NOT EXISTS stamina_max int NOT NULL DEFAULT 120 CHECK (stamina_max >= 120),
  ADD COLUMN IF NOT EXISTS stamina_updated_at timestamptz NOT NULL DEFAULT timezone('utc', now());

-- 2. VIP 1-15 Configuration Table & Helpers
CREATE TABLE IF NOT EXISTS public.vip_tier_configs (
  vip_level int PRIMARY KEY CHECK (vip_level BETWEEN 1 AND 15),
  required_points bigint NOT NULL CHECK (required_points >= 0),
  build_speed_bps int NOT NULL DEFAULT 0,
  gather_speed_bps int NOT NULL DEFAULT 0,
  resource_prod_bps int NOT NULL DEFAULT 0,
  free_speedup_minutes int NOT NULL DEFAULT 5,
  extra_march_slots int NOT NULL DEFAULT 0,
  daily_chest_cash bigint NOT NULL DEFAULT 2000,
  daily_chest_bullion int NOT NULL DEFAULT 5,
  daily_chest_speedup_key text NOT NULL DEFAULT 'speedup_5m',
  daily_chest_speedup_qty int NOT NULL DEFAULT 1
);

ALTER TABLE public.vip_tier_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'vip_tier_configs' AND policyname = 'vip_tier_configs_select_auth'
  ) THEN
    CREATE POLICY vip_tier_configs_select_auth
      ON public.vip_tier_configs
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.vip_tier_configs TO authenticated;

INSERT INTO public.vip_tier_configs (
  vip_level, required_points, build_speed_bps, gather_speed_bps, resource_prod_bps,
  free_speedup_minutes, extra_march_slots, daily_chest_cash, daily_chest_bullion,
  daily_chest_speedup_key, daily_chest_speedup_qty
) VALUES
  (1,  0,      200,  200,  300,  5,  0, 2000,   5,   'speedup_5m',  1),
  (2,  200,    400,  400,  500,  7,  0, 3500,   8,   'speedup_5m',  2),
  (3,  600,    600,  600,  700,  10, 0, 5500,   10,  'speedup_5m',  2),
  (4,  1200,   800,  800,  900,  12, 0, 8000,   12,  'speedup_15m', 1),
  (5,  2200,   1000, 1000, 1100, 15, 0, 12000,  15,  'speedup_15m', 2),
  (6,  3800,   1200, 1200, 1300, 18, 1, 18000,  18,  'speedup_15m', 2),
  (7,  6500,   1400, 1400, 1500, 20, 1, 25000,  22,  'speedup_15m', 3),
  (8,  11000,  1500, 1500, 1700, 24, 1, 35000,  26,  'speedup_60m', 1),
  (9,  18000,  1700, 1700, 1900, 28, 1, 50000,  32,  'speedup_60m', 1),
  (10, 30000,  1800, 1800, 2100, 32, 1, 70000,  40,  'speedup_60m', 2),
  (11, 50000,  2000, 2000, 2300, 36, 1, 95000,  48,  'speedup_60m', 2),
  (12, 80000,  2100, 2100, 2500, 42, 2, 130000, 60,  'speedup_60m', 3),
  (13, 120000, 2200, 2200, 2700, 48, 2, 175000, 75,  'speedup_3h',  1),
  (14, 180000, 2400, 2400, 2800, 54, 2, 240000, 90,  'speedup_3h',  1),
  (15, 250000, 2500, 2500, 3000, 60, 2, 350000, 120, 'speedup_3h',  2)
ON CONFLICT (vip_level) DO UPDATE SET
  required_points = EXCLUDED.required_points,
  build_speed_bps = EXCLUDED.build_speed_bps,
  gather_speed_bps = EXCLUDED.gather_speed_bps,
  resource_prod_bps = EXCLUDED.resource_prod_bps,
  free_speedup_minutes = EXCLUDED.free_speedup_minutes,
  extra_march_slots = EXCLUDED.extra_march_slots,
  daily_chest_cash = EXCLUDED.daily_chest_cash,
  daily_chest_bullion = EXCLUDED.daily_chest_bullion,
  daily_chest_speedup_key = EXCLUDED.daily_chest_speedup_key,
  daily_chest_speedup_qty = EXCLUDED.daily_chest_speedup_qty;

CREATE OR REPLACE FUNCTION public.compute_vip_level_for_points(
  p_points bigint
)
RETURNS int
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(
    (
      SELECT MAX(c.vip_level)
      FROM public.vip_tier_configs c
      WHERE c.required_points <= GREATEST(0, COALESCE(p_points, 0))
    ),
    1
  );
$$;

CREATE OR REPLACE FUNCTION public.get_player_vip_bonuses(
  p_user_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_vip_level int := 1;
  v_vip_points bigint := 0;
  v_cfg public.vip_tier_configs%ROWTYPE;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN jsonb_build_object(
      'vip_level', 1,
      'vip_points', 0,
      'build_speed_bps', 200,
      'gather_speed_bps', 200,
      'resource_prod_bps', 300,
      'free_speedup_minutes', 5,
      'extra_march_slots', 0
    );
  END IF;

  SELECT
    GREATEST(1, LEAST(15, COALESCE(p.vip_level, 1))),
    GREATEST(0, COALESCE(p.vip_points, 0))
  INTO v_vip_level, v_vip_points
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  v_vip_level := GREATEST(COALESCE(v_vip_level, 1), public.compute_vip_level_for_points(v_vip_points));

  SELECT * INTO v_cfg
  FROM public.vip_tier_configs
  WHERE vip_level = v_vip_level;

  RETURN jsonb_build_object(
    'vip_level', COALESCE(v_cfg.vip_level, 1),
    'vip_points', v_vip_points,
    'build_speed_bps', COALESCE(v_cfg.build_speed_bps, 200),
    'gather_speed_bps', COALESCE(v_cfg.gather_speed_bps, 200),
    'resource_prod_bps', COALESCE(v_cfg.resource_prod_bps, 300),
    'free_speedup_minutes', COALESCE(v_cfg.free_speedup_minutes, 5),
    'extra_march_slots', COALESCE(v_cfg.extra_march_slots, 0)
  );
END;
$$;

-- 3. Bag Item Catalog & Player Bag Inventory (Strict RLS, Zero Client Writes)
CREATE TABLE IF NOT EXISTS public.bag_item_catalog (
  item_key text PRIMARY KEY,
  category text NOT NULL CHECK (category IN ('speedup', 'resource', 'shield', 'hero', 'crystal', 'vip')),
  name_ar text NOT NULL,
  name_en text NOT NULL,
  description_ar text NOT NULL,
  description_en text NOT NULL,
  effect_type text NOT NULL,
  effect_value bigint NOT NULL DEFAULT 0,
  rarity text NOT NULL DEFAULT 'common' CHECK (rarity IN ('common', 'rare', 'epic', 'legendary')),
  sort_order int NOT NULL DEFAULT 0,
  is_usable boolean NOT NULL DEFAULT true
);

ALTER TABLE public.bag_item_catalog ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'bag_item_catalog' AND policyname = 'bag_item_catalog_select_auth'
  ) THEN
    CREATE POLICY bag_item_catalog_select_auth
      ON public.bag_item_catalog
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.bag_item_catalog TO authenticated;

INSERT INTO public.bag_item_catalog (
  item_key, category, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, rarity, sort_order, is_usable
) VALUES
  ('speedup_5m', 'speedup', 'مسرّع 5 دقائق', '5m Speedup', 'يقلص وقت البناء أو البحث بمقدار 5 دقائق.', 'Reduces active build or research timer by 5 minutes.', 'speedup_seconds', 300, 'common', 10, true),
  ('speedup_15m', 'speedup', 'مسرّع 15 دقيقة', '15m Speedup', 'يقلص وقت البناء أو البحث بمقدار 15 دقيقة.', 'Reduces active build or research timer by 15 minutes.', 'speedup_seconds', 900, 'common', 11, true),
  ('speedup_60m', 'speedup', 'مسرّع ساعة', '60m Speedup', 'يقلص وقت البناء أو البحث بمقدار ساعة كاملة.', 'Reduces active build or research timer by 60 minutes.', 'speedup_seconds', 3600, 'rare', 12, true),
  ('speedup_3h', 'speedup', 'مسرّع 3 ساعات', '3h Speedup', 'يقلص وقت البناء أو البحث بمقدار 3 ساعات.', 'Reduces active build or research timer by 3 hours.', 'speedup_seconds', 10800, 'epic', 13, true),
  ('speedup_8h', 'speedup', 'مسرّع 8 ساعات', '8h Speedup', 'يقلص وقت البناء أو البحث بمقدار 8 ساعات.', 'Reduces active build or research timer by 8 hours.', 'speedup_seconds', 28800, 'legendary', 14, true),

  ('crate_cash_5k', 'resource', 'صندوق كاش (5,000)', 'Cash Crate (5K)', 'يمنح 5,000 كاش فوري لخزينة الشركة.', 'Grants 5,000 Cash directly to your treasury.', 'grant_cash', 5000, 'common', 20, true),
  ('crate_cash_25k', 'resource', 'حقيبة كاش (25,000)', 'Cash Vault (25K)', 'يمنح 25,000 كاش فوري لتسريع المشاريع.', 'Grants 25,000 Cash immediately.', 'grant_cash', 25000, 'rare', 21, true),
  ('crate_food_5k', 'resource', 'إمداد غذاء (5,000)', 'Food Crate (5K)', 'يمنح 5,000 غذاء لقوات المدينة.', 'Grants 5,000 Food reserves.', 'grant_food', 5000, 'common', 22, true),
  ('crate_food_25k', 'resource', 'قافلة غذاء (25,000)', 'Food Convoy (25K)', 'يمنح 25,000 غذاء لإعالة الجيوش الكبيرة.', 'Grants 25,000 Food reserves.', 'grant_food', 25000, 'rare', 23, true),
  ('crate_iron_5k', 'resource', 'شحنة حديد (5,000)', 'Iron Crate (5K)', 'يمنح 5,000 حديد للترقيات والتسليح.', 'Grants 5,000 Iron reserves.', 'grant_iron', 5000, 'common', 24, true),
  ('crate_iron_25k', 'resource', 'سبائك حديد (25,000)', 'Iron Shipment (25K)', 'يمنح 25,000 حديد للمنشآت المتقدمة.', 'Grants 25,000 Iron reserves.', 'grant_iron', 25000, 'rare', 25, true),
  ('crate_oil_2k', 'resource', 'برميل بترول (2,000)', 'Oil Drum (2K)', 'يمنح 2,000 بترول للمنشآت والطاقة.', 'Grants 2,000 Oil reserves.', 'grant_oil', 2000, 'common', 26, true),
  ('crate_oil_10k', 'resource', 'ناقلة بترول (10,000)', 'Oil Tanker (10K)', 'يمنح 10,000 بترول استراتيجي.', 'Grants 10,000 strategic Oil reserves.', 'grant_oil', 10000, 'epic', 27, true),

  ('shield_4h', 'shield', 'درع سلام 4 ساعات', '4h Peace Shield', 'يحمي مقر الشركة من الهجوم والاستطلاع لمدة 4 ساعات.', 'Protects your HQ from attacks and recon for 4 hours.', 'peace_shield_hours', 4, 'common', 30, true),
  ('shield_8h', 'shield', 'درع سلام 8 ساعات', '8h Peace Shield', 'يحمي مقر الشركة من الهجوم والاستطلاع لمدة 8 ساعات.', 'Protects your HQ from attacks and recon for 8 hours.', 'peace_shield_hours', 8, 'rare', 31, true),
  ('shield_24h', 'shield', 'درع سلام 24 ساعة', '24h Peace Shield', 'يحمي مقر الشركة حماية كاملة لمدة يوم كامل.', 'Protects your HQ with full shield coverage for 24 hours.', 'peace_shield_hours', 24, 'epic', 32, true),

  ('vip_points_100', 'vip', 'وسام VIP (+100 نقطة)', 'VIP Token (+100)', 'يضيف 100 نقطة VIP نحو ترقية المستوى الملكي.', 'Grants 100 VIP points toward the next VIP tier.', 'vip_points', 100, 'rare', 40, true),
  ('vip_points_500', 'vip', 'شارة VIP ذهبية (+500)', 'Golden VIP (+500)', 'يضيف 500 نقطة VIP نحو المزايا الملكية الدائمة.', 'Grants 500 VIP points toward permanent perks.', 'vip_points', 500, 'epic', 41, true),

  ('hero_xp_book_small', 'hero', 'كتاب خبرة قتالية (500)', 'Hero XP Manual (500)', 'يرفع خبرة الأبطال فور تفعيل قاعة الأبطال في المرحلة 4.', 'Grants 500 Hero XP once Heroes unlock in Milestone 4.', 'hero_xp_future', 500, 'common', 50, false),
  ('hero_xp_book_large', 'hero', 'مخطوطة القيادة (2,500)', 'Commander Tome (2.5K)', 'مخطوطة نادرة لتطوير مهارات الأبطال في المرحلة 4.', 'Rare XP tome for Heroes in Milestone 4.', 'hero_xp_future', 2500, 'epic', 51, false),
  ('crystal_pouch_lv1', 'crystal', 'حافظة كريستالات Lv.1', 'Crystal Pouch Lv.1', 'تحتوي على كريستالات تعزيز العتاد عند فتح الورشة في المرحلة 4.', 'Stores Lv.1 gear crystals unlocked in Milestone 4.', 'crystal_future', 1, 'rare', 60, false)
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

CREATE TABLE IF NOT EXISTS public.player_bag_items (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  item_key text NOT NULL REFERENCES public.bag_item_catalog(item_key) ON DELETE CASCADE,
  quantity int NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (user_id, item_key)
);

CREATE INDEX IF NOT EXISTS idx_player_bag_items_user
  ON public.player_bag_items (user_id);

ALTER TABLE public.player_bag_items ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'player_bag_items' AND policyname = 'player_bag_items_select_own'
  ) THEN
    CREATE POLICY player_bag_items_select_own
      ON public.player_bag_items
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_bag_items TO authenticated;

CREATE OR REPLACE FUNCTION public._grant_welcome_bag_locked(
  p_user_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_granted boolean := false;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN;
  END IF;

  SELECT COALESCE(p.bag_welcome_granted, false)
  INTO v_granted
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND OR v_granted THEN
    RETURN;
  END IF;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at) VALUES
    (p_user_id, 'speedup_5m', 5, v_now),
    (p_user_id, 'speedup_15m', 2, v_now),
    (p_user_id, 'speedup_60m', 1, v_now),
    (p_user_id, 'crate_cash_5k', 3, v_now),
    (p_user_id, 'crate_food_5k', 3, v_now),
    (p_user_id, 'crate_iron_5k', 2, v_now),
    (p_user_id, 'crate_oil_2k', 1, v_now),
    (p_user_id, 'shield_4h', 1, v_now),
    (p_user_id, 'vip_points_100', 1, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  UPDATE public.player_profiles
  SET bag_welcome_granted = true
  WHERE id = p_user_id OR user_id = p_user_id;
END;
$$;

-- 4. Integrate 4 Military Barracks into City Catalog, Backfill, Upgrade Quotes, & VIP Speedups
CREATE OR REPLACE FUNCTION public.get_building_unlock_hq_level(
  p_building_key text
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_building_key, '')))
    WHEN 'parent_hq' THEN 1
    WHEN 'kiosk' THEN 1
    WHEN 'coffee_cart' THEN 1
    WHEN 'farm' THEN 1
    WHEN 'grain_silo' THEN 1
    WHEN 'guards_barracks' THEN 1
    WHEN 'supermarket' THEN 1
    WHEN 'software_company' THEN 1
    WHEN 'shipping_company' THEN 1
    WHEN 'hackers_barracks' THEN 2
    WHEN 'iron_foundry' THEN 3
    WHEN 'cargo_barracks' THEN 3
    WHEN 'research_center' THEN 4
    WHEN 'media_barracks' THEN 4
    WHEN 'hr_office' THEN 5
    WHEN 'storage' THEN 6
    WHEN 'oil_extractor' THEN 6
    WHEN 'alliance_hq' THEN 7
    WHEN 'gear_workshop' THEN 8
    WHEN 'import_export' THEN 11
    WHEN 'food_factory' THEN 12
    WHEN 'production_studio' THEN 14
    WHEN 'solar_power' THEN 16
    WHEN 'hospital' THEN 17
    WHEN 'corporate_bank' THEN 18
    WHEN 'car_factory' THEN 20
    WHEN 'chip_factory' THEN 21
    WHEN 'petrochemicals' THEN 22
    WHEN 'oil_refinery' THEN 23
    WHEN 'airport' THEN 25
    WHEN 'rocket_factory' THEN 26
    WHEN 'satellites' THEN 28
    WHEN 'space_station' THEN 30
    ELSE 1
  END;
$$;

CREATE OR REPLACE FUNCTION public.resolve_player_building_category(
  p_building_key text
)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := lower(trim(COALESCE(p_building_key, '')));
  v_type_oid oid;
  v_type_kind "char";
  v_candidates text[];
  v_preferred text[];
  v_pick text;
BEGIN
  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN CASE WHEN v_clean_key = 'parent_hq' THEN 'hq' ELSE 'project' END;
  END IF;

  SELECT a.atttypid, t.typtype
  INTO v_type_oid, v_type_kind
  FROM pg_attribute a
  JOIN pg_type t ON t.oid = a.atttypid
  WHERE a.attrelid = to_regclass('public.player_buildings')
    AND a.attname = 'category'
    AND NOT a.attisdropped;

  IF v_clean_key = 'parent_hq' THEN
    v_preferred := ARRAY['hq', 'headquarters', 'parent', 'core', 'command', 'main'];
  ELSIF v_clean_key IN ('guards_barracks', 'hackers_barracks', 'media_barracks', 'cargo_barracks') THEN
    v_preferred := ARRAY['military', 'support', 'utility', 'facility', 'project'];
  ELSIF v_clean_key IN ('research_center', 'hr_office', 'storage', 'alliance_hq', 'gear_workshop') THEN
    v_preferred := ARRAY['support', 'utility', 'facility', 'enterprise', 'corporate', 'project'];
  ELSIF v_clean_key IN ('grain_silo', 'iron_foundry', 'oil_extractor') THEN
    v_preferred := ARRAY['production', 'resource', 'project', 'industrial', 'commercial', 'business'];
  ELSIF v_clean_key IN (
    'shipping_company', 'software_company', 'import_export', 'food_factory',
    'production_studio', 'solar_power', 'hospital', 'corporate_bank',
    'car_factory', 'chip_factory', 'petrochemicals', 'oil_refinery',
    'airport', 'rocket_factory', 'satellites', 'space_station'
  ) THEN
    v_preferred := ARRAY['expansion', 'industrial', 'enterprise', 'corporate', 'commercial', 'business', 'project'];
  ELSE
    v_preferred := ARRAY['project', 'business', 'commercial', 'retail', 'starter', 'economic', 'production'];
  END IF;

  IF v_type_kind = 'e' THEN
    SELECT array_agg(e.enumlabel ORDER BY e.enumsortorder)
    INTO v_candidates
    FROM pg_enum e
    WHERE e.enumtypid = v_type_oid;
  ELSE
    SELECT array_agg(DISTINCT m[1])
    INTO v_candidates
    FROM pg_constraint c,
         regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''', 'g') AS m
    WHERE c.conrelid = to_regclass('public.player_buildings')
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ~* '\ycategory\y';
  END IF;

  IF v_candidates IS NOT NULL AND array_length(v_candidates, 1) > 0 THEN
    FOREACH v_pick IN ARRAY v_preferred LOOP
      IF v_pick = ANY (v_candidates) THEN
        RETURN v_pick;
      END IF;
    END LOOP;
    RETURN v_candidates[1];
  END IF;

  RETURN v_preferred[1];
END;
$$;

CREATE OR REPLACE FUNCTION public.initialize_player_buildings(
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_keys text[] := ARRAY[
    'parent_hq',
    'kiosk',
    'coffee_cart',
    'farm',
    'grain_silo',
    'guards_barracks',
    'supermarket',
    'software_company',
    'shipping_company'
  ];
  v_key text;
  v_has_user_id boolean;
  v_has_player_id boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_user_id IS NOT NULL AND p_user_id <> v_uid THEN
    RAISE EXCEPTION 'Forbidden user_id mismatch';
  END IF;

  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'player_buildings table missing');
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'player_id'
  ) INTO v_has_player_id;

  FOREACH v_key IN ARRAY v_keys LOOP
    IF v_has_user_id THEN
      INSERT INTO public.player_buildings (user_id, building_key, level)
      VALUES (v_uid, v_key, 1)
      ON CONFLICT DO NOTHING;
    ELSIF v_has_player_id THEN
      INSERT INTO public.player_buildings (player_id, building_key, level)
      VALUES (v_uid, v_key, 1)
      ON CONFLICT DO NOTHING;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok', true, 'user_id', v_uid);
END;
$$;

-- Idempotent Backfill for Existing Players: 4 Barracks & Welcome Bag
DO $$
DECLARE
  v_owner_col text := 'user_id';
  v_rec record;
  v_eff_hq int;
BEGIN
  IF to_regclass('public.player_profiles') IS NULL OR to_regclass('public.player_buildings') IS NULL THEN
    RETURN;
  END IF;

  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
  ) THEN
    v_owner_col := 'user_id';
  ELSIF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
  ) THEN
    v_owner_col := 'player_id';
  ELSE
    RETURN;
  END IF;

  FOR v_rec IN
    SELECT p.id AS uid, COALESCE(p.hq_level, 1)::int AS hq_lvl
    FROM public.player_profiles p
    WHERE p.id IS NOT NULL
  LOOP
    v_eff_hq := GREATEST(1, v_rec.hq_lvl);
    EXECUTE format(
      'INSERT INTO public.player_buildings (%I, building_key, level)
       VALUES ($1, ''guards_barracks'', 1) ON CONFLICT DO NOTHING',
      v_owner_col
    ) USING v_rec.uid;

    IF v_eff_hq >= 2 THEN
      EXECUTE format(
        'INSERT INTO public.player_buildings (%I, building_key, level)
         VALUES ($1, ''hackers_barracks'', 1) ON CONFLICT DO NOTHING',
        v_owner_col
      ) USING v_rec.uid;
    END IF;

    IF v_eff_hq >= 3 THEN
      EXECUTE format(
        'INSERT INTO public.player_buildings (%I, building_key, level)
         VALUES ($1, ''cargo_barracks'', 1) ON CONFLICT DO NOTHING',
        v_owner_col
      ) USING v_rec.uid;
    END IF;

    IF v_eff_hq >= 4 THEN
      EXECUTE format(
        'INSERT INTO public.player_buildings (%I, building_key, level)
         VALUES ($1, ''media_barracks'', 1) ON CONFLICT DO NOTHING',
        v_owner_col
      ) USING v_rec.uid;
    END IF;
  END LOOP;
END
$$;

DROP FUNCTION IF EXISTS public.compute_building_upgrade_quote(text, int, uuid);
CREATE OR REPLACE FUNCTION public.compute_building_upgrade_quote(
  p_building_key text,
  p_current_level int,
  p_user_id uuid DEFAULT auth.uid()
)
RETURNS TABLE (
  target_level int,
  base_cash_cost bigint,
  effective_cash_cost bigint,
  base_duration_seconds int,
  effective_duration_seconds int,
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  base_food_cost bigint,
  effective_food_cost bigint,
  base_iron_cost bigint,
  effective_iron_cost bigint,
  base_oil_cost bigint,
  effective_oil_cost bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := lower(trim(COALESCE(p_building_key, 'parent_hq')));
  v_clamped int := GREATEST(1, LEAST(30, COALESCE(p_current_level, 1)));
  v_base_cost_seed bigint;
  v_base_secs_seed int;
  v_t int;
  v_speed_bps int := 0;
  v_cost_bps int := 0;
  v_sci jsonb;
  v_vip jsonb;
  v_unlock_hq int;
  v_eff_gate int;
  v_w_food numeric;
  v_w_iron numeric;
  v_w_oil numeric;
BEGIN
  IF v_clamped >= 30 THEN
    target_level := 30;
    base_cash_cost := 0;
    effective_cash_cost := 0;
    base_duration_seconds := 0;
    effective_duration_seconds := 0;
    build_speed_bonus_bps := 0;
    cost_reduction_bps := 0;
    base_food_cost := 0;
    effective_food_cost := 0;
    base_iron_cost := 0;
    effective_iron_cost := 0;
    base_oil_cost := 0;
    effective_oil_cost := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  CASE v_clean_key
    WHEN 'parent_hq' THEN v_base_cost_seed := 1200; v_base_secs_seed := 45;
    WHEN 'kiosk' THEN v_base_cost_seed := 500; v_base_secs_seed := 20;
    WHEN 'coffee_cart' THEN v_base_cost_seed := 750; v_base_secs_seed := 30;
    WHEN 'farm' THEN v_base_cost_seed := 2400; v_base_secs_seed := 120;
    WHEN 'grain_silo' THEN v_base_cost_seed := 600; v_base_secs_seed := 25;
    WHEN 'guards_barracks' THEN v_base_cost_seed := 900; v_base_secs_seed := 35;
    WHEN 'hackers_barracks' THEN v_base_cost_seed := 1400; v_base_secs_seed := 55;
    WHEN 'cargo_barracks' THEN v_base_cost_seed := 1900; v_base_secs_seed := 80;
    WHEN 'media_barracks' THEN v_base_cost_seed := 2600; v_base_secs_seed := 120;
    WHEN 'supermarket' THEN v_base_cost_seed := 4800; v_base_secs_seed := 240;
    WHEN 'software_company' THEN v_base_cost_seed := 8500; v_base_secs_seed := 360;
    WHEN 'shipping_company' THEN v_base_cost_seed := 14000; v_base_secs_seed := 600;
    WHEN 'iron_foundry' THEN v_base_cost_seed := 1800; v_base_secs_seed := 60;
    WHEN 'research_center' THEN v_base_cost_seed := 3500; v_base_secs_seed := 180;
    WHEN 'hr_office' THEN v_base_cost_seed := 4600; v_base_secs_seed := 220;
    WHEN 'storage' THEN v_base_cost_seed := 5800; v_base_secs_seed := 260;
    WHEN 'oil_extractor' THEN v_base_cost_seed := 4200; v_base_secs_seed := 150;
    WHEN 'alliance_hq' THEN v_base_cost_seed := 7200; v_base_secs_seed := 320;
    WHEN 'gear_workshop' THEN v_base_cost_seed := 9000; v_base_secs_seed := 420;
    WHEN 'import_export' THEN v_base_cost_seed := 18000; v_base_secs_seed := 600;
    WHEN 'food_factory' THEN v_base_cost_seed := 22000; v_base_secs_seed := 660;
    WHEN 'production_studio' THEN v_base_cost_seed := 28000; v_base_secs_seed := 720;
    WHEN 'solar_power' THEN v_base_cost_seed := 42000; v_base_secs_seed := 780;
    WHEN 'hospital' THEN v_base_cost_seed := 52000; v_base_secs_seed := 810;
    WHEN 'corporate_bank' THEN v_base_cost_seed := 68000; v_base_secs_seed := 840;
    WHEN 'car_factory' THEN v_base_cost_seed := 85000; v_base_secs_seed := 870;
    WHEN 'chip_factory' THEN v_base_cost_seed := 120000; v_base_secs_seed := 900;
    WHEN 'petrochemicals' THEN v_base_cost_seed := 155000; v_base_secs_seed := 900;
    WHEN 'oil_refinery' THEN v_base_cost_seed := 195000; v_base_secs_seed := 900;
    WHEN 'airport' THEN v_base_cost_seed := 260000; v_base_secs_seed := 900;
    WHEN 'rocket_factory' THEN v_base_cost_seed := 380000; v_base_secs_seed := 900;
    WHEN 'satellites' THEN v_base_cost_seed := 520000; v_base_secs_seed := 900;
    WHEN 'space_station' THEN v_base_cost_seed := 750000; v_base_secs_seed := 900;
    ELSE
      RAISE EXCEPTION 'INVALID_BUILDING_KEY:Invalid building key %', v_clean_key;
  END CASE;

  target_level := v_clamped + 1;
  base_cash_cost := ROUND(
    v_base_cost_seed::numeric * POWER(1.42::numeric, v_clamped - 1)
  )::bigint;

  v_unlock_hq := public.get_building_unlock_hq_level(v_clean_key);
  v_eff_gate := GREATEST(target_level, v_unlock_hq);

  IF v_clean_key IN ('guards_barracks', 'hackers_barracks', 'media_barracks', 'cargo_barracks') THEN
    v_w_food := 0.35; v_w_iron := 0.45; v_w_oil := 0.16;
  ELSIF v_clean_key IN ('farm', 'food_factory', 'grain_silo', 'supermarket', 'hospital') THEN
    v_w_food := 0.35; v_w_iron := 0.25; v_w_oil := 0.12;
  ELSIF v_clean_key IN ('iron_foundry', 'shipping_company', 'import_export', 'car_factory', 'chip_factory', 'rocket_factory', 'storage', 'gear_workshop') THEN
    v_w_food := 0.30; v_w_iron := 0.45; v_w_oil := 0.18;
  ELSIF v_clean_key IN ('oil_extractor', 'solar_power', 'petrochemicals', 'oil_refinery', 'airport', 'satellites', 'space_station') THEN
    v_w_food := 0.28; v_w_iron := 0.35; v_w_oil := 0.28;
  ELSE
    v_w_food := 0.40; v_w_iron := 0.30; v_w_oil := 0.16;
  END IF;

  base_food_cost := ROUND(base_cash_cost::numeric * v_w_food)::bigint;
  base_iron_cost := CASE WHEN v_eff_gate >= 3 THEN ROUND(base_cash_cost::numeric * v_w_iron)::bigint ELSE 0::bigint END;
  base_oil_cost := CASE WHEN v_eff_gate >= 6 THEN ROUND(base_cash_cost::numeric * v_w_oil)::bigint ELSE 0::bigint END;

  IF target_level <= 5 THEN
    base_duration_seconds := LEAST(
      900,
      ROUND(v_base_secs_seed::numeric * POWER(1.8::numeric, target_level - 2))::int
    );
  ELSIF target_level <= 10 THEN
    v_t := target_level - 6;
    base_duration_seconds := 1800 + (v_t * 3150);
  ELSIF target_level <= 15 THEN
    v_t := target_level - 11;
    base_duration_seconds := 21600 + (v_t * 16200);
  ELSIF target_level <= 20 THEN
    v_t := target_level - 16;
    base_duration_seconds := 129600 + (v_t * 75600);
  ELSIF target_level <= 25 THEN
    v_t := target_level - 21;
    base_duration_seconds := 604800 + (v_t * 237600);
  ELSE
    v_t := target_level - 26;
    base_duration_seconds := 1900800 + (v_t * 928800);
  END IF;

  IF to_regclass('public.player_gear') IS NOT NULL AND p_user_id IS NOT NULL THEN
    SELECT
      COALESCE(SUM(g.build_speed_bonus_bps), 0)::int,
      COALESCE(SUM(g.cost_reduction_bps), 0)::int
    INTO v_speed_bps, v_cost_bps
    FROM public.player_gear g
    WHERE g.user_id = p_user_id
      AND g.is_equipped = true;
  END IF;

  IF p_user_id IS NOT NULL AND to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(p_user_id);
    v_speed_bps := COALESCE(v_speed_bps, 0) + COALESCE(NULLIF(v_sci->>'dev_construction_speed_bps', '')::int, 0);
    v_cost_bps := COALESCE(v_cost_bps, 0) + COALESCE(NULLIF(v_sci->>'dev_construction_cost_bps', '')::int, 0);
  END IF;

  IF p_user_id IS NOT NULL THEN
    v_vip := public.get_player_vip_bonuses(p_user_id);
    v_speed_bps := COALESCE(v_speed_bps, 0) + COALESCE(NULLIF(v_vip->>'build_speed_bps', '')::int, 0);
  END IF;

  build_speed_bonus_bps := GREATEST(0, COALESCE(v_speed_bps, 0));
  cost_reduction_bps := LEAST(5000, GREATEST(0, COALESCE(v_cost_bps, 0)));

  IF cost_reduction_bps <= 0 THEN
    effective_cash_cost := base_cash_cost;
    effective_food_cost := base_food_cost;
    effective_iron_cost := base_iron_cost;
    effective_oil_cost := base_oil_cost;
  ELSE
    effective_cash_cost := GREATEST(1, LEAST(base_cash_cost, ROUND(base_cash_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint));
    effective_food_cost := CASE WHEN base_food_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_food_cost, ROUND(base_food_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
    effective_iron_cost := CASE WHEN base_iron_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_iron_cost, ROUND(base_iron_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
    effective_oil_cost := CASE WHEN base_oil_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_oil_cost, ROUND(base_oil_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
  END IF;

  IF build_speed_bonus_bps <= 0 THEN
    effective_duration_seconds := base_duration_seconds;
  ELSE
    effective_duration_seconds := GREATEST(
      1,
      LEAST(
        base_duration_seconds,
        ROUND(
          base_duration_seconds::numeric / (1.0::numeric + (build_speed_bonus_bps::numeric / 10000.0::numeric))
        )::int
      )
    );
  END IF;

  RETURN NEXT;
END;
$$;

-- Extend speedup_building_upgrade with VIP Free Speedup Minutes window
CREATE OR REPLACE FUNCTION public.speedup_building_upgrade(
  p_building_id uuid,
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
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_owner_col text;
  v_profile_json jsonb;
  v_building_json jsonb;
  v_building_key text;
  v_curr_level int := 1;
  v_target_level int := 2;
  v_new_level int := 2;
  v_ends_at timestamptz;
  v_remaining_secs int := 0;
  v_vip jsonb;
  v_free_window_secs int := 30;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT to_jsonb(b) FROM public.player_buildings b WHERE b.id = $1 AND b.%I = $2 FOR UPDATE',
    v_owner_col
  ) INTO v_building_json USING p_building_id, v_user_id;

  IF v_building_json IS NULL THEN
    RAISE EXCEPTION 'BUILDING_NOT_FOUND:Building does not belong to player';
  END IF;

  v_ends_at := NULLIF(v_building_json->>'upgrade_ends_at', '')::timestamptz;
  IF v_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_UPGRADE:This building is not currently upgrading';
  END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', 'parent_hq')));
  v_curr_level := GREATEST(1, COALESCE(NULLIF(v_building_json->>'level', '')::int, 1));
  v_target_level := COALESCE(NULLIF(v_building_json->>'target_level', '')::int, v_curr_level + 1);
  v_new_level := LEAST(30, GREATEST(v_curr_level + 1, v_target_level));

  v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_ends_at - v_now)))::int);
  v_vip := public.get_player_vip_bonuses(v_user_id);
  v_free_window_secs := GREATEST(
    30,
    COALESCE(NULLIF(v_vip->>'free_speedup_minutes', '')::int, 0) * 60
  );

  IF v_remaining_secs <= v_free_window_secs THEN
    v_cost := 0;
  ELSE
    v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  END IF;

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET level = $1,
         is_upgrading = false,
         status = ''idle'',
         target_level = NULL,
         upgrade_started_at = NULL,
         upgrade_ends_at = NULL,
         updated_at = $2
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_new_level, v_now, p_building_id, v_user_id;

  IF to_regclass('public.build_queue') IS NOT NULL THEN
    BEGIN
      DELETE FROM public.build_queue
      WHERE user_id = v_user_id AND (building_id = p_building_id OR building_key = v_building_key);
    EXCEPTION
      WHEN undefined_column THEN
        BEGIN
          DELETE FROM public.build_queue WHERE user_id = v_user_id;
        EXCEPTION
          WHEN undefined_column THEN NULL;
        END;
    END;
  END IF;

  IF v_building_key = 'parent_hq' THEN
    UPDATE public.player_profiles
    SET hq_level = GREATEST(COALESCE(hq_level, 1), v_new_level)
    WHERE id = v_user_id OR user_id = v_user_id;

    IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
      UPDATE public.world_map_tiles
      SET level = GREATEST(COALESCE(level, 1), v_new_level),
          updated_at = v_now
      WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
    END IF;
  END IF;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'new_level', v_new_level,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'vip_free_window_seconds', v_free_window_secs,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_building_upgrade', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- Extend credit_verified_iap_purchase to award VIP points 1:1 with credited Bullion
CREATE OR REPLACE FUNCTION public.credit_verified_iap_purchase(
  p_user_id uuid,
  p_product_id text,
  p_platform text,
  p_store_transaction_id text,
  p_idempotency_key uuid,
  p_environment text DEFAULT 'production',
  p_verification_payload jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_platform text := lower(trim(COALESCE(p_platform, '')));
  v_clean_product text := trim(COALESCE(p_product_id, ''));
  v_clean_tx_id text := trim(COALESCE(p_store_transaction_id, ''));
  v_clean_env text := lower(trim(COALESCE(p_environment, 'production')));
  v_profile public.player_profiles%ROWTYPE;
  v_existing public.iap_transactions%ROWTYPE;
  v_product public.iap_products%ROWTYPE;
  v_first_bonus boolean := false;
  v_bullion_credit int := 0;
  v_new_vip_points bigint := 0;
  v_new_vip_level int := 1;
  v_inserted public.iap_transactions%ROWTYPE;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'user_id is required';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;
  IF v_clean_platform NOT IN ('android', 'ios') THEN
    RAISE EXCEPTION 'Invalid IAP platform';
  END IF;
  IF v_clean_product = '' OR v_clean_tx_id = '' THEN
    RAISE EXCEPTION 'product_id and store_transaction_id are required';
  END IF;
  IF v_clean_env NOT IN ('production', 'sandbox', 'sandbox_mock') THEN
    v_clean_env := 'production';
  END IF;

  SELECT *
  INTO v_profile
  FROM public.player_profiles
  WHERE id = p_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT *
  INTO v_existing
  FROM public.iap_transactions
  WHERE (platform = v_clean_platform AND store_transaction_id = v_clean_tx_id)
     OR idempotency_key = p_idempotency_key
  LIMIT 1;

  IF FOUND THEN
    IF v_existing.user_id <> p_user_id THEN
      RAISE EXCEPTION 'Receipt has already been claimed by another account';
    END IF;
    RETURN jsonb_build_object(
      'already_processed', true,
      'transaction_id', v_existing.id,
      'bullion_credited', v_existing.bullion_credited,
      'first_purchase_bonus_applied', v_existing.first_purchase_bonus_applied,
      'profile', to_jsonb(v_profile)
    );
  END IF;

  SELECT *
  INTO v_product
  FROM public.iap_products
  WHERE product_id = v_clean_product
    AND is_active = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unknown or inactive IAP product';
  END IF;

  v_first_bonus := NOT EXISTS (
    SELECT 1
    FROM public.iap_transactions tx
    WHERE tx.user_id = p_user_id
      AND tx.product_id = v_clean_product
      AND tx.verification_status = 'verified'
  );

  v_bullion_credit := v_product.bullion_amount +
    CASE WHEN v_first_bonus THEN v_product.bonus_bullion ELSE 0 END;

  INSERT INTO public.iap_transactions (
    user_id, product_id, platform, store_transaction_id, idempotency_key,
    environment, bullion_credited, first_purchase_bonus_applied, verification_status, verification_payload
  ) VALUES (
    p_user_id, v_clean_product, v_clean_platform, v_clean_tx_id, p_idempotency_key,
    v_clean_env, v_bullion_credit, v_first_bonus, 'verified', COALESCE(p_verification_payload, '{}'::jsonb)
  )
  RETURNING * INTO v_inserted;

  v_new_vip_points := COALESCE(v_profile.vip_points, 0) + v_bullion_credit;
  v_new_vip_level := public.compute_vip_level_for_points(v_new_vip_points);

  UPDATE public.player_profiles
  SET
    bullion = bullion + v_bullion_credit,
    vip_points = v_new_vip_points,
    vip_level = GREATEST(COALESCE(vip_level, 1), v_new_vip_level),
    updated_at = timezone('utc', now())
  WHERE id = p_user_id
  RETURNING * INTO v_profile;

  RETURN jsonb_build_object(
    'already_processed', false,
    'transaction_id', v_inserted.id,
    'bullion_credited', v_bullion_credit,
    'vip_points_credited', v_bullion_credit,
    'vip_level', v_profile.vip_level,
    'first_purchase_bonus_applied', v_first_bonus,
    'profile', to_jsonb(v_profile)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.credit_verified_iap_purchase(uuid, text, text, text, uuid, text, jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.credit_verified_iap_purchase(uuid, text, text, text, uuid, text, jsonb) TO service_role;

-- 5. VIP RPCs (Overview, Daily Login Streak, Daily VIP Chest, Buy VIP Points)
CREATE OR REPLACE FUNCTION public.get_vip_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_profile jsonb;
  v_tiers jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT to_jsonb(p)
  INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers
  FROM public.vip_tier_configs t;

  RETURN jsonb_build_object(
    'profile', v_profile,
    'tiers', v_tiers,
    'can_claim_daily_login', COALESCE(NULLIF(v_profile->>'vip_last_daily_claim_date', '')::date < v_today, true),
    'can_claim_daily_chest', COALESCE(NULLIF(v_profile->>'vip_last_chest_claim_date', '')::date < v_today, true),
    'server_now_utc', v_now
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_daily_vip_login(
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
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile_json jsonb;
  v_last_claim date;
  v_prev_streak int := 0;
  v_next_streak int := 1;
  v_points_awarded int := 100;
  v_new_points bigint := 0;
  v_new_level int := 1;
  v_updated jsonb;
  v_tiers jsonb;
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

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_last_claim := NULLIF(v_profile_json->>'vip_last_daily_claim_date', '')::date;
  IF v_last_claim = v_today THEN
    RAISE EXCEPTION 'VIP_DAILY_ALREADY_CLAIMED:Daily VIP login points already claimed today';
  END IF;

  v_prev_streak := COALESCE(NULLIF(v_profile_json->>'vip_login_streak', '')::int, 0);
  IF v_last_claim = (v_today - 1) THEN
    v_next_streak := LEAST(365, v_prev_streak + 1);
  ELSE
    v_next_streak := 1;
  END IF;

  v_points_awarded := 100 + (LEAST(6, GREATEST(0, v_next_streak - 1)) * 50);
  v_new_points := COALESCE(NULLIF(v_profile_json->>'vip_points', '')::bigint, 0) + v_points_awarded;
  v_new_level := public.compute_vip_level_for_points(v_new_points);

  UPDATE public.player_profiles
  SET
    vip_points = v_new_points,
    vip_level = GREATEST(COALESCE(vip_level, 1), v_new_level),
    vip_login_streak = v_next_streak,
    vip_last_daily_claim_date = v_today,
    updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  SELECT to_jsonb(p) INTO v_updated
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers FROM public.vip_tier_configs t;

  v_result := jsonb_build_object(
    'success', true,
    'points_awarded', v_points_awarded,
    'vip_login_streak', v_next_streak,
    'vip_level', COALESCE(NULLIF(v_updated->>'vip_level', '')::int, v_new_level),
    'profile', v_updated,
    'tiers', v_tiers,
    'can_claim_daily_login', false,
    'can_claim_daily_chest', COALESCE(NULLIF(v_updated->>'vip_last_chest_claim_date', '')::date < v_today, true),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_daily_vip_login', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_daily_vip_chest(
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
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile_json jsonb;
  v_last_chest date;
  v_vip_level int := 1;
  v_cfg public.vip_tier_configs%ROWTYPE;
  v_updated jsonb;
  v_tiers jsonb;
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

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_last_chest := NULLIF(v_profile_json->>'vip_last_chest_claim_date', '')::date;
  IF v_last_chest = v_today THEN
    RAISE EXCEPTION 'VIP_CHEST_ALREADY_CLAIMED:Daily VIP chest already claimed today';
  END IF;

  v_vip_level := GREATEST(1, LEAST(15, COALESCE(NULLIF(v_profile_json->>'vip_level', '')::int, 1)));
  SELECT * INTO v_cfg FROM public.vip_tier_configs WHERE vip_level = v_vip_level;

  UPDATE public.player_profiles
  SET
    cash = cash + v_cfg.daily_chest_cash,
    bullion = bullion + v_cfg.daily_chest_bullion,
    vip_last_chest_claim_date = v_today,
    updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES (v_user_id, v_cfg.daily_chest_speedup_key, v_cfg.daily_chest_speedup_qty, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  SELECT to_jsonb(p) INTO v_updated
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers FROM public.vip_tier_configs t;

  v_result := jsonb_build_object(
    'success', true,
    'cash_granted', v_cfg.daily_chest_cash,
    'bullion_granted', v_cfg.daily_chest_bullion,
    'speedup_item_key', v_cfg.daily_chest_speedup_key,
    'speedup_qty', v_cfg.daily_chest_speedup_qty,
    'profile', v_updated,
    'tiers', v_tiers,
    'can_claim_daily_login', COALESCE(NULLIF(v_updated->>'vip_last_daily_claim_date', '')::date < v_today, true),
    'can_claim_daily_chest', false,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_daily_vip_chest', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.buy_vip_points_with_bullion(
  p_points int,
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
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile_json jsonb;
  v_bullion bigint := 0;
  v_new_points bigint := 0;
  v_new_level int := 1;
  v_updated jsonb;
  v_tiers jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_points NOT IN (100, 500, 1000, 5000) THEN
    RAISE EXCEPTION 'INVALID_VIP_PACK:Supported VIP packs are 100, 500, 1000, 5000';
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

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < p_points THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for VIP pack';
  END IF;

  v_new_points := COALESCE(NULLIF(v_profile_json->>'vip_points', '')::bigint, 0) + p_points;
  v_new_level := public.compute_vip_level_for_points(v_new_points);

  UPDATE public.player_profiles
  SET
    bullion = bullion - p_points,
    vip_points = v_new_points,
    vip_level = GREATEST(COALESCE(vip_level, 1), v_new_level),
    updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  SELECT to_jsonb(p) INTO v_updated
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers FROM public.vip_tier_configs t;

  v_result := jsonb_build_object(
    'success', true,
    'points_purchased', p_points,
    'bullion_spent', p_points,
    'vip_level', COALESCE(NULLIF(v_updated->>'vip_level', '')::int, v_new_level),
    'profile', v_updated,
    'tiers', v_tiers,
    'can_claim_daily_login', COALESCE(NULLIF(v_updated->>'vip_last_daily_claim_date', '')::date < v_today, true),
    'can_claim_daily_chest', COALESCE(NULLIF(v_updated->>'vip_last_chest_claim_date', '')::date < v_today, true),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'buy_vip_points_with_bullion', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 6. Bag RPCs (Load Bag with Starter Grant + Use Bag Item)
CREATE OR REPLACE FUNCTION public._build_player_bag_payload(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_profile jsonb;
  v_items jsonb;
  v_catalog jsonb;
BEGIN
  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'item_key', i.item_key,
        'quantity', i.quantity,
        'updated_at', i.updated_at
      )
      ORDER BY c.sort_order ASC, i.item_key ASC
    ),
    '[]'::jsonb
  )
  INTO v_items
  FROM public.player_bag_items i
  JOIN public.bag_item_catalog c ON c.item_key = i.item_key
  WHERE i.user_id = p_user_id AND i.quantity > 0;

  SELECT COALESCE(jsonb_agg(to_jsonb(c) ORDER BY c.sort_order ASC), '[]'::jsonb)
  INTO v_catalog
  FROM public.bag_item_catalog c;

  RETURN jsonb_build_object(
    'profile', v_profile,
    'items', v_items,
    'catalog', v_catalog,
    'server_now_utc', p_now
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_player_bag()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public._grant_welcome_bag_locked(v_user_id);
  RETURN public._build_player_bag_payload(v_user_id, v_now);
END;
$$;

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
    RAISE EXCEPTION 'ITEM_LOCKED_FUTURE:This item unlocks in a later KOM 2.0 milestone';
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

-- 7. Explicit Security Grants for All Step 6.1 Functions
REVOKE ALL ON FUNCTION public.compute_vip_level_for_points(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_vip_level_for_points(bigint) TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_vip_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_vip_bonuses(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public._grant_welcome_bag_locked(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public._build_player_bag_payload(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.get_building_unlock_hq_level(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_building_unlock_hq_level(text) TO authenticated;

REVOKE ALL ON FUNCTION public.resolve_player_building_category(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_player_building_category(text) TO authenticated;

REVOKE ALL ON FUNCTION public.initialize_player_buildings(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.initialize_player_buildings(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_building_upgrade(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_building_upgrade(uuid, text) TO authenticated;

REVOKE ALL ON FUNCTION public.get_vip_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_vip_overview() TO authenticated;

REVOKE ALL ON FUNCTION public.claim_daily_vip_login(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_daily_vip_login(text) TO authenticated;

REVOKE ALL ON FUNCTION public.claim_daily_vip_chest(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_daily_vip_chest(text) TO authenticated;

REVOKE ALL ON FUNCTION public.buy_vip_points_with_bullion(int, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.buy_vip_points_with_bullion(int, text) TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_bag() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_bag() TO authenticated;

REVOKE ALL ON FUNCTION public.use_bag_item(text, int, text, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.use_bag_item(text, int, text, uuid, text) TO authenticated;


-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- BEGIN SECTION: 20261125_step6_2_kom2_combat_engine_and_reports.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.2 (Milestone 2)
-- 5-Stat Opposed Combat Engine, Dedicated Barracks Training Bonus,
-- and Conquerors Battle Reports (Summary, Commander Comparison, Troop Breakdown,
-- Favorites, Soft Delete, and Chat Share)
-- ============================================================================

-- 1. Extend battle_reports with is_favorite & soft-delete support
ALTER TABLE IF EXISTS public.battle_reports
  ADD COLUMN IF NOT EXISTS is_favorite boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS deleted_at timestamptz NULL;

CREATE INDEX IF NOT EXISTS idx_battle_reports_user_active
  ON public.battle_reports (user_id, created_at DESC)
  WHERE deleted_at IS NULL;

-- 2. KOM 2.0 Counter Triangle (+15% advantage / -12% disadvantage / 1.00 neutral)
--    Guards > Media Teams > Hackers > Guards; Cargo Vehicles neutral vs troops
CREATE OR REPLACE FUNCTION public.compute_counter_multiplier(
  p_attacker_type text,
  p_defender_type text
)
RETURNS numeric
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN (p_attacker_type = 'guards' AND p_defender_type = 'media')
      OR (p_attacker_type = 'media' AND p_defender_type = 'hackers')
      OR (p_attacker_type = 'hackers' AND p_defender_type = 'guards') THEN 1.15::numeric
    WHEN (p_defender_type = 'guards' AND p_attacker_type = 'media')
      OR (p_defender_type = 'media' AND p_attacker_type = 'hackers')
      OR (p_defender_type = 'hackers' AND p_attacker_type = 'guards') THEN 0.88::numeric
    ELSE 1.00::numeric
  END;
$$;

-- 3. 5-Stat Unit Tier Catalog (attack, defense, vitality, speed, evasion)
DROP FUNCTION IF EXISTS public.compute_unit_tier_stats(text, int);

CREATE OR REPLACE FUNCTION public.compute_unit_tier_stats(
  p_unit_type text,
  p_tier int
)
RETURNS TABLE (
  required_hq_level int,
  attack int,
  defense int,
  vitality int,
  speed int,
  evasion int,
  load_capacity int,
  power int,
  train_cash_cost int,
  train_seconds int,
  heal_cash_cost int,
  train_food_cost int,
  train_iron_cost int,
  train_oil_cost int,
  heal_food_cost int,
  heal_iron_cost int,
  heal_oil_cost int
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_tier int := GREATEST(1, LEAST(10, p_tier));
  v_mult numeric := POWER(1.38::numeric, v_tier - 1);
  v_cost_mult numeric;
BEGIN
  required_hq_level := 1 + (v_tier - 1) * 3;

  CASE p_unit_type
    WHEN 'guards' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(14 * v_mult)::int;
      defense := ROUND(22 * v_mult)::int;
      vitality := ROUND(42 * v_mult)::int;
      speed := 18 + (v_tier - 1) * 4;
      evasion := 12 + (v_tier - 1) * 3;
      load_capacity := ROUND(32 * v_mult)::int;
      power := 14 * v_tier;
      train_cash_cost := ROUND(90 * v_cost_mult)::int;
      train_seconds := 10 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(80 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(55 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(16 * v_cost_mult)::int ELSE 0 END;
    WHEN 'hackers' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(23 * v_mult)::int;
      defense := ROUND(13 * v_mult)::int;
      vitality := ROUND(28 * v_mult)::int;
      speed := 26 + (v_tier - 1) * 5;
      evasion := 20 + (v_tier - 1) * 4;
      load_capacity := ROUND(22 * v_mult)::int;
      power := 15 * v_tier;
      train_cash_cost := ROUND(110 * v_cost_mult)::int;
      train_seconds := 12 + v_tier * 9;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(45 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(25 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(38 * v_cost_mult)::int ELSE 0 END;
    WHEN 'media' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(19 * v_mult)::int;
      defense := ROUND(15 * v_mult)::int;
      vitality := ROUND(32 * v_mult)::int;
      speed := 32 + (v_tier - 1) * 6;
      evasion := 28 + (v_tier - 1) * 5;
      load_capacity := ROUND(26 * v_mult)::int;
      power := 14 * v_tier;
      train_cash_cost := ROUND(100 * v_cost_mult)::int;
      train_seconds := 11 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(70 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(30 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(18 * v_cost_mult)::int ELSE 0 END;
    WHEN 'cargo' THEN
      v_cost_mult := POWER(1.30::numeric, v_tier - 1);
      attack := ROUND(10 * v_mult)::int;
      defense := ROUND(14 * v_mult)::int;
      vitality := ROUND(36 * v_mult)::int;
      speed := 14 + (v_tier - 1) * 3;
      evasion := 8 + (v_tier - 1) * 2;
      load_capacity := ROUND(300 * v_mult)::int;
      power := 10 * v_tier;
      train_cash_cost := ROUND(80 * v_cost_mult)::int;
      train_seconds := 9 + v_tier * 6;
      heal_cash_cost := GREATEST(10, train_cash_cost / 3);
      train_food_cost := ROUND(50 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(50 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(32 * v_cost_mult)::int ELSE 0 END;
    ELSE
      RAISE EXCEPTION 'Invalid unit type: %', p_unit_type;
  END CASE;

  heal_food_cost := CASE WHEN train_food_cost > 0 THEN GREATEST(5, train_food_cost / 3) ELSE 0 END;
  heal_iron_cost := CASE WHEN train_iron_cost > 0 THEN GREATEST(5, train_iron_cost / 3) ELSE 0 END;
  heal_oil_cost := CASE WHEN train_oil_cost > 0 THEN GREATEST(5, train_oil_cost / 3) ELSE 0 END;

  RETURN NEXT;
END;
$$;

GRANT EXECUTE ON FUNCTION public.compute_unit_tier_stats(text, int) TO authenticated;

-- 4. Update train_units to include Dedicated Class Barracks level (+200 bps/level)
CREATE OR REPLACE FUNCTION public.train_units(
  p_unit_type text,
  p_tier int,
  p_quantity int,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_existing_idem jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
  v_barracks_key text;
  v_barracks_lvl int := 0;
  v_effective_hq int := 1;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('guards', 'hackers', 'media', 'cargo') THEN RAISE EXCEPTION 'Invalid unit type'; END IF;
  IF p_tier < 1 OR p_tier > 10 THEN RAISE EXCEPTION 'Unit tier must be between 1 and 10'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN RAISE EXCEPTION 'Quantity must be between 1 and 500'; END IF;

  SELECT m.response INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_barracks_key := CASE v_clean_type
    WHEN 'guards' THEN 'guards_barracks'
    WHEN 'hackers' THEN 'hackers_barracks'
    WHEN 'media' THEN 'media_barracks'
    ELSE 'cargo_barracks'
  END;

  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';

  SELECT COALESCE(MAX(b.level), 0) INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = v_barracks_key;

  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_effective_hq < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ Lv.% for T%', v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;
  v_train_speed_bps := v_train_speed_bps + (GREATEST(0, v_barracks_lvl) * 200);

  v_total_cash := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_food := v_stats.train_food_cost::bigint * p_quantity;
  v_total_iron := v_stats.train_iron_cost::bigint * p_quantity;
  v_total_oil := v_stats.train_oil_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for unit training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for unit training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for unit training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for unit training'; END IF;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units
    SET ready_count = ready_count + training_count, training_count = 0, training_ends_at = NULL
    WHERE id = v_unit.id;
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash - v_total_cash,
    food = food - v_total_food,
    iron = iron - v_total_iron,
    oil = oil - v_total_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_units
  SET training_count = p_quantity,
      training_ends_at = v_now + make_interval(secs => v_total_seconds),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'barracks_level', v_barracks_lvl,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);
  RETURN v_result;
END;
$$;

-- 5. Update resolve_due_marches() with 5-Stat Opposed Combat Engine & Rich Report Details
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
  v_merged_units jsonb;
  v_leader_profile jsonb;
  v_att_profile jsonb;
  v_ox int;
  v_oy int;
  v_dist double precision;
  v_travel_secs int;
  v_target public.world_map_tiles%ROWTYPE;
  v_entry jsonb;
  v_ut text;
  v_tier int;
  v_cnt int;
  v_st record;
  v_att_sci jsonb;
  v_def_sci jsonb := '{}'::jsonb;
  v_att_power numeric := 0;
  v_att_power_lost bigint := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_power_lost bigint := 0;
  v_def_dominant_type text := 'guards';
  v_att_dominant_type text := 'guards';
  v_att_max_cnt int := -1;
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
  v_outcome text;
  v_att_loss_ratio double precision;
  v_def_loss_ratio double precision;
  v_surviving jsonb;
  v_att_sent int := 0;
  v_att_survived int := 0;
  v_att_wounded int := 0;
  v_att_dead int := 0;
  v_def_sent int := 0;
  v_def_survived int := 0;
  v_def_wounded int := 0;
  v_def_dead int := 0;
  v_att_hosp_cap int := 100;
  v_att_hosp_used int := 0;
  v_def_hosp_cap int := 100;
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
  v_details jsonb;
  v_def_details jsonb;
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
    FROM public.player_profiles p WHERE p.id = v_rally.leader_user_id;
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
      units, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, v_now, v_now + make_interval(secs => v_travel_secs),
      v_now + make_interval(secs => v_travel_secs * 2), 'marching', v_rally.id
    );
  END LOOP;

  -- 2. Resolve arriving marches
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
    v_att_squads := '[]'::jsonb; v_def_squads := '[]'::jsonb;
    v_att_classes := '[]'::jsonb; v_def_classes := '[]'::jsonb;
    v_att_cls_sent := ARRAY[0, 0, 0, 0]; v_att_cls_surv := ARRAY[0, 0, 0, 0];
    v_att_cls_wounded := ARRAY[0, 0, 0, 0]; v_att_cls_dead := ARRAY[0, 0, 0, 0];
    v_def_cls_sent := ARRAY[0, 0, 0, 0]; v_def_cls_surv := ARRAY[0, 0, 0, 0];
    v_def_cls_wounded := ARRAY[0, 0, 0, 0]; v_def_cls_dead := ARRAY[0, 0, 0, 0];

    SELECT to_jsonb(p) INTO v_att_profile FROM public.player_profiles p WHERE p.id = v_march.owner_user_id;
    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;

    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;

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

      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0)::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (v_st.power::numeric * v_cnt);

      DECLARE
        v_atk_b numeric := 1.0 + (COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0))::numeric / 10000.0;
        v_def_b numeric := 1.0 + (COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>(v_ut || '_defense_bps'), '')::int, 0))::numeric / 10000.0;
        v_vit_b numeric := 1.0 + COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0)::numeric / 10000.0;
        v_spd_b numeric := 1.0 + COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0)::numeric / 10000.0;
      BEGIN
        v_att_eff_atk := v_att_eff_atk + (v_st.attack * v_cnt)::numeric * v_atk_b;
        v_att_eff_def := v_att_eff_def + (v_st.defense * v_cnt)::numeric * v_def_b;
        v_att_eff_vit := v_att_eff_vit + (v_st.vitality * v_cnt)::numeric * v_vit_b;
        v_att_spd_sum := v_att_spd_sum + (v_st.speed * v_cnt)::numeric * v_spd_b;
        v_att_eva_sum := v_att_eva_sum + (v_st.evasion * v_cnt)::numeric;
      END;
    END LOOP;

    v_att_avg_spd := CASE WHEN v_att_sent > 0 THEN (v_att_spd_sum / v_att_sent)::double precision ELSE 18.0 END;
    v_att_avg_eva := CASE WHEN v_att_sent > 0 THEN (v_att_eva_sum / v_att_sent)::double precision ELSE 12.0 END;

    -- Spy march branch
    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0; v_def_food := 0; v_def_iron := 0; v_def_oil := 0;
      v_def_storage_lvl := 0;
      IF v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id;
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

    -- Gather march branch
    IF v_march.march_type = 'gather' THEN
      v_gather_amt := LEAST(v_att_load, GREATEST(0, COALESCE(v_target.resource_remaining, 0)));
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gather_amt),
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF v_target.tile_type = 'farmland' THEN v_loot_food := v_gather_amt;
      ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_gather_amt;
      ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_gather_amt;
      ELSE v_loot_cash := v_gather_amt;
      END IF;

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
          'tile_type', v_target.tile_type,
          'tile_level', v_target.level
        )
      );

      UPDATE public.world_marches
      SET status = 'returning',
          loot_cash = v_loot_cash, loot_food = v_loot_food,
          loot_iron = v_loot_iron, loot_oil = v_loot_oil
      WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Combat march ('attack' or 'rally') using 5-Stat Opposed Model
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id FOR UPDATE;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      SELECT * INTO v_def_defense FROM public.player_city_defenses WHERE user_id = v_target.owner_user_id FOR UPDATE;
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;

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
          v_da numeric := 1.0 + (COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0))::numeric / 10000.0;
          v_dd numeric := 1.0 + (COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0))::numeric / 10000.0;
          v_dv numeric := 1.0 + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)::numeric / 10000.0;
          v_ds numeric := 1.0 + COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0)::numeric / 10000.0;
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_def_stack.ready_count)::numeric * v_da;
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_def_stack.ready_count)::numeric * v_dd;
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_def_stack.ready_count)::numeric * v_dv;
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_def_stack.ready_count)::numeric * v_ds;
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_def_stack.ready_count)::numeric;
        END;
      END LOOP;

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 12.0 END;

      v_traps_triggered := v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps;
      v_trap_power :=
        ((v_def_defense.legal_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_legal_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.media_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_media_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.financial_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_financial_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.wall_level * 95)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_wall_durability_bps', '')::int, COALESCE(NULLIF(v_def_sci->>'dev_wall_hp_bps', '')::int, 0))::numeric / 10000.0));

      -- Cargo vehicles deal +35% siege damage reducing wall/traps effectiveness
      IF v_att_sent > 0 AND v_att_siege_share > 0 THEN
        v_trap_power := v_trap_power * GREATEST(0.45, 1.0 - LEAST(0.55, (v_att_siege_share / v_att_sent::numeric) * 0.35));
      END IF;

      -- 5-Stat Opposed Resolution: Attack vs Defense (min 15% floor), Speed vs Evasion (max 45% dodge), Counter Triangle
      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, (GREATEST(120.0, v_def_eff_atk::double precision + v_trap_power::double precision) / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker';
        v_att_first_mult := 1.08;
        v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender';
        v_att_first_mult := 0.94;
        v_def_first_mult := 1.08;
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
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0);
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

          v_def_squads := v_def_squads || jsonb_build_array(
            jsonb_build_object(
              'unit_type', v_def_stack.unit_type,
              'tier', v_def_stack.tier,
              'sent', v_def_stack.ready_count,
              'survived', v_surv_d,
              'wounded', v_wounded_add,
              'dead', v_dead_d,
              'kills', 0
            )
          );
        END;
      END LOOP;
    ELSE
      -- PvE Firm / Resource / Global Exchange Tile Battle
      v_def_power := CASE WHEN v_target.tile_type = 'global_exchange' THEN 45000 ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650)) END;
      v_def_eff_atk := v_def_power * 0.55;
      v_def_eff_def := v_def_power * 0.65;
      v_def_eff_vit := v_def_power * 1.40;
      v_def_sent := GREATEST(10, (v_def_power / 12)::int);
      v_def_avg_spd := 16.0;
      v_def_avg_eva := 10.0;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_first_strike_side := CASE WHEN v_att_avg_spd >= v_def_avg_spd THEN 'attacker' ELSE 'defender' END;
      v_att_volley := (v_att_eff_atk * v_att_atk_vs_def::numeric * (1.0 - v_def_dodge_pct)::numeric);

      IF v_att_power >= v_def_power OR v_att_volley >= v_def_eff_def THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(0.25, GREATEST(0.04, (v_def_power::double precision / GREATEST(1.0, v_att_power::double precision)) * 0.16));
        v_def_wounded := FLOOR(v_def_sent * 0.35)::int;
        v_def_dead := GREATEST(1, v_def_sent - v_def_wounded);
        v_def_survived := 0;
        v_def_power_lost := ROUND(v_def_power)::bigint;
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
    INTO v_att_hosp_cap
    FROM public.player_city_defenses d WHERE d.user_id = v_march.owner_user_id;
    v_att_hosp_cap := COALESCE(v_att_hosp_cap, 220);

    SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_att_hosp_used
    FROM public.player_units WHERE user_id = v_march.owner_user_id;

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
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0);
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

        v_att_squads := v_att_squads || jsonb_build_array(
          jsonb_build_object(
            'unit_type', v_ut,
            'tier', v_tier,
            'sent', v_cnt,
            'survived', v_rem,
            'wounded', v_w,
            'dead', v_d,
            'kills', CASE WHEN v_att_sent > 0 THEN ROUND((v_def_wounded + v_def_dead)::numeric * (v_cnt::numeric / v_att_sent::numeric))::int ELSE 0 END
          )
        );

        UPDATE public.player_units
        SET marching_count = GREATEST(0, marching_count - v_lost),
            wounded_count = wounded_count + v_w,
            updated_at = v_now
        WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

        IF v_rem > 0 THEN
          v_surviving := v_surviving || jsonb_build_array(
            jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_rem)
          );
        END IF;
      END;
    END LOOP;

    FOR i IN 1..4 LOOP
      v_att_classes := v_att_classes || jsonb_build_array(
        jsonb_build_object('unit_type', v_cls_names[i], 'sent', v_att_cls_sent[i], 'survived', v_att_cls_surv[i], 'wounded', v_att_cls_wounded[i], 'dead', v_att_cls_dead[i])
      );
      v_def_classes := v_def_classes || jsonb_build_array(
        jsonb_build_object('unit_type', v_cls_names[i], 'sent', v_def_cls_sent[i], 'survived', v_def_cls_surv[i], 'wounded', v_def_cls_wounded[i], 'dead', v_def_cls_dead[i])
      );
    END LOOP;

    v_att_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0),
      'all_vitality_bps', 0,
      'all_speed_bps', COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0),
      'all_evasion_bps', 0,
      'guards_attack_bps', COALESCE(NULLIF(v_att_sci->>'guards_attack_bps', '')::int, 0),
      'guards_defense_bps', COALESCE(NULLIF(v_att_sci->>'guards_defense_bps', '')::int, 0),
      'guards_vitality_bps', COALESCE(NULLIF(v_att_sci->>'guards_hp_bps', '')::int, 0),
      'hackers_attack_bps', COALESCE(NULLIF(v_att_sci->>'hackers_attack_bps', '')::int, 0),
      'hackers_defense_bps', COALESCE(NULLIF(v_att_sci->>'hackers_defense_bps', '')::int, 0),
      'hackers_vitality_bps', COALESCE(NULLIF(v_att_sci->>'hackers_hp_bps', '')::int, 0),
      'media_attack_bps', COALESCE(NULLIF(v_att_sci->>'media_attack_bps', '')::int, 0),
      'media_defense_bps', COALESCE(NULLIF(v_att_sci->>'media_defense_bps', '')::int, 0),
      'media_vitality_bps', COALESCE(NULLIF(v_att_sci->>'media_hp_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_att_sci->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_att_sci->>'cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_att_sci->>'cargo_hp_bps', '')::int, 0)
    );

    v_def_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0),
      'all_vitality_bps', 0,
      'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0),
      'all_evasion_bps', 0,
      'guards_attack_bps', COALESCE(NULLIF(v_def_sci->>'guards_attack_bps', '')::int, 0),
      'guards_defense_bps', COALESCE(NULLIF(v_def_sci->>'guards_defense_bps', '')::int, 0),
      'guards_vitality_bps', COALESCE(NULLIF(v_def_sci->>'guards_hp_bps', '')::int, 0),
      'hackers_attack_bps', COALESCE(NULLIF(v_def_sci->>'hackers_attack_bps', '')::int, 0),
      'hackers_defense_bps', COALESCE(NULLIF(v_def_sci->>'hackers_defense_bps', '')::int, 0),
      'hackers_vitality_bps', COALESCE(NULLIF(v_def_sci->>'hackers_hp_bps', '')::int, 0),
      'media_attack_bps', COALESCE(NULLIF(v_def_sci->>'media_attack_bps', '')::int, 0),
      'media_defense_bps', COALESCE(NULLIF(v_def_sci->>'media_defense_bps', '')::int, 0),
      'media_vitality_bps', COALESCE(NULLIF(v_def_sci->>'media_hp_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_def_sci->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_def_sci->>'cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_def_sci->>'cargo_hp_bps', '')::int, 0)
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

    -- Write Defender report if PvP HQ battle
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
    END IF;

    -- Write Attacker report
    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, loot_food, loot_iron, loot_oil,
      attacker_losses, defender_losses, traps_triggered, details
    )
    VALUES (
      v_march.owner_user_id,
      CASE WHEN v_march.march_type = 'rally' THEN 'rally' ELSE 'attack' END,
      CASE WHEN v_march.march_type = 'rally' THEN 'تقرير حشد: ' ELSE 'تقرير هجوم: ' END || v_march.target_label,
      v_march.target_x, v_march.target_y,
      v_march.owner_name, v_march.target_label, v_outcome,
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

-- 6. Update get_combat_overview() to exclude soft-deleted reports
CREATE OR REPLACE FUNCTION public.get_combat_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_defense public.player_city_defenses%ROWTYPE;
  v_units jsonb := '[]'::jsonb;
  v_marches jsonb := '[]'::jsonb;
  v_rallies jsonb := '[]'::jsonb;
  v_reports jsonb := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.claim_completed_training();
  PERFORM public.claim_completed_healing();
  PERFORM public.resolve_due_marches();
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);

  SELECT COALESCE(jsonb_agg(to_jsonb(u) ORDER BY u.unit_type, u.tier), '[]'::jsonb)
  INTO v_units
  FROM public.player_units u
  WHERE u.user_id = v_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC), '[]'::jsonb)
  INTO v_marches
  FROM public.world_marches m
  WHERE m.status IN ('marching', 'returning')
     OR (m.owner_user_id = v_user_id AND m.created_at >= v_now - interval '24 hours');

  SELECT COALESCE(jsonb_agg(
    to_jsonb(r) || jsonb_build_object(
      'members', COALESCE((
        SELECT jsonb_agg(to_jsonb(rm) ORDER BY rm.joined_at ASC)
        FROM public.world_rally_members rm
        WHERE rm.rally_id = r.id
      ), '[]'::jsonb)
    )
    ORDER BY r.created_at DESC
  ), '[]'::jsonb)
  INTO v_rallies
  FROM public.world_rallies r
  WHERE r.status IN ('preparing', 'marching');

  SELECT COALESCE(jsonb_agg(to_jsonb(br) ORDER BY br.created_at DESC), '[]'::jsonb)
  INTO v_reports
  FROM (
    SELECT * FROM public.battle_reports
    WHERE user_id = v_user_id AND deleted_at IS NULL
    ORDER BY created_at DESC
    LIMIT 40
  ) br;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', jsonb_set(v_profile, '{hq_level}', to_jsonb(v_effective_hq), true),
    'defense', to_jsonb(v_defense),
    'units', v_units,
    'marches', v_marches,
    'rallies', v_rallies,
    'reports', v_reports
  );
END;
$$;

-- 7. Battle Report Action RPCs: Favorite, Soft-Delete, Share to Chat
CREATE OR REPLACE FUNCTION public.toggle_battle_report_favorite(
  p_report_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_new_fav boolean;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_report_id IS NULL THEN RAISE EXCEPTION 'Report ID is required'; END IF;

  UPDATE public.battle_reports
  SET is_favorite = NOT is_favorite
  WHERE id = p_report_id AND user_id = v_user_id AND deleted_at IS NULL
  RETURNING is_favorite INTO v_new_fav;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'REPORT_NOT_FOUND:Battle report not found';
  END IF;

  RETURN jsonb_build_object('success', true, 'report_id', p_report_id, 'is_favorite', v_new_fav);
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_battle_report(
  p_report_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_report_id IS NULL THEN RAISE EXCEPTION 'Report ID is required'; END IF;

  UPDATE public.battle_reports
  SET deleted_at = v_now,
      is_read = true
  WHERE id = p_report_id AND user_id = v_user_id AND deleted_at IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'REPORT_NOT_FOUND:Battle report not found';
  END IF;

  RETURN jsonb_build_object('success', true, 'report_id', p_report_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.share_battle_report_to_chat(
  p_report_id uuid,
  p_channel text,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_channel text := lower(trim(COALESCE(p_channel, 'global')));
  v_existing_idem jsonb;
  v_report public.battle_reports%ROWTYPE;
  v_profile jsonb;
  v_sender_name text;
  v_sender_code text;
  v_sender_avatar text;
  v_sender_title text;
  v_sender_frame text;
  v_outcome_ar text;
  v_summary text;
  v_alliance_id uuid := NULL;
  v_msg_id uuid;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_channel NOT IN ('global', 'alliance') THEN
    RAISE EXCEPTION 'INVALID_CHANNEL:Report share channel must be global or alliance';
  END IF;

  SELECT m.response INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  IF to_regclass('public.player_sanctions') IS NOT NULL THEN
    IF EXISTS (
      SELECT 1 FROM public.player_sanctions s
      WHERE s.user_id = v_user_id AND s.is_active = true
        AND s.sanction_type IN ('ban', 'mute')
        AND (s.expires_at IS NULL OR s.expires_at > v_now)
    ) THEN
      RAISE EXCEPTION 'MUTED:Account is muted from sharing reports';
    END IF;
  END IF;

  SELECT * INTO v_report
  FROM public.battle_reports r
  WHERE r.id = p_report_id AND r.user_id = v_user_id AND r.deleted_at IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'REPORT_NOT_FOUND:Battle report not found';
  END IF;

  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id LIMIT 1;
  v_sender_name := COALESCE(NULLIF(v_profile->>'display_name', ''), NULLIF(v_profile->>'company_name', ''), 'قائد');
  v_sender_code := COALESCE(NULLIF(v_profile->>'account_code', ''), 'KOM-' || upper(substr(v_user_id::text, 1, 8)));
  v_sender_avatar := COALESCE(NULLIF(v_profile->>'avatar_id', ''), 'exec_gold');
  v_sender_title := COALESCE(NULLIF(v_profile->>'title_key', ''), 'founder');
  v_sender_frame := COALESCE(NULLIF(v_profile->>'frame_key', ''), 'bronze_edge');

  IF v_channel = 'alliance' AND to_regclass('public.alliance_members') IS NOT NULL THEN
    EXECUTE 'SELECT alliance_id FROM public.alliance_members WHERE user_id = $1 LIMIT 1'
    INTO v_alliance_id USING v_user_id;
    IF v_alliance_id IS NULL THEN
      RAISE EXCEPTION 'NOT_IN_ALLIANCE:Join an alliance before sharing to alliance chat';
    END IF;
  END IF;

  v_outcome_ar := CASE v_report.outcome
    WHEN 'victory' THEN 'انتصار'
    WHEN 'defeat' THEN 'هزيمة'
    WHEN 'intel' THEN 'استطلاع'
    ELSE 'استخراج'
  END;

  v_summary := left(
    '[تقرير ' || v_outcome_ar || '] ' ||
    v_report.attacker_name || ' ضد ' || v_report.defender_name ||
    ' K1:(' || v_report.target_x || ',' || v_report.target_y || ')' ||
    ' | قتلى العدو: ' || v_report.defender_losses ||
    ' | خسائرنا: ' || v_report.attacker_losses ||
    ' | غنائم: ' || (v_report.loot_cash + v_report.loot_food + v_report.loot_iron + v_report.loot_oil),
    280
  );

  INSERT INTO public.chat_messages (
    channel, sender_id, sender_name, sender_account_code,
    sender_avatar_id, sender_title_key, sender_frame_key,
    alliance_id, body
  )
  VALUES (
    v_channel, v_user_id, v_sender_name, v_sender_code,
    v_sender_avatar, v_sender_title, v_sender_frame,
    v_alliance_id, v_summary
  )
  RETURNING id INTO v_msg_id;

  v_result := jsonb_build_object(
    'success', true,
    'message_id', v_msg_id,
    'channel', v_channel,
    'shared_body', v_summary
  );

  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'share_battle_report', v_result);

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.toggle_battle_report_favorite(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.delete_battle_report(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.share_battle_report_to_chat(uuid, text, uuid) TO authenticated;


-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- BEGIN SECTION: 20261125_step6_3_kom2_research_worldmap_rebels.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.3 (Milestone 3)
-- 1. Conquerors 5-Branch Circular Research Institute (69 Nodes across 5 branches)
--    - Branches: military (25), defense (10), art_of_war (12), support (11), economy (11)
--    - Tier I (5/5), Gate Capstones (1/1 incl. March Leadership I/II/III), Tier II (10/10)
--    - Art of War enemy debuffs, 5-stat speed/evasion buffs, Gathering Speed, Max Marches
-- 2. World Map Overhaul:
--    - ~40% Reduced resource tile density + NPC Rebel Camps (Lv.1-30)
--    - Timed Resource Gathering ('gathering' status), Recall Anytime, PvP Node Raids
--    - Commander Stamina (120/120, +1 per 5 min), Sequential Rebel Unlock & Bag Drops
-- ============================================================================

-- 1. Expand science_tech_configs CHECK constraints for 5 Branches & 16 Tier Rows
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
      AND t.relname = 'science_tech_configs'
      AND c.contype = 'c'
      AND (
        pg_get_constraintdef(c.oid) ILIKE '%branch_key%'
        OR pg_get_constraintdef(c.oid) ILIKE '%tier_row%'
      )
  LOOP
    EXECUTE format('ALTER TABLE public.science_tech_configs DROP CONSTRAINT IF EXISTS %I', v_con.conname);
  END LOOP;
END
$$;

-- 2. Seed All 69 Technologies Across the 5 Conquerors Branches
INSERT INTO public.science_tech_configs (
  tech_key, branch_key, tier_row, col_slot, name_ar, name_en, desc_ar, desc_en,
  max_level, required_center_level, prereq_tech_key, prereq_min_level,
  base_cost_cash, base_duration_secs, bonus_bps_per_level, power_per_level, unit_scope, sort_order
)
VALUES
  -- ==========================================================================
  -- BRANCH 1: MILITARY (25 Nodes, Tier Rows 1..10)
  -- ==========================================================================
  ('mil_combat_doctrine', 'military', 1, 1, 'العقيدة القتالية', 'Combat Doctrine', 'يرفع الهجوم والدفاع العام لجميع القوات +2% لكل مستوى', 'Boosts all troops attack & defense +2% per level', 5, 1, NULL, 0, 8000, 180, 200, 240, NULL, 1),

  ('mil_guards_attack', 'military', 2, 0, 'تسليح الحراس', 'Guards Firepower', 'يزيد قوة هجوم الحراس +3% لكل مستوى', 'Increases Guards attack +3% per level', 5, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'guards', 2),
  ('mil_hackers_attack', 'military', 2, 1, 'اختراق هجومي', 'Cyber Offense', 'يزيد قوة هجوم المخترقين +3% لكل مستوى', 'Increases Hackers attack +3% per level', 5, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'hackers', 3),
  ('mil_media_attack', 'military', 2, 2, 'حرب الإعلام', 'Media Blitz', 'يزيد قوة هجوم فرق الإعلام +3% لكل مستوى', 'Increases Media Teams attack +3% per level', 5, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'media', 4),
  ('mil_cargo_attack', 'military', 2, 3, 'تسليح القوافل', 'Armed Convoys', 'يزيد قوة هجوم عربات النقل +3% لكل مستوى', 'Increases Cargo Vehicles attack +3% per level', 5, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'cargo', 5),

  ('mil_leadership_1', 'military', 3, 1, 'قيادة المسيرة I', 'March Leadership I', 'بوابة مركزية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)', 'Central gate unlocking +1 concurrent march slot', 1, 2, 'mil_guards_attack', 2, 18000, 360, 100, 600, NULL, 6),

  ('mil_guards_defense', 'military', 4, 0, 'تدريع الحراس', 'Guards Armor', 'يزيد دفاع الحراس +3% لكل مستوى', 'Increases Guards defense +3% per level', 5, 3, 'mil_leadership_1', 1, 14000, 300, 300, 270, 'guards', 7),
  ('mil_hackers_defense', 'military', 4, 1, 'جدران الحماية', 'Firewall Defense', 'يزيد دفاع المخترقين +3% لكل مستوى', 'Increases Hackers defense +3% per level', 5, 3, 'mil_leadership_1', 1, 14000, 300, 300, 270, 'hackers', 8),
  ('mil_media_defense', 'military', 4, 2, 'دروع السمعة', 'PR Shielding', 'يزيد دفاع فرق الإعلام +3% لكل مستوى', 'Increases Media Teams defense +3% per level', 5, 3, 'mil_leadership_1', 1, 14000, 300, 300, 270, 'media', 9),
  ('mil_cargo_defense', 'military', 4, 3, 'تدريع الشاحنات', 'Armored Freight', 'يزيد دفاع عربات النقل +3% لكل مستوى', 'Increases Cargo Vehicles defense +3% per level', 5, 3, 'mil_leadership_1', 1, 14000, 300, 300, 270, 'cargo', 10),

  ('mil_guards_hp', 'military', 5, 0, 'حيوية الحراس', 'Guards Vitality', 'يزيد حيوية الحراس ويقلل خسائرهم +3% لكل مستوى', 'Increases Guards vitality & lowers casualties +3% per level', 5, 4, 'mil_guards_defense', 2, 18000, 380, 300, 290, 'guards', 11),
  ('mil_hackers_hp', 'military', 5, 1, 'مرونة المخترقين', 'Hackers Resilience', 'يزيد حيوية المخترقين +3% لكل مستوى', 'Increases Hackers vitality +3% per level', 5, 4, 'mil_hackers_defense', 2, 18000, 380, 300, 290, 'hackers', 12),
  ('mil_media_hp', 'military', 5, 2, 'حيوية الإعلام', 'Media Endurance', 'يزيد حيوية فرق الإعلام +3% لكل مستوى', 'Increases Media Teams vitality +3% per level', 5, 4, 'mil_media_defense', 2, 18000, 380, 300, 290, 'media', 13),
  ('mil_cargo_hp', 'military', 5, 3, 'حيوية القوافل', 'Convoy Durability', 'يزيد حيوية عربات النقل +3% لكل مستوى', 'Increases Cargo Vehicles vitality +3% per level', 5, 4, 'mil_cargo_defense', 2, 18000, 380, 300, 290, 'cargo', 14),

  ('mil_leadership_2', 'military', 6, 1, 'قيادة المسيرة II', 'March Leadership II', 'بوابة مركزية ثانية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)', 'Second gate unlocking +1 additional concurrent march slot', 1, 6, 'mil_guards_hp', 2, 32000, 600, 100, 900, NULL, 15),

  ('mil_guards_speed', 'military', 7, 0, 'تكتيكات الصدام', 'Assault Tempo', 'يرفع سرعة الضرب لدى الحراس +3% لكل مستوى', 'Boosts Guards combat strike speed +3% per level', 5, 7, 'mil_leadership_2', 1, 24000, 480, 300, 310, 'guards', 16),
  ('mil_hackers_speed', 'military', 7, 1, 'سرعة الاختراق', 'Zero-Day Blitz', 'يرفع سرعة الضرب لدى المخترقين +3% لكل مستوى', 'Boosts Hackers combat strike speed +3% per level', 5, 7, 'mil_leadership_2', 1, 24000, 480, 300, 310, 'hackers', 17),
  ('mil_media_evasion', 'military', 7, 2, 'مناورات التضليل', 'Decoy Maneuvers', 'يزيد معدل التفادي لدى فرق الإعلام +3% لكل مستوى', 'Increases Media Teams combat evasion +3% per level', 5, 7, 'mil_leadership_2', 1, 24000, 480, 300, 310, 'media', 18),
  ('mil_cargo_evasion', 'military', 7, 3, 'تفادي القوافل', 'Evasive Convoys', 'يزيد معدل التفادي لدى عربات النقل +3% لكل مستوى', 'Increases Cargo Vehicles combat evasion +3% per level', 5, 7, 'mil_leadership_2', 1, 24000, 480, 300, 310, 'cargo', 19),

  ('mil_guards_train_speed', 'military', 8, 0, 'تدريب الحراس السريع', 'Rapid Guards Drills', 'يسرّع تدريب الحراس في الثكنة +3% لكل مستوى', 'Accelerates Guards barracks training +3% per level', 10, 8, 'mil_guards_speed', 2, 28000, 540, 300, 320, 'guards', 20),
  ('mil_hackers_train_speed', 'military', 8, 1, 'تجنيد المخترقين', 'Cyber Recruitment', 'يسرّع تدريب المخترقين في الثكنة +3% لكل مستوى', 'Accelerates Hackers barracks training +3% per level', 10, 8, 'mil_hackers_speed', 2, 28000, 540, 300, 320, 'hackers', 21),
  ('mil_media_train_speed', 'military', 8, 2, 'تعبئة الإعلام', 'Media Mobilization', 'يسرّع تدريب فرق الإعلام في الثكنة +3% لكل مستوى', 'Accelerates Media barracks training +3% per level', 10, 8, 'mil_media_evasion', 2, 28000, 540, 300, 320, 'media', 22),
  ('mil_cargo_train_speed', 'military', 8, 3, 'حشد القوافل', 'Swift Convoy Drills', 'يسرّع تدريب عربات النقل في الثكنة +3% لكل مستوى', 'Accelerates Cargo barracks training +3% per level', 10, 8, 'mil_cargo_evasion', 2, 28000, 540, 300, 320, 'cargo', 23),

  ('mil_leadership_3', 'military', 9, 1, 'قيادة المسيرة III', 'March Leadership III', 'بوابة القيادة العليا تفتح مسيرة خامسة متزامنة (+1 مسيرة)', 'Supreme leadership gate unlocking your 5th concurrent march', 1, 10, 'mil_guards_train_speed', 2, 54000, 960, 100, 1400, NULL, 24),
  ('mil_march_capacity', 'military', 10, 1, 'قيادة الفيالق', 'Legion Command', 'يزيد سعة المسيرة +5% والهجوم والدفاع الشامل +2% لكل مستوى', 'Expands march capacity +5% and all troop atk/def +2% per level', 10, 12, 'mil_leadership_3', 1, 68000, 1200, 500, 480, NULL, 25),

  -- ==========================================================================
  -- BRANCH 2: DEFENSE TECH (10 Nodes, Tier Rows 1..6)
  -- ==========================================================================
  ('dev_wall_durability', 'defense', 1, 1, 'أسوار التيتانيوم', 'Titanium Perimeter', 'يرفع متانة سور الأمن الدفاعي +6% لكل مستوى', 'Boosts city perimeter wall durability +6% per level', 5, 1, NULL, 0, 9000, 200, 600, 260, NULL, 30),

  ('dev_legal_traps', 'defense', 2, 0, 'حصار قانوني', 'Legal Deterrence', 'يزيد ضرر الفخاخ القانونية +5% لكل مستوى', 'Boosts Legal Traps damage +5% per level', 5, 2, 'dev_wall_durability', 1, 14000, 300, 500, 280, NULL, 31),
  ('dev_media_traps', 'defense', 2, 1, 'تشويش إعلامي', 'Media Counter-Ops', 'يزيد ضرر الفخاخ الإعلامية +5% لكل مستوى', 'Boosts Media Traps damage +5% per level', 5, 2, 'dev_wall_durability', 1, 14000, 300, 500, 280, NULL, 32),
  ('dev_financial_traps', 'defense', 2, 2, 'مصيدة الإفلاس', 'Financial Counter-Ops', 'يزيد ضرر الفخاخ المالية +5% لكل مستوى', 'Boosts Financial Traps damage +5% per level', 5, 2, 'dev_wall_durability', 1, 14000, 300, 500, 280, NULL, 33),

  ('def_garrison_command', 'defense', 3, 1, 'عقيدة الحامية', 'Garrison Doctrine', 'بوابة مركزية ترفع دفاع قوات الحامية +8% ودفاع المدينة العام +3%', 'Central gate raising garrison defense +8% and all defense +3%', 1, 4, 'dev_wall_durability', 3, 24000, 480, 800, 700, NULL, 34),

  ('def_trap_capacity', 'defense', 4, 0, 'توسعة شبكة الفخاخ', 'Trap Grid Expansion', 'يزيد السعة القصوى لفخاخ السور +6% لكل مستوى', 'Expands maximum wall trap capacity +6% per level', 10, 5, 'def_garrison_command', 1, 22000, 460, 600, 300, NULL, 35),
  ('def_garrison_vitality', 'defense', 4, 2, 'تحصين الحامية', 'Bastion Vitality', 'يرفع حيوية القوات المدافعة عن المقر +3.5% لكل مستوى', 'Boosts garrison troop vitality when defending HQ +3.5% per level', 10, 5, 'def_garrison_command', 1, 22000, 460, 350, 310, NULL, 36),

  ('def_garrison_evasion', 'defense', 5, 0, 'مراوغة الدفاعات', 'Perimeter Evasion', 'يزيد تفادي الحامية أثناء الدفاع عن المدينة +3% لكل مستوى', 'Boosts garrison evasion while defending HQ +3% per level', 10, 7, 'def_trap_capacity', 2, 34000, 660, 300, 340, NULL, 37),
  ('def_counter_siege', 'defense', 5, 2, 'مدفعية صد الحصار', 'Counter-Siege Turrets', 'يرفع ضرر أبراج الدفاع وفخاخ السور ضد الغزاة +4% لكل مستوى', 'Boosts defensive trap/wall counter-siege power +4% per level', 10, 7, 'def_garrison_vitality', 2, 34000, 660, 400, 340, NULL, 38),

  ('dev_city_fortress', 'defense', 6, 1, 'الحصن المنيع', 'Sovereign Citadel', 'يرفع الدفاع الكلي عن المدينة ضد الغزاة +4% لكل مستوى', 'Boosts overall city defense against attackers +4% per level', 10, 9, 'def_garrison_vitality', 3, 52000, 1020, 400, 440, NULL, 39),

  -- ==========================================================================
  -- BRANCH 3: ART OF WAR — Enemy Debuffs (12 Nodes, Tier Rows 1..6)
  -- ==========================================================================
  ('aow_war_doctrine', 'art_of_war', 1, 1, 'عقيدة الحرب', 'Art of War Doctrine', 'يخفض هجوم ودفاع جيش الخصم -1.5% لكل مستوى', 'Reduces enemy army attack & defense by -1.5% per level', 5, 2, NULL, 0, 12000, 260, 150, 280, NULL, 40),

  ('aow_debuff_guards_def', 'art_of_war', 2, 0, 'كسر دروع الحراس', 'Shatter Guards Armor', 'يقلل دفاع حراس الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Guards defense by -2.5% per level', 5, 3, 'aow_war_doctrine', 1, 16000, 340, 250, 290, 'guards', 41),
  ('aow_debuff_hackers_def', 'art_of_war', 2, 1, 'تعطيل حماية الشبكة', 'Breach Cyber Shield', 'يقلل دفاع مخترقي الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Hackers defense by -2.5% per level', 5, 3, 'aow_war_doctrine', 1, 16000, 340, 250, 290, 'hackers', 42),
  ('aow_debuff_media_def', 'art_of_war', 2, 2, 'تشويش الخطوط الخلفية', 'Jam Media Lines', 'يقلل دفاع فرق إعلام الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Media Teams defense by -2.5% per level', 5, 3, 'aow_war_doctrine', 1, 16000, 340, 250, 290, 'media', 43),
  ('aow_debuff_cargo_def', 'art_of_war', 2, 3, 'تخريب قوافل الخصم', 'Armor Sabotage', 'يقلل دفاع عربات نقل الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Cargo defense by -2.5% per level', 5, 3, 'aow_war_doctrine', 1, 16000, 340, 250, 290, 'cargo', 44),

  ('aow_tactical_disruption', 'art_of_war', 3, 1, 'إرباك القيادة', 'Tactical Disruption', 'بوابة مركزية تقلل دفاع جيش الخصم بالكامل بمقدار -5%', 'Central gate reducing all enemy defense by -5%', 1, 5, 'aow_war_doctrine', 3, 28000, 560, 500, 800, NULL, 45),

  ('aow_debuff_guards_atk', 'art_of_war', 4, 0, 'إضعاف هجوم الحراس', 'Suppress Guards Strikes', 'يخفض قوة هجوم حراس الخصم -2% لكل مستوى', 'Reduces enemy Guards attack by -2% per level', 10, 6, 'aow_tactical_disruption', 1, 26000, 520, 200, 320, 'guards', 46),
  ('aow_debuff_hackers_atk', 'art_of_war', 4, 2, 'تثبيط الهجوم السيبراني', 'Dampen Cyber Strikes', 'يخفض قوة هجوم مخترقي الخصم -2% لكل مستوى', 'Reduces enemy Hackers attack by -2% per level', 10, 6, 'aow_tactical_disruption', 1, 26000, 520, 200, 320, 'hackers', 47),

  ('aow_debuff_enemy_hp', 'art_of_war', 5, 0, 'استنزاف حيوية الخصم', 'Attrition Doctrine', 'يخفض حيوية جميع قوات الخصم -2% لكل مستوى', 'Reduces all enemy troop vitality by -2% per level', 10, 8, 'aow_debuff_guards_atk', 2, 38000, 740, 200, 360, NULL, 48),
  ('aow_debuff_enemy_evasion', 'art_of_war', 5, 1, 'تتبع الأهداف', 'Target Lock', 'يخفض تفادي قوات الخصم -2.5% لكل مستوى', 'Reduces enemy troop evasion by -2.5% per level', 10, 8, 'aow_tactical_disruption', 1, 38000, 740, 250, 360, NULL, 49),
  ('aow_debuff_enemy_speed', 'art_of_war', 5, 2, 'تعطيل سرعة الخصم', 'Tempo Interference', 'يخفض سرعة ضرب قوات الخصم -2% لكل مستوى', 'Reduces enemy combat speed by -2% per level', 10, 8, 'aow_debuff_hackers_atk', 2, 38000, 740, 200, 360, NULL, 50),

  ('aow_grand_sabotage', 'art_of_war', 6, 1, 'التخريب الشامل', 'Grand Sabotage', 'يخفض هجوم وحيوية جميع قوات الخصم -2% إضافية لكل مستوى', 'Reduces enemy army attack & vitality by -2% more per level', 10, 10, 'aow_debuff_enemy_hp', 3, 62000, 1100, 200, 480, NULL, 51),

  -- ==========================================================================
  -- BRANCH 4: SUPPORT — Gathering, Hospital, Healing, Marches (11 Nodes)
  -- ==========================================================================
  ('sup_gather_speed', 'support', 1, 1, 'تقنيات التنقيب السريع', 'Swift Extraction', 'يرفع سرعة جمع الموارد من خريطة العالم +6% لكل مستوى', 'Increases World Map resource gathering speed +6% per level', 5, 1, NULL, 0, 8000, 180, 600, 240, NULL, 60),

  ('sup_hospital_capacity', 'support', 2, 0, 'توسعة أجنحة المستشفى', 'Hospital Expansion', 'يزيد سعة المستشفى لاستيعاب الجرحى +8% لكل مستوى', 'Expands hospital wounded capacity +8% per level', 10, 2, 'sup_gather_speed', 1, 15000, 320, 800, 270, NULL, 61),
  ('sup_heal_speed', 'support', 2, 1, 'الاستشفاء السريع', 'Rapid Triage', 'يسرّع علاج الجرحى في المستشفى +4% لكل مستوى', 'Speeds up wounded troop healing +4% per level', 10, 2, 'sup_gather_speed', 1, 14000, 300, 400, 260, NULL, 62),
  ('sup_heal_cost', 'support', 2, 2, 'ترشيد الدواء', 'Medical Logistics', 'يخفض تكلفة علاج الجرحى +4% لكل مستوى', 'Reduces hospital healing costs +4% per level', 5, 2, 'sup_gather_speed', 1, 13000, 280, 400, 250, NULL, 63),

  ('sup_field_logistics', 'support', 3, 1, 'الإمداد الميداني', 'Field Logistics Gate', 'بوابة مركزية ترفع سرعة الجمع +10% وسرعة المسير +5%', 'Central gate adding +10% gathering speed and +5% march speed', 1, 4, 'sup_gather_speed', 3, 22000, 440, 1000, 650, NULL, 64),

  ('sup_march_speed', 'support', 4, 0, 'مسير القوافل السريع', 'Forced March', 'يزيد سرعة سير الجنود والمسيرات +4% لكل مستوى', 'Boosts world march travel speed +4% per level', 10, 5, 'sup_field_logistics', 1, 20000, 420, 400, 290, NULL, 65),
  ('sup_return_speed', 'support', 4, 1, 'انسحاب تكتيكي', 'Swift Return', 'يزيد سرعة عودة المسيرات +5% لكل مستوى', 'Accelerates march return speed +5% per level', 10, 5, 'sup_field_logistics', 1, 20000, 420, 500, 290, NULL, 66),
  ('sup_gather_speed_2', 'support', 4, 2, 'التنقيب المتقدم', 'Deep Vein Extraction', 'يرفع سرعة جمع الموارد من الخريطة +7% لكل مستوى', 'Boosts World Map gathering speed +7% per level', 10, 5, 'sup_field_logistics', 1, 22000, 460, 700, 310, NULL, 67),

  ('sup_hideout_capacity', 'support', 5, 0, 'توسعة المخبأ', 'Deep Bunker', 'يرفع سعة المخبأ لإيواء القوات +6% لكل مستوى', 'Expands troop shelter capacity +6% per level', 10, 7, 'sup_hospital_capacity', 3, 30000, 620, 600, 330, NULL, 68),
  ('sup_rally_logistics', 'support', 5, 2, 'لوجستيات الحشود', 'Rally Logistics', 'يعزز تنسيق وسرعة حشود التحالف +5% لكل مستوى', 'Boosts alliance rally coordination & speed +5% per level', 10, 7, 'sup_march_speed', 3, 34000, 700, 500, 350, NULL, 69),

  ('sup_vault_protection', 'support', 6, 1, 'تشفير الخزينة', 'Vault Encryption', 'يزيد سعة الحماية بالخزينة والمستودع +6% لكل مستوى', 'Strengthens protected vault & storage caps +6% per level', 10, 9, 'sup_hideout_capacity', 3, 46000, 880, 600, 390, NULL, 70),

  -- ==========================================================================
  -- BRANCH 5: RESOURCES & DEVELOPMENT (11 Nodes, Tier Rows 1..6)
  -- ==========================================================================
  ('eco_city_revenue', 'economy', 1, 1, 'إيرادات المشاريع', 'Project Revenues', 'يرفع عوائد مشاريع المدينة عند التحصيل +3% لكل مستوى', 'Boosts city operating revenue on collection +3% per level', 5, 1, NULL, 0, 8500, 200, 300, 240, NULL, 80),

  ('dev_construction_speed', 'economy', 2, 0, 'هندسة التشييد', 'Construction Speed', 'يسرّع بناء وتطوير جميع المباني +3.5% لكل مستوى', 'Accelerates all building upgrades +3.5% per level', 10, 1, 'eco_city_revenue', 1, 11000, 240, 350, 260, NULL, 81),
  ('dev_research_speed', 'economy', 2, 1, 'منهجية الأبحاث', 'Research Acceleration', 'يسرّع جميع الأبحاث العلمية في المعهد +4% لكل مستوى', 'Accelerates all institute science research +4% per level', 10, 1, 'eco_city_revenue', 1, 11000, 240, 400, 260, NULL, 82),
  ('dev_construction_cost', 'economy', 2, 2, 'اقتصاد المواد', 'Cost Architecture', 'يخفض تكلفة ترقية المباني +3% لكل مستوى', 'Reduces building upgrade resource & cash cost +3% per level', 5, 2, 'eco_city_revenue', 1, 12000, 260, 300, 250, NULL, 83),

  ('eco_supply_efficiency', 'economy', 3, 1, 'سلاسل التوريد المتكاملة', 'Supply Chain Gate', 'بوابة مركزية ترفع سرعة الجمع +5% وعائد التوريد +6%', 'Central gate adding +5% gather speed and +6% supply efficiency', 1, 3, 'eco_city_revenue', 2, 20000, 400, 600, 620, NULL, 84),

  ('eco_agro_yield', 'economy', 4, 0, 'الهندسة الزراعية', 'Agro Engineering', 'يرفع إنتاج المزارع والصوامع +3% لكل مستوى', 'Boosts farm & grain silo output +3% per level', 10, 4, 'eco_supply_efficiency', 1, 18000, 380, 300, 280, NULL, 85),
  ('eco_industrial_output', 'economy', 4, 1, 'الأتمتة الصناعية', 'Industrial Automation', 'يعزز أرباح المصانع والمسابك +3% لكل مستوى', 'Enhances factories & iron foundry output +3% per level', 10, 5, 'eco_supply_efficiency', 1, 24000, 520, 300, 300, NULL, 86),
  ('eco_cargo_load', 'economy', 4, 2, 'حمولة القوافل', 'Heavy Cargo Payload', 'يزيد حمولة الغنائم والجمع في المسيرات +5% لكل مستوى', 'Increases march loot & gather load capacity +5% per level', 10, 4, 'eco_supply_efficiency', 1, 18000, 380, 500, 280, NULL, 87),

  ('eco_aviation_profit', 'economy', 5, 0, 'اقتصاديات الطيران', 'Aviation Economics', 'يزيد أرباح رحلات المطار الدولي +3% لكل مستوى', 'Increases International Airport flight revenue +3% per level', 10, 6, 'eco_cargo_load', 3, 30000, 640, 300, 320, NULL, 88),
  ('eco_space_mining', 'economy', 5, 2, 'التعدين الكوني', 'Cosmic Mining', 'يرفع عوائد المحطة الفضائية والمعادن +3% لكل مستوى', 'Boosts cosmic exchange & mining payouts +3% per level', 10, 8, 'eco_industrial_output', 3, 46000, 900, 300, 360, NULL, 89),

  ('eco_empire_treasury', 'economy', 6, 1, 'الخزينة الملكية', 'Royal Treasury', 'مضاعف شامل لأرباح المدينة +4% لكل مستوى', 'Extra global city revenue multiplier +4% per level', 10, 10, 'eco_space_mining', 3, 58000, 1100, 400, 440, NULL, 90)
ON CONFLICT (tech_key) DO UPDATE SET
  branch_key = EXCLUDED.branch_key,
  tier_row = EXCLUDED.tier_row,
  col_slot = EXCLUDED.col_slot,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  desc_ar = EXCLUDED.desc_ar,
  desc_en = EXCLUDED.desc_en,
  max_level = EXCLUDED.max_level,
  required_center_level = EXCLUDED.required_center_level,
  prereq_tech_key = EXCLUDED.prereq_tech_key,
  prereq_min_level = EXCLUDED.prereq_min_level,
  base_cost_cash = EXCLUDED.base_cost_cash,
  base_duration_secs = EXCLUDED.base_duration_secs,
  bonus_bps_per_level = EXCLUDED.bonus_bps_per_level,
  power_per_level = EXCLUDED.power_per_level,
  unit_scope = EXCLUDED.unit_scope,
  sort_order = EXCLUDED.sort_order;

UPDATE public.science_tech_configs
SET branch_key = 'economy'
WHERE branch_key NOT IN ('military', 'defense', 'art_of_war', 'support', 'economy');

ALTER TABLE public.science_tech_configs
  ADD CONSTRAINT science_tech_configs_branch_key_check
    CHECK (branch_key IN ('military', 'defense', 'art_of_war', 'support', 'economy')),
  ADD CONSTRAINT science_tech_configs_tier_row_check
    CHECK (tier_row BETWEEN 1 AND 16);

-- 3. Update _science_finalize_due_locked & speedup_science_research to clamp by science_tech_configs.max_level
CREATE OR REPLACE FUNCTION public._science_finalize_due_locked(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_completed int := 0;
BEGIN
  UPDATE public.player_science_research r
  SET level = LEAST(COALESCE(c.max_level, 10), r.level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = p_now
  FROM public.science_tech_configs c
  WHERE c.tech_key = r.tech_key
    AND r.user_id = p_user_id
    AND r.upgrading_ends_at IS NOT NULL
    AND r.upgrading_ends_at <= p_now;
  GET DIAGNOSTICS v_completed = ROW_COUNT;

  IF v_completed > 0 THEN
    PERFORM public.recalculate_player_power_score(p_user_id);
  END IF;
  RETURN v_completed;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_science_research(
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
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_profile_json jsonb;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean;
  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF NOT FOUND OR v_prog.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_prog.upgrading_ends_at - v_now)))::int);
  v_cost_bullion := CASE WHEN v_rem_secs <= 0 THEN 0 ELSE public.compute_bullion_speedup_cost(v_rem_secs) END;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for research speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost_bullion
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_science_research
  SET level = LEAST(COALESCE(v_cfg.max_level, 10), level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('bullion_spent', v_cost_bullion, 'tech_key', v_clean);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4. Update get_player_research_bonuses(uuid) with 5-Branch Stats, Debuffs, Gather Speed & Extra Marches
CREATE OR REPLACE FUNCTION public.get_player_research_bonuses(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_doctrine int := 0;
  v_legion_cap int := 0;
  v_extra_marches int := 0;
  v_guards_atk int := 0;
  v_guards_def int := 0;
  v_guards_hp int := 0;
  v_guards_spd int := 0;
  v_guards_trn int := 0;
  v_hackers_atk int := 0;
  v_hackers_def int := 0;
  v_hackers_hp int := 0;
  v_hackers_spd int := 0;
  v_hackers_trn int := 0;
  v_media_atk int := 0;
  v_media_def int := 0;
  v_media_hp int := 0;
  v_media_eva int := 0;
  v_media_trn int := 0;
  v_cargo_atk int := 0;
  v_cargo_def int := 0;
  v_cargo_hp int := 0;
  v_cargo_eva int := 0;
  v_cargo_trn int := 0;
  v_mil_all_atk int := 0;
  v_mil_all_def int := 0;

  v_def_wall int := 0;
  v_def_legal int := 0;
  v_def_media int := 0;
  v_def_fin int := 0;
  v_def_garrison_def int := 0;
  v_def_trap_cap int := 0;
  v_def_garrison_vit int := 0;
  v_def_garrison_eva int := 0;
  v_def_counter_siege int := 0;
  v_def_fortress int := 0;

  v_debuff_all_atk int := 0;
  v_debuff_all_def int := 0;
  v_debuff_guards_def int := 0;
  v_debuff_hackers_def int := 0;
  v_debuff_media_def int := 0;
  v_debuff_cargo_def int := 0;
  v_debuff_guards_atk int := 0;
  v_debuff_hackers_atk int := 0;
  v_debuff_all_hp int := 0;
  v_debuff_eva int := 0;
  v_debuff_spd int := 0;

  v_sup_heal_spd int := 0;
  v_sup_heal_cost int := 0;
  v_sup_hosp_cap int := 0;
  v_sup_march_spd int := 0;
  v_sup_return_spd int := 0;
  v_sup_hideout_cap int := 0;
  v_sup_vault_prot int := 0;
  v_sup_rally int := 0;
  v_sup_gather_spd int := 0;

  v_eco_city_rev int := 0;
  v_eco_supply_eff int := 0;
  v_eco_cargo_load int := 0;
  v_eco_agro int := 0;
  v_eco_ind int := 0;
  v_eco_air int := 0;
  v_eco_space int := 0;
  v_eco_treasury int := 0;
  v_dev_build_spd int := 0;
  v_dev_build_cost int := 0;
  v_dev_res_spd int := 0;

  v_power int := 0;
  v_row record;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.player_science_research') IS NULL THEN
    RETURN jsonb_build_object('total_science_power', 0, 'mil_extra_marches', 0);
  END IF;

  FOR v_row IN
    SELECT r.tech_key, r.level, c.bonus_bps_per_level, c.power_per_level
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id AND r.level > 0
  LOOP
    v_power := v_power + (v_row.level * v_row.power_per_level);
    CASE v_row.tech_key
      WHEN 'mil_combat_doctrine' THEN v_doctrine := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_leadership_1' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_2' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_3' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_march_capacity' THEN
        v_legion_cap := v_row.level * v_row.bonus_bps_per_level;
        v_mil_all_atk := v_mil_all_atk + (v_row.level * 200);
        v_mil_all_def := v_mil_all_def + (v_row.level * 200);
      WHEN 'mil_guards_attack' THEN v_guards_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_defense' THEN v_guards_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_hp' THEN v_guards_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_speed' THEN v_guards_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_train_speed' THEN v_guards_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_attack' THEN v_hackers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_defense' THEN v_hackers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_hp' THEN v_hackers_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_speed' THEN v_hackers_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_train_speed' THEN v_hackers_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_attack' THEN v_media_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_defense' THEN v_media_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_hp' THEN v_media_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_evasion' THEN v_media_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_train_speed' THEN v_media_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_attack' THEN v_cargo_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_defense' THEN v_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_hp' THEN v_cargo_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_evasion' THEN v_cargo_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_train_speed' THEN v_cargo_trn := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'dev_wall_durability' THEN v_def_wall := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_legal_traps' THEN v_def_legal := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_media_traps' THEN v_def_media := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_financial_traps' THEN v_def_fin := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_command' THEN
        v_def_garrison_def := v_def_garrison_def + (v_row.level * 800);
        v_mil_all_def := v_mil_all_def + (v_row.level * 300);
      WHEN 'def_trap_capacity' THEN v_def_trap_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_vitality' THEN v_def_garrison_vit := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_evasion' THEN v_def_garrison_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_counter_siege' THEN v_def_counter_siege := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_city_fortress' THEN v_def_fortress := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'aow_war_doctrine' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_guards_def' THEN v_debuff_guards_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_hackers_def' THEN v_debuff_hackers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_media_def' THEN v_debuff_media_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_cargo_def' THEN v_debuff_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_tactical_disruption' THEN v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_guards_atk' THEN v_debuff_guards_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_hackers_atk' THEN v_debuff_hackers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_hp' THEN v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_enemy_evasion' THEN v_debuff_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_speed' THEN v_debuff_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_grand_sabotage' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);

      WHEN 'sup_gather_speed' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_heal_speed' THEN v_sup_heal_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_cost' THEN v_sup_heal_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hospital_capacity' THEN v_sup_hosp_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_field_logistics' THEN
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
        v_sup_march_spd := v_sup_march_spd + (v_row.level * 500);
      WHEN 'sup_march_speed' THEN v_sup_march_spd := v_sup_march_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_return_speed' THEN v_sup_return_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_gather_speed_2' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_hideout_capacity' THEN v_sup_hideout_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_vault_protection' THEN v_sup_vault_prot := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_rally_logistics' THEN v_sup_rally := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'eco_city_revenue' THEN v_eco_city_rev := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_supply_efficiency' THEN
        v_eco_supply_eff := v_row.level * v_row.bonus_bps_per_level;
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * 500);
      WHEN 'eco_cargo_load' THEN v_eco_cargo_load := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_agro_yield' THEN v_eco_agro := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_industrial_output' THEN v_eco_ind := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_aviation_profit' THEN v_eco_air := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_space_mining' THEN v_eco_space := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_empire_treasury' THEN v_eco_treasury := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_speed' THEN v_dev_build_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_cost' THEN v_dev_build_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_research_speed' THEN v_dev_res_spd := v_row.level * v_row.bonus_bps_per_level;
      ELSE NULL;
    END CASE;
  END LOOP;

  v_mil_all_atk := v_mil_all_atk + v_doctrine;
  v_mil_all_def := v_mil_all_def + v_doctrine;

  RETURN jsonb_build_object(
    'mil_all_attack_bps', v_mil_all_atk,
    'mil_all_defense_bps', v_mil_all_def,
    'mil_march_capacity_bps', v_legion_cap,
    'mil_extra_marches', v_extra_marches,
    'guards_attack_bps', v_guards_atk,
    'guards_defense_bps', v_guards_def,
    'guards_hp_bps', v_guards_hp,
    'guards_speed_bps', v_guards_spd,
    'guards_train_speed_bps', v_guards_trn,
    'hackers_attack_bps', v_hackers_atk,
    'hackers_defense_bps', v_hackers_def,
    'hackers_hp_bps', v_hackers_hp,
    'hackers_speed_bps', v_hackers_spd,
    'hackers_train_speed_bps', v_hackers_trn,
    'media_attack_bps', v_media_atk,
    'media_defense_bps', v_media_def,
    'media_hp_bps', v_media_hp,
    'media_evasion_bps', v_media_eva,
    'media_train_speed_bps', v_media_trn,
    'cargo_attack_bps', v_cargo_atk,
    'cargo_defense_bps', v_cargo_def,
    'cargo_hp_bps', v_cargo_hp,
    'cargo_evasion_bps', v_cargo_eva,
    'cargo_train_speed_bps', v_cargo_trn,
    'def_wall_hp_bps', v_def_wall,
    'dev_wall_hp_bps', v_def_wall,
    'dev_legal_traps_bps', v_def_legal + v_def_counter_siege,
    'dev_media_traps_bps', v_def_media + v_def_counter_siege,
    'dev_financial_traps_bps', v_def_fin + v_def_counter_siege,
    'def_garrison_defense_bps', v_def_garrison_def,
    'def_trap_capacity_bps', v_def_trap_cap,
    'def_garrison_vitality_bps', v_def_garrison_vit,
    'def_garrison_evasion_bps', v_def_garrison_eva,
    'def_counter_siege_bps', v_def_counter_siege,
    'dev_city_fortress_bps', v_def_fortress
  ) || jsonb_build_object(
    'debuff_enemy_all_attack_bps', LEAST(5500, v_debuff_all_atk),
    'debuff_enemy_all_defense_bps', LEAST(5500, v_debuff_all_def),
    'debuff_enemy_guards_defense_bps', LEAST(5500, v_debuff_guards_def),
    'debuff_enemy_hackers_defense_bps', LEAST(5500, v_debuff_hackers_def),
    'debuff_enemy_media_defense_bps', LEAST(5500, v_debuff_media_def),
    'debuff_enemy_cargo_defense_bps', LEAST(5500, v_debuff_cargo_def),
    'debuff_enemy_guards_attack_bps', LEAST(5500, v_debuff_guards_atk),
    'debuff_enemy_hackers_attack_bps', LEAST(5500, v_debuff_hackers_atk),
    'debuff_enemy_all_hp_bps', LEAST(5500, v_debuff_all_hp),
    'debuff_enemy_evasion_bps', LEAST(5500, v_debuff_eva),
    'debuff_enemy_speed_bps', LEAST(5500, v_debuff_spd),
    'sup_gather_speed_bps', v_sup_gather_spd,
    'sup_heal_speed_bps', v_sup_heal_spd,
    'sup_heal_cost_reduction_bps', LEAST(5000, v_sup_heal_cost),
    'sup_hospital_cap_bps', v_sup_hosp_cap,
    'sup_march_speed_bps', v_sup_march_spd,
    'sup_return_speed_bps', v_sup_return_spd,
    'sup_hideout_cap_bps', v_sup_hideout_cap,
    'sup_vault_prot_bps', v_sup_vault_prot,
    'sup_rally_logistics_bps', v_sup_rally,
    'eco_city_revenue_bps', v_eco_city_rev,
    'eco_supply_efficiency_bps', LEAST(4000, v_eco_supply_eff),
    'eco_cargo_load_bps', v_eco_cargo_load,
    'eco_agro_yield_bps', v_eco_agro,
    'eco_industrial_output_bps', v_eco_ind,
    'eco_aviation_profit_bps', v_eco_air,
    'eco_space_mining_bps', v_eco_space,
    'eco_empire_treasury_bps', v_eco_treasury,
    'dev_construction_speed_bps', v_dev_build_spd,
    'dev_construction_cost_bps', LEAST(4000, v_dev_build_cost),
    'dev_research_speed_bps', v_dev_res_spd,
    'total_science_power', v_power
  );
END;
$$;

-- 5. Update start_science_research branch resource weights for all 5 branches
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
  v_res_speed_bps := COALESCE(NULLIF(v_sci_bonuses->>'dev_research_speed_bps', '')::int, 0);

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
  SET
    cash = cash - v_cost_cash,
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

-- Wire Trap Capacity research into build_defense_traps
CREATE OR REPLACE FUNCTION public.build_defense_traps(
  p_trap_type text,
  p_quantity int,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_trap_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_sci jsonb := '{}'::jsonb;
  v_trap_cap_bps int := 0;
  v_trap_cap int;
  v_current_total int;
  v_cash_cost bigint;
  v_food_cost bigint;
  v_iron_cost bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('legal_trap', 'media_trap', 'financial_trap') THEN RAISE EXCEPTION 'Invalid trap type'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN RAISE EXCEPTION 'Trap quantity must be between 1 and 500'; END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  v_defense := public.ensure_defense_row(v_user_id);
  SELECT * INTO v_defense FROM public.player_city_defenses WHERE user_id = v_user_id FOR UPDATE;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
  END IF;
  v_trap_cap_bps := COALESCE(NULLIF(v_sci->>'def_trap_capacity_bps', '')::int, 0);
  v_trap_cap := ROUND((50 + v_defense.wall_level * 40)::numeric * (1.0 + v_trap_cap_bps::numeric / 10000.0))::int;
  v_current_total := v_defense.legal_traps + v_defense.media_traps + v_defense.financial_traps;
  IF (v_current_total + p_quantity) > v_trap_cap THEN
    RAISE EXCEPTION 'TRAP_CAPACITY_EXCEEDED:Wall trap capacity is %', v_trap_cap;
  END IF;

  v_cash_cost := 75::bigint * p_quantity;
  v_food_cost := 25::bigint * p_quantity;
  v_iron_cost := 25::bigint * p_quantity;

  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for traps';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0) < v_food_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for traps';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0) < v_iron_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for traps';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cash_cost,
      food = food - v_food_cost,
      iron = iron - v_iron_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_city_defenses
  SET legal_traps = legal_traps + CASE WHEN v_clean_type = 'legal_trap' THEN p_quantity ELSE 0 END,
      media_traps = media_traps + CASE WHEN v_clean_type = 'media_trap' THEN p_quantity ELSE 0 END,
      financial_traps = financial_traps + CASE WHEN v_clean_type = 'financial_trap' THEN p_quantity ELSE 0 END,
      updated_at = v_now
  WHERE user_id = v_user_id
  RETURNING * INTO v_defense;

  v_result := jsonb_build_object(
    'success', true,
    'defense', to_jsonb(v_defense),
    'cash_spent', v_cash_cost,
    'food_spent', v_food_cost,
    'iron_spent', v_iron_cost
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'build_defense_traps', v_result);
  RETURN v_result;
END;
$$;

-- 6. Seed Rebel Bag Drops in bag_item_catalog so FK in player_bag_items never fails
INSERT INTO public.bag_item_catalog (
  item_key, category, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, rarity, sort_order, is_usable
) VALUES
  ('hero_shard_generic', 'hero', 'شظايا بطل عامة', 'Hero Shard', 'تُستخدم لفتح الأبطال وترقية نجومهم في المرحلة 4.', 'Used to recruit and star-up Heroes in Milestone 4.', 'hero_shard_future', 1, 'rare', 52, false),
  ('crystal_red_lv1', 'crystal', 'كريستال أحمر Lv.1 (هجوم)', 'Red Crystal Lv.1 (Attack)', 'يركّب في منافذ العتاد لزيادة الهجوم في المرحلة 4.', 'Gear socket crystal granting Attack % in Milestone 4.', 'crystal_future', 1, 'rare', 61, false),
  ('crystal_blue_lv1', 'crystal', 'كريستال أزرق Lv.1 (دفاع)', 'Blue Crystal Lv.1 (Defense)', 'يركّب في منافذ العتاد لزيادة الدفاع في المرحلة 4.', 'Gear socket crystal granting Defense % in Milestone 4.', 'crystal_future', 1, 'rare', 62, false),
  ('crystal_green_lv1', 'crystal', 'كريستال أخضر Lv.1 (حيوية)', 'Green Crystal Lv.1 (Vitality)', 'يركّب في منافذ العتاد لزيادة الحيوية في المرحلة 4.', 'Gear socket crystal granting Vitality % in Milestone 4.', 'crystal_future', 1, 'rare', 63, false),
  ('crystal_purple_lv1', 'crystal', 'كريستال بنفسجي Lv.1 (سرعة وتفادي)', 'Purple Crystal Lv.1 (Spd/Eva)', 'يركّب في منافذ العتاد لزيادة السرعة والتفادي في المرحلة 4.', 'Gear socket crystal granting Speed & Evasion % in Milestone 4.', 'crystal_future', 1, 'rare', 64, false),
  ('crystal_red_lv2', 'crystal', 'كريستال أحمر Lv.2 (هجوم)', 'Red Crystal Lv.2 (Attack)', 'كريستال مطوّر لمنافذ العتاد القتالية.', 'Upgraded Attack % gear crystal.', 'crystal_future', 2, 'epic', 65, false),
  ('crystal_blue_lv2', 'crystal', 'كريستال أزرق Lv.2 (دفاع)', 'Blue Crystal Lv.2 (Defense)', 'كريستال مطوّر لمنافذ العتاد الدفاعية.', 'Upgraded Defense % gear crystal.', 'crystal_future', 2, 'epic', 66, false)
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

-- 7. Commander Rebel Progress, Stamina Regen & Concurrent March Limit Helpers
ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS max_rebel_level_defeated int NOT NULL DEFAULT 0 CHECK (max_rebel_level_defeated BETWEEN 0 AND 30);

CREATE OR REPLACE FUNCTION public.compute_effective_stamina(
  p_stamina int,
  p_stamina_max int,
  p_updated_at timestamptz,
  p_now timestamptz DEFAULT timezone('utc', now())
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN COALESCE(p_stamina, 120) >= COALESCE(p_stamina_max, 120) THEN COALESCE(p_stamina, 120)
    ELSE LEAST(
      COALESCE(p_stamina_max, 120),
      GREATEST(0, COALESCE(p_stamina, 0)) +
      FLOOR(GREATEST(0, EXTRACT(EPOCH FROM (p_now - COALESCE(p_updated_at, p_now)))) / 300.0)::int
    )
  END;
$$;

CREATE OR REPLACE FUNCTION public.compute_player_max_marches(p_user_id uuid)
RETURNS int
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sci jsonb := '{}'::jsonb;
  v_vip jsonb := '{}'::jsonb;
  v_extra_sci int := 0;
  v_extra_vip int := 0;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN 2;
  END IF;
  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(p_user_id);
    v_extra_sci := COALESCE(NULLIF(v_sci->>'mil_extra_marches', '')::int, 0);
  END IF;
  IF to_regprocedure('public.get_player_vip_bonuses(uuid)') IS NOT NULL THEN
    v_vip := public.get_player_vip_bonuses(p_user_id);
    v_extra_vip := COALESCE(NULLIF(v_vip->>'extra_march_slots', '')::int, 0);
  END IF;
  RETURN LEAST(7, GREATEST(2, 2 + v_extra_sci + v_extra_vip));
END;
$$;

-- 8. World Map Tiles Schema (Add rebel_camp & Node Occupation), Reduced Density (-40%), Timed Gathering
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
      AND t.relname = 'world_map_tiles'
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ILIKE '%tile_type%'
  LOOP
    EXECUTE format('ALTER TABLE public.world_map_tiles DROP CONSTRAINT IF EXISTS %I', v_con.conname);
  END LOOP;
END
$$;

ALTER TABLE public.world_map_tiles
  ADD CONSTRAINT world_map_tiles_tile_type_check CHECK (
    tile_type IN (
      'global_exchange',
      'player_hq',
      'oil_well',
      'mineral_mine',
      'farmland',
      'power_plant',
      'pve_firm',
      'rebel_camp'
    )
  ),
  ADD COLUMN IF NOT EXISTS occupying_march_id uuid NULL,
  ADD COLUMN IF NOT EXISTS occupying_user_id uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS occupying_owner_name text NULL,
  ADD COLUMN IF NOT EXISTS occupying_alliance_tag text NULL,
  ADD COLUMN IF NOT EXISTS occupying_ends_at timestamptz NULL;

CREATE INDEX IF NOT EXISTS idx_world_map_tiles_occupier ON public.world_map_tiles (occupying_user_id) WHERE occupying_user_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.seed_world_map_chunk(
  p_chunk_x int,
  p_chunk_y int
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cx int := GREATEST(0, LEAST(19, p_chunk_x));
  v_cy int := GREATEST(0, LEAST(19, p_chunk_y));
  v_inserted_chunk int;
  v_x int;
  v_y int;
  v_hash int;
  v_roll int;
  v_dist numeric;
  v_level int;
  v_rebel_lvl int;
  v_tile_type text;
  v_capacity bigint;
  v_firm_name text;
  v_power bigint;
BEGIN
  INSERT INTO public.world_map_seeded_chunks (chunk_x, chunk_y)
  VALUES (v_cx, v_cy)
  ON CONFLICT (chunk_x, chunk_y) DO NOTHING;

  GET DIAGNOSTICS v_inserted_chunk = ROW_COUNT;
  IF v_inserted_chunk = 0 THEN
    RETURN;
  END IF;

  FOR v_x IN (v_cx * 10)..(v_cx * 10 + 9)
  LOOP
    FOR v_y IN (v_cy * 10)..(v_cy * 10 + 9)
    LOOP
      IF v_x BETWEEN 99 AND 101 AND v_y BETWEEN 99 AND 101 THEN
        CONTINUE;
      END IF;

      v_hash := abs(hashtext(v_x::text || ':' || v_y::text || ':kom_v2'));
      v_roll := v_hash % 100;
      IF v_roll >= 15 THEN
        CONTINUE;
      END IF;

      v_dist := sqrt(power(v_x - 100, 2) + power(v_y - 100, 2));
      v_level := GREATEST(1, LEAST(10, 10 - FLOOR(v_dist / 16.0)::int + (v_hash % 2)));

      IF v_roll < 9 THEN
        -- ~40% fewer resource tiles than v1 (9% vs 14.4% density)
        CASE ((v_hash / 100) % 4)
          WHEN 0 THEN
            v_tile_type := 'oil_well';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'بئر بترول';
          WHEN 1 THEN
            v_tile_type := 'mineral_mine';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'منجم معادن';
          WHEN 2 THEN
            v_tile_type := 'farmland';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'أرض زراعية';
          ELSE
            v_tile_type := 'power_plant';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'محطة طاقة';
        END CASE;
        v_power := 0;
      ELSIF v_roll BETWEEN 9 AND 12 THEN
        -- NPC Rebel Camps Lv.1..30 (guaranteed mix of low Lv.1-10 near outer zones & up to Lv.30 inside)
        v_rebel_lvl := GREATEST(1, LEAST(30,
          CASE WHEN (v_hash / 17) % 3 = 0 THEN 1 + ((v_hash / 29) % 10)
               ELSE LEAST(30, 1 + FLOOR(GREATEST(0, 141 - v_dist) / 4.8)::int + ((v_hash / 7) % 4))
          END
        ));
        v_tile_type := 'rebel_camp';
        v_level := v_rebel_lvl;
        v_capacity := 0;
        v_firm_name := 'معسكر متمردين Lv.' || v_rebel_lvl::text;
        v_power := (250 * v_rebel_lvl + 95 * v_rebel_lvl * v_rebel_lvl)::bigint;
      ELSE
        v_tile_type := 'pve_firm';
        v_capacity := 0;
        v_firm_name := 'شركة منافسة Lv.' || v_level::text;
        v_power := v_level * 650::bigint;
      END IF;

      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level, owner_name, owner_power, resource_remaining, resource_capacity
      )
      VALUES (
        v_x, v_y, v_tile_type, v_level, v_firm_name, v_power, v_capacity, v_capacity
      )
      ON CONFLICT (x, y) DO NOTHING;
    END LOOP;
  END LOOP;
END;
$$;

-- One-time idempotent thinning (-40% unoccupied resource nodes) + Rebel seeding in already-seeded chunks
DO $$
DECLARE
  v_chunk record;
  v_x int;
  v_y int;
  v_hash int;
  v_roll int;
  v_dist numeric;
  v_rebel_lvl int;
  v_has_rebel boolean := false;
BEGIN
  IF to_regclass('public.world_map_tiles') IS NULL THEN
    RETURN;
  END IF;

  SELECT EXISTS (SELECT 1 FROM public.world_map_tiles WHERE tile_type = 'rebel_camp') INTO v_has_rebel;
  IF NOT v_has_rebel THEN
    DELETE FROM public.world_map_tiles
    WHERE tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
      AND occupying_march_id IS NULL
      AND (abs(hashtext(x::text || ':' || y::text || ':thin_v2')) % 10) < 4;

    FOR v_chunk IN SELECT chunk_x, chunk_y FROM public.world_map_seeded_chunks LOOP
      FOR v_x IN (v_chunk.chunk_x * 10)..(v_chunk.chunk_x * 10 + 9) LOOP
        FOR v_y IN (v_chunk.chunk_y * 10)..(v_chunk.chunk_y * 10 + 9) LOOP
          IF v_x BETWEEN 99 AND 101 AND v_y BETWEEN 99 AND 101 THEN CONTINUE; END IF;
          v_hash := abs(hashtext(v_x::text || ':' || v_y::text || ':kom_v2'));
          v_roll := v_hash % 100;
          IF v_roll BETWEEN 9 AND 12 THEN
            v_dist := sqrt(power(v_x - 100, 2) + power(v_y - 100, 2));
            v_rebel_lvl := GREATEST(1, LEAST(30,
              CASE WHEN (v_hash / 17) % 3 = 0 THEN 1 + ((v_hash / 29) % 10)
                   ELSE LEAST(30, 1 + FLOOR(GREATEST(0, 141 - v_dist) / 4.8)::int + ((v_hash / 7) % 4))
              END
            ));
            INSERT INTO public.world_map_tiles (
              x, y, tile_type, level, owner_name, owner_power, resource_remaining, resource_capacity
            )
            VALUES (
              v_x, v_y, 'rebel_camp', v_rebel_lvl,
              'معسكر متمردين Lv.' || v_rebel_lvl::text,
              (250 * v_rebel_lvl + 95 * v_rebel_lvl * v_rebel_lvl)::bigint,
              0, 0
            )
            ON CONFLICT (x, y) DO NOTHING;
          END IF;
        END LOOP;
      END LOOP;
    END LOOP;
  END IF;
END
$$;

-- 9. Update world_marches Schema for Timed Gathering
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
      AND t.relname = 'world_marches'
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ILIKE '%status%'
  LOOP
    EXECUTE format('ALTER TABLE public.world_marches DROP CONSTRAINT IF EXISTS %I', v_con.conname);
  END LOOP;
END
$$;

ALTER TABLE public.world_marches
  ADD CONSTRAINT world_marches_status_check
    CHECK (status IN ('marching', 'gathering', 'returning', 'completed', 'cancelled')),
  ADD COLUMN IF NOT EXISTS gathering_started_at timestamptz NULL,
  ADD COLUMN IF NOT EXISTS gathering_ends_at timestamptz NULL,
  ADD COLUMN IF NOT EXISTS gather_rate_per_sec numeric NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS target_resource_cap bigint NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS idx_world_marches_gathering ON public.world_marches (status, gathering_ends_at) WHERE status = 'gathering';

-- 10. Update dispatch_world_march with Max Marches, Sequential Rebel Unlock & Stamina Cost
CREATE OR REPLACE FUNCTION public.dispatch_world_march(
  p_march_type text,
  p_target_x int,
  p_target_y int,
  p_units jsonb,
  p_idempotency_key uuid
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

  -- Rebel Camp sequential level unlock & Commander Stamina check (-10 per attack)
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

  -- Only drop Peace Shield for PvP targets (player_hq, global_exchange, or resource tile PvP)
  IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type NOT IN ('rebel_camp', 'pve_firm') THEN
    UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id OR user_id = v_user_id;
    UPDATE public.world_map_tiles SET shield_ends_at = NULL WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_normalized_units := public.reserve_units_for_march(v_user_id, p_units);

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0);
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
    units, departed_at, arrives_at, returns_at, status
  )
  VALUES (
    p_idempotency_key, v_user_id, v_owner_name, v_clean_type,
    v_origin_x, v_origin_y, p_target_x, p_target_y,
    COALESCE(v_target.owner_name, v_target.tile_type),
    v_normalized_units, v_now, v_arrives_at, v_returns_at, 'marching'
  )
  RETURNING * INTO v_inserted;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_inserted), 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'dispatch_world_march', v_result);
  RETURN v_result;
END;
$$;

-- 11. Recall Active or Gathering March Anytime (Awards proportional gathered resources)
CREATE OR REPLACE FUNCTION public.recall_world_march(
  p_march_id uuid,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_existing jsonb;
  v_march public.world_marches%ROWTYPE;
  v_target public.world_map_tiles%ROWTYPE;
  v_sci jsonb;
  v_return_speed_bps int := 0;
  v_march_speed_bps int := 0;
  v_elapsed_secs int := 5;
  v_return_secs int := 10;
  v_gathered bigint := 0;
  v_loot_cash bigint := 0;
  v_loot_food bigint := 0;
  v_loot_iron bigint := 0;
  v_loot_oil bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  SELECT * INTO v_march
  FROM public.world_marches
  WHERE id = p_march_id
    AND owner_user_id = v_user_id
    AND status IN ('marching', 'gathering')
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MARCH_NOT_RECALLABLE:March is already returning or completed';
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0);
  v_return_speed_bps := COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0);

  IF v_march.status = 'marching' THEN
    v_elapsed_secs := GREATEST(3, CEIL(EXTRACT(EPOCH FROM (v_now - v_march.departed_at)))::int);
    v_return_secs := GREATEST(3, LEAST(600, ROUND(v_elapsed_secs::numeric / (1.0 + (v_return_speed_bps::numeric / 10000.0)))::int));

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs)
    WHERE id = v_march.id
    RETURNING * INTO v_march;
  ELSE
    -- Currently gathering on a node: retain proportional resources collected so far
    SELECT * INTO v_target
    FROM public.world_map_tiles
    WHERE x = v_march.target_x AND y = v_march.target_y
    FOR UPDATE;

    v_elapsed_secs := GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - COALESCE(v_march.gathering_started_at, v_now))))::int);
    v_gathered := LEAST(
      GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
      GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)),
      GREATEST(0::bigint, FLOOR(v_elapsed_secs::numeric * COALESCE(v_march.gather_rate_per_sec, 0))::bigint)
    );

    IF FOUND THEN
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gathered),
          occupying_march_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_march_id END,
          occupying_user_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_user_id END,
          occupying_owner_name = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_owner_name END,
          occupying_alliance_tag = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_alliance_tag END,
          occupying_ends_at = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_ends_at END,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF v_target.tile_type = 'farmland' THEN v_loot_food := v_gathered;
      ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_gathered;
      ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_gathered;
      ELSE v_loot_cash := v_gathered;
      END IF;
    END IF;

    v_return_secs := GREATEST(5, LEAST(600, ROUND(
      (GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2))) * 7)
      / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0))
    )::int));

    IF v_gathered > 0 THEN
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil, details
      )
      VALUES (
        v_march.owner_user_id, 'gather',
        'تقرير استخراج مبكر: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'gathered',
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        jsonb_build_object(
          'kingdom_code', 'K1',
          'recalled_early', true,
          'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
          'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
          'tile_type', COALESCE(v_target.tile_type, 'oil_well'),
          'tile_level', COALESCE(v_target.level, 1)
        )
      );
    END IF;

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs),
        loot_cash = v_loot_cash,
        loot_food = v_loot_food,
        loot_iron = v_loot_iron,
        loot_oil = v_loot_oil
    WHERE id = v_march.id
    RETURNING * INTO v_march;
  END IF;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_march), 'gathered', v_gathered, 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'recall_world_march', v_result);
  RETURN v_result;
END;
$$;

-- 12. Upgrade resolve_due_marches() with Timed Gathering, Occupied Node PvP Raids, Rebels Lv.1-30, 5-Stat Buffs & Art of War Debuffs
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
  v_def_sci jsonb := '{}'::jsonb;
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
      units, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, v_now, v_now + make_interval(secs => v_travel_secs),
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
    v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
    v_return_secs := GREATEST(5, LEAST(600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));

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
        v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0)::numeric / 10000.0))::bigint;
      END LOOP;

      IF v_target.occupying_user_id IS NOT NULL AND v_target.occupying_user_id <> v_march.owner_user_id
         AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now) THEN
        -- Node occupied before arrival -> return cleanly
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
                        + COALESCE(NULLIF(v_att_vip->>'gather_speed_bps', '')::int, 0);
      v_gather_rate := (8.0 + (v_target.level::numeric * 4.0)) * (1.0 + v_gather_spd_bps::numeric / 10000.0);
      v_gather_secs := GREATEST(15, LEAST(1800, CEIL(v_gather_cap::numeric / GREATEST(1.0, v_gather_rate))::int));
      v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
      v_return_secs := GREATEST(5, LEAST(600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));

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

    -- Fetch defender research upfront so Art of War debuffs can reduce attacker stats
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;
    ELSIF v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.occupying_user_id) ELSE '{}'::jsonb END;
    ELSE
      v_def_sci := '{}'::jsonb;
    END IF;

    -- Compute attacker 5-stat totals (with attacker buffs minus defender's Art of War debuffs)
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

      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0)::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (v_st.power::numeric * v_cnt);

      DECLARE
        v_a_atk_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_attack_bps'), '')::int, 0);
        v_a_def_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_defense_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
        v_a_vit_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
        v_a_spd_bps int := COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_speed_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0);
        v_a_eva_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_evasion_bps'), '')::int, 0)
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
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_attack_bps'), '')::int, 0);
          v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_defense_bps'), '')::int, 0);
          v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0)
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
        v_trap_power := v_trap_power * GREATEST(0.45, 1.0 - LEAST(0.55, (v_att_siege_share / v_att_sent::numeric) * 0.35));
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
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0);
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

          v_def_squads := v_def_squads || jsonb_build_array(
            jsonb_build_object('unit_type', v_def_stack.unit_type, 'tier', v_def_stack.tier, 'sent', v_def_stack.ready_count, 'survived', v_surv_d, 'wounded', v_wounded_add, 'dead', v_dead_d, 'kills', 0)
          );
        END;
      END LOOP;

    -- Case 2: Occupied Resource Tile PvP Field Raid
    ELSIF v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      SELECT * INTO v_occ_march
      FROM public.world_marches
      WHERE id = v_target.occupying_march_id AND status = 'gathering'
      FOR UPDATE;

      IF FOUND THEN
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
            v_da_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_attack_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0);
            v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_defense_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
            v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
            v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_speed_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
            v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_evasion_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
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

        -- Apply casualties to occupying defender's march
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
            v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0);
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

            v_def_squads := v_def_squads || jsonb_build_array(
              jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_surv_d, 'wounded', v_w, 'dead', v_d, 'kills', 0)
            );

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
              occupying_march_id = NULL,
              occupying_user_id = NULL,
              occupying_owner_name = NULL,
              occupying_alliance_tag = NULL,
              occupying_ends_at = NULL,
              updated_at = v_now
          WHERE x = v_target.x AND y = v_target.y;

          v_return_secs := GREATEST(5, LEAST(600, ROUND((GREATEST(1.0, sqrt(power(v_occ_march.target_x - v_occ_march.origin_x, 2) + power(v_occ_march.target_y - v_occ_march.origin_y, 2))) * 7) / (1.0 + ((COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'sup_return_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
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
          -- Defender held the node
          IF v_def_survived > 0 THEN
            UPDATE public.world_marches SET units = v_def_surviving WHERE id = v_occ_march.id;
          ELSE
            UPDATE public.world_map_tiles
            SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
            WHERE x = v_target.x AND y = v_target.y;
            UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
          END IF;
        END IF;
      ELSE
        -- Fallback if occupying march just finished
        v_outcome := 'victory';
        v_att_loss_ratio := 0.0;
        UPDATE public.world_map_tiles
        SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
        WHERE x = v_target.x AND y = v_target.y;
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
      v_first_strike_side := CASE WHEN v_att_avg_spd >= v_def_avg_spd THEN 'attacker' ELSE 'defender' END;
      v_att_volley := (v_att_eff_atk * v_att_atk_vs_def::numeric * (1.0 - v_def_dodge_pct)::numeric);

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

          -- Advance sequential rebel progress & Commander XP
          v_xp_gain := 40 + (v_target.level * 25);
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

          -- Bag Rewards: Speedups, Hero XP Books, Generic Hero Shards (Lv.3+), Crystals (Lv.5+/Lv.15+)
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
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0);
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

        v_att_squads := v_att_squads || jsonb_build_array(
          jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_rem, 'wounded', v_w, 'dead', v_d, 'kills', CASE WHEN v_att_sent > 0 THEN ROUND((v_def_wounded + v_def_dead)::numeric * (v_cnt::numeric / v_att_sent::numeric))::int ELSE 0 END)
        );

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
      'all_attack_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', -COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', -COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'guards_attack_bps', COALESCE(NULLIF(v_att_sci->>'guards_attack_bps', '')::int, 0),
      'guards_defense_bps', COALESCE(NULLIF(v_att_sci->>'guards_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_guards_defense_bps', '')::int, 0),
      'guards_vitality_bps', COALESCE(NULLIF(v_att_sci->>'guards_hp_bps', '')::int, 0),
      'hackers_attack_bps', COALESCE(NULLIF(v_att_sci->>'hackers_attack_bps', '')::int, 0),
      'hackers_defense_bps', COALESCE(NULLIF(v_att_sci->>'hackers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_hackers_defense_bps', '')::int, 0),
      'hackers_vitality_bps', COALESCE(NULLIF(v_att_sci->>'hackers_hp_bps', '')::int, 0),
      'media_attack_bps', COALESCE(NULLIF(v_att_sci->>'media_attack_bps', '')::int, 0),
      'media_defense_bps', COALESCE(NULLIF(v_att_sci->>'media_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_media_defense_bps', '')::int, 0),
      'media_vitality_bps', COALESCE(NULLIF(v_att_sci->>'media_hp_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_att_sci->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_att_sci->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_att_sci->>'cargo_hp_bps', '')::int, 0)
    );

    v_def_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'guards_attack_bps', COALESCE(NULLIF(v_def_sci->>'guards_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_guards_attack_bps', '')::int, 0),
      'guards_defense_bps', COALESCE(NULLIF(v_def_sci->>'guards_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_guards_defense_bps', '')::int, 0),
      'guards_vitality_bps', COALESCE(NULLIF(v_def_sci->>'guards_hp_bps', '')::int, 0),
      'hackers_attack_bps', COALESCE(NULLIF(v_def_sci->>'hackers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_hackers_attack_bps', '')::int, 0),
      'hackers_defense_bps', COALESCE(NULLIF(v_def_sci->>'hackers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_hackers_defense_bps', '')::int, 0),
      'hackers_vitality_bps', COALESCE(NULLIF(v_def_sci->>'hackers_hp_bps', '')::int, 0),
      'media_attack_bps', COALESCE(NULLIF(v_def_sci->>'media_attack_bps', '')::int, 0),
      'media_defense_bps', COALESCE(NULLIF(v_def_sci->>'media_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_media_defense_bps', '')::int, 0),
      'media_vitality_bps', COALESCE(NULLIF(v_def_sci->>'media_hp_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_def_sci->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_def_sci->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_def_sci->>'cargo_hp_bps', '')::int, 0)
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

    -- Write Defender report if PvP HQ OR Occupied Resource Node Raid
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

    -- Write Attacker report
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

-- 13. Update get_combat_overview() to include 'gathering' marches & 'max_marches'
CREATE OR REPLACE FUNCTION public.get_combat_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_defense public.player_city_defenses%ROWTYPE;
  v_units jsonb := '[]'::jsonb;
  v_marches jsonb := '[]'::jsonb;
  v_rallies jsonb := '[]'::jsonb;
  v_reports jsonb := '[]'::jsonb;
  v_max_marches int := 2;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.claim_completed_training();
  PERFORM public.claim_completed_healing();
  PERFORM public.resolve_due_marches();
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  v_max_marches := public.compute_player_max_marches(v_user_id);

  SELECT COALESCE(jsonb_agg(to_jsonb(u) ORDER BY u.unit_type, u.tier), '[]'::jsonb)
  INTO v_units
  FROM public.player_units u
  WHERE u.user_id = v_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC), '[]'::jsonb)
  INTO v_marches
  FROM public.world_marches m
  WHERE m.status IN ('marching', 'gathering', 'returning')
     OR (m.owner_user_id = v_user_id AND m.created_at >= v_now - interval '24 hours');

  SELECT COALESCE(jsonb_agg(
    to_jsonb(r) || jsonb_build_object(
      'members', COALESCE((
        SELECT jsonb_agg(to_jsonb(rm) ORDER BY rm.joined_at ASC)
        FROM public.world_rally_members rm
        WHERE rm.rally_id = r.id
      ), '[]'::jsonb)
    )
    ORDER BY r.created_at DESC
  ), '[]'::jsonb)
  INTO v_rallies
  FROM public.world_rallies r
  WHERE r.status IN ('preparing', 'marching');

  SELECT COALESCE(jsonb_agg(to_jsonb(br) ORDER BY br.created_at DESC), '[]'::jsonb)
  INTO v_reports
  FROM (
    SELECT * FROM public.battle_reports
    WHERE user_id = v_user_id AND deleted_at IS NULL
    ORDER BY created_at DESC
    LIMIT 40
  ) br;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', jsonb_set(v_profile, '{hq_level}', to_jsonb(v_effective_hq), true),
    'defense', to_jsonb(v_defense),
    'units', v_units,
    'marches', v_marches,
    'rallies', v_rallies,
    'reports', v_reports,
    'max_marches', v_max_marches
  );
END;
$$;

-- 14. Security Grants
REVOKE ALL ON FUNCTION public.compute_effective_stamina(int, int, timestamptz, timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_effective_stamina(int, int, timestamptz, timestamptz) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_player_max_marches(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_player_max_marches(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.recall_world_march(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recall_world_march(uuid, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.resolve_due_marches() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;

REVOKE ALL ON FUNCTION public.get_combat_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_combat_overview() TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_research_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_research_bonuses(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.start_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.build_defense_traps(text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.build_defense_traps(text, int, uuid) TO authenticated;


-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- BEGIN SECTION: 20261125_step6_4_kom2_heroes_dual_gear_crystals.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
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

-- ============================================================================

-- ============================================================================
-- BEGIN SECTION: 20261126_step6_5_hotfix_rpc_100_args.sql
-- ============================================================================

-- =============================================================================
-- KOM 2.0 Hotfix Step 6.5: Fix PostgreSQL 100-Argument Limit in Science Bonuses
-- Purpose: Splits the 67-key (134-arg) jsonb_build_object inside
--          public.get_player_research_bonuses(uuid) into two concatenated
--          jsonb_build_object calls (<= 70 args each), eliminating:
--          "cannot pass more than 100 arguments to a function"
--          on Combat & Defense (get_combat_overview) and Science Hub.
-- =============================================================================

CREATE OR REPLACE FUNCTION public.get_player_research_bonuses(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_doctrine int := 0;
  v_legion_cap int := 0;
  v_extra_marches int := 0;
  v_guards_atk int := 0;
  v_guards_def int := 0;
  v_guards_hp int := 0;
  v_guards_spd int := 0;
  v_guards_trn int := 0;
  v_hackers_atk int := 0;
  v_hackers_def int := 0;
  v_hackers_hp int := 0;
  v_hackers_spd int := 0;
  v_hackers_trn int := 0;
  v_media_atk int := 0;
  v_media_def int := 0;
  v_media_hp int := 0;
  v_media_eva int := 0;
  v_media_trn int := 0;
  v_cargo_atk int := 0;
  v_cargo_def int := 0;
  v_cargo_hp int := 0;
  v_cargo_eva int := 0;
  v_cargo_trn int := 0;
  v_mil_all_atk int := 0;
  v_mil_all_def int := 0;

  v_def_wall int := 0;
  v_def_legal int := 0;
  v_def_media int := 0;
  v_def_fin int := 0;
  v_def_garrison_def int := 0;
  v_def_trap_cap int := 0;
  v_def_garrison_vit int := 0;
  v_def_garrison_eva int := 0;
  v_def_counter_siege int := 0;
  v_def_fortress int := 0;

  v_debuff_all_atk int := 0;
  v_debuff_all_def int := 0;
  v_debuff_guards_def int := 0;
  v_debuff_hackers_def int := 0;
  v_debuff_media_def int := 0;
  v_debuff_cargo_def int := 0;
  v_debuff_guards_atk int := 0;
  v_debuff_hackers_atk int := 0;
  v_debuff_all_hp int := 0;
  v_debuff_eva int := 0;
  v_debuff_spd int := 0;

  v_sup_heal_spd int := 0;
  v_sup_heal_cost int := 0;
  v_sup_hosp_cap int := 0;
  v_sup_march_spd int := 0;
  v_sup_return_spd int := 0;
  v_sup_hideout_cap int := 0;
  v_sup_vault_prot int := 0;
  v_sup_rally int := 0;
  v_sup_gather_spd int := 0;

  v_eco_city_rev int := 0;
  v_eco_supply_eff int := 0;
  v_eco_cargo_load int := 0;
  v_eco_agro int := 0;
  v_eco_ind int := 0;
  v_eco_air int := 0;
  v_eco_space int := 0;
  v_eco_treasury int := 0;
  v_dev_build_spd int := 0;
  v_dev_build_cost int := 0;
  v_dev_res_spd int := 0;

  v_power int := 0;
  v_row record;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.player_science_research') IS NULL THEN
    RETURN jsonb_build_object('total_science_power', 0, 'mil_extra_marches', 0);
  END IF;

  FOR v_row IN
    SELECT r.tech_key, r.level, c.bonus_bps_per_level, c.power_per_level
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id AND r.level > 0
  LOOP
    v_power := v_power + (v_row.level * v_row.power_per_level);
    CASE v_row.tech_key
      WHEN 'mil_combat_doctrine' THEN v_doctrine := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_leadership_1' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_2' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_3' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_march_capacity' THEN
        v_legion_cap := v_row.level * v_row.bonus_bps_per_level;
        v_mil_all_atk := v_mil_all_atk + (v_row.level * 200);
        v_mil_all_def := v_mil_all_def + (v_row.level * 200);
      WHEN 'mil_guards_attack' THEN v_guards_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_defense' THEN v_guards_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_hp' THEN v_guards_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_speed' THEN v_guards_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_train_speed' THEN v_guards_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_attack' THEN v_hackers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_defense' THEN v_hackers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_hp' THEN v_hackers_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_speed' THEN v_hackers_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_train_speed' THEN v_hackers_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_attack' THEN v_media_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_defense' THEN v_media_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_hp' THEN v_media_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_evasion' THEN v_media_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_train_speed' THEN v_media_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_attack' THEN v_cargo_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_defense' THEN v_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_hp' THEN v_cargo_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_evasion' THEN v_cargo_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_train_speed' THEN v_cargo_trn := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'dev_wall_durability' THEN v_def_wall := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_legal_traps' THEN v_def_legal := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_media_traps' THEN v_def_media := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_financial_traps' THEN v_def_fin := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_command' THEN
        v_def_garrison_def := v_def_garrison_def + (v_row.level * 800);
        v_mil_all_def := v_mil_all_def + (v_row.level * 300);
      WHEN 'def_trap_capacity' THEN v_def_trap_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_vitality' THEN v_def_garrison_vit := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_evasion' THEN v_def_garrison_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_counter_siege' THEN v_def_counter_siege := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_city_fortress' THEN v_def_fortress := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'aow_war_doctrine' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_guards_def' THEN v_debuff_guards_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_hackers_def' THEN v_debuff_hackers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_media_def' THEN v_debuff_media_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_cargo_def' THEN v_debuff_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_tactical_disruption' THEN v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_guards_atk' THEN v_debuff_guards_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_hackers_atk' THEN v_debuff_hackers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_hp' THEN v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_enemy_evasion' THEN v_debuff_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_speed' THEN v_debuff_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_grand_sabotage' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);

      WHEN 'sup_gather_speed' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_heal_speed' THEN v_sup_heal_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_cost' THEN v_sup_heal_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hospital_capacity' THEN v_sup_hosp_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_field_logistics' THEN
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
        v_sup_march_spd := v_sup_march_spd + (v_row.level * 500);
      WHEN 'sup_march_speed' THEN v_sup_march_spd := v_sup_march_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_return_speed' THEN v_sup_return_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_gather_speed_2' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_hideout_capacity' THEN v_sup_hideout_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_vault_protection' THEN v_sup_vault_prot := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_rally_logistics' THEN v_sup_rally := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'eco_city_revenue' THEN v_eco_city_rev := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_supply_efficiency' THEN
        v_eco_supply_eff := v_row.level * v_row.bonus_bps_per_level;
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * 500);
      WHEN 'eco_cargo_load' THEN v_eco_cargo_load := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_agro_yield' THEN v_eco_agro := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_industrial_output' THEN v_eco_ind := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_aviation_profit' THEN v_eco_air := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_space_mining' THEN v_eco_space := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_empire_treasury' THEN v_eco_treasury := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_speed' THEN v_dev_build_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_cost' THEN v_dev_build_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_research_speed' THEN v_dev_res_spd := v_row.level * v_row.bonus_bps_per_level;
      ELSE NULL;
    END CASE;
  END LOOP;

  v_mil_all_atk := v_mil_all_atk + v_doctrine;
  v_mil_all_def := v_mil_all_def + v_doctrine;

  RETURN jsonb_build_object(
    'mil_all_attack_bps', v_mil_all_atk,
    'mil_all_defense_bps', v_mil_all_def,
    'mil_march_capacity_bps', v_legion_cap,
    'mil_extra_marches', v_extra_marches,
    'guards_attack_bps', v_guards_atk,
    'guards_defense_bps', v_guards_def,
    'guards_hp_bps', v_guards_hp,
    'guards_speed_bps', v_guards_spd,
    'guards_train_speed_bps', v_guards_trn,
    'hackers_attack_bps', v_hackers_atk,
    'hackers_defense_bps', v_hackers_def,
    'hackers_hp_bps', v_hackers_hp,
    'hackers_speed_bps', v_hackers_spd,
    'hackers_train_speed_bps', v_hackers_trn,
    'media_attack_bps', v_media_atk,
    'media_defense_bps', v_media_def,
    'media_hp_bps', v_media_hp,
    'media_evasion_bps', v_media_eva,
    'media_train_speed_bps', v_media_trn,
    'cargo_attack_bps', v_cargo_atk,
    'cargo_defense_bps', v_cargo_def,
    'cargo_hp_bps', v_cargo_hp,
    'cargo_evasion_bps', v_cargo_eva,
    'cargo_train_speed_bps', v_cargo_trn,
    'def_wall_hp_bps', v_def_wall,
    'dev_wall_hp_bps', v_def_wall,
    'dev_legal_traps_bps', v_def_legal + v_def_counter_siege,
    'dev_media_traps_bps', v_def_media + v_def_counter_siege,
    'dev_financial_traps_bps', v_def_fin + v_def_counter_siege,
    'def_garrison_defense_bps', v_def_garrison_def,
    'def_trap_capacity_bps', v_def_trap_cap,
    'def_garrison_vitality_bps', v_def_garrison_vit,
    'def_garrison_evasion_bps', v_def_garrison_eva,
    'def_counter_siege_bps', v_def_counter_siege,
    'dev_city_fortress_bps', v_def_fortress
  ) || jsonb_build_object(
    'debuff_enemy_all_attack_bps', LEAST(5500, v_debuff_all_atk),
    'debuff_enemy_all_defense_bps', LEAST(5500, v_debuff_all_def),
    'debuff_enemy_guards_defense_bps', LEAST(5500, v_debuff_guards_def),
    'debuff_enemy_hackers_defense_bps', LEAST(5500, v_debuff_hackers_def),
    'debuff_enemy_media_defense_bps', LEAST(5500, v_debuff_media_def),
    'debuff_enemy_cargo_defense_bps', LEAST(5500, v_debuff_cargo_def),
    'debuff_enemy_guards_attack_bps', LEAST(5500, v_debuff_guards_atk),
    'debuff_enemy_hackers_attack_bps', LEAST(5500, v_debuff_hackers_atk),
    'debuff_enemy_all_hp_bps', LEAST(5500, v_debuff_all_hp),
    'debuff_enemy_evasion_bps', LEAST(5500, v_debuff_eva),
    'debuff_enemy_speed_bps', LEAST(5500, v_debuff_spd),
    'sup_gather_speed_bps', v_sup_gather_spd,
    'sup_heal_speed_bps', v_sup_heal_spd,
    'sup_heal_cost_reduction_bps', LEAST(5000, v_sup_heal_cost),
    'sup_hospital_cap_bps', v_sup_hosp_cap,
    'sup_march_speed_bps', v_sup_march_spd,
    'sup_return_speed_bps', v_sup_return_spd,
    'sup_hideout_cap_bps', v_sup_hideout_cap,
    'sup_vault_prot_bps', v_sup_vault_prot,
    'sup_rally_logistics_bps', v_sup_rally,
    'eco_city_revenue_bps', v_eco_city_rev,
    'eco_supply_efficiency_bps', LEAST(4000, v_eco_supply_eff),
    'eco_cargo_load_bps', v_eco_cargo_load,
    'eco_agro_yield_bps', v_eco_agro,
    'eco_industrial_output_bps', v_eco_ind,
    'eco_aviation_profit_bps', v_eco_air,
    'eco_space_mining_bps', v_eco_space,
    'eco_empire_treasury_bps', v_eco_treasury,
    'dev_construction_speed_bps', v_dev_build_spd,
    'dev_construction_cost_bps', LEAST(4000, v_dev_build_cost),
    'dev_research_speed_bps', v_dev_res_spd,
    'total_science_power', v_power
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_player_research_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_research_bonuses(uuid) TO authenticated;

-- ============================================================================
-- BEGIN SECTION: 20261126_step6_6_military_units_heroes_overhaul.sql
-- ============================================================================

-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.6
-- Military Units, Snipers, War Machines, Traps, Heroes & Science Overhaul
-- Idempotent, FK-safe, backward-compatible migration & RPC suite
-- ============================================================================

-- 1. Key Normalization Helpers (Zero-Downtime Legacy & Canonical Compatibility)
CREATE OR REPLACE FUNCTION public._normalize_unit_class(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'guards' THEN 'infantry'
    WHEN 'hackers' THEN 'snipers'
    WHEN 'media' THEN 'war_machines'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

CREATE OR REPLACE FUNCTION public._normalize_barracks_key(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'guards_barracks' THEN 'infantry_barracks'
    WHEN 'hackers_barracks' THEN 'snipers_barracks'
    WHEN 'media_barracks' THEN 'war_machines_barracks'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

CREATE OR REPLACE FUNCTION public._normalize_trap_type(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'legal_trap' THEN 'anti_armor_trap'
    WHEN 'legal_traps' THEN 'anti_armor_trap'
    WHEN 'anti_armor_traps' THEN 'anti_armor_trap'
    WHEN 'media_trap' THEN 'anti_sniper_trap'
    WHEN 'media_traps' THEN 'anti_sniper_trap'
    WHEN 'anti_sniper_traps' THEN 'anti_sniper_trap'
    WHEN 'financial_trap' THEN 'anti_infantry_trap'
    WHEN 'financial_traps' THEN 'anti_infantry_trap'
    WHEN 'anti_infantry_traps' THEN 'anti_infantry_trap'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

CREATE OR REPLACE FUNCTION public._normalize_hero_key(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'hero_guards_tariq' THEN 'hero_infantry_tariq'
    WHEN 'hero_guards_layla' THEN 'hero_infantry_layla'
    WHEN 'hero_hackers_zaid' THEN 'hero_snipers_zaid'
    WHEN 'hero_hackers_noor' THEN 'hero_snipers_noor'
    WHEN 'hero_media_karim' THEN 'hero_war_machines_karim'
    WHEN 'hero_media_salma' THEN 'hero_war_machines_salma'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

CREATE OR REPLACE FUNCTION public._normalize_science_tech_key(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'mil_guards_attack' THEN 'mil_infantry_attack'
    WHEN 'mil_hackers_attack' THEN 'mil_snipers_attack'
    WHEN 'mil_media_attack' THEN 'mil_war_machines_attack'
    WHEN 'mil_guards_defense' THEN 'mil_infantry_defense'
    WHEN 'mil_hackers_defense' THEN 'mil_snipers_defense'
    WHEN 'mil_media_defense' THEN 'mil_war_machines_defense'
    WHEN 'mil_guards_hp' THEN 'mil_infantry_hp'
    WHEN 'mil_hackers_hp' THEN 'mil_snipers_hp'
    WHEN 'mil_media_hp' THEN 'mil_war_machines_hp'
    WHEN 'mil_guards_speed' THEN 'mil_infantry_speed'
    WHEN 'mil_hackers_speed' THEN 'mil_snipers_speed'
    WHEN 'mil_media_evasion' THEN 'mil_war_machines_evasion'
    WHEN 'mil_guards_train_speed' THEN 'mil_infantry_train_speed'
    WHEN 'mil_hackers_train_speed' THEN 'mil_snipers_train_speed'
    WHEN 'mil_media_train_speed' THEN 'mil_war_machines_train_speed'
    WHEN 'def_legal_traps' THEN 'dev_anti_armor_traps'
    WHEN 'dev_legal_traps' THEN 'dev_anti_armor_traps'
    WHEN 'def_media_traps' THEN 'dev_anti_sniper_traps'
    WHEN 'dev_media_traps' THEN 'dev_anti_sniper_traps'
    WHEN 'def_financial_traps' THEN 'dev_anti_infantry_traps'
    WHEN 'dev_financial_traps' THEN 'dev_anti_infantry_traps'
    WHEN 'aow_debuff_guards_def' THEN 'aow_debuff_infantry_def'
    WHEN 'aow_debuff_hackers_def' THEN 'aow_debuff_snipers_def'
    WHEN 'aow_debuff_media_def' THEN 'aow_debuff_war_machines_def'
    WHEN 'aow_debuff_guards_atk' THEN 'aow_debuff_infantry_atk'
    WHEN 'aow_debuff_hackers_atk' THEN 'aow_debuff_snipers_atk'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

-- 2. Defense Traps Columns Migration (legal/media/financial -> anti_armor/anti_sniper/anti_infantry)
DO $$
BEGIN
  IF to_regclass('public.player_city_defenses') IS NOT NULL THEN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'legal_traps') THEN
      IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'anti_armor_traps') THEN
        ALTER TABLE public.player_city_defenses RENAME COLUMN legal_traps TO anti_armor_traps;
      ELSE
        UPDATE public.player_city_defenses SET anti_armor_traps = anti_armor_traps + COALESCE(legal_traps, 0);
        ALTER TABLE public.player_city_defenses DROP COLUMN legal_traps;
      END IF;
    END IF;

    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'media_traps') THEN
      IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'anti_sniper_traps') THEN
        ALTER TABLE public.player_city_defenses RENAME COLUMN media_traps TO anti_sniper_traps;
      ELSE
        UPDATE public.player_city_defenses SET anti_sniper_traps = anti_sniper_traps + COALESCE(media_traps, 0);
        ALTER TABLE public.player_city_defenses DROP COLUMN media_traps;
      END IF;
    END IF;

    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'financial_traps') THEN
      IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'anti_infantry_traps') THEN
        ALTER TABLE public.player_city_defenses RENAME COLUMN financial_traps TO anti_infantry_traps;
      ELSE
        UPDATE public.player_city_defenses SET anti_infantry_traps = anti_infantry_traps + COALESCE(financial_traps, 0);
        ALTER TABLE public.player_city_defenses DROP COLUMN financial_traps;
      END IF;
    END IF;
  END IF;
END
$$;

-- 3. Player Buildings & Barracks Keys Migration
DO $$
DECLARE
  v_owner_col text;
  v_pair record;
  v_row record;
BEGIN
  IF to_regclass('public.player_buildings') IS NOT NULL THEN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id') THEN
      v_owner_col := 'user_id';
    ELSIF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id') THEN
      v_owner_col := 'player_id';
    END IF;

    IF v_owner_col IS NOT NULL THEN
      FOR v_pair IN
        SELECT * FROM (VALUES
          ('guards_barracks', 'infantry_barracks'),
          ('hackers_barracks', 'snipers_barracks'),
          ('media_barracks', 'war_machines_barracks')
        ) AS t(old_key, new_key)
      LOOP
        FOR v_row IN EXECUTE format(
          'SELECT id, %I AS owner_id, level FROM public.player_buildings WHERE building_key = $1',
          v_owner_col
        ) USING v_pair.old_key
        LOOP
          EXECUTE format(
            'UPDATE public.player_buildings SET level = GREATEST(level, $1) WHERE %I = $2 AND building_key = $3',
            v_owner_col
          ) USING v_row.level, v_row.owner_id, v_pair.new_key;

          IF NOT FOUND THEN
            UPDATE public.player_buildings
            SET building_key = v_pair.new_key
            WHERE id = v_row.id;
          ELSE
            DELETE FROM public.player_buildings WHERE id = v_row.id;
          END IF;
        END LOOP;
      END LOOP;
    END IF;
  END IF;

  IF to_regclass('public.build_queue') IS NOT NULL
     AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'build_queue' AND column_name = 'building_key') THEN
    UPDATE public.build_queue
    SET building_key = public._normalize_barracks_key(building_key)
    WHERE building_key IN ('guards_barracks', 'hackers_barracks', 'media_barracks');
  END IF;
END
$$;

-- 4. Player Units CHECK Constraint & Class Data Migration
DO $$
DECLARE
  v_con record;
  v_pair record;
BEGIN
  IF to_regclass('public.player_units') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      JOIN pg_class t ON t.oid = c.conrelid
      JOIN pg_namespace n ON n.oid = t.relnamespace
      WHERE n.nspname = 'public'
        AND t.relname = 'player_units'
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%unit_type%'
    LOOP
      EXECUTE format('ALTER TABLE public.player_units DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;

    FOR v_pair IN
      SELECT * FROM (VALUES
        ('guards', 'infantry'),
        ('hackers', 'snipers'),
        ('media', 'war_machines')
      ) AS t(old_type, new_type)
    LOOP
      INSERT INTO public.player_units (
        user_id, unit_type, tier,
        ready_count, wounded_count, sheltered_count, marching_count,
        training_count, training_ends_at,
        healing_count, healing_ends_at, updated_at
      )
      SELECT
        u.user_id, v_pair.new_type, u.tier,
        u.ready_count, u.wounded_count, u.sheltered_count, u.marching_count,
        u.training_count, u.training_ends_at,
        u.healing_count, u.healing_ends_at, u.updated_at
      FROM public.player_units u
      WHERE u.unit_type = v_pair.old_type
      ON CONFLICT (user_id, unit_type, tier) DO UPDATE SET
        ready_count = public.player_units.ready_count + EXCLUDED.ready_count,
        wounded_count = public.player_units.wounded_count + EXCLUDED.wounded_count,
        sheltered_count = public.player_units.sheltered_count + EXCLUDED.sheltered_count,
        marching_count = public.player_units.marching_count + EXCLUDED.marching_count,
        training_count = public.player_units.training_count + EXCLUDED.training_count,
        training_ends_at = COALESCE(GREATEST(public.player_units.training_ends_at, EXCLUDED.training_ends_at), public.player_units.training_ends_at, EXCLUDED.training_ends_at),
        healing_count = public.player_units.healing_count + EXCLUDED.healing_count,
        healing_ends_at = COALESCE(GREATEST(public.player_units.healing_ends_at, EXCLUDED.healing_ends_at), public.player_units.healing_ends_at, EXCLUDED.healing_ends_at),
        updated_at = timezone('utc', now());

      DELETE FROM public.player_units WHERE unit_type = v_pair.old_type;
    END LOOP;

    ALTER TABLE public.player_units
      ADD CONSTRAINT player_units_unit_type_check
      CHECK (unit_type IN ('infantry', 'snipers', 'war_machines', 'cargo'));
  END IF;
END
$$;

-- 5. Heroes Config & Player Heroes FK-Safe Migration
DO $$
DECLARE
  v_con record;
BEGIN
  IF to_regclass('public.hero_configs') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      JOIN pg_class t ON t.oid = c.conrelid
      JOIN pg_namespace n ON n.oid = t.relnamespace
      WHERE n.nspname = 'public'
        AND t.relname = 'hero_configs'
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%unit_class%'
    LOOP
      EXECUTE format('ALTER TABLE public.hero_configs DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;
  END IF;
END
$$;

INSERT INTO public.hero_configs (
  hero_key, unit_class, rarity, is_starter, recruit_shards,
  name_ar, name_en, title_ar, title_en, lore_ar, lore_en,
  skill1_key, skill1_name_ar, skill1_name_en, skill1_stat, skill1_base_bps, skill1_step_bps,
  skill2_key, skill2_name_ar, skill2_name_en, skill2_stat, skill2_base_bps, skill2_step_bps,
  skill3_key, skill3_name_ar, skill3_name_en, skill3_stat, skill3_base_bps, skill3_step_bps,
  sort_order
) VALUES
  (
    'hero_infantry_tariq', 'infantry', 'epic', true, 10,
    'القائد طارق الحصين', 'Commander Tariq',
    'قائد الطليعة الميداني', 'Vanguard Field Commander',
    'ضابط نخبوي صمد في قيادة كتائب المشاة المدرعة وحماية المقرات الحيوية عشرين عاماً دون انكسار.', 'An elite infantry commander who anchored frontline battalions across corporate warzones for two decades.',
    'tariq_iron_wall', 'تشكيل الطليعة المصفح', 'Vanguard Bastion', 'infantry_defense_bps', 500, 150,
    'tariq_garrison_oath', 'قسم الحامية', 'Garrison Oath', 'garrison_defense_bps', 600, 200,
    'tariq_unyielding_core', 'صمود الكتيبة الأولى', 'Unyielding Vitality', 'infantry_vitality_bps', 800, 200,
    1
  ),
  (
    'hero_infantry_layla', 'infantry', 'legendary', false, 10,
    'العميدة ليلى الفولاذ', 'Warden Layla',
    'حارسة الاقتحام التكتيكي', 'Tactical Breach Captain',
    'قائدة فرق الاقتحام السريع؛ حوّلت كتائب المشاة المسلحة بالدروع والرشاشات إلى رأس حربة لا يُقهر.', 'Commander of rapid assault squads who forged shielded Infantry brigades into an unstoppable spearhead.',
    'layla_steel_salvo', 'تكتيك الاقتحام السريع', 'Steel Salvo', 'infantry_attack_bps', 600, 180,
    'layla_titan_pulse', 'دروع الصفوف المتقدمة', 'Titan Vitality', 'infantry_vitality_bps', 550, 160,
    'layla_supreme_guard', 'الدرع التكتيكي الشامل', 'Imperial Bulwark', 'all_defense_bps', 450, 150,
    2
  ),
  (
    'hero_snipers_zaid', 'snipers', 'legendary', false, 10,
    'القناص زيد الصقر', 'Falcon Zaid',
    'صقر السطوح والمدى البعيد', 'Rooftop Master Marksman',
    'مبتكر تكتيكات القنص بعيد المدى والذخائر الخارقة؛ يحسم الاشتباك بطلقة دقيقة قبل أن يلمحه الخصم.', 'Master of extreme-range ballistics and armor-piercing rounds who dismantles enemy ranks before contact.',
    'zaid_zero_day', 'طلقة الصيد الدقيقة', 'Precision Killshot', 'snipers_attack_bps', 650, 180,
    'zaid_overclock', 'سرعة التلقيم والتصويب', 'Rapid Sight Acquisition', 'snipers_speed_bps', 500, 150,
    'zaid_armor_breach', 'ذخيرة خارقة للدروع', 'Armor-Piercing Breach', 'debuff_enemy_all_defense_bps', 400, 120,
    3
  ),
  (
    'hero_snipers_noor', 'snipers', 'epic', false, 10,
    'نور عين الصامت', 'Ghost Noor',
    'خبيرة الرصد والتمويه', 'Silent Thermal Spotter',
    'قناصة استطلاع ليلي بارعة في التخفي الحراري وكشف الأهداف؛ تحمي وحداتها من نيران الرد المباشر.', 'Night-optic recon specialist in thermal camouflage who blinds hostile spotters under counterfire.',
    'noor_phantom_mask', 'تمويه الظل الحراري', 'Thermal Shadow Veil', 'snipers_evasion_bps', 550, 160,
    'noor_encrypted_aegis', 'تغطية المرتفعات', 'Ridge Overwatch Aegis', 'snipers_defense_bps', 500, 150,
    'noor_signal_mirage', 'سراب التمويه الميداني', 'Camo Field Mirage', 'all_evasion_bps', 400, 140,
    4
  ),
  (
    'hero_war_machines_karim', 'war_machines', 'legendary', false, 10,
    'اللواء كريم الدرع', 'General Karim',
    'مهندس الدروع والقاذفات', 'Armor & Ordnance General',
    'خبير الدبابات والمدفعية الثقيلة؛ يقود ألوية آلات الحرب السريعة لسحق خطوط القناصة والتحرك الخاطف.', 'Heavy armor and ordnance tactician commanding rapid mechanized columns and long-range barrages.',
    'karim_viral_strike', 'قصف المدفعية الثقيل', 'Heavy Ordnance Salvo', 'war_machines_attack_bps', 650, 180,
    'karim_flash_tempo', 'دفع المحركات المدرعة', 'Turbine Overdrive', 'war_machines_speed_bps', 550, 160,
    'karim_swift_column', 'رتل الاقتحام السريع', 'Armored Blitz Column', 'march_speed_bps', 500, 150,
    5
  ),
  (
    'hero_war_machines_salma', 'war_machines', 'epic', false, 10,
    'الرائدة سلمى الصاعقة', 'Commander Salma',
    'سيدة الجو والمدرعات', 'Air & Armor Squadron Leader',
    'قائدة أسراب المروحيات والمقاتلات النفاثة؛ تحمي الآليات بالتشويش الحراري وتشل قدرات خصومها الهجومية.', 'Veteran gunship and jet squadron commander whose countermeasure flares shield heavy armor from fire.',
    'salma_spark_dash', 'شعلات التضليل الجوي', 'Thermal Flare Screen', 'war_machines_evasion_bps', 550, 150,
    'salma_resilience', 'تدريع الهيكل المركب', 'Composite Hull Armor', 'war_machines_vitality_bps', 500, 150,
    'salma_demoralize', 'تشويش منظومات الخصم', 'Targeting Disruption', 'debuff_enemy_all_attack_bps', 400, 120,
    6
  ),
  (
    'hero_cargo_omar', 'cargo', 'legendary', false, 10,
    'المقدم عمر الجرار', 'Marshal Omar',
    'عميد الإمداد والحصار', 'Siege Convoy Brigader',
    'قائد ألوية النقل الثقيل والحصار؛ صمم قوافل مصفحة تسحق أفخاخ المدن وتحمي الإمدادات في الميدان.', 'Commander of armored siege convoys built to crush perimeter mines and breach fortified walls.',
    'omar_heavy_ram', 'الكبش المدرع', 'Armored Ram', 'cargo_attack_bps', 650, 180,
    'omar_trap_crusher', 'ساحق المتاريس والأفخاخ', 'Siege Breacher', 'siege_attack_bps', 600, 180,
    'omar_hull_plate', 'تدريع القاطرات', 'Reinforced Chassis', 'cargo_vitality_bps', 550, 150,
    7
  ),
  (
    'hero_cargo_hana', 'cargo', 'epic', false, 10,
    'هناء القوافل', 'Quartermaster Hana',
    'ملاحة خطوط الإمداد', 'Supply Line Navigator',
    'رائدة النقل والتنقيب السريع؛ تضاعف سرعة جمع الموارد وسعة قوافل فرق الشحن عبر خريطة العالم.', 'Master quartermaster whose armored convoys extract field nodes faster and haul record spoils.',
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

DO $$
DECLARE
  v_pair record;
BEGIN
  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    FOR v_pair IN
      SELECT * FROM (VALUES
        ('hero_guards_tariq', 'hero_infantry_tariq'),
        ('hero_guards_layla', 'hero_infantry_layla'),
        ('hero_hackers_zaid', 'hero_snipers_zaid'),
        ('hero_hackers_noor', 'hero_snipers_noor'),
        ('hero_media_karim', 'hero_war_machines_karim'),
        ('hero_media_salma', 'hero_war_machines_salma')
      ) AS t(old_key, new_key)
    LOOP
      INSERT INTO public.player_heroes (
        user_id, hero_key, is_unlocked, level, xp, stars, shards, garrison_slot, updated_at
      )
      SELECT
        h.user_id, v_pair.new_key, h.is_unlocked, h.level, h.xp, h.stars, h.shards, h.garrison_slot, h.updated_at
      FROM public.player_heroes h
      WHERE h.hero_key = v_pair.old_key
      ON CONFLICT (user_id, hero_key) DO UPDATE SET
        is_unlocked = (public.player_heroes.is_unlocked OR EXCLUDED.is_unlocked),
        level = GREATEST(public.player_heroes.level, EXCLUDED.level),
        xp = GREATEST(public.player_heroes.xp, EXCLUDED.xp),
        stars = GREATEST(public.player_heroes.stars, EXCLUDED.stars),
        shards = public.player_heroes.shards + EXCLUDED.shards,
        garrison_slot = COALESCE(public.player_heroes.garrison_slot, EXCLUDED.garrison_slot),
        updated_at = timezone('utc', now());

      DELETE FROM public.player_heroes WHERE hero_key = v_pair.old_key;
    END LOOP;
  END IF;

  DELETE FROM public.hero_configs
  WHERE hero_key IN (
    'hero_guards_tariq', 'hero_guards_layla',
    'hero_hackers_zaid', 'hero_hackers_noor',
    'hero_media_karim', 'hero_media_salma'
  );

  ALTER TABLE public.hero_configs
    ADD CONSTRAINT hero_configs_unit_class_check
    CHECK (unit_class IN ('infantry', 'snipers', 'war_machines', 'cargo'));
END
$$;

-- 6. Science Tech Configs & Player Science Progress FK-Safe Migration
DO $$
DECLARE
  v_con record;
BEGIN
  IF to_regclass('public.science_tech_configs') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      JOIN pg_class t ON t.oid = c.conrelid
      JOIN pg_namespace n ON n.oid = t.relnamespace
      WHERE n.nspname = 'public'
        AND t.relname = 'science_tech_configs'
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%unit_scope%'
    LOOP
      EXECUTE format('ALTER TABLE public.science_tech_configs DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;
  END IF;
END
$$;

INSERT INTO public.science_tech_configs (
  tech_key, branch_key, tier_row, col_slot, name_ar, name_en, desc_ar, desc_en,
  max_level, required_center_level, prereq_tech_key, prereq_min_level,
  base_cost_cash, base_duration_secs, bonus_bps_per_level, power_per_level, unit_scope, sort_order
)
VALUES
  ('mil_combat_doctrine', 'military', 1, 1, 'العقيدة القتالية', 'Combat Doctrine', 'يرفع الهجوم والدفاع العام لجميع القوات +2% لكل مستوى', 'Boosts all troops attack & defense +2% per level', 5, 1, NULL, 0, 8000, 180, 200, 240, NULL, 1),
  ('mil_infantry_attack', 'military', 2, 0, 'تسليح المشاة', 'Infantry Firepower', 'يزيد قوة هجوم المشاة +3% لكل مستوى', 'Increases Infantry attack +3% per level', 5, 1, NULL, 1, 10000, 240, 300, 250, 'infantry', 2),
  ('mil_snipers_attack', 'military', 2, 1, 'ذخيرة القناصة الدقيقة', 'Sniper Precision Fire', 'يزيد قوة هجوم القناصة +3% لكل مستوى', 'Increases Snipers attack +3% per level', 5, 1, NULL, 1, 10000, 240, 300, 250, 'snipers', 3),
  ('mil_war_machines_attack', 'military', 2, 2, 'تسليح آلات الحرب', 'Heavy Ordnance Blitz', 'يزيد قوة هجوم آلات الحرب +3% لكل مستوى', 'Increases War Machines attack +3% per level', 5, 1, NULL, 1, 10000, 240, 300, 250, 'war_machines', 4),
  ('mil_cargo_attack', 'military', 2, 3, 'تسليح قوافل الشحن', 'Armed Convoys', 'يزيد قوة هجوم فرق الشحن +3% لكل مستوى', 'Increases Cargo Teams attack +3% per level', 5, 1, NULL, 1, 10000, 240, 300, 250, 'cargo', 5),
  ('mil_leadership_1', 'military', 3, 1, 'قيادة المسيرة I', 'March Leadership I', 'بوابة مركزية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)', 'Central gate unlocking +1 concurrent march slot', 1, 2, NULL, 2, 18000, 360, 100, 600, NULL, 6),
  ('mil_infantry_defense', 'military', 4, 0, 'تدريع المشاة', 'Infantry Armor', 'يزيد دفاع المشاة +3% لكل مستوى', 'Increases Infantry defense +3% per level', 5, 3, NULL, 1, 14000, 300, 300, 270, 'infantry', 7),
  ('mil_snipers_defense', 'military', 4, 1, 'سواتر القناصة', 'Sniper Field Cover', 'يزيد دفاع القناصة +3% لكل مستوى', 'Increases Snipers defense +3% per level', 5, 3, NULL, 1, 14000, 300, 300, 270, 'snipers', 8),
  ('mil_war_machines_defense', 'military', 4, 2, 'تصفيح آلات الحرب', 'Composite Tank Plating', 'يزيد دفاع آلات الحرب +3% لكل مستوى', 'Increases War Machines defense +3% per level', 5, 3, NULL, 1, 14000, 300, 300, 270, 'war_machines', 9),
  ('mil_cargo_defense', 'military', 4, 3, 'تدريع فرق الشحن', 'Armored Freight', 'يزيد دفاع فرق الشحن +3% لكل مستوى', 'Increases Cargo Teams defense +3% per level', 5, 3, NULL, 1, 14000, 300, 300, 270, 'cargo', 10),
  ('mil_infantry_hp', 'military', 5, 0, 'حيوية المشاة', 'Infantry Vitality', 'يزيد حيوية المشاة ويقلل خسائرهم +3% لكل مستوى', 'Increases Infantry vitality & lowers casualties +3% per level', 5, 4, NULL, 2, 18000, 380, 300, 290, 'infantry', 11),
  ('mil_snipers_hp', 'military', 5, 1, 'صمود القناصة', 'Sniper Endurance', 'يزيد حيوية القناصة +3% لكل مستوى', 'Increases Snipers vitality +3% per level', 5, 4, NULL, 2, 18000, 380, 300, 290, 'snipers', 12),
  ('mil_war_machines_hp', 'military', 5, 2, 'متانة الهياكل الثقيلة', 'Heavy Chassis Integrity', 'يزيد حيوية آلات الحرب +3% لكل مستوى', 'Increases War Machines vitality +3% per level', 5, 4, NULL, 2, 18000, 380, 300, 290, 'war_machines', 13),
  ('mil_cargo_hp', 'military', 5, 3, 'متانة قوافل الشحن', 'Convoy Durability', 'يزيد حيوية فرق الشحن +3% لكل مستوى', 'Increases Cargo Teams vitality +3% per level', 5, 4, NULL, 2, 18000, 380, 300, 290, 'cargo', 14),
  ('mil_leadership_2', 'military', 6, 1, 'قيادة المسيرة II', 'March Leadership II', 'بوابة مركزية ثانية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)', 'Second gate unlocking +1 additional concurrent march slot', 1, 6, NULL, 2, 32000, 600, 100, 900, NULL, 15),
  ('mil_infantry_speed', 'military', 7, 0, 'تكتيكات الاقتحام', 'Infantry Assault Tempo', 'يرفع سرعة الضرب لدى المشاة +3% لكل مستوى', 'Boosts Infantry combat strike speed +3% per level', 5, 7, NULL, 1, 24000, 480, 300, 310, 'infantry', 16),
  ('mil_snipers_speed', 'military', 7, 1, 'سرعة التلقيم والتصويب', 'Rapid Target Lock', 'يرفع سرعة الضرب لدى القناصة +3% لكل مستوى', 'Boosts Snipers combat strike speed +3% per level', 5, 7, NULL, 1, 24000, 480, 300, 310, 'snipers', 17),
  ('mil_war_machines_evasion', 'military', 7, 2, 'مناورات الدروع والطيران', 'Evasive Countermeasures', 'يزيد معدل التفادي لدى آلات الحرب +3% لكل مستوى', 'Increases War Machines combat evasion +3% per level', 5, 7, NULL, 1, 24000, 480, 300, 310, 'war_machines', 18),
  ('mil_cargo_evasion', 'military', 7, 3, 'تفادي فرق الشحن', 'Evasive Convoys', 'يزيد معدل التفادي لدى فرق الشحن +3% لكل مستوى', 'Increases Cargo Teams combat evasion +3% per level', 5, 7, NULL, 1, 24000, 480, 300, 310, 'cargo', 19),
  ('mil_infantry_train_speed', 'military', 8, 0, 'تدريب المشاة السريع', 'Rapid Infantry Drills', 'يسرّع تدريب المشاة في الثكنة +3% لكل مستوى', 'Accelerates Infantry barracks training +3% per level', 10, 8, NULL, 2, 28000, 540, 300, 320, 'infantry', 20),
  ('mil_snipers_train_speed', 'military', 8, 1, 'تأهيل القناصة السريع', 'Sniper Academy Drills', 'يسرّع تدريب القناصة في الأكاديمية +3% لكل مستوى', 'Accelerates Sniper Academy training +3% per level', 10, 8, NULL, 2, 28000, 540, 300, 320, 'snipers', 21),
  ('mil_war_machines_train_speed', 'military', 8, 2, 'تصنيع آلات الحرب السريع', 'War Machines Assembly', 'يسرّع تجهيز آلات الحرب في القاعدة +3% لكل مستوى', 'Accelerates War Machines Base assembly +3% per level', 10, 8, NULL, 2, 28000, 540, 300, 320, 'war_machines', 22),
  ('mil_cargo_train_speed', 'military', 8, 3, 'حشد فرق الشحن', 'Swift Convoy Drills', 'يسرّع تجهيز فرق الشحن في المرآب +3% لكل مستوى', 'Accelerates Cargo Fleet Yard output +3% per level', 10, 8, NULL, 2, 28000, 540, 300, 320, 'cargo', 23),
  ('mil_leadership_3', 'military', 9, 1, 'قيادة المسيرة III', 'March Leadership III', 'بوابة القيادة العليا تفتح مسيرة خامسة متزامنة (+1 مسيرة)', 'Supreme leadership gate unlocking your 5th concurrent march', 1, 10, NULL, 2, 54000, 960, 100, 1400, NULL, 24),
  ('mil_march_capacity', 'military', 10, 1, 'قيادة الفيالق', 'Legion Command', 'يزيد سعة المسيرة +5% والهجوم والدفاع الشامل +2% لكل مستوى', 'Expands march capacity +5% and all troop atk/def +2% per level', 10, 12, NULL, 1, 68000, 1200, 500, 480, NULL, 25),
  ('dev_wall_durability', 'defense', 1, 1, 'أسوار التيتانيوم', 'Titanium Perimeter', 'يرفع متانة سور الأمن الدفاعي +6% لكل مستوى', 'Boosts city perimeter wall durability +6% per level', 5, 1, NULL, 0, 9000, 200, 600, 260, NULL, 30),
  ('dev_anti_armor_traps', 'defense', 2, 0, 'منظومات مضادات الدروع', 'Anti-Armor Defense', 'يزيد ضرر مضادات الدروع والطيران +5% لكل مستوى', 'Boosts Anti-Armor & Air Defense damage +5% per level', 5, 2, NULL, 1, 14000, 300, 500, 280, 'war_machines', 31),
  ('dev_anti_sniper_traps', 'defense', 2, 1, 'رادارات كشف القنص', 'Anti-Sniper Recon', 'يزيد ضرر رادار التشويش ضد القناصة +5% لكل مستوى', 'Boosts Anti-Sniper Recon Radar damage +5% per level', 5, 2, NULL, 1, 14000, 300, 500, 280, 'snipers', 32),
  ('dev_anti_infantry_traps', 'defense', 2, 2, 'شبكات ألغام المشاة', 'Anti-Infantry Mines', 'يزيد ضرر متاريس وألغام المشاة +5% لكل مستوى', 'Boosts Anti-Infantry Mines damage +5% per level', 5, 2, NULL, 1, 14000, 300, 500, 280, 'infantry', 33),
  ('def_garrison_command', 'defense', 3, 1, 'عقيدة الحامية', 'Garrison Doctrine', 'بوابة مركزية ترفع دفاع قوات الحامية +8% ودفاع المدينة العام +3%', 'Central gate raising garrison defense +8% and all defense +3%', 1, 4, NULL, 3, 24000, 480, 800, 700, NULL, 34),
  ('def_trap_capacity', 'defense', 4, 0, 'توسعة شبكة الفخاخ', 'Trap Grid Expansion', 'يزيد السعة القصوى لفخاخ السور +6% لكل مستوى', 'Expands maximum wall trap capacity +6% per level', 10, 5, NULL, 1, 22000, 460, 600, 300, NULL, 35),
  ('def_garrison_vitality', 'defense', 4, 2, 'تحصين الحامية', 'Bastion Vitality', 'يرفع حيوية القوات المدافعة عن المقر +3.5% لكل مستوى', 'Boosts garrison troop vitality when defending HQ +3.5% per level', 10, 5, NULL, 1, 22000, 460, 350, 310, NULL, 36),
  ('def_garrison_evasion', 'defense', 5, 0, 'مراوغة الدفاعات', 'Perimeter Evasion', 'يزيد تفادي الحامية أثناء الدفاع عن المدينة +3% لكل مستوى', 'Boosts garrison evasion while defending HQ +3% per level', 10, 7, NULL, 2, 34000, 660, 300, 340, NULL, 37),
  ('def_counter_siege', 'defense', 5, 2, 'مدفعية صد الحصار', 'Counter-Siege Turrets', 'يرفع ضرر أبراج الدفاع وفخاخ السور ضد الغزاة +4% لكل مستوى', 'Boosts defensive trap/wall counter-siege power +4% per level', 10, 7, NULL, 2, 34000, 660, 400, 340, NULL, 38),
  ('dev_city_fortress', 'defense', 6, 1, 'الحصن المنيع', 'Sovereign Citadel', 'يرفع الدفاع الكلي عن المدينة ضد الغزاة +4% لكل مستوى', 'Boosts overall city defense against attackers +4% per level', 10, 9, NULL, 3, 52000, 1020, 400, 440, NULL, 39),
  ('aow_war_doctrine', 'art_of_war', 1, 1, 'عقيدة الحرب', 'Art of War Doctrine', 'يخفض هجوم ودفاع جيش الخصم -1.5% لكل مستوى', 'Reduces enemy army attack & defense by -1.5% per level', 5, 2, NULL, 0, 12000, 260, 150, 280, NULL, 40),
  ('aow_debuff_infantry_def', 'art_of_war', 2, 0, 'خرق دروع المشاة', 'Shatter Infantry Armor', 'يقلل دفاع مشاة الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Infantry defense by -2.5% per level', 5, 3, NULL, 1, 16000, 340, 250, 290, 'infantry', 41),
  ('aow_debuff_snipers_def', 'art_of_war', 2, 1, 'كشف سواتر القناصة', 'Expose Sniper Cover', 'يقلل دفاع قناصة الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Snipers defense by -2.5% per level', 5, 3, NULL, 1, 16000, 340, 250, 290, 'snipers', 42),
  ('aow_debuff_war_machines_def', 'art_of_war', 2, 2, 'اختراق تدريع الآلات', 'Pierce Armor Plating', 'يقلل دفاع آلات حرب الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy War Machines defense by -2.5% per level', 5, 3, NULL, 1, 16000, 340, 250, 290, 'war_machines', 43),
  ('aow_debuff_cargo_def', 'art_of_war', 2, 3, 'تخريب قوافل الشحن', 'Convoy Armor Sabotage', 'يقلل دفاع فرق شحن الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Cargo Teams defense by -2.5% per level', 5, 3, NULL, 1, 16000, 340, 250, 290, 'cargo', 44),
  ('aow_tactical_disruption', 'art_of_war', 3, 1, 'إرباك القيادة', 'Tactical Disruption', 'بوابة مركزية تقلل دفاع جيش الخصم بالكامل بمقدار -5%', 'Central gate reducing all enemy defense by -5%', 1, 5, NULL, 3, 28000, 560, 500, 800, NULL, 45),
  ('aow_debuff_infantry_atk', 'art_of_war', 4, 0, 'إضعاف نيران المشاة', 'Suppress Infantry Fire', 'يخفض قوة هجوم مشاة الخصم -2% لكل مستوى', 'Reduces enemy Infantry attack by -2% per level', 10, 6, NULL, 1, 26000, 520, 200, 320, 'infantry', 46),
  ('aow_debuff_snipers_atk', 'art_of_war', 4, 2, 'تعطيل رماية القناصة', 'Dampen Sniper Volleys', 'يخفض قوة هجوم قناصة الخصم -2% لكل مستوى', 'Reduces enemy Snipers attack by -2% per level', 10, 6, NULL, 1, 26000, 520, 200, 320, 'snipers', 47),
  ('aow_debuff_enemy_hp', 'art_of_war', 5, 0, 'استنزاف حيوية الخصم', 'Attrition Doctrine', 'يخفض حيوية جميع قوات الخصم -2% لكل مستوى', 'Reduces all enemy troop vitality by -2% per level', 10, 8, NULL, 2, 38000, 740, 200, 360, NULL, 48),
  ('aow_debuff_enemy_evasion', 'art_of_war', 5, 1, 'تتبع الأهداف', 'Target Lock', 'يخفض تفادي قوات الخصم -2.5% لكل مستوى', 'Reduces enemy troop evasion by -2.5% per level', 10, 8, NULL, 1, 38000, 740, 250, 360, NULL, 49),
  ('aow_debuff_enemy_speed', 'art_of_war', 5, 2, 'تعطيل سرعة الخصم', 'Tempo Interference', 'يخفض سرعة ضرب قوات الخصم -2% لكل مستوى', 'Reduces enemy combat speed by -2% per level', 10, 8, NULL, 2, 38000, 740, 200, 360, NULL, 50),
  ('aow_grand_sabotage', 'art_of_war', 6, 1, 'التخريب الشامل', 'Grand Sabotage', 'يخفض هجوم وحيوية جميع قوات الخصم -2% إضافية لكل مستوى', 'Reduces enemy army attack & vitality by -2% more per level', 10, 10, NULL, 3, 62000, 1100, 200, 480, NULL, 51),
  ('sup_gather_speed', 'support', 1, 1, 'تقنيات التنقيب السريع', 'Swift Extraction', 'يرفع سرعة جمع الموارد من خريطة العالم +6% لكل مستوى', 'Increases World Map resource gathering speed +6% per level', 5, 1, NULL, 0, 8000, 180, 600, 240, NULL, 60),
  ('sup_hospital_capacity', 'support', 2, 0, 'توسعة أجنحة المستشفى', 'Hospital Expansion', 'يزيد سعة المستشفى لاستيعاب الجرحى +8% لكل مستوى', 'Expands hospital wounded capacity +8% per level', 10, 2, NULL, 1, 15000, 320, 800, 270, NULL, 61),
  ('sup_heal_speed', 'support', 2, 1, 'الاستشفاء السريع', 'Rapid Triage', 'يسرّع علاج الجرحى في المستشفى +4% لكل مستوى', 'Speeds up wounded troop healing +4% per level', 10, 2, NULL, 1, 14000, 300, 400, 260, NULL, 62),
  ('sup_heal_cost', 'support', 2, 2, 'ترشيد الدواء', 'Medical Logistics', 'يخفض تكلفة علاج الجرحى +4% لكل مستوى', 'Reduces hospital healing costs +4% per level', 5, 2, NULL, 1, 13000, 280, 400, 250, NULL, 63),
  ('sup_field_logistics', 'support', 3, 1, 'الإمداد الميداني', 'Field Logistics Gate', 'بوابة مركزية ترفع سرعة الجمع +10% وسرعة المسير +5%', 'Central gate adding +10% gathering speed and +5% march speed', 1, 4, NULL, 3, 22000, 440, 1000, 650, NULL, 64),
  ('sup_march_speed', 'support', 4, 0, 'مسير القوافل السريع', 'Forced March', 'يزيد سرعة سير الجنود والمسيرات +4% لكل مستوى', 'Boosts world march travel speed +4% per level', 10, 5, NULL, 1, 20000, 420, 400, 290, NULL, 65),
  ('sup_return_speed', 'support', 4, 1, 'انسحاب تكتيكي', 'Swift Return', 'يزيد سرعة عودة المسيرات +5% لكل مستوى', 'Accelerates march return speed +5% per level', 10, 5, NULL, 1, 20000, 420, 500, 290, NULL, 66),
  ('sup_gather_speed_2', 'support', 4, 2, 'التنقيب المتقدم', 'Deep Vein Extraction', 'يرفع سرعة جمع الموارد من الخريطة +7% لكل مستوى', 'Boosts World Map gathering speed +7% per level', 10, 5, NULL, 1, 22000, 460, 700, 310, NULL, 67),
  ('sup_hideout_capacity', 'support', 5, 0, 'توسعة المخبأ', 'Deep Bunker', 'يرفع سعة المخبأ لإيواء القوات +6% لكل مستوى', 'Expands troop shelter capacity +6% per level', 10, 7, NULL, 3, 30000, 620, 600, 330, NULL, 68),
  ('sup_rally_logistics', 'support', 5, 2, 'لوجستيات الحشود', 'Rally Logistics', 'يعزز تنسيق وسرعة حشود التحالف +5% لكل مستوى', 'Boosts alliance rally coordination & speed +5% per level', 10, 7, NULL, 3, 34000, 700, 500, 350, NULL, 69),
  ('sup_vault_protection', 'support', 6, 1, 'تشفير الخزينة', 'Vault Encryption', 'يزيد سعة الحماية بالخزينة والمستودع +6% لكل مستوى', 'Strengthens protected vault & storage caps +6% per level', 10, 9, NULL, 3, 46000, 880, 600, 390, NULL, 70),
  ('eco_city_revenue', 'economy', 1, 1, 'إيرادات المشاريع', 'Project Revenues', 'يرفع عوائد مشاريع المدينة عند التحصيل +3% لكل مستوى', 'Boosts city operating revenue on collection +3% per level', 5, 1, NULL, 0, 8500, 200, 300, 240, NULL, 80),
  ('dev_construction_speed', 'economy', 2, 0, 'هندسة التشييد', 'Construction Speed', 'يسرّع بناء وتطوير جميع المباني +3.5% لكل مستوى', 'Accelerates all building upgrades +3.5% per level', 10, 1, NULL, 1, 11000, 240, 350, 260, NULL, 81),
  ('dev_research_speed', 'economy', 2, 1, 'منهجية الأبحاث', 'Research Acceleration', 'يسرّع جميع الأبحاث العلمية في المعهد +4% لكل مستوى', 'Accelerates all institute science research +4% per level', 10, 1, NULL, 1, 11000, 240, 400, 260, NULL, 82),
  ('dev_construction_cost', 'economy', 2, 2, 'اقتصاد المواد', 'Cost Architecture', 'يخفض تكلفة ترقية المباني +3% لكل مستوى', 'Reduces building upgrade resource & cash cost +3% per level', 5, 2, NULL, 1, 12000, 260, 300, 250, NULL, 83),
  ('eco_supply_efficiency', 'economy', 3, 1, 'سلاسل التوريد المتكاملة', 'Supply Chain Gate', 'بوابة مركزية ترفع سرعة الجمع +5% وعائد التوريد +6%', 'Central gate adding +5% gather speed and +6% supply efficiency', 1, 3, NULL, 2, 20000, 400, 600, 620, NULL, 84),
  ('eco_agro_yield', 'economy', 4, 0, 'الهندسة الزراعية', 'Agro Engineering', 'يرفع إنتاج المزارع والصوامع +3% لكل مستوى', 'Boosts farm & grain silo output +3% per level', 10, 4, NULL, 1, 18000, 380, 300, 280, NULL, 85),
  ('eco_industrial_output', 'economy', 4, 1, 'الأتمتة الصناعية', 'Industrial Automation', 'يعزز أرباح المصانع والمسابك +3% لكل مستوى', 'Enhances factories & iron foundry output +3% per level', 10, 5, NULL, 1, 24000, 520, 300, 300, NULL, 86),
  ('eco_cargo_load', 'economy', 4, 2, 'حمولة القوافل', 'Heavy Cargo Payload', 'يزيد حمولة الغنائم والجمع في المسيرات +5% لكل مستوى', 'Increases march loot & gather load capacity +5% per level', 10, 4, NULL, 1, 18000, 380, 500, 280, NULL, 87),
  ('eco_aviation_profit', 'economy', 5, 0, 'اقتصاديات الطيران', 'Aviation Economics', 'يزيد أرباح رحلات المطار الدولي +3% لكل مستوى', 'Increases International Airport flight revenue +3% per level', 10, 6, NULL, 3, 30000, 640, 300, 320, NULL, 88),
  ('eco_space_mining', 'economy', 5, 2, 'التعدين الكوني', 'Cosmic Mining', 'يرفع عوائد المحطة الفضائية والمعادن +3% لكل مستوى', 'Boosts cosmic exchange & mining payouts +3% per level', 10, 8, NULL, 3, 46000, 900, 300, 360, NULL, 89),
  ('eco_empire_treasury', 'economy', 6, 1, 'الخزينة الملكية', 'Royal Treasury', 'مضاعف شامل لأرباح المدينة +4% لكل مستوى', 'Extra global city revenue multiplier +4% per level', 10, 10, NULL, 3, 58000, 1100, 400, 440, NULL, 90)
ON CONFLICT (tech_key) DO UPDATE SET
  branch_key = EXCLUDED.branch_key,
  tier_row = EXCLUDED.tier_row,
  col_slot = EXCLUDED.col_slot,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  desc_ar = EXCLUDED.desc_ar,
  desc_en = EXCLUDED.desc_en,
  max_level = EXCLUDED.max_level,
  required_center_level = EXCLUDED.required_center_level,
  prereq_min_level = EXCLUDED.prereq_min_level,
  base_cost_cash = EXCLUDED.base_cost_cash,
  base_duration_secs = EXCLUDED.base_duration_secs,
  bonus_bps_per_level = EXCLUDED.bonus_bps_per_level,
  power_per_level = EXCLUDED.power_per_level,
  unit_scope = EXCLUDED.unit_scope,
  sort_order = EXCLUDED.sort_order;

DO $$
DECLARE
  v_pair record;
BEGIN
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'mil_combat_doctrine';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_combat_doctrine' WHERE tech_key = 'mil_infantry_attack';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_combat_doctrine' WHERE tech_key = 'mil_snipers_attack';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_combat_doctrine' WHERE tech_key = 'mil_war_machines_attack';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_combat_doctrine' WHERE tech_key = 'mil_cargo_attack';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_attack' WHERE tech_key = 'mil_leadership_1';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_1' WHERE tech_key = 'mil_infantry_defense';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_1' WHERE tech_key = 'mil_snipers_defense';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_1' WHERE tech_key = 'mil_war_machines_defense';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_1' WHERE tech_key = 'mil_cargo_defense';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_defense' WHERE tech_key = 'mil_infantry_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_snipers_defense' WHERE tech_key = 'mil_snipers_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_war_machines_defense' WHERE tech_key = 'mil_war_machines_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_cargo_defense' WHERE tech_key = 'mil_cargo_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_hp' WHERE tech_key = 'mil_leadership_2';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_2' WHERE tech_key = 'mil_infantry_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_2' WHERE tech_key = 'mil_snipers_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_2' WHERE tech_key = 'mil_war_machines_evasion';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_2' WHERE tech_key = 'mil_cargo_evasion';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_speed' WHERE tech_key = 'mil_infantry_train_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_snipers_speed' WHERE tech_key = 'mil_snipers_train_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_war_machines_evasion' WHERE tech_key = 'mil_war_machines_train_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_cargo_evasion' WHERE tech_key = 'mil_cargo_train_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_train_speed' WHERE tech_key = 'mil_leadership_3';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_3' WHERE tech_key = 'mil_march_capacity';
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'dev_wall_durability';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'dev_wall_durability' WHERE tech_key = 'dev_anti_armor_traps';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'dev_wall_durability' WHERE tech_key = 'dev_anti_sniper_traps';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'dev_wall_durability' WHERE tech_key = 'dev_anti_infantry_traps';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'dev_wall_durability' WHERE tech_key = 'def_garrison_command';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_garrison_command' WHERE tech_key = 'def_trap_capacity';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_garrison_command' WHERE tech_key = 'def_garrison_vitality';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_trap_capacity' WHERE tech_key = 'def_garrison_evasion';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_garrison_vitality' WHERE tech_key = 'def_counter_siege';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_garrison_vitality' WHERE tech_key = 'dev_city_fortress';
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'aow_war_doctrine';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_debuff_infantry_def';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_debuff_snipers_def';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_debuff_war_machines_def';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_debuff_cargo_def';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_tactical_disruption';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_tactical_disruption' WHERE tech_key = 'aow_debuff_infantry_atk';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_tactical_disruption' WHERE tech_key = 'aow_debuff_snipers_atk';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_debuff_infantry_atk' WHERE tech_key = 'aow_debuff_enemy_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_tactical_disruption' WHERE tech_key = 'aow_debuff_enemy_evasion';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_debuff_snipers_atk' WHERE tech_key = 'aow_debuff_enemy_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_debuff_enemy_hp' WHERE tech_key = 'aow_grand_sabotage';
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'sup_gather_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_gather_speed' WHERE tech_key = 'sup_hospital_capacity';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_gather_speed' WHERE tech_key = 'sup_heal_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_gather_speed' WHERE tech_key = 'sup_heal_cost';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_gather_speed' WHERE tech_key = 'sup_field_logistics';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_field_logistics' WHERE tech_key = 'sup_march_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_field_logistics' WHERE tech_key = 'sup_return_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_field_logistics' WHERE tech_key = 'sup_gather_speed_2';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_hospital_capacity' WHERE tech_key = 'sup_hideout_capacity';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_march_speed' WHERE tech_key = 'sup_rally_logistics';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_hideout_capacity' WHERE tech_key = 'sup_vault_protection';
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'eco_city_revenue';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_city_revenue' WHERE tech_key = 'dev_construction_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_city_revenue' WHERE tech_key = 'dev_research_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_city_revenue' WHERE tech_key = 'dev_construction_cost';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_city_revenue' WHERE tech_key = 'eco_supply_efficiency';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_supply_efficiency' WHERE tech_key = 'eco_agro_yield';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_supply_efficiency' WHERE tech_key = 'eco_industrial_output';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_supply_efficiency' WHERE tech_key = 'eco_cargo_load';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_cargo_load' WHERE tech_key = 'eco_aviation_profit';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_industrial_output' WHERE tech_key = 'eco_space_mining';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_space_mining' WHERE tech_key = 'eco_empire_treasury';

  IF to_regclass('public.player_science_research') IS NOT NULL THEN
    FOR v_pair IN
      SELECT * FROM (VALUES
        ('mil_guards_attack', 'mil_infantry_attack'),
        ('mil_hackers_attack', 'mil_snipers_attack'),
        ('mil_media_attack', 'mil_war_machines_attack'),
        ('mil_guards_defense', 'mil_infantry_defense'),
        ('mil_hackers_defense', 'mil_snipers_defense'),
        ('mil_media_defense', 'mil_war_machines_defense'),
        ('mil_guards_hp', 'mil_infantry_hp'),
        ('mil_hackers_hp', 'mil_snipers_hp'),
        ('mil_media_hp', 'mil_war_machines_hp'),
        ('mil_guards_speed', 'mil_infantry_speed'),
        ('mil_hackers_speed', 'mil_snipers_speed'),
        ('mil_media_evasion', 'mil_war_machines_evasion'),
        ('mil_guards_train_speed', 'mil_infantry_train_speed'),
        ('mil_hackers_train_speed', 'mil_snipers_train_speed'),
        ('mil_media_train_speed', 'mil_war_machines_train_speed'),
        ('def_legal_traps', 'dev_anti_armor_traps'),
        ('dev_legal_traps', 'dev_anti_armor_traps'),
        ('def_media_traps', 'dev_anti_sniper_traps'),
        ('dev_media_traps', 'dev_anti_sniper_traps'),
        ('def_financial_traps', 'dev_anti_infantry_traps'),
        ('dev_financial_traps', 'dev_anti_infantry_traps'),
        ('aow_debuff_guards_def', 'aow_debuff_infantry_def'),
        ('aow_debuff_hackers_def', 'aow_debuff_snipers_def'),
        ('aow_debuff_media_def', 'aow_debuff_war_machines_def'),
        ('aow_debuff_guards_atk', 'aow_debuff_infantry_atk'),
        ('aow_debuff_hackers_atk', 'aow_debuff_snipers_atk')
      ) AS t(old_key, new_key)
    LOOP
      INSERT INTO public.player_science_research (
        user_id, tech_key, level, upgrading_ends_at, upgrading_cost_cash,
        upgrading_cost_food, upgrading_cost_iron, upgrading_cost_oil, updated_at
      )
      SELECT
        r.user_id, v_pair.new_key, r.level, r.upgrading_ends_at, r.upgrading_cost_cash,
        r.upgrading_cost_food, r.upgrading_cost_iron, r.upgrading_cost_oil, r.updated_at
      FROM public.player_science_research r
      WHERE r.tech_key = v_pair.old_key
      ON CONFLICT (user_id, tech_key) DO UPDATE SET
        level = GREATEST(public.player_science_research.level, EXCLUDED.level),
        upgrading_ends_at = COALESCE(public.player_science_research.upgrading_ends_at, EXCLUDED.upgrading_ends_at),
        upgrading_cost_cash = GREATEST(public.player_science_research.upgrading_cost_cash, EXCLUDED.upgrading_cost_cash),
        upgrading_cost_food = GREATEST(public.player_science_research.upgrading_cost_food, EXCLUDED.upgrading_cost_food),
        upgrading_cost_iron = GREATEST(public.player_science_research.upgrading_cost_iron, EXCLUDED.upgrading_cost_iron),
        upgrading_cost_oil = GREATEST(public.player_science_research.upgrading_cost_oil, EXCLUDED.upgrading_cost_oil),
        updated_at = timezone('utc', now());

      DELETE FROM public.player_science_research WHERE tech_key = v_pair.old_key;
    END LOOP;
  END IF;

  DELETE FROM public.science_tech_configs
  WHERE tech_key IN (
    'mil_guards_attack', 'mil_hackers_attack', 'mil_media_attack',
    'mil_guards_defense', 'mil_hackers_defense', 'mil_media_defense',
    'mil_guards_hp', 'mil_hackers_hp', 'mil_media_hp',
    'mil_guards_speed', 'mil_hackers_speed', 'mil_media_evasion',
    'mil_guards_train_speed', 'mil_hackers_train_speed', 'mil_media_train_speed',
    'def_legal_traps', 'dev_legal_traps', 'def_media_traps', 'dev_media_traps', 'def_financial_traps', 'dev_financial_traps',
    'aow_debuff_guards_def', 'aow_debuff_hackers_def', 'aow_debuff_media_def',
    'aow_debuff_guards_atk', 'aow_debuff_hackers_atk'
  );

  ALTER TABLE public.science_tech_configs
    ADD CONSTRAINT science_tech_configs_unit_scope_check
    CHECK (unit_scope IS NULL OR unit_scope IN ('infantry', 'snipers', 'war_machines', 'cargo'));
END
$$;

-- 7. Historical JSONB Payloads Migration (world_marches, world_rally_members, battle_reports)
CREATE OR REPLACE FUNCTION public._remap_unit_jsonb_array(p_arr jsonb)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_arr IS NULL OR jsonb_typeof(p_arr) <> 'array' THEN p_arr
    ELSE COALESCE((
      SELECT jsonb_agg(
        CASE
          WHEN elem ? 'unit_type' THEN
            jsonb_set(
              CASE
                WHEN elem ? 'hero_key' AND elem->>'hero_key' IS NOT NULL THEN
                  jsonb_set(elem, '{hero_key}', to_jsonb(public._normalize_hero_key(elem->>'hero_key')), true)
                ELSE elem
              END,
              '{unit_type}',
              to_jsonb(public._normalize_unit_class(elem->>'unit_type')),
              true
            )
          ELSE elem
        END
      )
      FROM jsonb_array_elements(p_arr) elem
    ), '[]'::jsonb)
  END;
$$;

CREATE OR REPLACE FUNCTION public._remap_buff_jsonb_keys(p_obj jsonb)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_obj IS NULL OR jsonb_typeof(p_obj) <> 'object' THEN p_obj
    ELSE COALESCE((
      SELECT jsonb_object_agg(
        CASE
          WHEN k ~ '^guards_' THEN regexp_replace(k, '^guards_', 'infantry_')
          WHEN k ~ '^hackers_' THEN regexp_replace(k, '^hackers_', 'snipers_')
          WHEN k ~ '^media_' THEN regexp_replace(k, '^media_', 'war_machines_')
          ELSE k
        END,
        v
      )
      FROM jsonb_each(p_obj) AS kv(k, v)
    ), '{}'::jsonb)
  END;
$$;

DO $$
BEGIN
  IF to_regclass('public.world_marches') IS NOT NULL THEN
    UPDATE public.world_marches
    SET units = public._remap_unit_jsonb_array(units),
        hero_keys = CASE
          WHEN hero_keys IS NOT NULL AND jsonb_typeof(hero_keys) = 'array' THEN
            COALESCE((SELECT jsonb_agg(to_jsonb(public._normalize_hero_key(hk))) FROM jsonb_array_elements_text(hero_keys) hk), '[]'::jsonb)
          ELSE hero_keys
        END
    WHERE units::text ~ '(guards|hackers|media)'
       OR COALESCE(hero_keys::text, '') ~ 'hero_(guards|hackers|media)_';
  END IF;

  IF to_regclass('public.world_rally_members') IS NOT NULL THEN
    UPDATE public.world_rally_members
    SET units = public._remap_unit_jsonb_array(units)
    WHERE units::text ~ '(guards|hackers|media)';
  END IF;

  IF to_regclass('public.battle_reports') IS NOT NULL THEN
    UPDATE public.battle_reports
    SET details =
      jsonb_set(
        jsonb_set(
          jsonb_set(
            jsonb_set(
              jsonb_set(
                jsonb_set(
                  details,
                  '{attacker_classes}',
                  public._remap_unit_jsonb_array(details->'attacker_classes'),
                  true
                ),
                '{defender_classes}',
                public._remap_unit_jsonb_array(details->'defender_classes'),
                true
              ),
              '{attacker_squads}',
              public._remap_unit_jsonb_array(details->'attacker_squads'),
              true
            ),
            '{defender_squads}',
            public._remap_unit_jsonb_array(details->'defender_squads'),
            true
          ),
          '{attacker_buffs}',
          public._remap_buff_jsonb_keys(details->'attacker_buffs'),
          true
        ),
        '{defender_buffs}',
        public._remap_buff_jsonb_keys(details->'defender_buffs'),
        true
      )
    WHERE details IS NOT NULL
      AND details::text ~ '(guards|hackers|media)';
  END IF;
END
$$;

-- 8. Updated Building, Combat, Science, Heroes & March RPCs
CREATE OR REPLACE FUNCTION public.get_building_unlock_hq_level(
  p_building_key text
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE public._normalize_barracks_key(p_building_key)
    WHEN 'parent_hq' THEN 1
    WHEN 'kiosk' THEN 1
    WHEN 'coffee_cart' THEN 1
    WHEN 'farm' THEN 1
    WHEN 'grain_silo' THEN 1
    WHEN 'infantry_barracks' THEN 1
    WHEN 'supermarket' THEN 1
    WHEN 'software_company' THEN 1
    WHEN 'shipping_company' THEN 1
    WHEN 'snipers_barracks' THEN 2
    WHEN 'iron_foundry' THEN 3
    WHEN 'cargo_barracks' THEN 3
    WHEN 'research_center' THEN 4
    WHEN 'war_machines_barracks' THEN 4
    WHEN 'hr_office' THEN 5
    WHEN 'storage' THEN 6
    WHEN 'oil_extractor' THEN 6
    WHEN 'alliance_hq' THEN 7
    WHEN 'gear_workshop' THEN 8
    WHEN 'import_export' THEN 11
    WHEN 'food_factory' THEN 12
    WHEN 'production_studio' THEN 14
    WHEN 'solar_power' THEN 16
    WHEN 'hospital' THEN 17
    WHEN 'corporate_bank' THEN 18
    WHEN 'car_factory' THEN 20
    WHEN 'chip_factory' THEN 21
    WHEN 'petrochemicals' THEN 22
    WHEN 'oil_refinery' THEN 23
    WHEN 'airport' THEN 25
    WHEN 'rocket_factory' THEN 26
    WHEN 'satellites' THEN 28
    WHEN 'space_station' THEN 30
    ELSE 1
  END;
$$;

CREATE OR REPLACE FUNCTION public.resolve_player_building_category(
  p_building_key text
)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := public._normalize_barracks_key(p_building_key);
  v_type_oid oid;
  v_type_kind "char";
  v_candidates text[];
  v_preferred text[];
  v_pick text;
BEGIN
  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN CASE WHEN v_clean_key = 'parent_hq' THEN 'hq' ELSE 'project' END;
  END IF;

  SELECT a.atttypid, t.typtype
  INTO v_type_oid, v_type_kind
  FROM pg_attribute a
  JOIN pg_type t ON t.oid = a.atttypid
  WHERE a.attrelid = to_regclass('public.player_buildings')
    AND a.attname = 'category'
    AND NOT a.attisdropped;

  IF v_clean_key = 'parent_hq' THEN
    v_preferred := ARRAY['hq', 'headquarters', 'parent', 'core', 'command', 'main'];
  ELSIF v_clean_key IN ('infantry_barracks', 'snipers_barracks', 'war_machines_barracks', 'cargo_barracks') THEN
    v_preferred := ARRAY['military', 'support', 'utility', 'facility', 'project'];
  ELSIF v_clean_key IN ('research_center', 'hr_office', 'storage', 'alliance_hq', 'gear_workshop') THEN
    v_preferred := ARRAY['support', 'utility', 'facility', 'enterprise', 'corporate', 'project'];
  ELSIF v_clean_key IN ('grain_silo', 'iron_foundry', 'oil_extractor') THEN
    v_preferred := ARRAY['production', 'resource', 'project', 'industrial', 'commercial', 'business'];
  ELSIF v_clean_key IN (
    'shipping_company', 'software_company', 'import_export', 'food_factory',
    'production_studio', 'solar_power', 'hospital', 'corporate_bank',
    'car_factory', 'chip_factory', 'petrochemicals', 'oil_refinery',
    'airport', 'rocket_factory', 'satellites', 'space_station'
  ) THEN
    v_preferred := ARRAY['expansion', 'industrial', 'enterprise', 'corporate', 'commercial', 'business', 'project'];
  ELSE
    v_preferred := ARRAY['project', 'business', 'commercial', 'retail', 'starter', 'economic', 'production'];
  END IF;

  IF v_type_kind = 'e' THEN
    SELECT array_agg(e.enumlabel ORDER BY e.enumsortorder)
    INTO v_candidates
    FROM pg_enum e
    WHERE e.enumtypid = v_type_oid;
  ELSE
    SELECT array_agg(DISTINCT m[1])
    INTO v_candidates
    FROM pg_constraint c,
         regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''', 'g') AS m
    WHERE c.conrelid = to_regclass('public.player_buildings')
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ~* '\ycategory\y';
  END IF;

  IF v_candidates IS NOT NULL AND array_length(v_candidates, 1) > 0 THEN
    FOREACH v_pick IN ARRAY v_preferred LOOP
      IF v_pick = ANY (v_candidates) THEN
        RETURN v_pick;
      END IF;
    END LOOP;
    RETURN v_candidates[1];
  END IF;

  RETURN v_preferred[1];
END;
$$;

CREATE OR REPLACE FUNCTION public.trg_player_buildings_fill_defaults()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row jsonb := to_jsonb(NEW);
  v_patch jsonb := '{}'::jsonb;
  v_clean_key text := public._normalize_barracks_key(COALESCE(v_row->>'building_key', v_row->>'key', ''));
  v_tier int;
BEGIN
  IF (v_row ? 'category') AND NULLIF(trim(COALESCE(v_row->>'category', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object(
      'category',
      public.resolve_player_building_category(v_clean_key)
    );
  END IF;

  IF (v_row ? 'tier') AND NULLIF(trim(COALESCE(v_row->>'tier', '')), '') IS NULL THEN
    v_tier := CASE
      WHEN v_clean_key IN ('parent_hq', 'kiosk', 'coffee_cart') THEN 1
      WHEN v_clean_key IN ('farm', 'supermarket', 'software_company') THEN 2
      ELSE 3
    END;
    v_patch := v_patch || jsonb_build_object('tier', v_tier);
  END IF;

  IF (v_row ? 'status') AND NULLIF(trim(COALESCE(v_row->>'status', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object('status', 'idle');
  END IF;

  IF (v_row ? 'max_level') AND NULLIF(trim(COALESCE(v_row->>'max_level', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object('max_level', 30);
  END IF;

  IF v_patch <> '{}'::jsonb THEN
    NEW := jsonb_populate_record(NEW, v_patch);
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.initialize_player_buildings(
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_keys text[] := ARRAY[
    'parent_hq',
    'kiosk',
    'coffee_cart',
    'farm',
    'grain_silo',
    'infantry_barracks',
    'supermarket',
    'software_company',
    'shipping_company'
  ];
  v_key text;
  v_has_user_id boolean;
  v_has_player_id boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_user_id IS NOT NULL AND p_user_id <> v_uid THEN
    RAISE EXCEPTION 'Forbidden user_id mismatch';
  END IF;

  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'player_buildings table missing');
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'player_id'
  ) INTO v_has_player_id;

  FOREACH v_key IN ARRAY v_keys LOOP
    IF v_has_user_id THEN
      INSERT INTO public.player_buildings (user_id, building_key, level)
      VALUES (v_uid, v_key, 1)
      ON CONFLICT DO NOTHING;
    ELSIF v_has_player_id THEN
      INSERT INTO public.player_buildings (player_id, building_key, level)
      VALUES (v_uid, v_key, 1)
      ON CONFLICT DO NOTHING;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok', true, 'user_id', v_uid);
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_building_upgrade_quote(
  p_building_key text,
  p_current_level int,
  p_user_id uuid DEFAULT auth.uid()
)
RETURNS TABLE (
  target_level int,
  base_cash_cost bigint,
  effective_cash_cost bigint,
  base_duration_seconds int,
  effective_duration_seconds int,
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  base_food_cost bigint,
  effective_food_cost bigint,
  base_iron_cost bigint,
  effective_iron_cost bigint,
  base_oil_cost bigint,
  effective_oil_cost bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := public._normalize_barracks_key(COALESCE(NULLIF(trim(p_building_key), ''), 'parent_hq'));
  v_clamped int := GREATEST(1, LEAST(30, COALESCE(p_current_level, 1)));
  v_base_cost_seed bigint;
  v_base_secs_seed int;
  v_t int;
  v_speed_bps int := 0;
  v_cost_bps int := 0;
  v_sci jsonb;
  v_vip jsonb;
  v_unlock_hq int;
  v_eff_gate int;
  v_w_food numeric;
  v_w_iron numeric;
  v_w_oil numeric;
BEGIN
  IF v_clamped >= 30 THEN
    target_level := 30;
    base_cash_cost := 0;
    effective_cash_cost := 0;
    base_duration_seconds := 0;
    effective_duration_seconds := 0;
    build_speed_bonus_bps := 0;
    cost_reduction_bps := 0;
    base_food_cost := 0;
    effective_food_cost := 0;
    base_iron_cost := 0;
    effective_iron_cost := 0;
    base_oil_cost := 0;
    effective_oil_cost := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  CASE v_clean_key
    WHEN 'parent_hq' THEN v_base_cost_seed := 1200; v_base_secs_seed := 45;
    WHEN 'kiosk' THEN v_base_cost_seed := 500; v_base_secs_seed := 20;
    WHEN 'coffee_cart' THEN v_base_cost_seed := 750; v_base_secs_seed := 30;
    WHEN 'farm' THEN v_base_cost_seed := 2400; v_base_secs_seed := 120;
    WHEN 'grain_silo' THEN v_base_cost_seed := 600; v_base_secs_seed := 25;
    WHEN 'infantry_barracks' THEN v_base_cost_seed := 900; v_base_secs_seed := 35;
    WHEN 'snipers_barracks' THEN v_base_cost_seed := 1400; v_base_secs_seed := 55;
    WHEN 'cargo_barracks' THEN v_base_cost_seed := 1900; v_base_secs_seed := 80;
    WHEN 'war_machines_barracks' THEN v_base_cost_seed := 2600; v_base_secs_seed := 120;
    WHEN 'supermarket' THEN v_base_cost_seed := 4800; v_base_secs_seed := 240;
    WHEN 'software_company' THEN v_base_cost_seed := 8500; v_base_secs_seed := 360;
    WHEN 'shipping_company' THEN v_base_cost_seed := 14000; v_base_secs_seed := 600;
    WHEN 'iron_foundry' THEN v_base_cost_seed := 1800; v_base_secs_seed := 60;
    WHEN 'research_center' THEN v_base_cost_seed := 3500; v_base_secs_seed := 180;
    WHEN 'hr_office' THEN v_base_cost_seed := 4600; v_base_secs_seed := 220;
    WHEN 'storage' THEN v_base_cost_seed := 5800; v_base_secs_seed := 260;
    WHEN 'oil_extractor' THEN v_base_cost_seed := 4200; v_base_secs_seed := 150;
    WHEN 'alliance_hq' THEN v_base_cost_seed := 7200; v_base_secs_seed := 320;
    WHEN 'gear_workshop' THEN v_base_cost_seed := 9000; v_base_secs_seed := 420;
    WHEN 'import_export' THEN v_base_cost_seed := 18000; v_base_secs_seed := 600;
    WHEN 'food_factory' THEN v_base_cost_seed := 22000; v_base_secs_seed := 660;
    WHEN 'production_studio' THEN v_base_cost_seed := 28000; v_base_secs_seed := 720;
    WHEN 'solar_power' THEN v_base_cost_seed := 42000; v_base_secs_seed := 780;
    WHEN 'hospital' THEN v_base_cost_seed := 52000; v_base_secs_seed := 810;
    WHEN 'corporate_bank' THEN v_base_cost_seed := 68000; v_base_secs_seed := 840;
    WHEN 'car_factory' THEN v_base_cost_seed := 85000; v_base_secs_seed := 870;
    WHEN 'chip_factory' THEN v_base_cost_seed := 120000; v_base_secs_seed := 900;
    WHEN 'petrochemicals' THEN v_base_cost_seed := 155000; v_base_secs_seed := 900;
    WHEN 'oil_refinery' THEN v_base_cost_seed := 195000; v_base_secs_seed := 900;
    WHEN 'airport' THEN v_base_cost_seed := 260000; v_base_secs_seed := 900;
    WHEN 'rocket_factory' THEN v_base_cost_seed := 380000; v_base_secs_seed := 900;
    WHEN 'satellites' THEN v_base_cost_seed := 520000; v_base_secs_seed := 900;
    WHEN 'space_station' THEN v_base_cost_seed := 750000; v_base_secs_seed := 900;
    ELSE
      RAISE EXCEPTION 'INVALID_BUILDING_KEY:Invalid building key %', v_clean_key;
  END CASE;

  target_level := v_clamped + 1;
  base_cash_cost := ROUND(
    v_base_cost_seed::numeric * POWER(1.42::numeric, v_clamped - 1)
  )::bigint;

  v_unlock_hq := public.get_building_unlock_hq_level(v_clean_key);
  v_eff_gate := GREATEST(target_level, v_unlock_hq);

  IF v_clean_key IN ('infantry_barracks', 'snipers_barracks', 'war_machines_barracks', 'cargo_barracks') THEN
    v_w_food := 0.35; v_w_iron := 0.45; v_w_oil := 0.16;
  ELSIF v_clean_key IN ('farm', 'food_factory', 'grain_silo', 'supermarket', 'hospital') THEN
    v_w_food := 0.35; v_w_iron := 0.25; v_w_oil := 0.12;
  ELSIF v_clean_key IN ('iron_foundry', 'shipping_company', 'import_export', 'car_factory', 'chip_factory', 'rocket_factory', 'storage', 'gear_workshop') THEN
    v_w_food := 0.30; v_w_iron := 0.45; v_w_oil := 0.18;
  ELSIF v_clean_key IN ('oil_extractor', 'solar_power', 'petrochemicals', 'oil_refinery', 'airport', 'satellites', 'space_station') THEN
    v_w_food := 0.28; v_w_iron := 0.35; v_w_oil := 0.28;
  ELSE
    v_w_food := 0.40; v_w_iron := 0.30; v_w_oil := 0.16;
  END IF;

  base_food_cost := ROUND(base_cash_cost::numeric * v_w_food)::bigint;
  base_iron_cost := CASE WHEN v_eff_gate >= 3 THEN ROUND(base_cash_cost::numeric * v_w_iron)::bigint ELSE 0::bigint END;
  base_oil_cost := CASE WHEN v_eff_gate >= 6 THEN ROUND(base_cash_cost::numeric * v_w_oil)::bigint ELSE 0::bigint END;

  IF target_level <= 5 THEN
    base_duration_seconds := LEAST(
      900,
      ROUND(v_base_secs_seed::numeric * POWER(1.8::numeric, target_level - 2))::int
    );
  ELSIF target_level <= 10 THEN
    v_t := target_level - 6;
    base_duration_seconds := 1800 + (v_t * 3150);
  ELSIF target_level <= 15 THEN
    v_t := target_level - 11;
    base_duration_seconds := 21600 + (v_t * 16200);
  ELSIF target_level <= 20 THEN
    v_t := target_level - 16;
    base_duration_seconds := 129600 + (v_t * 75600);
  ELSIF target_level <= 25 THEN
    v_t := target_level - 21;
    base_duration_seconds := 604800 + (v_t * 237600);
  ELSE
    v_t := target_level - 26;
    base_duration_seconds := 1900800 + (v_t * 928800);
  END IF;

  IF to_regclass('public.player_gear') IS NOT NULL AND p_user_id IS NOT NULL THEN
    SELECT
      COALESCE(SUM(g.build_speed_bonus_bps), 0)::int,
      COALESCE(SUM(g.cost_reduction_bps), 0)::int
    INTO v_speed_bps, v_cost_bps
    FROM public.player_gear g
    WHERE g.user_id = p_user_id
      AND g.is_equipped = true;
  END IF;

  IF p_user_id IS NOT NULL AND to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(p_user_id);
    v_speed_bps := COALESCE(v_speed_bps, 0) + COALESCE(NULLIF(v_sci->>'dev_construction_speed_bps', '')::int, 0);
    v_cost_bps := COALESCE(v_cost_bps, 0) + COALESCE(NULLIF(v_sci->>'dev_construction_cost_bps', '')::int, 0);
  END IF;

  IF p_user_id IS NOT NULL THEN
    v_vip := public.get_player_vip_bonuses(p_user_id);
    v_speed_bps := COALESCE(v_speed_bps, 0) + COALESCE(NULLIF(v_vip->>'build_speed_bps', '')::int, 0);
  END IF;

  build_speed_bonus_bps := GREATEST(0, COALESCE(v_speed_bps, 0));
  cost_reduction_bps := LEAST(5000, GREATEST(0, COALESCE(v_cost_bps, 0)));

  IF cost_reduction_bps <= 0 THEN
    effective_cash_cost := base_cash_cost;
    effective_food_cost := base_food_cost;
    effective_iron_cost := base_iron_cost;
    effective_oil_cost := base_oil_cost;
  ELSE
    effective_cash_cost := GREATEST(1, LEAST(base_cash_cost, ROUND(base_cash_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint));
    effective_food_cost := CASE WHEN base_food_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_food_cost, ROUND(base_food_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
    effective_iron_cost := CASE WHEN base_iron_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_iron_cost, ROUND(base_iron_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
    effective_oil_cost := CASE WHEN base_oil_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_oil_cost, ROUND(base_oil_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
  END IF;

  IF build_speed_bonus_bps <= 0 THEN
    effective_duration_seconds := base_duration_seconds;
  ELSE
    effective_duration_seconds := GREATEST(
      1,
      LEAST(
        base_duration_seconds,
        ROUND(
          base_duration_seconds::numeric / (1.0::numeric + (build_speed_bonus_bps::numeric / 10000.0::numeric))
        )::int
      )
    );
  END IF;

  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public.construct_player_building(
  p_building_key text,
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
  v_clean_key text := public._normalize_barracks_key(p_building_key);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_has_user_id boolean := false;
  v_has_player_id boolean := false;
  v_owner_col text;
  v_profile_json jsonb;
  v_existing_count int := 0;
  v_parent_hq_level int := 1;
  v_required_hq int;
  v_quote record;
  v_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_clean_key = '' THEN
    RAISE EXCEPTION 'INVALID_BUILDING_KEY:Building key is required';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response
    INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid
      AND m.user_id = v_user_id;

    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p)
  INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
  ) INTO v_has_player_id;

  IF v_has_user_id THEN
    v_owner_col := 'user_id';
  ELSIF v_has_player_id THEN
    v_owner_col := 'player_id';
  ELSE
    RAISE EXCEPTION 'player_buildings owner column not found';
  END IF;

  EXECUTE format(
    'SELECT COUNT(*)::int
     FROM public.player_buildings b
     WHERE b.%I = $1 AND b.building_key = $2',
    v_owner_col
  ) INTO v_existing_count USING v_user_id, v_clean_key;

  IF v_existing_count > 0 THEN
    RAISE EXCEPTION 'ALREADY_BUILT:Building % already exists in city', v_clean_key;
  END IF;

  EXECUTE format(
    'SELECT COALESCE(MAX(b.level), 1)
     FROM public.player_buildings b
     WHERE b.%I = $1 AND b.building_key = ''parent_hq''',
    v_owner_col
  ) INTO v_parent_hq_level USING v_user_id;

  v_parent_hq_level := GREATEST(
    COALESCE(NULLIF(v_profile_json->>'hq_level', '')::int, 1),
    COALESCE(v_parent_hq_level, 1)
  );

  v_required_hq := public.get_building_unlock_hq_level(v_clean_key);
  IF v_parent_hq_level < v_required_hq THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ level %', v_required_hq;
  END IF;

  SELECT *
  INTO v_quote
  FROM public.compute_building_upgrade_quote(v_clean_key, 1, v_user_id);

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_quote.effective_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance to construct %', v_clean_key;
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_quote.effective_cash_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'INSERT INTO public.player_buildings (%I, building_key, level)
     VALUES ($1, $2, 1)',
    v_owner_col
  ) USING v_user_id, v_clean_key;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'building_key', v_clean_key,
    'level', 1,
    'cash_spent', v_quote.effective_cash_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (
      idempotency_key,
      user_id,
      action,
      response
    )
    VALUES (
      v_idem_uuid,
      v_user_id,
      'construct_player_building',
      v_result
    )
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_counter_multiplier(
  p_attacker_type text,
  p_defender_type text
)
RETURNS numeric
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_a text := public._normalize_unit_class(p_attacker_type);
  v_d text := public._normalize_unit_class(p_defender_type);
BEGIN
  IF (v_a = 'infantry' AND v_d = 'war_machines')
     OR (v_a = 'war_machines' AND v_d = 'snipers')
     OR (v_a = 'snipers' AND v_d = 'infantry') THEN
    RETURN 1.15;
  ELSIF (v_a = 'war_machines' AND v_d = 'infantry')
     OR (v_a = 'snipers' AND v_d = 'war_machines')
     OR (v_a = 'infantry' AND v_d = 'snipers') THEN
    RETURN 0.88;
  END IF;
  RETURN 1.00;
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_unit_tier_stats(
  p_unit_type text,
  p_tier int
)
RETURNS TABLE (
  required_hq_level int,
  attack int,
  defense int,
  vitality int,
  speed int,
  evasion int,
  load_capacity int,
  power int,
  train_cash_cost int,
  train_seconds int,
  heal_cash_cost int,
  train_food_cost int,
  train_iron_cost int,
  train_oil_cost int,
  heal_food_cost int,
  heal_iron_cost int,
  heal_oil_cost int
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_tier int := GREATEST(1, LEAST(10, p_tier));
  v_mult numeric := POWER(1.38::numeric, v_tier - 1);
  v_cost_mult numeric;
BEGIN
  required_hq_level := 1 + (v_tier - 1) * 3;

  CASE public._normalize_unit_class(p_unit_type)
    WHEN 'infantry' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(14 * v_mult)::int;
      defense := ROUND(22 * v_mult)::int;
      vitality := ROUND(42 * v_mult)::int;
      speed := 18 + (v_tier - 1) * 4;
      evasion := 12 + (v_tier - 1) * 3;
      load_capacity := ROUND(32 * v_mult)::int;
      power := 14 * v_tier;
      train_cash_cost := ROUND(90 * v_cost_mult)::int;
      train_seconds := 10 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(80 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(55 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(16 * v_cost_mult)::int ELSE 0 END;
    WHEN 'snipers' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(23 * v_mult)::int;
      defense := ROUND(13 * v_mult)::int;
      vitality := ROUND(28 * v_mult)::int;
      speed := 26 + (v_tier - 1) * 5;
      evasion := 20 + (v_tier - 1) * 4;
      load_capacity := ROUND(22 * v_mult)::int;
      power := 15 * v_tier;
      train_cash_cost := ROUND(110 * v_cost_mult)::int;
      train_seconds := 12 + v_tier * 9;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(45 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(25 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(38 * v_cost_mult)::int ELSE 0 END;
    WHEN 'war_machines' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(19 * v_mult)::int;
      defense := ROUND(15 * v_mult)::int;
      vitality := ROUND(32 * v_mult)::int;
      speed := 32 + (v_tier - 1) * 6;
      evasion := 28 + (v_tier - 1) * 5;
      load_capacity := ROUND(26 * v_mult)::int;
      power := 14 * v_tier;
      train_cash_cost := ROUND(100 * v_cost_mult)::int;
      train_seconds := 11 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(70 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(30 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(18 * v_cost_mult)::int ELSE 0 END;
    WHEN 'cargo' THEN
      v_cost_mult := POWER(1.30::numeric, v_tier - 1);
      attack := ROUND(10 * v_mult)::int;
      defense := ROUND(14 * v_mult)::int;
      vitality := ROUND(36 * v_mult)::int;
      speed := 14 + (v_tier - 1) * 3;
      evasion := 8 + (v_tier - 1) * 2;
      load_capacity := ROUND(300 * v_mult)::int;
      power := 10 * v_tier;
      train_cash_cost := ROUND(80 * v_cost_mult)::int;
      train_seconds := 9 + v_tier * 6;
      heal_cash_cost := GREATEST(10, train_cash_cost / 3);
      train_food_cost := ROUND(50 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(50 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(32 * v_cost_mult)::int ELSE 0 END;
    ELSE
      RAISE EXCEPTION 'Invalid unit type: %', p_unit_type;
  END CASE;

  heal_food_cost := CASE WHEN train_food_cost > 0 THEN GREATEST(5, train_food_cost / 3) ELSE 0 END;
  heal_iron_cost := CASE WHEN train_iron_cost > 0 THEN GREATEST(5, train_iron_cost / 3) ELSE 0 END;
  heal_oil_cost := CASE WHEN train_oil_cost > 0 THEN GREATEST(5, train_oil_cost / 3) ELSE 0 END;

  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public.train_units(
  p_unit_type text,
  p_tier int,
  p_quantity int,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_existing_idem jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
  v_barracks_key text;
  v_barracks_lvl int := 0;
  v_effective_hq int := 1;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') THEN RAISE EXCEPTION 'Invalid unit type'; END IF;
  IF p_tier < 1 OR p_tier > 10 THEN RAISE EXCEPTION 'Unit tier must be between 1 and 10'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN RAISE EXCEPTION 'Quantity must be between 1 and 500'; END IF;

  SELECT m.response INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'infantry_barracks'
    WHEN 'snipers' THEN 'snipers_barracks'
    WHEN 'war_machines' THEN 'war_machines_barracks'
    ELSE 'cargo_barracks'
  END;

  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';

  SELECT COALESCE(MAX(b.level), 0) INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = v_barracks_key;

  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_effective_hq < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ Lv.% for T%', v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;
  v_train_speed_bps := v_train_speed_bps + (GREATEST(0, v_barracks_lvl) * 200);

  v_total_cash := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_food := v_stats.train_food_cost::bigint * p_quantity;
  v_total_iron := v_stats.train_iron_cost::bigint * p_quantity;
  v_total_oil := v_stats.train_oil_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for unit training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for unit training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for unit training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for unit training'; END IF;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units
    SET ready_count = ready_count + training_count, training_count = 0, training_ends_at = NULL
    WHERE id = v_unit.id;
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash - v_total_cash,
    food = food - v_total_food,
    iron = iron - v_total_iron,
    oil = oil - v_total_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_units
  SET training_count = p_quantity,
      training_ends_at = v_now + make_interval(secs => v_total_seconds),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'barracks_level', v_barracks_lvl,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.start_heal_wounded_units(
  p_unit_type text,
  p_tier int,
  p_quantity int,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
  v_stats record;
  v_sci jsonb;
  v_heal_speed_bps int := 0;
  v_heal_cost_red_bps int := 0;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_heal_secs int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 THEN RAISE EXCEPTION 'Heal quantity must be positive'; END IF;

  SELECT m.response INTO v_existing FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT * INTO v_unit FROM public.player_units u WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier FOR UPDATE;
  IF NOT FOUND OR v_unit.wounded_count < p_quantity THEN RAISE EXCEPTION 'Not enough wounded units'; END IF;
  IF v_unit.healing_count > 0 AND v_unit.healing_ends_at IS NOT NULL AND v_unit.healing_ends_at > v_now THEN
    RAISE EXCEPTION 'Healing already in progress for this unit tier';
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_heal_speed_bps := COALESCE(NULLIF(v_sci->>'sup_heal_speed_bps', '')::int, 0);
    v_heal_cost_red_bps := LEAST(5000, COALESCE(NULLIF(v_sci->>'sup_heal_cost_reduction_bps', '')::int, 0));
  END IF;

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);
  v_total_cash := GREATEST(1, ROUND((v_stats.heal_cash_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint);
  v_total_food := CASE WHEN v_stats.heal_food_cost <= 0 THEN 0 ELSE GREATEST(1, ROUND((v_stats.heal_food_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint) END;
  v_total_iron := CASE WHEN v_stats.heal_iron_cost <= 0 THEN 0 ELSE GREATEST(1, ROUND((v_stats.heal_iron_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint) END;
  v_total_oil := CASE WHEN v_stats.heal_oil_cost <= 0 THEN 0 ELSE GREATEST(1, ROUND((v_stats.heal_oil_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint) END;

  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_total_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for hospital treatment';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0) < v_total_food THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for hospital treatment';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0) < v_total_iron THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for hospital treatment';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0) < v_total_oil THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for hospital treatment';
  END IF;

  v_heal_secs := GREATEST(
    5,
    ROUND(((v_stats.train_seconds * p_quantity)::numeric / (2 + v_defense.emergency_center_level)::numeric) / (1.0::numeric + (v_heal_speed_bps::numeric / 10000.0::numeric)))::int
  );

  UPDATE public.player_profiles
  SET
    cash = cash - v_total_cash,
    food = food - v_total_food,
    iron = iron - v_total_iron,
    oil = oil - v_total_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_units
  SET wounded_count = wounded_count - p_quantity,
      healing_count = p_quantity,
      healing_ends_at = v_now + make_interval(secs => v_heal_secs),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'start_heal_wounded_units', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_unit_training(
  p_unit_type text,
  p_tier int,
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
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.training_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_TRAINING:No active unit training in this tier';
  END IF;

  IF v_unit.training_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.training_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.training_count;

  UPDATE public.player_units
  SET ready_count = ready_count + training_count,
      training_count = 0,
      training_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_training', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_unit_healing(
  p_unit_type text,
  p_tier int,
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
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.healing_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_HEALING:No active unit healing in this tier';
  END IF;

  IF v_unit.healing_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.healing_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant healing finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.healing_count;

  UPDATE public.player_units
  SET ready_count = ready_count + healing_count,
      healing_count = 0,
      healing_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_healing', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_hideout_shelter(
  p_unit_type text,
  p_tier int,
  p_sheltered_count int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_defense public.player_city_defenses%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
  v_hideout_cap int;
  v_other_sheltered int;
  v_total_pool int;
  v_delta int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_sheltered_count IS NULL OR p_sheltered_count < 0 THEN
    RAISE EXCEPTION 'Sheltered count must be non-negative';
  END IF;

  v_defense := public.ensure_defense_row(v_user_id);
  v_hideout_cap := 40 + v_defense.hideout_level * 35;

  SELECT *
  INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unit stack not found';
  END IF;

  v_total_pool := v_unit.ready_count + v_unit.sheltered_count;
  IF p_sheltered_count > v_total_pool THEN
    RAISE EXCEPTION 'Cannot shelter more units than ready + sheltered';
  END IF;

  SELECT COALESCE(SUM(u.sheltered_count), 0)::int
  INTO v_other_sheltered
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.id <> v_unit.id;

  IF (v_other_sheltered + p_sheltered_count) > v_hideout_cap THEN
    RAISE EXCEPTION 'HIDEOUT_CAPACITY_EXCEEDED:Hideout capacity is %', v_hideout_cap;
  END IF;

  v_delta := p_sheltered_count - v_unit.sheltered_count;
  UPDATE public.player_units
  SET
    sheltered_count = p_sheltered_count,
    ready_count = ready_count - v_delta,
    updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  RETURN jsonb_build_object('success', true, 'unit', to_jsonb(v_unit));
END;
$$;

CREATE OR REPLACE FUNCTION public.reserve_units_for_march(
  p_user_id uuid,
  p_units jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_entry jsonb;
  v_unit_type text;
  v_tier int;
  v_count int;
  v_row public.player_units%ROWTYPE;
  v_normalized jsonb := '[]'::jsonb;
  v_total_count int := 0;
BEGIN
  IF p_units IS NULL OR jsonb_typeof(p_units) <> 'array' THEN
    RAISE EXCEPTION 'Units payload must be an array';
  END IF;

  FOR v_entry IN SELECT * FROM jsonb_array_elements(p_units)
  LOOP
    v_unit_type := public._normalize_unit_class(v_entry->>'unit_type');
    v_tier := COALESCE(NULLIF(v_entry->>'tier', '')::int, 1);
    v_count := COALESCE(NULLIF(v_entry->>'count', '')::int, 0);

    IF v_unit_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') OR v_tier < 1 OR v_tier > 10 THEN
      RAISE EXCEPTION 'Invalid unit entry in march';
    END IF;

    IF v_count <= 0 THEN
      CONTINUE;
    END IF;

    SELECT *
    INTO v_row
    FROM public.player_units u
    WHERE u.user_id = p_user_id
      AND u.unit_type = v_unit_type
      AND u.tier = v_tier
    FOR UPDATE;

    IF NOT FOUND OR v_row.ready_count < v_count THEN
      RAISE EXCEPTION 'INSUFFICIENT_UNITS:Not enough ready % T% units', v_unit_type, v_tier;
    END IF;

    UPDATE public.player_units
    SET ready_count = ready_count - v_count,
        marching_count = marching_count + v_count,
        updated_at = timezone('utc', now())
    WHERE id = v_row.id;

    v_total_count := v_total_count + v_count;
    v_normalized := v_normalized || jsonb_build_array(
      jsonb_build_object(
        'unit_type', v_unit_type,
        'tier', v_tier,
        'count', v_count
      )
    );
  END LOOP;

  IF v_total_count <= 0 THEN
    RAISE EXCEPTION 'At least one unit is required for dispatch';
  END IF;

  RETURN v_normalized;
END;
$$;

CREATE OR REPLACE FUNCTION public.build_defense_traps(
  p_trap_type text,
  p_quantity int,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := public._normalize_trap_type(p_trap_type);
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_sci jsonb := '{}'::jsonb;
  v_trap_cap_bps int := 0;
  v_trap_cap int;
  v_current_total int;
  v_cash_cost bigint;
  v_food_cost bigint;
  v_iron_cost bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('anti_armor_trap', 'anti_sniper_trap', 'anti_infantry_trap') THEN RAISE EXCEPTION 'Invalid trap type'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN RAISE EXCEPTION 'Trap quantity must be between 1 and 500'; END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  v_defense := public.ensure_defense_row(v_user_id);
  SELECT * INTO v_defense FROM public.player_city_defenses WHERE user_id = v_user_id FOR UPDATE;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
  END IF;
  v_trap_cap_bps := COALESCE(NULLIF(v_sci->>'def_trap_capacity_bps', '')::int, 0);
  v_trap_cap := ROUND((50 + v_defense.wall_level * 40)::numeric * (1.0 + v_trap_cap_bps::numeric / 10000.0))::int;
  v_current_total := v_defense.anti_armor_traps + v_defense.anti_sniper_traps + v_defense.anti_infantry_traps;
  IF (v_current_total + p_quantity) > v_trap_cap THEN
    RAISE EXCEPTION 'TRAP_CAPACITY_EXCEEDED:Wall trap capacity is %', v_trap_cap;
  END IF;

  v_cash_cost := 75::bigint * p_quantity;
  v_food_cost := 25::bigint * p_quantity;
  v_iron_cost := 25::bigint * p_quantity;

  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for traps';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0) < v_food_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for traps';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0) < v_iron_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for traps';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cash_cost,
      food = food - v_food_cost,
      iron = iron - v_iron_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_city_defenses
  SET anti_armor_traps = anti_armor_traps + CASE WHEN v_clean_type = 'anti_armor_trap' THEN p_quantity ELSE 0 END,
      anti_sniper_traps = anti_sniper_traps + CASE WHEN v_clean_type = 'anti_sniper_trap' THEN p_quantity ELSE 0 END,
      anti_infantry_traps = anti_infantry_traps + CASE WHEN v_clean_type = 'anti_infantry_trap' THEN p_quantity ELSE 0 END,
      updated_at = v_now
  WHERE user_id = v_user_id
  RETURNING * INTO v_defense;

  v_result := jsonb_build_object(
    'success', true,
    'defense', to_jsonb(v_defense),
    'cash_spent', v_cash_cost,
    'food_spent', v_food_cost,
    'iron_spent', v_iron_cost
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'build_defense_traps', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_player_research_bonuses(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_doctrine int := 0;
  v_legion_cap int := 0;
  v_extra_marches int := 0;
  v_infantry_atk int := 0;
  v_infantry_def int := 0;
  v_infantry_hp int := 0;
  v_infantry_spd int := 0;
  v_infantry_trn int := 0;
  v_snipers_atk int := 0;
  v_snipers_def int := 0;
  v_snipers_hp int := 0;
  v_snipers_spd int := 0;
  v_snipers_trn int := 0;
  v_war_machines_atk int := 0;
  v_war_machines_def int := 0;
  v_war_machines_hp int := 0;
  v_war_machines_eva int := 0;
  v_war_machines_trn int := 0;
  v_cargo_atk int := 0;
  v_cargo_def int := 0;
  v_cargo_hp int := 0;
  v_cargo_eva int := 0;
  v_cargo_trn int := 0;
  v_mil_all_atk int := 0;
  v_mil_all_def int := 0;

  v_def_wall int := 0;
  v_def_anti_armor int := 0;
  v_def_anti_sniper int := 0;
  v_def_anti_infantry int := 0;
  v_def_garrison_def int := 0;
  v_def_trap_cap int := 0;
  v_def_garrison_vit int := 0;
  v_def_garrison_eva int := 0;
  v_def_counter_siege int := 0;
  v_def_fortress int := 0;

  v_debuff_all_atk int := 0;
  v_debuff_all_def int := 0;
  v_debuff_infantry_def int := 0;
  v_debuff_snipers_def int := 0;
  v_debuff_war_machines_def int := 0;
  v_debuff_cargo_def int := 0;
  v_debuff_infantry_atk int := 0;
  v_debuff_snipers_atk int := 0;
  v_debuff_all_hp int := 0;
  v_debuff_eva int := 0;
  v_debuff_spd int := 0;

  v_sup_heal_spd int := 0;
  v_sup_heal_cost int := 0;
  v_sup_hosp_cap int := 0;
  v_sup_march_spd int := 0;
  v_sup_return_spd int := 0;
  v_sup_hideout_cap int := 0;
  v_sup_vault_prot int := 0;
  v_sup_rally int := 0;
  v_sup_gather_spd int := 0;

  v_eco_city_rev int := 0;
  v_eco_supply_eff int := 0;
  v_eco_cargo_load int := 0;
  v_eco_agro int := 0;
  v_eco_ind int := 0;
  v_eco_air int := 0;
  v_eco_space int := 0;
  v_eco_treasury int := 0;
  v_dev_build_spd int := 0;
  v_dev_build_cost int := 0;
  v_dev_res_spd int := 0;

  v_power int := 0;
  v_row record;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.player_science_research') IS NULL THEN
    RETURN jsonb_build_object('total_science_power', 0, 'mil_extra_marches', 0);
  END IF;

  FOR v_row IN
    SELECT r.tech_key, r.level, c.bonus_bps_per_level, c.power_per_level
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id AND r.level > 0
  LOOP
    v_power := v_power + (v_row.level * v_row.power_per_level);
    CASE public._normalize_science_tech_key(v_row.tech_key)
      WHEN 'mil_combat_doctrine' THEN v_doctrine := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_leadership_1' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_2' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_3' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_march_capacity' THEN
        v_legion_cap := v_row.level * v_row.bonus_bps_per_level;
        v_mil_all_atk := v_mil_all_atk + (v_row.level * 200);
        v_mil_all_def := v_mil_all_def + (v_row.level * 200);
      WHEN 'mil_infantry_attack' THEN v_infantry_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_defense' THEN v_infantry_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_hp' THEN v_infantry_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_speed' THEN v_infantry_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_train_speed' THEN v_infantry_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_attack' THEN v_snipers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_defense' THEN v_snipers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_hp' THEN v_snipers_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_speed' THEN v_snipers_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_train_speed' THEN v_snipers_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_attack' THEN v_war_machines_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_defense' THEN v_war_machines_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_hp' THEN v_war_machines_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_evasion' THEN v_war_machines_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_train_speed' THEN v_war_machines_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_attack' THEN v_cargo_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_defense' THEN v_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_hp' THEN v_cargo_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_evasion' THEN v_cargo_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_train_speed' THEN v_cargo_trn := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'dev_wall_durability' THEN v_def_wall := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_armor_traps' THEN v_def_anti_armor := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_sniper_traps' THEN v_def_anti_sniper := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_infantry_traps' THEN v_def_anti_infantry := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_command' THEN
        v_def_garrison_def := v_def_garrison_def + (v_row.level * 800);
        v_mil_all_def := v_mil_all_def + (v_row.level * 300);
      WHEN 'def_trap_capacity' THEN v_def_trap_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_vitality' THEN v_def_garrison_vit := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_evasion' THEN v_def_garrison_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_counter_siege' THEN v_def_counter_siege := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_city_fortress' THEN v_def_fortress := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'aow_war_doctrine' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_infantry_def' THEN v_debuff_infantry_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_snipers_def' THEN v_debuff_snipers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_war_machines_def' THEN v_debuff_war_machines_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_cargo_def' THEN v_debuff_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_tactical_disruption' THEN v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_infantry_atk' THEN v_debuff_infantry_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_snipers_atk' THEN v_debuff_snipers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_hp' THEN v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_enemy_evasion' THEN v_debuff_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_speed' THEN v_debuff_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_grand_sabotage' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);

      WHEN 'sup_gather_speed' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_heal_speed' THEN v_sup_heal_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_cost' THEN v_sup_heal_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hospital_capacity' THEN v_sup_hosp_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_field_logistics' THEN
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
        v_sup_march_spd := v_sup_march_spd + (v_row.level * 500);
      WHEN 'sup_march_speed' THEN v_sup_march_spd := v_sup_march_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_return_speed' THEN v_sup_return_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_gather_speed_2' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_hideout_capacity' THEN v_sup_hideout_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_vault_protection' THEN v_sup_vault_prot := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_rally_logistics' THEN v_sup_rally := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'eco_city_revenue' THEN v_eco_city_rev := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_supply_efficiency' THEN
        v_eco_supply_eff := v_row.level * v_row.bonus_bps_per_level;
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * 500);
      WHEN 'eco_cargo_load' THEN v_eco_cargo_load := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_agro_yield' THEN v_eco_agro := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_industrial_output' THEN v_eco_ind := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_aviation_profit' THEN v_eco_air := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_space_mining' THEN v_eco_space := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_empire_treasury' THEN v_eco_treasury := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_speed' THEN v_dev_build_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_cost' THEN v_dev_build_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_research_speed' THEN v_dev_res_spd := v_row.level * v_row.bonus_bps_per_level;
      ELSE NULL;
    END CASE;
  END LOOP;

  v_mil_all_atk := v_mil_all_atk + v_doctrine;
  v_mil_all_def := v_mil_all_def + v_doctrine;

  RETURN jsonb_build_object(
    'mil_all_attack_bps', v_mil_all_atk,
    'mil_all_defense_bps', v_mil_all_def,
    'mil_march_capacity_bps', v_legion_cap,
    'mil_extra_marches', v_extra_marches,
    'infantry_attack_bps', v_infantry_atk,
    'infantry_defense_bps', v_infantry_def,
    'infantry_hp_bps', v_infantry_hp,
    'infantry_speed_bps', v_infantry_spd,
    'infantry_train_speed_bps', v_infantry_trn,
    'snipers_attack_bps', v_snipers_atk,
    'snipers_defense_bps', v_snipers_def,
    'snipers_hp_bps', v_snipers_hp,
    'snipers_speed_bps', v_snipers_spd,
    'snipers_train_speed_bps', v_snipers_trn,
    'war_machines_attack_bps', v_war_machines_atk,
    'war_machines_defense_bps', v_war_machines_def,
    'war_machines_hp_bps', v_war_machines_hp,
    'war_machines_evasion_bps', v_war_machines_eva,
    'war_machines_train_speed_bps', v_war_machines_trn,
    'cargo_attack_bps', v_cargo_atk,
    'cargo_defense_bps', v_cargo_def,
    'cargo_hp_bps', v_cargo_hp,
    'cargo_evasion_bps', v_cargo_eva,
    'cargo_train_speed_bps', v_cargo_trn,
    'def_wall_hp_bps', v_def_wall,
    'dev_wall_hp_bps', v_def_wall,
    'dev_anti_armor_traps_bps', v_def_anti_armor + v_def_counter_siege,
    'dev_anti_sniper_traps_bps', v_def_anti_sniper + v_def_counter_siege,
    'dev_anti_infantry_traps_bps', v_def_anti_infantry + v_def_counter_siege,
    'def_garrison_defense_bps', v_def_garrison_def,
    'def_trap_capacity_bps', v_def_trap_cap,
    'def_garrison_vitality_bps', v_def_garrison_vit,
    'def_garrison_evasion_bps', v_def_garrison_eva,
    'def_counter_siege_bps', v_def_counter_siege,
    'dev_city_fortress_bps', v_def_fortress
  ) || jsonb_build_object(
    'debuff_enemy_all_attack_bps', LEAST(5500, v_debuff_all_atk),
    'debuff_enemy_all_defense_bps', LEAST(5500, v_debuff_all_def),
    'debuff_enemy_infantry_defense_bps', LEAST(5500, v_debuff_infantry_def),
    'debuff_enemy_snipers_defense_bps', LEAST(5500, v_debuff_snipers_def),
    'debuff_enemy_war_machines_defense_bps', LEAST(5500, v_debuff_war_machines_def),
    'debuff_enemy_cargo_defense_bps', LEAST(5500, v_debuff_cargo_def),
    'debuff_enemy_infantry_attack_bps', LEAST(5500, v_debuff_infantry_atk),
    'debuff_enemy_snipers_attack_bps', LEAST(5500, v_debuff_snipers_atk),
    'debuff_enemy_all_hp_bps', LEAST(5500, v_debuff_all_hp),
    'debuff_enemy_evasion_bps', LEAST(5500, v_debuff_eva),
    'debuff_enemy_speed_bps', LEAST(5500, v_debuff_spd),
    'sup_gather_speed_bps', v_sup_gather_spd,
    'sup_heal_speed_bps', v_sup_heal_spd,
    'sup_heal_cost_reduction_bps', LEAST(5000, v_sup_heal_cost),
    'sup_hospital_cap_bps', v_sup_hosp_cap,
    'sup_march_speed_bps', v_sup_march_spd,
    'sup_return_speed_bps', v_sup_return_spd,
    'sup_hideout_cap_bps', v_sup_hideout_cap,
    'sup_vault_prot_bps', v_sup_vault_prot,
    'sup_rally_logistics_bps', v_sup_rally,
    'eco_city_revenue_bps', v_eco_city_rev,
    'eco_supply_efficiency_bps', LEAST(4000, v_eco_supply_eff),
    'eco_cargo_load_bps', v_eco_cargo_load,
    'eco_agro_yield_bps', v_eco_agro,
    'eco_industrial_output_bps', v_eco_ind,
    'eco_aviation_profit_bps', v_eco_air,
    'eco_space_mining_bps', v_eco_space,
    'eco_empire_treasury_bps', v_eco_treasury,
    'dev_construction_speed_bps', v_dev_build_spd,
    'dev_construction_cost_bps', LEAST(4000, v_dev_build_cost),
    'dev_research_speed_bps', v_dev_res_spd,
    'total_science_power', v_power
  );
END;
$$;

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
  v_clean text := public._normalize_science_tech_key(p_tech_key);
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

CREATE OR REPLACE FUNCTION public.speedup_science_research(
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
  v_clean text := public._normalize_science_tech_key(p_tech_key);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_cfg public.science_tech_configs%ROWTYPE;
  v_prog public.player_science_research%ROWTYPE;
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_profile_json jsonb;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean;
  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF NOT FOUND OR v_prog.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_prog.upgrading_ends_at - v_now)))::int);
  v_cost_bullion := CASE WHEN v_rem_secs <= 0 THEN 0 ELSE public.compute_bullion_speedup_cost(v_rem_secs) END;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for research speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost_bullion
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_science_research
  SET level = LEAST(COALESCE(v_cfg.max_level, 10), level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('bullion_spent', v_cost_bullion, 'tech_key', v_clean);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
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
    'infantry_attack_bps', 0,
    'infantry_defense_bps', 0,
    'infantry_vitality_bps', 0,
    'infantry_speed_bps', 0,
    'infantry_evasion_bps', 0,
    'snipers_attack_bps', 0,
    'snipers_defense_bps', 0,
    'snipers_vitality_bps', 0,
    'snipers_speed_bps', 0,
    'snipers_evasion_bps', 0,
    'war_machines_attack_bps', 0,
    'war_machines_defense_bps', 0,
    'war_machines_vitality_bps', 0,
    'war_machines_speed_bps', 0,
    'war_machines_evasion_bps', 0,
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
            ARRAY(SELECT public._normalize_hero_key(e) FROM jsonb_array_elements_text(p_hero_keys) e)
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
  v_clean_key text := public._normalize_hero_key(p_hero_key);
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
  v_clean_hero text := public._normalize_hero_key(p_hero_key);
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
      v_key := public._normalize_hero_key(v_key);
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
      v_hkey := public._normalize_hero_key(v_hkey);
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
        AND h.hero_key = ANY (ARRAY(SELECT public._normalize_hero_key(e) FROM jsonb_array_elements_text(p_hero_keys) e))
      )
    )
  ORDER BY
    CASE WHEN c.unit_class = public._normalize_unit_class(p_unit_type) THEN 0 ELSE 1 END ASC,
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
  v_def_dominant_type text := 'infantry';
  v_att_dominant_type text := 'infantry';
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
  v_cls_names text[] := ARRAY['infantry', 'snipers', 'war_machines', 'cargo'];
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
    v_att_max_cnt := -1; v_att_dominant_type := 'infantry';
    v_def_max_cnt := -1; v_def_dominant_type := 'infantry';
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
          'traps_total', COALESCE(v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps, 0)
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
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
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
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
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
      ), 'infantry') INTO v_def_dominant_type;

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

      v_traps_triggered := v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps;
      v_trap_power :=
        ((v_def_defense.anti_armor_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_anti_armor_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.anti_sniper_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_anti_sniper_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.anti_infantry_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_anti_infantry_traps_bps', '')::int, 0)::numeric / 10000.0))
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
        (v_def_defense.anti_armor_traps - FLOOR(v_def_defense.anti_armor_traps * 0.8)::int)
        + (v_def_defense.anti_sniper_traps - FLOOR(v_def_defense.anti_sniper_traps * 0.8)::int)
        + (v_def_defense.anti_infantry_traps - FLOOR(v_def_defense.anti_infantry_traps * 0.8)::int);

      UPDATE public.player_city_defenses
      SET anti_armor_traps = FLOOR(anti_armor_traps * 0.8)::int,
          anti_sniper_traps = FLOOR(anti_sniper_traps * 0.8)::int,
          anti_infantry_traps = FLOOR(anti_infantry_traps * 0.8)::int,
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
        v_cls_idx := CASE v_def_stack.unit_type WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;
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
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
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
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_cls_idx := CASE v_ut WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;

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
              PERFORM public.award_hero_xp_locked(v_march.owner_user_id, public._normalize_hero_key(v_hkey), v_hero_xp_gain);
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
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_cls_idx := CASE v_ut WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;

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
      'infantry_attack_bps', COALESCE(NULLIF(v_att_sci->>'infantry_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_attack_bps', '')::int, 0),
      'infantry_defense_bps', COALESCE(NULLIF(v_att_sci->>'infantry_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_infantry_defense_bps', '')::int, 0),
      'infantry_vitality_bps', COALESCE(NULLIF(v_att_sci->>'infantry_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_vitality_bps', '')::int, 0),
      'snipers_attack_bps', COALESCE(NULLIF(v_att_sci->>'snipers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_attack_bps', '')::int, 0),
      'snipers_defense_bps', COALESCE(NULLIF(v_att_sci->>'snipers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_snipers_defense_bps', '')::int, 0),
      'snipers_vitality_bps', COALESCE(NULLIF(v_att_sci->>'snipers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_vitality_bps', '')::int, 0),
      'war_machines_attack_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_attack_bps', '')::int, 0),
      'war_machines_defense_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_war_machines_defense_bps', '')::int, 0),
      'war_machines_vitality_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_vitality_bps', '')::int, 0),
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
      'infantry_attack_bps', COALESCE(NULLIF(v_def_sci->>'infantry_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_infantry_attack_bps', '')::int, 0),
      'infantry_defense_bps', COALESCE(NULLIF(v_def_sci->>'infantry_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_infantry_defense_bps', '')::int, 0),
      'infantry_vitality_bps', COALESCE(NULLIF(v_def_sci->>'infantry_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_vitality_bps', '')::int, 0),
      'snipers_attack_bps', COALESCE(NULLIF(v_def_sci->>'snipers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_snipers_attack_bps', '')::int, 0),
      'snipers_defense_bps', COALESCE(NULLIF(v_def_sci->>'snipers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_snipers_defense_bps', '')::int, 0),
      'snipers_vitality_bps', COALESCE(NULLIF(v_def_sci->>'snipers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_vitality_bps', '')::int, 0),
      'war_machines_attack_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_attack_bps', '')::int, 0),
      'war_machines_defense_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_war_machines_defense_bps', '')::int, 0),
      'war_machines_vitality_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_vitality_bps', '')::int, 0),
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
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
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

-- 9. Explicit Security Grants for Step 6.6 Functions
REVOKE ALL ON FUNCTION public._normalize_unit_class(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_unit_class(text) TO authenticated;

REVOKE ALL ON FUNCTION public._normalize_barracks_key(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_barracks_key(text) TO authenticated;

REVOKE ALL ON FUNCTION public._normalize_trap_type(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_trap_type(text) TO authenticated;

REVOKE ALL ON FUNCTION public._normalize_hero_key(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_hero_key(text) TO authenticated;

REVOKE ALL ON FUNCTION public._normalize_science_tech_key(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_science_tech_key(text) TO authenticated;

REVOKE ALL ON FUNCTION public._remap_unit_jsonb_array(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._remap_unit_jsonb_array(jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public._remap_buff_jsonb_keys(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._remap_buff_jsonb_keys(jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public.get_building_unlock_hq_level(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_building_unlock_hq_level(text) TO authenticated;

REVOKE ALL ON FUNCTION public.resolve_player_building_category(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_player_building_category(text) TO authenticated;

REVOKE ALL ON FUNCTION public.initialize_player_buildings(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.initialize_player_buildings(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.construct_player_building(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.construct_player_building(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_counter_multiplier(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_counter_multiplier(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_unit_tier_stats(text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_unit_tier_stats(text, int) TO authenticated;

REVOKE ALL ON FUNCTION public.train_units(text, int, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.train_units(text, int, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.start_heal_wounded_units(text, int, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_heal_wounded_units(text, int, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_unit_training(text, int, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_unit_training(text, int, text) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_unit_healing(text, int, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_unit_healing(text, int, text) TO authenticated;

REVOKE ALL ON FUNCTION public.update_hideout_shelter(text, int, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_hideout_shelter(text, int, int) TO authenticated;

REVOKE ALL ON FUNCTION public.reserve_units_for_march(uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reserve_units_for_march(uuid, jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public.build_defense_traps(text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.build_defense_traps(text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_research_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_research_bonuses(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.start_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.ensure_player_heroes_locked(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ensure_player_heroes_locked(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_heroes_combat_bonuses(uuid, jsonb, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_heroes_combat_bonuses(uuid, jsonb, boolean) TO authenticated;

REVOKE ALL ON FUNCTION public.recruit_or_star_up_hero(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recruit_or_star_up_hero(text, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.grant_hero_xp(text, text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.grant_hero_xp(text, text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.assign_garrison_heroes(text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_garrison_heroes(text[]) TO authenticated;

REVOKE ALL ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public._resolve_hero_for_unit_class(uuid, text, jsonb, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._resolve_hero_for_unit_class(uuid, text, jsonb, boolean) TO authenticated;

REVOKE ALL ON FUNCTION public.resolve_due_marches() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;

-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.7
-- Tester Feedback Enhancements:
--   1. Privacy-safe Server Rankings RPC (Total Power & Science Power)
--      -> Excludes all HQ coordinates & sensitive fields (zero map location leak)
--   2. Bulk Battle Reports Soft-Delete RPC (filter-aware + Favorites safety)
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_player_profiles_power_score
  ON public.player_profiles (power_score DESC);

-- 1. Privacy-Safe Server Rankings (Total Power + Science Power)
CREATE OR REPLACE FUNCTION public.get_server_rankings(
  p_category text DEFAULT 'power',
  p_limit int DEFAULT 100
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_cat text := CASE
    WHEN lower(trim(COALESCE(p_category, 'power'))) = 'science' THEN 'science'
    ELSE 'power'
  END;
  v_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 100)));
  v_total_players int := 0;
  v_entries jsonb := '[]'::jsonb;
  v_my_entry jsonb := NULL;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  WITH science_totals AS (
    SELECT
      psr.user_id,
      COALESCE(SUM(psr.level::bigint * stc.power_per_level::bigint), 0)::bigint AS science_power
    FROM public.player_science_research psr
    JOIN public.science_tech_configs stc ON stc.tech_key = psr.tech_key
    GROUP BY psr.user_id
  ),
  hq_levels AS (
    SELECT
      pb.user_id,
      COALESCE(MAX(pb.level), 1)::int AS hq_lvl
    FROM public.player_buildings pb
    WHERE pb.building_key = 'parent_hq'
    GROUP BY pb.user_id
  ),
  base_players AS (
    SELECT DISTINCT ON (COALESCE(p.user_id, p.id))
      COALESCE(p.user_id, p.id) AS player_id,
      COALESCE(
        NULLIF(trim(to_jsonb(p)->>'company_name'), ''),
        NULLIF(trim(to_jsonb(p)->>'display_name'), ''),
        'قائد'
      ) AS display_name,
      COALESCE(
        NULLIF(trim(to_jsonb(p)->>'account_code'), ''),
        'KOM-' || upper(substr(COALESCE(p.user_id, p.id)::text, 1, 8))
      ) AS account_code,
      COALESCE(NULLIF(trim(to_jsonb(p)->>'avatar_id'), ''), 'exec_gold') AS avatar_id,
      COALESCE(NULLIF(trim(to_jsonb(p)->>'title_key'), ''), 'founder') AS title_key,
      COALESCE(NULLIF(trim(to_jsonb(p)->>'frame_key'), ''), 'bronze_edge') AS frame_key,
      al.tag AS alliance_tag,
      al.name AS alliance_name,
      GREATEST(
        1,
        COALESCE(NULLIF(to_jsonb(p)->>'hq_level', '')::int, 1),
        COALESCE(hq.hq_lvl, 1)
      )::int AS hq_level,
      GREATEST(1, COALESCE(NULLIF(to_jsonb(p)->>'commander_level', '')::int, 1))::int AS commander_level,
      GREATEST(1, COALESCE(NULLIF(to_jsonb(p)->>'vip_level', '')::int, 1))::int AS vip_level,
      GREATEST(0::bigint, COALESCE(NULLIF(to_jsonb(p)->>'power_score', '')::bigint, 0::bigint)) AS total_power,
      GREATEST(0::bigint, COALESCE(st.science_power, 0::bigint)) AS science_power
    FROM public.player_profiles p
    LEFT JOIN science_totals st ON st.user_id = COALESCE(p.user_id, p.id)
    LEFT JOIN hq_levels hq ON hq.user_id = COALESCE(p.user_id, p.id)
    LEFT JOIN public.alliance_members am ON am.user_id = COALESCE(p.user_id, p.id)
    LEFT JOIN public.alliances al
      ON al.id = COALESCE(am.alliance_id, NULLIF(to_jsonb(p)->>'alliance_id', '')::uuid)
    WHERE COALESCE(p.user_id, p.id) IS NOT NULL
    ORDER BY
      COALESCE(p.user_id, p.id),
      NULLIF(to_jsonb(p)->>'updated_at', '') DESC NULLS LAST,
      NULLIF(to_jsonb(p)->>'created_at', '') DESC NULLS LAST
  ),
  ranked AS (
    SELECT
      bp.*,
      CASE WHEN v_cat = 'science' THEN bp.science_power ELSE bp.total_power END AS score,
      (bp.player_id = v_user_id) AS is_self,
      ROW_NUMBER() OVER (
        ORDER BY
          (CASE WHEN v_cat = 'science' THEN bp.science_power ELSE bp.total_power END) DESC,
          bp.total_power DESC,
          bp.science_power DESC,
          bp.hq_level DESC,
          bp.player_id ASC
      )::int AS rank
    FROM base_players bp
  )
  SELECT
    COALESCE((SELECT COUNT(*)::int FROM ranked), 0),
    COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'rank', r.rank,
            'player_id', r.player_id,
            'display_name', r.display_name,
            'account_code', r.account_code,
            'avatar_id', r.avatar_id,
            'title_key', r.title_key,
            'frame_key', r.frame_key,
            'alliance_tag', r.alliance_tag,
            'alliance_name', r.alliance_name,
            'hq_level', r.hq_level,
            'commander_level', r.commander_level,
            'vip_level', r.vip_level,
            'total_power', r.total_power,
            'science_power', r.science_power,
            'score', r.score,
            'is_self', r.is_self
          )
          ORDER BY r.rank ASC
        )
        FROM ranked r
        WHERE r.rank <= v_limit
      ),
      '[]'::jsonb
    ),
    (
      SELECT jsonb_build_object(
        'rank', r.rank,
        'player_id', r.player_id,
        'display_name', r.display_name,
        'account_code', r.account_code,
        'avatar_id', r.avatar_id,
        'title_key', r.title_key,
        'frame_key', r.frame_key,
        'alliance_tag', r.alliance_tag,
        'alliance_name', r.alliance_name,
        'hq_level', r.hq_level,
        'commander_level', r.commander_level,
        'vip_level', r.vip_level,
        'total_power', r.total_power,
        'science_power', r.science_power,
        'score', r.score,
        'is_self', r.is_self
      )
      FROM ranked r
      WHERE r.is_self = true
      LIMIT 1
    )
  INTO v_total_players, v_entries, v_my_entry;

  RETURN jsonb_build_object(
    'category', v_cat,
    'total_players', v_total_players,
    'entries', v_entries,
    'my_entry', v_my_entry
  );
END;
$$;

-- 2. Bulk Battle Reports Soft-Delete (respects active filter + protects Favorites)
CREATE OR REPLACE FUNCTION public.delete_battle_reports_bulk(
  p_filter text DEFAULT 'all',
  p_include_favorites boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_filter text := lower(trim(COALESCE(p_filter, 'all')));
  v_include_favorites boolean := COALESCE(p_include_favorites, false);
  v_deleted_count int := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_filter NOT IN ('all', 'battles', 'recon', 'favorites') THEN
    RAISE EXCEPTION 'INVALID_FILTER:Report filter must be all, battles, recon, or favorites';
  END IF;

  UPDATE public.battle_reports
  SET deleted_at = v_now,
      is_read = true
  WHERE user_id = v_user_id
    AND deleted_at IS NULL
    AND (
      v_filter = 'all'
      OR (v_filter = 'battles' AND report_type IN ('attack', 'defense', 'rally'))
      OR (v_filter = 'recon' AND report_type IN ('spy', 'gather'))
      OR (v_filter = 'favorites' AND is_favorite = true)
    )
    AND (
      v_filter = 'favorites'
      OR v_include_favorites = true
      OR is_favorite = false
    );

  GET DIAGNOSTICS v_deleted_count = ROW_COUNT;

  RETURN jsonb_build_object(
    'success', true,
    'deleted_count', v_deleted_count,
    'filter', v_filter
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_server_rankings(text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_server_rankings(text, int) TO authenticated;

REVOKE ALL ON FUNCTION public.delete_battle_reports_bulk(text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_battle_reports_bulk(text, boolean) TO authenticated;

-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.8
-- Tester Feedback V2 Fixes:
--   Q2: Idempotent backfill of any leftover legacy barracks keys in player_buildings
--   Q3: p_max_bullion_cost server-side safety guard on all 9 speedup_* RPCs
--       (prevents silent paid speedup when a client thought the action was FREE
--        or when speedup cost increases between preview & RPC execution)
--   Q4: Automatic immutable Bullion ledger (public.bullion_transactions),
--       PgBouncer-safe transaction-local reason context (_set_bullion_tx_context),
--       AFTER INSERT OR UPDATE OF bullion trigger on player_profiles, and
--       public.get_my_bullion_transactions(p_limit) reader RPC.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Q2 Defense-in-Depth: Backfill any leftover legacy barracks keys safely
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_owner_col text;
  v_pair record;
BEGIN
  IF to_regclass('public.player_buildings') IS NOT NULL THEN
    IF EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
    ) THEN
      v_owner_col := 'user_id';
    ELSIF EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
    ) THEN
      v_owner_col := 'player_id';
    END IF;

    IF v_owner_col IS NOT NULL THEN
      FOR v_pair IN
        SELECT * FROM (VALUES
          ('guards_barracks', 'infantry_barracks'),
          ('hackers_barracks', 'snipers_barracks'),
          ('media_barracks', 'war_machines_barracks')
        ) AS m(old_key, new_key)
      LOOP
        EXECUTE format(
          'UPDATE public.player_buildings legacy
           SET building_key = $1
           WHERE legacy.building_key = $2
             AND NOT EXISTS (
               SELECT 1 FROM public.player_buildings canonical
               WHERE canonical.%1$I = legacy.%1$I
                 AND canonical.building_key = $1
             )',
          v_owner_col
        ) USING v_pair.new_key, v_pair.old_key;
      END LOOP;
    END IF;
  END IF;
END
$$;

-- ----------------------------------------------------------------------------
-- 2. Q4: Bullion Ledger Table, RLS, Session Context Helper, Trigger & Reader
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.bullion_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  delta bigint NOT NULL,
  balance_before bigint NOT NULL,
  balance_after bigint NOT NULL,
  reason_code text NOT NULL DEFAULT 'system_adjustment',
  reason_ar text NOT NULL DEFAULT 'تعديل رصيد السبائك',
  reason_en text NOT NULL DEFAULT 'Bullion balance update',
  ref_id text NULL,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE INDEX IF NOT EXISTS idx_bullion_transactions_user_created
  ON public.bullion_transactions (user_id, created_at DESC);

ALTER TABLE public.bullion_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "bullion_transactions_select_own" ON public.bullion_transactions;
CREATE POLICY "bullion_transactions_select_own"
  ON public.bullion_transactions
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

REVOKE ALL ON TABLE public.bullion_transactions FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.bullion_transactions TO authenticated;

CREATE OR REPLACE FUNCTION public._set_bullion_tx_context(
  p_code text,
  p_ar text,
  p_en text,
  p_ref text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM set_config('kom.bullion_tx_code', COALESCE(NULLIF(trim(p_code), ''), 'system_adjustment'), true);
  PERFORM set_config('kom.bullion_tx_ar', COALESCE(NULLIF(trim(p_ar), ''), 'تعديل رصيد السبائك'), true);
  PERFORM set_config('kom.bullion_tx_en', COALESCE(NULLIF(trim(p_en), ''), 'Bullion balance update'), true);
  PERFORM set_config('kom.bullion_tx_ref', COALESCE(trim(p_ref), ''), true);
END;
$$;

REVOKE ALL ON FUNCTION public._set_bullion_tx_context(text, text, text, text) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public._trg_log_player_bullion_delta()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_before bigint := CASE WHEN TG_OP = 'INSERT' THEN 0 ELSE COALESCE(OLD.bullion, 0) END;
  v_after bigint := COALESCE(NEW.bullion, 0);
  v_delta bigint := v_after - v_before;
  v_uid uuid;
  v_code text;
  v_ar text;
  v_en text;
  v_ref text;
BEGIN
  IF v_delta = 0 THEN
    RETURN NEW;
  END IF;

  v_uid := COALESCE(
    auth.uid(),
    NULLIF(to_jsonb(NEW)->>'user_id', '')::uuid,
    NEW.id
  );
  IF v_uid IS NULL THEN
    RETURN NEW;
  END IF;

  v_code := NULLIF(trim(current_setting('kom.bullion_tx_code', true)), '');
  v_ar := NULLIF(trim(current_setting('kom.bullion_tx_ar', true)), '');
  v_en := NULLIF(trim(current_setting('kom.bullion_tx_en', true)), '');
  v_ref := NULLIF(trim(current_setting('kom.bullion_tx_ref', true)), '');

  IF v_code IS NULL THEN
    IF TG_OP = 'INSERT' THEN
      v_code := 'starter_grant';
      v_ar := COALESCE(v_ar, 'رصيد ترحيبي للحساب الجديد');
      v_en := COALESCE(v_en, 'Starter Bullion grant');
    ELSIF v_delta > 0 THEN
      v_code := 'bullion_credit';
      v_ar := COALESCE(v_ar, 'إضافة سبائك ذهبية');
      v_en := COALESCE(v_en, 'Bullion credited');
    ELSE
      v_code := 'system_deduction';
      v_ar := COALESCE(v_ar, 'خصم سبائك ذهبية');
      v_en := COALESCE(v_en, 'Bullion spent');
    END IF;
  END IF;

  INSERT INTO public.bullion_transactions (
    user_id,
    delta,
    balance_before,
    balance_after,
    reason_code,
    reason_ar,
    reason_en,
    ref_id
  )
  VALUES (
    v_uid,
    v_delta,
    v_before,
    v_after,
    v_code,
    COALESCE(v_ar, v_code),
    COALESCE(v_en, v_code),
    v_ref
  );

  -- Clear transaction-local context after logging so chained updates don't reuse stale labels.
  PERFORM set_config('kom.bullion_tx_code', '', true);
  PERFORM set_config('kom.bullion_tx_ar', '', true);
  PERFORM set_config('kom.bullion_tx_en', '', true);
  PERFORM set_config('kom.bullion_tx_ref', '', true);

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public._trg_log_player_bullion_delta() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_log_player_bullion_delta ON public.player_profiles;
CREATE TRIGGER trg_log_player_bullion_delta
  AFTER INSERT OR UPDATE OF bullion ON public.player_profiles
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_log_player_bullion_delta();

CREATE OR REPLACE FUNCTION public.get_my_bullion_transactions(
  p_limit int DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_profile_id uuid;
  v_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 50)));
  v_now timestamptz := timezone('utc', now());
  v_rows jsonb := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT p.id
  INTO v_profile_id
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT
      t.id,
      t.delta,
      t.balance_before,
      t.balance_after,
      t.reason_code,
      t.reason_ar,
      t.reason_en,
      t.ref_id,
      t.created_at
    FROM public.bullion_transactions t
    WHERE t.user_id = v_user_id
       OR (v_profile_id IS NOT NULL AND t.user_id = v_profile_id)
    ORDER BY t.created_at DESC
    LIMIT v_limit
  ) r;

  RETURN jsonb_build_object(
    'success', true,
    'transactions', v_rows,
    'server_now_utc', v_now
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_bullion_transactions(int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_bullion_transactions(int) TO authenticated;

-- ----------------------------------------------------------------------------
-- 3. Q3: Server-Side Speedup Budget Guard Helper & 9 Guarded speedup_* RPCs
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._enforce_max_bullion_cost(
  p_max_bullion_cost int,
  p_actual_cost int
)
RETURNS void
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
  IF p_max_bullion_cost IS NULL THEN
    RETURN;
  END IF;

  IF COALESCE(p_actual_cost, 0) > GREATEST(0, p_max_bullion_cost) THEN
    IF p_max_bullion_cost <= 0 THEN
      RAISE EXCEPTION 'FREE_WINDOW_EXPIRED:انتهت نافذة التسريع المجاني قبل تنفيذ الطلب (التكلفة الفعلية % سبيكة).', COALESCE(p_actual_cost, 0);
    ELSE
      RAISE EXCEPTION 'BULLION_COST_CHANGED:تغيرت تكلفة التسريع إلى % سبيكة قبل تنفيذ الطلب.', COALESCE(p_actual_cost, 0);
    END IF;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public._enforce_max_bullion_cost(int, int) FROM PUBLIC, anon, authenticated;

-- 3.1 speedup_building_upgrade(uuid, text, int)
DROP FUNCTION IF EXISTS public.speedup_building_upgrade(uuid, text);
DROP FUNCTION IF EXISTS public.speedup_building_upgrade(uuid, text, int);

CREATE OR REPLACE FUNCTION public.speedup_building_upgrade(
  p_building_id uuid,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_owner_col text;
  v_profile_json jsonb;
  v_building_json jsonb;
  v_building_key text;
  v_curr_level int := 1;
  v_target_level int := 2;
  v_new_level int := 2;
  v_ends_at timestamptz;
  v_remaining_secs int := 0;
  v_vip jsonb;
  v_free_window_secs int := 30;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT to_jsonb(b) FROM public.player_buildings b WHERE b.id = $1 AND b.%I = $2 FOR UPDATE',
    v_owner_col
  ) INTO v_building_json USING p_building_id, v_user_id;

  IF v_building_json IS NULL THEN
    RAISE EXCEPTION 'BUILDING_NOT_FOUND:Building does not belong to player';
  END IF;

  v_ends_at := NULLIF(v_building_json->>'upgrade_ends_at', '')::timestamptz;
  IF v_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_UPGRADE:This building is not currently upgrading';
  END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', 'parent_hq')));
  v_curr_level := GREATEST(1, COALESCE(NULLIF(v_building_json->>'level', '')::int, 1));
  v_target_level := COALESCE(NULLIF(v_building_json->>'target_level', '')::int, v_curr_level + 1);
  v_new_level := LEAST(30, GREATEST(v_curr_level + 1, v_target_level));

  v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_ends_at - v_now)))::int);
  v_vip := public.get_player_vip_bonuses(v_user_id);
  v_free_window_secs := GREATEST(
    30,
    COALESCE(NULLIF(v_vip->>'free_speedup_minutes', '')::int, 0) * 60
  );

  IF v_remaining_secs <= v_free_window_secs THEN
    v_cost := 0;
  ELSE
    v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  END IF;

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_building_upgrade',
      'تسريع ترقية مبنى (' || v_building_key || ')',
      'Building upgrade speedup (' || v_building_key || ')',
      p_building_id::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET level = $1,
         is_upgrading = false,
         status = ''idle'',
         target_level = NULL,
         upgrade_started_at = NULL,
         upgrade_ends_at = NULL,
         updated_at = $2
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_new_level, v_now, p_building_id, v_user_id;

  IF to_regclass('public.build_queue') IS NOT NULL THEN
    BEGIN
      DELETE FROM public.build_queue
      WHERE user_id = v_user_id AND (building_id = p_building_id OR building_key = v_building_key);
    EXCEPTION
      WHEN undefined_column THEN
        BEGIN
          DELETE FROM public.build_queue WHERE user_id = v_user_id;
        EXCEPTION
          WHEN undefined_column THEN NULL;
        END;
    END;
  END IF;

  IF v_building_key = 'parent_hq' THEN
    UPDATE public.player_profiles
    SET hq_level = GREATEST(COALESCE(hq_level, 1), v_new_level)
    WHERE id = v_user_id OR user_id = v_user_id;

    IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
      UPDATE public.world_map_tiles
      SET level = GREATEST(COALESCE(level, 1), v_new_level),
          updated_at = v_now
      WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
    END IF;
  END IF;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'new_level', v_new_level,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'vip_free_window_seconds', v_free_window_secs,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_building_upgrade', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_building_upgrade(uuid, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_building_upgrade(uuid, text, int) TO authenticated;

-- 3.2 speedup_unit_training(text, int, text, int)
DROP FUNCTION IF EXISTS public.speedup_unit_training(text, int, text);
DROP FUNCTION IF EXISTS public.speedup_unit_training(text, int, text, int);

CREATE OR REPLACE FUNCTION public.speedup_unit_training(
  p_unit_type text,
  p_tier int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.training_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_TRAINING:No active unit training in this tier';
  END IF;

  IF v_unit.training_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.training_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_unit_training',
      format('تسريع تدريب وحدات (%s T%s)', v_clean_type, p_tier),
      format('Unit training speedup (%s T%s)', v_clean_type, p_tier),
      v_clean_type || ':T' || p_tier::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.training_count;

  UPDATE public.player_units
  SET ready_count = ready_count + training_count,
      training_count = 0,
      training_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_training', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_unit_training(text, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_unit_training(text, int, text, int) TO authenticated;

-- 3.3 speedup_unit_healing(text, int, text, int)
DROP FUNCTION IF EXISTS public.speedup_unit_healing(text, int, text);
DROP FUNCTION IF EXISTS public.speedup_unit_healing(text, int, text, int);

CREATE OR REPLACE FUNCTION public.speedup_unit_healing(
  p_unit_type text,
  p_tier int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.healing_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_HEALING:No active unit healing in this tier';
  END IF;

  IF v_unit.healing_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.healing_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant healing finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_unit_healing',
      format('تسريع علاج وحدات (%s T%s)', v_clean_type, p_tier),
      format('Unit healing speedup (%s T%s)', v_clean_type, p_tier),
      v_clean_type || ':T' || p_tier::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.healing_count;

  UPDATE public.player_units
  SET ready_count = ready_count + healing_count,
      healing_count = 0,
      healing_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_healing', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_unit_healing(text, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_unit_healing(text, int, text, int) TO authenticated;

-- 3.4 speedup_building_research(text, text, int)
DROP FUNCTION IF EXISTS public.speedup_building_research(text, text);
DROP FUNCTION IF EXISTS public.speedup_building_research(text, text, int);

CREATE OR REPLACE FUNCTION public.speedup_building_research(
  p_track_key text,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean text := lower(trim(COALESCE(p_track_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_track public.player_research_progress%ROWTYPE;
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_track FROM public.player_research_progress WHERE user_id = v_user_id AND track_key = v_clean FOR UPDATE;
  IF NOT FOUND OR v_track.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active research to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_track.upgrading_ends_at - v_now)))::int);
  v_cost_bullion := CASE WHEN v_rem_secs <= 0 THEN 0 ELSE public.compute_bullion_speedup_cost(v_rem_secs) END;

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost_bullion);

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for research speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_building_research',
      'تسريع تطوير قطاع (' || v_clean || ')',
      'Building research speedup (' || v_clean || ')',
      v_clean
    );
    UPDATE public.player_profiles SET bullion = bullion - v_cost_bullion WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_research_progress
  SET level = LEAST(10, level + 1),
      upgrading_ends_at = NULL,
      updated_at = v_now
  WHERE user_id = v_user_id AND track_key = v_clean;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('bullion_spent', v_cost_bullion);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_building_research', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_building_research(text, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_building_research(text, text, int) TO authenticated;

-- 3.5 speedup_science_research(text, text, int)
DROP FUNCTION IF EXISTS public.speedup_science_research(text, text);
DROP FUNCTION IF EXISTS public.speedup_science_research(text, text, int);

CREATE OR REPLACE FUNCTION public.speedup_science_research(
  p_tech_key text,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean text := public._normalize_science_tech_key(p_tech_key);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_cfg public.science_tech_configs%ROWTYPE;
  v_prog public.player_science_research%ROWTYPE;
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_profile_json jsonb;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean;
  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF NOT FOUND OR v_prog.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_prog.upgrading_ends_at - v_now)))::int);
  v_cost_bullion := CASE WHEN v_rem_secs <= 0 THEN 0 ELSE public.compute_bullion_speedup_cost(v_rem_secs) END;

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost_bullion);

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for research speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_science_research',
      'تسريع بحث علمي (' || v_clean || ')',
      'Science research speedup (' || v_clean || ')',
      v_clean
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost_bullion
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_science_research
  SET level = LEAST(COALESCE(v_cfg.max_level, 10), level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('bullion_spent', v_cost_bullion, 'tech_key', v_clean);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_science_research(text, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text, int) TO authenticated;

-- 3.6 speedup_farm_plot(int, text, int)
DROP FUNCTION IF EXISTS public.speedup_farm_plot(int, text);
DROP FUNCTION IF EXISTS public.speedup_farm_plot(int, text, int);

CREATE OR REPLACE FUNCTION public.speedup_farm_plot(
  p_plot_index int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_plot public.player_farm_plots%ROWTYPE;
  v_rem_secs int;
  v_cost int;
  v_bullion bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  SELECT * INTO v_plot
  FROM public.player_farm_plots
  WHERE user_id = v_user_id AND plot_index = p_plot_index
  FOR UPDATE;

  IF NOT FOUND OR v_plot.crop_key IS NULL OR v_plot.ready_at IS NULL THEN
    RAISE EXCEPTION 'NO_GROWING_PLOTS:This plot has no active crop';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_plot.ready_at - v_now)))::int);
  v_cost := public.compute_bullion_speedup_cost(v_rem_secs);

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant plot finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_farm_plot',
      format('تسريع حصاد قطعة زراعية #%s', p_plot_index),
      format('Farm plot #%s speedup', p_plot_index),
      p_plot_index::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_farm_plots
  SET ready_at = v_now,
      updated_at = v_now
  WHERE user_id = v_user_id AND plot_index = p_plot_index;

  v_result := jsonb_build_object(
    'success', true,
    'plot_index', p_plot_index,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_farm_plot', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_farm_plot(int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_farm_plot(int, text, int) TO authenticated;

-- 3.7 speedup_trade_shipment(uuid, text, int)
DROP FUNCTION IF EXISTS public.speedup_trade_shipment(uuid, text);
DROP FUNCTION IF EXISTS public.speedup_trade_shipment(uuid, text, int);

CREATE OR REPLACE FUNCTION public.speedup_trade_shipment(
  p_shipment_id uuid,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_ship public.player_trade_shipments%ROWTYPE;
  v_rem_secs int;
  v_cost int;
  v_bullion bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  SELECT * INTO v_ship
  FROM public.player_trade_shipments
  WHERE id = p_shipment_id AND user_id = v_user_id AND claimed = false
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'SHIPMENT_NOT_FOUND:Active shipment not found';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_ship.arrives_at - v_now)))::int);
  v_cost := public.compute_bullion_speedup_cost(v_rem_secs);

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant shipment finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_trade_shipment',
      'تسريع شحنة تجارية',
      'Trade shipment speedup',
      p_shipment_id::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_trade_shipments
  SET arrives_at = v_now
  WHERE id = p_shipment_id;

  v_result := jsonb_build_object(
    'success', true,
    'shipment_id', p_shipment_id,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_trade_shipment', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_trade_shipment(uuid, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_trade_shipment(uuid, text, int) TO authenticated;

-- 3.8 speedup_airport_flight(uuid, text, int)
DROP FUNCTION IF EXISTS public.speedup_airport_flight(uuid, text);
DROP FUNCTION IF EXISTS public.speedup_airport_flight(uuid, text, int);

CREATE OR REPLACE FUNCTION public.speedup_airport_flight(
  p_aircraft_id uuid,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_ac public.player_aircraft%ROWTYPE;
  v_rem_secs int;
  v_cost int;
  v_bullion bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_ac FROM public.player_aircraft WHERE id = p_aircraft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR v_ac.status <> 'in_flight' OR v_ac.flight_arrives_at IS NULL THEN
    RAISE EXCEPTION 'FLIGHT_NOT_ACTIVE:Aircraft is not in flight';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_ac.flight_arrives_at - v_now)))::int);
  v_cost := public.compute_bullion_speedup_cost(v_rem_secs);

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant flight finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_airport_flight',
      'تسريع رحلة جوية',
      'Airport flight speedup',
      p_aircraft_id::text
    );
    UPDATE public.player_profiles SET bullion = bullion - v_cost WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_aircraft SET flight_arrives_at = v_now, updated_at = v_now WHERE id = p_aircraft_id;

  v_result := jsonb_build_object(
    'success', true,
    'aircraft_id', p_aircraft_id,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_airport_flight', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_airport_flight(uuid, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_airport_flight(uuid, text, int) TO authenticated;

-- 3.9 speedup_space_mission(uuid, text, int)
DROP FUNCTION IF EXISTS public.speedup_space_mission(uuid, text);
DROP FUNCTION IF EXISTS public.speedup_space_mission(uuid, text, int);

CREATE OR REPLACE FUNCTION public.speedup_space_mission(
  p_craft_id uuid,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_craft public.player_spacecraft%ROWTYPE;
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_craft FROM public.player_spacecraft WHERE id = p_craft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR v_craft.status <> 'in_mission' OR v_craft.mission_arrives_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_MISSION:No active mission to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_craft.mission_arrives_at - v_now)))::int);
  IF v_rem_secs <= 0 THEN
    RAISE EXCEPTION 'MISSION_ALREADY_RETURNED:Mission has already returned';
  END IF;

  v_cost_bullion := public.compute_bullion_speedup_cost(v_rem_secs);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost_bullion);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for space speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_space_mission',
      'تسريع مهمة فضائية',
      'Space mission speedup',
      p_craft_id::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost_bullion
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_spacecraft
  SET mission_arrives_at = v_now,
      updated_at = v_now
  WHERE id = p_craft_id;

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object('bullion_spent', v_cost_bullion, 'craft_id', p_craft_id);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_space_mission', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_space_mission(uuid, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_space_mission(uuid, text, int) TO authenticated;

-- ----------------------------------------------------------------------------
-- 4. Q4 Context-Tagged Bullion Spend / Credit RPCs (preserve exact signatures)
-- ----------------------------------------------------------------------------

-- 4.1 activate_peace_shield(int, uuid)
CREATE OR REPLACE FUNCTION public.activate_peace_shield(
  p_duration_hours int,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_existing jsonb;
  v_profile jsonb;
  v_cost int;
  v_bullion bigint;
  v_ends_at timestamptz;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  v_cost := CASE p_duration_hours
    WHEN 8 THEN 25
    WHEN 24 THEN 60
    WHEN 72 THEN 150
    ELSE -1
  END;
  IF v_cost < 0 THEN
    RAISE EXCEPTION 'Invalid shield duration (supported: 8, 24, 72)';
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_bullion := COALESCE(NULLIF(v_profile->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'Insufficient bullion for peace shield';
  END IF;

  v_ends_at := v_now + make_interval(hours => p_duration_hours);

  PERFORM public._set_bullion_tx_context(
    'activate_peace_shield',
    format('تفعيل درع حماية (%s ساعة)', p_duration_hours),
    format('Activate %sh Peace Shield', p_duration_hours),
    p_duration_hours::text || 'h'
  );

  UPDATE public.player_profiles
  SET bullion = bullion - v_cost,
      shield_ends_at = v_ends_at
  WHERE id = v_user_id;

  UPDATE public.world_map_tiles
  SET shield_ends_at = v_ends_at,
      updated_at = v_now
  WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';

  v_result := jsonb_build_object(
    'success', true,
    'shield_ends_at', v_ends_at,
    'bullion_spent', v_cost
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'activate_peace_shield', v_result);
  RETURN v_result;
END;
$$;

-- 4.2 buy_vip_points_with_bullion(int, text)
CREATE OR REPLACE FUNCTION public.buy_vip_points_with_bullion(
  p_points int,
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
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile_json jsonb;
  v_bullion bigint := 0;
  v_new_points bigint := 0;
  v_new_level int := 1;
  v_updated jsonb;
  v_tiers jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_points NOT IN (100, 500, 1000, 5000) THEN
    RAISE EXCEPTION 'INVALID_VIP_PACK:Supported VIP packs are 100, 500, 1000, 5000';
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

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < p_points THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for VIP pack';
  END IF;

  v_new_points := COALESCE(NULLIF(v_profile_json->>'vip_points', '')::bigint, 0) + p_points;
  v_new_level := public.compute_vip_level_for_points(v_new_points);

  PERFORM public._set_bullion_tx_context(
    'buy_vip_points',
    format('شراء %s نقطة VIP', p_points),
    format('Buy %s VIP points', p_points),
    p_points::text
  );

  UPDATE public.player_profiles
  SET
    bullion = bullion - p_points,
    vip_points = v_new_points,
    vip_level = GREATEST(COALESCE(vip_level, 1), v_new_level),
    updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  SELECT to_jsonb(p) INTO v_updated
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers FROM public.vip_tier_configs t;

  v_result := jsonb_build_object(
    'success', true,
    'points_purchased', p_points,
    'bullion_spent', p_points,
    'vip_level', COALESCE(NULLIF(v_updated->>'vip_level', '')::int, v_new_level),
    'profile', v_updated,
    'tiers', v_tiers,
    'can_claim_daily_login', COALESCE(NULLIF(v_updated->>'vip_last_daily_claim_date', '')::date < v_today, true),
    'can_claim_daily_chest', COALESCE(NULLIF(v_updated->>'vip_last_chest_claim_date', '')::date < v_today, true),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'buy_vip_points_with_bullion', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4.3 claim_daily_vip_chest(text)
CREATE OR REPLACE FUNCTION public.claim_daily_vip_chest(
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
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile_json jsonb;
  v_last_chest date;
  v_vip_level int := 1;
  v_cfg public.vip_tier_configs%ROWTYPE;
  v_updated jsonb;
  v_tiers jsonb;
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

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_last_chest := NULLIF(v_profile_json->>'vip_last_chest_claim_date', '')::date;
  IF v_last_chest = v_today THEN
    RAISE EXCEPTION 'VIP_CHEST_ALREADY_CLAIMED:Daily VIP chest already claimed today';
  END IF;

  v_vip_level := GREATEST(1, LEAST(15, COALESCE(NULLIF(v_profile_json->>'vip_level', '')::int, 1)));
  SELECT * INTO v_cfg FROM public.vip_tier_configs WHERE vip_level = v_vip_level;

  IF COALESCE(v_cfg.daily_chest_bullion, 0) > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'vip_daily_chest',
      format('صندوق VIP %s اليومي', v_vip_level),
      format('VIP %s Daily Chest', v_vip_level),
      v_today::text
    );
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash + v_cfg.daily_chest_cash,
    bullion = bullion + v_cfg.daily_chest_bullion,
    vip_last_chest_claim_date = v_today,
    updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES (v_user_id, v_cfg.daily_chest_speedup_key, v_cfg.daily_chest_speedup_qty, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  SELECT to_jsonb(p) INTO v_updated
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers FROM public.vip_tier_configs t;

  v_result := jsonb_build_object(
    'success', true,
    'cash_granted', v_cfg.daily_chest_cash,
    'bullion_granted', v_cfg.daily_chest_bullion,
    'speedup_item_key', v_cfg.daily_chest_speedup_key,
    'speedup_qty', v_cfg.daily_chest_speedup_qty,
    'profile', v_updated,
    'tiers', v_tiers,
    'can_claim_daily_login', COALESCE(NULLIF(v_updated->>'vip_last_daily_claim_date', '')::date < v_today, true),
    'can_claim_daily_chest', false,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_daily_vip_chest', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4.4 credit_verified_iap_purchase(uuid, text, text, text, uuid, text, jsonb)
CREATE OR REPLACE FUNCTION public.credit_verified_iap_purchase(
  p_user_id uuid,
  p_product_id text,
  p_platform text,
  p_store_transaction_id text,
  p_idempotency_key uuid,
  p_environment text DEFAULT 'production',
  p_verification_payload jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_platform text := lower(trim(COALESCE(p_platform, '')));
  v_clean_product text := trim(COALESCE(p_product_id, ''));
  v_clean_tx_id text := trim(COALESCE(p_store_transaction_id, ''));
  v_clean_env text := lower(trim(COALESCE(p_environment, 'production')));
  v_profile public.player_profiles%ROWTYPE;
  v_existing public.iap_transactions%ROWTYPE;
  v_product public.iap_products%ROWTYPE;
  v_first_bonus boolean := false;
  v_bullion_credit int := 0;
  v_new_vip_points bigint := 0;
  v_new_vip_level int := 1;
  v_inserted public.iap_transactions%ROWTYPE;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'user_id is required';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;
  IF v_clean_platform NOT IN ('android', 'ios') THEN
    RAISE EXCEPTION 'Invalid IAP platform';
  END IF;
  IF v_clean_product = '' OR v_clean_tx_id = '' THEN
    RAISE EXCEPTION 'product_id and store_transaction_id are required';
  END IF;
  IF v_clean_env NOT IN ('production', 'sandbox', 'sandbox_mock') THEN
    v_clean_env := 'production';
  END IF;

  SELECT *
  INTO v_profile
  FROM public.player_profiles
  WHERE id = p_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT *
  INTO v_existing
  FROM public.iap_transactions
  WHERE (platform = v_clean_platform AND store_transaction_id = v_clean_tx_id)
     OR idempotency_key = p_idempotency_key
  LIMIT 1;

  IF FOUND THEN
    IF v_existing.user_id <> p_user_id THEN
      RAISE EXCEPTION 'Receipt has already been claimed by another account';
    END IF;
    RETURN jsonb_build_object(
      'already_processed', true,
      'transaction_id', v_existing.id,
      'bullion_credited', v_existing.bullion_credited,
      'first_purchase_bonus_applied', v_existing.first_purchase_bonus_applied,
      'profile', to_jsonb(v_profile)
    );
  END IF;

  SELECT *
  INTO v_product
  FROM public.iap_products
  WHERE product_id = v_clean_product
    AND is_active = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unknown or inactive IAP product';
  END IF;

  v_first_bonus := NOT EXISTS (
    SELECT 1
    FROM public.iap_transactions tx
    WHERE tx.user_id = p_user_id
      AND tx.product_id = v_clean_product
      AND tx.verification_status = 'verified'
  );

  v_bullion_credit := v_product.bullion_amount +
    CASE WHEN v_first_bonus THEN v_product.bonus_bullion ELSE 0 END;

  INSERT INTO public.iap_transactions (
    user_id, product_id, platform, store_transaction_id, idempotency_key,
    environment, bullion_credited, first_purchase_bonus_applied, verification_status, verification_payload
  ) VALUES (
    p_user_id, v_clean_product, v_clean_platform, v_clean_tx_id, p_idempotency_key,
    v_clean_env, v_bullion_credit, v_first_bonus, 'verified', COALESCE(p_verification_payload, '{}'::jsonb)
  )
  RETURNING * INTO v_inserted;

  v_new_vip_points := COALESCE(v_profile.vip_points, 0) + v_bullion_credit;
  v_new_vip_level := public.compute_vip_level_for_points(v_new_vip_points);

  PERFORM public._set_bullion_tx_context(
    'iap_purchase',
    'شراء حزمة متجر (' || v_clean_product || ')',
    'Store IAP purchase (' || v_clean_product || ')',
    v_inserted.id::text
  );

  UPDATE public.player_profiles
  SET
    bullion = bullion + v_bullion_credit,
    vip_points = v_new_vip_points,
    vip_level = GREATEST(COALESCE(vip_level, 1), v_new_vip_level),
    updated_at = timezone('utc', now())
  WHERE id = p_user_id
  RETURNING * INTO v_profile;

  RETURN jsonb_build_object(
    'already_processed', false,
    'transaction_id', v_inserted.id,
    'bullion_credited', v_bullion_credit,
    'vip_points_credited', v_bullion_credit,
    'vip_level', v_profile.vip_level,
    'first_purchase_bonus_applied', v_first_bonus,
    'profile', to_jsonb(v_profile)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.credit_verified_iap_purchase(uuid, text, text, text, uuid, text, jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.credit_verified_iap_purchase(uuid, text, text, text, uuid, text, jsonb) TO service_role;

-- 4.5 hire_airport_manager(text, text)
CREATE OR REPLACE FUNCTION public.hire_airport_manager(
  p_manager_key text,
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
  v_clean text := lower(trim(COALESCE(p_manager_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.airport_global_config%ROWTYPE;
  v_airport public.player_airports%ROWTYPE;
  v_mgr public.airport_manager_configs%ROWTYPE;
  v_already_unlocked boolean := false;
  v_cash bigint;
  v_bullion bigint;
  v_cash_spent bigint := 0;
  v_bullion_spent int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_glob FROM public.airport_global_config WHERE id = 1;
  SELECT * INTO v_airport FROM public.player_airports WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_airport.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the airport license first';
  END IF;

  SELECT * INTO v_mgr FROM public.airport_manager_configs WHERE manager_key = v_clean AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_MANAGER_KEY:Unknown manager %', v_clean;
  END IF;

  v_already_unlocked := v_clean = ANY(v_airport.unlocked_managers);
  IF NOT v_already_unlocked THEN
    v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
    v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

    IF v_mgr.cost_cash > 0 AND v_cash < v_mgr.cost_cash THEN
      RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to hire manager';
    END IF;
    IF v_mgr.cost_bullion > 0 AND v_bullion < v_mgr.cost_bullion THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for VIP manager';
    END IF;

    IF v_mgr.cost_cash > 0 THEN
      UPDATE public.player_profiles SET cash = cash - v_mgr.cost_cash WHERE id = v_user_id OR user_id = v_user_id;
      v_cash_spent := v_mgr.cost_cash;
    END IF;
    IF v_mgr.cost_bullion > 0 THEN
      PERFORM public._set_bullion_tx_context(
        'hire_airport_manager',
        'تعيين مدير مطار VIP (' || v_clean || ')',
        'Hire VIP Airport Manager (' || v_clean || ')',
        v_clean
      );
      UPDATE public.player_profiles SET bullion = bullion - v_mgr.cost_bullion WHERE id = v_user_id OR user_id = v_user_id;
      v_bullion_spent := v_mgr.cost_bullion;
    END IF;
  END IF;

  UPDATE public.player_airports
  SET unlocked_managers = CASE WHEN v_already_unlocked THEN unlocked_managers ELSE array_append(unlocked_managers, v_clean) END,
      active_manager_key = v_clean,
      autopilot_until = CASE WHEN v_mgr.has_autopilot THEN v_now + make_interval(hours => v_glob.autopilot_max_hours) ELSE NULL END,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'manager_key', v_clean,
    'cash_spent', v_cash_spent,
    'bullion_spent', v_bullion_spent,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'hire_airport_manager', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4.6 hire_space_manager(text, text)
CREATE OR REPLACE FUNCTION public.hire_space_manager(
  p_manager_key text,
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
  v_clean text := lower(trim(COALESCE(p_manager_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.space_global_config%ROWTYPE;
  v_station public.player_space_stations%ROWTYPE;
  v_mgr public.space_manager_configs%ROWTYPE;
  v_already_unlocked boolean := false;
  v_cash bigint;
  v_bullion bigint;
  v_cash_spent bigint := 0;
  v_bullion_spent int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_glob FROM public.space_global_config WHERE id = 1;
  SELECT * INTO v_station FROM public.player_space_stations WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_station.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the space hub license first';
  END IF;

  SELECT * INTO v_mgr FROM public.space_manager_configs WHERE manager_key = v_clean AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_MANAGER_KEY:Unknown space manager %', v_clean;
  END IF;

  v_already_unlocked := v_clean = ANY(v_station.unlocked_managers);
  IF NOT v_already_unlocked THEN
    v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
    v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

    IF v_mgr.cost_cash > 0 AND v_cash < v_mgr.cost_cash THEN
      RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to hire space manager';
    END IF;
    IF v_mgr.cost_bullion > 0 AND v_bullion < v_mgr.cost_bullion THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for VIP space manager';
    END IF;

    IF v_mgr.cost_cash > 0 THEN
      UPDATE public.player_profiles SET cash = cash - v_mgr.cost_cash WHERE id = v_user_id OR user_id = v_user_id;
      v_cash_spent := v_mgr.cost_cash;
    END IF;
    IF v_mgr.cost_bullion > 0 THEN
      PERFORM public._set_bullion_tx_context(
        'hire_space_manager',
        'تعيين قائد محطة فضاء VIP (' || v_clean || ')',
        'Hire VIP Space Commander (' || v_clean || ')',
        v_clean
      );
      UPDATE public.player_profiles SET bullion = bullion - v_mgr.cost_bullion WHERE id = v_user_id OR user_id = v_user_id;
      v_bullion_spent := v_mgr.cost_bullion;
    END IF;
  END IF;

  UPDATE public.player_space_stations
  SET unlocked_managers = CASE WHEN v_already_unlocked THEN unlocked_managers ELSE array_append(unlocked_managers, v_clean) END,
      active_manager_key = v_clean,
      autopilot_until = CASE WHEN v_mgr.has_autopilot THEN v_now + make_interval(hours => v_glob.autopilot_max_hours) ELSE NULL END,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object(
      'manager_key', v_clean,
      'cash_spent', v_cash_spent,
      'bullion_spent', v_bullion_spent
    );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'hire_space_manager', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4.7 update_player_name(text, text)
CREATE OR REPLACE FUNCTION public.update_player_name(
  p_new_name text,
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
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_val record;
  v_profile_json jsonb;
  v_current_name text;
  v_name_chosen_at timestamptz;
  v_bullion bigint := 0;
  v_change_count int := 0;
  v_is_first_choice boolean := false;
  v_cost_bullion int := 100;
  v_taken boolean := false;
  v_has_display_col boolean := false;
  v_updated_profile jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL
     AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    IF to_regclass('public.mutation_idempotency_keys') IS NOT NULL THEN
      SELECT m.response
      INTO v_existing_idem
      FROM public.mutation_idempotency_keys m
      WHERE m.idempotency_key = v_idem_uuid
        AND m.user_id = v_user_id;
      IF FOUND THEN
        RETURN v_existing_idem;
      END IF;
    END IF;
  END IF;

  SELECT * INTO v_val FROM public.validate_player_name_internal(p_new_name);
  IF v_val.error_code IS NOT NULL THEN
    RAISE EXCEPTION '%:%', v_val.error_code, v_val.error_message;
  END IF;

  SELECT to_jsonb(p)
  INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'PROFILE_NOT_FOUND:لم يتم العثور على ملف اللاعب.';
  END IF;

  v_current_name := COALESCE(
    NULLIF(v_profile_json->>'company_name', ''),
    NULLIF(v_profile_json->>'display_name', ''),
    ''
  );
  v_name_chosen_at := NULLIF(v_profile_json->>'name_chosen_at', '')::timestamptz;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  v_change_count := COALESCE(NULLIF(v_profile_json->>'name_change_count', '')::int, 0);

  v_is_first_choice := (v_name_chosen_at IS NULL) OR public.is_default_player_name(v_current_name);

  IF NOT v_is_first_choice AND public.normalize_player_name(v_current_name) = v_val.norm_name THEN
    RAISE EXCEPTION 'SAME_NAME:الاسم الجديد مطابق لاسمك الحالي بالفعل.';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.player_profiles p
    WHERE p.normalized_name = v_val.norm_name
      AND COALESCE(p.id, p.user_id) <> v_user_id
      AND COALESCE(p.user_id, p.id) <> v_user_id
  ) INTO v_taken;

  IF v_taken THEN
    RAISE EXCEPTION 'NAME_TAKEN:هذا الاسم مستخدم بالفعل من لاعب آخر.';
  END IF;

  v_cost_bullion := CASE WHEN v_is_first_choice THEN 0 ELSE 100 END;

  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:يتطلب تغيير الاسم % سبيكة ذهبية.', v_cost_bullion;
  END IF;

  IF v_cost_bullion > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'update_player_name',
      'تغيير اسم اللاعب إلى ' || v_val.clean_name,
      'Rename player to ' || v_val.clean_name,
      v_val.norm_name
    );
  END IF;

  BEGIN
    UPDATE public.player_profiles
    SET
      company_name = v_val.clean_name,
      normalized_name = v_val.norm_name,
      name_chosen_at = COALESCE(name_chosen_at, v_now),
      name_change_count = CASE
        WHEN v_is_first_choice THEN COALESCE(name_change_count, 0)
        ELSE COALESCE(name_change_count, 0) + 1
      END,
      bullion = GREATEST(0, COALESCE(bullion, 0) - v_cost_bullion)
    WHERE id = v_user_id OR user_id = v_user_id;
  EXCEPTION
    WHEN unique_violation THEN
      RAISE EXCEPTION 'NAME_TAKEN:هذا الاسم مستخدم بالفعل من لاعب آخر.';
  END;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_profiles'
      AND column_name = 'display_name'
  ) INTO v_has_display_col;

  IF v_has_display_col THEN
    EXECUTE 'UPDATE public.player_profiles SET display_name = $1 WHERE id = $2 OR user_id = $2'
      USING v_val.clean_name, v_user_id;
  END IF;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET owner_name = v_val.clean_name, updated_at = v_now
    WHERE owner_user_id = v_user_id;
  END IF;

  IF to_regclass('public.alliance_members') IS NOT NULL THEN
    UPDATE public.alliance_members
    SET display_name = v_val.clean_name
    WHERE user_id = v_user_id;
  END IF;

  IF to_regclass('public.world_marches') IS NOT NULL THEN
    UPDATE public.world_marches
    SET owner_name = v_val.clean_name
    WHERE owner_user_id = v_user_id
      AND status IN ('marching', 'returning');
  END IF;

  IF to_regclass('public.world_rallies') IS NOT NULL THEN
    UPDATE public.world_rallies
    SET leader_name = v_val.clean_name
    WHERE leader_user_id = v_user_id
      AND status IN ('preparing', 'marching');
  END IF;

  IF to_regclass('public.world_rally_members') IS NOT NULL THEN
    UPDATE public.world_rally_members
    SET player_name = v_val.clean_name
    WHERE user_id = v_user_id;
  END IF;

  SELECT to_jsonb(p)
  INTO v_updated_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  v_result := jsonb_build_object(
    'success', true,
    'display_name', v_val.clean_name,
    'bullion_spent', v_cost_bullion,
    'is_first_choice', v_is_first_choice,
    'name_change_count', COALESCE(NULLIF(v_updated_profile->>'name_change_count', '')::int, v_change_count),
    'profile', COALESCE(v_updated_profile, '{}'::jsonb),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL AND to_regclass('public.mutation_idempotency_keys') IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'update_player_name', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- --- Migration: 20261127_step6_9_ui_world_map_overhaul.sql ---
-- ============================================================================
-- KOM 2.0 - Step 6.9: Conquerors UI Overhaul, Dedicated Barracks Instant
-- Recruit, City/Power Commander Details, Relocate City, and Camp/Occupy
-- ============================================================================

-- 1. Widen CHECK constraints cleanly for 'camp' tiles/marches & 'utility' bag items
DO $$
DECLARE
  v_con record;
BEGIN
  -- 1.1 world_map_tiles.tile_type -> add 'camp'
  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      WHERE c.conrelid = 'public.world_map_tiles'::regclass
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%tile_type%'
    LOOP
      EXECUTE format('ALTER TABLE public.world_map_tiles DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;

    ALTER TABLE public.world_map_tiles
      ADD CONSTRAINT world_map_tiles_tile_type_check
      CHECK (
        tile_type IN (
          'global_exchange',
          'player_hq',
          'oil_well',
          'mineral_mine',
          'farmland',
          'power_plant',
          'pve_firm',
          'rebel_camp',
          'camp'
        )
      );
  END IF;

  -- 1.2 world_marches.march_type -> add 'camp' & world_marches.status -> add 'camping'
  IF to_regclass('public.world_marches') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      WHERE c.conrelid = 'public.world_marches'::regclass
        AND c.contype = 'c'
        AND (
          pg_get_constraintdef(c.oid) ILIKE '%march_type%'
          OR pg_get_constraintdef(c.oid) ILIKE '%status%'
        )
    LOOP
      EXECUTE format('ALTER TABLE public.world_marches DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;

    ALTER TABLE public.world_marches
      ADD CONSTRAINT world_marches_march_type_check
      CHECK (march_type IN ('spy', 'attack', 'gather', 'rally', 'camp'));

    ALTER TABLE public.world_marches
      ADD CONSTRAINT world_marches_status_check
      CHECK (status IN ('marching', 'gathering', 'camping', 'returning', 'completed', 'cancelled'));
  END IF;

  -- 1.3 bag_item_catalog.category -> add 'utility'
  IF to_regclass('public.bag_item_catalog') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      WHERE c.conrelid = 'public.bag_item_catalog'::regclass
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%category%'
    LOOP
      EXECUTE format('ALTER TABLE public.bag_item_catalog DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;

    ALTER TABLE public.bag_item_catalog
      ADD CONSTRAINT bag_item_catalog_category_check
      CHECK (category IN ('speedup', 'resource', 'shield', 'hero', 'crystal', 'vip', 'utility'));
  END IF;
END
$$;

-- 2. Add 'city_relocate' bag item and grant 2 free tickets to existing & new commanders
INSERT INTO public.bag_item_catalog (
  item_key,
  category,
  name_ar,
  name_en,
  description_ar,
  description_en,
  effect_type,
  effect_value,
  rarity,
  sort_order,
  is_usable
)
VALUES (
  'city_relocate',
  'utility',
  'Ø¨Ø·Ø§Ù‚Ø© Ù†Ù‚Ù„ Ø§Ù„Ù…Ø¯ÙŠÙ†Ø©',
  'City Relocator',
  'ØªØ³Ù…Ø­ Ø¨Ù†Ù‚Ù„ Ù…Ù‚Ø± Ù…Ø¯ÙŠÙ†ØªÙƒ Ø¥Ù„Ù‰ Ø£ÙŠ Ù…Ø±Ø¨Ø¹ ÙØ§Ø±Øº Ø¹Ù„Ù‰ Ø®Ø±ÙŠØ·Ø© Ø§Ù„Ø¹Ø§Ù„Ù….',
  'Relocates your City HQ to any unoccupied coordinate on the World Map.',
  'relocate_city',
  1,
  'rare',
  38,
  false
)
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

DO $$
DECLARE
  v_now timestamptz := timezone('utc', now());
BEGIN
  IF to_regclass('public.player_bag_items') IS NOT NULL
     AND to_regclass('public.player_profiles') IS NOT NULL THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    SELECT DISTINCT COALESCE(p.user_id, p.id), 'city_relocate', 2, v_now
    FROM public.player_profiles p
    WHERE COALESCE(p.user_id, p.id) IS NOT NULL
    ON CONFLICT (user_id, item_key) DO NOTHING;
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public._grant_welcome_bag_locked(
  p_user_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_granted boolean := false;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN;
  END IF;

  SELECT COALESCE(p.bag_welcome_granted, false)
  INTO v_granted
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND OR v_granted THEN
    RETURN;
  END IF;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at) VALUES
    (p_user_id, 'speedup_5m', 5, v_now),
    (p_user_id, 'speedup_15m', 2, v_now),
    (p_user_id, 'speedup_60m', 1, v_now),
    (p_user_id, 'crate_cash_5k', 3, v_now),
    (p_user_id, 'crate_food_5k', 3, v_now),
    (p_user_id, 'crate_iron_5k', 2, v_now),
    (p_user_id, 'crate_oil_2k', 1, v_now),
    (p_user_id, 'shield_4h', 1, v_now),
    (p_user_id, 'vip_points_100', 1, v_now),
    (p_user_id, 'city_relocate', 2, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  UPDATE public.player_profiles
  SET bag_welcome_granted = true
  WHERE id = p_user_id OR user_id = p_user_id;
END;
$$;

-- 3. Relocate City RPC (uses city_relocate bag ticket first or 150 Bullion)
CREATE OR REPLACE FUNCTION public.relocate_city(
  p_target_x int,
  p_target_y int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile jsonb;
  v_target public.world_map_tiles%ROWTYPE;
  v_hq_tile public.world_map_tiles%ROWTYPE;
  v_bag public.player_bag_items%ROWTYPE;
  v_active_marches int := 0;
  v_active_rallies int := 0;
  v_used_ticket boolean := false;
  v_bullion_cost int := 0;
  v_bullion_bal bigint := 0;
  v_alliance_tag text;
  v_owner_name text;
  v_hq_lvl int := 1;
  v_power bigint := 0;
  v_shield_ends timestamptz;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_target_x IS NULL OR p_target_y IS NULL
     OR p_target_x < 0 OR p_target_x > 199
     OR p_target_y < 0 OR p_target_y > 199 THEN
    RAISE EXCEPTION 'INVALID_COORDS:Ø§Ù„Ø¥Ø­Ø¯Ø§Ø«ÙŠØ§Øª Ø®Ø§Ø±Ø¬ Ù†Ø·Ø§Ù‚ Ø§Ù„Ø®Ø±ÙŠØ·Ø© (0-199).';
  END IF;

  IF p_target_x BETWEEN 99 AND 101 AND p_target_y BETWEEN 99 AND 101 THEN
    RAISE EXCEPTION 'CAPITAL_PLAZA_BLOCKED:Ù„Ø§ ÙŠÙ…ÙƒÙ† Ù†Ù‚Ù„ Ø§Ù„Ù…Ø¯ÙŠÙ†Ø© Ø¯Ø§Ø®Ù„ Ø³Ø§Ø­Ø© Ø§Ù„Ø¨ÙˆØ±ØµØ© Ø§Ù„Ø¹Ø§Ù„Ù…ÙŠØ©.';
  END IF;

  IF p_idempotency_key IS NOT NULL
     AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  PERFORM 1 FROM public.player_profiles
  WHERE id = v_user_id OR user_id = v_user_id
  FOR UPDATE;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT COUNT(*)::int INTO v_active_marches
  FROM public.world_marches m
  WHERE m.owner_user_id = v_user_id
    AND m.status IN ('marching', 'gathering', 'camping', 'returning');

  IF v_active_marches > 0 THEN
    RAISE EXCEPTION 'ACTIVE_MARCHES_BLOCK_RELOCATE:ÙŠØ±Ø¬Ù‰ Ø¥Ø±Ø¬Ø§Ø¹ Ø¬Ù…ÙŠØ¹ Ø§Ù„Ø­Ù…Ù„Ø§Øª ÙˆØ§Ù„Ù…Ø¹Ø³ÙƒØ±Ø§Øª Ø§Ù„Ù†Ø´Ø·Ø© Ù‚Ø¨Ù„ Ù†Ù‚Ù„ Ø§Ù„Ù…Ø¯ÙŠÙ†Ø©.';
  END IF;

  IF to_regclass('public.world_rallies') IS NOT NULL THEN
    SELECT COUNT(*)::int INTO v_active_rallies
    FROM public.world_rallies r
    WHERE r.leader_user_id = v_user_id
      AND r.status IN ('preparing', 'marching');
    IF v_active_rallies > 0 THEN
      RAISE EXCEPTION 'ACTIVE_RALLIES_BLOCK_RELOCATE:ÙŠØ±Ø¬Ù‰ Ø¥Ù†Ù‡Ø§Ø¡ Ø§Ù„Ø­Ø´ÙˆØ¯ Ø§Ù„Ù†Ø´Ø·Ø© Ù‚Ø¨Ù„ Ù†Ù‚Ù„ Ø§Ù„Ù…Ø¯ÙŠÙ†Ø©.';
    END IF;
  END IF;

  SELECT * INTO v_target
  FROM public.world_map_tiles t
  WHERE t.x = p_target_x AND t.y = p_target_y
  FOR UPDATE;

  IF FOUND THEN
    RAISE EXCEPTION 'TILE_OCCUPIED:Ù„Ø§ ÙŠÙ…ÙƒÙ† Ù†Ù‚Ù„ Ø§Ù„Ù…Ø¯ÙŠÙ†Ø© Ø¥Ù„Ù‰ Ù…ÙˆÙ‚Ø¹ Ù…Ø´ØºÙˆÙ„ (%).', v_target.tile_type;
  END IF;

  -- Check relocation ticket in bag first
  SELECT * INTO v_bag
  FROM public.player_bag_items b
  WHERE b.user_id = v_user_id AND b.item_key = 'city_relocate'
  FOR UPDATE;

  IF FOUND AND v_bag.quantity >= 1 THEN
    v_used_ticket := true;
    v_bullion_cost := 0;
    IF v_bag.quantity = 1 THEN
      DELETE FROM public.player_bag_items
      WHERE user_id = v_user_id AND item_key = 'city_relocate';
    ELSE
      UPDATE public.player_bag_items
      SET quantity = quantity - 1,
          updated_at = v_now
      WHERE user_id = v_user_id AND item_key = 'city_relocate';
    END IF;
  ELSE
    v_bullion_cost := 150;
    PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_bullion_cost);
    v_bullion_bal := COALESCE(NULLIF(v_profile->>'bullion', '')::bigint, 0);
    IF v_bullion_bal < v_bullion_cost THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:ÙŠØªØ·Ù„Ø¨ Ù†Ù‚Ù„ Ø§Ù„Ù…Ø¯ÙŠÙ†Ø© 150 Ø³Ø¨ÙŠÙƒØ© Ø°Ù‡Ø¨ÙŠØ© Ø£Ùˆ Ø¨Ø·Ø§Ù‚Ø© Ù†Ù‚Ù„.';
    END IF;

    PERFORM public._set_bullion_tx_context(
      'relocate_city',
      format('Ù†Ù‚Ù„ Ø§Ù„Ù…Ø¯ÙŠÙ†Ø© Ø¥Ù„Ù‰ (%s, %s)', p_target_x, p_target_y),
      format('Relocate city to (%s, %s)', p_target_x, p_target_y),
      format('%s,%s', p_target_x, p_target_y)
    );

    UPDATE public.player_profiles
    SET bullion = bullion - v_bullion_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_owner_name := COALESCE(
    NULLIF(v_profile->>'company_name', ''),
    NULLIF(v_profile->>'display_name', ''),
    'Ù‚Ø§Ø¦Ø¯ Ø§Ù„Ø¥Ù…Ø¨Ø±Ø§Ø·ÙˆØ±ÙŠØ©'
  );
  v_hq_lvl := GREATEST(1, COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1));
  v_power := GREATEST(0, COALESCE(NULLIF(v_profile->>'power_score', '')::bigint, 0));
  v_shield_ends := NULLIF(v_profile->>'shield_ends_at', '')::timestamptz;

  IF NULLIF(v_profile->>'alliance_id', '') IS NOT NULL
     AND to_regclass('public.alliances') IS NOT NULL THEN
    EXECUTE 'SELECT a.tag FROM public.alliances a WHERE a.id = $1 LIMIT 1'
      INTO v_alliance_tag USING (v_profile->>'alliance_id')::uuid;
  END IF;

  UPDATE public.world_map_tiles
  SET x = p_target_x,
      y = p_target_y,
      owner_name = v_owner_name,
      owner_power = v_power,
      level = v_hq_lvl,
      alliance_tag = v_alliance_tag,
      shield_ends_at = v_shield_ends,
      updated_at = v_now
  WHERE owner_user_id = v_user_id
    AND tile_type = 'player_hq'
  RETURNING * INTO v_hq_tile;

  IF NOT FOUND THEN
    INSERT INTO public.world_map_tiles (
      x, y, tile_type, level, owner_user_id, owner_name, owner_power,
      alliance_tag, shield_ends_at, metadata
    )
    VALUES (
      p_target_x, p_target_y, 'player_hq', v_hq_lvl, v_user_id, v_owner_name, v_power,
      v_alliance_tag, v_shield_ends, jsonb_build_object('relocated_at', v_now)
    )
    RETURNING * INTO v_hq_tile;
  END IF;

  UPDATE public.player_profiles
  SET map_x = p_target_x,
      map_y = p_target_y
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'used_ticket', v_used_ticket,
    'bullion_spent', v_bullion_cost,
    'map_x', p_target_x,
    'map_y', p_target_y,
    'tile', to_jsonb(v_hq_tile),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'relocate_city', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.relocate_city(int, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.relocate_city(int, int, text, int) TO authenticated;

-- 4. Train Units Instant RPC (resources + bullion instant finish in 1 atomic transaction)
CREATE OR REPLACE FUNCTION public.train_units_instant(
  p_unit_type text,
  p_tier int,
  p_quantity int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
  v_barracks_key text;
  v_barracks_lvl int := 0;
  v_effective_hq int := 1;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_bullion bigint := 0;
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_bullion_cost int := 0;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') THEN
    RAISE EXCEPTION 'Invalid unit type';
  END IF;
  IF p_tier IS NULL OR p_tier < 1 OR p_tier > 10 THEN
    RAISE EXCEPTION 'Unit tier must be between 1 and 10';
  END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN
    RAISE EXCEPTION 'Quantity must be between 1 and 500';
  END IF;

  IF p_idempotency_key IS NOT NULL
     AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'infantry_barracks'
    WHEN 'snipers' THEN 'snipers_barracks'
    WHEN 'war_machines' THEN 'war_machines_barracks'
    ELSE 'cargo_barracks'
  END;

  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';

  SELECT COALESCE(MAX(b.level), 0) INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key IN (v_barracks_key,
    CASE v_clean_type WHEN 'infantry' THEN 'guards_barracks' WHEN 'snipers' THEN 'hackers_barracks' WHEN 'war_machines' THEN 'media_barracks' ELSE 'cargo_barracks' END);

  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_effective_hq < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ Lv.% for T%', v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;
  v_train_speed_bps := v_train_speed_bps + (GREATEST(0, v_barracks_lvl) * 200);

  v_total_cash := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_food := v_stats.train_food_cost::bigint * p_quantity;
  v_total_iron := v_stats.train_iron_cost::bigint * p_quantity;
  v_total_oil := v_stats.train_oil_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );

  v_bullion_cost := public.compute_bullion_speedup_cost(v_total_seconds);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_bullion_cost);

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);
  v_bullion := COALESCE(NULLIF(v_profile->>'bullion', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for instant training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for instant training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for instant training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for instant training'; END IF;
  IF v_bullion < v_bullion_cost THEN RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training', v_bullion_cost; END IF;

  IF v_bullion_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'train_units_instant',
      format('ØªØ¬Ù†ÙŠØ¯ ÙÙˆØ±ÙŠ (%s Ã— %s T%s)', p_quantity, v_clean_type, p_tier),
      format('Instant train (%sx %s T%s)', p_quantity, v_clean_type, p_tier),
      v_clean_type || ':T' || p_tier::text
    );
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_total_cash,
      food = food - v_total_food,
      iron = iron - v_total_iron,
      oil = oil - v_total_oil,
      bullion = bullion - v_bullion_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  UPDATE public.player_units
  SET ready_count = ready_count + p_quantity,
      updated_at = v_now
  WHERE user_id = v_user_id AND unit_type = v_clean_type AND tier = p_tier
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    PERFORM public.recalculate_player_power_score(v_user_id);
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', p_quantity,
    'train_seconds', v_total_seconds,
    'bullion_spent', v_bullion_cost,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'train_units_instant', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.train_units_instant(text, int, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.train_units_instant(text, int, int, text, int) TO authenticated;

-- 5. Commander City & Power Details RPC (Images 3-6 stats)
CREATE OR REPLACE FUNCTION public.get_commander_city_details()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_alliance_name text;
  v_alliance_tag text;
  v_alliance_role text;
  v_gear_power bigint := 0;
  v_building_power bigint := 0;
  v_troop_power bigint := 0;
  v_heroes_power bigint := 0;
  v_science_power bigint := 0;
  v_traps_power bigint := 0;
  v_mega_power bigint := 0;
  v_commander_power bigint := 0;
  v_total_power bigint := 0;
  v_troops_in_citadel bigint := 0;
  v_infantry_cnt bigint := 0;
  v_snipers_cnt bigint := 0;
  v_war_machines_cnt bigint := 0;
  v_cargo_cnt bigint := 0;
  v_marching_cnt bigint := 0;
  v_wounded_cnt bigint := 0;
  v_kills_total bigint := 0;
  v_wins_count int := 0;
  v_spy_count int := 0;
  v_losses_total bigint := 0;
  v_healed_total bigint := 0;
  v_strongest_hero_power bigint := 0;
  v_strongest_squad_power bigint := 0;
  v_defense public.player_city_defenses%ROWTYPE;
  v_sci jsonb := '{}'::jsonb;
  v_gear jsonb := '{}'::jsonb;
  v_garrison_hero jsonb := '{}'::jsonb;
  v_max_marches int := 2;
  v_max_heroes int := 2;
  v_food_upkeep bigint := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    PERFORM public.recalculate_player_power_score(v_user_id);
  END IF;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  IF NULLIF(v_profile->>'alliance_id', '') IS NOT NULL
     AND to_regclass('public.alliances') IS NOT NULL THEN
    SELECT a.name, a.tag INTO v_alliance_name, v_alliance_tag
    FROM public.alliances a
    WHERE a.id = (v_profile->>'alliance_id')::uuid
    LIMIT 1;
  END IF;

  IF to_regclass('public.alliance_members') IS NOT NULL THEN
    SELECT m.role INTO v_alliance_role
    FROM public.alliance_members m
    WHERE m.user_id = v_user_id
    LIMIT 1;
  END IF;

  IF to_regprocedure('public.get_player_gear_bonuses(uuid)') IS NOT NULL THEN
    SELECT COALESCE(total_gear_power, 0)::bigint INTO v_gear_power
    FROM public.get_player_gear_bonuses(v_user_id);
  END IF;

  SELECT COALESCE(SUM(b.level * 100), 0)::bigint INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id;

  IF to_regclass('public.player_units') IS NOT NULL THEN
    SELECT
      COALESCE(SUM(u.ready_count + u.sheltered_count), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'infantry' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'snipers' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'war_machines' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'cargo' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(u.marching_count), 0)::bigint,
      COALESCE(SUM(u.wounded_count), 0)::bigint,
      COALESCE(SUM((u.ready_count + u.sheltered_count + u.marching_count) * st.power), 0)::bigint
    INTO
      v_troops_in_citadel,
      v_infantry_cnt, v_snipers_cnt, v_war_machines_cnt, v_cargo_cnt,
      v_marching_cnt, v_wounded_cnt, v_troop_power
    FROM public.player_units u
    CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
    WHERE u.user_id = v_user_id;
  END IF;

  v_food_upkeep := GREATEST(0, ROUND(v_troops_in_citadel * 1.2)::bigint);

  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    SELECT
      COALESCE(SUM((h.level * 45) + (h.stars * 180)), 0)::bigint,
      COALESCE(MAX((h.level * 45) + (h.stars * 180)), 0)::bigint
    INTO v_heroes_power, v_strongest_hero_power
    FROM public.player_heroes h
    WHERE h.user_id = v_user_id AND h.is_unlocked = true;
  END IF;

  IF to_regclass('public.player_research_progress') IS NOT NULL THEN
    SELECT COALESCE(SUM(r.level * 250), 0)::bigint INTO v_science_power
    FROM public.player_research_progress r WHERE r.user_id = v_user_id;
  END IF;
  IF to_regclass('public.player_science_research') IS NOT NULL
     AND to_regclass('public.science_tech_configs') IS NOT NULL THEN
    v_science_power := v_science_power + COALESCE((
      SELECT SUM(r.level * c.power_per_level)::bigint
      FROM public.player_science_research r
      JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
      WHERE r.user_id = v_user_id
    ), 0);
  END IF;

  v_defense := public.ensure_defense_row(v_user_id);
  v_traps_power := COALESCE(
    v_defense.anti_armor_traps + v_defense.anti_sniper_traps + v_defense.anti_infantry_traps,
    0
  )::bigint * 18;

  v_commander_power := COALESCE(NULLIF(v_profile->>'commander_level', '')::bigint, 1) * 250
                     + COALESCE(NULLIF(v_profile->>'vip_level', '')::bigint, 1) * 150;

  v_total_power := GREATEST(
    COALESCE(NULLIF(v_profile->>'power_score', '')::bigint, 0),
    v_gear_power + v_building_power + v_troop_power + v_heroes_power + v_science_power
  );
  v_mega_power := GREATEST(
    0,
    v_total_power - v_gear_power - v_building_power - v_troop_power - v_heroes_power - v_science_power
  );
  v_strongest_squad_power := v_troop_power + v_strongest_hero_power;

  IF to_regclass('public.battle_reports') IS NOT NULL THEN
    SELECT
      COALESCE(SUM(
        CASE WHEN br.report_type = 'defense'
          THEN COALESCE(NULLIF(br.details->'defender_totals'->>'kills', '')::bigint, 0)
          ELSE COALESCE(NULLIF(br.details->'attacker_totals'->>'kills', '')::bigint, 0)
        END
      ), 0)::bigint,
      COUNT(*) FILTER (WHERE br.outcome = 'victory')::int,
      COUNT(*) FILTER (WHERE br.report_type = 'spy')::int,
      COALESCE(SUM(
        CASE WHEN br.report_type = 'defense'
          THEN COALESCE(br.defender_losses, 0)
          ELSE COALESCE(br.attacker_losses, 0)
        END
      ), 0)::bigint
    INTO v_kills_total, v_wins_count, v_spy_count, v_losses_total
    FROM public.battle_reports br
    WHERE br.user_id = v_user_id AND br.deleted_at IS NULL;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
  END IF;
  IF to_regprocedure('public.get_player_combat_gear_bonuses(uuid)') IS NOT NULL THEN
    v_gear := public.get_player_combat_gear_bonuses(v_user_id);
  END IF;
  IF to_regprocedure('public.compute_heroes_combat_bonuses(uuid,jsonb,boolean)') IS NOT NULL THEN
    v_garrison_hero := public.compute_heroes_combat_bonuses(v_user_id, NULL, true);
  END IF;
  IF to_regprocedure('public.compute_player_max_marches(uuid)') IS NOT NULL THEN
    v_max_marches := public.compute_player_max_marches(v_user_id);
  END IF;
  IF to_regprocedure('public.compute_player_max_march_heroes(uuid)') IS NOT NULL THEN
    v_max_heroes := public.compute_player_max_march_heroes(v_user_id);
  END IF;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', v_profile,
    'alliance', jsonb_build_object(
      'name', v_alliance_name,
      'tag', v_alliance_tag,
      'role', v_alliance_role
    ),
    'troops', jsonb_build_object(
      'total_in_citadel', v_troops_in_citadel,
      'infantry', v_infantry_cnt,
      'snipers', v_snipers_cnt,
      'war_machines', v_war_machines_cnt,
      'cargo', v_cargo_cnt,
      'marching', v_marching_cnt,
      'wounded', v_wounded_cnt
    ),
    'power_breakdown', jsonb_build_object(
      'total_power', v_total_power,
      'commander_power', v_commander_power,
      'heroes_power', v_heroes_power,
      'troops_power', v_troop_power,
      'buildings_power', v_building_power,
      'science_power', v_science_power,
      'traps_power', v_traps_power,
      'gear_power', v_gear_power,
      'mega_power', v_mega_power
    ),
    'battle_record', jsonb_build_object(
      'kills_total', v_kills_total,
      'wins_count', v_wins_count,
      'spy_count', v_spy_count,
      'losses_total', v_losses_total,
      'healed_total', v_healed_total,
      'strongest_hero_power', v_strongest_hero_power,
      'strongest_squad_power', v_strongest_squad_power
    ),
    'military_stats', jsonb_build_object(
      'max_marches', v_max_marches,
      'max_march_heroes', v_max_heroes,
      'march_speed_bps', COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0),
      'return_speed_bps', COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0),
      'gather_speed_bps', COALESCE(NULLIF(v_sci->>'sup_gather_speed_bps', '')::int, 0),
      'food_upkeep_per_hour', v_food_upkeep,
      'wall_level', COALESCE(v_defense.wall_level, 1),
      'wall_hp', COALESCE(v_defense.wall_hp, 2000),
      'hospital_capacity', 100 + COALESCE(v_defense.emergency_center_level, 1) * 120,
      'heal_speed_bps', COALESCE(NULLIF(v_sci->>'sup_heal_speed_bps', '')::int, 0),
      'stamina_max', COALESCE(NULLIF(v_profile->>'stamina_max', '')::int, 120),
      'all_attack_bps', COALESCE(NULLIF(v_sci->>'mil_all_attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_gear->>'attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_garrison_hero->>'all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_sci->>'mil_all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_gear->>'defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_garrison_hero->>'all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_gear->>'vitality_bps', '')::int, 0)
                          + COALESCE(NULLIF(v_garrison_hero->>'all_vitality_bps', '')::int, 0)
    ),
    'science_bonuses', v_sci,
    'combat_gear_bonuses', v_gear
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_commander_city_details() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_commander_city_details() TO authenticated;

-- 6. Update get_combat_overview() to include 'camping' marches
CREATE OR REPLACE FUNCTION public.get_combat_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_defense public.player_city_defenses%ROWTYPE;
  v_units jsonb := '[]'::jsonb;
  v_marches jsonb := '[]'::jsonb;
  v_rallies jsonb := '[]'::jsonb;
  v_reports jsonb := '[]'::jsonb;
  v_max_marches int := 2;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.claim_completed_training();
  PERFORM public.claim_completed_healing();
  PERFORM public.resolve_due_marches();
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  v_max_marches := public.compute_player_max_marches(v_user_id);

  SELECT COALESCE(jsonb_agg(to_jsonb(u) ORDER BY u.unit_type, u.tier), '[]'::jsonb)
  INTO v_units
  FROM public.player_units u
  WHERE u.user_id = v_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC), '[]'::jsonb)
  INTO v_marches
  FROM public.world_marches m
  WHERE m.status IN ('marching', 'gathering', 'camping', 'returning')
     OR (m.owner_user_id = v_user_id AND m.created_at >= v_now - interval '24 hours');

  SELECT COALESCE(jsonb_agg(
    to_jsonb(r) || jsonb_build_object(
      'members', COALESCE((
        SELECT jsonb_agg(to_jsonb(rm) ORDER BY rm.joined_at ASC)
        FROM public.world_rally_members rm
        WHERE rm.rally_id = r.id
      ), '[]'::jsonb)
    )
    ORDER BY r.created_at DESC
  ), '[]'::jsonb)
  INTO v_rallies
  FROM public.world_rallies r
  WHERE r.status IN ('preparing', 'marching');

  SELECT COALESCE(jsonb_agg(to_jsonb(br) ORDER BY br.created_at DESC), '[]'::jsonb)
  INTO v_reports
  FROM (
    SELECT * FROM public.battle_reports
    WHERE user_id = v_user_id AND deleted_at IS NULL
    ORDER BY created_at DESC
    LIMIT 40
  ) br;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', jsonb_set(v_profile, '{hq_level}', to_jsonb(v_effective_hq), true),
    'defense', to_jsonb(v_defense),
    'units', v_units,
    'marches', v_marches,
    'rallies', v_rallies,
    'reports', v_reports,
    'max_marches', v_max_marches
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_combat_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_combat_overview() TO authenticated;

-- 7. Update dispatch_world_march to support 'camp' onto empty tiles + include 'camping' in busy checks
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
  v_has_target boolean := false;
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
  IF v_clean_type NOT IN ('spy', 'attack', 'gather', 'camp') THEN RAISE EXCEPTION 'Invalid march type'; END IF;

  IF p_target_x < 0 OR p_target_x > 199 OR p_target_y < 0 OR p_target_y > 199 THEN
    RAISE EXCEPTION 'INVALID_COORDS:Target coordinate out of map bounds';
  END IF;

  SELECT m.response INTO v_existing FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  IF p_hero_keys IS NOT NULL AND jsonb_typeof(p_hero_keys) = 'array' THEN
    FOR v_hkey IN SELECT jsonb_array_elements_text(p_hero_keys) LOOP
      v_hkey := public._normalize_hero_key(v_hkey);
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
        AND m.status IN ('marching', 'gathering', 'camping', 'returning')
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

  v_owner_name := COALESCE(NULLIF(v_profile->>'company_name', ''), NULLIF(v_profile->>'display_name', ''), 'Ø´Ø±ÙƒØ© Ù†Ø§Ø´Ø¦Ø©');

  SELECT COUNT(*)::int INTO v_active_count
  FROM public.world_marches
  WHERE owner_user_id = v_user_id
    AND status IN ('marching', 'gathering', 'camping', 'returning');

  v_max_marches := public.compute_player_max_marches(v_user_id);
  IF v_active_count >= v_max_marches THEN
    RAISE EXCEPTION 'MAX_MARCHES_REACHED:Maximum active marches reached (%)', v_max_marches;
  END IF;

  SELECT * INTO v_target FROM public.world_map_tiles t WHERE t.x = p_target_x AND t.y = p_target_y;
  v_has_target := FOUND;

  IF v_clean_type = 'camp' THEN
    IF p_target_x BETWEEN 99 AND 101 AND p_target_y BETWEEN 99 AND 101 THEN
      RAISE EXCEPTION 'CAPITAL_PLAZA_BLOCKED:Ù„Ø§ ÙŠÙ…ÙƒÙ† Ø§Ù„ØªØ®ÙŠÙŠÙ… Ø¯Ø§Ø®Ù„ Ø³Ø§Ø­Ø© Ø§Ù„Ø¨ÙˆØ±ØµØ© Ø§Ù„Ø¹Ø§Ù„Ù…ÙŠØ©.';
    END IF;
    IF v_has_target THEN
      RAISE EXCEPTION 'TILE_OCCUPIED:Ù„Ø§ ÙŠÙ…ÙƒÙ† Ø§Ù„ØªØ®ÙŠÙŠÙ… Ø¹Ù„Ù‰ Ù…ÙˆÙ‚Ø¹ Ù…Ø´ØºÙˆÙ„ (%).', v_target.tile_type;
    END IF;
  ELSE
    IF NOT v_has_target THEN RAISE EXCEPTION 'Target coordinate has no active node'; END IF;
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
  END IF;

  IF v_clean_type = 'attack' AND v_has_target AND v_target.tile_type = 'rebel_camp' THEN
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

  IF v_clean_type IN ('spy', 'attack') AND v_has_target AND v_target.tile_type NOT IN ('rebel_camp', 'pve_firm') THEN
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
  v_speed_per_tile := CASE v_clean_type WHEN 'spy' THEN 3 WHEN 'attack' THEN 6 WHEN 'camp' THEN 6 ELSE 7 END;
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
    CASE WHEN v_clean_type = 'camp' THEN format('Ù…Ø¹Ø³ÙƒØ± Ù…Ø¤Ù‚Øª (%s, %s)', p_target_x, p_target_y)
         ELSE COALESCE(v_target.owner_name, v_target.tile_type) END,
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

REVOKE ALL ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) TO authenticated;

-- 8. Update recall_world_march to support recalling 'camping' troops and clearing camp tile
CREATE OR REPLACE FUNCTION public.recall_world_march(
  p_march_id uuid,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_existing jsonb;
  v_march public.world_marches%ROWTYPE;
  v_target public.world_map_tiles%ROWTYPE;
  v_sci jsonb;
  v_return_speed_bps int := 0;
  v_march_speed_bps int := 0;
  v_elapsed_secs int := 5;
  v_return_secs int := 10;
  v_gathered bigint := 0;
  v_loot_cash bigint := 0;
  v_loot_food bigint := 0;
  v_loot_iron bigint := 0;
  v_loot_oil bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  SELECT * INTO v_march
  FROM public.world_marches
  WHERE id = p_march_id
    AND owner_user_id = v_user_id
    AND status IN ('marching', 'gathering', 'camping')
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MARCH_NOT_RECALLABLE:March is already returning or completed';
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0);
  v_return_speed_bps := COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0);

  IF v_march.status = 'marching' THEN
    v_elapsed_secs := GREATEST(3, CEIL(EXTRACT(EPOCH FROM (v_now - v_march.departed_at)))::int);
    v_return_secs := GREATEST(3, LEAST(600, ROUND(v_elapsed_secs::numeric / (1.0 + (v_return_speed_bps::numeric / 10000.0)))::int));

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs)
    WHERE id = v_march.id
    RETURNING * INTO v_march;

  ELSIF v_march.status = 'camping' THEN
    DELETE FROM public.world_map_tiles
    WHERE x = v_march.target_x
      AND y = v_march.target_y
      AND tile_type = 'camp'
      AND (occupying_march_id = v_march.id OR occupying_march_id IS NULL);

    v_return_secs := GREATEST(5, LEAST(600, ROUND(
      (GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2))) * 6)
      / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0))
    )::int));

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs)
    WHERE id = v_march.id
    RETURNING * INTO v_march;

  ELSE
    SELECT * INTO v_target
    FROM public.world_map_tiles
    WHERE x = v_march.target_x AND y = v_march.target_y
    FOR UPDATE;

    v_elapsed_secs := GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - COALESCE(v_march.gathering_started_at, v_now))))::int);
    v_gathered := LEAST(
      GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
      GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)),
      GREATEST(0::bigint, FLOOR(v_elapsed_secs::numeric * COALESCE(v_march.gather_rate_per_sec, 0))::bigint)
    );

    IF FOUND THEN
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gathered),
          occupying_march_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_march_id END,
          occupying_user_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_user_id END,
          occupying_owner_name = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_owner_name END,
          occupying_alliance_tag = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_alliance_tag END,
          occupying_ends_at = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_ends_at END,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF v_target.tile_type = 'farmland' THEN v_loot_food := v_gathered;
      ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_gathered;
      ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_gathered;
      ELSE v_loot_cash := v_gathered;
      END IF;
    END IF;

    v_return_secs := GREATEST(5, LEAST(600, ROUND(
      (GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2))) * 7)
      / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0))
    )::int));

    IF v_gathered > 0 THEN
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil, details
      )
      VALUES (
        v_march.owner_user_id, 'gather',
        'ØªÙ‚Ø±ÙŠØ± Ø§Ø³ØªØ®Ø±Ø§Ø¬ Ù…Ø¨ÙƒØ±: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'gathered',
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        jsonb_build_object(
          'kingdom_code', 'K1',
          'recalled_early', true,
          'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
          'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
          'tile_type', COALESCE(v_target.tile_type, 'oil_well'),
          'tile_level', COALESCE(v_target.level, 1)
        )
      );
    END IF;

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs),
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil
    WHERE id = v_march.id
    RETURNING * INTO v_march;
  END IF;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_march), 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'recall_world_march', v_result)
  ON CONFLICT (idempotency_key) DO NOTHING;
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.recall_world_march(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recall_world_march(uuid, uuid) TO authenticated;

-- 9. Update resolve_due_marches to handle 'camp' arrival & PvP attacks against 'camp' tiles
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
  v_has_target boolean := false;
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
  v_camp_troops_cnt int := 0;
  v_camp_power bigint := 0;
  v_def_dominant_type text := 'infantry';
  v_att_dominant_type text := 'infantry';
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
  v_att_avg_spd double precision := 18;
  v_def_avg_spd double precision := 16;
  v_att_avg_eva double precision := 12;
  v_def_avg_eva double precision := 10;
  v_att_atk_vs_def double precision := 1.0;
  v_def_atk_vs_def double precision := 1.0;
  v_def_dodge_pct double precision := 0.0;
  v_att_dodge_pct double precision := 0.0;
  v_att_first_mult double precision := 1.0;
  v_def_first_mult double precision := 1.0;
  v_first_strike_side text := 'attacker';
  v_att_volley numeric := 0;
  v_def_volley numeric := 0;
  v_att_squads jsonb;
  v_def_squads jsonb;
  v_att_classes jsonb;
  v_def_classes jsonb;
  v_att_cls_sent int[];
  v_att_cls_surv int[];
  v_att_cls_wounded int[];
  v_att_cls_dead int[];
  v_def_cls_sent int[];
  v_def_cls_surv int[];
  v_def_cls_wounded int[];
  v_def_cls_dead int[];
  v_cls_names text[] := ARRAY['infantry', 'snipers', 'war_machines', 'cargo'];
  v_cls_idx int;
  v_hero_meta jsonb;
  v_sq_obj jsonb;
  v_hkey text;
  v_hero_xp_gain bigint := 0;
  v_att_buffs jsonb;
  v_def_buffs jsonb;
  v_details jsonb;
  v_def_details jsonb;
  v_rebel_rewards jsonb;
  v_drop_crystal text;
  v_crystal_keys text[] := ARRAY['crystal_red_lv1', 'crystal_blue_lv1', 'crystal_green_lv1', 'crystal_purple_lv1'];
  v_xp_gain bigint := 0;
  v_new_xp bigint := 0;
  v_new_cmd_lvl int := 1;
  v_alliance_tag text;
  v_resolved_count int := 0;
BEGIN
  -- 1. Transition due rallies into marches
  FOR v_rally IN
    SELECT * FROM public.world_rallies
    WHERE status = 'preparing' AND prep_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    SELECT COALESCE(jsonb_agg(e), '[]'::jsonb) INTO v_merged_units
    FROM public.world_rally_members rm
    CROSS JOIN LATERAL jsonb_array_elements(rm.units) AS e
    WHERE rm.rally_id = v_rally.id;

    SELECT to_jsonb(p) INTO v_leader_profile
    FROM public.player_profiles p
    WHERE p.id = v_rally.leader_user_id OR p.user_id = v_rally.leader_user_id
    LIMIT 1;
    v_ox := COALESCE(NULLIF(v_leader_profile->>'map_x', '')::int, 100);
    v_oy := COALESCE(NULLIF(v_leader_profile->>'map_y', '')::int, 100);
    v_dist := GREATEST(1.0, sqrt(power(v_rally.target_x - v_ox, 2) + power(v_rally.target_y - v_oy, 2)));
    v_travel_secs := GREATEST(5, LEAST(600, ROUND(v_dist * 6)::int));

    INSERT INTO public.world_marches (
      idempotency_key, owner_user_id, owner_name, march_type,
      origin_x, origin_y, target_x, target_y, target_label,
      units, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, v_now,
      v_now + make_interval(secs => v_travel_secs),
      v_now + make_interval(secs => v_travel_secs * 2),
      'marching', v_rally.id
    );

    UPDATE public.world_rallies SET status = 'marching' WHERE id = v_rally.id;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 2A. Finish due 'gathering' marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'gathering' AND gathering_ends_at IS NOT NULL AND gathering_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
    SELECT * INTO v_target FROM public.world_map_tiles WHERE x = v_march.target_x AND y = v_march.target_y FOR UPDATE;

    IF FOUND THEN
      v_gather_amt := LEAST(
        GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
        GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0))
      );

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
      'ØªÙ‚Ø±ÙŠØ± Ø§Ø³ØªØ®Ø±Ø§Ø¬ Ù…ÙˆØ§Ø±Ø¯: ' || v_march.target_label,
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
    v_att_max_cnt := -1; v_att_dominant_type := 'infantry';
    v_def_max_cnt := -1; v_def_dominant_type := 'infantry';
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
    v_has_target := FOUND;

    -- Camp (Occupy empty tile) branch -> set up camp banner on empty tile
    IF v_march.march_type = 'camp' THEN
      IF v_has_target OR (v_march.target_x BETWEEN 99 AND 101 AND v_march.target_y BETWEEN 99 AND 101) THEN
        v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
        v_return_secs := GREATEST(5, LEAST(600, ROUND(v_dist * 6)::int));
        UPDATE public.world_marches
        SET status = 'returning',
            arrives_at = v_now,
            returns_at = v_now + make_interval(secs => v_return_secs)
        WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_camp_troops_cnt := 0;
      v_camp_power := 0;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units) LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt > 0 THEN
          SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
          v_camp_troops_cnt := v_camp_troops_cnt + v_cnt;
          v_camp_power := v_camp_power + (v_st.power::bigint * v_cnt);
        END IF;
      END LOOP;

      v_alliance_tag := NULL;
      IF NULLIF(v_att_profile->>'alliance_id', '') IS NOT NULL AND to_regclass('public.alliances') IS NOT NULL THEN
        EXECUTE 'SELECT a.tag FROM public.alliances a WHERE a.id = $1 LIMIT 1'
          INTO v_alliance_tag USING (v_att_profile->>'alliance_id')::uuid;
      END IF;

      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level,
        owner_user_id, owner_name, owner_power, alliance_tag,
        occupying_march_id, occupying_user_id, occupying_owner_name, occupying_alliance_tag,
        occupying_ends_at, metadata
      )
      VALUES (
        v_march.target_x, v_march.target_y, 'camp', 1,
        v_march.owner_user_id, v_march.owner_name, v_camp_power, v_alliance_tag,
        v_march.id, v_march.owner_user_id, v_march.owner_name, v_alliance_tag,
        NULL, jsonb_build_object('troops_count', v_camp_troops_cnt, 'started_at', v_now)
      );

      UPDATE public.world_marches
      SET status = 'camping',
          arrives_at = v_now
      WHERE id = v_march.id;

      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Spy march branch
    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0; v_def_food := 0; v_def_iron := 0; v_def_oil := 0;
      v_def_storage_lvl := 0;

      IF v_has_target AND v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
        SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
        FROM public.player_buildings b
        WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);
        IF v_target.tile_type = 'player_hq' THEN
          v_def_cash := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0) - v_caps.safe_cash);
          v_def_food := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0) - v_caps.safe_food);
          v_def_iron := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0) - v_caps.safe_iron);
          v_def_oil := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0) - v_caps.safe_oil);
        END IF;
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
        'ØªÙ‚Ø±ÙŠØ± Ø§Ø³ØªØ·Ù„Ø§Ø¹: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'intel',
        jsonb_build_object(
          'kingdom_code', 'K1',
          'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
          'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
          'tile_type', COALESCE(v_target.tile_type, 'empty'),
          'level', COALESCE(v_target.level, 1),
          'camp_troops', COALESCE(NULLIF(v_target.metadata->>'troops_count', '')::int, 0),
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
          'traps_total', COALESCE(v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps, 0)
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
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + (COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_load_bps', '')::int, 0))::numeric / 10000.0))::bigint;
      END LOOP;

      IF NOT v_has_target OR (v_target.occupying_user_id IS NOT NULL AND v_target.occupying_user_id <> v_march.owner_user_id
         AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now)) THEN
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
    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;
      v_def_gear := public.get_player_combat_gear_bonuses(v_target.owner_user_id);
      v_def_hero := public.compute_heroes_combat_bonuses(v_target.owner_user_id, NULL, true);
    ELSIF v_has_target
          AND v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant', 'camp')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      SELECT * INTO v_occ_march
      FROM public.world_marches
      WHERE id = v_target.occupying_march_id
        AND status IN ('gathering', 'camping')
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

    -- Compute attacker 5-stat totals
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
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

    -- Case 1: PvP HQ Attack
    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);

      FOR v_def_stack IN SELECT u.unit_type, u.tier, u.ready_count FROM public.player_units u WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0 LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_def_sent := v_def_sent + v_def_stack.ready_count;
        IF v_def_stack.ready_count > v_def_max_cnt THEN v_def_max_cnt := v_def_stack.ready_count; v_def_dominant_type := v_def_stack.unit_type; END IF;
        v_def_power := v_def_power + (v_st.power::numeric * v_def_stack.ready_count);

        DECLARE
          v_d_atk_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_attack_bps'), '')::int, 0);
          v_d_def_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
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
          v_d_vit_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_vitality_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_d_spd_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_d_eva_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_atk_bps::numeric / 10000.0);
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_def_bps::numeric / 10000.0);
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_vit_bps::numeric / 10000.0);
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_d_spd_bps::numeric / 10000.0);
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_d_eva_bps::numeric / 10000.0);
        END;
      END LOOP;

      v_def_eff_def := v_def_eff_def + (v_def_defense.wall_level * 220)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)::numeric / 10000.0) / (1.0 + CASE WHEN v_att_sent > 0 THEN (v_att_siege_share / v_att_sent) * 0.45 ELSE 0.0 END);
      v_def_eff_vit := v_def_eff_vit + (v_def_defense.wall_level * 480)::numeric;

      v_trap_power := ((v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps) * 28)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'def_traps_power_bps', '')::int, 0)::numeric / 10000.0);
      v_traps_triggered := LEAST(
        v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps,
        GREATEST(0, (v_att_sent / 4))
      );

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 10.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, ((v_def_eff_atk::double precision + v_trap_power::double precision) / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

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
        (v_def_defense.anti_armor_traps - FLOOR(v_def_defense.anti_armor_traps * 0.8)::int)
        + (v_def_defense.anti_sniper_traps - FLOOR(v_def_defense.anti_sniper_traps * 0.8)::int)
        + (v_def_defense.anti_infantry_traps - FLOOR(v_def_defense.anti_infantry_traps * 0.8)::int);

      UPDATE public.player_city_defenses
      SET anti_armor_traps = FLOOR(anti_armor_traps * 0.8)::int,
          anti_sniper_traps = FLOOR(anti_sniper_traps * 0.8)::int,
          anti_infantry_traps = FLOOR(anti_infantry_traps * 0.8)::int,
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
        v_cls_idx := CASE v_def_stack.unit_type WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;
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

    -- Case 2: Occupied Resource Tile or Player Camp PvP Field Battle
    ELSIF v_has_target
          AND v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant', 'camp')
          AND v_occ_march.id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_occ_march.owner_user_id OR p.user_id = v_occ_march.owner_user_id LIMIT 1;

      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
      LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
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
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_cls_idx := CASE v_ut WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;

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
        IF v_target.tile_type = 'camp' THEN
          DELETE FROM public.world_map_tiles WHERE x = v_target.x AND y = v_target.y AND tile_type = 'camp';
          v_return_secs := GREATEST(5, LEAST(600, ROUND((GREATEST(1.0, sqrt(power(v_occ_march.target_x - v_occ_march.origin_x, 2) + power(v_occ_march.target_y - v_occ_march.origin_y, 2))) * 6) / (1.0 + ((COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
          IF v_def_survived > 0 THEN
            UPDATE public.world_marches
            SET status = 'returning',
                arrives_at = v_now,
                returns_at = v_now + make_interval(secs => v_return_secs),
                units = v_def_surviving
            WHERE id = v_occ_march.id;
          ELSE
            UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
          END IF;
        ELSE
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
        END IF;
      ELSE
        IF v_def_survived > 0 THEN
          UPDATE public.world_marches SET units = v_def_surviving WHERE id = v_occ_march.id;
          IF v_target.tile_type = 'camp' THEN
            UPDATE public.world_map_tiles
            SET owner_power = GREATEST(0, ROUND(v_def_power)::bigint - v_def_power_lost),
                metadata = COALESCE(metadata, '{}'::jsonb) || jsonb_build_object('troops_count', v_def_survived),
                updated_at = v_now
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
        ELSE
          IF v_target.tile_type = 'camp' THEN
            DELETE FROM public.world_map_tiles WHERE x = v_target.x AND y = v_target.y AND tile_type = 'camp';
          ELSE
            UPDATE public.world_map_tiles
            SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
          UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
        END IF;
      END IF;

    -- Case 3: NPC Rebel Camp Lv.1-30 / PvE Firm / Global Exchange / Unoccupied Tile
    ELSE
      v_def_power := CASE
        WHEN NOT v_has_target THEN 200
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        WHEN v_target.tile_type = 'rebel_camp' THEN GREATEST(400, (250 * v_target.level + 95 * v_target.level * v_target.level))
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;
      v_def_eff_atk := v_def_power * 0.55;
      v_def_eff_def := v_def_power * 0.65;
      v_def_eff_vit := v_def_power * 1.40;
      v_def_sent := GREATEST(10, (v_def_power / 12)::int);
      v_def_avg_spd := CASE WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN (14.0 + v_target.level * 0.4) ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN (8.0 + v_target.level * 0.3) ELSE 10.0 END;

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

        IF v_has_target AND v_target.tile_type = 'rebel_camp' THEN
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

          IF v_march.hero_keys IS NOT NULL AND jsonb_typeof(v_march.hero_keys) = 'array' THEN
            FOR v_hkey IN SELECT jsonb_array_elements_text(v_march.hero_keys) LOOP
              PERFORM public.award_hero_xp_locked(v_march.owner_user_id, public._normalize_hero_key(v_hkey), v_hero_xp_gain);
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
        ELSIF v_has_target THEN
          v_gather_amt := LEAST(v_att_load, (v_target.level::bigint * 2500));
          v_loot_cash := FLOOR(v_gather_amt::numeric * 0.50::numeric)::bigint;
          v_loot_food := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_iron := FLOOR(v_gather_amt::numeric * 0.15::numeric)::bigint;
          v_loot_oil := GREATEST(0::bigint, v_gather_amt - v_loot_cash - v_loot_food - v_loot_iron);
          IF v_target.tile_type = 'global_exchange' THEN
            UPDATE public.world_map_tiles
            SET owner_user_id = v_march.owner_user_id, owner_name = v_march.owner_name,
                occupant_title = 'Ù…Ù„Ùƒ Ø§Ù„Ù…Ø§Ù„', updated_at = v_now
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
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_cls_idx := CASE v_ut WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;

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
      'all_evasion_bps', COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0)
    );

    v_def_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0)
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

    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_details := v_details || jsonb_build_object('viewer_side', 'defender');
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil,
        attacker_losses, defender_losses, traps_triggered, details
      )
      VALUES (
        v_target.owner_user_id, 'defense',
        'ØªÙ‚Ø±ÙŠØ± Ø¯ÙØ§Ø¹ Ø¹Ù† Ø§Ù„Ù…Ù‚Ø± Ø¶Ø¯ ' || v_march.owner_name,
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
        CASE WHEN v_has_target AND v_target.tile_type = 'camp'
             THEN 'Ø¯ÙØ§Ø¹ Ø¹Ù† Ø§Ù„Ù…Ø¹Ø³ÙƒØ± Ø§Ù„Ù…Ø¤Ù‚Øª Ø¶Ø¯ ' || v_march.owner_name
             ELSE 'Ø¯ÙØ§Ø¹ Ø¹Ù† Ù†Ù‚Ø·Ø© Ø§Ù„Ø¬Ù…Ø¹ Ø¶Ø¯ ' || v_march.owner_name END,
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
        WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN 'ØªÙ‚Ø±ÙŠØ± Ù…Ø¹Ø±ÙƒØ© Ù…ØªÙ…Ø±Ø¯ÙŠÙ† Lv.' || v_target.level::text
        WHEN v_has_target AND v_target.tile_type = 'camp' THEN 'ØªÙ‚Ø±ÙŠØ± Ù‡Ø¬ÙˆÙ… Ø¹Ù„Ù‰ Ù…Ø¹Ø³ÙƒØ±: ' || COALESCE(v_occ_march.owner_name, v_march.target_label)
        WHEN v_march.march_type = 'rally' THEN 'ØªÙ‚Ø±ÙŠØ± Ø­Ø´Ø¯: ' || v_march.target_label
        ELSE 'ØªÙ‚Ø±ÙŠØ± Ù‡Ø¬ÙˆÙ…: ' || v_march.target_label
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
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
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

REVOKE ALL ON FUNCTION public.resolve_due_marches() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;

-- ============================================================================
-- Step 6.10: Strict Barracks Level Unit Tier Gating (T1-T10)
-- ============================================================================
CREATE OR REPLACE FUNCTION public.train_units(
  p_unit_type text,
  p_tier int,
  p_quantity int,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_existing_idem jsonb;
  v_profile jsonb;
  v_barracks_key text;
  v_legacy_barracks_key text;
  v_barracks_lvl int := 0;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') THEN RAISE EXCEPTION 'Invalid unit type'; END IF;
  IF p_tier < 1 OR p_tier > 10 THEN RAISE EXCEPTION 'Unit tier must be between 1 and 10'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN RAISE EXCEPTION 'Quantity must be between 1 and 500'; END IF;

  SELECT m.response INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'infantry_barracks'
    WHEN 'snipers' THEN 'snipers_barracks'
    WHEN 'war_machines' THEN 'war_machines_barracks'
    ELSE 'cargo_barracks'
  END;
  v_legacy_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'guards_barracks'
    WHEN 'snipers' THEN 'hackers_barracks'
    WHEN 'war_machines' THEN 'media_barracks'
    ELSE 'cargo_barracks'
  END;

  SELECT COALESCE(MAX(b.level), 0) INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id
    AND b.building_key IN (v_barracks_key, v_legacy_barracks_key);

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_barracks_lvl < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'BARRACKS_TOO_LOW:Requires % Lv.% for T%', v_barracks_key, v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;
  v_train_speed_bps := v_train_speed_bps + (GREATEST(0, v_barracks_lvl) * 200);

  v_total_cash := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_food := v_stats.train_food_cost::bigint * p_quantity;
  v_total_iron := v_stats.train_iron_cost::bigint * p_quantity;
  v_total_oil := v_stats.train_oil_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for unit training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for unit training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for unit training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for unit training'; END IF;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units
    SET ready_count = ready_count + training_count, training_count = 0, training_ends_at = NULL
    WHERE id = v_unit.id;
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash - v_total_cash,
    food = food - v_total_food,
    iron = iron - v_total_iron,
    oil = oil - v_total_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_units
  SET training_count = p_quantity,
      training_ends_at = v_now + make_interval(secs => v_total_seconds),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'barracks_level', v_barracks_lvl,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.train_units_instant(
  p_unit_type text,
  p_tier int,
  p_quantity int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile jsonb;
  v_barracks_key text;
  v_legacy_barracks_key text;
  v_barracks_lvl int := 0;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_bullion bigint := 0;
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_bullion_cost int := 0;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') THEN
    RAISE EXCEPTION 'Invalid unit type';
  END IF;
  IF p_tier IS NULL OR p_tier < 1 OR p_tier > 10 THEN
    RAISE EXCEPTION 'Unit tier must be between 1 and 10';
  END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN
    RAISE EXCEPTION 'Quantity must be between 1 and 500';
  END IF;

  IF p_idempotency_key IS NOT NULL
     AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'infantry_barracks'
    WHEN 'snipers' THEN 'snipers_barracks'
    WHEN 'war_machines' THEN 'war_machines_barracks'
    ELSE 'cargo_barracks'
  END;
  v_legacy_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'guards_barracks'
    WHEN 'snipers' THEN 'hackers_barracks'
    WHEN 'war_machines' THEN 'media_barracks'
    ELSE 'cargo_barracks'
  END;

  SELECT COALESCE(MAX(b.level), 0) INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key IN (v_barracks_key, v_legacy_barracks_key);

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_barracks_lvl < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'BARRACKS_TOO_LOW:Requires % Lv.% for T%', v_barracks_key, v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;
  v_train_speed_bps := v_train_speed_bps + (GREATEST(0, v_barracks_lvl) * 200);

  v_total_cash := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_food := v_stats.train_food_cost::bigint * p_quantity;
  v_total_iron := v_stats.train_iron_cost::bigint * p_quantity;
  v_total_oil := v_stats.train_oil_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );

  v_bullion_cost := public.compute_bullion_speedup_cost(v_total_seconds);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_bullion_cost);

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);
  v_bullion := COALESCE(NULLIF(v_profile->>'bullion', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for instant training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for instant training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for instant training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for instant training'; END IF;
  IF v_bullion < v_bullion_cost THEN RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training', v_bullion_cost; END IF;

  IF v_bullion_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'train_units_instant',
      format('تجنيد فوري (%s × %s T%s)', p_quantity, v_clean_type, p_tier),
      format('Instant train (%sx %s T%s)', p_quantity, v_clean_type, p_tier),
      v_clean_type || ':T' || p_tier::text
    );
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_total_cash,
      food = food - v_total_food,
      iron = iron - v_total_iron,
      oil = oil - v_total_oil,
      bullion = bullion - v_bullion_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  UPDATE public.player_units
  SET ready_count = ready_count + p_quantity,
      updated_at = v_now
  WHERE user_id = v_user_id AND unit_type = v_clean_type AND tier = p_tier
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    PERFORM public.recalculate_player_power_score(v_user_id);
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'barracks_level', v_barracks_lvl,
    'completed_count', p_quantity,
    'train_seconds', v_total_seconds,
    'bullion_spent', v_bullion_cost,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'train_units_instant', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.train_units_instant(text, int, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.train_units_instant(text, int, int, text, int) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ============================================================================
-- BEGIN SECTION: 20261213_step6_20_hero_tavern_100pct_science_cleanup.sql
-- ============================================================================
-- ============================================================================
-- Step 6.20: Hero Recruitment Base (1x/10x Keys & 1000/9000 Bullion) +
--            +100% Max Military Research Scaling + Building Cleanup Metadata
-- ============================================================================

-- 1. Update Hero Recruitment Key metadata in bag_item_catalog
UPDATE public.bag_item_catalog
SET
  name_ar = 'مفتاح تجنيد الأبطال',
  name_en = 'Hero Recruitment Key',
  description_ar = 'يُستخدم في قاعدة تجنيد الأبطال لسحب أبطال كاملين أو شظايا أبطال (يُمنح في الفعاليات والمكافآت).',
  description_en = 'Used in the Hero Recruitment Base to draw full heroes or hero shards (earned from events and rewards).'
WHERE item_key = 'hero_recruit_ticket';

-- 2. Upgrade summon_hero_box to support 1x & 10x draws (Free Daily 24h, Keys, 1000/9000 Bullion)
CREATE OR REPLACE FUNCTION public.summon_hero_box(
  p_mode text DEFAULT 'free_daily',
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
  v_mode text := lower(trim(COALESCE(p_mode, 'free_daily')));
  v_existing jsonb;
  v_profile public.player_profiles%ROWTYPE;
  v_ticket_qty int := 0;
  v_draw_count int := 1;
  v_bullion_cost int := 0;
  v_ticket_cost int := 0;
  v_hero_count int := 0;
  v_unlocked_count int := 0;
  v_i int := 0;
  v_roll int := 0;
  v_picked_hero public.hero_configs%ROWTYPE;
  v_player_hero public.player_heroes%ROWTYPE;
  v_unlock_chance int := 25;
  v_unlocked_this boolean := false;
  v_any_unlocked boolean := false;
  v_shards_this int := 0;
  v_generic_this int := 0;
  v_small_this int := 0;
  v_large_this int := 0;
  v_total_hero_shards int := 0;
  v_total_generic_shards int := 0;
  v_total_small_books int := 0;
  v_total_large_books int := 0;
  v_featured_hero_key text := 'hero_infantry_tariq';
  v_featured_name_ar text := '';
  v_featured_name_en text := '';
  v_draws jsonb := '[]'::jsonb;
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

  IF v_mode NOT IN ('free_daily', 'ticket', 'bullion', 'ticket_10', 'bullion_10') THEN
    RAISE EXCEPTION 'INVALID_SUMMON_MODE:Unsupported summon mode %', v_mode;
  END IF;

  IF v_mode IN ('ticket_10', 'bullion_10') THEN
    v_draw_count := 10;
  ELSE
    v_draw_count := 1;
  END IF;

  IF v_mode = 'bullion' THEN
    v_bullion_cost := 1000;
  ELSIF v_mode = 'bullion_10' THEN
    v_bullion_cost := 9000;
  ELSIF v_mode = 'ticket' THEN
    v_ticket_cost := 1;
  ELSIF v_mode = 'ticket_10' THEN
    v_ticket_cost := 10;
  END IF;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_profile
  FROM public.player_profiles
  WHERE id = v_user_id OR user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'PLAYER_NOT_FOUND:Player profile missing';
  END IF;

  IF v_mode = 'free_daily' THEN
    IF v_profile.last_free_hero_summon_at IS NOT NULL
       AND v_now < (v_profile.last_free_hero_summon_at + interval '24 hours') THEN
      RAISE EXCEPTION 'FREE_SUMMON_COOLDOWN:Free daily summon is on cooldown';
    END IF;
    UPDATE public.player_profiles
    SET last_free_hero_summon_at = v_now,
        updated_at = v_now
    WHERE id = v_profile.id;
  ELSIF v_ticket_cost > 0 THEN
    SELECT COALESCE(b.quantity, 0)::int INTO v_ticket_qty
    FROM public.player_bag_items b
    WHERE b.user_id = v_user_id AND b.item_key = 'hero_recruit_ticket'
    FOR UPDATE;
    IF COALESCE(v_ticket_qty, 0) < v_ticket_cost THEN
      RAISE EXCEPTION 'INSUFFICIENT_TICKETS:You need at least % Hero Recruitment Keys', v_ticket_cost;
    END IF;
    UPDATE public.player_bag_items
    SET quantity = quantity - v_ticket_cost,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = 'hero_recruit_ticket';
  ELSIF v_bullion_cost > 0 THEN
    IF COALESCE(v_profile.bullion, 0) < v_bullion_cost THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:Need % Bullion for Hero Recruitment', v_bullion_cost;
    END IF;
    UPDATE public.player_profiles
    SET bullion = bullion - v_bullion_cost,
        updated_at = v_now
    WHERE id = v_profile.id;
  END IF;

  SELECT COUNT(*)::int INTO v_hero_count FROM public.hero_configs;

  FOR v_i IN 1..v_draw_count LOOP
    v_unlocked_this := false;
    v_shards_this := 0;
    v_generic_this := 0;
    v_small_this := 0;
    v_large_this := 0;
    v_picked_hero := NULL;

    v_roll := abs(hashtext(
      v_user_id::text || '|' || clock_timestamp()::text || '|' ||
      COALESCE(p_idempotency_key::text, '') || '|' || v_i::text
    )) % 10000;

    SELECT COUNT(*)::int INTO v_unlocked_count
    FROM public.player_heroes
    WHERE user_id = v_user_id AND is_unlocked = true;

    -- Prefer locked heroes on paid/key rolls or guaranteed 10th slot
    IF v_unlocked_count < v_hero_count AND (
      (v_roll % 100) < 65
      OR v_mode IN ('bullion', 'bullion_10')
      OR (v_draw_count = 10 AND v_i = 10 AND NOT v_any_unlocked)
    ) THEN
      SELECT c.* INTO v_picked_hero
      FROM public.hero_configs c
      JOIN public.player_heroes h ON h.hero_key = c.hero_key AND h.user_id = v_user_id
      WHERE h.is_unlocked = false
      ORDER BY ((abs(hashtext(c.hero_key || clock_timestamp()::text || v_i::text)) % 1000)) ASC
      LIMIT 1;
    END IF;

    IF v_picked_hero.hero_key IS NULL THEN
      SELECT c.* INTO v_picked_hero
      FROM public.hero_configs c
      ORDER BY c.sort_order ASC
      OFFSET (v_roll % GREATEST(1, v_hero_count))
      LIMIT 1;
    END IF;

    SELECT * INTO v_player_hero
    FROM public.player_heroes
    WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key
    FOR UPDATE;

    v_unlock_chance := CASE v_mode
      WHEN 'bullion_10' THEN 35
      WHEN 'bullion' THEN 35
      WHEN 'ticket_10' THEN 25
      WHEN 'ticket' THEN 25
      ELSE 15
    END;
    IF v_unlocked_count <= 2 THEN
      v_unlock_chance := v_unlock_chance + 20;
    END IF;

    -- 10x guarantee: if no hero unlocked yet by the 10th pull, guarantee unlock (if any locked) or +10 shards
    IF v_draw_count = 10 AND v_i = 10 AND NOT v_any_unlocked THEN
      IF NOT v_player_hero.is_unlocked THEN
        v_unlocked_this := true;
        v_shards_this := 3;
        UPDATE public.player_heroes
        SET is_unlocked = true,
            shards = shards + v_shards_this,
            updated_at = v_now
        WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
      ELSE
        v_shards_this := 10;
        UPDATE public.player_heroes
        SET shards = shards + v_shards_this,
            updated_at = v_now
        WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
      END IF;
    ELSIF NOT v_player_hero.is_unlocked AND ((v_roll % 100) < v_unlock_chance) THEN
      v_unlocked_this := true;
      v_shards_this := 3;
      UPDATE public.player_heroes
      SET is_unlocked = true,
          shards = shards + v_shards_this,
          updated_at = v_now
      WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
    ELSE
      v_shards_this := CASE
        WHEN v_mode IN ('bullion', 'bullion_10') THEN 3 + (v_roll % 4)
        WHEN v_mode IN ('ticket', 'ticket_10') THEN 2 + (v_roll % 4)
        ELSE 1 + (v_roll % 3)
      END;
      UPDATE public.player_heroes
      SET shards = shards + v_shards_this,
          updated_at = v_now
      WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
    END IF;

    IF v_unlocked_this THEN
      v_any_unlocked := true;
    END IF;

    v_generic_this := CASE
      WHEN v_mode IN ('bullion', 'bullion_10') THEN 2
      WHEN v_mode IN ('ticket', 'ticket_10') THEN 1
      ELSE 1
    END;
    v_small_this := CASE
      WHEN v_mode IN ('bullion', 'bullion_10') THEN 2
      ELSE 1
    END;
    v_large_this := CASE
      WHEN v_mode IN ('bullion', 'bullion_10') AND (v_roll % 3 = 0) THEN 1
      ELSE 0
    END;

    v_total_hero_shards := v_total_hero_shards + v_shards_this;
    v_total_generic_shards := v_total_generic_shards + v_generic_this;
    v_total_small_books := v_total_small_books + v_small_this;
    v_total_large_books := v_total_large_books + v_large_this;

    IF v_i = 1 OR v_unlocked_this THEN
      v_featured_hero_key := v_picked_hero.hero_key;
      v_featured_name_ar := v_picked_hero.name_ar;
      v_featured_name_en := v_picked_hero.name_en;
    END IF;

    v_draws := v_draws || jsonb_build_array(
      jsonb_build_object(
        'hero_key', v_picked_hero.hero_key,
        'hero_name_ar', v_picked_hero.name_ar,
        'hero_name_en', v_picked_hero.name_en,
        'unlocked_new_hero', v_unlocked_this,
        'hero_shards_granted', v_shards_this,
        'generic_shards_granted', v_generic_this,
        'xp_books_small_granted', v_small_this,
        'xp_books_large_granted', v_large_this
      )
    );
  END LOOP;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES
    (v_user_id, 'hero_shard_generic', v_total_generic_shards, v_now),
    (v_user_id, 'hero_xp_book_small', v_total_small_books, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  IF v_total_large_books > 0 THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (v_user_id, 'hero_xp_book_large', v_total_large_books, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET
      quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
      updated_at = v_now;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'summon_result', jsonb_build_object(
      'mode', v_mode,
      'draw_count', v_draw_count,
      'bullion_spent', v_bullion_cost,
      'hero_key', v_featured_hero_key,
      'hero_name_ar', v_featured_name_ar,
      'hero_name_en', v_featured_name_en,
      'unlocked_new_hero', v_any_unlocked,
      'hero_shards_granted', v_total_hero_shards,
      'generic_shards_granted', v_total_generic_shards,
      'xp_books_small_granted', v_total_small_books,
      'xp_books_large_granted', v_total_large_books,
      'draws', v_draws
    )
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'summon_hero_box', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.summon_hero_box(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.summon_hero_box(text, uuid) TO authenticated;

-- 3. Boost Military Research Tree to +100% Max Stats (10 levels x 1,000 bps = 10,000 bps)
UPDATE public.science_tech_configs
SET
  max_level = 10,
  bonus_bps_per_level = 500,
  power_per_level = 420
WHERE tech_key = 'mil_combat_doctrine';

UPDATE public.science_tech_configs
SET
  max_level = 10,
  bonus_bps_per_level = 1000,
  power_per_level = GREATEST(power_per_level, 450)
WHERE tech_key IN (
  'mil_infantry_attack', 'mil_guards_attack',
  'mil_snipers_attack', 'mil_hackers_attack',
  'mil_war_machines_attack', 'mil_media_attack',
  'mil_cargo_attack',
  'mil_infantry_defense', 'mil_guards_defense',
  'mil_snipers_defense', 'mil_hackers_defense',
  'mil_war_machines_defense', 'mil_media_defense',
  'mil_cargo_defense',
  'mil_infantry_hp', 'mil_guards_hp',
  'mil_snipers_hp', 'mil_hackers_hp',
  'mil_war_machines_hp', 'mil_media_hp',
  'mil_cargo_hp',
  'mil_infantry_speed', 'mil_guards_speed',
  'mil_snipers_speed', 'mil_hackers_speed',
  'mil_war_machines_evasion', 'mil_media_evasion',
  'mil_cargo_evasion',
  'mil_infantry_train_speed', 'mil_guards_train_speed',
  'mil_snipers_train_speed', 'mil_hackers_train_speed',
  'mil_war_machines_train_speed', 'mil_media_train_speed',
  'mil_cargo_train_speed',
  'mil_march_capacity'
);

NOTIFY pgrst, 'reload schema';


-- ============================================================================
-- BEGIN SECTION: 20261213_step6_21_16_heroes_skills_synergy.sql
-- ============================================================================
-- ============================================================================
-- Step 6.21: Expand Hero System to 16 Heroes + 4th Tactical Skill (3*) +
--            Independent Skill Level Upgrades (Lv.1-10) + Hero Synergy
-- ============================================================================

-- 1. Ensure hero_configs accepts both modern and legacy unit_class keys
ALTER TABLE public.hero_configs
  DROP CONSTRAINT IF EXISTS hero_configs_unit_class_check;

ALTER TABLE public.hero_configs
  ADD CONSTRAINT hero_configs_unit_class_check
  CHECK (unit_class IN ('guards', 'hackers', 'media', 'infantry', 'snipers', 'war_machines', 'cargo'));

-- 2. Add skill_levels JSONB column on player_heroes (Lv.1..10 per skill)
ALTER TABLE public.player_heroes
  ADD COLUMN IF NOT EXISTS skill_levels jsonb NOT NULL DEFAULT '{}'::jsonb;

-- 3. Seed Hero Skill Manual into bag_item_catalog
INSERT INTO public.bag_item_catalog (
  item_key, category, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, rarity, sort_order, is_usable
)
VALUES (
  'hero_skill_book',
  'hero',
  'كتاب مهارات الأبطال',
  'Hero Skill Manual',
  'يُستخدم في قاعة الأبطال لترقية مستوى مهارات الأبطال (من Lv.1 حتى Lv.10).',
  'Used in Heroes Hall to upgrade hero skill levels from Lv.1 up to Lv.10.',
  'hero_skill_book',
  1,
  'rare',
  54,
  false
)
ON CONFLICT (item_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  description_ar = EXCLUDED.description_ar,
  description_en = EXCLUDED.description_en,
  rarity = EXCLUDED.rarity,
  sort_order = EXCLUDED.sort_order;

-- 4. Seed the 8 New Heroes (Total 16 Heroes — 4 per Military Class)
INSERT INTO public.hero_configs (
  hero_key, unit_class, rarity, is_starter, recruit_shards,
  name_ar, name_en, title_ar, title_en, lore_ar, lore_en,
  skill1_key, skill1_name_ar, skill1_name_en, skill1_stat, skill1_base_bps, skill1_step_bps,
  skill2_key, skill2_name_ar, skill2_name_en, skill2_stat, skill2_base_bps, skill2_step_bps,
  skill3_key, skill3_name_ar, skill3_name_en, skill3_stat, skill3_base_bps, skill3_step_bps,
  sort_order
)
VALUES
  (
    'hero_infantry_khalid', 'infantry', 'legendary', false, 10,
    'اللواء خالد الصاعقة', 'Gen. Khalid Thunderbolt',
    'سيد الاقتحام الخاطف', 'Master of Rapid Assault',
    'قائد قوات الصاعقة المحمولة؛ يشتهر بمناوراته السريعة التي تربك خطوط القناصة وتقود الحشود الهجومية.',
    'Commander of airborne shock infantry who overwhelms sniper lines with blazing strike tempo.',
    'khalid_shock_tempo', 'إيقاع الصاعقة', 'Thunderbolt Tempo', 'infantry_speed_bps', 750, 200,
    'khalid_evasive_flank', 'التفاف المناورة', 'Evasive Flank', 'infantry_evasion_bps', 650, 180,
    'khalid_suppress_snipers', 'كبح نيران القناصة', 'Sniper Suppression', 'debuff_enemy_snipers_attack_bps', 500, 160,
    9
  ),
  (
    'hero_infantry_amira', 'infantry', 'epic', false, 10,
    'العقيدة أميرة الحصن', 'Col. Amira Bastion',
    'حارسة المستشفى والحامية', 'Warden of Garrison & Triage',
    'خبيرة الدفاع الطبي والميداني؛ ترفع صمود الحامية وتوسّع سعة المستشفى وتسرّع تعافي الجرحى بعد المعارك.',
    'Combat triage strategist who fortifies city garrisons while expanding hospital capacity and healing.',
    'amira_bastion_wall', 'تشكيل الحصن المنيع', 'Bastion Formation', 'infantry_defense_bps', 650, 180,
    'amira_field_hospital', 'توسعة المستشفى الميداني', 'Field Triage Expansion', 'hospital_capacity_bps', 800, 220,
    'amira_garrison_vitality', 'صمود حامية العاصمة', 'Capital Garrison Vitality', 'garrison_vitality_bps', 600, 160,
    10
  ),
  (
    'hero_snipers_rami', 'snipers', 'legendary', false, 10,
    'النقيب رامي الصقر', 'Capt. Rami Falcon',
    'قناص المدى البعيد', 'Long-Range Falcon Marksman',
    'أدق قناص تكتيكي في القطاع؛ يخترق تشكيلات المشاة المدرعة ويقود مسيرات قنص خاطفة عالية السرعة.',
    'Supreme long-range marksman specialized in dismantling enemy Infantry armor with rapid strike marches.',
    'rami_falcon_round', 'طلقة الصقر الخارقة', 'Falcon Piercing Round', 'snipers_attack_bps', 800, 220,
    'rami_shred_infantry', 'تفتيت دروع المشاة', 'Infantry Armor Shred', 'debuff_enemy_infantry_defense_bps', 650, 180,
    'rami_overwatch_tempo', 'تلقيم فائق السرعة', 'Hyper Bolt Cycle', 'snipers_speed_bps', 650, 180,
    11
  ),
  (
    'hero_snipers_dina', 'snipers', 'epic', false, 10,
    'الخبيرة دينا الرصد', 'Specialist Dina Recon',
    'سيدة الرصد الحراري', 'Thermal Recon Director',
    'متخصصة الاستطلاع الحراري وكشف الكمائن؛ تلغي تفادي قوات الخصم وتحمي القناصة أثناء الانتشار الميداني.',
    'Thermal optics expert who strips enemy evasion and fortifies sniper squads on extended deployments.',
    'dina_thermal_cover', 'ساتر الرصد الحراري', 'Thermal Cover', 'snipers_defense_bps', 650, 180,
    'dina_anti_evasion', 'تعطيل تفادي الخصم', 'Target Lock Override', 'debuff_enemy_evasion_bps', 600, 160,
    'dina_sniper_endurance', 'ثبات فرق القنص', 'Sniper Endurance', 'snipers_vitality_bps', 600, 160,
    12
  ),
  (
    'hero_war_machines_faisal', 'war_machines', 'legendary', false, 10,
    'المشير فيصل الجبار', 'Marshal Faisal Titan',
    'سيد الدبابات الثقيلة', 'Lord of Heavy Armor',
    'قائد ألوية الدبابات والمدفعية الثقيلة؛ يقود أكبر الحشود المدرعة لتحطيم الحصون وإسقاط العواصم.',
    'Supreme armored marshal leading colossal tank rallies capable of shattering fortified capitals.',
    'faisal_titan_cannon', 'مدفعية الجبار الثقيلة', 'Titan Heavy Cannon', 'war_machines_attack_bps', 850, 220,
    'faisal_composite_hull', 'هياكل التيتانيوم الثقيلة', 'Titan Chassis', 'war_machines_vitality_bps', 700, 200,
    'faisal_siege_barrage', 'قصف الحصار الساحق', 'Crushing Siege Barrage', 'siege_attack_bps', 700, 200,
    13
  ),
  (
    'hero_war_machines_reem', 'war_machines', 'epic', false, 10,
    'المهندسة ريم الدرع', 'Engineer Reem Aegis',
    'مهندسة التدريع والصيانة', 'Chief Armor Engineer',
    'عبقرية التصفيح الميداني؛ تسرّع تصنيع المدرعات وتزود آلات الحرب بدروع نشطة وتفادي تكتيكي.',
    'Master armor engineer accelerating War Machines production while reinforcing active plating and evasion.',
    'reem_aegis_plate', 'تصفيح الدرع النشط', 'Active Aegis Plating', 'war_machines_defense_bps', 700, 180,
    'reem_reactive_dodge', 'منظومة التفادي التفاعلي', 'Reactive Counter-Dodge', 'war_machines_evasion_bps', 600, 160,
    'reem_field_repair', 'صيانة الميدان السريعة', 'Battlefield Repair', 'heal_speed_bps', 600, 160,
    14
  ),
  (
    'hero_cargo_sami', 'cargo', 'legendary', false, 10,
    'الرائد سامي الممول', 'Maj. Sami Financier',
    'مهندس الثروة والغنائم', 'Architect of Wealth & Spoils',
    'خبير التمويل الاستراتيجي والغنائم؛ يضاعف حمولة القوافل ويزيد عوائد البنك وجمع الموارد من الخريطة.',
    'Strategic financier maximizing convoy haul capacity, World Map gathering, and city treasury revenue.',
    'sami_imperial_haul', 'قوافل الخزينة الملكية', 'Imperial Treasury Haul', 'cargo_load_bps', 900, 240,
    'sami_harvest_yield', 'استخلاص الحقول الأقصى', 'Peak Field Extraction', 'gather_speed_bps', 800, 220,
    'sami_armed_escort', 'حراسة الغنائم المسلحة', 'Armed Spoils Escort', 'cargo_attack_bps', 650, 180,
    15
  ),
  (
    'hero_cargo_yara', 'cargo', 'epic', false, 10,
    'القائدة يارا السريعة', 'Cmdr. Yara Swift',
    'سيدة القوافل الخاطفة', 'Mistress of Swift Convoys',
    'قائدة القوافل السريعة؛ تتفادى الكمائن بمهارة وتصل لحقول الموارد وتعود منها في زمن قياسي.',
    'High-speed convoy commander evading ambushes and completing resource runs in record time.',
    'yara_evasive_route', 'مناورة الإفلات السريع', 'Evasive Convoy Maneuver', 'cargo_evasion_bps', 700, 180,
    'yara_turbo_convoy', 'محركات القافلة الفائقة', 'Turbo Convoy Drive', 'march_speed_bps', 750, 200,
    'yara_reinforced_fleet', 'تدريع الأسطول السريع', 'Swift Fleet Vitality', 'cargo_vitality_bps', 600, 160,
    16
  )
ON CONFLICT (hero_key) DO UPDATE SET
  unit_class = EXCLUDED.unit_class,
  rarity = EXCLUDED.rarity,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  title_ar = EXCLUDED.title_ar,
  title_en = EXCLUDED.title_en,
  lore_ar = EXCLUDED.lore_ar,
  lore_en = EXCLUDED.lore_en,
  sort_order = EXCLUDED.sort_order;

-- 5. Extend _build_heroes_payload_locked to return skill_books count & 24h free cooldown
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
  v_skill_books int := 0;
  v_recruit_tickets int := 0;
  v_last_free_summon timestamptz := NULL;
  v_next_free_summon timestamptz := NULL;
  v_free_ready boolean := true;
  v_busy jsonb := '[]'::jsonb;
  v_catalog jsonb := '[]'::jsonb;
  v_heroes jsonb := '[]'::jsonb;
BEGIN
  v_max_march_heroes := public.compute_player_max_march_heroes(p_user_id);

  SELECT p.last_free_hero_summon_at
  INTO v_last_free_summon
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  IF v_last_free_summon IS NOT NULL THEN
    v_next_free_summon := v_last_free_summon + interval '24 hours';
    v_free_ready := (v_now >= v_next_free_summon);
  END IF;

  IF to_regclass('public.player_bag_items') IS NOT NULL THEN
    SELECT
      COALESCE(MAX(CASE WHEN item_key = 'hero_shard_generic' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_xp_book_small' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_xp_book_large' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_skill_book' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_recruit_ticket' THEN quantity END), 0)::int
    INTO v_generic_shards, v_small_books, v_large_books, v_skill_books, v_recruit_tickets
    FROM public.player_bag_items
    WHERE user_id = p_user_id
      AND item_key IN (
        'hero_shard_generic',
        'hero_xp_book_small',
        'hero_xp_book_large',
        'hero_skill_book',
        'hero_recruit_ticket'
      );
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
    'skill_books', v_skill_books,
    'recruit_tickets', v_recruit_tickets,
    'last_free_hero_summon_at', v_last_free_summon,
    'next_free_hero_summon_at', v_next_free_summon,
    'free_summon_ready', v_free_ready,
    'busy_hero_keys', v_busy,
    'catalog', v_catalog,
    'heroes', v_heroes
  );
END;
$$;

-- 6. Server-Authoritative Hero Skill Level Upgrade RPC (Lv.1 -> Lv.10)
CREATE OR REPLACE FUNCTION public.upgrade_hero_skill(
  p_hero_key text,
  p_skill_key text,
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
  v_hero_key text := lower(trim(COALESCE(p_hero_key, '')));
  v_skill_key text := lower(trim(COALESCE(p_skill_key, '')));
  v_existing jsonb;
  v_hero public.player_heroes%ROWTYPE;
  v_current_lv int := 1;
  v_cost int := 2;
  v_books int := 0;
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

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_hero
  FROM public.player_heroes
  WHERE user_id = v_user_id AND hero_key = v_hero_key
  FOR UPDATE;

  IF NOT FOUND OR NOT v_hero.is_unlocked THEN
    RAISE EXCEPTION 'HERO_LOCKED:Hero must be unlocked before upgrading skills';
  END IF;

  v_current_lv := GREATEST(1, COALESCE((v_hero.skill_levels ->> v_skill_key)::int, 1));
  IF v_current_lv >= 10 THEN
    RAISE EXCEPTION 'MAX_SKILL_LEVEL:Skill already at maximum level 10';
  END IF;

  v_cost := v_current_lv * 2;

  SELECT COALESCE(quantity, 0)::int INTO v_books
  FROM public.player_bag_items
  WHERE user_id = v_user_id AND item_key = 'hero_skill_book'
  FOR UPDATE;

  IF COALESCE(v_books, 0) >= v_cost THEN
    UPDATE public.player_bag_items
    SET quantity = quantity - v_cost,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = 'hero_skill_book';
  ELSIF v_hero.shards >= v_cost THEN
    UPDATE public.player_heroes
    SET shards = shards - v_cost,
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_hero_key;
  ELSE
    RAISE EXCEPTION 'INSUFFICIENT_SKILL_BOOKS:Need % Hero Skill Manuals or Hero Shards', v_cost;
  END IF;

  UPDATE public.player_heroes
  SET skill_levels = COALESCE(skill_levels, '{}'::jsonb) || jsonb_build_object(v_skill_key, v_current_lv + 1),
      updated_at = v_now
  WHERE user_id = v_user_id AND hero_key = v_hero_key;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'upgraded_skill_key', v_skill_key,
    'new_skill_level', v_current_lv + 1
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'upgrade_hero_skill', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.upgrade_hero_skill(text, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.upgrade_hero_skill(text, text, uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';


-- =============================================================================
-- APPENDED: 20261214_step6_22_events_and_speedup_items.sql
-- =============================================================================

-- =============================================================================
-- KOM 2.0 â€” Step 6.22: Recurring Competitive Events (4 Cycles) &
-- Conquerors Multi-Activity Speedup by Items RPC
-- =============================================================================
-- Events (deterministic UTC cycles â€” auto-roll without external cron):
--   1. construction_race  (every 4h  = 14400s) â€” Building upgrades
--   2. house_of_wisdom    (every 6h  = 21600s) â€” Science research
--   3. troop_training     (every 8h  = 28800s) â€” Unit recruitment
--   4. pvp_kill_event     (every 24h = 86400s) â€” PvP enemy player kills ONLY
-- Tight hardcore economy:
--   - 5 progressive milestone chests per event (crates, 5m/15m speedups, VIP)
--   - Top 15 leaderboard rewards (requires reaching Chest 3 min score):
--     Short events: Rank 1=150, 2=100, 3=60, 4-10=30, 11-15=15 Bullion + items
--     PvP Kill 24h: Rank 1=300, 2=200, 3=120, 4-10=60, 11-15=30 Bullion + items
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.event_cycle_scores (
  event_key text NOT NULL CHECK (
    event_key IN (
      'construction_race',
      'house_of_wisdom',
      'troop_training',
      'pvp_kill_event'
    )
  ),
  cycle_id bigint NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  score bigint NOT NULL DEFAULT 0 CHECK (score >= 0),
  claimed_chests jsonb NOT NULL DEFAULT '[]'::jsonb,
  rank_reward_claimed boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (event_key, cycle_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_event_cycle_scores_board
  ON public.event_cycle_scores (event_key, cycle_id, score DESC, updated_at ASC);

CREATE INDEX IF NOT EXISTS idx_event_cycle_scores_user
  ON public.event_cycle_scores (user_id, event_key, cycle_id DESC);

ALTER TABLE public.event_cycle_scores ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'event_cycle_scores'
      AND policyname = 'event_cycle_scores_select_auth'
  ) THEN
    CREATE POLICY event_cycle_scores_select_auth
      ON public.event_cycle_scores
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END $$;

-- -----------------------------------------------------------------------------
-- Helper: Event period in seconds & minimum qualifying leaderboard score
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._event_period_seconds(p_event_key text)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE p_event_key
    WHEN 'construction_race' THEN 14400::bigint  -- 4 hours
    WHEN 'house_of_wisdom'   THEN 21600::bigint  -- 6 hours
    WHEN 'troop_training'    THEN 28800::bigint  -- 8 hours
    WHEN 'pvp_kill_event'    THEN 86400::bigint  -- 24 hours
    ELSE 14400::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._event_min_rank_score(p_event_key text)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE p_event_key
    WHEN 'construction_race' THEN 3000::bigint
    WHEN 'house_of_wisdom'   THEN 4000::bigint
    WHEN 'troop_training'    THEN 5000::bigint
    WHEN 'pvp_kill_event'    THEN 10000::bigint
    ELSE 3000::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._event_chest_thresholds(p_event_key text)
RETURNS bigint[]
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE p_event_key
    WHEN 'construction_race' THEN ARRAY[600, 1500, 3000, 5500, 9000]::bigint[]
    WHEN 'house_of_wisdom'   THEN ARRAY[800, 2000, 4000, 7500, 12000]::bigint[]
    WHEN 'troop_training'    THEN ARRAY[1000, 2500, 5000, 9000, 15000]::bigint[]
    WHEN 'pvp_kill_event'    THEN ARRAY[2000, 5000, 10000, 18000, 30000]::bigint[]
    ELSE ARRAY[600, 1500, 3000, 5500, 9000]::bigint[]
  END;
$$;

-- -----------------------------------------------------------------------------
-- Helper: Grant bag item safely into player_bag_items
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._grant_event_bag_item(
  p_user_id uuid,
  p_item_key text,
  p_qty int
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_qty <= 0 OR p_item_key IS NULL OR trim(p_item_key) = '' THEN
    RETURN;
  END IF;
  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES (p_user_id, p_item_key, p_qty, timezone('utc', now()))
  ON CONFLICT (user_id, item_key) DO UPDATE
    SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
        updated_at = timezone('utc', now());
END;
$$;

-- -----------------------------------------------------------------------------
-- Helper: Award points into the live UTC cycle
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.award_event_points(
  p_user_id uuid,
  p_event_key text,
  p_points bigint
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_period bigint;
  v_cycle bigint;
BEGIN
  IF p_user_id IS NULL OR p_points IS NULL OR p_points <= 0 THEN
    RETURN;
  END IF;
  v_period := public._event_period_seconds(p_event_key);
  v_cycle := floor(extract(epoch FROM timezone('utc', now())) / v_period)::bigint;

  INSERT INTO public.event_cycle_scores (event_key, cycle_id, user_id, score, updated_at)
  VALUES (p_event_key, v_cycle, p_user_id, p_points, timezone('utc', now()))
  ON CONFLICT (event_key, cycle_id, user_id) DO UPDATE
    SET score = public.event_cycle_scores.score + EXCLUDED.score,
        updated_at = timezone('utc', now());
END;
$$;

-- -----------------------------------------------------------------------------
-- Automatic Server-Authoritative Event Scoring Triggers
-- -----------------------------------------------------------------------------
-- 1) Construction Race: fires whenever a building's level increases
CREATE OR REPLACE FUNCTION public._trg_event_score_building()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_old_lvl int := COALESCE(OLD.level, 0);
  v_new_lvl int := COALESCE(NEW.level, 0);
  v_pts bigint;
BEGIN
  IF v_new_lvl > v_old_lvl THEN
    v_pts := GREATEST(150, (v_new_lvl::bigint * v_new_lvl::bigint * 120));
    PERFORM public.award_event_points(NEW.user_id, 'construction_race', v_pts);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_score_building ON public.player_buildings;
CREATE TRIGGER trg_event_score_building
  AFTER UPDATE OF level ON public.player_buildings
  FOR EACH ROW
  WHEN (NEW.level > OLD.level)
  EXECUTE FUNCTION public._trg_event_score_building();

-- 2) House of Wisdom: fires whenever a science research level increases
CREATE OR REPLACE FUNCTION public._trg_event_score_research()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_old_lvl int := COALESCE(OLD.level, 0);
  v_new_lvl int := COALESCE(NEW.level, 0);
  v_pts bigint;
BEGIN
  IF v_new_lvl > v_old_lvl THEN
    v_pts := GREATEST(250, (v_new_lvl::bigint * v_new_lvl::bigint * 220));
    PERFORM public.award_event_points(NEW.user_id, 'house_of_wisdom', v_pts);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_score_research ON public.player_science_research;
CREATE TRIGGER trg_event_score_research
  AFTER INSERT OR UPDATE OF level ON public.player_science_research
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_event_score_research();

-- 3) Troop Training Race: fires whenever ready_count increases via recruitment
CREATE OR REPLACE FUNCTION public._trg_event_score_training()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_delta int := COALESCE(NEW.ready_count, 0) - COALESCE(OLD.ready_count, 0);
  v_tier_mult bigint;
BEGIN
  -- Only score when training queue was active/just finished (avoid double counting march returns)
  IF v_delta > 0 AND (COALESCE(OLD.training_count, 0) > 0 OR NEW.training_count > COALESCE(OLD.training_count, 0)) THEN
    v_tier_mult := CASE GREATEST(1, LEAST(10, COALESCE(NEW.tier, 1)))
      WHEN 1 THEN 2
      WHEN 2 THEN 4
      WHEN 3 THEN 7
      WHEN 4 THEN 12
      WHEN 5 THEN 20
      WHEN 6 THEN 32
      WHEN 7 THEN 50
      WHEN 8 THEN 75
      WHEN 9 THEN 110
      ELSE 160
    END;
    PERFORM public.award_event_points(NEW.user_id, 'troop_training', v_delta::bigint * v_tier_mult);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_score_training ON public.player_units;
CREATE TRIGGER trg_event_score_training
  AFTER UPDATE OF ready_count ON public.player_units
  FOR EACH ROW
  WHEN (NEW.ready_count > OLD.ready_count)
  EXECUTE FUNCTION public._trg_event_score_training();

-- 4) PvP Kill Event: fires ONLY on player-vs-player battle reports (excludes NPC rebels / PvE)
CREATE OR REPLACE FUNCTION public._trg_event_score_pvp_kills()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_target_type text := lower(COALESCE(NEW.details->>'target_type', ''));
  v_is_npc boolean := COALESCE((NEW.details->>'is_rebel')::boolean, false)
    OR COALESCE((NEW.details->>'is_npc')::boolean, false)
    OR v_target_type IN ('rebel_camp', 'pve_firm');
  v_kills bigint := 0;
BEGIN
  IF v_is_npc THEN
    RETURN NEW;
  END IF;
  IF NEW.report_type IN ('attack', 'rally') THEN
    v_kills := GREATEST(0, COALESCE(NEW.defender_losses, 0))::bigint;
  ELSIF NEW.report_type = 'defense' THEN
    v_kills := GREATEST(0, COALESCE(NEW.attacker_losses, 0))::bigint;
  END IF;
  IF v_kills > 0 THEN
    -- Average 18 pts per enemy player troop killed
    PERFORM public.award_event_points(NEW.user_id, 'pvp_kill_event', v_kills * 18);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_score_pvp_kills ON public.battle_reports;
CREATE TRIGGER trg_event_score_pvp_kills
  AFTER INSERT ON public.battle_reports
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_event_score_pvp_kills();

-- -----------------------------------------------------------------------------
-- RPC: get_active_events_status()
-- Returns all 4 active event cycles, personal score, claimed chests, top 15
-- qualified leaderboard, and any unclaimed previous-cycle rank rewards.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_active_events_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_now_epoch bigint := floor(extract(epoch FROM v_now))::bigint;
  v_events jsonb := '[]'::jsonb;
  v_key text;
  v_period bigint;
  v_cycle bigint;
  v_ends_at timestamptz;
  v_min_rank bigint;
  v_my_score bigint;
  v_claimed jsonb;
  v_my_rank int;
  v_board jsonb;
  v_prev_cycle bigint;
  v_prev_score bigint;
  v_prev_claimed boolean;
  v_prev_rank int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  FOREACH v_key IN ARRAY ARRAY[
    'construction_race',
    'house_of_wisdom',
    'troop_training',
    'pvp_kill_event'
  ] LOOP
    v_period := public._event_period_seconds(v_key);
    v_cycle := (v_now_epoch / v_period)::bigint;
    v_ends_at := to_timestamp((v_cycle + 1) * v_period) AT TIME ZONE 'UTC';
    v_min_rank := public._event_min_rank_score(v_key);

    SELECT COALESCE(s.score, 0), COALESCE(s.claimed_chests, '[]'::jsonb)
    INTO v_my_score, v_claimed
    FROM public.event_cycle_scores s
    WHERE s.event_key = v_key AND s.cycle_id = v_cycle AND s.user_id = v_user_id;

    v_my_score := COALESCE(v_my_score, 0);
    v_claimed := COALESCE(v_claimed, '[]'::jsonb);

    -- Top 15 qualified players for current cycle
    WITH ranked AS (
      SELECT
        s.user_id,
        s.score,
        COALESCE(p.display_name, 'Commander') AS display_name,
        a.tag AS alliance_tag,
        ROW_NUMBER() OVER (ORDER BY s.score DESC, s.updated_at ASC) AS rk
      FROM public.event_cycle_scores s
      LEFT JOIN public.player_profiles p ON p.id = s.user_id
      LEFT JOIN public.alliances a ON a.id = p.alliance_id
      WHERE s.event_key = v_key
        AND s.cycle_id = v_cycle
        AND s.score >= v_min_rank
    )
    SELECT
      COALESCE(
        (
          SELECT jsonb_agg(
            jsonb_build_object(
              'rank', r.rk,
              'user_id', r.user_id,
              'display_name', r.display_name,
              'alliance_tag', r.alliance_tag,
              'score', r.score
            ) ORDER BY r.rk ASC
          )
          FROM ranked r
          WHERE r.rk <= 15
        ),
        '[]'::jsonb
      ),
      (SELECT r.rk::int FROM ranked r WHERE r.user_id = v_user_id LIMIT 1)
    INTO v_board, v_my_rank;

    -- Check previous cycle for unclaimed rank reward
    v_prev_cycle := v_cycle - 1;
    v_prev_rank := NULL;
    v_prev_score := 0;
    v_prev_claimed := true;

    SELECT s.score, s.rank_reward_claimed
    INTO v_prev_score, v_prev_claimed
    FROM public.event_cycle_scores s
    WHERE s.event_key = v_key AND s.cycle_id = v_prev_cycle AND s.user_id = v_user_id;

    IF FOUND AND NOT COALESCE(v_prev_claimed, true) AND COALESCE(v_prev_score, 0) >= v_min_rank THEN
      WITH prev_ranked AS (
        SELECT
          s.user_id,
          ROW_NUMBER() OVER (ORDER BY s.score DESC, s.updated_at ASC) AS rk
        FROM public.event_cycle_scores s
        WHERE s.event_key = v_key
          AND s.cycle_id = v_prev_cycle
          AND s.score >= v_min_rank
      )
      SELECT pr.rk::int INTO v_prev_rank
      FROM prev_ranked pr
      WHERE pr.user_id = v_user_id AND pr.rk <= 15;
    END IF;

    v_events := v_events || jsonb_build_array(
      jsonb_build_object(
        'event_key', v_key,
        'cycle_id', v_cycle,
        'period_seconds', v_period,
        'ends_at', v_ends_at,
        'min_rank_score', v_min_rank,
        'my_score', v_my_score,
        'my_rank', v_my_rank,
        'claimed_chests', v_claimed,
        'leaderboard', v_board,
        'previous_cycle_id', v_prev_cycle,
        'previous_unclaimed_rank', v_prev_rank
      )
    );
  END LOOP;

  RETURN jsonb_build_object(
    'server_time', v_now,
    'events', v_events
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- RPC: claim_event_chest(p_event_key, p_chest_index)
-- Tight hardcore rewards: crates, 5m/15m speedups, VIP points, small hero XP.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.claim_event_chest(
  p_event_key text,
  p_chest_index int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_period bigint := public._event_period_seconds(p_event_key);
  v_cycle bigint := (floor(extract(epoch FROM timezone('utc', now())))::bigint / v_period);
  v_thresholds bigint[] := public._event_chest_thresholds(p_event_key);
  v_req bigint;
  v_row public.event_cycle_scores%ROWTYPE;
  v_new_claimed jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_chest_index < 1 OR p_chest_index > 5 THEN
    RAISE EXCEPTION 'Invalid chest index';
  END IF;
  v_req := v_thresholds[p_chest_index];

  SELECT * INTO v_row
  FROM public.event_cycle_scores
  WHERE event_key = p_event_key AND cycle_id = v_cycle AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_row.score < v_req THEN
    RAISE EXCEPTION 'Score threshold not reached (% required)', v_req;
  END IF;

  IF v_row.claimed_chests @> to_jsonb(p_chest_index) THEN
    RAISE EXCEPTION 'Chest already claimed';
  END IF;

  v_new_claimed := v_row.claimed_chests || to_jsonb(p_chest_index);
  UPDATE public.event_cycle_scores
  SET claimed_chests = v_new_claimed,
      updated_at = timezone('utc', now())
  WHERE event_key = p_event_key AND cycle_id = v_cycle AND user_id = v_user_id;

  -- Tight hardcore chest grants (zero bullion inflation!)
  IF p_event_key = 'pvp_kill_event' THEN
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    ELSIF p_chest_index = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_food_5k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
    ELSIF p_chest_index = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_iron_5k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'vip_points_100', 1);
    ELSIF p_chest_index = 4 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'shield_4h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_oil_2k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 2);
    END IF;
  ELSE
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_5k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    ELSIF p_chest_index = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_food_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 3);
    ELSIF p_chest_index = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_iron_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
    ELSIF p_chest_index = 4 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_oil_2k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'vip_points_100', 1);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 1);
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'event_key', p_event_key,
    'chest_index', p_chest_index,
    'claimed_chests', v_new_claimed
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- RPC: claim_event_rank_reward(p_event_key, p_cycle_id)
-- Claims previous ended cycle leaderboard reward (Top 1 / 2 / 3 / 4-10 / 11-15).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.claim_event_rank_reward(
  p_event_key text,
  p_cycle_id bigint
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_period bigint := public._event_period_seconds(p_event_key);
  v_current_cycle bigint := (floor(extract(epoch FROM timezone('utc', now())))::bigint / v_period);
  v_min_rank bigint := public._event_min_rank_score(p_event_key);
  v_row public.event_cycle_scores%ROWTYPE;
  v_rank int;
  v_bullion int := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_cycle_id >= v_current_cycle THEN
    RAISE EXCEPTION 'Event cycle has not ended yet';
  END IF;

  SELECT * INTO v_row
  FROM public.event_cycle_scores
  WHERE event_key = p_event_key AND cycle_id = p_cycle_id AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_row.score < v_min_rank THEN
    RAISE EXCEPTION 'Did not qualify for ranking rewards';
  END IF;
  IF v_row.rank_reward_claimed THEN
    RAISE EXCEPTION 'Ranking reward already claimed';
  END IF;

  WITH prev_ranked AS (
    SELECT
      s.user_id,
      ROW_NUMBER() OVER (ORDER BY s.score DESC, s.updated_at ASC) AS rk
    FROM public.event_cycle_scores s
    WHERE s.event_key = p_event_key
      AND s.cycle_id = p_cycle_id
      AND s.score >= v_min_rank
  )
  SELECT pr.rk::int INTO v_rank
  FROM prev_ranked pr
  WHERE pr.user_id = v_user_id;

  IF v_rank IS NULL OR v_rank > 15 THEN
    RAISE EXCEPTION 'Rank outside Top 15';
  END IF;

  UPDATE public.event_cycle_scores
  SET rank_reward_claimed = true,
      updated_at = timezone('utc', now())
  WHERE event_key = p_event_key AND cycle_id = p_cycle_id AND user_id = v_user_id;

  -- Tight hardcore leaderboard rewards
  IF p_event_key = 'pvp_kill_event' THEN
    IF v_rank = 1 THEN
      v_bullion := 300;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_3h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'shield_8h', 1);
    ELSIF v_rank = 2 THEN
      v_bullion := 200;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
    ELSIF v_rank = 3 THEN
      v_bullion := 120;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 1);
    ELSIF v_rank <= 10 THEN
      v_bullion := 60;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
    ELSE
      v_bullion := 30;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 3);
    END IF;
  ELSE
    IF v_rank = 1 THEN
      v_bullion := 150;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 2);
    ELSIF v_rank = 2 THEN
      v_bullion := 100;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
    ELSIF v_rank = 3 THEN
      v_bullion := 60;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
    ELSIF v_rank <= 10 THEN
      v_bullion := 30;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_5k', 1);
    ELSE
      v_bullion := 15;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    END IF;
  END IF;

  IF v_bullion > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion + v_bullion
    WHERE id = v_user_id;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'event_key', p_event_key,
    'cycle_id', p_cycle_id,
    'rank', v_rank,
    'bullion_awarded', v_bullion
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- RPC: speedup_activity_with_items(p_target_type, p_target_key, p_item_key, p_quantity)
-- Supports speeding up ANY active timer using bag speedup items:
--   'building' (p_target_key = building_key)
--   'research' (p_target_key = tech_key)
--   'training' (p_target_key = unit_type or unit row uuid)
--   'healing'  (p_target_key = 'hospital' or unit row uuid)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.speedup_activity_with_items(
  p_target_type text,
  p_target_key text,
  p_item_key text,
  p_quantity int DEFAULT 1
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_qty int := GREATEST(1, LEAST(999, COALESCE(p_quantity, 1)));
  v_clean_type text := lower(trim(COALESCE(p_target_type, '')));
  v_clean_item text := lower(trim(COALESCE(p_item_key, '')));
  v_owned int := 0;
  v_sec_per_item int := 0;
  v_total_sec int := 0;
  v_new_ends timestamptz;
  v_bldg public.player_buildings%ROWTYPE;
  v_sci public.player_science_research%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  v_sec_per_item := CASE v_clean_item
    WHEN 'speedup_5m'  THEN 300
    WHEN 'speedup_15m' THEN 900
    WHEN 'speedup_60m' THEN 3600
    WHEN 'speedup_3h'  THEN 10800
    WHEN 'speedup_8h'  THEN 28800
    ELSE 0
  END;

  IF v_sec_per_item <= 0 THEN
    RAISE EXCEPTION 'Invalid speedup item: %', v_clean_item;
  END IF;

  SELECT quantity INTO v_owned
  FROM public.player_bag_items
  WHERE user_id = v_user_id AND item_key = v_clean_item
  FOR UPDATE;

  IF NOT FOUND OR v_owned < v_qty THEN
    RAISE EXCEPTION 'Insufficient speedup items (% owned, % requested)', COALESCE(v_owned, 0), v_qty;
  END IF;

  v_total_sec := v_sec_per_item * v_qty;

  IF v_clean_type = 'building' THEN
    SELECT * INTO v_bldg
    FROM public.player_buildings
    WHERE user_id = v_user_id
      AND building_key = p_target_key
      AND upgrade_ends_at IS NOT NULL
      AND upgrade_ends_at > v_now
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active building upgrade found';
    END IF;
    v_new_ends := v_bldg.upgrade_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_buildings
      SET level = GREATEST(level + 1, COALESCE(upgrade_target_level, level + 1)),
          upgrade_ends_at = NULL,
          upgrade_started_at = NULL,
          upgrade_target_level = NULL,
          updated_at = v_now
      WHERE id = v_bldg.id;
    ELSE
      UPDATE public.player_buildings
      SET upgrade_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_bldg.id;
    END IF;

  ELSIF v_clean_type = 'research' THEN
    SELECT * INTO v_sci
    FROM public.player_science_research
    WHERE user_id = v_user_id
      AND (p_target_key = '' OR tech_key = p_target_key)
      AND upgrading_ends_at IS NOT NULL
      AND upgrading_ends_at > v_now
    ORDER BY upgrading_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active research found';
    END IF;
    v_new_ends := v_sci.upgrading_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_science_research
      SET level = LEAST(10, level + 1),
          upgrading_ends_at = NULL,
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci.tech_key;
    ELSE
      UPDATE public.player_science_research
      SET upgrading_ends_at = v_new_ends,
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci.tech_key;
    END IF;

  ELSIF v_clean_type = 'training' THEN
    SELECT * INTO v_unit
    FROM public.player_units
    WHERE user_id = v_user_id
      AND training_count > 0
      AND training_ends_at IS NOT NULL
      AND training_ends_at > v_now
      AND (p_target_key = '' OR unit_type = p_target_key OR id::text = p_target_key)
    ORDER BY training_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active troop training found';
    END IF;
    v_new_ends := v_unit.training_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_units
      SET ready_count = ready_count + training_count,
          training_count = 0,
          training_ends_at = NULL,
          updated_at = v_now
      WHERE id = v_unit.id;
    ELSE
      UPDATE public.player_units
      SET training_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_unit.id;
    END IF;

  ELSIF v_clean_type = 'healing' THEN
    SELECT * INTO v_unit
    FROM public.player_units
    WHERE user_id = v_user_id
      AND healing_count > 0
      AND healing_ends_at IS NOT NULL
      AND healing_ends_at > v_now
    ORDER BY healing_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active hospital healing found';
    END IF;
    v_new_ends := v_unit.healing_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_units
      SET ready_count = ready_count + healing_count,
          healing_count = 0,
          healing_ends_at = NULL,
          updated_at = v_now
      WHERE id = v_unit.id;
    ELSE
      UPDATE public.player_units
      SET healing_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_unit.id;
    END IF;
  ELSE
    RAISE EXCEPTION 'Unsupported speedup target type: %', v_clean_type;
  END IF;

  -- Deduct consumed speedup items
  IF v_owned = v_qty THEN
    DELETE FROM public.player_bag_items
    WHERE user_id = v_user_id AND item_key = v_clean_item;
  ELSE
    UPDATE public.player_bag_items
    SET quantity = quantity - v_qty,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = v_clean_item;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'target_type', v_clean_type,
    'item_key', v_clean_item,
    'quantity_used', v_qty,
    'seconds_reduced', v_total_sec,
    'completed', (v_new_ends <= v_now)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_active_events_status() TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_event_chest(text, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_event_rank_reward(text, bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_activity_with_items(text, text, text, int) TO authenticated;

