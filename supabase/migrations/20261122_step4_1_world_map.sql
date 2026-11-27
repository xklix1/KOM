-- Step 4.1: 200x200 World Map Grid, Central Global Exchange, 4 Resource Mines, PvE Firms, Bookmarks & Viewport RPCs

ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS map_x int NULL CHECK (map_x IS NULL OR map_x BETWEEN 0 AND 199),
  ADD COLUMN IF NOT EXISTS map_y int NULL CHECK (map_y IS NULL OR map_y BETWEEN 0 AND 199),
  ADD COLUMN IF NOT EXISTS shield_ends_at timestamptz NULL;

CREATE TABLE IF NOT EXISTS public.world_map_tiles (
  x int NOT NULL CHECK (x BETWEEN 0 AND 199),
  y int NOT NULL CHECK (y BETWEEN 0 AND 199),
  tile_type text NOT NULL CHECK (
    tile_type IN (
      'global_exchange',
      'player_hq',
      'oil_well',
      'mineral_mine',
      'farmland',
      'power_plant',
      'pve_firm'
    )
  ),
  level int NOT NULL DEFAULT 1 CHECK (level BETWEEN 1 AND 30),
  owner_user_id uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  owner_name text NULL,
  owner_account_code text NULL,
  owner_power bigint NOT NULL DEFAULT 0,
  alliance_tag text NULL,
  resource_remaining bigint NOT NULL DEFAULT 0 CHECK (resource_remaining >= 0),
  resource_capacity bigint NOT NULL DEFAULT 0 CHECK (resource_capacity >= 0),
  shield_ends_at timestamptz NULL,
  occupant_title text NULL,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (x, y)
);

CREATE INDEX IF NOT EXISTS idx_world_map_tiles_owner ON public.world_map_tiles (owner_user_id);
CREATE INDEX IF NOT EXISTS idx_world_map_tiles_type ON public.world_map_tiles (tile_type);

ALTER TABLE public.world_map_tiles ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'world_map_tiles'
      AND policyname = 'world_map_tiles_select_authenticated'
  ) THEN
    CREATE POLICY world_map_tiles_select_authenticated
      ON public.world_map_tiles
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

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

CREATE TABLE IF NOT EXISTS public.world_map_seeded_chunks (
  chunk_x int NOT NULL CHECK (chunk_x BETWEEN 0 AND 19),
  chunk_y int NOT NULL CHECK (chunk_y BETWEEN 0 AND 19),
  seeded_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (chunk_x, chunk_y)
);

ALTER TABLE public.world_map_seeded_chunks ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.world_map_bookmarks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  x int NOT NULL CHECK (x BETWEEN 0 AND 199),
  y int NOT NULL CHECK (y BETWEEN 0 AND 199),
  label text NOT NULL CHECK (char_length(trim(label)) BETWEEN 1 AND 48),
  category text NOT NULL DEFAULT 'favorite' CHECK (category IN ('favorite', 'mine', 'ally', 'rival')),
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  CONSTRAINT world_map_bookmarks_unique UNIQUE (user_id, x, y)
);

CREATE INDEX IF NOT EXISTS idx_world_map_bookmarks_user ON public.world_map_bookmarks (user_id, created_at DESC);

