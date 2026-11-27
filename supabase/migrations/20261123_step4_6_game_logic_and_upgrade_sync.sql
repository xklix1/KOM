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
