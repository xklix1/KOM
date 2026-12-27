-- Step 6.61: Story Chapters (5 Chapters) & Mandatory Chapter 1 Guided FTUE

CREATE TABLE IF NOT EXISTS public.player_story_chapters (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  current_chapter integer NOT NULL DEFAULT 1 CHECK (current_chapter >= 1 AND current_chapter <= 6),
  ftue_welcome_seen boolean NOT NULL DEFAULT false,
  avatar_customized boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.player_chapter_mission_claims (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  chapter_no integer NOT NULL,
  mission_key text NOT NULL,
  claimed_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, chapter_no, mission_key)
);

CREATE TABLE IF NOT EXISTS public.player_chapter_completions (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  chapter_no integer NOT NULL,
  completed_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, chapter_no)
);

ALTER TABLE public.player_story_chapters ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_chapter_mission_claims ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_chapter_completions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "story_chapters_self_read" ON public.player_story_chapters;
CREATE POLICY "story_chapters_self_read"
  ON public.player_story_chapters FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "chapter_mission_claims_self_read" ON public.player_chapter_mission_claims;
CREATE POLICY "chapter_mission_claims_self_read"
  ON public.player_chapter_mission_claims FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "chapter_completions_self_read" ON public.player_chapter_completions;
CREATE POLICY "chapter_completions_self_read"
  ON public.player_chapter_completions FOR SELECT USING (auth.uid() = user_id);

-- Mark FTUE welcome briefing seen
CREATE OR REPLACE FUNCTION public.mark_ftue_welcome_seen()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  INSERT INTO public.player_story_chapters (user_id, ftue_welcome_seen)
  VALUES (v_uid, true)
  ON CONFLICT (user_id)
  DO UPDATE SET ftue_welcome_seen = true, updated_at = now();

  RETURN jsonb_build_object('ok', true);
END;
$$;

GRANT EXECUTE ON FUNCTION public.mark_ftue_welcome_seen() TO authenticated;

-- Mark avatar customization tutorial mission complete
CREATE OR REPLACE FUNCTION public.mark_chapter_avatar_customized()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  INSERT INTO public.player_story_chapters (user_id, avatar_customized)
  VALUES (v_uid, true)
  ON CONFLICT (user_id)
  DO UPDATE SET avatar_customized = true, updated_at = now();

  RETURN jsonb_build_object('ok', true);
END;
$$;

GRANT EXECUTE ON FUNCTION public.mark_chapter_avatar_customized() TO authenticated;

