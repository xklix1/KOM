-- ============================================================================
-- Kings of Money (KOM) - Step 5.5
-- Bullion (Gold) Speedups / Instant Finish for Building Upgrades & Forces
-- Curved Balance Pricing + 30s Free-Finish Window + Live Config Tunability
-- 100% Server-Authoritative with Row Locks & UUID v4 Idempotency Keys
-- ============================================================================

-- 1. Extend global economy config with live-tunable speedup pricing
DO $$
BEGIN
  IF to_regclass('public.economy_global_config') IS NOT NULL THEN
    ALTER TABLE public.economy_global_config
      ADD COLUMN IF NOT EXISTS speedup_free_finish_seconds int NOT NULL DEFAULT 30
        CHECK (speedup_free_finish_seconds BETWEEN 0 AND 300),
      ADD COLUMN IF NOT EXISTS speedup_bullion_scale numeric(6,3) NOT NULL DEFAULT 1.000
        CHECK (speedup_bullion_scale > 0),
      ADD COLUMN IF NOT EXISTS speedup_bullion_exponent numeric(6,4) NOT NULL DEFAULT 0.7800
        CHECK (speedup_bullion_exponent BETWEEN 0.3000 AND 1.2000);
  END IF;
END
$$;

-- 2. Deterministic pricing helper matching BullionSpeedupCalculator 1-to-1
-- Examples with defaults (free <= 30s, scale = 1.0, exponent = 0.78):
--   <= 30s -> 0 (Free Finish)
--   5 min  -> ceil(5^0.78) = 4 bullion
--   1 hr   -> ceil(60^0.78) = 25 bullion
--   24 hr  -> ceil(1440^0.78) = 291 bullion
CREATE OR REPLACE FUNCTION public.compute_bullion_speedup_cost(
  p_remaining_seconds int
)
RETURNS int
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_secs int := GREATEST(0, COALESCE(p_remaining_seconds, 0));
  v_free_secs int := 30;
  v_scale numeric := 1.000;
  v_exp numeric := 0.7800;
BEGIN
  IF to_regclass('public.economy_global_config') IS NOT NULL THEN
    SELECT
      COALESCE(c.speedup_free_finish_seconds, 30),
      COALESCE(c.speedup_bullion_scale, 1.000),
      COALESCE(c.speedup_bullion_exponent, 0.7800)
    INTO v_free_secs, v_scale, v_exp
    FROM public.economy_global_config c
    WHERE c.id = 1;
  END IF;

  IF v_secs <= 0 OR v_secs <= v_free_secs THEN
    RETURN 0;
  END IF;

  RETURN GREATEST(
    1,
    CEIL(POWER(v_secs::numeric / 60.0::numeric, v_exp) * v_scale)::int
  );
END;
$$;

-- 3. RPC 1: Instant Finish active building upgrade using Bullion (or free in last 30s)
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
  v_cost int := 0;
  v_bullion bigint := 0;
  v_parent_hq_level int := 1;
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
  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);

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

-- 4. RPC 2: Instant Finish active unit training stack using Bullion
CREATE OR REPLACE FUNCTION public.speedup_unit_training(
  p_unit_type text,
  p_tier int,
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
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

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.training_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_TRAINING:No active unit training in this tier';
  END IF;

  IF v_unit.training_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.training_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.training_count;

  UPDATE public.player_units
  SET ready_count = ready_count + training_count,
      training_count = 0,
      training_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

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
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_training', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 5. RPC 3: Instant Finish active unit healing stack using Bullion
CREATE OR REPLACE FUNCTION public.speedup_unit_healing(
  p_unit_type text,
  p_tier int,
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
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

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.healing_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_HEALING:No active unit healing in this tier';
  END IF;

  IF v_unit.healing_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.healing_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant healing finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.healing_count;

  UPDATE public.player_units
  SET ready_count = ready_count + healing_count,
      healing_count = 0,
      healing_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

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
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_healing', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.compute_bullion_speedup_cost(int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_building_upgrade(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_unit_training(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_unit_healing(text, int, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
