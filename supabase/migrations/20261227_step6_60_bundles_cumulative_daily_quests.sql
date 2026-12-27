-- Step 6.60: High-Value $1-$2 Bundles, 7-Tier Cumulative Top-Up ($1->$100),
-- and Daily Quests + 4 Activity Chests with automatic server-side tracking.

-- ============================================================================
-- 1. Boost $1 & $2 Bundles to High-Value Packs + Fix All-Resources Category
-- ============================================================================
UPDATE public.store_bundles
SET
  description_ar = 'قيمة أسطورية 1200%! 500 ذهب + 15 شظية بطل + 5 مفاتيح تجنيد + درع 24س + 1M كاش وغذاء',
  value_pct = 1200,
  badge_text = 'قيمة 1200%',
  category = 'value',
  bonus_bullion = 500,
  bonus_pct = 1200,
  rewards_json = '{
    "bullion": 500,
    "cash": 1000000,
    "food": 1000000,
    "vip_points": 300,
    "items": {
      "hero_shard_generic": 15,
      "hero_recruit_ticket": 5,
      "hero_skill_book": 2,
      "shield_24h": 1,
      "speedup_60m": 5
    }
  }'::jsonb
WHERE title_en = 'Golden Starter Pack';

UPDATE public.store_bundles
SET
  description_ar = '350 ذهب + 16× مسرّع بناء وأبحاث 60د + 800K كاش وغذاء + 400K حديد وبترول',
  value_pct = 1000,
  badge_text = 'تطوير ناري',
  category = 'value',
  bonus_bullion = 350,
  bonus_pct = 1000,
  rewards_json = '{
    "bullion": 350,
    "cash": 800000,
    "food": 800000,
    "iron": 400000,
    "oil": 400000,
    "vip_points": 200,
    "items": {
      "speedup_build_60m": 8,
      "speedup_research_60m": 8
    }
  }'::jsonb
WHERE title_en = 'Rapid Dev Pack';

UPDATE public.store_bundles
SET
  description_ar = '750 ذهب + 20 شظية بطل + 8 مفاتيح تجنيد + 5 كتب مهارة + 6× مسرّع 60د + 1M موارد',
  value_pct = 1100,
  badge_text = 'أبطال ×3',
  category = 'hero',
  bonus_bullion = 750,
  bonus_pct = 1100,
  rewards_json = '{
    "bullion": 750,
    "cash": 1000000,
    "food": 1000000,
    "vip_points": 400,
    "items": {
      "hero_shard_generic": 20,
      "hero_recruit_ticket": 8,
      "hero_skill_book": 5,
      "speedup_60m": 6
    }
  }'::jsonb
WHERE title_en = 'Daily Heroes Pack';

UPDATE public.store_bundles
SET category = 'value'
WHERE title_en = 'All-Resources Pack';

-- ============================================================================
-- 2. 7-Tier Progressive Cumulative Top-Up ($1, $5, $10, $15, $20, $50, $100)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.cumulative_topup_claims (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  tier_usd integer NOT NULL CHECK (tier_usd IN (1, 5, 10, 15, 20, 50, 100)),
  claimed_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, tier_usd)
);

ALTER TABLE public.cumulative_topup_claims ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "cumulative_topup_claims_self_read" ON public.cumulative_topup_claims;
CREATE POLICY "cumulative_topup_claims_self_read"
  ON public.cumulative_topup_claims
  FOR SELECT
  USING (auth.uid() = user_id);

-- Migrate any legacy tier1 ($1) / tier2 ($10) claims into cumulative_topup_claims
INSERT INTO public.cumulative_topup_claims (user_id, tier_usd)
SELECT id, 1 FROM public.player_profiles WHERE first_recharge_tier1_claimed = true
ON CONFLICT DO NOTHING;

INSERT INTO public.cumulative_topup_claims (user_id, tier_usd)
SELECT id, 10 FROM public.player_profiles WHERE first_recharge_tier2_claimed = true
ON CONFLICT DO NOTHING;

