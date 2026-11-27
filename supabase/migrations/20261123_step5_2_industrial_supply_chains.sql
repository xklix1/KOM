-- ============================================================================
-- Kings of Money (KOM) - Step 5.2 (Milestone 2)
-- 5 Industrial Supply-Chain Sectors & Container Export Cycles
-- (food_factory, car_factory, chip_factory, petrochemicals, rocket_factory)
-- Server-Authoritative Stages (1..3 + Logistics) + Accelerated Batches
-- ============================================================================

-- 1. Centralized live-tunable industrial sector configs
CREATE TABLE IF NOT EXISTS public.industrial_sector_configs (
  building_key text PRIMARY KEY,
  sector_code text UNIQUE NOT NULL,
  sector_name_ar text NOT NULL,
  sector_name_en text NOT NULL,
  product_name_ar text NOT NULL,
  product_name_en text NOT NULL,
  commodity_name_ar text NOT NULL,
  commodity_name_en text NOT NULL,
  stage1_name_ar text NOT NULL,
  stage1_name_en text NOT NULL,
  stage2_name_ar text NOT NULL,
  stage2_name_en text NOT NULL,
  stage3_name_ar text NOT NULL,
  stage3_name_en text NOT NULL,
  logistics_name_ar text NOT NULL,
  logistics_name_en text NOT NULL,
  container_capacity int NOT NULL CHECK (container_capacity > 0),
  max_stage_level int NOT NULL DEFAULT 10 CHECK (max_stage_level BETWEEN 1 AND 30),
  license_cost_cash bigint NOT NULL CHECK (license_cost_cash > 0),
  stage1_base_cost_cash bigint NOT NULL CHECK (stage1_base_cost_cash > 0),
  stage2_base_cost_cash bigint NOT NULL CHECK (stage2_base_cost_cash > 0),
  stage3_base_cost_cash bigint NOT NULL CHECK (stage3_base_cost_cash > 0),
  logistics_base_cost_cash bigint NOT NULL CHECK (logistics_base_cost_cash > 0),
  stage_cost_growth numeric(6,4) NOT NULL DEFAULT 1.3800,
  base_batch_cost_cash bigint NOT NULL CHECK (base_batch_cost_cash > 0),
  unit_export_price_cash bigint NOT NULL CHECK (unit_export_price_cash > 0),
  base_batch_duration_seconds int NOT NULL CHECK (base_batch_duration_seconds >= 60),
  export_bullion_reward int NOT NULL DEFAULT 0 CHECK (export_bullion_reward >= 0),
  enabled boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.industrial_sector_configs (
  building_key,
  sector_code,
  sector_name_ar,
  sector_name_en,
  product_name_ar,
  product_name_en,
  commodity_name_ar,
  commodity_name_en,
  stage1_name_ar,
  stage1_name_en,
  stage2_name_ar,
  stage2_name_en,
  stage3_name_ar,
  stage3_name_en,
  logistics_name_ar,
  logistics_name_en,
  container_capacity,
  max_stage_level,
  license_cost_cash,
  stage1_base_cost_cash,
  stage2_base_cost_cash,
  stage3_base_cost_cash,
  logistics_base_cost_cash,
  stage_cost_growth,
  base_batch_cost_cash,
  unit_export_price_cash,
  base_batch_duration_seconds,
  export_bullion_reward
)
VALUES
  (
    'food_factory',
    'food',
    'الصناعات الغذائية',
    'Food Processing',
    'سلع تموينية وغذائية فاخرة',
    'Premium Packaged Foods',
    'قهوة ومحاصيل راقية',
    'Specialty Coffee & Crops',
    'خط الفرز والطحن',
    'Sorting & Milling',
    'المعالجة والتنقية',
    'Thermal Processing',
    'التعبئة والتغليف المعقم',
    'Sealed Packaging',
    'سلسلة التبريد والتصدير',
    'Cold-Chain Logistics',
    20,
    10,
    25000,
    4500,
    9000,
    16000,
    11000,
    1.3800,
    6000,
    850,
    3600,
    0
  ),
  (
    'car_factory',
    'auto',
    'تجميع السيارات',
    'Auto Assembly',
    'سيارات سيدان وتجارية',
    'Sedan & Fleet Vehicles',
    'قطع غيار وهياكل مركبات',
    'Chassis & Components',
    'كبس الهياكل المعدنية',
    'Chassis Stamping',
    'خط المحركات والنقل',
    'Powertrain Line',
    'التجميع النهائي والاختبار',
    'Final Assembly & QA',
    'ناقلات الشحن المينائية',
    'Fleet Port Carriers',
    8,
    10,
    110000,
    18000,
    36000,
    68000,
    42000,
    1.3800,
    28000,
    9800,
    7200,
    1
  ),
  (
    'chip_factory',
    'semiconductor',
    'أشباه الموصلات',
    'Semiconductors',
    'رقائق كوانتم وسيرفرات AI',
    'Quantum & AI Chips',
    'رقائق ذكاء اصطناعي',
    'AI Silicon Wafers',
    'تنقية شرائح السيليكون',
    'Silicon Wafer Prep',
    'الطباعة الضوئية الدقيقة',
    'EUV Lithography',
    'التغليف الكوانتي والاختبار',
    'Quantum Packaging',
    'حاويات الشحن فائقة الأمان',
    'Clean-Room Export',
    40,
    10,
    210000,
    34000,
    68000,
    128000,
    78000,
    1.3800,
    55000,
    4000,
    10800,
    2
  ),
  (
    'petrochemicals',
    'petrochemical',
    'البتروكيماويات',
    'Petrochemicals',
    'بوليمرات ووقود طائرات عالي النقاوة',
    'Aviation Fuel & Polymers',
    'توربينات ومشتقات بترولية',
    'Refined Derivatives',
    'وحدة التكسير الحراري',
    'Thermal Cracking',
    'مفاعل البلمرة والتنقية',
    'Polymer Synthesis',
    'تكرير الوقود الفائق',
    'High-Octane Refining',
    'ناقلات الصهاريج الدولية',
    'Marine Tanker Ops',
    8,
    10,
    320000,
    52000,
    104000,
    195000,
    118000,
    1.3800,
    85000,
    31500,
    14400,
    3
  ),
  (
    'rocket_factory',
    'aerospace',
    'الصناعات الفضائية',
    'Aerospace Manufacturing',
    'مركبات فضائية ومحطات مدارية',
    'Orbital Craft & Modules',
    'سبائك ومركبات فضائية',
    'Aerospace Alloys',
    'سبك السبائك الفضائية',
    'Alloy Forging',
    'محركات الدفع الصاروخي',
    'Propulsion Assembly',
    'وحدة الملاحة والمدار',
    'Avionics Integration',
    'منصة الشحن المداري الثقيل',
    'Heavy Launch Logistics',
    12,
    10,
    850000,
    135000,
    270000,
    510000,
    310000,
    1.3800,
    220000,
    58000,
    21600,
    5
  )
ON CONFLICT (building_key) DO UPDATE SET
  sector_code = EXCLUDED.sector_code,
  sector_name_ar = EXCLUDED.sector_name_ar,
  sector_name_en = EXCLUDED.sector_name_en,
  product_name_ar = EXCLUDED.product_name_ar,
  product_name_en = EXCLUDED.product_name_en,
  commodity_name_ar = EXCLUDED.commodity_name_ar,
  commodity_name_en = EXCLUDED.commodity_name_en,
  stage1_name_ar = EXCLUDED.stage1_name_ar,
  stage1_name_en = EXCLUDED.stage1_name_en,
  stage2_name_ar = EXCLUDED.stage2_name_ar,
  stage2_name_en = EXCLUDED.stage2_name_en,
  stage3_name_ar = EXCLUDED.stage3_name_ar,
  stage3_name_en = EXCLUDED.stage3_name_en,
  logistics_name_ar = EXCLUDED.logistics_name_ar,
  logistics_name_en = EXCLUDED.logistics_name_en,
  container_capacity = EXCLUDED.container_capacity,
  max_stage_level = EXCLUDED.max_stage_level,
  license_cost_cash = EXCLUDED.license_cost_cash,
  stage1_base_cost_cash = EXCLUDED.stage1_base_cost_cash,
  stage2_base_cost_cash = EXCLUDED.stage2_base_cost_cash,
  stage3_base_cost_cash = EXCLUDED.stage3_base_cost_cash,
  logistics_base_cost_cash = EXCLUDED.logistics_base_cost_cash,
  stage_cost_growth = EXCLUDED.stage_cost_growth,
  base_batch_cost_cash = EXCLUDED.base_batch_cost_cash,
  unit_export_price_cash = EXCLUDED.unit_export_price_cash,
  base_batch_duration_seconds = EXCLUDED.base_batch_duration_seconds,
  export_bullion_reward = EXCLUDED.export_bullion_reward,
  updated_at = now();

ALTER TABLE public.industrial_sector_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'industrial_sector_configs'
      AND policyname = 'industrial_sector_configs_select_auth'
  ) THEN
    CREATE POLICY industrial_sector_configs_select_auth
      ON public.industrial_sector_configs
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.industrial_sector_configs TO authenticated;

