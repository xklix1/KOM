-- ============================================================================
-- Step 6.20: Hero Recruitment Base (1x/10x Keys & 1000/9000 Bullion) +
--            +100% Max Military Research Scaling + Building Cleanup Metadata
-- ============================================================================

-- 1. Update Hero Recruitment Key metadata in bag_item_catalog
UPDATE public.bag_item_catalog
SET
  name_ar = 'مفتاح تجنيد الأبطال',
  name_en = 'Hero Recruitment Key',
  description_ar = 'يُستخدم في قاعدة تجنيد الأبطال لسحب أبطال كاملين أو شظايا أبطال (يُمنح في الفعاليات والمكافآت).',
  description_en = 'Used in the Hero Recruitment Base to draw full heroes or hero shards (earned from events and rewards).'
WHERE item_key = 'hero_recruit_ticket';

-- 2. Upgrade summon_hero_box to support 1x & 10x draws (Free Daily 24h, Keys, 1000/9000 Bullion)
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
    v_bullion_cost := 1000;
  ELSIF v_mode = 'bullion_10' THEN
    v_bullion_cost := 9000;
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

-- 3. Boost Military Research Tree to +100% Max Stats (10 levels x 1,000 bps = 10,000 bps)
UPDATE public.science_tech_configs
SET
  max_level = 10,
  bonus_bps_per_level = 500,
  power_per_level = 420
WHERE tech_key = 'mil_combat_doctrine';

UPDATE public.science_tech_configs
SET
  max_level = 10,
  bonus_bps_per_level = 1000,
  power_per_level = GREATEST(power_per_level, 450)
WHERE tech_key IN (
  'mil_infantry_attack', 'mil_guards_attack',
  'mil_snipers_attack', 'mil_hackers_attack',
  'mil_war_machines_attack', 'mil_media_attack',
  'mil_cargo_attack',
  'mil_infantry_defense', 'mil_guards_defense',
  'mil_snipers_defense', 'mil_hackers_defense',
  'mil_war_machines_defense', 'mil_media_defense',
  'mil_cargo_defense',
  'mil_infantry_hp', 'mil_guards_hp',
  'mil_snipers_hp', 'mil_hackers_hp',
  'mil_war_machines_hp', 'mil_media_hp',
  'mil_cargo_hp',
  'mil_infantry_speed', 'mil_guards_speed',
  'mil_snipers_speed', 'mil_hackers_speed',
  'mil_war_machines_evasion', 'mil_media_evasion',
  'mil_cargo_evasion',
  'mil_infantry_train_speed', 'mil_guards_train_speed',
  'mil_snipers_train_speed', 'mil_hackers_train_speed',
  'mil_war_machines_train_speed', 'mil_media_train_speed',
  'mil_cargo_train_speed',
  'mil_march_capacity'
);
