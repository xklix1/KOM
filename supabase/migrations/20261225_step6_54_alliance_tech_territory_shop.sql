-- ============================================================================
-- Step 6.54: Simplified Classic SLG Alliance System
--  1. Alliance Member Contribution Points + Daily Donation Counter (20/day)
--  2. Alliance Tech Progress (5 Techs, Max Lv.10, R4/R5 Upgrade)
--  3. Server-Authoritative RPCs:
--       - get_alliance_tech_and_shop()
--       - donate_to_alliance_tech(p_tech_key, p_resource_type)
--       - upgrade_alliance_tech(p_tech_key)
--       - buy_alliance_shop_item(p_item_key, p_quantity)
-- ============================================================================

BEGIN;

-- 1. Extend alliance_members with contribution points & daily donation tracking
ALTER TABLE public.alliance_members
  ADD COLUMN IF NOT EXISTS contribution_points bigint NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS daily_donations_used integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS daily_donations_date date;

-- 2. Alliance Tech Progress table (5 classic SLG techs, max Lv.10)
CREATE TABLE IF NOT EXISTS public.alliance_tech_progress (
  alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  tech_key text NOT NULL,
  level integer NOT NULL DEFAULT 0 CHECK (level >= 0 AND level <= 10),
  current_xp integer NOT NULL DEFAULT 0 CHECK (current_xp >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (alliance_id, tech_key)
);

ALTER TABLE public.alliance_tech_progress ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'alliance_tech_progress'
      AND policyname = 'alliance_tech_read_own_alliance'
  ) THEN
    CREATE POLICY alliance_tech_read_own_alliance
      ON public.alliance_tech_progress
      FOR SELECT
      TO authenticated
      USING (
        EXISTS (
          SELECT 1 FROM public.alliance_members am
          WHERE am.alliance_id = alliance_tech_progress.alliance_id
            AND am.user_id = auth.uid()
        )
      );
  END IF;
END $$;

