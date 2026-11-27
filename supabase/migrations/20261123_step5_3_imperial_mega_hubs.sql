-- ============================================================================
-- Kings of Money (KOM) - Step 5.3 (Milestone 3)
-- 3 Imperial Mega Hubs (farm, airport, space_station) + Rare Resource dark_matter
-- Server-Authoritative Tracks + Accelerated Missions + Daily Capped Refinery
-- ============================================================================

-- 1. Extend player_profiles for rare end-game resource dark_matter
DO $$
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    ALTER TABLE public.player_profiles
      ADD COLUMN IF NOT EXISTS dark_matter bigint NOT NULL DEFAULT 0,
      ADD COLUMN IF NOT EXISTS dark_matter_converted_today int NOT NULL DEFAULT 0,
      ADD COLUMN IF NOT EXISTS dark_matter_convert_date date NULL;
  END IF;
END
$$;

-- 2. Centralized live-tunable mega_hub_configs table
CREATE TABLE IF NOT EXISTS public.mega_hub_configs (
  building_key text PRIMARY KEY,
  hub_code text UNIQUE NOT NULL,
  hub_name_ar text NOT NULL,
  hub_name_en text NOT NULL,
  mission_name_ar text NOT NULL,
  mission_name_en text NOT NULL,
  track1_name_ar text NOT NULL,
  track1_name_en text NOT NULL,
  track2_name_ar text NOT NULL,
  track2_name_en text NOT NULL,
  track3_name_ar text NOT NULL,
  track3_name_en text NOT NULL,
  max_track_level int NOT NULL DEFAULT 10 CHECK (max_track_level BETWEEN 1 AND 30),
  track1_base_cost_cash bigint NOT NULL CHECK (track1_base_cost_cash > 0),
  track2_base_cost_cash bigint NOT NULL CHECK (track2_base_cost_cash > 0),
  track3_base_cost_cash bigint NOT NULL CHECK (track3_base_cost_cash > 0),
  track_cost_growth numeric(6,4) NOT NULL DEFAULT 1.4000,
  base_mission_cost_cash bigint NOT NULL CHECK (base_mission_cost_cash > 0),
  base_mission_duration_seconds int NOT NULL CHECK (base_mission_duration_seconds >= 60),
  track3_speed_bps_per_level int NOT NULL DEFAULT 1500 CHECK (track3_speed_bps_per_level >= 0),
  base_cash_reward bigint NOT NULL CHECK (base_cash_reward >= 0),
  track1_cash_bonus bigint NOT NULL DEFAULT 0,
  track2_cash_bonus bigint NOT NULL DEFAULT 0,
  track3_cash_bonus bigint NOT NULL DEFAULT 0,
  base_bullion_reward int NOT NULL DEFAULT 0,
  base_dark_matter_reward int NOT NULL DEFAULT 0,
  farm_supply_synergy_seconds int NOT NULL DEFAULT 0,
  enabled boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.mega_hub_configs (
  building_key,
  hub_code,
  hub_name_ar,
  hub_name_en,
  mission_name_ar,
  mission_name_en,
  track1_name_ar,
  track1_name_en,
  track2_name_ar,
  track2_name_en,
  track3_name_ar,
  track3_name_en,
  max_track_level,
  track1_base_cost_cash,
  track2_base_cost_cash,
  track3_base_cost_cash,
  track_cost_growth,
  base_mission_cost_cash,
  base_mission_duration_seconds,
  track3_speed_bps_per_level,
  base_cash_reward,
  track1_cash_bonus,
  track2_cash_bonus,
  track3_cash_bonus,
  base_bullion_reward,
  base_dark_matter_reward,
  farm_supply_synergy_seconds
)
VALUES
  (
    'farm',
    'imperial_farm',
    'المزرعة الإمبراطورية',
    'Imperial Farm',
    'دورة حصاد وتوريد إمبراطورية',
    'Imperial Harvest & Supply',
    'الأراضي الزراعية وصوامع الغلال',
    'Crop Fields & Silos',
    'حظائر الثروة الحيوانية والألبان',
    'Livestock & Dairy',
    'نظام التسميد الصناعي',
    'Industrial Fertilization',
    10,
    2500,
    4200,
    6500,
    1.4000,
    1200,
    3600,
    3000,
    3500,
    1800,
    2600,
    900,
    0,
    0,
    7200
  ),
  (
    'airport',
    'international_airport',
    'المطار الدولي والأسطول الجوي',
    'International Airport',
    'رحلة شحن وطيران دولي',
    'Intercontinental Flight',
    'مدرجات الهبوط وصالات VIP',
    'Runways & VIP Terminals',
    'أسطول الطائرات النفاثة الخاصة',
    'Private Jet Fleet',
    'أسطول الشحن العابر للقارات',
    'Cargo Air Fleet',
    10,
    95000,
    145000,
    195000,
    1.4000,
    32000,
    7200,
    1500,
    95000,
    38000,
    52000,
    44000,
    1,
    0,
    0
  ),
  (
    'space_station',
    'orbital_space_station',
    'المحطة الفضائية المدارية',
    'Orbital Space Station',
    'مهمة استخراج المادة المظلمة',
    'Dark Matter Extraction',
    'منصات إطلاق الصواريخ الثقيلة',
    'Heavy Rocket Launchpads',
    'مستخلص المادة المظلمة المداري',
    'Dark Matter Extractor',
    'مستعمرة المريخ ومصفاة الكريستال',
    'Mars Colony & Refinery',
    10,
    320000,
    480000,
    650000,
    1.4000,
    110000,
    14400,
    1500,
    320000,
    125000,
    90000,
    165000,
    2,
    8,
    0
  )
ON CONFLICT (building_key) DO UPDATE SET
  hub_code = EXCLUDED.hub_code,
  hub_name_ar = EXCLUDED.hub_name_ar,
  hub_name_en = EXCLUDED.hub_name_en,
  mission_name_ar = EXCLUDED.mission_name_ar,
  mission_name_en = EXCLUDED.mission_name_en,
  track1_name_ar = EXCLUDED.track1_name_ar,
  track1_name_en = EXCLUDED.track1_name_en,
  track2_name_ar = EXCLUDED.track2_name_ar,
  track2_name_en = EXCLUDED.track2_name_en,
  track3_name_ar = EXCLUDED.track3_name_ar,
  track3_name_en = EXCLUDED.track3_name_en,
  max_track_level = EXCLUDED.max_track_level,
  track1_base_cost_cash = EXCLUDED.track1_base_cost_cash,
  track2_base_cost_cash = EXCLUDED.track2_base_cost_cash,
  track3_base_cost_cash = EXCLUDED.track3_base_cost_cash,
  track_cost_growth = EXCLUDED.track_cost_growth,
  base_mission_cost_cash = EXCLUDED.base_mission_cost_cash,
  base_mission_duration_seconds = EXCLUDED.base_mission_duration_seconds,
  track3_speed_bps_per_level = EXCLUDED.track3_speed_bps_per_level,
  base_cash_reward = EXCLUDED.base_cash_reward,
  track1_cash_bonus = EXCLUDED.track1_cash_bonus,
  track2_cash_bonus = EXCLUDED.track2_cash_bonus,
  track3_cash_bonus = EXCLUDED.track3_cash_bonus,
  base_bullion_reward = EXCLUDED.base_bullion_reward,
  base_dark_matter_reward = EXCLUDED.base_dark_matter_reward,
  farm_supply_synergy_seconds = EXCLUDED.farm_supply_synergy_seconds,
  updated_at = now();

ALTER TABLE public.mega_hub_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'mega_hub_configs'
      AND policyname = 'mega_hub_configs_select_auth'
  ) THEN
    CREATE POLICY mega_hub_configs_select_auth
      ON public.mega_hub_configs
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.mega_hub_configs TO authenticated;

