-- ============================================================================
-- Step 6.21: Expand Hero System to 16 Heroes + 4th Tactical Skill (3*) +
--            Independent Skill Level Upgrades (Lv.1-10) + Hero Synergy
-- ============================================================================

-- 1. Ensure hero_configs accepts both modern and legacy unit_class keys
ALTER TABLE public.hero_configs
  DROP CONSTRAINT IF EXISTS hero_configs_unit_class_check;

ALTER TABLE public.hero_configs
  ADD CONSTRAINT hero_configs_unit_class_check
  CHECK (unit_class IN ('guards', 'hackers', 'media', 'infantry', 'snipers', 'war_machines', 'cargo'));

-- 2. Add skill_levels JSONB column on player_heroes (Lv.1..10 per skill)
ALTER TABLE public.player_heroes
  ADD COLUMN IF NOT EXISTS skill_levels jsonb NOT NULL DEFAULT '{}'::jsonb;

-- 3. Seed Hero Skill Manual into bag_item_catalog
INSERT INTO public.bag_item_catalog (
  item_key, category, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, rarity, sort_order, is_usable
)
VALUES (
  'hero_skill_book',
  'hero',
  'كتاب مهارات الأبطال',
  'Hero Skill Manual',
  'يُستخدم في قاعة الأبطال لترقية مستوى مهارات الأبطال (من Lv.1 حتى Lv.10).',
  'Used in Heroes Hall to upgrade hero skill levels from Lv.1 up to Lv.10.',
  'hero_skill_book',
  1,
  'rare',
  54,
  false
)
ON CONFLICT (item_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  description_ar = EXCLUDED.description_ar,
  description_en = EXCLUDED.description_en,
  rarity = EXCLUDED.rarity,
  sort_order = EXCLUDED.sort_order;

-- 4. Seed the 8 New Heroes (Total 16 Heroes — 4 per Military Class)
INSERT INTO public.hero_configs (
  hero_key, unit_class, rarity, is_starter, recruit_shards,
  name_ar, name_en, title_ar, title_en, lore_ar, lore_en,
  skill1_key, skill1_name_ar, skill1_name_en, skill1_stat, skill1_base_bps, skill1_step_bps,
  skill2_key, skill2_name_ar, skill2_name_en, skill2_stat, skill2_base_bps, skill2_step_bps,
  skill3_key, skill3_name_ar, skill3_name_en, skill3_stat, skill3_base_bps, skill3_step_bps,
  sort_order
)
VALUES
  (
    'hero_infantry_khalid', 'infantry', 'legendary', false, 10,
    'اللواء خالد الصاعقة', 'Gen. Khalid Thunderbolt',
    'سيد الاقتحام الخاطف', 'Master of Rapid Assault',
    'قائد قوات الصاعقة المحمولة؛ يشتهر بمناوراته السريعة التي تربك خطوط القناصة وتقود الحشود الهجومية.',
    'Commander of airborne shock infantry who overwhelms sniper lines with blazing strike tempo.',
    'khalid_shock_tempo', 'إيقاع الصاعقة', 'Thunderbolt Tempo', 'infantry_speed_bps', 750, 200,
    'khalid_evasive_flank', 'التفاف المناورة', 'Evasive Flank', 'infantry_evasion_bps', 650, 180,
    'khalid_suppress_snipers', 'كبح نيران القناصة', 'Sniper Suppression', 'debuff_enemy_snipers_attack_bps', 500, 160,
    9
  ),
  (
    'hero_infantry_amira', 'infantry', 'epic', false, 10,
    'العقيدة أميرة الحصن', 'Col. Amira Bastion',
    'حارسة المستشفى والحامية', 'Warden of Garrison & Triage',
    'خبيرة الدفاع الطبي والميداني؛ ترفع صمود الحامية وتوسّع سعة المستشفى وتسرّع تعافي الجرحى بعد المعارك.',
    'Combat triage strategist who fortifies city garrisons while expanding hospital capacity and healing.',
    'amira_bastion_wall', 'تشكيل الحصن المنيع', 'Bastion Formation', 'infantry_defense_bps', 650, 180,
    'amira_field_hospital', 'توسعة المستشفى الميداني', 'Field Triage Expansion', 'hospital_capacity_bps', 800, 220,
    'amira_garrison_vitality', 'صمود حامية العاصمة', 'Capital Garrison Vitality', 'garrison_vitality_bps', 600, 160,
    10
  ),
  (
    'hero_snipers_rami', 'snipers', 'legendary', false, 10,
    'النقيب رامي الصقر', 'Capt. Rami Falcon',
    'قناص المدى البعيد', 'Long-Range Falcon Marksman',
    'أدق قناص تكتيكي في القطاع؛ يخترق تشكيلات المشاة المدرعة ويقود مسيرات قنص خاطفة عالية السرعة.',
    'Supreme long-range marksman specialized in dismantling enemy Infantry armor with rapid strike marches.',
    'rami_falcon_round', 'طلقة الصقر الخارقة', 'Falcon Piercing Round', 'snipers_attack_bps', 800, 220,
    'rami_shred_infantry', 'تفتيت دروع المشاة', 'Infantry Armor Shred', 'debuff_enemy_infantry_defense_bps', 650, 180,
    'rami_overwatch_tempo', 'تلقيم فائق السرعة', 'Hyper Bolt Cycle', 'snipers_speed_bps', 650, 180,
    11
  ),
  (
    'hero_snipers_dina', 'snipers', 'epic', false, 10,
    'الخبيرة دينا الرصد', 'Specialist Dina Recon',
    'سيدة الرصد الحراري', 'Thermal Recon Director',
    'متخصصة الاستطلاع الحراري وكشف الكمائن؛ تلغي تفادي قوات الخصم وتحمي القناصة أثناء الانتشار الميداني.',
    'Thermal optics expert who strips enemy evasion and fortifies sniper squads on extended deployments.',
    'dina_thermal_cover', 'ساتر الرصد الحراري', 'Thermal Cover', 'snipers_defense_bps', 650, 180,
    'dina_anti_evasion', 'تعطيل تفادي الخصم', 'Target Lock Override', 'debuff_enemy_evasion_bps', 600, 160,
    'dina_sniper_endurance', 'ثبات فرق القنص', 'Sniper Endurance', 'snipers_vitality_bps', 600, 160,
    12
  ),
  (
    'hero_war_machines_faisal', 'war_machines', 'legendary', false, 10,
    'المشير فيصل الجبار', 'Marshal Faisal Titan',
    'سيد الدبابات الثقيلة', 'Lord of Heavy Armor',
    'قائد ألوية الدبابات والمدفعية الثقيلة؛ يقود أكبر الحشود المدرعة لتحطيم الحصون وإسقاط العواصم.',
    'Supreme armored marshal leading colossal tank rallies capable of shattering fortified capitals.',
    'faisal_titan_cannon', 'مدفعية الجبار الثقيلة', 'Titan Heavy Cannon', 'war_machines_attack_bps', 850, 220,
    'faisal_composite_hull', 'هياكل التيتانيوم الثقيلة', 'Titan Chassis', 'war_machines_vitality_bps', 700, 200,
    'faisal_siege_barrage', 'قصف الحصار الساحق', 'Crushing Siege Barrage', 'siege_attack_bps', 700, 200,
    13
  ),
  (
    'hero_war_machines_reem', 'war_machines', 'epic', false, 10,
    'المهندسة ريم الدرع', 'Engineer Reem Aegis',
    'مهندسة التدريع والصيانة', 'Chief Armor Engineer',
    'عبقرية التصفيح الميداني؛ تسرّع تصنيع المدرعات وتزود آلات الحرب بدروع نشطة وتفادي تكتيكي.',
    'Master armor engineer accelerating War Machines production while reinforcing active plating and evasion.',
    'reem_aegis_plate', 'تصفيح الدرع النشط', 'Active Aegis Plating', 'war_machines_defense_bps', 700, 180,
    'reem_reactive_dodge', 'منظومة التفادي التفاعلي', 'Reactive Counter-Dodge', 'war_machines_evasion_bps', 600, 160,
    'reem_field_repair', 'صيانة الميدان السريعة', 'Battlefield Repair', 'heal_speed_bps', 600, 160,
    14
  ),
  (
    'hero_cargo_sami', 'cargo', 'legendary', false, 10,
    'الرائد سامي الممول', 'Maj. Sami Financier',
    'مهندس الثروة والغنائم', 'Architect of Wealth & Spoils',
    'خبير التمويل الاستراتيجي والغنائم؛ يضاعف حمولة القوافل ويزيد عوائد البنك وجمع الموارد من الخريطة.',
    'Strategic financier maximizing convoy haul capacity, World Map gathering, and city treasury revenue.',
    'sami_imperial_haul', 'قوافل الخزينة الملكية', 'Imperial Treasury Haul', 'cargo_load_bps', 900, 240,
    'sami_harvest_yield', 'استخلاص الحقول الأقصى', 'Peak Field Extraction', 'gather_speed_bps', 800, 220,
    'sami_armed_escort', 'حراسة الغنائم المسلحة', 'Armed Spoils Escort', 'cargo_attack_bps', 650, 180,
    15
  ),
  (
    'hero_cargo_yara', 'cargo', 'epic', false, 10,
    'القائدة يارا السريعة', 'Cmdr. Yara Swift',
    'سيدة القوافل الخاطفة', 'Mistress of Swift Convoys',
    'قائدة القوافل السريعة؛ تتفادى الكمائن بمهارة وتصل لحقول الموارد وتعود منها في زمن قياسي.',
    'High-speed convoy commander evading ambushes and completing resource runs in record time.',
    'yara_evasive_route', 'مناورة الإفلات السريع', 'Evasive Convoy Maneuver', 'cargo_evasion_bps', 700, 180,
    'yara_turbo_convoy', 'محركات القافلة الفائقة', 'Turbo Convoy Drive', 'march_speed_bps', 750, 200,
    'yara_reinforced_fleet', 'تدريع الأسطول السريع', 'Swift Fleet Vitality', 'cargo_vitality_bps', 600, 160,
    16
  )
ON CONFLICT (hero_key) DO UPDATE SET
  unit_class = EXCLUDED.unit_class,
  rarity = EXCLUDED.rarity,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  title_ar = EXCLUDED.title_ar,
  title_en = EXCLUDED.title_en,
  lore_ar = EXCLUDED.lore_ar,
  lore_en = EXCLUDED.lore_en,
  sort_order = EXCLUDED.sort_order;

-- 5. Extend _build_heroes_payload_locked to return skill_books count & 24h free cooldown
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
  v_skill_books int := 0;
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
    v_next_free_summon := v_last_free_summon + interval '24 hours';
    v_free_ready := (v_now >= v_next_free_summon);
  END IF;

  IF to_regclass('public.player_bag_items') IS NOT NULL THEN
    SELECT
      COALESCE(MAX(CASE WHEN item_key = 'hero_shard_generic' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_xp_book_small' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_xp_book_large' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_skill_book' THEN quantity END), 0)::int,
      COALESCE(MAX(CASE WHEN item_key = 'hero_recruit_ticket' THEN quantity END), 0)::int
    INTO v_generic_shards, v_small_books, v_large_books, v_skill_books, v_recruit_tickets
    FROM public.player_bag_items
    WHERE user_id = p_user_id
      AND item_key IN (
        'hero_shard_generic',
        'hero_xp_book_small',
        'hero_xp_book_large',
        'hero_skill_book',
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
    'skill_books', v_skill_books,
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

-- 6. Server-Authoritative Hero Skill Level Upgrade RPC (Lv.1 -> Lv.10)
CREATE OR REPLACE FUNCTION public.upgrade_hero_skill(
  p_hero_key text,
  p_skill_key text,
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
  v_hero_key text := lower(trim(COALESCE(p_hero_key, '')));
  v_skill_key text := lower(trim(COALESCE(p_skill_key, '')));
  v_existing jsonb;
  v_hero public.player_heroes%ROWTYPE;
  v_current_lv int := 1;
  v_cost int := 2;
  v_books int := 0;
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

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_hero
  FROM public.player_heroes
  WHERE user_id = v_user_id AND hero_key = v_hero_key
  FOR UPDATE;

  IF NOT FOUND OR NOT v_hero.is_unlocked THEN
    RAISE EXCEPTION 'HERO_LOCKED:Hero must be unlocked before upgrading skills';
  END IF;

  v_current_lv := GREATEST(1, COALESCE((v_hero.skill_levels ->> v_skill_key)::int, 1));
  IF v_current_lv >= 10 THEN
    RAISE EXCEPTION 'MAX_SKILL_LEVEL:Skill already at maximum level 10';
  END IF;

  v_cost := v_current_lv * 2;

  SELECT COALESCE(quantity, 0)::int INTO v_books
  FROM public.player_bag_items
  WHERE user_id = v_user_id AND item_key = 'hero_skill_book'
  FOR UPDATE;

  IF COALESCE(v_books, 0) >= v_cost THEN
    UPDATE public.player_bag_items
    SET quantity = quantity - v_cost,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = 'hero_skill_book';
  ELSIF v_hero.shards >= v_cost THEN
    UPDATE public.player_heroes
    SET shards = shards - v_cost,
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_hero_key;
  ELSE
    RAISE EXCEPTION 'INSUFFICIENT_SKILL_BOOKS:Need % Hero Skill Manuals or Hero Shards', v_cost;
  END IF;

  UPDATE public.player_heroes
  SET skill_levels = COALESCE(skill_levels, '{}'::jsonb) || jsonb_build_object(v_skill_key, v_current_lv + 1),
      updated_at = v_now
  WHERE user_id = v_user_id AND hero_key = v_hero_key;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'upgraded_skill_key', v_skill_key,
    'new_skill_level', v_current_lv + 1
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'upgrade_hero_skill', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.upgrade_hero_skill(text, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.upgrade_hero_skill(text, text, uuid) TO authenticated;