ALTER TABLE public.world_map_bookmarks ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'world_map_bookmarks'
      AND policyname = 'world_map_bookmarks_select_own'
  ) THEN
    CREATE POLICY world_map_bookmarks_select_own
      ON public.world_map_bookmarks
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.seed_world_map_chunk(
  p_chunk_x int,
  p_chunk_y int
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cx int := GREATEST(0, LEAST(19, p_chunk_x));
  v_cy int := GREATEST(0, LEAST(19, p_chunk_y));
  v_inserted_chunk int;
  v_x int;
  v_y int;
  v_hash int;
  v_dist numeric;
  v_level int;
  v_tile_type text;
  v_capacity bigint;
  v_firm_name text;
BEGIN
  INSERT INTO public.world_map_seeded_chunks (chunk_x, chunk_y)
  VALUES (v_cx, v_cy)
  ON CONFLICT (chunk_x, chunk_y) DO NOTHING;

  GET DIAGNOSTICS v_inserted_chunk = ROW_COUNT;
  IF v_inserted_chunk = 0 THEN
    RETURN;
  END IF;

  FOR v_x IN (v_cx * 10)..(v_cx * 10 + 9)
  LOOP
    FOR v_y IN (v_cy * 10)..(v_cy * 10 + 9)
    LOOP
      IF v_x BETWEEN 99 AND 101 AND v_y BETWEEN 99 AND 101 THEN
        CONTINUE;
      END IF;

      v_hash := abs(hashtext(v_x::text || ':' || v_y::text || ':kom_v1'));
      IF (v_hash % 100) >= 18 THEN
        CONTINUE;
      END IF;

      v_dist := sqrt(power(v_x - 100, 2) + power(v_y - 100, 2));
      v_level := GREATEST(
        1,
        LEAST(10, 10 - FLOOR(v_dist / 16.0)::int + (v_hash % 2))
      );

      CASE ((v_hash / 100) % 5)
        WHEN 0 THEN
          v_tile_type := 'oil_well';
          v_capacity := v_level * 25000::bigint;
          v_firm_name := 'بئر بترول';
        WHEN 1 THEN
          v_tile_type := 'mineral_mine';
          v_capacity := v_level * 25000::bigint;
          v_firm_name := 'منجم معادن';
        WHEN 2 THEN
          v_tile_type := 'farmland';
          v_capacity := v_level * 25000::bigint;
          v_firm_name := 'أرض زراعية';
        WHEN 3 THEN
          v_tile_type := 'power_plant';
          v_capacity := v_level * 25000::bigint;
          v_firm_name := 'محطة طاقة';
        ELSE
          v_tile_type := 'pve_firm';
          v_capacity := 0;
          v_firm_name := 'شركة منافسة Lv.' || v_level::text;
      END CASE;

      INSERT INTO public.world_map_tiles (
        x,
        y,
        tile_type,
        level,
        owner_name,
        owner_power,
        resource_remaining,
        resource_capacity
      )
      VALUES (
        v_x,
        v_y,
        v_tile_type,
        v_level,
        v_firm_name,
        CASE WHEN v_tile_type = 'pve_firm' THEN v_level * 650 ELSE 0 END,
        v_capacity,
        v_capacity
      )
      ON CONFLICT (x, y) DO NOTHING;
    END LOOP;
  END LOOP;
END;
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

CREATE OR REPLACE FUNCTION public.get_world_map_viewport(
  p_min_x int,
  p_max_x int,
  p_min_y int,
  p_max_y int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_min_x int := GREATEST(0, LEAST(199, COALESCE(p_min_x, 90)));
  v_max_x int;
  v_min_y int := GREATEST(0, LEAST(199, COALESCE(p_min_y, 90)));
  v_max_y int;
  v_cx int;
  v_cy int;
  v_tiles jsonb := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  v_max_x := LEAST(199, GREATEST(v_min_x, LEAST(v_min_x + 24, COALESCE(p_max_x, v_min_x + 12))));
  v_max_y := LEAST(199, GREATEST(v_min_y, LEAST(v_min_y + 24, COALESCE(p_max_y, v_min_y + 12))));

  FOR v_cx IN (v_min_x / 10)..(v_max_x / 10)
  LOOP
    FOR v_cy IN (v_min_y / 10)..(v_max_y / 10)
    LOOP
      PERFORM public.seed_world_map_chunk(v_cx, v_cy);
    END LOOP;
  END LOOP;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.y, t.x), '[]'::jsonb)
  INTO v_tiles
  FROM public.world_map_tiles t
  WHERE t.x BETWEEN v_min_x AND v_max_x
    AND t.y BETWEEN v_min_y AND v_max_y;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'min_x', v_min_x,
    'max_x', v_max_x,
    'min_y', v_min_y,
    'max_y', v_max_y,
    'tiles', v_tiles
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.save_map_bookmark(
  p_x int,
  p_y int,
  p_label text,
  p_category text DEFAULT 'favorite'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_clean_label text := trim(COALESCE(p_label, ''));
  v_clean_category text := lower(trim(COALESCE(p_category, 'favorite')));
  v_saved public.world_map_bookmarks%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_x < 0 OR p_x > 199 OR p_y < 0 OR p_y > 199 THEN
    RAISE EXCEPTION 'Coordinates out of bounds (0..199)';
  END IF;

  IF char_length(v_clean_label) < 1 OR char_length(v_clean_label) > 48 THEN
    RAISE EXCEPTION 'Bookmark label must be between 1 and 48 characters';
  END IF;

  IF v_clean_category NOT IN ('favorite', 'mine', 'ally', 'rival') THEN
    v_clean_category := 'favorite';
  END IF;

  INSERT INTO public.world_map_bookmarks (user_id, x, y, label, category)
  VALUES (v_user_id, p_x, p_y, v_clean_label, v_clean_category)
  ON CONFLICT (user_id, x, y) DO UPDATE
  SET label = EXCLUDED.label,
      category = EXCLUDED.category
  RETURNING * INTO v_saved;

  RETURN to_jsonb(v_saved);
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_map_bookmark(
  p_x int,
  p_y int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  DELETE FROM public.world_map_bookmarks
  WHERE user_id = v_user_id
    AND x = p_x
    AND y = p_y;

  RETURN jsonb_build_object(
    'success', true,
    'x', p_x,
    'y', p_y
  );
END;
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'world_map_tiles'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.world_map_tiles;
    END IF;
  END IF;
END
$$;
