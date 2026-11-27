-- =========================================================================
-- Step 6.11: World Map Spacing (>= 1 empty tile gap) & Lower Clutter Density
-- =========================================================================

-- 1. Update future chunk seeding so spawned resources/PvE nodes keep at least
--    1 empty tile perimeter and spawn at cleaner ~7% total map density.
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
      IF v_roll >= 8 THEN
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
          ELSE
            v_tile_type := 'power_plant';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'محطة طاقة';
        END CASE;
        v_power := 0;
      ELSIF v_roll BETWEEN 5 AND 6 THEN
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
      ELSE
        v_tile_type := 'pve_firm';
        v_capacity := 0;
        v_firm_name := 'شركة منافسة Lv.' || v_level::text;
        v_power := v_level * 650::bigint;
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

-- 2. Idempotent spacing & thinning pass on already-seeded unowned NPC/resource tiles:
--    Never touches player HQs, Global Exchange, camps, active march targets, or occupied nodes.
DO $$
DECLARE
  v_has_occ boolean := false;
  v_rec record;
BEGIN
  IF to_regclass('public.world_map_tiles') IS NULL THEN
    RETURN;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'world_map_tiles'
      AND column_name = 'occupying_user_id'
  ) INTO v_has_occ;

  DROP TABLE IF EXISTS pg_temp._protected_coords;
  CREATE TEMP TABLE _protected_coords (
    x int NOT NULL,
    y int NOT NULL,
    PRIMARY KEY (x, y)
  );

  INSERT INTO _protected_coords (x, y)
  SELECT t.x, t.y
  FROM public.world_map_tiles t
  WHERE t.tile_type IN ('player_hq', 'global_exchange', 'camp')
     OR t.owner_user_id IS NOT NULL
  ON CONFLICT (x, y) DO NOTHING;

  IF v_has_occ THEN
    EXECUTE '
      INSERT INTO _protected_coords (x, y)
      SELECT t.x, t.y
      FROM public.world_map_tiles t
      WHERE t.occupying_user_id IS NOT NULL
      ON CONFLICT (x, y) DO NOTHING
    ';
  END IF;

  IF to_regclass('public.world_marches') IS NOT NULL THEN
    INSERT INTO _protected_coords (x, y)
    SELECT m.target_x, m.target_y
    FROM public.world_marches m
    WHERE m.status NOT IN ('completed', 'cancelled')
    ON CONFLICT (x, y) DO NOTHING;
  END IF;

  -- Remove unoccupied unowned NPC clutter touching any protected coordinate
  DELETE FROM public.world_map_tiles n
  WHERE n.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant', 'rebel_camp', 'pve_firm')
    AND NOT EXISTS (
      SELECT 1 FROM _protected_coords p
      WHERE p.x = n.x AND p.y = n.y
    )
    AND EXISTS (
      SELECT 1
      FROM _protected_coords p
      WHERE (p.x <> n.x OR p.y <> n.y)
        AND p.x BETWEEN n.x - 1 AND n.x + 1
        AND p.y BETWEEN n.y - 1 AND n.y + 1
    );

  -- Enforce >= 1 empty square gap among remaining unprotected NPC/resource tiles
  FOR v_rec IN (
    SELECT t.x, t.y
    FROM public.world_map_tiles t
    WHERE t.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant', 'rebel_camp', 'pve_firm')
      AND NOT EXISTS (
        SELECT 1 FROM _protected_coords p
        WHERE p.x = t.x AND p.y = t.y
      )
    ORDER BY t.y ASC, t.x ASC
  )
  LOOP
    IF EXISTS (
      SELECT 1
      FROM public.world_map_tiles other
      WHERE (other.x <> v_rec.x OR other.y <> v_rec.y)
        AND other.x BETWEEN v_rec.x - 1 AND v_rec.x + 1
        AND other.y BETWEEN v_rec.y - 1 AND v_rec.y + 1
        AND (
          other.y < v_rec.y
          OR (other.y = v_rec.y AND other.x < v_rec.x)
          OR EXISTS (
            SELECT 1 FROM _protected_coords p
            WHERE p.x = other.x AND p.y = other.y
          )
        )
    ) THEN
      DELETE FROM public.world_map_tiles
      WHERE x = v_rec.x AND y = v_rec.y;
    END IF;
  END LOOP;

  DROP TABLE IF EXISTS pg_temp._protected_coords;
END;
$$;

