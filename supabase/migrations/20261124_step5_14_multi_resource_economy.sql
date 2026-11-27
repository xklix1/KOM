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