-- 3. Unified Read RPC: Techs + Daily Donations + Controlled Territories + Allies Under Attack + Shop
CREATE OR REPLACE FUNCTION public.get_alliance_tech_and_shop()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_member record;
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_daily_used integer := 0;
  v_can_upgrade_role boolean := false;
  v_techs jsonb;
  v_territories jsonb;
  v_allies_under_attack jsonb;
  v_shop jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('in_alliance', false, 'error', 'not_authenticated');
  END IF;

  SELECT am.alliance_id,
         am.role,
         am.contribution_points,
         am.daily_donations_used,
         am.daily_donations_date
    INTO v_member
    FROM public.alliance_members am
   WHERE am.user_id = v_uid
   LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('in_alliance', false);
  END IF;

  IF v_member.daily_donations_date = v_today THEN
    v_daily_used := COALESCE(v_member.daily_donations_used, 0);
  ELSE
    v_daily_used := 0;
  END IF;

  v_can_upgrade_role := lower(COALESCE(v_member.role, '')) IN ('r5', 'r4', 'leader', 'officer');

  -- Ensure all 5 techs have rows for this alliance
  INSERT INTO public.alliance_tech_progress (alliance_id, tech_key, level, current_xp)
  VALUES
    (v_member.alliance_id, 'alliance_capacity', 0, 0),
    (v_member.alliance_id, 'alliance_attack', 0, 0),
    (v_member.alliance_id, 'alliance_defense', 0, 0),
    (v_member.alliance_id, 'alliance_dev_speed', 0, 0),
    (v_member.alliance_id, 'alliance_gather_speed', 0, 0)
  ON CONFLICT (alliance_id, tech_key) DO NOTHING;

  -- Build ordered tech array
  WITH tech_catalog(sort_order, tech_key, name_ar, name_en, bonus_per_level, unit_ar, unit_en) AS (
    VALUES
      (1, 'alliance_capacity',     'توسيع سعة التحالف',       'Alliance Capacity',    2, 'عضو',  'members'),
      (2, 'alliance_attack',       'هجوم قوات التحالف',       'Alliance Attack',      2, '%',    '%'),
      (3, 'alliance_defense',      'دفاع قوات التحالف',       'Alliance Defense',     2, '%',    '%'),
      (4, 'alliance_dev_speed',    'سرعة البناء والأبحاث',    'Build & Research',     2, '%',    '%'),
      (5, 'alliance_gather_speed', 'سرعة جمع الموارد',        'Resource Gathering',   3, '%',    '%')
  )
  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'tech_key', tc.tech_key,
      'name_ar', tc.name_ar,
      'name_en', tc.name_en,
      'level', COALESCE(tp.level, 0),
      'max_level', 10,
      'current_xp', COALESCE(tp.current_xp, 0),
      'xp_required', CASE WHEN COALESCE(tp.level, 0) >= 10 THEN 0 ELSE 500 * (COALESCE(tp.level, 0) + 1) END,
      'bonus_per_level', tc.bonus_per_level,
      'current_bonus', COALESCE(tp.level, 0) * tc.bonus_per_level,
      'next_bonus', LEAST(10, COALESCE(tp.level, 0) + 1) * tc.bonus_per_level,
      'unit_ar', tc.unit_ar,
      'unit_en', tc.unit_en,
      'can_upgrade', (
        v_can_upgrade_role
        AND COALESCE(tp.level, 0) < 10
        AND COALESCE(tp.current_xp, 0) >= 500 * (COALESCE(tp.level, 0) + 1)
      )
    ) ORDER BY tc.sort_order
  ), '[]'::jsonb)
  INTO v_techs
  FROM tech_catalog tc
  LEFT JOIN public.alliance_tech_progress tp
    ON tp.alliance_id = v_member.alliance_id
   AND tp.tech_key = tc.tech_key;

  -- Build territories array from conquest_sites (Capital + 4 Regional Cities)
  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'site_key', cs.site_key,
      'tile_x', cs.tile_x,
      'tile_y', cs.tile_y,
      'tile_type', cs.tile_type,
      'name_ar', cs.name_ar,
      'name_en', cs.name_en,
      'buff_ar', cs.buff_ar,
      'buff_en', cs.buff_en,
      'status', cs.status,
      'ruler_alliance_tag', cs.ruler_alliance_tag,
      'ruler_alliance_name', cs.ruler_alliance_name,
      'occupying_alliance_tag', cs.occupying_alliance_tag,
      'is_controlled_by_us', (cs.ruler_alliance_id = v_member.alliance_id),
      'is_occupied_by_us', (cs.occupying_alliance_id = v_member.alliance_id)
    ) ORDER BY CASE WHEN cs.site_key = 'royal_capital' THEN 0 ELSE 1 END, cs.site_key
  ), '[]'::jsonb)
  INTO v_territories
  FROM public.conquest_sites cs;

  -- Build active incoming enemy attacks targeting our alliance members' cities
  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'march_id', wm.id,
      'march_type', wm.march_type,
      'attacker_name', COALESCE(wm.owner_name, 'مجهول'),
      'defender_user_id', pp.id,
      'defender_name', COALESCE(pp.display_name, pp.username, 'حليف'),
      'target_x', wm.target_x,
      'target_y', wm.target_y,
      'arrives_at', wm.arrives_at
    ) ORDER BY wm.arrives_at ASC
  ), '[]'::jsonb)
  INTO v_allies_under_attack
  FROM public.world_marches wm
  INNER JOIN public.player_profiles pp
    ON pp.map_x = wm.target_x
   AND pp.map_y = wm.target_y
  INNER JOIN public.alliance_members am
    ON am.user_id = pp.id
   AND am.alliance_id = v_member.alliance_id
  WHERE wm.status = 'marching'
    AND wm.march_type IN ('attack', 'rally')
    AND wm.arrives_at > now()
    AND NOT EXISTS (
      SELECT 1 FROM public.alliance_members am2
      WHERE am2.alliance_id = v_member.alliance_id
        AND am2.user_id = wm.owner_user_id
    );

  -- Build balanced 8-item Alliance Shop catalog
  v_shop := jsonb_build_array(
    jsonb_build_object('item_key', 'shield_4h',        'cost_points', 1500, 'name_ar', 'درع سلام (4 ساعات)',       'name_en', 'Peace Shield (4h)',      'desc_ar', 'يحمي مدينتك من الهجمات لمدة 4 ساعات',      'desc_en', 'Protects your city for 4 hours'),
    jsonb_build_object('item_key', 'shield_8h',        'cost_points', 2800, 'name_ar', 'درع سلام (8 ساعات)',       'name_en', 'Peace Shield (8h)',      'desc_ar', 'يحمي مدينتك من الهجمات لمدة 8 ساعات',      'desc_en', 'Protects your city for 8 hours'),
    jsonb_build_object('item_key', 'anti_spy_8h',      'cost_points', 1200, 'name_ar', 'مضاد تجسس (8 ساعات)',      'name_en', 'Anti-Spy (8h)',          'desc_ar', 'يمنع الأعداء من استطلاع قواتك لمدة 8 ساعات','desc_en', 'Blocks enemy scouts for 8 hours'),
    jsonb_build_object('item_key', 'atk_boost_15_8h',  'cost_points', 1800, 'name_ar', 'تعزيز هجوم +15% (8س)',     'name_en', 'Attack +15% (8h)',       'desc_ar', 'يرفع هجوم جميع قواتك +15% لمدة 8 ساعات',   'desc_en', 'Boosts troop attack by +15% for 8h'),
    jsonb_build_object('item_key', 'def_boost_15_8h',  'cost_points', 1800, 'name_ar', 'تعزيز دفاع +15% (8س)',     'name_en', 'Defense +15% (8h)',      'desc_ar', 'يرفع دفاع جميع قواتك +15% لمدة 8 ساعات',   'desc_en', 'Boosts troop defense by +15% for 8h'),
    jsonb_build_object('item_key', 'city_relocate',    'cost_points', 3500, 'name_ar', 'بطاقة نقل المدينة',        'name_en', 'City Relocator',         'desc_ar', 'انقل مدينتك إلى أي موقع متاح على الخريطة',  'desc_en', 'Relocate your city on the world map'),
    jsonb_build_object('item_key', 'speedup_60m',      'cost_points', 1000, 'name_ar', 'مسرّع شامل (60 دقيقة)',     'name_en', '60m Universal Speedup',  'desc_ar', 'يقلص وقت البناء أو البحث أو التدريب ساعة',  'desc_en', 'Reduces any timer by 60 minutes'),
    jsonb_build_object('item_key', 'march_speedup_25', 'cost_points',  800, 'name_ar', 'تسريع مسير (25%)',         'name_en', 'March Speedup (25%)',    'desc_ar', 'يقلص الوقت المتبقي لوصول الحملة بنسبة 25%', 'desc_en', 'Reduces march travel time by 25%')
  );

  RETURN jsonb_build_object(
    'in_alliance', true,
    'alliance_id', v_member.alliance_id,
    'role', v_member.role,
    'can_upgrade_tech', v_can_upgrade_role,
    'contribution_points', COALESCE(v_member.contribution_points, 0),
    'daily_donations_used', v_daily_used,
    'daily_donations_max', 20,
    'donation_cost', 10000,
    'donation_xp_reward', 100,
    'donation_points_reward', 100,
    'techs', v_techs,
    'territories', v_territories,
    'allies_under_attack', v_allies_under_attack,
    'shop_items', v_shop
  );
