-- =============================================================================
-- KOM 2 - Step 6.40: Master Update
--   1. Admin Auth Helper (is_kom_admin)
--   2. System Mail & Inbox Folders (player_system_mails)
--   3. Castle Buff Items & activate_castle_buff (item-first, Bullion fallback)
--   4. Gear 4 Loadouts (dev/war/research/gather) + 4 Rebel Crafting Materials
--   5. 5 New Legendary/Mythic Heroes (21 Total) + War Pass Exclusive Hero
--   6. Alliance Rallies (5/10/15/20m prep, 10 max, cancel, chat broadcast)
--   7. Top-Up Wallet (Vodafone Cash / InstaPay / PayPal) + Dynamic Bundle Store
--   8. 30-Tier War Pass Season (Free + Elite tracks + Missions + Instant Hero)
--   9. Comprehensive Admin RPCs for standalone kom_admin_app (iPhone 15 IPA)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Admin Auth Helper
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_kom_admin(p_uid uuid DEFAULT auth.uid())
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ok boolean := false;
BEGIN
  IF p_uid IS NULL THEN
    RETURN false;
  END IF;

  IF to_regclass('public.admin_users') IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.admin_users
      WHERE user_id = p_uid AND COALESCE(is_active, true) = true
    ) INTO v_ok;
    IF v_ok THEN
      RETURN true;
    END IF;
  END IF;

  SELECT COALESCE(p.is_admin, false) INTO v_ok
  FROM public.player_profiles p
  WHERE p.id = p_uid OR p.user_id = p_uid
  LIMIT 1;

  RETURN COALESCE(v_ok, false);
END;
$$;

GRANT EXECUTE ON FUNCTION public.is_kom_admin(uuid) TO authenticated;

