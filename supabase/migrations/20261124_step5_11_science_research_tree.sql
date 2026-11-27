-- ============================================================================
-- Kings of Money (KOM) - Step 5.11
-- SLG Science & Research Center (4 Main Branches x 42 Technologies x Lv 0..10)
-- - Branches: military (18), economy (8), support (8), development (8)
-- - Single Active Research Queue + Prerequisites + Research Center Level Gate
-- - Instant Finish with Bullion + Cancel with 50% Cash Refund
-- - Real Server-Authoritative Hooks: get_player_research_bonuses(uuid) wired
--   into train_units, start_heal_wounded_units, dispatch_world_march,
--   resolve_due_marches, compute_building_upgrade_quote, collect_building_income,
--   collect_all_buildings_income, and recalculate_player_power_score
-- ============================================================================

-- 1. Live-Tunable Technology Catalog Table
CREATE TABLE IF NOT EXISTS public.science_tech_configs (
  tech_key text PRIMARY KEY,
  branch_key text NOT NULL CHECK (branch_key IN ('military', 'economy', 'support', 'development')),
  tier_row int NOT NULL CHECK (tier_row BETWEEN 1 AND 8),
  col_slot int NOT NULL CHECK (col_slot BETWEEN 0 AND 3),
  name_ar text NOT NULL,
  name_en text NOT NULL,
  desc_ar text NOT NULL,
  desc_en text NOT NULL,
  max_level int NOT NULL DEFAULT 10 CHECK (max_level BETWEEN 1 AND 10),
  required_center_level int NOT NULL DEFAULT 1 CHECK (required_center_level BETWEEN 1 AND 30),
  prereq_tech_key text NULL REFERENCES public.science_tech_configs(tech_key),
  prereq_min_level int NOT NULL DEFAULT 0 CHECK (prereq_min_level BETWEEN 0 AND 10),
  base_cost_cash bigint NOT NULL CHECK (base_cost_cash > 0),
  base_duration_secs int NOT NULL CHECK (base_duration_secs >= 30),
  bonus_bps_per_level int NOT NULL DEFAULT 0,
  power_per_level int NOT NULL DEFAULT 250,
  unit_scope text NULL CHECK (unit_scope IS NULL OR unit_scope IN ('guards', 'hackers', 'media', 'cargo')),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.science_tech_configs (
  tech_key, branch_key, tier_row, col_slot, name_ar, name_en, desc_ar, desc_en,
  max_level, required_center_level, prereq_tech_key, prereq_min_level,
  base_cost_cash, base_duration_secs, bonus_bps_per_level, power_per_level, unit_scope, sort_order
)
VALUES
  -- MILITARY BRANCH (18 Nodes)
  ('mil_combat_doctrine', 'military', 1, 1, 'العقيدة القتالية', 'Combat Doctrine', 'يرفع الهجوم والدفاع العام لجميع القوات +1% لكل مستوى', 'Boosts all troops attack & defense +1% per level', 10, 1, NULL, 0, 8000, 180, 100, 220, NULL, 1),

  ('mil_guards_attack', 'military', 2, 0, 'تسليح الحراس', 'Guards Firepower', 'يزيد قوة هجوم الحراس +3% لكل مستوى', 'Increases Guards attack +3% per level', 10, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'guards', 2),
  ('mil_guards_defense', 'military', 2, 1, 'تدريع الحراس', 'Guards Armor', 'يزيد دفاع الحراس +3% لكل مستوى', 'Increases Guards defense +3% per level', 10, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'guards', 3),
  ('mil_guards_hp', 'military', 2, 2, 'حيوية الحراس', 'Guards Vitality', 'يزيد حيوية الحراس ويقلل خسائرهم +3% لكل مستوى', 'Increases Guards vitality & lowers losses +3% per level', 10, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'guards', 4),
  ('mil_guards_train_speed', 'military', 2, 3, 'تدريب الحراس السريع', 'Rapid Guards Training', 'يسرّع تدريب الحراس +3% لكل مستوى', 'Accelerates Guards training speed +3% per level', 10, 1, 'mil_combat_doctrine', 1, 9500, 220, 300, 220, 'guards', 5),

  ('mil_hackers_attack', 'military', 3, 0, 'اختراق هجومي', 'Cyber Offense', 'يزيد قوة هجوم المخترقين +3% لكل مستوى', 'Increases Hackers attack +3% per level', 10, 3, 'mil_guards_attack', 2, 16000, 360, 300, 280, 'hackers', 6),
  ('mil_hackers_defense', 'military', 3, 1, 'جدران الحماية', 'Firewall Defense', 'يزيد دفاع المخترقين +3% لكل مستوى', 'Increases Hackers defense +3% per level', 10, 3, 'mil_guards_defense', 2, 16000, 360, 300, 280, 'hackers', 7),
  ('mil_hackers_hp', 'military', 3, 2, 'مرونة المخترقين', 'Hackers Resilience', 'يزيد حيوية المخترقين +3% لكل مستوى', 'Increases Hackers vitality +3% per level', 10, 3, 'mil_guards_hp', 2, 16000, 360, 300, 280, 'hackers', 8),
  ('mil_hackers_train_speed', 'military', 3, 3, 'تجنيد المخترقين', 'Cyber Recruitment', 'يسرّع تدريب المخترقين +3% لكل مستوى', 'Accelerates Hackers training speed +3% per level', 10, 3, 'mil_guards_train_speed', 2, 15000, 320, 300, 240, 'hackers', 9),

  ('mil_media_attack', 'military', 4, 0, 'حرب الإعلام', 'Media Blitz', 'يزيد قوة هجوم فريق الإعلام +3% لكل مستوى', 'Increases Media attack +3% per level', 10, 5, 'mil_hackers_attack', 2, 24000, 540, 300, 310, 'media', 10),
  ('mil_media_defense', 'military', 4, 1, 'دروع السمعة', 'PR Shielding', 'يزيد دفاع فريق الإعلام +3% لكل مستوى', 'Increases Media defense +3% per level', 10, 5, 'mil_hackers_defense', 2, 24000, 540, 300, 310, 'media', 11),
  ('mil_media_hp', 'military', 4, 2, 'حيوية الإعلام', 'Media Endurance', 'يزيد حيوية فريق الإعلام +3% لكل مستوى', 'Increases Media vitality +3% per level', 10, 5, 'mil_hackers_hp', 2, 24000, 540, 300, 310, 'media', 12),
  ('mil_media_train_speed', 'military', 4, 3, 'تعبئة الإعلام', 'Media Mobilization', 'يسرّع تدريب فريق الإعلام +3% لكل مستوى', 'Accelerates Media training speed +3% per level', 10, 5, 'mil_hackers_train_speed', 2, 22000, 480, 300, 260, 'media', 13),

  ('mil_cargo_attack', 'military', 5, 0, 'تسليح القوافل', 'Armed Convoys', 'يزيد قوة هجوم فريق الشحن +3% لكل مستوى', 'Increases Cargo Team attack +3% per level', 10, 7, 'mil_media_attack', 2, 34000, 720, 300, 340, 'cargo', 14),
  ('mil_cargo_defense', 'military', 5, 1, 'تدريع الشاحنات', 'Armored Freight', 'يزيد دفاع فريق الشحن +3% لكل مستوى', 'Increases Cargo Team defense +3% per level', 10, 7, 'mil_media_defense', 2, 34000, 720, 300, 340, 'cargo', 15),
  ('mil_cargo_hp', 'military', 5, 2, 'حيوية فريق الشحن', 'Convoy Durability', 'يزيد حيوية فريق الشحن +3% لكل مستوى', 'Increases Cargo Team vitality +3% per level', 10, 7, 'mil_media_hp', 2, 34000, 720, 300, 340, 'cargo', 16),
  ('mil_cargo_train_speed', 'military', 5, 3, 'حشد اللوجستيين', 'Swift Convoy Drills', 'يسرّع تدريب فريق الشحن +3% لكل مستوى', 'Accelerates Cargo Team training +3% per level', 10, 7, 'mil_media_train_speed', 2, 30000, 660, 300, 290, 'cargo', 17),

  ('mil_march_capacity', 'military', 6, 1, 'قيادة الفيالق', 'Legion Command', 'يزيد سعة المسيرة +5% والهجوم والدفاع الشامل +2% لكل مستوى', 'Expands march capacity +5% and all troop atk/def +2% per level', 10, 10, 'mil_cargo_attack', 2, 65000, 1200, 500, 450, NULL, 18),

  -- ECONOMY BRANCH (8 Nodes)
  ('eco_city_revenue', 'economy', 1, 0, 'إيرادات المشاريع', 'Project Revenues', 'يزيد أرباح مشاريع المدينة عند التحصيل +3% لكل مستوى', 'Boosts city operating revenue on collection +3% per level', 10, 1, NULL, 0, 8500, 200, 300, 240, NULL, 19),
  ('eco_supply_efficiency', 'economy', 1, 2, 'كفاءة سلاسل التوريد', 'Supply Efficiency', 'يخفض استهلاك وتكلفة التوريد التشغيلي +2.5% لكل مستوى', 'Cuts operational supply costs +2.5% per level', 10, 1, NULL, 0, 8500, 200, 250, 240, NULL, 20),
  ('eco_cargo_load', 'economy', 2, 0, 'حمولة القوافل', 'Heavy Cargo Payload', 'يزيد حمولة الغنائم والموارد في المسيرات +5% لكل مستوى', 'Increases march loot & gather load +5% per level', 10, 3, 'eco_city_revenue', 2, 16000, 360, 500, 260, NULL, 21),
  ('eco_agro_yield', 'economy', 2, 2, 'الهندسة الزراعية', 'Agro Engineering', 'يرفع عوائد الزراعة والثروة الحيوانية +3% لكل مستوى', 'Boosts Agro Farm harvests & craft value +3% per level', 10, 3, 'eco_supply_efficiency', 2, 16000, 360, 300, 260, NULL, 22),
  ('eco_industrial_output', 'economy', 3, 2, 'الأتمتة الصناعية', 'Industrial Automation', 'يعزز أرباح المصانع والتصدير الدولي +3% لكل مستوى', 'Enhances factory & global trade payouts +3% per level', 10, 6, 'eco_agro_yield', 2, 28000, 600, 300, 300, NULL, 23),
  ('eco_aviation_profit', 'economy', 3, 0, 'اقتصاديات الطيران', 'Aviation Economics', 'يزيد أرباح رحلات المطار الدولي +3% لكل مستوى', 'Increases International Airport flight revenue +3% per level', 10, 6, 'eco_cargo_load', 2, 28000, 600, 300, 300, NULL, 24),
  ('eco_space_mining', 'economy', 4, 0, 'التعدين الكوني', 'Cosmic Mining', 'يرفع قيمة عوائد المعادن الكونية +3% لكل مستوى', 'Boosts cosmic ore exchange payouts +3% per level', 10, 9, 'eco_aviation_profit', 2, 48000, 900, 300, 360, NULL, 25),
  ('eco_empire_treasury', 'economy', 4, 2, 'الخزينة الملكية', 'Royal Treasury', 'مضاعف شامل إضافي لأرباح المدينة +4% لكل مستوى', 'Extra global city revenue multiplier +4% per level', 10, 9, 'eco_industrial_output', 3, 55000, 1080, 400, 400, NULL, 26),

  -- SUPPORT & LOGISTICS BRANCH (8 Nodes)
  ('sup_heal_speed', 'support', 1, 0, 'الاستشفاء السريع', 'Rapid Triage', 'يسرّع علاج الجرحى في المستشفى +4% لكل مستوى', 'Speeds up wounded troop healing +4% per level', 10, 1, NULL, 0, 8000, 180, 400, 240, NULL, 27),
  ('sup_march_speed', 'support', 1, 2, 'مسير القوافل السريع', 'Forced March', 'يزيد سرعة سير الجنود والمسيرات +4% لكل مستوى', 'Boosts world march travel speed +4% per level', 10, 1, NULL, 0, 8000, 180, 400, 240, NULL, 28),
  ('sup_heal_cost', 'support', 2, 0, 'ترشيد الدواء', 'Medical Logistics', 'يخفض تكلفة علاج الجرحى +3% لكل مستوى', 'Reduces hospital healing cash cost +3% per level', 10, 3, 'sup_heal_speed', 2, 15000, 320, 300, 260, NULL, 29),
  ('sup_hospital_capacity', 'support', 2, 1, 'توسعة أجنحة المستشفى', 'Hospital Expansion', 'يزيد سعة المستشفى لاستيعاب الجرحى +8% لكل مستوى', 'Expands hospital wounded capacity +8% per level', 10, 3, 'sup_heal_speed', 2, 18000, 380, 800, 280, NULL, 30),
  ('sup_return_speed', 'support', 3, 2, 'انسحاب تكتيكي', 'Swift Return', 'يزيد سرعة عودة المسيرات +5% لكل مستوى', 'Accelerates march return speed +5% per level', 10, 5, 'sup_march_speed', 2, 24000, 480, 500, 300, NULL, 31),
  ('sup_hideout_capacity', 'support', 3, 1, 'توسعة المخبأ', 'Deep Bunker', 'يرفع سعة المخبأ لإيواء القوات +6% لكل مستوى', 'Expands troop shelter capacity +6% per level', 10, 5, 'sup_hospital_capacity', 2, 24000, 480, 600, 300, NULL, 32),
  ('sup_vault_protection', 'support', 4, 1, 'تشفير الخزينة', 'Vault Encryption', 'يزيد سعة الحماية النقدية بالخزينة +6% لكل مستوى', 'Strengthens protected vault capacity +6% per level', 10, 8, 'sup_hideout_capacity', 2, 42000, 800, 600, 350, NULL, 33),
  ('sup_rally_logistics', 'support', 4, 2, 'لوجستيات الحشود', 'Rally Logistics', 'يعزز تنسيق وسرعة حشود التحالف +5% لكل مستوى', 'Boosts alliance rally coordination & speed +5% per level', 10, 8, 'sup_return_speed', 3, 45000, 900, 500, 380, NULL, 34),

  -- DEVELOPMENT & FORTIFICATIONS BRANCH (8 Nodes)
  ('dev_construction_speed', 'development', 1, 0, 'هندسة التشييد', 'Construction Speed', 'يسرّع تطوير وترقية جميع المباني +3.5% لكل مستوى', 'Accelerates all building upgrades +3.5% per level', 10, 1, NULL, 0, 8500, 200, 350, 250, NULL, 35),
  ('dev_research_speed', 'development', 1, 2, 'منهجية الأبحاث', 'Research Acceleration', 'يسرّع جميع الأبحاث العلمية +4% لكل مستوى', 'Accelerates all science research +4% per level', 10, 1, NULL, 0, 8500, 200, 400, 250, NULL, 36),
  ('dev_construction_cost', 'development', 2, 0, 'اقتصاد المواد', 'Cost Architecture', 'يخفض تكلفة ترقية المباني +2.5% لكل مستوى', 'Reduces building upgrade cash cost +2.5% per level', 10, 3, 'dev_construction_speed', 2, 16000, 360, 250, 270, NULL, 37),
  ('dev_wall_durability', 'development', 2, 2, 'أسوار التيتانيوم', 'Titanium Perimeter', 'يرفع قوة سور الأمن +6% لكل مستوى', 'Boosts security wall defensive strength +6% per level', 10, 3, 'dev_research_speed', 2, 16000, 360, 600, 270, NULL, 38),
  ('dev_legal_traps', 'development', 3, 0, 'حصار قانوني', 'Legal Deterrence', 'يرفع فعالية الفخاخ القانونية +5% لكل مستوى', 'Boosts Legal Traps damage +5% per level', 10, 6, 'dev_wall_durability', 2, 26000, 540, 500, 300, NULL, 39),
  ('dev_media_traps', 'development', 3, 1, 'تشويش إعلامي', 'Media Counter-Ops', 'يرفع فعالية الفخاخ الإعلامية +5% لكل مستوى', 'Boosts Media Traps damage +5% per level', 10, 6, 'dev_wall_durability', 2, 26000, 540, 500, 300, NULL, 40),
  ('dev_financial_traps', 'development', 3, 2, 'مصيدة الإفلاس', 'Financial Counter-Ops', 'يرفع فعالية الفخاخ المالية +5% لكل مستوى', 'Boosts Financial Traps damage +5% per level', 10, 6, 'dev_wall_durability', 2, 26000, 540, 500, 300, NULL, 41),
  ('dev_city_fortress', 'development', 4, 1, 'الحصن المنيع', 'Sovereign Citadel', 'يزيد الدفاع الكلي عن المدينة ضد الغزاة +4% لكل مستوى', 'Boosts overall city defense against attackers +4% per level', 10, 9, 'dev_legal_traps', 2, 52000, 1020, 400, 420, NULL, 42)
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
  prereq_tech_key = EXCLUDED.prereq_tech_key,
  prereq_min_level = EXCLUDED.prereq_min_level,
  base_cost_cash = EXCLUDED.base_cost_cash,
  base_duration_secs = EXCLUDED.base_duration_secs,
  bonus_bps_per_level = EXCLUDED.bonus_bps_per_level,
  power_per_level = EXCLUDED.power_per_level,
  unit_scope = EXCLUDED.unit_scope,
  sort_order = EXCLUDED.sort_order;

-- 2. Player Science Progress Table (RLS own rows)
CREATE TABLE IF NOT EXISTS public.player_science_research (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  tech_key text NOT NULL REFERENCES public.science_tech_configs(tech_key) ON DELETE CASCADE,
  level int NOT NULL DEFAULT 0 CHECK (level BETWEEN 0 AND 10),
  upgrading_ends_at timestamptz NULL,
  upgrading_cost_cash bigint NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, tech_key)
);

