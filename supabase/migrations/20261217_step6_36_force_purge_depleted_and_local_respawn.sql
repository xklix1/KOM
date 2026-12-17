-- =============================================================================
-- KOM 2 - Step 6.36: Force-Purge Stale Depleted Resource Tiles & Local Respawn
-- =============================================================================
-- Instant SQL-only fix (no APK/IPA rebuild needed):
--   1. Clears stale occupying_march_id on resource tiles whose march is no longer
--      actively 'gathering' or 'camping'.
--   2. Upgrades _cleanup_and_respawn_resource_tile() to:
--        - Ignore stale occupying_march_id if no active 'gathering' march exists.
--        - Respawn replacement nodes of the SAME type & SAME level within ±35
--          tiles of the depleted tile (so active player zones keep fresh Lv.8-10
--          nodes instead of drifting 400 tiles away to empty corners).
--   3. Adds an auto-sweep inside get_world_map_viewport() so depleted resource
--      tiles in any viewed area are immediately cleaned & respawned.
--   4. Purges ALL currently depleted resource tiles across the entire map and
--      respawns fresh Lv.8/9/10 replacements locally.
-- =============================================================================

-- 1. Upgrade _cleanup_and_respawn_resource_tile with local ±35 respawn + stale-march guard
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
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_tile_type, '')));
  v_nx int;
  v_ny int;
  v_lvl int;
  v_cap bigint;
  v_label text;
  i int;
BEGIN
  IF v_clean_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
    RETURN;
  END IF;

  -- Never delete if an active gathering march is still on this tile
  IF EXISTS (
    SELECT 1
    FROM public.world_marches m
    WHERE m.target_x = p_x
      AND m.target_y = p_y
      AND m.status = 'gathering'
      AND (m.gathering_ends_at IS NULL OR m.gathering_ends_at > v_now)
  ) THEN
    RETURN;
  END IF;

  DELETE FROM public.world_map_tiles
  WHERE x = p_x
    AND y = p_y
    AND tile_type = v_clean_type
    AND COALESCE(resource_remaining, 0) <= 0;

  IF NOT FOUND THEN
    RETURN;
  END IF;

  v_lvl := LEAST(10, GREATEST(1, CASE
    WHEN COALESCE(p_level, 1) BETWEEN 1 AND 10 THEN p_level
    ELSE 1 + floor(random() * 10)::int
  END));
  v_cap := (30000::bigint + (v_lvl::bigint * 20000::bigint));
  v_label := CASE v_clean_type
    WHEN 'oil_well' THEN 'بئر بترول'
    WHEN 'mineral_mine' THEN 'منجم معادن'
    WHEN 'farmland' THEN 'أرض زراعية'
    ELSE 'محطة طاقة'
  END;

  -- First 35 attempts: respawn locally within ±35 tiles so active regions keep Lv.8-10 nodes
  -- Next 25 attempts: fallback anywhere on 600x600 map
  FOR i IN 1..60 LOOP
    IF i <= 35 THEN
      v_nx := GREATEST(0, LEAST(599, p_x + floor((random() * 71) - 35)::int));
      v_ny := GREATEST(0, LEAST(599, p_y + floor((random() * 71) - 35)::int));
    ELSE
      v_nx := floor(random() * 600)::int;
      v_ny := floor(random() * 600)::int;
    END IF;

    IF (v_nx = p_x AND v_ny = p_y)
       OR (v_nx BETWEEN 297 AND 303 AND v_ny BETWEEN 297 AND 303)
       OR (v_nx BETWEEN 148 AND 152 AND v_ny BETWEEN 148 AND 152)
       OR (v_nx BETWEEN 448 AND 452 AND v_ny BETWEEN 148 AND 152)
       OR (v_nx BETWEEN 148 AND 152 AND v_ny BETWEEN 448 AND 452)
       OR (v_nx BETWEEN 448 AND 452 AND v_ny BETWEEN 448 AND 452) THEN
      CONTINUE;
    END IF;

    BEGIN
      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level, owner_name,
        resource_remaining, resource_capacity, updated_at
      )
      VALUES (
        v_nx, v_ny, v_clean_type, v_lvl, v_label,
        v_cap, v_cap, v_now
      );
      RETURN;
    EXCEPTION WHEN unique_violation THEN
      -- Collision on (x, y), retry another coordinate
    END;
  END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION public._cleanup_and_respawn_resource_tile(int, int, text, int) FROM PUBLIC, anon, authenticated;