-- -----------------------------------------------------------------------------
-- 2. Extend player_profiles with Castle Buffs, Daily Rebel Loot, Wallet, Ban
-- -----------------------------------------------------------------------------
ALTER TABLE public.player_profiles
  ADD COLUMN IF NOT EXISTS march_size_boost_bps int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS march_size_boost_ends_at timestamptz,
  ADD COLUMN IF NOT EXISTS gather_boost_bps int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS gather_boost_ends_at timestamptz,
  ADD COLUMN IF NOT EXISTS production_boost_bps int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS production_boost_ends_at timestamptz,
  ADD COLUMN IF NOT EXISTS training_boost_bps int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS training_boost_ends_at timestamptz,
  ADD COLUMN IF NOT EXISTS research_boost_bps int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS research_boost_ends_at timestamptz,
  ADD COLUMN IF NOT EXISTS daily_rebel_rally_loots int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS daily_rebel_rally_reset_date date,
  ADD COLUMN IF NOT EXISTS topup_balance numeric(12,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS is_banned boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS ban_reason text;

-- -----------------------------------------------------------------------------
-- 3. System Mail Table & Inbox RPCs
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.player_system_mails (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  folder text NOT NULL DEFAULT 'system', -- 'system' | 'notifications'
  title_ar text NOT NULL,
  title_en text NOT NULL DEFAULT '',
  body_ar text NOT NULL,
  body_en text NOT NULL DEFAULT '',
  rewards_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  is_read boolean NOT NULL DEFAULT false,
  is_starred boolean NOT NULL DEFAULT false,
  rewards_claimed boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE INDEX IF NOT EXISTS idx_player_system_mails_user_created
  ON public.player_system_mails (user_id, created_at DESC);

ALTER TABLE public.player_system_mails ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'player_system_mails'
      AND policyname = 'player_system_mails_select_own'
  ) THEN
    CREATE POLICY player_system_mails_select_own
      ON public.player_system_mails
      FOR SELECT TO authenticated
      USING (user_id = auth.uid());
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.get_player_system_mails()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_rows jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT * FROM public.player_system_mails
    WHERE user_id = v_uid
    ORDER BY created_at DESC
    LIMIT 100
  ) m;
  RETURN jsonb_build_object('mails', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.mark_system_mail_read(
  p_mail_id uuid,
  p_toggle_star boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  IF p_toggle_star THEN
    UPDATE public.player_system_mails
    SET is_starred = NOT is_starred
    WHERE id = p_mail_id AND user_id = v_uid;
  ELSE
    UPDATE public.player_system_mails
    SET is_read = true
    WHERE id = p_mail_id AND user_id = v_uid;
  END IF;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_system_mail_rewards(p_mail_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_mail public.player_system_mails%ROWTYPE;
  v_now timestamptz := timezone('utc', now());
  v_cash bigint;
  v_food bigint;
  v_iron bigint;
  v_oil bigint;
  v_bullion int;
  v_topup numeric(12,2);
  v_items jsonb;
  v_k text;
  v_v int;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;

  SELECT * INTO v_mail
  FROM public.player_system_mails
  WHERE id = p_mail_id AND user_id = v_uid
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Mail not found'; END IF;
  IF v_mail.rewards_claimed THEN
    RETURN jsonb_build_object('ok', true, 'already_claimed', true);
  END IF;

  v_cash := COALESCE((v_mail.rewards_json->>'cash')::bigint, 0);
  v_food := COALESCE((v_mail.rewards_json->>'food')::bigint, 0);
  v_iron := COALESCE((v_mail.rewards_json->>'iron')::bigint, 0);
  v_oil := COALESCE((v_mail.rewards_json->>'oil')::bigint, 0);
  v_bullion := COALESCE((v_mail.rewards_json->>'bullion')::int, 0);
  v_topup := COALESCE((v_mail.rewards_json->>'topup_balance')::numeric, 0);

  IF v_cash > 0 OR v_food > 0 OR v_iron > 0 OR v_oil > 0 OR v_bullion > 0 OR v_topup > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash + v_cash,
        food = food + v_food,
        iron = iron + v_iron,
        oil = oil + v_oil,
        bullion = bullion + v_bullion,
        topup_balance = topup_balance + v_topup,
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid;
  END IF;

  v_items := COALESCE(v_mail.rewards_json->'items', '{}'::jsonb);
  FOR v_k, v_v IN
    SELECT key, GREATEST(0, COALESCE(value::int, 0))
    FROM jsonb_each_text(v_items)
  LOOP
    IF v_v > 0 THEN
      INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
      VALUES (v_uid, v_k, v_v, v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE
      SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
          updated_at = v_now;
    END IF;
  END LOOP;

  UPDATE public.player_system_mails
  SET rewards_claimed = true, is_read = true
  WHERE id = p_mail_id;

  RETURN jsonb_build_object('ok', true, 'claimed', v_mail.rewards_json);
END;
$$;

CREATE OR REPLACE FUNCTION public.mark_all_system_mails_read()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  UPDATE public.player_system_mails
  SET is_read = true
  WHERE user_id = v_uid AND is_read = false;
  RETURN jsonb_build_object('ok', true);
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_player_system_mails() TO authenticated;
GRANT EXECUTE ON FUNCTION public.mark_system_mail_read(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_system_mail_rewards(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mark_all_system_mails_read() TO authenticated;

-- -----------------------------------------------------------------------------
-- 4. Seed 4 Gear Crafting Materials & Castle Buff Items into bag_item_catalog
-- -----------------------------------------------------------------------------
ALTER TABLE public.bag_item_catalog
  DROP CONSTRAINT IF EXISTS bag_item_catalog_category_check;

ALTER TABLE public.bag_item_catalog
  ADD CONSTRAINT bag_item_catalog_category_check
  CHECK (category IN (
    'speedup', 'resource', 'shield', 'hero', 'crystal', 'vip',
    'special', 'combat', 'utility', 'materials', 'buffs'
  ));

INSERT INTO public.bag_item_catalog (
  item_key, category, rarity, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, is_usable, sort_order
)
VALUES
  ('gear_mat_titanium', 'materials', 'rare', 'سبائك التيتانيوم', 'Titanium Alloy',
   'مادة تصنيع عسكرية تسقط من حشود معسكرات المتمردين لتطوير العتاد.',
   'Military crafting alloy dropped from Rebel Camp rallies.',
   'gear_material', 1, false, 601),
  ('gear_mat_blueprint', 'materials', 'rare', 'مخططات تكتيكية', 'Tactical Blueprint',
   'مخططات هندسية متقدمة لتطوير عتاد الحرب والأبحاث.',
   'Advanced engineering blueprints for crafting and upgrading gear.',
   'gear_material', 1, false, 602),
  ('gear_mat_microchip', 'materials', 'epic', 'شرائح إلكترونية', 'Microchip Array',
   'شرائح ذكية عالية الدقة لترقية عتاد التطوير والأبحاث والجمع.',
   'Precision microchips for upgrading executive and research gear.',
   'gear_material', 1, false, 603),
  ('gear_mat_power_core', 'materials', 'epic', 'نواة طاقة عسكرية', 'Military Power Core',
   'نواة طاقة نادرة لترقية العتاد إلى أعلى المستويات الأسطورية.',
   'Rare power core for upgrading high-tier war gear.',
   'gear_material', 1, false, 604),
  ('recall_all_marches', 'buffs', 'epic', 'إسترجاع جميع القوات', 'Recall All Forces',
   'يعيد جميع حملاتك النشطة على الخريطة إلى المدينة فوراً.',
   'Instantly recalls all your active marches back to the city.',
   'recall_all_marches', 1, true, 701),
  ('march_size_25_1h', 'buffs', 'rare', 'توسعة القوات +25% (1س)', 'March Size +25% (1h)',
   'يرفع الحد الأقصى لحجم القوات في جميع الحملات بنسبة 25% لمدة ساعة.',
   'Increases maximum march capacity by 25% for 1 hour.',
   'march_size_25_hours', 1, true, 702),
  ('march_size_25_4h', 'buffs', 'epic', 'توسعة القوات +25% (4س)', 'March Size +25% (4h)',
   'يرفع الحد الأقصى لحجم القوات في جميع الحملات بنسبة 25% لمدة 4 ساعات.',
   'Increases maximum march capacity by 25% for 4 hours.',
   'march_size_25_hours', 4, true, 703),
  ('gather_boost_50_8h', 'buffs', 'rare', 'تسريع الجمع +50% (8س)', 'Gather Speed +50% (8h)',
   'يزيد سرعة جمع الموارد من الخريطة بنسبة 50% لمدة 8 ساعات.',
   'Increases world map resource gathering speed by 50% for 8 hours.',
   'gather_boost_50_hours', 8, true, 704),
  ('gather_boost_50_24h', 'buffs', 'epic', 'تسريع الجمع +50% (24س)', 'Gather Speed +50% (24h)',
   'يزيد سرعة جمع الموارد من الخريطة بنسبة 50% لمدة 24 ساعة.',
   'Increases world map resource gathering speed by 50% for 24 hours.',
   'gather_boost_50_hours', 24, true, 705),
  ('production_boost_50_24h', 'buffs', 'rare', 'تسريع الإنتاج +50% (24س)', 'Production +50% (24h)',
   'يرفع إنتاج جميع موارد المدينة بنسبة 50% لمدة 24 ساعة.',
   'Increases city resource production by 50% for 24 hours.',
   'production_boost_50_hours', 24, true, 706),
  ('training_boost_25_4h', 'buffs', 'rare', 'تسريع التدريب +25% (4س)', 'Training Speed +25% (4h)',
   'يزيد سرعة تجنيد القوات في الثكنات بنسبة 25% لمدة 4 ساعات.',
   'Increases troop training speed by 25% for 4 hours.',
   'training_boost_25_hours', 4, true, 707),
  ('research_boost_25_4h', 'buffs', 'rare', 'سرعة الأبحاث +25% (4س)', 'Research Speed +25% (4h)',
   'يزيد سرعة بحوث التقنيات في مركز الأبحاث بنسبة 25% لمدة 4 ساعات.',
   'Increases science research speed by 25% for 4 hours.',
   'research_boost_25_hours', 4, true, 708)
ON CONFLICT (item_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  description_ar = EXCLUDED.description_ar,
  description_en = EXCLUDED.description_en,
  effect_type = EXCLUDED.effect_type,
  effect_value = EXCLUDED.effect_value,
  is_usable = EXCLUDED.is_usable;

-- -----------------------------------------------------------------------------
-- 5. Unified Castle Buff Activation RPC (Item-First, Bullion Fallback)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.activate_castle_buff(
  p_buff_key text,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_key text := lower(trim(COALESCE(p_buff_key, '')));
  v_existing jsonb;
  v_owned int := 0;
  v_cost int := 0;
  v_hours int := 0;
  v_bps int := 0;
  v_used_bag boolean := false;
  v_ends timestamptz;
  v_bullion int := 0;
  v_result jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  IF p_idempotency_key IS NOT NULL THEN
    SELECT response INTO v_existing
    FROM public.mutation_idempotency_keys
    WHERE idempotency_key = p_idempotency_key AND user_id = v_uid;
    IF FOUND THEN RETURN v_existing; END IF;
  END IF;

  -- Map buff key -> (bullion_cost, duration_hours, bps)
  CASE v_key
    WHEN 'peace_shield_8h'         THEN v_cost := 250;  v_hours := 8;  v_bps := 0;
    WHEN 'peace_shield_24h'        THEN v_cost := 600;  v_hours := 24; v_bps := 0;
    WHEN 'peace_shield_72h'        THEN v_cost := 1500; v_hours := 72; v_bps := 0;
    WHEN 'anti_spy_8h'             THEN v_cost := 150;  v_hours := 8;  v_bps := 0;
    WHEN 'anti_spy_24h'            THEN v_cost := 350;  v_hours := 24; v_bps := 0;
    WHEN 'attack_boost_15_12h'     THEN v_cost := 200;  v_hours := 12; v_bps := 1500;
    WHEN 'attack_boost_25_24h'     THEN v_cost := 450;  v_hours := 24; v_bps := 2500;
    WHEN 'defense_boost_15_12h'    THEN v_cost := 200;  v_hours := 12; v_bps := 1500;
    WHEN 'defense_boost_25_24h'    THEN v_cost := 450;  v_hours := 24; v_bps := 2500;
    WHEN 'recall_all_marches'      THEN v_cost := 400;  v_hours := 0;  v_bps := 0;
    WHEN 'march_size_25_1h'        THEN v_cost := 300;  v_hours := 1;  v_bps := 2500;
    WHEN 'march_size_25_4h'        THEN v_cost := 900;  v_hours := 4;  v_bps := 2500;
    WHEN 'gather_boost_50_8h'      THEN v_cost := 150;  v_hours := 8;  v_bps := 5000;
    WHEN 'gather_boost_50_24h'     THEN v_cost := 350;  v_hours := 24; v_bps := 5000;
    WHEN 'production_boost_50_24h' THEN v_cost := 200;  v_hours := 24; v_bps := 5000;
    WHEN 'training_boost_25_4h'    THEN v_cost := 250;  v_hours := 4;  v_bps := 2500;
    WHEN 'research_boost_25_4h'    THEN v_cost := 250;  v_hours := 4;  v_bps := 2500;
    ELSE RAISE EXCEPTION 'INVALID_BUFF_KEY:%', v_key;
  END CASE;

  SELECT quantity INTO v_owned
  FROM public.player_bag_items
  WHERE user_id = v_uid AND item_key = v_key
  FOR UPDATE;

  IF COALESCE(v_owned, 0) >= 1 THEN
    v_used_bag := true;
    IF v_owned = 1 THEN
      DELETE FROM public.player_bag_items WHERE user_id = v_uid AND item_key = v_key;
    ELSE
      UPDATE public.player_bag_items SET quantity = quantity - 1, updated_at = v_now
      WHERE user_id = v_uid AND item_key = v_key;
    END IF;
  ELSE
    SELECT COALESCE(bullion, 0) INTO v_bullion
    FROM public.player_profiles
    WHERE id = v_uid OR user_id = v_uid
    LIMIT 1 FOR UPDATE;

    IF v_bullion < v_cost THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:Need % bullion', v_cost;
    END IF;

    UPDATE public.player_profiles
    SET bullion = bullion - v_cost, updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid;
  END IF;

  v_ends := v_now + make_interval(hours => v_hours);

  IF v_key LIKE 'peace_shield_%' THEN
    UPDATE public.player_profiles
    SET shield_ends_at = GREATEST(COALESCE(shield_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING shield_ends_at INTO v_ends;
    UPDATE public.world_map_tiles
    SET shield_ends_at = v_ends, updated_at = v_now
    WHERE owner_user_id = v_uid AND tile_type = 'player_hq';
  ELSIF v_key LIKE 'anti_spy_%' THEN
    UPDATE public.player_profiles
    SET anti_spy_ends_at = GREATEST(COALESCE(anti_spy_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING anti_spy_ends_at INTO v_ends;
  ELSIF v_key LIKE 'attack_boost_%' THEN
    UPDATE public.player_profiles
    SET attack_boost_bps = GREATEST(v_bps, CASE WHEN COALESCE(attack_boost_ends_at, v_now) > v_now THEN COALESCE(attack_boost_bps, 0) ELSE 0 END),
        attack_boost_ends_at = GREATEST(COALESCE(attack_boost_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING attack_boost_ends_at INTO v_ends;
  ELSIF v_key LIKE 'defense_boost_%' THEN
    UPDATE public.player_profiles
    SET defense_boost_bps = GREATEST(v_bps, CASE WHEN COALESCE(defense_boost_ends_at, v_now) > v_now THEN COALESCE(defense_boost_bps, 0) ELSE 0 END),
        defense_boost_ends_at = GREATEST(COALESCE(defense_boost_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING defense_boost_ends_at INTO v_ends;
  ELSIF v_key LIKE 'march_size_%' THEN
    UPDATE public.player_profiles
    SET march_size_boost_bps = v_bps,
        march_size_boost_ends_at = GREATEST(COALESCE(march_size_boost_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING march_size_boost_ends_at INTO v_ends;
  ELSIF v_key LIKE 'gather_boost_%' THEN
    UPDATE public.player_profiles
    SET gather_boost_bps = v_bps,
        gather_boost_ends_at = GREATEST(COALESCE(gather_boost_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING gather_boost_ends_at INTO v_ends;
  ELSIF v_key LIKE 'production_boost_%' THEN
    UPDATE public.player_profiles
    SET production_boost_bps = v_bps,
        production_boost_ends_at = GREATEST(COALESCE(production_boost_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING production_boost_ends_at INTO v_ends;
  ELSIF v_key LIKE 'training_boost_%' THEN
    UPDATE public.player_profiles
    SET training_boost_bps = v_bps,
        training_boost_ends_at = GREATEST(COALESCE(training_boost_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING training_boost_ends_at INTO v_ends;
  ELSIF v_key LIKE 'research_boost_%' THEN
    UPDATE public.player_profiles
    SET research_boost_bps = v_bps,
        research_boost_ends_at = GREATEST(COALESCE(research_boost_ends_at, v_now), v_now) + make_interval(hours => v_hours),
        updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid
    RETURNING research_boost_ends_at INTO v_ends;
  ELSIF v_key = 'recall_all_marches' THEN
    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + interval '3 seconds',
        gathering_ends_at = NULL,
        updated_at = v_now
    WHERE owner_user_id = v_uid
      AND status IN ('marching', 'gathering', 'camping');
    v_ends := v_now;
  END IF;

  v_result := jsonb_build_object(
    'ok', true,
    'buff_key', v_key,
    'used_bag_item', v_used_bag,
    'bullion_spent', CASE WHEN v_used_bag THEN 0 ELSE v_cost END,
    'ends_at', v_ends
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_uid, 'activate_castle_buff', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.activate_castle_buff(text, uuid) TO authenticated;

-- -----------------------------------------------------------------------------
-- 6. Gear 4 Loadouts (dev/war/research/gather) + Material Upgrade & Rebel Drops
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.roll_rebel_camp_gear_materials(
  p_user_id uuid,
  p_camp_level int,
  p_is_rally boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_loots int := 0;
  v_reset date;
  v_mats text[] := ARRAY['gear_mat_titanium', 'gear_mat_blueprint', 'gear_mat_microchip', 'gear_mat_power_core'];
  v_mat1 text;
  v_mat2 text;
  v_qty int := GREATEST(1, LEAST(5, (COALESCE(p_camp_level, 1) + 4) / 5));
  v_drops jsonb := '{}'::jsonb;
BEGIN
  SELECT COALESCE(daily_rebel_rally_loots, 0), daily_rebel_rally_reset_date
  INTO v_loots, v_reset
  FROM public.player_profiles
  WHERE id = p_user_id OR user_id = p_user_id
  LIMIT 1 FOR UPDATE;

  IF v_reset IS DISTINCT FROM v_today THEN
    v_loots := 0;
  END IF;

  IF p_is_rally THEN
    IF v_loots >= 5 THEN
      RETURN jsonb_build_object('drops', '{}'::jsonb, 'daily_used', v_loots, 'daily_cap', 5, 'capped', true);
    END IF;
    v_loots := v_loots + 1;
    UPDATE public.player_profiles
    SET daily_rebel_rally_loots = v_loots,
        daily_rebel_rally_reset_date = v_today
    WHERE id = p_user_id OR user_id = p_user_id;

    -- 85% drop 1st material, 45% drop 2nd material
    IF random() <= 0.85 THEN
      v_mat1 := v_mats[1 + floor(random() * 4)::int];
      v_drops := v_drops || jsonb_build_object(v_mat1, v_qty);
      INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
      VALUES (p_user_id, v_mat1, v_qty, v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE
      SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;
    END IF;
    IF random() <= 0.45 THEN
      v_mat2 := v_mats[1 + floor(random() * 4)::int];
      v_drops := v_drops || jsonb_build_object(
        v_mat2, COALESCE((v_drops->>v_mat2)::int, 0) + GREATEST(1, v_qty - 1)
      );
      INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
      VALUES (p_user_id, v_mat2, GREATEST(1, v_qty - 1), v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE
      SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;
    END IF;
    RETURN jsonb_build_object('drops', v_drops, 'daily_used', v_loots, 'daily_cap', 5, 'capped', false);
  ELSE
    -- Solo attack: 20% chance for 1 material
    IF random() <= 0.20 THEN
      v_mat1 := v_mats[1 + floor(random() * 4)::int];
      v_drops := jsonb_build_object(v_mat1, 1);
      INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
      VALUES (p_user_id, v_mat1, 1, v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE
      SET quantity = public.player_bag_items.quantity + 1, updated_at = v_now;
    END IF;
    RETURN jsonb_build_object('drops', v_drops, 'daily_used', v_loots, 'daily_cap', 5, 'capped', false);
  END IF;
END;
$$;

-- Upgrade gear with Cash + 2 Required Crafting Materials per slot
CREATE OR REPLACE FUNCTION public.upgrade_executive_gear(
  p_slot text,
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
  v_existing_response jsonb;
  v_profile public.player_profiles%ROWTYPE;
  v_gear public.player_gear%ROWTYPE;
  v_current_stats record;
  v_next_stats record;
  v_cost int;
  v_new_level int;
  v_new_power bigint;
  v_mat1 text;
  v_mat2 text;
  v_mat_qty int;
  v_owned1 int := 0;
  v_owned2 int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;

  SELECT m.response INTO v_existing_response
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_response; END IF;

  SELECT * INTO v_profile FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  PERFORM public._ensure_all_16_gear_slots_locked(v_user_id);

  -- Auto-initialize research & gather slots on demand if missing
  IF NOT EXISTS (SELECT 1 FROM public.player_gear WHERE user_id = v_user_id AND slot = p_slot) THEN
    IF p_slot LIKE 'research_%' OR p_slot LIKE 'gather_%' THEN
      INSERT INTO public.player_gear (user_id, slot, loadout_type, level, rarity, is_equipped)
      VALUES (
        v_user_id,
        p_slot,
        CASE WHEN p_slot LIKE 'research_%' THEN 'research' ELSE 'gather' END,
        1,
        'common',
        true
      )
      ON CONFLICT (user_id, slot) DO NOTHING;
    END IF;
  END IF;

  SELECT * INTO v_gear
  FROM public.player_gear
  WHERE user_id = v_user_id AND slot = p_slot
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Gear slot not initialized: %', p_slot; END IF;
  IF v_gear.level >= 30 THEN RAISE EXCEPTION 'Gear slot already at max level 30'; END IF;

  -- Determine the 2 required materials for this gear slot
  IF p_slot LIKE 'war_%' THEN
    v_mat1 := 'gear_mat_titanium';
    v_mat2 := 'gear_mat_power_core';
  ELSIF p_slot LIKE 'research_%' THEN
    v_mat1 := 'gear_mat_blueprint';
    v_mat2 := 'gear_mat_microchip';
  ELSIF p_slot LIKE 'gather_%' THEN
    v_mat1 := 'gear_mat_titanium';
    v_mat2 := 'gear_mat_microchip';
  ELSE
    v_mat1 := 'gear_mat_blueprint';
    v_mat2 := 'gear_mat_titanium';
  END IF;

  v_mat_qty := GREATEST(1, LEAST(20, (v_gear.level + 1) / 2));

  SELECT COALESCE(quantity, 0) INTO v_owned1
  FROM public.player_bag_items WHERE user_id = v_user_id AND item_key = v_mat1 FOR UPDATE;
  SELECT COALESCE(quantity, 0) INTO v_owned2
  FROM public.player_bag_items WHERE user_id = v_user_id AND item_key = v_mat2 FOR UPDATE;

  IF COALESCE(v_owned1, 0) < v_mat_qty OR COALESCE(v_owned2, 0) < v_mat_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_GEAR_MATERIALS:Need % of % and %', v_mat_qty, v_mat1, v_mat2;
  END IF;

  SELECT * INTO v_current_stats FROM public.compute_gear_stats(p_slot, v_gear.level);
  v_cost := COALESCE(v_current_stats.next_upgrade_cost, 1500 * v_gear.level);
  IF COALESCE(v_profile.cash, 0) < v_cost THEN
    RAISE EXCEPTION 'Insufficient cash balance';
  END IF;

  v_new_level := v_gear.level + 1;
  SELECT * INTO v_next_stats FROM public.compute_gear_stats(p_slot, v_new_level);

  -- Deduct cash & 2 materials
  UPDATE public.player_profiles
  SET cash = cash - v_cost, updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_bag_items
  SET quantity = quantity - v_mat_qty, updated_at = v_now
  WHERE user_id = v_user_id AND item_key IN (v_mat1, v_mat2);
  DELETE FROM public.player_bag_items
  WHERE user_id = v_user_id AND item_key IN (v_mat1, v_mat2) AND quantity <= 0;

  UPDATE public.player_gear
  SET level = v_new_level,
      loadout_type = CASE
        WHEN p_slot LIKE 'research_%' THEN 'research'
        WHEN p_slot LIKE 'gather_%' THEN 'gather'
        ELSE v_next_stats.loadout_type
      END,
      rarity = v_next_stats.rarity,
      build_speed_bonus_bps = v_next_stats.build_speed_bonus_bps,
      cost_reduction_bps = v_next_stats.cost_reduction_bps,
      profit_bonus_bps = v_next_stats.profit_bonus_bps,
      research_speed_bps = CASE WHEN p_slot LIKE 'research_%' THEN v_new_level * 120 ELSE v_next_stats.research_speed_bps END,
      gather_speed_bps = CASE WHEN p_slot LIKE 'gather_%' THEN v_new_level * 150 ELSE v_next_stats.gather_speed_bps END,
      attack_bonus_bps = v_next_stats.attack_bonus_bps,
      defense_bonus_bps = v_next_stats.defense_bonus_bps,
      vitality_bonus_bps = v_next_stats.vitality_bonus_bps,
      speed_bonus_bps = v_next_stats.speed_bonus_bps,
      evasion_bonus_bps = v_next_stats.evasion_bonus_bps,
      power_bonus = v_next_stats.power_bonus,
      updated_at = v_now
  WHERE id = v_gear.id;

  v_new_power := public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'slot', p_slot,
    'new_level', v_new_level,
    'rarity', v_next_stats.rarity,
    'cash_spent', v_cost,
    'materials_spent', jsonb_build_object(v_mat1, v_mat_qty, v_mat2, v_mat_qty),
    'power_score', v_new_power
  );

  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'upgrade_executive_gear', v_result)
  ON CONFLICT (idempotency_key) DO NOTHING;

  RETURN v_result;
END;
$$;

-- -----------------------------------------------------------------------------
-- 7. Alliance Rally Cancel RPC
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.cancel_world_rally(p_rally_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_rally public.world_rallies%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  SELECT * INTO v_rally FROM public.world_rallies WHERE id = p_rally_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Rally not found'; END IF;
  IF v_rally.leader_user_id <> v_uid THEN RAISE EXCEPTION 'Only rally leader can cancel'; END IF;
  IF v_rally.status <> 'preparing' THEN RAISE EXCEPTION 'Rally already departed'; END IF;

  UPDATE public.world_rallies
  SET status = 'cancelled', updated_at = timezone('utc', now())
  WHERE id = p_rally_id;

  RETURN jsonb_build_object('ok', true, 'rally_id', p_rally_id);
END;
$$;

GRANT EXECUTE ON FUNCTION public.cancel_world_rally(uuid) TO authenticated;

-- -----------------------------------------------------------------------------
-- 8. Top-Up Wallet, Payment Settings (Vodafone Cash / InstaPay / PayPal), Bundles
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.app_payment_settings (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  vodafone_cash_number text NOT NULL DEFAULT '01000000000',
  instapay_link text NOT NULL DEFAULT 'instapay@kom',
  paypal_email text NOT NULL DEFAULT 'payments@komgame.com',
  currency_label text NOT NULL DEFAULT 'USD',
  war_pass_price numeric(12,2) NOT NULL DEFAULT 10.00,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

INSERT INTO public.app_payment_settings (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.topup_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  player_name text NOT NULL DEFAULT '',
  method text NOT NULL, -- 'vodafone_cash' | 'instapay' | 'paypal'
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  sender_ref text NOT NULL,
  notes text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'pending', -- 'pending' | 'approved' | 'rejected'
  admin_note text NOT NULL DEFAULT '',
  reviewed_by uuid,
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE TABLE IF NOT EXISTS public.store_bundles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title_ar text NOT NULL,
  title_en text NOT NULL DEFAULT '',
  description_ar text NOT NULL DEFAULT '',
  price_topup numeric(12,2) NOT NULL CHECK (price_topup > 0),
  value_pct int NOT NULL DEFAULT 300,
  badge_text text NOT NULL DEFAULT 'عرض مميز',
  purchase_limit_type text NOT NULL DEFAULT 'unlimited', -- 'once' | 'daily' | 'weekly' | 'unlimited'
  rewards_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  is_active boolean NOT NULL DEFAULT true,
  sort_order int NOT NULL DEFAULT 10,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE TABLE IF NOT EXISTS public.store_bundle_purchases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  bundle_id uuid NOT NULL REFERENCES public.store_bundles(id) ON DELETE CASCADE,
  price_paid numeric(12,2) NOT NULL,
  purchased_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

-- Seed 3 starter admin-editable bundles
INSERT INTO public.store_bundles (title_ar, title_en, description_ar, price_topup, value_pct, badge_text, purchase_limit_type, rewards_json, sort_order)
SELECT 'حزمة التسريعات الملكية', 'Royal Speedup Pack', 'مسرّعات ضخمة للبناء والتدريب والأبحاث + ذهب.', 5.00, 450, 'الأكثر طلباً', 'daily',
       '{"bullion": 500, "items": {"speedup_60m": 15, "speedup_3h": 6, "speedup_8h": 2}}'::jsonb, 1
WHERE NOT EXISTS (SELECT 1 FROM public.store_bundles);

INSERT INTO public.store_bundles (title_ar, title_en, description_ar, price_topup, value_pct, badge_text, purchase_limit_type, rewards_json, sort_order)
SELECT 'حزمة حدادة العتاد النخبوية', 'Elite Gear Forge Pack', 'كمية كبيرة من مواد العتاد الـ 4 لتطوير عتاد الحرب والأبحاث.', 10.00, 600, 'قيمة +600%', 'weekly',
       '{"bullion": 1200, "items": {"gear_mat_titanium": 25, "gear_mat_blueprint": 25, "gear_mat_microchip": 25, "gear_mat_power_core": 25}}'::jsonb, 2
WHERE (SELECT count(*) FROM public.store_bundles) < 2;

INSERT INTO public.store_bundles (title_ar, title_en, description_ar, price_topup, value_pct, badge_text, purchase_limit_type, rewards_json, sort_order)
SELECT 'حزمة دروع وتعزيزات القلعة', 'Castle Shields & Buffs Pack', 'دروع سلام ومضاد تجسس وتوسعة قوات جاهزة للحروب.', 7.00, 500, 'عرض حرب', 'daily',
       '{"bullion": 700, "items": {"peace_shield_24h": 4, "anti_spy_24h": 4, "march_size_25_4h": 3, "gather_boost_50_24h": 3}}'::jsonb, 3
WHERE (SELECT count(*) FROM public.store_bundles) < 3;

CREATE OR REPLACE FUNCTION public.get_store_and_wallet_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_bal numeric(12,2) := 0;
  v_settings jsonb;
  v_bundles jsonb;
  v_requests jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;

  SELECT COALESCE(topup_balance, 0) INTO v_bal
  FROM public.player_profiles WHERE id = v_uid OR user_id = v_uid LIMIT 1;

  SELECT to_jsonb(s) INTO v_settings FROM public.app_payment_settings s WHERE id = 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(b) ORDER BY b.sort_order ASC, b.created_at DESC), '[]'::jsonb)
  INTO v_bundles
  FROM public.store_bundles b
  WHERE b.is_active = true;

  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC), '[]'::jsonb)
  INTO v_requests
  FROM (
    SELECT * FROM public.topup_requests WHERE user_id = v_uid ORDER BY created_at DESC LIMIT 20
  ) r;

  RETURN jsonb_build_object(
    'topup_balance', v_bal,
    'payment_settings', COALESCE(v_settings, '{}'::jsonb),
    'bundles', v_bundles,
    'my_requests', v_requests
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.submit_topup_request(
  p_method text,
  p_amount numeric,
  p_sender_ref text,
  p_notes text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_name text := '';
  v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  IF p_method NOT IN ('vodafone_cash', 'instapay', 'paypal') THEN
    RAISE EXCEPTION 'Invalid payment method';
  END IF;
  IF COALESCE(p_amount, 0) <= 0 THEN RAISE EXCEPTION 'Amount must be positive'; END IF;
  IF length(trim(COALESCE(p_sender_ref, ''))) < 3 THEN
    RAISE EXCEPTION 'Sender reference is required';
  END IF;

  SELECT COALESCE(display_name, username, '') INTO v_name
  FROM public.player_profiles WHERE id = v_uid OR user_id = v_uid LIMIT 1;

  INSERT INTO public.topup_requests (user_id, player_name, method, amount, sender_ref, notes)
  VALUES (v_uid, v_name, p_method, p_amount, trim(p_sender_ref), COALESCE(p_notes, ''))
  RETURNING id INTO v_id;

  RETURN jsonb_build_object('ok', true, 'request_id', v_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.purchase_store_bundle(
  p_bundle_id uuid,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_existing jsonb;
  v_bundle public.store_bundles%ROWTYPE;
  v_bal numeric(12,2) := 0;
  v_prev_count int := 0;
  v_cash bigint; v_food bigint; v_iron bigint; v_oil bigint; v_bullion int;
  v_k text; v_v int;
  v_result jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  IF p_idempotency_key IS NOT NULL THEN
    SELECT response INTO v_existing FROM public.mutation_idempotency_keys
    WHERE idempotency_key = p_idempotency_key AND user_id = v_uid;
    IF FOUND THEN RETURN v_existing; END IF;
  END IF;

  SELECT * INTO v_bundle FROM public.store_bundles WHERE id = p_bundle_id AND is_active = true;
  IF NOT FOUND THEN RAISE EXCEPTION 'Bundle not available'; END IF;

  IF v_bundle.purchase_limit_type = 'once' THEN
    SELECT count(*) INTO v_prev_count FROM public.store_bundle_purchases
    WHERE user_id = v_uid AND bundle_id = p_bundle_id;
    IF v_prev_count >= 1 THEN RAISE EXCEPTION 'BUNDLE_LIMIT_REACHED:Already purchased'; END IF;
  ELSIF v_bundle.purchase_limit_type = 'daily' THEN
    SELECT count(*) INTO v_prev_count FROM public.store_bundle_purchases
    WHERE user_id = v_uid AND bundle_id = p_bundle_id
      AND purchased_at >= date_trunc('day', v_now);
    IF v_prev_count >= 1 THEN RAISE EXCEPTION 'BUNDLE_LIMIT_REACHED:Daily limit reached'; END IF;
  ELSIF v_bundle.purchase_limit_type = 'weekly' THEN
    SELECT count(*) INTO v_prev_count FROM public.store_bundle_purchases
    WHERE user_id = v_uid AND bundle_id = p_bundle_id
      AND purchased_at >= v_now - interval '7 days';
    IF v_prev_count >= 1 THEN RAISE EXCEPTION 'BUNDLE_LIMIT_REACHED:Weekly limit reached'; END IF;
  END IF;

  SELECT COALESCE(topup_balance, 0) INTO v_bal
  FROM public.player_profiles WHERE id = v_uid OR user_id = v_uid LIMIT 1 FOR UPDATE;
  IF v_bal < v_bundle.price_topup THEN
    RAISE EXCEPTION 'INSUFFICIENT_TOPUP_BALANCE:Need %', v_bundle.price_topup;
  END IF;

  v_cash := COALESCE((v_bundle.rewards_json->>'cash')::bigint, 0);
  v_food := COALESCE((v_bundle.rewards_json->>'food')::bigint, 0);
  v_iron := COALESCE((v_bundle.rewards_json->>'iron')::bigint, 0);
  v_oil := COALESCE((v_bundle.rewards_json->>'oil')::bigint, 0);
  v_bullion := COALESCE((v_bundle.rewards_json->>'bullion')::int, 0);

  UPDATE public.player_profiles
  SET topup_balance = topup_balance - v_bundle.price_topup,
      cash = cash + v_cash,
      food = food + v_food,
      iron = iron + v_iron,
      oil = oil + v_oil,
      bullion = bullion + v_bullion,
      updated_at = v_now
  WHERE id = v_uid OR user_id = v_uid;

  FOR v_k, v_v IN
    SELECT key, GREATEST(0, COALESCE(value::int, 0))
    FROM jsonb_each_text(COALESCE(v_bundle.rewards_json->'items', '{}'::jsonb))
  LOOP
    IF v_v > 0 THEN
      INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
      VALUES (v_uid, v_k, v_v, v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE
      SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;
    END IF;
  END LOOP;

  INSERT INTO public.store_bundle_purchases (user_id, bundle_id, price_paid, purchased_at)
  VALUES (v_uid, p_bundle_id, v_bundle.price_topup, v_now);

  v_result := jsonb_build_object(
    'ok', true,
    'bundle_id', p_bundle_id,
    'new_topup_balance', v_bal - v_bundle.price_topup
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_uid, 'purchase_store_bundle', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_store_and_wallet_state() TO authenticated;
GRANT EXECUTE ON FUNCTION public.submit_topup_request(text, numeric, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.purchase_store_bundle(uuid, uuid) TO authenticated;

-- -----------------------------------------------------------------------------
-- 9. 30-Tier War Pass System
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.war_pass_progress (
  user_id uuid NOT NULL,
  season_key text NOT NULL,
  is_elite boolean NOT NULL DEFAULT false,
  points int NOT NULL DEFAULT 0,
  claimed_free_tiers int[] NOT NULL DEFAULT ARRAY[]::int[],
  claimed_elite_tiers int[] NOT NULL DEFAULT ARRAY[]::int[],
  claimed_missions text[] NOT NULL DEFAULT ARRAY[]::text[],
  purchased_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (user_id, season_key)
);

CREATE OR REPLACE FUNCTION public.get_war_pass_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_season text := to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM');
  v_row public.war_pass_progress%ROWTYPE;
  v_price numeric(12,2) := 10.00;
  v_bal numeric(12,2) := 0;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;

  INSERT INTO public.war_pass_progress (user_id, season_key)
  VALUES (v_uid, v_season)
  ON CONFLICT (user_id, season_key) DO NOTHING;

  SELECT * INTO v_row FROM public.war_pass_progress
  WHERE user_id = v_uid AND season_key = v_season;

  SELECT COALESCE(war_pass_price, 10.00) INTO v_price FROM public.app_payment_settings WHERE id = 1;
  SELECT COALESCE(topup_balance, 0) INTO v_bal FROM public.player_profiles WHERE id = v_uid OR user_id = v_uid LIMIT 1;

  RETURN jsonb_build_object(
    'season_key', v_season,
    'is_elite', v_row.is_elite,
    'points', v_row.points,
    'current_tier', LEAST(30, 1 + (v_row.points / 100)),
    'claimed_free_tiers', to_jsonb(v_row.claimed_free_tiers),
    'claimed_elite_tiers', to_jsonb(v_row.claimed_elite_tiers),
    'claimed_missions', to_jsonb(v_row.claimed_missions),
    'war_pass_price', v_price,
    'topup_balance', v_bal
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.purchase_war_pass(p_idempotency_key uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_season text := to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM');
  v_price numeric(12,2) := 10.00;
  v_bal numeric(12,2) := 0;
  v_row public.war_pass_progress%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  SELECT COALESCE(war_pass_price, 10.00) INTO v_price FROM public.app_payment_settings WHERE id = 1;

  INSERT INTO public.war_pass_progress (user_id, season_key)
  VALUES (v_uid, v_season)
  ON CONFLICT (user_id, season_key) DO NOTHING;

  SELECT * INTO v_row FROM public.war_pass_progress
  WHERE user_id = v_uid AND season_key = v_season FOR UPDATE;

  IF v_row.is_elite THEN
    RETURN jsonb_build_object('ok', true, 'already_elite', true);
  END IF;

  SELECT COALESCE(topup_balance, 0) INTO v_bal
  FROM public.player_profiles WHERE id = v_uid OR user_id = v_uid LIMIT 1 FOR UPDATE;

  IF v_bal < v_price THEN
    RAISE EXCEPTION 'INSUFFICIENT_TOPUP_BALANCE:Need %', v_price;
  END IF;

  UPDATE public.player_profiles
  SET topup_balance = topup_balance - v_price, updated_at = v_now
  WHERE id = v_uid OR user_id = v_uid;

  UPDATE public.war_pass_progress
  SET is_elite = true, purchased_at = v_now, updated_at = v_now
  WHERE user_id = v_uid AND season_key = v_season;

  -- Immediately unlock the Mythic War Pass Exclusive Hero!
  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    INSERT INTO public.player_heroes (user_id, hero_key, level, stars, xp, shards, is_unlocked, updated_at)
    VALUES (v_uid, 'hero_warpass_sovereign', 10, 3, 0, 20, true, v_now)
    ON CONFLICT (user_id, hero_key) DO UPDATE
    SET is_unlocked = true,
        shards = public.player_heroes.shards + 30,
        updated_at = v_now;
  END IF;

  RETURN jsonb_build_object('ok', true, 'is_elite', true, 'hero_unlocked', 'hero_warpass_sovereign', 'new_topup_balance', v_bal - v_price);
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_war_pass_mission(p_mission_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_season text := to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM');
  v_day text := to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM-DD');
  v_claim_id text := p_mission_key || ':' || v_day;
  v_pts int := CASE
    WHEN p_mission_key LIKE 'weekly_%' THEN 250
    ELSE 100
  END;
  v_row public.war_pass_progress%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  INSERT INTO public.war_pass_progress (user_id, season_key)
  VALUES (v_uid, v_season)
  ON CONFLICT (user_id, season_key) DO NOTHING;

  SELECT * INTO v_row FROM public.war_pass_progress
  WHERE user_id = v_uid AND season_key = v_season FOR UPDATE;

  IF v_claim_id = ANY(v_row.claimed_missions) THEN
    RAISE EXCEPTION 'MISSION_ALREADY_CLAIMED';
  END IF;

  UPDATE public.war_pass_progress
  SET points = LEAST(3000, points + v_pts),
      claimed_missions = array_append(claimed_missions, v_claim_id),
      updated_at = v_now
  WHERE user_id = v_uid AND season_key = v_season
  RETURNING * INTO v_row;

  RETURN jsonb_build_object('ok', true, 'points', v_row.points, 'current_tier', LEAST(30, 1 + (v_row.points / 100)));
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_war_pass_tier(
  p_tier int,
  p_track text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_season text := to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM');
  v_row public.war_pass_progress%ROWTYPE;
  v_cur_tier int;
  v_mat text;
  v_qty int;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  IF p_tier < 1 OR p_tier > 30 THEN RAISE EXCEPTION 'Invalid tier'; END IF;

  SELECT * INTO v_row FROM public.war_pass_progress
  WHERE user_id = v_uid AND season_key = v_season FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'War pass not initialized'; END IF;

  v_cur_tier := LEAST(30, 1 + (v_row.points / 100));
  IF p_tier > v_cur_tier THEN RAISE EXCEPTION 'Tier not unlocked yet'; END IF;

  v_mat := (ARRAY['gear_mat_titanium','gear_mat_blueprint','gear_mat_microchip','gear_mat_power_core'])[1 + ((p_tier - 1) % 4)];

  IF p_track = 'elite' THEN
    IF NOT v_row.is_elite THEN RAISE EXCEPTION 'Elite War Pass required'; END IF;
    IF p_tier = ANY(v_row.claimed_elite_tiers) THEN RAISE EXCEPTION 'Already claimed'; END IF;

    v_qty := 3 + (p_tier / 3);
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (v_uid, v_mat, v_qty, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;

    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (v_uid, 'speedup_60m', 2 + (p_tier / 5), v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;

    UPDATE public.player_profiles
    SET bullion = bullion + (50 + p_tier * 15), updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid;

    UPDATE public.war_pass_progress
    SET claimed_elite_tiers = array_append(claimed_elite_tiers, p_tier), updated_at = v_now
    WHERE user_id = v_uid AND season_key = v_season;
  ELSE
    IF p_tier = ANY(v_row.claimed_free_tiers) THEN RAISE EXCEPTION 'Already claimed'; END IF;

    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (v_uid, 'speedup_15m', 2 + (p_tier / 6), v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;

    UPDATE public.player_profiles
    SET cash = cash + (50000::bigint * p_tier), updated_at = v_now
    WHERE id = v_uid OR user_id = v_uid;

    UPDATE public.war_pass_progress
    SET claimed_free_tiers = array_append(claimed_free_tiers, p_tier), updated_at = v_now
    WHERE user_id = v_uid AND season_key = v_season;
  END IF;

  RETURN jsonb_build_object('ok', true, 'tier', p_tier, 'track', p_track);
END;
$$;

CREATE OR REPLACE FUNCTION public.buy_war_pass_tier(p_tiers int DEFAULT 1)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_season text := to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM');
  v_t int := GREATEST(1, LEAST(10, COALESCE(p_tiers, 1)));
  v_cost int := v_t * 250;
  v_bullion int := 0;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  SELECT COALESCE(bullion, 0) INTO v_bullion FROM public.player_profiles WHERE id = v_uid OR user_id = v_uid LIMIT 1 FOR UPDATE;
  IF v_bullion < v_cost THEN RAISE EXCEPTION 'INSUFFICIENT_BULLION'; END IF;

  UPDATE public.player_profiles SET bullion = bullion - v_cost, updated_at = v_now WHERE id = v_uid OR user_id = v_uid;
  INSERT INTO public.war_pass_progress (user_id, season_key, points)
  VALUES (v_uid, v_season, LEAST(3000, v_t * 100))
  ON CONFLICT (user_id, season_key) DO UPDATE
  SET points = LEAST(3000, public.war_pass_progress.points + (v_t * 100)), updated_at = v_now;

  RETURN jsonb_build_object('ok', true, 'tiers_added', v_t, 'bullion_spent', v_cost);
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_war_pass_state() TO authenticated;
GRANT EXECUTE ON FUNCTION public.purchase_war_pass(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_war_pass_mission(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_war_pass_tier(int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.buy_war_pass_tier(int) TO authenticated;

-- -----------------------------------------------------------------------------
-- 10. Comprehensive Admin RPCs (for standalone kom_admin_app on iPhone 15)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_get_dashboard_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_players int;
  v_pending_topups int;
  v_active_bundles int;
  v_settings jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  SELECT count(*) INTO v_players FROM public.player_profiles;
  SELECT count(*) INTO v_pending_topups FROM public.topup_requests WHERE status = 'pending';
  SELECT count(*) INTO v_active_bundles FROM public.store_bundles WHERE is_active = true;
  SELECT to_jsonb(s) INTO v_settings FROM public.app_payment_settings s WHERE id = 1;
  RETURN jsonb_build_object(
    'total_players', v_players,
    'pending_topups', v_pending_topups,
    'active_bundles', v_active_bundles,
    'payment_settings', COALESCE(v_settings, '{}'::jsonb)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_topup_requests(p_status text DEFAULT 'all')
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rows jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT * FROM public.topup_requests
    WHERE p_status = 'all' OR status = p_status
    ORDER BY created_at DESC
    LIMIT 100
  ) r;
  RETURN jsonb_build_object('requests', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_review_topup_request(
  p_request_id uuid,
  p_approve boolean,
  p_admin_note text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_req public.topup_requests%ROWTYPE;
BEGIN
  IF NOT public.is_kom_admin(v_admin) THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;

  SELECT * INTO v_req FROM public.topup_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Request not found'; END IF;
  IF v_req.status <> 'pending' THEN RAISE EXCEPTION 'Request already reviewed'; END IF;

  UPDATE public.topup_requests
  SET status = CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END,
      admin_note = COALESCE(p_admin_note, ''),
      reviewed_by = v_admin,
      reviewed_at = v_now
  WHERE id = p_request_id;

  IF p_approve THEN
    UPDATE public.player_profiles
    SET topup_balance = topup_balance + v_req.amount, updated_at = v_now
    WHERE id = v_req.user_id OR user_id = v_req.user_id;

    INSERT INTO public.player_system_mails (user_id, folder, title_ar, body_ar)
    VALUES (
      v_req.user_id,
      'system',
      'تمت الموافقة على شحن الرصيد',
      'تمت إضافة مبلغ ' || v_req.amount::text || ' إلى رصيد الشحن الخاص بك بنجاح. يمكنك الآن شراء الحزم أو تفعيل الـ War Pass.'
    );
  ELSE
    INSERT INTO public.player_system_mails (user_id, folder, title_ar, body_ar)
    VALUES (
      v_req.user_id,
      'system',
      'تم رفض طلب الشحن',
      'تم رفض طلب الشحن بمبلغ ' || v_req.amount::text || '. السبب: ' || COALESCE(NULLIF(p_admin_note, ''), 'يرجى مراجعة بيانات التحويل.')
    );
  END IF;

  RETURN jsonb_build_object('ok', true, 'status', CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_payment_settings(
  p_vodafone text,
  p_instapay text,
  p_paypal text,
  p_currency text,
  p_war_pass_price numeric
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  UPDATE public.app_payment_settings
  SET vodafone_cash_number = COALESCE(NULLIF(trim(p_vodafone), ''), vodafone_cash_number),
      instapay_link = COALESCE(NULLIF(trim(p_instapay), ''), instapay_link),
      paypal_email = COALESCE(NULLIF(trim(p_paypal), ''), paypal_email),
      currency_label = COALESCE(NULLIF(trim(p_currency), ''), currency_label),
      war_pass_price = GREATEST(1, COALESCE(p_war_pass_price, war_pass_price)),
      updated_at = timezone('utc', now())
  WHERE id = 1;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_upsert_store_bundle(
  p_id uuid,
  p_title_ar text,
  p_title_en text,
  p_desc_ar text,
  p_price numeric,
  p_value_pct int,
  p_badge text,
  p_limit_type text,
  p_rewards jsonb,
  p_is_active boolean,
  p_sort_order int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id uuid;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  IF p_id IS NULL THEN
    INSERT INTO public.store_bundles (
      title_ar, title_en, description_ar, price_topup, value_pct,
      badge_text, purchase_limit_type, rewards_json, is_active, sort_order
    )
    VALUES (
      p_title_ar, COALESCE(p_title_en, ''), COALESCE(p_desc_ar, ''),
      GREATEST(0.5, p_price), GREATEST(100, COALESCE(p_value_pct, 300)),
      COALESCE(p_badge, 'عرض مميز'), COALESCE(p_limit_type, 'unlimited'),
      COALESCE(p_rewards, '{}'::jsonb), COALESCE(p_is_active, true), COALESCE(p_sort_order, 10)
    )
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.store_bundles
    SET title_ar = p_title_ar,
        title_en = COALESCE(p_title_en, title_en),
        description_ar = COALESCE(p_desc_ar, description_ar),
        price_topup = GREATEST(0.5, p_price),
        value_pct = GREATEST(100, COALESCE(p_value_pct, value_pct)),
        badge_text = COALESCE(p_badge, badge_text),
        purchase_limit_type = COALESCE(p_limit_type, purchase_limit_type),
        rewards_json = COALESCE(p_rewards, rewards_json),
        is_active = COALESCE(p_is_active, is_active),
        sort_order = COALESCE(p_sort_order, sort_order),
        updated_at = timezone('utc', now())
    WHERE id = p_id
    RETURNING id INTO v_id;
  END IF;
  RETURN jsonb_build_object('ok', true, 'id', v_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_delete_store_bundle(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  DELETE FROM public.store_bundles WHERE id = p_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_search_players(p_query text DEFAULT '')
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_q text := '%' || lower(trim(COALESCE(p_query, ''))) || '%';
  v_rows jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', COALESCE(p.user_id, p.id),
    'display_name', COALESCE(p.display_name, p.username, 'Player'),
    'power_score', COALESCE(p.power_score, 0),
    'cash', COALESCE(p.cash, 0),
    'food', COALESCE(p.food, 0),
    'iron', COALESCE(p.iron, 0),
    'oil', COALESCE(p.oil, 0),
    'bullion', COALESCE(p.bullion, 0),
    'topup_balance', COALESCE(p.topup_balance, 0),
    'vip_level', COALESCE(p.vip_level, 1),
    'is_banned', COALESCE(p.is_banned, false),
    'shield_ends_at', p.shield_ends_at
  ) ORDER BY COALESCE(p.power_score, 0) DESC), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT * FROM public.player_profiles
    WHERE v_q = '%%'
       OR lower(COALESCE(display_name, '')) LIKE v_q
       OR lower(COALESCE(username, '')) LIKE v_q
       OR id::text LIKE v_q
    ORDER BY COALESCE(power_score, 0) DESC
    LIMIT 40
  ) p;
  RETURN jsonb_build_object('players', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_manage_player(
  p_target_user_id uuid,
  p_action text,
  p_payload jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_item_key text;
  v_qty int;
  v_hours int;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;

  IF p_action = 'add_resources' THEN
    UPDATE public.player_profiles
    SET cash = cash + COALESCE((p_payload->>'cash')::bigint, 0),
        food = food + COALESCE((p_payload->>'food')::bigint, 0),
        iron = iron + COALESCE((p_payload->>'iron')::bigint, 0),
        oil = oil + COALESCE((p_payload->>'oil')::bigint, 0),
        bullion = bullion + COALESCE((p_payload->>'bullion')::int, 0),
        topup_balance = topup_balance + COALESCE((p_payload->>'topup_balance')::numeric, 0),
        updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id;
  ELSIF p_action = 'set_vip' THEN
    UPDATE public.player_profiles
    SET vip_level = GREATEST(1, LEAST(20, COALESCE((p_payload->>'vip_level')::int, 1))),
        updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id;
  ELSIF p_action = 'grant_shield' THEN
    v_hours := GREATEST(1, COALESCE((p_payload->>'hours')::int, 24));
    UPDATE public.player_profiles
    SET shield_ends_at = v_now + make_interval(hours => v_hours), updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id;
    UPDATE public.world_map_tiles
    SET shield_ends_at = v_now + make_interval(hours => v_hours), updated_at = v_now
    WHERE owner_user_id = p_target_user_id AND tile_type = 'player_hq';
  ELSIF p_action = 'grant_item' THEN
    v_item_key := lower(trim(COALESCE(p_payload->>'item_key', '')));
    v_qty := GREATEST(1, COALESCE((p_payload->>'quantity')::int, 1));
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (p_target_user_id, v_item_key, v_qty, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE
    SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;
  ELSIF p_action = 'clear_timers' THEN
    UPDATE public.player_buildings
    SET upgrade_ends_at = v_now - interval '1 second', updated_at = v_now
    WHERE (user_id = p_target_user_id OR player_id = p_target_user_id) AND upgrade_ends_at IS NOT NULL;
    UPDATE public.player_science_research
    SET upgrading_ends_at = v_now - interval '1 second', updated_at = v_now
    WHERE user_id = p_target_user_id AND upgrading_ends_at IS NOT NULL;
    UPDATE public.player_units
    SET ready_count = ready_count + training_count + healing_count,
        training_count = 0, training_ends_at = NULL,
        healing_count = 0, healing_ends_at = NULL,
        updated_at = v_now
    WHERE user_id = p_target_user_id;
  ELSIF p_action = 'set_ban' THEN
    UPDATE public.player_profiles
    SET is_banned = COALESCE((p_payload->>'is_banned')::boolean, false),
        ban_reason = COALESCE(p_payload->>'reason', ''),
        updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id;
  ELSE
    RAISE EXCEPTION 'Unknown admin action: %', p_action;
  END IF;

  RETURN jsonb_build_object('ok', true, 'action', p_action);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_send_system_mail(
  p_target_user_id uuid,
  p_title_ar text,
  p_body_ar text,
  p_rewards jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count int := 0;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;

  IF p_target_user_id IS NULL THEN
    INSERT INTO public.player_system_mails (user_id, folder, title_ar, body_ar, rewards_json)
    SELECT COALESCE(user_id, id), 'system', p_title_ar, p_body_ar, COALESCE(p_rewards, '{}'::jsonb)
    FROM public.player_profiles;
    GET DIAGNOSTICS v_count = ROW_COUNT;
  ELSE
    INSERT INTO public.player_system_mails (user_id, folder, title_ar, body_ar, rewards_json)
    VALUES (p_target_user_id, 'system', p_title_ar, p_body_ar, COALESCE(p_rewards, '{}'::jsonb));
    v_count := 1;
  END IF;

  RETURN jsonb_build_object('ok', true, 'sent_count', v_count);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_manage_capital_war(
  p_action text,
  p_target_key text DEFAULT 'royal_capital'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;

  IF to_regclass('public.conquest_objectives') IS NOT NULL THEN
    IF p_action = 'open_war' THEN
      UPDATE public.conquest_objectives
      SET status = 'contested', shield_ends_at = NULL, updated_at = v_now
      WHERE p_target_key = 'all' OR objective_key = p_target_key;
    ELSIF p_action = 'close_war' THEN
      UPDATE public.conquest_objectives
      SET status = 'shielded', shield_ends_at = v_now + interval '7 days', updated_at = v_now
      WHERE p_target_key = 'all' OR objective_key = p_target_key;
    ELSIF p_action = 'reset_ruler' THEN
      UPDATE public.conquest_objectives
      SET holder_user_id = NULL, holder_alliance_id = NULL, updated_at = v_now
      WHERE p_target_key = 'all' OR objective_key = p_target_key;
    END IF;
  END IF;

  RETURN jsonb_build_object('ok', true, 'action', p_action, 'target', p_target_key);
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_get_dashboard_overview() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_topup_requests(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_review_topup_request(uuid, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_update_payment_settings(text, text, text, text, numeric) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_upsert_store_bundle(uuid, text, text, text, numeric, int, text, text, jsonb, boolean, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_delete_store_bundle(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_search_players(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_manage_player(uuid, text, jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_send_system_mail(uuid, text, text, jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_manage_capital_war(text, text) TO authenticated;
