-- ============================================================================
-- Kings of Money (KOM) - Combined Idempotent Update Bundle (Step 4.5 -> 5.5)
-- Paste or upload this single file into Supabase SQL Editor and click Run.
-- ============================================================================

-- >>> BEGIN 20261123_step4_5_world_map_profile_id_fix.sql <<<
-- Step 4.5: Fix World Map player_profiles p.id lookup compatibility, schema sync trigger, and grants

DO $$
DECLARE
  v_has_id boolean := false;
  v_has_user_id boolean := false;
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    ALTER TABLE public.player_profiles
      ADD COLUMN IF NOT EXISTS map_x int NULL CHECK (map_x IS NULL OR map_x BETWEEN 0 AND 199),
      ADD COLUMN IF NOT EXISTS map_y int NULL CHECK (map_y IS NULL OR map_y BETWEEN 0 AND 199),
      ADD COLUMN IF NOT EXISTS shield_ends_at timestamptz NULL;

    SELECT EXISTS (
      SELECT 1
      FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'id'
    ) INTO v_has_id;

    SELECT EXISTS (
      SELECT 1
      FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'user_id'
    ) INTO v_has_user_id;

    IF v_has_user_id AND NOT v_has_id THEN
      ALTER TABLE public.player_profiles ADD COLUMN id uuid NULL;
      EXECUTE 'UPDATE public.player_profiles SET id = user_id WHERE id IS NULL';
      CREATE UNIQUE INDEX IF NOT EXISTS idx_player_profiles_id_compat
        ON public.player_profiles (id)
        WHERE id IS NOT NULL;
    ELSIF v_has_id AND NOT v_has_user_id THEN
      ALTER TABLE public.player_profiles ADD COLUMN user_id uuid NULL;
      EXECUTE 'UPDATE public.player_profiles SET user_id = id WHERE user_id IS NULL';
      CREATE UNIQUE INDEX IF NOT EXISTS idx_player_profiles_user_id_compat
        ON public.player_profiles (user_id)
        WHERE user_id IS NOT NULL;
    ELSIF v_has_id AND v_has_user_id THEN
      EXECUTE 'UPDATE public.player_profiles SET id = user_id WHERE id IS NULL AND user_id IS NOT NULL';
      EXECUTE 'UPDATE public.player_profiles SET user_id = id WHERE user_id IS NULL AND id IS NOT NULL';
    END IF;
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.sync_player_profiles_id_and_user_id()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.id IS NULL AND NEW.user_id IS NOT NULL THEN
    NEW.id := NEW.user_id;
  ELSIF NEW.user_id IS NULL AND NEW.id IS NOT NULL THEN
    NEW.user_id := NEW.id;
  END IF;
  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'id'
    )
    AND EXISTS (
      SELECT 1
      FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'user_id'
    ) THEN
    DROP TRIGGER IF EXISTS trg_player_profiles_sync_id_user_id ON public.player_profiles;
    CREATE TRIGGER trg_player_profiles_sync_id_user_id
      BEFORE INSERT OR UPDATE ON public.player_profiles
      FOR EACH ROW
      EXECUTE FUNCTION public.sync_player_profiles_id_and_user_id();
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.ensure_player_map_hq()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_has_id boolean := false;
  v_has_user_id boolean := false;
  v_has_b_user_id boolean := false;
  v_has_b_player_id boolean := false;
  v_profile_json jsonb;
  v_hq_level int := 1;
  v_building_hq_level int := 1;
  v_owner_name text;
  v_account_code text;
  v_owner_power bigint := 0;
  v_map_x int;
  v_map_y int;
  v_shield_ends_at timestamptz;
  v_tile public.world_map_tiles%ROWTYPE;
  v_attempt int;
  v_h1 int;
  v_h2 int;
  v_radius int;
  v_angle double precision;
  v_cand_x int;
  v_cand_y int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_profiles'
      AND column_name = 'id'
  ) INTO v_has_id;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_profiles'
      AND column_name = 'user_id'
  ) INTO v_has_user_id;

  IF v_has_id AND v_has_user_id THEN
    EXECUTE 'SELECT to_jsonb(p) FROM public.player_profiles p WHERE p.user_id = $1 OR p.id = $1 LIMIT 1 FOR UPDATE'
      INTO v_profile_json
      USING v_user_id;
  ELSIF v_has_user_id THEN
    EXECUTE 'SELECT to_jsonb(p) FROM public.player_profiles p WHERE p.user_id = $1 LIMIT 1 FOR UPDATE'
      INTO v_profile_json
      USING v_user_id;
  ELSIF v_has_id THEN
    EXECUTE 'SELECT to_jsonb(p) FROM public.player_profiles p WHERE p.id = $1 LIMIT 1 FOR UPDATE'
      INTO v_profile_json
      USING v_user_id;
  ELSE
    RAISE EXCEPTION 'player_profiles key column not found';
  END IF;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'user_id'
  ) INTO v_has_b_user_id;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'player_id'
  ) INTO v_has_b_player_id;

  IF v_has_b_user_id THEN
    EXECUTE 'SELECT COALESCE(MAX(b.level), 1) FROM public.player_buildings b WHERE b.user_id = $1 AND b.building_key = ''parent_hq'''
      INTO v_building_hq_level
      USING v_user_id;
  ELSIF v_has_b_player_id THEN
    EXECUTE 'SELECT COALESCE(MAX(b.level), 1) FROM public.player_buildings b WHERE b.player_id = $1 AND b.building_key = ''parent_hq'''
      INTO v_building_hq_level
      USING v_user_id;
  END IF;

  v_hq_level := GREATEST(
    COALESCE(NULLIF(v_profile_json->>'hq_level', '')::int, 1),
    COALESCE(v_building_hq_level, 1)
  );
  v_owner_name := COALESCE(
    NULLIF(v_profile_json->>'company_name', ''),
    NULLIF(v_profile_json->>'display_name', ''),
    'شركة ناشئة'
  );
  v_account_code := COALESCE(
    NULLIF(v_profile_json->>'account_code', ''),
    'KOM-' || upper(substr(v_user_id::text, 1, 8))
  );
  v_owner_power := COALESCE(NULLIF(v_profile_json->>'power_score', '')::bigint, 0);
  v_shield_ends_at := NULLIF(v_profile_json->>'shield_ends_at', '')::timestamptz;
  v_map_x := NULLIF(v_profile_json->>'map_x', '')::int;
  v_map_y := NULLIF(v_profile_json->>'map_y', '')::int;

  IF v_map_x IS NOT NULL AND v_map_y IS NOT NULL THEN
    SELECT *
    INTO v_tile
    FROM public.world_map_tiles t
    WHERE t.x = v_map_x
      AND t.y = v_map_y
      AND t.tile_type = 'player_hq';

    IF FOUND THEN
      UPDATE public.world_map_tiles
      SET
        level = v_hq_level,
        owner_user_id = v_user_id,
        owner_name = v_owner_name,
        owner_account_code = v_account_code,
        owner_power = v_owner_power,
        shield_ends_at = v_shield_ends_at,
        updated_at = timezone('utc', now())
      WHERE x = v_map_x AND y = v_map_y
      RETURNING * INTO v_tile;

      RETURN to_jsonb(v_tile);
    END IF;
  END IF;

  FOR v_attempt IN 0..250
  LOOP
    v_h1 := abs(hashtext(v_user_id::text || ':rx:' || v_attempt::text));
    v_h2 := abs(hashtext(v_user_id::text || ':ang:' || v_attempt::text));
    v_radius := 30 + (v_h1 % 53);
    v_angle := ((v_h2 % 3600) / 3600.0) * (2.0 * pi());

    v_cand_x := GREATEST(2, LEAST(197, 100 + ROUND(v_radius * cos(v_angle))::int));
    v_cand_y := GREATEST(2, LEAST(197, 100 + ROUND(v_radius * sin(v_angle))::int));

    IF v_cand_x BETWEEN 99 AND 101 AND v_cand_y BETWEEN 99 AND 101 THEN
      CONTINUE;
    END IF;

    PERFORM public.seed_world_map_chunk(v_cand_x / 10, v_cand_y / 10);

    IF EXISTS (
      SELECT 1 FROM public.world_map_tiles t WHERE t.x = v_cand_x AND t.y = v_cand_y
    ) THEN
      CONTINUE;
    END IF;

    INSERT INTO public.world_map_tiles (
      x,
      y,
      tile_type,
      level,
      owner_user_id,
      owner_name,
      owner_account_code,
      owner_power,
      shield_ends_at
    )
    VALUES (
      v_cand_x,
      v_cand_y,
      'player_hq',
      v_hq_level,
      v_user_id,
      v_owner_name,
      v_account_code,
      v_owner_power,
      v_shield_ends_at
    )
    ON CONFLICT (x, y) DO NOTHING
    RETURNING * INTO v_tile;

    IF v_tile.x IS NOT NULL THEN
      IF v_has_id AND v_has_user_id THEN
        EXECUTE 'UPDATE public.player_profiles SET map_x = $1, map_y = $2 WHERE user_id = $3 OR id = $3'
          USING v_cand_x, v_cand_y, v_user_id;
      ELSIF v_has_user_id THEN
        EXECUTE 'UPDATE public.player_profiles SET map_x = $1, map_y = $2 WHERE user_id = $3'
          USING v_cand_x, v_cand_y, v_user_id;
      ELSE
        EXECUTE 'UPDATE public.player_profiles SET map_x = $1, map_y = $2 WHERE id = $3'
          USING v_cand_x, v_cand_y, v_user_id;
      END IF;

      RETURN to_jsonb(v_tile);
    END IF;
  END LOOP;

  RAISE EXCEPTION 'Unable to allocate HQ map coordinate right now';
