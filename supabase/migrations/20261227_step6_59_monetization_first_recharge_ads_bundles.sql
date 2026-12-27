-- ============================================================================
-- Step 6.59: Monetization Growth Pack
--  1. Fix Royal Research Bundle UTF-8 title + Insert 6 New Value Bundles ($1..$10)
--  2. 2-Tier First Recharge Bonus ($1+ Starter Gift & $10+ Royal Gift)
--  3. Unity Rewarded Ads System (5 ads/day -> +30 Bullion + 1x 15m Speedup + 50K Cash)
--  4. Admin RPC to configure Unity Ads Game IDs live without rebuilding
-- ============================================================================

BEGIN;

-- 1. Fix mojibake on Royal Research Bundle
UPDATE public.store_bundles
   SET title_ar = 'حزمة الأبحاث الملكية',
       description_ar = 'مسرّعات أبحاث متخصصة وموارد ضخمة لتسريع شجرة العلوم'
 WHERE title_en = 'Royal Research Bundle';

-- 2. Insert 6 new value bundles starting from $1 (idempotent by title_en)
INSERT INTO public.store_bundles (
  title_ar, title_en, description_ar, price_topup, value_pct, badge_text,
  purchase_limit_type, max_purchases, category, bonus_bullion, bonus_pct,
  sort_order, is_active, rewards_json
)
SELECT * FROM (VALUES
  (
    'حزمة البداية الذهبية',
    'Golden Starter Pack',
    'أقوى عرض بداية بسعر 1$ فقط! شظايا أبطال + مفاتيح تجنيد + ذهب + موارد',
    1.00::numeric, 800, 'عرض 1$', 'lifetime', 1, 'value', 150, 800, 1, true,
    '{"bullion": 150, "cash": 200000, "food": 200000, "vip_points": 100, "items": {"hero_shard_generic": 5, "hero_recruit_ticket": 2, "speedup_15m": 4}}'::jsonb
  ),
  (
    'حزمة البناء والأبحاث السريعة',
    'Rapid Dev Pack',
    'مسرّعات بناء وأبحاث متخصصة لتطوير مقرك بسرعة قياسية بسعر 1$',
    1.00::numeric, 600, 'قيمة 600%', 'daily', 3, 'offer', 100, 600, 2, true,
    '{"bullion": 100, "cash": 150000, "iron": 150000, "vip_points": 100, "items": {"speedup_build_60m": 4, "speedup_research_60m": 4}}'::jsonb
  ),
  (
    'حزمة الأبطال اليومية',
    'Daily Heroes Pack',
    'ارفع قوة أبطالك يومياً بشظايا ومفاتيح تجنيد وكتب خبرة ومهارة',
    2.00::numeric, 700, 'الأكثر طلباً', 'daily', 5, 'hero', 250, 700, 3, true,
    '{"bullion": 250, "vip_points": 200, "items": {"hero_shard_generic": 8, "hero_recruit_ticket": 3, "hero_xp_book_large": 3, "hero_skill_book": 2}}'::jsonb
  ),
  (
    'حزمة الموارد الشاملة',
    'All-Resources Pack',
    'ملايين الموارد (كاش، غذاء، حديد، بترول) + مسرّعات شاملة لتغذية مدينتك',
    3.00::numeric, 650, 'موارد ضخمة', 'weekly', 3, 'resources', 350, 650, 4, true,
    '{"bullion": 350, "cash": 1000000, "food": 1000000, "iron": 500000, "oil": 500000, "vip_points": 300, "items": {"speedup_60m": 5}}'::jsonb
  ),
  (
    'حزمة الحرب والدفاع',
    'War & Defense Pack',
    'دروع سلام + بفات هجوم ودفاع + مضاد تجسس + مسرّعات تدريب وعلاج',
    5.00::numeric, 750, 'جاهز للحرب', 'weekly', 3, 'offer', 650, 750, 5, true,
    '{"bullion": 650, "vip_points": 500, "items": {"shield_8h": 2, "atk_boost_15_8h": 2, "def_boost_15_8h": 2, "anti_spy_8h": 2, "speedup_train_60m": 8, "speedup_heal_60m": 5}}'::jsonb
  ),
  (
    'الحزمة الإمبراطورية الفاخرة',
    'Imperial Value Pack',
    'قيمة أسطورية 900%! 1500 ذهب + 25 شظية بطل + 8 مفاتيح تجنيد + مسرّعات 3س',
    10.00::numeric, 900, 'قيمة 900%', 'weekly', 2, 'value', 1500, 900, 6, true,
    '{"bullion": 1500, "cash": 2000000, "food": 2000000, "vip_points": 1000, "items": {"hero_shard_generic": 25, "hero_recruit_ticket": 8, "hero_skill_book": 5, "speedup_3h": 6}}'::jsonb
  )
) AS v(
  title_ar, title_en, description_ar, price_topup, value_pct, badge_text,
  purchase_limit_type, max_purchases, category, bonus_bullion, bonus_pct,
  sort_order, is_active, rewards_json
)
WHERE NOT EXISTS (
  SELECT 1 FROM public.store_bundles sb WHERE sb.title_en = v.title_en
);

