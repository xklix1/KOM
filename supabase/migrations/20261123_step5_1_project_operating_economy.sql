-- ============================================================================
-- Kings of Money (KOM) - Step 5.1 (Milestone 1)
-- Project Operating Economy (20 Revenue Buildings)
-- Centralized Config + Workers + Supply Restock + Storage Cap + Collect/All + Franchise
-- 100% Server-Authoritative with Row Locks & UUID v4 Idempotency Keys
-- ============================================================================

-- 1. Centralized live-tunable global economy config table
CREATE TABLE IF NOT EXISTS public.economy_global_config (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  base_storage_hours int NOT NULL DEFAULT 8 CHECK (base_storage_hours BETWEEN 1 AND 72),
  storage_hours_per_level numeric(6,2) NOT NULL DEFAULT 0.75,
  max_storage_hours int NOT NULL DEFAULT 36 CHECK (max_storage_hours BETWEEN 8 AND 168),
  worker_max_cap int NOT NULL DEFAULT 50 CHECK (worker_max_cap BETWEEN 1 AND 200),
  worker_base_cap_lv1 int NOT NULL DEFAULT 10 CHECK (worker_base_cap_lv1 BETWEEN 1 AND 50),
  worker_cap_per_building_level numeric(6,2) NOT NULL DEFAULT 1.25,
  worker_cap_per_hr_level numeric(6,2) NOT NULL DEFAULT 1.00,
  worker_max_multiplier numeric(6,3) NOT NULL DEFAULT 4.500,
  worker_curve_base numeric(6,4) NOT NULL DEFAULT 1.0310,
  worker_hire_cost_growth numeric(6,4) NOT NULL DEFAULT 1.0450,
  level_profit_growth_rate numeric(6,4) NOT NULL DEFAULT 1.2200,
  supply_level_cost_step numeric(6,4) NOT NULL DEFAULT 0.1200,
  franchise_unlock_level int NOT NULL DEFAULT 10 CHECK (franchise_unlock_level BETWEEN 1 AND 30),
  franchise_price_bonus_bps int NOT NULL DEFAULT 1000,
  default_supply_pack_hours int NOT NULL DEFAULT 6,
  world_mine_supply_discount_bps int NOT NULL DEFAULT 1500,
  -- Day-1 anti-inflation guards reserved for Milestones 3 & 4
  dark_matter_daily_convert_cap int NOT NULL DEFAULT 500,
  dark_matter_to_cash_rate bigint NOT NULL DEFAULT 25000,
  dark_matter_to_bullion_cost int NOT NULL DEFAULT 25,
  sovereign_dividend_cap_hours int NOT NULL DEFAULT 24,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.economy_global_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

-- 2. Centralized per-building config table for all 20 revenue projects
CREATE TABLE IF NOT EXISTS public.economy_building_configs (
  building_key text PRIMARY KEY,
  tier int NOT NULL CHECK (tier BETWEEN 1 AND 6),
  base_demand_per_hour int NOT NULL CHECK (base_demand_per_hour > 0),
  unit_price_cash bigint NOT NULL CHECK (unit_price_cash > 0),
  unit_cogs_cash bigint NOT NULL CHECK (unit_cogs_cash >= 0),
  worker_hire_cost_cash bigint NOT NULL CHECK (worker_hire_cost_cash > 0),
  worker_wage_per_hour bigint NOT NULL CHECK (worker_wage_per_hour >= 0),
  supply_cost_per_hour_base bigint NOT NULL CHECK (supply_cost_per_hour_base > 0),
  franchise_eligible boolean NOT NULL DEFAULT false,
  franchise_unlock_cost_cash bigint NOT NULL DEFAULT 0 CHECK (franchise_unlock_cost_cash >= 0),
  role_label_ar text NOT NULL,
  role_label_en text NOT NULL,
  enabled boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now()
);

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
  role_label_en
)
VALUES
  ('kiosk', 1, 16, 20, 10, 65, 2, 32, true, 18000, 'عامل بيع', 'Retail Clerk'),
  ('coffee_cart', 1, 18, 24, 12, 95, 3, 44, true, 26000, 'باريستا', 'Barista'),
  ('farm', 2, 22, 48, 22, 260, 8, 115, false, 0, 'مهندس زراعي', 'Agronomist'),
  ('supermarket', 2, 28, 70, 35, 480, 14, 205, true, 135000, 'موظف توزيع', 'Store Staff'),
  ('software_company', 2, 32, 100, 38, 820, 24, 310, true, 240000, 'مبرمج', 'Engineer'),
  ('shipping_company', 3, 38, 140, 55, 1300, 38, 480, true, 390000, 'سائق وموجه', 'Logistics Crew'),
  ('import_export', 3, 42, 170, 68, 1650, 48, 610, false, 0, 'مخلص جمركي', 'Trade Broker'),
  ('food_factory', 3, 46, 200, 82, 2000, 58, 740, false, 0, 'فني أغذية', 'Food Tech'),
  ('production_studio', 3, 50, 250, 105, 2550, 72, 920, false, 0, 'منتج ومخرج', 'Producer'),
  ('solar_power', 4, 56, 350, 145, 3700, 105, 1350, false, 0, 'مهندس طاقة', 'Solar Engineer'),
  ('hospital', 4, 62, 420, 175, 4600, 130, 1680, false, 0, 'طبيب وجراح', 'Specialist'),
  ('corporate_bank', 4, 68, 540, 220, 5900, 165, 2150, false, 0, 'خبير مصرفي', 'Banker'),
  ('car_factory', 4, 74, 650, 270, 7300, 205, 2680, false, 0, 'مهندس سيارات', 'Auto Engineer'),
  ('chip_factory', 5, 80, 880, 355, 10200, 285, 3700, false, 0, 'مهندس رقائق', 'Chip Architect'),
  ('petrochemicals', 5, 86, 1100, 450, 13000, 365, 4750, false, 0, 'مهندس كيميائي', 'Chem Engineer'),
  ('oil_refinery', 5, 92, 1350, 560, 16200, 450, 5900, false, 0, 'مهندس نفط', 'Oil Engineer'),
  ('airport', 5, 98, 1750, 720, 21500, 600, 7800, false, 0, 'طيار ومراقب', 'Aviation Crew'),
  ('rocket_factory', 6, 106, 2450, 1020, 31000, 860, 11200, false, 0, 'مهندس صواريخ', 'Aerospace Eng.'),
  ('satellites', 6, 114, 3250, 1350, 42000, 1160, 15200, false, 0, 'مهندس مداري', 'Orbital Tech'),
  ('space_station', 6, 124, 4500, 1880, 60000, 1650, 21800, false, 0, 'عالم فضاء', 'Space Scientist')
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
  updated_at = now();

