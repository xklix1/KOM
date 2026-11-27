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
