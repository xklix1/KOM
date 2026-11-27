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