CREATE OR REPLACE FUNCTION public.claim_cumulative_topup_tier(p_tier_usd integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_total_spent numeric := 0;
  v_bullion int := 0;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_items jsonb := '{}'::jsonb;
  v_key text;
  v_qty int;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  IF p_tier_usd NOT IN (1, 5, 10, 15, 20, 50, 100) THEN
    RAISE EXCEPTION 'مستوى الشحن التراكمي غير صالح.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.cumulative_topup_claims
    WHERE user_id = v_uid AND tier_usd = p_tier_usd
  ) THEN
    RAISE EXCEPTION 'تم استلام مكافأة مستوى $% مسبقاً.', p_tier_usd;
  END IF;

  v_total_spent := public._player_total_spend_usd(v_uid);
  IF v_total_spent < p_tier_usd THEN
    RAISE EXCEPTION 'يلزم إجمالي شحن $% على الأقل لفتح هذه المكافأة (شحنك الحالي: $%).', p_tier_usd, ROUND(v_total_spent, 2);
  END IF;

  IF p_tier_usd = 1 THEN
    v_bullion := 300; v_cash := 300000; v_food := 300000;
    v_items := '{"hero_shard_generic": 15, "hero_recruit_ticket": 3, "shield_24h": 1, "speedup_60m": 4}'::jsonb;
  ELSIF p_tier_usd = 5 THEN
    v_bullion := 600; v_cash := 600000; v_food := 600000;
    v_items := '{"hero_shard_generic": 25, "hero_recruit_ticket": 6, "hero_skill_book": 3, "speedup_60m": 6}'::jsonb;
  ELSIF p_tier_usd = 10 THEN
    v_bullion := 1200; v_cash := 1000000; v_food := 1000000;
    v_items := '{"hero_shard_generic": 40, "hero_recruit_ticket": 10, "hero_skill_book": 5, "atk_boost_25_24h": 1, "def_boost_25_24h": 1, "speedup_3h": 5}'::jsonb;
  ELSIF p_tier_usd = 15 THEN
    v_bullion := 1800; v_cash := 2000000; v_food := 2000000; v_iron := 1000000; v_oil := 1000000;
    v_items := '{"hero_shard_generic": 55, "hero_recruit_ticket": 14, "hero_skill_book": 8, "speedup_3h": 8}'::jsonb;
  ELSIF p_tier_usd = 20 THEN
    v_bullion := 2500; v_cash := 3000000; v_food := 3000000; v_iron := 1500000; v_oil := 1500000;
    v_items := '{"hero_shard_generic": 75, "hero_recruit_ticket": 18, "hero_skill_book": 12, "shield_24h": 2, "speedup_3h": 10}'::jsonb;
  ELSIF p_tier_usd = 50 THEN
    v_bullion := 6000; v_cash := 8000000; v_food := 8000000; v_iron := 4000000; v_oil := 4000000;
    v_items := '{"hero_shard_generic": 150, "hero_recruit_ticket": 35, "hero_skill_book": 25, "speedup_8h": 15}'::jsonb;
  ELSIF p_tier_usd = 100 THEN
    v_bullion := 15000; v_cash := 20000000; v_food := 20000000; v_iron := 10000000; v_oil := 10000000;
    v_items := '{"hero_shard_generic": 300, "hero_recruit_ticket": 70, "hero_skill_book": 50, "speedup_8h": 30}'::jsonb;
  END IF;

  INSERT INTO public.cumulative_topup_claims (user_id, tier_usd)
  VALUES (v_uid, p_tier_usd);

  UPDATE public.player_profiles
  SET
    bullion = bullion + v_bullion,
    cash = cash + v_cash,
    food = food + v_food,
    iron = iron + v_iron,
    oil = oil + v_oil,
    first_recharge_tier1_claimed = first_recharge_tier1_claimed OR (p_tier_usd = 1),
    first_recharge_tier2_claimed = first_recharge_tier2_claimed OR (p_tier_usd = 10),
    updated_at = now()
  WHERE id = v_uid;

  FOR v_key, v_qty IN SELECT key, value::int FROM jsonb_each_text(v_items) LOOP
    INSERT INTO public.player_bag_items (user_id, item_key, quantity)
    VALUES (v_uid, v_key, v_qty)
    ON CONFLICT (user_id, item_key)
    DO UPDATE SET quantity = player_bag_items.quantity + EXCLUDED.quantity, updated_at = now();
  END LOOP;

  RETURN jsonb_build_object(
    'ok', true,
    'tier_usd', p_tier_usd,
    'bullion_awarded', v_bullion
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.claim_cumulative_topup_tier(integer) TO authenticated;

-- Extend get_monetization_status() with claimed_cumulative_tiers
CREATE OR REPLACE FUNCTION public.get_monetization_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_profile record;
  v_settings record;
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_total_spent numeric := 0;
  v_ads_used int := 0;
  v_cooldown_rem int := 0;
  v_claimed_tiers int[];
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  SELECT first_recharge_tier1_claimed,
         first_recharge_tier2_claimed,
         daily_ad_rewards_used,
         daily_ad_rewards_date,
         last_ad_reward_at
    INTO v_profile
    FROM public.player_profiles
   WHERE id = v_uid;

  SELECT unity_android_game_id,
         unity_ios_game_id,
         unity_test_mode,
         rewarded_ads_enabled
    INTO v_settings
    FROM public.system_settings
   WHERE id = 1;

  v_total_spent := public._player_total_spend_usd(v_uid);

  IF v_profile.daily_ad_rewards_date = v_today THEN
    v_ads_used := COALESCE(v_profile.daily_ad_rewards_used, 0);
  ELSE
    v_ads_used := 0;
  END IF;

  IF v_profile.last_ad_reward_at IS NOT NULL THEN
    v_cooldown_rem := GREATEST(
      0,
      60 - EXTRACT(EPOCH FROM (now() - v_profile.last_ad_reward_at))::int
    );
  END IF;

  SELECT COALESCE(array_agg(tier_usd ORDER BY tier_usd), ARRAY[]::int[])
    INTO v_claimed_tiers
    FROM public.cumulative_topup_claims
   WHERE user_id = v_uid;

  RETURN jsonb_build_object(
    'total_spent_usd', v_total_spent,
    'tier1_unlocked', (v_total_spent >= 1),
    'tier1_claimed', COALESCE(v_profile.first_recharge_tier1_claimed, false),
    'tier2_unlocked', (v_total_spent >= 10),
    'tier2_claimed', COALESCE(v_profile.first_recharge_tier2_claimed, false),
    'claimed_cumulative_tiers', to_jsonb(v_claimed_tiers),
    'ads_enabled', COALESCE(v_settings.rewarded_ads_enabled, true),
    'ads_used_today', v_ads_used,
    'ads_max_daily', 5,
    'ad_cooldown_remaining_secs', v_cooldown_rem,
    'unity_android_game_id', COALESCE(v_settings.unity_android_game_id, ''),
    'unity_ios_game_id', COALESCE(v_settings.unity_ios_game_id, ''),
    'unity_test_mode', COALESCE(v_settings.unity_test_mode, true)
  );
END;
$$;

-- ============================================================================
-- 3. Daily Quests & 4 Daily Activity Chests (UTC Daily Reset)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.player_daily_quest_progress (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  quest_date date NOT NULL,
  quest_key text NOT NULL,
  progress bigint NOT NULL DEFAULT 0,
  claimed boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, quest_date, quest_key)
);

