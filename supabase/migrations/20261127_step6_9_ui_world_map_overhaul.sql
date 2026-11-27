-- ============================================================================
-- KOM 2.0 - Step 6.9: Conquerors UI Overhaul, Dedicated Barracks Instant
-- Recruit, City/Power Commander Details, Relocate City, and Camp/Occupy
-- ============================================================================

-- 1. Widen CHECK constraints cleanly for 'camp' tiles/marches & 'utility' bag items
DO $$
DECLARE
  v_con record;
BEGIN
  -- 1.1 world_map_tiles.tile_type -> add 'camp'
  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      WHERE c.conrelid = 'public.world_map_tiles'::regclass
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%tile_type%'
    LOOP
      EXECUTE format('ALTER TABLE public.world_map_tiles DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;

    ALTER TABLE public.world_map_tiles
      ADD CONSTRAINT world_map_tiles_tile_type_check
      CHECK (
        tile_type IN (
          'global_exchange',
          'player_hq',
          'oil_well',
          'mineral_mine',
          'farmland',
          'power_plant',
          'pve_firm',
          'rebel_camp',
          'camp'
        )
      );
  END IF;

  -- 1.2 world_marches.march_type -> add 'camp' & world_marches.status -> add 'camping'
  IF to_regclass('public.world_marches') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      WHERE c.conrelid = 'public.world_marches'::regclass
        AND c.contype = 'c'
        AND (
          pg_get_constraintdef(c.oid) ILIKE '%march_type%'
          OR pg_get_constraintdef(c.oid) ILIKE '%status%'
        )
    LOOP
      EXECUTE format('ALTER TABLE public.world_marches DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;

    ALTER TABLE public.world_marches
      ADD CONSTRAINT world_marches_march_type_check
      CHECK (march_type IN ('spy', 'attack', 'gather', 'rally', 'camp'));

    ALTER TABLE public.world_marches
      ADD CONSTRAINT world_marches_status_check
      CHECK (status IN ('marching', 'gathering', 'camping', 'returning', 'completed', 'cancelled'));
  END IF;

  -- 1.3 bag_item_catalog.category -> add 'utility'
  IF to_regclass('public.bag_item_catalog') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      WHERE c.conrelid = 'public.bag_item_catalog'::regclass
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%category%'
    LOOP
      EXECUTE format('ALTER TABLE public.bag_item_catalog DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;

    ALTER TABLE public.bag_item_catalog
      ADD CONSTRAINT bag_item_catalog_category_check
      CHECK (category IN ('speedup', 'resource', 'shield', 'hero', 'crystal', 'vip', 'utility'));
  END IF;
END
$$;

-- 2. Add 'city_relocate' bag item and grant 2 free tickets to existing & new commanders
INSERT INTO public.bag_item_catalog (
  item_key,
  category,
  name_ar,
  name_en,
  description_ar,
  description_en,
  effect_type,
  effect_value,
  rarity,
  sort_order,
  is_usable
)
VALUES (
  'city_relocate',
  'utility',
  'بطاقة نقل المدينة',
  'City Relocator',
  'تسمح بنقل مقر مدينتك إلى أي مربع فارغ على خريطة العالم.',
  'Relocates your City HQ to any unoccupied coordinate on the World Map.',
  'relocate_city',
  1,
  'rare',
  38,
  false
)
ON CONFLICT (item_key) DO UPDATE SET
  category = EXCLUDED.category,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  description_ar = EXCLUDED.description_ar,
  description_en = EXCLUDED.description_en,
  effect_type = EXCLUDED.effect_type,
  effect_value = EXCLUDED.effect_value,
  rarity = EXCLUDED.rarity,
  sort_order = EXCLUDED.sort_order,
  is_usable = EXCLUDED.is_usable;

DO $$
DECLARE
  v_now timestamptz := timezone('utc', now());
BEGIN
  IF to_regclass('public.player_bag_items') IS NOT NULL
     AND to_regclass('public.player_profiles') IS NOT NULL THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    SELECT DISTINCT COALESCE(p.user_id, p.id), 'city_relocate', 2, v_now
    FROM public.player_profiles p
    WHERE COALESCE(p.user_id, p.id) IS NOT NULL
    ON CONFLICT (user_id, item_key) DO NOTHING;
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public._grant_welcome_bag_locked(
  p_user_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_granted boolean := false;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN;
  END IF;

  SELECT COALESCE(p.bag_welcome_granted, false)
  INTO v_granted
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND OR v_granted THEN
    RETURN;
  END IF;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at) VALUES
    (p_user_id, 'speedup_5m', 5, v_now),
    (p_user_id, 'speedup_15m', 2, v_now),
    (p_user_id, 'speedup_60m', 1, v_now),
    (p_user_id, 'crate_cash_5k', 3, v_now),
    (p_user_id, 'crate_food_5k', 3, v_now),
    (p_user_id, 'crate_iron_5k', 2, v_now),
    (p_user_id, 'crate_oil_2k', 1, v_now),
    (p_user_id, 'shield_4h', 1, v_now),
    (p_user_id, 'vip_points_100', 1, v_now),
    (p_user_id, 'city_relocate', 2, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  UPDATE public.player_profiles
  SET bag_welcome_granted = true
  WHERE id = p_user_id OR user_id = p_user_id;
END;
$$;

-- 3. Relocate City RPC (uses city_relocate bag ticket first or 150 Bullion)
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

  -- Check relocation ticket in bag first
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

-- 4. Train Units Instant RPC (resources + bullion instant finish in 1 atomic transaction)
CREATE OR REPLACE FUNCTION public.train_units_instant(
  p_unit_type text,
  p_tier int,
  p_quantity int,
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
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
  v_barracks_key text;
  v_barracks_lvl int := 0;
  v_effective_hq int := 1;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_bullion bigint := 0;
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_bullion_cost int := 0;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') THEN
    RAISE EXCEPTION 'Invalid unit type';
  END IF;
  IF p_tier IS NULL OR p_tier < 1 OR p_tier > 10 THEN
    RAISE EXCEPTION 'Unit tier must be between 1 and 10';
  END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN
    RAISE EXCEPTION 'Quantity must be between 1 and 500';
  END IF;

  IF p_idempotency_key IS NOT NULL
     AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'infantry_barracks'
    WHEN 'snipers' THEN 'snipers_barracks'
    WHEN 'war_machines' THEN 'war_machines_barracks'
    ELSE 'cargo_barracks'
  END;

  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';

  SELECT COALESCE(MAX(b.level), 0) INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key IN (v_barracks_key,
    CASE v_clean_type WHEN 'infantry' THEN 'guards_barracks' WHEN 'snipers' THEN 'hackers_barracks' WHEN 'war_machines' THEN 'media_barracks' ELSE 'cargo_barracks' END);

  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_effective_hq < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ Lv.% for T%', v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;
  v_train_speed_bps := v_train_speed_bps + (GREATEST(0, v_barracks_lvl) * 200);

  v_total_cash := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_food := v_stats.train_food_cost::bigint * p_quantity;
  v_total_iron := v_stats.train_iron_cost::bigint * p_quantity;
  v_total_oil := v_stats.train_oil_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );

  v_bullion_cost := public.compute_bullion_speedup_cost(v_total_seconds);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_bullion_cost);

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);
  v_bullion := COALESCE(NULLIF(v_profile->>'bullion', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for instant training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for instant training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for instant training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for instant training'; END IF;
  IF v_bullion < v_bullion_cost THEN RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training', v_bullion_cost; END IF;

  IF v_bullion_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'train_units_instant',
      format('تجنيد فوري (%s × %s T%s)', p_quantity, v_clean_type, p_tier),
      format('Instant train (%sx %s T%s)', p_quantity, v_clean_type, p_tier),
      v_clean_type || ':T' || p_tier::text
    );
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_total_cash,
      food = food - v_total_food,
      iron = iron - v_total_iron,
      oil = oil - v_total_oil,
      bullion = bullion - v_bullion_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  UPDATE public.player_units
  SET ready_count = ready_count + p_quantity,
      updated_at = v_now
  WHERE user_id = v_user_id AND unit_type = v_clean_type AND tier = p_tier
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    PERFORM public.recalculate_player_power_score(v_user_id);
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', p_quantity,
    'train_seconds', v_total_seconds,
    'bullion_spent', v_bullion_cost,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'train_units_instant', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.train_units_instant(text, int, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.train_units_instant(text, int, int, text, int) TO authenticated;

-- 5. Commander City & Power Details RPC (Images 3-6 stats)
CREATE OR REPLACE FUNCTION public.get_commander_city_details()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_alliance_name text;
  v_alliance_tag text;
  v_alliance_role text;
  v_gear_power bigint := 0;
  v_building_power bigint := 0;
  v_troop_power bigint := 0;
  v_heroes_power bigint := 0;
  v_science_power bigint := 0;
  v_traps_power bigint := 0;
  v_mega_power bigint := 0;
  v_commander_power bigint := 0;
  v_total_power bigint := 0;
  v_troops_in_citadel bigint := 0;
  v_infantry_cnt bigint := 0;
  v_snipers_cnt bigint := 0;
  v_war_machines_cnt bigint := 0;
  v_cargo_cnt bigint := 0;
  v_marching_cnt bigint := 0;
  v_wounded_cnt bigint := 0;
  v_kills_total bigint := 0;
  v_wins_count int := 0;
  v_spy_count int := 0;
  v_losses_total bigint := 0;
  v_healed_total bigint := 0;
  v_strongest_hero_power bigint := 0;
  v_strongest_squad_power bigint := 0;
  v_defense public.player_city_defenses%ROWTYPE;
  v_sci jsonb := '{}'::jsonb;
  v_gear jsonb := '{}'::jsonb;
  v_garrison_hero jsonb := '{}'::jsonb;
  v_max_marches int := 2;
  v_max_heroes int := 2;
  v_food_upkeep bigint := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    PERFORM public.recalculate_player_power_score(v_user_id);
  END IF;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  IF NULLIF(v_profile->>'alliance_id', '') IS NOT NULL
     AND to_regclass('public.alliances') IS NOT NULL THEN
    SELECT a.name, a.tag INTO v_alliance_name, v_alliance_tag
    FROM public.alliances a
    WHERE a.id = (v_profile->>'alliance_id')::uuid
    LIMIT 1;
  END IF;

  IF to_regclass('public.alliance_members') IS NOT NULL THEN
    SELECT m.role INTO v_alliance_role
    FROM public.alliance_members m
    WHERE m.user_id = v_user_id
    LIMIT 1;
  END IF;

  IF to_regprocedure('public.get_player_gear_bonuses(uuid)') IS NOT NULL THEN
    SELECT COALESCE(total_gear_power, 0)::bigint INTO v_gear_power
    FROM public.get_player_gear_bonuses(v_user_id);
  END IF;

  SELECT COALESCE(SUM(b.level * 100), 0)::bigint INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id;

  IF to_regclass('public.player_units') IS NOT NULL THEN
    SELECT
      COALESCE(SUM(u.ready_count + u.sheltered_count), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'infantry' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'snipers' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'war_machines' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'cargo' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(u.marching_count), 0)::bigint,
      COALESCE(SUM(u.wounded_count), 0)::bigint,
      COALESCE(SUM((u.ready_count + u.sheltered_count + u.marching_count) * st.power), 0)::bigint
    INTO
      v_troops_in_citadel,
      v_infantry_cnt, v_snipers_cnt, v_war_machines_cnt, v_cargo_cnt,
      v_marching_cnt, v_wounded_cnt, v_troop_power
    FROM public.player_units u
    CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
    WHERE u.user_id = v_user_id;
  END IF;

  v_food_upkeep := GREATEST(0, ROUND(v_troops_in_citadel * 1.2)::bigint);

  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    SELECT
      COALESCE(SUM((h.level * 45) + (h.stars * 180)), 0)::bigint,
      COALESCE(MAX((h.level * 45) + (h.stars * 180)), 0)::bigint
    INTO v_heroes_power, v_strongest_hero_power
    FROM public.player_heroes h
    WHERE h.user_id = v_user_id AND h.is_unlocked = true;
  END IF;

  IF to_regclass('public.player_research_progress') IS NOT NULL THEN
    SELECT COALESCE(SUM(r.level * 250), 0)::bigint INTO v_science_power
    FROM public.player_research_progress r WHERE r.user_id = v_user_id;
  END IF;
  IF to_regclass('public.player_science_research') IS NOT NULL
     AND to_regclass('public.science_tech_configs') IS NOT NULL THEN
    v_science_power := v_science_power + COALESCE((
      SELECT SUM(r.level * c.power_per_level)::bigint
      FROM public.player_science_research r
      JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
      WHERE r.user_id = v_user_id
    ), 0);
  END IF;

  v_defense := public.ensure_defense_row(v_user_id);
  v_traps_power := COALESCE(
    v_defense.anti_armor_traps + v_defense.anti_sniper_traps + v_defense.anti_infantry_traps,
    0
  )::bigint * 18;

  v_commander_power := COALESCE(NULLIF(v_profile->>'commander_level', '')::bigint, 1) * 250
                     + COALESCE(NULLIF(v_profile->>'vip_level', '')::bigint, 1) * 150;

  v_total_power := GREATEST(
    COALESCE(NULLIF(v_profile->>'power_score', '')::bigint, 0),
    v_gear_power + v_building_power + v_troop_power + v_heroes_power + v_science_power
  );
  v_mega_power := GREATEST(
    0,
    v_total_power - v_gear_power - v_building_power - v_troop_power - v_heroes_power - v_science_power
  );
  v_strongest_squad_power := v_troop_power + v_strongest_hero_power;

  IF to_regclass('public.battle_reports') IS NOT NULL THEN
    SELECT
      COALESCE(SUM(
        CASE WHEN br.report_type = 'defense'
          THEN COALESCE(NULLIF(br.details->'defender_totals'->>'kills', '')::bigint, 0)
          ELSE COALESCE(NULLIF(br.details->'attacker_totals'->>'kills', '')::bigint, 0)
        END
      ), 0)::bigint,
      COUNT(*) FILTER (WHERE br.outcome = 'victory')::int,
      COUNT(*) FILTER (WHERE br.report_type = 'spy')::int,
      COALESCE(SUM(
        CASE WHEN br.report_type = 'defense'
          THEN COALESCE(br.defender_losses, 0)
          ELSE COALESCE(br.attacker_losses, 0)
        END
      ), 0)::bigint
    INTO v_kills_total, v_wins_count, v_spy_count, v_losses_total
    FROM public.battle_reports br
    WHERE br.user_id = v_user_id AND br.deleted_at IS NULL;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
  END IF;
  IF to_regprocedure('public.get_player_combat_gear_bonuses(uuid)') IS NOT NULL THEN
    v_gear := public.get_player_combat_gear_bonuses(v_user_id);
  END IF;
  IF to_regprocedure('public.compute_heroes_combat_bonuses(uuid,jsonb,boolean)') IS NOT NULL THEN
    v_garrison_hero := public.compute_heroes_combat_bonuses(v_user_id, NULL, true);
  END IF;
  IF to_regprocedure('public.compute_player_max_marches(uuid)') IS NOT NULL THEN
    v_max_marches := public.compute_player_max_marches(v_user_id);
  END IF;
  IF to_regprocedure('public.compute_player_max_march_heroes(uuid)') IS NOT NULL THEN
    v_max_heroes := public.compute_player_max_march_heroes(v_user_id);
  END IF;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', v_profile,
    'alliance', jsonb_build_object(
      'name', v_alliance_name,
      'tag', v_alliance_tag,
      'role', v_alliance_role
    ),
    'troops', jsonb_build_object(
      'total_in_citadel', v_troops_in_citadel,
      'infantry', v_infantry_cnt,
      'snipers', v_snipers_cnt,
      'war_machines', v_war_machines_cnt,
      'cargo', v_cargo_cnt,
      'marching', v_marching_cnt,
      'wounded', v_wounded_cnt
    ),
    'power_breakdown', jsonb_build_object(
      'total_power', v_total_power,
      'commander_power', v_commander_power,
      'heroes_power', v_heroes_power,
      'troops_power', v_troop_power,
      'buildings_power', v_building_power,
      'science_power', v_science_power,
      'traps_power', v_traps_power,
      'gear_power', v_gear_power,
      'mega_power', v_mega_power
    ),
    'battle_record', jsonb_build_object(
      'kills_total', v_kills_total,
      'wins_count', v_wins_count,
      'spy_count', v_spy_count,
      'losses_total', v_losses_total,
      'healed_total', v_healed_total,
      'strongest_hero_power', v_strongest_hero_power,
      'strongest_squad_power', v_strongest_squad_power
    ),
    'military_stats', jsonb_build_object(
      'max_marches', v_max_marches,
      'max_march_heroes', v_max_heroes,
      'march_speed_bps', COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0),
      'return_speed_bps', COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0),
      'gather_speed_bps', COALESCE(NULLIF(v_sci->>'sup_gather_speed_bps', '')::int, 0),
      'food_upkeep_per_hour', v_food_upkeep,
      'wall_level', COALESCE(v_defense.wall_level, 1),
      'wall_hp', COALESCE(v_defense.wall_hp, 2000),
      'hospital_capacity', 100 + COALESCE(v_defense.emergency_center_level, 1) * 120,
      'heal_speed_bps', COALESCE(NULLIF(v_sci->>'sup_heal_speed_bps', '')::int, 0),
      'stamina_max', COALESCE(NULLIF(v_profile->>'stamina_max', '')::int, 120),
      'all_attack_bps', COALESCE(NULLIF(v_sci->>'mil_all_attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_gear->>'attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_garrison_hero->>'all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_sci->>'mil_all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_gear->>'defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_garrison_hero->>'all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_gear->>'vitality_bps', '')::int, 0)
                          + COALESCE(NULLIF(v_garrison_hero->>'all_vitality_bps', '')::int, 0)
    ),
    'science_bonuses', v_sci,
    'combat_gear_bonuses', v_gear
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_commander_city_details() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_commander_city_details() TO authenticated;

-- 6. Update get_combat_overview() to include 'camping' marches
CREATE OR REPLACE FUNCTION public.get_combat_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_defense public.player_city_defenses%ROWTYPE;
  v_units jsonb := '[]'::jsonb;
  v_marches jsonb := '[]'::jsonb;
  v_rallies jsonb := '[]'::jsonb;
  v_reports jsonb := '[]'::jsonb;
  v_max_marches int := 2;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.claim_completed_training();
  PERFORM public.claim_completed_healing();
  PERFORM public.resolve_due_marches();
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  v_max_marches := public.compute_player_max_marches(v_user_id);

  SELECT COALESCE(jsonb_agg(to_jsonb(u) ORDER BY u.unit_type, u.tier), '[]'::jsonb)
  INTO v_units
  FROM public.player_units u
  WHERE u.user_id = v_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC), '[]'::jsonb)
  INTO v_marches
  FROM public.world_marches m
  WHERE m.status IN ('marching', 'gathering', 'camping', 'returning')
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
    WHERE user_id = v_user_id AND deleted_at IS NULL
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
    'reports', v_reports,
    'max_marches', v_max_marches
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_combat_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_combat_overview() TO authenticated;