-- 3. Extend player_profiles for First Recharge Tiers & Daily Rewarded Ads
ALTER TABLE public.player_profiles
  ADD COLUMN IF NOT EXISTS first_recharge_tier1_claimed boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS first_recharge_tier2_claimed boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS daily_ad_rewards_used integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS daily_ad_rewards_date date,
  ADD COLUMN IF NOT EXISTS last_ad_reward_at timestamptz;

-- 4. Extend system_settings with live Unity Ads configuration
ALTER TABLE public.system_settings
  ADD COLUMN IF NOT EXISTS unity_android_game_id text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS unity_ios_game_id text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS unity_test_mode boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS rewarded_ads_enabled boolean NOT NULL DEFAULT true;

-- Helper: Compute player's total verified spend (USD) across approved topups & bundle purchases
CREATE OR REPLACE FUNCTION public._player_total_spend_usd(p_user_id uuid)
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT GREATEST(
    COALESCE((SELECT SUM(amount) FROM public.topup_requests WHERE user_id = p_user_id AND status = 'approved'), 0),
    COALESCE((SELECT SUM(price_paid) FROM public.store_bundle_purchases WHERE user_id = p_user_id), 0)
  );
$$;

-- 5. Unified Monetization Status RPC (First Recharge + Rewarded Ads + Unity Config)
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
   WHERE id = v_uid OR user_id = v_uid
   LIMIT 1;

  SELECT unity_android_game_id,
         unity_ios_game_id,
         unity_test_mode,
         rewarded_ads_enabled
    INTO v_settings
    FROM public.system_settings
   WHERE id = 1
   LIMIT 1;

  v_total_spent := public._player_total_spend_usd(v_uid);

  IF v_profile.daily_ad_rewards_date = v_today THEN
    v_ads_used := COALESCE(v_profile.daily_ad_rewards_used, 0);
  ELSE
    v_ads_used := 0;
  END IF;

  IF v_profile.last_ad_reward_at IS NOT NULL THEN
    v_cooldown_rem := GREATEST(0, 60 - EXTRACT(EPOCH FROM (now() - v_profile.last_ad_reward_at))::int);
  END IF;

  RETURN jsonb_build_object(
    'total_spent_usd', v_total_spent,
    'tier1_required_usd', 1,
    'tier1_unlocked', (v_total_spent >= 1),
    'tier1_claimed', COALESCE(v_profile.first_recharge_tier1_claimed, false),
    'tier2_required_usd', 10,
    'tier2_unlocked', (v_total_spent >= 10),
    'tier2_claimed', COALESCE(v_profile.first_recharge_tier2_claimed, false),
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

-- 6. Claim First Recharge Bonus Tier (1 = $1+, 2 = $10+)
CREATE OR REPLACE FUNCTION public.claim_first_recharge_tier(p_tier integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_profile record;
  v_total_spent numeric := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;
  IF p_tier NOT IN (1, 2) THEN
    RAISE EXCEPTION 'مستوى الهدية غير صالح.';
  END IF;

  SELECT id, first_recharge_tier1_claimed, first_recharge_tier2_claimed
    INTO v_profile
    FROM public.player_profiles
   WHERE id = v_uid OR user_id = v_uid
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ملف اللاعب غير موجود.';
  END IF;

  v_total_spent := public._player_total_spend_usd(v_uid);

  IF p_tier = 1 THEN
    IF v_profile.first_recharge_tier1_claimed THEN
      RAISE EXCEPTION 'تم استلام هدية الشحن الأول (المستوى 1) مسبقاً.';
    END IF;
    IF v_total_spent < 1 THEN
      RAISE EXCEPTION 'اشحن أو اشترِ أي باقة بقيمة 1$ على الأقل لفتح هذه الهدية!';
    END IF;

    UPDATE public.player_profiles
       SET first_recharge_tier1_claimed = true,
           bullion = COALESCE(bullion, 0) + 300,
           cash = COALESCE(cash, 0) + 300000,
           food = COALESCE(food, 0) + 300000,
           updated_at = now()
     WHERE id = v_profile.id;

    PERFORM public._grant_event_bag_item(v_uid, 'hero_shard_generic', 15);
    PERFORM public._grant_event_bag_item(v_uid, 'hero_recruit_ticket', 3);
    PERFORM public._grant_event_bag_item(v_uid, 'shield_24h', 1);
    PERFORM public._grant_event_bag_item(v_uid, 'speedup_60m', 4);
  ELSE
    IF v_profile.first_recharge_tier2_claimed THEN
      RAISE EXCEPTION 'تم استلام هدية الشحن الملكي (المستوى 2) مسبقاً.';
    END IF;
    IF v_total_spent < 10 THEN
      RAISE EXCEPTION 'تحتاج لإجمالي شحن 10$ لفتح هدية الشحن الملكي (الحالي: $%).', v_total_spent;
    END IF;

    UPDATE public.player_profiles
       SET first_recharge_tier2_claimed = true,
           bullion = COALESCE(bullion, 0) + 1000,
           cash = COALESCE(cash, 0) + 1000000,
           food = COALESCE(food, 0) + 1000000,
           updated_at = now()
     WHERE id = v_profile.id;

    PERFORM public._grant_event_bag_item(v_uid, 'hero_shard_generic', 40);
    PERFORM public._grant_event_bag_item(v_uid, 'hero_recruit_ticket', 10);
    PERFORM public._grant_event_bag_item(v_uid, 'hero_skill_book', 5);
    PERFORM public._grant_event_bag_item(v_uid, 'atk_boost_25_24h', 1);
    PERFORM public._grant_event_bag_item(v_uid, 'def_boost_25_24h', 1);
    PERFORM public._grant_event_bag_item(v_uid, 'speedup_3h', 5);
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'tier', p_tier,
    'total_spent_usd', v_total_spent
  );
END;
$$;

-- 7. Claim Rewarded Ad Bonus (+30 Bullion + 1x 15m Speedup + 50K Cash, max 5/day UTC)
CREATE OR REPLACE FUNCTION public.claim_rewarded_ad_bonus()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_profile record;
  v_enabled boolean := true;
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_used int := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  SELECT COALESCE(rewarded_ads_enabled, true) INTO v_enabled
    FROM public.system_settings
   WHERE id = 1;

  IF NOT v_enabled THEN
    RAISE EXCEPTION 'مكافآت الإعلانات متوقفة مؤقتاً من الإدارة.';
  END IF;

  SELECT id, daily_ad_rewards_used, daily_ad_rewards_date, last_ad_reward_at
    INTO v_profile
    FROM public.player_profiles
   WHERE id = v_uid OR user_id = v_uid
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ملف اللاعب غير موجود.';
  END IF;

  IF v_profile.daily_ad_rewards_date = v_today THEN
    v_used := COALESCE(v_profile.daily_ad_rewards_used, 0);
  ELSE
    v_used := 0;
  END IF;

  IF v_used >= 5 THEN
    RAISE EXCEPTION 'وصلت للحد الأقصى لمكافآت الإعلانات اليومية (5/5). عد غداً!';
  END IF;

  IF v_profile.last_ad_reward_at IS NOT NULL
     AND (now() - v_profile.last_ad_reward_at) < interval '55 seconds' THEN
    RAISE EXCEPTION 'يرجى الانتظار دقيقة واحدة قبل مشاهدة الإعلان التالي.';
  END IF;

  UPDATE public.player_profiles
     SET bullion = COALESCE(bullion, 0) + 30,
         cash = COALESCE(cash, 0) + 50000,
         daily_ad_rewards_used = v_used + 1,
         daily_ad_rewards_date = v_today,
         last_ad_reward_at = now(),
         updated_at = now()
   WHERE id = v_profile.id;

  PERFORM public._grant_event_bag_item(v_uid, 'speedup_15m', 1);

  RETURN jsonb_build_object(
    'success', true,
    'bullion_granted', 30,
    'cash_granted', 50000,
    'item_granted', 'speedup_15m',
    'ads_used_today', v_used + 1,
    'ads_max_daily', 5
  );
END;
$$;

-- 8. Admin RPC: Update Unity Ads Settings live from Admin Web Panel
CREATE OR REPLACE FUNCTION public.admin_update_unity_ads_settings(
  p_android_game_id text,
  p_ios_game_id text,
  p_test_mode boolean,
  p_enabled boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_kom_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN:Admin only';
  END IF;

  UPDATE public.system_settings
     SET unity_android_game_id = trim(COALESCE(p_android_game_id, '')),
         unity_ios_game_id = trim(COALESCE(p_ios_game_id, '')),
         unity_test_mode = COALESCE(p_test_mode, true),
         rewarded_ads_enabled = COALESCE(p_enabled, true),
         updated_at = now()
   WHERE id = 1;

  RETURN jsonb_build_object('ok', true);
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_monetization_status() TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_first_recharge_tier(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_rewarded_ad_bonus() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_update_unity_ads_settings(text, text, boolean, boolean) TO authenticated;

COMMIT;
