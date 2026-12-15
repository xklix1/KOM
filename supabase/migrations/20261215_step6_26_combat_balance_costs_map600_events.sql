-- =============================================================================
-- KOM 2 — Step 6.26: Proportional PvP Casualties (Fix 10-Sniper Bug),
-- Sync Building Upgrade Costs (Bank/Hospital/Oil Refinery), Hero Summon 300/2700,
-- Expand World Map to 600x600 (Capital 300,300), and Cash Crate Event Rewards
-- =============================================================================

-- 1. Register 100K Cash Crate in bag_item_catalog
INSERT INTO public.bag_item_catalog (
  item_key, category, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, rarity, sort_order, is_usable
)
VALUES (
  'crate_cash_100k', 'resource', 'خزينة كاش (100,000)', 'Cash Treasury (100K)',
  'يمنح 100,000 كاش فوري لخزينة الإمبراطورية.',
  'Grants 100,000 Cash immediately to your treasury.',
  'grant_cash', 100000, 'epic', 22, true
)
ON CONFLICT (item_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  description_ar = EXCLUDED.description_ar,
  description_en = EXCLUDED.description_en,
  effect_value = EXCLUDED.effect_value,
  rarity = EXCLUDED.rarity;

-- 2. Expand World Map Constraints to 600x600 (0..599) & Relocate Royal Capital + 4 Regional Cities
DO $$
DECLARE
  v_cname text;
BEGIN
  FOR v_cname IN
    SELECT c.conname
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname IN ('world_map_tiles', 'world_map_bookmarks')
      AND c.contype = 'c'
      AND (pg_get_constraintdef(c.oid) ILIKE '%199%' OR pg_get_constraintdef(c.oid) ILIKE '%200%')
  LOOP
    BEGIN
      EXECUTE format('ALTER TABLE public.world_map_tiles DROP CONSTRAINT IF EXISTS %I', v_cname);
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
    BEGIN
      EXECUTE format('ALTER TABLE public.world_map_bookmarks DROP CONSTRAINT IF EXISTS %I', v_cname);
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
  END LOOP;

  ALTER TABLE public.world_map_tiles
    ADD CONSTRAINT world_map_tiles_coord_600_check CHECK (x >= 0 AND x <= 599 AND y >= 0 AND y <= 599);
END;
$$;

-- Move Royal Capital from (100,100) to (300,300) and 4 Regional Cities to 600x600 quadrants
DELETE FROM public.world_map_tiles
WHERE (x = 100 AND y = 100 AND tile_type = 'global_exchange')
   OR (x IN (50, 150) AND y IN (50, 150) AND tile_type = 'regional_city');

INSERT INTO public.world_map_tiles (
  x, y, tile_type, level, owner_name, occupant_title, owner_power, metadata, updated_at
)
VALUES
  (300, 300, 'global_exchange', 30, 'العاصمة الملكية', 'ملك السيرفر', 100000,
   jsonb_build_object('is_capital', true), timezone('utc', now())),
  (150, 150, 'regional_city', 25, 'مدينة الشمال الاقتصادية', 'حاكم الشمال', 30000,
   jsonb_build_object('city_slot', 1, 'buff_ar', '+15% إنتاج الموارد وسرعة الجمع للتحالف', 'buff_en', '+15% Alliance Resource Output'), timezone('utc', now())),
  (450, 150, 'regional_city', 25, 'مدينة الشرق العسكرية', 'حاكم الشرق', 30000,
   jsonb_build_object('city_slot', 2, 'buff_ar', '+10% هجوم جميع قوات التحالف', 'buff_en', '+10% Alliance Attack'), timezone('utc', now())),
  (150, 450, 'regional_city', 25, 'مدينة الغرب الدفاعية', 'حاكم الغرب', 30000,
   jsonb_build_object('city_slot', 3, 'buff_ar', '+10% دفاع وحيوية قوات التحالف', 'buff_en', '+10% Alliance Defense'), timezone('utc', now())),
  (450, 450, 'regional_city', 25, 'مدينة الجنوب اللوجستية', 'حاكم الجنوب', 30000,
   jsonb_build_object('city_slot', 4, 'buff_ar', '+15% سرعة مسير وتدريب قوات التحالف', 'buff_en', '+15% Alliance March Speed'), timezone('utc', now()))
ON CONFLICT (x, y) DO UPDATE SET
  tile_type = EXCLUDED.tile_type,
  level = EXCLUDED.level,
  owner_name = EXCLUDED.owner_name,
  metadata = COALESCE(public.world_map_tiles.metadata, '{}'::jsonb) || EXCLUDED.metadata,
  updated_at = timezone('utc', now());

UPDATE public.conquest_sites SET tile_x = 300, tile_y = 300 WHERE site_key = 'royal_capital';
UPDATE public.conquest_sites SET tile_x = 150, tile_y = 150 WHERE site_key = 'city_north_econ';
UPDATE public.conquest_sites SET tile_x = 450, tile_y = 150 WHERE site_key = 'city_east_mil';
UPDATE public.conquest_sites SET tile_x = 150, tile_y = 450 WHERE site_key = 'city_west_def';
UPDATE public.conquest_sites SET tile_x = 450, tile_y = 450 WHERE site_key = 'city_south_log';

-- Update search_world_map_tile for 600x600 bounds (0..599, default center 300,300)
CREATE OR REPLACE FUNCTION public.search_world_map_tile(
  p_tile_type text,
  p_min_level int DEFAULT 1,
  p_origin_x int DEFAULT 300,
  p_origin_y int DEFAULT 300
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
  v_ox int := LEAST(599, GREATEST(0, COALESCE(p_origin_x, 300)));
  v_oy int := LEAST(599, GREATEST(0, COALESCE(p_origin_y, 300)));
  v_tile public.world_map_tiles%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF v_clean_type = 'pve_firm' OR v_clean_type = '' THEN RETURN NULL; END IF;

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
      OR (
        COALESCE(t.resource_remaining, 0) > 0
        AND t.occupying_march_id IS NULL
        AND NOT EXISTS (
          SELECT 1
          FROM public.world_marches m
          WHERE m.target_x = t.x
            AND m.target_y = t.y
            AND m.status IN ('marching', 'gathering')
        )
      )
    )
  ORDER BY (power(t.x - v_ox, 2) + power(t.y - v_oy, 2)) ASC, t.x ASC, t.y ASC
  LIMIT 1;

  IF NOT FOUND THEN RETURN NULL; END IF;
  RETURN to_jsonb(v_tile);
END;
$$;

REVOKE ALL ON FUNCTION public.search_world_map_tile(text, int, int, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.search_world_map_tile(text, int, int, int) TO authenticated;

-- Seed spacious Lv.1-10 resources & Lv.1-30 rebels across the expanded 600x600 zones
DO $$
DECLARE
  v_i int;
  v_x int;
  v_y int;
  v_dist numeric;
  v_type text;
  v_lvl int;
  v_cap bigint;
  v_now timestamptz := timezone('utc', now());
  v_existing int;
BEGIN
  SELECT COUNT(*) INTO v_existing FROM public.world_map_tiles WHERE x > 205 OR y > 205;
  IF v_existing < 400 THEN
    FOR v_i IN 1..1800 LOOP
      v_x := ((v_i * 197 + 37) % 590) + 5;
      v_y := ((v_i * 313 + 71) % 590) + 5;
      IF v_x < 200 AND v_y < 200 THEN
        CONTINUE;
      END IF;
      IF (v_x BETWEEN 295 AND 305 AND v_y BETWEEN 295 AND 305) THEN
        CONTINUE;
      END IF;

      v_dist := sqrt(power(v_x - 300, 2) + power(v_y - 300, 2));
      CASE (v_i % 5)
        WHEN 0 THEN v_type := 'farmland';
        WHEN 1 THEN v_type := 'mineral_mine';
        WHEN 2 THEN v_type := 'oil_well';
        WHEN 3 THEN v_type := 'power_plant';
        ELSE v_type := 'rebel_camp';
      END CASE;

      IF v_type = 'rebel_camp' THEN
        v_lvl := LEAST(30, GREATEST(1, 31 - FLOOR(v_dist / 12.0)::int));
        v_cap := 0;
      ELSE
        v_lvl := LEAST(10, GREATEST(1, 11 - FLOOR(v_dist / 35.0)::int));
        v_cap := 30000::bigint + (v_lvl::bigint * 20000::bigint);
      END IF;

      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level, owner_name, owner_power,
        resource_remaining, resource_capacity, updated_at
      )
      VALUES (
        v_x, v_y, v_type, v_lvl,
        CASE WHEN v_type = 'rebel_camp' THEN 'معسكر متمردين Lv.' || v_lvl ELSE v_type END,
        CASE WHEN v_type = 'rebel_camp' THEN v_lvl * 1800 ELSE 0 END,
        v_cap, v_cap, v_now
      )
      ON CONFLICT (x, y) DO NOTHING;
    END LOOP;
  END IF;
END;
$$;

-- 3. Fixed summon_hero_box (300 Bullion single / 2,700 Bullion 10x matching UI)
CREATE OR REPLACE FUNCTION public.summon_hero_box(
  p_mode text DEFAULT 'free_daily',
  p_idempotency_key uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_mode text := lower(trim(COALESCE(p_mode, 'free_daily')));
  v_existing jsonb;
  v_profile public.player_profiles%ROWTYPE;
  v_ticket_qty int := 0;
  v_draw_count int := 1;
  v_bullion_cost int := 0;
  v_ticket_cost int := 0;
  v_hero_count int := 0;
  v_unlocked_count int := 0;
  v_i int := 0;
  v_roll int := 0;
  v_picked_hero public.hero_configs%ROWTYPE;
  v_player_hero public.player_heroes%ROWTYPE;
  v_unlock_chance int := 25;
  v_unlocked_this boolean := false;
  v_any_unlocked boolean := false;
  v_shards_this int := 0;
  v_generic_this int := 0;
  v_small_this int := 0;
  v_large_this int := 0;
  v_total_hero_shards int := 0;
  v_total_generic_shards int := 0;
  v_total_small_books int := 0;
  v_total_large_books int := 0;
  v_featured_hero_key text := 'hero_infantry_tariq';
  v_featured_name_ar text := '';
  v_featured_name_en text := '';
  v_draws jsonb := '[]'::jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  IF v_mode NOT IN ('free_daily', 'ticket', 'bullion', 'ticket_10', 'bullion_10') THEN
    RAISE EXCEPTION 'INVALID_SUMMON_MODE:Unsupported summon mode %', v_mode;
  END IF;

  IF v_mode IN ('ticket_10', 'bullion_10') THEN
    v_draw_count := 10;
  ELSE
    v_draw_count := 1;
  END IF;

  IF v_mode = 'bullion' THEN
    v_bullion_cost := 300;
  ELSIF v_mode = 'bullion_10' THEN
    v_bullion_cost := 2700;
  ELSIF v_mode = 'ticket' THEN
    v_ticket_cost := 1;
  ELSIF v_mode = 'ticket_10' THEN
    v_ticket_cost := 10;
  END IF;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_profile
  FROM public.player_profiles
  WHERE id = v_user_id OR user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'PLAYER_NOT_FOUND:Player profile missing';
  END IF;

  IF v_mode = 'free_daily' THEN
    IF v_profile.last_free_hero_summon_at IS NOT NULL
       AND v_now < (v_profile.last_free_hero_summon_at + interval '24 hours') THEN
      RAISE EXCEPTION 'FREE_SUMMON_COOLDOWN:Free daily summon is on cooldown';
    END IF;
    UPDATE public.player_profiles
    SET last_free_hero_summon_at = v_now,
        updated_at = v_now
    WHERE id = v_profile.id;
  ELSIF v_ticket_cost > 0 THEN
    SELECT COALESCE(b.quantity, 0)::int INTO v_ticket_qty
    FROM public.player_bag_items b
    WHERE b.user_id = v_user_id AND b.item_key = 'hero_recruit_ticket'
    FOR UPDATE;
    IF COALESCE(v_ticket_qty, 0) < v_ticket_cost THEN
      RAISE EXCEPTION 'INSUFFICIENT_TICKETS:You need at least % Hero Recruitment Keys', v_ticket_cost;
    END IF;
    UPDATE public.player_bag_items
    SET quantity = quantity - v_ticket_cost,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = 'hero_recruit_ticket';
  ELSIF v_bullion_cost > 0 THEN
    IF COALESCE(v_profile.bullion, 0) < v_bullion_cost THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:Need % Bullion for Hero Recruitment', v_bullion_cost;
    END IF;
    UPDATE public.player_profiles
    SET bullion = bullion - v_bullion_cost,
        updated_at = v_now
    WHERE id = v_profile.id;
  END IF;

  SELECT COUNT(*)::int INTO v_hero_count FROM public.hero_configs;

  FOR v_i IN 1..v_draw_count LOOP
    v_unlocked_this := false;
    v_shards_this := 0;
    v_generic_this := 0;
    v_small_this := 0;
    v_large_this := 0;
    v_picked_hero := NULL;

    v_roll := abs(hashtext(
      v_user_id::text || '|' || clock_timestamp()::text || '|' ||
      COALESCE(p_idempotency_key::text, '') || '|' || v_i::text
    )) % 10000;

    SELECT COUNT(*)::int INTO v_unlocked_count
    FROM public.player_heroes
    WHERE user_id = v_user_id AND is_unlocked = true;

    -- Prefer locked heroes on paid/key rolls or guaranteed 10th slot
    IF v_unlocked_count < v_hero_count AND (
      (v_roll % 100) < 65
      OR v_mode IN ('bullion', 'bullion_10')
      OR (v_draw_count = 10 AND v_i = 10 AND NOT v_any_unlocked)
    ) THEN
      SELECT c.* INTO v_picked_hero
      FROM public.hero_configs c
      JOIN public.player_heroes h ON h.hero_key = c.hero_key AND h.user_id = v_user_id
      WHERE h.is_unlocked = false
      ORDER BY ((abs(hashtext(c.hero_key || clock_timestamp()::text || v_i::text)) % 1000)) ASC
      LIMIT 1;
    END IF;

    IF v_picked_hero.hero_key IS NULL THEN
      SELECT c.* INTO v_picked_hero
      FROM public.hero_configs c
      ORDER BY c.sort_order ASC
      OFFSET (v_roll % GREATEST(1, v_hero_count))
      LIMIT 1;
    END IF;

    SELECT * INTO v_player_hero
    FROM public.player_heroes
    WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key
    FOR UPDATE;

    v_unlock_chance := CASE v_mode
      WHEN 'bullion_10' THEN 35
      WHEN 'bullion' THEN 35
      WHEN 'ticket_10' THEN 25
      WHEN 'ticket' THEN 25
      ELSE 15
    END;
    IF v_unlocked_count <= 2 THEN
      v_unlock_chance := v_unlock_chance + 20;
    END IF;

    -- 10x guarantee: if no hero unlocked yet by the 10th pull, guarantee unlock (if any locked) or +10 shards
    IF v_draw_count = 10 AND v_i = 10 AND NOT v_any_unlocked THEN
      IF NOT v_player_hero.is_unlocked THEN
        v_unlocked_this := true;
        v_shards_this := 3;
        UPDATE public.player_heroes
        SET is_unlocked = true,
            shards = shards + v_shards_this,
            updated_at = v_now
        WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
      ELSE
        v_shards_this := 10;
        UPDATE public.player_heroes
        SET shards = shards + v_shards_this,
            updated_at = v_now
        WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
      END IF;
    ELSIF NOT v_player_hero.is_unlocked AND ((v_roll % 100) < v_unlock_chance) THEN
      v_unlocked_this := true;
      v_shards_this := 3;
      UPDATE public.player_heroes
      SET is_unlocked = true,
          shards = shards + v_shards_this,
          updated_at = v_now
      WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
    ELSE
      v_shards_this := CASE
        WHEN v_mode IN ('bullion', 'bullion_10') THEN 3 + (v_roll % 4)
        WHEN v_mode IN ('ticket', 'ticket_10') THEN 2 + (v_roll % 4)
        ELSE 1 + (v_roll % 3)
      END;
      UPDATE public.player_heroes
      SET shards = shards + v_shards_this,
          updated_at = v_now
      WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
    END IF;

    IF v_unlocked_this THEN
      v_any_unlocked := true;
    END IF;

    v_generic_this := CASE
      WHEN v_mode IN ('bullion', 'bullion_10') THEN 2
      WHEN v_mode IN ('ticket', 'ticket_10') THEN 1
      ELSE 1
    END;
    v_small_this := CASE
      WHEN v_mode IN ('bullion', 'bullion_10') THEN 2
      ELSE 1
    END;
    v_large_this := CASE
      WHEN v_mode IN ('bullion', 'bullion_10') AND (v_roll % 3 = 0) THEN 1
      ELSE 0
    END;

    v_total_hero_shards := v_total_hero_shards + v_shards_this;
    v_total_generic_shards := v_total_generic_shards + v_generic_this;
    v_total_small_books := v_total_small_books + v_small_this;
    v_total_large_books := v_total_large_books + v_large_this;

    IF v_i = 1 OR v_unlocked_this THEN
      v_featured_hero_key := v_picked_hero.hero_key;
      v_featured_name_ar := v_picked_hero.name_ar;
      v_featured_name_en := v_picked_hero.name_en;
    END IF;

    v_draws := v_draws || jsonb_build_array(
      jsonb_build_object(
        'hero_key', v_picked_hero.hero_key,
        'hero_name_ar', v_picked_hero.name_ar,
        'hero_name_en', v_picked_hero.name_en,
        'unlocked_new_hero', v_unlocked_this,
        'hero_shards_granted', v_shards_this,
        'generic_shards_granted', v_generic_this,
        'xp_books_small_granted', v_small_this,
        'xp_books_large_granted', v_large_this
      )
    );
  END LOOP;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES
    (v_user_id, 'hero_shard_generic', v_total_generic_shards, v_now),
    (v_user_id, 'hero_xp_book_small', v_total_small_books, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  IF v_total_large_books > 0 THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (v_user_id, 'hero_xp_book_large', v_total_large_books, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET
      quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
      updated_at = v_now;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'summon_result', jsonb_build_object(
      'mode', v_mode,
      'draw_count', v_draw_count,
      'bullion_spent', v_bullion_cost,
      'hero_key', v_featured_hero_key,
      'hero_name_ar', v_featured_name_ar,
      'hero_name_en', v_featured_name_en,
      'unlocked_new_hero', v_any_unlocked,
      'hero_shards_granted', v_total_hero_shards,
      'generic_shards_granted', v_total_generic_shards,
      'xp_books_small_granted', v_total_small_books,
      'xp_books_large_granted', v_total_large_books,
      'draws', v_draws
    )
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'summon_hero_box', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.summon_hero_box(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.summon_hero_box(text, uuid) TO authenticated;

-- 4. Fixed compute_building_upgrade_quote (100% synced with Flutter BuildingCatalog costs)
CREATE OR REPLACE FUNCTION public.compute_building_upgrade_quote(
  p_building_key text,
  p_current_level int,
  p_user_id uuid DEFAULT auth.uid()
)
RETURNS TABLE (
  target_level int,
  base_cash_cost bigint,
  effective_cash_cost bigint,
  base_duration_seconds int,
  effective_duration_seconds int,
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  base_food_cost bigint,
  effective_food_cost bigint,
  base_iron_cost bigint,
  effective_iron_cost bigint,
  base_oil_cost bigint,
  effective_oil_cost bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := public._normalize_barracks_key(COALESCE(NULLIF(trim(p_building_key), ''), 'parent_hq'));
  v_clamped int := GREATEST(1, LEAST(30, COALESCE(p_current_level, 1)));
  v_base_cost_seed bigint;
  v_base_secs_seed int;
  v_t int;
  v_speed_bps int := 0;
  v_cost_bps int := 0;
  v_sci jsonb;
  v_vip jsonb;
  v_unlock_hq int;
  v_eff_gate int;
  v_w_food numeric;
  v_w_iron numeric;
  v_w_oil numeric;
BEGIN
  IF v_clamped >= 30 THEN
    target_level := 30;
    base_cash_cost := 0;
    effective_cash_cost := 0;
    base_duration_seconds := 0;
    effective_duration_seconds := 0;
    build_speed_bonus_bps := 0;
    cost_reduction_bps := 0;
    base_food_cost := 0;
    effective_food_cost := 0;
    base_iron_cost := 0;
    effective_iron_cost := 0;
    base_oil_cost := 0;
    effective_oil_cost := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  CASE v_clean_key
    WHEN 'parent_hq' THEN v_base_cost_seed := 1200; v_base_secs_seed := 45;
    WHEN 'kiosk' THEN v_base_cost_seed := 500; v_base_secs_seed := 20;
    WHEN 'coffee_cart' THEN v_base_cost_seed := 750; v_base_secs_seed := 30;
    WHEN 'farm' THEN v_base_cost_seed := 2400; v_base_secs_seed := 120;
    WHEN 'grain_silo' THEN v_base_cost_seed := 600; v_base_secs_seed := 25;
    WHEN 'infantry_barracks' THEN v_base_cost_seed := 900; v_base_secs_seed := 35;
    WHEN 'snipers_barracks' THEN v_base_cost_seed := 1400; v_base_secs_seed := 55;
    WHEN 'cargo_barracks' THEN v_base_cost_seed := 1900; v_base_secs_seed := 80;
    WHEN 'war_machines_barracks' THEN v_base_cost_seed := 2600; v_base_secs_seed := 120;
    WHEN 'supermarket' THEN v_base_cost_seed := 4800; v_base_secs_seed := 240;
    WHEN 'software_company' THEN v_base_cost_seed := 8500; v_base_secs_seed := 360;
    WHEN 'shipping_company' THEN v_base_cost_seed := 14000; v_base_secs_seed := 600;
    WHEN 'iron_foundry' THEN v_base_cost_seed := 1800; v_base_secs_seed := 60;
    WHEN 'research_center' THEN v_base_cost_seed := 3500; v_base_secs_seed := 180;
    WHEN 'hr_office' THEN v_base_cost_seed := 4600; v_base_secs_seed := 220;
    WHEN 'storage' THEN v_base_cost_seed := 5800; v_base_secs_seed := 260;
    WHEN 'oil_extractor' THEN v_base_cost_seed := 4200; v_base_secs_seed := 150;
    WHEN 'alliance_hq' THEN v_base_cost_seed := 7200; v_base_secs_seed := 320;
    WHEN 'gear_workshop' THEN v_base_cost_seed := 9000; v_base_secs_seed := 420;
    WHEN 'import_export' THEN v_base_cost_seed := 18000; v_base_secs_seed := 600;
    WHEN 'food_factory' THEN v_base_cost_seed := 22000; v_base_secs_seed := 660;
    WHEN 'production_studio' THEN v_base_cost_seed := 28000; v_base_secs_seed := 720;
    WHEN 'solar_power' THEN v_base_cost_seed := 6800; v_base_secs_seed := 780;
    WHEN 'hospital' THEN v_base_cost_seed := 4800; v_base_secs_seed := 810;
    WHEN 'corporate_bank' THEN v_base_cost_seed := 500; v_base_secs_seed := 840;
    WHEN 'car_factory' THEN v_base_cost_seed := 85000; v_base_secs_seed := 870;
    WHEN 'chip_factory' THEN v_base_cost_seed := 120000; v_base_secs_seed := 900;
    WHEN 'petrochemicals' THEN v_base_cost_seed := 155000; v_base_secs_seed := 900;
    WHEN 'oil_refinery' THEN v_base_cost_seed := 4200; v_base_secs_seed := 900;
    WHEN 'airport' THEN v_base_cost_seed := 260000; v_base_secs_seed := 900;
    WHEN 'rocket_factory' THEN v_base_cost_seed := 380000; v_base_secs_seed := 900;
    WHEN 'satellites' THEN v_base_cost_seed := 520000; v_base_secs_seed := 900;
    WHEN 'space_station' THEN v_base_cost_seed := 750000; v_base_secs_seed := 900;
    ELSE
      RAISE EXCEPTION 'INVALID_BUILDING_KEY:Invalid building key %', v_clean_key;
  END CASE;

  target_level := v_clamped + 1;
  base_cash_cost := ROUND(
    v_base_cost_seed::numeric * POWER(1.42::numeric, v_clamped - 1)
  )::bigint;

  v_unlock_hq := public.get_building_unlock_hq_level(v_clean_key);
  v_eff_gate := GREATEST(target_level, v_unlock_hq);

  IF v_clean_key IN ('infantry_barracks', 'snipers_barracks', 'war_machines_barracks', 'cargo_barracks') THEN
    v_w_food := 0.35; v_w_iron := 0.45; v_w_oil := 0.16;
  ELSIF v_clean_key IN ('farm', 'food_factory', 'grain_silo', 'supermarket', 'hospital') THEN
    v_w_food := 0.35; v_w_iron := 0.25; v_w_oil := 0.12;
  ELSIF v_clean_key IN ('iron_foundry', 'shipping_company', 'import_export', 'car_factory', 'chip_factory', 'rocket_factory', 'storage', 'gear_workshop') THEN
    v_w_food := 0.30; v_w_iron := 0.45; v_w_oil := 0.18;
  ELSIF v_clean_key IN ('oil_extractor', 'solar_power', 'petrochemicals', 'oil_refinery', 'airport', 'satellites', 'space_station') THEN
    v_w_food := 0.28; v_w_iron := 0.35; v_w_oil := 0.28;
  ELSE
    v_w_food := 0.40; v_w_iron := 0.30; v_w_oil := 0.16;
  END IF;

  base_food_cost := ROUND(base_cash_cost::numeric * v_w_food)::bigint;
  base_iron_cost := CASE WHEN v_eff_gate >= 3 THEN ROUND(base_cash_cost::numeric * v_w_iron)::bigint ELSE 0::bigint END;
  base_oil_cost := CASE WHEN v_eff_gate >= 6 THEN ROUND(base_cash_cost::numeric * v_w_oil)::bigint ELSE 0::bigint END;

  -- Tiered Conquerors build durations: Lv.1-10 (2-30m), Lv.11-20 (1-6h), Lv.21-30 (8-48h)
  IF target_level <= 10 THEN
    base_duration_seconds := GREATEST(120, ROUND(120.0 * POWER(1.36::numeric, target_level - 2))::int);
    base_duration_seconds := LEAST(1800, base_duration_seconds);
  ELSIF target_level <= 20 THEN
    v_t := target_level - 11;
    base_duration_seconds := 3600 + (v_t * 2000);
  ELSE
    v_t := target_level - 21;
    base_duration_seconds := 28800 + ROUND(16000.0 * v_t)::int;
  END IF;
  IF v_clean_key IN ('parent_hq', 'research_center') THEN
    base_duration_seconds := ROUND(base_duration_seconds::numeric * 1.15)::int;
  END IF;

  IF to_regclass('public.player_gear') IS NOT NULL AND p_user_id IS NOT NULL THEN
    SELECT
      COALESCE(SUM(g.build_speed_bonus_bps), 0)::int,
      COALESCE(SUM(g.cost_reduction_bps), 0)::int
    INTO v_speed_bps, v_cost_bps
    FROM public.player_gear g
    WHERE g.user_id = p_user_id
      AND g.is_equipped = true;
  END IF;

  IF p_user_id IS NOT NULL AND to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(p_user_id);
    v_speed_bps := COALESCE(v_speed_bps, 0) + COALESCE(NULLIF(v_sci->>'dev_construction_speed_bps', '')::int, 0);
    v_cost_bps := COALESCE(v_cost_bps, 0) + COALESCE(NULLIF(v_sci->>'dev_construction_cost_bps', '')::int, 0);
  END IF;

  IF p_user_id IS NOT NULL THEN
    v_vip := public.get_player_vip_bonuses(p_user_id);
    v_speed_bps := COALESCE(v_speed_bps, 0) + COALESCE(NULLIF(v_vip->>'build_speed_bps', '')::int, 0);
  END IF;

  build_speed_bonus_bps := GREATEST(0, COALESCE(v_speed_bps, 0));
  cost_reduction_bps := LEAST(5000, GREATEST(0, COALESCE(v_cost_bps, 0)));

  IF cost_reduction_bps <= 0 THEN
    effective_cash_cost := base_cash_cost;
    effective_food_cost := base_food_cost;
    effective_iron_cost := base_iron_cost;
    effective_oil_cost := base_oil_cost;
  ELSE
    effective_cash_cost := GREATEST(1, LEAST(base_cash_cost, ROUND(base_cash_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint));
    effective_food_cost := CASE WHEN base_food_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_food_cost, ROUND(base_food_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
    effective_iron_cost := CASE WHEN base_iron_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_iron_cost, ROUND(base_iron_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
    effective_oil_cost := CASE WHEN base_oil_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_oil_cost, ROUND(base_oil_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
  END IF;

  IF build_speed_bonus_bps <= 0 THEN
    effective_duration_seconds := base_duration_seconds;
  ELSE
    effective_duration_seconds := GREATEST(
      1,
      LEAST(
        base_duration_seconds,
        ROUND(
          base_duration_seconds::numeric / (1.0::numeric + (build_speed_bonus_bps::numeric / 10000.0::numeric))
        )::int
      )
    );
  END IF;

  RETURN NEXT;
END;
$$;


-- 5. Fixed resolve_due_marches (True proportional PvP casualties — no 5% minimum loss floor)
CREATE OR REPLACE FUNCTION public.resolve_due_marches()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_gather_start timestamptz;
  v_gather_end timestamptz;
  v_return_start timestamptz;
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
  v_is_pvp_hq boolean := false;
  v_is_pvp_field boolean := false;
  v_is_pvp_defender boolean := false;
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
  v_att_city_atk_bps int := 0;
  v_att_city_def_bps int := 0;
  v_def_city_atk_bps int := 0;
  v_def_city_def_bps int := 0;
  v_spy_blocked boolean := false;
  v_spy_troops jsonb := '[]'::jsonb;
  v_spy_total_troops int := 0;
  v_spy_total_power bigint := 0;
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
    v_trap_power := 0;
    v_def_dodge_pct := 0.0;
    v_att_dodge_pct := 0.0;
    v_att_first_mult := 1.0;
    v_def_first_mult := 1.0;
    v_first_strike_side := 'attacker';
    v_att_avg_spd := 18;
    v_def_avg_spd := 16;
    v_att_avg_eva := 12;
    v_def_avg_eva := 10;
    v_is_pvp_hq := false;
    v_is_pvp_field := false;
    v_is_pvp_defender := false;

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

    -- Spy march branch (Detailed troops breakdown + Anti-Spy protection)
    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0; v_def_food := 0; v_def_iron := 0; v_def_oil := 0;
      v_def_storage_lvl := 0;
      v_spy_blocked := false;
      v_spy_troops := '[]'::jsonb;
      v_spy_total_troops := 0;
      v_spy_total_power := 0;
      v_def_defense := NULL;

      IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
        IF (NULLIF(v_def_profile->>'anti_spy_ends_at', '')::timestamptz IS NOT NULL AND (v_def_profile->>'anti_spy_ends_at')::timestamptz > v_now)
           OR (NULLIF(v_def_profile->>'shield_ends_at', '')::timestamptz IS NOT NULL AND (v_def_profile->>'shield_ends_at')::timestamptz > v_now) THEN
          v_spy_blocked := true;
        ELSE
          SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
          FROM public.player_buildings b
          WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
          SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);
          v_def_cash := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0) - v_caps.safe_cash);
          v_def_food := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0) - v_caps.safe_food);
          v_def_iron := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0) - v_caps.safe_iron);
          v_def_oil := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0) - v_caps.safe_oil);
          v_def_defense := public.ensure_defense_row(v_target.owner_user_id);

          FOR v_def_stack IN
            SELECT u.unit_type, u.tier, u.ready_count
            FROM public.player_units u
            WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
            ORDER BY u.unit_type, u.tier DESC
          LOOP
            SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
            v_spy_total_troops := v_spy_total_troops + v_def_stack.ready_count;
            v_spy_total_power := v_spy_total_power + (v_st.power::bigint * v_def_stack.ready_count);
            v_spy_troops := v_spy_troops || jsonb_build_array(
              jsonb_build_object(
                'unit_type', v_def_stack.unit_type,
                'tier', v_def_stack.tier,
                'count', v_def_stack.ready_count,
                'power', (v_st.power::bigint * v_def_stack.ready_count)
              )
            );
          END LOOP;
        END IF;
      ELSIF v_has_target AND v_target.occupying_march_id IS NOT NULL THEN
        SELECT * INTO v_occ_march
        FROM public.world_marches
        WHERE id = v_target.occupying_march_id AND status IN ('gathering', 'camping');
        IF FOUND THEN
          SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_occ_march.owner_user_id OR p.user_id = v_occ_march.owner_user_id LIMIT 1;
          IF NULLIF(v_def_profile->>'anti_spy_ends_at', '')::timestamptz IS NOT NULL AND (v_def_profile->>'anti_spy_ends_at')::timestamptz > v_now THEN
            v_spy_blocked := true;
          ELSE
            FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
            LOOP
              v_ut := public._normalize_unit_class(v_entry->>'unit_type');
              v_tier := (v_entry->>'tier')::int;
              v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
              IF v_cnt <= 0 THEN CONTINUE; END IF;
              SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
              v_spy_total_troops := v_spy_total_troops + v_cnt;
              v_spy_total_power := v_spy_total_power + (v_st.power::bigint * v_cnt);
              v_spy_troops := v_spy_troops || jsonb_build_array(
                jsonb_build_object(
                  'unit_type', v_ut,
                  'tier', v_tier,
                  'count', v_cnt,
                  'power', (v_st.power::bigint * v_cnt)
                )
              );
            END LOOP;
          END IF;
        END IF;
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(0);
      ELSE
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(0);
      END IF;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome, details
      )
      VALUES (
        v_march.owner_user_id, 'spy',
        CASE WHEN v_spy_blocked THEN 'فشل استطلاع (مضاد تجسس): ' || v_march.target_label
             ELSE 'تقرير استطلاع: ' || v_march.target_label END,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_spy_blocked THEN 'blocked' ELSE 'intel' END,
        CASE WHEN v_spy_blocked THEN
          jsonb_build_object(
            'kingdom_code', 'K1',
            'anti_spy_blocked', true,
            'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
            'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
            'tile_type', COALESCE(v_target.tile_type, 'empty'),
            'level', COALESCE(v_target.level, 1)
          )
        ELSE
          jsonb_build_object(
            'kingdom_code', 'K1',
            'anti_spy_blocked', false,
            'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
            'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
            'tile_type', COALESCE(v_target.tile_type, 'empty'),
            'level', COALESCE(v_target.level, 1),
            'camp_troops', COALESCE(NULLIF(v_target.metadata->>'troops_count', '')::int, 0),
            'troops', v_spy_troops,
            'total_troops', v_spy_total_troops,
            'total_power', v_spy_total_power,
            'unvaulted_cash', v_def_cash,
            'exposed_food', v_def_food,
            'exposed_iron', v_def_iron,
            'exposed_oil', v_def_oil,
            'safe_cash', COALESCE(v_caps.safe_cash, 0),
            'safe_food', COALESCE(v_caps.safe_food, 0),
            'safe_iron', COALESCE(v_caps.safe_iron, 0),
            'safe_oil', COALESCE(v_caps.safe_oil, 0),
            'vault_cash', COALESCE(v_def_defense.vault_cash, 0),
            'wall_level', COALESCE(v_def_defense.wall_level, 1),
            'traps_total', COALESCE(v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps, 0)
          )
        END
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
      v_gather_rate := (24.0 + (v_target.level::numeric * 4.0)) * (1.0 + v_gather_spd_bps::numeric / 10000.0);
      v_gather_secs := GREATEST(15, LEAST(14400, CEIL(v_gather_cap::numeric / GREATEST(1.0, v_gather_rate))::int));
      v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
      v_return_secs := GREATEST(3, LEAST(3600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
      v_gather_start := LEAST(v_now, COALESCE(v_march.arrives_at, v_now));
      v_gather_end := v_gather_start + make_interval(secs => v_gather_secs);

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
          occupying_ends_at = v_gather_end,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      UPDATE public.world_marches
      SET status = 'gathering',
          gathering_started_at = v_gather_start,
          gathering_ends_at = v_gather_end,
          gather_rate_per_sec = ROUND(v_gather_rate, 3),
          target_resource_cap = v_gather_cap,
          returns_at = v_gather_end + make_interval(secs => v_return_secs)
      WHERE id = v_march.id;

      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Fetch defender research, active gear + crystals, and Garrison/March heroes upfront
    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_is_pvp_hq := true;
      v_is_pvp_defender := true;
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
      IF v_occ_march.id IS NOT NULL THEN
        v_is_pvp_field := true;
        v_is_pvp_defender := true;
        v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
          THEN public.get_player_research_bonuses(v_occ_march.owner_user_id) ELSE '{}'::jsonb END;
        v_def_gear := public.get_player_combat_gear_bonuses(v_occ_march.owner_user_id);
        v_def_hero := public.compute_heroes_combat_bonuses(v_occ_march.owner_user_id, v_occ_march.hero_keys, false);
      ELSE
        v_def_sci := '{}'::jsonb;
        v_def_gear := '{}'::jsonb;
        v_def_hero := '{}'::jsonb;
      END IF;
    ELSE
      v_def_sci := '{}'::jsonb;
      v_def_gear := '{}'::jsonb;
      v_def_hero := '{}'::jsonb;
    END IF;

    -- Compute active City Attack & Defense buffs for attacker
    v_att_city_atk_bps := CASE
      WHEN NULLIF(v_att_profile->>'attack_boost_ends_at', '')::timestamptz IS NOT NULL
           AND (v_att_profile->>'attack_boost_ends_at')::timestamptz > v_now
      THEN GREATEST(0, COALESCE(NULLIF(v_att_profile->>'attack_boost_bps', '')::int, 0))
      ELSE 0
    END;
    v_att_city_def_bps := CASE
      WHEN NULLIF(v_att_profile->>'defense_boost_ends_at', '')::timestamptz IS NOT NULL
           AND (v_att_profile->>'defense_boost_ends_at')::timestamptz > v_now
      THEN GREATEST(0, COALESCE(NULLIF(v_att_profile->>'defense_boost_bps', '')::int, 0))
      ELSE 0
    END;
    v_def_city_atk_bps := 0;
    v_def_city_def_bps := 0;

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
                         + v_att_city_atk_bps
                         + (CASE WHEN v_ut = 'cargo' THEN COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0) ELSE 0 END)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_attack_bps'), '')::int, 0);
        v_a_def_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_defense_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_defense_bps'), '')::int, 0)
                         + v_att_city_def_bps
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
                         + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0)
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
      v_def_city_atk_bps := CASE
        WHEN NULLIF(v_def_profile->>'attack_boost_ends_at', '')::timestamptz IS NOT NULL
             AND (v_def_profile->>'attack_boost_ends_at')::timestamptz > v_now
        THEN GREATEST(0, COALESCE(NULLIF(v_def_profile->>'attack_boost_bps', '')::int, 0))
        ELSE 0
      END;
      v_def_city_def_bps := CASE
        WHEN NULLIF(v_def_profile->>'defense_boost_ends_at', '')::timestamptz IS NOT NULL
             AND (v_def_profile->>'defense_boost_ends_at')::timestamptz > v_now
        THEN GREATEST(0, COALESCE(NULLIF(v_def_profile->>'defense_boost_bps', '')::int, 0))
        ELSE 0
      END;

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
                           + v_def_city_atk_bps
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
                           + v_def_city_def_bps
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
                           + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0)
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
      v_att_loss_ratio := LEAST(0.95, GREATEST(0.0, (v_def_volley::double precision / GREATEST(100.0, v_att_eff_vit::double precision * 1.35)) * 0.42));
      v_def_loss_ratio := LEAST(0.65, GREATEST(0.0, (v_att_volley::double precision / GREATEST(100.0, v_def_eff_vit::double precision * 1.35)) * 0.42));

      IF v_att_volley >= v_def_volley THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(v_att_loss_ratio, 0.35);
        v_def_loss_ratio := GREATEST(v_def_loss_ratio, 0.20);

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
      v_def_hosp_cap := ROUND((1000 + v_def_defense.emergency_center_level * 2500)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int;
      SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_def_hosp_used FROM public.player_units WHERE user_id = v_target.owner_user_id;
      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.tier, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_cls_idx := CASE v_def_stack.unit_type WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;
        DECLARE
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                     + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_vitality_bps'), '')::int, 0)
                     - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_eff_dl double precision := v_def_loss_ratio / GREATEST(0.35::double precision, 1.0 + v_dhp::double precision / 10000.0);
          v_lost_d int := LEAST(v_def_stack.ready_count, FLOOR(v_def_stack.ready_count * v_eff_dl)::int);
          v_surv_d int := GREATEST(0, v_def_stack.ready_count - v_lost_d);
          v_w_room_d int := GREATEST(0, v_def_hosp_cap - v_def_hosp_used);
          v_wounded_d int := LEAST(v_lost_d, v_w_room_d);
          v_dead_d int := GREATEST(0, v_lost_d - v_wounded_d);
        BEGIN
          v_wounded_add := v_wounded_d;
          IF v_lost_d > 0 THEN
            UPDATE public.player_units
            SET ready_count = ready_count - v_lost_d,
                wounded_count = wounded_count + v_wounded_add,
                updated_at = v_now
            WHERE id = v_def_stack.id;
            v_def_power_lost := v_def_power_lost + (v_st.power::bigint * v_lost_d);
          END IF;
          v_def_hosp_used := v_def_hosp_used + v_wounded_add;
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
      v_def_city_atk_bps := CASE
        WHEN NULLIF(v_def_profile->>'attack_boost_ends_at', '')::timestamptz IS NOT NULL
             AND (v_def_profile->>'attack_boost_ends_at')::timestamptz > v_now
        THEN GREATEST(0, COALESCE(NULLIF(v_def_profile->>'attack_boost_bps', '')::int, 0))
        ELSE 0
      END;
      v_def_city_def_bps := CASE
        WHEN NULLIF(v_def_profile->>'defense_boost_ends_at', '')::timestamptz IS NOT NULL
             AND (v_def_profile->>'defense_boost_ends_at')::timestamptz > v_now
        THEN GREATEST(0, COALESCE(NULLIF(v_def_profile->>'defense_boost_bps', '')::int, 0))
        ELSE 0
      END;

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
          v_da_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_attack_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_attack_bps'), '')::int, 0) + v_def_city_atk_bps - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_ut || '_attack_bps'), '')::int, 0);
          v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_defense_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_defense_bps'), '')::int, 0) + v_def_city_def_bps - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
          v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_vitality_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_speed_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_speed_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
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

      v_att_loss_ratio := LEAST(0.95, GREATEST(0.0, (v_def_volley::double precision / GREATEST(100.0, v_att_eff_vit::double precision * 1.35)) * 0.42));
      v_def_loss_ratio := LEAST(0.65, GREATEST(0.0, (v_att_volley::double precision / GREATEST(100.0, v_def_eff_vit::double precision * 1.35)) * 0.42));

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
      SELECT COALESCE(ROUND((1000 + COALESCE(d.emergency_center_level, 1) * 2500)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int, 3500)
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
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                     + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_hero->>(v_ut || '_vitality_bps'), '')::int, 0)
                     - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_eff_dl double precision := v_def_loss_ratio / GREATEST(0.35::double precision, 1.0 + v_dhp::double precision / 10000.0);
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

          IF GREATEST(0, COALESCE(v_target.resource_remaining, 0) - (v_def_keep + v_plunder)) <= 0 THEN
            PERFORM public._cleanup_and_respawn_resource_tile(v_target.x, v_target.y, v_target.tile_type, COALESCE(v_target.level, 1));
          END IF;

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
      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker'; v_att_first_mult := 1.08; v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender'; v_att_first_mult := 0.94; v_def_first_mult := 1.08;
      END IF;
      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_att_avg_eva / GREATEST(1.0, v_att_avg_eva + v_def_avg_spd * 1.45)) * 0.65));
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
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                          + COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0)
                          + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0)
                          + COALESCE(NULLIF(v_att_hero->>(v_ut || '_vitality_bps'), '')::int, 0)
                          - (CASE WHEN v_is_pvp_defender THEN COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0) ELSE 0 END);
        v_eff_att_loss double precision := v_att_loss_ratio / GREATEST(0.35::double precision, 1.0 + v_att_hp_bps::double precision / 10000.0);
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
      'all_attack_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_attack_bps', '')::int, 0) + v_att_city_atk_bps - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_defense_bps', '')::int, 0) + v_att_city_def_bps - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'infantry_attack_bps', COALESCE(NULLIF(v_att_sci->>'infantry_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_infantry_attack_bps', '')::int, 0),
      'infantry_defense_bps', COALESCE(NULLIF(v_att_sci->>'infantry_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_infantry_defense_bps', '')::int, 0),
      'infantry_vitality_bps', COALESCE(NULLIF(v_att_sci->>'infantry_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_vitality_bps', '')::int, 0),
      'infantry_speed_bps', COALESCE(NULLIF(v_att_sci->>'infantry_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_speed_bps', '')::int, 0),
      'infantry_evasion_bps', COALESCE(NULLIF(v_att_hero->>'infantry_evasion_bps', '')::int, 0),
      'snipers_attack_bps', COALESCE(NULLIF(v_att_sci->>'snipers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_snipers_attack_bps', '')::int, 0),
      'snipers_defense_bps', COALESCE(NULLIF(v_att_sci->>'snipers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_snipers_defense_bps', '')::int, 0),
      'snipers_vitality_bps', COALESCE(NULLIF(v_att_sci->>'snipers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_vitality_bps', '')::int, 0)
    ) || jsonb_build_object(
      'snipers_speed_bps', COALESCE(NULLIF(v_att_sci->>'snipers_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_speed_bps', '')::int, 0),
      'snipers_evasion_bps', COALESCE(NULLIF(v_att_hero->>'snipers_evasion_bps', '')::int, 0),
      'war_machines_attack_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_attack_bps', '')::int, 0),
      'war_machines_defense_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_war_machines_defense_bps', '')::int, 0),
      'war_machines_vitality_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_vitality_bps', '')::int, 0),
      'war_machines_speed_bps', COALESCE(NULLIF(v_att_hero->>'war_machines_speed_bps', '')::int, 0),
      'war_machines_evasion_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_evasion_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_att_sci->>'cargo_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_att_sci->>'cargo_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_att_sci->>'cargo_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_vitality_bps', '')::int, 0),
      'cargo_speed_bps', COALESCE(NULLIF(v_att_hero->>'cargo_speed_bps', '')::int, 0),
      'cargo_evasion_bps', COALESCE(NULLIF(v_att_sci->>'cargo_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_evasion_bps', '')::int, 0),
      'siege_attack_bps', COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0)
    );

    IF v_is_pvp_defender THEN
      v_def_buffs := jsonb_build_object(
        'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) + v_def_city_atk_bps - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
        'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + (CASE WHEN v_is_pvp_hq THEN COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0) ELSE 0 END) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + v_def_city_def_bps - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
        'all_vitality_bps', (CASE WHEN v_is_pvp_hq THEN COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0) ELSE 0 END) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
        'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0),
        'all_evasion_bps', (CASE WHEN v_is_pvp_hq THEN COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0) ELSE 0 END) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
        'infantry_attack_bps', COALESCE(NULLIF(v_def_sci->>'infantry_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_infantry_attack_bps', '')::int, 0),
        'infantry_defense_bps', COALESCE(NULLIF(v_def_sci->>'infantry_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_infantry_defense_bps', '')::int, 0),
        'infantry_vitality_bps', COALESCE(NULLIF(v_def_sci->>'infantry_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_vitality_bps', '')::int, 0),
        'infantry_speed_bps', COALESCE(NULLIF(v_def_sci->>'infantry_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_speed_bps', '')::int, 0),
        'infantry_evasion_bps', COALESCE(NULLIF(v_def_hero->>'infantry_evasion_bps', '')::int, 0),
        'snipers_attack_bps', COALESCE(NULLIF(v_def_sci->>'snipers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_snipers_attack_bps', '')::int, 0),
        'snipers_defense_bps', COALESCE(NULLIF(v_def_sci->>'snipers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_snipers_defense_bps', '')::int, 0),
        'snipers_vitality_bps', COALESCE(NULLIF(v_def_sci->>'snipers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_vitality_bps', '')::int, 0)
      ) || jsonb_build_object(
        'snipers_speed_bps', COALESCE(NULLIF(v_def_sci->>'snipers_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_speed_bps', '')::int, 0),
        'snipers_evasion_bps', COALESCE(NULLIF(v_def_hero->>'snipers_evasion_bps', '')::int, 0),
        'war_machines_attack_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_attack_bps', '')::int, 0),
        'war_machines_defense_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_war_machines_defense_bps', '')::int, 0),
        'war_machines_vitality_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_vitality_bps', '')::int, 0),
        'war_machines_speed_bps', COALESCE(NULLIF(v_def_hero->>'war_machines_speed_bps', '')::int, 0),
        'war_machines_evasion_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_evasion_bps', '')::int, 0),
        'cargo_attack_bps', COALESCE(NULLIF(v_def_sci->>'cargo_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_attack_bps', '')::int, 0),
        'cargo_defense_bps', COALESCE(NULLIF(v_def_sci->>'cargo_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
        'cargo_vitality_bps', COALESCE(NULLIF(v_def_sci->>'cargo_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_vitality_bps', '')::int, 0),
        'cargo_speed_bps', COALESCE(NULLIF(v_def_hero->>'cargo_speed_bps', '')::int, 0),
        'cargo_evasion_bps', COALESCE(NULLIF(v_def_sci->>'cargo_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_evasion_bps', '')::int, 0),
        'siege_attack_bps', 0
      );
    ELSE
      v_def_buffs := jsonb_build_object(
        'all_attack_bps', 0,
        'all_defense_bps', 0,
        'all_vitality_bps', 0,
        'all_speed_bps', 0,
        'all_evasion_bps', 0,
        'infantry_attack_bps', 0,
        'infantry_defense_bps', 0,
        'infantry_vitality_bps', 0,
        'snipers_attack_bps', 0,
        'snipers_defense_bps', 0,
        'snipers_vitality_bps', 0,
        'war_machines_attack_bps', 0,
        'war_machines_defense_bps', 0,
        'war_machines_vitality_bps', 0,
        'cargo_attack_bps', 0,
        'cargo_defense_bps', 0,
        'cargo_vitality_bps', 0,
        'siege_attack_bps', 0
      );
    END IF;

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
        'att_dodge_pct', ROUND((v_att_dodge_pct * 100)::numeric, 1),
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

    IF v_outcome = 'victory' AND v_has_target AND v_target.tile_type IN ('global_exchange', 'regional_city') THEN
      PERFORM public._capture_conquest_site_locked(
        v_target.x, v_target.y, v_march.owner_user_id, v_march.owner_name, v_surviving
      );
    END IF;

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

      IF GREATEST(0, COALESCE(v_target.resource_remaining, 0) - v_gather_amt) <= 0 THEN
        PERFORM public._cleanup_and_respawn_resource_tile(v_target.x, v_target.y, v_target.tile_type, COALESCE(v_target.level, 1));
      END IF;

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
    v_return_secs := GREATEST(3, LEAST(3600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
    v_return_start := LEAST(v_now, COALESCE(v_march.gathering_ends_at, v_now));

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
        arrives_at = v_return_start,
        returns_at = v_return_start + make_interval(secs => v_return_secs),
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil
    WHERE id = v_march.id;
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

-- 6. Enriched Event Chest & Rank Rewards (25K & 100K Cash Crates)
CREATE OR REPLACE FUNCTION public.claim_event_chest(
  p_event_key text,
  p_chest_index int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_period bigint := public._event_period_seconds(p_event_key);
  v_cycle bigint := (floor(extract(epoch FROM timezone('utc', now())))::bigint / v_period);
  v_thresholds bigint[] := public._event_chest_thresholds(p_event_key);
  v_req bigint;
  v_row public.event_cycle_scores%ROWTYPE;
  v_new_claimed jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_chest_index < 1 OR p_chest_index > 5 THEN
    RAISE EXCEPTION 'Invalid chest index';
  END IF;
  v_req := v_thresholds[p_chest_index];

  SELECT * INTO v_row
  FROM public.event_cycle_scores
  WHERE event_key = p_event_key AND cycle_id = v_cycle AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_row.score < v_req THEN
    RAISE EXCEPTION 'Score threshold not reached (% required)', v_req;
  END IF;

  IF v_row.claimed_chests @> to_jsonb(p_chest_index) THEN
    RAISE EXCEPTION 'Chest already claimed';
  END IF;

  v_new_claimed := v_row.claimed_chests || to_jsonb(p_chest_index);
  UPDATE public.event_cycle_scores
  SET claimed_chests = v_new_claimed,
      updated_at = timezone('utc', now())
  WHERE event_key = p_event_key AND cycle_id = v_cycle AND user_id = v_user_id;

  -- Tight hardcore chest grants (zero bullion inflation!)
  IF p_event_key = 'pvp_kill_event' THEN
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    ELSIF p_chest_index = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_food_5k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
    ELSIF p_chest_index = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_iron_5k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'vip_points_100', 1);
    ELSIF p_chest_index = 4 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'shield_4h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_oil_2k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 2);
    END IF;
  ELSE
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    ELSIF p_chest_index = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_food_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 3);
    ELSIF p_chest_index = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_iron_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
    ELSIF p_chest_index = 4 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_oil_2k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'vip_points_100', 1);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 1);
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'event_key', p_event_key,
    'chest_index', p_chest_index,
    'claimed_chests', v_new_claimed
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- RPC: claim_event_rank_reward(p_event_key, p_cycle_id)
-- Claims previous ended cycle leaderboard reward (Top 1 / 2 / 3 / 4-10 / 11-15).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.claim_event_rank_reward(
  p_event_key text,
  p_cycle_id bigint
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_period bigint := public._event_period_seconds(p_event_key);
  v_current_cycle bigint := (floor(extract(epoch FROM timezone('utc', now())))::bigint / v_period);
  v_min_rank bigint := public._event_min_rank_score(p_event_key);
  v_row public.event_cycle_scores%ROWTYPE;
  v_rank int;
  v_bullion int := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_cycle_id >= v_current_cycle THEN
    RAISE EXCEPTION 'Event cycle has not ended yet';
  END IF;

  SELECT * INTO v_row
  FROM public.event_cycle_scores
  WHERE event_key = p_event_key AND cycle_id = p_cycle_id AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_row.score < v_min_rank THEN
    RAISE EXCEPTION 'Did not qualify for ranking rewards';
  END IF;
  IF v_row.rank_reward_claimed THEN
    RAISE EXCEPTION 'Ranking reward already claimed';
  END IF;

  WITH prev_ranked AS (
    SELECT
      s.user_id,
      ROW_NUMBER() OVER (ORDER BY s.score DESC, s.updated_at ASC) AS rk
    FROM public.event_cycle_scores s
    WHERE s.event_key = p_event_key
      AND s.cycle_id = p_cycle_id
      AND s.score >= v_min_rank
  )
  SELECT pr.rk::int INTO v_rank
  FROM prev_ranked pr
  WHERE pr.user_id = v_user_id;

  IF v_rank IS NULL OR v_rank > 15 THEN
    RAISE EXCEPTION 'Rank outside Top 15';
  END IF;

  UPDATE public.event_cycle_scores
  SET rank_reward_claimed = true,
      updated_at = timezone('utc', now())
  WHERE event_key = p_event_key AND cycle_id = p_cycle_id AND user_id = v_user_id;

  -- Tight hardcore leaderboard rewards
  IF p_event_key = 'pvp_kill_event' THEN
    IF v_rank = 1 THEN
      v_bullion := 300;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_3h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'shield_8h', 1);
    ELSIF v_rank = 2 THEN
      v_bullion := 200;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
    ELSIF v_rank = 3 THEN
      v_bullion := 120;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 1);
    ELSIF v_rank <= 10 THEN
      v_bullion := 60;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
    ELSE
      v_bullion := 30;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 3);
    END IF;
  ELSE
    IF v_rank = 1 THEN
      v_bullion := 150;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 2);
    ELSIF v_rank = 2 THEN
      v_bullion := 100;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
    ELSIF v_rank = 3 THEN
      v_bullion := 60;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
    ELSIF v_rank <= 10 THEN
      v_bullion := 30;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
    ELSE
      v_bullion := 15;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    END IF;
  END IF;

  IF v_bullion > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion + v_bullion
    WHERE id = v_user_id;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'event_key', p_event_key,
    'cycle_id', p_cycle_id,
    'rank', v_rank,
    'bullion_awarded', v_bullion
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- RPC: speedup_activity_with_items(p_target_type, p_target_key, p_item_key, p_quantity)
-- Supports speeding up ANY active timer using bag speedup items:
--   'building' (p_target_key = building_key)
--   'research' (p_target_key = tech_key)
--   'training' (p_target_key = unit_type or unit row uuid)
--   'healing'  (p_target_key = 'hospital' or unit row uuid)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.speedup_activity_with_items(
  p_target_type text,
  p_target_key text,
  p_item_key text,
  p_quantity int DEFAULT 1
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_qty int := GREATEST(1, LEAST(999, COALESCE(p_quantity, 1)));
  v_clean_type text := lower(trim(COALESCE(p_target_type, '')));
  v_clean_item text := lower(trim(COALESCE(p_item_key, '')));
  v_owned int := 0;
  v_sec_per_item int := 0;
  v_total_sec int := 0;
  v_new_ends timestamptz;
  v_bldg public.player_buildings%ROWTYPE;
  v_sci public.player_science_research%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  v_sec_per_item := CASE v_clean_item
    WHEN 'speedup_5m'  THEN 300
    WHEN 'speedup_15m' THEN 900
    WHEN 'speedup_60m' THEN 3600
    WHEN 'speedup_3h'  THEN 10800
    WHEN 'speedup_8h'  THEN 28800
    ELSE 0
  END;

  IF v_sec_per_item <= 0 THEN
    RAISE EXCEPTION 'Invalid speedup item: %', v_clean_item;
  END IF;

  SELECT quantity INTO v_owned
  FROM public.player_bag_items
  WHERE user_id = v_user_id AND item_key = v_clean_item
  FOR UPDATE;

  IF NOT FOUND OR v_owned < v_qty THEN
    RAISE EXCEPTION 'Insufficient speedup items (% owned, % requested)', COALESCE(v_owned, 0), v_qty;
  END IF;

  v_total_sec := v_sec_per_item * v_qty;

  IF v_clean_type = 'building' THEN
    SELECT * INTO v_bldg
    FROM public.player_buildings
    WHERE user_id = v_user_id
      AND building_key = p_target_key
      AND upgrade_ends_at IS NOT NULL
      AND upgrade_ends_at > v_now
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active building upgrade found';
    END IF;
    v_new_ends := v_bldg.upgrade_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_buildings
      SET level = GREATEST(level + 1, COALESCE(upgrade_target_level, level + 1)),
          upgrade_ends_at = NULL,
          upgrade_started_at = NULL,
          upgrade_target_level = NULL,
          updated_at = v_now
      WHERE id = v_bldg.id;
    ELSE
      UPDATE public.player_buildings
      SET upgrade_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_bldg.id;
    END IF;

  ELSIF v_clean_type = 'research' THEN
    SELECT * INTO v_sci
    FROM public.player_science_research
    WHERE user_id = v_user_id
      AND (p_target_key = '' OR tech_key = p_target_key)
      AND upgrading_ends_at IS NOT NULL
      AND upgrading_ends_at > v_now
    ORDER BY upgrading_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active research found';
    END IF;
    v_new_ends := v_sci.upgrading_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_science_research
      SET level = LEAST(10, level + 1),
          upgrading_ends_at = NULL,
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci.tech_key;
    ELSE
      UPDATE public.player_science_research
      SET upgrading_ends_at = v_new_ends,
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci.tech_key;
    END IF;

  ELSIF v_clean_type = 'training' THEN
    SELECT * INTO v_unit
    FROM public.player_units
    WHERE user_id = v_user_id
      AND training_count > 0
      AND training_ends_at IS NOT NULL
      AND training_ends_at > v_now
      AND (p_target_key = '' OR unit_type = p_target_key OR id::text = p_target_key)
    ORDER BY training_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active troop training found';
    END IF;
    v_new_ends := v_unit.training_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_units
      SET ready_count = ready_count + training_count,
          training_count = 0,
          training_ends_at = NULL,
          updated_at = v_now
      WHERE id = v_unit.id;
    ELSE
      UPDATE public.player_units
      SET training_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_unit.id;
    END IF;

  ELSIF v_clean_type = 'healing' THEN
    SELECT * INTO v_unit
    FROM public.player_units
    WHERE user_id = v_user_id
      AND healing_count > 0
      AND healing_ends_at IS NOT NULL
      AND healing_ends_at > v_now
    ORDER BY healing_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active hospital healing found';
    END IF;
    v_new_ends := v_unit.healing_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_units
      SET ready_count = ready_count + healing_count,
          healing_count = 0,
          healing_ends_at = NULL,
          updated_at = v_now
      WHERE id = v_unit.id;
    ELSE
      UPDATE public.player_units
      SET healing_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_unit.id;
    END IF;
  ELSE
    RAISE EXCEPTION 'Unsupported speedup target type: %', v_clean_type;
  END IF;

  -- Deduct consumed speedup items
  IF v_owned = v_qty THEN
    DELETE FROM public.player_bag_items
    WHERE user_id = v_user_id AND item_key = v_clean_item;
  ELSE
    UPDATE public.player_bag_items
    SET quantity = quantity - v_qty,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = v_clean_item;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'target_type', v_clean_type,
    'item_key', v_clean_item,
    'quantity_used', v_qty,
    'seconds_reduced', v_total_sec,
    'completed', (v_new_ends <= v_now)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_active_events_status() TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_event_chest(text, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_event_rank_reward(text, bigint) TO authenticated;