-- 7. Update dispatch_world_march to support 'camp' onto empty tiles + include 'camping' in busy checks
CREATE OR REPLACE FUNCTION public.dispatch_world_march(
  p_march_type text,
  p_target_x int,
  p_target_y int,
  p_units jsonb,
  p_idempotency_key uuid,
  p_hero_keys jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_march_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_origin_x int;
  v_origin_y int;
  v_owner_name text;
  v_target public.world_map_tiles%ROWTYPE;
  v_has_target boolean := false;
  v_active_count int := 0;
  v_max_marches int := 2;
  v_max_heroes int := 2;
  v_clean_heroes jsonb := '[]'::jsonb;
  v_hero_seen text[] := ARRAY[]::text[];
  v_hkey text;
  v_hero_unlocked boolean;
  v_busy_count int := 0;
  v_hero_bonuses jsonb := '{}'::jsonb;
  v_max_rebel_defeated int := 0;
  v_cur_stamina int := 120;
  v_max_stamina int := 120;
  v_stam_updated timestamptz;
  v_stam_gained int := 0;
  v_eff_stamina int := 120;
  v_new_stam_updated timestamptz;
  v_normalized_units jsonb;
  v_distance double precision;
  v_speed_per_tile int;
  v_sci jsonb;
  v_march_speed_bps int := 0;
  v_return_speed_bps int := 0;
  v_travel_secs int;
  v_return_secs int;
  v_arrives_at timestamptz;
  v_returns_at timestamptz;
  v_inserted public.world_marches%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('spy', 'attack', 'gather', 'camp') THEN RAISE EXCEPTION 'Invalid march type'; END IF;

  IF p_target_x < 0 OR p_target_x > 199 OR p_target_y < 0 OR p_target_y > 199 THEN
    RAISE EXCEPTION 'INVALID_COORDS:Target coordinate out of map bounds';
  END IF;

  SELECT m.response INTO v_existing FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  IF p_hero_keys IS NOT NULL AND jsonb_typeof(p_hero_keys) = 'array' THEN
    FOR v_hkey IN SELECT jsonb_array_elements_text(p_hero_keys) LOOP
      v_hkey := public._normalize_hero_key(v_hkey);
      IF v_hkey = '' OR v_hkey = ANY (v_hero_seen) THEN
        CONTINUE;
      END IF;
      SELECT h.is_unlocked INTO v_hero_unlocked
      FROM public.player_heroes h
      WHERE h.user_id = v_user_id AND h.hero_key = v_hkey
      FOR UPDATE;
      IF NOT FOUND OR NOT COALESCE(v_hero_unlocked, false) THEN
        RAISE EXCEPTION 'HERO_LOCKED:Hero % is not unlocked', v_hkey;
      END IF;

      SELECT COUNT(*)::int INTO v_busy_count
      FROM public.world_marches m
      WHERE m.owner_user_id = v_user_id
        AND m.status IN ('marching', 'gathering', 'camping', 'returning')
        AND COALESCE(m.hero_keys, '[]'::jsonb) ? v_hkey;
      IF v_busy_count > 0 THEN
        RAISE EXCEPTION 'HERO_BUSY_ON_MARCH:Hero % is already leading another active march', v_hkey;
      END IF;

      v_hero_seen := array_append(v_hero_seen, v_hkey);
      v_clean_heroes := v_clean_heroes || to_jsonb(v_hkey);
    END LOOP;
  END IF;

  v_max_heroes := public.compute_player_max_march_heroes(v_user_id);
  IF COALESCE(array_length(v_hero_seen, 1), 0) > v_max_heroes THEN
    RAISE EXCEPTION 'MAX_MARCH_HEROES_EXCEEDED:Maximum % heroes per march', v_max_heroes;
  END IF;

  v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
  v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  IF v_origin_x IS NULL OR v_origin_y IS NULL THEN
    PERFORM public.ensure_player_map_hq();
    SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
    v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
    v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  END IF;

  v_owner_name := COALESCE(NULLIF(v_profile->>'company_name', ''), NULLIF(v_profile->>'display_name', ''), 'شركة ناشئة');

  SELECT COUNT(*)::int INTO v_active_count
  FROM public.world_marches
  WHERE owner_user_id = v_user_id
    AND status IN ('marching', 'gathering', 'camping', 'returning');

  v_max_marches := public.compute_player_max_marches(v_user_id);
  IF v_active_count >= v_max_marches THEN
    RAISE EXCEPTION 'MAX_MARCHES_REACHED:Maximum active marches reached (%)', v_max_marches;
  END IF;

  SELECT * INTO v_target FROM public.world_map_tiles t WHERE t.x = p_target_x AND t.y = p_target_y;
  v_has_target := FOUND;

  IF v_clean_type = 'camp' THEN
    IF p_target_x BETWEEN 99 AND 101 AND p_target_y BETWEEN 99 AND 101 THEN
      RAISE EXCEPTION 'CAPITAL_PLAZA_BLOCKED:لا يمكن التخييم داخل ساحة البورصة العالمية.';
    END IF;
    IF v_has_target THEN
      RAISE EXCEPTION 'TILE_OCCUPIED:لا يمكن التخييم على موقع مشغول (%).', v_target.tile_type;
    END IF;
  ELSE
    IF NOT v_has_target THEN RAISE EXCEPTION 'Target coordinate has no active node'; END IF;
    IF v_target.owner_user_id = v_user_id OR v_target.occupying_user_id = v_user_id THEN
      RAISE EXCEPTION 'Cannot march against your own headquarters or occupied node';
    END IF;
    IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type = 'player_hq' AND v_target.shield_ends_at IS NOT NULL AND v_target.shield_ends_at > v_now THEN
      RAISE EXCEPTION 'TARGET_SHIELDED:Target player has an active peace shield';
    END IF;
    IF v_clean_type = 'gather' AND v_target.tile_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
      RAISE EXCEPTION 'Gather marches can only target resource mines';
    END IF;
    IF v_clean_type = 'gather' AND v_target.occupying_user_id IS NOT NULL AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now) THEN
      RAISE EXCEPTION 'NODE_OCCUPIED:Resource node is currently occupied';
    END IF;
  END IF;

  IF v_clean_type = 'attack' AND v_has_target AND v_target.tile_type = 'rebel_camp' THEN
    v_max_rebel_defeated := COALESCE(NULLIF(v_profile->>'max_rebel_level_defeated', '')::int, 0);
    IF v_target.level > (v_max_rebel_defeated + 1) THEN
      RAISE EXCEPTION 'REBEL_LEVEL_LOCKED:Defeat rebel Lv.% before attacking Lv.%', v_max_rebel_defeated + 1, v_target.level;
    END IF;

    v_cur_stamina := COALESCE(NULLIF(v_profile->>'stamina', '')::int, 120);
    v_max_stamina := COALESCE(NULLIF(v_profile->>'stamina_max', '')::int, 120);
    v_stam_updated := COALESCE(NULLIF(v_profile->>'stamina_updated_at', '')::timestamptz, v_now);
    v_eff_stamina := public.compute_effective_stamina(v_cur_stamina, v_max_stamina, v_stam_updated, v_now);

    IF v_eff_stamina < 10 THEN
      RAISE EXCEPTION 'INSUFFICIENT_STAMINA:Requires 10 stamina (have %)', v_eff_stamina;
    END IF;

    v_stam_gained := GREATEST(0, v_eff_stamina - v_cur_stamina);
    v_new_stam_updated := CASE
      WHEN v_cur_stamina >= v_max_stamina THEN v_now
      ELSE v_stam_updated + make_interval(secs => v_stam_gained * 300)
    END;

    UPDATE public.player_profiles
    SET stamina = v_eff_stamina - 10,
        stamina_updated_at = v_new_stam_updated
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  IF v_clean_type IN ('spy', 'attack') AND v_has_target AND v_target.tile_type NOT IN ('rebel_camp', 'pve_firm') THEN
    UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id OR user_id = v_user_id;
    UPDATE public.world_map_tiles SET shield_ends_at = NULL WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_normalized_units := public.reserve_units_for_march(v_user_id, p_units);

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_hero_bonuses := public.compute_heroes_combat_bonuses(v_user_id, v_clean_heroes, false);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_hero_bonuses->>'march_speed_bps', '')::int, 0);
  v_return_speed_bps := COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0);

  v_distance := GREATEST(1.0, sqrt(power(p_target_x - v_origin_x, 2) + power(p_target_y - v_origin_y, 2)));
  v_speed_per_tile := CASE v_clean_type WHEN 'spy' THEN 3 WHEN 'attack' THEN 6 WHEN 'camp' THEN 6 ELSE 7 END;
  v_travel_secs := GREATEST(5, LEAST(600, ROUND((v_distance * v_speed_per_tile) / (1.0 + (v_march_speed_bps::numeric / 10000.0)))::int));
  v_return_secs := GREATEST(5, LEAST(600, ROUND((v_distance * v_speed_per_tile) / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0)))::int));

  v_arrives_at := v_now + make_interval(secs => v_travel_secs);
  v_returns_at := v_arrives_at + make_interval(secs => v_return_secs);

  INSERT INTO public.world_marches (
    idempotency_key, owner_user_id, owner_name, march_type,
    origin_x, origin_y, target_x, target_y, target_label,
    units, hero_keys, departed_at, arrives_at, returns_at, status
  )
  VALUES (
    p_idempotency_key, v_user_id, v_owner_name, v_clean_type,
    v_origin_x, v_origin_y, p_target_x, p_target_y,
    CASE WHEN v_clean_type = 'camp' THEN format('معسكر مؤقت (%s, %s)', p_target_x, p_target_y)
         ELSE COALESCE(v_target.owner_name, v_target.tile_type) END,
    v_normalized_units, v_clean_heroes, v_now, v_arrives_at, v_returns_at, 'marching'
  )
  RETURNING * INTO v_inserted;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_inserted), 'max_marches', v_max_marches);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'dispatch_world_march', v_result)
  ON CONFLICT (idempotency_key) DO NOTHING;
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) TO authenticated;