CREATE TABLE IF NOT EXISTS public.player_daily_chest_claims (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  quest_date date NOT NULL,
  milestone_points integer NOT NULL CHECK (milestone_points IN (40, 80, 120, 160)),
  claimed_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, quest_date, milestone_points)
);

ALTER TABLE public.player_daily_quest_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_daily_chest_claims ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "daily_quest_progress_self_read" ON public.player_daily_quest_progress;
CREATE POLICY "daily_quest_progress_self_read"
  ON public.player_daily_quest_progress FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "daily_chest_claims_self_read" ON public.player_daily_chest_claims;
CREATE POLICY "daily_chest_claims_self_read"
  ON public.player_daily_chest_claims FOR SELECT USING (auth.uid() = user_id);

-- Safe helper that never aborts the caller's transaction
CREATE OR REPLACE FUNCTION public._increment_daily_quest(
  p_user_id uuid,
  p_quest_key text,
  p_delta bigint
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today date := (now() AT TIME ZONE 'UTC')::date;
BEGIN
  IF p_user_id IS NULL OR p_delta IS NULL OR p_delta <= 0 THEN
    RETURN;
  END IF;
  INSERT INTO public.player_daily_quest_progress (user_id, quest_date, quest_key, progress)
  VALUES (p_user_id, v_today, p_quest_key, p_delta)
  ON CONFLICT (user_id, quest_date, quest_key)
  DO UPDATE SET
    progress = player_daily_quest_progress.progress + EXCLUDED.progress,
    updated_at = now();
EXCEPTION WHEN OTHERS THEN
  NULL;
END;
$$;

-- Trigger 1: Building upgrade started/completed
CREATE OR REPLACE FUNCTION public._trg_dq_building_upgrade()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF (NEW.is_upgrading = true AND COALESCE(OLD.is_upgrading, false) = false)
     OR (NEW.level > COALESCE(OLD.level, 0)) THEN
    PERFORM public._increment_daily_quest(COALESCE(NEW.user_id, NEW.player_id), 'upgrade_building', 1);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dq_building_upgrade ON public.player_buildings;
CREATE TRIGGER trg_dq_building_upgrade
  AFTER UPDATE ON public.player_buildings
  FOR EACH ROW EXECUTE FUNCTION public._trg_dq_building_upgrade();

-- Trigger 2: Troop training (2 tiers per troop type: 10 & 50)
CREATE OR REPLACE FUNCTION public._trg_dq_unit_training()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_delta bigint := 0;
  v_ut text := lower(COALESCE(NEW.unit_type, ''));
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_delta := GREATEST(0, COALESCE(NEW.training_count, 0));
  ELSE
    v_delta := GREATEST(0, COALESCE(NEW.training_count, 0) - COALESCE(OLD.training_count, 0));
  END IF;

  IF v_delta > 0 THEN
    IF v_ut = 'infantry' THEN
      PERFORM public._increment_daily_quest(NEW.user_id, 'train_infantry_1', v_delta);
      PERFORM public._increment_daily_quest(NEW.user_id, 'train_infantry_2', v_delta);
    ELSIF v_ut = 'snipers' THEN
      PERFORM public._increment_daily_quest(NEW.user_id, 'train_snipers_1', v_delta);
      PERFORM public._increment_daily_quest(NEW.user_id, 'train_snipers_2', v_delta);
    ELSIF v_ut = 'war_machines' THEN
      PERFORM public._increment_daily_quest(NEW.user_id, 'train_war_machines_1', v_delta);
      PERFORM public._increment_daily_quest(NEW.user_id, 'train_war_machines_2', v_delta);
    ELSIF v_ut = 'cargo' THEN
      PERFORM public._increment_daily_quest(NEW.user_id, 'train_cargo_1', v_delta);
      PERFORM public._increment_daily_quest(NEW.user_id, 'train_cargo_2', v_delta);
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dq_unit_training ON public.player_units;
CREATE TRIGGER trg_dq_unit_training
  AFTER INSERT OR UPDATE ON public.player_units
  FOR EACH ROW EXECUTE FUNCTION public._trg_dq_unit_training();

-- Trigger 3: Ally resource supply convoy sent
CREATE OR REPLACE FUNCTION public._trg_dq_ally_supply()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM public._increment_daily_quest(NEW.sender_id, 'send_ally_supply', 1);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dq_ally_supply ON public.alliance_supply_convoys;
CREATE TRIGGER trg_dq_ally_supply
  AFTER INSERT ON public.alliance_supply_convoys
  FOR EACH ROW EXECUTE FUNCTION public._trg_dq_ally_supply();

-- Trigger 4: Rebel camp attack dispatched
CREATE OR REPLACE FUNCTION public._trg_dq_world_march()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF lower(COALESCE(NEW.march_type, '')) IN ('attack_npc', 'attack_rebel', 'hunt_rebel', 'rebel')
     OR COALESCE(NEW.target_label, '') ILIKE '%rebel%'
     OR COALESCE(NEW.target_label, '') ILIKE '%متمرد%' THEN
    PERFORM public._increment_daily_quest(NEW.owner_user_id, 'attack_rebels', 1);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dq_world_march ON public.world_marches;
CREATE TRIGGER trg_dq_world_march
  AFTER INSERT ON public.world_marches
  FOR EACH ROW EXECUTE FUNCTION public._trg_dq_world_march();

-- Trigger 5: Hero recruitment
CREATE OR REPLACE FUNCTION public._trg_dq_hero_recruit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'INSERT'
     OR (NEW.is_unlocked = true AND COALESCE(OLD.is_unlocked, false) = false)
     OR (COALESCE(NEW.shards, 0) > COALESCE(OLD.shards, 0)) THEN
    PERFORM public._increment_daily_quest(NEW.user_id, 'recruit_hero', 1);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dq_hero_recruit ON public.player_heroes;
CREATE TRIGGER trg_dq_hero_recruit
  AFTER INSERT OR UPDATE ON public.player_heroes
  FOR EACH ROW EXECUTE FUNCTION public._trg_dq_hero_recruit();

-- Trigger 6: Resource collection (Cash/Food/Iron/Oil) & Rewarded Ad watch
CREATE OR REPLACE FUNCTION public._trg_dq_profile_deltas()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF COALESCE(NEW.cash, 0) > COALESCE(OLD.cash, 0) THEN
    PERFORM public._increment_daily_quest(NEW.id, 'collect_cash', LEAST(NEW.cash - OLD.cash, 5000000));
  END IF;
  IF COALESCE(NEW.food, 0) > COALESCE(OLD.food, 0) THEN
    PERFORM public._increment_daily_quest(NEW.id, 'collect_food', LEAST(NEW.food - OLD.food, 5000000));
  END IF;
  IF COALESCE(NEW.iron, 0) > COALESCE(OLD.iron, 0) THEN
    PERFORM public._increment_daily_quest(NEW.id, 'collect_iron', LEAST(NEW.iron - OLD.iron, 5000000));
  END IF;
  IF COALESCE(NEW.oil, 0) > COALESCE(OLD.oil, 0) THEN
    PERFORM public._increment_daily_quest(NEW.id, 'collect_oil', LEAST(NEW.oil - OLD.oil, 5000000));
  END IF;
  IF COALESCE(NEW.daily_ad_rewards_used, 0) > COALESCE(OLD.daily_ad_rewards_used, 0)
     OR (NEW.daily_ad_rewards_date IS DISTINCT FROM OLD.daily_ad_rewards_date AND COALESCE(NEW.daily_ad_rewards_used, 0) > 0) THEN
    PERFORM public._increment_daily_quest(NEW.id, 'watch_rewarded_ad', 1);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dq_profile_deltas ON public.player_profiles;
CREATE TRIGGER trg_dq_profile_deltas
  AFTER UPDATE ON public.player_profiles
  FOR EACH ROW EXECUTE FUNCTION public._trg_dq_profile_deltas();

-- Catalog helper for Daily Quests (single source of truth)
CREATE OR REPLACE FUNCTION public._daily_quest_catalog()
RETURNS TABLE (
  quest_key text,
  title_ar text,
  target bigint,
  points int,
  reward_bullion int,
  reward_cash bigint,
  reward_item_key text,
  reward_item_qty int,
  nav_action text,
  sort_order int
)
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT * FROM (VALUES
    ('upgrade_building',    'تطوير مبنى (1 مرة)',               1::bigint,     20, 15, 50000::bigint,  'speedup_15m',         1, 'upgrade_building',  1),
    ('recruit_hero',        'تجنيد بطل في واجهة الأبطال',       1::bigint,     20, 15, 50000::bigint,  'hero_shard_generic',  1, 'open_heroes',       2),
    ('watch_rewarded_ad',   'مشاهدة إعلان مجاني للهدايا',       1::bigint,     20, 20, 50000::bigint,  'speedup_15m',         1, 'watch_ad',          3),
    ('train_infantry_1',    'تجنيد 10 من المشاة',              10::bigint,     10, 10, 30000::bigint,  'speedup_train_15m',   1, 'train_infantry',    4),
    ('train_infantry_2',    'تجنيد 50 من المشاة',              50::bigint,     15, 20, 60000::bigint,  'speedup_train_15m',   2, 'train_infantry',    5),
    ('train_snipers_1',     'تجنيد 10 من القناصة',             10::bigint,     10, 10, 30000::bigint,  'speedup_train_15m',   1, 'train_snipers',     6),
    ('train_snipers_2',     'تجنيد 50 من القناصة',             50::bigint,     15, 20, 60000::bigint,  'speedup_train_15m',   2, 'train_snipers',     7),
    ('train_war_machines_1','تجنيد 10 من آلات الحرب',          10::bigint,     10, 10, 30000::bigint,  'speedup_train_15m',   1, 'train_war_machines',8),
    ('train_war_machines_2','تجنيد 50 من آلات الحرب',          50::bigint,     15, 20, 60000::bigint,  'speedup_train_15m',   2, 'train_war_machines',9),
    ('train_cargo_1',       'تجنيد 10 من فرق الشحن',           10::bigint,     10, 10, 30000::bigint,  'speedup_train_15m',   1, 'train_cargo',      10),
    ('train_cargo_2',       'تجنيد 50 من فرق الشحن',           50::bigint,     15, 20, 60000::bigint,  'speedup_train_15m',   2, 'train_cargo',      11),
    ('collect_cash',        'جمع 50,000 كاش',               50000::bigint,     10, 10, 25000::bigint,  'speedup_15m',         1, 'collect_resources',12),
    ('collect_food',        'جمع 50,000 غذاء',              50000::bigint,     10, 10, 25000::bigint,  'speedup_15m',         1, 'collect_resources',13),
    ('collect_iron',        'جمع 50,000 حديد',              50000::bigint,     10, 10, 25000::bigint,  'speedup_15m',         1, 'collect_resources',14),
    ('collect_oil',         'جمع 50,000 بترول',             50000::bigint,     10, 10, 25000::bigint,  'speedup_15m',         1, 'collect_resources',15),
    ('send_ally_supply',    'إرسال موارد مساعدة لحليف',         1::bigint,     20, 20, 60000::bigint,  'speedup_15m',         2, 'send_ally_supply', 16),
    ('attack_rebels',       'مهاجمة 10 معسكرات متمردين',       10::bigint,     25, 30, 100000::bigint, 'hero_recruit_ticket', 1, 'attack_rebels',    17)
  ) AS t(quest_key, title_ar, target, points, reward_bullion, reward_cash, reward_item_key, reward_item_qty, nav_action, sort_order);
$$;

CREATE OR REPLACE FUNCTION public.get_daily_quests_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_total_points int := 0;
  v_quests jsonb;
  v_claimed_chests int[];
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  SELECT COALESCE(SUM(c.points), 0)
    INTO v_total_points
    FROM public._daily_quest_catalog() c
    JOIN public.player_daily_quest_progress p
      ON p.user_id = v_uid
     AND p.quest_date = v_today
     AND p.quest_key = c.quest_key
   WHERE p.claimed = true;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'quest_key', c.quest_key,
      'title_ar', c.title_ar,
      'progress', LEAST(COALESCE(p.progress, 0), c.target),
      'target', c.target,
      'points', c.points,
      'claimed', COALESCE(p.claimed, false),
      'reward_bullion', c.reward_bullion,
      'reward_cash', c.reward_cash,
      'reward_item_key', c.reward_item_key,
      'reward_item_qty', c.reward_item_qty,
      'nav_action', c.nav_action
    ) ORDER BY c.sort_order
  ), '[]'::jsonb)
    INTO v_quests
    FROM public._daily_quest_catalog() c
    LEFT JOIN public.player_daily_quest_progress p
      ON p.user_id = v_uid
     AND p.quest_date = v_today
     AND p.quest_key = c.quest_key;

  SELECT COALESCE(array_agg(milestone_points ORDER BY milestone_points), ARRAY[]::int[])
    INTO v_claimed_chests
    FROM public.player_daily_chest_claims
   WHERE user_id = v_uid AND quest_date = v_today;

  RETURN jsonb_build_object(
    'quest_date', v_today,
    'total_points', v_total_points,
    'max_points', 160,
    'claimed_chests', to_jsonb(v_claimed_chests),
    'quests', v_quests
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_daily_quests_state() TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_daily_quest(p_quest_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_cat record;
  v_prog record;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  SELECT * INTO v_cat FROM public._daily_quest_catalog() WHERE quest_key = p_quest_key;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'المهمة غير موجودة.';
  END IF;

  SELECT * INTO v_prog
    FROM public.player_daily_quest_progress
   WHERE user_id = v_uid AND quest_date = v_today AND quest_key = p_quest_key
     FOR UPDATE;

  IF NOT FOUND OR COALESCE(v_prog.progress, 0) < v_cat.target THEN
    RAISE EXCEPTION 'لم تكتمل المهمة بعد.';
  END IF;

  IF v_prog.claimed THEN
    RAISE EXCEPTION 'تم استلام مكافأة هذه المهمة اليوم بالفعل.';
  END IF;

  UPDATE public.player_daily_quest_progress
     SET claimed = true, updated_at = now()
   WHERE user_id = v_uid AND quest_date = v_today AND quest_key = p_quest_key;

  UPDATE public.player_profiles
     SET bullion = bullion + v_cat.reward_bullion,
         cash = cash + v_cat.reward_cash,
         updated_at = now()
   WHERE id = v_uid;

  IF v_cat.reward_item_key IS NOT NULL AND v_cat.reward_item_qty > 0 THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity)
    VALUES (v_uid, v_cat.reward_item_key, v_cat.reward_item_qty)
    ON CONFLICT (user_id, item_key)
    DO UPDATE SET quantity = player_bag_items.quantity + EXCLUDED.quantity, updated_at = now();
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'quest_key', p_quest_key,
    'points_awarded', v_cat.points,
    'bullion_awarded', v_cat.reward_bullion
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.claim_daily_quest(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_daily_activity_chest(p_milestone_points integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_total_points int := 0;
  v_bullion int := 0;
  v_cash bigint := 0;
  v_items jsonb := '{}'::jsonb;
  v_key text;
  v_qty int;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  IF p_milestone_points NOT IN (40, 80, 120, 160) THEN
    RAISE EXCEPTION 'صندوق النشاط غير صالح.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.player_daily_chest_claims
    WHERE user_id = v_uid AND quest_date = v_today AND milestone_points = p_milestone_points
  ) THEN
    RAISE EXCEPTION 'تم استلام هذا الصندوق اليوم بالفعل.';
  END IF;

  SELECT COALESCE(SUM(c.points), 0)
    INTO v_total_points
    FROM public._daily_quest_catalog() c
    JOIN public.player_daily_quest_progress p
      ON p.user_id = v_uid
     AND p.quest_date = v_today
     AND p.quest_key = c.quest_key
   WHERE p.claimed = true;

  IF v_total_points < p_milestone_points THEN
    RAISE EXCEPTION 'يلزم % نقطة نشاط لفتح هذا الصندوق (نقاطك الحالية: %).', p_milestone_points, v_total_points;
  END IF;

  IF p_milestone_points = 40 THEN
    v_bullion := 25; v_cash := 100000;
    v_items := '{"speedup_15m": 2}'::jsonb;
  ELSIF p_milestone_points = 80 THEN
    v_bullion := 40; v_cash := 200000;
    v_items := '{"speedup_60m": 1, "hero_shard_generic": 2}'::jsonb;
  ELSIF p_milestone_points = 120 THEN
    v_bullion := 65; v_cash := 350000;
    v_items := '{"speedup_60m": 2, "hero_recruit_ticket": 1}'::jsonb;
  ELSIF p_milestone_points = 160 THEN
    v_bullion := 100; v_cash := 500000;
    v_items := '{"speedup_60m": 2, "hero_recruit_ticket": 2, "hero_shard_generic": 3}'::jsonb;
  END IF;

  INSERT INTO public.player_daily_chest_claims (user_id, quest_date, milestone_points)
  VALUES (v_uid, v_today, p_milestone_points);

  UPDATE public.player_profiles
     SET bullion = bullion + v_bullion,
         cash = cash + v_cash,
         updated_at = now()
   WHERE id = v_uid;

  FOR v_key, v_qty IN SELECT key, value::int FROM jsonb_each_text(v_items) LOOP
    INSERT INTO public.player_bag_items (user_id, item_key, quantity)
    VALUES (v_uid, v_key, v_qty)
    ON CONFLICT (user_id, item_key)
    DO UPDATE SET quantity = player_bag_items.quantity + EXCLUDED.quantity, updated_at = now();
  END LOOP;

  RETURN jsonb_build_object(
    'ok', true,
    'milestone_points', p_milestone_points,
    'bullion_awarded', v_bullion
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.claim_daily_activity_chest(integer) TO authenticated;