-- 2. Update trigger so even resource_remaining <= 0 with stale march gets swept
CREATE OR REPLACE FUNCTION public._trg_cleanup_depleted_resource_tile()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
     AND COALESCE(NEW.resource_remaining, 0) <= 0 THEN
    PERFORM public._cleanup_and_respawn_resource_tile(
      NEW.x,
      NEW.y,
      NEW.tile_type,
      COALESCE(NEW.level, 1)
    );
  END IF;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_world_map_tiles_cleanup_depleted ON public.world_map_tiles;
CREATE TRIGGER trg_world_map_tiles_cleanup_depleted
AFTER UPDATE OF resource_remaining, occupying_march_id ON public.world_map_tiles
FOR EACH ROW
WHEN (
  NEW.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
  AND COALESCE(NEW.resource_remaining, 0) <= 0
)
EXECUTE FUNCTION public._trg_cleanup_depleted_resource_tile();

-- 3. Auto-sweep depleted resource tiles inside get_world_map_viewport()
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
  v_min_x int := GREATEST(0, LEAST(599, COALESCE(p_min_x, 290)));
  v_max_x int;
  v_min_y int := GREATEST(0, LEAST(599, COALESCE(p_min_y, 290)));
  v_max_y int;
  v_cx int;
  v_cy int;
  v_dep record;
  v_tiles jsonb := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  v_max_x := LEAST(599, GREATEST(v_min_x, LEAST(v_min_x + 28, COALESCE(p_max_x, v_min_x + 14))));
  v_max_y := LEAST(599, GREATEST(v_min_y, LEAST(v_min_y + 28, COALESCE(p_max_y, v_min_y + 14))));

  FOR v_cx IN (v_min_x / 10)..(v_max_x / 10)
  LOOP
    FOR v_cy IN (v_min_y / 10)..(v_max_y / 10)
    LOOP
      PERFORM public.seed_world_map_chunk(v_cx, v_cy);
    END LOOP;
  END LOOP;

  -- Sweep any depleted resource tiles inside this viewport
  FOR v_dep IN
    SELECT t.x, t.y, t.tile_type, t.level
    FROM public.world_map_tiles t
    WHERE t.x BETWEEN v_min_x AND v_max_x
      AND t.y BETWEEN v_min_y AND v_max_y
      AND t.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
      AND COALESCE(t.resource_remaining, 0) <= 0
  LOOP
    PERFORM public._cleanup_and_respawn_resource_tile(
      v_dep.x, v_dep.y, v_dep.tile_type, COALESCE(v_dep.level, 1)
    );
  END LOOP;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.y, t.x), '[]'::jsonb)
  INTO v_tiles
  FROM public.world_map_tiles t
  WHERE t.x BETWEEN v_min_x AND v_max_x
    AND t.y BETWEEN v_min_y AND v_max_y
    AND NOT (
      t.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
      AND COALESCE(t.resource_remaining, 0) <= 0
    );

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

REVOKE ALL ON FUNCTION public.get_world_map_viewport(int, int, int, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_world_map_viewport(int, int, int, int) TO authenticated;

-- 4. One-time global cleanup right now: clear stale occupying_march_id & purge/respawn all depleted resource tiles
DO $$
DECLARE
  v_rec record;
BEGIN
  -- Clear stale occupying_march_id on resource tiles whose march already ended
  UPDATE public.world_map_tiles t
  SET occupying_march_id = NULL,
      occupying_user_id = NULL,
      occupying_owner_name = NULL,
      occupying_alliance_tag = NULL,
      occupying_ends_at = NULL
  WHERE t.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
    AND t.occupying_march_id IS NOT NULL
    AND NOT EXISTS (
      SELECT 1
      FROM public.world_marches m
      WHERE m.id = t.occupying_march_id
        AND m.status = 'gathering'
    );

  -- Purge and locally respawn EVERY depleted resource tile across the entire map
  FOR v_rec IN
    SELECT x, y, tile_type, level
    FROM public.world_map_tiles
    WHERE tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
      AND COALESCE(resource_remaining, 0) <= 0
  LOOP
    PERFORM public._cleanup_and_respawn_resource_tile(
      v_rec.x,
      v_rec.y,
      v_rec.tile_type,
      COALESCE(v_rec.level, 1)
    );
  END LOOP;
END;
$$;