-- 2. Per-player industrial sector progress and active container export state
CREATE TABLE IF NOT EXISTS public.player_industrial_sectors (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  building_key text NOT NULL REFERENCES public.industrial_sector_configs(building_key) ON DELETE CASCADE,
  license_unlocked boolean NOT NULL DEFAULT false,
  stage1_level int NOT NULL DEFAULT 0 CHECK (stage1_level >= 0),
  stage2_level int NOT NULL DEFAULT 0 CHECK (stage2_level >= 0),
  stage3_level int NOT NULL DEFAULT 0 CHECK (stage3_level >= 0),
  logistics_level int NOT NULL DEFAULT 0 CHECK (logistics_level >= 0),
  active_batch_started_at timestamptz NULL,
  active_batch_ends_at timestamptz NULL,
  active_batch_containers int NOT NULL DEFAULT 0,
  active_batch_payout_cash bigint NOT NULL DEFAULT 0,
  active_batch_payout_bullion int NOT NULL DEFAULT 0,
  exports_completed int NOT NULL DEFAULT 0,
  total_export_revenue_cash bigint NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, building_key)
);

ALTER TABLE public.player_industrial_sectors ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'player_industrial_sectors'
      AND policyname = 'player_industrial_sectors_select_own'
  ) THEN
    CREATE POLICY player_industrial_sectors_select_own
      ON public.player_industrial_sectors
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_industrial_sectors TO authenticated;

