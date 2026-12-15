-- =============================================================================
-- KOM 2 - Step 6.29:
--   1. Live Alliance Member Power Sync (backfill + automatic trigger)
--   2. World Map 600x600 Viewport, Chunk Seeder, Bookmarks & Relocate Fixes
--      (restores Royal Capital 300,300 & 4 Regional Cities visibility!)
--   3. Deterministic Water Lakes Mask (_is_water_tile) blocking HQ relocate & base
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Live Alliance Member Power & Name Sync
-- -----------------------------------------------------------------------------
UPDATE public.alliance_members m
SET power_score = GREATEST(0::bigint, COALESCE(p.power_score, 0::bigint)),
    display_name = COALESCE(NULLIF(p.company_name, ''), NULLIF(p.display_name, ''), m.display_name)
FROM public.player_profiles p
WHERE p.id = m.user_id OR p.user_id = m.user_id;

UPDATE public.alliances a
SET total_power = COALESCE(sub.sum_power, 0::bigint),
    member_count = COALESCE(sub.cnt, 0),
    updated_at = timezone('utc', now())
FROM (
  SELECT alliance_id, SUM(power_score)::bigint AS sum_power, COUNT(*)::int AS cnt
  FROM public.alliance_members
  GROUP BY alliance_id
) sub
WHERE a.id = sub.alliance_id;

CREATE OR REPLACE FUNCTION public._trg_sync_alliance_member_power()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := COALESCE(NEW.user_id, NEW.id);
  v_alliance_id uuid;
  v_new_name text := COALESCE(NULLIF(NEW.company_name, ''), NULLIF(NEW.display_name, ''), '');
BEGIN
  UPDATE public.alliance_members
  SET power_score = GREATEST(0::bigint, COALESCE(NEW.power_score, 0::bigint)),
      display_name = CASE WHEN v_new_name <> '' THEN v_new_name ELSE display_name END
  WHERE user_id = v_uid
  RETURNING alliance_id INTO v_alliance_id;

  IF v_alliance_id IS NOT NULL THEN
    UPDATE public.alliances a
    SET total_power = COALESCE((
          SELECT SUM(m.power_score)::bigint
          FROM public.alliance_members m
          WHERE m.alliance_id = v_alliance_id
        ), 0::bigint),
        updated_at = timezone('utc', now())
    WHERE a.id = v_alliance_id;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_alliance_member_power ON public.player_profiles;
CREATE TRIGGER trg_sync_alliance_member_power
AFTER UPDATE OF power_score, company_name, display_name ON public.player_profiles
FOR EACH ROW
EXECUTE FUNCTION public._trg_sync_alliance_member_power();

-- -----------------------------------------------------------------------------
-- 2. Deterministic Water Lakes Mask (Matches Flutter WorldMapGeography.isWaterTile)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._is_water_tile(p_x int, p_y int)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT
    -- 4 Inner Scenic Lakes (between Capital 300,300 and the 4 Regional Cities)
    (((p_x - 225)::numeric * (p_x - 225)::numeric) / 81.0 + ((p_y - 225)::numeric * (p_y - 225)::numeric) / 36.0) <= 1.0
    OR (((p_x - 375)::numeric * (p_x - 375)::numeric) / 81.0 + ((p_y - 225)::numeric * (p_y - 225)::numeric) / 36.0) <= 1.0
    OR (((p_x - 225)::numeric * (p_x - 225)::numeric) / 81.0 + ((p_y - 375)::numeric * (p_y - 375)::numeric) / 36.0) <= 1.0
    OR (((p_x - 375)::numeric * (p_x - 375)::numeric) / 81.0 + ((p_y - 375)::numeric * (p_y - 375)::numeric) / 36.0) <= 1.0
    -- 4 Outer Rim Lakes
    OR (((p_x - 85)::numeric * (p_x - 85)::numeric) / 100.0 + ((p_y - 300)::numeric * (p_y - 300)::numeric) / 49.0) <= 1.0
    OR (((p_x - 515)::numeric * (p_x - 515)::numeric) / 100.0 + ((p_y - 300)::numeric * (p_y - 300)::numeric) / 49.0) <= 1.0
    OR (((p_x - 300)::numeric * (p_x - 300)::numeric) / 100.0 + ((p_y - 85)::numeric * (p_y - 85)::numeric) / 49.0) <= 1.0
    OR (((p_x - 300)::numeric * (p_x - 300)::numeric) / 100.0 + ((p_y - 515)::numeric * (p_y - 515)::numeric) / 49.0) <= 1.0;
$$;