CREATE INDEX IF NOT EXISTS idx_player_science_user
  ON public.player_science_research (user_id);

ALTER TABLE public.science_tech_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_science_research ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'science_tech_configs' AND policyname = 'science_tech_configs_select_auth') THEN
    CREATE POLICY science_tech_configs_select_auth ON public.science_tech_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_science_research' AND policyname = 'player_science_research_select_own') THEN
    CREATE POLICY player_science_research_select_own ON public.player_science_research FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.science_tech_configs TO authenticated;
GRANT SELECT ON TABLE public.player_science_research TO authenticated;

-- 3. Research Center Level Resolver & Bonus Aggregator
CREATE OR REPLACE FUNCTION public._science_research_center_level(p_user_id uuid)
RETURNS int
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_owner_col text := 'user_id';
  v_lvl int := 0;
BEGIN
  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN 0;
  END IF;
  IF to_regprocedure('public.resolve_player_buildings_owner_col()') IS NOT NULL THEN
    v_owner_col := public.resolve_player_buildings_owner_col();
  END IF;
  EXECUTE format(
    'SELECT COALESCE(MAX(b.level), 0)::int FROM public.player_buildings b WHERE b.%I = $1 AND lower(trim(b.building_key)) = ''research_center''',
    v_owner_col
  ) INTO v_lvl USING p_user_id;
  RETURN COALESCE(v_lvl, 0);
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
  v_res jsonb;
  v_doctrine int := 0;
  v_legion_cap int := 0;
  v_guards_atk int := 0;
  v_guards_def int := 0;
  v_guards_hp int := 0;
  v_guards_trn int := 0;
  v_hackers_atk int := 0;
  v_hackers_def int := 0;
  v_hackers_hp int := 0;
  v_hackers_trn int := 0;
  v_media_atk int := 0;
  v_media_def int := 0;
  v_media_hp int := 0;
  v_media_trn int := 0;
  v_cargo_atk int := 0;
  v_cargo_def int := 0;
  v_cargo_hp int := 0;
  v_cargo_trn int := 0;
  v_mil_all_atk_def int := 0;
  v_eco_city_rev int := 0;
  v_eco_supply_eff int := 0;
  v_eco_cargo_load int := 0;
  v_eco_agro int := 0;
  v_eco_ind int := 0;
  v_eco_air int := 0;
  v_eco_space int := 0;
  v_eco_treasury int := 0;
  v_sup_heal_spd int := 0;
  v_sup_heal_cost int := 0;
  v_sup_hosp_cap int := 0;
  v_sup_march_spd int := 0;
  v_sup_return_spd int := 0;
  v_sup_hideout_cap int := 0;
  v_sup_vault_prot int := 0;
  v_sup_rally int := 0;
  v_dev_build_spd int := 0;
  v_dev_build_cost int := 0;
  v_dev_res_spd int := 0;
  v_dev_wall int := 0;
  v_dev_legal int := 0;
  v_dev_media int := 0;
  v_dev_fin int := 0;
  v_dev_fortress int := 0;
  v_power int := 0;
  v_row record;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.player_science_research') IS NULL THEN
    RETURN jsonb_build_object('total_science_power', 0);
  END IF;

  FOR v_row IN
    SELECT r.tech_key, r.level, c.bonus_bps_per_level, c.power_per_level
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id AND r.level > 0
  LOOP
    v_power := v_power + (v_row.level * v_row.power_per_level);
    CASE v_row.tech_key
      WHEN 'mil_combat_doctrine' THEN v_doctrine := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_march_capacity' THEN
        v_legion_cap := v_row.level * v_row.bonus_bps_per_level;
        v_mil_all_atk_def := v_mil_all_atk_def + (v_row.level * 200);
      WHEN 'mil_guards_attack' THEN v_guards_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_defense' THEN v_guards_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_hp' THEN v_guards_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_train_speed' THEN v_guards_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_attack' THEN v_hackers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_defense' THEN v_hackers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_hp' THEN v_hackers_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_train_speed' THEN v_hackers_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_attack' THEN v_media_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_defense' THEN v_media_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_hp' THEN v_media_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_train_speed' THEN v_media_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_attack' THEN v_cargo_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_defense' THEN v_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_hp' THEN v_cargo_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_train_speed' THEN v_cargo_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_city_revenue' THEN v_eco_city_rev := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_supply_efficiency' THEN v_eco_supply_eff := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_cargo_load' THEN v_eco_cargo_load := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_agro_yield' THEN v_eco_agro := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_industrial_output' THEN v_eco_ind := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_aviation_profit' THEN v_eco_air := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_space_mining' THEN v_eco_space := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_empire_treasury' THEN v_eco_treasury := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_speed' THEN v_sup_heal_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_cost' THEN v_sup_heal_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hospital_capacity' THEN v_sup_hosp_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_march_speed' THEN v_sup_march_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_return_speed' THEN v_sup_return_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hideout_capacity' THEN v_sup_hideout_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_vault_protection' THEN v_sup_vault_prot := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_rally_logistics' THEN v_sup_rally := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_speed' THEN v_dev_build_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_cost' THEN v_dev_build_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_research_speed' THEN v_dev_res_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_wall_durability' THEN v_dev_wall := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_legal_traps' THEN v_dev_legal := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_media_traps' THEN v_dev_media := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_financial_traps' THEN v_dev_fin := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_city_fortress' THEN v_dev_fortress := v_row.level * v_row.bonus_bps_per_level;
      ELSE NULL;
    END CASE;
  END LOOP;

  v_mil_all_atk_def := v_mil_all_atk_def + v_doctrine;

  v_res := jsonb_build_object(
    'mil_all_attack_bps', v_mil_all_atk_def,
    'mil_all_defense_bps', v_mil_all_atk_def,
    'mil_march_capacity_bps', v_legion_cap,
    'guards_attack_bps', v_guards_atk,
    'guards_defense_bps', v_guards_def,
    'guards_hp_bps', v_guards_hp,
    'guards_train_speed_bps', v_guards_trn,
    'hackers_attack_bps', v_hackers_atk,
    'hackers_defense_bps', v_hackers_def,
    'hackers_hp_bps', v_hackers_hp,
    'hackers_train_speed_bps', v_hackers_trn,
    'media_attack_bps', v_media_atk,
    'media_defense_bps', v_media_def,
    'media_hp_bps', v_media_hp,
    'media_train_speed_bps', v_media_trn,
    'cargo_attack_bps', v_cargo_atk,
    'cargo_defense_bps', v_cargo_def,
    'cargo_hp_bps', v_cargo_hp,
    'cargo_train_speed_bps', v_cargo_trn,
    'eco_city_revenue_bps', v_eco_city_rev,
    'eco_supply_efficiency_bps', v_eco_supply_eff,
    'eco_cargo_load_bps', v_eco_cargo_load,
    'eco_agro_yield_bps', v_eco_agro,
    'eco_industrial_output_bps', v_eco_ind,
    'eco_aviation_profit_bps', v_eco_air,
    'eco_space_mining_bps', v_eco_space,
    'eco_empire_treasury_bps', v_eco_treasury,
    'sup_heal_speed_bps', v_sup_heal_spd,
    'sup_heal_cost_reduction_bps', LEAST(5000, v_sup_heal_cost),
    'sup_hospital_cap_bps', v_sup_hosp_cap,
    'sup_march_speed_bps', v_sup_march_spd,
    'sup_return_speed_bps', v_sup_return_spd,
    'sup_hideout_cap_bps', v_sup_hideout_cap,
    'sup_vault_prot_bps', v_sup_vault_prot,
    'sup_rally_logistics_bps', v_sup_rally,
    'dev_construction_speed_bps', v_dev_build_spd,
    'dev_construction_cost_bps', LEAST(4000, v_dev_build_cost),
    'dev_research_speed_bps', v_dev_res_spd,
    'dev_wall_hp_bps', v_dev_wall,
    'dev_legal_traps_bps', v_dev_legal,
    'dev_media_traps_bps', v_dev_media,
    'dev_financial_traps_bps', v_dev_fin,
    'dev_city_fortress_bps', v_dev_fortress,
    'total_science_power', v_power
  );
  RETURN v_res;
