-- =========================================================================
-- Step 6.17: Exact-Level Radar Search, Guaranteed Level Ecosystem, Remove pve_firm
-- =========================================================================

-- 1. Remove pve_firm (شركة منافسة) from world_map_tiles (preserving any with active marches)
DELETE FROM public.world_map_tiles t
WHERE t.tile_type = 'pve_firm'
  AND t.occupying_march_id IS NULL
  AND NOT EXISTS (
    SELECT 1
    FROM public.world_marches m
    WHERE m.target_x = t.x
      AND m.target_y = t.y
      AND m.status NOT IN ('completed', 'cancelled')
  );

-- 2. Update seed_world_map_chunk so pve_firm is never spawned again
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
  v_roll int;
  v_dist numeric;
  v_level int;
  v_rebel_lvl int;
  v_tile_type text;
  v_capacity bigint;
  v_firm_name text;
  v_power bigint;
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

      -- Sparse ~7% roll + >=1 tile margin from existing tiles
      v_hash := abs(hashtext(v_x::text || ':' || v_y::text || ':kom_v3_spaced'));
      v_roll := v_hash % 100;
      IF v_roll >= 7 THEN
        CONTINUE;
      END IF;

      IF EXISTS (
        SELECT 1
        FROM public.world_map_tiles t
        WHERE t.x BETWEEN v_x - 1 AND v_x + 1
          AND t.y BETWEEN v_y - 1 AND v_y + 1
      ) THEN
        CONTINUE;
      END IF;

      v_dist := sqrt(power(v_x - 100, 2) + power(v_y - 100, 2));
      v_level := GREATEST(1, LEAST(10, 10 - FLOOR(v_dist / 16.0)::int + (v_hash % 2)));

      IF v_roll < 5 THEN
        CASE ((v_hash / 100) % 4)
          WHEN 0 THEN
            v_tile_type := 'oil_well';
            v_capacity := (30000::bigint + (v_level::bigint * 20000::bigint));
            v_firm_name := 'بئر بترول';
          WHEN 1 THEN
            v_tile_type := 'mineral_mine';
            v_capacity := (30000::bigint + (v_level::bigint * 20000::bigint));
            v_firm_name := 'منجم معادن';
          WHEN 2 THEN
            v_tile_type := 'farmland';
            v_capacity := (30000::bigint + (v_level::bigint * 20000::bigint));
            v_firm_name := 'أرض زراعية';
          ELSE
            v_tile_type := 'power_plant';
            v_capacity := (30000::bigint + (v_level::bigint * 20000::bigint));
            v_firm_name := 'محطة طاقة';
        END CASE;
        v_power := 0;
      ELSE
        v_rebel_lvl := GREATEST(1, LEAST(30,
          CASE WHEN (v_hash / 17) % 3 = 0 THEN 1 + ((v_hash / 29) % 10)
               ELSE LEAST(30, 1 + FLOOR(GREATEST(0, 141 - v_dist) / 4.8)::int + ((v_hash / 7) % 4))
          END
        ));
        v_tile_type := 'rebel_camp';
        v_level := v_rebel_lvl;
        v_capacity := 0;
        v_firm_name := 'معسكر متمردين Lv.' || v_rebel_lvl::text;
        v_power := (250 * v_rebel_lvl + 95 * v_rebel_lvl * v_rebel_lvl)::bigint;
      END IF;

      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level, owner_name, owner_power, resource_remaining, resource_capacity
      )
      VALUES (
        v_x, v_y, v_tile_type, v_level, v_firm_name, v_power, v_capacity, v_capacity
      )
      ON CONFLICT (x, y) DO NOTHING;
    END LOOP;
  END LOOP;
END;
$$;

-- 3. Helper to spawn a single tile of an exact type & level with >=1 tile spacing
CREATE OR REPLACE FUNCTION public._spawn_world_tile_of_level(
  p_tile_type text,
  p_level int
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_tile_type, '')));
  v_lvl int;
  v_cap bigint := 0;
  v_power bigint := 0;
  v_label text;
  v_nx int;
  v_ny int;
  i int;
