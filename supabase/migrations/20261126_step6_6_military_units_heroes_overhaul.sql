-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.6
-- Military Units, Snipers, War Machines, Traps, Heroes & Science Overhaul
-- Idempotent, FK-safe, backward-compatible migration & RPC suite
-- ============================================================================

-- 1. Key Normalization Helpers (Zero-Downtime Legacy & Canonical Compatibility)
CREATE OR REPLACE FUNCTION public._normalize_unit_class(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'guards' THEN 'infantry'
    WHEN 'hackers' THEN 'snipers'
    WHEN 'media' THEN 'war_machines'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

CREATE OR REPLACE FUNCTION public._normalize_barracks_key(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'guards_barracks' THEN 'infantry_barracks'
    WHEN 'hackers_barracks' THEN 'snipers_barracks'
    WHEN 'media_barracks' THEN 'war_machines_barracks'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

CREATE OR REPLACE FUNCTION public._normalize_trap_type(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'legal_trap' THEN 'anti_armor_trap'
    WHEN 'legal_traps' THEN 'anti_armor_trap'
    WHEN 'anti_armor_traps' THEN 'anti_armor_trap'
    WHEN 'media_trap' THEN 'anti_sniper_trap'
    WHEN 'media_traps' THEN 'anti_sniper_trap'
    WHEN 'anti_sniper_traps' THEN 'anti_sniper_trap'
    WHEN 'financial_trap' THEN 'anti_infantry_trap'
    WHEN 'financial_traps' THEN 'anti_infantry_trap'
    WHEN 'anti_infantry_traps' THEN 'anti_infantry_trap'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

CREATE OR REPLACE FUNCTION public._normalize_hero_key(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'hero_guards_tariq' THEN 'hero_infantry_tariq'
    WHEN 'hero_guards_layla' THEN 'hero_infantry_layla'
    WHEN 'hero_hackers_zaid' THEN 'hero_snipers_zaid'
    WHEN 'hero_hackers_noor' THEN 'hero_snipers_noor'
    WHEN 'hero_media_karim' THEN 'hero_war_machines_karim'
    WHEN 'hero_media_salma' THEN 'hero_war_machines_salma'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

CREATE OR REPLACE FUNCTION public._normalize_science_tech_key(p_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_key, '')))
    WHEN 'mil_guards_attack' THEN 'mil_infantry_attack'
    WHEN 'mil_hackers_attack' THEN 'mil_snipers_attack'
    WHEN 'mil_media_attack' THEN 'mil_war_machines_attack'
    WHEN 'mil_guards_defense' THEN 'mil_infantry_defense'
    WHEN 'mil_hackers_defense' THEN 'mil_snipers_defense'
    WHEN 'mil_media_defense' THEN 'mil_war_machines_defense'
    WHEN 'mil_guards_hp' THEN 'mil_infantry_hp'
    WHEN 'mil_hackers_hp' THEN 'mil_snipers_hp'
    WHEN 'mil_media_hp' THEN 'mil_war_machines_hp'
    WHEN 'mil_guards_speed' THEN 'mil_infantry_speed'
    WHEN 'mil_hackers_speed' THEN 'mil_snipers_speed'
    WHEN 'mil_media_evasion' THEN 'mil_war_machines_evasion'
    WHEN 'mil_guards_train_speed' THEN 'mil_infantry_train_speed'
    WHEN 'mil_hackers_train_speed' THEN 'mil_snipers_train_speed'
    WHEN 'mil_media_train_speed' THEN 'mil_war_machines_train_speed'
    WHEN 'def_legal_traps' THEN 'dev_anti_armor_traps'
    WHEN 'dev_legal_traps' THEN 'dev_anti_armor_traps'
    WHEN 'def_media_traps' THEN 'dev_anti_sniper_traps'
    WHEN 'dev_media_traps' THEN 'dev_anti_sniper_traps'
    WHEN 'def_financial_traps' THEN 'dev_anti_infantry_traps'
    WHEN 'dev_financial_traps' THEN 'dev_anti_infantry_traps'
    WHEN 'aow_debuff_guards_def' THEN 'aow_debuff_infantry_def'
    WHEN 'aow_debuff_hackers_def' THEN 'aow_debuff_snipers_def'
    WHEN 'aow_debuff_media_def' THEN 'aow_debuff_war_machines_def'
    WHEN 'aow_debuff_guards_atk' THEN 'aow_debuff_infantry_atk'
    WHEN 'aow_debuff_hackers_atk' THEN 'aow_debuff_snipers_atk'
    ELSE lower(trim(COALESCE(p_key, '')))
  END;
$$;

-- 2. Defense Traps Columns Migration (legal/media/financial -> anti_armor/anti_sniper/anti_infantry)
DO $$
BEGIN
  IF to_regclass('public.player_city_defenses') IS NOT NULL THEN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'legal_traps') THEN
      IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'anti_armor_traps') THEN
        ALTER TABLE public.player_city_defenses RENAME COLUMN legal_traps TO anti_armor_traps;
      ELSE
        UPDATE public.player_city_defenses SET anti_armor_traps = anti_armor_traps + COALESCE(legal_traps, 0);
        ALTER TABLE public.player_city_defenses DROP COLUMN legal_traps;
      END IF;
    END IF;

    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'media_traps') THEN
      IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'anti_sniper_traps') THEN
        ALTER TABLE public.player_city_defenses RENAME COLUMN media_traps TO anti_sniper_traps;
      ELSE
        UPDATE public.player_city_defenses SET anti_sniper_traps = anti_sniper_traps + COALESCE(media_traps, 0);
        ALTER TABLE public.player_city_defenses DROP COLUMN media_traps;
      END IF;
    END IF;

    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'financial_traps') THEN
      IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_city_defenses' AND column_name = 'anti_infantry_traps') THEN
        ALTER TABLE public.player_city_defenses RENAME COLUMN financial_traps TO anti_infantry_traps;
      ELSE
        UPDATE public.player_city_defenses SET anti_infantry_traps = anti_infantry_traps + COALESCE(financial_traps, 0);
        ALTER TABLE public.player_city_defenses DROP COLUMN financial_traps;
      END IF;
    END IF;
  END IF;
END
$$;

-- 3. Player Buildings & Barracks Keys Migration
DO $$
DECLARE
  v_owner_col text;
  v_pair record;
  v_row record;
BEGIN
  IF to_regclass('public.player_buildings') IS NOT NULL THEN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id') THEN
      v_owner_col := 'user_id';
    ELSIF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id') THEN
      v_owner_col := 'player_id';
    END IF;

    IF v_owner_col IS NOT NULL THEN
      FOR v_pair IN
        SELECT * FROM (VALUES
          ('guards_barracks', 'infantry_barracks'),
          ('hackers_barracks', 'snipers_barracks'),
          ('media_barracks', 'war_machines_barracks')
        ) AS t(old_key, new_key)
      LOOP
        FOR v_row IN EXECUTE format(
          'SELECT id, %I AS owner_id, level FROM public.player_buildings WHERE building_key = $1',
          v_owner_col
        ) USING v_pair.old_key
        LOOP
          EXECUTE format(
            'UPDATE public.player_buildings SET level = GREATEST(level, $1) WHERE %I = $2 AND building_key = $3',
            v_owner_col
          ) USING v_row.level, v_row.owner_id, v_pair.new_key;

          IF NOT FOUND THEN
            UPDATE public.player_buildings
            SET building_key = v_pair.new_key
            WHERE id = v_row.id;
          ELSE
            DELETE FROM public.player_buildings WHERE id = v_row.id;
          END IF;
        END LOOP;
      END LOOP;
    END IF;
  END IF;

  IF to_regclass('public.build_queue') IS NOT NULL
     AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'build_queue' AND column_name = 'building_key') THEN
    UPDATE public.build_queue
    SET building_key = public._normalize_barracks_key(building_key)
    WHERE building_key IN ('guards_barracks', 'hackers_barracks', 'media_barracks');
  END IF;
END
$$;

-- 4. Player Units CHECK Constraint & Class Data Migration
DO $$
DECLARE
  v_con record;
  v_pair record;