END;
$$;

DO $$
DECLARE
  v_fn text;
  v_rpc_sigs text[] := ARRAY[
    'public.ensure_player_map_hq()',
    'public.get_world_map_viewport(int, int, int, int)',
    'public.save_map_bookmark(int, int, text, text)',
    'public.delete_map_bookmark(int, int)',
    'public.get_combat_overview()'
  ];
BEGIN
  GRANT USAGE ON SCHEMA public TO anon, authenticated;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    INSERT INTO public.world_map_tiles (
      x,
      y,
      tile_type,
      level,
      owner_name,
      occupant_title,
      metadata
    )
    VALUES (
      100,
      100,
      'global_exchange',
      30,
      'البورصة العالمية',
      'ملك المال',
      jsonb_build_object('zone', 'central_exchange', 'plaza_radius', 1)
    )
    ON CONFLICT (x, y) DO NOTHING;

    GRANT SELECT ON TABLE public.world_map_tiles TO authenticated;
  END IF;

  IF to_regclass('public.world_map_bookmarks') IS NOT NULL THEN
    GRANT SELECT ON TABLE public.world_map_bookmarks TO authenticated;
  END IF;

  FOREACH v_fn IN ARRAY v_rpc_sigs LOOP
    IF to_regprocedure(v_fn) IS NOT NULL THEN
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_fn);
    END IF;
  END LOOP;
END
$$;
-- >>> END 20261123_step4_5_world_map_profile_id_fix.sql <<<

-- >>> BEGIN 20261123_step4_6_game_logic_and_upgrade_sync.sql <<<
-- ============================================================================
-- Kings of Money (KOM) - Step 4.6
-- Server-Authoritative Building Upgrade Parity, UTC Clock Fix & Overview Sync
-- ============================================================================

-- 1. Fix server_now() to return true UTC timestamptz without naive session shift
CREATE OR REPLACE FUNCTION public.server_now()
RETURNS timestamptz
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT now();
$$;

REVOKE ALL ON FUNCTION public.server_now() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.server_now() TO anon, authenticated;