-- 3. Player state table for the 3 Imperial Mega Hubs
CREATE TABLE IF NOT EXISTS public.player_mega_hubs (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  building_key text NOT NULL REFERENCES public.mega_hub_configs(building_key) ON DELETE CASCADE,
  track1_level int NOT NULL DEFAULT 1 CHECK (track1_level >= 0),
  track2_level int NOT NULL DEFAULT 0 CHECK (track2_level >= 0),
  track3_level int NOT NULL DEFAULT 0 CHECK (track3_level >= 0),
  active_mission_started_at timestamptz NULL,
  active_mission_ends_at timestamptz NULL,
  active_mission_cash bigint NOT NULL DEFAULT 0,
  active_mission_bullion int NOT NULL DEFAULT 0,
  active_mission_dark_matter int NOT NULL DEFAULT 0,
  active_mission_supply_bonus_secs int NOT NULL DEFAULT 0,
  missions_completed int NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, building_key)
);

ALTER TABLE public.player_mega_hubs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'player_mega_hubs'
      AND policyname = 'player_mega_hubs_select_own'
  ) THEN
    CREATE POLICY player_mega_hubs_select_own
      ON public.player_mega_hubs
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_mega_hubs TO authenticated;

-- 4. Pure deterministic Mega Hub mission quote helper (1-to-1 parity with Dart)
CREATE OR REPLACE FUNCTION public.compute_mega_hub_quote(
  p_building_key text,
  p_building_level int,
  p_track1 int,
  p_track2 int,
  p_track3 int,
  p_synergy_building_level int DEFAULT 0,
  p_gear_speed_bps int DEFAULT 0,
  p_gear_cost_bps int DEFAULT 0
)
RETURNS TABLE (
  is_mega_hub boolean,
  total_speed_bps int,
  effective_duration_seconds int,
  effective_cost_cash bigint,
  reward_cash bigint,
  reward_bullion int,
  reward_dark_matter int,
  supply_synergy_seconds int
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := lower(trim(COALESCE(p_building_key, '')));
  v_cfg public.mega_hub_configs%ROWTYPE;
  v_level int := GREATEST(1, LEAST(30, COALESCE(p_building_level, 1)));
  v_t1 int := GREATEST(0, COALESCE(p_track1, 0));
  v_t2 int := GREATEST(0, COALESCE(p_track2, 0));
  v_t3 int := GREATEST(0, COALESCE(p_track3, 0));
  v_syn int := GREATEST(0, COALESCE(p_synergy_building_level, 0));
  v_clamped_cost_bps int := LEAST(5000, GREATEST(0, COALESCE(p_gear_cost_bps, 0)));
BEGIN
  SELECT * INTO v_cfg
  FROM public.mega_hub_configs c
  WHERE c.building_key = v_clean_key AND c.enabled = true;

  IF NOT FOUND THEN
    is_mega_hub := false;
    total_speed_bps := 0;
    effective_duration_seconds := 0;
    effective_cost_cash := 0;
    reward_cash := 0;
    reward_bullion := 0;
    reward_dark_matter := 0;
    supply_synergy_seconds := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  is_mega_hub := true;
  total_speed_bps := GREATEST(0, COALESCE(p_gear_speed_bps, 0))
    + (v_t3 * v_cfg.track3_speed_bps_per_level)
    + (v_syn * 150);

  effective_duration_seconds := GREATEST(
    60,
    ROUND(
      v_cfg.base_mission_duration_seconds::numeric
      / (1.0::numeric + total_speed_bps::numeric / 10000.0::numeric)
    )::int
  );

  effective_cost_cash := GREATEST(
    1::bigint,
    ROUND(
      v_cfg.base_mission_cost_cash::numeric
      * (1.0::numeric - v_clamped_cost_bps::numeric / 10000.0::numeric)
    )::bigint
  );

  reward_cash := ROUND(
    (
      v_cfg.base_cash_reward
      + (v_t1 * v_cfg.track1_cash_bonus)
      + (v_t2 * v_cfg.track2_cash_bonus)
      + (v_t3 * v_cfg.track3_cash_bonus)
    )::numeric * (1.0::numeric + 0.05::numeric * (v_level - 1)::numeric)
  )::bigint;

  IF v_clean_key = 'airport' THEN
    reward_bullion := LEAST(12, v_cfg.base_bullion_reward + FLOOR((v_t2 + v_t3)::numeric / 3.0)::int);
  ELSIF v_clean_key = 'space_station' THEN
    reward_bullion := LEAST(10, v_cfg.base_bullion_reward + FLOOR(v_t3::numeric / 3.0)::int);
  ELSE
    reward_bullion := 0;
  END IF;

  IF v_clean_key = 'space_station' THEN
    reward_dark_matter := LEAST(60, v_cfg.base_dark_matter_reward + (v_t1 * 2) + (v_t2 * 4) + (v_t3 * 2));
  ELSE
    reward_dark_matter := 0;
  END IF;

  supply_synergy_seconds := v_cfg.farm_supply_synergy_seconds;

  RETURN NEXT;
END;
$$;

-- 5. RPC 1: Upgrade one of the 3 specialized Mega Hub tracks
CREATE OR REPLACE FUNCTION public.upgrade_mega_hub_track(
  p_building_key text,
  p_track_index int,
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
  v_track int := COALESCE(p_track_index, 1);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_owner_col text;
  v_profile_json jsonb;
  v_owned_count int := 0;
  v_cfg public.mega_hub_configs%ROWTYPE;
  v_hub public.player_mega_hubs%ROWTYPE;
  v_gear record;
  v_curr_level int := 0;
  v_base_cost bigint := 0;
  v_clamped_cost_bps int := 0;
  v_upgrade_cost bigint := 0;
  v_cash bigint := 0;
  v_new_level int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_track NOT BETWEEN 1 AND 3 THEN
    RAISE EXCEPTION 'INVALID_TRACK_INDEX:Track index must be 1..3';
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

  SELECT * INTO v_cfg
  FROM public.mega_hub_configs c
  WHERE c.building_key = v_clean_key AND c.enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_BUILDING_KEY:Unknown mega hub %', v_clean_key;
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT COUNT(*)::int FROM public.player_buildings WHERE %I = $1 AND building_key = $2',
    v_owner_col
  ) INTO v_owned_count USING v_user_id, v_clean_key;

  IF COALESCE(v_owned_count, 0) <= 0 THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Construct the hub building in your city first';
  END IF;

  INSERT INTO public.player_mega_hubs (user_id, building_key)
  VALUES (v_user_id, v_clean_key)
  ON CONFLICT (user_id, building_key) DO NOTHING;

  SELECT * INTO v_hub
  FROM public.player_mega_hubs h
  WHERE h.user_id = v_user_id AND h.building_key = v_clean_key
  FOR UPDATE;

  IF v_track = 1 THEN
    v_curr_level := v_hub.track1_level;
    v_base_cost := v_cfg.track1_base_cost_cash;
  ELSIF v_track = 2 THEN
    v_curr_level := v_hub.track2_level;
    v_base_cost := v_cfg.track2_base_cost_cash;
  ELSE
    v_curr_level := v_hub.track3_level;
    v_base_cost := v_cfg.track3_base_cost_cash;
  END IF;

  IF v_curr_level >= v_cfg.max_track_level THEN
    RAISE EXCEPTION 'MAX_TRACK_LEVEL:Track already at maximum level %', v_cfg.max_track_level;
  END IF;

  SELECT * INTO v_gear FROM public.get_player_equipped_gear_bonuses(v_user_id);
  v_clamped_cost_bps := LEAST(5000, GREATEST(0, COALESCE(v_gear.cost_reduction_bps, 0)));

  v_upgrade_cost := GREATEST(
    1::bigint,
    ROUND(
      v_base_cost::numeric
      * POWER(v_cfg.track_cost_growth, v_curr_level)
      * (1.0::numeric - v_clamped_cost_bps::numeric / 10000.0::numeric)
    )::bigint
  );

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_upgrade_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for hub track upgrade';
  END IF;

  v_new_level := v_curr_level + 1;

  UPDATE public.player_profiles
  SET cash = cash - v_upgrade_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_mega_hubs
  SET track1_level = CASE WHEN v_track = 1 THEN v_new_level ELSE track1_level END,
      track2_level = CASE WHEN v_track = 2 THEN v_new_level ELSE track2_level END,
      track3_level = CASE WHEN v_track = 3 THEN v_new_level ELSE track3_level END,
      updated_at = v_now
  WHERE user_id = v_user_id AND building_key = v_clean_key;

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
    'track_index', v_track,
    'new_level', v_new_level,
    'cash_spent', v_upgrade_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'upgrade_mega_hub_track', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 6. RPC 2: Start timed Mega Hub mission (Harvest / Flight / Dark Matter Extraction)
CREATE OR REPLACE FUNCTION public.start_mega_hub_mission(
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
  v_building_level int := 0;
  v_synergy_level int := 0;
  v_hub public.player_mega_hubs%ROWTYPE;
  v_gear record;
  v_quote record;
  v_cash bigint := 0;
  v_ends_at timestamptz;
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
    'SELECT
       COALESCE(MAX(CASE WHEN building_key = $2 THEN level END), 0)::int,
       COALESCE(MAX(CASE
         WHEN $2 = ''farm'' AND building_key = ''storage'' THEN level
         WHEN $2 = ''airport'' AND building_key = ''shipping_company'' THEN level
         WHEN $2 = ''space_station'' AND building_key = ''satellites'' THEN level
       END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_building_level, v_synergy_level USING v_user_id, v_clean_key;

  IF COALESCE(v_building_level, 0) <= 0 THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Construct the hub building in your city first';
  END IF;

  INSERT INTO public.player_mega_hubs (user_id, building_key)
  VALUES (v_user_id, v_clean_key)
  ON CONFLICT (user_id, building_key) DO NOTHING;

  SELECT * INTO v_hub
  FROM public.player_mega_hubs h
  WHERE h.user_id = v_user_id AND h.building_key = v_clean_key
  FOR UPDATE;

  IF v_hub.active_mission_ends_at IS NOT NULL THEN
    RAISE EXCEPTION 'MISSION_ALREADY_ACTIVE:Mega hub mission already active or ready to claim';
  END IF;

  SELECT * INTO v_gear FROM public.get_player_equipped_gear_bonuses(v_user_id);

  SELECT * INTO v_quote
  FROM public.compute_mega_hub_quote(
    v_clean_key,
    v_building_level,
    v_hub.track1_level,
    v_hub.track2_level,
    v_hub.track3_level,
    COALESCE(v_synergy_level, 0),
    COALESCE(v_gear.build_speed_bonus_bps, 0),
    COALESCE(v_gear.cost_reduction_bps, 0)
  );

  IF NOT v_quote.is_mega_hub THEN
    RAISE EXCEPTION 'INVALID_BUILDING_KEY:Unknown mega hub %', v_clean_key;
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_quote.effective_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance for hub mission';
  END IF;

  v_ends_at := v_now + make_interval(secs => v_quote.effective_duration_seconds);

  UPDATE public.player_profiles
  SET cash = cash - v_quote.effective_cost_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_mega_hubs
  SET active_mission_started_at = v_now,
      active_mission_ends_at = v_ends_at,
      active_mission_cash = v_quote.reward_cash,
      active_mission_bullion = v_quote.reward_bullion,
      active_mission_dark_matter = v_quote.reward_dark_matter,
      active_mission_supply_bonus_secs = v_quote.supply_synergy_seconds,
      updated_at = v_now
  WHERE user_id = v_user_id AND building_key = v_clean_key;

  v_result := jsonb_build_object(
    'success', true,
    'building_key', v_clean_key,
    'cash_spent', v_quote.effective_cost_cash,
    'duration_seconds', v_quote.effective_duration_seconds,
    'active_mission_ends_at', v_ends_at,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_mega_hub_mission', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 7. RPC 3: Claim completed Mega Hub mission (Cash, Bullion, Dark Matter, & Farm Supply Synergy)
CREATE OR REPLACE FUNCTION public.claim_mega_hub_mission(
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
  v_hub public.player_mega_hubs%ROWTYPE;
  v_glob public.economy_global_config%ROWTYPE;
  v_storage_level int := 0;
  v_storage_cap_secs int := 28800;
  v_cash_reward bigint := 0;
  v_bullion_reward int := 0;
  v_dm_reward int := 0;
  v_supply_bonus int := 0;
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

  SELECT * INTO v_hub
  FROM public.player_mega_hubs h
  WHERE h.user_id = v_user_id AND h.building_key = v_clean_key
  FOR UPDATE;

  IF NOT FOUND OR v_hub.active_mission_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_MISSION:No active mega hub mission found';
  END IF;

  IF v_hub.active_mission_ends_at > v_now THEN
    RAISE EXCEPTION 'MISSION_NOT_READY:Mega hub mission is still running';
  END IF;

  v_cash_reward := GREATEST(0::bigint, COALESCE(v_hub.active_mission_cash, 0));
  v_bullion_reward := GREATEST(0, COALESCE(v_hub.active_mission_bullion, 0));
  v_dm_reward := GREATEST(0, COALESCE(v_hub.active_mission_dark_matter, 0));
  v_supply_bonus := GREATEST(0, COALESCE(v_hub.active_mission_supply_bonus_secs, 0));

  UPDATE public.player_profiles
  SET cash = cash + v_cash_reward,
      bullion = bullion + v_bullion_reward,
      dark_matter = dark_matter + v_dm_reward
  WHERE id = v_user_id OR user_id = v_user_id;

  IF v_supply_bonus > 0 THEN
    v_owner_col := public.resolve_player_buildings_owner_col();
    SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;
    EXECUTE format(
      'SELECT COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
       FROM public.player_buildings WHERE %I = $1',
      v_owner_col
    ) INTO v_storage_level USING v_user_id;

    v_storage_cap_secs := LEAST(
      v_glob.max_storage_hours,
      FLOOR(v_glob.base_storage_hours::numeric + (COALESCE(v_storage_level, 0)::numeric * v_glob.storage_hours_per_level))::int
    ) * 3600;

    EXECUTE format(
      'UPDATE public.player_buildings
       SET supply_seconds_remaining = LEAST($1, GREATEST(0, COALESCE(supply_seconds_remaining, 0)) + $2),
           updated_at = $3
       WHERE %I = $4
         AND building_key IN (''supermarket'', ''food_factory'')',
      v_owner_col
    ) USING GREATEST(3600, v_storage_cap_secs), v_supply_bonus, v_now, v_user_id;
  END IF;

  UPDATE public.player_mega_hubs
  SET active_mission_started_at = NULL,
      active_mission_ends_at = NULL,
      active_mission_cash = 0,
      active_mission_bullion = 0,
      active_mission_dark_matter = 0,
      active_mission_supply_bonus_secs = 0,
      missions_completed = missions_completed + 1,
      updated_at = v_now
  WHERE user_id = v_user_id AND building_key = v_clean_key;

  v_result := jsonb_build_object(
    'success', true,
    'building_key', v_clean_key,
    'collected_cash', v_cash_reward,
    'collected_bullion', v_bullion_reward,
    'collected_dark_matter', v_dm_reward,
    'supply_bonus_seconds', v_supply_bonus,
    'missions_completed', v_hub.missions_completed + 1,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_mega_hub_mission', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 8. RPC 4: Daily-capped Dark Matter Refinery conversion (cash or bullion)
CREATE OR REPLACE FUNCTION public.convert_dark_matter(
  p_amount int,
  p_target text,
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
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_clean_target text := lower(trim(COALESCE(p_target, '')));
  v_req_amount int := GREATEST(0, COALESCE(p_amount, 0));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.economy_global_config%ROWTYPE;
  v_dm_balance bigint := 0;
  v_used_today int := 0;
  v_consumed int := 0;
  v_cash_gained bigint := 0;
  v_bullion_gained int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_clean_target NOT IN ('cash', 'bullion') THEN
    RAISE EXCEPTION 'INVALID_CONVERSION_TARGET:Target must be cash or bullion';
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

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;

  v_dm_balance := COALESCE(NULLIF(v_profile_json->>'dark_matter', '')::bigint, 0);
  IF NULLIF(v_profile_json->>'dark_matter_convert_date', '') IS NOT NULL
     AND (v_profile_json->>'dark_matter_convert_date')::date = v_today THEN
    v_used_today := GREATEST(
      0,
      COALESCE(NULLIF(v_profile_json->>'dark_matter_converted_today', '')::int, 0)
    );
  ELSE
    v_used_today := 0;
  END IF;

  IF v_clean_target = 'bullion' THEN
    v_bullion_gained := FLOOR(v_req_amount::numeric / GREATEST(1, v_glob.dark_matter_to_bullion_cost)::numeric)::int;
    IF v_bullion_gained <= 0 THEN
      RAISE EXCEPTION 'INSUFFICIENT_DARK_MATTER:Requires at least % dark matter for 1 bullion', v_glob.dark_matter_to_bullion_cost;
    END IF;
    v_consumed := v_bullion_gained * GREATEST(1, v_glob.dark_matter_to_bullion_cost);
  ELSE
    IF v_req_amount <= 0 THEN
      RAISE EXCEPTION 'INSUFFICIENT_DARK_MATTER:Conversion amount must be positive';
    END IF;
    v_consumed := v_req_amount;
    v_cash_gained := v_consumed::bigint * GREATEST(1::bigint, v_glob.dark_matter_to_cash_rate);
  END IF;

  IF (v_used_today + v_consumed) > GREATEST(1, v_glob.dark_matter_daily_convert_cap) THEN
    RAISE EXCEPTION 'DARK_MATTER_DAILY_CAP:Daily dark matter conversion cap (%) reached', v_glob.dark_matter_daily_convert_cap;
  END IF;

  IF v_dm_balance < v_consumed THEN
    RAISE EXCEPTION 'INSUFFICIENT_DARK_MATTER:Not enough dark matter balance';
  END IF;

  UPDATE public.player_profiles
  SET dark_matter = dark_matter - v_consumed,
      cash = cash + v_cash_gained,
      bullion = bullion + v_bullion_gained,
      dark_matter_converted_today = v_used_today + v_consumed,
      dark_matter_convert_date = v_today
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'target', v_clean_target,
    'dark_matter_spent', v_consumed,
    'collected_cash', v_cash_gained,
    'collected_bullion', v_bullion_gained,
    'dark_matter_converted_today', v_used_today + v_consumed,
    'daily_cap', v_glob.dark_matter_daily_convert_cap,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'convert_dark_matter', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.compute_mega_hub_quote(text, int, int, int, int, int, int, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_mega_hub_track(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_mega_hub_mission(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_mega_hub_mission(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.convert_dark_matter(int, text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