ALTER TABLE public.economy_global_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.economy_building_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'economy_global_config'
      AND policyname = 'economy_global_config_select_auth'
  ) THEN
    CREATE POLICY economy_global_config_select_auth
      ON public.economy_global_config
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'economy_building_configs'
      AND policyname = 'economy_building_configs_select_auth'
  ) THEN
    CREATE POLICY economy_building_configs_select_auth
      ON public.economy_building_configs
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.economy_global_config TO authenticated;
GRANT SELECT ON TABLE public.economy_building_configs TO authenticated;

-- 3. Add operating state columns on player_buildings
DO $$
BEGIN
  IF to_regclass('public.player_buildings') IS NOT NULL THEN
    ALTER TABLE public.player_buildings
      ADD COLUMN IF NOT EXISTS workers_count int NOT NULL DEFAULT 0,
      ADD COLUMN IF NOT EXISTS supply_seconds_remaining int NOT NULL DEFAULT 21600,
      ADD COLUMN IF NOT EXISTS last_collected_at timestamptz NOT NULL DEFAULT now(),
      ADD COLUMN IF NOT EXISTS franchise_unlocked boolean NOT NULL DEFAULT false,
      ADD COLUMN IF NOT EXISTS franchise_unlocked_at timestamptz NULL;

    UPDATE public.player_buildings
    SET last_collected_at = now()
    WHERE last_collected_at IS NULL;
  END IF;
END
$$;

-- 4. World Map mine supply discount helper (300 bps per owned mine, capped at config max)
CREATE OR REPLACE FUNCTION public.get_player_world_mine_discount_bps(
  p_user_id uuid
)
RETURNS int
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_max_discount int := 1500;
  v_owned_mines int := 0;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.world_map_tiles') IS NULL THEN
    RETURN 0;
  END IF;

  SELECT COALESCE(world_mine_supply_discount_bps, 1500)
  INTO v_max_discount
  FROM public.economy_global_config
  WHERE id = 1;

  SELECT COUNT(*)::int
  INTO v_owned_mines
  FROM public.world_map_tiles t
  WHERE t.owner_user_id = p_user_id
    AND t.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant');

  RETURN LEAST(GREATEST(0, v_max_discount), GREATEST(0, COALESCE(v_owned_mines, 0) * 300));
EXCEPTION
  WHEN undefined_column THEN
    RETURN 0;