-- 3. Helper: read equipped Gear bonuses safely
CREATE OR REPLACE FUNCTION public.get_player_equipped_gear_bonuses(
  p_user_id uuid
)
RETURNS TABLE (
  build_speed_bonus_bps int,
  cost_reduction_bps int
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_speed int := 0;
  v_cost int := 0;
BEGIN
  IF p_user_id IS NOT NULL AND to_regclass('public.player_gear') IS NOT NULL THEN
    SELECT
      COALESCE(SUM(g.build_speed_bonus_bps), 0)::int,
      LEAST(5000, COALESCE(SUM(g.cost_reduction_bps), 0))::int
    INTO v_speed, v_cost
    FROM public.player_gear g
    WHERE g.user_id = p_user_id
      AND g.is_equipped = true;
  END IF;

  build_speed_bonus_bps := GREATEST(0, COALESCE(v_speed, 0));
  cost_reduction_bps := LEAST(5000, GREATEST(0, COALESCE(v_cost, 0)));
  RETURN NEXT;
EXCEPTION
  WHEN undefined_column THEN
    build_speed_bonus_bps := 0;
    cost_reduction_bps := 0;
    RETURN NEXT;
END;
$$;

-- 4. Pure industrial batch quote calculator (1-to-1 parity with Dart IndustrialSupplyCalculator)
CREATE OR REPLACE FUNCTION public.compute_industrial_sector_quote(
  p_building_key text,
  p_stage1 int,
  p_stage2 int,
  p_stage3 int,
  p_logistics int,
  p_shipping_level int,
  p_import_export_level int,
  p_gear_speed_bps int DEFAULT 0,
  p_gear_cost_bps int DEFAULT 0
)
RETURNS TABLE (
  is_industrial boolean,
  license_cost_cash bigint,
  total_speed_bps int,
  effective_batch_duration_seconds int,
  effective_batch_cost_cash bigint,
  export_payout_cash bigint,
  export_payout_bullion int
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := lower(trim(COALESCE(p_building_key, '')));
  v_cfg public.industrial_sector_configs%ROWTYPE;
  v_clamped_cost_bps int;
  v_stage_bonus_sum int;
  v_logistics_bonus int;
BEGIN
  SELECT * INTO v_cfg
  FROM public.industrial_sector_configs c
  WHERE c.building_key = v_clean_key AND c.enabled = true;

  IF NOT FOUND THEN
    is_industrial := false;
    license_cost_cash := 0;
    total_speed_bps := 0;
    effective_batch_duration_seconds := 0;
    effective_batch_cost_cash := 0;
    export_payout_cash := 0;
    export_payout_bullion := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  is_industrial := true;
  v_clamped_cost_bps := LEAST(5000, GREATEST(0, COALESCE(p_gear_cost_bps, 0)));

  license_cost_cash := GREATEST(
    1::bigint,
    ROUND(
      v_cfg.license_cost_cash::numeric
      * (1.0::numeric - v_clamped_cost_bps::numeric / 10000.0::numeric)
    )::bigint
  );

  total_speed_bps := GREATEST(0, COALESCE(p_gear_speed_bps, 0))
    + GREATEST(0, COALESCE(p_shipping_level, 0)) * 150
    + GREATEST(0, COALESCE(p_import_export_level, 0)) * 200
    + GREATEST(0, COALESCE(p_logistics, 0) - 1) * 350;

  effective_batch_duration_seconds := GREATEST(
    60,
    ROUND(
      v_cfg.base_batch_duration_seconds::numeric
      / (1.0::numeric + total_speed_bps::numeric / 10000.0::numeric)
    )::int
  );

  effective_batch_cost_cash := GREATEST(
    1::bigint,
    ROUND(
      v_cfg.base_batch_cost_cash::numeric
      * (1.0::numeric - v_clamped_cost_bps::numeric / 10000.0::numeric)
    )::bigint
  );

  v_stage_bonus_sum :=
    GREATEST(0, COALESCE(p_stage1, 0) - 1)
    + GREATEST(0, COALESCE(p_stage2, 0) - 1)
    + GREATEST(0, COALESCE(p_stage3, 0) - 1);
  v_logistics_bonus := GREATEST(0, COALESCE(p_logistics, 0) - 1);

  export_payout_cash := ROUND(
    v_cfg.container_capacity::numeric
    * v_cfg.unit_export_price_cash::numeric
    * (1.0::numeric + 0.12::numeric * v_stage_bonus_sum::numeric)
    * (1.0::numeric + 0.08::numeric * v_logistics_bonus::numeric)
  )::bigint;

  export_payout_bullion := v_cfg.export_bullion_reward;

  RETURN NEXT;
END;
$$;

-- 5. RPC 1: Unlock sector license on an owned factory building
CREATE OR REPLACE FUNCTION public.unlock_industrial_sector(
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
  v_owned_count int := 0;
  v_sector public.player_industrial_sectors%ROWTYPE;
  v_gear record;
  v_quote record;
  v_cash bigint := 0;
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
    'SELECT COUNT(*)::int FROM public.player_buildings WHERE %I = $1 AND building_key = $2',
    v_owner_col
  ) INTO v_owned_count USING v_user_id, v_clean_key;

  IF COALESCE(v_owned_count, 0) <= 0 THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Factory building must be constructed first';
  END IF;

  SELECT * INTO v_gear FROM public.get_player_equipped_gear_bonuses(v_user_id);
  SELECT * INTO v_quote
  FROM public.compute_industrial_sector_quote(
    v_clean_key,
    0, 0, 0, 0, 0, 0,
    COALESCE(v_gear.build_speed_bonus_bps, 0),
    COALESCE(v_gear.cost_reduction_bps, 0)
  );

  IF NOT v_quote.is_industrial THEN
    RAISE EXCEPTION 'INVALID_BUILDING_KEY:Building % is not an industrial sector', v_clean_key;
  END IF;

  INSERT INTO public.player_industrial_sectors (user_id, building_key, license_unlocked)
  VALUES (v_user_id, v_clean_key, false)
  ON CONFLICT (user_id, building_key) DO NOTHING;

  SELECT * INTO v_sector
  FROM public.player_industrial_sectors s
  WHERE s.user_id = v_user_id AND s.building_key = v_clean_key
  FOR UPDATE;

  IF v_sector.license_unlocked THEN
    RAISE EXCEPTION 'SECTOR_ALREADY_UNLOCKED:Industrial sector already licensed';
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_quote.license_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for industrial license';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_quote.license_cost_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_industrial_sectors
  SET license_unlocked = true,
      updated_at = v_now
  WHERE user_id = v_user_id AND building_key = v_clean_key;

  v_result := jsonb_build_object(
    'success', true,
    'building_key', v_clean_key,
    'cash_spent', v_quote.license_cost_cash,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'unlock_industrial_sector', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 6. RPC 2: Upgrade sequential industrial stage (1..3 = manufacturing stages, 4 = logistics)
CREATE OR REPLACE FUNCTION public.upgrade_industrial_stage(
  p_building_key text,
  p_stage_index int,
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
  v_stage int := COALESCE(p_stage_index, 1);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_cfg public.industrial_sector_configs%ROWTYPE;
  v_sector public.player_industrial_sectors%ROWTYPE;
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

  IF v_stage NOT BETWEEN 1 AND 4 THEN
    RAISE EXCEPTION 'INVALID_STAGE_INDEX:Stage index must be 1..4';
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
  FROM public.industrial_sector_configs c
  WHERE c.building_key = v_clean_key AND c.enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_BUILDING_KEY:Unknown industrial sector %', v_clean_key;
  END IF;

  SELECT * INTO v_sector
  FROM public.player_industrial_sectors s
  WHERE s.user_id = v_user_id AND s.building_key = v_clean_key
  FOR UPDATE;

  IF NOT FOUND OR NOT v_sector.license_unlocked THEN
    RAISE EXCEPTION 'SECTOR_LOCKED:Unlock sector license first';
  END IF;

  IF (v_stage = 2 AND v_sector.stage1_level < 1)
     OR (v_stage = 3 AND v_sector.stage2_level < 1)
     OR (v_stage = 4 AND v_sector.stage3_level < 1) THEN
    RAISE EXCEPTION 'STAGE_PREREQUISITE_NOT_MET:Previous manufacturing stage must reach level 1 first';
  END IF;

  IF v_stage = 1 THEN
    v_curr_level := v_sector.stage1_level;
    v_base_cost := v_cfg.stage1_base_cost_cash;
  ELSIF v_stage = 2 THEN
    v_curr_level := v_sector.stage2_level;
    v_base_cost := v_cfg.stage2_base_cost_cash;
  ELSIF v_stage = 3 THEN
    v_curr_level := v_sector.stage3_level;
    v_base_cost := v_cfg.stage3_base_cost_cash;
  ELSE
    v_curr_level := v_sector.logistics_level;
    v_base_cost := v_cfg.logistics_base_cost_cash;
  END IF;

  IF v_curr_level >= v_cfg.max_stage_level THEN
    RAISE EXCEPTION 'MAX_STAGE_LEVEL:Stage already at maximum level %', v_cfg.max_stage_level;
  END IF;

  SELECT * INTO v_gear FROM public.get_player_equipped_gear_bonuses(v_user_id);
  v_clamped_cost_bps := LEAST(5000, GREATEST(0, COALESCE(v_gear.cost_reduction_bps, 0)));

  v_upgrade_cost := GREATEST(
    1::bigint,
    ROUND(
      v_base_cost::numeric
      * POWER(v_cfg.stage_cost_growth, v_curr_level)
      * (1.0::numeric - v_clamped_cost_bps::numeric / 10000.0::numeric)
    )::bigint
  );

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_upgrade_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance for stage upgrade';
  END IF;

  v_new_level := v_curr_level + 1;

  UPDATE public.player_profiles
  SET cash = cash - v_upgrade_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_industrial_sectors
  SET stage1_level = CASE WHEN v_stage = 1 THEN v_new_level ELSE stage1_level END,
      stage2_level = CASE WHEN v_stage = 2 THEN v_new_level ELSE stage2_level END,
      stage3_level = CASE WHEN v_stage = 3 THEN v_new_level ELSE stage3_level END,
      logistics_level = CASE WHEN v_stage = 4 THEN v_new_level ELSE logistics_level END,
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
    'stage_index', v_stage,
    'new_level', v_new_level,
    'cash_spent', v_upgrade_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'upgrade_industrial_stage', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 7. RPC 3: Start accelerated container export batch
CREATE OR REPLACE FUNCTION public.start_industrial_export_batch(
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
  v_sector public.player_industrial_sectors%ROWTYPE;
  v_shipping_level int := 0;
  v_import_export_level int := 0;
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

  SELECT * INTO v_sector
  FROM public.player_industrial_sectors s
  WHERE s.user_id = v_user_id AND s.building_key = v_clean_key
  FOR UPDATE;

  IF NOT FOUND OR NOT v_sector.license_unlocked THEN
    RAISE EXCEPTION 'SECTOR_LOCKED:Unlock sector license first';
  END IF;

  IF v_sector.stage1_level < 1
     OR v_sector.stage2_level < 1
     OR v_sector.stage3_level < 1
     OR v_sector.logistics_level < 1 THEN
    RAISE EXCEPTION 'STAGES_INCOMPLETE:All 3 stages and logistics unit must reach level 1 first';
  END IF;

  IF v_sector.active_batch_ends_at IS NOT NULL THEN
    RAISE EXCEPTION 'BATCH_ALREADY_ACTIVE:Container export batch already in progress or ready to claim';
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT
       COALESCE(MAX(CASE WHEN building_key = ''shipping_company'' THEN level END), 0)::int,
       COALESCE(MAX(CASE WHEN building_key = ''import_export'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_shipping_level, v_import_export_level USING v_user_id;

  SELECT * INTO v_gear FROM public.get_player_equipped_gear_bonuses(v_user_id);

  SELECT * INTO v_quote
  FROM public.compute_industrial_sector_quote(
    v_clean_key,
    v_sector.stage1_level,
    v_sector.stage2_level,
    v_sector.stage3_level,
    v_sector.logistics_level,
    COALESCE(v_shipping_level, 0),
    COALESCE(v_import_export_level, 0),
    COALESCE(v_gear.build_speed_bonus_bps, 0),
    COALESCE(v_gear.cost_reduction_bps, 0)
  );

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_quote.effective_batch_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to prepare container batch';
  END IF;

  v_ends_at := v_now + make_interval(secs => v_quote.effective_batch_duration_seconds);

  UPDATE public.player_profiles
  SET cash = cash - v_quote.effective_batch_cost_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_industrial_sectors
  SET active_batch_started_at = v_now,
      active_batch_ends_at = v_ends_at,
      active_batch_containers = 1,
      active_batch_payout_cash = v_quote.export_payout_cash,
      active_batch_payout_bullion = v_quote.export_payout_bullion,
      updated_at = v_now
  WHERE user_id = v_user_id AND building_key = v_clean_key;

  v_result := jsonb_build_object(
    'success', true,
    'building_key', v_clean_key,
    'cash_spent', v_quote.effective_batch_cost_cash,
    'duration_seconds', v_quote.effective_batch_duration_seconds,
    'payout_cash', v_quote.export_payout_cash,
    'payout_bullion', v_quote.export_payout_bullion,
    'active_batch_ends_at', v_ends_at,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_industrial_export_batch', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 8. RPC 4: Claim completed container export payout
CREATE OR REPLACE FUNCTION public.claim_industrial_export_batch(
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
  v_profile_json jsonb;
  v_sector public.player_industrial_sectors%ROWTYPE;
  v_payout_cash bigint := 0;
  v_payout_bullion int := 0;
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

  SELECT * INTO v_sector
  FROM public.player_industrial_sectors s
  WHERE s.user_id = v_user_id AND s.building_key = v_clean_key
  FOR UPDATE;

  IF NOT FOUND OR v_sector.active_batch_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_BATCH:No active container batch found';
  END IF;

  IF v_sector.active_batch_ends_at > v_now THEN
    RAISE EXCEPTION 'BATCH_NOT_READY:Container shipment is still processing';
  END IF;

  v_payout_cash := GREATEST(0::bigint, COALESCE(v_sector.active_batch_payout_cash, 0));
  v_payout_bullion := GREATEST(0, COALESCE(v_sector.active_batch_payout_bullion, 0));

  UPDATE public.player_profiles
  SET cash = cash + v_payout_cash,
      bullion = bullion + v_payout_bullion
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_industrial_sectors
  SET active_batch_started_at = NULL,
      active_batch_ends_at = NULL,
      active_batch_containers = 0,
      active_batch_payout_cash = 0,
      active_batch_payout_bullion = 0,
      exports_completed = exports_completed + 1,
      total_export_revenue_cash = total_export_revenue_cash + v_payout_cash,
      updated_at = v_now
  WHERE user_id = v_user_id AND building_key = v_clean_key;

  v_result := jsonb_build_object(
    'success', true,
    'building_key', v_clean_key,
    'collected_cash', v_payout_cash,
    'collected_bullion', v_payout_bullion,
    'exports_completed', v_sector.exports_completed + 1,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_industrial_export_batch', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_player_equipped_gear_bonuses(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_industrial_sector_quote(text, int, int, int, int, int, int, int, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.unlock_industrial_sector(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_industrial_stage(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_industrial_export_batch(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_industrial_export_batch(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