BEGIN
  IF v_clean_type = 'rebel_camp' THEN
    v_lvl := LEAST(30, GREATEST(1, COALESCE(p_level, 1)));
    v_label := 'معسكر متمردين Lv.' || v_lvl::text;
    v_power := GREATEST(400, (250 * v_lvl + 95 * v_lvl * v_lvl))::bigint;
    v_cap := 0;
  ELSIF v_clean_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
    v_lvl := LEAST(10, GREATEST(1, COALESCE(p_level, 1)));
    v_cap := (30000::bigint + (v_lvl::bigint * 20000::bigint));
    v_power := 0;
    v_label := CASE v_clean_type
      WHEN 'oil_well' THEN 'بئر بترول'
      WHEN 'mineral_mine' THEN 'منجم معادن'
      WHEN 'farmland' THEN 'أرض زراعية'
      ELSE 'محطة طاقة'
    END;
  ELSE
    RETURN false;
  END IF;

  -- First pass: respect >= 1 empty tile margin
  FOR i IN 1..50 LOOP
    v_nx := floor(random() * 200)::int;
    v_ny := floor(random() * 200)::int;
    IF v_nx BETWEEN 99 AND 101 AND v_ny BETWEEN 99 AND 101 THEN
      CONTINUE;
    END IF;
    IF EXISTS (
      SELECT 1
      FROM public.world_map_tiles t
      WHERE t.x BETWEEN v_nx - 1 AND v_nx + 1
        AND t.y BETWEEN v_ny - 1 AND v_ny + 1
    ) THEN
      CONTINUE;
    END IF;
    BEGIN
      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level, owner_name, owner_power,
        resource_remaining, resource_capacity, updated_at
      )
      VALUES (
        v_nx, v_ny, v_clean_type, v_lvl, v_label, v_power,
        v_cap, v_cap, v_now
      );
      RETURN true;
    EXCEPTION WHEN unique_violation THEN
      -- retry
    END;
  END LOOP;

  -- Fallback pass: any unoccupied coordinate outside capital plaza
  FOR i IN 1..30 LOOP
    v_nx := floor(random() * 200)::int;
    v_ny := floor(random() * 200)::int;
    IF v_nx BETWEEN 99 AND 101 AND v_ny BETWEEN 99 AND 101 THEN
      CONTINUE;
    END IF;
    BEGIN
      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level, owner_name, owner_power,
        resource_remaining, resource_capacity, updated_at
      )
      VALUES (
        v_nx, v_ny, v_clean_type, v_lvl, v_label, v_power,
        v_cap, v_cap, v_now
      );
      RETURN true;
    EXCEPTION WHEN unique_violation THEN
      -- retry
    END;
  END LOOP;

  RETURN false;
END;
$$;

REVOKE ALL ON FUNCTION public._spawn_world_tile_of_level(text, int) FROM PUBLIC, anon, authenticated;

-- 4. Guarantee minimum balanced count per level across 200x200 map
--    Rebel Camps: 10 per level (Lv.1..30) = ~300 total (< 0.8% of map)
--    Each Resource Type: 12 per level (Lv.1..10) = ~480 total (~1.2% of map)
CREATE OR REPLACE FUNCTION public.ensure_world_map_level_ecosystem()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_lvl int;
  v_cnt int;
  v_needed int;
  v_spawned_rebels int := 0;
  v_spawned_resources int := 0;
  v_res_type text;
  v_res_types text[] := ARRAY['oil_well', 'mineral_mine', 'farmland', 'power_plant'];
  k int;
BEGIN
  -- Rebel camps Lv.1..30 (target >= 10 each)
  FOR v_lvl IN 1..30 LOOP
    SELECT count(*)::int INTO v_cnt
    FROM public.world_map_tiles t
    WHERE t.tile_type = 'rebel_camp'
      AND t.level = v_lvl;

    v_needed := GREATEST(0, 10 - v_cnt);
    IF v_needed > 0 THEN
      FOR k IN 1..v_needed LOOP
        IF public._spawn_world_tile_of_level('rebel_camp', v_lvl) THEN
          v_spawned_rebels := v_spawned_rebels + 1;
        END IF;
      END LOOP;
    END IF;
  END LOOP;

  -- Resource nodes Lv.1..10 (target >= 12 un-depleted each per type)
  FOREACH v_res_type IN ARRAY v_res_types LOOP
    FOR v_lvl IN 1..10 LOOP
      SELECT count(*)::int INTO v_cnt
      FROM public.world_map_tiles t
      WHERE t.tile_type = v_res_type
        AND t.level = v_lvl
        AND COALESCE(t.resource_remaining, 0) > 0;

      v_needed := GREATEST(0, 12 - v_cnt);
      IF v_needed > 0 THEN
        FOR k IN 1..v_needed LOOP
          IF public._spawn_world_tile_of_level(v_res_type, v_lvl) THEN
            v_spawned_resources := v_spawned_resources + 1;
          END IF;
        END LOOP;
      END IF;
    END LOOP;
  END LOOP;

  RETURN jsonb_build_object(
    'spawned_rebels', v_spawned_rebels,
    'spawned_resources', v_spawned_resources
  );
END;
$$;

