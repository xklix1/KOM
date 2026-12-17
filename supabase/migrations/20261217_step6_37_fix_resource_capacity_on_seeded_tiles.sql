-- =============================================================================
-- KOM 2 - Step 6.37: Fix Missing resource_capacity on 600x600 Seeded Tiles
-- =============================================================================
-- Root cause: seed_world_map_chunk() in step6_29 inserted `resource_remaining`
-- without `resource_capacity`, leaving `resource_capacity = 0`. Flutter then
-- clamped `resourceRemaining.clamp(0, resourceCapacity)` -> 0, making FULL
-- Lv.8/9/10 resource tiles display "0" in the UI!
--
-- Instant SQL-only fix (no APK/IPA rebuild needed):
--   1. Backfills resource_capacity on all existing resource tiles immediately.
--   2. Fixes seed_world_map_chunk() to populate BOTH resource_remaining and
--      resource_capacity for all newly seeded chunks.
-- =============================================================================

-- 1. Backfill resource_capacity on all existing resource tiles right now
UPDATE public.world_map_tiles
SET resource_capacity = GREATEST(
      COALESCE(resource_remaining, 0),
      30000::bigint + (GREATEST(1, LEAST(10, COALESCE(level, 1)))::bigint * 20000::bigint)
    ),
    updated_at = timezone('utc', now())
WHERE tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
  AND COALESCE(resource_capacity, 0) < GREATEST(
      COALESCE(resource_remaining, 0),
      30000::bigint + (GREATEST(1, LEAST(10, COALESCE(level, 1)))::bigint * 20000::bigint)
    );

-- 2. Fix seed_world_map_chunk() to always write resource_capacity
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
  v_cx int := GREATEST(0, LEAST(59, COALESCE(p_chunk_x, 0)));
  v_cy int := GREATEST(0, LEAST(59, COALESCE(p_chunk_y, 0)));
  v_inserted_chunk int := 0;
  v_x int;
  v_y int;
  v_hash int;
  v_roll int;
  v_dist double precision;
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
      IF (v_x BETWEEN 297 AND 303 AND v_y BETWEEN 297 AND 303)
         OR (v_x BETWEEN 148 AND 152 AND v_y BETWEEN 148 AND 152)
         OR (v_x BETWEEN 448 AND 452 AND v_y BETWEEN 148 AND 152)
         OR (v_x BETWEEN 148 AND 152 AND v_y BETWEEN 448 AND 452)
         OR (v_x BETWEEN 448 AND 452 AND v_y BETWEEN 448 AND 452) THEN
        CONTINUE;
      END IF;

      IF public._is_water_tile(v_x, v_y) THEN
        CONTINUE;
      END IF;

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

      v_dist := sqrt(power(v_x - 300, 2) + power(v_y - 300, 2));
      v_level := GREATEST(1, LEAST(10, 10 - FLOOR(v_dist / 42.0)::int + (v_hash % 2)));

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
               ELSE LEAST(30, 1 + FLOOR(GREATEST(0, 420 - v_dist) / 14.0)::int + ((v_hash / 7) % 4))
          END
        ));
        v_tile_type := 'rebel_camp';
        v_level := v_rebel_lvl;
        v_capacity := 0;
        v_firm_name := 'متمردون Lv.' || v_rebel_lvl::text;
        v_power := (v_rebel_lvl::bigint * v_rebel_lvl::bigint * 120::bigint);
      END IF;

      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level, owner_name, owner_power,
        resource_remaining, resource_capacity, metadata
      )
      VALUES (
        v_x, v_y, v_tile_type, v_level, v_firm_name, v_power,
        v_capacity, v_capacity,
        jsonb_build_object('seeded_chunk', true, 'capacity', v_capacity)
      )
      ON CONFLICT (x, y) DO NOTHING;
    END LOOP;
  END LOOP;
END;
$$;