-- Internal mission evaluator for chapters 1..5
CREATE OR REPLACE FUNCTION public._evaluate_chapter_missions(
  p_user_id uuid,
  p_chapter_no integer
)
RETURNS TABLE (
  mission_key text,
  title_ar text,
  guide_text_ar text,
  progress bigint,
  target bigint,
  reward_bullion int,
  reward_cash bigint,
  reward_item_key text,
  reward_item_qty int,
  nav_action text,
  sword_target text,
  sort_order int
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_hq_lv int := 1;
  v_inf_lv int := 0;
  v_snp_lv int := 0;
  v_wm_lv int := 0;
  v_res_lv int := 0;
  v_hosp_lv int := 0;
  v_wall_lv int := 1;
  v_inf_units bigint := 0;
  v_total_units bigint := 0;
  v_heroes_count int := 0;
  v_max_hero_lv int := 0;
  v_rebel_attacks int := 0;
  v_ally_supplies int := 0;
  v_has_alliance int := 0;
  v_equipped_gear int := 0;
  v_research_sum int := 0;
  v_power bigint := 0;
  v_cash bigint := 0;
  v_collected_cash bigint := 0;
  v_avatar_done int := 0;
BEGIN
  SELECT COALESCE(MAX(CASE WHEN building_key = 'parent_hq' THEN level END), 1),
         COALESCE(MAX(CASE WHEN building_key = 'infantry_barracks' THEN level END), 0),
         COALESCE(MAX(CASE WHEN building_key = 'snipers_barracks' THEN level END), 0),
         COALESCE(MAX(CASE WHEN building_key = 'war_machines_barracks' THEN level END), 0),
         COALESCE(MAX(CASE WHEN building_key = 'research_center' THEN level END), 0),
         COALESCE(MAX(CASE WHEN building_key = 'hospital' THEN level END), 0)
    INTO v_hq_lv, v_inf_lv, v_snp_lv, v_wm_lv, v_res_lv, v_hosp_lv
    FROM public.player_buildings
   WHERE user_id = p_user_id OR player_id = p_user_id;

  SELECT COALESCE(SUM(CASE WHEN lower(unit_type) = 'infantry' THEN COALESCE(ready_count,0) + COALESCE(training_count,0) + COALESCE(marching_count,0) + COALESCE(wounded_count,0) ELSE 0 END), 0),
         COALESCE(SUM(COALESCE(ready_count,0) + COALESCE(training_count,0) + COALESCE(marching_count,0) + COALESCE(wounded_count,0)), 0)
    INTO v_inf_units, v_total_units
    FROM public.player_units
   WHERE user_id = p_user_id;

  SELECT GREATEST(v_inf_units, COALESCE(MAX(dqp.progress), 0))
    INTO v_inf_units
    FROM public.player_daily_quest_progress dqp
   WHERE dqp.user_id = p_user_id AND dqp.quest_key = 'train_infantry_1';

  SELECT COUNT(*) FILTER (WHERE is_unlocked = true),
         COALESCE(MAX(level), 0)
    INTO v_heroes_count, v_max_hero_lv
    FROM public.player_heroes
   WHERE user_id = p_user_id;

  SELECT COUNT(*)
    INTO v_rebel_attacks
    FROM public.world_marches
   WHERE owner_user_id = p_user_id
     AND (lower(COALESCE(march_type, '')) IN ('attack_npc', 'attack_rebel', 'hunt_rebel', 'rebel')
          OR COALESCE(target_label, '') ILIKE '%rebel%'
          OR COALESCE(target_label, '') ILIKE '%متمرد%');

  SELECT COUNT(*)
    INTO v_ally_supplies
    FROM public.alliance_supply_convoys
   WHERE sender_id = p_user_id;

  SELECT CASE WHEN EXISTS (SELECT 1 FROM public.alliance_members WHERE user_id = p_user_id) THEN 1 ELSE 0 END
    INTO v_has_alliance;

  SELECT COALESCE(COUNT(*), 0)
    INTO v_equipped_gear
    FROM public.player_gear
   WHERE user_id = p_user_id AND is_equipped = true;

  SELECT COALESCE(SUM(level), 0)
    INTO v_research_sum
    FROM public.player_science_research
   WHERE user_id = p_user_id;

  SELECT COALESCE(power_score, 0),
         COALESCE(cash, 0),
         CASE WHEN COALESCE(avatar_id, '') <> '' THEN 1 ELSE 0 END
    INTO v_power, v_cash, v_avatar_done
    FROM public.player_profiles
   WHERE id = p_user_id;

  SELECT COALESCE(MAX(dqp.progress), 0)
    INTO v_collected_cash
    FROM public.player_daily_quest_progress dqp
   WHERE dqp.user_id = p_user_id AND dqp.quest_key = 'collect_cash';

  v_cash := GREATEST(v_cash, v_collected_cash);

  SELECT COALESCE(wall_level, 1)
    INTO v_wall_lv
    FROM public.player_city_defenses
   WHERE user_id = p_user_id;

  IF v_avatar_done = 0 THEN
    SELECT CASE WHEN COALESCE(avatar_customized, false) THEN 1 ELSE 0 END
      INTO v_avatar_done
      FROM public.player_story_chapters
     WHERE user_id = p_user_id;
  END IF;

  IF p_chapter_no = 1 THEN
    RETURN QUERY VALUES
      ('ch1_hq_lv2', 'ترقية الشركة الأم للمستوى 2', 'اضغط على «الشركة الأم» في منتصف المدينة لترقيتها إلى المستوى 2 وفتح قدرات جديدة.', LEAST(v_hq_lv, 2)::bigint, 2::bigint, 0, 150000::bigint, 'speedup_15m', 2, 'upgrade_hq', 'hq_center', 1),
      ('ch1_train_infantry', 'تجنيد 10 جنود مشاة', 'الآن نحتاج لجيش يحمي مدينتنا! اضغط على «ثكنة المشاة» ودرّب 10 جنود.', LEAST(v_inf_units, 10)::bigint, 10::bigint, 0, 120000::bigint, 'speedup_train_15m', 2, 'train_infantry', 'barracks', 2),
      ('ch1_recruit_hero', 'تجنيد بطل لقيادة قواتك', 'الأبطال يضاعفون قوة جيشك! اضغط على زر «الأبطال» بالأسفل لتجنيد أول بطل.', LEAST(v_heroes_count, 1)::bigint, 1::bigint, 0, 150000::bigint, 'hero_shard_generic', 3, 'open_heroes', 'dock_heroes', 3),
      ('ch1_collect_res', 'تأمين موارد المدينة (50K كاش)', 'الموارد هي عصب الإمبراطورية! اضغط على «تحصيل الكل» لجمع أرباح مدينتك.', LEAST(v_cash, 50000)::bigint, 50000::bigint, 0, 120000::bigint, 'speedup_15m', 2, 'collect_resources', 'collect_pill', 4),
      ('ch1_avatar_profile', 'تخصيص صورتك المصغرة (ملف القائد)', 'اضغط على صورتك أعلى اليمين لاختيار صورة بطل مميزة لملفك الشخصي!', COALESCE(v_avatar_done, 0)::bigint, 1::bigint, 0, 100000::bigint, 'speedup_15m', 2, 'open_profile', 'top_avatar', 5),
      ('ch1_attack_rebel', 'مهاجمة معسكر متمردين على الخريطة', 'حان وقت أول معركة! اضغط على زر «الخريطة» أسفل اليمين وهاجم معسكر متمردين.', LEAST(v_rebel_attacks, 1)::bigint, 1::bigint, 0, 200000::bigint, 'hero_recruit_ticket', 1, 'attack_rebels', 'dock_map', 6);
  ELSIF p_chapter_no = 2 THEN
    RETURN QUERY VALUES
      ('ch2_hq_lv4', 'ترقية الشركة الأم للمستوى 4', 'ارفع مستوى الشركة الأم إلى 4 لتوسيع حدود مدينتك.', LEAST(v_hq_lv, 4)::bigint, 4::bigint, 0, 250000::bigint, 'speedup_60m', 1, 'upgrade_hq', 'hq_center', 1),
      ('ch2_inf_lv3', 'ترقية ثكنة المشاة للمستوى 3', 'طوّر ثكنة المشاة لفتح فئات جنود أقوى.', LEAST(v_inf_lv, 3)::bigint, 3::bigint, 0, 200000::bigint, 'speedup_train_15m', 3, 'train_infantry', 'barracks', 2),
      ('ch2_sniper_lv2', 'تطوير أكاديمية القناصة للمستوى 2', 'القناصة يخترقون دفاعات العدو من بعيد.', LEAST(v_snp_lv, 2)::bigint, 2::bigint, 0, 200000::bigint, 'speedup_15m', 3, 'train_snipers', 'barracks', 3),
      ('ch2_research_lv2', 'تطوير مركز الأبحاث للمستوى 2', 'العلوم والتكنولوجيا تصنع الفارق في المعارك.', LEAST(v_res_lv, 2)::bigint, 2::bigint, 0, 200000::bigint, 'speedup_research_15m', 3, 'open_research', 'hq_center', 4),
      ('ch2_rebels_3', 'مهاجمة 3 معسكرات متمردين', 'طهّر محيط مدينتك من المتمردين واغنم مواردهم.', LEAST(v_rebel_attacks, 3)::bigint, 3::bigint, 0, 250000::bigint, 'hero_shard_generic', 4, 'attack_rebels', 'dock_map', 5);
  ELSIF p_chapter_no = 3 THEN
    RETURN QUERY VALUES
      ('ch3_hq_lv6', 'ترقية الشركة الأم للمستوى 6', 'ارتقِ بمدينتك إلى المستوى 6 لفتح منشآت متقدمة.', LEAST(v_hq_lv, 6)::bigint, 6::bigint, 0, 400000::bigint, 'speedup_60m', 2, 'upgrade_hq', 'hq_center', 1),
      ('ch3_wall_lv4', 'تطوير السور الدفاعي للمستوى 4', 'حصّن سور مدينتك ضد هجمات الأعداء.', LEAST(v_wall_lv, 4)::bigint, 4::bigint, 0, 300000::bigint, 'shield_8h', 1, 'open_defense', 'hud_defense', 2),
      ('ch3_hosp_lv3', 'تطوير المستشفى للمستوى 3', 'ارفع سعة المستشفى لحماية جرحى المعارك.', LEAST(v_hosp_lv, 3)::bigint, 3::bigint, 0, 300000::bigint, 'speedup_heal_15m', 4, 'open_hospital', 'hq_center', 3),
      ('ch3_alliance', 'الانضمام إلى تحالف أو تأسيسه', 'القوة في الاتحاد — انضم لتحالف لمساعدة حلفائك.', v_has_alliance::bigint, 1::bigint, 0, 400000::bigint, 'hero_recruit_ticket', 2, 'open_alliance', 'dock_alliance', 4),
      ('ch3_gear', 'تجهيز قطعة عتاد عسكري', 'جهّز عتاد القائد لرفع هجومك ودفاعك.', LEAST(v_equipped_gear, 1)::bigint, 1::bigint, 0, 300000::bigint, 'speedup_60m', 2, 'open_profile', 'top_avatar', 5);
  ELSIF p_chapter_no = 4 THEN
    RETURN QUERY VALUES
      ('ch4_hq_lv8', 'ترقية الشركة الأم للمستوى 8', 'استعد لحروب الممالك بترقية الشركة الأم للمستوى 8.', LEAST(v_hq_lv, 8)::bigint, 8::bigint, 0, 600000::bigint, 'speedup_60m', 3, 'upgrade_hq', 'hq_center', 1),
      ('ch4_wm_lv4', 'تطوير قاعدة آلات الحرب للمستوى 4', 'آلات الحرب تمنحك تفوقاً ساحقاً في المعارك.', LEAST(v_wm_lv, 4)::bigint, 4::bigint, 0, 500000::bigint, 'speedup_train_60m', 2, 'train_war_machines', 'barracks', 2),
      ('ch4_hero_lv10', 'رفع مستوى بطل إلى 10', 'طوّر بطلك الأساسي ليقود جحافل الجيش.', LEAST(v_max_hero_lv, 10)::bigint, 10::bigint, 0, 500000::bigint, 'hero_skill_book', 2, 'open_heroes', 'dock_heroes', 3),
      ('ch4_ally_supply', 'إرسال موارد مساعدة لحليف', 'ادعم حليفك بقافلة موارد على خريطة العالم.', LEAST(v_ally_supplies, 1)::bigint, 1::bigint, 0, 500000::bigint, 'speedup_60m', 2, 'send_ally_supply', 'dock_map', 4),
      ('ch4_rebels_5', 'مهاجمة 5 معسكرات متمردين', 'أثبت هيمنتك على خريطة العالم.', LEAST(v_rebel_attacks, 5)::bigint, 5::bigint, 0, 600000::bigint, 'hero_recruit_ticket', 2, 'attack_rebels', 'dock_map', 5);
  ELSE
    RETURN QUERY VALUES
      ('ch5_hq_lv10', 'ترقية الشركة الأم للمستوى 10', 'الوصول للمستوى 10 يفتح أبواب السيادة الإمبراطورية.', LEAST(v_hq_lv, 10)::bigint, 10::bigint, 0, 1200000::bigint, 'speedup_3h', 2, 'upgrade_hq', 'hq_center', 1),
      ('ch5_power_50k', 'الوصول إلى قوة 50,000', 'ارفع قوتك العسكرية والاقتصادية إلى 50,000.', LEAST(v_power, 50000)::bigint, 50000::bigint, 0, 1200000::bigint, 'hero_shard_generic', 10, 'upgrade_hq', 'hq_center', 2),
      ('ch5_units_200', 'امتلاك 200 جندي في جيشك', 'كوّن جيشاً مهيباً يرهب الخصوم.', LEAST(v_total_units, 200)::bigint, 200::bigint, 0, 1000000::bigint, 'speedup_train_60m', 3, 'train_infantry', 'barracks', 3),
      ('ch5_research_5', 'إكمال 5 مستويات أبحاث علمية', 'استثمر في شجرة العلوم لتقوية إمبراطوريتك.', LEAST(v_research_sum, 5)::bigint, 5::bigint, 0, 1000000::bigint, 'speedup_research_60m', 3, 'open_research', 'hq_center', 4),
      ('ch5_rebels_10', 'مهاجمة 10 معسكرات متمردين', 'أحكم قبضتك على أراضي الإمبراطورية.', LEAST(v_rebel_attacks, 10)::bigint, 10::bigint, 0, 1200000::bigint, 'hero_recruit_ticket', 3, 'attack_rebels', 'dock_map', 5);
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_story_chapters_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_row record;
  v_chapter int := 1;
  v_welcome_seen boolean := false;
  v_all_completed boolean := false;
  v_chapter_title text;
  v_grand_reward text;
  v_missions jsonb;
  v_claimed_count int := 0;
  v_total_count int := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  INSERT INTO public.player_story_chapters (user_id)
  VALUES (v_uid)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT current_chapter, ftue_welcome_seen
    INTO v_row
    FROM public.player_story_chapters
   WHERE user_id = v_uid;

  v_chapter := COALESCE(v_row.current_chapter, 1);
  v_welcome_seen := COALESCE(v_row.ftue_welcome_seen, false);

  IF v_chapter > 5 THEN
    v_all_completed := true;
    v_chapter := 5;
  END IF;

  v_chapter_title := CASE v_chapter
    WHEN 1 THEN 'الفصل 1: فجر الإمبراطورية'
    WHEN 2 THEN 'الفصل 2: توسيع القوة'
    WHEN 3 THEN 'الفصل 3: تأمين الإمبراطورية'
    WHEN 4 THEN 'الفصل 4: حرب الممالك'
    ELSE 'الفصل 5: السيادة الإمبراطورية'
  END;

  v_grand_reward := CASE v_chapter
    WHEN 1 THEN '5 مفاتيح تجنيد • 10 شظايا بطل • 4× مسرّع 60د • 500K كاش وغذاء'
    WHEN 2 THEN '6 مفاتيح تجنيد • 15 شظية بطل • 5× مسرّع 60د • 1M كاش وغذاء'
    WHEN 3 THEN '8 مفاتيح تجنيد • درع 24س • 6× مسرّع 60د • 2M كاش وغذاء'
    WHEN 4 THEN '10 مفاتيح تجنيد • 5 كتب مهارة • 4× مسرّع 3س • 3M كاش وغذاء'
    ELSE '20 مفتاح تجنيد • 40 شظية بطل • 8× مسرّع 3س • 5M كاش وغذاء'
  END;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'mission_key', m.mission_key,
      'title_ar', m.title_ar,
      'guide_text_ar', m.guide_text_ar,
      'progress', m.progress,
      'target', m.target,
      'claimed', (cl.mission_key IS NOT NULL),
      'reward_bullion', m.reward_bullion,
      'reward_cash', m.reward_cash,
      'reward_item_key', m.reward_item_key,
      'reward_item_qty', m.reward_item_qty,
      'nav_action', m.nav_action,
      'sword_target', m.sword_target
    ) ORDER BY m.sort_order
  ), '[]'::jsonb),
  COUNT(*) FILTER (WHERE cl.mission_key IS NOT NULL),
  COUNT(*)
    INTO v_missions, v_claimed_count, v_total_count
    FROM public._evaluate_chapter_missions(v_uid, v_chapter) m
    LEFT JOIN public.player_chapter_mission_claims cl
      ON cl.user_id = v_uid
     AND cl.chapter_no = v_chapter
     AND cl.mission_key = m.mission_key;

  RETURN jsonb_build_object(
    'current_chapter', v_chapter,
    'chapter_title_ar', v_chapter_title,
    'grand_reward_ar', v_grand_reward,
    'ftue_welcome_seen', v_welcome_seen,
    'is_mandatory_chapter', (v_chapter = 1 AND NOT v_all_completed),
    'all_chapters_completed', v_all_completed,
    'claimed_missions_count', v_claimed_count,
    'total_missions_count', v_total_count,
    'can_claim_chapter_reward', (NOT v_all_completed AND v_total_count > 0 AND v_claimed_count >= v_total_count),
    'missions', v_missions
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_story_chapters_state() TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_chapter_mission(
  p_chapter_no integer,
  p_mission_key text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_m record;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.player_chapter_mission_claims
    WHERE user_id = v_uid AND chapter_no = p_chapter_no AND mission_key = p_mission_key
  ) THEN
    RAISE EXCEPTION 'تم استلام مكافأة هذه المهمة مسبقاً.';
  END IF;

  SELECT * INTO v_m
    FROM public._evaluate_chapter_missions(v_uid, p_chapter_no)
   WHERE mission_key = p_mission_key;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'مهمة الفصل غير موجودة.';
  END IF;

  IF v_m.progress < v_m.target THEN
    RAISE EXCEPTION 'لم تكتمل المهمة بعد.';
  END IF;

  INSERT INTO public.player_chapter_mission_claims (user_id, chapter_no, mission_key)
  VALUES (v_uid, p_chapter_no, p_mission_key);

  UPDATE public.player_profiles
     SET bullion = bullion + v_m.reward_bullion,
         cash = cash + v_m.reward_cash,
         updated_at = now()
   WHERE id = v_uid;

  IF v_m.reward_item_key IS NOT NULL AND v_m.reward_item_qty > 0 THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity)
    VALUES (v_uid, v_m.reward_item_key, v_m.reward_item_qty)
    ON CONFLICT (user_id, item_key)
    DO UPDATE SET quantity = player_bag_items.quantity + EXCLUDED.quantity, updated_at = now();
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'bullion_awarded', v_m.reward_bullion
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.claim_chapter_mission(integer, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_chapter_completion(p_chapter_no integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_total int := 0;
  v_claimed int := 0;
  v_bullion int := 500;
  v_cash bigint := 500000;
  v_food bigint := 500000;
  v_items jsonb := '{}'::jsonb;
  v_key text;
  v_qty int;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.player_chapter_completions
    WHERE user_id = v_uid AND chapter_no = p_chapter_no
  ) THEN
    RAISE EXCEPTION 'تم إكمال واستلام جائزة الفصل % مسبقاً.', p_chapter_no;
  END IF;

  SELECT COUNT(*), COUNT(*) FILTER (WHERE cl.mission_key IS NOT NULL)
    INTO v_total, v_claimed
    FROM public._evaluate_chapter_missions(v_uid, p_chapter_no) m
    LEFT JOIN public.player_chapter_mission_claims cl
      ON cl.user_id = v_uid AND cl.chapter_no = p_chapter_no AND cl.mission_key = m.mission_key;

  IF v_total = 0 OR v_claimed < v_total THEN
    RAISE EXCEPTION 'يجب استلام جميع مهام الفصل أولاً لإكمال الفصل.';
  END IF;

  IF p_chapter_no = 1 THEN
    v_bullion := 0; v_cash := 500000; v_food := 500000;
    v_items := '{"hero_recruit_ticket": 5, "hero_shard_generic": 10, "speedup_60m": 4}'::jsonb;
  ELSIF p_chapter_no = 2 THEN
    v_bullion := 0; v_cash := 1000000; v_food := 1000000;
    v_items := '{"hero_recruit_ticket": 6, "hero_shard_generic": 15, "speedup_60m": 5}'::jsonb;
  ELSIF p_chapter_no = 3 THEN
    v_bullion := 0; v_cash := 2000000; v_food := 2000000;
    v_items := '{"hero_recruit_ticket": 8, "shield_24h": 1, "speedup_60m": 6}'::jsonb;
  ELSIF p_chapter_no = 4 THEN
    v_bullion := 0; v_cash := 3000000; v_food := 3000000;
    v_items := '{"hero_recruit_ticket": 10, "hero_skill_book": 5, "speedup_3h": 4}'::jsonb;
  ELSE
    v_bullion := 0; v_cash := 5000000; v_food := 5000000;
    v_items := '{"hero_recruit_ticket": 20, "hero_shard_generic": 40, "speedup_3h": 8}'::jsonb;
  END IF;

  INSERT INTO public.player_chapter_completions (user_id, chapter_no)
  VALUES (v_uid, p_chapter_no);

  INSERT INTO public.player_story_chapters (user_id, current_chapter, ftue_welcome_seen)
  VALUES (v_uid, LEAST(p_chapter_no + 1, 6), true)
  ON CONFLICT (user_id)
  DO UPDATE SET
    current_chapter = GREATEST(player_story_chapters.current_chapter, LEAST(p_chapter_no + 1, 6)),
    ftue_welcome_seen = true,
    updated_at = now();

  UPDATE public.player_profiles
     SET bullion = bullion + v_bullion,
         cash = cash + v_cash,
         food = food + v_food,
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
    'completed_chapter', p_chapter_no,
    'next_chapter', LEAST(p_chapter_no + 1, 6),
    'bullion_awarded', v_bullion
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.claim_chapter_completion(integer) TO authenticated;
