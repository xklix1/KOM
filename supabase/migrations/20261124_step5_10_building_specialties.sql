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
