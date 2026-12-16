-- =============================================================================
-- KOM 2 - Step 6.33: Guaranteed Cleanup & Respawn of Depleted Resource Tiles
-- =============================================================================
-- Fixes resource buildings (farmland, iron mine, oil well, power plant) staying
-- visible on the World Map after their resource_remaining reaches 0:
--   1. Sets REPLICA IDENTITY FULL on world_map_tiles so Realtime DELETE events
--      carry (x, y) in oldRecord and Flutter removes the tile immediately.
--   2. Upgrades _cleanup_and_respawn_resource_tile to respawn across 600x600 map
--      (instead of legacy 200x200) avoiding Royal Capital (300,300) & 4 Cities.
--   3. Adds AFTER UPDATE trigger trg_world_map_tiles_cleanup_depleted so ANY
--      resource tile hitting resource_remaining <= 0 with occupying_march_id IS NULL
--      is automatically deleted & respawned.
--   4. Purges all existing zombie depleted resource tiles immediately.
-- =============================================================================

-- 1. Ensure Realtime DELETE payloads include (x, y) in oldRecord
ALTER TABLE public.world_map_tiles REPLICA IDENTITY FULL;

-- 2. Upgrade _cleanup_and_respawn_resource_tile for 600x600 map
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

  DELETE FROM public.world_map_tiles
  WHERE x = p_x
    AND y = p_y
    AND tile_type = v_clean_type
    AND COALESCE(resource_remaining, 0) <= 0
    AND occupying_march_id IS NULL;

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

  FOR i IN 1..40 LOOP
    v_nx := floor(random() * 600)::int;
    v_ny := floor(random() * 600)::int;
    -- Keep clear of Royal Capital (300,300) and 4 Regional Cities (150/450)
    IF (v_nx BETWEEN 297 AND 303 AND v_ny BETWEEN 297 AND 303)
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
      -- Collision on (x, y), retry another random coordinate
    END;
  END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION public._cleanup_and_respawn_resource_tile(int, int, text, int) FROM PUBLIC, anon, authenticated;

-- 3. Trigger: auto-delete & respawn any resource tile as soon as it becomes depleted and unoccupied
CREATE OR REPLACE FUNCTION public._trg_cleanup_depleted_resource_tile()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
     AND COALESCE(NEW.resource_remaining, 0) <= 0
     AND NEW.occupying_march_id IS NULL THEN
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
  AND NEW.occupying_march_id IS NULL
)
EXECUTE FUNCTION public._trg_cleanup_depleted_resource_tile();

-- 4. Immediately purge all existing depleted unoccupied resource tiles & respawn fresh ones
DO $$
DECLARE
  v_rec record;
BEGIN
  FOR v_rec IN
    SELECT x, y, tile_type, level
    FROM public.world_map_tiles
    WHERE tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
      AND COALESCE(resource_remaining, 0) <= 0
      AND occupying_march_id IS NULL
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