END;
$$;

-- 5. Pure deterministic operating economy calculator (1-to-1 parity with Dart)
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
  remaining_supply_after_sync int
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
    RETURN NEXT;
    RETURN;
  END IF;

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
  payable_seconds := LEAST(
    v_elapsed_seconds,
    GREATEST(0, COALESCE(p_supply_seconds, 0)),
    storage_cap_seconds
  );
  accrued_cash := FLOOR((net_profit_per_hour::numeric * payable_seconds::numeric) / 3600.0::numeric)::bigint;
  remaining_supply_after_sync := GREATEST(0, COALESCE(p_supply_seconds, 0) - payable_seconds);

  RETURN NEXT;
END;
$$;

-- 6. Internal helper to resolve player_buildings owner column dynamically
CREATE OR REPLACE FUNCTION public.resolve_player_buildings_owner_col()
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
  ) THEN
    RETURN 'user_id';
  ELSIF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
  ) THEN
    RETURN 'player_id';
  END IF;
  RAISE EXCEPTION 'player_buildings owner column not found';
END;
$$;

-- 7. RPC 1: Collect single building income atomically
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
    RAISE EXCEPTION 'Building not found or access denied';
  END IF;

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
    v_building_key,
    v_level,
    v_workers,
    v_franchise,
    v_hr_level,
    v_storage_level,
    v_supply_secs,
    v_last_collected,
    v_now,
    v_mine_discount_bps
  );

  IF NOT v_metrics.is_revenue_building THEN
    RAISE EXCEPTION 'NOT_REVENUE_BUILDING:This building has no operating revenue stream';
  END IF;

  IF v_metrics.accrued_cash <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_COLLECT:No earnings ready to collect yet';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash + v_metrics.accrued_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET supply_seconds_remaining = $1,
         last_collected_at = $2,
         updated_at = $2
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_metrics.remaining_supply_after_sync, v_now, p_building_id, v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'collected_cash', v_metrics.accrued_cash,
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

-- 8. RPC 2: Collect ALL revenue buildings income atomically in deterministic lock order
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
  v_row record;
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
        v_row.building_key,
        v_row.level,
        v_row.workers_count,
        v_row.franchise_unlocked,
        v_hr_level,
        v_storage_level,
        v_row.supply_seconds_remaining,
        v_row.last_collected_at,
        v_now,
        v_mine_discount_bps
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

  IF v_total_collected <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_COLLECT:No earnings ready to collect yet';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash + v_total_collected
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'collected_cash', v_total_collected,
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

-- 9. RPC 3: Hire workers (settles accrued earnings first to block retroactive boost exploit)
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
  v_metrics record;
  v_glob public.economy_global_config%ROWTYPE;
  v_cfg public.economy_building_configs%ROWTYPE;
  v_to_hire int := GREATEST(1, LEAST(50, COALESCE(p_count, 1)));
  v_total_hire_cost bigint := 0;
  v_i int;
  v_cash bigint := 0;
  v_settled_cash bigint := 0;
  v_new_workers int;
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
    RAISE EXCEPTION 'Building not found or access denied';
  END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', '')));
  v_level := COALESCE(NULLIF(v_building_json->>'level', '')::int, 1);
  v_workers := COALESCE(NULLIF(v_building_json->>'workers_count', '')::int, 0);
  v_supply_secs := COALESCE(NULLIF(v_building_json->>'supply_seconds_remaining', '')::int, 0);
  v_last_collected := COALESCE(NULLIF(v_building_json->>'last_collected_at', '')::timestamptz, v_now);
  v_franchise := COALESCE(NULLIF(v_building_json->>'franchise_unlocked', '')::boolean, false);

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;
  SELECT * INTO v_cfg FROM public.economy_building_configs WHERE building_key = v_building_key AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_REVENUE_BUILDING:This building cannot employ operating workers';
  END IF;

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
    v_building_key,
    v_level,
    v_workers,
    v_franchise,
    v_hr_level,
    v_storage_level,
    v_supply_secs,
    v_last_collected,
    v_now,
    v_mine_discount_bps
  );

  IF v_workers >= v_metrics.max_workers THEN
    RAISE EXCEPTION 'MAX_WORKERS_REACHED:Workers already at max cap %', v_metrics.max_workers;
  END IF;

  v_to_hire := LEAST(v_to_hire, v_metrics.max_workers - v_workers);
  FOR v_i IN 0..(v_to_hire - 1) LOOP
    v_total_hire_cost := v_total_hire_cost + ROUND(
      v_cfg.worker_hire_cost_cash::numeric
      * POWER(v_glob.worker_hire_cost_growth, v_workers + v_i)
    )::bigint;
  END LOOP;

  v_settled_cash := GREATEST(0::bigint, COALESCE(v_metrics.accrued_cash, 0::bigint));
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0) + v_settled_cash;
  IF v_cash < v_total_hire_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance to hire workers';
  END IF;

  v_new_workers := v_workers + v_to_hire;

  UPDATE public.player_profiles
  SET cash = cash + v_settled_cash - v_total_hire_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET workers_count = $1,
         supply_seconds_remaining = $2,
         last_collected_at = $3,
         updated_at = $3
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
    'collected_cash', v_settled_cash,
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