END;
$$;

-- 4. Update recalculate_player_power_score safely with Science Tree power
CREATE OR REPLACE FUNCTION public.recalculate_player_power_score(p_user_id uuid)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_gear_power int := 0;
  v_building_power int := 0;
  v_troop_power int := 0;
  v_farm_power int := 0;
  v_trade_power int := 0;
  v_airport_power int := 0;
  v_space_power int := 0;
  v_research_power int := 0;
  v_science_tree_power int := 0;
  v_total_power int := 0;
BEGIN
  IF to_regprocedure('public.get_player_gear_bonuses(uuid)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(total_gear_power, 0)::int INTO v_gear_power
      FROM public.get_player_gear_bonuses(p_user_id);
    EXCEPTION WHEN OTHERS THEN
      v_gear_power := 0;
    END;
  END IF;

  SELECT COALESCE(SUM(b.level * 100), 0)::int
  INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = p_user_id;

  IF to_regclass('public.player_units') IS NOT NULL
     AND to_regprocedure('public.compute_unit_tier_stats(text,int)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(
        SUM((u.ready_count + u.sheltered_count + u.marching_count) * st.power),
        0
      )::int
      INTO v_troop_power
      FROM public.player_units u
      CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
      WHERE u.user_id = p_user_id;
    EXCEPTION WHEN OTHERS THEN
      v_troop_power := 0;
    END;
  END IF;

  IF to_regclass('public.player_farms') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN f.license_active THEN
        f.reputation
        + ((f.land_level - 1) * 250)
        + ((f.irrigation_level - 1) * 200)
        + ((f.fertilizer_level - 1) * 200)
        + ((f.silo_level - 1) * 200)
        + (f.workers_count * 150)
        + (f.cows_count * 100)
        + (f.hens_count * 60)
      ELSE 0 END,
      0
    )::int
    INTO v_farm_power
    FROM public.player_farms f
    WHERE f.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_trade_companies') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN c.license_active THEN
        c.trade_reputation + ((c.warehouse_capacity - 10) * 30)
      ELSE 0 END,
      0
    )::int
    INTO v_trade_power
    FROM public.player_trade_companies c
    WHERE c.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_trade_sectors') IS NOT NULL THEN
    v_trade_power := v_trade_power + COALESCE((
      SELECT SUM(((s.stage1_level - 1) + (s.stage2_level - 1) + (s.stage3_level - 1) + (s.logistics_level - 1)) * 40)::int
      FROM public.player_trade_sectors s
      WHERE s.user_id = p_user_id
    ), 0);
  END IF;

  IF to_regclass('public.player_airports') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN a.license_active THEN
        a.aviation_xp
        + ((a.runway_level - 1) * 350)
        + ((a.terminal_level - 1) * 300)
        + ((a.hangar_level - 1) * 300)
        + (a.duty_free_level * 250)
      ELSE 0 END,
      0
    )::int
    INTO v_airport_power
    FROM public.player_airports a
    WHERE a.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_aircraft') IS NOT NULL THEN
    v_airport_power := v_airport_power + COALESCE((
      SELECT (COUNT(*)::int * 200)
      FROM public.player_aircraft ac
      WHERE ac.user_id = p_user_id
    ), 0);
  END IF;

  IF to_regclass('public.player_space_stations') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN s.license_active THEN
        s.space_xp
        + ((s.launch_pads_level - 1) * 450)
        + ((s.mission_control_level - 1) * 350)
        + ((s.warehouse_level - 1) * 300)
        + ((s.refinery_level - 1) * 350)
      ELSE 0 END,
      0
    )::int
    INTO v_space_power
    FROM public.player_space_stations s
    WHERE s.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_spacecraft') IS NOT NULL THEN
    v_space_power := v_space_power + COALESCE((
      SELECT (COUNT(*)::int * 300)
      FROM public.player_spacecraft sc
      WHERE sc.user_id = p_user_id
    ), 0);
  END IF;

  IF to_regclass('public.player_research_progress') IS NOT NULL THEN
    SELECT COALESCE(SUM(r.level * 250), 0)::int
    INTO v_research_power
    FROM public.player_research_progress r
    WHERE r.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_science_research') IS NOT NULL
     AND to_regclass('public.science_tech_configs') IS NOT NULL THEN
    SELECT COALESCE(SUM(r.level * c.power_per_level), 0)::int
    INTO v_science_tree_power
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id;
  END IF;

  v_total_power := GREATEST(
    0,
    COALESCE(v_gear_power, 0)
    + COALESCE(v_building_power, 0)
    + COALESCE(v_troop_power, 0)
    + COALESCE(v_farm_power, 0)
    + COALESCE(v_trade_power, 0)
    + COALESCE(v_airport_power, 0)
    + COALESCE(v_space_power, 0)
    + COALESCE(v_research_power, 0)
    + COALESCE(v_science_tree_power, 0)
  );

  UPDATE public.player_profiles
  SET power_score = v_total_power
  WHERE id = p_user_id OR user_id = p_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET owner_power = v_total_power,
        updated_at = timezone('utc', now())
    WHERE owner_user_id = p_user_id
      AND tile_type = 'player_hq';
  END IF;

  RETURN v_total_power;