BEGIN
  IF to_regclass('public.player_units') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      JOIN pg_class t ON t.oid = c.conrelid
      JOIN pg_namespace n ON n.oid = t.relnamespace
      WHERE n.nspname = 'public'
        AND t.relname = 'player_units'
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%unit_type%'
    LOOP
      EXECUTE format('ALTER TABLE public.player_units DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;

    FOR v_pair IN
      SELECT * FROM (VALUES
        ('guards', 'infantry'),
        ('hackers', 'snipers'),
        ('media', 'war_machines')
      ) AS t(old_type, new_type)
    LOOP
      INSERT INTO public.player_units (
        user_id, unit_type, tier,
        ready_count, wounded_count, sheltered_count, marching_count,
        training_count, training_ends_at,
        healing_count, healing_ends_at, updated_at
      )
      SELECT
        u.user_id, v_pair.new_type, u.tier,
        u.ready_count, u.wounded_count, u.sheltered_count, u.marching_count,
        u.training_count, u.training_ends_at,
        u.healing_count, u.healing_ends_at, u.updated_at
      FROM public.player_units u
      WHERE u.unit_type = v_pair.old_type
      ON CONFLICT (user_id, unit_type, tier) DO UPDATE SET
        ready_count = public.player_units.ready_count + EXCLUDED.ready_count,
        wounded_count = public.player_units.wounded_count + EXCLUDED.wounded_count,
        sheltered_count = public.player_units.sheltered_count + EXCLUDED.sheltered_count,
        marching_count = public.player_units.marching_count + EXCLUDED.marching_count,
        training_count = public.player_units.training_count + EXCLUDED.training_count,
        training_ends_at = COALESCE(GREATEST(public.player_units.training_ends_at, EXCLUDED.training_ends_at), public.player_units.training_ends_at, EXCLUDED.training_ends_at),
        healing_count = public.player_units.healing_count + EXCLUDED.healing_count,
        healing_ends_at = COALESCE(GREATEST(public.player_units.healing_ends_at, EXCLUDED.healing_ends_at), public.player_units.healing_ends_at, EXCLUDED.healing_ends_at),
        updated_at = timezone('utc', now());

      DELETE FROM public.player_units WHERE unit_type = v_pair.old_type;
    END LOOP;

    ALTER TABLE public.player_units
      ADD CONSTRAINT player_units_unit_type_check
      CHECK (unit_type IN ('infantry', 'snipers', 'war_machines', 'cargo'));
  END IF;
END
$$;

-- 5. Heroes Config & Player Heroes FK-Safe Migration
DO $$
DECLARE
  v_con record;
BEGIN
  IF to_regclass('public.hero_configs') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      JOIN pg_class t ON t.oid = c.conrelid
      JOIN pg_namespace n ON n.oid = t.relnamespace
      WHERE n.nspname = 'public'
        AND t.relname = 'hero_configs'
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%unit_class%'
    LOOP
      EXECUTE format('ALTER TABLE public.hero_configs DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;
  END IF;
END
$$;

INSERT INTO public.hero_configs (
  hero_key, unit_class, rarity, is_starter, recruit_shards,
  name_ar, name_en, title_ar, title_en, lore_ar, lore_en,
  skill1_key, skill1_name_ar, skill1_name_en, skill1_stat, skill1_base_bps, skill1_step_bps,
  skill2_key, skill2_name_ar, skill2_name_en, skill2_stat, skill2_base_bps, skill2_step_bps,
  skill3_key, skill3_name_ar, skill3_name_en, skill3_stat, skill3_base_bps, skill3_step_bps,
  sort_order
) VALUES
  (
    'hero_infantry_tariq', 'infantry', 'epic', true, 10,
    'القائد طارق الحصين', 'Commander Tariq',
    'قائد الطليعة الميداني', 'Vanguard Field Commander',
    'ضابط نخبوي صمد في قيادة كتائب المشاة المدرعة وحماية المقرات الحيوية عشرين عاماً دون انكسار.', 'An elite infantry commander who anchored frontline battalions across corporate warzones for two decades.',
    'tariq_iron_wall', 'تشكيل الطليعة المصفح', 'Vanguard Bastion', 'infantry_defense_bps', 500, 150,
    'tariq_garrison_oath', 'قسم الحامية', 'Garrison Oath', 'garrison_defense_bps', 600, 200,
    'tariq_unyielding_core', 'صمود الكتيبة الأولى', 'Unyielding Vitality', 'infantry_vitality_bps', 800, 200,
    1
  ),
  (
    'hero_infantry_layla', 'infantry', 'legendary', false, 10,
    'العميدة ليلى الفولاذ', 'Warden Layla',
    'حارسة الاقتحام التكتيكي', 'Tactical Breach Captain',
    'قائدة فرق الاقتحام السريع؛ حوّلت كتائب المشاة المسلحة بالدروع والرشاشات إلى رأس حربة لا يُقهر.', 'Commander of rapid assault squads who forged shielded Infantry brigades into an unstoppable spearhead.',
    'layla_steel_salvo', 'تكتيك الاقتحام السريع', 'Steel Salvo', 'infantry_attack_bps', 600, 180,
    'layla_titan_pulse', 'دروع الصفوف المتقدمة', 'Titan Vitality', 'infantry_vitality_bps', 550, 160,
    'layla_supreme_guard', 'الدرع التكتيكي الشامل', 'Imperial Bulwark', 'all_defense_bps', 450, 150,
    2
  ),
  (
    'hero_snipers_zaid', 'snipers', 'legendary', false, 10,
    'القناص زيد الصقر', 'Falcon Zaid',
    'صقر السطوح والمدى البعيد', 'Rooftop Master Marksman',
    'مبتكر تكتيكات القنص بعيد المدى والذخائر الخارقة؛ يحسم الاشتباك بطلقة دقيقة قبل أن يلمحه الخصم.', 'Master of extreme-range ballistics and armor-piercing rounds who dismantles enemy ranks before contact.',
    'zaid_zero_day', 'طلقة الصيد الدقيقة', 'Precision Killshot', 'snipers_attack_bps', 650, 180,
    'zaid_overclock', 'سرعة التلقيم والتصويب', 'Rapid Sight Acquisition', 'snipers_speed_bps', 500, 150,
    'zaid_armor_breach', 'ذخيرة خارقة للدروع', 'Armor-Piercing Breach', 'debuff_enemy_all_defense_bps', 400, 120,
    3
  ),
  (
    'hero_snipers_noor', 'snipers', 'epic', false, 10,
    'نور عين الصامت', 'Ghost Noor',
    'خبيرة الرصد والتمويه', 'Silent Thermal Spotter',
    'قناصة استطلاع ليلي بارعة في التخفي الحراري وكشف الأهداف؛ تحمي وحداتها من نيران الرد المباشر.', 'Night-optic recon specialist in thermal camouflage who blinds hostile spotters under counterfire.',
    'noor_phantom_mask', 'تمويه الظل الحراري', 'Thermal Shadow Veil', 'snipers_evasion_bps', 550, 160,
    'noor_encrypted_aegis', 'تغطية المرتفعات', 'Ridge Overwatch Aegis', 'snipers_defense_bps', 500, 150,
    'noor_signal_mirage', 'سراب التمويه الميداني', 'Camo Field Mirage', 'all_evasion_bps', 400, 140,
    4
  ),
  (
    'hero_war_machines_karim', 'war_machines', 'legendary', false, 10,
    'اللواء كريم الدرع', 'General Karim',
    'مهندس الدروع والقاذفات', 'Armor & Ordnance General',
    'خبير الدبابات والمدفعية الثقيلة؛ يقود ألوية آلات الحرب السريعة لسحق خطوط القناصة والتحرك الخاطف.', 'Heavy armor and ordnance tactician commanding rapid mechanized columns and long-range barrages.',
    'karim_viral_strike', 'قصف المدفعية الثقيل', 'Heavy Ordnance Salvo', 'war_machines_attack_bps', 650, 180,
    'karim_flash_tempo', 'دفع المحركات المدرعة', 'Turbine Overdrive', 'war_machines_speed_bps', 550, 160,
    'karim_swift_column', 'رتل الاقتحام السريع', 'Armored Blitz Column', 'march_speed_bps', 500, 150,
    5
  ),
  (
    'hero_war_machines_salma', 'war_machines', 'epic', false, 10,
    'الرائدة سلمى الصاعقة', 'Commander Salma',
    'سيدة الجو والمدرعات', 'Air & Armor Squadron Leader',
    'قائدة أسراب المروحيات والمقاتلات النفاثة؛ تحمي الآليات بالتشويش الحراري وتشل قدرات خصومها الهجومية.', 'Veteran gunship and jet squadron commander whose countermeasure flares shield heavy armor from fire.',
    'salma_spark_dash', 'شعلات التضليل الجوي', 'Thermal Flare Screen', 'war_machines_evasion_bps', 550, 150,
    'salma_resilience', 'تدريع الهيكل المركب', 'Composite Hull Armor', 'war_machines_vitality_bps', 500, 150,
    'salma_demoralize', 'تشويش منظومات الخصم', 'Targeting Disruption', 'debuff_enemy_all_attack_bps', 400, 120,
    6
  ),
  (
    'hero_cargo_omar', 'cargo', 'legendary', false, 10,
    'المقدم عمر الجرار', 'Marshal Omar',
    'عميد الإمداد والحصار', 'Siege Convoy Brigader',
    'قائد ألوية النقل الثقيل والحصار؛ صمم قوافل مصفحة تسحق أفخاخ المدن وتحمي الإمدادات في الميدان.', 'Commander of armored siege convoys built to crush perimeter mines and breach fortified walls.',
    'omar_heavy_ram', 'الكبش المدرع', 'Armored Ram', 'cargo_attack_bps', 650, 180,
    'omar_trap_crusher', 'ساحق المتاريس والأفخاخ', 'Siege Breacher', 'siege_attack_bps', 600, 180,
    'omar_hull_plate', 'تدريع القاطرات', 'Reinforced Chassis', 'cargo_vitality_bps', 550, 150,
    7
  ),
  (
    'hero_cargo_hana', 'cargo', 'epic', false, 10,
    'هناء القوافل', 'Quartermaster Hana',
    'ملاحة خطوط الإمداد', 'Supply Line Navigator',
    'رائدة النقل والتنقيب السريع؛ تضاعف سرعة جمع الموارد وسعة قوافل فرق الشحن عبر خريطة العالم.', 'Master quartermaster whose armored convoys extract field nodes faster and haul record spoils.',
    'hana_rapid_extract', 'تعدين القوافل السريع', 'Rapid Extraction', 'gather_speed_bps', 700, 200,
    'hana_mega_freight', 'حمولة الأسطول', 'Mega Freight Load', 'cargo_load_bps', 800, 220,
    'hana_convoy_guard', 'حراسة القافلة', 'Convoy Escort Def', 'cargo_defense_bps', 500, 150,
    8
  )
ON CONFLICT (hero_key) DO UPDATE SET
  unit_class = EXCLUDED.unit_class,
  rarity = EXCLUDED.rarity,
  is_starter = EXCLUDED.is_starter,
  recruit_shards = EXCLUDED.recruit_shards,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  title_ar = EXCLUDED.title_ar,
  title_en = EXCLUDED.title_en,
  lore_ar = EXCLUDED.lore_ar,
  lore_en = EXCLUDED.lore_en,
  skill1_key = EXCLUDED.skill1_key,
  skill1_name_ar = EXCLUDED.skill1_name_ar,
  skill1_name_en = EXCLUDED.skill1_name_en,
  skill1_stat = EXCLUDED.skill1_stat,
  skill1_base_bps = EXCLUDED.skill1_base_bps,
  skill1_step_bps = EXCLUDED.skill1_step_bps,
  skill2_key = EXCLUDED.skill2_key,
  skill2_name_ar = EXCLUDED.skill2_name_ar,
  skill2_name_en = EXCLUDED.skill2_name_en,
  skill2_stat = EXCLUDED.skill2_stat,
  skill2_base_bps = EXCLUDED.skill2_base_bps,
  skill2_step_bps = EXCLUDED.skill2_step_bps,
  skill3_key = EXCLUDED.skill3_key,
  skill3_name_ar = EXCLUDED.skill3_name_ar,
  skill3_name_en = EXCLUDED.skill3_name_en,
  skill3_stat = EXCLUDED.skill3_stat,
  skill3_base_bps = EXCLUDED.skill3_base_bps,
  skill3_step_bps = EXCLUDED.skill3_step_bps,
  sort_order = EXCLUDED.sort_order;

DO $$
DECLARE
  v_pair record;
BEGIN
  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    FOR v_pair IN
      SELECT * FROM (VALUES
        ('hero_guards_tariq', 'hero_infantry_tariq'),
        ('hero_guards_layla', 'hero_infantry_layla'),
        ('hero_hackers_zaid', 'hero_snipers_zaid'),
        ('hero_hackers_noor', 'hero_snipers_noor'),
        ('hero_media_karim', 'hero_war_machines_karim'),
        ('hero_media_salma', 'hero_war_machines_salma')
      ) AS t(old_key, new_key)
    LOOP
      INSERT INTO public.player_heroes (
        user_id, hero_key, is_unlocked, level, xp, stars, shards, garrison_slot, updated_at
      )
      SELECT
        h.user_id, v_pair.new_key, h.is_unlocked, h.level, h.xp, h.stars, h.shards, h.garrison_slot, h.updated_at
      FROM public.player_heroes h
      WHERE h.hero_key = v_pair.old_key
      ON CONFLICT (user_id, hero_key) DO UPDATE SET
        is_unlocked = (public.player_heroes.is_unlocked OR EXCLUDED.is_unlocked),
        level = GREATEST(public.player_heroes.level, EXCLUDED.level),
        xp = GREATEST(public.player_heroes.xp, EXCLUDED.xp),
        stars = GREATEST(public.player_heroes.stars, EXCLUDED.stars),
        shards = public.player_heroes.shards + EXCLUDED.shards,
        garrison_slot = COALESCE(public.player_heroes.garrison_slot, EXCLUDED.garrison_slot),
        updated_at = timezone('utc', now());

      DELETE FROM public.player_heroes WHERE hero_key = v_pair.old_key;
    END LOOP;
  END IF;

  DELETE FROM public.hero_configs
  WHERE hero_key IN (
    'hero_guards_tariq', 'hero_guards_layla',
    'hero_hackers_zaid', 'hero_hackers_noor',
    'hero_media_karim', 'hero_media_salma'
  );

  ALTER TABLE public.hero_configs
    ADD CONSTRAINT hero_configs_unit_class_check
    CHECK (unit_class IN ('infantry', 'snipers', 'war_machines', 'cargo'));
END
$$;

-- 6. Science Tech Configs & Player Science Progress FK-Safe Migration
DO $$
DECLARE
  v_con record;
BEGIN
  IF to_regclass('public.science_tech_configs') IS NOT NULL THEN
    FOR v_con IN
      SELECT c.conname
      FROM pg_constraint c
      JOIN pg_class t ON t.oid = c.conrelid
      JOIN pg_namespace n ON n.oid = t.relnamespace
      WHERE n.nspname = 'public'
        AND t.relname = 'science_tech_configs'
        AND c.contype = 'c'
        AND pg_get_constraintdef(c.oid) ILIKE '%unit_scope%'
    LOOP
      EXECUTE format('ALTER TABLE public.science_tech_configs DROP CONSTRAINT IF EXISTS %I', v_con.conname);
    END LOOP;
  END IF;
END
$$;

INSERT INTO public.science_tech_configs (
  tech_key, branch_key, tier_row, col_slot, name_ar, name_en, desc_ar, desc_en,
  max_level, required_center_level, prereq_tech_key, prereq_min_level,
  base_cost_cash, base_duration_secs, bonus_bps_per_level, power_per_level, unit_scope, sort_order
)
VALUES
  ('mil_combat_doctrine', 'military', 1, 1, 'العقيدة القتالية', 'Combat Doctrine', 'يرفع الهجوم والدفاع العام لجميع القوات +2% لكل مستوى', 'Boosts all troops attack & defense +2% per level', 5, 1, NULL, 0, 8000, 180, 200, 240, NULL, 1),
  ('mil_infantry_attack', 'military', 2, 0, 'تسليح المشاة', 'Infantry Firepower', 'يزيد قوة هجوم المشاة +3% لكل مستوى', 'Increases Infantry attack +3% per level', 5, 1, NULL, 1, 10000, 240, 300, 250, 'infantry', 2),
  ('mil_snipers_attack', 'military', 2, 1, 'ذخيرة القناصة الدقيقة', 'Sniper Precision Fire', 'يزيد قوة هجوم القناصة +3% لكل مستوى', 'Increases Snipers attack +3% per level', 5, 1, NULL, 1, 10000, 240, 300, 250, 'snipers', 3),
  ('mil_war_machines_attack', 'military', 2, 2, 'تسليح آلات الحرب', 'Heavy Ordnance Blitz', 'يزيد قوة هجوم آلات الحرب +3% لكل مستوى', 'Increases War Machines attack +3% per level', 5, 1, NULL, 1, 10000, 240, 300, 250, 'war_machines', 4),
  ('mil_cargo_attack', 'military', 2, 3, 'تسليح قوافل الشحن', 'Armed Convoys', 'يزيد قوة هجوم فرق الشحن +3% لكل مستوى', 'Increases Cargo Teams attack +3% per level', 5, 1, NULL, 1, 10000, 240, 300, 250, 'cargo', 5),
  ('mil_leadership_1', 'military', 3, 1, 'قيادة المسيرة I', 'March Leadership I', 'بوابة مركزية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)', 'Central gate unlocking +1 concurrent march slot', 1, 2, NULL, 2, 18000, 360, 100, 600, NULL, 6),
  ('mil_infantry_defense', 'military', 4, 0, 'تدريع المشاة', 'Infantry Armor', 'يزيد دفاع المشاة +3% لكل مستوى', 'Increases Infantry defense +3% per level', 5, 3, NULL, 1, 14000, 300, 300, 270, 'infantry', 7),
  ('mil_snipers_defense', 'military', 4, 1, 'سواتر القناصة', 'Sniper Field Cover', 'يزيد دفاع القناصة +3% لكل مستوى', 'Increases Snipers defense +3% per level', 5, 3, NULL, 1, 14000, 300, 300, 270, 'snipers', 8),
  ('mil_war_machines_defense', 'military', 4, 2, 'تصفيح آلات الحرب', 'Composite Tank Plating', 'يزيد دفاع آلات الحرب +3% لكل مستوى', 'Increases War Machines defense +3% per level', 5, 3, NULL, 1, 14000, 300, 300, 270, 'war_machines', 9),
  ('mil_cargo_defense', 'military', 4, 3, 'تدريع فرق الشحن', 'Armored Freight', 'يزيد دفاع فرق الشحن +3% لكل مستوى', 'Increases Cargo Teams defense +3% per level', 5, 3, NULL, 1, 14000, 300, 300, 270, 'cargo', 10),
  ('mil_infantry_hp', 'military', 5, 0, 'حيوية المشاة', 'Infantry Vitality', 'يزيد حيوية المشاة ويقلل خسائرهم +3% لكل مستوى', 'Increases Infantry vitality & lowers casualties +3% per level', 5, 4, NULL, 2, 18000, 380, 300, 290, 'infantry', 11),
  ('mil_snipers_hp', 'military', 5, 1, 'صمود القناصة', 'Sniper Endurance', 'يزيد حيوية القناصة +3% لكل مستوى', 'Increases Snipers vitality +3% per level', 5, 4, NULL, 2, 18000, 380, 300, 290, 'snipers', 12),
  ('mil_war_machines_hp', 'military', 5, 2, 'متانة الهياكل الثقيلة', 'Heavy Chassis Integrity', 'يزيد حيوية آلات الحرب +3% لكل مستوى', 'Increases War Machines vitality +3% per level', 5, 4, NULL, 2, 18000, 380, 300, 290, 'war_machines', 13),
  ('mil_cargo_hp', 'military', 5, 3, 'متانة قوافل الشحن', 'Convoy Durability', 'يزيد حيوية فرق الشحن +3% لكل مستوى', 'Increases Cargo Teams vitality +3% per level', 5, 4, NULL, 2, 18000, 380, 300, 290, 'cargo', 14),
  ('mil_leadership_2', 'military', 6, 1, 'قيادة المسيرة II', 'March Leadership II', 'بوابة مركزية ثانية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)', 'Second gate unlocking +1 additional concurrent march slot', 1, 6, NULL, 2, 32000, 600, 100, 900, NULL, 15),
  ('mil_infantry_speed', 'military', 7, 0, 'تكتيكات الاقتحام', 'Infantry Assault Tempo', 'يرفع سرعة الضرب لدى المشاة +3% لكل مستوى', 'Boosts Infantry combat strike speed +3% per level', 5, 7, NULL, 1, 24000, 480, 300, 310, 'infantry', 16),
  ('mil_snipers_speed', 'military', 7, 1, 'سرعة التلقيم والتصويب', 'Rapid Target Lock', 'يرفع سرعة الضرب لدى القناصة +3% لكل مستوى', 'Boosts Snipers combat strike speed +3% per level', 5, 7, NULL, 1, 24000, 480, 300, 310, 'snipers', 17),
  ('mil_war_machines_evasion', 'military', 7, 2, 'مناورات الدروع والطيران', 'Evasive Countermeasures', 'يزيد معدل التفادي لدى آلات الحرب +3% لكل مستوى', 'Increases War Machines combat evasion +3% per level', 5, 7, NULL, 1, 24000, 480, 300, 310, 'war_machines', 18),
  ('mil_cargo_evasion', 'military', 7, 3, 'تفادي فرق الشحن', 'Evasive Convoys', 'يزيد معدل التفادي لدى فرق الشحن +3% لكل مستوى', 'Increases Cargo Teams combat evasion +3% per level', 5, 7, NULL, 1, 24000, 480, 300, 310, 'cargo', 19),
  ('mil_infantry_train_speed', 'military', 8, 0, 'تدريب المشاة السريع', 'Rapid Infantry Drills', 'يسرّع تدريب المشاة في الثكنة +3% لكل مستوى', 'Accelerates Infantry barracks training +3% per level', 10, 8, NULL, 2, 28000, 540, 300, 320, 'infantry', 20),
  ('mil_snipers_train_speed', 'military', 8, 1, 'تأهيل القناصة السريع', 'Sniper Academy Drills', 'يسرّع تدريب القناصة في الأكاديمية +3% لكل مستوى', 'Accelerates Sniper Academy training +3% per level', 10, 8, NULL, 2, 28000, 540, 300, 320, 'snipers', 21),
  ('mil_war_machines_train_speed', 'military', 8, 2, 'تصنيع آلات الحرب السريع', 'War Machines Assembly', 'يسرّع تجهيز آلات الحرب في القاعدة +3% لكل مستوى', 'Accelerates War Machines Base assembly +3% per level', 10, 8, NULL, 2, 28000, 540, 300, 320, 'war_machines', 22),
  ('mil_cargo_train_speed', 'military', 8, 3, 'حشد فرق الشحن', 'Swift Convoy Drills', 'يسرّع تجهيز فرق الشحن في المرآب +3% لكل مستوى', 'Accelerates Cargo Fleet Yard output +3% per level', 10, 8, NULL, 2, 28000, 540, 300, 320, 'cargo', 23),
  ('mil_leadership_3', 'military', 9, 1, 'قيادة المسيرة III', 'March Leadership III', 'بوابة القيادة العليا تفتح مسيرة خامسة متزامنة (+1 مسيرة)', 'Supreme leadership gate unlocking your 5th concurrent march', 1, 10, NULL, 2, 54000, 960, 100, 1400, NULL, 24),
  ('mil_march_capacity', 'military', 10, 1, 'قيادة الفيالق', 'Legion Command', 'يزيد سعة المسيرة +5% والهجوم والدفاع الشامل +2% لكل مستوى', 'Expands march capacity +5% and all troop atk/def +2% per level', 10, 12, NULL, 1, 68000, 1200, 500, 480, NULL, 25),
  ('dev_wall_durability', 'defense', 1, 1, 'أسوار التيتانيوم', 'Titanium Perimeter', 'يرفع متانة سور الأمن الدفاعي +6% لكل مستوى', 'Boosts city perimeter wall durability +6% per level', 5, 1, NULL, 0, 9000, 200, 600, 260, NULL, 30),
  ('dev_anti_armor_traps', 'defense', 2, 0, 'منظومات مضادات الدروع', 'Anti-Armor Defense', 'يزيد ضرر مضادات الدروع والطيران +5% لكل مستوى', 'Boosts Anti-Armor & Air Defense damage +5% per level', 5, 2, NULL, 1, 14000, 300, 500, 280, 'war_machines', 31),
  ('dev_anti_sniper_traps', 'defense', 2, 1, 'رادارات كشف القنص', 'Anti-Sniper Recon', 'يزيد ضرر رادار التشويش ضد القناصة +5% لكل مستوى', 'Boosts Anti-Sniper Recon Radar damage +5% per level', 5, 2, NULL, 1, 14000, 300, 500, 280, 'snipers', 32),
  ('dev_anti_infantry_traps', 'defense', 2, 2, 'شبكات ألغام المشاة', 'Anti-Infantry Mines', 'يزيد ضرر متاريس وألغام المشاة +5% لكل مستوى', 'Boosts Anti-Infantry Mines damage +5% per level', 5, 2, NULL, 1, 14000, 300, 500, 280, 'infantry', 33),
  ('def_garrison_command', 'defense', 3, 1, 'عقيدة الحامية', 'Garrison Doctrine', 'بوابة مركزية ترفع دفاع قوات الحامية +8% ودفاع المدينة العام +3%', 'Central gate raising garrison defense +8% and all defense +3%', 1, 4, NULL, 3, 24000, 480, 800, 700, NULL, 34),
  ('def_trap_capacity', 'defense', 4, 0, 'توسعة شبكة الفخاخ', 'Trap Grid Expansion', 'يزيد السعة القصوى لفخاخ السور +6% لكل مستوى', 'Expands maximum wall trap capacity +6% per level', 10, 5, NULL, 1, 22000, 460, 600, 300, NULL, 35),
  ('def_garrison_vitality', 'defense', 4, 2, 'تحصين الحامية', 'Bastion Vitality', 'يرفع حيوية القوات المدافعة عن المقر +3.5% لكل مستوى', 'Boosts garrison troop vitality when defending HQ +3.5% per level', 10, 5, NULL, 1, 22000, 460, 350, 310, NULL, 36),
  ('def_garrison_evasion', 'defense', 5, 0, 'مراوغة الدفاعات', 'Perimeter Evasion', 'يزيد تفادي الحامية أثناء الدفاع عن المدينة +3% لكل مستوى', 'Boosts garrison evasion while defending HQ +3% per level', 10, 7, NULL, 2, 34000, 660, 300, 340, NULL, 37),
  ('def_counter_siege', 'defense', 5, 2, 'مدفعية صد الحصار', 'Counter-Siege Turrets', 'يرفع ضرر أبراج الدفاع وفخاخ السور ضد الغزاة +4% لكل مستوى', 'Boosts defensive trap/wall counter-siege power +4% per level', 10, 7, NULL, 2, 34000, 660, 400, 340, NULL, 38),
  ('dev_city_fortress', 'defense', 6, 1, 'الحصن المنيع', 'Sovereign Citadel', 'يرفع الدفاع الكلي عن المدينة ضد الغزاة +4% لكل مستوى', 'Boosts overall city defense against attackers +4% per level', 10, 9, NULL, 3, 52000, 1020, 400, 440, NULL, 39),
  ('aow_war_doctrine', 'art_of_war', 1, 1, 'عقيدة الحرب', 'Art of War Doctrine', 'يخفض هجوم ودفاع جيش الخصم -1.5% لكل مستوى', 'Reduces enemy army attack & defense by -1.5% per level', 5, 2, NULL, 0, 12000, 260, 150, 280, NULL, 40),
  ('aow_debuff_infantry_def', 'art_of_war', 2, 0, 'خرق دروع المشاة', 'Shatter Infantry Armor', 'يقلل دفاع مشاة الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Infantry defense by -2.5% per level', 5, 3, NULL, 1, 16000, 340, 250, 290, 'infantry', 41),
  ('aow_debuff_snipers_def', 'art_of_war', 2, 1, 'كشف سواتر القناصة', 'Expose Sniper Cover', 'يقلل دفاع قناصة الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Snipers defense by -2.5% per level', 5, 3, NULL, 1, 16000, 340, 250, 290, 'snipers', 42),
  ('aow_debuff_war_machines_def', 'art_of_war', 2, 2, 'اختراق تدريع الآلات', 'Pierce Armor Plating', 'يقلل دفاع آلات حرب الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy War Machines defense by -2.5% per level', 5, 3, NULL, 1, 16000, 340, 250, 290, 'war_machines', 43),
  ('aow_debuff_cargo_def', 'art_of_war', 2, 3, 'تخريب قوافل الشحن', 'Convoy Armor Sabotage', 'يقلل دفاع فرق شحن الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Cargo Teams defense by -2.5% per level', 5, 3, NULL, 1, 16000, 340, 250, 290, 'cargo', 44),
  ('aow_tactical_disruption', 'art_of_war', 3, 1, 'إرباك القيادة', 'Tactical Disruption', 'بوابة مركزية تقلل دفاع جيش الخصم بالكامل بمقدار -5%', 'Central gate reducing all enemy defense by -5%', 1, 5, NULL, 3, 28000, 560, 500, 800, NULL, 45),
  ('aow_debuff_infantry_atk', 'art_of_war', 4, 0, 'إضعاف نيران المشاة', 'Suppress Infantry Fire', 'يخفض قوة هجوم مشاة الخصم -2% لكل مستوى', 'Reduces enemy Infantry attack by -2% per level', 10, 6, NULL, 1, 26000, 520, 200, 320, 'infantry', 46),
  ('aow_debuff_snipers_atk', 'art_of_war', 4, 2, 'تعطيل رماية القناصة', 'Dampen Sniper Volleys', 'يخفض قوة هجوم قناصة الخصم -2% لكل مستوى', 'Reduces enemy Snipers attack by -2% per level', 10, 6, NULL, 1, 26000, 520, 200, 320, 'snipers', 47),
  ('aow_debuff_enemy_hp', 'art_of_war', 5, 0, 'استنزاف حيوية الخصم', 'Attrition Doctrine', 'يخفض حيوية جميع قوات الخصم -2% لكل مستوى', 'Reduces all enemy troop vitality by -2% per level', 10, 8, NULL, 2, 38000, 740, 200, 360, NULL, 48),
  ('aow_debuff_enemy_evasion', 'art_of_war', 5, 1, 'تتبع الأهداف', 'Target Lock', 'يخفض تفادي قوات الخصم -2.5% لكل مستوى', 'Reduces enemy troop evasion by -2.5% per level', 10, 8, NULL, 1, 38000, 740, 250, 360, NULL, 49),
  ('aow_debuff_enemy_speed', 'art_of_war', 5, 2, 'تعطيل سرعة الخصم', 'Tempo Interference', 'يخفض سرعة ضرب قوات الخصم -2% لكل مستوى', 'Reduces enemy combat speed by -2% per level', 10, 8, NULL, 2, 38000, 740, 200, 360, NULL, 50),
  ('aow_grand_sabotage', 'art_of_war', 6, 1, 'التخريب الشامل', 'Grand Sabotage', 'يخفض هجوم وحيوية جميع قوات الخصم -2% إضافية لكل مستوى', 'Reduces enemy army attack & vitality by -2% more per level', 10, 10, NULL, 3, 62000, 1100, 200, 480, NULL, 51),
  ('sup_gather_speed', 'support', 1, 1, 'تقنيات التنقيب السريع', 'Swift Extraction', 'يرفع سرعة جمع الموارد من خريطة العالم +6% لكل مستوى', 'Increases World Map resource gathering speed +6% per level', 5, 1, NULL, 0, 8000, 180, 600, 240, NULL, 60),
  ('sup_hospital_capacity', 'support', 2, 0, 'توسعة أجنحة المستشفى', 'Hospital Expansion', 'يزيد سعة المستشفى لاستيعاب الجرحى +8% لكل مستوى', 'Expands hospital wounded capacity +8% per level', 10, 2, NULL, 1, 15000, 320, 800, 270, NULL, 61),
  ('sup_heal_speed', 'support', 2, 1, 'الاستشفاء السريع', 'Rapid Triage', 'يسرّع علاج الجرحى في المستشفى +4% لكل مستوى', 'Speeds up wounded troop healing +4% per level', 10, 2, NULL, 1, 14000, 300, 400, 260, NULL, 62),
  ('sup_heal_cost', 'support', 2, 2, 'ترشيد الدواء', 'Medical Logistics', 'يخفض تكلفة علاج الجرحى +4% لكل مستوى', 'Reduces hospital healing costs +4% per level', 5, 2, NULL, 1, 13000, 280, 400, 250, NULL, 63),
  ('sup_field_logistics', 'support', 3, 1, 'الإمداد الميداني', 'Field Logistics Gate', 'بوابة مركزية ترفع سرعة الجمع +10% وسرعة المسير +5%', 'Central gate adding +10% gathering speed and +5% march speed', 1, 4, NULL, 3, 22000, 440, 1000, 650, NULL, 64),
  ('sup_march_speed', 'support', 4, 0, 'مسير القوافل السريع', 'Forced March', 'يزيد سرعة سير الجنود والمسيرات +4% لكل مستوى', 'Boosts world march travel speed +4% per level', 10, 5, NULL, 1, 20000, 420, 400, 290, NULL, 65),
  ('sup_return_speed', 'support', 4, 1, 'انسحاب تكتيكي', 'Swift Return', 'يزيد سرعة عودة المسيرات +5% لكل مستوى', 'Accelerates march return speed +5% per level', 10, 5, NULL, 1, 20000, 420, 500, 290, NULL, 66),
  ('sup_gather_speed_2', 'support', 4, 2, 'التنقيب المتقدم', 'Deep Vein Extraction', 'يرفع سرعة جمع الموارد من الخريطة +7% لكل مستوى', 'Boosts World Map gathering speed +7% per level', 10, 5, NULL, 1, 22000, 460, 700, 310, NULL, 67),
  ('sup_hideout_capacity', 'support', 5, 0, 'توسعة المخبأ', 'Deep Bunker', 'يرفع سعة المخبأ لإيواء القوات +6% لكل مستوى', 'Expands troop shelter capacity +6% per level', 10, 7, NULL, 3, 30000, 620, 600, 330, NULL, 68),
  ('sup_rally_logistics', 'support', 5, 2, 'لوجستيات الحشود', 'Rally Logistics', 'يعزز تنسيق وسرعة حشود التحالف +5% لكل مستوى', 'Boosts alliance rally coordination & speed +5% per level', 10, 7, NULL, 3, 34000, 700, 500, 350, NULL, 69),
  ('sup_vault_protection', 'support', 6, 1, 'تشفير الخزينة', 'Vault Encryption', 'يزيد سعة الحماية بالخزينة والمستودع +6% لكل مستوى', 'Strengthens protected vault & storage caps +6% per level', 10, 9, NULL, 3, 46000, 880, 600, 390, NULL, 70),
  ('eco_city_revenue', 'economy', 1, 1, 'إيرادات المشاريع', 'Project Revenues', 'يرفع عوائد مشاريع المدينة عند التحصيل +3% لكل مستوى', 'Boosts city operating revenue on collection +3% per level', 5, 1, NULL, 0, 8500, 200, 300, 240, NULL, 80),
  ('dev_construction_speed', 'economy', 2, 0, 'هندسة التشييد', 'Construction Speed', 'يسرّع بناء وتطوير جميع المباني +3.5% لكل مستوى', 'Accelerates all building upgrades +3.5% per level', 10, 1, NULL, 1, 11000, 240, 350, 260, NULL, 81),
  ('dev_research_speed', 'economy', 2, 1, 'منهجية الأبحاث', 'Research Acceleration', 'يسرّع جميع الأبحاث العلمية في المعهد +4% لكل مستوى', 'Accelerates all institute science research +4% per level', 10, 1, NULL, 1, 11000, 240, 400, 260, NULL, 82),
  ('dev_construction_cost', 'economy', 2, 2, 'اقتصاد المواد', 'Cost Architecture', 'يخفض تكلفة ترقية المباني +3% لكل مستوى', 'Reduces building upgrade resource & cash cost +3% per level', 5, 2, NULL, 1, 12000, 260, 300, 250, NULL, 83),
  ('eco_supply_efficiency', 'economy', 3, 1, 'سلاسل التوريد المتكاملة', 'Supply Chain Gate', 'بوابة مركزية ترفع سرعة الجمع +5% وعائد التوريد +6%', 'Central gate adding +5% gather speed and +6% supply efficiency', 1, 3, NULL, 2, 20000, 400, 600, 620, NULL, 84),
  ('eco_agro_yield', 'economy', 4, 0, 'الهندسة الزراعية', 'Agro Engineering', 'يرفع إنتاج المزارع والصوامع +3% لكل مستوى', 'Boosts farm & grain silo output +3% per level', 10, 4, NULL, 1, 18000, 380, 300, 280, NULL, 85),
  ('eco_industrial_output', 'economy', 4, 1, 'الأتمتة الصناعية', 'Industrial Automation', 'يعزز أرباح المصانع والمسابك +3% لكل مستوى', 'Enhances factories & iron foundry output +3% per level', 10, 5, NULL, 1, 24000, 520, 300, 300, NULL, 86),
  ('eco_cargo_load', 'economy', 4, 2, 'حمولة القوافل', 'Heavy Cargo Payload', 'يزيد حمولة الغنائم والجمع في المسيرات +5% لكل مستوى', 'Increases march loot & gather load capacity +5% per level', 10, 4, NULL, 1, 18000, 380, 500, 280, NULL, 87),
  ('eco_aviation_profit', 'economy', 5, 0, 'اقتصاديات الطيران', 'Aviation Economics', 'يزيد أرباح رحلات المطار الدولي +3% لكل مستوى', 'Increases International Airport flight revenue +3% per level', 10, 6, NULL, 3, 30000, 640, 300, 320, NULL, 88),
  ('eco_space_mining', 'economy', 5, 2, 'التعدين الكوني', 'Cosmic Mining', 'يرفع عوائد المحطة الفضائية والمعادن +3% لكل مستوى', 'Boosts cosmic exchange & mining payouts +3% per level', 10, 8, NULL, 3, 46000, 900, 300, 360, NULL, 89),
  ('eco_empire_treasury', 'economy', 6, 1, 'الخزينة الملكية', 'Royal Treasury', 'مضاعف شامل لأرباح المدينة +4% لكل مستوى', 'Extra global city revenue multiplier +4% per level', 10, 10, NULL, 3, 58000, 1100, 400, 440, NULL, 90)
ON CONFLICT (tech_key) DO UPDATE SET
  branch_key = EXCLUDED.branch_key,
  tier_row = EXCLUDED.tier_row,
  col_slot = EXCLUDED.col_slot,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  desc_ar = EXCLUDED.desc_ar,
  desc_en = EXCLUDED.desc_en,
  max_level = EXCLUDED.max_level,
  required_center_level = EXCLUDED.required_center_level,
  prereq_min_level = EXCLUDED.prereq_min_level,
  base_cost_cash = EXCLUDED.base_cost_cash,
  base_duration_secs = EXCLUDED.base_duration_secs,
  bonus_bps_per_level = EXCLUDED.bonus_bps_per_level,
  power_per_level = EXCLUDED.power_per_level,
  unit_scope = EXCLUDED.unit_scope,
  sort_order = EXCLUDED.sort_order;

DO $$
DECLARE
  v_pair record;
BEGIN
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'mil_combat_doctrine';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_combat_doctrine' WHERE tech_key = 'mil_infantry_attack';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_combat_doctrine' WHERE tech_key = 'mil_snipers_attack';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_combat_doctrine' WHERE tech_key = 'mil_war_machines_attack';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_combat_doctrine' WHERE tech_key = 'mil_cargo_attack';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_attack' WHERE tech_key = 'mil_leadership_1';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_1' WHERE tech_key = 'mil_infantry_defense';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_1' WHERE tech_key = 'mil_snipers_defense';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_1' WHERE tech_key = 'mil_war_machines_defense';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_1' WHERE tech_key = 'mil_cargo_defense';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_defense' WHERE tech_key = 'mil_infantry_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_snipers_defense' WHERE tech_key = 'mil_snipers_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_war_machines_defense' WHERE tech_key = 'mil_war_machines_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_cargo_defense' WHERE tech_key = 'mil_cargo_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_hp' WHERE tech_key = 'mil_leadership_2';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_2' WHERE tech_key = 'mil_infantry_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_2' WHERE tech_key = 'mil_snipers_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_2' WHERE tech_key = 'mil_war_machines_evasion';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_2' WHERE tech_key = 'mil_cargo_evasion';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_speed' WHERE tech_key = 'mil_infantry_train_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_snipers_speed' WHERE tech_key = 'mil_snipers_train_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_war_machines_evasion' WHERE tech_key = 'mil_war_machines_train_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_cargo_evasion' WHERE tech_key = 'mil_cargo_train_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_infantry_train_speed' WHERE tech_key = 'mil_leadership_3';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'mil_leadership_3' WHERE tech_key = 'mil_march_capacity';
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'dev_wall_durability';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'dev_wall_durability' WHERE tech_key = 'dev_anti_armor_traps';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'dev_wall_durability' WHERE tech_key = 'dev_anti_sniper_traps';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'dev_wall_durability' WHERE tech_key = 'dev_anti_infantry_traps';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'dev_wall_durability' WHERE tech_key = 'def_garrison_command';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_garrison_command' WHERE tech_key = 'def_trap_capacity';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_garrison_command' WHERE tech_key = 'def_garrison_vitality';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_trap_capacity' WHERE tech_key = 'def_garrison_evasion';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_garrison_vitality' WHERE tech_key = 'def_counter_siege';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'def_garrison_vitality' WHERE tech_key = 'dev_city_fortress';
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'aow_war_doctrine';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_debuff_infantry_def';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_debuff_snipers_def';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_debuff_war_machines_def';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_debuff_cargo_def';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_war_doctrine' WHERE tech_key = 'aow_tactical_disruption';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_tactical_disruption' WHERE tech_key = 'aow_debuff_infantry_atk';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_tactical_disruption' WHERE tech_key = 'aow_debuff_snipers_atk';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_debuff_infantry_atk' WHERE tech_key = 'aow_debuff_enemy_hp';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_tactical_disruption' WHERE tech_key = 'aow_debuff_enemy_evasion';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_debuff_snipers_atk' WHERE tech_key = 'aow_debuff_enemy_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'aow_debuff_enemy_hp' WHERE tech_key = 'aow_grand_sabotage';
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'sup_gather_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_gather_speed' WHERE tech_key = 'sup_hospital_capacity';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_gather_speed' WHERE tech_key = 'sup_heal_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_gather_speed' WHERE tech_key = 'sup_heal_cost';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_gather_speed' WHERE tech_key = 'sup_field_logistics';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_field_logistics' WHERE tech_key = 'sup_march_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_field_logistics' WHERE tech_key = 'sup_return_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_field_logistics' WHERE tech_key = 'sup_gather_speed_2';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_hospital_capacity' WHERE tech_key = 'sup_hideout_capacity';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_march_speed' WHERE tech_key = 'sup_rally_logistics';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'sup_hideout_capacity' WHERE tech_key = 'sup_vault_protection';
  UPDATE public.science_tech_configs SET prereq_tech_key = NULL WHERE tech_key = 'eco_city_revenue';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_city_revenue' WHERE tech_key = 'dev_construction_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_city_revenue' WHERE tech_key = 'dev_research_speed';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_city_revenue' WHERE tech_key = 'dev_construction_cost';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_city_revenue' WHERE tech_key = 'eco_supply_efficiency';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_supply_efficiency' WHERE tech_key = 'eco_agro_yield';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_supply_efficiency' WHERE tech_key = 'eco_industrial_output';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_supply_efficiency' WHERE tech_key = 'eco_cargo_load';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_cargo_load' WHERE tech_key = 'eco_aviation_profit';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_industrial_output' WHERE tech_key = 'eco_space_mining';
  UPDATE public.science_tech_configs SET prereq_tech_key = 'eco_space_mining' WHERE tech_key = 'eco_empire_treasury';

  IF to_regclass('public.player_science_research') IS NOT NULL THEN
    FOR v_pair IN
      SELECT * FROM (VALUES
        ('mil_guards_attack', 'mil_infantry_attack'),
        ('mil_hackers_attack', 'mil_snipers_attack'),
        ('mil_media_attack', 'mil_war_machines_attack'),
        ('mil_guards_defense', 'mil_infantry_defense'),
        ('mil_hackers_defense', 'mil_snipers_defense'),
        ('mil_media_defense', 'mil_war_machines_defense'),
        ('mil_guards_hp', 'mil_infantry_hp'),
        ('mil_hackers_hp', 'mil_snipers_hp'),
        ('mil_media_hp', 'mil_war_machines_hp'),
        ('mil_guards_speed', 'mil_infantry_speed'),
        ('mil_hackers_speed', 'mil_snipers_speed'),
        ('mil_media_evasion', 'mil_war_machines_evasion'),
        ('mil_guards_train_speed', 'mil_infantry_train_speed'),
        ('mil_hackers_train_speed', 'mil_snipers_train_speed'),
        ('mil_media_train_speed', 'mil_war_machines_train_speed'),
        ('def_legal_traps', 'dev_anti_armor_traps'),
        ('dev_legal_traps', 'dev_anti_armor_traps'),
        ('def_media_traps', 'dev_anti_sniper_traps'),
        ('dev_media_traps', 'dev_anti_sniper_traps'),
        ('def_financial_traps', 'dev_anti_infantry_traps'),
        ('dev_financial_traps', 'dev_anti_infantry_traps'),
        ('aow_debuff_guards_def', 'aow_debuff_infantry_def'),
        ('aow_debuff_hackers_def', 'aow_debuff_snipers_def'),
        ('aow_debuff_media_def', 'aow_debuff_war_machines_def'),
        ('aow_debuff_guards_atk', 'aow_debuff_infantry_atk'),
        ('aow_debuff_hackers_atk', 'aow_debuff_snipers_atk')
      ) AS t(old_key, new_key)
    LOOP
      INSERT INTO public.player_science_research (
        user_id, tech_key, level, upgrading_ends_at, upgrading_cost_cash,
        upgrading_cost_food, upgrading_cost_iron, upgrading_cost_oil, updated_at
      )
      SELECT
        r.user_id, v_pair.new_key, r.level, r.upgrading_ends_at, r.upgrading_cost_cash,
        r.upgrading_cost_food, r.upgrading_cost_iron, r.upgrading_cost_oil, r.updated_at
      FROM public.player_science_research r
      WHERE r.tech_key = v_pair.old_key
      ON CONFLICT (user_id, tech_key) DO UPDATE SET
        level = GREATEST(public.player_science_research.level, EXCLUDED.level),
        upgrading_ends_at = COALESCE(public.player_science_research.upgrading_ends_at, EXCLUDED.upgrading_ends_at),
        upgrading_cost_cash = GREATEST(public.player_science_research.upgrading_cost_cash, EXCLUDED.upgrading_cost_cash),
        upgrading_cost_food = GREATEST(public.player_science_research.upgrading_cost_food, EXCLUDED.upgrading_cost_food),
        upgrading_cost_iron = GREATEST(public.player_science_research.upgrading_cost_iron, EXCLUDED.upgrading_cost_iron),
        upgrading_cost_oil = GREATEST(public.player_science_research.upgrading_cost_oil, EXCLUDED.upgrading_cost_oil),
        updated_at = timezone('utc', now());

      DELETE FROM public.player_science_research WHERE tech_key = v_pair.old_key;
    END LOOP;
  END IF;

  DELETE FROM public.science_tech_configs
  WHERE tech_key IN (
    'mil_guards_attack', 'mil_hackers_attack', 'mil_media_attack',
    'mil_guards_defense', 'mil_hackers_defense', 'mil_media_defense',
    'mil_guards_hp', 'mil_hackers_hp', 'mil_media_hp',
    'mil_guards_speed', 'mil_hackers_speed', 'mil_media_evasion',
    'mil_guards_train_speed', 'mil_hackers_train_speed', 'mil_media_train_speed',
    'def_legal_traps', 'dev_legal_traps', 'def_media_traps', 'dev_media_traps', 'def_financial_traps', 'dev_financial_traps',
    'aow_debuff_guards_def', 'aow_debuff_hackers_def', 'aow_debuff_media_def',
    'aow_debuff_guards_atk', 'aow_debuff_hackers_atk'
  );

  ALTER TABLE public.science_tech_configs
    ADD CONSTRAINT science_tech_configs_unit_scope_check
    CHECK (unit_scope IS NULL OR unit_scope IN ('infantry', 'snipers', 'war_machines', 'cargo'));
END
$$;

-- 7. Historical JSONB Payloads Migration (world_marches, world_rally_members, battle_reports)
CREATE OR REPLACE FUNCTION public._remap_unit_jsonb_array(p_arr jsonb)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_arr IS NULL OR jsonb_typeof(p_arr) <> 'array' THEN p_arr
    ELSE COALESCE((
      SELECT jsonb_agg(
        CASE
          WHEN elem ? 'unit_type' THEN
            jsonb_set(
              CASE
                WHEN elem ? 'hero_key' AND elem->>'hero_key' IS NOT NULL THEN
                  jsonb_set(elem, '{hero_key}', to_jsonb(public._normalize_hero_key(elem->>'hero_key')), true)
                ELSE elem
              END,
              '{unit_type}',
              to_jsonb(public._normalize_unit_class(elem->>'unit_type')),
              true
            )
          ELSE elem
        END
      )
      FROM jsonb_array_elements(p_arr) elem
    ), '[]'::jsonb)
  END;
$$;

CREATE OR REPLACE FUNCTION public._remap_buff_jsonb_keys(p_obj jsonb)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_obj IS NULL OR jsonb_typeof(p_obj) <> 'object' THEN p_obj
    ELSE COALESCE((
      SELECT jsonb_object_agg(
        CASE
          WHEN k ~ '^guards_' THEN regexp_replace(k, '^guards_', 'infantry_')
          WHEN k ~ '^hackers_' THEN regexp_replace(k, '^hackers_', 'snipers_')
          WHEN k ~ '^media_' THEN regexp_replace(k, '^media_', 'war_machines_')
          ELSE k
        END,
        v
      )
      FROM jsonb_each(p_obj) AS kv(k, v)
    ), '{}'::jsonb)
  END;
$$;

DO $$
BEGIN
  IF to_regclass('public.world_marches') IS NOT NULL THEN
    UPDATE public.world_marches
    SET units = public._remap_unit_jsonb_array(units),
        hero_keys = CASE
          WHEN hero_keys IS NOT NULL AND jsonb_typeof(hero_keys) = 'array' THEN
            COALESCE((SELECT jsonb_agg(to_jsonb(public._normalize_hero_key(hk))) FROM jsonb_array_elements_text(hero_keys) hk), '[]'::jsonb)
          ELSE hero_keys
        END
    WHERE units::text ~ '(guards|hackers|media)'
       OR COALESCE(hero_keys::text, '') ~ 'hero_(guards|hackers|media)_';
  END IF;

  IF to_regclass('public.world_rally_members') IS NOT NULL THEN
    UPDATE public.world_rally_members
    SET units = public._remap_unit_jsonb_array(units)
    WHERE units::text ~ '(guards|hackers|media)';
  END IF;

  IF to_regclass('public.battle_reports') IS NOT NULL THEN
    UPDATE public.battle_reports
    SET details =
      jsonb_set(
        jsonb_set(
          jsonb_set(
            jsonb_set(
              jsonb_set(
                jsonb_set(
                  details,
                  '{attacker_classes}',
                  public._remap_unit_jsonb_array(details->'attacker_classes'),
                  true
                ),
                '{defender_classes}',
                public._remap_unit_jsonb_array(details->'defender_classes'),
                true
              ),
              '{attacker_squads}',
              public._remap_unit_jsonb_array(details->'attacker_squads'),
              true
            ),
            '{defender_squads}',
            public._remap_unit_jsonb_array(details->'defender_squads'),
            true
          ),
          '{attacker_buffs}',
          public._remap_buff_jsonb_keys(details->'attacker_buffs'),
          true
        ),
        '{defender_buffs}',
        public._remap_buff_jsonb_keys(details->'defender_buffs'),
        true
      )
    WHERE details IS NOT NULL
      AND details::text ~ '(guards|hackers|media)';
  END IF;
END
$$;

-- 8. Updated Building, Combat, Science, Heroes & March RPCs
CREATE OR REPLACE FUNCTION public.get_building_unlock_hq_level(
  p_building_key text
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE public._normalize_barracks_key(p_building_key)
    WHEN 'parent_hq' THEN 1
    WHEN 'kiosk' THEN 1
    WHEN 'coffee_cart' THEN 1
    WHEN 'farm' THEN 1
    WHEN 'grain_silo' THEN 1
    WHEN 'infantry_barracks' THEN 1
    WHEN 'supermarket' THEN 1
    WHEN 'software_company' THEN 1
    WHEN 'shipping_company' THEN 1
    WHEN 'snipers_barracks' THEN 2
    WHEN 'iron_foundry' THEN 3
    WHEN 'cargo_barracks' THEN 3
    WHEN 'research_center' THEN 4
    WHEN 'war_machines_barracks' THEN 4
    WHEN 'hr_office' THEN 5
    WHEN 'storage' THEN 6
    WHEN 'oil_extractor' THEN 6
    WHEN 'alliance_hq' THEN 7
    WHEN 'gear_workshop' THEN 8
    WHEN 'import_export' THEN 11
    WHEN 'food_factory' THEN 12
    WHEN 'production_studio' THEN 14
    WHEN 'solar_power' THEN 16
    WHEN 'hospital' THEN 17
    WHEN 'corporate_bank' THEN 18
    WHEN 'car_factory' THEN 20
    WHEN 'chip_factory' THEN 21
    WHEN 'petrochemicals' THEN 22
    WHEN 'oil_refinery' THEN 23
    WHEN 'airport' THEN 25
    WHEN 'rocket_factory' THEN 26
    WHEN 'satellites' THEN 28
    WHEN 'space_station' THEN 30
    ELSE 1
  END;
$$;

CREATE OR REPLACE FUNCTION public.resolve_player_building_category(
  p_building_key text
)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := public._normalize_barracks_key(p_building_key);
  v_type_oid oid;
  v_type_kind "char";
  v_candidates text[];
  v_preferred text[];
  v_pick text;
BEGIN
  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN CASE WHEN v_clean_key = 'parent_hq' THEN 'hq' ELSE 'project' END;
  END IF;

  SELECT a.atttypid, t.typtype
  INTO v_type_oid, v_type_kind
  FROM pg_attribute a
  JOIN pg_type t ON t.oid = a.atttypid
  WHERE a.attrelid = to_regclass('public.player_buildings')
    AND a.attname = 'category'
    AND NOT a.attisdropped;

  IF v_clean_key = 'parent_hq' THEN
    v_preferred := ARRAY['hq', 'headquarters', 'parent', 'core', 'command', 'main'];
  ELSIF v_clean_key IN ('infantry_barracks', 'snipers_barracks', 'war_machines_barracks', 'cargo_barracks') THEN
    v_preferred := ARRAY['military', 'support', 'utility', 'facility', 'project'];
  ELSIF v_clean_key IN ('research_center', 'hr_office', 'storage', 'alliance_hq', 'gear_workshop') THEN
    v_preferred := ARRAY['support', 'utility', 'facility', 'enterprise', 'corporate', 'project'];
  ELSIF v_clean_key IN ('grain_silo', 'iron_foundry', 'oil_extractor') THEN
    v_preferred := ARRAY['production', 'resource', 'project', 'industrial', 'commercial', 'business'];
  ELSIF v_clean_key IN (
    'shipping_company', 'software_company', 'import_export', 'food_factory',
    'production_studio', 'solar_power', 'hospital', 'corporate_bank',
    'car_factory', 'chip_factory', 'petrochemicals', 'oil_refinery',
    'airport', 'rocket_factory', 'satellites', 'space_station'
  ) THEN
    v_preferred := ARRAY['expansion', 'industrial', 'enterprise', 'corporate', 'commercial', 'business', 'project'];
  ELSE
    v_preferred := ARRAY['project', 'business', 'commercial', 'retail', 'starter', 'economic', 'production'];
  END IF;

  IF v_type_kind = 'e' THEN
    SELECT array_agg(e.enumlabel ORDER BY e.enumsortorder)
    INTO v_candidates
    FROM pg_enum e
    WHERE e.enumtypid = v_type_oid;
  ELSE
    SELECT array_agg(DISTINCT m[1])
    INTO v_candidates
    FROM pg_constraint c,
         regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''', 'g') AS m
    WHERE c.conrelid = to_regclass('public.player_buildings')
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ~* '\ycategory\y';
  END IF;

  IF v_candidates IS NOT NULL AND array_length(v_candidates, 1) > 0 THEN
    FOREACH v_pick IN ARRAY v_preferred LOOP
      IF v_pick = ANY (v_candidates) THEN
        RETURN v_pick;
      END IF;
    END LOOP;
    RETURN v_candidates[1];
  END IF;

  RETURN v_preferred[1];
END;
$$;

CREATE OR REPLACE FUNCTION public.trg_player_buildings_fill_defaults()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row jsonb := to_jsonb(NEW);
  v_patch jsonb := '{}'::jsonb;
  v_clean_key text := public._normalize_barracks_key(COALESCE(v_row->>'building_key', v_row->>'key', ''));
  v_tier int;
BEGIN
  IF (v_row ? 'category') AND NULLIF(trim(COALESCE(v_row->>'category', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object(
      'category',
      public.resolve_player_building_category(v_clean_key)
    );
  END IF;

  IF (v_row ? 'tier') AND NULLIF(trim(COALESCE(v_row->>'tier', '')), '') IS NULL THEN
    v_tier := CASE
      WHEN v_clean_key IN ('parent_hq', 'kiosk', 'coffee_cart') THEN 1
      WHEN v_clean_key IN ('farm', 'supermarket', 'software_company') THEN 2
      ELSE 3
    END;
    v_patch := v_patch || jsonb_build_object('tier', v_tier);
  END IF;

  IF (v_row ? 'status') AND NULLIF(trim(COALESCE(v_row->>'status', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object('status', 'idle');
  END IF;

  IF (v_row ? 'max_level') AND NULLIF(trim(COALESCE(v_row->>'max_level', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object('max_level', 30);
  END IF;

  IF v_patch <> '{}'::jsonb THEN
    NEW := jsonb_populate_record(NEW, v_patch);
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.initialize_player_buildings(
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_keys text[] := ARRAY[
    'parent_hq',
    'kiosk',
    'coffee_cart',
    'farm',
    'grain_silo',
    'infantry_barracks',
    'supermarket',
    'software_company',
    'shipping_company'
  ];
  v_key text;
  v_has_user_id boolean;
  v_has_player_id boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_user_id IS NOT NULL AND p_user_id <> v_uid THEN
    RAISE EXCEPTION 'Forbidden user_id mismatch';
  END IF;

  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'player_buildings table missing');
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'player_id'
  ) INTO v_has_player_id;

  FOREACH v_key IN ARRAY v_keys LOOP
    IF v_has_user_id THEN
      INSERT INTO public.player_buildings (user_id, building_key, level)
      VALUES (v_uid, v_key, 1)
      ON CONFLICT DO NOTHING;
    ELSIF v_has_player_id THEN
      INSERT INTO public.player_buildings (player_id, building_key, level)
      VALUES (v_uid, v_key, 1)
      ON CONFLICT DO NOTHING;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok', true, 'user_id', v_uid);
END;
$$;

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
    WHEN 'solar_power' THEN v_base_cost_seed := 42000; v_base_secs_seed := 780;
    WHEN 'hospital' THEN v_base_cost_seed := 52000; v_base_secs_seed := 810;
    WHEN 'corporate_bank' THEN v_base_cost_seed := 68000; v_base_secs_seed := 840;
    WHEN 'car_factory' THEN v_base_cost_seed := 85000; v_base_secs_seed := 870;
    WHEN 'chip_factory' THEN v_base_cost_seed := 120000; v_base_secs_seed := 900;
    WHEN 'petrochemicals' THEN v_base_cost_seed := 155000; v_base_secs_seed := 900;
    WHEN 'oil_refinery' THEN v_base_cost_seed := 195000; v_base_secs_seed := 900;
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

  IF target_level <= 5 THEN
    base_duration_seconds := LEAST(
      900,
      ROUND(v_base_secs_seed::numeric * POWER(1.8::numeric, target_level - 2))::int
    );
  ELSIF target_level <= 10 THEN
    v_t := target_level - 6;
    base_duration_seconds := 1800 + (v_t * 3150);
  ELSIF target_level <= 15 THEN
    v_t := target_level - 11;
    base_duration_seconds := 21600 + (v_t * 16200);
  ELSIF target_level <= 20 THEN
    v_t := target_level - 16;
    base_duration_seconds := 129600 + (v_t * 75600);
  ELSIF target_level <= 25 THEN
    v_t := target_level - 21;
    base_duration_seconds := 604800 + (v_t * 237600);
  ELSE
    v_t := target_level - 26;
    base_duration_seconds := 1900800 + (v_t * 928800);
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

CREATE OR REPLACE FUNCTION public.construct_player_building(
  p_building_key text,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean_key text := public._normalize_barracks_key(p_building_key);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_has_user_id boolean := false;
  v_has_player_id boolean := false;
  v_owner_col text;
  v_profile_json jsonb;
  v_existing_count int := 0;
  v_parent_hq_level int := 1;
  v_required_hq int;
  v_quote record;
  v_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_clean_key = '' THEN
    RAISE EXCEPTION 'INVALID_BUILDING_KEY:Building key is required';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response
    INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid
      AND m.user_id = v_user_id;

    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p)
  INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
  ) INTO v_has_player_id;

  IF v_has_user_id THEN
    v_owner_col := 'user_id';
  ELSIF v_has_player_id THEN
    v_owner_col := 'player_id';
  ELSE
    RAISE EXCEPTION 'player_buildings owner column not found';
  END IF;

  EXECUTE format(
    'SELECT COUNT(*)::int
     FROM public.player_buildings b
     WHERE b.%I = $1 AND b.building_key = $2',
    v_owner_col
  ) INTO v_existing_count USING v_user_id, v_clean_key;

  IF v_existing_count > 0 THEN
    RAISE EXCEPTION 'ALREADY_BUILT:Building % already exists in city', v_clean_key;
  END IF;

  EXECUTE format(
    'SELECT COALESCE(MAX(b.level), 1)
     FROM public.player_buildings b
     WHERE b.%I = $1 AND b.building_key = ''parent_hq''',
    v_owner_col
  ) INTO v_parent_hq_level USING v_user_id;

  v_parent_hq_level := GREATEST(
    COALESCE(NULLIF(v_profile_json->>'hq_level', '')::int, 1),
    COALESCE(v_parent_hq_level, 1)
  );

  v_required_hq := public.get_building_unlock_hq_level(v_clean_key);
  IF v_parent_hq_level < v_required_hq THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ level %', v_required_hq;
  END IF;

  SELECT *
  INTO v_quote
  FROM public.compute_building_upgrade_quote(v_clean_key, 1, v_user_id);

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_quote.effective_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance to construct %', v_clean_key;
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_quote.effective_cash_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'INSERT INTO public.player_buildings (%I, building_key, level)
     VALUES ($1, $2, 1)',
    v_owner_col
  ) USING v_user_id, v_clean_key;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'building_key', v_clean_key,
    'level', 1,
    'cash_spent', v_quote.effective_cash_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (
      idempotency_key,
      user_id,
      action,
      response
    )
    VALUES (
      v_idem_uuid,
      v_user_id,
      'construct_player_building',
      v_result
    )
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_counter_multiplier(
  p_attacker_type text,
  p_defender_type text
)
RETURNS numeric
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_a text := public._normalize_unit_class(p_attacker_type);
  v_d text := public._normalize_unit_class(p_defender_type);
BEGIN
  IF (v_a = 'infantry' AND v_d = 'war_machines')
     OR (v_a = 'war_machines' AND v_d = 'snipers')
     OR (v_a = 'snipers' AND v_d = 'infantry') THEN
    RETURN 1.15;
  ELSIF (v_a = 'war_machines' AND v_d = 'infantry')
     OR (v_a = 'snipers' AND v_d = 'war_machines')
     OR (v_a = 'infantry' AND v_d = 'snipers') THEN
    RETURN 0.88;
  END IF;
  RETURN 1.00;
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_unit_tier_stats(
  p_unit_type text,
  p_tier int
)
RETURNS TABLE (
  required_hq_level int,
  attack int,
  defense int,
  vitality int,
  speed int,
  evasion int,
  load_capacity int,
  power int,
  train_cash_cost int,
  train_seconds int,
  heal_cash_cost int,
  train_food_cost int,
  train_iron_cost int,
  train_oil_cost int,
  heal_food_cost int,
  heal_iron_cost int,
  heal_oil_cost int
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_tier int := GREATEST(1, LEAST(10, p_tier));
  v_mult numeric := POWER(1.38::numeric, v_tier - 1);
  v_cost_mult numeric;
BEGIN
  required_hq_level := 1 + (v_tier - 1) * 3;

  CASE public._normalize_unit_class(p_unit_type)
    WHEN 'infantry' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(14 * v_mult)::int;
      defense := ROUND(22 * v_mult)::int;
      vitality := ROUND(42 * v_mult)::int;
      speed := 18 + (v_tier - 1) * 4;
      evasion := 12 + (v_tier - 1) * 3;
      load_capacity := ROUND(32 * v_mult)::int;
      power := 14 * v_tier;
      train_cash_cost := ROUND(90 * v_cost_mult)::int;
      train_seconds := 10 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(80 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(55 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(16 * v_cost_mult)::int ELSE 0 END;
    WHEN 'snipers' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(23 * v_mult)::int;
      defense := ROUND(13 * v_mult)::int;
      vitality := ROUND(28 * v_mult)::int;
      speed := 26 + (v_tier - 1) * 5;
      evasion := 20 + (v_tier - 1) * 4;
      load_capacity := ROUND(22 * v_mult)::int;
      power := 15 * v_tier;
      train_cash_cost := ROUND(110 * v_cost_mult)::int;
      train_seconds := 12 + v_tier * 9;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(45 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(25 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(38 * v_cost_mult)::int ELSE 0 END;
    WHEN 'war_machines' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(19 * v_mult)::int;
      defense := ROUND(15 * v_mult)::int;
      vitality := ROUND(32 * v_mult)::int;
      speed := 32 + (v_tier - 1) * 6;
      evasion := 28 + (v_tier - 1) * 5;
      load_capacity := ROUND(26 * v_mult)::int;
      power := 14 * v_tier;
      train_cash_cost := ROUND(100 * v_cost_mult)::int;
      train_seconds := 11 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(70 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(30 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(18 * v_cost_mult)::int ELSE 0 END;
    WHEN 'cargo' THEN
      v_cost_mult := POWER(1.30::numeric, v_tier - 1);
      attack := ROUND(10 * v_mult)::int;
      defense := ROUND(14 * v_mult)::int;
      vitality := ROUND(36 * v_mult)::int;
      speed := 14 + (v_tier - 1) * 3;
      evasion := 8 + (v_tier - 1) * 2;
      load_capacity := ROUND(300 * v_mult)::int;
      power := 10 * v_tier;
      train_cash_cost := ROUND(80 * v_cost_mult)::int;
      train_seconds := 9 + v_tier * 6;
      heal_cash_cost := GREATEST(10, train_cash_cost / 3);
      train_food_cost := ROUND(50 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(50 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(32 * v_cost_mult)::int ELSE 0 END;
    ELSE
      RAISE EXCEPTION 'Invalid unit type: %', p_unit_type;
  END CASE;

  heal_food_cost := CASE WHEN train_food_cost > 0 THEN GREATEST(5, train_food_cost / 3) ELSE 0 END;
  heal_iron_cost := CASE WHEN train_iron_cost > 0 THEN GREATEST(5, train_iron_cost / 3) ELSE 0 END;
  heal_oil_cost := CASE WHEN train_oil_cost > 0 THEN GREATEST(5, train_oil_cost / 3) ELSE 0 END;

  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public.train_units(
  p_unit_type text,
  p_tier int,
  p_quantity int,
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
  v_clean_type text := public._normalize_unit_class(p_unit_type);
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
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') THEN RAISE EXCEPTION 'Invalid unit type'; END IF;
  IF p_tier < 1 OR p_tier > 10 THEN RAISE EXCEPTION 'Unit tier must be between 1 and 10'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN RAISE EXCEPTION 'Quantity must be between 1 and 500'; END IF;

  SELECT m.response INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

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
  WHERE b.user_id = v_user_id AND b.building_key = v_barracks_key;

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

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for unit training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for unit training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for unit training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for unit training'; END IF;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units
    SET ready_count = ready_count + training_count, training_count = 0, training_ends_at = NULL
    WHERE id = v_unit.id;
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash - v_total_cash,
    food = food - v_total_food,
    iron = iron - v_total_iron,
    oil = oil - v_total_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_units
  SET training_count = p_quantity,
      training_ends_at = v_now + make_interval(secs => v_total_seconds),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'barracks_level', v_barracks_lvl,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.start_heal_wounded_units(
  p_unit_type text,
  p_tier int,
  p_quantity int,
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
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
  v_stats record;
  v_sci jsonb;
  v_heal_speed_bps int := 0;
  v_heal_cost_red_bps int := 0;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_heal_secs int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 THEN RAISE EXCEPTION 'Heal quantity must be positive'; END IF;

  SELECT m.response INTO v_existing FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT * INTO v_unit FROM public.player_units u WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier FOR UPDATE;
  IF NOT FOUND OR v_unit.wounded_count < p_quantity THEN RAISE EXCEPTION 'Not enough wounded units'; END IF;
  IF v_unit.healing_count > 0 AND v_unit.healing_ends_at IS NOT NULL AND v_unit.healing_ends_at > v_now THEN
    RAISE EXCEPTION 'Healing already in progress for this unit tier';
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_heal_speed_bps := COALESCE(NULLIF(v_sci->>'sup_heal_speed_bps', '')::int, 0);
    v_heal_cost_red_bps := LEAST(5000, COALESCE(NULLIF(v_sci->>'sup_heal_cost_reduction_bps', '')::int, 0));
  END IF;

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);
  v_total_cash := GREATEST(1, ROUND((v_stats.heal_cash_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint);
  v_total_food := CASE WHEN v_stats.heal_food_cost <= 0 THEN 0 ELSE GREATEST(1, ROUND((v_stats.heal_food_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint) END;
  v_total_iron := CASE WHEN v_stats.heal_iron_cost <= 0 THEN 0 ELSE GREATEST(1, ROUND((v_stats.heal_iron_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint) END;
  v_total_oil := CASE WHEN v_stats.heal_oil_cost <= 0 THEN 0 ELSE GREATEST(1, ROUND((v_stats.heal_oil_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint) END;

  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_total_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for hospital treatment';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0) < v_total_food THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for hospital treatment';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0) < v_total_iron THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for hospital treatment';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0) < v_total_oil THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for hospital treatment';
  END IF;

  v_heal_secs := GREATEST(
    5,
    ROUND(((v_stats.train_seconds * p_quantity)::numeric / (2 + v_defense.emergency_center_level)::numeric) / (1.0::numeric + (v_heal_speed_bps::numeric / 10000.0::numeric)))::int
  );

  UPDATE public.player_profiles
  SET
    cash = cash - v_total_cash,
    food = food - v_total_food,
    iron = iron - v_total_iron,
    oil = oil - v_total_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_units
  SET wounded_count = wounded_count - p_quantity,
      healing_count = p_quantity,
      healing_ends_at = v_now + make_interval(secs => v_heal_secs),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'start_heal_wounded_units', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_unit_training(
  p_unit_type text,
  p_tier int,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.training_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_TRAINING:No active unit training in this tier';
  END IF;

  IF v_unit.training_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.training_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.training_count;

  UPDATE public.player_units
  SET ready_count = ready_count + training_count,
      training_count = 0,
      training_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_training', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_unit_healing(
  p_unit_type text,
  p_tier int,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.healing_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_HEALING:No active unit healing in this tier';
  END IF;

  IF v_unit.healing_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.healing_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant healing finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.healing_count;

  UPDATE public.player_units
  SET ready_count = ready_count + healing_count,
      healing_count = 0,
      healing_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_healing', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_hideout_shelter(
  p_unit_type text,
  p_tier int,
  p_sheltered_count int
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
  v_defense public.player_city_defenses%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
  v_hideout_cap int;
  v_other_sheltered int;
  v_total_pool int;
  v_delta int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_sheltered_count IS NULL OR p_sheltered_count < 0 THEN
    RAISE EXCEPTION 'Sheltered count must be non-negative';
  END IF;

  v_defense := public.ensure_defense_row(v_user_id);
  v_hideout_cap := 40 + v_defense.hideout_level * 35;

  SELECT *
  INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unit stack not found';
  END IF;

  v_total_pool := v_unit.ready_count + v_unit.sheltered_count;
  IF p_sheltered_count > v_total_pool THEN
    RAISE EXCEPTION 'Cannot shelter more units than ready + sheltered';
  END IF;

  SELECT COALESCE(SUM(u.sheltered_count), 0)::int
  INTO v_other_sheltered
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.id <> v_unit.id;

  IF (v_other_sheltered + p_sheltered_count) > v_hideout_cap THEN
    RAISE EXCEPTION 'HIDEOUT_CAPACITY_EXCEEDED:Hideout capacity is %', v_hideout_cap;
  END IF;

  v_delta := p_sheltered_count - v_unit.sheltered_count;
  UPDATE public.player_units
  SET
    sheltered_count = p_sheltered_count,
    ready_count = ready_count - v_delta,
    updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  RETURN jsonb_build_object('success', true, 'unit', to_jsonb(v_unit));
END;
$$;

CREATE OR REPLACE FUNCTION public.reserve_units_for_march(
  p_user_id uuid,
  p_units jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_entry jsonb;
  v_unit_type text;
  v_tier int;
  v_count int;
  v_row public.player_units%ROWTYPE;
  v_normalized jsonb := '[]'::jsonb;
  v_total_count int := 0;
BEGIN
  IF p_units IS NULL OR jsonb_typeof(p_units) <> 'array' THEN
    RAISE EXCEPTION 'Units payload must be an array';
  END IF;

  FOR v_entry IN SELECT * FROM jsonb_array_elements(p_units)
  LOOP
    v_unit_type := public._normalize_unit_class(v_entry->>'unit_type');
    v_tier := COALESCE(NULLIF(v_entry->>'tier', '')::int, 1);
    v_count := COALESCE(NULLIF(v_entry->>'count', '')::int, 0);

    IF v_unit_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') OR v_tier < 1 OR v_tier > 10 THEN
      RAISE EXCEPTION 'Invalid unit entry in march';
    END IF;

    IF v_count <= 0 THEN
      CONTINUE;
    END IF;

    SELECT *
    INTO v_row
    FROM public.player_units u
    WHERE u.user_id = p_user_id
      AND u.unit_type = v_unit_type
      AND u.tier = v_tier
    FOR UPDATE;

    IF NOT FOUND OR v_row.ready_count < v_count THEN
      RAISE EXCEPTION 'INSUFFICIENT_UNITS:Not enough ready % T% units', v_unit_type, v_tier;
    END IF;

    UPDATE public.player_units
    SET ready_count = ready_count - v_count,
        marching_count = marching_count + v_count,
        updated_at = timezone('utc', now())
    WHERE id = v_row.id;

    v_total_count := v_total_count + v_count;
    v_normalized := v_normalized || jsonb_build_array(
      jsonb_build_object(
        'unit_type', v_unit_type,
        'tier', v_tier,
        'count', v_count
      )
    );
  END LOOP;

  IF v_total_count <= 0 THEN
    RAISE EXCEPTION 'At least one unit is required for dispatch';
  END IF;

  RETURN v_normalized;
END;
$$;

CREATE OR REPLACE FUNCTION public.build_defense_traps(
  p_trap_type text,
  p_quantity int,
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
  v_clean_type text := public._normalize_trap_type(p_trap_type);
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_sci jsonb := '{}'::jsonb;
  v_trap_cap_bps int := 0;
  v_trap_cap int;
  v_current_total int;
  v_cash_cost bigint;
  v_food_cost bigint;
  v_iron_cost bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('anti_armor_trap', 'anti_sniper_trap', 'anti_infantry_trap') THEN RAISE EXCEPTION 'Invalid trap type'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN RAISE EXCEPTION 'Trap quantity must be between 1 and 500'; END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  v_defense := public.ensure_defense_row(v_user_id);
  SELECT * INTO v_defense FROM public.player_city_defenses WHERE user_id = v_user_id FOR UPDATE;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
  END IF;
  v_trap_cap_bps := COALESCE(NULLIF(v_sci->>'def_trap_capacity_bps', '')::int, 0);
  v_trap_cap := ROUND((50 + v_defense.wall_level * 40)::numeric * (1.0 + v_trap_cap_bps::numeric / 10000.0))::int;
  v_current_total := v_defense.anti_armor_traps + v_defense.anti_sniper_traps + v_defense.anti_infantry_traps;
  IF (v_current_total + p_quantity) > v_trap_cap THEN
    RAISE EXCEPTION 'TRAP_CAPACITY_EXCEEDED:Wall trap capacity is %', v_trap_cap;
  END IF;

  v_cash_cost := 75::bigint * p_quantity;
  v_food_cost := 25::bigint * p_quantity;
  v_iron_cost := 25::bigint * p_quantity;

  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_cash_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for traps';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0) < v_food_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for traps';
  END IF;
  IF COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0) < v_iron_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for traps';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cash_cost,
      food = food - v_food_cost,
      iron = iron - v_iron_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_city_defenses
  SET anti_armor_traps = anti_armor_traps + CASE WHEN v_clean_type = 'anti_armor_trap' THEN p_quantity ELSE 0 END,
      anti_sniper_traps = anti_sniper_traps + CASE WHEN v_clean_type = 'anti_sniper_trap' THEN p_quantity ELSE 0 END,
      anti_infantry_traps = anti_infantry_traps + CASE WHEN v_clean_type = 'anti_infantry_trap' THEN p_quantity ELSE 0 END,
      updated_at = v_now
  WHERE user_id = v_user_id
  RETURNING * INTO v_defense;

  v_result := jsonb_build_object(
    'success', true,
    'defense', to_jsonb(v_defense),
    'cash_spent', v_cash_cost,
    'food_spent', v_food_cost,
    'iron_spent', v_iron_cost
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'build_defense_traps', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_player_research_bonuses(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_doctrine int := 0;
  v_legion_cap int := 0;
  v_extra_marches int := 0;
  v_infantry_atk int := 0;
  v_infantry_def int := 0;
  v_infantry_hp int := 0;
  v_infantry_spd int := 0;
  v_infantry_trn int := 0;
  v_snipers_atk int := 0;
  v_snipers_def int := 0;
  v_snipers_hp int := 0;
  v_snipers_spd int := 0;
  v_snipers_trn int := 0;
  v_war_machines_atk int := 0;
  v_war_machines_def int := 0;
  v_war_machines_hp int := 0;
  v_war_machines_eva int := 0;
  v_war_machines_trn int := 0;
  v_cargo_atk int := 0;
  v_cargo_def int := 0;
  v_cargo_hp int := 0;
  v_cargo_eva int := 0;
  v_cargo_trn int := 0;
  v_mil_all_atk int := 0;
  v_mil_all_def int := 0;

  v_def_wall int := 0;
  v_def_anti_armor int := 0;
  v_def_anti_sniper int := 0;
  v_def_anti_infantry int := 0;
  v_def_garrison_def int := 0;
  v_def_trap_cap int := 0;
  v_def_garrison_vit int := 0;
  v_def_garrison_eva int := 0;
  v_def_counter_siege int := 0;
  v_def_fortress int := 0;

  v_debuff_all_atk int := 0;
  v_debuff_all_def int := 0;
  v_debuff_infantry_def int := 0;
  v_debuff_snipers_def int := 0;
  v_debuff_war_machines_def int := 0;
  v_debuff_cargo_def int := 0;
  v_debuff_infantry_atk int := 0;
  v_debuff_snipers_atk int := 0;
  v_debuff_all_hp int := 0;
  v_debuff_eva int := 0;
  v_debuff_spd int := 0;

  v_sup_heal_spd int := 0;
  v_sup_heal_cost int := 0;
  v_sup_hosp_cap int := 0;
  v_sup_march_spd int := 0;
  v_sup_return_spd int := 0;
  v_sup_hideout_cap int := 0;
  v_sup_vault_prot int := 0;
  v_sup_rally int := 0;
  v_sup_gather_spd int := 0;

  v_eco_city_rev int := 0;
  v_eco_supply_eff int := 0;
  v_eco_cargo_load int := 0;
  v_eco_agro int := 0;
  v_eco_ind int := 0;
  v_eco_air int := 0;
  v_eco_space int := 0;
  v_eco_treasury int := 0;
  v_dev_build_spd int := 0;
  v_dev_build_cost int := 0;
  v_dev_res_spd int := 0;

  v_power int := 0;
  v_row record;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.player_science_research') IS NULL THEN
    RETURN jsonb_build_object('total_science_power', 0, 'mil_extra_marches', 0);
  END IF;

  FOR v_row IN
    SELECT r.tech_key, r.level, c.bonus_bps_per_level, c.power_per_level
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id AND r.level > 0
  LOOP
    v_power := v_power + (v_row.level * v_row.power_per_level);
    CASE public._normalize_science_tech_key(v_row.tech_key)
      WHEN 'mil_combat_doctrine' THEN v_doctrine := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_leadership_1' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_2' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_3' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_march_capacity' THEN
        v_legion_cap := v_row.level * v_row.bonus_bps_per_level;
        v_mil_all_atk := v_mil_all_atk + (v_row.level * 200);
        v_mil_all_def := v_mil_all_def + (v_row.level * 200);
      WHEN 'mil_infantry_attack' THEN v_infantry_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_defense' THEN v_infantry_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_hp' THEN v_infantry_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_speed' THEN v_infantry_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_train_speed' THEN v_infantry_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_attack' THEN v_snipers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_defense' THEN v_snipers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_hp' THEN v_snipers_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_speed' THEN v_snipers_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_train_speed' THEN v_snipers_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_attack' THEN v_war_machines_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_defense' THEN v_war_machines_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_hp' THEN v_war_machines_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_evasion' THEN v_war_machines_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_train_speed' THEN v_war_machines_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_attack' THEN v_cargo_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_defense' THEN v_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_hp' THEN v_cargo_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_evasion' THEN v_cargo_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_train_speed' THEN v_cargo_trn := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'dev_wall_durability' THEN v_def_wall := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_armor_traps' THEN v_def_anti_armor := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_sniper_traps' THEN v_def_anti_sniper := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_infantry_traps' THEN v_def_anti_infantry := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_command' THEN
        v_def_garrison_def := v_def_garrison_def + (v_row.level * 800);
        v_mil_all_def := v_mil_all_def + (v_row.level * 300);
      WHEN 'def_trap_capacity' THEN v_def_trap_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_vitality' THEN v_def_garrison_vit := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_evasion' THEN v_def_garrison_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_counter_siege' THEN v_def_counter_siege := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_city_fortress' THEN v_def_fortress := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'aow_war_doctrine' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_infantry_def' THEN v_debuff_infantry_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_snipers_def' THEN v_debuff_snipers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_war_machines_def' THEN v_debuff_war_machines_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_cargo_def' THEN v_debuff_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_tactical_disruption' THEN v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_infantry_atk' THEN v_debuff_infantry_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_snipers_atk' THEN v_debuff_snipers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_hp' THEN v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_enemy_evasion' THEN v_debuff_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_speed' THEN v_debuff_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_grand_sabotage' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);

      WHEN 'sup_gather_speed' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_heal_speed' THEN v_sup_heal_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_cost' THEN v_sup_heal_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hospital_capacity' THEN v_sup_hosp_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_field_logistics' THEN
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
        v_sup_march_spd := v_sup_march_spd + (v_row.level * 500);
      WHEN 'sup_march_speed' THEN v_sup_march_spd := v_sup_march_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_return_speed' THEN v_sup_return_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_gather_speed_2' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_hideout_capacity' THEN v_sup_hideout_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_vault_protection' THEN v_sup_vault_prot := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_rally_logistics' THEN v_sup_rally := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'eco_city_revenue' THEN v_eco_city_rev := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_supply_efficiency' THEN
        v_eco_supply_eff := v_row.level * v_row.bonus_bps_per_level;
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * 500);
      WHEN 'eco_cargo_load' THEN v_eco_cargo_load := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_agro_yield' THEN v_eco_agro := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_industrial_output' THEN v_eco_ind := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_aviation_profit' THEN v_eco_air := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_space_mining' THEN v_eco_space := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_empire_treasury' THEN v_eco_treasury := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_speed' THEN v_dev_build_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_cost' THEN v_dev_build_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_research_speed' THEN v_dev_res_spd := v_row.level * v_row.bonus_bps_per_level;
      ELSE NULL;
    END CASE;
  END LOOP;

  v_mil_all_atk := v_mil_all_atk + v_doctrine;
  v_mil_all_def := v_mil_all_def + v_doctrine;

  RETURN jsonb_build_object(
    'mil_all_attack_bps', v_mil_all_atk,
    'mil_all_defense_bps', v_mil_all_def,
    'mil_march_capacity_bps', v_legion_cap,
    'mil_extra_marches', v_extra_marches,
    'infantry_attack_bps', v_infantry_atk,
    'infantry_defense_bps', v_infantry_def,
    'infantry_hp_bps', v_infantry_hp,
    'infantry_speed_bps', v_infantry_spd,
    'infantry_train_speed_bps', v_infantry_trn,
    'snipers_attack_bps', v_snipers_atk,
    'snipers_defense_bps', v_snipers_def,
    'snipers_hp_bps', v_snipers_hp,
    'snipers_speed_bps', v_snipers_spd,
    'snipers_train_speed_bps', v_snipers_trn,
    'war_machines_attack_bps', v_war_machines_atk,
    'war_machines_defense_bps', v_war_machines_def,
    'war_machines_hp_bps', v_war_machines_hp,
    'war_machines_evasion_bps', v_war_machines_eva,
    'war_machines_train_speed_bps', v_war_machines_trn,
    'cargo_attack_bps', v_cargo_atk,
    'cargo_defense_bps', v_cargo_def,
    'cargo_hp_bps', v_cargo_hp,
    'cargo_evasion_bps', v_cargo_eva,
    'cargo_train_speed_bps', v_cargo_trn,
    'def_wall_hp_bps', v_def_wall,
    'dev_wall_hp_bps', v_def_wall,
    'dev_anti_armor_traps_bps', v_def_anti_armor + v_def_counter_siege,
    'dev_anti_sniper_traps_bps', v_def_anti_sniper + v_def_counter_siege,
    'dev_anti_infantry_traps_bps', v_def_anti_infantry + v_def_counter_siege,
    'def_garrison_defense_bps', v_def_garrison_def,
    'def_trap_capacity_bps', v_def_trap_cap,
    'def_garrison_vitality_bps', v_def_garrison_vit,
    'def_garrison_evasion_bps', v_def_garrison_eva,
    'def_counter_siege_bps', v_def_counter_siege,
    'dev_city_fortress_bps', v_def_fortress
  ) || jsonb_build_object(
    'debuff_enemy_all_attack_bps', LEAST(5500, v_debuff_all_atk),
    'debuff_enemy_all_defense_bps', LEAST(5500, v_debuff_all_def),
    'debuff_enemy_infantry_defense_bps', LEAST(5500, v_debuff_infantry_def),
    'debuff_enemy_snipers_defense_bps', LEAST(5500, v_debuff_snipers_def),
    'debuff_enemy_war_machines_defense_bps', LEAST(5500, v_debuff_war_machines_def),
    'debuff_enemy_cargo_defense_bps', LEAST(5500, v_debuff_cargo_def),
    'debuff_enemy_infantry_attack_bps', LEAST(5500, v_debuff_infantry_atk),
    'debuff_enemy_snipers_attack_bps', LEAST(5500, v_debuff_snipers_atk),
    'debuff_enemy_all_hp_bps', LEAST(5500, v_debuff_all_hp),
    'debuff_enemy_evasion_bps', LEAST(5500, v_debuff_eva),
    'debuff_enemy_speed_bps', LEAST(5500, v_debuff_spd),
    'sup_gather_speed_bps', v_sup_gather_spd,
    'sup_heal_speed_bps', v_sup_heal_spd,
    'sup_heal_cost_reduction_bps', LEAST(5000, v_sup_heal_cost),
    'sup_hospital_cap_bps', v_sup_hosp_cap,
    'sup_march_speed_bps', v_sup_march_spd,
    'sup_return_speed_bps', v_sup_return_spd,
    'sup_hideout_cap_bps', v_sup_hideout_cap,
    'sup_vault_prot_bps', v_sup_vault_prot,
    'sup_rally_logistics_bps', v_sup_rally,
    'eco_city_revenue_bps', v_eco_city_rev,
    'eco_supply_efficiency_bps', LEAST(4000, v_eco_supply_eff),
    'eco_cargo_load_bps', v_eco_cargo_load,
    'eco_agro_yield_bps', v_eco_agro,
    'eco_industrial_output_bps', v_eco_ind,
    'eco_aviation_profit_bps', v_eco_air,
    'eco_space_mining_bps', v_eco_space,
    'eco_empire_treasury_bps', v_eco_treasury,
    'dev_construction_speed_bps', v_dev_build_spd,
    'dev_construction_cost_bps', LEAST(4000, v_dev_build_cost),
    'dev_research_speed_bps', v_dev_res_spd,
    'total_science_power', v_power
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.start_science_research(
  p_tech_key text,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean text := public._normalize_science_tech_key(p_tech_key);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_cfg public.science_tech_configs%ROWTYPE;
  v_prog public.player_science_research%ROWTYPE;
  v_center_lvl int := 0;
  v_prereq_lvl int := 0;
  v_busy_count int := 0;
  v_sci_bonuses jsonb;
  v_gear_bonuses jsonb := '{}'::jsonb;
  v_res_speed_bps int := 0;
  v_cost_cash bigint := 0;
  v_cost_food bigint := 0;
  v_cost_iron bigint := 0;
  v_cost_oil bigint := 0;
  v_w_food numeric;
  v_w_iron numeric;
  v_w_oil numeric;
  v_unlock_oil boolean := false;
  v_dur_secs int := 60;
  v_profile_json jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean AND enabled = true;
  IF NOT FOUND THEN RAISE EXCEPTION 'INVALID_TECH_KEY:Unknown technology %', v_clean; END IF;

  PERFORM public._science_finalize_due_locked(v_user_id, v_now);

  v_center_lvl := public._science_research_center_level(v_user_id);
  IF v_center_lvl < v_cfg.required_center_level THEN
    RAISE EXCEPTION 'CENTER_LEVEL_TOO_LOW:Requires Research Center Lv %', v_cfg.required_center_level;
  END IF;

  IF v_cfg.prereq_tech_key IS NOT NULL AND v_cfg.prereq_min_level > 0 THEN
    SELECT COALESCE(r.level, 0) INTO v_prereq_lvl
    FROM public.player_science_research r
    WHERE r.user_id = v_user_id AND r.tech_key = v_cfg.prereq_tech_key;
    IF COALESCE(v_prereq_lvl, 0) < v_cfg.prereq_min_level THEN
      RAISE EXCEPTION 'PREREQ_NOT_MET:Requires % Lv % first', v_cfg.prereq_tech_key, v_cfg.prereq_min_level;
    END IF;
  END IF;

  SELECT COUNT(*)::int INTO v_busy_count
  FROM public.player_science_research
  WHERE user_id = v_user_id AND upgrading_ends_at IS NOT NULL;
  IF v_busy_count > 0 THEN
    RAISE EXCEPTION 'SCIENCE_QUEUE_BUSY:Another research project is already active';
  END IF;

  INSERT INTO public.player_science_research (user_id, tech_key, level, updated_at)
  VALUES (v_user_id, v_clean, 0, v_now)
  ON CONFLICT (user_id, tech_key) DO NOTHING;

  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF v_prog.level >= v_cfg.max_level THEN
    RAISE EXCEPTION 'TECH_MAX_LEVEL:Technology has reached max level';
  END IF;

  v_sci_bonuses := public.get_player_research_bonuses(v_user_id);
  v_gear_bonuses := public.get_player_combat_gear_bonuses(v_user_id);
  v_res_speed_bps := COALESCE(NULLIF(v_sci_bonuses->>'dev_research_speed_bps', '')::int, 0)
                   + COALESCE(NULLIF(v_gear_bonuses->>'research_speed_bps', '')::int, 0);

  v_cost_cash := ROUND(v_cfg.base_cost_cash::numeric * POWER(1.55::numeric, v_prog.level))::bigint;
  v_unlock_oil := (v_cfg.required_center_level >= 6 OR v_prog.level >= 3);

  CASE v_cfg.branch_key
    WHEN 'military' THEN v_w_food := 0.45; v_w_iron := 0.35; v_w_oil := 0.20;
    WHEN 'defense' THEN v_w_food := 0.25; v_w_iron := 0.45; v_w_oil := 0.18;
    WHEN 'art_of_war' THEN v_w_food := 0.35; v_w_iron := 0.35; v_w_oil := 0.25;
    WHEN 'support' THEN v_w_food := 0.45; v_w_iron := 0.15; v_w_oil := 0.12;
    ELSE v_w_food := 0.20; v_w_iron := 0.30; v_w_oil := 0.22;
  END CASE;

  v_cost_food := ROUND(v_cost_cash::numeric * v_w_food)::bigint;
  v_cost_iron := ROUND(v_cost_cash::numeric * v_w_iron)::bigint;
  v_cost_oil := CASE WHEN v_unlock_oil THEN ROUND(v_cost_cash::numeric * v_w_oil)::bigint ELSE 0::bigint END;

  v_dur_secs := GREATEST(
    15,
    ROUND(
      (v_cfg.base_duration_secs::numeric * POWER(1.5::numeric, v_prog.level))
      / (1.0::numeric + (v_res_speed_bps::numeric / 10000.0::numeric))
    )::int
  );

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0) < v_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'food', '')::bigint, 0) < v_cost_food THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'iron', '')::bigint, 0) < v_cost_iron THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'oil', '')::bigint, 0) < v_cost_oil THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for research';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost_cash,
      food = food - v_cost_food,
      iron = iron - v_cost_iron,
      oil = oil - v_cost_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_science_research
  SET upgrading_ends_at = v_now + make_interval(secs => v_dur_secs),
      upgrading_cost_cash = v_cost_cash,
      upgrading_cost_food = v_cost_food,
      upgrading_cost_iron = v_cost_iron,
      upgrading_cost_oil = v_cost_oil,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  v_result := public._science_build_payload(v_user_id, v_now) || jsonb_build_object(
    'cash_spent', v_cost_cash,
    'food_spent', v_cost_food,
    'iron_spent', v_cost_iron,
    'oil_spent', v_cost_oil,
    'tech_key', v_clean,
    'duration_secs', v_dur_secs
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_science_research(
  p_tech_key text,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean text := public._normalize_science_tech_key(p_tech_key);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_cfg public.science_tech_configs%ROWTYPE;
  v_prog public.player_science_research%ROWTYPE;
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_profile_json jsonb;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean;
  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF NOT FOUND OR v_prog.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_prog.upgrading_ends_at - v_now)))::int);
  v_cost_bullion := CASE WHEN v_rem_secs <= 0 THEN 0 ELSE public.compute_bullion_speedup_cost(v_rem_secs) END;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for research speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost_bullion
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_science_research
  SET level = LEAST(COALESCE(v_cfg.max_level, 10), level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('bullion_spent', v_cost_bullion, 'tech_key', v_clean);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.ensure_player_heroes_locked(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cfg record;
  v_has_garrison boolean := false;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN;
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.player_heroes
    WHERE user_id = p_user_id AND garrison_slot IS NOT NULL
  ) INTO v_has_garrison;

  FOR v_cfg IN SELECT * FROM public.hero_configs ORDER BY sort_order ASC LOOP
    INSERT INTO public.player_heroes (
      user_id, hero_key, is_unlocked, level, xp, stars, shards, garrison_slot, updated_at
    )
    VALUES (
      p_user_id,
      v_cfg.hero_key,
      v_cfg.is_starter,
      1,
      0,
      1,
      0,
      CASE WHEN v_cfg.is_starter AND NOT v_has_garrison THEN 1 ELSE NULL END,
      timezone('utc', now())
    )
    ON CONFLICT (user_id, hero_key) DO NOTHING;

    IF v_cfg.is_starter THEN
      UPDATE public.player_heroes
      SET is_unlocked = true
      WHERE user_id = p_user_id AND hero_key = v_cfg.hero_key AND is_unlocked = false;
    END IF;
  END LOOP;

  UPDATE public.player_profiles
  SET heroes_initialized = true
  WHERE (id = p_user_id OR user_id = p_user_id)
    AND heroes_initialized = false;
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_heroes_combat_bonuses(
  p_user_id uuid,
  p_hero_keys jsonb DEFAULT NULL,
  p_for_garrison boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row record;
  v_lvl_bonus int;
  v_s1 int;
  v_s2 int;
  v_s3 int;
  v_stats jsonb := jsonb_build_object(
    'all_attack_bps', 0,
    'all_defense_bps', 0,
    'all_vitality_bps', 0,
    'all_speed_bps', 0,
    'all_evasion_bps', 0,
    'infantry_attack_bps', 0,
    'infantry_defense_bps', 0,
    'infantry_vitality_bps', 0,
    'infantry_speed_bps', 0,
    'infantry_evasion_bps', 0,
    'snipers_attack_bps', 0,
    'snipers_defense_bps', 0,
    'snipers_vitality_bps', 0,
    'snipers_speed_bps', 0,
    'snipers_evasion_bps', 0,
    'war_machines_attack_bps', 0,
    'war_machines_defense_bps', 0,
    'war_machines_vitality_bps', 0,
    'war_machines_speed_bps', 0,
    'war_machines_evasion_bps', 0,
    'cargo_attack_bps', 0,
    'cargo_defense_bps', 0,
    'cargo_vitality_bps', 0,
    'cargo_speed_bps', 0,
    'cargo_evasion_bps', 0,
    'garrison_defense_bps', 0,
    'siege_attack_bps', 0,
    'march_speed_bps', 0,
    'gather_speed_bps', 0,
    'cargo_load_bps', 0,
    'debuff_enemy_all_attack_bps', 0,
    'debuff_enemy_all_defense_bps', 0
  );
  v_key text;
  v_cur int;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN v_stats;
  END IF;

  FOR v_row IN
    SELECT h.hero_key, h.level, h.stars, c.*
    FROM public.player_heroes h
    JOIN public.hero_configs c ON c.hero_key = h.hero_key
    WHERE h.user_id = p_user_id
      AND h.is_unlocked = true
      AND (
        (p_for_garrison = true AND h.garrison_slot IS NOT NULL)
        OR (
          p_for_garrison = false
          AND p_hero_keys IS NOT NULL
          AND jsonb_typeof(p_hero_keys) = 'array'
          AND h.hero_key = ANY (
            ARRAY(SELECT public._normalize_hero_key(e) FROM jsonb_array_elements_text(p_hero_keys) e)
          )
        )
      )
  LOOP
    v_lvl_bonus := GREATEST(0, v_row.level - 1) * 25;
    v_s1 := v_row.skill1_base_bps + GREATEST(0, v_row.stars - 1) * v_row.skill1_step_bps + v_lvl_bonus;
    v_key := v_row.skill1_stat;
    IF v_stats ? v_key THEN
      v_cur := COALESCE((v_stats->>v_key)::int, 0);
      v_stats := jsonb_set(v_stats, ARRAY[v_key], to_jsonb(v_cur + v_s1), true);
    END IF;

    IF v_row.stars >= 2 THEN
      v_s2 := v_row.skill2_base_bps + GREATEST(0, v_row.stars - 2) * v_row.skill2_step_bps;
      v_key := v_row.skill2_stat;
      IF v_stats ? v_key THEN
        v_cur := COALESCE((v_stats->>v_key)::int, 0);
        v_stats := jsonb_set(v_stats, ARRAY[v_key], to_jsonb(v_cur + v_s2), true);
      END IF;
    END IF;

    IF v_row.stars >= 4 THEN
      v_s3 := v_row.skill3_base_bps + GREATEST(0, v_row.stars - 4) * v_row.skill3_step_bps;
      v_key := v_row.skill3_stat;
      IF v_stats ? v_key THEN
        v_cur := COALESCE((v_stats->>v_key)::int, 0);
        v_stats := jsonb_set(v_stats, ARRAY[v_key], to_jsonb(v_cur + v_s3), true);
      END IF;
    END IF;
  END LOOP;

  RETURN v_stats;
END;
$$;

CREATE OR REPLACE FUNCTION public.recruit_or_star_up_hero(
  p_hero_key text,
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
  v_clean_key text := public._normalize_hero_key(p_hero_key);
  v_existing jsonb;
  v_cfg public.hero_configs%ROWTYPE;
  v_hero public.player_heroes%ROWTYPE;
  v_bag_generic int := 0;
  v_cost int := 0;
  v_use_specific int := 0;
  v_use_generic int := 0;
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

  SELECT * INTO v_cfg FROM public.hero_configs WHERE hero_key = v_clean_key;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_HERO_KEY:Unknown hero %', v_clean_key;
  END IF;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_hero
  FROM public.player_heroes
  WHERE user_id = v_user_id AND hero_key = v_clean_key
  FOR UPDATE;

  IF v_hero.is_unlocked AND v_hero.stars >= 5 THEN
    RAISE EXCEPTION 'MAX_STARS_REACHED:Hero has reached maximum 5 stars';
  END IF;

  v_cost := CASE
    WHEN NOT v_hero.is_unlocked THEN v_cfg.recruit_shards
    ELSE public.compute_hero_star_cost(v_hero.stars)
  END;

  IF to_regclass('public.player_bag_items') IS NOT NULL THEN
    SELECT COALESCE(b.quantity, 0)::int INTO v_bag_generic
    FROM public.player_bag_items b
    WHERE b.user_id = v_user_id AND b.item_key = 'hero_shard_generic'
    FOR UPDATE;
  END IF;
  v_bag_generic := COALESCE(v_bag_generic, 0);

  IF (v_hero.shards + v_bag_generic) < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_SHARDS:Requires % shards (have %)', v_cost, (v_hero.shards + v_bag_generic);
  END IF;

  v_use_specific := LEAST(v_hero.shards, v_cost);
  v_use_generic := v_cost - v_use_specific;

  IF v_use_generic > 0 THEN
    UPDATE public.player_bag_items
    SET quantity = quantity - v_use_generic,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = 'hero_shard_generic';
  END IF;

  IF NOT v_hero.is_unlocked THEN
    UPDATE public.player_heroes
    SET is_unlocked = true,
        shards = shards - v_use_specific,
        stars = 1,
        level = GREATEST(1, level),
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_clean_key;
  ELSE
    UPDATE public.player_heroes
    SET stars = LEAST(5, stars + 1),
        shards = shards - v_use_specific,
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_clean_key;
  END IF;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'hero_key', v_clean_key
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'recruit_or_star_up_hero', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.grant_hero_xp(
  p_hero_key text,
  p_book_item_key text,
  p_quantity int DEFAULT 1,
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
  v_clean_hero text := public._normalize_hero_key(p_hero_key);
  v_clean_book text := lower(trim(COALESCE(p_book_item_key, '')));
  v_qty int := GREATEST(1, LEAST(99, COALESCE(p_quantity, 1)));
  v_existing jsonb;
  v_hero public.player_heroes%ROWTYPE;
  v_bag_qty int := 0;
  v_xp_per_book bigint := 500;
  v_awarded record;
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

  IF v_clean_book NOT IN ('hero_xp_book_small', 'hero_xp_book_large') THEN
    RAISE EXCEPTION 'INVALID_XP_BOOK:Unsupported book item %', v_clean_book;
  END IF;
  v_xp_per_book := CASE WHEN v_clean_book = 'hero_xp_book_large' THEN 2500::bigint ELSE 500::bigint END;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_hero
  FROM public.player_heroes
  WHERE user_id = v_user_id AND hero_key = v_clean_hero
  FOR UPDATE;

  IF NOT FOUND OR NOT v_hero.is_unlocked THEN
    RAISE EXCEPTION 'HERO_LOCKED:Recruit hero before granting XP';
  END IF;
  IF v_hero.level >= 60 THEN
    RAISE EXCEPTION 'MAX_LEVEL_REACHED:Hero is already at max level 60';
  END IF;

  SELECT COALESCE(b.quantity, 0)::int INTO v_bag_qty
  FROM public.player_bag_items b
  WHERE b.user_id = v_user_id AND b.item_key = v_clean_book
  FOR UPDATE;

  IF COALESCE(v_bag_qty, 0) < v_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_XP_BOOKS:Need % of % (have %)', v_qty, v_clean_book, COALESCE(v_bag_qty, 0);
  END IF;

  UPDATE public.player_bag_items
  SET quantity = quantity - v_qty,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_clean_book;

  SELECT * INTO v_awarded
  FROM public.award_hero_xp_locked(v_user_id, v_clean_hero, v_xp_per_book * v_qty::bigint);

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'hero_key', v_clean_hero,
    'new_level', v_awarded.new_level,
    'new_xp', v_awarded.new_xp
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'grant_hero_xp', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.assign_garrison_heroes(
  p_hero_keys text[]
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean text[] := ARRAY[]::text[];
  v_key text;
  v_unlocked boolean;
  v_idx int := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  IF p_hero_keys IS NOT NULL THEN
    FOREACH v_key IN ARRAY p_hero_keys LOOP
      v_key := public._normalize_hero_key(v_key);
      IF v_key = '' OR v_key = ANY (v_clean) THEN
        CONTINUE;
      END IF;
      v_clean := array_append(v_clean, v_key);
    END LOOP;
  END IF;

  IF COALESCE(array_length(v_clean, 1), 0) > 2 THEN
    RAISE EXCEPTION 'MAX_GARRISON_HEROES:Maximum 2 city garrison heroes allowed';
  END IF;

  FOREACH v_key IN ARRAY v_clean LOOP
    SELECT h.is_unlocked INTO v_unlocked
    FROM public.player_heroes h
    WHERE h.user_id = v_user_id AND h.hero_key = v_key
    FOR UPDATE;
    IF NOT FOUND OR NOT COALESCE(v_unlocked, false) THEN
      RAISE EXCEPTION 'HERO_LOCKED:Cannot assign locked hero % to garrison', v_key;
    END IF;
  END LOOP;

  UPDATE public.player_heroes
  SET garrison_slot = NULL,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_idx := 0;
  FOREACH v_key IN ARRAY v_clean LOOP
    v_idx := v_idx + 1;
    UPDATE public.player_heroes
    SET garrison_slot = v_idx,
        updated_at = v_now
    WHERE user_id = v_user_id AND hero_key = v_key;
  END LOOP;

  RETURN public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'garrison_hero_keys', v_clean
  );
END;
$$;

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
  IF v_clean_type NOT IN ('spy', 'attack', 'gather') THEN RAISE EXCEPTION 'Invalid march type'; END IF;

  SELECT m.response INTO v_existing FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  -- Validate requested March Heroes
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
        AND m.status IN ('marching', 'gathering', 'returning')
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
    AND status IN ('marching', 'gathering', 'returning');

  v_max_marches := public.compute_player_max_marches(v_user_id);
  IF v_active_count >= v_max_marches THEN
    RAISE EXCEPTION 'MAX_MARCHES_REACHED:Maximum active marches reached (%)', v_max_marches;
  END IF;

  SELECT * INTO v_target FROM public.world_map_tiles t WHERE t.x = p_target_x AND t.y = p_target_y;
  IF NOT FOUND THEN RAISE EXCEPTION 'Target coordinate has no active node'; END IF;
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

  IF v_clean_type = 'attack' AND v_target.tile_type = 'rebel_camp' THEN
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

  IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type NOT IN ('rebel_camp', 'pve_firm') THEN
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
  v_speed_per_tile := CASE v_clean_type WHEN 'spy' THEN 3 WHEN 'attack' THEN 6 ELSE 7 END;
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
    COALESCE(v_target.owner_name, v_target.tile_type),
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

CREATE OR REPLACE FUNCTION public._resolve_hero_for_unit_class(
  p_user_id uuid,
  p_unit_type text,
  p_hero_keys jsonb DEFAULT NULL,
  p_for_garrison boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_pick record;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT h.hero_key, h.level, h.stars, c.name_ar, c.unit_class
  INTO v_pick
  FROM public.player_heroes h
  JOIN public.hero_configs c ON c.hero_key = h.hero_key
  WHERE h.user_id = p_user_id
    AND h.is_unlocked = true
    AND (
      (p_for_garrison = true AND h.garrison_slot IS NOT NULL)
      OR (
        p_for_garrison = false
        AND p_hero_keys IS NOT NULL
        AND jsonb_typeof(p_hero_keys) = 'array'
        AND h.hero_key = ANY (ARRAY(SELECT public._normalize_hero_key(e) FROM jsonb_array_elements_text(p_hero_keys) e))
      )
    )
  ORDER BY
    CASE WHEN c.unit_class = public._normalize_unit_class(p_unit_type) THEN 0 ELSE 1 END ASC,
    COALESCE(h.garrison_slot, 9) ASC,
    h.level DESC,
    h.stars DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN jsonb_build_object(
    'hero_key', v_pick.hero_key,
    'hero_name', v_pick.name_ar,
    'hero_level', v_pick.level,
    'hero_stars', v_pick.stars
  );
END;
$$;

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
  v_att_avg_spd double precision := 20.0;
  v_att_avg_eva double precision := 15.0;
  v_def_avg_spd double precision := 18.0;
  v_def_avg_eva double precision := 12.0;
  v_att_atk_vs_def double precision := 1.0;
  v_def_atk_vs_def double precision := 1.0;
  v_first_strike_side text := 'attacker';
  v_att_first_mult double precision := 1.0;
  v_def_first_mult double precision := 1.0;
  v_def_dodge_pct double precision := 0.0;
  v_att_dodge_pct double precision := 0.0;
  v_att_volley numeric := 0;
  v_def_volley numeric := 0;
  v_att_squads jsonb := '[]'::jsonb;
  v_def_squads jsonb := '[]'::jsonb;
  v_hero_meta jsonb;
  v_sq_obj jsonb;
  v_att_classes jsonb := '[]'::jsonb;
  v_def_classes jsonb := '[]'::jsonb;
  v_att_cls_sent int[] := ARRAY[0, 0, 0, 0];
  v_att_cls_surv int[] := ARRAY[0, 0, 0, 0];
  v_att_cls_wounded int[] := ARRAY[0, 0, 0, 0];
  v_att_cls_dead int[] := ARRAY[0, 0, 0, 0];
  v_def_cls_sent int[] := ARRAY[0, 0, 0, 0];
  v_def_cls_surv int[] := ARRAY[0, 0, 0, 0];
  v_def_cls_wounded int[] := ARRAY[0, 0, 0, 0];
  v_def_cls_dead int[] := ARRAY[0, 0, 0, 0];
  v_cls_names text[] := ARRAY['infantry', 'snipers', 'war_machines', 'cargo'];
  v_cls_idx int;
  v_att_buffs jsonb;
  v_def_buffs jsonb;
  v_rebel_rewards jsonb := NULL;
  v_xp_gain int := 0;
  v_hero_xp_gain bigint := 0;
  v_hkey text;
  v_new_xp bigint := 0;
  v_new_cmd_lvl int := 1;
  v_crystal_keys text[] := ARRAY['crystal_red_lv1', 'crystal_blue_lv1', 'crystal_green_lv1', 'crystal_purple_lv1'];
  v_drop_crystal text;
  v_details jsonb;
  v_def_details jsonb;
  v_alliance_tag text;
  v_resolved_count int := 0;
  i int;
BEGIN
  -- 1. Launch rallies whose prep window ended
  FOR v_rally IN
    SELECT * FROM public.world_rallies
    WHERE status = 'preparing' AND prep_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    SELECT COALESCE(jsonb_agg(elem), '[]'::jsonb)
    INTO v_merged_units
    FROM public.world_rally_members rm,
         LATERAL jsonb_array_elements(rm.units) elem
    WHERE rm.rally_id = v_rally.id;

    SELECT to_jsonb(p) INTO v_leader_profile
    FROM public.player_profiles p WHERE p.id = v_rally.leader_user_id OR p.user_id = v_rally.leader_user_id LIMIT 1;
    v_ox := COALESCE(NULLIF(v_leader_profile->>'map_x', '')::int, 100);
    v_oy := COALESCE(NULLIF(v_leader_profile->>'map_y', '')::int, 100);
    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_rally.leader_user_id) ELSE '{}'::jsonb END;
    v_dist := GREATEST(1.0, sqrt(power(v_rally.target_x - v_ox, 2) + power(v_rally.target_y - v_oy, 2)));
    v_travel_secs := GREATEST(8, LEAST(600, ROUND((v_dist * 6) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_rally_logistics_bps', '')::int, 0))::numeric / 10000.0)))::int));

    UPDATE public.world_rallies SET status = 'marching' WHERE id = v_rally.id;

    INSERT INTO public.world_marches (
      idempotency_key, owner_user_id, owner_name, march_type,
      origin_x, origin_y, target_x, target_y, target_label,
      units, hero_keys, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, '[]'::jsonb, v_now, v_now + make_interval(secs => v_travel_secs),
      v_now + make_interval(secs => v_travel_secs * 2), 'marching', v_rally.id
    );
  END LOOP;

  -- 2A. Finalize completed timed gathering marches -> 'returning'
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'gathering' AND gathering_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;

    v_gather_amt := LEAST(
      GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
      GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0))
    );

    v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
    IF FOUND THEN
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

    -- Spy march branch
    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0; v_def_food := 0; v_def_iron := 0; v_def_oil := 0;
      v_def_storage_lvl := 0;
      IF v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
        SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
        FROM public.player_buildings b
        WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);
        v_def_cash := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0) - v_caps.safe_cash);
        v_def_food := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0) - v_caps.safe_food);
        v_def_iron := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0) - v_caps.safe_iron);
        v_def_oil := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0) - v_caps.safe_oil);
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
          'tile_type', v_target.tile_type,
          'level', v_target.level,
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

      IF v_target.occupying_user_id IS NOT NULL AND v_target.occupying_user_id <> v_march.owner_user_id
         AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now) THEN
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
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;
      v_def_gear := public.get_player_combat_gear_bonuses(v_target.owner_user_id);
      v_def_hero := public.compute_heroes_combat_bonuses(v_target.owner_user_id, NULL, true);
    ELSIF v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      SELECT * INTO v_occ_march
      FROM public.world_marches
      WHERE id = v_target.occupying_march_id AND status = 'gathering'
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

    -- Compute attacker 5-stat totals (Research + Active Gear/Crystals + March Heroes - Defender Art of War/Hero Debuffs)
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

    -- Case 1: PvP Player HQ Battle
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1 FOR UPDATE;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      SELECT * INTO v_def_defense FROM public.player_city_defenses WHERE user_id = v_target.owner_user_id FOR UPDATE;

      SELECT COALESCE((
        SELECT u.unit_type FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        ORDER BY u.ready_count DESC LIMIT 1
      ), 'infantry') INTO v_def_dominant_type;

      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.tier, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_def_sent := v_def_sent + v_def_stack.ready_count;
        v_def_power := v_def_power + (v_st.power::numeric * v_def_stack.ready_count);
        DECLARE
          v_da_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_attack_bps'), '')::int, 0);
          v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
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
          v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_vitality_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_da_bps::numeric / 10000.0);
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_dd_bps::numeric / 10000.0);
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_dv_bps::numeric / 10000.0);
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_ds_bps::numeric / 10000.0);
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_de_bps::numeric / 10000.0);
        END;
      END LOOP;

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 12.0 END;

      v_traps_triggered := v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps;
      v_trap_power :=
        ((v_def_defense.anti_armor_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_anti_armor_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.anti_sniper_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_anti_sniper_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.anti_infantry_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_anti_infantry_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.wall_level * 95)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_wall_hp_bps', '')::int, 0)::numeric / 10000.0));

      IF v_att_sent > 0 AND v_att_siege_share > 0 THEN
        v_trap_power := v_trap_power * GREATEST(0.35, 1.0 - LEAST(0.65, (v_att_siege_share / v_att_sent::numeric) * (0.35 + COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0)::numeric / 30000.0)));
      END IF;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, (GREATEST(120.0, v_def_eff_atk::double precision + v_trap_power::double precision) / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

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

    -- Case 2: Occupied Resource Tile PvP Field Raid
    ELSIF v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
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
      ELSE
        IF v_def_survived > 0 THEN
          UPDATE public.world_marches SET units = v_def_surviving WHERE id = v_occ_march.id;
        ELSE
          UPDATE public.world_map_tiles
          SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
          WHERE x = v_target.x AND y = v_target.y;
          UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
        END IF;
      END IF;

    -- Case 3: NPC Rebel Camp Lv.1-30 / PvE Firm / Global Exchange / Empty Node
    ELSE
      v_def_power := CASE
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        WHEN v_target.tile_type = 'rebel_camp' THEN GREATEST(400, (250 * v_target.level + 95 * v_target.level * v_target.level))
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;
      v_def_eff_atk := v_def_power * 0.55;
      v_def_eff_def := v_def_power * 0.65;
      v_def_eff_vit := v_def_power * 1.40;
      v_def_sent := GREATEST(10, (v_def_power / 12)::int);
      v_def_avg_spd := CASE WHEN v_target.tile_type = 'rebel_camp' THEN (14.0 + v_target.level * 0.4) ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_target.tile_type = 'rebel_camp' THEN (8.0 + v_target.level * 0.3) ELSE 10.0 END;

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

        IF v_target.tile_type = 'rebel_camp' THEN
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

          -- Award Hero XP to participating March Heroes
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
        ELSE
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
      'all_evasion_bps', COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'infantry_attack_bps', COALESCE(NULLIF(v_att_sci->>'infantry_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_attack_bps', '')::int, 0),
      'infantry_defense_bps', COALESCE(NULLIF(v_att_sci->>'infantry_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_infantry_defense_bps', '')::int, 0),
      'infantry_vitality_bps', COALESCE(NULLIF(v_att_sci->>'infantry_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_vitality_bps', '')::int, 0),
      'snipers_attack_bps', COALESCE(NULLIF(v_att_sci->>'snipers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_attack_bps', '')::int, 0),
      'snipers_defense_bps', COALESCE(NULLIF(v_att_sci->>'snipers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_snipers_defense_bps', '')::int, 0),
      'snipers_vitality_bps', COALESCE(NULLIF(v_att_sci->>'snipers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_vitality_bps', '')::int, 0),
      'war_machines_attack_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_attack_bps', '')::int, 0),
      'war_machines_defense_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_war_machines_defense_bps', '')::int, 0),
      'war_machines_vitality_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_vitality_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_att_sci->>'cargo_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_att_sci->>'cargo_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_att_sci->>'cargo_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_vitality_bps', '')::int, 0),
      'siege_attack_bps', COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0)
    );

    v_def_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'infantry_attack_bps', COALESCE(NULLIF(v_def_sci->>'infantry_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_infantry_attack_bps', '')::int, 0),
      'infantry_defense_bps', COALESCE(NULLIF(v_def_sci->>'infantry_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_infantry_defense_bps', '')::int, 0),
      'infantry_vitality_bps', COALESCE(NULLIF(v_def_sci->>'infantry_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_vitality_bps', '')::int, 0),
      'snipers_attack_bps', COALESCE(NULLIF(v_def_sci->>'snipers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_snipers_attack_bps', '')::int, 0),
      'snipers_defense_bps', COALESCE(NULLIF(v_def_sci->>'snipers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_snipers_defense_bps', '')::int, 0),
      'snipers_vitality_bps', COALESCE(NULLIF(v_def_sci->>'snipers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_vitality_bps', '')::int, 0),
      'war_machines_attack_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_attack_bps', '')::int, 0),
      'war_machines_defense_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_war_machines_defense_bps', '')::int, 0),
      'war_machines_vitality_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_vitality_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_def_sci->>'cargo_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_def_sci->>'cargo_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_def_sci->>'cargo_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_vitality_bps', '')::int, 0)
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

    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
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
        'دفاع عن نقطة الجمع ضد ' || v_march.owner_name,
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
        WHEN v_target.tile_type = 'rebel_camp' THEN 'تقرير معركة متمردين Lv.' || v_target.level::text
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

