-- Step 6.15: Hero Summon Portal, Hero Recruit Tickets, VIP & Rebel Hero Drops
-- Phase 2 of KOM Roadmap

-- 1. Track daily free hero summon timestamp on player_profiles
ALTER TABLE public.player_profiles
  ADD COLUMN IF NOT EXISTS last_free_hero_summon_at timestamptz NULL;

-- 2. Seed Hero Recruit Ticket into bag_item_catalog
INSERT INTO public.bag_item_catalog (
  item_key, category, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, rarity, sort_order, is_usable
)
VALUES (
  'hero_recruit_ticket',
  'hero',
  'تذكرة استدعاء أبطال',
  'Hero Recruit Ticket',
  'تُستخدم في بوابة استدعاء الأبطال للحصول على بطل أو شظايا أبطال وكتب خبرة.',
  'Use in the Hero Summon Portal to obtain heroes, hero shards, and XP books.',
  'hero_summon_ticket',
  1,
  'epic',
  53,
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

-- 3. Extend _build_heroes_payload_locked to expose recruit_tickets & free summon cooldown
CREATE OR REPLACE FUNCTION public._build_heroes_payload_locked(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_max_march_heroes int := 2;
  v_generic_shards int := 0;
  v_small_books int := 0;
  v_large_books int := 0;
  v_recruit_tickets int := 0;
  v_last_free_summon timestamptz := NULL;
  v_next_free_summon timestamptz := NULL;
  v_free_ready boolean := true;
  v_busy jsonb := '[]'::jsonb;
  v_catalog jsonb := '[]'::jsonb;
  v_heroes jsonb := '[]'::jsonb;
BEGIN
  v_max_march_heroes := public.compute_player_max_march_heroes(p_user_id);

  SELECT p.last_free_hero_summon_at
  INTO v_last_free_summon
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  IF v_last_free_summon IS NOT NULL THEN
    v_next_free_summon := v_last_free_summon + interval '20 hours';
    v_free_ready := (v_now >= v_next_free_summon);
  END IF;

  IF to_regclass('public.player_bag_items') IS NOT NULL THEN
    SELECT
      COALESCE(MAX(CASE WHEN item_key = 'hero_shard_generic' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_xp_book_small' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_xp_book_large' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_recruit_ticket' THEN quantity END), 0)::int
    INTO v_generic_shards, v_small_books, v_large_books, v_recruit_tickets
    FROM public.player_bag_items
    WHERE user_id = p_user_id
      AND item_key IN (
        'hero_shard_generic',
        'hero_xp_book_small',
        'hero_xp_book_large',
        'hero_recruit_ticket'
      );
  END IF;

  IF to_regclass('public.world_marches') IS NOT NULL THEN
    SELECT COALESCE(jsonb_agg(DISTINCT hk), '[]'::jsonb)
    INTO v_busy
    FROM public.world_marches m,
         LATERAL jsonb_array_elements_text(COALESCE(m.hero_keys, '[]'::jsonb)) hk
    WHERE m.owner_user_id = p_user_id
      AND m.status IN ('marching', 'gathering', 'returning');
  END IF;

  SELECT COALESCE(jsonb_agg(to_jsonb(c) ORDER BY c.sort_order ASC), '[]'::jsonb)
  INTO v_catalog
  FROM public.hero_configs c;

  SELECT COALESCE(jsonb_agg(
    to_jsonb(h) || jsonb_build_object(
      'xp_to_next', public.compute_hero_xp_to_next(h.level),
      'next_star_shards', public.compute_hero_star_cost(h.stars),
      'sort_order', c.sort_order
    ) ORDER BY c.sort_order ASC
  ), '[]'::jsonb)
  INTO v_heroes
  FROM public.player_heroes h
  JOIN public.hero_configs c ON c.hero_key = h.hero_key
  WHERE h.user_id = p_user_id;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'max_march_heroes', v_max_march_heroes,
    'generic_shards', v_generic_shards,
    'xp_books_small', v_small_books,
    'xp_books_large', v_large_books,
    'recruit_tickets', v_recruit_tickets,
    'last_free_hero_summon_at', v_last_free_summon,
    'next_free_hero_summon_at', v_next_free_summon,
    'free_summon_ready', v_free_ready,
    'busy_hero_keys', v_busy,
    'catalog', v_catalog,
    'heroes', v_heroes
  );
END;
$$;

-- 4. Hero Summon Portal RPC: summon_hero_box(p_mode, p_idempotency_key)
-- Modes: 'free_daily', 'ticket', 'bullion' (300 bullion)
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
  v_roll int := 0;
  v_hero_count int := 0;
  v_unlocked_count int := 0;
  v_picked_hero public.hero_configs%ROWTYPE;
  v_player_hero public.player_heroes%ROWTYPE;
  v_unlock_chance int := 25;
  v_unlocked_new boolean := false;
  v_hero_shards_granted int := 0;
  v_generic_shards_granted int := 0;
  v_small_books_granted int := 0;
  v_large_books_granted int := 0;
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

  IF v_mode NOT IN ('free_daily', 'ticket', 'bullion') THEN
    RAISE EXCEPTION 'INVALID_SUMMON_MODE:Unsupported summon mode %', v_mode;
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
       AND v_now < (v_profile.last_free_hero_summon_at + interval '20 hours') THEN
      RAISE EXCEPTION 'FREE_SUMMON_COOLDOWN:Free daily summon is on cooldown';
    END IF;
    UPDATE public.player_profiles
    SET last_free_hero_summon_at = v_now,
        updated_at = v_now
    WHERE id = v_profile.id;
  ELSIF v_mode = 'ticket' THEN
    SELECT COALESCE(b.quantity, 0)::int INTO v_ticket_qty
    FROM public.player_bag_items b
    WHERE b.user_id = v_user_id AND b.item_key = 'hero_recruit_ticket'
    FOR UPDATE;
    IF COALESCE(v_ticket_qty, 0) < 1 THEN
      RAISE EXCEPTION 'INSUFFICIENT_TICKETS:You need at least 1 Hero Recruit Ticket';
    END IF;
    UPDATE public.player_bag_items
    SET quantity = quantity - 1,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = 'hero_recruit_ticket';
  ELSE
    IF COALESCE(v_profile.bullion, 0) < 300 THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:Need 300 Bullion for Hero Summon';
    END IF;
    UPDATE public.player_profiles
    SET bullion = bullion - 300,
        updated_at = v_now
    WHERE id = v_profile.id;
  END IF;

  -- Deterministic pseudo-random roll in [0, 9999]
  v_roll := abs(hashtext(
    v_user_id::text || '|' || clock_timestamp()::text || '|' || COALESCE(p_idempotency_key::text, '')
  )) % 10000;

  SELECT COUNT(*)::int INTO v_hero_count FROM public.hero_configs;
  SELECT COUNT(*)::int INTO v_unlocked_count
  FROM public.player_heroes
  WHERE user_id = v_user_id AND is_unlocked = true;

  -- Pick a target hero (preferring locked heroes on bullion/ticket rolls)
  IF v_unlocked_count < v_hero_count AND ((v_roll % 100) < 65 OR v_mode = 'bullion') THEN
    SELECT c.* INTO v_picked_hero
    FROM public.hero_configs c
    JOIN public.player_heroes h ON h.hero_key = c.hero_key AND h.user_id = v_user_id
    WHERE h.is_unlocked = false
    ORDER BY ((abs(hashtext(c.hero_key || clock_timestamp()::text)) % 1000)) ASC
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
    WHEN 'bullion' THEN 40
    WHEN 'ticket' THEN 25
    ELSE 15
  END;
  IF v_unlocked_count <= 2 THEN
    v_unlock_chance := v_unlock_chance + 25;
  END IF;

  IF NOT v_player_hero.is_unlocked AND ((v_roll % 100) < v_unlock_chance) THEN
    v_unlocked_new := true;
    v_hero_shards_granted := 3;
    UPDATE public.player_heroes
    SET is_unlocked = true,
        shards = shards + v_hero_shards_granted,
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
  ELSE
    v_hero_shards_granted := CASE v_mode
      WHEN 'bullion' THEN 8 + (v_roll % 5)
      WHEN 'ticket' THEN 5 + (v_roll % 4)
      ELSE 3 + (v_roll % 3)
    END;
    UPDATE public.player_heroes
    SET shards = shards + v_hero_shards_granted,
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_picked_hero.hero_key;
  END IF;

  v_generic_shards_granted := CASE v_mode
    WHEN 'bullion' THEN 4
    WHEN 'ticket' THEN 2
    ELSE 1
  END;
  v_small_books_granted := CASE v_mode
    WHEN 'bullion' THEN 3
    WHEN 'ticket' THEN 2
    ELSE 1
  END;
  v_large_books_granted := CASE WHEN v_mode = 'bullion' THEN 1 ELSE 0 END;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES
    (v_user_id, 'hero_shard_generic', v_generic_shards_granted, v_now),
    (v_user_id, 'hero_xp_book_small', v_small_books_granted, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  IF v_large_books_granted > 0 THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (v_user_id, 'hero_xp_book_large', v_large_books_granted, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET
      quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
      updated_at = v_now;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'summon_result', jsonb_build_object(
      'mode', v_mode,
      'hero_key', v_picked_hero.hero_key,
      'hero_name_ar', v_picked_hero.name_ar,
      'hero_name_en', v_picked_hero.name_en,
      'unlocked_new_hero', v_unlocked_new,
      'hero_shards_granted', v_hero_shards_granted,
      'generic_shards_granted', v_generic_shards_granted,
      'xp_books_small_granted', v_small_books_granted,
      'xp_books_large_granted', v_large_books_granted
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

-- 5. Update claim_daily_vip_chest to also grant Hero Recruit Ticket & Generic Shards
CREATE OR REPLACE FUNCTION public.claim_daily_vip_chest(
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile_json jsonb;
  v_last_chest date;
  v_vip_level int := 1;
  v_cfg public.vip_tier_configs%ROWTYPE;
  v_tickets_granted int := 1;
  v_shards_granted int := 0;
  v_updated jsonb;
  v_tiers jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_last_chest := NULLIF(v_profile_json->>'vip_last_chest_claim_date', '')::date;
  IF v_last_chest = v_today THEN
    RAISE EXCEPTION 'VIP_CHEST_ALREADY_CLAIMED:Daily VIP chest already claimed today';
  END IF;

  v_vip_level := GREATEST(1, LEAST(15, COALESCE(NULLIF(v_profile_json->>'vip_level', '')::int, 1)));
  SELECT * INTO v_cfg FROM public.vip_tier_configs WHERE vip_level = v_vip_level;

  v_tickets_granted := CASE WHEN v_vip_level >= 10 THEN 3 WHEN v_vip_level >= 5 THEN 2 ELSE 1 END;
  v_shards_granted := CASE WHEN v_vip_level >= 8 THEN 3 WHEN v_vip_level >= 3 THEN 1 ELSE 0 END;

  UPDATE public.player_profiles
  SET
    cash = cash + v_cfg.daily_chest_cash,
    bullion = bullion + v_cfg.daily_chest_bullion,
    vip_last_chest_claim_date = v_today,
    updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES
    (v_user_id, v_cfg.daily_chest_speedup_key, v_cfg.daily_chest_speedup_qty, v_now),
    (v_user_id, 'hero_recruit_ticket', v_tickets_granted, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  IF v_shards_granted > 0 THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (v_user_id, 'hero_shard_generic', v_shards_granted, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET
      quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
      updated_at = v_now;
  END IF;

  SELECT to_jsonb(p) INTO v_updated
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers FROM public.vip_tier_configs t;

  v_result := jsonb_build_object(
    'success', true,
    'cash_granted', v_cfg.daily_chest_cash,
    'bullion_granted', v_cfg.daily_chest_bullion,
    'speedup_item_key', v_cfg.daily_chest_speedup_key,
    'speedup_qty', v_cfg.daily_chest_speedup_qty,
    'hero_tickets_granted', v_tickets_granted,
    'hero_shards_granted', v_shards_granted,
    'profile', v_updated,
    'tiers', v_tiers,
    'can_claim_daily_login', COALESCE(NULLIF(v_updated->>'vip_last_daily_claim_date', '')::date < v_today, true),
    'can_claim_daily_chest', false,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_daily_vip_chest', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 6. Rebel Victory Bonus Drop Trigger (Hero Recruit Tickets + Large XP Books on Lv.8+ / Lv.12+ Rebels)
CREATE OR REPLACE FUNCTION public._trg_rebel_victory_hero_drops()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_rebel_lvl int := 1;
  v_tickets int := 0;
  v_large_books int := 0;
  v_rewards jsonb;
BEGIN
  IF NEW.report_type = 'rebel' AND NEW.outcome = 'victory' AND NEW.user_id IS NOT NULL THEN
    v_rebel_lvl := COALESCE(NULLIF(NEW.details->'rebel_rewards'->>'rebel_level', '')::int, 1);
    v_tickets := CASE WHEN v_rebel_lvl >= 15 THEN 2 WHEN v_rebel_lvl >= 8 THEN 1 ELSE 0 END;
    v_large_books := CASE WHEN v_rebel_lvl >= 12 THEN 1 ELSE 0 END;

    IF v_tickets > 0 THEN
      INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
      VALUES (NEW.user_id, 'hero_recruit_ticket', v_tickets, v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE SET
        quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
        updated_at = v_now;
    END IF;

    IF v_large_books > 0 THEN
      INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
      VALUES (NEW.user_id, 'hero_xp_book_large', v_large_books, v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE SET
        quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
        updated_at = v_now;
    END IF;

    IF v_tickets > 0 OR v_large_books > 0 THEN
      v_rewards := COALESCE(NEW.details->'rebel_rewards', '{}'::jsonb) || jsonb_build_object(
        'hero_recruit_ticket', v_tickets,
        'hero_xp_book_large', v_large_books
      );
      NEW.details := COALESCE(NEW.details, '{}'::jsonb) || jsonb_build_object('rebel_rewards', v_rewards);
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_rebel_victory_hero_drops ON public.battle_reports;
CREATE TRIGGER trg_rebel_victory_hero_drops
  BEFORE INSERT ON public.battle_reports
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_rebel_victory_hero_drops();