END;
$$;

-- 5. Internal Sync & Payload Builder
CREATE OR REPLACE FUNCTION public._science_finalize_due_locked(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_completed int := 0;
BEGIN
  UPDATE public.player_science_research
  SET level = LEAST(10, level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      updated_at = p_now
  WHERE user_id = p_user_id
    AND upgrading_ends_at IS NOT NULL
    AND upgrading_ends_at <= p_now;
  GET DIAGNOSTICS v_completed = ROW_COUNT;

  IF v_completed > 0 THEN
    PERFORM public.recalculate_player_power_score(p_user_id);
  END IF;
  RETURN v_completed;
END;
$$;

CREATE OR REPLACE FUNCTION public._science_build_payload(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_center_lvl int := public._science_research_center_level(p_user_id);
  v_progress jsonb;
  v_bonuses jsonb := public.get_player_research_bonuses(p_user_id);
  v_profile jsonb;
BEGIN
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.tech_key), '[]'::jsonb)
  INTO v_progress
  FROM public.player_science_research r
  WHERE r.user_id = p_user_id;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  RETURN jsonb_build_object(
    'success', true,
    'server_now_utc', p_now,
    'research_center_level', GREATEST(0, v_center_lvl),
    'progress', v_progress,
    'bonuses', v_bonuses,
    'profile', v_profile
  );
END;
$$;

-- 6. Public Science Center RPCs (Sync, Start, Bullion Speedup, 50% Refund Cancel)
CREATE OR REPLACE FUNCTION public.sync_science_hub()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  PERFORM public._science_finalize_due_locked(v_user_id, v_now);
  RETURN public._science_build_payload(v_user_id, v_now);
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
  v_clean text := lower(trim(COALESCE(p_tech_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_cfg public.science_tech_configs%ROWTYPE;
  v_prog public.player_science_research%ROWTYPE;
  v_center_lvl int := 0;
  v_prereq_lvl int := 0;
  v_busy_count int := 0;
  v_sci_bonuses jsonb;
  v_res_speed_bps int := 0;
  v_cost bigint := 0;
  v_dur_secs int := 60;
  v_profile_json jsonb;
  v_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_TECH_KEY:Unknown technology %', v_clean;
  END IF;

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
  v_res_speed_bps := COALESCE(NULLIF(v_sci_bonuses->>'dev_research_speed_bps', '')::int, 0);

  v_cost := ROUND(v_cfg.base_cost_cash::numeric * POWER(1.55::numeric, v_prog.level))::bigint;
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
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for research';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_science_research
  SET upgrading_ends_at = v_now + make_interval(secs => v_dur_secs),
      upgrading_cost_cash = v_cost,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('cash_spent', v_cost, 'tech_key', v_clean, 'duration_secs', v_dur_secs);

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
  v_clean text := lower(trim(COALESCE(p_tech_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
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
  SET level = LEAST(10, level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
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

CREATE OR REPLACE FUNCTION public.cancel_science_research(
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
  v_clean text := lower(trim(COALESCE(p_tech_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_prog public.player_science_research%ROWTYPE;
  v_refund bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF NOT FOUND OR v_prog.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to cancel';
  END IF;

  v_refund := GREATEST(0, FLOOR(v_prog.upgrading_cost_cash::numeric * 0.5)::bigint);
  IF v_refund > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash + v_refund
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_science_research
  SET upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('refunded_cash', v_refund, 'tech_key', v_clean);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'cancel_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 7. Gameplay Hook 1: Building Upgrade Quotes (+ dev_construction_speed & dev_construction_cost)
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
  cost_reduction_bps int
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := lower(trim(COALESCE(p_building_key, 'parent_hq')));
  v_clamped int := GREATEST(1, LEAST(30, COALESCE(p_current_level, 1)));
  v_base_cost_seed bigint;
  v_base_secs_seed int;
  v_t int;
  v_speed_bps int := 0;
  v_cost_bps int := 0;
  v_sci jsonb;
BEGIN
  IF v_clamped >= 30 THEN
    target_level := 30;
    base_cash_cost := 0;
    effective_cash_cost := 0;
    base_duration_seconds := 0;
    effective_duration_seconds := 0;
    build_speed_bonus_bps := 0;
    cost_reduction_bps := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  CASE v_clean_key
    WHEN 'parent_hq' THEN v_base_cost_seed := 1200; v_base_secs_seed := 45;
    WHEN 'kiosk' THEN v_base_cost_seed := 500; v_base_secs_seed := 20;
    WHEN 'coffee_cart' THEN v_base_cost_seed := 750; v_base_secs_seed := 30;
    WHEN 'farm' THEN v_base_cost_seed := 2400; v_base_secs_seed := 120;
    WHEN 'supermarket' THEN v_base_cost_seed := 4800; v_base_secs_seed := 240;
    WHEN 'software_company' THEN v_base_cost_seed := 8500; v_base_secs_seed := 360;
    WHEN 'shipping_company' THEN v_base_cost_seed := 14000; v_base_secs_seed := 600;
    WHEN 'research_center' THEN v_base_cost_seed := 3500; v_base_secs_seed := 180;
    WHEN 'hr_office' THEN v_base_cost_seed := 4600; v_base_secs_seed := 220;
    WHEN 'storage' THEN v_base_cost_seed := 5800; v_base_secs_seed := 260;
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

  build_speed_bonus_bps := GREATEST(0, COALESCE(v_speed_bps, 0));
  cost_reduction_bps := LEAST(5000, GREATEST(0, COALESCE(v_cost_bps, 0)));

  IF cost_reduction_bps <= 0 THEN
    effective_cash_cost := base_cash_cost;
  ELSE
    effective_cash_cost := GREATEST(
      1,
      LEAST(
        base_cash_cost,
        ROUND(
          base_cash_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric))
        )::bigint
      )
    );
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

-- 8. Gameplay Hook 2: Train Units (+ per-unit training speed research)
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_existing_idem jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_cash bigint := 0;
  v_stats record;
  v_total_cost bigint;
  v_total_seconds int;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('guards', 'hackers', 'media', 'cargo') THEN RAISE EXCEPTION 'Invalid unit type'; END IF;
  IF p_tier < 1 OR p_tier > 10 THEN RAISE EXCEPTION 'Unit tier must be between 1 and 10'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN RAISE EXCEPTION 'Quantity must be between 1 and 500'; END IF;

  SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_effective_hq < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ Lv.% for T%', v_stats.required_hq_level, p_tier;
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);

  v_total_cost := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );
  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  IF v_cash < v_total_cost THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for unit training'; END IF;

  INSERT INTO public.player_units (user_id, unit_type, tier) VALUES (v_user_id, v_clean_type, p_tier) ON CONFLICT (user_id, unit_type, tier) DO NOTHING;
  SELECT * INTO v_unit FROM public.player_units u WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units SET ready_count = ready_count + training_count, training_count = 0, training_ends_at = NULL WHERE id = v_unit.id;
  END IF;

  UPDATE public.player_profiles SET cash = cash - v_total_cost WHERE id = v_user_id;
  UPDATE public.player_units
  SET training_count = p_quantity,
      training_ends_at = v_now + make_interval(secs => v_total_seconds),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object('success', true, 'unit', to_jsonb(v_unit), 'cash_spent', v_total_cost, 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);
  RETURN v_result;
END;
$$;

-- 9. Gameplay Hook 3: Hospital Healing (+ heal speed & heal cost research)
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
  v_stats record;
  v_sci jsonb;
  v_heal_speed_bps int := 0;
  v_heal_cost_red_bps int := 0;
  v_total_cost bigint;
  v_heal_secs int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 THEN RAISE EXCEPTION 'Heal quantity must be positive'; END IF;

  SELECT m.response INTO v_existing FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT * INTO v_unit FROM public.player_units u WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier FOR UPDATE;
  IF NOT FOUND OR v_unit.wounded_count < p_quantity THEN RAISE EXCEPTION 'Not enough wounded units'; END IF;
  IF v_unit.healing_count > 0 AND v_unit.healing_ends_at IS NOT NULL AND v_unit.healing_ends_at > v_now THEN
    RAISE EXCEPTION 'Healing already in progress for this unit tier';
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_heal_speed_bps := COALESCE(NULLIF(v_sci->>'sup_heal_speed_bps', '')::int, 0);
  v_heal_cost_red_bps := LEAST(5000, COALESCE(NULLIF(v_sci->>'sup_heal_cost_reduction_bps', '')::int, 0));

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);
  v_total_cost := GREATEST(1, ROUND((v_stats.heal_cash_cost::numeric * p_quantity) * (1.0::numeric - (v_heal_cost_red_bps::numeric / 10000.0::numeric)))::bigint);
  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_total_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for hospital treatment';
  END IF;

  v_heal_secs := GREATEST(
    5,
    ROUND(((v_stats.train_seconds * p_quantity)::numeric / (2 + v_defense.emergency_center_level)::numeric) / (1.0::numeric + (v_heal_speed_bps::numeric / 10000.0::numeric)))::int
  );

  UPDATE public.player_profiles SET cash = cash - v_total_cost WHERE id = v_user_id;
  UPDATE public.player_units
  SET wounded_count = wounded_count - p_quantity,
      healing_count = p_quantity,
      healing_ends_at = v_now + make_interval(secs => v_heal_secs),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object('success', true, 'unit', to_jsonb(v_unit), 'cash_spent', v_total_cost);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'start_heal_wounded_units', v_result);
  RETURN v_result;
END;
$$;

-- 10. Gameplay Hook 4: Dispatch World March (+ March Speed & Return Speed research)
CREATE OR REPLACE FUNCTION public.dispatch_world_march(
  p_march_type text,
  p_target_x int,
  p_target_y int,
  p_units jsonb,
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
  v_clean_type text := lower(trim(COALESCE(p_march_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_origin_x int;
  v_origin_y int;
  v_owner_name text;
  v_target public.world_map_tiles%ROWTYPE;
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

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;

  v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
  v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  IF v_origin_x IS NULL OR v_origin_y IS NULL THEN
    PERFORM public.ensure_player_map_hq();
    SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
    v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
    v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  END IF;

  v_owner_name := COALESCE(NULLIF(v_profile->>'company_name', ''), NULLIF(v_profile->>'display_name', ''), 'شركة ناشئة');

  SELECT * INTO v_target FROM public.world_map_tiles t WHERE t.x = p_target_x AND t.y = p_target_y;
  IF NOT FOUND THEN RAISE EXCEPTION 'Target coordinate has no active node'; END IF;
  IF v_target.owner_user_id = v_user_id THEN RAISE EXCEPTION 'Cannot march against your own headquarters'; END IF;
  IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type = 'player_hq' AND v_target.shield_ends_at IS NOT NULL AND v_target.shield_ends_at > v_now THEN
    RAISE EXCEPTION 'TARGET_SHIELDED:Target player has an active peace shield';
  END IF;
  IF v_clean_type = 'gather' AND v_target.tile_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
    RAISE EXCEPTION 'Gather marches can only target resource mines';
  END IF;

  IF v_clean_type IN ('spy', 'attack') THEN
    UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id;
    UPDATE public.world_map_tiles SET shield_ends_at = NULL WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_normalized_units := public.reserve_units_for_march(v_user_id, p_units);

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0);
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
    units, departed_at, arrives_at, returns_at, status
  )
  VALUES (
    p_idempotency_key, v_user_id, v_owner_name, v_clean_type,
    v_origin_x, v_origin_y, p_target_x, p_target_y,
    COALESCE(v_target.owner_name, v_target.tile_type),
    v_normalized_units, v_now, v_arrives_at, v_returns_at, 'marching'
  )
  RETURNING * INTO v_inserted;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_inserted), 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response) VALUES (p_idempotency_key, v_user_id, 'dispatch_world_march', v_result);
  RETURN v_result;
END;
$$;

-- 11. Gameplay Hook 5: Combat Resolution (+ Attack, Defense, HP, Hospital Cap, Cargo Load, Wall/Traps Research)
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
  v_merged_units jsonb;
  v_leader_profile jsonb;
  v_ox int;
  v_oy int;
  v_dist double precision;
  v_travel_secs int;
  v_target public.world_map_tiles%ROWTYPE;
  v_entry jsonb;
  v_ut text;
  v_tier int;
  v_cnt int;
  v_st record;
  v_att_sci jsonb;
  v_def_sci jsonb;
  v_att_power numeric := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_dominant_type text := 'guards';
  v_def_stack record;
  v_trap_power numeric := 0;
  v_traps_triggered int := 0;
  v_def_defense public.player_city_defenses%ROWTYPE;
  v_def_profile jsonb;
  v_def_cash bigint := 0;
  v_loot bigint := 0;
  v_outcome text;
  v_att_loss_ratio double precision;
  v_def_loss_ratio double precision;
  v_surviving jsonb;
  v_total_att_losses int := 0;
  v_total_def_losses int := 0;
  v_hosp_cap int := 0;
  v_hosp_bps int := 0;
  v_wounded_add int;
  v_resolved_count int := 0;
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
    FROM public.player_profiles p WHERE p.id = v_rally.leader_user_id;
    v_ox := COALESCE(NULLIF(v_leader_profile->>'map_x', '')::int, 100);
    v_oy := COALESCE(NULLIF(v_leader_profile->>'map_y', '')::int, 100);
    v_att_sci := public.get_player_research_bonuses(v_rally.leader_user_id);
    v_dist := GREATEST(1.0, sqrt(power(v_rally.target_x - v_ox, 2) + power(v_rally.target_y - v_oy, 2)));
    v_travel_secs := GREATEST(8, LEAST(600, ROUND((v_dist * 6) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_rally_logistics_bps', '')::int, 0))::numeric / 10000.0)))::int));

    UPDATE public.world_rallies SET status = 'marching' WHERE id = v_rally.id;

    INSERT INTO public.world_marches (
      idempotency_key, owner_user_id, owner_name, march_type,
      origin_x, origin_y, target_x, target_y, target_label,
      units, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, v_now, v_now + make_interval(secs => v_travel_secs),
      v_now + make_interval(secs => v_travel_secs * 2), 'marching', v_rally.id
    );
  END LOOP;

  -- 2. Resolve arriving marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'marching' AND arrives_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    v_att_power := 0;
    v_att_load := 0;
    v_total_att_losses := 0;
    v_total_def_losses := 0;
    v_traps_triggered := 0;
    v_loot := 0;
    v_att_sci := public.get_player_research_bonuses(v_march.owner_user_id);

    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;

    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0)::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (
        (v_st.attack * v_cnt)::numeric * (
          1.0 + (
            COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
            + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
          )::numeric / 10000.0
        )
      );
    END LOOP;

    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0;
      IF v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id;
        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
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
          'tile_type', v_target.tile_type,
          'level', v_target.level,
          'unvaulted_cash', v_def_cash,
          'vault_cash', COALESCE(v_def_defense.vault_cash, 0),
          'wall_level', COALESCE(v_def_defense.wall_level, 1),
          'traps_total', COALESCE(v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps, 0)
        )
      );

      UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    IF v_march.march_type = 'gather' THEN
      v_loot := LEAST(v_att_load, GREATEST(0, COALESCE(v_target.resource_remaining, 0)));
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_loot),
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome, loot_cash
      )
      VALUES (
        v_march.owner_user_id, 'gather',
        'تقرير استخراج موارد: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'gathered', v_loot
      );

      UPDATE public.world_marches SET status = 'returning', loot_cash = v_loot WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Combat march ('attack' or 'rally')
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id FOR UPDATE;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      SELECT * INTO v_def_defense FROM public.player_city_defenses WHERE user_id = v_target.owner_user_id FOR UPDATE;
      v_def_sci := public.get_player_research_bonuses(v_target.owner_user_id);

      SELECT COALESCE((
        SELECT u.unit_type
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        ORDER BY u.ready_count DESC
        LIMIT 1
      ), 'guards') INTO v_def_dominant_type;

      -- Recompute attacker power with counter multiplier + attack science bonuses
      v_att_power := 0;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
      LOOP
        v_ut := v_entry->>'unit_type';
        v_tier := (v_entry->>'tier')::int;
        v_cnt := (v_entry->>'count')::int;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_power := v_att_power + (
          (v_st.attack * v_cnt)::numeric
          * public.compute_counter_multiplier(v_ut, v_def_dominant_type)
          * (1.0 + (
            COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
            + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
          )::numeric / 10000.0)
        );
      END LOOP;

      SELECT COALESCE(SUM(
        (u.ready_count * st.defense)::numeric * (
          1.0 + (
            COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
            + COALESCE(NULLIF(v_def_sci->>(u.unit_type || '_defense_bps'), '')::int, 0)
            + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)
          )::numeric / 10000.0
        )
      ), 0)
      INTO v_def_power
      FROM public.player_units u
      CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
      WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0;

      v_traps_triggered := v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps;
      v_trap_power :=
        ((v_def_defense.legal_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_legal_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.media_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_media_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.financial_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_financial_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.wall_level * 90)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_wall_hp_bps', '')::int, 0)::numeric / 10000.0));
      v_def_power := GREATEST(100, v_def_power + v_trap_power);

      IF v_att_power >= v_def_power THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(0.35, 0.08 + (v_def_power / GREATEST(1.0, v_att_power)) * 0.22);
        v_def_loss_ratio := 0.45;
        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_loot := LEAST(v_att_load, FLOOR(v_def_cash * 0.25)::bigint);
        IF v_loot > 0 THEN
          UPDATE public.player_profiles SET cash = GREATEST(0, cash - v_loot) WHERE id = v_target.owner_user_id;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.50;
        v_def_loss_ratio := LEAST(0.30, (v_att_power / GREATEST(1.0, v_def_power)) * 0.25);
        v_loot := 0;
      END IF;

      UPDATE public.player_city_defenses
      SET legal_traps = FLOOR(legal_traps * 0.8)::int,
          media_traps = FLOOR(media_traps * 0.8)::int,
          financial_traps = FLOOR(financial_traps * 0.8)::int,
          updated_at = v_now
      WHERE user_id = v_target.owner_user_id;

      -- Hospital capacity scaled by sup_hospital_cap_bps & losses mitigated by unit HP science
      v_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      v_hosp_cap := ROUND((100 + v_def_defense.emergency_center_level * 120)::numeric * (1.0 + v_hosp_bps::numeric / 10000.0))::int;
      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        DECLARE
          v_def_hp_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0);
          v_eff_def_loss double precision := v_def_loss_ratio / (1.0 + v_def_hp_bps::double precision / 10000.0);
        BEGIN
          v_cnt := FLOOR(v_def_stack.ready_count * v_eff_def_loss)::int;
          IF v_cnt > 0 THEN
            v_wounded_add := LEAST(FLOOR(v_cnt * 0.7)::int, GREATEST(0, v_hosp_cap - v_def_stack.wounded_count));
            UPDATE public.player_units
            SET ready_count = ready_count - v_cnt,
                wounded_count = wounded_count + v_wounded_add,
                updated_at = v_now
            WHERE id = v_def_stack.id;
            v_total_def_losses := v_total_def_losses + v_cnt;
          END IF;
        END;
      END LOOP;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, attacker_losses, defender_losses, traps_triggered
      )
      VALUES (
        v_target.owner_user_id, 'defense',
        'تقرير دفاع عن المقر ضد ' || v_march.owner_name,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot, v_total_att_losses, v_total_def_losses, v_traps_triggered
      );
    ELSE
      v_def_power := CASE
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;

      IF v_att_power >= v_def_power THEN
        v_outcome := 'victory';
        v_att_loss_ratio := 0.12;
        v_loot := LEAST(v_att_load, (v_target.level::bigint * 2500));
        IF v_target.tile_type = 'global_exchange' THEN
          UPDATE public.world_map_tiles
          SET owner_user_id = v_march.owner_user_id,
              owner_name = v_march.owner_name,
              occupant_title = 'ملك المال',
              updated_at = v_now
          WHERE x = v_target.x AND y = v_target.y;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.45;
        v_loot := 0;
      END IF;
    END IF;

    -- Apply attacker casualties (mitigated by per-unit HP science) & return remainder
    v_surviving := '[]'::jsonb;
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      DECLARE
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0);
        v_eff_att_loss double precision := v_att_loss_ratio / (1.0 + v_att_hp_bps::double precision / 10000.0);
        v_lost int := FLOOR(v_cnt * v_eff_att_loss)::int;
        v_rem int := GREATEST(0, v_cnt - v_lost);
      BEGIN
        v_total_att_losses := v_total_att_losses + v_lost;
        UPDATE public.player_units
        SET marching_count = GREATEST(0, marching_count - v_lost),
            wounded_count = wounded_count + FLOOR(v_lost * 0.5)::int,
            updated_at = v_now
        WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

        IF v_rem > 0 THEN
          v_surviving := v_surviving || jsonb_build_array(
            jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_rem)
          );
        END IF;
      END;
    END LOOP;

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, attacker_losses, defender_losses, traps_triggered
    )
    VALUES (
      v_march.owner_user_id,
      CASE WHEN v_march.march_type = 'rally' THEN 'rally' ELSE 'attack' END,
      CASE WHEN v_march.march_type = 'rally' THEN 'تقرير حشد: ' ELSE 'تقرير هجوم: ' END || v_march.target_label,
      v_march.target_x, v_march.target_y,
      v_march.owner_name, v_march.target_label, v_outcome,
      v_loot, v_total_att_losses, v_total_def_losses, v_traps_triggered
    );

    UPDATE public.world_marches
    SET status = 'returning',
        loot_cash = v_loot,
        units = v_surviving
    WHERE id = v_march.id;
    IF v_march.rally_id IS NOT NULL THEN
      UPDATE public.world_rallies SET status = 'completed' WHERE id = v_march.rally_id;
    END IF;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 3. Complete returning marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'returning' AND returns_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      UPDATE public.player_units
      SET marching_count = GREATEST(0, marching_count - v_cnt),
          ready_count = ready_count + v_cnt,
          updated_at = v_now
      WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;
    END LOOP;

    IF v_march.loot_cash > 0 THEN
      UPDATE public.player_profiles SET cash = cash + v_march.loot_cash WHERE id = v_march.owner_user_id;
    END IF;

    UPDATE public.world_marches SET status = 'completed' WHERE id = v_march.id;
    PERFORM public.recalculate_player_power_score(v_march.owner_user_id);
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'resolved_count', v_resolved_count, 'server_now_utc', v_now);
END;
$$;