REVOKE ALL ON FUNCTION public.ensure_world_map_level_ecosystem() FROM PUBLIC, anon, authenticated;

-- 5. Exact-level Radar Search RPC (no fallback spawn — returns NULL if none exists)
CREATE OR REPLACE FUNCTION public.search_world_map_tile(
  p_tile_type text,
  p_min_level int DEFAULT 1,
  p_origin_x int DEFAULT 100,
  p_origin_y int DEFAULT 100
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_clean_type text := lower(trim(COALESCE(p_tile_type, '')));
  v_target_lvl int := GREATEST(1, COALESCE(p_min_level, 1));
  v_ox int := LEAST(199, GREATEST(0, COALESCE(p_origin_x, 100)));
  v_oy int := LEAST(199, GREATEST(0, COALESCE(p_origin_y, 100)));
  v_tile public.world_map_tiles%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF v_clean_type = 'pve_firm' OR v_clean_type = '' THEN
    RETURN NULL;
  END IF;

  SELECT * INTO v_tile
  FROM public.world_map_tiles t
  WHERE t.tile_type = v_clean_type
    AND (
      CASE
        WHEN v_clean_type = 'player_hq' THEN t.level >= v_target_lvl
        ELSE t.level = v_target_lvl
      END
    )
    AND (v_clean_type <> 'player_hq' OR t.owner_user_id IS NULL OR t.owner_user_id <> v_user_id)
    AND (
      v_clean_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
      OR (COALESCE(t.resource_remaining, 0) > 0 AND t.occupying_march_id IS NULL)
    )
  ORDER BY (power(t.x - v_ox, 2) + power(t.y - v_oy, 2)) ASC, t.x ASC, t.y ASC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN to_jsonb(v_tile);
END;
$$;

REVOKE ALL ON FUNCTION public.search_world_map_tile(text, int, int, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.search_world_map_tile(text, int, int, int) TO authenticated;

-- 6. Update Depleted Resource Cleanup & Same-Level Auto-Respawn Helper
CREATE OR REPLACE FUNCTION public._cleanup_and_respawn_resource_tile(
  p_x int,
  p_y int,
  p_tile_type text,
  p_level int DEFAULT 1
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_type text := lower(trim(COALESCE(p_tile_type, '')));
  v_lvl int := LEAST(10, GREATEST(1, COALESCE(p_level, 1)));
  v_cnt int := 0;
BEGIN
  IF v_clean_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
    RETURN;
  END IF;

  DELETE FROM public.world_map_tiles
  WHERE x = p_x
    AND y = p_y
    AND tile_type = v_clean_type
    AND COALESCE(resource_remaining, 0) <= 0
    AND occupying_march_id IS NULL;

  IF NOT FOUND THEN
    RETURN;
  END IF;

  SELECT count(*)::int INTO v_cnt
  FROM public.world_map_tiles t
  WHERE t.tile_type = v_clean_type
    AND t.level = v_lvl
    AND COALESCE(t.resource_remaining, 0) > 0;

  IF v_cnt < 12 THEN
    PERFORM public._spawn_world_tile_of_level(v_clean_type, v_lvl);
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public._cleanup_and_respawn_resource_tile(int, int, text, int) FROM PUBLIC, anon, authenticated;

-- 7. Rebel Camp Victory Cleanup & Same-Level Auto-Respawn Trigger
CREATE OR REPLACE FUNCTION public._trg_rebel_camp_ecosystem_respawn()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rebel_lvl int;
  v_cnt int := 0;
BEGIN
  IF NEW.outcome = 'victory'
     AND NEW.details IS NOT NULL
     AND (NEW.details->'rebel_rewards'->>'rebel_level') IS NOT NULL THEN
    v_rebel_lvl := LEAST(30, GREATEST(1, (NEW.details->'rebel_rewards'->>'rebel_level')::int));

    DELETE FROM public.world_map_tiles t
    WHERE t.x = NEW.target_x
      AND t.y = NEW.target_y
      AND t.tile_type = 'rebel_camp';

    SELECT count(*)::int INTO v_cnt
    FROM public.world_map_tiles t
    WHERE t.tile_type = 'rebel_camp'
      AND t.level = v_rebel_lvl;

    IF v_cnt < 10 THEN
      PERFORM public._spawn_world_tile_of_level('rebel_camp', v_rebel_lvl);
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_rebel_camp_ecosystem_respawn ON public.battle_reports;
CREATE TRIGGER trg_rebel_camp_ecosystem_respawn
  AFTER INSERT ON public.battle_reports
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_rebel_camp_ecosystem_respawn();

-- 8. Run initial ecosystem balancing pass now
SELECT public.ensure_world_map_level_ecosystem();