-- 10. RPC 4: Restock building supply (settles accrued earnings first; p_hours <= 0 fills up to storage cap)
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
  v_missing_secs int;
  v_add_secs int;
  v_restock_cost bigint;
  v_settled_cash bigint;
  v_cash bigint;
  v_new_supply_secs int;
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
    RAISE EXCEPTION 'Building not found or access denied';
  END IF;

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
    v_building_key,
    v_level,
    v_workers,
    v_franchise,
    v_hr_level,
    v_storage_level,
    v_supply_secs,
    v_last_collected,
    v_now,
    v_mine_discount_bps
  );

  IF NOT v_metrics.is_revenue_building THEN
    RAISE EXCEPTION 'NOT_REVENUE_BUILDING:This building does not use supply';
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

  v_restock_cost := GREATEST(
    1::bigint,
    ROUND((v_metrics.supply_cost_per_hour::numeric * v_add_secs::numeric) / 3600.0::numeric)::bigint
  );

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
     SET supply_seconds_remaining = $1,
         last_collected_at = $2,
         updated_at = $2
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

-- 11. RPC 5: Unlock commercial Franchise at Lv 10+ (+10% pricing power)
CREATE OR REPLACE FUNCTION public.unlock_building_franchise(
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
  v_glob public.economy_global_config%ROWTYPE;
  v_settled_cash bigint;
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
    RAISE EXCEPTION 'Building not found or access denied';
  END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', '')));
  v_level := COALESCE(NULLIF(v_building_json->>'level', '')::int, 1);
  v_workers := COALESCE(NULLIF(v_building_json->>'workers_count', '')::int, 0);
  v_supply_secs := COALESCE(NULLIF(v_building_json->>'supply_seconds_remaining', '')::int, 0);
  v_last_collected := COALESCE(NULLIF(v_building_json->>'last_collected_at', '')::timestamptz, v_now);
  v_franchise := COALESCE(NULLIF(v_building_json->>'franchise_unlocked', '')::boolean, false);

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;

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
    v_building_key,
    v_level,
    v_workers,
    v_franchise,
    v_hr_level,
    v_storage_level,
    v_supply_secs,
    v_last_collected,
    v_now,
    v_mine_discount_bps
  );

  IF NOT v_metrics.is_revenue_building OR NOT v_metrics.franchise_eligible THEN
    RAISE EXCEPTION 'FRANCHISE_NOT_ELIGIBLE:Franchise is not available for this building';
  END IF;

  IF v_franchise THEN
    RAISE EXCEPTION 'FRANCHISE_ALREADY_UNLOCKED:Franchise already unlocked';
  END IF;

  IF v_level < v_glob.franchise_unlock_level THEN
    RAISE EXCEPTION 'FRANCHISE_LEVEL_TOO_LOW:Requires building level %', v_glob.franchise_unlock_level;
  END IF;

  v_settled_cash := GREATEST(0::bigint, COALESCE(v_metrics.accrued_cash, 0::bigint));
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0) + v_settled_cash;
  IF v_cash < v_metrics.franchise_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance to unlock franchise';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash + v_settled_cash - v_metrics.franchise_cost_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET franchise_unlocked = true,
         franchise_unlocked_at = $1,
         supply_seconds_remaining = $2,
         last_collected_at = $1,
         updated_at = $1
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_now, v_metrics.remaining_supply_after_sync, p_building_id, v_user_id;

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
    'franchise_unlocked', true,
    'cash_spent', v_metrics.franchise_cost_cash,
    'collected_cash', v_settled_cash,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'unlock_building_franchise', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_player_world_mine_discount_bps(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_building_operating_metrics(text, int, int, boolean, int, int, int, timestamptz, timestamptz, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_player_buildings_owner_col() TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_building_income(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_all_buildings_income(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.hire_building_workers(uuid, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.restock_building_supply(uuid, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.unlock_building_franchise(uuid, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