-- 12. Gameplay Hook 6: Building Income Collection (+ eco_city_revenue & eco_empire_treasury)
CREATE OR REPLACE FUNCTION public.collect_building_income(
  p_building_id uuid,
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
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_owner_col text;
  v_profile_json jsonb;
  v_building_json jsonb;
  v_building_key text;
  v_level int;
  v_workers int;
  v_supply_secs int;
  v_last_collected timestamptz;
  v_franchise boolean;
  v_hr_level int := 0;
  v_storage_level int := 0;
  v_mine_discount_bps int := 0;
  v_metrics record;
  v_sci jsonb;
  v_rev_bonus_bps int := 0;
  v_final_cash bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT to_jsonb(b) FROM public.player_buildings b WHERE b.id = $1 AND b.%I = $2 FOR UPDATE',
    v_owner_col
  ) INTO v_building_json USING p_building_id, v_user_id;
  IF v_building_json IS NULL THEN RAISE EXCEPTION 'Building not found or access denied'; END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', '')));
  v_level := COALESCE(NULLIF(v_building_json->>'level', '')::int, 1);
  v_workers := COALESCE(NULLIF(v_building_json->>'workers_count', '')::int, 0);
  v_supply_secs := COALESCE(NULLIF(v_building_json->>'supply_seconds_remaining', '')::int, 0);
  v_last_collected := COALESCE(NULLIF(v_building_json->>'last_collected_at', '')::timestamptz, v_now);
  v_franchise := COALESCE(NULLIF(v_building_json->>'franchise_unlocked', '')::boolean, false);

  EXECUTE format(
    'SELECT
       COALESCE(MAX(CASE WHEN building_key = ''hr_office'' THEN level END), 0)::int,
       COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_hr_level, v_storage_level USING v_user_id;

  v_mine_discount_bps := public.get_player_world_mine_discount_bps(v_user_id);

  SELECT * INTO v_metrics
  FROM public.compute_building_operating_metrics(
    v_building_key, v_level, v_workers, v_franchise,
    v_hr_level, v_storage_level, v_supply_secs, v_last_collected,
    v_now, v_mine_discount_bps
  );

  IF NOT v_metrics.is_revenue_building THEN
    RAISE EXCEPTION 'NOT_REVENUE_BUILDING:This building has no operating revenue stream';
  END IF;
  IF v_metrics.accrued_cash <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_COLLECT:No earnings ready to collect yet';
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_rev_bonus_bps := COALESCE(NULLIF(v_sci->>'eco_city_revenue_bps', '')::int, 0)
    + COALESCE(NULLIF(v_sci->>'eco_empire_treasury_bps', '')::int, 0);
  v_final_cash := ROUND(v_metrics.accrued_cash::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;

  UPDATE public.player_profiles
  SET cash = cash + v_final_cash
  WHERE id = v_user_id OR user_id = v_user_id;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET supply_seconds_remaining = $1, last_collected_at = $2, updated_at = $2
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_metrics.remaining_supply_after_sync, v_now, p_building_id, v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'collected_cash', v_final_cash,
    'supply_seconds_remaining', v_metrics.remaining_supply_after_sync,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'collect_building_income', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.collect_all_buildings_income(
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
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_owner_col text;
  v_profile_json jsonb;
  v_hr_level int := 0;
  v_storage_level int := 0;
  v_mine_discount_bps int := 0;
  v_total_collected bigint := 0;
  v_buildings_collected int := 0;
  v_sci jsonb;
  v_rev_bonus_bps int := 0;
  v_row record;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  IF v_profile_json IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT
       COALESCE(MAX(CASE WHEN building_key = ''hr_office'' THEN level END), 0)::int,
       COALESCE(MAX(CASE WHEN building_key = ''storage'' THEN level END), 0)::int
     FROM public.player_buildings WHERE %I = $1',
    v_owner_col
  ) INTO v_hr_level, v_storage_level USING v_user_id;

  v_mine_discount_bps := public.get_player_world_mine_discount_bps(v_user_id);

  FOR v_row IN EXECUTE format(
    'SELECT b.id, b.building_key, b.level, b.workers_count,
            b.supply_seconds_remaining, b.last_collected_at, b.franchise_unlocked
     FROM public.player_buildings b
     INNER JOIN public.economy_building_configs cfg
       ON cfg.building_key = lower(trim(b.building_key)) AND cfg.enabled = true
     WHERE b.%I = $1
     ORDER BY b.building_key ASC
     FOR UPDATE OF b',
    v_owner_col
  ) USING v_user_id LOOP
    DECLARE
      v_m record;
    BEGIN
      SELECT * INTO v_m
      FROM public.compute_building_operating_metrics(
        v_row.building_key, v_row.level, v_row.workers_count,
        v_row.franchise_unlocked, v_hr_level, v_storage_level,
        v_row.supply_seconds_remaining, v_row.last_collected_at,
        v_now, v_mine_discount_bps
      );

      IF v_m.is_revenue_building AND (v_m.accrued_cash > 0 OR v_row.supply_seconds_remaining <= 0) THEN
        IF v_m.accrued_cash > 0 THEN
          v_total_collected := v_total_collected + v_m.accrued_cash;
          v_buildings_collected := v_buildings_collected + 1;
        END IF;

        UPDATE public.player_buildings
        SET supply_seconds_remaining = v_m.remaining_supply_after_sync,
            last_collected_at = v_now,
            updated_at = v_now
        WHERE id = v_row.id;
      END IF;
    END;
  END LOOP;

  IF v_total_collected <= 0 THEN RAISE EXCEPTION 'NOTHING_TO_COLLECT:No earnings ready to collect yet'; END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_rev_bonus_bps := COALESCE(NULLIF(v_sci->>'eco_city_revenue_bps', '')::int, 0)
    + COALESCE(NULLIF(v_sci->>'eco_empire_treasury_bps', '')::int, 0);
  v_total_collected := ROUND(v_total_collected::numeric * (1.0::numeric + v_rev_bonus_bps::numeric / 10000.0))::bigint;

  UPDATE public.player_profiles
  SET cash = cash + v_total_collected
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'collected_cash', v_total_collected,
    'buildings_collected', v_buildings_collected,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'collect_all_buildings_income', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_player_research_bonuses(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_science_hub() TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_science_research(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.train_units(text, int, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_heal_wounded_units(text, int, int, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_building_income(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.collect_all_buildings_income(text) TO authenticated;

NOTIFY pgrst, 'reload schema';