-- 3. Hotfix relocate_city bag item lookup: player_bag_items PK is (user_id, item_key), not id
CREATE OR REPLACE FUNCTION public.relocate_city(
  p_target_x int,
  p_target_y int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile jsonb;
  v_target public.world_map_tiles%ROWTYPE;
  v_hq_tile public.world_map_tiles%ROWTYPE;
  v_bag public.player_bag_items%ROWTYPE;
  v_active_marches int := 0;
  v_active_rallies int := 0;
  v_used_ticket boolean := false;
  v_bullion_cost int := 0;
  v_bullion_bal bigint := 0;
  v_alliance_tag text;
  v_owner_name text;
  v_hq_lvl int := 1;
  v_power bigint := 0;
  v_shield_ends timestamptz;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_target_x IS NULL OR p_target_y IS NULL
     OR p_target_x < 0 OR p_target_x > 199
     OR p_target_y < 0 OR p_target_y > 199 THEN
    RAISE EXCEPTION 'INVALID_COORDS:الإحداثيات خارج نطاق الخريطة (0-199).';
  END IF;

  IF p_target_x BETWEEN 99 AND 101 AND p_target_y BETWEEN 99 AND 101 THEN
    RAISE EXCEPTION 'CAPITAL_PLAZA_BLOCKED:لا يمكن نقل المدينة داخل ساحة البورصة العالمية.';
  END IF;

  IF p_idempotency_key IS NOT NULL
     AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  PERFORM 1 FROM public.player_profiles
  WHERE id = v_user_id OR user_id = v_user_id
  FOR UPDATE;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT COUNT(*)::int INTO v_active_marches
  FROM public.world_marches m
  WHERE m.owner_user_id = v_user_id
    AND m.status IN ('marching', 'gathering', 'camping', 'returning');

  IF v_active_marches > 0 THEN
    RAISE EXCEPTION 'ACTIVE_MARCHES_BLOCK_RELOCATE:يرجى إرجاع جميع الحملات والمعسكرات النشطة قبل نقل المدينة.';
  END IF;

  IF to_regclass('public.world_rallies') IS NOT NULL THEN
    SELECT COUNT(*)::int INTO v_active_rallies
    FROM public.world_rallies r
    WHERE r.leader_user_id = v_user_id
      AND r.status IN ('preparing', 'marching');
    IF v_active_rallies > 0 THEN
      RAISE EXCEPTION 'ACTIVE_RALLIES_BLOCK_RELOCATE:يرجى إنهاء الحشود النشطة قبل نقل المدينة.';
    END IF;
  END IF;

  SELECT * INTO v_target
  FROM public.world_map_tiles t
  WHERE t.x = p_target_x AND t.y = p_target_y
  FOR UPDATE;

  IF FOUND THEN
    RAISE EXCEPTION 'TILE_OCCUPIED:لا يمكن نقل المدينة إلى موقع مشغول (%).', v_target.tile_type;
  END IF;

  SELECT * INTO v_bag
  FROM public.player_bag_items b
  WHERE b.user_id = v_user_id AND b.item_key = 'city_relocate'
  FOR UPDATE;

  IF FOUND AND v_bag.quantity >= 1 THEN
    v_used_ticket := true;
    v_bullion_cost := 0;
    IF v_bag.quantity = 1 THEN
      DELETE FROM public.player_bag_items
      WHERE user_id = v_user_id AND item_key = 'city_relocate';
    ELSE
      UPDATE public.player_bag_items
      SET quantity = quantity - 1,
          updated_at = v_now
      WHERE user_id = v_user_id AND item_key = 'city_relocate';
    END IF;
  ELSE
    v_bullion_cost := 150;
    PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_bullion_cost);
    v_bullion_bal := COALESCE(NULLIF(v_profile->>'bullion', '')::bigint, 0);
    IF v_bullion_bal < v_bullion_cost THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:يتطلب نقل المدينة 150 سبيكة ذهبية أو بطاقة نقل.';
    END IF;

    PERFORM public._set_bullion_tx_context(
      'relocate_city',
      format('نقل المدينة إلى (%s, %s)', p_target_x, p_target_y),
      format('Relocate city to (%s, %s)', p_target_x, p_target_y),
      format('%s,%s', p_target_x, p_target_y)
    );

    UPDATE public.player_profiles
    SET bullion = bullion - v_bullion_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_owner_name := COALESCE(
    NULLIF(v_profile->>'company_name', ''),
    NULLIF(v_profile->>'display_name', ''),
    'قائد الإمبراطورية'
  );
  v_hq_lvl := GREATEST(1, COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1));
  v_power := GREATEST(0, COALESCE(NULLIF(v_profile->>'power_score', '')::bigint, 0));
  v_shield_ends := NULLIF(v_profile->>'shield_ends_at', '')::timestamptz;

  IF NULLIF(v_profile->>'alliance_id', '') IS NOT NULL
     AND to_regclass('public.alliances') IS NOT NULL THEN
    EXECUTE 'SELECT a.tag FROM public.alliances a WHERE a.id = $1 LIMIT 1'
      INTO v_alliance_tag USING (v_profile->>'alliance_id')::uuid;
  END IF;

  UPDATE public.world_map_tiles
  SET x = p_target_x,
      y = p_target_y,
      owner_name = v_owner_name,
      owner_power = v_power,
      level = v_hq_lvl,
      alliance_tag = v_alliance_tag,
      shield_ends_at = v_shield_ends,
      updated_at = v_now
  WHERE owner_user_id = v_user_id
    AND tile_type = 'player_hq'
  RETURNING * INTO v_hq_tile;

  IF NOT FOUND THEN
    INSERT INTO public.world_map_tiles (
      x, y, tile_type, level, owner_user_id, owner_name, owner_power,
      alliance_tag, shield_ends_at, metadata
    )
    VALUES (
      p_target_x, p_target_y, 'player_hq', v_hq_lvl, v_user_id, v_owner_name, v_power,
      v_alliance_tag, v_shield_ends, jsonb_build_object('relocated_at', v_now)
    )
    RETURNING * INTO v_hq_tile;
  END IF;

  UPDATE public.player_profiles
  SET map_x = p_target_x,
      map_y = p_target_y,
      updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'used_ticket', v_used_ticket,
    'bullion_spent', v_bullion_cost,
    'map_x', p_target_x,
    'map_y', p_target_y,
    'tile', to_jsonb(v_hq_tile),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'relocate_city', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.relocate_city(int, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.relocate_city(int, int, text, int) TO authenticated;