-- 2. Idempotent schema compatibility on player_profiles, player_buildings & idempotency log
DO $$
DECLARE
  v_has_id boolean := false;
  v_has_user_id boolean := false;
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    ALTER TABLE public.player_profiles
      ADD COLUMN IF NOT EXISTS hq_level int NOT NULL DEFAULT 1,
      ADD COLUMN IF NOT EXISTS cash bigint NOT NULL DEFAULT 25000,
      ADD COLUMN IF NOT EXISTS bullion bigint NOT NULL DEFAULT 50,
      ADD COLUMN IF NOT EXISTS power_score int NOT NULL DEFAULT 0,
      ADD COLUMN IF NOT EXISTS shield_ends_at timestamptz NULL,
      ADD COLUMN IF NOT EXISTS map_x int NULL,
      ADD COLUMN IF NOT EXISTS map_y int NULL;

    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'id'
    ) INTO v_has_id;

    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'user_id'
    ) INTO v_has_user_id;

    IF v_has_user_id AND NOT v_has_id THEN
      ALTER TABLE public.player_profiles ADD COLUMN id uuid NULL;
      EXECUTE 'UPDATE public.player_profiles SET id = user_id WHERE id IS NULL AND user_id IS NOT NULL';
      CREATE UNIQUE INDEX IF NOT EXISTS idx_player_profiles_id_compat
        ON public.player_profiles (id)
        WHERE id IS NOT NULL;
    ELSIF v_has_id AND NOT v_has_user_id THEN
      ALTER TABLE public.player_profiles ADD COLUMN user_id uuid NULL;
      EXECUTE 'UPDATE public.player_profiles SET user_id = id WHERE user_id IS NULL AND id IS NOT NULL';
      CREATE UNIQUE INDEX IF NOT EXISTS idx_player_profiles_user_id_compat
        ON public.player_profiles (user_id)
        WHERE user_id IS NOT NULL;
    ELSIF v_has_id AND v_has_user_id THEN
      EXECUTE 'UPDATE public.player_profiles SET id = user_id WHERE id IS NULL AND user_id IS NOT NULL';
      EXECUTE 'UPDATE public.player_profiles SET user_id = id WHERE user_id IS NULL AND id IS NOT NULL';
    END IF;
  END IF;

  IF to_regclass('public.player_buildings') IS NOT NULL THEN
    ALTER TABLE public.player_buildings
      ADD COLUMN IF NOT EXISTS is_upgrading boolean NOT NULL DEFAULT false,
      ADD COLUMN IF NOT EXISTS target_level int NULL,
      ADD COLUMN IF NOT EXISTS upgrade_started_at timestamptz NULL,
      ADD COLUMN IF NOT EXISTS upgrade_ends_at timestamptz NULL,
      ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'idle',
      ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.sync_player_profiles_id_and_user_id()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.id IS NULL AND NEW.user_id IS NOT NULL THEN
    NEW.id := NEW.user_id;
  ELSIF NEW.user_id IS NULL AND NEW.id IS NOT NULL THEN
    NEW.user_id := NEW.id;
  END IF;
  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'id'
    )
    AND EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'user_id'
    ) THEN
    DROP TRIGGER IF EXISTS trg_player_profiles_sync_id_user_id ON public.player_profiles;
    CREATE TRIGGER trg_player_profiles_sync_id_user_id
      BEFORE INSERT OR UPDATE ON public.player_profiles
      FOR EACH ROW
      EXECUTE FUNCTION public.sync_player_profiles_id_and_user_id();
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.mutation_idempotency_keys (
  idempotency_key uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  action text NOT NULL,
  response jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.mutation_idempotency_keys ENABLE ROW LEVEL SECURITY;

-- 3. Canonical Building Upgrade Formula Quote (100% parity with BuildingCatalog & GearBonusCalculator)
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
  v_base_cost_seed int;
  v_base_secs_seed int;
  v_t int;
  v_speed_bps int := 0;
  v_cost_bps int := 0;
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
    WHEN 'parent_hq' THEN
      v_base_cost_seed := 1200;
      v_base_secs_seed := 45;
    WHEN 'kiosk' THEN
      v_base_cost_seed := 500;
      v_base_secs_seed := 20;
    WHEN 'coffee_cart' THEN
      v_base_cost_seed := 750;
      v_base_secs_seed := 30;
    WHEN 'farm' THEN
      v_base_cost_seed := 2400;
      v_base_secs_seed := 120;
    WHEN 'supermarket' THEN
      v_base_cost_seed := 4800;
      v_base_secs_seed := 240;
    WHEN 'software_company' THEN
      v_base_cost_seed := 8500;
      v_base_secs_seed := 360;
    WHEN 'shipping_company' THEN
      v_base_cost_seed := 14000;
      v_base_secs_seed := 600;
    ELSE
      RAISE EXCEPTION 'Invalid building key: %', v_clean_key;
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
      LEAST(5000, COALESCE(SUM(g.cost_reduction_bps), 0))::int
    INTO v_speed_bps, v_cost_bps
    FROM public.player_gear g
    WHERE g.user_id = p_user_id
      AND g.is_equipped = true;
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

-- 4. Authoritative Building Upgrade Finalizer & Build Queue Cleaner
CREATE OR REPLACE FUNCTION public.complete_building_upgrades()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_has_user_id boolean := false;
  v_has_player_id boolean := false;
  v_owner_col text;
  v_completed int := 0;
  v_parent_hq_level int := 1;
  v_has_bq_user_id boolean := false;
  v_has_bq_player_id boolean := false;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN jsonb_build_object('success', true, 'completed_count', 0, 'server_now_utc', v_now);
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
  ) INTO v_has_player_id;

  IF v_has_user_id THEN
    v_owner_col := 'user_id';
  ELSIF v_has_player_id THEN
    v_owner_col := 'player_id';
  ELSE
    RAISE EXCEPTION 'player_buildings owner column not found';
  END IF;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET level = LEAST(30, GREATEST(level + 1, COALESCE(target_level, level + 1))),
         is_upgrading = false,
         status = ''idle'',
         target_level = NULL,
         upgrade_started_at = NULL,
         upgrade_ends_at = NULL,
         updated_at = $1
     WHERE %I = $2
       AND upgrade_ends_at IS NOT NULL
       AND upgrade_ends_at <= $1',
    v_owner_col
  ) USING v_now, v_user_id;

  GET DIAGNOSTICS v_completed = ROW_COUNT;

  IF to_regclass('public.build_queue') IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'build_queue' AND column_name = 'user_id'
    ) INTO v_has_bq_user_id;
    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'build_queue' AND column_name = 'player_id'
    ) INTO v_has_bq_player_id;

    IF v_has_bq_user_id THEN
      BEGIN
        DELETE FROM public.build_queue
        WHERE user_id = v_user_id
          AND COALESCE(upgrade_ends_at, ends_at, finishes_at, completes_at, v_now) <= v_now;
      EXCEPTION
        WHEN undefined_column THEN
          DELETE FROM public.build_queue WHERE user_id = v_user_id;
      END;
    ELSIF v_has_bq_player_id THEN
      DELETE FROM public.build_queue WHERE player_id = v_user_id;
    END IF;
  END IF;

  EXECUTE format(
    'SELECT COALESCE(MAX(level), 1)
     FROM public.player_buildings
     WHERE %I = $1 AND building_key = ''parent_hq''',
    v_owner_col
  ) INTO v_parent_hq_level USING v_user_id;

  UPDATE public.player_profiles
  SET hq_level = GREATEST(COALESCE(hq_level, 1), COALESCE(v_parent_hq_level, 1))
  WHERE id = v_user_id OR user_id = v_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET level = GREATEST(COALESCE(level, 1), COALESCE(v_parent_hq_level, 1)),
        updated_at = v_now
    WHERE owner_user_id = v_user_id
      AND tile_type = 'player_hq';
  END IF;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'completed_count', v_completed,
    'hq_level', COALESCE(v_parent_hq_level, 1),
    'server_now_utc', v_now
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.finalize_building_upgrades()
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.complete_building_upgrades();
$$;

-- 5. Drop conflicting legacy overloads and deploy canonical start_building_upgrade
DO $$
DECLARE
  v_proc record;
BEGIN
  FOR v_proc IN
    SELECT pg_get_function_identity_arguments(p.oid) AS arg_list
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'start_building_upgrade'
  LOOP
    EXECUTE format('DROP FUNCTION IF EXISTS public.start_building_upgrade(%s)', v_proc.arg_list);
  END LOOP;
END
$$;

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
  v_has_user_id boolean := false;
  v_has_player_id boolean := false;
  v_owner_col text;
  v_profile_json jsonb;
  v_building_json jsonb;
  v_building_key text;
  v_current_level int;
  v_active_count int := 0;
  v_parent_hq_level int := 1;
  v_quote record;
  v_cash bigint := 0;
  v_ends_at timestamptz;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  -- Finalize any due building upgrade before checking queue occupancy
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

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
  ) INTO v_has_player_id;

  IF v_has_user_id THEN
    v_owner_col := 'user_id';
  ELSIF v_has_player_id THEN
    v_owner_col := 'player_id';
  ELSE
    RAISE EXCEPTION 'player_buildings owner column not found';
  END IF;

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

  IF v_building_key <> 'parent_hq' AND (v_current_level + 1) > v_parent_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Cannot exceed Parent HQ level %', v_parent_hq_level;
  END IF;

  SELECT *
  INTO v_quote
  FROM public.compute_building_upgrade_quote(v_building_key, v_current_level, v_user_id);

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_quote.effective_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance for upgrade';
  END IF;

  v_ends_at := v_now + make_interval(secs => v_quote.effective_duration_seconds);

  UPDATE public.player_profiles
  SET cash = cash - v_quote.effective_cash_cost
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
    INSERT INTO public.mutation_idempotency_keys (
      idempotency_key,
      user_id,
      action,
      response
    )
    VALUES (
      v_idem_uuid,
      v_user_id,
      'start_building_upgrade',
      v_result
    )
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 6. Harden get_combat_overview() against id/user_id differences when combat tables exist
DO $$
BEGIN
  IF to_regclass('public.player_units') IS NOT NULL
    AND to_regclass('public.player_city_defenses') IS NOT NULL THEN
    EXECUTE $fn$
      CREATE OR REPLACE FUNCTION public.get_combat_overview()
      RETURNS jsonb
      LANGUAGE plpgsql
      SECURITY DEFINER
      SET search_path = public
      AS $inner$
      DECLARE
        v_user_id uuid := auth.uid();
        v_now timestamptz := now();
        v_profile jsonb;
        v_building_hq int := 1;
        v_effective_hq int := 1;
        v_defense public.player_city_defenses%ROWTYPE;
        v_units jsonb := '[]'::jsonb;
        v_marches jsonb := '[]'::jsonb;
        v_rallies jsonb := '[]'::jsonb;
        v_reports jsonb := '[]'::jsonb;
      BEGIN
        IF v_user_id IS NULL THEN
          RAISE EXCEPTION 'Unauthenticated request';
        END IF;

        PERFORM public.complete_building_upgrades();
        PERFORM public.claim_completed_training();
        PERFORM public.claim_completed_healing();
        PERFORM public.resolve_due_marches();
        v_defense := public.ensure_defense_row(v_user_id);

        SELECT to_jsonb(p)
        INTO v_profile
        FROM public.player_profiles p
        WHERE p.id = v_user_id OR p.user_id = v_user_id
        LIMIT 1;

        SELECT COALESCE(MAX(b.level), 1)
        INTO v_building_hq
        FROM public.player_buildings b
        WHERE b.user_id = v_user_id
          AND b.building_key = 'parent_hq';

        v_effective_hq := GREATEST(
          COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1),
          COALESCE(v_building_hq, 1)
        );

        IF v_profile IS NULL THEN
          v_profile := jsonb_build_object(
            'id', v_user_id,
            'hq_level', v_effective_hq
          );
        END IF;

        SELECT COALESCE(jsonb_agg(to_jsonb(u) ORDER BY u.unit_type, u.tier), '[]'::jsonb)
        INTO v_units
        FROM public.player_units u
        WHERE u.user_id = v_user_id;

        SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC), '[]'::jsonb)
        INTO v_marches
        FROM public.world_marches m
        WHERE m.status IN ('marching', 'returning')
           OR (m.owner_user_id = v_user_id AND m.created_at >= v_now - interval '24 hours');

        SELECT COALESCE(jsonb_agg(
          to_jsonb(r) || jsonb_build_object(
            'members', COALESCE((
              SELECT jsonb_agg(to_jsonb(rm) ORDER BY rm.joined_at ASC)
              FROM public.world_rally_members rm
              WHERE rm.rally_id = r.id
            ), '[]'::jsonb)
          )
          ORDER BY r.created_at DESC
        ), '[]'::jsonb)
        INTO v_rallies
        FROM public.world_rallies r
        WHERE r.status IN ('preparing', 'marching');

        SELECT COALESCE(jsonb_agg(to_jsonb(br) ORDER BY br.created_at DESC), '[]'::jsonb)
        INTO v_reports
        FROM (
          SELECT * FROM public.battle_reports
          WHERE user_id = v_user_id
          ORDER BY created_at DESC
          LIMIT 40
        ) br;

        RETURN jsonb_build_object(
          'server_now_utc', v_now,
          'profile', jsonb_set(v_profile, '{hq_level}', to_jsonb(v_effective_hq), true),
          'defense', to_jsonb(v_defense),
          'units', v_units,
          'marches', v_marches,
          'rallies', v_rallies,
          'reports', v_reports
        );
      END;
      $inner$;
    $fn$;
  END IF;
END
$$;

-- 7. Refresh privileges & reload PostgREST schema cache
DO $$
DECLARE
  v_tbl text;
  v_tables text[] := ARRAY[
    'player_profiles',
    'player_buildings',
    'player_gear',
    'build_queue',
    'player_units',
    'player_city_defenses',
    'world_rallies',
    'world_rally_members',
    'world_marches',
    'battle_reports',
    'world_map_tiles',
    'world_map_bookmarks'
  ];
  v_proc record;
BEGIN
  GRANT USAGE ON SCHEMA public TO anon, authenticated;

  FOREACH v_tbl IN ARRAY v_tables LOOP
    IF to_regclass('public.' || v_tbl) IS NOT NULL THEN
      EXECUTE format('GRANT SELECT ON TABLE public.%I TO authenticated', v_tbl);
    END IF;
  END LOOP;

  FOR v_proc IN
    SELECT
      n.nspname AS schema_name,
      p.proname AS func_name,
      pg_get_function_identity_arguments(p.oid) AS arg_list
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prokind = 'f'
      AND p.prorettype <> 'trigger'::regtype
      AND p.proname NOT IN ('credit_verified_iap_purchase')
  LOOP
    EXECUTE format(
      'GRANT EXECUTE ON FUNCTION %I.%I(%s) TO authenticated',
      v_proc.schema_name,
      v_proc.func_name,
      v_proc.arg_list
    );
  END LOOP;
END
$$;

NOTIFY pgrst, 'reload schema';
-- >>> END 20261123_step4_6_game_logic_and_upgrade_sync.sql <<<

-- >>> BEGIN 20261123_step4_7_expansion_buildings_and_catalog.sql <<<
-- ============================================================================
-- Kings of Money (KOM) - Step 4.7
-- Full 26-Building Catalog Parity (Starter 7 + Support 5 + Expansion 14)
-- Authoritative Construction & Upgrade Quotes (Lv 1-30)
-- ============================================================================

-- 1. Canonical HQ unlock requirements for all 26 playable buildings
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
    WHEN 'supermarket' THEN 1
    WHEN 'software_company' THEN 1
    WHEN 'shipping_company' THEN 1
    WHEN 'research_center' THEN 4
    WHEN 'hr_office' THEN 5
    WHEN 'storage' THEN 6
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

-- 2. Extend category resolver safely for all 26 building keys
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

-- 3. Replace compute_building_upgrade_quote supporting all 26 buildings (100% parity with BuildingCatalog)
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
      LEAST(5000, COALESCE(SUM(g.cost_reduction_bps), 0))::int
    INTO v_speed_bps, v_cost_bps
    FROM public.player_gear g
    WHERE g.user_id = p_user_id
      AND g.is_equipped = true;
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

-- 4. Update start_building_upgrade check so expansion/support buildings respect unlock_hq_level too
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
  v_has_user_id boolean := false;
  v_has_player_id boolean := false;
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

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
  ) INTO v_has_player_id;

  IF v_has_user_id THEN
    v_owner_col := 'user_id';
  ELSIF v_has_player_id THEN
    v_owner_col := 'player_id';
  ELSE
    RAISE EXCEPTION 'player_buildings owner column not found';
  END IF;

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
  IF v_cash < v_quote.effective_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance for upgrade';
  END IF;

  v_ends_at := v_now + make_interval(secs => v_quote.effective_duration_seconds);

  UPDATE public.player_profiles
  SET cash = cash - v_quote.effective_cash_cost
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
    INSERT INTO public.mutation_idempotency_keys (
      idempotency_key,
      user_id,
      action,
      response
    )
    VALUES (
      v_idem_uuid,
      v_user_id,
      'start_building_upgrade',
      v_result
    )
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 5. Server-authoritative construction RPC for Support (5) & Expansion (14) buildings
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
  v_has_user_id boolean := false;
  v_has_player_id boolean := false;
  v_owner_col text;
  v_profile_json jsonb;
  v_existing_count int := 0;
  v_parent_hq_level int := 1;
  v_required_hq int;
  v_quote record;
  v_cash bigint := 0;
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

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
  ) INTO v_has_player_id;

  IF v_has_user_id THEN
    v_owner_col := 'user_id';
  ELSIF v_has_player_id THEN
    v_owner_col := 'player_id';
  ELSE
    RAISE EXCEPTION 'player_buildings owner column not found';
  END IF;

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
  IF v_cash < v_quote.effective_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance to construct %', v_clean_key;
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_quote.effective_cash_cost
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
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (
      idempotency_key,
      user_id,
      action,
      response
    )
    VALUES (
      v_idem_uuid,
      v_user_id,
      'construct_player_building',
      v_result
    )
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_building_unlock_hq_level(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_player_building_category(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_building_upgrade(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.construct_player_building(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
-- >>> END 20261123_step4_7_expansion_buildings_and_catalog.sql <<<

-- >>> BEGIN 20261123_step5_1_project_operating_economy.sql <<<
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
-- >>> END 20261123_step5_1_project_operating_economy.sql <<<

-- >>> BEGIN 20261123_step5_2_industrial_supply_chains.sql <<<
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
-- >>> END 20261123_step5_2_industrial_supply_chains.sql <<<

-- >>> BEGIN 20261123_step5_3_imperial_mega_hubs.sql <<<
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
-- >>> END 20261123_step5_3_imperial_mega_hubs.sql <<<

-- >>> BEGIN 20261123_step5_4_alliances_and_sovereign_projects.sql <<<
-- ============================================================================
-- Kings of Money (KOM) - Step 5.4 (Milestone 4)
-- Alliances & 5 Sovereign Shared Projects (Corporation Mega Projects)
-- Contribution-Weighted Dividends + Anti-Inflation Caps + Member Thresholds
-- Server-Authoritative with Row Locks & UUID v4 Idempotency Keys
-- ============================================================================

-- 1. Extend centralized global economy config & player_profiles
DO $$
BEGIN
  IF to_regclass('public.economy_global_config') IS NOT NULL THEN
    ALTER TABLE public.economy_global_config
      ADD COLUMN IF NOT EXISTS alliance_create_cost_cash bigint NOT NULL DEFAULT 25000,
      ADD COLUMN IF NOT EXISTS alliance_max_members_base int NOT NULL DEFAULT 20,
      ADD COLUMN IF NOT EXISTS alliance_max_members_per_hq int NOT NULL DEFAULT 2;
  END IF;

  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    ALTER TABLE public.player_profiles
      ADD COLUMN IF NOT EXISTS alliance_id uuid NULL;
  END IF;
END
$$;

-- 2. Alliances core table
CREATE TABLE IF NOT EXISTS public.alliances (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL CHECK (char_length(trim(name)) BETWEEN 3 AND 40),
  tag text NOT NULL CHECK (tag ~ '^[A-Z0-9]{2,5}$'),
  description text NOT NULL DEFAULT '' CHECK (char_length(description) <= 240),
  leader_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  treasury_cash bigint NOT NULL DEFAULT 0 CHECK (treasury_cash >= 0),
  treasury_dark_matter bigint NOT NULL DEFAULT 0 CHECK (treasury_dark_matter >= 0),
  member_count int NOT NULL DEFAULT 1 CHECK (member_count >= 1),
  max_members int NOT NULL DEFAULT 22 CHECK (max_members >= 1),
  total_power bigint NOT NULL DEFAULT 0 CHECK (total_power >= 0),
  is_open boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_alliances_tag_lower
  ON public.alliances (lower(tag));

ALTER TABLE public.alliances ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'alliances' AND policyname = 'alliances_select_auth'
  ) THEN
    CREATE POLICY alliances_select_auth
      ON public.alliances
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.alliances TO authenticated;

-- 3. Alliance membership roster
CREATE TABLE IF NOT EXISTS public.alliance_members (
  alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name text NOT NULL DEFAULT '',
  account_code text NOT NULL DEFAULT '',
  power_score bigint NOT NULL DEFAULT 0 CHECK (power_score >= 0),
  role text NOT NULL DEFAULT 'member' CHECK (role IN ('leader', 'officer', 'member')),
  contributed_cash bigint NOT NULL DEFAULT 0 CHECK (contributed_cash >= 0),
  contributed_dark_matter bigint NOT NULL DEFAULT 0 CHECK (contributed_dark_matter >= 0),
  joined_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (alliance_id, user_id),
  UNIQUE (user_id)
);

ALTER TABLE public.alliance_members ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'alliance_members' AND policyname = 'alliance_members_select_auth'
  ) THEN
    CREATE POLICY alliance_members_select_auth
      ON public.alliance_members
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.alliance_members TO authenticated;

-- 4. Centralized live-tunable config for the 5 Sovereign Shared Projects
CREATE TABLE IF NOT EXISTS public.sovereign_project_configs (
  project_key text PRIMARY KEY,
  sort_order int NOT NULL CHECK (sort_order >= 1),
  name_ar text NOT NULL,
  name_en text NOT NULL,
  subtitle_ar text NOT NULL,
  subtitle_en text NOT NULL,
  min_members int NOT NULL DEFAULT 1 CHECK (min_members >= 1),
  min_hq_level int NOT NULL DEFAULT 1 CHECK (min_hq_level BETWEEN 1 AND 30),
  target_cash bigint NOT NULL CHECK (target_cash > 0),
  target_dark_matter int NOT NULL DEFAULT 0 CHECK (target_dark_matter >= 0),
  cash_yield_per_hour bigint NOT NULL CHECK (cash_yield_per_hour >= 0),
  bullion_yield_per_day int NOT NULL DEFAULT 0 CHECK (bullion_yield_per_day >= 0),
  dividend_cap_hours int NOT NULL DEFAULT 24 CHECK (dividend_cap_hours BETWEEN 1 AND 168),
  enabled boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.sovereign_project_configs (
  project_key,
  sort_order,
  name_ar,
  name_en,
  subtitle_ar,
  subtitle_en,
  min_members,
  min_hq_level,
  target_cash,
  target_dark_matter,
  cash_yield_per_hour,
  bullion_yield_per_day,
  dividend_cap_hours
)
VALUES
  (
    'gigafactory',
    1,
    'مجمع أشباه الموصلات والرقائق',
    'Semiconductor Gigafactory',
    'أول مشروع سيادي للتحالف ينتج عائدا مستمرا من الكاش والسبائك.',
    'First sovereign alliance hub generating steady cash and bullion.',
    1,
    10,
    2500000,
    0,
    180000,
    2,
    24
  ),
  (
    'zohr_field',
    2,
    'امتياز حقل غاز ظهر الطبيعي',
    'Zohr Offshore Gas Field',
    'امتياز طاقة بحري يضاعف تدفقات السيولة الدورية للمساهمين.',
    'Offshore energy concession multiplying periodic shareholder dividends.',
    1,
    14,
    8000000,
    0,
    620000,
    4,
    24
  ),
  (
    'asteroid_mining',
    3,
    'وكالة تعدين الكويكبات الفضائية',
    'Asteroid Mining Agency',
    'مشروع تعدين مداري يدمج تمويل الكاش والمادة المظلمة لعائد فضائي.',
    'Orbital extraction project combining cash and dark matter funding.',
    1,
    18,
    22000000,
    150,
    1850000,
    8,
    24
  ),
  (
    'submarine_cables',
    4,
    'شبكة الألياف البحرية العالمية',
    'Global Submarine Cable Grid',
    'شريان اتصالات عابر للقارات يتطلب تحالفا من عضوين على الأقل.',
    'Intercontinental data backbone requiring an alliance with 2+ members.',
    2,
    22,
    55000000,
    400,
    4800000,
    12,
    24
  ),
  (
    'medical_city',
    5,
    'المدينة الطبية العالمية المتكاملة',
    'Global Integrated Medical City',
    'قمة المشاريع السيادية في KOM ويتطلب تحالفا من 3 أعضاء على الأقل.',
    'Apex sovereign KOM project requiring an alliance with 3+ members.',
    3,
    26,
    120000000,
    900,
    11000000,
    20,
    24
  )
ON CONFLICT (project_key) DO NOTHING;

ALTER TABLE public.sovereign_project_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'sovereign_project_configs' AND policyname = 'sovereign_project_configs_select_auth'
  ) THEN
    CREATE POLICY sovereign_project_configs_select_auth
      ON public.sovereign_project_configs
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.sovereign_project_configs TO authenticated;

-- 5. Per-alliance sovereign project state
CREATE TABLE IF NOT EXISTS public.alliance_sovereign_projects (
  alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  project_key text NOT NULL REFERENCES public.sovereign_project_configs(project_key) ON DELETE CASCADE,
  funded_cash bigint NOT NULL DEFAULT 0 CHECK (funded_cash >= 0),
  funded_dark_matter int NOT NULL DEFAULT 0 CHECK (funded_dark_matter >= 0),
  status text NOT NULL DEFAULT 'funding' CHECK (status IN ('funding', 'active')),
  activated_at timestamptz NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (alliance_id, project_key)
);

ALTER TABLE public.alliance_sovereign_projects ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'alliance_sovereign_projects' AND policyname = 'alliance_sovereign_projects_select_member'
  ) THEN
    CREATE POLICY alliance_sovereign_projects_select_member
      ON public.alliance_sovereign_projects
      FOR SELECT
      TO authenticated
      USING (
        EXISTS (
          SELECT 1
          FROM public.alliance_members m
          WHERE m.alliance_id = alliance_sovereign_projects.alliance_id
            AND m.user_id = auth.uid()
        )
      );
  END IF;
END
$$;

GRANT SELECT ON TABLE public.alliance_sovereign_projects TO authenticated;

-- 6. Member-level contributions & dividend claim tracking
CREATE TABLE IF NOT EXISTS public.sovereign_project_contributions (
  alliance_id uuid NOT NULL,
  project_key text NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  contributed_cash bigint NOT NULL DEFAULT 0 CHECK (contributed_cash >= 0),
  contributed_dark_matter int NOT NULL DEFAULT 0 CHECK (contributed_dark_matter >= 0),
  last_claimed_at timestamptz NULL,
  last_bullion_claimed_at timestamptz NULL,
  total_claimed_cash bigint NOT NULL DEFAULT 0 CHECK (total_claimed_cash >= 0),
  total_claimed_bullion int NOT NULL DEFAULT 0 CHECK (total_claimed_bullion >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (alliance_id, project_key, user_id),
  FOREIGN KEY (alliance_id, project_key)
    REFERENCES public.alliance_sovereign_projects(alliance_id, project_key)
    ON DELETE CASCADE
);

ALTER TABLE public.sovereign_project_contributions ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'sovereign_project_contributions' AND policyname = 'sovereign_project_contributions_select_member'
  ) THEN
    CREATE POLICY sovereign_project_contributions_select_member
      ON public.sovereign_project_contributions
      FOR SELECT
      TO authenticated
      USING (
        EXISTS (
          SELECT 1
          FROM public.alliance_members m
          WHERE m.alliance_id = sovereign_project_contributions.alliance_id
            AND m.user_id = auth.uid()
        )
      );
  END IF;
END
$$;

GRANT SELECT ON TABLE public.sovereign_project_contributions TO authenticated;

-- Add alliance tables to Supabase Realtime publication when present
DO $$
BEGIN
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.alliances;
  EXCEPTION WHEN duplicate_object THEN NULL; WHEN undefined_object THEN NULL;
  END;
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.alliance_members;
  EXCEPTION WHEN duplicate_object THEN NULL; WHEN undefined_object THEN NULL;
  END;
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.alliance_sovereign_projects;
  EXCEPTION WHEN duplicate_object THEN NULL; WHEN undefined_object THEN NULL;
  END;
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.sovereign_project_contributions;
  EXCEPTION WHEN duplicate_object THEN NULL; WHEN undefined_object THEN NULL;
  END;
END
$$;

-- 7. RPC 1: Create Alliance
CREATE OR REPLACE FUNCTION public.create_alliance(
  p_name text,
  p_tag text,
  p_description text DEFAULT '',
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
  v_clean_name text := trim(COALESCE(p_name, ''));
  v_clean_tag text := upper(trim(COALESCE(p_tag, '')));
  v_clean_desc text := left(trim(COALESCE(p_description, '')), 240);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.economy_global_config%ROWTYPE;
  v_owner_col text;
  v_alliance_hq_level int := 1;
  v_max_members int := 22;
  v_cash bigint := 0;
  v_power bigint := 0;
  v_display_name text := '';
  v_account_code text := '';
  v_alliance_id uuid;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF char_length(v_clean_name) < 3 OR char_length(v_clean_name) > 40 THEN
    RAISE EXCEPTION 'INVALID_ALLIANCE_NAME:Alliance name must be 3 to 40 characters';
  END IF;

  IF v_clean_tag !~ '^[A-Z0-9]{2,5}$' THEN
    RAISE EXCEPTION 'INVALID_ALLIANCE_TAG:Alliance tag must be 2 to 5 uppercase letters or digits';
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

  IF EXISTS (SELECT 1 FROM public.alliance_members m WHERE m.user_id = v_user_id) THEN
    RAISE EXCEPTION 'ALREADY_IN_ALLIANCE:Player already belongs to an alliance';
  END IF;

  IF EXISTS (SELECT 1 FROM public.alliances a WHERE lower(a.tag) = lower(v_clean_tag)) THEN
    RAISE EXCEPTION 'ALLIANCE_TAG_TAKEN:Alliance tag is already taken';
  END IF;

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < GREATEST(0::bigint, COALESCE(v_glob.alliance_create_cost_cash, 25000)) THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to establish an alliance';
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT COALESCE(MAX(level), 1)::int FROM public.player_buildings WHERE %I = $1 AND building_key = ''alliance_hq''',
    v_owner_col
  ) INTO v_alliance_hq_level USING v_user_id;

  v_max_members := GREATEST(1, COALESCE(v_glob.alliance_max_members_base, 20))
    + GREATEST(1, COALESCE(v_alliance_hq_level, 1)) * GREATEST(0, COALESCE(v_glob.alliance_max_members_per_hq, 2));

  v_power := GREATEST(0::bigint, COALESCE(NULLIF(v_profile_json->>'power_score', '')::bigint, NULLIF(v_profile_json->>'power', '')::bigint, 0));
  v_display_name := COALESCE(NULLIF(v_profile_json->>'company_name', ''), NULLIF(v_profile_json->>'display_name', ''), 'Commander');
  v_account_code := COALESCE(NULLIF(v_profile_json->>'account_code', ''), NULLIF(v_profile_json->>'player_code', ''), left(v_user_id::text, 8));

  INSERT INTO public.alliances (
    name,
    tag,
    description,
    leader_id,
    member_count,
    max_members,
    total_power,
    created_at,
    updated_at
  )
  VALUES (
    v_clean_name,
    v_clean_tag,
    v_clean_desc,
    v_user_id,
    1,
    v_max_members,
    v_power,
    v_now,
    v_now
  )
  RETURNING id INTO v_alliance_id;

  INSERT INTO public.alliance_members (
    alliance_id,
    user_id,
    display_name,
    account_code,
    power_score,
    role,
    joined_at
  )
  VALUES (
    v_alliance_id,
    v_user_id,
    v_display_name,
    v_account_code,
    v_power,
    'leader',
    v_now
  );

  UPDATE public.player_profiles
  SET cash = cash - GREATEST(0::bigint, COALESCE(v_glob.alliance_create_cost_cash, 25000)),
      alliance_id = v_alliance_id
  WHERE id = v_user_id OR user_id = v_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET alliance_tag = v_clean_tag,
        updated_at = v_now
    WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_alliance_id,
    'tag', v_clean_tag,
    'cost_cash', GREATEST(0::bigint, COALESCE(v_glob.alliance_create_cost_cash, 25000)),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'create_alliance', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 8. RPC 2: Join Alliance
