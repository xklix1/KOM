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