-- 8. Update recall_world_march to support recalling 'camping' troops and clearing camp tile
CREATE OR REPLACE FUNCTION public.recall_world_march(
  p_march_id uuid,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_existing jsonb;
  v_march public.world_marches%ROWTYPE;
  v_target public.world_map_tiles%ROWTYPE;
  v_sci jsonb;
  v_return_speed_bps int := 0;
  v_march_speed_bps int := 0;
  v_elapsed_secs int := 5;
  v_return_secs int := 10;
  v_gathered bigint := 0;
  v_loot_cash bigint := 0;
  v_loot_food bigint := 0;
  v_loot_iron bigint := 0;
  v_loot_oil bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  SELECT * INTO v_march
  FROM public.world_marches
  WHERE id = p_march_id
    AND owner_user_id = v_user_id
    AND status IN ('marching', 'gathering', 'camping')
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MARCH_NOT_RECALLABLE:March is already returning or completed';
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0);
  v_return_speed_bps := COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0);

  IF v_march.status = 'marching' THEN
    v_elapsed_secs := GREATEST(3, CEIL(EXTRACT(EPOCH FROM (v_now - v_march.departed_at)))::int);
    v_return_secs := GREATEST(3, LEAST(600, ROUND(v_elapsed_secs::numeric / (1.0 + (v_return_speed_bps::numeric / 10000.0)))::int));

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs)
    WHERE id = v_march.id
    RETURNING * INTO v_march;

  ELSIF v_march.status = 'camping' THEN
    DELETE FROM public.world_map_tiles
    WHERE x = v_march.target_x
      AND y = v_march.target_y
      AND tile_type = 'camp'
      AND (occupying_march_id = v_march.id OR occupying_march_id IS NULL);

    v_return_secs := GREATEST(5, LEAST(600, ROUND(
      (GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2))) * 6)
      / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0))
    )::int));

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs)
    WHERE id = v_march.id
    RETURNING * INTO v_march;

  ELSE
    SELECT * INTO v_target
    FROM public.world_map_tiles
    WHERE x = v_march.target_x AND y = v_march.target_y
    FOR UPDATE;

    v_elapsed_secs := GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - COALESCE(v_march.gathering_started_at, v_now))))::int);
    v_gathered := LEAST(
      GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
      GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)),
      GREATEST(0::bigint, FLOOR(v_elapsed_secs::numeric * COALESCE(v_march.gather_rate_per_sec, 0))::bigint)
    );

    IF FOUND THEN
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gathered),
          occupying_march_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_march_id END,
          occupying_user_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_user_id END,
          occupying_owner_name = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_owner_name END,
          occupying_alliance_tag = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_alliance_tag END,
          occupying_ends_at = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_ends_at END,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF v_target.tile_type = 'farmland' THEN v_loot_food := v_gathered;
      ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_gathered;
      ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_gathered;
      ELSE v_loot_cash := v_gathered;
      END IF;
    END IF;

    v_return_secs := GREATEST(5, LEAST(600, ROUND(
      (GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2))) * 7)
      / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0))
    )::int));

    IF v_gathered > 0 THEN
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil, details
      )
      VALUES (
        v_march.owner_user_id, 'gather',
        'تقرير استخراج مبكر: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'gathered',
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        jsonb_build_object(
          'kingdom_code', 'K1',
          'recalled_early', true,
          'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
          'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
          'tile_type', COALESCE(v_target.tile_type, 'oil_well'),
          'tile_level', COALESCE(v_target.level, 1)
        )
      );
    END IF;

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs),
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil
    WHERE id = v_march.id
    RETURNING * INTO v_march;
  END IF;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_march), 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'recall_world_march', v_result)
  ON CONFLICT (idempotency_key) DO NOTHING;
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.recall_world_march(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recall_world_march(uuid, uuid) TO authenticated;

-- 9. Update resolve_due_marches to handle 'camp' arrival & PvP attacks against 'camp' tiles
CREATE OR REPLACE FUNCTION public.resolve_due_marches()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_rally public.world_rallies%ROWTYPE;
  v_march public.world_marches%ROWTYPE;
  v_occ_march public.world_marches%ROWTYPE;
  v_merged_units jsonb;
  v_leader_profile jsonb;
  v_att_profile jsonb;
  v_ox int;
  v_oy int;
  v_dist double precision;
  v_travel_secs int;
  v_return_secs int;
  v_target public.world_map_tiles%ROWTYPE;
  v_has_target boolean := false;
  v_entry jsonb;
  v_ut text;
  v_tier int;
  v_cnt int;
  v_st record;
  v_att_sci jsonb;
  v_att_vip jsonb;
  v_att_gear jsonb := '{}'::jsonb;
  v_att_hero jsonb := '{}'::jsonb;
  v_def_sci jsonb := '{}'::jsonb;
  v_def_gear jsonb := '{}'::jsonb;
  v_def_hero jsonb := '{}'::jsonb;
  v_att_power numeric := 0;
  v_att_power_lost bigint := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_power_lost bigint := 0;
  v_camp_troops_cnt int := 0;
  v_camp_power bigint := 0;
  v_def_dominant_type text := 'infantry';
  v_att_dominant_type text := 'infantry';
  v_att_max_cnt int := -1;
  v_def_max_cnt int := -1;
  v_def_stack record;
  v_trap_power numeric := 0;
  v_traps_triggered int := 0;
  v_traps_lost int := 0;
  v_def_defense public.player_city_defenses%ROWTYPE;
  v_def_profile jsonb;
  v_def_storage_lvl int := 0;
  v_caps record;
  v_def_cash bigint := 0;
  v_def_food bigint := 0;
  v_def_iron bigint := 0;
  v_def_oil bigint := 0;
  v_avail_cash bigint := 0;
  v_avail_food bigint := 0;
  v_avail_iron bigint := 0;
  v_avail_oil bigint := 0;
  v_avail_sum bigint := 0;
  v_loot_cash bigint := 0;
  v_loot_food bigint := 0;
  v_loot_iron bigint := 0;
  v_loot_oil bigint := 0;
  v_gather_amt bigint := 0;
  v_gather_cap bigint := 0;
  v_gather_spd_bps int := 0;
  v_gather_rate numeric := 10;
  v_gather_secs int := 30;
  v_def_keep bigint := 0;
  v_plunder bigint := 0;
  v_outcome text;
  v_att_loss_ratio double precision;
  v_def_loss_ratio double precision;
  v_surviving jsonb;
  v_def_surviving jsonb;
  v_att_sent int := 0;
  v_att_survived int := 0;
  v_att_wounded int := 0;
  v_att_dead int := 0;
  v_def_sent int := 0;
  v_def_survived int := 0;
  v_def_wounded int := 0;
  v_def_dead int := 0;
  v_att_hosp_cap int := 220;
  v_att_hosp_used int := 0;
  v_def_hosp_cap int := 220;
  v_def_hosp_used int := 0;
  v_def_hosp_bps int := 0;
  v_att_hosp_bps int := 0;
  v_wounded_add int;
  v_att_eff_atk numeric := 0;
  v_att_eff_def numeric := 0;
  v_att_eff_vit numeric := 0;
  v_att_spd_sum numeric := 0;
  v_att_eva_sum numeric := 0;
  v_att_siege_share numeric := 0;
  v_def_eff_atk numeric := 0;
  v_def_eff_def numeric := 0;
  v_def_eff_vit numeric := 0;
  v_def_spd_sum numeric := 0;
  v_def_eva_sum numeric := 0;
  v_att_avg_spd double precision := 18;
  v_def_avg_spd double precision := 16;
  v_att_avg_eva double precision := 12;
  v_def_avg_eva double precision := 10;
  v_att_atk_vs_def double precision := 1.0;
  v_def_atk_vs_def double precision := 1.0;
  v_def_dodge_pct double precision := 0.0;
  v_att_dodge_pct double precision := 0.0;
  v_att_first_mult double precision := 1.0;
  v_def_first_mult double precision := 1.0;
  v_first_strike_side text := 'attacker';
  v_att_volley numeric := 0;
  v_def_volley numeric := 0;
  v_att_squads jsonb;
  v_def_squads jsonb;
  v_att_classes jsonb;
  v_def_classes jsonb;
  v_att_cls_sent int[];
  v_att_cls_surv int[];
  v_att_cls_wounded int[];
  v_att_cls_dead int[];
  v_def_cls_sent int[];
  v_def_cls_surv int[];
  v_def_cls_wounded int[];
  v_def_cls_dead int[];
  v_cls_names text[] := ARRAY['infantry', 'snipers', 'war_machines', 'cargo'];
  v_cls_idx int;
  v_hero_meta jsonb;
  v_sq_obj jsonb;
  v_hkey text;
  v_hero_xp_gain bigint := 0;
  v_att_buffs jsonb;
  v_def_buffs jsonb;
  v_details jsonb;
  v_def_details jsonb;
  v_rebel_rewards jsonb;
  v_drop_crystal text;
  v_crystal_keys text[] := ARRAY['crystal_red_lv1', 'crystal_blue_lv1', 'crystal_green_lv1', 'crystal_purple_lv1'];
  v_xp_gain bigint := 0;
  v_new_xp bigint := 0;
  v_new_cmd_lvl int := 1;
  v_alliance_tag text;
  v_resolved_count int := 0;
BEGIN
  -- 1. Transition due rallies into marches
  FOR v_rally IN
    SELECT * FROM public.world_rallies
    WHERE status = 'preparing' AND prep_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    SELECT COALESCE(jsonb_agg(e), '[]'::jsonb) INTO v_merged_units
    FROM public.world_rally_members rm
    CROSS JOIN LATERAL jsonb_array_elements(rm.units) AS e
    WHERE rm.rally_id = v_rally.id;

    SELECT to_jsonb(p) INTO v_leader_profile
    FROM public.player_profiles p
    WHERE p.id = v_rally.leader_user_id OR p.user_id = v_rally.leader_user_id
    LIMIT 1;
    v_ox := COALESCE(NULLIF(v_leader_profile->>'map_x', '')::int, 100);
    v_oy := COALESCE(NULLIF(v_leader_profile->>'map_y', '')::int, 100);
    v_dist := GREATEST(1.0, sqrt(power(v_rally.target_x - v_ox, 2) + power(v_rally.target_y - v_oy, 2)));
    v_travel_secs := GREATEST(5, LEAST(600, ROUND(v_dist * 6)::int));

    INSERT INTO public.world_marches (
      idempotency_key, owner_user_id, owner_name, march_type,
      origin_x, origin_y, target_x, target_y, target_label,
      units, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, v_now,
      v_now + make_interval(secs => v_travel_secs),
      v_now + make_interval(secs => v_travel_secs * 2),
      'marching', v_rally.id
    );

    UPDATE public.world_rallies SET status = 'marching' WHERE id = v_rally.id;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 2A. Finish due 'gathering' marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'gathering' AND gathering_ends_at IS NOT NULL AND gathering_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
    SELECT * INTO v_target FROM public.world_map_tiles WHERE x = v_march.target_x AND y = v_march.target_y FOR UPDATE;

    IF FOUND THEN
      v_gather_amt := LEAST(
        GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
        GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0))
      );

      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gather_amt),
          occupying_march_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_march_id END,
          occupying_user_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_user_id END,
          occupying_owner_name = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_owner_name END,
          occupying_alliance_tag = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_alliance_tag END,
          occupying_ends_at = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_ends_at END,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF v_target.tile_type = 'farmland' THEN v_loot_food := v_gather_amt;
      ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_gather_amt;
      ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_gather_amt;
      ELSE v_loot_cash := v_gather_amt;
      END IF;
    END IF;

    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_hero := public.compute_heroes_combat_bonuses(v_march.owner_user_id, v_march.hero_keys, false);
    v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
    v_return_secs := GREATEST(5, LEAST(600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, loot_food, loot_iron, loot_oil, details
    )
    VALUES (
      v_march.owner_user_id, 'gather',
      'تقرير استخراج موارد: ' || v_march.target_label,
      v_march.target_x, v_march.target_y,
      v_march.owner_name, v_march.target_label, 'gathered',
      v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
      jsonb_build_object(
        'kingdom_code', 'K1',
        'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
        'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
        'tile_type', COALESCE(v_target.tile_type, 'oil_well'),
        'tile_level', COALESCE(v_target.level, 1)
      )
    );

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs),
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil
    WHERE id = v_march.id;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 2B. Resolve arriving 'marching' marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'marching' AND arrives_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    v_att_power := 0; v_att_power_lost := 0; v_att_load := 0;
    v_def_power := 0; v_def_power_lost := 0;
    v_att_sent := 0; v_att_survived := 0; v_att_wounded := 0; v_att_dead := 0;
    v_def_sent := 0; v_def_survived := 0; v_def_wounded := 0; v_def_dead := 0;
    v_traps_triggered := 0; v_traps_lost := 0;
    v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
    v_att_eff_atk := 0; v_att_eff_def := 0; v_att_eff_vit := 0;
    v_att_spd_sum := 0; v_att_eva_sum := 0; v_att_siege_share := 0;
    v_def_eff_atk := 0; v_def_eff_def := 0; v_def_eff_vit := 0;
    v_def_spd_sum := 0; v_def_eva_sum := 0;
    v_att_max_cnt := -1; v_att_dominant_type := 'infantry';
    v_def_max_cnt := -1; v_def_dominant_type := 'infantry';
    v_att_squads := '[]'::jsonb; v_def_squads := '[]'::jsonb;
    v_att_classes := '[]'::jsonb; v_def_classes := '[]'::jsonb;
    v_att_cls_sent := ARRAY[0, 0, 0, 0]; v_att_cls_surv := ARRAY[0, 0, 0, 0];
    v_att_cls_wounded := ARRAY[0, 0, 0, 0]; v_att_cls_dead := ARRAY[0, 0, 0, 0];
    v_def_cls_sent := ARRAY[0, 0, 0, 0]; v_def_cls_surv := ARRAY[0, 0, 0, 0];
    v_def_cls_wounded := ARRAY[0, 0, 0, 0]; v_def_cls_dead := ARRAY[0, 0, 0, 0];
    v_rebel_rewards := NULL;
    v_def_profile := NULL;
    v_occ_march := NULL;
    v_def_defense := NULL;

    SELECT to_jsonb(p) INTO v_att_profile
    FROM public.player_profiles p WHERE p.id = v_march.owner_user_id OR p.user_id = v_march.owner_user_id LIMIT 1;

    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_vip := CASE WHEN to_regprocedure('public.get_player_vip_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_vip_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_gear := public.get_player_combat_gear_bonuses(v_march.owner_user_id);
    v_att_hero := public.compute_heroes_combat_bonuses(v_march.owner_user_id, v_march.hero_keys, false);

    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;
    v_has_target := FOUND;

    -- Camp (Occupy empty tile) branch -> set up camp banner on empty tile
    IF v_march.march_type = 'camp' THEN
      IF v_has_target OR (v_march.target_x BETWEEN 99 AND 101 AND v_march.target_y BETWEEN 99 AND 101) THEN
        v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
        v_return_secs := GREATEST(5, LEAST(600, ROUND(v_dist * 6)::int));
        UPDATE public.world_marches
        SET status = 'returning',
            arrives_at = v_now,
            returns_at = v_now + make_interval(secs => v_return_secs)
        WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_camp_troops_cnt := 0;
      v_camp_power := 0;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units) LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt > 0 THEN
          SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
          v_camp_troops_cnt := v_camp_troops_cnt + v_cnt;
          v_camp_power := v_camp_power + (v_st.power::bigint * v_cnt);
        END IF;
      END LOOP;

      v_alliance_tag := NULL;
      IF NULLIF(v_att_profile->>'alliance_id', '') IS NOT NULL AND to_regclass('public.alliances') IS NOT NULL THEN
        EXECUTE 'SELECT a.tag FROM public.alliances a WHERE a.id = $1 LIMIT 1'
          INTO v_alliance_tag USING (v_att_profile->>'alliance_id')::uuid;
      END IF;

      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level,
        owner_user_id, owner_name, owner_power, alliance_tag,
        occupying_march_id, occupying_user_id, occupying_owner_name, occupying_alliance_tag,
        occupying_ends_at, metadata
      )
      VALUES (
        v_march.target_x, v_march.target_y, 'camp', 1,
        v_march.owner_user_id, v_march.owner_name, v_camp_power, v_alliance_tag,
        v_march.id, v_march.owner_user_id, v_march.owner_name, v_alliance_tag,
        NULL, jsonb_build_object('troops_count', v_camp_troops_cnt, 'started_at', v_now)
      );

      UPDATE public.world_marches
      SET status = 'camping',
          arrives_at = v_now
      WHERE id = v_march.id;

      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Spy march branch
    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0; v_def_food := 0; v_def_iron := 0; v_def_oil := 0;
      v_def_storage_lvl := 0;

      IF v_has_target AND v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
        SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
        FROM public.player_buildings b
        WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);
        IF v_target.tile_type = 'player_hq' THEN
          v_def_cash := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0) - v_caps.safe_cash);
          v_def_food := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0) - v_caps.safe_food);
          v_def_iron := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0) - v_caps.safe_iron);
          v_def_oil := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0) - v_caps.safe_oil);
        END IF;
        v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      ELSE
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(0);
      END IF;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome, details
      )
      VALUES (
        v_march.owner_user_id, 'spy',
        'تقرير استطلاع: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'intel',
        jsonb_build_object(
          'kingdom_code', 'K1',
          'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
          'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
          'tile_type', COALESCE(v_target.tile_type, 'empty'),
          'level', COALESCE(v_target.level, 1),
          'camp_troops', COALESCE(NULLIF(v_target.metadata->>'troops_count', '')::int, 0),
          'unvaulted_cash', v_def_cash,
          'exposed_food', v_def_food,
          'exposed_iron', v_def_iron,
          'exposed_oil', v_def_oil,
          'safe_cash', v_caps.safe_cash,
          'safe_food', v_caps.safe_food,
          'safe_iron', v_caps.safe_iron,
          'safe_oil', v_caps.safe_oil,
          'vault_cash', COALESCE(v_def_defense.vault_cash, 0),
          'wall_level', COALESCE(v_def_defense.wall_level, 1),
          'traps_total', COALESCE(v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps, 0)
        )
      );

      UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Gather march branch -> transition into TIMED 'gathering' status!
    IF v_march.march_type = 'gather' THEN
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
      LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + (COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_load_bps', '')::int, 0))::numeric / 10000.0))::bigint;
      END LOOP;

      IF NOT v_has_target OR (v_target.occupying_user_id IS NOT NULL AND v_target.occupying_user_id <> v_march.owner_user_id
         AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now)) THEN
        UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_gather_cap := LEAST(v_att_load, GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)));
      IF v_gather_cap <= 0 THEN
        UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_gather_spd_bps := COALESCE(NULLIF(v_att_sci->>'sup_gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_vip->>'gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_gear->>'gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_hero->>'gather_speed_bps', '')::int, 0);
      v_gather_rate := (8.0 + (v_target.level::numeric * 4.0)) * (1.0 + v_gather_spd_bps::numeric / 10000.0);
      v_gather_secs := GREATEST(15, LEAST(1800, CEIL(v_gather_cap::numeric / GREATEST(1.0, v_gather_rate))::int));
      v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
      v_return_secs := GREATEST(5, LEAST(600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));

      v_alliance_tag := NULL;
      IF NULLIF(v_att_profile->>'alliance_id', '') IS NOT NULL AND to_regclass('public.alliances') IS NOT NULL THEN
        EXECUTE 'SELECT a.tag FROM public.alliances a WHERE a.id = $1 LIMIT 1'
          INTO v_alliance_tag USING (v_att_profile->>'alliance_id')::uuid;
      END IF;

      UPDATE public.world_map_tiles
      SET occupying_march_id = v_march.id,
          occupying_user_id = v_march.owner_user_id,
          occupying_owner_name = v_march.owner_name,
          occupying_alliance_tag = v_alliance_tag,
          occupying_ends_at = v_now + make_interval(secs => v_gather_secs),
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      UPDATE public.world_marches
      SET status = 'gathering',
          gathering_started_at = v_now,
          gathering_ends_at = v_now + make_interval(secs => v_gather_secs),
          gather_rate_per_sec = ROUND(v_gather_rate, 3),
          target_resource_cap = v_gather_cap,
          returns_at = v_now + make_interval(secs => v_gather_secs + v_return_secs)
      WHERE id = v_march.id;

      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Fetch defender research, active gear + crystals, and Garrison/March heroes upfront
    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;
      v_def_gear := public.get_player_combat_gear_bonuses(v_target.owner_user_id);
      v_def_hero := public.compute_heroes_combat_bonuses(v_target.owner_user_id, NULL, true);
    ELSIF v_has_target
          AND v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant', 'camp')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      SELECT * INTO v_occ_march
      FROM public.world_marches
      WHERE id = v_target.occupying_march_id
        AND status IN ('gathering', 'camping')
      FOR UPDATE;
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.occupying_user_id) ELSE '{}'::jsonb END;
      v_def_gear := public.get_player_combat_gear_bonuses(v_target.occupying_user_id);
      v_def_hero := CASE WHEN v_occ_march.id IS NOT NULL
        THEN public.compute_heroes_combat_bonuses(v_occ_march.owner_user_id, v_occ_march.hero_keys, false)
        ELSE '{}'::jsonb END;
    ELSE
      v_def_sci := '{}'::jsonb;
      v_def_gear := '{}'::jsonb;
      v_def_hero := '{}'::jsonb;
    END IF;

    -- Compute attacker 5-stat totals
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);

      v_att_sent := v_att_sent + v_cnt;
      IF v_cnt > v_att_max_cnt THEN
        v_att_max_cnt := v_cnt;
        v_att_dominant_type := v_ut;
      END IF;
      IF v_ut = 'cargo' THEN
        v_att_siege_share := v_att_siege_share + v_cnt;
      END IF;

      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + (COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_load_bps', '')::int, 0))::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (v_st.power::numeric * v_cnt);

      DECLARE
        v_a_atk_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_attack_bps'), '')::int, 0)
                         + (CASE WHEN v_ut = 'cargo' THEN COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0) ELSE 0 END)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_attack_bps'), '')::int, 0);
        v_a_def_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_defense_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_defense_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_defense_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
        v_a_vit_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_vitality_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
        v_a_spd_bps int := COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_speed_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_speed_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0);
        v_a_eva_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_evasion_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_evasion_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
      BEGIN
        v_att_eff_atk := v_att_eff_atk + (v_st.attack * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_atk_bps::numeric / 10000.0);
        v_att_eff_def := v_att_eff_def + (v_st.defense * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_def_bps::numeric / 10000.0);
        v_att_eff_vit := v_att_eff_vit + (v_st.vitality * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_vit_bps::numeric / 10000.0);
        v_att_spd_sum := v_att_spd_sum + (v_st.speed * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_a_spd_bps::numeric / 10000.0);
        v_att_eva_sum := v_att_eva_sum + (v_st.evasion * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_a_eva_bps::numeric / 10000.0);
      END;
    END LOOP;

    v_att_avg_spd := CASE WHEN v_att_sent > 0 THEN (v_att_spd_sum / v_att_sent)::double precision ELSE 18.0 END;
    v_att_avg_eva := CASE WHEN v_att_sent > 0 THEN (v_att_eva_sum / v_att_sent)::double precision ELSE 12.0 END;

    -- Case 1: PvP HQ Attack
    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);

      FOR v_def_stack IN SELECT u.unit_type, u.tier, u.ready_count FROM public.player_units u WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0 LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_def_sent := v_def_sent + v_def_stack.ready_count;
        IF v_def_stack.ready_count > v_def_max_cnt THEN v_def_max_cnt := v_def_stack.ready_count; v_def_dominant_type := v_def_stack.unit_type; END IF;
        v_def_power := v_def_power + (v_st.power::numeric * v_def_stack.ready_count);

        DECLARE
          v_d_atk_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_attack_bps'), '')::int, 0);
          v_d_def_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_defense_bps'), '')::int, 0);
          v_d_vit_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_vitality_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_d_spd_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_d_eva_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_atk_bps::numeric / 10000.0);
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_def_bps::numeric / 10000.0);
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_vit_bps::numeric / 10000.0);
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_d_spd_bps::numeric / 10000.0);
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_d_eva_bps::numeric / 10000.0);
        END;
      END LOOP;

      v_def_eff_def := v_def_eff_def + (v_def_defense.wall_level * 220)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)::numeric / 10000.0) / (1.0 + CASE WHEN v_att_sent > 0 THEN (v_att_siege_share / v_att_sent) * 0.45 ELSE 0.0 END);
      v_def_eff_vit := v_def_eff_vit + (v_def_defense.wall_level * 480)::numeric;

      v_trap_power := ((v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps) * 28)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'def_traps_power_bps', '')::int, 0)::numeric / 10000.0);
      v_traps_triggered := LEAST(
        v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps,
        GREATEST(0, (v_att_sent / 4))
      );

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 10.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, ((v_def_eff_atk::double precision + v_trap_power::double precision) / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker'; v_att_first_mult := 1.08; v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender'; v_att_first_mult := 0.94; v_def_first_mult := 1.08;
      END IF;

      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_att_avg_eva / GREATEST(1.0, v_att_avg_eva + v_def_avg_spd * 1.45)) * 0.65));

      v_att_volley := (v_att_eff_atk * public.compute_counter_multiplier(v_att_dominant_type, v_def_dominant_type) * v_att_atk_vs_def::numeric * v_att_first_mult::numeric * (1.0 - v_def_dodge_pct)::numeric);
      v_def_volley := ((v_def_eff_atk + v_trap_power) * public.compute_counter_multiplier(v_def_dominant_type, v_att_dominant_type) * v_def_atk_vs_def::numeric * v_def_first_mult::numeric * (1.0 - v_att_dodge_pct)::numeric);

      v_def_power := GREATEST(100, v_def_power + v_trap_power);
      v_att_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_def_volley::double precision / GREATEST(100.0, v_att_eff_vit::double precision * 1.35)) * 0.42));
      v_def_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_att_volley::double precision / GREATEST(100.0, v_def_eff_vit::double precision * 1.35)) * 0.42));

      IF v_att_volley >= v_def_volley THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(v_att_loss_ratio, 0.35);
        v_def_loss_ratio := GREATEST(v_def_loss_ratio, 0.25);

        SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
        FROM public.player_buildings b WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);

        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_def_food := COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0);
        v_def_iron := COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0);
        v_def_oil := COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0);

        v_avail_cash := FLOOR(GREATEST(0, v_def_cash - v_caps.safe_cash)::numeric * 0.25::numeric)::bigint;
        v_avail_food := FLOOR(GREATEST(0, v_def_food - v_caps.safe_food)::numeric * 0.25::numeric)::bigint;
        v_avail_iron := FLOOR(GREATEST(0, v_def_iron - v_caps.safe_iron)::numeric * 0.25::numeric)::bigint;
        v_avail_oil := FLOOR(GREATEST(0, v_def_oil - v_caps.safe_oil)::numeric * 0.25::numeric)::bigint;
        v_avail_sum := v_avail_cash + v_avail_food + v_avail_iron + v_avail_oil;

        IF v_avail_sum <= 0 OR v_att_load <= 0 THEN
          v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
        ELSIF v_avail_sum <= v_att_load THEN
          v_loot_cash := v_avail_cash; v_loot_food := v_avail_food; v_loot_iron := v_avail_iron; v_loot_oil := v_avail_oil;
        ELSE
          v_loot_cash := FLOOR((v_avail_cash::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_food := FLOOR((v_avail_food::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_iron := FLOOR((v_avail_iron::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_oil := FLOOR((v_avail_oil::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
        END IF;

        IF (v_loot_cash + v_loot_food + v_loot_iron + v_loot_oil) > 0 THEN
          UPDATE public.player_profiles
          SET cash = GREATEST(0, cash - v_loot_cash),
              food = GREATEST(0, food - v_loot_food),
              iron = GREATEST(0, iron - v_loot_iron),
              oil = GREATEST(0, oil - v_loot_oil)
          WHERE id = v_target.owner_user_id OR user_id = v_target.owner_user_id;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := GREATEST(v_att_loss_ratio, 0.30);
        v_def_loss_ratio := LEAST(v_def_loss_ratio, 0.30);
      END IF;

      v_traps_lost :=
        (v_def_defense.anti_armor_traps - FLOOR(v_def_defense.anti_armor_traps * 0.8)::int)
        + (v_def_defense.anti_sniper_traps - FLOOR(v_def_defense.anti_sniper_traps * 0.8)::int)
        + (v_def_defense.anti_infantry_traps - FLOOR(v_def_defense.anti_infantry_traps * 0.8)::int);

      UPDATE public.player_city_defenses
      SET anti_armor_traps = FLOOR(anti_armor_traps * 0.8)::int,
          anti_sniper_traps = FLOOR(anti_sniper_traps * 0.8)::int,
          anti_infantry_traps = FLOOR(anti_infantry_traps * 0.8)::int,
          updated_at = v_now
      WHERE user_id = v_target.owner_user_id;

      v_def_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      v_def_hosp_cap := ROUND((100 + v_def_defense.emergency_center_level * 120)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int;
      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.tier, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_cls_idx := CASE v_def_stack.unit_type WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;
        DECLARE
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0);
          v_eff_dl double precision := v_def_loss_ratio / (1.0 + v_dhp::double precision / 10000.0);
          v_lost_d int := LEAST(v_def_stack.ready_count, FLOOR(v_def_stack.ready_count * v_eff_dl)::int);
          v_surv_d int := GREATEST(0, v_def_stack.ready_count - v_lost_d);
          v_dead_d int := GREATEST(0, v_lost_d - LEAST(FLOOR(v_lost_d * 0.72)::int, GREATEST(0, v_def_hosp_cap - v_def_stack.wounded_count)));
        BEGIN
          v_wounded_add := v_lost_d - v_dead_d;
          IF v_lost_d > 0 THEN
            UPDATE public.player_units
            SET ready_count = ready_count - v_lost_d,
                wounded_count = wounded_count + v_wounded_add,
                updated_at = v_now
            WHERE id = v_def_stack.id;
            v_def_power_lost := v_def_power_lost + (v_st.power::bigint * v_lost_d);
          END IF;
          v_def_wounded := v_def_wounded + v_wounded_add;
          v_def_dead := v_def_dead + v_dead_d;
          v_def_survived := v_def_survived + v_surv_d;

          v_def_cls_sent[v_cls_idx] := v_def_cls_sent[v_cls_idx] + v_def_stack.ready_count;
          v_def_cls_surv[v_cls_idx] := v_def_cls_surv[v_cls_idx] + v_surv_d;
          v_def_cls_wounded[v_cls_idx] := v_def_cls_wounded[v_cls_idx] + v_wounded_add;
          v_def_cls_dead[v_cls_idx] := v_def_cls_dead[v_cls_idx] + v_dead_d;

          v_hero_meta := public._resolve_hero_for_unit_class(v_target.owner_user_id, v_def_stack.unit_type, NULL, true);
          v_sq_obj := jsonb_build_object('unit_type', v_def_stack.unit_type, 'tier', v_def_stack.tier, 'sent', v_def_stack.ready_count, 'survived', v_surv_d, 'wounded', v_wounded_add, 'dead', v_dead_d, 'kills', 0);
          IF v_hero_meta IS NOT NULL THEN
            v_sq_obj := v_sq_obj || v_hero_meta;
          END IF;
          v_def_squads := v_def_squads || jsonb_build_array(v_sq_obj);
        END;
      END LOOP;

    -- Case 2: Occupied Resource Tile or Player Camp PvP Field Battle
    ELSIF v_has_target
          AND v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant', 'camp')
          AND v_occ_march.id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_occ_march.owner_user_id OR p.user_id = v_occ_march.owner_user_id LIMIT 1;

      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
      LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_def_sent := v_def_sent + v_cnt;
        IF v_cnt > v_def_max_cnt THEN v_def_max_cnt := v_cnt; v_def_dominant_type := v_ut; END IF;
        v_def_power := v_def_power + (v_st.power::numeric * v_cnt);

        DECLARE
          v_da_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_attack_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_attack_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0);
          v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_defense_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_defense_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
          v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_vitality_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_speed_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_speed_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_evasion_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_evasion_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_da_bps::numeric / 10000.0);
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_dd_bps::numeric / 10000.0);
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_dv_bps::numeric / 10000.0);
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_ds_bps::numeric / 10000.0);
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_de_bps::numeric / 10000.0);
        END;
      END LOOP;

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 12.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_def_eff_atk::double precision / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker'; v_att_first_mult := 1.08; v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender'; v_att_first_mult := 0.94; v_def_first_mult := 1.08;
      END IF;

      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_att_avg_eva / GREATEST(1.0, v_att_avg_eva + v_def_avg_spd * 1.45)) * 0.65));

      v_att_volley := (v_att_eff_atk * public.compute_counter_multiplier(v_att_dominant_type, v_def_dominant_type) * v_att_atk_vs_def::numeric * v_att_first_mult::numeric * (1.0 - v_def_dodge_pct)::numeric);
      v_def_volley := (v_def_eff_atk * public.compute_counter_multiplier(v_def_dominant_type, v_att_dominant_type) * v_def_atk_vs_def::numeric * v_def_first_mult::numeric * (1.0 - v_att_dodge_pct)::numeric);

      v_att_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_def_volley::double precision / GREATEST(100.0, v_att_eff_vit::double precision * 1.35)) * 0.42));
      v_def_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_att_volley::double precision / GREATEST(100.0, v_def_eff_vit::double precision * 1.35)) * 0.42));

      IF v_att_volley >= v_def_volley THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(v_att_loss_ratio, 0.35);
        v_def_loss_ratio := GREATEST(v_def_loss_ratio, 0.28);
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := GREATEST(v_att_loss_ratio, 0.30);
        v_def_loss_ratio := LEAST(v_def_loss_ratio, 0.25);
      END IF;

      v_def_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      SELECT COALESCE(ROUND((100 + COALESCE(d.emergency_center_level, 1) * 120)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int, 220)
      INTO v_def_hosp_cap FROM public.player_city_defenses d WHERE d.user_id = v_occ_march.owner_user_id;
      v_def_hosp_cap := COALESCE(v_def_hosp_cap, 220);
      SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_def_hosp_used FROM public.player_units WHERE user_id = v_occ_march.owner_user_id;

      v_def_surviving := '[]'::jsonb;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
      LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_cls_idx := CASE v_ut WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;

        DECLARE
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0);
          v_eff_dl double precision := v_def_loss_ratio / (1.0 + v_dhp::double precision / 10000.0);
          v_lost_d int := LEAST(v_cnt, FLOOR(v_cnt * v_eff_dl)::int);
          v_surv_d int := GREATEST(0, v_cnt - v_lost_d);
          v_w_room int := GREATEST(0, v_def_hosp_cap - v_def_hosp_used);
          v_w int := LEAST(FLOOR(v_lost_d * 0.65)::int, v_w_room);
          v_d int := GREATEST(0, v_lost_d - v_w);
        BEGIN
          v_def_hosp_used := v_def_hosp_used + v_w;
          v_def_wounded := v_def_wounded + v_w;
          v_def_dead := v_def_dead + v_d;
          v_def_survived := v_def_survived + v_surv_d;
          v_def_power_lost := v_def_power_lost + (v_st.power::bigint * v_lost_d);

          v_def_cls_sent[v_cls_idx] := v_def_cls_sent[v_cls_idx] + v_cnt;
          v_def_cls_surv[v_cls_idx] := v_def_cls_surv[v_cls_idx] + v_surv_d;
          v_def_cls_wounded[v_cls_idx] := v_def_cls_wounded[v_cls_idx] + v_w;
          v_def_cls_dead[v_cls_idx] := v_def_cls_dead[v_cls_idx] + v_d;

          v_hero_meta := public._resolve_hero_for_unit_class(v_occ_march.owner_user_id, v_ut, v_occ_march.hero_keys, false);
          v_sq_obj := jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_surv_d, 'wounded', v_w, 'dead', v_d, 'kills', 0);
          IF v_hero_meta IS NOT NULL THEN
            v_sq_obj := v_sq_obj || v_hero_meta;
          END IF;
          v_def_squads := v_def_squads || jsonb_build_array(v_sq_obj);

          UPDATE public.player_units
          SET marching_count = GREATEST(0, marching_count - v_lost_d),
              wounded_count = wounded_count + v_w,
              updated_at = v_now
          WHERE user_id = v_occ_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

          IF v_surv_d > 0 THEN
            v_def_surviving := v_def_surviving || jsonb_build_array(
              jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_surv_d)
            );
          END IF;
        END;
      END LOOP;

      IF v_outcome = 'victory' THEN
        IF v_target.tile_type = 'camp' THEN
          DELETE FROM public.world_map_tiles WHERE x = v_target.x AND y = v_target.y AND tile_type = 'camp';
          v_return_secs := GREATEST(5, LEAST(600, ROUND((GREATEST(1.0, sqrt(power(v_occ_march.target_x - v_occ_march.origin_x, 2) + power(v_occ_march.target_y - v_occ_march.origin_y, 2))) * 6) / (1.0 + ((COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
          IF v_def_survived > 0 THEN
            UPDATE public.world_marches
            SET status = 'returning',
                arrives_at = v_now,
                returns_at = v_now + make_interval(secs => v_return_secs),
                units = v_def_surviving
            WHERE id = v_occ_march.id;
          ELSE
            UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
          END IF;
        ELSE
          v_gather_amt := LEAST(
            GREATEST(0::bigint, COALESCE(v_occ_march.target_resource_cap, 0)),
            GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)),
            GREATEST(0::bigint, FLOOR(EXTRACT(EPOCH FROM (v_now - COALESCE(v_occ_march.gathering_started_at, v_now))) * COALESCE(v_occ_march.gather_rate_per_sec, 0))::bigint)
          );
          v_def_keep := FLOOR(v_gather_amt::numeric * 0.5)::bigint;
          v_plunder := LEAST(v_att_load, GREATEST(0::bigint, v_gather_amt - v_def_keep));

          IF v_target.tile_type = 'farmland' THEN v_loot_food := v_plunder;
          ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_plunder;
          ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_plunder;
          ELSE v_loot_cash := v_plunder;
          END IF;

          UPDATE public.world_map_tiles
          SET resource_remaining = GREATEST(0, resource_remaining - (v_def_keep + v_plunder)),
              occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL,
              occupying_alliance_tag = NULL, occupying_ends_at = NULL, updated_at = v_now
          WHERE x = v_target.x AND y = v_target.y;

          v_return_secs := GREATEST(5, LEAST(600, ROUND((GREATEST(1.0, sqrt(power(v_occ_march.target_x - v_occ_march.origin_x, 2) + power(v_occ_march.target_y - v_occ_march.origin_y, 2))) * 7) / (1.0 + ((COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
          UPDATE public.world_marches
          SET status = 'returning',
              arrives_at = v_now,
              returns_at = v_now + make_interval(secs => v_return_secs),
              units = v_def_surviving,
              loot_cash = CASE WHEN v_target.tile_type = 'power_plant' THEN v_def_keep ELSE 0 END,
              loot_food = CASE WHEN v_target.tile_type = 'farmland' THEN v_def_keep ELSE 0 END,
              loot_iron = CASE WHEN v_target.tile_type = 'mineral_mine' THEN v_def_keep ELSE 0 END,
              loot_oil = CASE WHEN v_target.tile_type = 'oil_well' THEN v_def_keep ELSE 0 END
          WHERE id = v_occ_march.id;
        END IF;
      ELSE
        IF v_def_survived > 0 THEN
          UPDATE public.world_marches SET units = v_def_surviving WHERE id = v_occ_march.id;
          IF v_target.tile_type = 'camp' THEN
            UPDATE public.world_map_tiles
            SET owner_power = GREATEST(0, ROUND(v_def_power)::bigint - v_def_power_lost),
                metadata = COALESCE(metadata, '{}'::jsonb) || jsonb_build_object('troops_count', v_def_survived),
                updated_at = v_now
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
        ELSE
          IF v_target.tile_type = 'camp' THEN
            DELETE FROM public.world_map_tiles WHERE x = v_target.x AND y = v_target.y AND tile_type = 'camp';
          ELSE
            UPDATE public.world_map_tiles
            SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
          UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
        END IF;
      END IF;

    -- Case 3: NPC Rebel Camp Lv.1-30 / PvE Firm / Global Exchange / Unoccupied Tile
    ELSE
      v_def_power := CASE
        WHEN NOT v_has_target THEN 200
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        WHEN v_target.tile_type = 'rebel_camp' THEN GREATEST(400, (250 * v_target.level + 95 * v_target.level * v_target.level))
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;
      v_def_eff_atk := v_def_power * 0.55;
      v_def_eff_def := v_def_power * 0.65;
      v_def_eff_vit := v_def_power * 1.40;
      v_def_sent := GREATEST(10, (v_def_power / 12)::int);
      v_def_avg_spd := CASE WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN (14.0 + v_target.level * 0.4) ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN (8.0 + v_target.level * 0.3) ELSE 10.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_volley := v_att_eff_atk * v_att_atk_vs_def::numeric * (1.0 - v_def_dodge_pct)::numeric;

      IF v_att_power >= v_def_power OR v_att_volley >= v_def_eff_def THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(0.25, GREATEST(0.04, (v_def_power::double precision / GREATEST(1.0, v_att_power::double precision)) * 0.16));
        v_def_wounded := FLOOR(v_def_sent * 0.35)::int;
        v_def_dead := GREATEST(1, v_def_sent - v_def_wounded);
        v_def_survived := 0;
        v_def_power_lost := ROUND(v_def_power)::bigint;

        IF v_has_target AND v_target.tile_type = 'rebel_camp' THEN
          v_gather_amt := LEAST(v_att_load, (2000::bigint + v_target.level::bigint * 1800::bigint));
          v_loot_cash := FLOOR(v_gather_amt::numeric * 0.40::numeric)::bigint;
          v_loot_food := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_iron := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_oil := GREATEST(0::bigint, v_gather_amt - v_loot_cash - v_loot_food - v_loot_iron);

          v_xp_gain := 40 + (v_target.level * 25);
          v_hero_xp_gain := (30 + (v_target.level * 20))::bigint;
          v_new_xp := COALESCE(NULLIF(v_att_profile->>'commander_xp', '')::bigint, 0) + v_xp_gain;
          v_new_cmd_lvl := GREATEST(1, COALESCE(NULLIF(v_att_profile->>'commander_level', '')::int, 1));
          WHILE v_new_xp >= (v_new_cmd_lvl::bigint * 100) AND v_new_cmd_lvl < 100 LOOP
            v_new_xp := v_new_xp - (v_new_cmd_lvl::bigint * 100);
            v_new_cmd_lvl := v_new_cmd_lvl + 1;
          END LOOP;

          UPDATE public.player_profiles
          SET max_rebel_level_defeated = GREATEST(COALESCE(max_rebel_level_defeated, 0), v_target.level),
              commander_xp = v_new_xp,
              commander_level = v_new_cmd_lvl
          WHERE id = v_march.owner_user_id OR user_id = v_march.owner_user_id;

          IF v_march.hero_keys IS NOT NULL AND jsonb_typeof(v_march.hero_keys) = 'array' THEN
            FOR v_hkey IN SELECT jsonb_array_elements_text(v_march.hero_keys) LOOP
              PERFORM public.award_hero_xp_locked(v_march.owner_user_id, public._normalize_hero_key(v_hkey), v_hero_xp_gain);
            END LOOP;
          END IF;

          INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
          VALUES
            (v_march.owner_user_id, 'speedup_5m', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END, v_now),
            (v_march.owner_user_id, 'hero_xp_book_small', CASE WHEN v_target.level >= 10 THEN 2 ELSE 1 END, v_now)
          ON CONFLICT (user_id, item_key) DO UPDATE SET
            quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
            updated_at = v_now;

          IF v_target.level >= 3 THEN
            INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
            VALUES (v_march.owner_user_id, 'hero_shard_generic', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END, v_now)
            ON CONFLICT (user_id, item_key) DO UPDATE SET
              quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
              updated_at = v_now;
          END IF;

          v_drop_crystal := NULL;
          IF v_target.level >= 15 THEN
            v_drop_crystal := CASE WHEN (v_target.level % 2) = 0 THEN 'crystal_red_lv2' ELSE 'crystal_blue_lv2' END;
          ELSIF v_target.level >= 5 THEN
            v_drop_crystal := v_crystal_keys[1 + ((v_target.x + v_target.y + v_target.level) % 4)];
          END IF;

          IF v_drop_crystal IS NOT NULL THEN
            INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
            VALUES (v_march.owner_user_id, v_drop_crystal, 1, v_now)
            ON CONFLICT (user_id, item_key) DO UPDATE SET
              quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
              updated_at = v_now;
          END IF;

          v_rebel_rewards := jsonb_build_object(
            'rebel_level', v_target.level,
            'commander_xp', v_xp_gain,
            'hero_xp', CASE WHEN jsonb_array_length(COALESCE(v_march.hero_keys, '[]'::jsonb)) > 0 THEN v_hero_xp_gain ELSE 0 END,
            'speedup_5m', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END,
            'hero_xp_book_small', CASE WHEN v_target.level >= 10 THEN 2 ELSE 1 END,
            'hero_shard_generic', CASE WHEN v_target.level >= 15 THEN 2 WHEN v_target.level >= 3 THEN 1 ELSE 0 END,
            'crystal_key', v_drop_crystal
          );
        ELSIF v_has_target THEN
          v_gather_amt := LEAST(v_att_load, (v_target.level::bigint * 2500));
          v_loot_cash := FLOOR(v_gather_amt::numeric * 0.50::numeric)::bigint;
          v_loot_food := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_iron := FLOOR(v_gather_amt::numeric * 0.15::numeric)::bigint;
          v_loot_oil := GREATEST(0::bigint, v_gather_amt - v_loot_cash - v_loot_food - v_loot_iron);
          IF v_target.tile_type = 'global_exchange' THEN
            UPDATE public.world_map_tiles
            SET owner_user_id = v_march.owner_user_id, owner_name = v_march.owner_name,
                occupant_title = 'ملك المال', updated_at = v_now
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.42;
        v_def_wounded := FLOOR(v_def_sent * 0.12)::int;
        v_def_dead := FLOOR(v_def_sent * 0.08)::int;
        v_def_survived := GREATEST(0, v_def_sent - v_def_wounded - v_def_dead);
        v_def_power_lost := FLOOR(v_def_power * 0.20)::bigint;
      END IF;
      v_def_cls_sent[1] := v_def_sent;
      v_def_cls_surv[1] := v_def_survived;
      v_def_cls_wounded[1] := v_def_wounded;
      v_def_cls_dead[1] := v_def_dead;
    END IF;

    -- Apply attacker casualties with hospital cap check & update player_units
    v_att_hosp_bps := COALESCE(NULLIF(v_att_sci->>'sup_hospital_cap_bps', '')::int, 0);
    SELECT COALESCE(ROUND((100 + COALESCE(d.emergency_center_level, 1) * 120)::numeric * (1.0 + v_att_hosp_bps::numeric / 10000.0))::int, 220)
    INTO v_att_hosp_cap FROM public.player_city_defenses d WHERE d.user_id = v_march.owner_user_id;
    v_att_hosp_cap := COALESCE(v_att_hosp_cap, 220);

    SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_att_hosp_used FROM public.player_units WHERE user_id = v_march.owner_user_id;

    v_surviving := '[]'::jsonb;
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_cls_idx := CASE v_ut WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;

      DECLARE
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0);
        v_eff_att_loss double precision := v_att_loss_ratio / (1.0 + v_att_hp_bps::double precision / 10000.0);
        v_lost int := LEAST(v_cnt, FLOOR(v_cnt * v_eff_att_loss)::int);
        v_rem int := GREATEST(0, v_cnt - v_lost);
        v_w_room int := GREATEST(0, v_att_hosp_cap - v_att_hosp_used);
        v_w int := LEAST(FLOOR(v_lost * 0.65)::int, v_w_room);
        v_d int := GREATEST(0, v_lost - v_w);
      BEGIN
        v_att_hosp_used := v_att_hosp_used + v_w;
        v_att_wounded := v_att_wounded + v_w;
        v_att_dead := v_att_dead + v_d;
        v_att_survived := v_att_survived + v_rem;
        v_att_power_lost := v_att_power_lost + (v_st.power::bigint * v_lost);

        v_att_cls_sent[v_cls_idx] := v_att_cls_sent[v_cls_idx] + v_cnt;
        v_att_cls_surv[v_cls_idx] := v_att_cls_surv[v_cls_idx] + v_rem;
        v_att_cls_wounded[v_cls_idx] := v_att_cls_wounded[v_cls_idx] + v_w;
        v_att_cls_dead[v_cls_idx] := v_att_cls_dead[v_cls_idx] + v_d;

        v_hero_meta := public._resolve_hero_for_unit_class(v_march.owner_user_id, v_ut, v_march.hero_keys, false);
        v_sq_obj := jsonb_build_object(
          'unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_rem, 'wounded', v_w, 'dead', v_d,
          'kills', CASE WHEN v_att_sent > 0 THEN ROUND((v_def_wounded + v_def_dead)::numeric * (v_cnt::numeric / v_att_sent::numeric))::int ELSE 0 END
        );
        IF v_hero_meta IS NOT NULL THEN
          v_sq_obj := v_sq_obj || v_hero_meta;
        END IF;
        v_att_squads := v_att_squads || jsonb_build_array(v_sq_obj);

        UPDATE public.player_units
        SET marching_count = GREATEST(0, marching_count - v_lost),
            wounded_count = wounded_count + v_w,
            updated_at = v_now
        WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

        IF v_rem > 0 THEN
          v_surviving := v_surviving || jsonb_build_array(jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_rem));
        END IF;
      END;
    END LOOP;

    FOR i IN 1..4 LOOP
      v_att_classes := v_att_classes || jsonb_build_array(jsonb_build_object('unit_type', v_cls_names[i], 'sent', v_att_cls_sent[i], 'survived', v_att_cls_surv[i], 'wounded', v_att_cls_wounded[i], 'dead', v_att_cls_dead[i]));
      v_def_classes := v_def_classes || jsonb_build_array(jsonb_build_object('unit_type', v_cls_names[i], 'sent', v_def_cls_sent[i], 'survived', v_def_cls_surv[i], 'wounded', v_def_cls_wounded[i], 'dead', v_def_cls_dead[i]));
    END LOOP;

    v_att_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0)
    );

    v_def_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0)
    );

    v_details := jsonb_build_object(
      'kingdom_code', 'K1',
      'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
      'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
      'attacker_avatar_id', COALESCE(NULLIF(v_att_profile->>'avatar_id', ''), 'exec_gold'),
      'defender_avatar_id', COALESCE(NULLIF(v_def_profile->>'avatar_id', ''), 'exec_gold'),
      'attacker_power_before', ROUND(v_att_power)::bigint,
      'attacker_power_lost', v_att_power_lost,
      'defender_power_before', ROUND(v_def_power)::bigint,
      'defender_power_lost', v_def_power_lost,
      'attacker_totals', jsonb_build_object('sent', v_att_sent, 'survived', v_att_survived, 'wounded', v_att_wounded, 'dead', v_att_dead, 'kills', v_def_wounded + v_def_dead, 'traps_lost', 0, 'wall_level', 0),
      'defender_totals', jsonb_build_object('sent', v_def_sent, 'survived', v_def_survived, 'wounded', v_def_wounded, 'dead', v_def_dead, 'kills', v_att_wounded + v_att_dead, 'traps_lost', v_traps_lost, 'wall_level', COALESCE(v_def_defense.wall_level, 0)),
      'attacker_buffs', v_att_buffs,
      'defender_buffs', v_def_buffs,
      'attacker_classes', v_att_classes,
      'defender_classes', v_def_classes,
      'attacker_squads', v_att_squads,
      'defender_squads', v_def_squads,
      'combat_highlights', jsonb_build_object(
        'first_strike_side', v_first_strike_side,
        'avg_attacker_speed', ROUND(v_att_avg_spd::numeric, 1),
        'avg_defender_speed', ROUND(v_def_avg_spd::numeric, 1),
        'avg_attacker_evasion', ROUND(v_att_avg_eva::numeric, 1),
        'avg_defender_evasion', ROUND(v_def_avg_eva::numeric, 1),
        'avg_dodge_pct', ROUND((v_def_dodge_pct * 100)::numeric, 1),
        'rounds_fought', 3
      )
    );

    IF v_rebel_rewards IS NOT NULL THEN
      v_details := v_details || jsonb_build_object('rebel_rewards', v_rebel_rewards);
    END IF;

    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_details := v_details || jsonb_build_object('viewer_side', 'defender');
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil,
        attacker_losses, defender_losses, traps_triggered, details
      )
      VALUES (
        v_target.owner_user_id, 'defense',
        'تقرير دفاع عن المقر ضد ' || v_march.owner_name,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, v_traps_triggered, v_def_details
      );
    ELSIF v_occ_march.id IS NOT NULL THEN
      v_def_details := v_details || jsonb_build_object('viewer_side', 'defender');
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil,
        attacker_losses, defender_losses, traps_triggered, details
      )
      VALUES (
        v_occ_march.owner_user_id, 'defense',
        CASE WHEN v_has_target AND v_target.tile_type = 'camp'
             THEN 'دفاع عن المعسكر المؤقت ضد ' || v_march.owner_name
             ELSE 'دفاع عن نقطة الجمع ضد ' || v_march.owner_name END,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_occ_march.owner_name,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, 0, v_def_details
      );
    END IF;

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, loot_food, loot_iron, loot_oil,
      attacker_losses, defender_losses, traps_triggered, details
    )
    VALUES (
      v_march.owner_user_id,
      CASE WHEN v_march.march_type = 'rally' THEN 'rally' ELSE 'attack' END,
      CASE
        WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN 'تقرير معركة متمردين Lv.' || v_target.level::text
        WHEN v_has_target AND v_target.tile_type = 'camp' THEN 'تقرير هجوم على معسكر: ' || COALESCE(v_occ_march.owner_name, v_march.target_label)
        WHEN v_march.march_type = 'rally' THEN 'تقرير حشد: ' || v_march.target_label
        ELSE 'تقرير هجوم: ' || v_march.target_label
      END,
      v_march.target_x, v_march.target_y,
      v_march.owner_name,
      COALESCE(v_occ_march.owner_name, v_march.target_label),
      v_outcome,
      v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
      v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, v_traps_triggered,
      v_details || jsonb_build_object('viewer_side', 'attacker')
    );

    UPDATE public.world_marches
    SET status = 'returning',
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil,
        units = v_surviving
    WHERE id = v_march.id;
    IF v_march.rally_id IS NOT NULL THEN
      UPDATE public.world_rallies SET status = 'completed' WHERE id = v_march.rally_id;
    END IF;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 3. Complete returning marches & credit resources
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'returning' AND returns_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      UPDATE public.player_units
      SET marching_count = GREATEST(0, marching_count - v_cnt),
          ready_count = ready_count + v_cnt,
          updated_at = v_now
      WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;
    END LOOP;

    IF (COALESCE(v_march.loot_cash, 0) + COALESCE(v_march.loot_food, 0) + COALESCE(v_march.loot_iron, 0) + COALESCE(v_march.loot_oil, 0)) > 0 THEN
      UPDATE public.player_profiles
      SET cash = cash + COALESCE(v_march.loot_cash, 0),
          food = food + COALESCE(v_march.loot_food, 0),
          iron = iron + COALESCE(v_march.loot_iron, 0),
          oil = oil + COALESCE(v_march.loot_oil, 0)
      WHERE id = v_march.owner_user_id OR user_id = v_march.owner_user_id;
    END IF;

    UPDATE public.world_marches SET status = 'completed' WHERE id = v_march.id;
    PERFORM public.recalculate_player_power_score(v_march.owner_user_id);
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'resolved_count', v_resolved_count, 'server_now_utc', v_now);
END;
$$;

REVOKE ALL ON FUNCTION public.resolve_due_marches() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;