CREATE OR REPLACE FUNCTION public.join_alliance(
  p_alliance_id uuid,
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
  v_alliance public.alliances%ROWTYPE;
  v_power bigint := 0;
  v_display_name text := '';
  v_account_code text := '';
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_alliance_id IS NULL THEN
    RAISE EXCEPTION 'ALLIANCE_NOT_FOUND:Alliance not found';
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

  IF EXISTS (SELECT 1 FROM public.alliance_members m WHERE m.user_id = v_user_id) THEN
    RAISE EXCEPTION 'ALREADY_IN_ALLIANCE:Player already belongs to an alliance';
  END IF;

  SELECT * INTO v_alliance
  FROM public.alliances a
  WHERE a.id = p_alliance_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ALLIANCE_NOT_FOUND:Alliance does not exist';
  END IF;

  IF NOT v_alliance.is_open THEN
    RAISE EXCEPTION 'ALLIANCE_CLOSED:Alliance is currently closed';
  END IF;

  IF v_alliance.member_count >= v_alliance.max_members THEN
    RAISE EXCEPTION 'ALLIANCE_FULL:Alliance member capacity reached';
  END IF;

  v_power := GREATEST(0::bigint, COALESCE(NULLIF(v_profile_json->>'power_score', '')::bigint, NULLIF(v_profile_json->>'power', '')::bigint, 0));
  v_display_name := COALESCE(NULLIF(v_profile_json->>'company_name', ''), NULLIF(v_profile_json->>'display_name', ''), 'Commander');
  v_account_code := COALESCE(NULLIF(v_profile_json->>'account_code', ''), NULLIF(v_profile_json->>'player_code', ''), left(v_user_id::text, 8));

  INSERT INTO public.alliance_members (
    alliance_id,
    user_id,
    display_name,
    account_code,
    power_score,
    role,
    joined_at
  )
  VALUES (
    p_alliance_id,
    v_user_id,
    v_display_name,
    v_account_code,
    v_power,
    'member',
    v_now
  );

  UPDATE public.alliances
  SET member_count = member_count + 1,
      total_power = total_power + v_power,
      updated_at = v_now
  WHERE id = p_alliance_id;

  UPDATE public.player_profiles
  SET alliance_id = p_alliance_id
  WHERE id = v_user_id OR user_id = v_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET alliance_tag = v_alliance.tag,
        updated_at = v_now
    WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', p_alliance_id,
    'tag', v_alliance.tag,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'join_alliance', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 9. RPC 3: Leave Alliance
CREATE OR REPLACE FUNCTION public.leave_alliance(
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
  v_member public.alliance_members%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
  v_glob public.economy_global_config%ROWTYPE;
  v_next_leader_id uuid;
  v_remaining_count int := 0;
  v_remaining_power bigint := 0;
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

  SELECT * INTO v_member
  FROM public.alliance_members m
  WHERE m.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Player is not a member of any alliance';
  END IF;

  SELECT * INTO v_alliance
  FROM public.alliances a
  WHERE a.id = v_member.alliance_id
  FOR UPDATE;

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;

  DELETE FROM public.alliance_members
  WHERE alliance_id = v_member.alliance_id AND user_id = v_user_id;

  SELECT COUNT(*)::int, COALESCE(SUM(power_score), 0)::bigint
  INTO v_remaining_count, v_remaining_power
  FROM public.alliance_members
  WHERE alliance_id = v_member.alliance_id;

  IF v_remaining_count <= 0 THEN
    DELETE FROM public.alliances WHERE id = v_member.alliance_id;
  ELSE
    IF v_alliance.leader_id = v_user_id THEN
      SELECT m.user_id INTO v_next_leader_id
      FROM public.alliance_members m
      WHERE m.alliance_id = v_member.alliance_id
      ORDER BY
        CASE m.role WHEN 'officer' THEN 0 ELSE 1 END,
        (m.contributed_cash::numeric + m.contributed_dark_matter::numeric * GREATEST(1, COALESCE(v_glob.dark_matter_to_cash_rate, 25000))::numeric) DESC,
        m.joined_at ASC
      LIMIT 1;

      IF v_next_leader_id IS NOT NULL THEN
        UPDATE public.alliance_members
        SET role = 'leader'
        WHERE alliance_id = v_member.alliance_id AND user_id = v_next_leader_id;

        UPDATE public.alliances
        SET leader_id = v_next_leader_id,
            member_count = v_remaining_count,
            total_power = v_remaining_power,
            updated_at = v_now
        WHERE id = v_member.alliance_id;
      END IF;
    ELSE
      UPDATE public.alliances
      SET member_count = v_remaining_count,
          total_power = v_remaining_power,
          updated_at = v_now
      WHERE id = v_member.alliance_id;
    END IF;
  END IF;

  UPDATE public.player_profiles
  SET alliance_id = NULL
  WHERE id = v_user_id OR user_id = v_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET alliance_tag = NULL,
        updated_at = v_now
    WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'left_alliance_id', v_member.alliance_id,
    'disbanded', (v_remaining_count <= 0),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'leave_alliance', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 10. RPC 4: Donate Cash or Dark Matter to Alliance Treasury
CREATE OR REPLACE FUNCTION public.donate_to_alliance_treasury(
  p_cash_amount bigint DEFAULT 0,
  p_dark_matter_amount int DEFAULT 0,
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
  v_cash_req bigint := GREATEST(0::bigint, COALESCE(p_cash_amount, 0));
  v_dm_req int := GREATEST(0, COALESCE(p_dark_matter_amount, 0));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_member public.alliance_members%ROWTYPE;
  v_cash_bal bigint := 0;
  v_dm_bal bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_cash_req <= 0 AND v_dm_req <= 0 THEN
    RAISE EXCEPTION 'INVALID_DONATION_AMOUNT:Specify cash or dark matter to donate';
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

  SELECT * INTO v_member
  FROM public.alliance_members m
  WHERE m.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Join an alliance first';
  END IF;

  v_cash_bal := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  v_dm_bal := COALESCE(NULLIF(v_profile_json->>'dark_matter', '')::bigint, 0);

  IF v_cash_bal < v_cash_req THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for treasury donation';
  END IF;
  IF v_dm_bal < v_dm_req THEN
    RAISE EXCEPTION 'INSUFFICIENT_DARK_MATTER:Insufficient dark matter for treasury donation';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cash_req,
      dark_matter = dark_matter - v_dm_req
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.alliances
  SET treasury_cash = treasury_cash + v_cash_req,
      treasury_dark_matter = treasury_dark_matter + v_dm_req,
      updated_at = v_now
  WHERE id = v_member.alliance_id;

  UPDATE public.alliance_members
  SET contributed_cash = contributed_cash + v_cash_req,
      contributed_dark_matter = contributed_dark_matter + v_dm_req
  WHERE alliance_id = v_member.alliance_id AND user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_member.alliance_id,
    'cash_contributed', v_cash_req,
    'dark_matter_contributed', v_dm_req,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'donate_to_alliance_treasury', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 11. RPC 5: Contribute to a Sovereign Shared Project
CREATE OR REPLACE FUNCTION public.contribute_sovereign_project(
  p_project_key text,
  p_cash_amount bigint DEFAULT 0,
  p_dark_matter_amount int DEFAULT 0,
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
  v_clean_key text := lower(trim(COALESCE(p_project_key, '')));
  v_cash_req bigint := GREATEST(0::bigint, COALESCE(p_cash_amount, 0));
  v_dm_req int := GREATEST(0, COALESCE(p_dark_matter_amount, 0));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_member public.alliance_members%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
  v_cfg public.sovereign_project_configs%ROWTYPE;
  v_proj public.alliance_sovereign_projects%ROWTYPE;
  v_owner_col text;
  v_hq_level int := 1;
  v_cash_bal bigint := 0;
  v_dm_bal bigint := 0;
  v_rem_cash bigint := 0;
  v_rem_dm int := 0;
  v_actual_cash bigint := 0;
  v_actual_dm int := 0;
  v_new_funded_cash bigint := 0;
  v_new_funded_dm int := 0;
  v_completed boolean := false;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_cash_req <= 0 AND v_dm_req <= 0 THEN
    RAISE EXCEPTION 'INVALID_DONATION_AMOUNT:Specify cash or dark matter to contribute';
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

  SELECT * INTO v_member
  FROM public.alliance_members m
  WHERE m.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Join an alliance first';
  END IF;

  SELECT * INTO v_alliance
  FROM public.alliances a
  WHERE a.id = v_member.alliance_id
  FOR UPDATE;

  SELECT * INTO v_cfg
  FROM public.sovereign_project_configs c
  WHERE c.project_key = v_clean_key AND c.enabled = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_PROJECT_KEY:Unknown sovereign project %', v_clean_key;
  END IF;

  IF v_alliance.member_count < v_cfg.min_members THEN
    RAISE EXCEPTION 'INSUFFICIENT_ALLIANCE_MEMBERS:Requires at least % alliance members', v_cfg.min_members;
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT COALESCE(MAX(level), 1)::int FROM public.player_buildings WHERE %I = $1 AND building_key = ''parent_hq''',
    v_owner_col
  ) INTO v_hq_level USING v_user_id;

  IF GREATEST(1, COALESCE(v_hq_level, 1)) < v_cfg.min_hq_level THEN
    RAISE EXCEPTION 'INSUFFICIENT_HQ_LEVEL:Requires Parent HQ level %', v_cfg.min_hq_level;
  END IF;

  INSERT INTO public.alliance_sovereign_projects (alliance_id, project_key)
  VALUES (v_alliance.id, v_clean_key)
  ON CONFLICT (alliance_id, project_key) DO NOTHING;

  SELECT * INTO v_proj
  FROM public.alliance_sovereign_projects p
  WHERE p.alliance_id = v_alliance.id AND p.project_key = v_clean_key
  FOR UPDATE;

  IF v_proj.status = 'active' THEN
    RAISE EXCEPTION 'PROJECT_ALREADY_ACTIVE:Sovereign project is already completed and active';
  END IF;

  v_rem_cash := GREATEST(0::bigint, v_cfg.target_cash - v_proj.funded_cash);
  v_rem_dm := GREATEST(0, v_cfg.target_dark_matter - v_proj.funded_dark_matter);

  v_actual_cash := LEAST(v_cash_req, v_rem_cash);
  v_actual_dm := LEAST(v_dm_req, v_rem_dm);

  IF v_actual_cash <= 0 AND v_actual_dm <= 0 THEN
    RAISE EXCEPTION 'INVALID_DONATION_AMOUNT:Remaining target for requested resource is already zero';
  END IF;

  v_cash_bal := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  v_dm_bal := COALESCE(NULLIF(v_profile_json->>'dark_matter', '')::bigint, 0);

  IF v_cash_bal < v_actual_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for sovereign contribution';
  END IF;
  IF v_dm_bal < v_actual_dm THEN
    RAISE EXCEPTION 'INSUFFICIENT_DARK_MATTER:Insufficient dark matter for sovereign contribution';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_actual_cash,
      dark_matter = dark_matter - v_actual_dm
  WHERE id = v_user_id OR user_id = v_user_id;

  v_new_funded_cash := v_proj.funded_cash + v_actual_cash;
  v_new_funded_dm := v_proj.funded_dark_matter + v_actual_dm;
  v_completed := (v_new_funded_cash >= v_cfg.target_cash AND v_new_funded_dm >= v_cfg.target_dark_matter);

  UPDATE public.alliance_sovereign_projects
  SET funded_cash = v_new_funded_cash,
      funded_dark_matter = v_new_funded_dm,
      status = CASE WHEN v_completed THEN 'active' ELSE 'funding' END,
      activated_at = CASE WHEN v_completed THEN v_now ELSE activated_at END,
      updated_at = v_now
  WHERE alliance_id = v_alliance.id AND project_key = v_clean_key;

  INSERT INTO public.sovereign_project_contributions (
    alliance_id,
    project_key,
    user_id,
    contributed_cash,
    contributed_dark_matter,
    updated_at
  )
  VALUES (
    v_alliance.id,
    v_clean_key,
    v_user_id,
    v_actual_cash,
    v_actual_dm,
    v_now
  )
  ON CONFLICT (alliance_id, project_key, user_id) DO UPDATE
  SET contributed_cash = public.sovereign_project_contributions.contributed_cash + EXCLUDED.contributed_cash,
      contributed_dark_matter = public.sovereign_project_contributions.contributed_dark_matter + EXCLUDED.contributed_dark_matter,
      updated_at = v_now;

  IF v_completed THEN
    UPDATE public.sovereign_project_contributions
    SET last_claimed_at = v_now,
        last_bullion_claimed_at = v_now,
        updated_at = v_now
    WHERE alliance_id = v_alliance.id AND project_key = v_clean_key;
  END IF;

  UPDATE public.alliance_members
  SET contributed_cash = contributed_cash + v_actual_cash,
      contributed_dark_matter = contributed_dark_matter + v_actual_dm
  WHERE alliance_id = v_alliance.id AND user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_alliance.id,
    'project_key', v_clean_key,
    'cash_contributed', v_actual_cash,
    'dark_matter_contributed', v_actual_dm,
    'activated', v_completed,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'contribute_sovereign_project', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 12. RPC 6: Claim Contribution-Weighted Sovereign Dividends (capped by anti-inflation guard)
CREATE OR REPLACE FUNCTION public.claim_sovereign_dividend(
  p_project_key text,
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
  v_clean_key text := lower(trim(COALESCE(p_project_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_member public.alliance_members%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
  v_cfg public.sovereign_project_configs%ROWTYPE;
  v_glob public.economy_global_config%ROWTYPE;
  v_proj public.alliance_sovereign_projects%ROWTYPE;
  v_contrib public.sovereign_project_contributions%ROWTYPE;
  v_dm_rate bigint := 25000;
  v_member_weight numeric := 0;
  v_total_weight numeric := 0;
  v_share_ratio numeric := 0;
  v_cap_seconds numeric := 86400;
  v_cash_anchor timestamptz;
  v_bullion_anchor timestamptz;
  v_cash_elapsed_s numeric := 0;
  v_bullion_elapsed_s numeric := 0;
  v_cash_gained bigint := 0;
  v_bullion_gained int := 0;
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

  SELECT * INTO v_member
  FROM public.alliance_members m
  WHERE m.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Join an alliance first';
  END IF;

  SELECT * INTO v_alliance
  FROM public.alliances a
  WHERE a.id = v_member.alliance_id
  FOR UPDATE;

  SELECT * INTO v_cfg
  FROM public.sovereign_project_configs c
  WHERE c.project_key = v_clean_key AND c.enabled = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_PROJECT_KEY:Unknown sovereign project %', v_clean_key;
  END IF;

  IF v_alliance.member_count < v_cfg.min_members THEN
    RAISE EXCEPTION 'INSUFFICIENT_ALLIANCE_MEMBERS:Requires at least % alliance members', v_cfg.min_members;
  END IF;

  SELECT * INTO v_proj
  FROM public.alliance_sovereign_projects p
  WHERE p.alliance_id = v_alliance.id AND p.project_key = v_clean_key
  FOR UPDATE;

  IF NOT FOUND OR v_proj.status <> 'active' THEN
    RAISE EXCEPTION 'PROJECT_NOT_ACTIVE:Sovereign project has not finished funding yet';
  END IF;

  SELECT * INTO v_contrib
  FROM public.sovereign_project_contributions c
  WHERE c.alliance_id = v_alliance.id
    AND c.project_key = v_clean_key
    AND c.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NO_PROJECT_CONTRIBUTION:Only contributors earn sovereign dividends';
  END IF;

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;
  v_dm_rate := GREATEST(1::bigint, COALESCE(v_glob.dark_matter_to_cash_rate, 25000));

  v_member_weight := v_contrib.contributed_cash::numeric
    + v_contrib.contributed_dark_matter::numeric * v_dm_rate::numeric;

  IF v_member_weight <= 0 THEN
    RAISE EXCEPTION 'NO_PROJECT_CONTRIBUTION:Contribute to earn a dividend share';
  END IF;

  SELECT COALESCE(
    SUM(c.contributed_cash::numeric + c.contributed_dark_matter::numeric * v_dm_rate::numeric),
    0::numeric
  ) INTO v_total_weight
  FROM public.sovereign_project_contributions c
  WHERE c.alliance_id = v_alliance.id AND c.project_key = v_clean_key;

  IF v_total_weight <= 0 THEN
    RAISE EXCEPTION 'NO_PROJECT_CONTRIBUTION:No valid contributions recorded';
  END IF;

  v_share_ratio := v_member_weight / v_total_weight;
  v_cap_seconds := LEAST(
    GREATEST(1, v_cfg.dividend_cap_hours),
    GREATEST(1, COALESCE(v_glob.sovereign_dividend_cap_hours, 24))
  )::numeric * 3600.0;

  v_cash_anchor := COALESCE(v_contrib.last_claimed_at, v_proj.activated_at, v_now);
  v_bullion_anchor := COALESCE(v_contrib.last_bullion_claimed_at, v_contrib.last_claimed_at, v_proj.activated_at, v_now);

  v_cash_elapsed_s := LEAST(v_cap_seconds, GREATEST(0::numeric, EXTRACT(EPOCH FROM (v_now - v_cash_anchor))));
  v_bullion_elapsed_s := LEAST(v_cap_seconds, GREATEST(0::numeric, EXTRACT(EPOCH FROM (v_now - v_bullion_anchor))));

  v_cash_gained := FLOOR(
    v_cfg.cash_yield_per_hour::numeric * v_share_ratio * v_cash_elapsed_s / 3600.0
  )::bigint;
  v_bullion_gained := FLOOR(
    v_cfg.bullion_yield_per_day::numeric * v_share_ratio * v_bullion_elapsed_s / 86400.0
  )::int;

  IF v_cash_gained <= 0 AND v_bullion_gained <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_CLAIM:Dividends are still accruing';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash + v_cash_gained,
      bullion = bullion + v_bullion_gained
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.sovereign_project_contributions
  SET last_claimed_at = CASE WHEN v_cash_gained > 0 THEN v_now ELSE last_claimed_at END,
      last_bullion_claimed_at = CASE WHEN v_bullion_gained > 0 THEN v_now ELSE last_bullion_claimed_at END,
      total_claimed_cash = total_claimed_cash + v_cash_gained,
      total_claimed_bullion = total_claimed_bullion + v_bullion_gained,
      updated_at = v_now
  WHERE alliance_id = v_alliance.id
    AND project_key = v_clean_key
    AND user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_alliance.id,
    'project_key', v_clean_key,
    'collected_cash', v_cash_gained,
    'collected_bullion', v_bullion_gained,
    'share_ratio', v_share_ratio,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_sovereign_dividend', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.create_alliance(text, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.join_alliance(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.leave_alliance(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.donate_to_alliance_treasury(bigint, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.contribute_sovereign_project(text, bigint, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_sovereign_dividend(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
-- >>> END 20261123_step5_4_alliances_and_sovereign_projects.sql <<<

-- >>> BEGIN 20261123_step5_5_bullion_speedups.sql <<<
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
-- >>> END 20261123_step5_5_bullion_speedups.sql <<<

NOTIFY pgrst, 'reload schema';