-- -----------------------------------------------------------------------------
-- 3. Re-ensure Royal Capital (300,300) & 4 Regional Cities exist on 600x600 map
-- -----------------------------------------------------------------------------
INSERT INTO public.world_map_tiles (
  x, y, tile_type, level, owner_name, occupant_title, owner_power, metadata
)
VALUES
  (300, 300, 'global_exchange', 30, 'العاصمة الملكية', 'ملك السيرفر', 100000,
    jsonb_build_object('site_key', 'royal_capital', 'conquest_site', true)),
  (150, 150, 'regional_city', 25, 'مدينة الشمال الاقتصادية', 'حاكم الشمال', 30000,
    jsonb_build_object('site_key', 'city_north_econ', 'conquest_site', true)),
  (450, 150, 'regional_city', 25, 'مدينة الشرق العسكرية', 'حاكم الشرق', 30000,
    jsonb_build_object('site_key', 'city_east_mil', 'conquest_site', true)),
  (150, 450, 'regional_city', 25, 'مدينة الغرب الدفاعية', 'حاكم الغرب', 30000,
    jsonb_build_object('site_key', 'city_west_def', 'conquest_site', true)),
  (450, 450, 'regional_city', 25, 'مدينة الجنوب اللوجستية', 'حاكم الجنوب', 30000,
    jsonb_build_object('site_key', 'city_south_log', 'conquest_site', true))
ON CONFLICT (x, y) DO UPDATE SET
  tile_type = EXCLUDED.tile_type,
  level = EXCLUDED.level,
  owner_name = COALESCE(NULLIF(public.world_map_tiles.owner_name, ''), EXCLUDED.owner_name),
  occupant_title = COALESCE(NULLIF(public.world_map_tiles.occupant_title, ''), EXCLUDED.occupant_title),
  metadata = COALESCE(public.world_map_tiles.metadata, '{}'::jsonb) || EXCLUDED.metadata,
  updated_at = timezone('utc', now());

-- -----------------------------------------------------------------------------
-- 4. Update seed_world_map_chunk for 600x600 (chunks 0..59) + water exclusion
-- -----------------------------------------------------------------------------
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
  v_cx int := GREATEST(0, LEAST(59, p_chunk_x));
  v_cy int := GREATEST(0, LEAST(59, p_chunk_y));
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
      -- Keep Royal Capital (300,300) and 4 Regional City plazas clear
      IF (v_x BETWEEN 297 AND 303 AND v_y BETWEEN 297 AND 303)
         OR (v_x BETWEEN 148 AND 152 AND v_y BETWEEN 148 AND 152)
         OR (v_x BETWEEN 448 AND 452 AND v_y BETWEEN 148 AND 152)
         OR (v_x BETWEEN 148 AND 152 AND v_y BETWEEN 448 AND 452)
         OR (v_x BETWEEN 448 AND 452 AND v_y BETWEEN 448 AND 452) THEN
        CONTINUE;
      END IF;

      -- Never spawn nodes on water tiles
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
        x, y, tile_type, level, owner_name, owner_power, resource_remaining, metadata
      )
      VALUES (
        v_x, v_y, v_tile_type, v_level, v_firm_name, v_power, v_capacity,
        jsonb_build_object('seeded_chunk', true, 'capacity', v_capacity)
      )
      ON CONFLICT (x, y) DO NOTHING;
    END LOOP;
  END LOOP;
END;
$$;

-- -----------------------------------------------------------------------------
-- 5. Update get_world_map_viewport for 600x600 (0..599)
-- -----------------------------------------------------------------------------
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

-- -----------------------------------------------------------------------------
-- 6. Update save_map_bookmark & relocate_city for 600x600 + water tile blocking
-- -----------------------------------------------------------------------------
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

  IF p_x < 0 OR p_x > 599 OR p_y < 0 OR p_y > 599 THEN
    RAISE EXCEPTION 'Coordinates out of bounds (0..599)';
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
     OR p_target_x < 0 OR p_target_x > 599
     OR p_target_y < 0 OR p_target_y > 599 THEN
    RAISE EXCEPTION 'INVALID_COORDS:الإحداثيات خارج نطاق الخريطة (0-599).';
  END IF;

  IF (p_target_x BETWEEN 297 AND 303 AND p_target_y BETWEEN 297 AND 303)
     OR (p_target_x BETWEEN 148 AND 152 AND p_target_y BETWEEN 148 AND 152)
     OR (p_target_x BETWEEN 448 AND 452 AND p_target_y BETWEEN 148 AND 152)
     OR (p_target_x BETWEEN 148 AND 152 AND p_target_y BETWEEN 448 AND 452)
     OR (p_target_x BETWEEN 448 AND 452 AND p_target_y BETWEEN 448 AND 452) THEN
    RAISE EXCEPTION 'CAPITAL_PLAZA_BLOCKED:لا يمكن نقل المدينة داخل ساحة العاصمة الملكية أو المدن الإقليمية.';
  END IF;

  IF public._is_water_tile(p_target_x, p_target_y) THEN
    RAISE EXCEPTION 'WATER_TILE_BLOCKED:لا يمكن نقل المدينة فوق المسطحات المائية.';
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
      map_y = p_target_y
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

GRANT EXECUTE ON FUNCTION public.get_world_map_viewport(int, int, int, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.save_map_bookmark(int, int, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.relocate_city(int, int, text, int) TO authenticated;