END;
$$;

-- 4. Donate to Alliance Tech RPC (10,000 cash or food -> +100 Tech XP + +100 Contribution Points, 20/day max)
CREATE OR REPLACE FUNCTION public.donate_to_alliance_tech(
  p_tech_key text,
  p_resource_type text DEFAULT 'cash'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_member record;
  v_profile record;
  v_tech record;
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_daily_used integer := 0;
  v_cost bigint := 10000;
  v_xp_gain integer := 100;
  v_points_gain bigint := 100;
  v_xp_required integer;
  v_new_xp integer;
  v_new_points bigint;
  v_new_cash bigint;
  v_new_food bigint;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  IF p_tech_key NOT IN (
    'alliance_capacity',
    'alliance_attack',
    'alliance_defense',
    'alliance_dev_speed',
    'alliance_gather_speed'
  ) THEN
    RAISE EXCEPTION 'نوع البحث غير صالح.';
  END IF;

  IF p_resource_type NOT IN ('cash', 'food') THEN
    RAISE EXCEPTION 'يمكن التبرع بالكاش أو الغذاء فقط.';
  END IF;

  SELECT *
    INTO v_member
    FROM public.alliance_members
   WHERE user_id = v_uid
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'لست عضواً في أي تحالف.';
  END IF;

  IF v_member.daily_donations_date = v_today THEN
    v_daily_used := COALESCE(v_member.daily_donations_used, 0);
  ELSE
    v_daily_used := 0;
  END IF;

  IF v_daily_used >= 20 THEN
    RAISE EXCEPTION 'وصلت للحد الأقصى للتبرعات اليومية (20/20). عد غداً!';
  END IF;

  -- Ensure tech row exists and lock it
  INSERT INTO public.alliance_tech_progress (alliance_id, tech_key, level, current_xp)
  VALUES (v_member.alliance_id, p_tech_key, 0, 0)
  ON CONFLICT (alliance_id, tech_key) DO NOTHING;

  SELECT *
    INTO v_tech
    FROM public.alliance_tech_progress
   WHERE alliance_id = v_member.alliance_id
     AND tech_key = p_tech_key
   FOR UPDATE;

  IF v_tech.level >= 10 THEN
    RAISE EXCEPTION 'وصل هذا البحث إلى المستوى الأقصى (Lv.10).';
  END IF;

  v_xp_required := 500 * (v_tech.level + 1);
  IF v_tech.current_xp >= v_xp_required THEN
    RAISE EXCEPTION 'اكتملت نقاط هذا البحث! يمكن للقائد أو رتبة R4 ترقيته الآن.';
  END IF;

  -- Lock and deduct player resources
  SELECT id, cash, food
    INTO v_profile
    FROM public.player_profiles
   WHERE id = v_uid
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ملف اللاعب غير موجود.';
  END IF;

  IF p_resource_type = 'cash' THEN
    IF COALESCE(v_profile.cash, 0) < v_cost THEN
      RAISE EXCEPTION 'رصيد الكاش غير كافٍ (المطلوب 10,000 كاش).';
    END IF;
    v_new_cash := v_profile.cash - v_cost;
    v_new_food := v_profile.food;
    UPDATE public.player_profiles
       SET cash = v_new_cash, updated_at = now()
     WHERE id = v_uid;
  ELSE
    IF COALESCE(v_profile.food, 0) < v_cost THEN
      RAISE EXCEPTION 'رصيد الغذاء غير كافٍ (المطلوب 10,000 غذاء).';
    END IF;
    v_new_cash := v_profile.cash;
    v_new_food := v_profile.food - v_cost;
    UPDATE public.player_profiles
       SET food = v_new_food, updated_at = now()
     WHERE id = v_uid;
  END IF;

  v_new_xp := LEAST(v_xp_required, v_tech.current_xp + v_xp_gain);
  v_new_points := COALESCE(v_member.contribution_points, 0) + v_points_gain;

  UPDATE public.alliance_tech_progress
     SET current_xp = v_new_xp,
         updated_at = now()
   WHERE alliance_id = v_member.alliance_id
     AND tech_key = p_tech_key;

  UPDATE public.alliance_members
     SET contribution_points = v_new_points,
         daily_donations_used = v_daily_used + 1,
         daily_donations_date = v_today,
         contributed_cash = contributed_cash + CASE WHEN p_resource_type = 'cash' THEN v_cost ELSE 0 END
   WHERE alliance_id = v_member.alliance_id
     AND user_id = v_uid;

  RETURN jsonb_build_object(
    'success', true,
    'tech_key', p_tech_key,
    'resource_type', p_resource_type,
    'new_cash', v_new_cash,
    'new_food', v_new_food,
    'contribution_points', v_new_points,
    'daily_donations_used', v_daily_used + 1,
    'daily_donations_max', 20,
    'current_xp', v_new_xp,
    'xp_required', v_xp_required
  );
END;
$$;

-- 5. Upgrade Alliance Tech RPC (R5 Leader or R4 Officer only)
CREATE OR REPLACE FUNCTION public.upgrade_alliance_tech(p_tech_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_member record;
  v_tech record;
  v_xp_required integer;
  v_new_level integer;
  v_new_xp integer;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  SELECT *
    INTO v_member
    FROM public.alliance_members
   WHERE user_id = v_uid
   LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'لست عضواً في أي تحالف.';
  END IF;

  IF lower(COALESCE(v_member.role, '')) NOT IN ('r5', 'r4', 'leader', 'officer') THEN
    RAISE EXCEPTION 'فقط قائد التحالف (R5) أو الضباط (R4) يمكنهم ترقية أبحاث التحالف.';
  END IF;

  SELECT *
    INTO v_tech
    FROM public.alliance_tech_progress
   WHERE alliance_id = v_member.alliance_id
     AND tech_key = p_tech_key
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'البحث المطلوب غير موجود.';
  END IF;

  IF v_tech.level >= 10 THEN
    RAISE EXCEPTION 'وصل هذا البحث إلى المستوى الأقصى (Lv.10).';
  END IF;

  v_xp_required := 500 * (v_tech.level + 1);
  IF v_tech.current_xp < v_xp_required THEN
    RAISE EXCEPTION 'نقاط التبرع غير كافية للترقية (% / %).', v_tech.current_xp, v_xp_required;
  END IF;

  v_new_level := v_tech.level + 1;
  v_new_xp := GREATEST(0, v_tech.current_xp - v_xp_required);

  UPDATE public.alliance_tech_progress
     SET level = v_new_level,
         current_xp = v_new_xp,
         updated_at = now()
   WHERE alliance_id = v_member.alliance_id
     AND tech_key = p_tech_key;

  -- If alliance_capacity leveled up, increase alliance max_members by +2 immediately!
  IF p_tech_key = 'alliance_capacity' THEN
    UPDATE public.alliances
       SET max_members = COALESCE(max_members, 20) + 2,
           updated_at = now()
     WHERE id = v_member.alliance_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'tech_key', p_tech_key,
    'new_level', v_new_level,
    'current_xp', v_new_xp
  );
END;
$$;

-- 6. Buy Alliance Shop Item RPC (Contribution Points -> player_bag_items)
CREATE OR REPLACE FUNCTION public.buy_alliance_shop_item(
  p_item_key text,
  p_quantity integer DEFAULT 1
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_member record;
  v_unit_cost bigint;
  v_total_cost bigint;
  v_remaining_points bigint;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 50 THEN
    RAISE EXCEPTION 'الكمية يجب أن تكون بين 1 و 50.';
  END IF;

  v_unit_cost := CASE p_item_key
    WHEN 'shield_4h'        THEN 1500
    WHEN 'shield_8h'        THEN 2800
    WHEN 'anti_spy_8h'      THEN 1200
    WHEN 'atk_boost_15_8h'  THEN 1800
    WHEN 'def_boost_15_8h'  THEN 1800
    WHEN 'city_relocate'    THEN 3500
    WHEN 'speedup_60m'      THEN 1000
    WHEN 'march_speedup_25' THEN  800
    ELSE NULL
  END;

  IF v_unit_cost IS NULL THEN
    RAISE EXCEPTION 'هذا العنصر غير متوفر في متجر التحالف.';
  END IF;

  v_total_cost := v_unit_cost * p_quantity;

  SELECT *
    INTO v_member
    FROM public.alliance_members
   WHERE user_id = v_uid
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'لست عضواً في أي تحالف.';
  END IF;

  IF COALESCE(v_member.contribution_points, 0) < v_total_cost THEN
    RAISE EXCEPTION 'نقاط التبرع غير كافية (المطلوب % نقطة).', v_total_cost;
  END IF;

  v_remaining_points := v_member.contribution_points - v_total_cost;

  UPDATE public.alliance_members
     SET contribution_points = v_remaining_points
   WHERE alliance_id = v_member.alliance_id
     AND user_id = v_uid;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES (v_uid, p_item_key, p_quantity, now())
  ON CONFLICT (user_id, item_key)
  DO UPDATE SET
    quantity = player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = now();

  RETURN jsonb_build_object(
    'success', true,
    'item_key', p_item_key,
    'quantity', p_quantity,
    'total_cost', v_total_cost,
    'remaining_points', v_remaining_points
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_alliance_tech_and_shop() TO authenticated;
GRANT EXECUTE ON FUNCTION public.donate_to_alliance_tech(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_alliance_tech(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.buy_alliance_shop_item(text, integer) TO authenticated;

COMMIT;
