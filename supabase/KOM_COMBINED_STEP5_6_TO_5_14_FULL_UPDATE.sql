-- ============================================================================
-- Kings of Money (KOM) - Combined Full Update Bundle (Steps 5.6 through 5.12)
-- Generated cleanly for direct execution in Supabase SQL Editor
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION: supabase\migrations\20261124_step5_6_agro_farm_tycoon.sql
-- ----------------------------------------------------------------------------
-- ============================================================================
-- Kings of Money (KOM) - Step 5.6 (Phase A)
-- Agro Farm Tycoon: Complete Server-Authoritative Agricultural System
-- 4-16 Plots, 6 Crops, Irrigation/Fertilizer/Silo/Land Tracks,
-- Auto-Harvest Workers (up to 4), Holstein Cows + Compost Pit (-35%),
-- Laying Hens, Instant Processing Workshop (6 Recipes),
-- 50 Persistent B2B Contracts (3 Saffron-Guaranteed) + Cairo Daily Cap
-- ============================================================================

-- 1. Live-Tunable Farm Config Tables
CREATE TABLE IF NOT EXISTS public.farm_global_config (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  license_cost_cash bigint NOT NULL DEFAULT 5000 CHECK (license_cost_cash >= 0),
  base_daily_sales_cap_cash bigint NOT NULL DEFAULT 250000 CHECK (base_daily_sales_cap_cash > 0),
  daily_cap_per_land_level bigint NOT NULL DEFAULT 150000 CHECK (daily_cap_per_land_level >= 0),
  compost_max_pit int NOT NULL DEFAULT 25 CHECK (compost_max_pit >= 5),
  compost_boost_cost int NOT NULL DEFAULT 5 CHECK (compost_boost_cost >= 1),
  compost_reduction_pct int NOT NULL DEFAULT 35 CHECK (compost_reduction_pct BETWEEN 5 AND 80),
  compost_min_remaining_secs int NOT NULL DEFAULT 30 CHECK (compost_min_remaining_secs >= 5),
  compost_interval_secs int NOT NULL DEFAULT 240 CHECK (compost_interval_secs >= 30),
  cow_max_count int NOT NULL DEFAULT 8 CHECK (cow_max_count >= 1),
  cow_base_cost_cash bigint NOT NULL DEFAULT 8000 CHECK (cow_base_cost_cash > 0),
  cow_cost_growth numeric(6,4) NOT NULL DEFAULT 1.3500 CHECK (cow_cost_growth >= 1.0),
  cow_milk_per_tick int NOT NULL DEFAULT 2 CHECK (cow_milk_per_tick >= 1),
  cow_interval_secs int NOT NULL DEFAULT 90 CHECK (cow_interval_secs >= 15),
  hen_max_count int NOT NULL DEFAULT 10 CHECK (hen_max_count >= 1),
  hen_base_cost_cash bigint NOT NULL DEFAULT 5000 CHECK (hen_base_cost_cash > 0),
  hen_cost_growth numeric(6,4) NOT NULL DEFAULT 1.3000 CHECK (hen_cost_growth >= 1.0),
  hen_eggs_per_tick int NOT NULL DEFAULT 1 CHECK (hen_eggs_per_tick >= 1),
  hen_interval_secs int NOT NULL DEFAULT 120 CHECK (hen_interval_secs >= 15),
  worker_max_count int NOT NULL DEFAULT 4 CHECK (worker_max_count >= 1),
  plots_per_worker int NOT NULL DEFAULT 4 CHECK (plots_per_worker >= 1),
  milk_sell_cash int NOT NULL DEFAULT 35 CHECK (milk_sell_cash > 0),
  eggs_sell_cash int NOT NULL DEFAULT 45 CHECK (eggs_sell_cash > 0),
  total_contract_slots int NOT NULL DEFAULT 50 CHECK (total_contract_slots >= 1),
  guaranteed_saffron_slots int NOT NULL DEFAULT 3 CHECK (guaranteed_saffron_slots >= 0),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.farm_global_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.farm_crop_configs (
  crop_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  seed_cost_cash bigint NOT NULL CHECK (seed_cost_cash > 0),
  base_duration_secs int NOT NULL CHECK (base_duration_secs >= 10),
  base_yield int NOT NULL CHECK (base_yield >= 1),
  unit_sell_cash int NOT NULL CHECK (unit_sell_cash > 0),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.farm_crop_configs (
  crop_key, name_ar, name_en, seed_cost_cash, base_duration_secs, base_yield, unit_sell_cash, sort_order
)
VALUES
  ('wheat', 'القمح الذهبي', 'Golden Wheat', 20, 60, 10, 12, 1),
  ('tomato', 'طماطم وخضار طازجة', 'Fresh Tomatoes', 55, 180, 10, 26, 2),
  ('strawberry', 'فراولة عضوية فاخرة', 'Organic Strawberries', 140, 480, 10, 62, 3),
  ('coffee_beans', 'حبوب البن العربي', 'Arabica Coffee Beans', 320, 1200, 12, 115, 4),
  ('medjool_dates', 'نخيل تمور المجدول', 'Medjool Dates', 850, 3600, 12, 285, 5),
  ('saffron', 'الزعفران الإمبراطوري', 'Imperial Saffron', 2200, 10800, 12, 740, 6)
ON CONFLICT (crop_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  seed_cost_cash = EXCLUDED.seed_cost_cash,
  base_duration_secs = EXCLUDED.base_duration_secs,
  base_yield = EXCLUDED.base_yield,
  unit_sell_cash = EXCLUDED.unit_sell_cash,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.farm_recipe_configs (
  recipe_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  input_item_key text NOT NULL REFERENCES public.farm_crop_configs(crop_key),
  input_qty int NOT NULL CHECK (input_qty >= 1),
  output_qty int NOT NULL DEFAULT 1 CHECK (output_qty >= 1),
  unit_sell_cash int NOT NULL CHECK (unit_sell_cash > 0),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.farm_recipe_configs (
  recipe_key, name_ar, name_en, input_item_key, input_qty, output_qty, unit_sell_cash, sort_order
)
VALUES
  ('bakery_basket', 'سلة مخابز ذهبية', 'Golden Bakery Basket', 'wheat', 5, 1, 70, 1),
  ('tomato_paste', 'صلصة طماطم مركزة', 'Concentrated Tomato Paste', 'tomato', 5, 1, 154, 2),
  ('strawberry_jam', 'مربى فراولة عضوي', 'Organic Strawberry Jam', 'strawberry', 4, 1, 292, 3),
  ('specialty_coffee', 'قهوة مختصة محمصة', 'Roasted Specialty Coffee', 'coffee_beans', 4, 1, 540, 4),
  ('royal_dates_box', 'صندوق تمور ملكي', 'Royal Dates Box', 'medjool_dates', 4, 1, 1338, 5),
  ('saffron_extract', 'خلاصة الزعفران الإمبراطوري', 'Imperial Saffron Extract', 'saffron', 3, 1, 2604, 6)
ON CONFLICT (recipe_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  input_item_key = EXCLUDED.input_item_key,
  input_qty = EXCLUDED.input_qty,
  output_qty = EXCLUDED.output_qty,
  unit_sell_cash = EXCLUDED.unit_sell_cash,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.farm_client_configs (
  client_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  bonus_multiplier numeric(6,3) NOT NULL CHECK (bonus_multiplier >= 1.000),
  rep_per_item int NOT NULL CHECK (rep_per_item >= 1),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.farm_client_configs (
  client_key, name_ar, name_en, bonus_multiplier, rep_per_item, sort_order
)
VALUES
  ('hypermarket', 'هايبرماركت كارفور وسعودي', 'Carrefour & Seoudi Hypermarkets', 1.100, 15, 1),
  ('restaurants', 'مطاعم قصر الكبابجي والريف', 'Qasr El Kababgi & Al Reef', 1.100, 15, 2),
  ('cafes', 'كافيهات كاريبو الفاخرة', 'Caribou Premium Cafes', 1.120, 15, 3),
  ('hotels', 'فنادق فورسيزونز الفاخرة', 'Four Seasons Luxury Hotels', 1.150, 20, 4),
  ('pharma_labs', 'مختبرات الأدوية والتجميل الملكية', 'Royal Pharma & Cosmetics Labs', 1.180, 30, 5)
ON CONFLICT (client_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  bonus_multiplier = EXCLUDED.bonus_multiplier,
  rep_per_item = EXCLUDED.rep_per_item,
  sort_order = EXCLUDED.sort_order;

ALTER TABLE public.farm_global_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.farm_crop_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.farm_recipe_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.farm_client_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'farm_global_config' AND policyname = 'farm_global_config_select_auth') THEN
    CREATE POLICY farm_global_config_select_auth ON public.farm_global_config FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'farm_crop_configs' AND policyname = 'farm_crop_configs_select_auth') THEN
    CREATE POLICY farm_crop_configs_select_auth ON public.farm_crop_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'farm_recipe_configs' AND policyname = 'farm_recipe_configs_select_auth') THEN
    CREATE POLICY farm_recipe_configs_select_auth ON public.farm_recipe_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'farm_client_configs' AND policyname = 'farm_client_configs_select_auth') THEN
    CREATE POLICY farm_client_configs_select_auth ON public.farm_client_configs FOR SELECT TO authenticated USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.farm_global_config TO authenticated;
GRANT SELECT ON TABLE public.farm_crop_configs TO authenticated;
GRANT SELECT ON TABLE public.farm_recipe_configs TO authenticated;
GRANT SELECT ON TABLE public.farm_client_configs TO authenticated;

-- 2. Player State Tables
CREATE TABLE IF NOT EXISTS public.player_farms (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  license_active boolean NOT NULL DEFAULT false,
  license_activated_at timestamptz NULL,
  land_level int NOT NULL DEFAULT 1 CHECK (land_level BETWEEN 1 AND 4),
  irrigation_level int NOT NULL DEFAULT 1 CHECK (irrigation_level BETWEEN 1 AND 4),
  fertilizer_level int NOT NULL DEFAULT 1 CHECK (fertilizer_level BETWEEN 1 AND 4),
  silo_level int NOT NULL DEFAULT 1 CHECK (silo_level BETWEEN 1 AND 4),
  workers_count int NOT NULL DEFAULT 0 CHECK (workers_count BETWEEN 0 AND 4),
  cows_count int NOT NULL DEFAULT 0 CHECK (cows_count BETWEEN 0 AND 8),
  hens_count int NOT NULL DEFAULT 0 CHECK (hens_count BETWEEN 0 AND 10),
  compost_count int NOT NULL DEFAULT 0 CHECK (compost_count BETWEEN 0 AND 25),
  last_milk_sync_at timestamptz NOT NULL DEFAULT now(),
  last_eggs_sync_at timestamptz NOT NULL DEFAULT now(),
  last_compost_sync_at timestamptz NOT NULL DEFAULT now(),
  reputation bigint NOT NULL DEFAULT 0,
  contracts_completed int NOT NULL DEFAULT 0,
  daily_sales_cash bigint NOT NULL DEFAULT 0,
  daily_sales_date date NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.player_farm_plots (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  plot_index int NOT NULL CHECK (plot_index BETWEEN 1 AND 16),
  crop_key text NULL REFERENCES public.farm_crop_configs(crop_key),
  planted_at timestamptz NULL,
  ready_at timestamptz NULL,
  expected_yield int NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, plot_index)
);

CREATE TABLE IF NOT EXISTS public.player_farm_inventory (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  item_key text NOT NULL,
  quantity int NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, item_key)
);

CREATE TABLE IF NOT EXISTS public.player_farm_contracts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  slot_index int NOT NULL CHECK (slot_index BETWEEN 1 AND 50),
  client_key text NOT NULL REFERENCES public.farm_client_configs(client_key),
  items jsonb NOT NULL,
  bonus_multiplier numeric(6,3) NOT NULL,
  reward_cash bigint NOT NULL,
  reputation_reward int NOT NULL,
  is_saffron_guaranteed boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, slot_index)
);

ALTER TABLE public.player_farms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_farm_plots ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_farm_inventory ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_farm_contracts ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_farms' AND policyname = 'player_farms_select_own') THEN
    CREATE POLICY player_farms_select_own ON public.player_farms FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_farm_plots' AND policyname = 'player_farm_plots_select_own') THEN
    CREATE POLICY player_farm_plots_select_own ON public.player_farm_plots FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_farm_inventory' AND policyname = 'player_farm_inventory_select_own') THEN
    CREATE POLICY player_farm_inventory_select_own ON public.player_farm_inventory FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_farm_contracts' AND policyname = 'player_farm_contracts_select_own') THEN
    CREATE POLICY player_farm_contracts_select_own ON public.player_farm_contracts FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_farms TO authenticated;
GRANT SELECT ON TABLE public.player_farm_plots TO authenticated;
GRANT SELECT ON TABLE public.player_farm_inventory TO authenticated;
GRANT SELECT ON TABLE public.player_farm_contracts TO authenticated;

-- 3. Pure Formula Helpers (1-to-1 Parity with Dart FarmCalculator)
CREATE OR REPLACE FUNCTION public._farm_silo_capacity(p_silo_level int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_silo_level, 1)
    WHEN 1 THEN 500
    WHEN 2 THEN 1500
    WHEN 3 THEN 4000
    ELSE 10000
  END;
$$;

CREATE OR REPLACE FUNCTION public._farm_irrigation_reduction_pct(p_level int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_level, 1)
    WHEN 1 THEN 0
    WHEN 2 THEN 15
    WHEN 3 THEN 35
    ELSE 55
  END;
$$;

CREATE OR REPLACE FUNCTION public._farm_fertilizer_bonus_pct(p_level int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_level, 1)
    WHEN 1 THEN 0
    WHEN 2 THEN 10
    WHEN 3 THEN 20
    ELSE 35
  END;
$$;

CREATE OR REPLACE FUNCTION public._farm_track_upgrade_cost(p_track text, p_current_level int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_track, '')))
    WHEN 'land' THEN CASE p_current_level WHEN 1 THEN 15000::bigint WHEN 2 THEN 45000::bigint WHEN 3 THEN 120000::bigint ELSE 0::bigint END
    WHEN 'irrigation' THEN CASE p_current_level WHEN 1 THEN 12000::bigint WHEN 2 THEN 38000::bigint WHEN 3 THEN 105000::bigint ELSE 0::bigint END
    WHEN 'fertilizer' THEN CASE p_current_level WHEN 1 THEN 14000::bigint WHEN 2 THEN 42000::bigint WHEN 3 THEN 115000::bigint ELSE 0::bigint END
    WHEN 'silo' THEN CASE p_current_level WHEN 1 THEN 10000::bigint WHEN 2 THEN 35000::bigint WHEN 3 THEN 95000::bigint ELSE 0::bigint END
    ELSE 0::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._farm_worker_hire_cost(p_current_workers int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_current_workers, 0)
    WHEN 0 THEN 12000::bigint
    WHEN 1 THEN 28000::bigint
    WHEN 2 THEN 60000::bigint
    WHEN 3 THEN 120000::bigint
    ELSE 0::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._farm_item_base_sell(p_item_key text)
RETURNS int
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean text := lower(trim(COALESCE(p_item_key, '')));
  v_price int;
  v_glob public.farm_global_config%ROWTYPE;
BEGIN
  SELECT unit_sell_cash INTO v_price FROM public.farm_crop_configs WHERE crop_key = v_clean;
  IF FOUND THEN RETURN v_price; END IF;

  SELECT unit_sell_cash INTO v_price FROM public.farm_recipe_configs WHERE recipe_key = v_clean;
  IF FOUND THEN RETURN v_price; END IF;

  SELECT * INTO v_glob FROM public.farm_global_config WHERE id = 1;
  IF v_clean = 'milk' THEN RETURN COALESCE(v_glob.milk_sell_cash, 35); END IF;
  IF v_clean = 'eggs' THEN RETURN COALESCE(v_glob.eggs_sell_cash, 45); END IF;
  RETURN 0;
END;
$$;

-- 4. Update recalculate_player_power_score so farm reputation & upgrades persist across city recalculations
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

  v_total_power := GREATEST(
    0,
    COALESCE(v_gear_power, 0)
    + COALESCE(v_building_power, 0)
    + COALESCE(v_troop_power, 0)
    + COALESCE(v_farm_power, 0)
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

-- 5. Contract Generator & Smart Inventory Matcher
CREATE OR REPLACE FUNCTION public._farm_generate_contract_slot(
  p_user_id uuid,
  p_slot_index int,
  p_force_saffron boolean,
  p_now timestamptz
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_client public.farm_client_configs%ROWTYPE;
  v_roll double precision := random();
  v_item_count int;
  v_items jsonb := '[]'::jsonb;
  v_used_keys text[] := ARRAY[]::text[];
  v_item_key text;
  v_qty int;
  v_base_sell int;
  v_raw_value bigint := 0;
  v_reward_cash bigint := 0;
  v_rep_reward int := 0;
  v_inv_keys text[];
  v_all_keys text[] := ARRAY[
    'wheat', 'tomato', 'strawberry', 'coffee_beans', 'medjool_dates', 'saffron',
    'bakery_basket', 'tomato_paste', 'strawberry_jam', 'specialty_coffee',
    'royal_dates_box', 'saffron_extract', 'milk', 'eggs'
  ];
  v_i int;
BEGIN
  IF p_force_saffron THEN
    SELECT * INTO v_client
    FROM public.farm_client_configs
    WHERE enabled = true AND client_key IN ('pharma_labs', 'hotels')
    ORDER BY random()
    LIMIT 1;
  ELSE
    SELECT * INTO v_client
    FROM public.farm_client_configs
    WHERE enabled = true
    ORDER BY random()
    LIMIT 1;
  END IF;

  IF NOT FOUND THEN
    SELECT * INTO v_client FROM public.farm_client_configs ORDER BY sort_order LIMIT 1;
  END IF;

  -- PDF probabilities: 20% 1 item, 50% 2 items, 30% 3 items
  IF v_roll < 0.20 THEN
    v_item_count := 1;
  ELSIF v_roll < 0.70 THEN
    v_item_count := 2;
  ELSE
    v_item_count := 3;
  END IF;

  SELECT COALESCE(ARRAY_AGG(item_key), ARRAY[]::text[])
  INTO v_inv_keys
  FROM public.player_farm_inventory
  WHERE user_id = p_user_id AND quantity > 0;

  FOR v_i IN 1..v_item_count LOOP
    v_item_key := NULL;

    IF v_i = 1 AND p_force_saffron THEN
      IF random() < 0.5 THEN
        v_item_key := 'saffron_extract';
      ELSE
        v_item_key := 'saffron';
      END IF;
    ELSIF array_length(v_inv_keys, 1) IS NOT NULL AND random() < 0.55 THEN
      SELECT k INTO v_item_key
      FROM unnest(v_inv_keys) AS k
      WHERE NOT (k = ANY(v_used_keys))
      ORDER BY random()
      LIMIT 1;
    END IF;

    IF v_item_key IS NULL THEN
      SELECT k INTO v_item_key
      FROM unnest(v_all_keys) AS k
      WHERE NOT (k = ANY(v_used_keys))
      ORDER BY random()
      LIMIT 1;
    END IF;

    EXIT WHEN v_item_key IS NULL;
    v_used_keys := array_append(v_used_keys, v_item_key);

    IF v_item_key IN ('saffron_extract', 'royal_dates_box', 'specialty_coffee', 'strawberry_jam', 'tomato_paste', 'bakery_basket') THEN
      v_qty := 1 + floor(random() * 4)::int;
    ELSIF v_item_key IN ('saffron', 'medjool_dates') THEN
      v_qty := 3 + floor(random() * 6)::int;
    ELSE
      v_qty := 5 + floor(random() * 14)::int;
    END IF;

    v_base_sell := GREATEST(1, public._farm_item_base_sell(v_item_key));
    v_raw_value := v_raw_value + (v_qty::bigint * v_base_sell::bigint);
    v_items := v_items || jsonb_build_array(jsonb_build_object('item_key', v_item_key, 'qty', v_qty));
  END LOOP;

  v_reward_cash := GREATEST(1::bigint, ROUND(v_raw_value::numeric * v_client.bonus_multiplier)::bigint);
  v_rep_reward := jsonb_array_length(v_items) * v_client.rep_per_item;

  INSERT INTO public.player_farm_contracts (
    user_id, slot_index, client_key, items, bonus_multiplier,
    reward_cash, reputation_reward, is_saffron_guaranteed, created_at
  )
  VALUES (
    p_user_id, p_slot_index, v_client.client_key, v_items, v_client.bonus_multiplier,
    v_reward_cash, v_rep_reward, p_force_saffron, p_now
  )
  ON CONFLICT (user_id, slot_index) DO UPDATE SET
    client_key = EXCLUDED.client_key,
    items = EXCLUDED.items,
    bonus_multiplier = EXCLUDED.bonus_multiplier,
    reward_cash = EXCLUDED.reward_cash,
    reputation_reward = EXCLUDED.reputation_reward,
    is_saffron_guaranteed = EXCLUDED.is_saffron_guaranteed,
    created_at = EXCLUDED.created_at;
END;
$$;

-- 6. Internal State Synchronizer (Cairo Reset, Livestock, Compost Pit, Auto-Harvest Workers)
CREATE OR REPLACE FUNCTION public._farm_sync_locked(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_farm public.player_farms%ROWTYPE;
  v_glob public.farm_global_config%ROWTYPE;
  v_cairo_today date := (p_now AT TIME ZONE 'Africa/Cairo')::date;
  v_silo_cap int;
  v_silo_used int := 0;
  v_free_space int := 0;
  v_ticks int := 0;
  v_milk_added int := 0;
  v_eggs_added int := 0;
  v_compost_added int := 0;
  v_compost_per_tick int := 0;
  v_auto_harvested int := 0;
  v_plot record;
BEGIN
  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RETURN jsonb_build_object(
      'auto_harvested_plots', 0,
      'milk_added', 0,
      'eggs_added', 0,
      'compost_added', 0
    );
  END IF;

  SELECT * INTO v_glob FROM public.farm_global_config WHERE id = 1;

  -- Cairo midnight daily sales cap reset (inventory and contracts stay untouched)
  IF v_farm.daily_sales_date IS DISTINCT FROM v_cairo_today THEN
    UPDATE public.player_farms
    SET daily_sales_cash = 0,
        daily_sales_date = v_cairo_today,
        updated_at = p_now
    WHERE user_id = p_user_id;
    v_farm.daily_sales_cash := 0;
    v_farm.daily_sales_date := v_cairo_today;
  END IF;

  v_silo_cap := public._farm_silo_capacity(v_farm.silo_level);
  SELECT COALESCE(SUM(quantity), 0)::int INTO v_silo_used
  FROM public.player_farm_inventory
  WHERE user_id = p_user_id;

  -- A) Compost Pit Generation (cows -> 1-3 compost every 4 min, max pit = 25)
  IF v_farm.cows_count > 0 THEN
    v_ticks := FLOOR(EXTRACT(EPOCH FROM (p_now - v_farm.last_compost_sync_at)) / v_glob.compost_interval_secs)::int;
    IF v_ticks > 0 THEN
      IF v_farm.compost_count < v_glob.compost_max_pit THEN
        v_compost_per_tick := LEAST(3, GREATEST(1, CEIL(v_farm.cows_count::numeric / 2.5)::int));
        v_compost_added := LEAST(v_glob.compost_max_pit - v_farm.compost_count, v_ticks * v_compost_per_tick);
        UPDATE public.player_farms
        SET compost_count = compost_count + v_compost_added,
            last_compost_sync_at = last_compost_sync_at + make_interval(secs => v_ticks * v_glob.compost_interval_secs),
            updated_at = p_now
        WHERE user_id = p_user_id;
      ELSE
        UPDATE public.player_farms
        SET last_compost_sync_at = p_now,
            updated_at = p_now
        WHERE user_id = p_user_id;
      END IF;
    END IF;
  END IF;

  -- B) Dairy Cows Milk Production (every 90s, paused if Silo full)
  IF v_farm.cows_count > 0 THEN
    v_ticks := FLOOR(EXTRACT(EPOCH FROM (p_now - v_farm.last_milk_sync_at)) / v_glob.cow_interval_secs)::int;
    IF v_ticks > 0 THEN
      v_free_space := GREATEST(0, v_silo_cap - v_silo_used);
      IF v_free_space > 0 THEN
        v_milk_added := LEAST(v_free_space, v_ticks * v_farm.cows_count * v_glob.cow_milk_per_tick);
        IF v_milk_added > 0 THEN
          INSERT INTO public.player_farm_inventory (user_id, item_key, quantity, updated_at)
          VALUES (p_user_id, 'milk', v_milk_added, p_now)
          ON CONFLICT (user_id, item_key) DO UPDATE SET
            quantity = public.player_farm_inventory.quantity + EXCLUDED.quantity,
            updated_at = p_now;
          v_silo_used := v_silo_used + v_milk_added;
        END IF;
        UPDATE public.player_farms
        SET last_milk_sync_at = last_milk_sync_at + make_interval(secs => v_ticks * v_glob.cow_interval_secs),
            updated_at = p_now
        WHERE user_id = p_user_id;
      ELSE
        UPDATE public.player_farms
        SET last_milk_sync_at = p_now,
            updated_at = p_now
        WHERE user_id = p_user_id;
      END IF;
    END IF;
  END IF;

  -- C) Laying Hens Egg Production (every 120s, paused if Silo full)
  IF v_farm.hens_count > 0 THEN
    v_ticks := FLOOR(EXTRACT(EPOCH FROM (p_now - v_farm.last_eggs_sync_at)) / v_glob.hen_interval_secs)::int;
    IF v_ticks > 0 THEN
      v_free_space := GREATEST(0, v_silo_cap - v_silo_used);
      IF v_free_space > 0 THEN
        v_eggs_added := LEAST(v_free_space, v_ticks * v_farm.hens_count * v_glob.hen_eggs_per_tick);
        IF v_eggs_added > 0 THEN
          INSERT INTO public.player_farm_inventory (user_id, item_key, quantity, updated_at)
          VALUES (p_user_id, 'eggs', v_eggs_added, p_now)
          ON CONFLICT (user_id, item_key) DO UPDATE SET
            quantity = public.player_farm_inventory.quantity + EXCLUDED.quantity,
            updated_at = p_now;
          v_silo_used := v_silo_used + v_eggs_added;
        END IF;
        UPDATE public.player_farms
        SET last_eggs_sync_at = last_eggs_sync_at + make_interval(secs => v_ticks * v_glob.hen_interval_secs),
            updated_at = p_now
        WHERE user_id = p_user_id;
      ELSE
        UPDATE public.player_farms
        SET last_eggs_sync_at = p_now,
            updated_at = p_now
        WHERE user_id = p_user_id;
      END IF;
    END IF;
  END IF;

  -- D) Auto-Harvest Workers (each worker covers 4 plots up to workers_count * 4)
  IF v_farm.workers_count > 0 THEN
    FOR v_plot IN
      SELECT plot_index, crop_key, expected_yield
      FROM public.player_farm_plots
      WHERE user_id = p_user_id
        AND crop_key IS NOT NULL
        AND ready_at IS NOT NULL
        AND ready_at <= p_now
        AND plot_index <= (v_farm.workers_count * v_glob.plots_per_worker)
      ORDER BY plot_index ASC
      FOR UPDATE
    LOOP
      IF v_silo_used + v_plot.expected_yield <= v_silo_cap THEN
        INSERT INTO public.player_farm_inventory (user_id, item_key, quantity, updated_at)
        VALUES (p_user_id, v_plot.crop_key, v_plot.expected_yield, p_now)
        ON CONFLICT (user_id, item_key) DO UPDATE SET
          quantity = public.player_farm_inventory.quantity + EXCLUDED.quantity,
          updated_at = p_now;

        UPDATE public.player_farm_plots
        SET crop_key = NULL,
            planted_at = NULL,
            ready_at = NULL,
            expected_yield = 0,
            updated_at = p_now
        WHERE user_id = p_user_id AND plot_index = v_plot.plot_index;

        v_silo_used := v_silo_used + v_plot.expected_yield;
        v_auto_harvested := v_auto_harvested + 1;
      END IF;
    END LOOP;
  END IF;

  RETURN jsonb_build_object(
    'auto_harvested_plots', v_auto_harvested,
    'milk_added', v_milk_added,
    'eggs_added', v_eggs_added,
    'compost_added', v_compost_added
  );
END;
$$;

-- 7. RPC 1: Activate Land Reclamation License (4 Plots + 500 Silo + 50 Persistent B2B Contracts)
CREATE OR REPLACE FUNCTION public.activate_farm_license(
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
  v_owned_count int := 0;
  v_profile_json jsonb;
  v_glob public.farm_global_config%ROWTYPE;
  v_farm public.player_farms%ROWTYPE;
  v_cash bigint := 0;
  v_cairo_today date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
  v_slot int;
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
  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT COUNT(*)::int FROM public.player_buildings WHERE %I = $1 AND building_key = ''farm'' AND level >= 1',
    v_owner_col
  ) INTO v_owned_count USING v_user_id;

  IF COALESCE(v_owned_count, 0) <= 0 THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Construct the Farm building in your city first';
  END IF;

  SELECT * INTO v_glob FROM public.farm_global_config WHERE id = 1;

  INSERT INTO public.player_farms (user_id, daily_sales_date, last_milk_sync_at, last_eggs_sync_at, last_compost_sync_at)
  VALUES (v_user_id, v_cairo_today, v_now, v_now, v_now)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF v_farm.license_active THEN
    v_result := jsonb_build_object('success', true, 'already_active', true, 'server_now_utc', v_now);
    RETURN v_result;
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_glob.license_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for Farm Reclamation License';
  END IF;

  IF v_glob.license_cost_cash > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash - v_glob.license_cost_cash
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_farms
  SET license_active = true,
      license_activated_at = v_now,
      daily_sales_date = v_cairo_today,
      last_milk_sync_at = v_now,
      last_eggs_sync_at = v_now,
      last_compost_sync_at = v_now,
      updated_at = v_now
  WHERE user_id = v_user_id;

  FOR v_slot IN 1..4 LOOP
    INSERT INTO public.player_farm_plots (user_id, plot_index)
    VALUES (v_user_id, v_slot)
    ON CONFLICT (user_id, plot_index) DO NOTHING;
  END LOOP;

  FOR v_slot IN 1..v_glob.total_contract_slots LOOP
    PERFORM public._farm_generate_contract_slot(
      v_user_id,
      v_slot,
      v_slot <= v_glob.guaranteed_saffron_slots,
      v_now
    );
  END LOOP;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'cash_spent', v_glob.license_cost_cash,
    'plots_unlocked', 4,
    'contracts_generated', v_glob.total_contract_slots,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'activate_farm_license', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 8. RPC 2: Sync Farm State (Livestock, Compost, Workers, Cairo Reset)
CREATE OR REPLACE FUNCTION public.sync_farm_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_sync jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  v_sync := public._farm_sync_locked(v_user_id, v_now);
  RETURN v_sync || jsonb_build_object('success', true, 'server_now_utc', v_now);
END;
$$;

-- 9. RPC 3: Plant Single Plot
CREATE OR REPLACE FUNCTION public.plant_farm_plot(
  p_plot_index int,
  p_crop_key text,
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
  v_clean_crop text := lower(trim(COALESCE(p_crop_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_farm public.player_farms%ROWTYPE;
  v_crop public.farm_crop_configs%ROWTYPE;
  v_plot public.player_farm_plots%ROWTYPE;
  v_cash bigint := 0;
  v_reduction_pct int := 0;
  v_bonus_pct int := 0;
  v_effective_secs int := 0;
  v_expected_yield int := 0;
  v_ready_at timestamptz;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  SELECT * INTO v_crop FROM public.farm_crop_configs WHERE crop_key = v_clean_crop AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_CROP_KEY:Unknown crop %', v_clean_crop;
  END IF;

  IF p_plot_index < 1 OR p_plot_index > (v_farm.land_level * 4) THEN
    RAISE EXCEPTION 'PLOT_LOCKED:Plot % is not unlocked yet', p_plot_index;
  END IF;

  SELECT * INTO v_plot
  FROM public.player_farm_plots
  WHERE user_id = v_user_id AND plot_index = p_plot_index
  FOR UPDATE;

  IF NOT FOUND THEN
    INSERT INTO public.player_farm_plots (user_id, plot_index) VALUES (v_user_id, p_plot_index);
    SELECT * INTO v_plot FROM public.player_farm_plots WHERE user_id = v_user_id AND plot_index = p_plot_index FOR UPDATE;
  END IF;

  IF v_plot.crop_key IS NOT NULL THEN
    RAISE EXCEPTION 'PLOT_OCCUPIED:Plot is already planted';
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_crop.seed_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for seeds';
  END IF;

  v_reduction_pct := public._farm_irrigation_reduction_pct(v_farm.irrigation_level);
  v_bonus_pct := public._farm_fertilizer_bonus_pct(v_farm.fertilizer_level);
  v_effective_secs := GREATEST(10, ROUND(v_crop.base_duration_secs::numeric * (100 - v_reduction_pct)::numeric / 100.0)::int);
  v_expected_yield := GREATEST(1, ROUND(v_crop.base_yield::numeric * (100 + v_bonus_pct)::numeric / 100.0)::int);
  v_ready_at := v_now + make_interval(secs => v_effective_secs);

  UPDATE public.player_profiles
  SET cash = cash - v_crop.seed_cost_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_farm_plots
  SET crop_key = v_clean_crop,
      planted_at = v_now,
      ready_at = v_ready_at,
      expected_yield = v_expected_yield,
      updated_at = v_now
  WHERE user_id = v_user_id AND plot_index = p_plot_index;

  v_result := jsonb_build_object(
    'success', true,
    'plot_index', p_plot_index,
    'crop_key', v_clean_crop,
    'cash_spent', v_crop.seed_cost_cash,
    'ready_at', v_ready_at,
    'expected_yield', v_expected_yield,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'plant_farm_plot', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 10. RPC 4: Plant All Empty Plots
CREATE OR REPLACE FUNCTION public.plant_all_farm_plots(
  p_crop_key text,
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
  v_clean_crop text := lower(trim(COALESCE(p_crop_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_farm public.player_farms%ROWTYPE;
  v_crop public.farm_crop_configs%ROWTYPE;
  v_cash bigint := 0;
  v_reduction_pct int := 0;
  v_bonus_pct int := 0;
  v_effective_secs int := 0;
  v_expected_yield int := 0;
  v_ready_at timestamptz;
  v_empty_count int := 0;
  v_max_affordable int := 0;
  v_planted_count int := 0;
  v_cash_spent bigint := 0;
  v_plot record;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  SELECT * INTO v_crop FROM public.farm_crop_configs WHERE crop_key = v_clean_crop AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_CROP_KEY:Unknown crop %', v_clean_crop;
  END IF;

  SELECT COUNT(*)::int INTO v_empty_count
  FROM public.player_farm_plots
  WHERE user_id = v_user_id AND plot_index <= (v_farm.land_level * 4) AND crop_key IS NULL;

  IF v_empty_count <= 0 THEN
    RAISE EXCEPTION 'NO_EMPTY_PLOTS:All unlocked plots are currently occupied';
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  v_max_affordable := FLOOR(v_cash::numeric / v_crop.seed_cost_cash::numeric)::int;
  IF v_max_affordable <= 0 THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to plant seeds';
  END IF;

  v_reduction_pct := public._farm_irrigation_reduction_pct(v_farm.irrigation_level);
  v_bonus_pct := public._farm_fertilizer_bonus_pct(v_farm.fertilizer_level);
  v_effective_secs := GREATEST(10, ROUND(v_crop.base_duration_secs::numeric * (100 - v_reduction_pct)::numeric / 100.0)::int);
  v_expected_yield := GREATEST(1, ROUND(v_crop.base_yield::numeric * (100 + v_bonus_pct)::numeric / 100.0)::int);
  v_ready_at := v_now + make_interval(secs => v_effective_secs);

  FOR v_plot IN
    SELECT plot_index
    FROM public.player_farm_plots
    WHERE user_id = v_user_id AND plot_index <= (v_farm.land_level * 4) AND crop_key IS NULL
    ORDER BY plot_index ASC
    LIMIT v_max_affordable
    FOR UPDATE
  LOOP
    UPDATE public.player_farm_plots
    SET crop_key = v_clean_crop,
        planted_at = v_now,
        ready_at = v_ready_at,
        expected_yield = v_expected_yield,
        updated_at = v_now
    WHERE user_id = v_user_id AND plot_index = v_plot.plot_index;
    v_planted_count := v_planted_count + 1;
  END LOOP;

  v_cash_spent := v_planted_count::bigint * v_crop.seed_cost_cash;
  UPDATE public.player_profiles
  SET cash = cash - v_cash_spent
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'planted_count', v_planted_count,
    'crop_key', v_clean_crop,
    'cash_spent', v_cash_spent,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'plant_all_farm_plots', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 11. RPC 5: Apply Organic Compost (-35% remaining growth time across all active plots, min 30s)
CREATE OR REPLACE FUNCTION public.apply_farm_compost(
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
  v_glob public.farm_global_config%ROWTYPE;
  v_farm public.player_farms%ROWTYPE;
  v_boosted_count int := 0;
  v_plot record;
  v_rem_secs int;
  v_new_rem int;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.farm_global_config WHERE id = 1;
  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  IF v_farm.compost_count < v_glob.compost_boost_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_COMPOST:Need % compost units to apply boost', v_glob.compost_boost_cost;
  END IF;

  FOR v_plot IN
    SELECT plot_index, ready_at
    FROM public.player_farm_plots
    WHERE user_id = v_user_id
      AND crop_key IS NOT NULL
      AND ready_at IS NOT NULL
      AND ready_at > v_now
    FOR UPDATE
  LOOP
    v_rem_secs := CEIL(EXTRACT(EPOCH FROM (v_plot.ready_at - v_now)))::int;
    v_new_rem := GREATEST(
      v_glob.compost_min_remaining_secs,
      FLOOR(v_rem_secs::numeric * (100 - v_glob.compost_reduction_pct)::numeric / 100.0)::int
    );
    UPDATE public.player_farm_plots
    SET ready_at = v_now + make_interval(secs => LEAST(v_rem_secs, v_new_rem)),
        updated_at = v_now
    WHERE user_id = v_user_id AND plot_index = v_plot.plot_index;
    v_boosted_count := v_boosted_count + 1;
  END LOOP;

  IF v_boosted_count <= 0 THEN
    RAISE EXCEPTION 'NO_GROWING_PLOTS:No active growing crops to accelerate';
  END IF;

  UPDATE public.player_farms
  SET compost_count = compost_count - v_glob.compost_boost_cost,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'compost_spent', v_glob.compost_boost_cost,
    'boosted_plots', v_boosted_count,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'apply_farm_compost', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 12. RPC 6 & 7: Manual Harvest Single Plot & Harvest All
CREATE OR REPLACE FUNCTION public.harvest_farm_plot(
  p_plot_index int,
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
  v_farm public.player_farms%ROWTYPE;
  v_plot public.player_farm_plots%ROWTYPE;
  v_silo_cap int;
  v_silo_used int;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  SELECT * INTO v_plot
  FROM public.player_farm_plots
  WHERE user_id = v_user_id AND plot_index = p_plot_index
  FOR UPDATE;

  IF NOT FOUND OR v_plot.crop_key IS NULL THEN
    RAISE EXCEPTION 'PLOT_EMPTY:No crop planted in this plot';
  END IF;

  IF v_plot.ready_at > v_now THEN
    RAISE EXCEPTION 'CROP_NOT_READY:Crop is still growing';
  END IF;

  v_silo_cap := public._farm_silo_capacity(v_farm.silo_level);
  SELECT COALESCE(SUM(quantity), 0)::int INTO v_silo_used
  FROM public.player_farm_inventory
  WHERE user_id = v_user_id;

  IF v_silo_used + v_plot.expected_yield > v_silo_cap THEN
    RAISE EXCEPTION 'SILO_FULL:Not enough Silo capacity';
  END IF;

  INSERT INTO public.player_farm_inventory (user_id, item_key, quantity, updated_at)
  VALUES (v_user_id, v_plot.crop_key, v_plot.expected_yield, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_farm_inventory.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  UPDATE public.player_farm_plots
  SET crop_key = NULL,
      planted_at = NULL,
      ready_at = NULL,
      expected_yield = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND plot_index = p_plot_index;

  v_result := jsonb_build_object(
    'success', true,
    'plot_index', p_plot_index,
    'crop_key', v_plot.crop_key,
    'harvested_qty', v_plot.expected_yield,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'harvest_farm_plot', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.harvest_all_farm_plots(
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
  v_farm public.player_farms%ROWTYPE;
  v_silo_cap int;
  v_silo_used int;
  v_ready_count int := 0;
  v_harvested_plots int := 0;
  v_harvested_units int := 0;
  v_plot record;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  v_silo_cap := public._farm_silo_capacity(v_farm.silo_level);
  SELECT COALESCE(SUM(quantity), 0)::int INTO v_silo_used
  FROM public.player_farm_inventory
  WHERE user_id = v_user_id;

  FOR v_plot IN
    SELECT plot_index, crop_key, expected_yield
    FROM public.player_farm_plots
    WHERE user_id = v_user_id
      AND crop_key IS NOT NULL
      AND ready_at IS NOT NULL
      AND ready_at <= v_now
    ORDER BY plot_index ASC
    FOR UPDATE
  LOOP
    v_ready_count := v_ready_count + 1;
    IF v_silo_used + v_plot.expected_yield <= v_silo_cap THEN
      INSERT INTO public.player_farm_inventory (user_id, item_key, quantity, updated_at)
      VALUES (v_user_id, v_plot.crop_key, v_plot.expected_yield, v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE SET
        quantity = public.player_farm_inventory.quantity + EXCLUDED.quantity,
        updated_at = v_now;

      UPDATE public.player_farm_plots
      SET crop_key = NULL,
          planted_at = NULL,
          ready_at = NULL,
          expected_yield = 0,
          updated_at = v_now
      WHERE user_id = v_user_id AND plot_index = v_plot.plot_index;

      v_silo_used := v_silo_used + v_plot.expected_yield;
      v_harvested_plots := v_harvested_plots + 1;
      v_harvested_units := v_harvested_units + v_plot.expected_yield;
    END IF;
  END LOOP;

  IF v_ready_count > 0 AND v_harvested_plots = 0 THEN
    RAISE EXCEPTION 'SILO_FULL:Silo is full; process or sell items before harvesting';
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'harvested_plots', v_harvested_plots,
    'harvested_units', v_harvested_units,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'harvest_all_farm_plots', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 13. RPC 8: Bullion Speedup for Active Plot (Unified compute_bullion_speedup_cost)
CREATE OR REPLACE FUNCTION public.speedup_farm_plot(
  p_plot_index int,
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

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant plot finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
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

-- 14. RPC 9: Upgrade Farm Track (land, irrigation, fertilizer, silo — Lv 1..4)
CREATE OR REPLACE FUNCTION public.upgrade_farm_track(
  p_track text,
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
  v_clean_track text := lower(trim(COALESCE(p_track, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_farm public.player_farms%ROWTYPE;
  v_curr_level int;
  v_new_level int;
  v_cost bigint;
  v_cash bigint;
  v_slot int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_clean_track NOT IN ('land', 'irrigation', 'fertilizer', 'silo') THEN
    RAISE EXCEPTION 'INVALID_TRACK:Invalid farm upgrade track %', v_clean_track;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  v_curr_level := CASE v_clean_track
    WHEN 'land' THEN v_farm.land_level
    WHEN 'irrigation' THEN v_farm.irrigation_level
    WHEN 'fertilizer' THEN v_farm.fertilizer_level
    ELSE v_farm.silo_level
  END;

  IF v_curr_level >= 4 THEN
    RAISE EXCEPTION 'MAX_LEVEL:Track % is already at max level 4', v_clean_track;
  END IF;

  v_cost := public._farm_track_upgrade_cost(v_clean_track, v_curr_level);
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for farm upgrade';
  END IF;

  v_new_level := v_curr_level + 1;

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_farms
  SET land_level = CASE WHEN v_clean_track = 'land' THEN v_new_level ELSE land_level END,
      irrigation_level = CASE WHEN v_clean_track = 'irrigation' THEN v_new_level ELSE irrigation_level END,
      fertilizer_level = CASE WHEN v_clean_track = 'fertilizer' THEN v_new_level ELSE fertilizer_level END,
      silo_level = CASE WHEN v_clean_track = 'silo' THEN v_new_level ELSE silo_level END,
      updated_at = v_now
  WHERE user_id = v_user_id;

  IF v_clean_track = 'land' THEN
    FOR v_slot IN ((v_curr_level * 4) + 1)..(v_new_level * 4) LOOP
      INSERT INTO public.player_farm_plots (user_id, plot_index)
      VALUES (v_user_id, v_slot)
      ON CONFLICT (user_id, plot_index) DO NOTHING;
    END LOOP;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'track', v_clean_track,
    'new_level', v_new_level,
    'cash_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'upgrade_farm_track', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 15. RPC 10: Hire Auto-Harvest Worker (Max 4)
CREATE OR REPLACE FUNCTION public.hire_farm_worker(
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
  v_profile_json jsonb;
  v_glob public.farm_global_config%ROWTYPE;
  v_farm public.player_farms%ROWTYPE;
  v_cost bigint;
  v_cash bigint;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.farm_global_config WHERE id = 1;
  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  IF v_farm.workers_count >= v_glob.worker_max_count THEN
    RAISE EXCEPTION 'MAX_WORKERS:Maximum auto-harvest workers reached';
  END IF;

  v_cost := public._farm_worker_hire_cost(v_farm.workers_count);
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to hire worker';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_farms
  SET workers_count = workers_count + 1,
      updated_at = v_now
  WHERE user_id = v_user_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'new_workers_count', v_farm.workers_count + 1,
    'cash_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'hire_farm_worker', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 16. RPC 11: Buy Livestock (cow max 8, hen max 10)
CREATE OR REPLACE FUNCTION public.buy_farm_livestock(
  p_animal_type text,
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
  v_clean_type text := lower(trim(COALESCE(p_animal_type, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.farm_global_config%ROWTYPE;
  v_farm public.player_farms%ROWTYPE;
  v_cost bigint;
  v_cash bigint;
  v_new_count int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_clean_type NOT IN ('cow', 'hen') THEN
    RAISE EXCEPTION 'INVALID_ANIMAL_TYPE:Animal type must be cow or hen';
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.farm_global_config WHERE id = 1;
  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  IF v_clean_type = 'cow' THEN
    IF v_farm.cows_count >= v_glob.cow_max_count THEN
      RAISE EXCEPTION 'MAX_LIVESTOCK:Maximum Holstein cows reached';
    END IF;
    v_cost := ROUND(v_glob.cow_base_cost_cash::numeric * POWER(v_glob.cow_cost_growth, v_farm.cows_count))::bigint;
    v_new_count := v_farm.cows_count + 1;
  ELSE
    IF v_farm.hens_count >= v_glob.hen_max_count THEN
      RAISE EXCEPTION 'MAX_LIVESTOCK:Maximum laying hen coops reached';
    END IF;
    v_cost := ROUND(v_glob.hen_base_cost_cash::numeric * POWER(v_glob.hen_cost_growth, v_farm.hens_count))::bigint;
    v_new_count := v_farm.hens_count + 1;
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for livestock purchase';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  IF v_clean_type = 'cow' THEN
    UPDATE public.player_farms
    SET cows_count = v_new_count,
        last_milk_sync_at = CASE WHEN cows_count = 0 THEN v_now ELSE last_milk_sync_at END,
        last_compost_sync_at = CASE WHEN cows_count = 0 THEN v_now ELSE last_compost_sync_at END,
        updated_at = v_now
    WHERE user_id = v_user_id;
  ELSE
    UPDATE public.player_farms
    SET hens_count = v_new_count,
        last_eggs_sync_at = CASE WHEN hens_count = 0 THEN v_now ELSE last_eggs_sync_at END,
        updated_at = v_now
    WHERE user_id = v_user_id;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'animal_type', v_clean_type,
    'new_count', v_new_count,
    'cash_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'buy_farm_livestock', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 17. RPC 12: Instant Agro-Processing Workshop Recipe
CREATE OR REPLACE FUNCTION public.process_farm_recipe(
  p_recipe_key text,
  p_batches int DEFAULT 1,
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
  v_clean_recipe text := lower(trim(COALESCE(p_recipe_key, '')));
  v_batches int := GREATEST(1, COALESCE(p_batches, 1));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_farm public.player_farms%ROWTYPE;
  v_recipe public.farm_recipe_configs%ROWTYPE;
  v_inv_qty int := 0;
  v_needed_input int := 0;
  v_produced_output int := 0;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  SELECT * INTO v_recipe FROM public.farm_recipe_configs WHERE recipe_key = v_clean_recipe AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_RECIPE_KEY:Unknown workshop recipe %', v_clean_recipe;
  END IF;

  v_needed_input := v_recipe.input_qty * v_batches;
  v_produced_output := v_recipe.output_qty * v_batches;

  SELECT COALESCE(quantity, 0) INTO v_inv_qty
  FROM public.player_farm_inventory
  WHERE user_id = v_user_id AND item_key = v_recipe.input_item_key
  FOR UPDATE;

  IF COALESCE(v_inv_qty, 0) < v_needed_input THEN
    RAISE EXCEPTION 'INSUFFICIENT_INVENTORY:Not enough raw materials in Silo';
  END IF;

  UPDATE public.player_farm_inventory
  SET quantity = quantity - v_needed_input,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_recipe.input_item_key;

  INSERT INTO public.player_farm_inventory (user_id, item_key, quantity, updated_at)
  VALUES (v_user_id, v_recipe.recipe_key, v_produced_output, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_farm_inventory.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  v_result := jsonb_build_object(
    'success', true,
    'recipe_key', v_recipe.recipe_key,
    'consumed_qty', v_needed_input,
    'produced_qty', v_produced_output,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'process_farm_recipe', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 18. RPC 13: Deliver B2B Supply Contract (With Instant Replacement + Cairo Daily Cap)
CREATE OR REPLACE FUNCTION public.deliver_farm_contract(
  p_contract_id uuid,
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
  v_profile_json jsonb;
  v_glob public.farm_global_config%ROWTYPE;
  v_farm public.player_farms%ROWTYPE;
  v_contract public.player_farm_contracts%ROWTYPE;
  v_daily_cap bigint;
  v_item jsonb;
  v_item_key text;
  v_req_qty int;
  v_owned_qty int;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.farm_global_config WHERE id = 1;
  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  SELECT * INTO v_contract
  FROM public.player_farm_contracts
  WHERE id = p_contract_id AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'CONTRACT_NOT_FOUND:Contract no longer exists';
  END IF;

  v_daily_cap := v_glob.base_daily_sales_cap_cash + ((v_farm.land_level - 1) * v_glob.daily_cap_per_land_level);
  IF v_farm.daily_sales_cash + v_contract.reward_cash > v_daily_cap THEN
    RAISE EXCEPTION 'DAILY_SALES_CAP_REACHED:Cairo daily liquidation cap reached';
  END IF;

  -- Verify all items in Silo first
  FOR v_item IN SELECT * FROM jsonb_array_elements(v_contract.items) LOOP
    v_item_key := lower(trim(v_item->>'item_key'));
    v_req_qty := COALESCE((v_item->>'qty')::int, 1);

    SELECT COALESCE(quantity, 0) INTO v_owned_qty
    FROM public.player_farm_inventory
    WHERE user_id = v_user_id AND item_key = v_item_key
    FOR UPDATE;

    IF COALESCE(v_owned_qty, 0) < v_req_qty THEN
      RAISE EXCEPTION 'INSUFFICIENT_INVENTORY:Missing required quantity of %', v_item_key;
    END IF;
  END LOOP;

  -- Deduct all items
  FOR v_item IN SELECT * FROM jsonb_array_elements(v_contract.items) LOOP
    v_item_key := lower(trim(v_item->>'item_key'));
    v_req_qty := COALESCE((v_item->>'qty')::int, 1);

    UPDATE public.player_farm_inventory
    SET quantity = quantity - v_req_qty,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = v_item_key;
  END LOOP;

  UPDATE public.player_profiles
  SET cash = cash + v_contract.reward_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_farms
  SET reputation = reputation + v_contract.reputation_reward,
      contracts_completed = contracts_completed + 1,
      daily_sales_cash = daily_sales_cash + v_contract.reward_cash,
      updated_at = v_now
  WHERE user_id = v_user_id;

  -- Instant replacement of delivered contract slot
  PERFORM public._farm_generate_contract_slot(
    v_user_id,
    v_contract.slot_index,
    v_contract.is_saffron_guaranteed,
    v_now
  );

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'contract_id', p_contract_id,
    'collected_cash', v_contract.reward_cash,
    'reputation_gained', v_contract.reputation_reward,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'deliver_farm_contract', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 19. RPC 14: Direct Item Liquidation (Subject to Cairo Daily Cap)
CREATE OR REPLACE FUNCTION public.liquidate_farm_item(
  p_item_key text,
  p_quantity int,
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
  v_clean_item text := lower(trim(COALESCE(p_item_key, '')));
  v_qty int := GREATEST(1, COALESCE(p_quantity, 1));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.farm_global_config%ROWTYPE;
  v_farm public.player_farms%ROWTYPE;
  v_unit_price int;
  v_owned_qty int;
  v_revenue bigint;
  v_daily_cap bigint;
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

  PERFORM public._farm_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.farm_global_config WHERE id = 1;
  SELECT * INTO v_farm FROM public.player_farms WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_farm.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the farm license first';
  END IF;

  v_unit_price := public._farm_item_base_sell(v_clean_item);
  IF v_unit_price <= 0 THEN
    RAISE EXCEPTION 'INVALID_ITEM_KEY:Unknown farm item %', v_clean_item;
  END IF;

  SELECT COALESCE(quantity, 0) INTO v_owned_qty
  FROM public.player_farm_inventory
  WHERE user_id = v_user_id AND item_key = v_clean_item
  FOR UPDATE;

  IF COALESCE(v_owned_qty, 0) < v_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_INVENTORY:Not enough units in Silo';
  END IF;

  v_revenue := v_unit_price::bigint * v_qty::bigint;
  v_daily_cap := v_glob.base_daily_sales_cap_cash + ((v_farm.land_level - 1) * v_glob.daily_cap_per_land_level);
  IF v_farm.daily_sales_cash + v_revenue > v_daily_cap THEN
    RAISE EXCEPTION 'DAILY_SALES_CAP_REACHED:Cairo daily liquidation cap reached';
  END IF;

  UPDATE public.player_farm_inventory
  SET quantity = quantity - v_qty,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_clean_item;

  UPDATE public.player_profiles
  SET cash = cash + v_revenue
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_farms
  SET daily_sales_cash = daily_sales_cash + v_revenue,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'item_key', v_clean_item,
    'sold_qty', v_qty,
    'collected_cash', v_revenue,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'liquidate_farm_item', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- Grants for all Farm RPCs
GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.activate_farm_license(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_farm_state() TO authenticated;
GRANT EXECUTE ON FUNCTION public.plant_farm_plot(int, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.plant_all_farm_plots(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.apply_farm_compost(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.harvest_farm_plot(int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.harvest_all_farm_plots(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_farm_plot(int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_farm_track(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.hire_farm_worker(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.buy_farm_livestock(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.process_farm_recipe(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.deliver_farm_contract(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.liquidate_farm_item(text, int, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ----------------------------------------------------------------------------
-- SECTION: supabase\migrations\20261124_step5_7_industrial_trade_hub.sql
-- ----------------------------------------------------------------------------
-- ============================================================================
-- Kings of Money (KOM) - Step 5.7 (Phase B)
-- Industrial Supply Chains (Bottleneck Law) & Global Import/Export Company
-- 5 Sectors x 4 Lines, Free Container Conversion vs -15% Instant Factory Sell,
-- 8 International Goods (Daily Quotas), 7 Buyers (+5%..+9% or -15% Unrequested),
-- Market Saturation (-5%/3 ships, max -25%), 5% Customs, Bullion Speedup
-- ============================================================================

-- 1. Live-Tunable Config Tables
CREATE TABLE IF NOT EXISTS public.trade_global_config (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  license_cost_cash bigint NOT NULL DEFAULT 15000 CHECK (license_cost_cash >= 0),
  base_warehouse_capacity int NOT NULL DEFAULT 10 CHECK (base_warehouse_capacity >= 5),
  warehouse_step int NOT NULL DEFAULT 10 CHECK (warehouse_step >= 1),
  max_warehouse_capacity int NOT NULL DEFAULT 50 CHECK (max_warehouse_capacity >= 10),
  max_concurrent_imports int NOT NULL DEFAULT 2 CHECK (max_concurrent_imports >= 1),
  max_concurrent_exports int NOT NULL DEFAULT 2 CHECK (max_concurrent_exports >= 1),
  max_containers_per_ship int NOT NULL DEFAULT 10 CHECK (max_containers_per_ship >= 1),
  customs_fee_pct int NOT NULL DEFAULT 5 CHECK (customs_fee_pct BETWEEN 0 AND 30),
  factory_instant_sell_fee_pct int NOT NULL DEFAULT 15 CHECK (factory_instant_sell_fee_pct BETWEEN 0 AND 50),
  unrequested_buyer_penalty_pct int NOT NULL DEFAULT 15 CHECK (unrequested_buyer_penalty_pct BETWEEN 0 AND 50),
  saturation_step_shipments int NOT NULL DEFAULT 3 CHECK (saturation_step_shipments >= 1),
  saturation_step_pct int NOT NULL DEFAULT 5 CHECK (saturation_step_pct >= 0),
  saturation_max_pct int NOT NULL DEFAULT 25 CHECK (saturation_max_pct BETWEEN 0 AND 60),
  bottleneck_penalty_per_level_pct int NOT NULL DEFAULT 5 CHECK (bottleneck_penalty_per_level_pct >= 0),
  bottleneck_min_efficiency_pct int NOT NULL DEFAULT 65 CHECK (bottleneck_min_efficiency_pct BETWEEN 25 AND 100),
  factory_base_storage int NOT NULL DEFAULT 600 CHECK (factory_base_storage >= 100),
  factory_storage_per_logistics int NOT NULL DEFAULT 100 CHECK (factory_storage_per_logistics >= 0),
  logistics_speed_pct_per_level int NOT NULL DEFAULT 15 CHECK (logistics_speed_pct_per_level >= 0),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.trade_global_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.trade_good_configs (
  good_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  transport_tier text NOT NULL CHECK (transport_tier IN ('air', 'regional', 'sea', 'ocean')),
  voyage_secs int NOT NULL CHECK (voyage_secs >= 60),
  daily_quota int NULL CHECK (daily_quota IS NULL OR daily_quota >= 1),
  import_price_cash bigint NOT NULL CHECK (import_price_cash > 0),
  export_base_price_cash bigint NOT NULL CHECK (export_base_price_cash > 0),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.trade_good_configs (
  good_key, name_ar, name_en, transport_tier, voyage_secs, daily_quota,
  import_price_cash, export_base_price_cash, sort_order
)
VALUES
  ('luxury_fashion', 'أزياء وملابس ماركات عالمية', 'Luxury Fashion & Apparel', 'air', 2700, NULL, 8000, 11200, 1),
  ('colombian_espresso', 'بن إسبريسو كولومبي فاخر', 'Colombian Espresso Coffee', 'air', 4500, NULL, 13000, 18500, 2),
  ('auto_parts', 'قطع غيار سيارات أوروبية أصلية', 'European Auto Parts', 'regional', 10800, 15, 22000, 31000, 3),
  ('solar_panels', 'ألواح وخلايا طاقة شمسية ألمانية', 'German Solar Panels', 'regional', 18000, 10, 34000, 48000, 4),
  ('luxury_cars', 'سيارات فارهة ومدرعة مستوردة', 'Luxury Armored Cars', 'sea', 28800, 6, 54000, 76000, 5),
  ('industrial_turbines', 'توربينات وخطوط إنتاج صناعية ثقيلة', 'Heavy Industrial Turbines', 'sea', 43200, 4, 82000, 116000, 6),
  ('ai_chips', 'رقائق ومعالجات ذكاء اصطناعي سيليكونية', 'AI Silicon Chips', 'ocean', 64800, 3, 125000, 178000, 7),
  ('gold_rare_metals', 'سبائك ذهب ومعادن نادرة نقية', 'Pure Gold & Rare Metals', 'ocean', 86400, 2, 190000, 272000, 8)
ON CONFLICT (good_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  transport_tier = EXCLUDED.transport_tier,
  voyage_secs = EXCLUDED.voyage_secs,
  daily_quota = EXCLUDED.daily_quota,
  import_price_cash = EXCLUDED.import_price_cash,
  export_base_price_cash = EXCLUDED.export_base_price_cash,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.trade_sector_configs (
  sector_key text PRIMARY KEY,
  sector_name_ar text NOT NULL,
  sector_name_en text NOT NULL,
  line1_name_ar text NOT NULL,
  line1_name_en text NOT NULL,
  line2_name_ar text NOT NULL,
  line2_name_en text NOT NULL,
  line3_name_ar text NOT NULL,
  line3_name_en text NOT NULL,
  line4_name_ar text NOT NULL,
  line4_name_en text NOT NULL,
  output_good_key text NOT NULL REFERENCES public.trade_good_configs(good_key),
  units_per_container int NOT NULL CHECK (units_per_container >= 1),
  base_units_per_hour int NOT NULL CHECK (base_units_per_hour >= 1),
  unit_base_sell_cash int NOT NULL CHECK (unit_base_sell_cash > 0),
  base_line_cost_cash bigint NOT NULL CHECK (base_line_cost_cash > 0),
  max_line_level int NOT NULL DEFAULT 50 CHECK (max_line_level BETWEEN 10 AND 100),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.trade_sector_configs (
  sector_key, sector_name_ar, sector_name_en,
  line1_name_ar, line1_name_en, line2_name_ar, line2_name_en,
  line3_name_ar, line3_name_en, line4_name_ar, line4_name_en,
  output_good_key, units_per_container, base_units_per_hour,
  unit_base_sell_cash, base_line_cost_cash, max_line_level, sort_order
)
VALUES
  ('food_factory', 'الصناعات الغذائية', 'Food Industry',
   'مزارع خام', 'Raw Farms', 'مطاحن ومعالجة', 'Milling & Roasting',
   'تعبئة وتغليف', 'Packaging', 'شاحنات مبردة', 'Cold Trucks',
   'colombian_espresso', 20, 12, 850, 5000, 50, 1),
  ('car_factory', 'تجميع السيارات', 'Automotive Assembly',
   'مناجم حديد ومطاط', 'Iron & Rubber Mines', 'مسابك محركات', 'Engine Foundries',
   'تجميع روبوتي', 'Robotic Assembly', 'ناقلات مركبات', 'Vehicle Carriers',
   'auto_parts', 8, 6, 3200, 16000, 50, 2),
  ('chip_factory', 'أشباه الموصلات والـ AI', 'Semiconductors & AI',
   'تنقية السيليكون', 'Silicon Purification', 'غرف ليزرية', 'Laser Cleanrooms',
   'معالجات AI', 'AI Processors', 'طيران دبلوماسي', 'Diplomatic Air',
   'ai_chips', 40, 20, 1450, 32000, 50, 3),
  ('petrochemicals', 'البتروكيماويات', 'Petrochemicals',
   'منصات حفر', 'Drilling Rigs', 'مصافي تقطير', 'Distillation Refineries',
   'وحدات البلمرة', 'Polymerization Units', 'أنابيب وناقلات', 'Pipelines & Tankers',
   'industrial_turbines', 8, 5, 6800, 48000, 50, 4),
  ('rocket_factory', 'الصناعات الفضائية', 'Aerospace Manufacturing',
   'سبائك تيتانيوم', 'Titanium Alloys', 'محركات دفع', 'Propulsion Engines',
   'تجميع صواريخ', 'Rocket Assembly', 'منصات توجيه', 'Launch Logistics',
   'gold_rare_metals', 12, 4, 9500, 85000, 50, 5)
ON CONFLICT (sector_key) DO UPDATE SET
  sector_name_ar = EXCLUDED.sector_name_ar,
  sector_name_en = EXCLUDED.sector_name_en,
  line1_name_ar = EXCLUDED.line1_name_ar,
  line1_name_en = EXCLUDED.line1_name_en,
  line2_name_ar = EXCLUDED.line2_name_ar,
  line2_name_en = EXCLUDED.line2_name_en,
  line3_name_ar = EXCLUDED.line3_name_ar,
  line3_name_en = EXCLUDED.line3_name_en,
  line4_name_ar = EXCLUDED.line4_name_ar,
  line4_name_en = EXCLUDED.line4_name_en,
  output_good_key = EXCLUDED.output_good_key,
  units_per_container = EXCLUDED.units_per_container,
  base_units_per_hour = EXCLUDED.base_units_per_hour,
  unit_base_sell_cash = EXCLUDED.unit_base_sell_cash,
  base_line_cost_cash = EXCLUDED.base_line_cost_cash,
  max_line_level = EXCLUDED.max_line_level,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.trade_buyer_configs (
  buyer_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  region_ar text NOT NULL,
  region_en text NOT NULL,
  bonus_multiplier numeric(6,3) NOT NULL CHECK (bonus_multiplier >= 1.000),
  requested_goods text[] NOT NULL,
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.trade_buyer_configs (
  buyer_key, name_ar, name_en, region_ar, region_en, bonus_multiplier, requested_goods, sort_order
)
VALUES
  ('dubai_retail', 'دبي القابضة للتجزئة', 'Dubai Retail Holding', 'الخليج العربي', 'Arabian Gulf', 1.050, ARRAY['luxury_fashion', 'colombian_espresso'], 1),
  ('berlin_renewable', 'اتحاد برلين للطاقة المتجددة', 'Berlin Renewable Consortium', 'الاتحاد الأوروبي', 'European Union', 1.080, ARRAY['solar_panels', 'industrial_turbines'], 2),
  ('tokyo_tech', 'مجموعة طوكيو للتكنولوجيا', 'Tokyo Tech Conglomerate', 'شرق آسيا', 'East Asia', 1.080, ARRAY['ai_chips', 'auto_parts'], 3),
  ('london_metals', 'بنك وخزائن لندن للمعادن', 'London Metals Bank & Vaults', 'المملكة المتحدة', 'United Kingdom', 1.070, ARRAY['gold_rare_metals', 'luxury_cars'], 4),
  ('singapore_trade', 'منظمة سنغافورة للتجارة الحرة', 'Singapore Free Trade Org', 'جنوب شرق آسيا', 'Southeast Asia', 1.060, ARRAY['auto_parts', 'luxury_fashion', 'colombian_espresso'], 5),
  ('north_africa_supply', 'هيئة إمداد شمال أفريقيا', 'North Africa Supply Authority', 'شمال أفريقيا', 'North Africa', 1.050, ARRAY['solar_panels', 'luxury_cars', 'industrial_turbines'], 6),
  ('zurich_private', 'النخبة المصرفية الخاصة زيورخ', 'Zurich Private Banking Elite', 'سويسرا', 'Switzerland', 1.090, ARRAY['gold_rare_metals', 'ai_chips'], 7)
ON CONFLICT (buyer_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  region_ar = EXCLUDED.region_ar,
  region_en = EXCLUDED.region_en,
  bonus_multiplier = EXCLUDED.bonus_multiplier,
  requested_goods = EXCLUDED.requested_goods,
  sort_order = EXCLUDED.sort_order;

ALTER TABLE public.trade_global_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trade_good_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trade_sector_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trade_buyer_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'trade_global_config' AND policyname = 'trade_global_config_select_auth') THEN
    CREATE POLICY trade_global_config_select_auth ON public.trade_global_config FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'trade_good_configs' AND policyname = 'trade_good_configs_select_auth') THEN
    CREATE POLICY trade_good_configs_select_auth ON public.trade_good_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'trade_sector_configs' AND policyname = 'trade_sector_configs_select_auth') THEN
    CREATE POLICY trade_sector_configs_select_auth ON public.trade_sector_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'trade_buyer_configs' AND policyname = 'trade_buyer_configs_select_auth') THEN
    CREATE POLICY trade_buyer_configs_select_auth ON public.trade_buyer_configs FOR SELECT TO authenticated USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.trade_global_config TO authenticated;
GRANT SELECT ON TABLE public.trade_good_configs TO authenticated;
GRANT SELECT ON TABLE public.trade_sector_configs TO authenticated;
GRANT SELECT ON TABLE public.trade_buyer_configs TO authenticated;

-- 2. Player State Tables
CREATE TABLE IF NOT EXISTS public.player_trade_companies (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  license_active boolean NOT NULL DEFAULT false,
  license_activated_at timestamptz NULL,
  warehouse_capacity int NOT NULL DEFAULT 10 CHECK (warehouse_capacity BETWEEN 10 AND 50),
  daily_containers_used int NOT NULL DEFAULT 0,
  daily_usage_date date NULL,
  shipments_completed int NOT NULL DEFAULT 0,
  total_trade_revenue_cash bigint NOT NULL DEFAULT 0,
  trade_reputation bigint NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.player_trade_sectors (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sector_key text NOT NULL REFERENCES public.trade_sector_configs(sector_key),
  stage1_level int NOT NULL DEFAULT 1 CHECK (stage1_level BETWEEN 1 AND 50),
  stage2_level int NOT NULL DEFAULT 1 CHECK (stage2_level BETWEEN 1 AND 50),
  stage3_level int NOT NULL DEFAULT 1 CHECK (stage3_level BETWEEN 1 AND 50),
  logistics_level int NOT NULL DEFAULT 1 CHECK (logistics_level BETWEEN 1 AND 50),
  units_stored numeric(12,2) NOT NULL DEFAULT 0 CHECK (units_stored >= 0),
  last_sync_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, sector_key)
);

CREATE TABLE IF NOT EXISTS public.player_trade_warehouse (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  good_key text NOT NULL REFERENCES public.trade_good_configs(good_key),
  containers int NOT NULL DEFAULT 0 CHECK (containers >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, good_key)
);

CREATE TABLE IF NOT EXISTS public.player_trade_daily_usage (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  usage_date date NOT NULL,
  good_key text NOT NULL REFERENCES public.trade_good_configs(good_key),
  imported_containers int NOT NULL DEFAULT 0,
  export_shipments_count int NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, usage_date, good_key)
);

CREATE TABLE IF NOT EXISTS public.player_trade_shipments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  direction text NOT NULL CHECK (direction IN ('import', 'export')),
  good_key text NOT NULL REFERENCES public.trade_good_configs(good_key),
  buyer_key text NULL REFERENCES public.trade_buyer_configs(buyer_key),
  containers int NOT NULL CHECK (containers BETWEEN 1 AND 10),
  cost_cash bigint NOT NULL DEFAULT 0,
  payout_cash bigint NOT NULL DEFAULT 0,
  buyer_multiplier numeric(6,3) NOT NULL DEFAULT 1.000,
  saturation_penalty_pct int NOT NULL DEFAULT 0,
  started_at timestamptz NOT NULL DEFAULT now(),
  arrives_at timestamptz NOT NULL,
  claimed boolean NOT NULL DEFAULT false,
  claimed_at timestamptz NULL
);

ALTER TABLE public.player_trade_companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_trade_sectors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_trade_warehouse ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_trade_daily_usage ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_trade_shipments ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_companies' AND policyname = 'player_trade_companies_select_own') THEN
    CREATE POLICY player_trade_companies_select_own ON public.player_trade_companies FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_sectors' AND policyname = 'player_trade_sectors_select_own') THEN
    CREATE POLICY player_trade_sectors_select_own ON public.player_trade_sectors FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_warehouse' AND policyname = 'player_trade_warehouse_select_own') THEN
    CREATE POLICY player_trade_warehouse_select_own ON public.player_trade_warehouse FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_daily_usage' AND policyname = 'player_trade_daily_usage_select_own') THEN
    CREATE POLICY player_trade_daily_usage_select_own ON public.player_trade_daily_usage FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_shipments' AND policyname = 'player_trade_shipments_select_own') THEN
    CREATE POLICY player_trade_shipments_select_own ON public.player_trade_shipments FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_trade_companies TO authenticated;
GRANT SELECT ON TABLE public.player_trade_sectors TO authenticated;
GRANT SELECT ON TABLE public.player_trade_warehouse TO authenticated;
GRANT SELECT ON TABLE public.player_trade_daily_usage TO authenticated;
GRANT SELECT ON TABLE public.player_trade_shipments TO authenticated;

-- 3. Pure Formula Helpers (1-to-1 Parity with Dart TradeCalculator)
CREATE OR REPLACE FUNCTION public._trade_bottleneck_efficiency_pct(
  p_s1 int,
  p_s2 int,
  p_s3 int
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT GREATEST(
    65,
    100 - ((GREATEST(COALESCE(p_s1, 1), COALESCE(p_s2, 1), COALESCE(p_s3, 1))
           - LEAST(COALESCE(p_s1, 1), COALESCE(p_s2, 1), COALESCE(p_s3, 1))) * 5)
  );
$$;

CREATE OR REPLACE FUNCTION public._trade_sector_storage_cap(p_logistics_level int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT 600 + ((GREATEST(1, COALESCE(p_logistics_level, 1)) - 1) * 100);
$$;

CREATE OR REPLACE FUNCTION public._trade_sector_line_cost(
  p_base_cost bigint,
  p_current_level int
)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT GREATEST(
    1::bigint,
    ROUND(p_base_cost::numeric * POWER(1.28::numeric, GREATEST(0, p_current_level - 1)))::bigint
  );
$$;

CREATE OR REPLACE FUNCTION public._trade_warehouse_expand_cost(p_current_capacity int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_current_capacity, 10)
    WHEN 10 THEN 25000::bigint
    WHEN 20 THEN 60000::bigint
    WHEN 30 THEN 135000::bigint
    WHEN 40 THEN 280000::bigint
    ELSE 0::bigint
  END;
$$;

-- 4. Update recalculate_player_power_score safely (gear + buildings + troops + farm + trade)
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

  v_total_power := GREATEST(
    0,
    COALESCE(v_gear_power, 0)
    + COALESCE(v_building_power, 0)
    + COALESCE(v_troop_power, 0)
    + COALESCE(v_farm_power, 0)
    + COALESCE(v_trade_power, 0)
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

-- 5. Internal Trade & Bottleneck Sector Sync
CREATE OR REPLACE FUNCTION public._trade_sync_locked(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_comp public.player_trade_companies%ROWTYPE;
  v_cairo_today date := (p_now AT TIME ZONE 'Africa/Cairo')::date;
  v_owner_col text := public.resolve_player_buildings_owner_col();
  v_owned_sector record;
  v_sec record;
  v_elapsed numeric;
  v_min_line int;
  v_eff_pct int;
  v_cap int;
  v_rate_per_hour numeric;
  v_added numeric;
BEGIN
  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RETURN;
  END IF;

  IF v_comp.daily_usage_date IS DISTINCT FROM v_cairo_today THEN
    UPDATE public.player_trade_companies
    SET daily_containers_used = 0,
        daily_usage_date = v_cairo_today,
        updated_at = p_now
    WHERE user_id = p_user_id;
  END IF;

  -- Ensure any owned factory building has a trade sector row (Lv 1 across 4 lines)
  FOR v_owned_sector IN
    EXECUTE format(
      'SELECT sc.sector_key FROM public.player_buildings b
       JOIN public.trade_sector_configs sc ON sc.sector_key = b.building_key
       WHERE b.%I = $1 AND b.level >= 1 AND sc.enabled = true',
      v_owner_col
    ) USING p_user_id
  LOOP
    INSERT INTO public.player_trade_sectors (user_id, sector_key, last_sync_at)
    VALUES (p_user_id, v_owned_sector.sector_key, p_now)
    ON CONFLICT (user_id, sector_key) DO NOTHING;
  END LOOP;

  -- Sync production under Bottleneck Law
  FOR v_sec IN
    SELECT s.*, sc.base_units_per_hour
    FROM public.player_trade_sectors s
    JOIN public.trade_sector_configs sc ON sc.sector_key = s.sector_key
    WHERE s.user_id = p_user_id
    FOR UPDATE OF s
  LOOP
    v_elapsed := GREATEST(0.0, EXTRACT(EPOCH FROM (p_now - v_sec.last_sync_at)));
    IF v_elapsed > 0 THEN
      v_min_line := LEAST(v_sec.stage1_level, v_sec.stage2_level, v_sec.stage3_level);
      v_eff_pct := public._trade_bottleneck_efficiency_pct(v_sec.stage1_level, v_sec.stage2_level, v_sec.stage3_level);
      v_cap := public._trade_sector_storage_cap(v_sec.logistics_level);
      v_rate_per_hour := v_sec.base_units_per_hour::numeric
        * v_min_line::numeric
        * (v_eff_pct::numeric / 100.0)
        * (1.0 + ((v_sec.logistics_level - 1)::numeric * 0.15));
      v_added := (v_elapsed / 3600.0) * v_rate_per_hour;

      UPDATE public.player_trade_sectors
      SET units_stored = LEAST(v_cap::numeric, units_stored + v_added),
          last_sync_at = p_now,
          updated_at = p_now
      WHERE user_id = p_user_id AND sector_key = v_sec.sector_key;
    END IF;
  END LOOP;
END;
$$;

-- 6. RPC 1: Activate Trade & Industrial Logistics Hub
CREATE OR REPLACE FUNCTION public.activate_trade_hub(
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
  v_owner_col text := public.resolve_player_buildings_owner_col();
  v_owned_count int := 0;
  v_profile_json jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_comp public.player_trade_companies%ROWTYPE;
  v_cash bigint;
  v_cairo_today date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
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

  EXECUTE format(
    'SELECT COUNT(*)::int FROM public.player_buildings WHERE %I = $1 AND building_key IN (''import_export'',''food_factory'',''car_factory'',''chip_factory'',''petrochemicals'',''rocket_factory'') AND level >= 1',
    v_owner_col
  ) INTO v_owned_count USING v_user_id;

  IF COALESCE(v_owned_count, 0) <= 0 THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Construct Import/Export or an Industrial Factory first';
  END IF;

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;

  INSERT INTO public.player_trade_companies (user_id, daily_usage_date)
  VALUES (v_user_id, v_cairo_today)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF v_comp.license_active THEN
    PERFORM public._trade_sync_locked(v_user_id, v_now);
    RETURN jsonb_build_object('success', true, 'already_active', true, 'server_now_utc', v_now);
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_glob.license_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for Global Trade License';
  END IF;

  IF v_glob.license_cost_cash > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash - v_glob.license_cost_cash
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_trade_companies
  SET license_active = true,
      license_activated_at = v_now,
      daily_usage_date = v_cairo_today,
      updated_at = v_now
  WHERE user_id = v_user_id;

  PERFORM public._trade_sync_locked(v_user_id, v_now);
  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'cash_spent', v_glob.license_cost_cash,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'activate_trade_hub', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 7. RPC 2: Sync Trade Hub
CREATE OR REPLACE FUNCTION public.sync_trade_hub()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public._trade_sync_locked(v_user_id, v_now);
  RETURN jsonb_build_object('success', true, 'server_now_utc', v_now);
END;
$$;

-- 8. RPC 3: Upgrade Industrial Sector Line (1..4, Max Lv 50)
CREATE OR REPLACE FUNCTION public.upgrade_trade_sector_line(
  p_sector_key text,
  p_line_index int,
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
  v_clean_sector text := lower(trim(COALESCE(p_sector_key, '')));
  v_line int := COALESCE(p_line_index, 1);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_comp public.player_trade_companies%ROWTYPE;
  v_cfg public.trade_sector_configs%ROWTYPE;
  v_sec public.player_trade_sectors%ROWTYPE;
  v_curr_level int;
  v_cost bigint;
  v_cash bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_line NOT BETWEEN 1 AND 4 THEN
    RAISE EXCEPTION 'INVALID_LINE_INDEX:Line index must be 1..4';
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the Trade Hub license first';
  END IF;

  SELECT * INTO v_cfg FROM public.trade_sector_configs WHERE sector_key = v_clean_sector AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_SECTOR_KEY:Unknown industrial sector %', v_clean_sector;
  END IF;

  SELECT * INTO v_sec FROM public.player_trade_sectors WHERE user_id = v_user_id AND sector_key = v_clean_sector FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Construct this factory building in your city first';
  END IF;

  v_curr_level := CASE v_line
    WHEN 1 THEN v_sec.stage1_level
    WHEN 2 THEN v_sec.stage2_level
    WHEN 3 THEN v_sec.stage3_level
    ELSE v_sec.logistics_level
  END;

  IF v_curr_level >= v_cfg.max_line_level THEN
    RAISE EXCEPTION 'MAX_LEVEL:Line already at max level %', v_cfg.max_line_level;
  END IF;

  v_cost := public._trade_sector_line_cost(v_cfg.base_line_cost_cash, v_curr_level);
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for industrial line upgrade';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_trade_sectors
  SET stage1_level = CASE WHEN v_line = 1 THEN v_curr_level + 1 ELSE stage1_level END,
      stage2_level = CASE WHEN v_line = 2 THEN v_curr_level + 1 ELSE stage2_level END,
      stage3_level = CASE WHEN v_line = 3 THEN v_curr_level + 1 ELSE stage3_level END,
      logistics_level = CASE WHEN v_line = 4 THEN v_curr_level + 1 ELSE logistics_level END,
      updated_at = v_now
  WHERE user_id = v_user_id AND sector_key = v_clean_sector;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'sector_key', v_clean_sector,
    'line_index', v_line,
    'new_level', v_curr_level + 1,
    'cash_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'upgrade_trade_sector_line', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 9. RPC 4: Instant Factory Liquidation (-15% Operating & Maintenance Fee)
CREATE OR REPLACE FUNCTION public.sell_industrial_units(
  p_sector_key text,
  p_quantity int,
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
  v_clean_sector text := lower(trim(COALESCE(p_sector_key, '')));
  v_qty int := GREATEST(1, COALESCE(p_quantity, 1));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_cfg public.trade_sector_configs%ROWTYPE;
  v_sec public.player_trade_sectors%ROWTYPE;
  v_available int;
  v_payout bigint;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;
  SELECT * INTO v_cfg FROM public.trade_sector_configs WHERE sector_key = v_clean_sector AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_SECTOR_KEY:Unknown sector %', v_clean_sector;
  END IF;

  SELECT * INTO v_sec FROM public.player_trade_sectors WHERE user_id = v_user_id AND sector_key = v_clean_sector FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Factory not constructed';
  END IF;

  v_available := FLOOR(v_sec.units_stored)::int;
  IF v_available < v_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_UNITS:Only % factory units available', v_available;
  END IF;

  v_payout := GREATEST(
    1::bigint,
    ROUND(v_qty::numeric * v_cfg.unit_base_sell_cash::numeric * ((100 - v_glob.factory_instant_sell_fee_pct)::numeric / 100.0))::bigint
  );

  UPDATE public.player_trade_sectors
  SET units_stored = units_stored - v_qty::numeric,
      updated_at = v_now
  WHERE user_id = v_user_id AND sector_key = v_clean_sector;

  UPDATE public.player_profiles
  SET cash = cash + v_payout
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'sector_key', v_clean_sector,
    'units_sold', v_qty,
    'collected_cash', v_payout,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'sell_industrial_units', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 10. RPC 5: Convert Factory Units to Export Containers (100% FREE — 0% Fee)
CREATE OR REPLACE FUNCTION public.convert_industrial_to_containers(
  p_sector_key text,
  p_containers int,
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
  v_clean_sector text := lower(trim(COALESCE(p_sector_key, '')));
  v_containers int := GREATEST(1, COALESCE(p_containers, 1));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_comp public.player_trade_companies%ROWTYPE;
  v_cfg public.trade_sector_configs%ROWTYPE;
  v_sec public.player_trade_sectors%ROWTYPE;
  v_needed_units int;
  v_wh_used int := 0;
  v_in_transit_imports int := 0;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the Trade Hub license first';
  END IF;

  SELECT * INTO v_cfg FROM public.trade_sector_configs WHERE sector_key = v_clean_sector AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_SECTOR_KEY:Unknown sector %', v_clean_sector;
  END IF;

  SELECT * INTO v_sec FROM public.player_trade_sectors WHERE user_id = v_user_id AND sector_key = v_clean_sector FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Factory not constructed';
  END IF;

  v_needed_units := v_containers * v_cfg.units_per_container;
  IF FLOOR(v_sec.units_stored)::int < v_needed_units THEN
    RAISE EXCEPTION 'INSUFFICIENT_UNITS:Requires % units per container', v_cfg.units_per_container;
  END IF;

  SELECT COALESCE(SUM(containers), 0)::int INTO v_wh_used
  FROM public.player_trade_warehouse
  WHERE user_id = v_user_id;

  SELECT COALESCE(SUM(containers), 0)::int INTO v_in_transit_imports
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'import' AND claimed = false;

  IF v_wh_used + v_in_transit_imports + v_containers > v_comp.warehouse_capacity THEN
    RAISE EXCEPTION 'WAREHOUSE_FULL:Not enough container space in Import/Export warehouse';
  END IF;

  UPDATE public.player_trade_sectors
  SET units_stored = units_stored - v_needed_units::numeric,
      updated_at = v_now
  WHERE user_id = v_user_id AND sector_key = v_clean_sector;

  INSERT INTO public.player_trade_warehouse (user_id, good_key, containers, updated_at)
  VALUES (v_user_id, v_cfg.output_good_key, v_containers, v_now)
  ON CONFLICT (user_id, good_key) DO UPDATE SET
    containers = public.player_trade_warehouse.containers + EXCLUDED.containers,
    updated_at = v_now;

  v_result := jsonb_build_object(
    'success', true,
    'sector_key', v_clean_sector,
    'good_key', v_cfg.output_good_key,
    'containers_added', v_containers,
    'units_consumed', v_needed_units,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'convert_industrial_to_containers', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 11. RPC 6: Expand Global Warehouse Capacity (+10 up to 50)
CREATE OR REPLACE FUNCTION public.expand_trade_warehouse(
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
  v_profile_json jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_comp public.player_trade_companies%ROWTYPE;
  v_cost bigint;
  v_cash bigint;
  v_new_cap int;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;
  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate Trade Hub license first';
  END IF;

  IF v_comp.warehouse_capacity >= v_glob.max_warehouse_capacity THEN
    RAISE EXCEPTION 'MAX_LEVEL:Warehouse is already at max capacity %', v_glob.max_warehouse_capacity;
  END IF;

  v_cost := public._trade_warehouse_expand_cost(v_comp.warehouse_capacity);
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for warehouse expansion';
  END IF;

  v_new_cap := LEAST(v_glob.max_warehouse_capacity, v_comp.warehouse_capacity + v_glob.warehouse_step);

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_trade_companies
  SET warehouse_capacity = v_new_cap,
      updated_at = v_now
  WHERE user_id = v_user_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'new_capacity', v_new_cap,
    'cash_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'expand_trade_warehouse', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 12. RPC 7: Start International Import Shipment (Max 2 concurrent, Max 10 containers, 5% customs, Daily Quota)
CREATE OR REPLACE FUNCTION public.start_trade_import(
  p_good_key text,
  p_containers int,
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
  v_clean_good text := lower(trim(COALESCE(p_good_key, '')));
  v_containers int := COALESCE(p_containers, 1);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_comp public.player_trade_companies%ROWTYPE;
  v_good public.trade_good_configs%ROWTYPE;
  v_cairo_today date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
  v_active_imports int := 0;
  v_wh_used int := 0;
  v_in_transit_imports int := 0;
  v_good_imported_today int := 0;
  v_total_cost bigint;
  v_cash bigint;
  v_arrives_at timestamptz;
  v_shipment_id uuid;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;
  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate Trade Hub license first';
  END IF;

  IF v_containers < 1 OR v_containers > v_glob.max_containers_per_ship THEN
    RAISE EXCEPTION 'INVALID_CONTAINERS:Shipment limited to 1..% containers', v_glob.max_containers_per_ship;
  END IF;

  SELECT * INTO v_good FROM public.trade_good_configs WHERE good_key = v_clean_good AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_GOOD_KEY:Unknown good %', v_clean_good;
  END IF;

  SELECT COUNT(*)::int INTO v_active_imports
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'import' AND claimed = false;

  IF v_active_imports >= v_glob.max_concurrent_imports THEN
    RAISE EXCEPTION 'MAX_ACTIVE_IMPORTS:Max % concurrent imports active', v_glob.max_concurrent_imports;
  END IF;

  IF v_comp.daily_containers_used + v_containers > v_comp.warehouse_capacity THEN
    RAISE EXCEPTION 'DAILY_CAP_REACHED:Cairo daily trade container cap reached';
  END IF;

  SELECT COALESCE(imported_containers, 0) INTO v_good_imported_today
  FROM public.player_trade_daily_usage
  WHERE user_id = v_user_id AND usage_date = v_cairo_today AND good_key = v_clean_good;

  IF v_good.daily_quota IS NOT NULL AND (COALESCE(v_good_imported_today, 0) + v_containers > v_good.daily_quota) THEN
    RAISE EXCEPTION 'GOOD_QUOTA_REACHED:Daily quota reached for this good';
  END IF;

  SELECT COALESCE(SUM(containers), 0)::int INTO v_wh_used
  FROM public.player_trade_warehouse
  WHERE user_id = v_user_id;

  SELECT COALESCE(SUM(containers), 0)::int INTO v_in_transit_imports
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'import' AND claimed = false;

  IF v_wh_used + v_in_transit_imports + v_containers > v_comp.warehouse_capacity THEN
    RAISE EXCEPTION 'WAREHOUSE_FULL:Not enough warehouse space for arriving containers';
  END IF;

  v_total_cost := GREATEST(
    1::bigint,
    ROUND(v_containers::numeric * v_good.import_price_cash::numeric * ((100 + v_glob.customs_fee_pct)::numeric / 100.0))::bigint
  );

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_total_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for import and customs fee';
  END IF;

  v_arrives_at := v_now + make_interval(secs => v_good.voyage_secs);

  UPDATE public.player_profiles
  SET cash = cash - v_total_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_trade_companies
  SET daily_containers_used = daily_containers_used + v_containers,
      daily_usage_date = v_cairo_today,
      updated_at = v_now
  WHERE user_id = v_user_id;

  INSERT INTO public.player_trade_daily_usage (user_id, usage_date, good_key, imported_containers)
  VALUES (v_user_id, v_cairo_today, v_clean_good, v_containers)
  ON CONFLICT (user_id, usage_date, good_key) DO UPDATE SET
    imported_containers = public.player_trade_daily_usage.imported_containers + EXCLUDED.imported_containers;

  INSERT INTO public.player_trade_shipments (
    user_id, direction, good_key, buyer_key, containers, cost_cash, payout_cash,
    buyer_multiplier, saturation_penalty_pct, started_at, arrives_at
  )
  VALUES (
    v_user_id, 'import', v_clean_good, NULL, v_containers, v_total_cost, 0,
    1.000, 0, v_now, v_arrives_at
  )
  RETURNING id INTO v_shipment_id;

  v_result := jsonb_build_object(
    'success', true,
    'shipment_id', v_shipment_id,
    'cash_spent', v_total_cost,
    'arrives_at', v_arrives_at,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_trade_import', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 13. RPC 8: Start International Export Shipment (7 Buyers, Saturation -5%/3 max -25%, 1 Active per Buyer)
CREATE OR REPLACE FUNCTION public.start_trade_export(
  p_good_key text,
  p_buyer_key text,
  p_containers int,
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
  v_clean_good text := lower(trim(COALESCE(p_good_key, '')));
  v_clean_buyer text := lower(trim(COALESCE(p_buyer_key, '')));
  v_containers int := COALESCE(p_containers, 1);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_comp public.player_trade_companies%ROWTYPE;
  v_good public.trade_good_configs%ROWTYPE;
  v_buyer public.trade_buyer_configs%ROWTYPE;
  v_cairo_today date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
  v_active_exports int := 0;
  v_buyer_busy int := 0;
  v_owned_containers int := 0;
  v_exports_today int := 0;
  v_is_requested boolean := false;
  v_buyer_mult numeric(6,3);
  v_sat_penalty_pct int := 0;
  v_payout bigint;
  v_arrives_at timestamptz;
  v_shipment_id uuid;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;
  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate Trade Hub license first';
  END IF;

  IF v_containers < 1 OR v_containers > v_glob.max_containers_per_ship THEN
    RAISE EXCEPTION 'INVALID_CONTAINERS:Shipment limited to 1..% containers', v_glob.max_containers_per_ship;
  END IF;

  SELECT * INTO v_good FROM public.trade_good_configs WHERE good_key = v_clean_good AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_GOOD_KEY:Unknown good %', v_clean_good;
  END IF;

  SELECT * INTO v_buyer FROM public.trade_buyer_configs WHERE buyer_key = v_clean_buyer AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_BUYER_KEY:Unknown buyer %', v_clean_buyer;
  END IF;

  SELECT COUNT(*)::int INTO v_active_exports
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'export' AND claimed = false;

  IF v_active_exports >= v_glob.max_concurrent_exports THEN
    RAISE EXCEPTION 'MAX_ACTIVE_EXPORTS:Max % concurrent exports active', v_glob.max_concurrent_exports;
  END IF;

  SELECT COUNT(*)::int INTO v_buyer_busy
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'export' AND buyer_key = v_clean_buyer AND claimed = false;

  IF v_buyer_busy > 0 THEN
    RAISE EXCEPTION 'BUYER_BUSY:This international buyer already has an active shipment';
  END IF;

  IF v_comp.daily_containers_used + v_containers > v_comp.warehouse_capacity THEN
    RAISE EXCEPTION 'DAILY_CAP_REACHED:Cairo daily trade container cap reached';
  END IF;

  SELECT COALESCE(containers, 0) INTO v_owned_containers
  FROM public.player_trade_warehouse
  WHERE user_id = v_user_id AND good_key = v_clean_good
  FOR UPDATE;

  IF COALESCE(v_owned_containers, 0) < v_containers THEN
    RAISE EXCEPTION 'INSUFFICIENT_CONTAINERS:Not enough containers of this good in warehouse';
  END IF;

  SELECT COALESCE(export_shipments_count, 0) INTO v_exports_today
  FROM public.player_trade_daily_usage
  WHERE user_id = v_user_id AND usage_date = v_cairo_today AND good_key = v_clean_good;

  v_is_requested := v_clean_good = ANY(v_buyer.requested_goods);
  IF v_is_requested THEN
    v_buyer_mult := v_buyer.bonus_multiplier;
  ELSE
    v_buyer_mult := ((100 - v_glob.unrequested_buyer_penalty_pct)::numeric / 100.0);
  END IF;

  v_sat_penalty_pct := LEAST(
    v_glob.saturation_max_pct,
    FLOOR(COALESCE(v_exports_today, 0)::numeric / v_glob.saturation_step_shipments::numeric)::int * v_glob.saturation_step_pct
  );

  v_payout := GREATEST(
    1::bigint,
    ROUND(
      v_containers::numeric
      * v_good.export_base_price_cash::numeric
      * v_buyer_mult
      * ((100 - v_sat_penalty_pct)::numeric / 100.0)
      * ((100 - v_glob.customs_fee_pct)::numeric / 100.0)
    )::bigint
  );

  v_arrives_at := v_now + make_interval(secs => v_good.voyage_secs);

  UPDATE public.player_trade_warehouse
  SET containers = containers - v_containers,
      updated_at = v_now
  WHERE user_id = v_user_id AND good_key = v_clean_good;

  UPDATE public.player_trade_companies
  SET daily_containers_used = daily_containers_used + v_containers,
      daily_usage_date = v_cairo_today,
      updated_at = v_now
  WHERE user_id = v_user_id;

  INSERT INTO public.player_trade_daily_usage (user_id, usage_date, good_key, export_shipments_count)
  VALUES (v_user_id, v_cairo_today, v_clean_good, 1)
  ON CONFLICT (user_id, usage_date, good_key) DO UPDATE SET
    export_shipments_count = public.player_trade_daily_usage.export_shipments_count + 1;

  INSERT INTO public.player_trade_shipments (
    user_id, direction, good_key, buyer_key, containers, cost_cash, payout_cash,
    buyer_multiplier, saturation_penalty_pct, started_at, arrives_at
  )
  VALUES (
    v_user_id, 'export', v_clean_good, v_clean_buyer, v_containers, 0, v_payout,
    v_buyer_mult, v_sat_penalty_pct, v_now, v_arrives_at
  )
  RETURNING id INTO v_shipment_id;

  v_result := jsonb_build_object(
    'success', true,
    'shipment_id', v_shipment_id,
    'expected_payout_cash', v_payout,
    'arrives_at', v_arrives_at,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_trade_export', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 14. RPC 9: Speedup Trade Shipment using Bullion (Unified Formula + 30s Free Window)
CREATE OR REPLACE FUNCTION public.speedup_trade_shipment(
  p_shipment_id uuid,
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

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant shipment finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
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

-- 15. RPC 10: Claim Arrived Trade Shipment
CREATE OR REPLACE FUNCTION public.claim_trade_shipment(
  p_shipment_id uuid,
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
  v_profile_json jsonb;
  v_ship public.player_trade_shipments%ROWTYPE;
  v_rep_gain int := 0;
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
    RAISE EXCEPTION 'SHIPMENT_NOT_FOUND:Unclaimed shipment not found';
  END IF;

  IF v_ship.arrives_at > v_now THEN
    RAISE EXCEPTION 'SHIPMENT_NOT_READY:Shipment is still in transit';
  END IF;

  IF v_ship.direction = 'import' THEN
    INSERT INTO public.player_trade_warehouse (user_id, good_key, containers, updated_at)
    VALUES (v_user_id, v_ship.good_key, v_ship.containers, v_now)
    ON CONFLICT (user_id, good_key) DO UPDATE SET
      containers = public.player_trade_warehouse.containers + EXCLUDED.containers,
      updated_at = v_now;
    v_rep_gain := v_ship.containers * 5;
  ELSE
    UPDATE public.player_profiles
    SET cash = cash + v_ship.payout_cash
    WHERE id = v_user_id OR user_id = v_user_id;
    v_rep_gain := v_ship.containers * 15;
  END IF;

  UPDATE public.player_trade_companies
  SET shipments_completed = shipments_completed + 1,
      total_trade_revenue_cash = total_trade_revenue_cash + v_ship.payout_cash,
      trade_reputation = trade_reputation + v_rep_gain,
      updated_at = v_now
  WHERE user_id = v_user_id;

  UPDATE public.player_trade_shipments
  SET claimed = true,
      claimed_at = v_now
  WHERE id = p_shipment_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'shipment_id', p_shipment_id,
    'direction', v_ship.direction,
    'containers', v_ship.containers,
    'collected_cash', v_ship.payout_cash,
    'reputation_gained', v_rep_gain,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_trade_shipment', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.activate_trade_hub(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_trade_hub() TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_trade_sector_line(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sell_industrial_units(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.convert_industrial_to_containers(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.expand_trade_warehouse(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_trade_import(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_trade_export(text, text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_trade_shipment(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_trade_shipment(uuid, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ----------------------------------------------------------------------------
-- SECTION: supabase\migrations\20261124_step5_8_international_airport_hub.sql
-- ----------------------------------------------------------------------------
-- ============================================================================
-- Kings of Money (KOM) - Step 5.8 (Phase C)
-- International Airport Hub: Fleet (up to 12, 5 concurrent), 6 Aircraft Models,
-- 7 World Capitals (1.0x..3.5x), 4 Facilities (Runway/Terminal/Hangar/DutyFree),
-- Transit & Duty Free 8h-Capped Passive Income, 3 Managers (Cash & Bullion VIP
-- with Smart Auto-Pilot up to 72h), and Bullion Speedups
-- ============================================================================

-- 1. Live-Tunable Config Tables
CREATE TABLE IF NOT EXISTS public.airport_global_config (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  license_cost_cash bigint NOT NULL DEFAULT 45000 CHECK (license_cost_cash >= 0),
  max_fleet_size int NOT NULL DEFAULT 12 CHECK (max_fleet_size >= 1),
  max_concurrent_flights int NOT NULL DEFAULT 5 CHECK (max_concurrent_flights >= 1),
  sell_refund_pct int NOT NULL DEFAULT 50 CHECK (sell_refund_pct BETWEEN 0 AND 100),
  passive_cap_hours int NOT NULL DEFAULT 8 CHECK (passive_cap_hours BETWEEN 1 AND 24),
  autopilot_max_hours int NOT NULL DEFAULT 72 CHECK (autopilot_max_hours BETWEEN 1 AND 168),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.airport_global_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.airport_aircraft_configs (
  model_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  tier int NOT NULL CHECK (tier BETWEEN 1 AND 4),
  capacity_label_ar text NOT NULL,
  capacity_label_en text NOT NULL,
  base_flight_secs int NOT NULL CHECK (base_flight_secs >= 60),
  base_xp int NOT NULL CHECK (base_xp >= 1),
  purchase_cash bigint NOT NULL CHECK (purchase_cash > 0),
  base_revenue_cash bigint NOT NULL CHECK (base_revenue_cash > 0),
  base_fuel_cash bigint NOT NULL CHECK (base_fuel_cash >= 0),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.airport_aircraft_configs (
  model_key, name_ar, name_en, tier, capacity_label_ar, capacity_label_en,
  base_flight_secs, base_xp, purchase_cash, base_revenue_cash, base_fuel_cash, sort_order
)
VALUES
  ('cessna_sky_courier', 'سيسنا سكاي كوريير', 'Cessna Sky Courier', 1, '8 ركاب VIP', '8 VIP Pax', 5400, 150, 25000, 14000, 2500, 1),
  ('airbus_a320neo', 'إيرباص A320neo', 'Airbus A320neo', 2, '180 راكب', '180 Pax', 10800, 450, 85000, 42000, 7500, 2),
  ('boeing_777_300er', 'بوينج 777-300ER', 'Boeing 777-300ER', 3, '390 راكب', '390 Pax', 16200, 1200, 220000, 96000, 17000, 3),
  ('gulfstream_g650', 'جلف ستريم G650 VIP', 'Gulfstream G650 VIP', 4, 'كبار التنفيذيين VIP', 'VIP Executives', 21600, 1500, 450000, 185000, 32000, 4),
  ('airbus_beluga_xl', 'إيرباص بيلوجا XL شحن', 'Airbus BelugaXL Cargo', 4, '50 طن شحن ثقيل', '50t Heavy Cargo', 27000, 2200, 680000, 275000, 48000, 5),
  ('airbus_a380', 'إيرباص A380 سوبر جامبو', 'Airbus A380 Superjumbo', 4, '615 راكب طابقين', '615 Pax Double-Deck', 36000, 4500, 1100000, 440000, 78000, 6)
ON CONFLICT (model_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  tier = EXCLUDED.tier,
  capacity_label_ar = EXCLUDED.capacity_label_ar,
  capacity_label_en = EXCLUDED.capacity_label_en,
  base_flight_secs = EXCLUDED.base_flight_secs,
  base_xp = EXCLUDED.base_xp,
  purchase_cash = EXCLUDED.purchase_cash,
  base_revenue_cash = EXCLUDED.base_revenue_cash,
  base_fuel_cash = EXCLUDED.base_fuel_cash,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.airport_destination_configs (
  dest_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  multiplier numeric(4,2) NOT NULL CHECK (multiplier >= 1.00),
  min_tier int NOT NULL CHECK (min_tier BETWEEN 1 AND 4),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.airport_destination_configs (
  dest_key, name_ar, name_en, multiplier, min_tier, sort_order
)
VALUES
  ('riyadh', 'الرياض', 'Riyadh', 1.00, 1, 1),
  ('dubai', 'دبي', 'Dubai', 1.25, 1, 2),
  ('istanbul', 'إسطنبول', 'Istanbul', 1.50, 2, 3),
  ('london', 'لندن', 'London', 2.00, 2, 4),
  ('paris', 'باريس', 'Paris', 2.20, 2, 5),
  ('new_york', 'نيويورك', 'New York', 3.00, 3, 6),
  ('tokyo', 'طوكيو', 'Tokyo', 3.50, 3, 7)
ON CONFLICT (dest_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  multiplier = EXCLUDED.multiplier,
  min_tier = EXCLUDED.min_tier,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.airport_manager_configs (
  manager_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  tier int NOT NULL CHECK (tier BETWEEN 1 AND 3),
  is_vip boolean NOT NULL DEFAULT false,
  cost_cash bigint NOT NULL DEFAULT 0,
  cost_bullion int NOT NULL DEFAULT 0,
  revenue_bonus_pct int NOT NULL DEFAULT 0,
  ops_cost_reduction_pct int NOT NULL DEFAULT 0,
  xp_bonus_pct int NOT NULL DEFAULT 0,
  has_autopilot boolean NOT NULL DEFAULT false,
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.airport_manager_configs (
  manager_key, name_ar, name_en, tier, is_vip, cost_cash, cost_bullion,
  revenue_bonus_pct, ops_cost_reduction_pct, xp_bonus_pct, has_autopilot, sort_order
)
VALUES
  ('captain_liam', 'الكابتن ليام', 'Captain Liam', 1, false, 65000, 0, 5, 0, 0, false, 1),
  ('captain_alpha', 'الكابتن ألفا (VIP)', 'Captain Alpha (VIP)', 2, true, 0, 40, 10, 5, 10, false, 2),
  ('ceo_alexander', 'المدير التنفيذي ألكسندر (VIP)', 'CEO Alexander (VIP)', 3, true, 0, 120, 15, 10, 10, true, 3)
ON CONFLICT (manager_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  tier = EXCLUDED.tier,
  is_vip = EXCLUDED.is_vip,
  cost_cash = EXCLUDED.cost_cash,
  cost_bullion = EXCLUDED.cost_bullion,
  revenue_bonus_pct = EXCLUDED.revenue_bonus_pct,
  ops_cost_reduction_pct = EXCLUDED.ops_cost_reduction_pct,
  xp_bonus_pct = EXCLUDED.xp_bonus_pct,
  has_autopilot = EXCLUDED.has_autopilot,
  sort_order = EXCLUDED.sort_order;

ALTER TABLE public.airport_global_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.airport_aircraft_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.airport_destination_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.airport_manager_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'airport_global_config' AND policyname = 'airport_global_config_select_auth') THEN
    CREATE POLICY airport_global_config_select_auth ON public.airport_global_config FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'airport_aircraft_configs' AND policyname = 'airport_aircraft_configs_select_auth') THEN
    CREATE POLICY airport_aircraft_configs_select_auth ON public.airport_aircraft_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'airport_destination_configs' AND policyname = 'airport_destination_configs_select_auth') THEN
    CREATE POLICY airport_destination_configs_select_auth ON public.airport_destination_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'airport_manager_configs' AND policyname = 'airport_manager_configs_select_auth') THEN
    CREATE POLICY airport_manager_configs_select_auth ON public.airport_manager_configs FOR SELECT TO authenticated USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.airport_global_config TO authenticated;
GRANT SELECT ON TABLE public.airport_aircraft_configs TO authenticated;
GRANT SELECT ON TABLE public.airport_destination_configs TO authenticated;
GRANT SELECT ON TABLE public.airport_manager_configs TO authenticated;

-- 2. Player State Tables
CREATE TABLE IF NOT EXISTS public.player_airports (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  license_active boolean NOT NULL DEFAULT false,
  airport_name text NOT NULL DEFAULT 'مطار الإمبراطورية الدولي',
  license_activated_at timestamptz NULL,
  runway_level int NOT NULL DEFAULT 1 CHECK (runway_level BETWEEN 1 AND 4),
  terminal_level int NOT NULL DEFAULT 1 CHECK (terminal_level BETWEEN 1 AND 4),
  hangar_level int NOT NULL DEFAULT 1 CHECK (hangar_level BETWEEN 1 AND 4),
  duty_free_level int NOT NULL DEFAULT 0 CHECK (duty_free_level BETWEEN 0 AND 4),
  transit_last_collected_at timestamptz NOT NULL DEFAULT now(),
  duty_free_last_collected_at timestamptz NOT NULL DEFAULT now(),
  active_manager_key text NULL REFERENCES public.airport_manager_configs(manager_key),
  unlocked_managers text[] NOT NULL DEFAULT ARRAY[]::text[],
  autopilot_until timestamptz NULL,
  aviation_xp bigint NOT NULL DEFAULT 0,
  flights_completed int NOT NULL DEFAULT 0,
  total_flight_revenue_cash bigint NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.player_aircraft (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  model_key text NOT NULL REFERENCES public.airport_aircraft_configs(model_key),
  is_free_gift boolean NOT NULL DEFAULT false,
  purchase_price_cash bigint NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'idle' CHECK (status IN ('idle', 'in_flight')),
  destination_key text NULL REFERENCES public.airport_destination_configs(dest_key),
  last_destination_key text NULL REFERENCES public.airport_destination_configs(dest_key),
  flight_started_at timestamptz NULL,
  flight_arrives_at timestamptz NULL,
  flight_revenue_cash bigint NOT NULL DEFAULT 0,
  flight_xp_reward int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.player_airports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_aircraft ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_airports' AND policyname = 'player_airports_select_own') THEN
    CREATE POLICY player_airports_select_own ON public.player_airports FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_aircraft' AND policyname = 'player_aircraft_select_own') THEN
    CREATE POLICY player_aircraft_select_own ON public.player_aircraft FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_airports TO authenticated;
GRANT SELECT ON TABLE public.player_aircraft TO authenticated;

-- 3. Pure Formula Helpers (1-to-1 Parity with Dart AirportCalculator)
CREATE OR REPLACE FUNCTION public._airport_terminal_bonus_pct(p_level int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_level, 1)
    WHEN 1 THEN 0
    WHEN 2 THEN 10
    WHEN 3 THEN 20
    ELSE 35
  END;
$$;

CREATE OR REPLACE FUNCTION public._airport_hangar_reduction_pct(p_level int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_level, 1)
    WHEN 1 THEN 0
    WHEN 2 THEN 5
    WHEN 3 THEN 10
    ELSE 15
  END;
$$;

CREATE OR REPLACE FUNCTION public._airport_transit_hourly_cash(p_runway_level int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_runway_level, 1)
    WHEN 1 THEN 6000::bigint
    WHEN 2 THEN 14000::bigint
    WHEN 3 THEN 28000::bigint
    ELSE 55000::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._airport_duty_free_hourly_cash(p_duty_free_level int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_duty_free_level, 0)
    WHEN 0 THEN 0::bigint
    WHEN 1 THEN 5000::bigint
    WHEN 2 THEN 15000::bigint
    WHEN 3 THEN 38000::bigint
    ELSE 85000::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._airport_facility_upgrade_cost(p_facility text, p_current_level int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_facility, '')))
    WHEN 'runway' THEN CASE p_current_level WHEN 1 THEN 45000::bigint WHEN 2 THEN 135000::bigint WHEN 3 THEN 360000::bigint ELSE 0::bigint END
    WHEN 'terminal' THEN CASE p_current_level WHEN 1 THEN 40000::bigint WHEN 2 THEN 120000::bigint WHEN 3 THEN 320000::bigint ELSE 0::bigint END
    WHEN 'hangar' THEN CASE p_current_level WHEN 1 THEN 38000::bigint WHEN 2 THEN 115000::bigint WHEN 3 THEN 300000::bigint ELSE 0::bigint END
    WHEN 'duty_free' THEN CASE p_current_level WHEN 0 THEN 35000::bigint WHEN 1 THEN 95000::bigint WHEN 2 THEN 240000::bigint WHEN 3 THEN 580000::bigint ELSE 0::bigint END
    ELSE 0::bigint
  END;
$$;

-- 4. Update recalculate_player_power_score safely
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

  v_total_power := GREATEST(
    0,
    COALESCE(v_gear_power, 0)
    + COALESCE(v_building_power, 0)
    + COALESCE(v_troop_power, 0)
    + COALESCE(v_farm_power, 0)
    + COALESCE(v_trade_power, 0)
    + COALESCE(v_airport_power, 0)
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

-- 5. Internal Smart Auto-Pilot Sync (CEO Alexander up to 72h)
CREATE OR REPLACE FUNCTION public._airport_sync_autopilot_locked(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_airport public.player_airports%ROWTYPE;
  v_glob public.airport_global_config%ROWTYPE;
  v_mgr public.airport_manager_configs%ROWTYPE;
  v_ac record;
  v_model public.airport_aircraft_configs%ROWTYPE;
  v_dest public.airport_destination_configs%ROWTYPE;
  v_claimed_count int := 0;
  v_cash_added bigint := 0;
  v_xp_added int := 0;
  v_dur_secs int;
  v_rev_cash bigint;
  v_fuel_cash bigint;
  v_xp int;
  v_cash bigint;
  v_profile_json jsonb;
BEGIN
  SELECT * INTO v_airport FROM public.player_airports WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_airport.license_active THEN
    RETURN jsonb_build_object('autopilot_claimed_flights', 0, 'autopilot_cash', 0, 'autopilot_xp', 0);
  END IF;

  IF v_airport.active_manager_key IS DISTINCT FROM 'ceo_alexander'
     OR v_airport.autopilot_until IS NULL THEN
    RETURN jsonb_build_object('autopilot_claimed_flights', 0, 'autopilot_cash', 0, 'autopilot_xp', 0);
  END IF;

  SELECT * INTO v_glob FROM public.airport_global_config WHERE id = 1;
  SELECT * INTO v_mgr FROM public.airport_manager_configs WHERE manager_key = 'ceo_alexander';

  FOR v_ac IN
    SELECT * FROM public.player_aircraft
    WHERE user_id = p_user_id
      AND status = 'in_flight'
      AND flight_arrives_at IS NOT NULL
      AND flight_arrives_at <= LEAST(p_now, v_airport.autopilot_until)
    FOR UPDATE
  LOOP
    v_claimed_count := v_claimed_count + 1;
    v_cash_added := v_cash_added + v_ac.flight_revenue_cash;
    v_xp_added := v_xp_added + v_ac.flight_xp_reward;

    UPDATE public.player_profiles
    SET cash = cash + v_ac.flight_revenue_cash
    WHERE id = p_user_id OR user_id = p_user_id;

    UPDATE public.player_airports
    SET aviation_xp = aviation_xp + v_ac.flight_xp_reward,
        flights_completed = flights_completed + 1,
        total_flight_revenue_cash = total_flight_revenue_cash + v_ac.flight_revenue_cash,
        updated_at = p_now
    WHERE user_id = p_user_id;

    -- Relaunch if airport still within 72h auto-pilot window and player has fuel cash
    IF p_now < v_airport.autopilot_until THEN
      SELECT * INTO v_model FROM public.airport_aircraft_configs WHERE model_key = v_ac.model_key;
      SELECT * INTO v_dest FROM public.airport_destination_configs
      WHERE dest_key = COALESCE(v_ac.last_destination_key, 'riyadh');

      IF FOUND AND v_model.tier >= v_dest.min_tier THEN
        v_dur_secs := GREATEST(60, ROUND(v_model.base_flight_secs::numeric * v_dest.multiplier * ((100 - public._airport_hangar_reduction_pct(v_airport.hangar_level))::numeric / 100.0))::int);
        v_fuel_cash := GREATEST(0::bigint, ROUND(v_model.base_fuel_cash::numeric * v_dest.multiplier * ((100 - public._airport_hangar_reduction_pct(v_airport.hangar_level) - v_mgr.ops_cost_reduction_pct)::numeric / 100.0))::bigint);
        v_rev_cash := GREATEST(1::bigint, ROUND(v_model.base_revenue_cash::numeric * v_dest.multiplier * ((100 + public._airport_terminal_bonus_pct(v_airport.terminal_level) + v_mgr.revenue_bonus_pct)::numeric / 100.0))::bigint);
        v_xp := GREATEST(1, ROUND(v_model.base_xp::numeric * v_dest.multiplier * ((100 + v_mgr.xp_bonus_pct)::numeric / 100.0))::int);

        SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = p_user_id OR p.user_id = p_user_id LIMIT 1;
        v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);

        IF v_cash >= v_fuel_cash THEN
          UPDATE public.player_profiles SET cash = cash - v_fuel_cash WHERE id = p_user_id OR user_id = p_user_id;
          UPDATE public.player_aircraft
          SET status = 'in_flight',
              destination_key = v_dest.dest_key,
              last_destination_key = v_dest.dest_key,
              flight_started_at = p_now,
              flight_arrives_at = p_now + make_interval(secs => v_dur_secs),
              flight_revenue_cash = v_rev_cash,
              flight_xp_reward = v_xp,
              updated_at = p_now
          WHERE id = v_ac.id;
        ELSE
          UPDATE public.player_aircraft
          SET status = 'idle', destination_key = NULL, flight_started_at = NULL, flight_arrives_at = NULL,
              flight_revenue_cash = 0, flight_xp_reward = 0, updated_at = p_now
          WHERE id = v_ac.id;
        END IF;
      ELSE
        UPDATE public.player_aircraft
        SET status = 'idle', destination_key = NULL, flight_started_at = NULL, flight_arrives_at = NULL,
            flight_revenue_cash = 0, flight_xp_reward = 0, updated_at = p_now
        WHERE id = v_ac.id;
      END IF;
    ELSE
      UPDATE public.player_aircraft
      SET status = 'idle', destination_key = NULL, flight_started_at = NULL, flight_arrives_at = NULL,
          flight_revenue_cash = 0, flight_xp_reward = 0, updated_at = p_now
      WHERE id = v_ac.id;
    END IF;
  END LOOP;

  -- Refresh 72h offline auto-pilot window whenever player syncs
  UPDATE public.player_airports
  SET autopilot_until = p_now + make_interval(hours => v_glob.autopilot_max_hours),
      updated_at = p_now
  WHERE user_id = p_user_id;

  IF v_claimed_count > 0 THEN
    PERFORM public.recalculate_player_power_score(p_user_id);
  END IF;

  RETURN jsonb_build_object(
    'autopilot_claimed_flights', v_claimed_count,
    'autopilot_cash', v_cash_added,
    'autopilot_xp', v_xp_added
  );
END;
$$;

-- 6. RPC 1: Activate Airport License (+ Free Cessna Sky Courier)
CREATE OR REPLACE FUNCTION public.activate_airport_hub(
  p_airport_name text DEFAULT NULL,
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
  v_clean_name text := COALESCE(NULLIF(trim(p_airport_name), ''), 'مطار الإمبراطورية الدولي');
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_owner_col text := public.resolve_player_buildings_owner_col();
  v_owned_count int := 0;
  v_profile_json jsonb;
  v_glob public.airport_global_config%ROWTYPE;
  v_airport public.player_airports%ROWTYPE;
  v_cash bigint;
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

  EXECUTE format(
    'SELECT COUNT(*)::int FROM public.player_buildings WHERE %I = $1 AND building_key = ''airport'' AND level >= 1',
    v_owner_col
  ) INTO v_owned_count USING v_user_id;

  IF COALESCE(v_owned_count, 0) <= 0 THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Construct the Airport building in your city first';
  END IF;

  SELECT * INTO v_glob FROM public.airport_global_config WHERE id = 1;

  INSERT INTO public.player_airports (user_id, airport_name, transit_last_collected_at, duty_free_last_collected_at)
  VALUES (v_user_id, left(v_clean_name, 40), v_now, v_now)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT * INTO v_airport FROM public.player_airports WHERE user_id = v_user_id FOR UPDATE;
  IF v_airport.license_active THEN
    RETURN jsonb_build_object('success', true, 'already_active', true, 'server_now_utc', v_now);
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_glob.license_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for Airport License';
  END IF;

  IF v_glob.license_cost_cash > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash - v_glob.license_cost_cash
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_airports
  SET license_active = true,
      airport_name = left(v_clean_name, 40),
      license_activated_at = v_now,
      transit_last_collected_at = v_now,
      duty_free_last_collected_at = v_now,
      updated_at = v_now
  WHERE user_id = v_user_id;

  INSERT INTO public.player_aircraft (user_id, model_key, is_free_gift, purchase_price_cash)
  VALUES (v_user_id, 'cessna_sky_courier', true, 0);

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'cash_spent', v_glob.license_cost_cash,
    'free_aircraft', 'cessna_sky_courier',
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'activate_airport_hub', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 7. RPC 2 & 3: Rename Airport & Sync Auto-Pilot
CREATE OR REPLACE FUNCTION public.rename_airport_hub(
  p_airport_name text,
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
  v_clean text := trim(COALESCE(p_airport_name, ''));
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF char_length(v_clean) < 3 OR char_length(v_clean) > 40 THEN
    RAISE EXCEPTION 'INVALID_AIRPORT_NAME:Name must be 3..40 characters';
  END IF;
  UPDATE public.player_airports SET airport_name = v_clean, updated_at = v_now WHERE user_id = v_user_id;
  RETURN jsonb_build_object('success', true, 'airport_name', v_clean, 'server_now_utc', v_now);
END;
$$;

CREATE OR REPLACE FUNCTION public.sync_airport_hub()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_sync jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  v_sync := public._airport_sync_autopilot_locked(v_user_id, v_now);
  RETURN v_sync || jsonb_build_object('success', true, 'server_now_utc', v_now);
END;
$$;

-- 8. RPC 4: Upgrade Airport Facility (runway, terminal, hangar, duty_free — Lv 1..4)
CREATE OR REPLACE FUNCTION public.upgrade_airport_facility(
  p_facility text,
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
  v_clean text := lower(trim(COALESCE(p_facility, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_airport public.player_airports%ROWTYPE;
  v_curr_level int;
  v_cost bigint;
  v_cash bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_clean NOT IN ('runway', 'terminal', 'hangar', 'duty_free') THEN
    RAISE EXCEPTION 'INVALID_FACILITY:Unknown airport facility %', v_clean;
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  PERFORM public._airport_sync_autopilot_locked(v_user_id, v_now);

  SELECT * INTO v_airport FROM public.player_airports WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_airport.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the airport license first';
  END IF;

  v_curr_level := CASE v_clean
    WHEN 'runway' THEN v_airport.runway_level
    WHEN 'terminal' THEN v_airport.terminal_level
    WHEN 'hangar' THEN v_airport.hangar_level
    ELSE v_airport.duty_free_level
  END;

  IF v_curr_level >= 4 THEN
    RAISE EXCEPTION 'MAX_LEVEL:Facility is already at max level 4';
  END IF;

  v_cost := public._airport_facility_upgrade_cost(v_clean, v_curr_level);
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for airport facility upgrade';
  END IF;

  UPDATE public.player_profiles SET cash = cash - v_cost WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_airports
  SET runway_level = CASE WHEN v_clean = 'runway' THEN v_curr_level + 1 ELSE runway_level END,
      terminal_level = CASE WHEN v_clean = 'terminal' THEN v_curr_level + 1 ELSE terminal_level END,
      hangar_level = CASE WHEN v_clean = 'hangar' THEN v_curr_level + 1 ELSE hangar_level END,
      duty_free_level = CASE WHEN v_clean = 'duty_free' THEN v_curr_level + 1 ELSE duty_free_level END,
      duty_free_last_collected_at = CASE WHEN v_clean = 'duty_free' AND duty_free_level = 0 THEN v_now ELSE duty_free_last_collected_at END,
      updated_at = v_now
  WHERE user_id = v_user_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'facility', v_clean,
    'new_level', v_curr_level + 1,
    'cash_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'upgrade_airport_facility', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 9. RPC 5 & 6: Buy & Sell Aircraft (Max 12 fleet, Runway tier lock, 50% refund)
CREATE OR REPLACE FUNCTION public.buy_aircraft(
  p_model_key text,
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
  v_clean text := lower(trim(COALESCE(p_model_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.airport_global_config%ROWTYPE;
  v_airport public.player_airports%ROWTYPE;
  v_model public.airport_aircraft_configs%ROWTYPE;
  v_fleet_count int := 0;
  v_cash bigint;
  v_new_id uuid;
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

  SELECT * INTO v_model FROM public.airport_aircraft_configs WHERE model_key = v_clean AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_MODEL_KEY:Unknown aircraft %', v_clean;
  END IF;

  IF v_airport.runway_level < v_model.tier THEN
    RAISE EXCEPTION 'RUNWAY_TIER_REQUIRED:Upgrade Runway to Lv.% to unlock this aircraft', v_model.tier;
  END IF;

  SELECT COUNT(*)::int INTO v_fleet_count FROM public.player_aircraft WHERE user_id = v_user_id;
  IF v_fleet_count >= v_glob.max_fleet_size THEN
    RAISE EXCEPTION 'MAX_FLEET_SIZE:Max fleet size % reached', v_glob.max_fleet_size;
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_model.purchase_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to purchase aircraft';
  END IF;

  UPDATE public.player_profiles SET cash = cash - v_model.purchase_cash WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_aircraft (user_id, model_key, is_free_gift, purchase_price_cash)
  VALUES (v_user_id, v_clean, false, v_model.purchase_cash)
  RETURNING id INTO v_new_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'aircraft_id', v_new_id,
    'model_key', v_clean,
    'cash_spent', v_model.purchase_cash,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'buy_aircraft', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.sell_aircraft(
  p_aircraft_id uuid,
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
  v_glob public.airport_global_config%ROWTYPE;
  v_ac public.player_aircraft%ROWTYPE;
  v_refund bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_glob FROM public.airport_global_config WHERE id = 1;
  SELECT * INTO v_ac FROM public.player_aircraft WHERE id = p_aircraft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'AIRCRAFT_NOT_FOUND:Aircraft not found';
  END IF;
  IF v_ac.status <> 'idle' THEN
    RAISE EXCEPTION 'AIRCRAFT_NOT_IDLE:Wait for aircraft to land before selling';
  END IF;

  IF NOT v_ac.is_free_gift THEN
    v_refund := ROUND(v_ac.purchase_price_cash::numeric * v_glob.sell_refund_pct::numeric / 100.0)::bigint;
  END IF;

  DELETE FROM public.player_aircraft WHERE id = p_aircraft_id;
  IF v_refund > 0 THEN
    UPDATE public.player_profiles SET cash = cash + v_refund WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'aircraft_id', p_aircraft_id,
    'collected_cash', v_refund,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'sell_aircraft', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 10. RPC 7, 8, 9: Dispatch, Bullion Speedup, and Claim Flight
CREATE OR REPLACE FUNCTION public.dispatch_airport_flight(
  p_aircraft_id uuid,
  p_destination_key text,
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
  v_clean_dest text := lower(trim(COALESCE(p_destination_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.airport_global_config%ROWTYPE;
  v_airport public.player_airports%ROWTYPE;
  v_ac public.player_aircraft%ROWTYPE;
  v_model public.airport_aircraft_configs%ROWTYPE;
  v_dest public.airport_destination_configs%ROWTYPE;
  v_mgr_rev int := 0;
  v_mgr_ops int := 0;
  v_mgr_xp int := 0;
  v_in_flight int := 0;
  v_dur_secs int;
  v_fuel_cash bigint;
  v_rev_cash bigint;
  v_xp int;
  v_cash bigint;
  v_arrives_at timestamptz;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  PERFORM public._airport_sync_autopilot_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.airport_global_config WHERE id = 1;
  SELECT * INTO v_airport FROM public.player_airports WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_airport.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the airport license first';
  END IF;

  SELECT * INTO v_ac FROM public.player_aircraft WHERE id = p_aircraft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'AIRCRAFT_NOT_FOUND:Aircraft not found'; END IF;
  IF v_ac.status <> 'idle' THEN RAISE EXCEPTION 'AIRCRAFT_NOT_IDLE:Aircraft already in flight'; END IF;

  SELECT COUNT(*)::int INTO v_in_flight FROM public.player_aircraft WHERE user_id = v_user_id AND status = 'in_flight';
  IF v_in_flight >= v_glob.max_concurrent_flights THEN
    RAISE EXCEPTION 'MAX_CONCURRENT_FLIGHTS:Max % concurrent flights active', v_glob.max_concurrent_flights;
  END IF;

  SELECT * INTO v_model FROM public.airport_aircraft_configs WHERE model_key = v_ac.model_key;
  SELECT * INTO v_dest FROM public.airport_destination_configs WHERE dest_key = v_clean_dest AND enabled = true;
  IF NOT FOUND THEN RAISE EXCEPTION 'INVALID_DEST_KEY:Unknown destination %', v_clean_dest; END IF;

  IF v_model.tier < v_dest.min_tier THEN
    RAISE EXCEPTION 'AIRCRAFT_TIER_TOO_LOW:Destination requires Tier % aircraft', v_dest.min_tier;
  END IF;

  IF v_airport.active_manager_key IS NOT NULL THEN
    SELECT revenue_bonus_pct, ops_cost_reduction_pct, xp_bonus_pct
    INTO v_mgr_rev, v_mgr_ops, v_mgr_xp
    FROM public.airport_manager_configs
    WHERE manager_key = v_airport.active_manager_key;
  END IF;

  v_dur_secs := GREATEST(60, ROUND(v_model.base_flight_secs::numeric * v_dest.multiplier * ((100 - public._airport_hangar_reduction_pct(v_airport.hangar_level))::numeric / 100.0))::int);
  v_fuel_cash := GREATEST(0::bigint, ROUND(v_model.base_fuel_cash::numeric * v_dest.multiplier * ((100 - public._airport_hangar_reduction_pct(v_airport.hangar_level) - COALESCE(v_mgr_ops, 0))::numeric / 100.0))::bigint);
  v_rev_cash := GREATEST(1::bigint, ROUND(v_model.base_revenue_cash::numeric * v_dest.multiplier * ((100 + public._airport_terminal_bonus_pct(v_airport.terminal_level) + COALESCE(v_mgr_rev, 0))::numeric / 100.0))::bigint);
  v_xp := GREATEST(1, ROUND(v_model.base_xp::numeric * v_dest.multiplier * ((100 + COALESCE(v_mgr_xp, 0))::numeric / 100.0))::int);

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_fuel_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for fuel and takeoff costs';
  END IF;

  v_arrives_at := v_now + make_interval(secs => v_dur_secs);

  IF v_fuel_cash > 0 THEN
    UPDATE public.player_profiles SET cash = cash - v_fuel_cash WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_aircraft
  SET status = 'in_flight',
      destination_key = v_clean_dest,
      last_destination_key = v_clean_dest,
      flight_started_at = v_now,
      flight_arrives_at = v_arrives_at,
      flight_revenue_cash = v_rev_cash,
      flight_xp_reward = v_xp,
      updated_at = v_now
  WHERE id = p_aircraft_id;

  v_result := jsonb_build_object(
    'success', true,
    'aircraft_id', p_aircraft_id,
    'destination_key', v_clean_dest,
    'cash_spent', v_fuel_cash,
    'expected_revenue_cash', v_rev_cash,
    'arrives_at', v_arrives_at,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'dispatch_airport_flight', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_airport_flight(
  p_aircraft_id uuid,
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

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant flight finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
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

CREATE OR REPLACE FUNCTION public.claim_airport_flight(
  p_aircraft_id uuid,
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
  v_ac public.player_aircraft%ROWTYPE;
  v_rev bigint;
  v_xp int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_ac FROM public.player_aircraft WHERE id = p_aircraft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR v_ac.status <> 'in_flight' THEN
    RAISE EXCEPTION 'FLIGHT_NOT_ACTIVE:Aircraft has no active flight';
  END IF;
  IF v_ac.flight_arrives_at > v_now THEN
    RAISE EXCEPTION 'FLIGHT_NOT_READY:Flight is still en route';
  END IF;

  v_rev := v_ac.flight_revenue_cash;
  v_xp := v_ac.flight_xp_reward;

  UPDATE public.player_profiles SET cash = cash + v_rev WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_airports
  SET aviation_xp = aviation_xp + v_xp,
      flights_completed = flights_completed + 1,
      total_flight_revenue_cash = total_flight_revenue_cash + v_rev,
      updated_at = v_now
  WHERE user_id = v_user_id;

  UPDATE public.player_aircraft
  SET status = 'idle',
      destination_key = NULL,
      flight_started_at = NULL,
      flight_arrives_at = NULL,
      flight_revenue_cash = 0,
      flight_xp_reward = 0,
      updated_at = v_now
  WHERE id = p_aircraft_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'aircraft_id', p_aircraft_id,
    'collected_cash', v_rev,
    'xp_gained', v_xp,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_airport_flight', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 11. RPC 10 & 11: Collect 8h-Capped Passive Income & Hire/Activate Manager
CREATE OR REPLACE FUNCTION public.collect_airport_passive(
  p_stream text DEFAULT 'all',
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
  v_clean text := lower(trim(COALESCE(p_stream, 'all')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_glob public.airport_global_config%ROWTYPE;
  v_airport public.player_airports%ROWTYPE;
  v_transit_hours numeric := 0;
  v_df_hours numeric := 0;
  v_transit_cash bigint := 0;
  v_df_cash bigint := 0;
  v_total_cash bigint := 0;
  v_xp_gained int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_glob FROM public.airport_global_config WHERE id = 1;
  SELECT * INTO v_airport FROM public.player_airports WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_airport.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the airport license first';
  END IF;

  IF v_clean IN ('all', 'transit') THEN
    v_transit_hours := LEAST(v_glob.passive_cap_hours::numeric, GREATEST(0.0, EXTRACT(EPOCH FROM (v_now - v_airport.transit_last_collected_at)) / 3600.0));
    v_transit_cash := FLOOR(v_transit_hours * public._airport_transit_hourly_cash(v_airport.runway_level))::bigint;
    v_xp_gained := FLOOR(v_transit_hours * 40.0 * v_airport.runway_level)::int;
  END IF;

  IF v_clean IN ('all', 'duty_free') AND v_airport.duty_free_level > 0 THEN
    v_df_hours := LEAST(v_glob.passive_cap_hours::numeric, GREATEST(0.0, EXTRACT(EPOCH FROM (v_now - v_airport.duty_free_last_collected_at)) / 3600.0));
    v_df_cash := FLOOR(v_df_hours * public._airport_duty_free_hourly_cash(v_airport.duty_free_level))::bigint;
  END IF;

  v_total_cash := v_transit_cash + v_df_cash;
  IF v_total_cash <= 0 AND v_xp_gained <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_COLLECT:No airport passive earnings accrued yet';
  END IF;

  UPDATE public.player_profiles SET cash = cash + v_total_cash WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_airports
  SET transit_last_collected_at = CASE WHEN v_clean IN ('all', 'transit') THEN v_now ELSE transit_last_collected_at END,
      duty_free_last_collected_at = CASE WHEN v_clean IN ('all', 'duty_free') AND duty_free_level > 0 THEN v_now ELSE duty_free_last_collected_at END,
      aviation_xp = aviation_xp + v_xp_gained,
      total_flight_revenue_cash = total_flight_revenue_cash + v_total_cash,
      updated_at = v_now
  WHERE user_id = v_user_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'collected_cash', v_total_cash,
    'xp_gained', v_xp_gained,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'collect_airport_passive', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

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

GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.activate_airport_hub(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.rename_airport_hub(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_airport_hub() TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_airport_facility(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.buy_aircraft(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sell_aircraft(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.dispatch_airport_flight(uuid, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_airport_flight(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_airport_flight(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_airport_passive(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.hire_airport_manager(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ----------------------------------------------------------------------------
-- SECTION: supabase\migrations\20261124_step5_9_space_exploration_hub.sql
-- ----------------------------------------------------------------------------
-- ============================================================================
-- Kings of Money (KOM) - Step 5.9 (Phase D)
-- Space Exploration Hub & 24h Cosmic Metal Exchange:
-- - 4 Spacecraft Tiers (Orion-1 Scout 800kg -> Quantum Dreadnought 7,000kg)
-- - 4 Exploration Targets (Moon 12h, Mars 24h, Asteroid Belt 48h, Jupiter/Europa 72h + Dark Matter)
-- - 4 Facilities (Launch Pads max 3 -> Hangar cap pads+2, Mission Control max 4,
--   Ore Warehouse max 4 -> 1t/5t/20t/100t, Quantum Refinery max 4)
-- - 3 Managers (Dr. Liam -20% duration, Dr. Sarah +25% yield, Admiral Falcon VIP Auto-Pilot)
-- - 75% Total Time-Reduction Cap enforced server-side
-- - 24h Cairo Cosmic Metal Exchange (-25% .. +35%)
-- - Direct Dark Matter crediting into player_profiles.dark_matter + Bullion Speedups
-- ============================================================================

-- 1. Live-Tunable Config Tables
CREATE TABLE IF NOT EXISTS public.space_global_config (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  license_cost_cash bigint NOT NULL DEFAULT 120000 CHECK (license_cost_cash >= 0),
  max_duration_reduction_pct int NOT NULL DEFAULT 75 CHECK (max_duration_reduction_pct BETWEEN 10 AND 90),
  autopilot_max_hours int NOT NULL DEFAULT 72 CHECK (autopilot_max_hours BETWEEN 1 AND 168),
  sell_refund_pct int NOT NULL DEFAULT 50 CHECK (sell_refund_pct BETWEEN 0 AND 100),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.space_global_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.space_craft_configs (
  craft_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  tier int NOT NULL CHECK (tier BETWEEN 1 AND 4),
  payload_kg int NOT NULL CHECK (payload_kg >= 100),
  purchase_cash bigint NOT NULL CHECK (purchase_cash > 0),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.space_craft_configs (
  craft_key, name_ar, name_en, tier, payload_kg, purchase_cash, sort_order
)
VALUES
  ('orion_1_scout', 'مستكشف أوريون-1', 'Orion-1 Scout', 1, 800, 45000, 1),
  ('falcon_star', 'فالكون ستار', 'Falcon Star', 2, 1500, 140000, 2),
  ('heavy_starship', 'ستارشيب الثقيلة', 'Heavy Starship', 3, 3500, 360000, 3),
  ('quantum_dreadnought', 'المدمرة الكمومية', 'Quantum Dreadnought', 4, 7000, 850000, 4)
ON CONFLICT (craft_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  tier = EXCLUDED.tier,
  payload_kg = EXCLUDED.payload_kg,
  purchase_cash = EXCLUDED.purchase_cash,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.space_planet_configs (
  planet_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  min_tier int NOT NULL CHECK (min_tier BETWEEN 1 AND 4),
  base_duration_secs int NOT NULL CHECK (base_duration_secs >= 60),
  launch_cost_cash bigint NOT NULL DEFAULT 0 CHECK (launch_cost_cash >= 0),
  base_xp int NOT NULL DEFAULT 100 CHECK (base_xp >= 1),
  has_dark_matter boolean NOT NULL DEFAULT false,
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.space_planet_configs (
  planet_key, name_ar, name_en, min_tier, base_duration_secs, launch_cost_cash, base_xp, has_dark_matter, sort_order
)
VALUES
  ('moon', 'القمر', 'The Moon', 1, 43200, 8000, 250, false, 1),
  ('mars', 'المريخ', 'Mars', 2, 86400, 24000, 650, false, 2),
  ('asteroid_belt', 'حزام الكويكبات', 'Asteroid Belt', 3, 172800, 65000, 1600, false, 3),
  ('jupiter_europa', 'المشتري وأوروبا', 'Jupiter & Europa', 4, 259200, 150000, 4200, true, 4)
ON CONFLICT (planet_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  min_tier = EXCLUDED.min_tier,
  base_duration_secs = EXCLUDED.base_duration_secs,
  launch_cost_cash = EXCLUDED.launch_cost_cash,
  base_xp = EXCLUDED.base_xp,
  has_dark_matter = EXCLUDED.has_dark_matter,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.space_resource_configs (
  resource_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  base_price_cash bigint NOT NULL DEFAULT 0 CHECK (base_price_cash >= 0),
  unit_weight_kg int NOT NULL DEFAULT 1 CHECK (unit_weight_kg >= 0),
  stored_in_warehouse boolean NOT NULL DEFAULT true,
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.space_resource_configs (
  resource_key, name_ar, name_en, base_price_cash, unit_weight_kg, stored_in_warehouse, sort_order
)
VALUES
  ('regolith', 'تراب قمري (ريجوليث)', 'Lunar Regolith', 60, 1, true, 1),
  ('meteoric_iron', 'حديد نيزكي', 'Meteoric Iron', 145, 1, true, 2),
  ('platinum', 'بلاتين فضائي', 'Space Platinum', 380, 1, true, 3),
  ('helium3', 'هيليوم-3', 'Helium-3', 720, 1, true, 4),
  ('space_lithium', 'ليثيوم فضائي', 'Space Lithium', 1250, 1, true, 5),
  ('dark_matter', 'مادة مظلمة', 'Dark Matter', 0, 0, false, 6)
ON CONFLICT (resource_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  base_price_cash = EXCLUDED.base_price_cash,
  unit_weight_kg = EXCLUDED.unit_weight_kg,
  stored_in_warehouse = EXCLUDED.stored_in_warehouse,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.space_manager_configs (
  manager_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  tier int NOT NULL CHECK (tier BETWEEN 1 AND 3),
  is_vip boolean NOT NULL DEFAULT false,
  cost_cash bigint NOT NULL DEFAULT 0,
  cost_bullion int NOT NULL DEFAULT 0,
  duration_reduction_pct int NOT NULL DEFAULT 0,
  yield_bonus_pct int NOT NULL DEFAULT 0,
  sell_bonus_pct int NOT NULL DEFAULT 0,
  has_autopilot boolean NOT NULL DEFAULT false,
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.space_manager_configs (
  manager_key, name_ar, name_en, tier, is_vip, cost_cash, cost_bullion,
  duration_reduction_pct, yield_bonus_pct, sell_bonus_pct, has_autopilot, sort_order
)
VALUES
  ('dr_liam', 'د. ليام فانس', 'Dr. Liam Vance', 1, false, 95000, 0, 20, 0, 0, false, 1),
  ('dr_sarah', 'د. سارة تشين', 'Dr. Sarah Chen', 2, false, 240000, 0, 0, 25, 0, false, 2),
  ('admiral_falcon', 'الأدميرال فالكون (VIP)', 'Admiral Falcon (VIP)', 3, true, 0, 150, 15, 15, 15, true, 3)
ON CONFLICT (manager_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  tier = EXCLUDED.tier,
  is_vip = EXCLUDED.is_vip,
  cost_cash = EXCLUDED.cost_cash,
  cost_bullion = EXCLUDED.cost_bullion,
  duration_reduction_pct = EXCLUDED.duration_reduction_pct,
  yield_bonus_pct = EXCLUDED.yield_bonus_pct,
  sell_bonus_pct = EXCLUDED.sell_bonus_pct,
  has_autopilot = EXCLUDED.has_autopilot,
  sort_order = EXCLUDED.sort_order;

ALTER TABLE public.space_global_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.space_craft_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.space_planet_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.space_resource_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.space_manager_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'space_global_config' AND policyname = 'space_global_config_select_auth') THEN
    CREATE POLICY space_global_config_select_auth ON public.space_global_config FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'space_craft_configs' AND policyname = 'space_craft_configs_select_auth') THEN
    CREATE POLICY space_craft_configs_select_auth ON public.space_craft_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'space_planet_configs' AND policyname = 'space_planet_configs_select_auth') THEN
    CREATE POLICY space_planet_configs_select_auth ON public.space_planet_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'space_resource_configs' AND policyname = 'space_resource_configs_select_auth') THEN
    CREATE POLICY space_resource_configs_select_auth ON public.space_resource_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'space_manager_configs' AND policyname = 'space_manager_configs_select_auth') THEN
    CREATE POLICY space_manager_configs_select_auth ON public.space_manager_configs FOR SELECT TO authenticated USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.space_global_config TO authenticated;
GRANT SELECT ON TABLE public.space_craft_configs TO authenticated;
GRANT SELECT ON TABLE public.space_planet_configs TO authenticated;
GRANT SELECT ON TABLE public.space_resource_configs TO authenticated;
GRANT SELECT ON TABLE public.space_manager_configs TO authenticated;

-- 2. Player State Tables
CREATE TABLE IF NOT EXISTS public.player_space_stations (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  license_active boolean NOT NULL DEFAULT false,
  station_name text NOT NULL DEFAULT 'مركز الفضاء الإمبراطوري',
  license_activated_at timestamptz NULL,
  launch_pads_level int NOT NULL DEFAULT 1 CHECK (launch_pads_level BETWEEN 1 AND 3),
  mission_control_level int NOT NULL DEFAULT 1 CHECK (mission_control_level BETWEEN 1 AND 4),
  warehouse_level int NOT NULL DEFAULT 1 CHECK (warehouse_level BETWEEN 1 AND 4),
  refinery_level int NOT NULL DEFAULT 1 CHECK (refinery_level BETWEEN 1 AND 4),
  active_manager_key text NULL REFERENCES public.space_manager_configs(manager_key),
  unlocked_managers text[] NOT NULL DEFAULT ARRAY[]::text[],
  autopilot_until timestamptz NULL,
  space_xp bigint NOT NULL DEFAULT 0,
  missions_completed int NOT NULL DEFAULT 0,
  total_ore_sold_cash bigint NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.player_spacecraft (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  craft_key text NOT NULL REFERENCES public.space_craft_configs(craft_key),
  is_free_gift boolean NOT NULL DEFAULT false,
  purchase_price_cash bigint NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'idle' CHECK (status IN ('idle', 'in_mission')),
  planet_key text NULL REFERENCES public.space_planet_configs(planet_key),
  last_planet_key text NULL REFERENCES public.space_planet_configs(planet_key),
  mission_started_at timestamptz NULL,
  mission_arrives_at timestamptz NULL,
  pending_cargo jsonb NOT NULL DEFAULT '{}'::jsonb,
  pending_dark_matter int NOT NULL DEFAULT 0,
  pending_xp int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_player_spacecraft_user
  ON public.player_spacecraft (user_id, created_at);

CREATE TABLE IF NOT EXISTS public.player_space_ore_inventory (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  resource_key text NOT NULL REFERENCES public.space_resource_configs(resource_key),
  quantity bigint NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, resource_key)
);

ALTER TABLE public.player_space_stations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_spacecraft ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_space_ore_inventory ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_space_stations' AND policyname = 'player_space_stations_select_own') THEN
    CREATE POLICY player_space_stations_select_own ON public.player_space_stations FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_spacecraft' AND policyname = 'player_spacecraft_select_own') THEN
    CREATE POLICY player_spacecraft_select_own ON public.player_spacecraft FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_space_ore_inventory' AND policyname = 'player_space_ore_inventory_select_own') THEN
    CREATE POLICY player_space_ore_inventory_select_own ON public.player_space_ore_inventory FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_space_stations TO authenticated;
GRANT SELECT ON TABLE public.player_spacecraft TO authenticated;
GRANT SELECT ON TABLE public.player_space_ore_inventory TO authenticated;

-- 3. Pure Helper Functions
CREATE OR REPLACE FUNCTION public._space_warehouse_capacity_kg(p_lvl int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_lvl <= 1 THEN 1000::bigint
    WHEN p_lvl = 2 THEN 5000::bigint
    WHEN p_lvl = 3 THEN 20000::bigint
    ELSE 100000::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._space_control_reduction_pct(p_lvl int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_lvl <= 1 THEN 0
    WHEN p_lvl = 2 THEN 5
    WHEN p_lvl = 3 THEN 10
    ELSE 15
  END;
$$;

CREATE OR REPLACE FUNCTION public._space_refinery_bonus_pct(p_lvl int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_lvl <= 1 THEN 0
    WHEN p_lvl = 2 THEN 4
    WHEN p_lvl = 3 THEN 8
    ELSE 12
  END;
$$;

CREATE OR REPLACE FUNCTION public._space_exchange_swing_pct(
  p_cairo_date date,
  p_sort_order int
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT (
    MOD(
      ABS(((p_cairo_date - DATE '1970-01-01')::bigint * 37) + (p_sort_order::bigint * 19) + 11),
      61
    )::int - 25
  );
$$;

CREATE OR REPLACE FUNCTION public._space_generate_cargo_manifest(
  p_planet_key text,
  p_payload_kg int,
  p_yield_bonus_pct int,
  p_has_dark_matter boolean
)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_total_kg bigint;
  v_cargo jsonb := '{}'::jsonb;
  v_dm int := 0;
  v_regolith bigint := 0;
  v_iron bigint := 0;
  v_platinum bigint := 0;
  v_helium3 bigint := 0;
  v_lithium bigint := 0;
BEGIN
  v_total_kg := GREATEST(1, ROUND(p_payload_kg::numeric * (100 + GREATEST(0, p_yield_bonus_pct))::numeric / 100.0)::bigint);

  IF p_planet_key = 'moon' THEN
    v_regolith := ROUND(v_total_kg * 0.65)::bigint;
    v_iron := ROUND(v_total_kg * 0.25)::bigint;
    v_helium3 := GREATEST(1, v_total_kg - v_regolith - v_iron);
    v_cargo := jsonb_build_object(
      'regolith', v_regolith,
      'meteoric_iron', v_iron,
      'helium3', v_helium3
    );
  ELSIF p_planet_key = 'mars' THEN
    v_regolith := ROUND(v_total_kg * 0.25)::bigint;
    v_iron := ROUND(v_total_kg * 0.45)::bigint;
    v_platinum := ROUND(v_total_kg * 0.20)::bigint;
    v_lithium := GREATEST(1, v_total_kg - v_regolith - v_iron - v_platinum);
    v_cargo := jsonb_build_object(
      'regolith', v_regolith,
      'meteoric_iron', v_iron,
      'platinum', v_platinum,
      'space_lithium', v_lithium
    );
  ELSIF p_planet_key = 'asteroid_belt' THEN
    v_iron := ROUND(v_total_kg * 0.20)::bigint;
    v_platinum := ROUND(v_total_kg * 0.40)::bigint;
    v_helium3 := ROUND(v_total_kg * 0.20)::bigint;
    v_lithium := GREATEST(1, v_total_kg - v_iron - v_platinum - v_helium3);
    v_cargo := jsonb_build_object(
      'meteoric_iron', v_iron,
      'platinum', v_platinum,
      'helium3', v_helium3,
      'space_lithium', v_lithium
    );
  ELSE
    -- jupiter_europa
    v_platinum := ROUND(v_total_kg * 0.25)::bigint;
    v_helium3 := ROUND(v_total_kg * 0.40)::bigint;
    v_lithium := GREATEST(1, v_total_kg - v_platinum - v_helium3);
    v_cargo := jsonb_build_object(
      'platinum', v_platinum,
      'helium3', v_helium3,
      'space_lithium', v_lithium
    );
  END IF;

  IF p_has_dark_matter THEN
    v_dm := GREATEST(1, ROUND((p_payload_kg::numeric / 1000.0) * (100 + GREATEST(0, p_yield_bonus_pct))::numeric / 100.0)::int);
  END IF;

  RETURN jsonb_build_object(
    'cargo', v_cargo,
    'total_kg', v_regolith + v_iron + v_platinum + v_helium3 + v_lithium,
    'dark_matter', v_dm
  );
END;
$$;

-- 4. Update recalculate_player_power_score safely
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

  v_total_power := GREATEST(
    0,
    COALESCE(v_gear_power, 0)
    + COALESCE(v_building_power, 0)
    + COALESCE(v_troop_power, 0)
    + COALESCE(v_farm_power, 0)
    + COALESCE(v_trade_power, 0)
    + COALESCE(v_airport_power, 0)
    + COALESCE(v_space_power, 0)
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

-- 5. Internal Warehouse Usage + Smart Auto-Pilot Sync (Admiral Falcon up to 72h)
CREATE OR REPLACE FUNCTION public._space_current_warehouse_used_kg(p_user_id uuid)
RETURNS bigint
LANGUAGE sql
STABLE
AS $$
  SELECT COALESCE(SUM(inv.quantity * cfg.unit_weight_kg), 0)::bigint
  FROM public.player_space_ore_inventory inv
  JOIN public.space_resource_configs cfg ON cfg.resource_key = inv.resource_key
  WHERE inv.user_id = p_user_id
    AND cfg.stored_in_warehouse = true;
$$;

CREATE OR REPLACE FUNCTION public._space_sync_autopilot_locked(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_station public.player_space_stations%ROWTYPE;
  v_glob public.space_global_config%ROWTYPE;
  v_mgr public.space_manager_configs%ROWTYPE;
  v_craft record;
  v_cfg public.space_craft_configs%ROWTYPE;
  v_planet public.space_planet_configs%ROWTYPE;
  v_claimed_count int := 0;
  v_dm_added int := 0;
  v_xp_added int := 0;
  v_cap_kg bigint;
  v_used_kg bigint;
  v_cargo_kg bigint;
  v_kv record;
  v_red_pct int;
  v_yield_pct int;
  v_dur_secs int;
  v_manifest jsonb;
  v_cash bigint;
  v_profile_json jsonb;
BEGIN
  SELECT * INTO v_station FROM public.player_space_stations WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_station.license_active THEN
    RETURN jsonb_build_object('autopilot_claimed_missions', 0, 'autopilot_dark_matter', 0, 'autopilot_xp', 0);
  END IF;

  IF v_station.active_manager_key IS DISTINCT FROM 'admiral_falcon'
     OR v_station.autopilot_until IS NULL THEN
    RETURN jsonb_build_object('autopilot_claimed_missions', 0, 'autopilot_dark_matter', 0, 'autopilot_xp', 0);
  END IF;

  SELECT * INTO v_glob FROM public.space_global_config WHERE id = 1;
  SELECT * INTO v_mgr FROM public.space_manager_configs WHERE manager_key = 'admiral_falcon';
  v_cap_kg := public._space_warehouse_capacity_kg(v_station.warehouse_level);

  FOR v_craft IN
    SELECT * FROM public.player_spacecraft
    WHERE user_id = p_user_id
      AND status = 'in_mission'
      AND mission_arrives_at IS NOT NULL
      AND mission_arrives_at <= LEAST(p_now, v_station.autopilot_until)
    FOR UPDATE
  LOOP
    v_used_kg := public._space_current_warehouse_used_kg(p_user_id);
    SELECT COALESCE(SUM((v_craft.pending_cargo->>k)::bigint), 0)::bigint
    INTO v_cargo_kg
    FROM jsonb_object_keys(v_craft.pending_cargo) AS k;

    IF v_used_kg + v_cargo_kg > v_cap_kg THEN
      -- Stop auto-unloading when warehouse is full; let player sell ore first.
      EXIT;
    END IF;

    FOR v_kv IN
      SELECT key, value::bigint AS qty
      FROM jsonb_each_text(v_craft.pending_cargo)
    LOOP
      IF v_kv.qty > 0 THEN
        INSERT INTO public.player_space_ore_inventory (user_id, resource_key, quantity, updated_at)
        VALUES (p_user_id, v_kv.key, v_kv.qty, p_now)
        ON CONFLICT (user_id, resource_key) DO UPDATE SET
          quantity = public.player_space_ore_inventory.quantity + EXCLUDED.quantity,
          updated_at = p_now;
      END IF;
    END LOOP;

    IF v_craft.pending_dark_matter > 0 THEN
      UPDATE public.player_profiles
      SET dark_matter = COALESCE(dark_matter, 0) + v_craft.pending_dark_matter
      WHERE id = p_user_id OR user_id = p_user_id;
      v_dm_added := v_dm_added + v_craft.pending_dark_matter;
    END IF;

    v_claimed_count := v_claimed_count + 1;
    v_xp_added := v_xp_added + v_craft.pending_xp;

    UPDATE public.player_space_stations
    SET space_xp = space_xp + v_craft.pending_xp,
        missions_completed = missions_completed + 1,
        updated_at = p_now
    WHERE user_id = p_user_id;

    -- Relaunch if within 72h Auto-Pilot window and player has launch cash
    IF p_now < v_station.autopilot_until THEN
      SELECT * INTO v_cfg FROM public.space_craft_configs WHERE craft_key = v_craft.craft_key;
      SELECT * INTO v_planet
      FROM public.space_planet_configs
      WHERE planet_key = COALESCE(v_craft.planet_key, v_craft.last_planet_key, 'moon');

      SELECT to_jsonb(p) INTO v_profile_json
      FROM public.player_profiles p
      WHERE p.id = p_user_id OR p.user_id = p_user_id
      LIMIT 1 FOR UPDATE;
      v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);

      IF FOUND AND v_cfg.tier >= v_planet.min_tier AND v_cash >= v_planet.launch_cost_cash THEN
        IF v_planet.launch_cost_cash > 0 THEN
          UPDATE public.player_profiles
          SET cash = cash - v_planet.launch_cost_cash
          WHERE id = p_user_id OR user_id = p_user_id;
        END IF;

        v_red_pct := LEAST(
          v_glob.max_duration_reduction_pct,
          public._space_control_reduction_pct(v_station.mission_control_level)
          + COALESCE(v_mgr.duration_reduction_pct, 0)
        );
        v_yield_pct := public._space_refinery_bonus_pct(v_station.refinery_level)
          + COALESCE(v_mgr.yield_bonus_pct, 0);
        v_dur_secs := GREATEST(60, ROUND(v_planet.base_duration_secs::numeric * (100 - v_red_pct)::numeric / 100.0)::int);
        v_manifest := public._space_generate_cargo_manifest(
          v_planet.planet_key,
          v_cfg.payload_kg,
          v_yield_pct,
          v_planet.has_dark_matter
        );

        UPDATE public.player_spacecraft
        SET status = 'in_mission',
            last_planet_key = planet_key,
            planet_key = v_planet.planet_key,
            mission_started_at = p_now,
            mission_arrives_at = p_now + make_interval(secs => v_dur_secs),
            pending_cargo = v_manifest->'cargo',
            pending_dark_matter = COALESCE((v_manifest->>'dark_matter')::int, 0),
            pending_xp = v_planet.base_xp,
            updated_at = p_now
        WHERE id = v_craft.id;
      ELSE
        UPDATE public.player_spacecraft
        SET status = 'idle',
            last_planet_key = planet_key,
            planet_key = NULL,
            mission_started_at = NULL,
            mission_arrives_at = NULL,
            pending_cargo = '{}'::jsonb,
            pending_dark_matter = 0,
            pending_xp = 0,
            updated_at = p_now
        WHERE id = v_craft.id;
      END IF;
    ELSE
      UPDATE public.player_spacecraft
      SET status = 'idle',
          last_planet_key = planet_key,
          planet_key = NULL,
          mission_started_at = NULL,
          mission_arrives_at = NULL,
          pending_cargo = '{}'::jsonb,
          pending_dark_matter = 0,
          pending_xp = 0,
          updated_at = p_now
      WHERE id = v_craft.id;
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'autopilot_claimed_missions', v_claimed_count,
    'autopilot_dark_matter', v_dm_added,
    'autopilot_xp', v_xp_added
  );
END;
$$;

-- 6. Helper to build full sync payload
CREATE OR REPLACE FUNCTION public._space_build_sync_payload(
  p_user_id uuid,
  p_now timestamptz,
  p_autopilot jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cairo_date date := (p_now AT TIME ZONE 'Africa/Cairo')::date;
  v_station jsonb;
  v_fleet jsonb;
  v_inv jsonb;
  v_quotes jsonb;
  v_profile jsonb;
  v_sell_bonus_pct int := 0;
BEGIN
  SELECT to_jsonb(s) INTO v_station
  FROM public.player_space_stations s
  WHERE s.user_id = p_user_id;

  IF v_station IS NOT NULL AND (v_station->>'active_manager_key') IS NOT NULL THEN
    SELECT COALESCE(m.sell_bonus_pct, 0) INTO v_sell_bonus_pct
    FROM public.space_manager_configs m
    WHERE m.manager_key = (v_station->>'active_manager_key');
  END IF;

  SELECT COALESCE(jsonb_agg(to_jsonb(sc) ORDER BY sc.created_at), '[]'::jsonb)
  INTO v_fleet
  FROM public.player_spacecraft sc
  WHERE sc.user_id = p_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(inv)), '[]'::jsonb)
  INTO v_inv
  FROM public.player_space_ore_inventory inv
  WHERE inv.user_id = p_user_id AND inv.quantity > 0;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'resource_key', r.resource_key,
    'name_ar', r.name_ar,
    'name_en', r.name_en,
    'base_price_cash', r.base_price_cash,
    'swing_pct', public._space_exchange_swing_pct(v_cairo_date, r.sort_order),
    'effective_price_cash', ROUND(
      r.base_price_cash::numeric
      * (100 + public._space_exchange_swing_pct(v_cairo_date, r.sort_order))::numeric / 100.0
      * (100 + v_sell_bonus_pct)::numeric / 100.0
    )::bigint
  ) ORDER BY r.sort_order), '[]'::jsonb)
  INTO v_quotes
  FROM public.space_resource_configs r
  WHERE r.enabled = true AND r.stored_in_warehouse = true;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  RETURN jsonb_build_object(
    'success', true,
    'server_now_utc', p_now,
    'cairo_date', to_char(v_cairo_date, 'YYYY-MM-DD'),
    'station', v_station,
    'fleet', v_fleet,
    'inventory', v_inv,
    'exchange_quotes', v_quotes,
    'profile', v_profile,
    'autopilot', COALESCE(p_autopilot, '{}'::jsonb)
  );
END;
$$;

-- 7. RPC 1 & 2: Activate & Sync Space Hub
CREATE OR REPLACE FUNCTION public.activate_space_hub(
  p_station_name text DEFAULT 'مركز الفضاء الإمبراطوري',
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
  v_clean_name text := COALESCE(NULLIF(trim(p_station_name), ''), 'مركز الفضاء الإمبراطوري');
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.space_global_config%ROWTYPE;
  v_station public.player_space_stations%ROWTYPE;
  v_cash bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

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
  LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Profile not found'; END IF;

  SELECT * INTO v_glob FROM public.space_global_config WHERE id = 1;
  SELECT * INTO v_station FROM public.player_space_stations WHERE user_id = v_user_id FOR UPDATE;
  IF FOUND AND v_station.license_active THEN
    RAISE EXCEPTION 'LICENSE_ALREADY_ACTIVE:Space exploration license is already active';
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_glob.license_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for space hub license';
  END IF;

  IF v_glob.license_cost_cash > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash - v_glob.license_cost_cash
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  INSERT INTO public.player_space_stations (
    user_id, license_active, station_name, license_activated_at, updated_at
  )
  VALUES (v_user_id, true, left(v_clean_name, 48), v_now, v_now)
  ON CONFLICT (user_id) DO UPDATE SET
    license_active = true,
    station_name = left(v_clean_name, 48),
    license_activated_at = COALESCE(public.player_space_stations.license_activated_at, v_now),
    updated_at = v_now;

  -- Starter Orion-1 Scout (if player has zero spacecraft)
  IF NOT EXISTS (SELECT 1 FROM public.player_spacecraft WHERE user_id = v_user_id) THEN
    INSERT INTO public.player_spacecraft (
      user_id, craft_key, is_free_gift, purchase_price_cash, status
    )
    VALUES (v_user_id, 'orion_1_scout', true, 0, 'idle');
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'activate_space_hub', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.sync_space_hub()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_autopilot jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  v_autopilot := public._space_sync_autopilot_locked(v_user_id, v_now);
  IF COALESCE((v_autopilot->>'autopilot_claimed_missions')::int, 0) > 0 THEN
    PERFORM public.recalculate_player_power_score(v_user_id);
  END IF;

  RETURN public._space_build_sync_payload(v_user_id, v_now, v_autopilot);
END;
$$;

-- 8. RPC 3: Upgrade Facility (launch_pads max 3, mission_control/warehouse/refinery max 4)
CREATE OR REPLACE FUNCTION public.upgrade_space_facility(
  p_facility_key text,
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
  v_clean text := lower(trim(COALESCE(p_facility_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_station public.player_space_stations%ROWTYPE;
  v_current_lvl int := 0;
  v_max_lvl int := 4;
  v_cost_cash bigint := 0;
  v_cash bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_station FROM public.player_space_stations WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_station.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the space hub license first';
  END IF;

  IF v_clean = 'launch_pads' THEN
    v_current_lvl := v_station.launch_pads_level;
    v_max_lvl := 3;
    v_cost_cash := CASE v_current_lvl
      WHEN 1 THEN 150000
      WHEN 2 THEN 450000
      ELSE 0
    END;
  ELSIF v_clean = 'mission_control' THEN
    v_current_lvl := v_station.mission_control_level;
    v_max_lvl := 4;
    v_cost_cash := CASE v_current_lvl
      WHEN 1 THEN 75000
      WHEN 2 THEN 180000
      WHEN 3 THEN 420000
      ELSE 0
    END;
  ELSIF v_clean = 'warehouse' THEN
    v_current_lvl := v_station.warehouse_level;
    v_max_lvl := 4;
    v_cost_cash := CASE v_current_lvl
      WHEN 1 THEN 60000
      WHEN 2 THEN 160000
      WHEN 3 THEN 380000
      ELSE 0
    END;
  ELSIF v_clean = 'refinery' THEN
    v_current_lvl := v_station.refinery_level;
    v_max_lvl := 4;
    v_cost_cash := CASE v_current_lvl
      WHEN 1 THEN 90000
      WHEN 2 THEN 220000
      WHEN 3 THEN 520000
      ELSE 0
    END;
  ELSE
    RAISE EXCEPTION 'INVALID_FACILITY_KEY:Unknown space facility %', v_clean;
  END IF;

  IF v_current_lvl >= v_max_lvl THEN
    RAISE EXCEPTION 'FACILITY_MAX_LEVEL:Facility is already at max level';
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to upgrade facility';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  IF v_clean = 'launch_pads' THEN
    UPDATE public.player_space_stations SET launch_pads_level = launch_pads_level + 1, updated_at = v_now WHERE user_id = v_user_id;
  ELSIF v_clean = 'mission_control' THEN
    UPDATE public.player_space_stations SET mission_control_level = mission_control_level + 1, updated_at = v_now WHERE user_id = v_user_id;
  ELSIF v_clean = 'warehouse' THEN
    UPDATE public.player_space_stations SET warehouse_level = warehouse_level + 1, updated_at = v_now WHERE user_id = v_user_id;
  ELSE
    UPDATE public.player_space_stations SET refinery_level = refinery_level + 1, updated_at = v_now WHERE user_id = v_user_id;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object('facility_key', v_clean, 'new_level', v_current_lvl + 1, 'cash_spent', v_cost_cash);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'upgrade_space_facility', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 9. RPC 4: Buy Spacecraft (hangar cap = launch_pads_level + 2)
CREATE OR REPLACE FUNCTION public.buy_spacecraft(
  p_craft_key text,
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
  v_clean text := lower(trim(COALESCE(p_craft_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_station public.player_space_stations%ROWTYPE;
  v_cfg public.space_craft_configs%ROWTYPE;
  v_fleet_count int;
  v_hangar_cap int;
  v_cash bigint;
  v_new_id uuid;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_station FROM public.player_space_stations WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_station.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the space hub license first';
  END IF;

  SELECT * INTO v_cfg FROM public.space_craft_configs WHERE craft_key = v_clean AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_CRAFT_KEY:Unknown spacecraft %', v_clean;
  END IF;

  SELECT COUNT(*)::int INTO v_fleet_count FROM public.player_spacecraft WHERE user_id = v_user_id;
  v_hangar_cap := v_station.launch_pads_level + 2;
  IF v_fleet_count >= v_hangar_cap THEN
    RAISE EXCEPTION 'SPACE_HANGAR_FULL:Upgrade launch pads to expand hangar capacity';
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cfg.purchase_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to buy spacecraft';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cfg.purchase_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_spacecraft (
    user_id, craft_key, is_free_gift, purchase_price_cash, status
  )
  VALUES (v_user_id, v_clean, false, v_cfg.purchase_cash, 'idle')
  RETURNING id INTO v_new_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object('new_craft_id', v_new_id, 'cash_spent', v_cfg.purchase_cash);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'buy_spacecraft', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 10. RPC 5, 6, 7: Launch Mission (75% Reduction Cap), Bullion Speedup, Claim Cargo & Dark Matter
CREATE OR REPLACE FUNCTION public.launch_space_mission(
  p_craft_id uuid,
  p_planet_key text,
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
  v_clean_planet text := lower(trim(COALESCE(p_planet_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.space_global_config%ROWTYPE;
  v_station public.player_space_stations%ROWTYPE;
  v_craft public.player_spacecraft%ROWTYPE;
  v_cfg public.space_craft_configs%ROWTYPE;
  v_planet public.space_planet_configs%ROWTYPE;
  v_mgr public.space_manager_configs%ROWTYPE;
  v_active_missions int := 0;
  v_mgr_red int := 0;
  v_mgr_yield int := 0;
  v_red_pct int := 0;
  v_yield_pct int := 0;
  v_dur_secs int := 0;
  v_manifest jsonb;
  v_cash bigint;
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

  SELECT * INTO v_craft FROM public.player_spacecraft WHERE id = p_craft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'SPACECRAFT_NOT_FOUND:Spacecraft not found';
  END IF;
  IF v_craft.status <> 'idle' THEN
    RAISE EXCEPTION 'SPACECRAFT_BUSY:Spacecraft is already on a mission';
  END IF;

  SELECT COUNT(*)::int INTO v_active_missions
  FROM public.player_spacecraft
  WHERE user_id = v_user_id AND status = 'in_mission';
  IF v_active_missions >= v_station.launch_pads_level THEN
    RAISE EXCEPTION 'NO_FREE_LAUNCH_PAD:All launch pads are currently occupied';
  END IF;

  SELECT * INTO v_cfg FROM public.space_craft_configs WHERE craft_key = v_craft.craft_key;
  SELECT * INTO v_planet FROM public.space_planet_configs WHERE planet_key = v_clean_planet AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_PLANET_KEY:Unknown target planet %', v_clean_planet;
  END IF;
  IF v_cfg.tier < v_planet.min_tier THEN
    RAISE EXCEPTION 'CRAFT_TIER_TOO_LOW:Target requires higher tier spacecraft';
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_planet.launch_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for mission launch fuel';
  END IF;

  IF v_station.active_manager_key IS NOT NULL THEN
    SELECT * INTO v_mgr FROM public.space_manager_configs WHERE manager_key = v_station.active_manager_key;
    IF FOUND THEN
      v_mgr_red := COALESCE(v_mgr.duration_reduction_pct, 0);
      v_mgr_yield := COALESCE(v_mgr.yield_bonus_pct, 0);
    END IF;
  END IF;

  -- Enforce 75% total time-reduction cap
  v_red_pct := LEAST(
    v_glob.max_duration_reduction_pct,
    public._space_control_reduction_pct(v_station.mission_control_level) + v_mgr_red
  );
  v_yield_pct := public._space_refinery_bonus_pct(v_station.refinery_level) + v_mgr_yield;
  v_dur_secs := GREATEST(
    60,
    ROUND(v_planet.base_duration_secs::numeric * (100 - v_red_pct)::numeric / 100.0)::int
  );
  v_manifest := public._space_generate_cargo_manifest(
    v_planet.planet_key,
    v_cfg.payload_kg,
    v_yield_pct,
    v_planet.has_dark_matter
  );

  IF v_planet.launch_cost_cash > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash - v_planet.launch_cost_cash
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_spacecraft
  SET status = 'in_mission',
      planet_key = v_planet.planet_key,
      mission_started_at = v_now,
      mission_arrives_at = v_now + make_interval(secs => v_dur_secs),
      pending_cargo = v_manifest->'cargo',
      pending_dark_matter = COALESCE((v_manifest->>'dark_matter')::int, 0),
      pending_xp = v_planet.base_xp,
      updated_at = v_now
  WHERE id = p_craft_id;

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object(
      'craft_id', p_craft_id,
      'planet_key', v_planet.planet_key,
      'duration_secs', v_dur_secs,
      'reduction_pct_applied', v_red_pct
    );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'launch_space_mission', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_space_mission(
  p_craft_id uuid,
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
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for space speedup';
  END IF;

  UPDATE public.player_profiles
  SET bullion = bullion - v_cost_bullion
  WHERE id = v_user_id OR user_id = v_user_id;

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

CREATE OR REPLACE FUNCTION public.claim_space_mission(
  p_craft_id uuid,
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
  v_station public.player_space_stations%ROWTYPE;
  v_craft public.player_spacecraft%ROWTYPE;
  v_cap_kg bigint;
  v_used_kg bigint;
  v_cargo_kg bigint := 0;
  v_kv record;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_station FROM public.player_space_stations WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_station.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the space hub license first';
  END IF;

  SELECT * INTO v_craft FROM public.player_spacecraft WHERE id = p_craft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR v_craft.status <> 'in_mission' THEN
    RAISE EXCEPTION 'NO_MISSION_TO_CLAIM:No completed mission to unload';
  END IF;
  IF v_craft.mission_arrives_at IS NULL OR v_craft.mission_arrives_at > v_now THEN
    RAISE EXCEPTION 'MISSION_NOT_ARRIVED:Spacecraft has not returned yet';
  END IF;

  v_cap_kg := public._space_warehouse_capacity_kg(v_station.warehouse_level);
  v_used_kg := public._space_current_warehouse_used_kg(v_user_id);
  SELECT COALESCE(SUM((v_craft.pending_cargo->>k)::bigint), 0)::bigint
  INTO v_cargo_kg
  FROM jsonb_object_keys(v_craft.pending_cargo) AS k;

  IF v_used_kg + v_cargo_kg > v_cap_kg THEN
    RAISE EXCEPTION 'ORE_WAREHOUSE_FULL:Space ore warehouse is full (%/% kg). Sell ore or upgrade warehouse.', v_used_kg + v_cargo_kg, v_cap_kg;
  END IF;

  FOR v_kv IN
    SELECT key, value::bigint AS qty
    FROM jsonb_each_text(v_craft.pending_cargo)
  LOOP
    IF v_kv.qty > 0 THEN
      INSERT INTO public.player_space_ore_inventory (user_id, resource_key, quantity, updated_at)
      VALUES (v_user_id, v_kv.key, v_kv.qty, v_now)
      ON CONFLICT (user_id, resource_key) DO UPDATE SET
        quantity = public.player_space_ore_inventory.quantity + EXCLUDED.quantity,
        updated_at = v_now;
    END IF;
  END LOOP;

  IF v_craft.pending_dark_matter > 0 THEN
    UPDATE public.player_profiles
    SET dark_matter = COALESCE(dark_matter, 0) + v_craft.pending_dark_matter
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_space_stations
  SET space_xp = space_xp + v_craft.pending_xp,
      missions_completed = missions_completed + 1,
      updated_at = v_now
  WHERE user_id = v_user_id;

  UPDATE public.player_spacecraft
  SET status = 'idle',
      last_planet_key = planet_key,
      planet_key = NULL,
      mission_started_at = NULL,
      mission_arrives_at = NULL,
      pending_cargo = '{}'::jsonb,
      pending_dark_matter = 0,
      pending_xp = 0,
      updated_at = v_now
  WHERE id = p_craft_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object(
      'unloaded_kg', v_cargo_kg,
      'dark_matter_added', v_craft.pending_dark_matter,
      'xp_added', v_craft.pending_xp
    );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_space_mission', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 11. RPC 8 & 9: Sell Ore at 24h Cairo Exchange & Hire Space Manager
CREATE OR REPLACE FUNCTION public.sell_space_resource(
  p_resource_key text,
  p_quantity bigint,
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
  v_cairo_date date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
  v_clean text := lower(trim(COALESCE(p_resource_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_station public.player_space_stations%ROWTYPE;
  v_res public.space_resource_configs%ROWTYPE;
  v_inv public.player_space_ore_inventory%ROWTYPE;
  v_mgr public.space_manager_configs%ROWTYPE;
  v_swing_pct int := 0;
  v_sell_bonus_pct int := 0;
  v_unit_price bigint := 0;
  v_total_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF COALESCE(p_quantity, 0) <= 0 THEN RAISE EXCEPTION 'INVALID_QUANTITY:Sell quantity must be positive'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_station FROM public.player_space_stations WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_station.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the space hub license first';
  END IF;

  SELECT * INTO v_res FROM public.space_resource_configs
  WHERE resource_key = v_clean AND enabled = true AND stored_in_warehouse = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_RESOURCE_KEY:Resource % cannot be sold on ore exchange', v_clean;
  END IF;

  SELECT * INTO v_inv FROM public.player_space_ore_inventory
  WHERE user_id = v_user_id AND resource_key = v_clean FOR UPDATE;
  IF NOT FOUND OR v_inv.quantity < p_quantity THEN
    RAISE EXCEPTION 'INSUFFICIENT_ORE:Insufficient ore stock to sell';
  END IF;

  IF v_station.active_manager_key IS NOT NULL THEN
    SELECT * INTO v_mgr FROM public.space_manager_configs WHERE manager_key = v_station.active_manager_key;
    IF FOUND THEN
      v_sell_bonus_pct := COALESCE(v_mgr.sell_bonus_pct, 0);
    END IF;
  END IF;

  v_swing_pct := public._space_exchange_swing_pct(v_cairo_date, v_res.sort_order);
  v_unit_price := GREATEST(1, ROUND(
    v_res.base_price_cash::numeric
    * (100 + v_swing_pct)::numeric / 100.0
    * (100 + v_sell_bonus_pct)::numeric / 100.0
  )::bigint);
  v_total_cash := v_unit_price * p_quantity;

  UPDATE public.player_space_ore_inventory
  SET quantity = quantity - p_quantity,
      updated_at = v_now
  WHERE user_id = v_user_id AND resource_key = v_clean;

  UPDATE public.player_profiles
  SET cash = cash + v_total_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_space_stations
  SET total_ore_sold_cash = total_ore_sold_cash + v_total_cash,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object(
      'resource_key', v_clean,
      'quantity_sold', p_quantity,
      'unit_price_cash', v_unit_price,
      'collected_cash', v_total_cash,
      'swing_pct', v_swing_pct
    );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'sell_space_resource', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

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

GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.activate_space_hub(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_space_hub() TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_space_facility(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.buy_spacecraft(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.launch_space_mission(uuid, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_space_mission(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_space_mission(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sell_space_resource(text, bigint, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.hire_space_manager(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ----------------------------------------------------------------------------
-- SECTION: supabase\migrations\20261124_step5_10_building_specialties.sql
-- ----------------------------------------------------------------------------
-- ============================================================================
-- Kings of Money (KOM) - Step 5.10
-- Building Specialties & Custom Interiors for All 17 Remaining Buildings:
-- - parent_hq: Imperial Decrees (6h buffs) + Daily Cairo Tax Claim
-- - research_center: 4 Research Tracks (Lv 0..10) with Timers & Bullion Speedup
-- - storage: Vault Safe Deposit/Withdraw (cap = storage_level * 50,000)
-- - corporate_bank: Fixed-Term Treasury Deposits (6h +8%, 12h +14%, 24h +22%)
-- - hr_office / kiosk / coffee_cart / supermarket / solar_power / hospital:
--   4h Themed Operational Surges
-- - software_company / production_studio / shipping_company /
--   rocket_factory / satellites: Timed Specialty Contracts
-- ============================================================================

-- 1. Player Research & Building Specialties Tables
CREATE TABLE IF NOT EXISTS public.player_research_progress (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  track_key text NOT NULL CHECK (
    track_key IN (
      'construction_speed',
      'operating_efficiency',
      'global_logistics',
      'corporate_security'
    )
  ),
  level int NOT NULL DEFAULT 0 CHECK (level BETWEEN 0 AND 10),
  upgrading_ends_at timestamptz NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, track_key)
);

CREATE TABLE IF NOT EXISTS public.player_building_specialties (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  active_decree_key text NULL CHECK (
    active_decree_key IS NULL OR active_decree_key IN ('build_surge', 'profit_boom', 'cost_shield')
  ),
  decree_ends_at timestamptz NULL,
  last_daily_tax_date date NULL,
  vault_cash bigint NOT NULL DEFAULT 0 CHECK (vault_cash >= 0),
  bank_deposit_cash bigint NOT NULL DEFAULT 0 CHECK (bank_deposit_cash >= 0),
  bank_deposit_rate_pct int NOT NULL DEFAULT 0,
  bank_deposit_matures_at timestamptz NULL,
  hr_boost_ends_at timestamptz NULL,
  active_surges jsonb NOT NULL DEFAULT '{}'::jsonb,
  active_contracts jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.player_research_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_building_specialties ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_research_progress' AND policyname = 'player_research_progress_select_own') THEN
    CREATE POLICY player_research_progress_select_own ON public.player_research_progress FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_building_specialties' AND policyname = 'player_building_specialties_select_own') THEN
    CREATE POLICY player_building_specialties_select_own ON public.player_building_specialties FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_research_progress TO authenticated;
GRANT SELECT ON TABLE public.player_building_specialties TO authenticated;

-- 2. Update recalculate_player_power_score safely with v_research_power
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

-- 3. Internal Helpers
CREATE OR REPLACE FUNCTION public._specialties_ensure_rows_locked(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_track text;
  v_completed int := 0;
BEGIN
  INSERT INTO public.player_building_specialties (user_id, updated_at)
  VALUES (p_user_id, p_now)
  ON CONFLICT (user_id) DO NOTHING;

  FOREACH v_track IN ARRAY ARRAY['construction_speed', 'operating_efficiency', 'global_logistics', 'corporate_security']
  LOOP
    INSERT INTO public.player_research_progress (user_id, track_key, level, updated_at)
    VALUES (p_user_id, v_track, 0, p_now)
    ON CONFLICT (user_id, track_key) DO NOTHING;
  END LOOP;

  -- Finalize any completed research timers
  UPDATE public.player_research_progress
  SET level = LEAST(10, level + 1),
      upgrading_ends_at = NULL,
      updated_at = p_now
  WHERE user_id = p_user_id
    AND upgrading_ends_at IS NOT NULL
    AND upgrading_ends_at <= p_now;
  GET DIAGNOSTICS v_completed = ROW_COUNT;

  IF v_completed > 0 THEN
    PERFORM public.recalculate_player_power_score(p_user_id);
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public._specialties_build_payload(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cairo_date date := (p_now AT TIME ZONE 'Africa/Cairo')::date;
  v_spec jsonb;
  v_research jsonb;
  v_profile jsonb;
BEGIN
  SELECT to_jsonb(s) INTO v_spec
  FROM public.player_building_specialties s
  WHERE s.user_id = p_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.track_key), '[]'::jsonb)
  INTO v_research
  FROM public.player_research_progress r
  WHERE r.user_id = p_user_id;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  RETURN jsonb_build_object(
    'success', true,
    'server_now_utc', p_now,
    'cairo_date', to_char(v_cairo_date, 'YYYY-MM-DD'),
    'specialty', v_spec,
    'research', v_research,
    'profile', v_profile
  );
END;
$$;

-- 4. Public RPCs
CREATE OR REPLACE FUNCTION public.sync_building_specialties()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  RETURN public._specialties_build_payload(v_user_id, v_now);
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_hq_daily_tax(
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
  v_cairo_date date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_spec public.player_building_specialties%ROWTYPE;
  v_hq_level int := 1;
  v_reward bigint := 4000;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT * INTO v_spec FROM public.player_building_specialties WHERE user_id = v_user_id FOR UPDATE;
  IF v_spec.last_daily_tax_date = v_cairo_date THEN
    RAISE EXCEPTION 'DAILY_TAX_ALREADY_CLAIMED:Already claimed daily tax today';
  END IF;

  SELECT COALESCE(MAX(b.level), 1)::int INTO v_hq_level
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';

  v_reward := GREATEST(4000, v_hq_level * 4000);

  UPDATE public.player_profiles SET cash = cash + v_reward WHERE id = v_user_id OR user_id = v_user_id;
  UPDATE public.player_building_specialties SET last_daily_tax_date = v_cairo_date, updated_at = v_now WHERE user_id = v_user_id;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('collected_cash', v_reward);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_hq_daily_tax', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.activate_hq_decree(
  p_decree_key text,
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
  v_clean text := lower(trim(COALESCE(p_decree_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_cash bigint;
  v_cost bigint := 15000;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_clean NOT IN ('build_surge', 'profit_boom', 'cost_shield') THEN
    RAISE EXCEPTION 'INVALID_DECREE_KEY:Unknown decree %', v_clean;
  END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for decree'; END IF;

  UPDATE public.player_profiles SET cash = cash - v_cost WHERE id = v_user_id OR user_id = v_user_id;
  UPDATE public.player_building_specialties
  SET active_decree_key = v_clean,
      decree_ends_at = v_now + interval '6 hours',
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('cash_spent', v_cost, 'decree_key', v_clean);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'activate_hq_decree', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.start_building_research(
  p_track_key text,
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
  v_clean text := lower(trim(COALESCE(p_track_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_track public.player_research_progress%ROWTYPE;
  v_busy_count int := 0;
  v_cost bigint := 0;
  v_dur_secs int := 300;
  v_cash bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_clean NOT IN ('construction_speed', 'operating_efficiency', 'global_logistics', 'corporate_security') THEN
    RAISE EXCEPTION 'INVALID_TRACK_KEY:Unknown research track %', v_clean;
  END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT COUNT(*)::int INTO v_busy_count FROM public.player_research_progress WHERE user_id = v_user_id AND upgrading_ends_at IS NOT NULL;
  IF v_busy_count > 0 THEN RAISE EXCEPTION 'RESEARCH_QUEUE_BUSY:Another research project is already active'; END IF;

  SELECT * INTO v_track FROM public.player_research_progress WHERE user_id = v_user_id AND track_key = v_clean FOR UPDATE;
  IF v_track.level >= 10 THEN RAISE EXCEPTION 'RESEARCH_MAX_LEVEL:Research track is already at max level'; END IF;

  v_cost := 12000 * (v_track.level + 1);
  v_dur_secs := 300 * (v_track.level + 1);

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for research'; END IF;

  UPDATE public.player_profiles SET cash = cash - v_cost WHERE id = v_user_id OR user_id = v_user_id;
  UPDATE public.player_research_progress
  SET upgrading_ends_at = v_now + make_interval(secs => v_dur_secs),
      updated_at = v_now
  WHERE user_id = v_user_id AND track_key = v_clean;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('cash_spent', v_cost, 'track_key', v_clean);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_building_research', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_building_research(
  p_track_key text,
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

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for research speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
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

CREATE OR REPLACE FUNCTION public.manage_storage_vault(
  p_action text,
  p_amount bigint,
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
  v_clean text := lower(trim(COALESCE(p_action, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_spec public.player_building_specialties%ROWTYPE;
  v_storage_lvl int := 1;
  v_cap bigint := 50000;
  v_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF COALESCE(p_amount, 0) <= 0 THEN RAISE EXCEPTION 'INVALID_AMOUNT:Amount must be positive'; END IF;
  IF v_clean NOT IN ('deposit', 'withdraw') THEN RAISE EXCEPTION 'INVALID_ACTION:Action must be deposit or withdraw'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT * INTO v_spec FROM public.player_building_specialties WHERE user_id = v_user_id FOR UPDATE;
  SELECT COALESCE(MAX(b.level), 1)::int INTO v_storage_lvl FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'storage';
  v_cap := GREATEST(1, v_storage_lvl) * 50000;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);

  IF v_clean = 'deposit' THEN
    IF v_cash < p_amount THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for vault deposit'; END IF;
    IF v_spec.vault_cash + p_amount > v_cap THEN RAISE EXCEPTION 'VAULT_FULL:Storage vault capacity exceeded'; END IF;
    UPDATE public.player_profiles SET cash = cash - p_amount WHERE id = v_user_id OR user_id = v_user_id;
    UPDATE public.player_building_specialties SET vault_cash = vault_cash + p_amount, updated_at = v_now WHERE user_id = v_user_id;
  ELSE
    IF v_spec.vault_cash < p_amount THEN RAISE EXCEPTION 'INSUFFICIENT_VAULT_CASH:Insufficient cash in storage vault'; END IF;
    UPDATE public.player_building_specialties SET vault_cash = vault_cash - p_amount, updated_at = v_now WHERE user_id = v_user_id;
    UPDATE public.player_profiles SET cash = cash + p_amount WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('action', v_clean, 'amount', p_amount);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'manage_storage_vault', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.start_bank_deposit(
  p_term_hours int,
  p_amount bigint,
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
  v_profile_json jsonb;
  v_spec public.player_building_specialties%ROWTYPE;
  v_rate int := 8;
  v_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF COALESCE(p_amount, 0) < 1000 THEN RAISE EXCEPTION 'INVALID_AMOUNT:Minimum deposit is 1000'; END IF;
  IF p_term_hours NOT IN (6, 12, 24) THEN RAISE EXCEPTION 'INVALID_TERM:Term must be 6, 12, or 24 hours'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT * INTO v_spec FROM public.player_building_specialties WHERE user_id = v_user_id FOR UPDATE;
  IF v_spec.bank_deposit_cash > 0 THEN RAISE EXCEPTION 'DEPOSIT_ALREADY_ACTIVE:Claim existing bank deposit first'; END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < p_amount THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for bank deposit'; END IF;

  v_rate := CASE p_term_hours WHEN 6 THEN 8 WHEN 12 THEN 14 ELSE 22 END;
  UPDATE public.player_profiles SET cash = cash - p_amount WHERE id = v_user_id OR user_id = v_user_id;
  UPDATE public.player_building_specialties
  SET bank_deposit_cash = p_amount,
      bank_deposit_rate_pct = v_rate,
      bank_deposit_matures_at = v_now + make_interval(hours => p_term_hours),
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('deposit_cash', p_amount, 'rate_pct', v_rate);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_bank_deposit', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_bank_deposit(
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
  v_spec public.player_building_specialties%ROWTYPE;
  v_payout bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT * INTO v_spec FROM public.player_building_specialties WHERE user_id = v_user_id FOR UPDATE;
  IF v_spec.bank_deposit_cash <= 0 THEN RAISE EXCEPTION 'NO_BANK_DEPOSIT:No active bank deposit'; END IF;
  IF v_spec.bank_deposit_matures_at IS NULL OR v_spec.bank_deposit_matures_at > v_now THEN
    RAISE EXCEPTION 'DEPOSIT_NOT_MATURED:Bank deposit has not matured yet';
  END IF;

  v_payout := ROUND(v_spec.bank_deposit_cash::numeric * (100 + v_spec.bank_deposit_rate_pct)::numeric / 100.0)::bigint;
  UPDATE public.player_profiles SET cash = cash + v_payout WHERE id = v_user_id OR user_id = v_user_id;
  UPDATE public.player_building_specialties
  SET bank_deposit_cash = 0,
      bank_deposit_rate_pct = 0,
      bank_deposit_matures_at = NULL,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('collected_cash', v_payout);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_bank_deposit', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.trigger_building_surge(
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
  v_clean text := lower(trim(COALESCE(p_building_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_spec public.player_building_specialties%ROWTYPE;
  v_cost bigint := 2500;
  v_cash bigint := 0;
  v_ends timestamptz := v_now + interval '4 hours';
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_clean NOT IN ('hr_office', 'kiosk', 'coffee_cart', 'supermarket', 'solar_power', 'hospital') THEN
    RAISE EXCEPTION 'INVALID_SURGE_BUILDING:Building % does not support surge', v_clean;
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  v_cost := CASE v_clean
    WHEN 'kiosk' THEN 2000
    WHEN 'coffee_cart' THEN 2500
    WHEN 'supermarket' THEN 4500
    WHEN 'hr_office' THEN 5000
    WHEN 'solar_power' THEN 12000
    ELSE 15000
  END;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT * INTO v_spec FROM public.player_building_specialties WHERE user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for surge activation'; END IF;

  UPDATE public.player_profiles SET cash = cash - v_cost WHERE id = v_user_id OR user_id = v_user_id;
  UPDATE public.player_building_specialties
  SET hr_boost_ends_at = CASE WHEN v_clean = 'hr_office' THEN v_ends ELSE hr_boost_ends_at END,
      active_surges = jsonb_set(COALESCE(active_surges, '{}'::jsonb), ARRAY[v_clean], to_jsonb(v_ends::text), true),
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('cash_spent', v_cost, 'building_key', v_clean);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'trigger_building_surge', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.start_specialty_contract(
  p_building_key text,
  p_contract_key text,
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
  v_bkey text := lower(trim(COALESCE(p_building_key, '')));
  v_ckey text := lower(trim(COALESCE(p_contract_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_spec public.player_building_specialties%ROWTYPE;
  v_cost bigint := 5000;
  v_reward bigint := 14000;
  v_secs int := 1800;
  v_cash bigint := 0;
  v_entry jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_bkey NOT IN ('software_company', 'production_studio', 'shipping_company', 'rocket_factory', 'satellites') THEN
    RAISE EXCEPTION 'INVALID_CONTRACT_BUILDING:Building % does not support contracts', v_bkey;
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT * INTO v_spec FROM public.player_building_specialties WHERE user_id = v_user_id FOR UPDATE;
  IF v_spec.active_contracts ? v_bkey THEN
    RAISE EXCEPTION 'CONTRACT_ALREADY_ACTIVE:Finish active contract first';
  END IF;

  v_cost := CASE v_bkey
    WHEN 'software_company' THEN 8000
    WHEN 'shipping_company' THEN 12000
    WHEN 'production_studio' THEN 18000
    WHEN 'rocket_factory' THEN 45000
    ELSE 60000
  END;
  v_reward := ROUND(v_cost * 2.25)::bigint;
  v_secs := CASE v_ckey
    WHEN 'express' THEN 1800
    WHEN 'standard' THEN 3600
    ELSE 7200
  END;
  IF v_ckey = 'enterprise' THEN
    v_cost := v_cost * 2;
    v_reward := ROUND(v_cost * 2.5)::bigint;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for contract startup'; END IF;

  v_entry := jsonb_build_object(
    'contract_key', v_ckey,
    'cost_cash', v_cost,
    'reward_cash', v_reward,
    'ends_at', (v_now + make_interval(secs => v_secs))::text
  );

  UPDATE public.player_profiles SET cash = cash - v_cost WHERE id = v_user_id OR user_id = v_user_id;
  UPDATE public.player_building_specialties
  SET active_contracts = jsonb_set(COALESCE(active_contracts, '{}'::jsonb), ARRAY[v_bkey], v_entry, true),
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('cash_spent', v_cost, 'building_key', v_bkey);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_specialty_contract', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_specialty_contract(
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
  v_bkey text := lower(trim(COALESCE(p_building_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_spec public.player_building_specialties%ROWTYPE;
  v_entry jsonb;
  v_ends timestamptz;
  v_reward bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  PERFORM public._specialties_ensure_rows_locked(v_user_id, v_now);
  SELECT * INTO v_spec FROM public.player_building_specialties WHERE user_id = v_user_id FOR UPDATE;
  IF NOT (v_spec.active_contracts ? v_bkey) THEN
    RAISE EXCEPTION 'NO_ACTIVE_CONTRACT:No contract found for %', v_bkey;
  END IF;

  v_entry := v_spec.active_contracts->v_bkey;
  v_ends := (v_entry->>'ends_at')::timestamptz;
  IF v_ends > v_now THEN
    RAISE EXCEPTION 'CONTRACT_IN_PROGRESS:Contract has not finished yet';
  END IF;

  v_reward := COALESCE((v_entry->>'reward_cash')::bigint, 0);
  UPDATE public.player_profiles SET cash = cash + v_reward WHERE id = v_user_id OR user_id = v_user_id;
  UPDATE public.player_building_specialties
  SET active_contracts = COALESCE(active_contracts, '{}'::jsonb) - v_bkey,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('collected_cash', v_reward);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_specialty_contract', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_building_specialties() TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_hq_daily_tax(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.activate_hq_decree(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_building_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_building_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.manage_storage_vault(text, bigint, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_bank_deposit(int, bigint, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_bank_deposit(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.trigger_building_surge(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_specialty_contract(text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_specialty_contract(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ----------------------------------------------------------------------------
-- SECTION: supabase\migrations\20261124_step5_11_science_research_tree.sql
-- ----------------------------------------------------------------------------
-- ============================================================================
-- Kings of Money (KOM) - Step 5.11
-- SLG Science & Research Center (4 Main Branches x 42 Technologies x Lv 0..10)
-- - Branches: military (18), economy (8), support (8), development (8)
-- - Single Active Research Queue + Prerequisites + Research Center Level Gate
-- - Instant Finish with Bullion + Cancel with 50% Cash Refund
-- - Real Server-Authoritative Hooks: get_player_research_bonuses(uuid) wired
--   into train_units, start_heal_wounded_units, dispatch_world_march,
--   resolve_due_marches, compute_building_upgrade_quote, collect_building_income,
--   collect_all_buildings_income, and recalculate_player_power_score
-- ============================================================================

-- 1. Live-Tunable Technology Catalog Table
CREATE TABLE IF NOT EXISTS public.science_tech_configs (
  tech_key text PRIMARY KEY,
  branch_key text NOT NULL CHECK (branch_key IN ('military', 'economy', 'support', 'development')),
  tier_row int NOT NULL CHECK (tier_row BETWEEN 1 AND 8),
  col_slot int NOT NULL CHECK (col_slot BETWEEN 0 AND 3),
  name_ar text NOT NULL,
  name_en text NOT NULL,
  desc_ar text NOT NULL,
  desc_en text NOT NULL,
  max_level int NOT NULL DEFAULT 10 CHECK (max_level BETWEEN 1 AND 10),
  required_center_level int NOT NULL DEFAULT 1 CHECK (required_center_level BETWEEN 1 AND 30),
  prereq_tech_key text NULL REFERENCES public.science_tech_configs(tech_key),
  prereq_min_level int NOT NULL DEFAULT 0 CHECK (prereq_min_level BETWEEN 0 AND 10),
  base_cost_cash bigint NOT NULL CHECK (base_cost_cash > 0),
  base_duration_secs int NOT NULL CHECK (base_duration_secs >= 30),
  bonus_bps_per_level int NOT NULL DEFAULT 0,
  power_per_level int NOT NULL DEFAULT 250,
  unit_scope text NULL CHECK (unit_scope IS NULL OR unit_scope IN ('guards', 'hackers', 'media', 'cargo')),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.science_tech_configs (
  tech_key, branch_key, tier_row, col_slot, name_ar, name_en, desc_ar, desc_en,
  max_level, required_center_level, prereq_tech_key, prereq_min_level,
  base_cost_cash, base_duration_secs, bonus_bps_per_level, power_per_level, unit_scope, sort_order
)
VALUES
  -- MILITARY BRANCH (18 Nodes)
  ('mil_combat_doctrine', 'military', 1, 1, 'العقيدة القتالية', 'Combat Doctrine', 'يرفع الهجوم والدفاع العام لجميع القوات +1% لكل مستوى', 'Boosts all troops attack & defense +1% per level', 10, 1, NULL, 0, 8000, 180, 100, 220, NULL, 1),

  ('mil_guards_attack', 'military', 2, 0, 'تسليح الحراس', 'Guards Firepower', 'يزيد قوة هجوم الحراس +3% لكل مستوى', 'Increases Guards attack +3% per level', 10, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'guards', 2),
  ('mil_guards_defense', 'military', 2, 1, 'تدريع الحراس', 'Guards Armor', 'يزيد دفاع الحراس +3% لكل مستوى', 'Increases Guards defense +3% per level', 10, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'guards', 3),
  ('mil_guards_hp', 'military', 2, 2, 'حيوية الحراس', 'Guards Vitality', 'يزيد حيوية الحراس ويقلل خسائرهم +3% لكل مستوى', 'Increases Guards vitality & lowers losses +3% per level', 10, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'guards', 4),
  ('mil_guards_train_speed', 'military', 2, 3, 'تدريب الحراس السريع', 'Rapid Guards Training', 'يسرّع تدريب الحراس +3% لكل مستوى', 'Accelerates Guards training speed +3% per level', 10, 1, 'mil_combat_doctrine', 1, 9500, 220, 300, 220, 'guards', 5),

  ('mil_hackers_attack', 'military', 3, 0, 'اختراق هجومي', 'Cyber Offense', 'يزيد قوة هجوم المخترقين +3% لكل مستوى', 'Increases Hackers attack +3% per level', 10, 3, 'mil_guards_attack', 2, 16000, 360, 300, 280, 'hackers', 6),
  ('mil_hackers_defense', 'military', 3, 1, 'جدران الحماية', 'Firewall Defense', 'يزيد دفاع المخترقين +3% لكل مستوى', 'Increases Hackers defense +3% per level', 10, 3, 'mil_guards_defense', 2, 16000, 360, 300, 280, 'hackers', 7),
  ('mil_hackers_hp', 'military', 3, 2, 'مرونة المخترقين', 'Hackers Resilience', 'يزيد حيوية المخترقين +3% لكل مستوى', 'Increases Hackers vitality +3% per level', 10, 3, 'mil_guards_hp', 2, 16000, 360, 300, 280, 'hackers', 8),
  ('mil_hackers_train_speed', 'military', 3, 3, 'تجنيد المخترقين', 'Cyber Recruitment', 'يسرّع تدريب المخترقين +3% لكل مستوى', 'Accelerates Hackers training speed +3% per level', 10, 3, 'mil_guards_train_speed', 2, 15000, 320, 300, 240, 'hackers', 9),

  ('mil_media_attack', 'military', 4, 0, 'حرب الإعلام', 'Media Blitz', 'يزيد قوة هجوم فريق الإعلام +3% لكل مستوى', 'Increases Media attack +3% per level', 10, 5, 'mil_hackers_attack', 2, 24000, 540, 300, 310, 'media', 10),
  ('mil_media_defense', 'military', 4, 1, 'دروع السمعة', 'PR Shielding', 'يزيد دفاع فريق الإعلام +3% لكل مستوى', 'Increases Media defense +3% per level', 10, 5, 'mil_hackers_defense', 2, 24000, 540, 300, 310, 'media', 11),
  ('mil_media_hp', 'military', 4, 2, 'حيوية الإعلام', 'Media Endurance', 'يزيد حيوية فريق الإعلام +3% لكل مستوى', 'Increases Media vitality +3% per level', 10, 5, 'mil_hackers_hp', 2, 24000, 540, 300, 310, 'media', 12),
  ('mil_media_train_speed', 'military', 4, 3, 'تعبئة الإعلام', 'Media Mobilization', 'يسرّع تدريب فريق الإعلام +3% لكل مستوى', 'Accelerates Media training speed +3% per level', 10, 5, 'mil_hackers_train_speed', 2, 22000, 480, 300, 260, 'media', 13),

  ('mil_cargo_attack', 'military', 5, 0, 'تسليح القوافل', 'Armed Convoys', 'يزيد قوة هجوم فريق الشحن +3% لكل مستوى', 'Increases Cargo Team attack +3% per level', 10, 7, 'mil_media_attack', 2, 34000, 720, 300, 340, 'cargo', 14),
  ('mil_cargo_defense', 'military', 5, 1, 'تدريع الشاحنات', 'Armored Freight', 'يزيد دفاع فريق الشحن +3% لكل مستوى', 'Increases Cargo Team defense +3% per level', 10, 7, 'mil_media_defense', 2, 34000, 720, 300, 340, 'cargo', 15),
  ('mil_cargo_hp', 'military', 5, 2, 'حيوية فريق الشحن', 'Convoy Durability', 'يزيد حيوية فريق الشحن +3% لكل مستوى', 'Increases Cargo Team vitality +3% per level', 10, 7, 'mil_media_hp', 2, 34000, 720, 300, 340, 'cargo', 16),
  ('mil_cargo_train_speed', 'military', 5, 3, 'حشد اللوجستيين', 'Swift Convoy Drills', 'يسرّع تدريب فريق الشحن +3% لكل مستوى', 'Accelerates Cargo Team training +3% per level', 10, 7, 'mil_media_train_speed', 2, 30000, 660, 300, 290, 'cargo', 17),

  ('mil_march_capacity', 'military', 6, 1, 'قيادة الفيالق', 'Legion Command', 'يزيد سعة المسيرة +5% والهجوم والدفاع الشامل +2% لكل مستوى', 'Expands march capacity +5% and all troop atk/def +2% per level', 10, 10, 'mil_cargo_attack', 2, 65000, 1200, 500, 450, NULL, 18),

  -- ECONOMY BRANCH (8 Nodes)
  ('eco_city_revenue', 'economy', 1, 0, 'إيرادات المشاريع', 'Project Revenues', 'يزيد أرباح مشاريع المدينة عند التحصيل +3% لكل مستوى', 'Boosts city operating revenue on collection +3% per level', 10, 1, NULL, 0, 8500, 200, 300, 240, NULL, 19),
  ('eco_supply_efficiency', 'economy', 1, 2, 'كفاءة سلاسل التوريد', 'Supply Efficiency', 'يخفض استهلاك وتكلفة التوريد التشغيلي +2.5% لكل مستوى', 'Cuts operational supply costs +2.5% per level', 10, 1, NULL, 0, 8500, 200, 250, 240, NULL, 20),
  ('eco_cargo_load', 'economy', 2, 0, 'حمولة القوافل', 'Heavy Cargo Payload', 'يزيد حمولة الغنائم والموارد في المسيرات +5% لكل مستوى', 'Increases march loot & gather load +5% per level', 10, 3, 'eco_city_revenue', 2, 16000, 360, 500, 260, NULL, 21),
  ('eco_agro_yield', 'economy', 2, 2, 'الهندسة الزراعية', 'Agro Engineering', 'يرفع عوائد الزراعة والثروة الحيوانية +3% لكل مستوى', 'Boosts Agro Farm harvests & craft value +3% per level', 10, 3, 'eco_supply_efficiency', 2, 16000, 360, 300, 260, NULL, 22),
  ('eco_industrial_output', 'economy', 3, 2, 'الأتمتة الصناعية', 'Industrial Automation', 'يعزز أرباح المصانع والتصدير الدولي +3% لكل مستوى', 'Enhances factory & global trade payouts +3% per level', 10, 6, 'eco_agro_yield', 2, 28000, 600, 300, 300, NULL, 23),
  ('eco_aviation_profit', 'economy', 3, 0, 'اقتصاديات الطيران', 'Aviation Economics', 'يزيد أرباح رحلات المطار الدولي +3% لكل مستوى', 'Increases International Airport flight revenue +3% per level', 10, 6, 'eco_cargo_load', 2, 28000, 600, 300, 300, NULL, 24),
  ('eco_space_mining', 'economy', 4, 0, 'التعدين الكوني', 'Cosmic Mining', 'يرفع قيمة عوائد المعادن الكونية +3% لكل مستوى', 'Boosts cosmic ore exchange payouts +3% per level', 10, 9, 'eco_aviation_profit', 2, 48000, 900, 300, 360, NULL, 25),
  ('eco_empire_treasury', 'economy', 4, 2, 'الخزينة الملكية', 'Royal Treasury', 'مضاعف شامل إضافي لأرباح المدينة +4% لكل مستوى', 'Extra global city revenue multiplier +4% per level', 10, 9, 'eco_industrial_output', 3, 55000, 1080, 400, 400, NULL, 26),

  -- SUPPORT & LOGISTICS BRANCH (8 Nodes)
  ('sup_heal_speed', 'support', 1, 0, 'الاستشفاء السريع', 'Rapid Triage', 'يسرّع علاج الجرحى في المستشفى +4% لكل مستوى', 'Speeds up wounded troop healing +4% per level', 10, 1, NULL, 0, 8000, 180, 400, 240, NULL, 27),
  ('sup_march_speed', 'support', 1, 2, 'مسير القوافل السريع', 'Forced March', 'يزيد سرعة سير الجنود والمسيرات +4% لكل مستوى', 'Boosts world march travel speed +4% per level', 10, 1, NULL, 0, 8000, 180, 400, 240, NULL, 28),
  ('sup_heal_cost', 'support', 2, 0, 'ترشيد الدواء', 'Medical Logistics', 'يخفض تكلفة علاج الجرحى +3% لكل مستوى', 'Reduces hospital healing cash cost +3% per level', 10, 3, 'sup_heal_speed', 2, 15000, 320, 300, 260, NULL, 29),
  ('sup_hospital_capacity', 'support', 2, 1, 'توسعة أجنحة المستشفى', 'Hospital Expansion', 'يزيد سعة المستشفى لاستيعاب الجرحى +8% لكل مستوى', 'Expands hospital wounded capacity +8% per level', 10, 3, 'sup_heal_speed', 2, 18000, 380, 800, 280, NULL, 30),
  ('sup_return_speed', 'support', 3, 2, 'انسحاب تكتيكي', 'Swift Return', 'يزيد سرعة عودة المسيرات +5% لكل مستوى', 'Accelerates march return speed +5% per level', 10, 5, 'sup_march_speed', 2, 24000, 480, 500, 300, NULL, 31),
  ('sup_hideout_capacity', 'support', 3, 1, 'توسعة المخبأ', 'Deep Bunker', 'يرفع سعة المخبأ لإيواء القوات +6% لكل مستوى', 'Expands troop shelter capacity +6% per level', 10, 5, 'sup_hospital_capacity', 2, 24000, 480, 600, 300, NULL, 32),
  ('sup_vault_protection', 'support', 4, 1, 'تشفير الخزينة', 'Vault Encryption', 'يزيد سعة الحماية النقدية بالخزينة +6% لكل مستوى', 'Strengthens protected vault capacity +6% per level', 10, 8, 'sup_hideout_capacity', 2, 42000, 800, 600, 350, NULL, 33),
  ('sup_rally_logistics', 'support', 4, 2, 'لوجستيات الحشود', 'Rally Logistics', 'يعزز تنسيق وسرعة حشود التحالف +5% لكل مستوى', 'Boosts alliance rally coordination & speed +5% per level', 10, 8, 'sup_return_speed', 3, 45000, 900, 500, 380, NULL, 34),

  -- DEVELOPMENT & FORTIFICATIONS BRANCH (8 Nodes)
  ('dev_construction_speed', 'development', 1, 0, 'هندسة التشييد', 'Construction Speed', 'يسرّع تطوير وترقية جميع المباني +3.5% لكل مستوى', 'Accelerates all building upgrades +3.5% per level', 10, 1, NULL, 0, 8500, 200, 350, 250, NULL, 35),
  ('dev_research_speed', 'development', 1, 2, 'منهجية الأبحاث', 'Research Acceleration', 'يسرّع جميع الأبحاث العلمية +4% لكل مستوى', 'Accelerates all science research +4% per level', 10, 1, NULL, 0, 8500, 200, 400, 250, NULL, 36),
  ('dev_construction_cost', 'development', 2, 0, 'اقتصاد المواد', 'Cost Architecture', 'يخفض تكلفة ترقية المباني +2.5% لكل مستوى', 'Reduces building upgrade cash cost +2.5% per level', 10, 3, 'dev_construction_speed', 2, 16000, 360, 250, 270, NULL, 37),
  ('dev_wall_durability', 'development', 2, 2, 'أسوار التيتانيوم', 'Titanium Perimeter', 'يرفع قوة سور الأمن +6% لكل مستوى', 'Boosts security wall defensive strength +6% per level', 10, 3, 'dev_research_speed', 2, 16000, 360, 600, 270, NULL, 38),
  ('dev_legal_traps', 'development', 3, 0, 'حصار قانوني', 'Legal Deterrence', 'يرفع فعالية الفخاخ القانونية +5% لكل مستوى', 'Boosts Legal Traps damage +5% per level', 10, 6, 'dev_wall_durability', 2, 26000, 540, 500, 300, NULL, 39),
  ('dev_media_traps', 'development', 3, 1, 'تشويش إعلامي', 'Media Counter-Ops', 'يرفع فعالية الفخاخ الإعلامية +5% لكل مستوى', 'Boosts Media Traps damage +5% per level', 10, 6, 'dev_wall_durability', 2, 26000, 540, 500, 300, NULL, 40),
  ('dev_financial_traps', 'development', 3, 2, 'مصيدة الإفلاس', 'Financial Counter-Ops', 'يرفع فعالية الفخاخ المالية +5% لكل مستوى', 'Boosts Financial Traps damage +5% per level', 10, 6, 'dev_wall_durability', 2, 26000, 540, 500, 300, NULL, 41),
  ('dev_city_fortress', 'development', 4, 1, 'الحصن المنيع', 'Sovereign Citadel', 'يزيد الدفاع الكلي عن المدينة ضد الغزاة +4% لكل مستوى', 'Boosts overall city defense against attackers +4% per level', 10, 9, 'dev_legal_traps', 2, 52000, 1020, 400, 420, NULL, 42)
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

-- 2. Player Science Progress Table (RLS own rows)
CREATE TABLE IF NOT EXISTS public.player_science_research (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  tech_key text NOT NULL REFERENCES public.science_tech_configs(tech_key) ON DELETE CASCADE,
  level int NOT NULL DEFAULT 0 CHECK (level BETWEEN 0 AND 10),
  upgrading_ends_at timestamptz NULL,
  upgrading_cost_cash bigint NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, tech_key)
);

CREATE INDEX IF NOT EXISTS idx_player_science_user
  ON public.player_science_research (user_id);

ALTER TABLE public.science_tech_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_science_research ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'science_tech_configs' AND policyname = 'science_tech_configs_select_auth') THEN
    CREATE POLICY science_tech_configs_select_auth ON public.science_tech_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_science_research' AND policyname = 'player_science_research_select_own') THEN
    CREATE POLICY player_science_research_select_own ON public.player_science_research FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.science_tech_configs TO authenticated;
GRANT SELECT ON TABLE public.player_science_research TO authenticated;

-- 3. Research Center Level Resolver & Bonus Aggregator
CREATE OR REPLACE FUNCTION public._science_research_center_level(p_user_id uuid)
RETURNS int
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_owner_col text := 'user_id';
  v_lvl int := 0;
BEGIN
  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN 0;
  END IF;
  IF to_regprocedure('public.resolve_player_buildings_owner_col()') IS NOT NULL THEN
    v_owner_col := public.resolve_player_buildings_owner_col();
  END IF;
  EXECUTE format(
    'SELECT COALESCE(MAX(b.level), 0)::int FROM public.player_buildings b WHERE b.%I = $1 AND lower(trim(b.building_key)) = ''research_center''',
    v_owner_col
  ) INTO v_lvl USING p_user_id;
  RETURN COALESCE(v_lvl, 0);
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
  v_res jsonb;
  v_doctrine int := 0;
  v_legion_cap int := 0;
  v_guards_atk int := 0;
  v_guards_def int := 0;
  v_guards_hp int := 0;
  v_guards_trn int := 0;
  v_hackers_atk int := 0;
  v_hackers_def int := 0;
  v_hackers_hp int := 0;
  v_hackers_trn int := 0;
  v_media_atk int := 0;
  v_media_def int := 0;
  v_media_hp int := 0;
  v_media_trn int := 0;
  v_cargo_atk int := 0;
  v_cargo_def int := 0;
  v_cargo_hp int := 0;
  v_cargo_trn int := 0;
  v_mil_all_atk_def int := 0;
  v_eco_city_rev int := 0;
  v_eco_supply_eff int := 0;
  v_eco_cargo_load int := 0;
  v_eco_agro int := 0;
  v_eco_ind int := 0;
  v_eco_air int := 0;
  v_eco_space int := 0;
  v_eco_treasury int := 0;
  v_sup_heal_spd int := 0;
  v_sup_heal_cost int := 0;
  v_sup_hosp_cap int := 0;
  v_sup_march_spd int := 0;
  v_sup_return_spd int := 0;
  v_sup_hideout_cap int := 0;
  v_sup_vault_prot int := 0;
  v_sup_rally int := 0;
  v_dev_build_spd int := 0;
  v_dev_build_cost int := 0;
  v_dev_res_spd int := 0;
  v_dev_wall int := 0;
  v_dev_legal int := 0;
  v_dev_media int := 0;
  v_dev_fin int := 0;
  v_dev_fortress int := 0;
  v_power int := 0;
  v_row record;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.player_science_research') IS NULL THEN
    RETURN jsonb_build_object('total_science_power', 0);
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
      WHEN 'mil_march_capacity' THEN
        v_legion_cap := v_row.level * v_row.bonus_bps_per_level;
        v_mil_all_atk_def := v_mil_all_atk_def + (v_row.level * 200);
      WHEN 'mil_guards_attack' THEN v_guards_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_defense' THEN v_guards_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_hp' THEN v_guards_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_train_speed' THEN v_guards_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_attack' THEN v_hackers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_defense' THEN v_hackers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_hp' THEN v_hackers_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_train_speed' THEN v_hackers_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_attack' THEN v_media_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_defense' THEN v_media_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_hp' THEN v_media_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_train_speed' THEN v_media_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_attack' THEN v_cargo_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_defense' THEN v_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_hp' THEN v_cargo_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_train_speed' THEN v_cargo_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_city_revenue' THEN v_eco_city_rev := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_supply_efficiency' THEN v_eco_supply_eff := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_cargo_load' THEN v_eco_cargo_load := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_agro_yield' THEN v_eco_agro := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_industrial_output' THEN v_eco_ind := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_aviation_profit' THEN v_eco_air := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_space_mining' THEN v_eco_space := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_empire_treasury' THEN v_eco_treasury := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_speed' THEN v_sup_heal_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_cost' THEN v_sup_heal_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hospital_capacity' THEN v_sup_hosp_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_march_speed' THEN v_sup_march_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_return_speed' THEN v_sup_return_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hideout_capacity' THEN v_sup_hideout_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_vault_protection' THEN v_sup_vault_prot := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_rally_logistics' THEN v_sup_rally := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_speed' THEN v_dev_build_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_cost' THEN v_dev_build_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_research_speed' THEN v_dev_res_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_wall_durability' THEN v_dev_wall := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_legal_traps' THEN v_dev_legal := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_media_traps' THEN v_dev_media := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_financial_traps' THEN v_dev_fin := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_city_fortress' THEN v_dev_fortress := v_row.level * v_row.bonus_bps_per_level;
      ELSE NULL;
    END CASE;
  END LOOP;

  v_mil_all_atk_def := v_mil_all_atk_def + v_doctrine;

  v_res := jsonb_build_object(
    'mil_all_attack_bps', v_mil_all_atk_def,
    'mil_all_defense_bps', v_mil_all_atk_def,
    'mil_march_capacity_bps', v_legion_cap,
    'guards_attack_bps', v_guards_atk,
    'guards_defense_bps', v_guards_def,
    'guards_hp_bps', v_guards_hp,
    'guards_train_speed_bps', v_guards_trn,
    'hackers_attack_bps', v_hackers_atk,
    'hackers_defense_bps', v_hackers_def,
    'hackers_hp_bps', v_hackers_hp,
    'hackers_train_speed_bps', v_hackers_trn,
    'media_attack_bps', v_media_atk,
    'media_defense_bps', v_media_def,
    'media_hp_bps', v_media_hp,
    'media_train_speed_bps', v_media_trn,
    'cargo_attack_bps', v_cargo_atk,
    'cargo_defense_bps', v_cargo_def,
    'cargo_hp_bps', v_cargo_hp,
    'cargo_train_speed_bps', v_cargo_trn,
    'eco_city_revenue_bps', v_eco_city_rev,
    'eco_supply_efficiency_bps', v_eco_supply_eff,
    'eco_cargo_load_bps', v_eco_cargo_load,
    'eco_agro_yield_bps', v_eco_agro,
    'eco_industrial_output_bps', v_eco_ind,
    'eco_aviation_profit_bps', v_eco_air,
    'eco_space_mining_bps', v_eco_space,
    'eco_empire_treasury_bps', v_eco_treasury,
    'sup_heal_speed_bps', v_sup_heal_spd,
    'sup_heal_cost_reduction_bps', LEAST(5000, v_sup_heal_cost),
    'sup_hospital_cap_bps', v_sup_hosp_cap,
    'sup_march_speed_bps', v_sup_march_spd,
    'sup_return_speed_bps', v_sup_return_spd,
    'sup_hideout_cap_bps', v_sup_hideout_cap,
    'sup_vault_prot_bps', v_sup_vault_prot,
    'sup_rally_logistics_bps', v_sup_rally,
    'dev_construction_speed_bps', v_dev_build_spd,
    'dev_construction_cost_bps', LEAST(4000, v_dev_build_cost),
    'dev_research_speed_bps', v_dev_res_spd,
    'dev_wall_hp_bps', v_dev_wall,
    'dev_legal_traps_bps', v_dev_legal,
    'dev_media_traps_bps', v_dev_media,
    'dev_financial_traps_bps', v_dev_fin,
    'dev_city_fortress_bps', v_dev_fortress,
    'total_science_power', v_power
  );
  RETURN v_res;
END;
$$;

-- 4. Update recalculate_player_power_score safely with Science Tree power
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

-- 5. Internal Sync & Payload Builder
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
  UPDATE public.player_science_research
  SET level = LEAST(10, level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      updated_at = p_now
  WHERE user_id = p_user_id
    AND upgrading_ends_at IS NOT NULL
    AND upgrading_ends_at <= p_now;
  GET DIAGNOSTICS v_completed = ROW_COUNT;

  IF v_completed > 0 THEN
    PERFORM public.recalculate_player_power_score(p_user_id);
  END IF;
  RETURN v_completed;
END;
$$;

CREATE OR REPLACE FUNCTION public._science_build_payload(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_center_lvl int := public._science_research_center_level(p_user_id);
  v_progress jsonb;
  v_bonuses jsonb := public.get_player_research_bonuses(p_user_id);
  v_profile jsonb;
BEGIN
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.tech_key), '[]'::jsonb)
  INTO v_progress
  FROM public.player_science_research r
  WHERE r.user_id = p_user_id;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  RETURN jsonb_build_object(
    'success', true,
    'server_now_utc', p_now,
    'research_center_level', GREATEST(0, v_center_lvl),
    'progress', v_progress,
    'bonuses', v_bonuses,
    'profile', v_profile
  );
END;
$$;

-- 6. Public Science Center RPCs (Sync, Start, Bullion Speedup, 50% Refund Cancel)
CREATE OR REPLACE FUNCTION public.sync_science_hub()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  PERFORM public._science_finalize_due_locked(v_user_id, v_now);
  RETURN public._science_build_payload(v_user_id, v_now);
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
  v_cost bigint := 0;
  v_dur_secs int := 60;
  v_profile_json jsonb;
  v_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_TECH_KEY:Unknown technology %', v_clean;
  END IF;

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

  v_cost := ROUND(v_cfg.base_cost_cash::numeric * POWER(1.55::numeric, v_prog.level))::bigint;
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
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for research';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_science_research
  SET upgrading_ends_at = v_now + make_interval(secs => v_dur_secs),
      upgrading_cost_cash = v_cost,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('cash_spent', v_cost, 'tech_key', v_clean, 'duration_secs', v_dur_secs);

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
  v_clean text := lower(trim(COALESCE(p_tech_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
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
  SET level = LEAST(10, level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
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

CREATE OR REPLACE FUNCTION public.cancel_science_research(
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
  v_prog public.player_science_research%ROWTYPE;
  v_refund bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF NOT FOUND OR v_prog.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to cancel';
  END IF;

  v_refund := GREATEST(0, FLOOR(v_prog.upgrading_cost_cash::numeric * 0.5)::bigint);
  IF v_refund > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash + v_refund
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_science_research
  SET upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('refunded_cash', v_refund, 'tech_key', v_clean);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'cancel_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 7. Gameplay Hook 1: Building Upgrade Quotes (+ dev_construction_speed & dev_construction_cost)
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
  cost_reduction_bps int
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
BEGIN
  IF v_clamped >= 30 THEN
    target_level := 30;
    base_cash_cost := 0;
    effective_cash_cost := 0;
    base_duration_seconds := 0;
    effective_duration_seconds := 0;
    build_speed_bonus_bps := 0;
    cost_reduction_bps := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  CASE v_clean_key
    WHEN 'parent_hq' THEN v_base_cost_seed := 1200; v_base_secs_seed := 45;
    WHEN 'kiosk' THEN v_base_cost_seed := 500; v_base_secs_seed := 20;
    WHEN 'coffee_cart' THEN v_base_cost_seed := 750; v_base_secs_seed := 30;
    WHEN 'farm' THEN v_base_cost_seed := 2400; v_base_secs_seed := 120;
    WHEN 'supermarket' THEN v_base_cost_seed := 4800; v_base_secs_seed := 240;
    WHEN 'software_company' THEN v_base_cost_seed := 8500; v_base_secs_seed := 360;
    WHEN 'shipping_company' THEN v_base_cost_seed := 14000; v_base_secs_seed := 600;
    WHEN 'research_center' THEN v_base_cost_seed := 3500; v_base_secs_seed := 180;
    WHEN 'hr_office' THEN v_base_cost_seed := 4600; v_base_secs_seed := 220;
    WHEN 'storage' THEN v_base_cost_seed := 5800; v_base_secs_seed := 260;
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

  build_speed_bonus_bps := GREATEST(0, COALESCE(v_speed_bps, 0));
  cost_reduction_bps := LEAST(5000, GREATEST(0, COALESCE(v_cost_bps, 0)));

  IF cost_reduction_bps <= 0 THEN
    effective_cash_cost := base_cash_cost;
  ELSE
    effective_cash_cost := GREATEST(
      1,
      LEAST(
        base_cash_cost,
        ROUND(
          base_cash_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric))
        )::bigint
      )
    );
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

-- 8. Gameplay Hook 2: Train Units (+ per-unit training speed research)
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
  v_effective_hq int := 1;
  v_cash bigint := 0;
  v_stats record;
  v_total_cost bigint;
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

  SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_effective_hq < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ Lv.% for T%', v_stats.required_hq_level, p_tier;
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);

  v_total_cost := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );
  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  IF v_cash < v_total_cost THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for unit training'; END IF;

  INSERT INTO public.player_units (user_id, unit_type, tier) VALUES (v_user_id, v_clean_type, p_tier) ON CONFLICT (user_id, unit_type, tier) DO NOTHING;
  SELECT * INTO v_unit FROM public.player_units u WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units SET ready_count = ready_count + training_count, training_count = 0, training_ends_at = NULL WHERE id = v_unit.id;
  END IF;

  UPDATE public.player_profiles SET cash = cash - v_total_cost WHERE id = v_user_id;
  UPDATE public.player_units
  SET training_count = p_quantity,
      training_ends_at = v_now + make_interval(secs => v_total_seconds),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object('success', true, 'unit', to_jsonb(v_unit), 'cash_spent', v_total_cost, 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);
  RETURN v_result;
END;
$$;

-- 9. Gameplay Hook 3: Hospital Healing (+ heal speed & heal cost research)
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
  v_stats record;
  v_sci jsonb;
  v_heal_speed_bps int := 0;
  v_heal_cost_red_bps int := 0;
  v_total_cost bigint;
  v_heal_secs int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 THEN RAISE EXCEPTION 'Heal quantity must be positive'; END IF;

  SELECT m.response INTO v_existing FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT * INTO v_unit FROM public.player_units u WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier FOR UPDATE;
  IF NOT FOUND OR v_unit.wounded_count < p_quantity THEN RAISE EXCEPTION 'Not enough wounded units'; END IF;
  IF v_unit.healing_count > 0 AND v_unit.healing_ends_at IS NOT NULL AND v_unit.healing_ends_at > v_now THEN
    RAISE EXCEPTION 'Healing already in progress for this unit tier';
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_heal_speed_bps := COALESCE(NULLIF(v_sci->>'sup_heal_speed_bps', '')::int, 0);
  v_heal_cost_red_bps := LEAST(5000, COALESCE(NULLIF(v_sci->>'sup_heal_cost_reduction_bps', '')::int, 0));

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);
  v_total_cost := GREATEST(1, ROUND((v_stats.heal_cash_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint);
  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_total_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for hospital treatment';
  END IF;

  v_heal_secs := GREATEST(
    5,
    ROUND(((v_stats.train_seconds * p_quantity)::numeric / (2 + v_defense.emergency_center_level)::numeric) / (1.0::numeric + (v_heal_speed_bps::numeric / 10000.0::numeric)))::int
  );

  UPDATE public.player_profiles SET cash = cash - v_total_cost WHERE id = v_user_id;
  UPDATE public.player_units
  SET wounded_count = wounded_count - p_quantity,
      healing_count = p_quantity,
      healing_ends_at = v_now + make_interval(secs => v_heal_secs),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object('success', true, 'unit', to_jsonb(v_unit), 'cash_spent', v_total_cost);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'start_heal_wounded_units', v_result);
  RETURN v_result;
END;
$$;

-- 10. Gameplay Hook 4: Dispatch World March (+ March Speed & Return Speed research)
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

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;

  v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
  v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  IF v_origin_x IS NULL OR v_origin_y IS NULL THEN
    PERFORM public.ensure_player_map_hq();
    SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
    v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
    v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  END IF;

  v_owner_name := COALESCE(NULLIF(v_profile->>'company_name', ''), NULLIF(v_profile->>'display_name', ''), 'شركة ناشئة');

  SELECT * INTO v_target FROM public.world_map_tiles t WHERE t.x = p_target_x AND t.y = p_target_y;
  IF NOT FOUND THEN RAISE EXCEPTION 'Target coordinate has no active node'; END IF;
  IF v_target.owner_user_id = v_user_id THEN RAISE EXCEPTION 'Cannot march against your own headquarters'; END IF;
  IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type = 'player_hq' AND v_target.shield_ends_at IS NOT NULL AND v_target.shield_ends_at > v_now THEN
    RAISE EXCEPTION 'TARGET_SHIELDED:Target player has an active peace shield';
  END IF;
  IF v_clean_type = 'gather' AND v_target.tile_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
    RAISE EXCEPTION 'Gather marches can only target resource mines';
  END IF;

  IF v_clean_type IN ('spy', 'attack') THEN
    UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id;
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
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'dispatch_world_march', v_result);
  RETURN v_result;
END;
$$;

-- 11. Gameplay Hook 5: Combat Resolution (+ Attack, Defense, HP, Hospital Cap, Cargo Load, Wall/Traps Research)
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
  v_def_sci jsonb;
  v_att_power numeric := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_dominant_type text := 'guards';
  v_def_stack record;
  v_trap_power numeric := 0;
  v_traps_triggered int := 0;
  v_def_defense public.player_city_defenses%ROWTYPE;
  v_def_profile jsonb;
  v_def_cash bigint := 0;
  v_loot bigint := 0;
  v_outcome text;
  v_att_loss_ratio double precision;
  v_def_loss_ratio double precision;
  v_surviving jsonb;
  v_total_att_losses int := 0;
  v_total_def_losses int := 0;
  v_hosp_cap int := 0;
  v_hosp_bps int := 0;
  v_wounded_add int;
  v_resolved_count int := 0;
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
    v_att_sci := public.get_player_research_bonuses(v_rally.leader_user_id);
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
    v_att_power := 0;
    v_att_load := 0;
    v_total_att_losses := 0;
    v_total_def_losses := 0;
    v_traps_triggered := 0;
    v_loot := 0;
    v_att_sci := public.get_player_research_bonuses(v_march.owner_user_id);

    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;

    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0)::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (
        (v_st.attack * v_cnt)::numeric * (
          1.0 + (
            COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
            + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
          )::numeric / 10000.0
        )
      );
    END LOOP;

    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0;
      IF v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id;
        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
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
          'tile_type', v_target.tile_type,
          'level', v_target.level,
          'unvaulted_cash', v_def_cash,
          'vault_cash', COALESCE(v_def_defense.vault_cash, 0),
          'wall_level', COALESCE(v_def_defense.wall_level, 1),
          'traps_total', COALESCE(v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps, 0)
        )
      );

      UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    IF v_march.march_type = 'gather' THEN
      v_loot := LEAST(v_att_load, GREATEST(0, COALESCE(v_target.resource_remaining, 0)));
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_loot),
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome, loot_cash
      )
      VALUES (
        v_march.owner_user_id, 'gather',
        'تقرير استخراج موارد: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'gathered', v_loot
      );

      UPDATE public.world_marches SET status = 'returning', loot_cash = v_loot WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Combat march ('attack' or 'rally')
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id FOR UPDATE;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      SELECT * INTO v_def_defense FROM public.player_city_defenses WHERE user_id = v_target.owner_user_id FOR UPDATE;
      v_def_sci := public.get_player_research_bonuses(v_target.owner_user_id);

      SELECT COALESCE((
        SELECT u.unit_type
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        ORDER BY u.ready_count DESC
        LIMIT 1
      ), 'guards') INTO v_def_dominant_type;

      -- Recompute attacker power with counter multiplier + attack science bonuses
      v_att_power := 0;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
      LOOP
        v_ut := v_entry->>'unit_type';
        v_tier := (v_entry->>'tier')::int;
        v_cnt := (v_entry->>'count')::int;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_power := v_att_power + (
          (v_st.attack * v_cnt)::numeric
          * public.compute_counter_multiplier(v_ut, v_def_dominant_type)
          * (1.0 + (
            COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
            + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
          )::numeric / 10000.0)
        );
      END LOOP;

      SELECT COALESCE(SUM(
        (u.ready_count * st.defense)::numeric * (
          1.0 + (
            COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
            + COALESCE(NULLIF(v_def_sci->>(u.unit_type || '_defense_bps'), '')::int, 0)
            + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)
          )::numeric / 10000.0
        )
      ), 0)
      INTO v_def_power
      FROM public.player_units u
      CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
      WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0;

      v_traps_triggered := v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps;
      v_trap_power :=
        ((v_def_defense.legal_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_legal_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.media_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_media_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.financial_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_financial_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.wall_level * 90)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_wall_hp_bps', '')::int, 0)::numeric / 10000.0));
      v_def_power := GREATEST(100, v_def_power + v_trap_power);

      IF v_att_power >= v_def_power THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(0.35, 0.08 + (v_def_power / GREATEST(1.0, v_att_power)) * 0.22);
        v_def_loss_ratio := 0.45;
        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_loot := LEAST(v_att_load, FLOOR(v_def_cash * 0.25)::bigint);
        IF v_loot > 0 THEN
          UPDATE public.player_profiles SET cash = GREATEST(0, cash - v_loot) WHERE id = v_target.owner_user_id;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.50;
        v_def_loss_ratio := LEAST(0.30, (v_att_power / GREATEST(1.0, v_def_power)) * 0.25);
        v_loot := 0;
      END IF;

      UPDATE public.player_city_defenses
      SET legal_traps = FLOOR(legal_traps * 0.8)::int,
          media_traps = FLOOR(media_traps * 0.8)::int,
          financial_traps = FLOOR(financial_traps * 0.8)::int,
          updated_at = v_now
      WHERE user_id = v_target.owner_user_id;

      -- Hospital capacity scaled by sup_hospital_cap_bps & losses mitigated by unit HP science
      v_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      v_hosp_cap := ROUND((100 + v_def_defense.emergency_center_level * 120)::numeric * (1.0 + v_hosp_bps::numeric / 10000.0))::int;
      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        DECLARE
          v_def_hp_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0);
          v_eff_def_loss double precision := v_def_loss_ratio / (1.0 + v_def_hp_bps::double precision / 10000.0);
        BEGIN
          v_cnt := FLOOR(v_def_stack.ready_count * v_eff_def_loss)::int;
          IF v_cnt > 0 THEN
            v_wounded_add := LEAST(FLOOR(v_cnt * 0.7)::int, GREATEST(0, v_hosp_cap - v_def_stack.wounded_count));
            UPDATE public.player_units
            SET ready_count = ready_count - v_cnt,
                wounded_count = wounded_count + v_wounded_add,
                updated_at = v_now
            WHERE id = v_def_stack.id;
            v_total_def_losses := v_total_def_losses + v_cnt;
          END IF;
        END;
      END LOOP;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, attacker_losses, defender_losses, traps_triggered
      )
      VALUES (
        v_target.owner_user_id, 'defense',
        'تقرير دفاع عن المقر ضد ' || v_march.owner_name,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot, v_total_att_losses, v_total_def_losses, v_traps_triggered
      );
    ELSE
      v_def_power := CASE
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;

      IF v_att_power >= v_def_power THEN
        v_outcome := 'victory';
        v_att_loss_ratio := 0.12;
        v_loot := LEAST(v_att_load, (v_target.level::bigint * 2500));
        IF v_target.tile_type = 'global_exchange' THEN
          UPDATE public.world_map_tiles
          SET owner_user_id = v_march.owner_user_id,
              owner_name = v_march.owner_name,
              occupant_title = 'ملك المال',
              updated_at = v_now
          WHERE x = v_target.x AND y = v_target.y;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.45;
        v_loot := 0;
      END IF;
    END IF;

    -- Apply attacker casualties (mitigated by per-unit HP science) & return remainder
    v_surviving := '[]'::jsonb;
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      DECLARE
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0);
        v_eff_att_loss double precision := v_att_loss_ratio / (1.0 + v_att_hp_bps::double precision / 10000.0);
        v_lost int := FLOOR(v_cnt * v_eff_att_loss)::int;
        v_rem int := GREATEST(0, v_cnt - v_lost);
      BEGIN
        v_total_att_losses := v_total_att_losses + v_lost;
        UPDATE public.player_units
        SET marching_count = GREATEST(0, marching_count - v_lost),
            wounded_count = wounded_count + FLOOR(v_lost * 0.5)::int,
            updated_at = v_now
        WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

        IF v_rem > 0 THEN
          v_surviving := v_surviving || jsonb_build_array(
            jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_rem)
          );
        END IF;
      END;
    END LOOP;

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, attacker_losses, defender_losses, traps_triggered
    )
    VALUES (
      v_march.owner_user_id,
      CASE WHEN v_march.march_type = 'rally' THEN 'rally' ELSE 'attack' END,
      CASE WHEN v_march.march_type = 'rally' THEN 'تقرير حشد: ' ELSE 'تقرير هجوم: ' END || v_march.target_label,
      v_march.target_x, v_march.target_y,
      v_march.owner_name, v_march.target_label, v_outcome,
      v_loot, v_total_att_losses, v_total_def_losses, v_traps_triggered
    );

    UPDATE public.world_marches
    SET status = 'returning',
        loot_cash = v_loot,
        units = v_surviving
    WHERE id = v_march.id;
    IF v_march.rally_id IS NOT NULL THEN
      UPDATE public.world_rallies SET status = 'completed' WHERE id = v_march.rally_id;
    END IF;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 3. Complete returning marches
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

    IF v_march.loot_cash > 0 THEN
      UPDATE public.player_profiles SET cash = cash + v_march.loot_cash WHERE id = v_march.owner_user_id;
    END IF;

    UPDATE public.world_marches SET status = 'completed' WHERE id = v_march.id;
    PERFORM public.recalculate_player_power_score(v_march.owner_user_id);
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'resolved_count', v_resolved_count, 'server_now_utc', v_now);
END;
$$;

-- 12. Gameplay Hook 6: Building Income Collection (+ eco_city_revenue & eco_empire_treasury)
CREATE OR REPLACE FUNCTION public.collect_building_income(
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
  v_level int;
  v_workers int;
  v_supply_secs int;
  v_last_collected timestamptz;
  v_franchise boolean;
  v_hr_level int := 0;
  v_storage_level int := 0;
  v_mine_discount_bps int := 0;
  v_metrics record;
  v_sci jsonb;
  v_rev_bonus_bps int := 0;
  v_final_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT to_jsonb(b) FROM public.player_buildings b WHERE b.id = $1 AND b.%I = $2 FOR UPDATE',
    v_owner_col
  ) INTO v_building_json USING p_building_id, v_user_id;
  IF v_building_json IS NULL THEN RAISE EXCEPTION 'Building not found or access denied'; END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', '')));
  v_level := COALESCE(NULLIF(v_building_json->>'level', '')::int, 1);
  v_workers := COALESCE(NULLIF(v_building_json->>'workers_count', '')::int, 0);
  v_supply_secs := COALESCE(NULLIF(v_building_json->>'supply_seconds_remaining', '')::int, 0);
  v_last_collected := COALESCE(NULLIF(v_building_json->>'last_collected_at', '')::timestamptz, v_now);
  v_franchise := COALESCE(NULLIF(v_building_json->>'franchise_unlocked', '')::boolean, false);

  EXECUTE format(
    'SELECT
       COALESCE(MAX(CASE WHEN building_key = ''hr_office'' THEN level END), 0)::int,
       COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_hr_level, v_storage_level USING v_user_id;

  v_mine_discount_bps := public.get_player_world_mine_discount_bps(v_user_id);

  SELECT * INTO v_metrics
  FROM public.compute_building_operating_metrics(
    v_building_key, v_level, v_workers, v_franchise,
    v_hr_level, v_storage_level, v_supply_secs, v_last_collected,
    v_now, v_mine_discount_bps
  );

  IF NOT v_metrics.is_revenue_building THEN
    RAISE EXCEPTION 'NOT_REVENUE_BUILDING:This building has no operating revenue stream';
  END IF;
  IF v_metrics.accrued_cash <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_COLLECT:No earnings ready to collect yet';
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_rev_bonus_bps := COALESCE(NULLIF(v_sci->>'eco_city_revenue_bps', '')::int, 0)
    + COALESCE(NULLIF(v_sci->>'eco_empire_treasury_bps', '')::int, 0);
  v_final_cash := ROUND(v_metrics.accrued_cash::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;

  UPDATE public.player_profiles
  SET cash = cash + v_final_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET supply_seconds_remaining = $1, last_collected_at = $2, updated_at = $2
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_metrics.remaining_supply_after_sync, v_now, p_building_id, v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'collected_cash', v_final_cash,
    'supply_seconds_remaining', v_metrics.remaining_supply_after_sync,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'collect_building_income', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.collect_all_buildings_income(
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
  v_hr_level int := 0;
  v_storage_level int := 0;
  v_mine_discount_bps int := 0;
  v_total_collected bigint := 0;
  v_buildings_collected int := 0;
  v_sci jsonb;
  v_rev_bonus_bps int := 0;
  v_row record;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT
       COALESCE(MAX(CASE WHEN building_key = ''hr_office'' THEN level END), 0)::int,
       COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_hr_level, v_storage_level USING v_user_id;

  v_mine_discount_bps := public.get_player_world_mine_discount_bps(v_user_id);

  FOR v_row IN EXECUTE format(
    'SELECT b.id, b.building_key, b.level, b.workers_count,
            b.supply_seconds_remaining, b.last_collected_at, b.franchise_unlocked
     FROM public.player_buildings b
     INNER JOIN public.economy_building_configs cfg
       ON cfg.building_key = lower(trim(b.building_key)) AND cfg.enabled = true
     WHERE b.%I = $1
     ORDER BY b.building_key ASC
     FOR UPDATE OF b',
    v_owner_col
  ) USING v_user_id LOOP
    DECLARE
      v_m record;
    BEGIN
      SELECT * INTO v_m
      FROM public.compute_building_operating_metrics(
        v_row.building_key, v_row.level, v_row.workers_count,
        v_row.franchise_unlocked, v_hr_level, v_storage_level,
        v_row.supply_seconds_remaining, v_row.last_collected_at,
        v_now, v_mine_discount_bps
      );

      IF v_m.is_revenue_building AND (v_m.accrued_cash > 0 OR v_row.supply_seconds_remaining <= 0) THEN
        IF v_m.accrued_cash > 0 THEN
          v_total_collected := v_total_collected + v_m.accrued_cash;
          v_buildings_collected := v_buildings_collected + 1;
        END IF;

        UPDATE public.player_buildings
        SET supply_seconds_remaining = v_m.remaining_supply_after_sync,
            last_collected_at = v_now,
            updated_at = v_now
        WHERE id = v_row.id;
      END IF;
    END;
  END LOOP;

  IF v_total_collected <= 0 THEN RAISE EXCEPTION 'NOTHING_TO_COLLECT:No earnings ready to collect yet'; END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_rev_bonus_bps := COALESCE(NULLIF(v_sci->>'eco_city_revenue_bps', '')::int, 0)
    + COALESCE(NULLIF(v_sci->>'eco_empire_treasury_bps', '')::int, 0);
  v_total_collected := ROUND(v_total_collected::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;

  UPDATE public.player_profiles
  SET cash = cash + v_total_collected
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'collected_cash', v_total_collected,
    'buildings_collected', v_buildings_collected,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'collect_all_buildings_income', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_player_research_bonuses(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_science_hub() TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.train_units(text, int, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_heal_wounded_units(text, int, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_building_income(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_all_buildings_income(text) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ----------------------------------------------------------------------------
-- SECTION: supabase\migrations\20261124_step5_12_player_name_system.sql
-- ----------------------------------------------------------------------------
-- ============================================================================
-- Kings of Money (KOM) - Step 5.12
-- Unified Player / Commander Name Selection, Uniqueness, Profanity & Pricing
-- ============================================================================

-- 1. Columns on public.player_profiles
DO $$
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    ALTER TABLE public.player_profiles
      ADD COLUMN IF NOT EXISTS company_name text NULL,
      ADD COLUMN IF NOT EXISTS name_chosen_at timestamptz NULL,
      ADD COLUMN IF NOT EXISTS name_change_count int NOT NULL DEFAULT 0,
      ADD COLUMN IF NOT EXISTS normalized_name text NULL;
  END IF;
END
$$;

-- 2. Normalization, default-name, and reserved-name helpers
CREATE OR REPLACE FUNCTION public.normalize_player_name(p_raw text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT lower(regexp_replace(trim(COALESCE(p_raw, '')), '\s+', ' ', 'g'));
$$;

CREATE OR REPLACE FUNCTION public.is_default_player_name(p_raw text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT public.normalize_player_name(p_raw) IN (
    '',
    'شركة ناشئة',
    'رائد أعمال',
    'الشركة الأم',
    'عضو حشد',
    'لاعب',
    'commander',
    'player',
    'startup company',
    'new player',
    'parent hq'
  );
$$;

CREATE OR REPLACE FUNCTION public.is_reserved_player_name(p_raw text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT public.is_default_player_name(p_raw)
    OR public.normalize_player_name(p_raw) IN (
      'admin',
      'administrator',
      'moderator',
      'mod',
      'support',
      'system',
      'official',
      'kom',
      'kings of money',
      'ملوك المال',
      'الإدارة',
      'الادارة',
      'الدعم',
      'الدعم الفني',
      'مشرف',
      'المشرف',
      'النظام'
    );
$$;

-- 3. Server-side validation helper (parity with Dart PlayerNameValidator)
CREATE OR REPLACE FUNCTION public.validate_player_name_internal(p_raw text)
RETURNS TABLE (
  clean_name text,
  norm_name text,
  error_code text,
  error_message text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean text := regexp_replace(trim(COALESCE(p_raw, '')), '\s+', ' ', 'g');
  v_norm text := lower(v_clean);
  v_len int := char_length(v_clean);
  v_norm_prof text;
  v_has_profanity boolean := false;
  v_term text;
  v_norm_term text;
  v_fallback_terms text[] := ARRAY[
    'نصاب',
    'سارق',
    'غبي',
    'حمار',
    'كلب',
    'تافه',
    'لعنه',
    'منحط',
    'وسخ',
    'scam',
    'scammer',
    'cheat',
    'cheater',
    'idiot',
    'moron',
    'spam_scam_test'
  ];
BEGIN
  clean_name := v_clean;
  norm_name := v_norm;
  error_code := NULL;
  error_message := NULL;

  IF v_len < 3 THEN
    error_code := 'NAME_TOO_SHORT';
    error_message := 'يجب أن يكون الاسم بين 3 و20 حرفاً.';
    RETURN NEXT;
    RETURN;
  END IF;

  IF v_len > 20 THEN
    error_code := 'NAME_TOO_LONG';
    error_message := 'يجب أن لا يتجاوز الاسم 20 حرفاً.';
    RETURN NEXT;
    RETURN;
  END IF;

  -- Allowed: Arabic letters (excl. tatweel/diacritics), Arabic/Indic/Latin digits, English letters, single space, _, -
  IF v_clean !~ U&'^[A-Za-z0-9 _\0621-\063A\0641-\064A\0671-\06D3\0660-\0669\06F0-\06F9-]+$'
     OR v_clean !~ U&'[A-Za-z\0621-\063A\0641-\064A\0671-\06D3]' THEN
    error_code := 'INVALID_CHARS';
    error_message := 'يسمح فقط بالحروف العربية والإنجليزية والأرقام والشرطة والمسافات (دون رموز أو إيموجي).';
    RETURN NEXT;
    RETURN;
  END IF;

  IF public.is_reserved_player_name(v_clean) THEN
    error_code := 'RESERVED_NAME';
    error_message := 'هذا الاسم محجوز للنظام ولا يمكن استخدامه.';
    RETURN NEXT;
    RETURN;
  END IF;

  v_norm_prof := replace(
    replace(
      replace(
        replace(
          replace(
            lower(regexp_replace(v_clean, U&'[\064B-\065F\0670\0640]', '', 'g')),
            'أ', 'ا'
          ),
          'إ', 'ا'
        ),
        'آ', 'ا'
      ),
      'ة', 'ه'
    ),
    'ى', 'ي'
  );

  FOREACH v_term IN ARRAY v_fallback_terms
  LOOP
    v_norm_term := replace(
      replace(
        replace(
          replace(
            replace(
              lower(regexp_replace(trim(v_term), U&'[\064B-\065F\0670\0640]', '', 'g')),
              'أ', 'ا'
            ),
            'إ', 'ا'
          ),
          'آ', 'ا'
        ),
        'ة', 'ه'
      ),
      'ى', 'ي'
    );
    IF v_norm_term <> '' AND position(v_norm_term IN v_norm_prof) > 0 THEN
      error_code := 'PROFANITY';
      error_message := 'هذا الاسم يحتوي على ألفاظ غير لائقة.';
      RETURN NEXT;
      RETURN;
    END IF;
  END LOOP;

  IF to_regclass('public.chat_profanity_terms') IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1
      FROM public.chat_profanity_terms t
      WHERE t.is_active = true
        AND trim(t.term) <> ''
        AND position(
          replace(
            replace(
              replace(
                replace(
                  replace(
                    lower(regexp_replace(trim(t.term), U&'[\064B-\065F\0670\0640]', '', 'g')),
                    'أ', 'ا'
                  ),
                  'إ', 'ا'
                ),
                'آ', 'ا'
              ),
              'ة', 'ه'
            ),
            'ى', 'ي'
          ) IN v_norm_prof
        ) > 0
    ) INTO v_has_profanity;

    IF v_has_profanity THEN
      error_code := 'PROFANITY';
      error_message := 'هذا الاسم يحتوي على ألفاظ غير لائقة.';
      RETURN NEXT;
      RETURN;
    END IF;
  END IF;

  RETURN NEXT;
END;
$$;

-- 4. Safe backfill & partial unique index on normalized_name
DO $$
DECLARE
  v_has_display_col boolean := false;
BEGIN
  IF to_regclass('public.player_profiles') IS NULL THEN
    RETURN;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_profiles'
      AND column_name = 'display_name'
  ) INTO v_has_display_col;

  IF v_has_display_col THEN
    EXECUTE $sql$
      UPDATE public.player_profiles
      SET company_name = COALESCE(NULLIF(trim(company_name), ''), NULLIF(trim(display_name), ''))
      WHERE (company_name IS NULL OR trim(company_name) = '')
        AND display_name IS NOT NULL
        AND trim(display_name) <> ''
    $sql$;
  END IF;

  WITH ranked AS (
    SELECT
      p.ctid AS row_ctid,
      regexp_replace(trim(COALESCE(p.company_name, '')), '\s+', ' ', 'g') AS clean_name,
      public.normalize_player_name(p.company_name) AS norm_name,
      public.is_default_player_name(p.company_name) AS is_def,
      row_number() OVER (
        PARTITION BY public.normalize_player_name(p.company_name)
        ORDER BY (to_jsonb(p)->>'created_at') ASC NULLS LAST, COALESCE(NULLIF(to_jsonb(p)->>'id', ''), NULLIF(to_jsonb(p)->>'user_id', '')) ASC
      ) AS rn
    FROM public.player_profiles p
  )
  UPDATE public.player_profiles p
  SET
    company_name = CASE
      WHEN r.is_def OR r.rn > 1 THEN p.company_name
      ELSE r.clean_name
    END,
    normalized_name = CASE
      WHEN r.is_def OR r.rn > 1 OR char_length(r.clean_name) < 3 OR char_length(r.clean_name) > 20 THEN NULL
      ELSE r.norm_name
    END,
    name_chosen_at = CASE
      WHEN r.is_def OR r.rn > 1 OR char_length(r.clean_name) < 3 OR char_length(r.clean_name) > 20 THEN NULL
      ELSE COALESCE(p.name_chosen_at, NULLIF(to_jsonb(p)->>'created_at', '')::timestamptz, timezone('utc', now()))
    END
  FROM ranked r
  WHERE p.ctid = r.row_ctid;
END
$$;

CREATE UNIQUE INDEX IF NOT EXISTS idx_player_profiles_normalized_name_unique
  ON public.player_profiles (normalized_name)
  WHERE normalized_name IS NOT NULL;

-- 5. Keep normalized_name synced when profiles are inserted/updated directly
CREATE OR REPLACE FUNCTION public.sync_player_profile_normalized_name()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean text := regexp_replace(trim(COALESCE(NEW.company_name, '')), '\s+', ' ', 'g');
BEGIN
  IF public.is_default_player_name(v_clean) OR char_length(v_clean) < 3 OR char_length(v_clean) > 20 THEN
    NEW.normalized_name := NULL;
    IF TG_OP = 'INSERT' THEN
      NEW.name_chosen_at := NULL;
    END IF;
  ELSE
    NEW.company_name := v_clean;
    NEW.normalized_name := public.normalize_player_name(v_clean);
    IF NEW.name_chosen_at IS NULL THEN
      NEW.name_chosen_at := timezone('utc', now());
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    DROP TRIGGER IF EXISTS trg_player_profiles_sync_normalized_name ON public.player_profiles;
    CREATE TRIGGER trg_player_profiles_sync_normalized_name
      BEFORE INSERT OR UPDATE OF company_name ON public.player_profiles
      FOR EACH ROW
      EXECUTE FUNCTION public.sync_player_profile_normalized_name();
  END IF;
END
$$;

-- 6. Public RPC: check_player_name_available(p_name)
CREATE OR REPLACE FUNCTION public.check_player_name_available(
  p_name text
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_val record;
  v_taken boolean := false;
BEGIN
  SELECT * INTO v_val FROM public.validate_player_name_internal(p_name);

  IF v_val.error_code IS NOT NULL THEN
    RETURN jsonb_build_object(
      'available', false,
      'reason', v_val.error_code,
      'message', v_val.error_message,
      'clean_name', v_val.clean_name
    );
  END IF;

  IF v_user_id IS NULL THEN
    SELECT EXISTS (
      SELECT 1
      FROM public.player_profiles p
      WHERE p.normalized_name = v_val.norm_name
    ) INTO v_taken;
  ELSE
    SELECT EXISTS (
      SELECT 1
      FROM public.player_profiles p
      WHERE p.normalized_name = v_val.norm_name
        AND COALESCE(p.id, p.user_id) <> v_user_id
        AND COALESCE(p.user_id, p.id) <> v_user_id
    ) INTO v_taken;
  END IF;

  IF v_taken THEN
    RETURN jsonb_build_object(
      'available', false,
      'reason', 'NAME_TAKEN',
      'message', 'هذا الاسم مستخدم بالفعل من لاعب آخر.',
      'clean_name', v_val.clean_name
    );
  END IF;

  RETURN jsonb_build_object(
    'available', true,
    'reason', NULL,
    'message', 'الاسم متاح ويمكنك استخدامه.',
    'clean_name', v_val.clean_name
  );
END;
$$;

-- 7. Public RPC: update_player_name(p_new_name, p_idempotency_key)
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

  -- Propagate unified name across live world & social tables (leave historical ledgers untouched)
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

-- 8. Grants & PostgREST schema reload
REVOKE ALL ON FUNCTION public.check_player_name_available(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.check_player_name_available(text) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.update_player_name(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_player_name(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- ============================================================================
-- Kings of Money (KOM) - Step 5.14
-- Multi-Resource Strategic Economy (Cash, Food, Iron, Oil)
-- - 3 New City Resource Buildings: grain_silo (HQ1), iron_foundry (HQ3), oil_extractor (HQ6)
-- - Authoritative Multi-Resource Costs for Building Upgrades, Troops, Hospital, Science, Defense
-- - Warehouse Automatic Safe Caps + PvP Multi-Resource Plunder + World Map Resource Gathering
-- - Instant Resource Exchange RPC (15% market spread) + Admin Panel Multi-Resource Support
-- - Fair Idempotent Migration for Existing Players (Opening Balances + Starter Buildings)
-- ============================================================================

-- 1. Schema Extensions
ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS food bigint NOT NULL DEFAULT 5000 CHECK (food >= 0),
  ADD COLUMN IF NOT EXISTS iron bigint NOT NULL DEFAULT 1500 CHECK (iron >= 0),
  ADD COLUMN IF NOT EXISTS oil bigint NOT NULL DEFAULT 500 CHECK (oil >= 0);

ALTER TABLE IF EXISTS public.economy_building_configs
  ADD COLUMN IF NOT EXISTS output_resource text NOT NULL DEFAULT 'cash';

DO $$
BEGIN
  IF to_regclass('public.economy_building_configs') IS NOT NULL
     AND NOT EXISTS (
       SELECT 1 FROM pg_constraint
       WHERE conrelid = to_regclass('public.economy_building_configs')
         AND conname = 'economy_building_configs_output_resource_check'
     ) THEN
    ALTER TABLE public.economy_building_configs
      ADD CONSTRAINT economy_building_configs_output_resource_check
      CHECK (output_resource IN ('cash', 'food', 'iron', 'oil'));
  END IF;
END
$$;

INSERT INTO public.economy_building_configs (
  building_key,
  tier,
  base_demand_per_hour,
  unit_price_cash,
  unit_cogs_cash,
  worker_hire_cost_cash,
  worker_wage_per_hour,
  supply_cost_per_hour_base,
  franchise_eligible,
  franchise_unlock_cost_cash,
  role_label_ar,
  role_label_en,
  output_resource
)
VALUES
  ('grain_silo', 1, 36, 35, 10, 120, 0, 1, false, 0, 'فني صوامع', 'Silo Operator', 'food'),
  ('iron_foundry', 2, 30, 28, 8, 280, 0, 1, false, 0, 'عامل صهر', 'Smelter Tech', 'iron'),
  ('oil_extractor', 2, 24, 22, 7, 520, 0, 1, false, 0, 'مهندس حفر', 'Drilling Eng.', 'oil')
ON CONFLICT (building_key) DO UPDATE SET
  tier = EXCLUDED.tier,
  base_demand_per_hour = EXCLUDED.base_demand_per_hour,
  unit_price_cash = EXCLUDED.unit_price_cash,
  unit_cogs_cash = EXCLUDED.unit_cogs_cash,
  worker_hire_cost_cash = EXCLUDED.worker_hire_cost_cash,
  worker_wage_per_hour = EXCLUDED.worker_wage_per_hour,
  supply_cost_per_hour_base = EXCLUDED.supply_cost_per_hour_base,
  franchise_eligible = EXCLUDED.franchise_eligible,
  franchise_unlock_cost_cash = EXCLUDED.franchise_unlock_cost_cash,
  role_label_ar = EXCLUDED.role_label_ar,
  role_label_en = EXCLUDED.role_label_en,
  output_resource = EXCLUDED.output_resource,
  enabled = true;

ALTER TABLE IF EXISTS public.player_science_research
  ADD COLUMN IF NOT EXISTS upgrading_cost_food bigint NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS upgrading_cost_iron bigint NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS upgrading_cost_oil bigint NOT NULL DEFAULT 0;

ALTER TABLE IF EXISTS public.world_marches
  ADD COLUMN IF NOT EXISTS loot_food bigint NOT NULL DEFAULT 0 CHECK (loot_food >= 0),
  ADD COLUMN IF NOT EXISTS loot_iron bigint NOT NULL DEFAULT 0 CHECK (loot_iron >= 0),
  ADD COLUMN IF NOT EXISTS loot_oil bigint NOT NULL DEFAULT 0 CHECK (loot_oil >= 0);

ALTER TABLE IF EXISTS public.battle_reports
  ADD COLUMN IF NOT EXISTS loot_food bigint NOT NULL DEFAULT 0 CHECK (loot_food >= 0),
  ADD COLUMN IF NOT EXISTS loot_iron bigint NOT NULL DEFAULT 0 CHECK (loot_iron >= 0),
  ADD COLUMN IF NOT EXISTS loot_oil bigint NOT NULL DEFAULT 0 CHECK (loot_oil >= 0);

ALTER TABLE IF EXISTS public.player_compensations
  ADD COLUMN IF NOT EXISTS food_amount bigint NOT NULL DEFAULT 0 CHECK (food_amount >= 0),
  ADD COLUMN IF NOT EXISTS iron_amount bigint NOT NULL DEFAULT 0 CHECK (iron_amount >= 0),
  ADD COLUMN IF NOT EXISTS oil_amount bigint NOT NULL DEFAULT 0 CHECK (oil_amount >= 0);

DO $$
BEGIN
  IF to_regclass('public.player_compensations') IS NOT NULL THEN
    ALTER TABLE public.player_compensations
      DROP CONSTRAINT IF EXISTS player_compensations_positive_reward;
    ALTER TABLE public.player_compensations
      ADD CONSTRAINT player_compensations_positive_reward
      CHECK (
        cash_amount > 0
        OR bullion_amount > 0
        OR food_amount > 0
        OR iron_amount > 0
        OR oil_amount > 0
      );
  END IF;
END
$$;

-- 2. Idempotent Opening Resource & Building Migration for Existing Players
DO $$
DECLARE
  v_owner_col text := 'user_id';
  v_rec record;
  v_eff_hq int;
BEGIN
  IF to_regclass('public.player_profiles') IS NULL THEN
    RETURN;
  END IF;

  UPDATE public.player_profiles p
  SET
    food = GREATEST(
      COALESCE(p.food, 5000),
      GREATEST(1, COALESCE(p.hq_level, 1))::bigint * 8000
    ),
    iron = GREATEST(
      COALESCE(p.iron, 1500),
      CASE
        WHEN GREATEST(1, COALESCE(p.hq_level, 1)) >= 3
        THEN GREATEST(1, COALESCE(p.hq_level, 1))::bigint * 4500
        ELSE 1500
      END
    ),
    oil = GREATEST(
      COALESCE(p.oil, 500),
      CASE
        WHEN GREATEST(1, COALESCE(p.hq_level, 1)) >= 6
        THEN GREATEST(1, COALESCE(p.hq_level, 1))::bigint * 2500
        ELSE 500
      END
    );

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
         VALUES ($1, ''grain_silo'', 1)
         ON CONFLICT DO NOTHING',
        v_owner_col
      ) USING v_rec.uid;

      IF v_eff_hq >= 3 THEN
        EXECUTE format(
          'INSERT INTO public.player_buildings (%I, building_key, level)
           VALUES ($1, ''iron_foundry'', 1)
           ON CONFLICT DO NOTHING',
          v_owner_col
        ) USING v_rec.uid;
      END IF;

      IF v_eff_hq >= 6 THEN
        EXECUTE format(
          'INSERT INTO public.player_buildings (%I, building_key, level)
           VALUES ($1, ''oil_extractor'', 1)
           ON CONFLICT DO NOTHING',
          v_owner_col
        ) USING v_rec.uid;
      END IF;
    END LOOP;
  END IF;
END
$$;

-- 3. Building Catalog Unlock Gates, Category Resolver, & Warehouse Safe Caps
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
    WHEN 'supermarket' THEN 1
    WHEN 'software_company' THEN 1
    WHEN 'shipping_company' THEN 1
    WHEN 'iron_foundry' THEN 3
    WHEN 'research_center' THEN 4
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

CREATE OR REPLACE FUNCTION public.compute_storage_safe_caps(
  p_storage_level int
)
RETURNS TABLE (
  safe_cash bigint,
  safe_food bigint,
  safe_iron bigint,
  safe_oil bigint
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_lvl int := GREATEST(0, COALESCE(p_storage_level, 0));
BEGIN
  IF v_lvl <= 0 THEN
    safe_cash := 15000;
    safe_food := 15000;
    safe_iron := 7500;
    safe_oil := 3500;
  ELSE
    safe_cash := 25000::bigint + (v_lvl::bigint * 20000::bigint);
    safe_food := 25000::bigint + (v_lvl::bigint * 20000::bigint);
    safe_iron := 12500::bigint + (v_lvl::bigint * 10000::bigint);
    safe_oil := 6000::bigint + (v_lvl::bigint * 5000::bigint);
  END IF;
  RETURN NEXT;
END;
$$;

-- 4. Multi-Resource Building Upgrade Quotes (Preserving Gear + Step 5.11 Science Bonuses)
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

  IF v_clean_key IN ('farm', 'food_factory', 'grain_silo', 'supermarket', 'hospital') THEN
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

-- 5. Start Building Upgrade & Construct Building (4-Resource Atomic Check & Deduction)
CREATE OR REPLACE FUNCTION public.start_building_upgrade(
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
  v_current_level int;
  v_required_hq int;
  v_active_count int := 0;
  v_parent_hq_level int := 1;
  v_quote record;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_ends_at timestamptz;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.complete_building_upgrades();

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

  v_owner_col := public.resolve_player_buildings_owner_col();

  EXECUTE format(
    'SELECT to_jsonb(b)
     FROM public.player_buildings b
     WHERE b.id = $1 AND b.%I = $2
     FOR UPDATE',
    v_owner_col
  ) INTO v_building_json USING p_building_id, v_user_id;

  IF v_building_json IS NULL THEN
    RAISE EXCEPTION 'Building not found or access denied';
  END IF;

  v_building_key := COALESCE(
    NULLIF(trim(COALESCE(v_building_json->>'building_key', '')), ''),
    'parent_hq'
  );
  v_current_level := GREATEST(
    1,
    LEAST(30, COALESCE(NULLIF(v_building_json->>'level', '')::int, 1))
  );

  IF v_current_level >= 30 THEN
    RAISE EXCEPTION 'MAX_LEVEL:Building already at max level 30';
  END IF;

  EXECUTE format(
    'SELECT COUNT(*)::int
     FROM public.player_buildings b
     WHERE b.%I = $1
       AND b.upgrade_ends_at IS NOT NULL
       AND b.upgrade_ends_at > $2',
    v_owner_col
  ) INTO v_active_count USING v_user_id, v_now;

  IF v_active_count > 0 THEN
    RAISE EXCEPTION 'QUEUE_BUSY:Build queue is currently busy';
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

  v_required_hq := GREATEST(
    v_current_level + 1,
    public.get_building_unlock_hq_level(v_building_key)
  );
  IF v_building_key <> 'parent_hq' AND v_required_hq > v_parent_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ level %', v_required_hq;
  END IF;

  SELECT *
  INTO v_quote
  FROM public.compute_building_upgrade_quote(v_building_key, v_current_level, v_user_id);

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile_json->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile_json->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile_json->>'oil', '')::bigint, 0);

  IF v_cash < v_quote.effective_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance for upgrade';
  END IF;
  IF v_food < v_quote.effective_food_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food balance for upgrade';
  END IF;
  IF v_iron < v_quote.effective_iron_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron balance for upgrade';
  END IF;
  IF v_oil < v_quote.effective_oil_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil balance for upgrade';
  END IF;

  v_ends_at := v_now + make_interval(secs => v_quote.effective_duration_seconds);

  UPDATE public.player_profiles
  SET
    cash = cash - v_quote.effective_cash_cost,
    food = food - v_quote.effective_food_cost,
    iron = iron - v_quote.effective_iron_cost,
    oil = oil - v_quote.effective_oil_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET is_upgrading = true,
         status = ''upgrading'',
         target_level = $1,
         upgrade_started_at = $2,
         upgrade_ends_at = $3,
         updated_at = $2
     WHERE id = $4 AND %I = $5',
    v_owner_col
  ) USING v_quote.target_level, v_now, v_ends_at, p_building_id, v_user_id;

  IF to_regclass('public.build_queue') IS NOT NULL THEN
    BEGIN
      DELETE FROM public.build_queue WHERE user_id = v_user_id;
    EXCEPTION
      WHEN undefined_column THEN
        NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'target_level', v_quote.target_level,
    'cash_spent', v_quote.effective_cash_cost,
    'food_spent', v_quote.effective_food_cost,
    'iron_spent', v_quote.effective_iron_cost,
    'oil_spent', v_quote.effective_oil_cost,
    'base_cash_cost', v_quote.base_cash_cost,
    'duration_seconds', v_quote.effective_duration_seconds,
    'base_duration_seconds', v_quote.base_duration_seconds,
    'build_speed_bonus_bps', v_quote.build_speed_bonus_bps,
    'cost_reduction_bps', v_quote.cost_reduction_bps,
    'upgrade_started_at', v_now,
    'upgrade_ends_at', v_ends_at,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_building_upgrade', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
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
  v_clean_key text := lower(trim(COALESCE(p_building_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_owner_col text;
  v_profile_json jsonb;
  v_existing_count int := 0;
  v_parent_hq_level int := 1;
  v_required_hq int;
  v_quote record;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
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

  v_owner_col := public.resolve_player_buildings_owner_col();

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
  v_food := COALESCE(NULLIF(v_profile_json->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile_json->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile_json->>'oil', '')::bigint, 0);

  IF v_cash < v_quote.effective_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance to construct %', v_clean_key;
  END IF;
  IF v_food < v_quote.effective_food_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food balance to construct %', v_clean_key;
  END IF;
  IF v_iron < v_quote.effective_iron_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron balance to construct %', v_clean_key;
  END IF;
  IF v_oil < v_quote.effective_oil_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil balance to construct %', v_clean_key;
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash - v_quote.effective_cash_cost,
    food = food - v_quote.effective_food_cost,
    iron = iron - v_quote.effective_iron_cost,
    oil = oil - v_quote.effective_oil_cost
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
    'food_spent', v_quote.effective_food_cost,
    'iron_spent', v_quote.effective_iron_cost,
    'oil_spent', v_quote.effective_oil_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'construct_player_building', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 6. Operating Metrics & Multi-Resource Building Income Collection (Preserving Step 5.11 Science)
DROP FUNCTION IF EXISTS public.compute_building_operating_metrics(text, int, int, boolean, int, int, int, timestamptz, timestamptz, int);
CREATE OR REPLACE FUNCTION public.compute_building_operating_metrics(
  p_building_key text,
  p_level int,
  p_workers int,
  p_franchise boolean,
  p_hr_level int,
  p_storage_level int,
  p_supply_seconds int,
  p_last_collected_at timestamptz,
  p_now timestamptz DEFAULT now(),
  p_mine_discount_bps int DEFAULT 0
)
RETURNS TABLE (
  is_revenue_building boolean,
  max_workers int,
  effective_workers int,
  worker_multiplier numeric,
  storage_cap_seconds int,
  gross_revenue_per_hour bigint,
  cogs_per_hour bigint,
  wages_per_hour bigint,
  net_profit_per_hour bigint,
  supply_cost_per_hour bigint,
  next_worker_hire_cost bigint,
  franchise_eligible boolean,
  franchise_cost_cash bigint,
  payable_seconds int,
  accrued_cash bigint,
  remaining_supply_after_sync int,
  output_resource text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := lower(trim(COALESCE(p_building_key, '')));
  v_cfg public.economy_building_configs%ROWTYPE;
  v_glob public.economy_global_config%ROWTYPE;
  v_level int := GREATEST(1, LEAST(30, COALESCE(p_level, 1)));
  v_hr int := GREATEST(0, COALESCE(p_hr_level, 0));
  v_storage int := GREATEST(0, COALESCE(p_storage_level, 0));
  v_now timestamptz := COALESCE(p_now, now());
  v_storage_hours int;
  v_level_mult numeric;
  v_eff_unit_price numeric;
  v_eff_units numeric;
  v_elapsed_seconds int;
  v_clamped_discount_bps int;
  v_is_passive_res boolean := false;
BEGIN
  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;
  SELECT * INTO v_cfg
  FROM public.economy_building_configs c
  WHERE c.building_key = v_clean_key AND c.enabled = true;

  IF NOT FOUND THEN
    is_revenue_building := false;
    max_workers := 0;
    effective_workers := 0;
    worker_multiplier := 1.0;
    storage_cap_seconds := 0;
    gross_revenue_per_hour := 0;
    cogs_per_hour := 0;
    wages_per_hour := 0;
    net_profit_per_hour := 0;
    supply_cost_per_hour := 0;
    next_worker_hire_cost := 0;
    franchise_eligible := false;
    franchise_cost_cash := 0;
    payable_seconds := 0;
    accrued_cash := 0;
    remaining_supply_after_sync := GREATEST(0, COALESCE(p_supply_seconds, 0));
    output_resource := 'cash';
    RETURN NEXT;
    RETURN;
  END IF;

  output_resource := COALESCE(NULLIF(trim(v_cfg.output_resource), ''), 'cash');
  v_is_passive_res := (output_resource <> 'cash');

  is_revenue_building := true;
  v_storage_hours := LEAST(
    v_glob.max_storage_hours,
    FLOOR(v_glob.base_storage_hours::numeric + (v_storage::numeric * v_glob.storage_hours_per_level))::int
  );
  storage_cap_seconds := GREATEST(3600, v_storage_hours * 3600);

  max_workers := LEAST(
    v_glob.worker_max_cap,
    GREATEST(
      v_glob.worker_base_cap_lv1,
      FLOOR(
        v_glob.worker_base_cap_lv1::numeric
        + ((v_level - 1)::numeric * v_glob.worker_cap_per_building_level)
        + (v_hr::numeric * v_glob.worker_cap_per_hr_level)
      )::int
    )
  );
  effective_workers := LEAST(max_workers, GREATEST(0, COALESCE(p_workers, 0)));

  IF effective_workers <= 0 THEN
    worker_multiplier := 1.0::numeric;
  ELSE
    worker_multiplier := 1.0::numeric + (v_glob.worker_max_multiplier - 1.0::numeric) * (
      (POWER(v_glob.worker_curve_base, effective_workers) - 1.0::numeric)
      / NULLIF(POWER(v_glob.worker_curve_base, v_glob.worker_max_cap) - 1.0::numeric, 0)
    );
  END IF;

  v_level_mult := POWER(v_glob.level_profit_growth_rate, v_level - 1);
  v_eff_unit_price := v_cfg.unit_price_cash::numeric * (
    1.0::numeric + CASE
      WHEN COALESCE(p_franchise, false) AND v_cfg.franchise_eligible
      THEN v_glob.franchise_price_bonus_bps::numeric / 10000.0::numeric
      ELSE 0.0::numeric
    END
  );

  v_eff_units := v_cfg.base_demand_per_hour::numeric * v_level_mult * worker_multiplier;
  gross_revenue_per_hour := ROUND(v_eff_units * v_eff_unit_price)::bigint;
  cogs_per_hour := ROUND(v_eff_units * v_cfg.unit_cogs_cash::numeric)::bigint;
  wages_per_hour := ROUND(
    effective_workers::numeric
    * v_cfg.worker_wage_per_hour::numeric
    * (1.0::numeric + 0.08::numeric * (v_level - 1)::numeric)
  )::bigint;
  net_profit_per_hour := GREATEST(1::bigint, gross_revenue_per_hour - cogs_per_hour - wages_per_hour);

  v_clamped_discount_bps := LEAST(
    GREATEST(0, v_glob.world_mine_supply_discount_bps),
    GREATEST(0, COALESCE(p_mine_discount_bps, 0))
  );
  supply_cost_per_hour := GREATEST(
    1::bigint,
    ROUND(
      v_cfg.supply_cost_per_hour_base::numeric
      * (1.0::numeric + v_glob.supply_level_cost_step * (v_level - 1)::numeric)
      * (1.0::numeric - (v_clamped_discount_bps::numeric / 10000.0::numeric))
    )::bigint
  );

  IF effective_workers >= max_workers THEN
    next_worker_hire_cost := 0;
  ELSE
    next_worker_hire_cost := ROUND(
      v_cfg.worker_hire_cost_cash::numeric
      * POWER(v_glob.worker_hire_cost_growth, effective_workers)
    )::bigint;
  END IF;

  franchise_eligible := v_cfg.franchise_eligible;
  franchise_cost_cash := v_cfg.franchise_unlock_cost_cash;

  v_elapsed_seconds := GREATEST(
    0,
    FLOOR(EXTRACT(EPOCH FROM (v_now - COALESCE(p_last_collected_at, v_now))))::int
  );

  IF v_is_passive_res THEN
    payable_seconds := LEAST(v_elapsed_seconds, storage_cap_seconds);
    remaining_supply_after_sync := storage_cap_seconds;
  ELSE
    payable_seconds := LEAST(
      v_elapsed_seconds,
      GREATEST(0, COALESCE(p_supply_seconds, 0)),
      storage_cap_seconds
    );
    remaining_supply_after_sync := GREATEST(0, COALESCE(p_supply_seconds, 0) - payable_seconds);
  END IF;

  accrued_cash := FLOOR((net_profit_per_hour::numeric * payable_seconds::numeric) / 3600.0::numeric)::bigint;

  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public.collect_building_income(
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
  v_level int;
  v_workers int;
  v_supply_secs int;
  v_last_collected timestamptz;
  v_franchise boolean;
  v_hr_level int := 0;
  v_storage_level int := 0;
  v_mine_discount_bps int := 0;
  v_metrics record;
  v_sci jsonb;
  v_rev_bonus_bps int := 0;
  v_final_amt bigint := 0;
  v_col_cash bigint := 0;
  v_col_food bigint := 0;
  v_col_iron bigint := 0;
  v_col_oil bigint := 0;
  v_res_type text := 'cash';
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT to_jsonb(b) FROM public.player_buildings b WHERE b.id = $1 AND b.%I = $2 FOR UPDATE',
    v_owner_col
  ) INTO v_building_json USING p_building_id, v_user_id;
  IF v_building_json IS NULL THEN RAISE EXCEPTION 'Building not found or access denied'; END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', '')));
  v_level := COALESCE(NULLIF(v_building_json->>'level', '')::int, 1);
  v_workers := COALESCE(NULLIF(v_building_json->>'workers_count', '')::int, 0);
  v_supply_secs := COALESCE(NULLIF(v_building_json->>'supply_seconds_remaining', '')::int, 0);
  v_last_collected := COALESCE(NULLIF(v_building_json->>'last_collected_at', '')::timestamptz, v_now);
  v_franchise := COALESCE(NULLIF(v_building_json->>'franchise_unlocked', '')::boolean, false);

  EXECUTE format(
    'SELECT
       COALESCE(MAX(CASE WHEN building_key = ''hr_office'' THEN level END), 0)::int,
       COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_hr_level, v_storage_level USING v_user_id;

  v_mine_discount_bps := public.get_player_world_mine_discount_bps(v_user_id);

  SELECT * INTO v_metrics
  FROM public.compute_building_operating_metrics(
    v_building_key, v_level, v_workers, v_franchise,
    v_hr_level, v_storage_level, v_supply_secs, v_last_collected,
    v_now, v_mine_discount_bps
  );

  IF NOT v_metrics.is_revenue_building THEN
    RAISE EXCEPTION 'NOT_REVENUE_BUILDING:This building has no operating revenue stream';
  END IF;
  IF v_metrics.accrued_cash <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_COLLECT:No earnings ready to collect yet';
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_rev_bonus_bps := COALESCE(NULLIF(v_sci->>'eco_city_revenue_bps', '')::int, 0)
      + COALESCE(NULLIF(v_sci->>'eco_empire_treasury_bps', '')::int, 0);
  END IF;

  v_final_amt := ROUND(v_metrics.accrued_cash::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;
  v_res_type := COALESCE(v_metrics.output_resource, 'cash');

  IF v_res_type = 'food' THEN
    v_col_food := v_final_amt;
  ELSIF v_res_type = 'iron' THEN
    v_col_iron := v_final_amt;
  ELSIF v_res_type = 'oil' THEN
    v_col_oil := v_final_amt;
  ELSE
    v_col_cash := v_final_amt;
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash + v_col_cash,
    food = food + v_col_food,
    iron = iron + v_col_iron,
    oil = oil + v_col_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET supply_seconds_remaining = $1, last_collected_at = $2, updated_at = $2
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_metrics.remaining_supply_after_sync, v_now, p_building_id, v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'output_resource', v_res_type,
    'collected_cash', v_col_cash,
    'collected_food', v_col_food,
    'collected_iron', v_col_iron,
    'collected_oil', v_col_oil,
    'supply_seconds_remaining', v_metrics.remaining_supply_after_sync,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'collect_building_income', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.collect_all_buildings_income(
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
  v_hr_level int := 0;
  v_storage_level int := 0;
  v_mine_discount_bps int := 0;
  v_col_cash bigint := 0;
  v_col_food bigint := 0;
  v_col_iron bigint := 0;
  v_col_oil bigint := 0;
  v_buildings_collected int := 0;
  v_sci jsonb;
  v_rev_bonus_bps int := 0;
  v_row record;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT
       COALESCE(MAX(CASE WHEN building_key = ''hr_office'' THEN level END), 0)::int,
       COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_hr_level, v_storage_level USING v_user_id;

  v_mine_discount_bps := public.get_player_world_mine_discount_bps(v_user_id);

  FOR v_row IN EXECUTE format(
    'SELECT b.id, b.building_key, b.level, b.workers_count,
            b.supply_seconds_remaining, b.last_collected_at, b.franchise_unlocked
     FROM public.player_buildings b
     INNER JOIN public.economy_building_configs cfg
       ON cfg.building_key = lower(trim(b.building_key)) AND cfg.enabled = true
     WHERE b.%I = $1
     ORDER BY b.building_key ASC
     FOR UPDATE OF b',
    v_owner_col
  ) USING v_user_id LOOP
    DECLARE
      v_m record;
    BEGIN
      SELECT * INTO v_m
      FROM public.compute_building_operating_metrics(
        v_row.building_key, v_row.level, v_row.workers_count,
        v_row.franchise_unlocked, v_hr_level, v_storage_level,
        v_row.supply_seconds_remaining, v_row.last_collected_at,
        v_now, v_mine_discount_bps
      );

      IF v_m.is_revenue_building AND (v_m.accrued_cash > 0 OR v_row.supply_seconds_remaining <= 0) THEN
        IF v_m.accrued_cash > 0 THEN
          IF v_m.output_resource = 'food' THEN
            v_col_food := v_col_food + v_m.accrued_cash;
          ELSIF v_m.output_resource = 'iron' THEN
            v_col_iron := v_col_iron + v_m.accrued_cash;
          ELSIF v_m.output_resource = 'oil' THEN
            v_col_oil := v_col_oil + v_m.accrued_cash;
          ELSE
            v_col_cash := v_col_cash + v_m.accrued_cash;
          END IF;
          v_buildings_collected := v_buildings_collected + 1;
        END IF;

        UPDATE public.player_buildings
        SET supply_seconds_remaining = v_m.remaining_supply_after_sync,
            last_collected_at = v_now,
            updated_at = v_now
        WHERE id = v_row.id;
      END IF;
    END;
  END LOOP;

  IF (v_col_cash + v_col_food + v_col_iron + v_col_oil) <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_COLLECT:No earnings ready to collect yet';
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_rev_bonus_bps := COALESCE(NULLIF(v_sci->>'eco_city_revenue_bps', '')::int, 0)
      + COALESCE(NULLIF(v_sci->>'eco_empire_treasury_bps', '')::int, 0);
  END IF;

  IF v_rev_bonus_bps > 0 THEN
    v_col_cash := ROUND(v_col_cash::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;
    v_col_food := ROUND(v_col_food::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;
    v_col_iron := ROUND(v_col_iron::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;
    v_col_oil := ROUND(v_col_oil::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash + v_col_cash,
    food = food + v_col_food,
    iron = iron + v_col_iron,
    oil = oil + v_col_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'collected_cash', v_col_cash,
    'collected_food', v_col_food,
    'collected_iron', v_col_iron,
    'collected_oil', v_col_oil,
    'buildings_collected', v_buildings_collected,
    'buildings_collected_count', v_buildings_collected,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'collect_all_buildings_income', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.hire_building_workers(
  p_building_id uuid,
  p_count int DEFAULT 1,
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
  v_level int;
  v_workers int;
  v_supply_secs int;
  v_last_collected timestamptz;
  v_franchise boolean;
  v_hr_level int := 0;
  v_storage_level int := 0;
  v_mine_discount_bps int := 0;
  v_glob public.economy_global_config%ROWTYPE;
  v_cfg public.economy_building_configs%ROWTYPE;
  v_metrics record;
  v_to_hire int := GREATEST(1, COALESCE(p_count, 1));
  v_i int;
  v_total_hire_cost bigint := 0;
  v_cash bigint := 0;
  v_settled_amt bigint := 0;
  v_add_cash bigint := 0;
  v_add_food bigint := 0;
  v_add_iron bigint := 0;
  v_add_oil bigint := 0;
  v_new_workers int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;
  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format('SELECT to_jsonb(b) FROM public.player_buildings b WHERE b.id = $1 AND b.%I = $2 FOR UPDATE', v_owner_col) INTO v_building_json USING p_building_id, v_user_id;
  IF v_building_json IS NULL THEN RAISE EXCEPTION 'Building not found or access denied'; END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', '')));
  v_level := COALESCE(NULLIF(v_building_json->>'level', '')::int, 1);
  v_workers := COALESCE(NULLIF(v_building_json->>'workers_count', '')::int, 0);
  v_supply_secs := COALESCE(NULLIF(v_building_json->>'supply_seconds_remaining', '')::int, 0);
  v_last_collected := COALESCE(NULLIF(v_building_json->>'last_collected_at', '')::timestamptz, v_now);
  v_franchise := COALESCE(NULLIF(v_building_json->>'franchise_unlocked', '')::boolean, false);

  SELECT * INTO v_cfg FROM public.economy_building_configs WHERE building_key = v_building_key AND enabled = true;
  IF NOT FOUND THEN RAISE EXCEPTION 'NOT_REVENUE_BUILDING:This building cannot hire operating workers'; END IF;

  EXECUTE format(
    'SELECT COALESCE(MAX(CASE WHEN building_key = ''hr_office'' THEN level END), 0)::int,
            COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_hr_level, v_storage_level USING v_user_id;

  v_mine_discount_bps := public.get_player_world_mine_discount_bps(v_user_id);

  SELECT * INTO v_metrics
  FROM public.compute_building_operating_metrics(
    v_building_key, v_level, v_workers, v_franchise,
    v_hr_level, v_storage_level, v_supply_secs, v_last_collected, v_now, v_mine_discount_bps
  );

  IF v_workers >= v_metrics.max_workers THEN
    RAISE EXCEPTION 'MAX_WORKERS_REACHED:Workers already at max cap %', v_metrics.max_workers;
  END IF;

  v_to_hire := LEAST(v_to_hire, v_metrics.max_workers - v_workers);
  FOR v_i IN 0..(v_to_hire - 1) LOOP
    v_total_hire_cost := v_total_hire_cost + ROUND(v_cfg.worker_hire_cost_cash::numeric * POWER(v_glob.worker_hire_cost_growth, v_workers + v_i))::bigint;
  END LOOP;

  v_settled_amt := GREATEST(0::bigint, COALESCE(v_metrics.accrued_cash, 0::bigint));
  IF v_metrics.output_resource = 'food' THEN
    v_add_food := v_settled_amt;
  ELSIF v_metrics.output_resource = 'iron' THEN
    v_add_iron := v_settled_amt;
  ELSIF v_metrics.output_resource = 'oil' THEN
    v_add_oil := v_settled_amt;
  ELSE
    v_add_cash := v_settled_amt;
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0) + v_add_cash;
  IF v_cash < v_total_hire_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance to hire workers';
  END IF;

  v_new_workers := v_workers + v_to_hire;

  UPDATE public.player_profiles
  SET
    cash = cash + v_add_cash - v_total_hire_cost,
    food = food + v_add_food,
    iron = iron + v_add_iron,
    oil = oil + v_add_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET workers_count = $1, supply_seconds_remaining = $2, last_collected_at = $3, updated_at = $3
     WHERE id = $4 AND %I = $5',
    v_owner_col
  ) USING v_new_workers, v_metrics.remaining_supply_after_sync, v_now, p_building_id, v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'hired_count', v_to_hire,
    'workers_count', v_new_workers,
    'cash_spent', v_total_hire_cost,
    'collected_cash', v_add_cash,
    'collected_food', v_add_food,
    'collected_iron', v_add_iron,
    'collected_oil', v_add_oil,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'hire_building_workers', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.restock_building_supply(
  p_building_id uuid,
  p_hours int DEFAULT 6,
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
  v_level int;
  v_workers int;
  v_supply_secs int;
  v_last_collected timestamptz;
  v_franchise boolean;
  v_hr_level int := 0;
  v_storage_level int := 0;
  v_mine_discount_bps int := 0;
  v_metrics record;
  v_missing_secs int := 0;
  v_add_secs int := 0;
  v_restock_cost bigint := 0;
  v_settled_cash bigint := 0;
  v_cash bigint := 0;
  v_new_supply_secs int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format('SELECT to_jsonb(b) FROM public.player_buildings b WHERE b.id = $1 AND b.%I = $2 FOR UPDATE', v_owner_col) INTO v_building_json USING p_building_id, v_user_id;
  IF v_building_json IS NULL THEN RAISE EXCEPTION 'Building not found or access denied'; END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', '')));
  v_level := COALESCE(NULLIF(v_building_json->>'level', '')::int, 1);
  v_workers := COALESCE(NULLIF(v_building_json->>'workers_count', '')::int, 0);
  v_supply_secs := COALESCE(NULLIF(v_building_json->>'supply_seconds_remaining', '')::int, 0);
  v_last_collected := COALESCE(NULLIF(v_building_json->>'last_collected_at', '')::timestamptz, v_now);
  v_franchise := COALESCE(NULLIF(v_building_json->>'franchise_unlocked', '')::boolean, false);

  EXECUTE format(
    'SELECT COALESCE(MAX(CASE WHEN building_key = ''hr_office'' THEN level END), 0)::int,
            COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_hr_level, v_storage_level USING v_user_id;

  v_mine_discount_bps := public.get_player_world_mine_discount_bps(v_user_id);

  SELECT * INTO v_metrics
  FROM public.compute_building_operating_metrics(
    v_building_key, v_level, v_workers, v_franchise,
    v_hr_level, v_storage_level, v_supply_secs, v_last_collected, v_now, v_mine_discount_bps
  );

  IF NOT v_metrics.is_revenue_building THEN
    RAISE EXCEPTION 'NOT_REVENUE_BUILDING:This building does not use supply';
  END IF;
  IF v_metrics.output_resource <> 'cash' THEN
    RAISE EXCEPTION 'SUPPLY_FULL:Resource production buildings run passively without manual cash restock';
  END IF;

  v_missing_secs := GREATEST(0, v_metrics.storage_cap_seconds - v_metrics.remaining_supply_after_sync);
  IF v_missing_secs <= 0 THEN
    RAISE EXCEPTION 'SUPPLY_FULL:Building supply tank is already full';
  END IF;

  IF COALESCE(p_hours, 6) <= 0 THEN
    v_add_secs := v_missing_secs;
  ELSE
    v_add_secs := LEAST(v_missing_secs, p_hours * 3600);
  END IF;

  v_restock_cost := GREATEST(1::bigint, ROUND((v_metrics.supply_cost_per_hour::numeric * v_add_secs::numeric) / 3600.0::numeric)::bigint);
  v_settled_cash := GREATEST(0::bigint, COALESCE(v_metrics.accrued_cash, 0::bigint));
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0) + v_settled_cash;
  IF v_cash < v_restock_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance for supply restock';
  END IF;

  v_new_supply_secs := v_metrics.remaining_supply_after_sync + v_add_secs;

  UPDATE public.player_profiles
  SET cash = cash + v_settled_cash - v_restock_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET supply_seconds_remaining = $1, last_collected_at = $2, updated_at = $2
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_new_supply_secs, v_now, p_building_id, v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'added_supply_seconds', v_add_secs,
    'supply_seconds_remaining', v_new_supply_secs,
    'cash_spent', v_restock_cost,
    'collected_cash', v_settled_cash,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'restock_building_supply', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 7. Instant Resource Exchange RPC (15% Market Spread)
CREATE OR REPLACE FUNCTION public.exchange_resource(
  p_direction text,
  p_resource_type text,
  p_amount bigint,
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
  v_dir text := lower(trim(COALESCE(p_direction, '')));
  v_res text := lower(trim(COALESCE(p_resource_type, '')));
  v_amt bigint := COALESCE(p_amount, 0);
  v_existing jsonb;
  v_profile jsonb;
  v_base_rate bigint;
  v_cash_delta bigint;
  v_cur_cash bigint;
  v_cur_res bigint;
  v_updated public.player_profiles%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_dir NOT IN ('buy', 'sell') THEN RAISE EXCEPTION 'INVALID_DIRECTION:Direction must be buy or sell'; END IF;
  IF v_res NOT IN ('food', 'iron', 'oil') THEN RAISE EXCEPTION 'INVALID_RESOURCE_TYPE:Unsupported resource %', v_res; END IF;
  IF v_amt < 1 OR v_amt > 50000000 THEN RAISE EXCEPTION 'INVALID_AMOUNT:Amount must be between 1 and 50000000'; END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_base_rate := CASE v_res
    WHEN 'food' THEN 1
    WHEN 'iron' THEN 2
    ELSE 4
  END;

  v_cur_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_cur_res := COALESCE(NULLIF(v_profile->>v_res, '')::bigint, 0);

  IF v_dir = 'buy' THEN
    v_cash_delta := CEIL(v_amt::numeric * v_base_rate::numeric * 1.15::numeric)::bigint;
    IF v_cur_cash < v_cash_delta THEN
      RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for resource exchange';
    END IF;

    UPDATE public.player_profiles
    SET
      cash = cash - v_cash_delta,
      food = food + CASE WHEN v_res = 'food' THEN v_amt ELSE 0 END,
      iron = iron + CASE WHEN v_res = 'iron' THEN v_amt ELSE 0 END,
      oil = oil + CASE WHEN v_res = 'oil' THEN v_amt ELSE 0 END
    WHERE id = v_user_id OR user_id = v_user_id
    RETURNING * INTO v_updated;
  ELSE
    IF v_cur_res < v_amt THEN
      RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient % balance for sale', v_res;
    END IF;

    v_cash_delta := GREATEST(1::bigint, FLOOR(v_amt::numeric * v_base_rate::numeric * 0.85::numeric)::bigint);
    UPDATE public.player_profiles
    SET
      cash = cash + v_cash_delta,
      food = food - CASE WHEN v_res = 'food' THEN v_amt ELSE 0 END,
      iron = iron - CASE WHEN v_res = 'iron' THEN v_amt ELSE 0 END,
      oil = oil - CASE WHEN v_res = 'oil' THEN v_amt ELSE 0 END
    WHERE id = v_user_id OR user_id = v_user_id
    RETURNING * INTO v_updated;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'direction', v_dir,
    'resource_type', v_res,
    'amount', v_amt,
    'cash_delta', v_cash_delta,
    'profile', to_jsonb(v_updated),
    'server_now_utc', v_now
  );

  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'exchange_resource', v_result)
  ON CONFLICT (idempotency_key) DO NOTHING;

  RETURN v_result;
END;
$$;

-- 8. Multi-Resource Troops, Healing, & Defense
DROP FUNCTION IF EXISTS public.compute_unit_tier_stats(text, int);
CREATE OR REPLACE FUNCTION public.compute_unit_tier_stats(
  p_unit_type text,
  p_tier int
)
RETURNS TABLE (
  required_hq_level int,
  attack int,
  defense int,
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
      defense := ROUND(18 * v_mult)::int;
      load_capacity := ROUND(30 * v_mult)::int;
      power := 12 * v_tier;
      train_cash_cost := ROUND(90 * v_cost_mult)::int;
      train_seconds := 10 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(80 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(55 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(16 * v_cost_mult)::int ELSE 0 END;
    WHEN 'hackers' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(20 * v_mult)::int;
      defense := ROUND(12 * v_mult)::int;
      load_capacity := ROUND(20 * v_mult)::int;
      power := 13 * v_tier;
      train_cash_cost := ROUND(110 * v_cost_mult)::int;
      train_seconds := 12 + v_tier * 9;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(45 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(25 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(38 * v_cost_mult)::int ELSE 0 END;
    WHEN 'media' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(17 * v_mult)::int;
      defense := ROUND(15 * v_mult)::int;
      load_capacity := ROUND(25 * v_mult)::int;
      power := 12 * v_tier;
      train_cash_cost := ROUND(100 * v_cost_mult)::int;
      train_seconds := 11 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(70 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(30 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(18 * v_cost_mult)::int ELSE 0 END;
    WHEN 'cargo' THEN
      v_cost_mult := POWER(1.30::numeric, v_tier - 1);
      attack := ROUND(5 * v_mult)::int;
      defense := ROUND(10 * v_mult)::int;
      load_capacity := ROUND(280 * v_mult)::int;
      power := 8 * v_tier;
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_existing_idem jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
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

  SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_effective_hq < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ Lv.% for T%', v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;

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

  INSERT INTO public.player_units (user_id, unit_type, tier) VALUES (v_user_id, v_clean_type, p_tier) ON CONFLICT (user_id, unit_type, tier) DO NOTHING;
  SELECT * INTO v_unit FROM public.player_units u WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units SET ready_count = ready_count + training_count, training_count = 0, training_ends_at = NULL WHERE id = v_unit.id;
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
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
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

CREATE OR REPLACE FUNCTION public.upgrade_defense_structure(
  p_structure_key text,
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
  v_clean_key text := lower(trim(COALESCE(p_structure_key, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_defense public.player_city_defenses%ROWTYPE;
  v_current_lvl int;
  v_next_lvl int;
  v_base_cost int;
  v_cash_cost bigint;
  v_food_cost bigint;
  v_iron_cost bigint;
  v_oil_cost bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_key NOT IN ('security_wall', 'emergency_center', 'vault', 'hideout') THEN
    RAISE EXCEPTION 'Invalid defense structure key';
  END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  v_defense := public.ensure_defense_row(v_user_id);
  SELECT * INTO v_defense FROM public.player_city_defenses WHERE user_id = v_user_id FOR UPDATE;

  SELECT COALESCE(MAX(b.level), 1)
  INTO v_building_hq
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';

  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);

  CASE v_clean_key
    WHEN 'security_wall' THEN v_current_lvl := v_defense.wall_level; v_base_cost := 600;
    WHEN 'emergency_center' THEN v_current_lvl := v_defense.emergency_center_level; v_base_cost := 500;
    WHEN 'vault' THEN v_current_lvl := v_defense.vault_level; v_base_cost := 550;
    WHEN 'hideout' THEN v_current_lvl := v_defense.hideout_level; v_base_cost := 450;
  END CASE;

  IF v_current_lvl >= 30 THEN RAISE EXCEPTION 'Structure already at max level 30'; END IF;
  v_next_lvl := v_current_lvl + 1;
  IF v_next_lvl > v_effective_hq THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Cannot exceed Parent HQ level %', v_effective_hq;
  END IF;

  v_cash_cost := ROUND(v_base_cost * POWER(1.34::numeric, v_current_lvl - 1))::bigint;
  v_food_cost := ROUND(v_cash_cost::numeric * 0.25::numeric)::bigint;
  v_iron_cost := CASE WHEN v_next_lvl >= 3 THEN ROUND(v_cash_cost::numeric * 0.45::numeric)::bigint ELSE 0 END;
  v_oil_cost := CASE WHEN v_next_lvl >= 6 THEN ROUND(v_cash_cost::numeric * 0.18::numeric)::bigint ELSE 0 END;

  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for upgrade';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0) < v_food_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for defense upgrade';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0) < v_iron_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for defense upgrade';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0) < v_oil_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for defense upgrade';
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash - v_cash_cost,
    food = food - v_food_cost,
    iron = iron - v_iron_cost,
    oil = oil - v_oil_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  IF v_clean_key = 'security_wall' THEN
    UPDATE public.player_city_defenses
    SET wall_level = wall_level + 1, wall_hp = 1200 + (wall_level + 1) * 800, updated_at = v_now
    WHERE user_id = v_user_id RETURNING * INTO v_defense;
  ELSIF v_clean_key = 'emergency_center' THEN
    UPDATE public.player_city_defenses
    SET emergency_center_level = emergency_center_level + 1, updated_at = v_now
    WHERE user_id = v_user_id RETURNING * INTO v_defense;
  ELSIF v_clean_key = 'vault' THEN
    UPDATE public.player_city_defenses
    SET vault_level = vault_level + 1, updated_at = v_now
    WHERE user_id = v_user_id RETURNING * INTO v_defense;
  ELSE
    UPDATE public.player_city_defenses
    SET hideout_level = hideout_level + 1, updated_at = v_now
    WHERE user_id = v_user_id RETURNING * INTO v_defense;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'defense', to_jsonb(v_defense),
    'cash_spent', v_cash_cost,
    'food_spent', v_food_cost,
    'iron_spent', v_iron_cost,
    'oil_spent', v_oil_cost
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'upgrade_defense_structure', v_result);
  RETURN v_result;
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
  v_clean_type text := lower(trim(COALESCE(p_trap_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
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

  v_trap_cap := 50 + v_defense.wall_level * 40;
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
  SET
    cash = cash - v_cash_cost,
    food = food - v_food_cost,
    iron = iron - v_iron_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_city_defenses
  SET
    legal_traps = legal_traps + CASE WHEN v_clean_type = 'legal_trap' THEN p_quantity ELSE 0 END,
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

-- 9. Science Center Multi-Resource Costs & 50% Refund Across All 4 Resources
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
  UPDATE public.player_science_research
  SET level = LEAST(10, level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = p_now
  WHERE user_id = p_user_id
    AND upgrading_ends_at IS NOT NULL
    AND upgrading_ends_at <= p_now;
  GET DIAGNOSTICS v_completed = ROW_COUNT;

  IF v_completed > 0 THEN
    PERFORM public.recalculate_player_power_score(p_user_id);
  END IF;
  RETURN v_completed;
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
    WHEN 'economy' THEN v_w_food := 0.25; v_w_iron := 0.35; v_w_oil := 0.12;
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
  SET level = LEAST(10, level + 1),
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

CREATE OR REPLACE FUNCTION public.cancel_science_research(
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
  v_prog public.player_science_research%ROWTYPE;
  v_ref_cash bigint := 0;
  v_ref_food bigint := 0;
  v_ref_iron bigint := 0;
  v_ref_oil bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF NOT FOUND OR v_prog.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to cancel';
  END IF;

  v_ref_cash := GREATEST(0, FLOOR(v_prog.upgrading_cost_cash::numeric * 0.5)::bigint);
  v_ref_food := GREATEST(0, FLOOR(v_prog.upgrading_cost_food::numeric * 0.5)::bigint);
  v_ref_iron := GREATEST(0, FLOOR(v_prog.upgrading_cost_iron::numeric * 0.5)::bigint);
  v_ref_oil := GREATEST(0, FLOOR(v_prog.upgrading_cost_oil::numeric * 0.5)::bigint);

  IF (v_ref_cash + v_ref_food + v_ref_iron + v_ref_oil) > 0 THEN
    UPDATE public.player_profiles
    SET
      cash = cash + v_ref_cash,
      food = food + v_ref_food,
      iron = iron + v_ref_iron,
      oil = oil + v_ref_oil
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_science_research
  SET upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  v_result := public._science_build_payload(v_user_id, v_now) || jsonb_build_object(
    'refunded_cash', v_ref_cash,
    'refunded_food', v_ref_food,
    'refunded_iron', v_ref_iron,
    'refunded_oil', v_ref_oil,
    'tech_key', v_clean
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'cancel_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 10. Multi-Resource March Resolution (World Gather + PvP Storage-Protected Plunder + Recon Intel)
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
  v_def_sci jsonb;
  v_att_power numeric := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_dominant_type text := 'guards';
  v_def_stack record;
  v_trap_power numeric := 0;
  v_traps_triggered int := 0;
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
  v_total_att_losses int := 0;
  v_total_def_losses int := 0;
  v_hosp_cap int := 0;
  v_hosp_bps int := 0;
  v_wounded_add int;
  v_resolved_count int := 0;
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
    v_att_power := 0;
    v_att_load := 0;
    v_total_att_losses := 0;
    v_total_def_losses := 0;
    v_traps_triggered := 0;
    v_loot_cash := 0;
    v_loot_food := 0;
    v_loot_iron := 0;
    v_loot_oil := 0;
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
      v_cnt := (v_entry->>'count')::int;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0)::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (
        (v_st.attack * v_cnt)::numeric * (
          1.0 + (
            COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
            + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
          )::numeric / 10000.0
        )
      );
    END LOOP;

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

    IF v_march.march_type = 'gather' THEN
      v_gather_amt := LEAST(v_att_load, GREATEST(0, COALESCE(v_target.resource_remaining, 0)));
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gather_amt),
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF v_target.tile_type = 'farmland' THEN
        v_loot_food := v_gather_amt;
      ELSIF v_target.tile_type = 'mineral_mine' THEN
        v_loot_iron := v_gather_amt;
      ELSIF v_target.tile_type = 'oil_well' THEN
        v_loot_oil := v_gather_amt;
      ELSE
        v_loot_cash := v_gather_amt;
      END IF;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil
      )
      VALUES (
        v_march.owner_user_id, 'gather',
        'تقرير استخراج موارد: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'gathered',
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil
      );

      UPDATE public.world_marches
      SET status = 'returning',
          loot_cash = v_loot_cash,
          loot_food = v_loot_food,
          loot_iron = v_loot_iron,
          loot_oil = v_loot_oil
      WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Combat march ('attack' or 'rally')
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id FOR UPDATE;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      SELECT * INTO v_def_defense FROM public.player_city_defenses WHERE user_id = v_target.owner_user_id FOR UPDATE;
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;

      SELECT COALESCE((
        SELECT u.unit_type
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        ORDER BY u.ready_count DESC
        LIMIT 1
      ), 'guards') INTO v_def_dominant_type;

      v_att_power := 0;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
      LOOP
        v_ut := v_entry->>'unit_type';
        v_tier := (v_entry->>'tier')::int;
        v_cnt := (v_entry->>'count')::int;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_power := v_att_power + (
          (v_st.attack * v_cnt)::numeric
          * public.compute_counter_multiplier(v_ut, v_def_dominant_type)
          * (1.0 + (
            COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
            + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
          )::numeric / 10000.0)
        );
      END LOOP;

      SELECT COALESCE(SUM(
        (u.ready_count * st.defense)::numeric * (
          1.0 + (
            COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
            + COALESCE(NULLIF(v_def_sci->>(u.unit_type || '_defense_bps'), '')::int, 0)
            + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)
          )::numeric / 10000.0
        )
      ), 0)
      INTO v_def_power
      FROM public.player_units u
      CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
      WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0;

      v_traps_triggered := v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps;
      v_trap_power :=
        ((v_def_defense.legal_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_legal_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.media_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_media_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.financial_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_financial_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.wall_level * 90)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_wall_hp_bps', '')::int, 0)::numeric / 10000.0));
      v_def_power := GREATEST(100, v_def_power + v_trap_power);

      IF v_att_power >= v_def_power THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(0.35, 0.08 + (v_def_power / GREATEST(1.0, v_att_power)) * 0.22);
        v_def_loss_ratio := 0.45;

        SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
        FROM public.player_buildings b
        WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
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
          v_loot_cash := v_avail_cash;
          v_loot_food := v_avail_food;
          v_loot_iron := v_avail_iron;
          v_loot_oil := v_avail_oil;
        ELSE
          v_loot_cash := FLOOR((v_avail_cash::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_food := FLOOR((v_avail_food::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_iron := FLOOR((v_avail_iron::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_oil := FLOOR((v_avail_oil::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
        END IF;

        IF (v_loot_cash + v_loot_food + v_loot_iron + v_loot_oil) > 0 THEN
          UPDATE public.player_profiles
          SET
            cash = GREATEST(0, cash - v_loot_cash),
            food = GREATEST(0, food - v_loot_food),
            iron = GREATEST(0, iron - v_loot_iron),
            oil = GREATEST(0, oil - v_loot_oil)
          WHERE id = v_target.owner_user_id OR user_id = v_target.owner_user_id;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.50;
        v_def_loss_ratio := LEAST(0.30, (v_att_power / GREATEST(1.0, v_def_power)) * 0.25);
      END IF;

      UPDATE public.player_city_defenses
      SET legal_traps = FLOOR(legal_traps * 0.8)::int,
          media_traps = FLOOR(media_traps * 0.8)::int,
          financial_traps = FLOOR(financial_traps * 0.8)::int,
          updated_at = v_now
      WHERE user_id = v_target.owner_user_id;

      v_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      v_hosp_cap := ROUND((100 + v_def_defense.emergency_center_level * 120)::numeric * (1.0 + v_hosp_bps::numeric / 10000.0))::int;
      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        DECLARE
          v_def_hp_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0);
          v_eff_def_loss double precision := v_def_loss_ratio / (1.0 + v_def_hp_bps::double precision / 10000.0);
        BEGIN
          v_cnt := FLOOR(v_def_stack.ready_count * v_eff_def_loss)::int;
          IF v_cnt > 0 THEN
            v_wounded_add := LEAST(FLOOR(v_cnt * 0.7)::int, GREATEST(0, v_hosp_cap - v_def_stack.wounded_count));
            UPDATE public.player_units
            SET ready_count = ready_count - v_cnt,
                wounded_count = wounded_count + v_wounded_add,
                updated_at = v_now
            WHERE id = v_def_stack.id;
            v_total_def_losses := v_total_def_losses + v_cnt;
          END IF;
        END;
      END LOOP;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil,
        attacker_losses, defender_losses, traps_triggered
      )
      VALUES (
        v_target.owner_user_id, 'defense',
        'تقرير دفاع عن المقر ضد ' || v_march.owner_name,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        v_total_att_losses, v_total_def_losses, v_traps_triggered
      );
    ELSE
      v_def_power := CASE
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;

      IF v_att_power >= v_def_power THEN
        v_outcome := 'victory';
        v_att_loss_ratio := 0.12;
        v_gather_amt := LEAST(v_att_load, (v_target.level::bigint * 2500));
        v_loot_cash := FLOOR(v_gather_amt::numeric * 0.50::numeric)::bigint;
        v_loot_food := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
        v_loot_iron := FLOOR(v_gather_amt::numeric * 0.15::numeric)::bigint;
        v_loot_oil := GREATEST(0::bigint, v_gather_amt - v_loot_cash - v_loot_food - v_loot_iron);
        IF v_target.tile_type = 'global_exchange' THEN
          UPDATE public.world_map_tiles
          SET owner_user_id = v_march.owner_user_id,
              owner_name = v_march.owner_name,
              occupant_title = 'ملك المال',
              updated_at = v_now
          WHERE x = v_target.x AND y = v_target.y;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.45;
      END IF;
    END IF;

    v_surviving := '[]'::jsonb;
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      DECLARE
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0);
        v_eff_att_loss double precision := v_att_loss_ratio / (1.0 + v_att_hp_bps::double precision / 10000.0);
        v_lost int := FLOOR(v_cnt * v_eff_att_loss)::int;
        v_rem int := GREATEST(0, v_cnt - v_lost);
      BEGIN
        v_total_att_losses := v_total_att_losses + v_lost;
        UPDATE public.player_units
        SET marching_count = GREATEST(0, marching_count - v_lost),
            wounded_count = wounded_count + FLOOR(v_lost * 0.5)::int,
            updated_at = v_now
        WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

        IF v_rem > 0 THEN
          v_surviving := v_surviving || jsonb_build_array(
            jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_rem)
          );
        END IF;
      END;
    END LOOP;

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, loot_food, loot_iron, loot_oil,
      attacker_losses, defender_losses, traps_triggered
    )
    VALUES (
      v_march.owner_user_id,
      CASE WHEN v_march.march_type = 'rally' THEN 'rally' ELSE 'attack' END,
      CASE WHEN v_march.march_type = 'rally' THEN 'تقرير حشد: ' ELSE 'تقرير هجوم: ' END || v_march.target_label,
      v_march.target_x, v_march.target_y,
      v_march.owner_name, v_march.target_label, v_outcome,
      v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
      v_total_att_losses, v_total_def_losses, v_traps_triggered
    );

    UPDATE public.world_marches
    SET status = 'returning',
        loot_cash = v_loot_cash,
        loot_food = v_loot_food,
        loot_iron = v_loot_iron,
        loot_oil = v_loot_oil,
        units = v_surviving
    WHERE id = v_march.id;
    IF v_march.rally_id IS NOT NULL THEN
      UPDATE public.world_rallies SET status = 'completed' WHERE id = v_march.rally_id;
    END IF;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 3. Complete returning marches & credit all 4 resources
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
      SET
        cash = cash + COALESCE(v_march.loot_cash, 0),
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

-- 11. Admin Panel Multi-Resource Support (Search Players + Compensations)
DO $$
BEGIN
  IF to_regclass('public.player_sanctions') IS NOT NULL THEN
    ALTER TABLE public.player_sanctions
      ALTER COLUMN user_id DROP NOT NULL;
    ALTER TABLE public.player_sanctions
      ADD COLUMN IF NOT EXISTS device_id text NULL,
      ADD COLUMN IF NOT EXISTS sanction_type text NOT NULL DEFAULT 'ban',
      ADD COLUMN IF NOT EXISTS reason text NOT NULL DEFAULT '',
      ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true,
      ADD COLUMN IF NOT EXISTS expires_at timestamptz NULL,
      ADD COLUMN IF NOT EXISTS issued_by uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
      ADD COLUMN IF NOT EXISTS revoked_at timestamptz NULL,
      ADD COLUMN IF NOT EXISTS revoked_by uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
      ADD COLUMN IF NOT EXISTS revoke_note text NULL,
      ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT timezone('utc', now());
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.admin_search_players(
  p_query text DEFAULT '',
  p_limit int DEFAULT 20
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_clean text := trim(COALESCE(p_query, ''));
  v_safe_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 20)));
  v_rows jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin();

  SELECT COALESCE(jsonb_agg(item), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT jsonb_build_object(
      'id', p.id,
      'account_code', COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(p.id::text, 1, 8))),
      'display_name', COALESCE(NULLIF(to_jsonb(p)->>'company_name', ''), NULLIF(to_jsonb(p)->>'display_name', ''), 'شركة ناشئة'),
      'hq_level', GREATEST(
        COALESCE(NULLIF(to_jsonb(p)->>'hq_level', '')::int, 1),
        COALESCE((SELECT MAX(b.level) FROM public.player_buildings b WHERE b.user_id = p.id AND b.building_key = 'parent_hq'), 1)
      ),
      'cash', COALESCE(NULLIF(to_jsonb(p)->>'cash', '')::bigint, 0),
      'food', COALESCE(NULLIF(to_jsonb(p)->>'food', '')::bigint, 0),
      'iron', COALESCE(NULLIF(to_jsonb(p)->>'iron', '')::bigint, 0),
      'oil', COALESCE(NULLIF(to_jsonb(p)->>'oil', '')::bigint, 0),
      'bullion', COALESCE(NULLIF(to_jsonb(p)->>'bullion', '')::bigint, 0),
      'power_score', COALESCE(NULLIF(to_jsonb(p)->>'power_score', '')::bigint, 0),
      'created_at', COALESCE(NULLIF(to_jsonb(p)->>'created_at', '')::timestamptz, p.created_at),
      'device_ids', COALESCE((
        SELECT jsonb_agg(db.device_id ORDER BY db.last_seen_at DESC)
        FROM public.player_device_bindings db
        WHERE db.user_id = p.id
      ), '[]'::jsonb),
      'active_sanctions_count', (
        SELECT COUNT(*)::int
        FROM public.player_sanctions s
        WHERE s.user_id = p.id
          AND s.is_active = true
          AND s.revoked_at IS NULL
          AND (s.expires_at IS NULL OR s.expires_at > v_now)
      )
    ) AS item
    FROM public.player_profiles p
    WHERE v_clean = ''
       OR p.id::text ILIKE '%' || v_clean || '%'
       OR COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(p.id::text, 1, 8))) ILIKE '%' || v_clean || '%'
       OR COALESCE(NULLIF(to_jsonb(p)->>'company_name', ''), NULLIF(to_jsonb(p)->>'display_name', ''), '') ILIKE '%' || v_clean || '%'
    ORDER BY p.created_at DESC NULLS LAST
    LIMIT v_safe_limit
  ) sub;

  RETURN v_rows;
END;
$$;

DROP FUNCTION IF EXISTS public.admin_send_compensation(text, text, bigint, bigint, text, text, uuid);
CREATE OR REPLACE FUNCTION public.admin_send_compensation(
  p_target_scope text,
  p_target_account_code text,
  p_cash_amount bigint,
  p_bullion_amount bigint,
  p_title text,
  p_reason text,
  p_idempotency_key uuid,
  p_food_amount bigint DEFAULT 0,
  p_iron_amount bigint DEFAULT 0,
  p_oil_amount bigint DEFAULT 0
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_clean_scope text := lower(trim(COALESCE(p_target_scope, '')));
  v_clean_code text := upper(trim(COALESCE(p_target_account_code, '')));
  v_clean_title text := trim(COALESCE(p_title, ''));
  v_clean_reason text := trim(COALESCE(p_reason, ''));
  v_cash bigint := GREATEST(0, COALESCE(p_cash_amount, 0));
  v_bullion bigint := GREATEST(0, COALESCE(p_bullion_amount, 0));
  v_food bigint := GREATEST(0, COALESCE(p_food_amount, 0));
  v_iron bigint := GREATEST(0, COALESCE(p_iron_amount, 0));
  v_oil bigint := GREATEST(0, COALESCE(p_oil_amount, 0));
  v_existing_idem record;
  v_target_user_id uuid := NULL;
  v_resolved_code text := NULL;
  v_recipients_count int := 0;
  v_inserted public.player_compensations%ROWTYPE;
  v_result jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin', 'support']);

  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;

  SELECT m.user_id, m.response
  INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key;

  IF FOUND THEN
    IF v_existing_idem.user_id <> v_admin.admin_user_id THEN
      RAISE EXCEPTION 'Idempotency key belongs to another admin user';
    END IF;
    RETURN v_existing_idem.response;
  END IF;

  IF v_clean_scope NOT IN ('single_player', 'all_players') THEN
    RAISE EXCEPTION 'Invalid compensation scope';
  END IF;

  IF v_cash <= 0 AND v_bullion <= 0 AND v_food <= 0 AND v_iron <= 0 AND v_oil <= 0 THEN
    RAISE EXCEPTION 'At least one resource or bullion reward must be positive';
  END IF;

  IF v_clean_title = '' OR v_clean_reason = '' THEN
    RAISE EXCEPTION 'Compensation title and reason are required';
  END IF;

  IF v_clean_scope = 'single_player' THEN
    IF v_clean_code = '' THEN
      RAISE EXCEPTION 'Target player account code is required';
    END IF;

    SELECT
      p.id,
      COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(p.id::text, 1, 8)))
    INTO v_target_user_id, v_resolved_code
    FROM public.player_profiles p
    WHERE upper(
      COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(p.id::text, 1, 8)))
    ) = v_clean_code
       OR upper(p.id::text) = v_clean_code
    LIMIT 1
    FOR UPDATE;

    IF v_target_user_id IS NULL THEN
      RAISE EXCEPTION 'Target player account not found';
    END IF;

    UPDATE public.player_profiles
    SET
      cash = cash + v_cash,
      bullion = bullion + v_bullion,
      food = food + v_food,
      iron = iron + v_iron,
      oil = oil + v_oil
    WHERE id = v_target_user_id;

    v_recipients_count := 1;
  ELSE
    PERFORM p.id
    FROM public.player_profiles p
    ORDER BY p.id ASC
    FOR UPDATE;

    UPDATE public.player_profiles
    SET
      cash = cash + v_cash,
      bullion = bullion + v_bullion,
      food = food + v_food,
      iron = iron + v_iron,
      oil = oil + v_oil;

    GET DIAGNOSTICS v_recipients_count = ROW_COUNT;
    v_resolved_code := 'ALL_PLAYERS';
  END IF;

  INSERT INTO public.player_compensations (
    idempotency_key,
    admin_user_id,
    admin_email,
    target_scope,
    target_user_id,
    target_account_code,
    cash_amount,
    bullion_amount,
    food_amount,
    iron_amount,
    oil_amount,
    title,
    reason,
    recipients_count,
    created_at
  )
  VALUES (
    p_idempotency_key,
    v_admin.admin_user_id,
    v_admin.admin_email,
    v_clean_scope,
    v_target_user_id,
    v_resolved_code,
    v_cash,
    v_bullion,
    v_food,
    v_iron,
    v_oil,
    v_clean_title,
    v_clean_reason,
    v_recipients_count,
    v_now
  )
  RETURNING * INTO v_inserted;

  INSERT INTO public.admin_audit_logs (
    admin_user_id,
    admin_email,
    action,
    target_type,
    target_id,
    payload
  )
  VALUES (
    v_admin.admin_user_id,
    v_admin.admin_email,
    'send_compensation',
    'player_compensations',
    v_inserted.id::text,
    to_jsonb(v_inserted)
  );

  v_result := to_jsonb(v_inserted);

  INSERT INTO public.mutation_idempotency_keys (
    idempotency_key,
    user_id,
    action,
    response
  )
  VALUES (
    p_idempotency_key,
    v_admin.admin_user_id,
    'admin_send_compensation',
    v_result
  )
  ON CONFLICT (idempotency_key) DO NOTHING;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_building_unlock_hq_level(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_player_building_category(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.initialize_player_buildings(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_storage_safe_caps(int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_building_upgrade(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.construct_player_building(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_building_operating_metrics(text, int, int, boolean, int, int, int, timestamptz, timestamptz, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_building_income(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_all_buildings_income(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.hire_building_workers(uuid, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.restock_building_supply(uuid, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.exchange_resource(text, text, bigint, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_unit_tier_stats(text, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.train_units(text, int, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_heal_wounded_units(text, int, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_defense_structure(text, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.build_defense_traps(text, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public._science_finalize_due_locked(uuid, timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_search_players(text, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_send_compensation(text, text, bigint, bigint, text, text, uuid, bigint, bigint, bigint) TO authenticated;

NOTIFY pgrst, 'reload schema';
