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
