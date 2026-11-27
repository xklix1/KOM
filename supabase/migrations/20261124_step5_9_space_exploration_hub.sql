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
