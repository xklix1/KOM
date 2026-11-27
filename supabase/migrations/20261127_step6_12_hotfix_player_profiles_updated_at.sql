-- =========================================================================
-- Step 6.12: Hotfix missing player_profiles.updated_at & relocate_city
-- =========================================================================
-- Several KOM2 RPCs (VIP daily login/chest/bullion upgrade, IAP bullion
-- credit, bag shield activation) update public.player_profiles.updated_at.
-- Ensure the column exists idempotently, and ensure relocate_city updates
-- only map_x/map_y cleanly on player_profiles.

ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT timezone('utc', now());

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

REVOKE ALL ON FUNCTION public.relocate_city(int, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.relocate_city(int, int, text, int) TO authenticated;