-- 9. Explicit Security Grants for Step 6.6 Functions
REVOKE ALL ON FUNCTION public._normalize_unit_class(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_unit_class(text) TO authenticated;

REVOKE ALL ON FUNCTION public._normalize_barracks_key(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_barracks_key(text) TO authenticated;

REVOKE ALL ON FUNCTION public._normalize_trap_type(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_trap_type(text) TO authenticated;

REVOKE ALL ON FUNCTION public._normalize_hero_key(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_hero_key(text) TO authenticated;

REVOKE ALL ON FUNCTION public._normalize_science_tech_key(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._normalize_science_tech_key(text) TO authenticated;

REVOKE ALL ON FUNCTION public._remap_unit_jsonb_array(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._remap_unit_jsonb_array(jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public._remap_buff_jsonb_keys(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._remap_buff_jsonb_keys(jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public.get_building_unlock_hq_level(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_building_unlock_hq_level(text) TO authenticated;

REVOKE ALL ON FUNCTION public.resolve_player_building_category(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_player_building_category(text) TO authenticated;

REVOKE ALL ON FUNCTION public.initialize_player_buildings(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.initialize_player_buildings(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.construct_player_building(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.construct_player_building(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_counter_multiplier(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_counter_multiplier(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_unit_tier_stats(text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_unit_tier_stats(text, int) TO authenticated;

REVOKE ALL ON FUNCTION public.train_units(text, int, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.train_units(text, int, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.start_heal_wounded_units(text, int, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_heal_wounded_units(text, int, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_unit_training(text, int, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_unit_training(text, int, text) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_unit_healing(text, int, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_unit_healing(text, int, text) TO authenticated;

REVOKE ALL ON FUNCTION public.update_hideout_shelter(text, int, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_hideout_shelter(text, int, int) TO authenticated;

REVOKE ALL ON FUNCTION public.reserve_units_for_march(uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reserve_units_for_march(uuid, jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public.build_defense_traps(text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.build_defense_traps(text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_research_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_research_bonuses(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.start_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.ensure_player_heroes_locked(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ensure_player_heroes_locked(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_heroes_combat_bonuses(uuid, jsonb, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_heroes_combat_bonuses(uuid, jsonb, boolean) TO authenticated;

REVOKE ALL ON FUNCTION public.recruit_or_star_up_hero(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recruit_or_star_up_hero(text, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.grant_hero_xp(text, text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.grant_hero_xp(text, text, int, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.assign_garrison_heroes(text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_garrison_heroes(text[]) TO authenticated;

REVOKE ALL ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid, jsonb) TO authenticated;

REVOKE ALL ON FUNCTION public._resolve_hero_for_unit_class(uuid, text, jsonb, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._resolve_hero_for_unit_class(uuid, text, jsonb, boolean) TO authenticated;

REVOKE ALL ON FUNCTION public.resolve_due_marches() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;