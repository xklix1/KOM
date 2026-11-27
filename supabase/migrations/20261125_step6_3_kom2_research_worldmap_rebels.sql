-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.3 (Milestone 3)
-- 1. Conquerors 5-Branch Circular Research Institute (69 Nodes across 5 branches)
--    - Branches: military (25), defense (10), art_of_war (12), support (11), economy (11)
--    - Tier I (5/5), Gate Capstones (1/1 incl. March Leadership I/II/III), Tier II (10/10)
--    - Art of War enemy debuffs, 5-stat speed/evasion buffs, Gathering Speed, Max Marches
-- 2. World Map Overhaul:
--    - ~40% Reduced resource tile density + NPC Rebel Camps (Lv.1-30)
--    - Timed Resource Gathering ('gathering' status), Recall Anytime, PvP Node Raids
--    - Commander Stamina (120/120, +1 per 5 min), Sequential Rebel Unlock & Bag Drops
-- ============================================================================

-- 1. Expand science_tech_configs CHECK constraints for 5 Branches & 16 Tier Rows
DO $$
DECLARE
  v_con record;
BEGIN
  FOR v_con IN
    SELECT c.conname
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'science_tech_configs'
      AND c.contype = 'c'
      AND (
        pg_get_constraintdef(c.oid) ILIKE '%branch_key%'
        OR pg_get_constraintdef(c.oid) ILIKE '%tier_row%'
      )
  LOOP
    EXECUTE format('ALTER TABLE public.science_tech_configs DROP CONSTRAINT IF EXISTS %I', v_con.conname);
  END LOOP;
END
$$;

-- 2. Seed All 69 Technologies Across the 5 Conquerors Branches
INSERT INTO public.science_tech_configs (
  tech_key, branch_key, tier_row, col_slot, name_ar, name_en, desc_ar, desc_en,
  max_level, required_center_level, prereq_tech_key, prereq_min_level,
  base_cost_cash, base_duration_secs, bonus_bps_per_level, power_per_level, unit_scope, sort_order
)
VALUES
  -- ==========================================================================
  -- BRANCH 1: MILITARY (25 Nodes, Tier Rows 1..10)
  -- ==========================================================================
  ('mil_combat_doctrine', 'military', 1, 1, 'العقيدة القتالية', 'Combat Doctrine', 'يرفع الهجوم والدفاع العام لجميع القوات +2% لكل مستوى', 'Boosts all troops attack & defense +2% per level', 5, 1, NULL, 0, 8000, 180, 200, 240, NULL, 1),

  ('mil_guards_attack', 'military', 2, 0, 'تسليح الحراس', 'Guards Firepower', 'يزيد قوة هجوم الحراس +3% لكل مستوى', 'Increases Guards attack +3% per level', 5, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'guards', 2),
  ('mil_hackers_attack', 'military', 2, 1, 'اختراق هجومي', 'Cyber Offense', 'يزيد قوة هجوم المخترقين +3% لكل مستوى', 'Increases Hackers attack +3% per level', 5, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'hackers', 3),
  ('mil_media_attack', 'military', 2, 2, 'حرب الإعلام', 'Media Blitz', 'يزيد قوة هجوم فرق الإعلام +3% لكل مستوى', 'Increases Media Teams attack +3% per level', 5, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'media', 4),
  ('mil_cargo_attack', 'military', 2, 3, 'تسليح القوافل', 'Armed Convoys', 'يزيد قوة هجوم عربات النقل +3% لكل مستوى', 'Increases Cargo Vehicles attack +3% per level', 5, 1, 'mil_combat_doctrine', 1, 10000, 240, 300, 250, 'cargo', 5),

  ('mil_leadership_1', 'military', 3, 1, 'قيادة المسيرة I', 'March Leadership I', 'بوابة مركزية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)', 'Central gate unlocking +1 concurrent march slot', 1, 2, 'mil_guards_attack', 2, 18000, 360, 100, 600, NULL, 6),

  ('mil_guards_defense', 'military', 4, 0, 'تدريع الحراس', 'Guards Armor', 'يزيد دفاع الحراس +3% لكل مستوى', 'Increases Guards defense +3% per level', 5, 3, 'mil_leadership_1', 1, 14000, 300, 300, 270, 'guards', 7),
  ('mil_hackers_defense', 'military', 4, 1, 'جدران الحماية', 'Firewall Defense', 'يزيد دفاع المخترقين +3% لكل مستوى', 'Increases Hackers defense +3% per level', 5, 3, 'mil_leadership_1', 1, 14000, 300, 300, 270, 'hackers', 8),
  ('mil_media_defense', 'military', 4, 2, 'دروع السمعة', 'PR Shielding', 'يزيد دفاع فرق الإعلام +3% لكل مستوى', 'Increases Media Teams defense +3% per level', 5, 3, 'mil_leadership_1', 1, 14000, 300, 300, 270, 'media', 9),
  ('mil_cargo_defense', 'military', 4, 3, 'تدريع الشاحنات', 'Armored Freight', 'يزيد دفاع عربات النقل +3% لكل مستوى', 'Increases Cargo Vehicles defense +3% per level', 5, 3, 'mil_leadership_1', 1, 14000, 300, 300, 270, 'cargo', 10),

  ('mil_guards_hp', 'military', 5, 0, 'حيوية الحراس', 'Guards Vitality', 'يزيد حيوية الحراس ويقلل خسائرهم +3% لكل مستوى', 'Increases Guards vitality & lowers casualties +3% per level', 5, 4, 'mil_guards_defense', 2, 18000, 380, 300, 290, 'guards', 11),
  ('mil_hackers_hp', 'military', 5, 1, 'مرونة المخترقين', 'Hackers Resilience', 'يزيد حيوية المخترقين +3% لكل مستوى', 'Increases Hackers vitality +3% per level', 5, 4, 'mil_hackers_defense', 2, 18000, 380, 300, 290, 'hackers', 12),
  ('mil_media_hp', 'military', 5, 2, 'حيوية الإعلام', 'Media Endurance', 'يزيد حيوية فرق الإعلام +3% لكل مستوى', 'Increases Media Teams vitality +3% per level', 5, 4, 'mil_media_defense', 2, 18000, 380, 300, 290, 'media', 13),
  ('mil_cargo_hp', 'military', 5, 3, 'حيوية القوافل', 'Convoy Durability', 'يزيد حيوية عربات النقل +3% لكل مستوى', 'Increases Cargo Vehicles vitality +3% per level', 5, 4, 'mil_cargo_defense', 2, 18000, 380, 300, 290, 'cargo', 14),

  ('mil_leadership_2', 'military', 6, 1, 'قيادة المسيرة II', 'March Leadership II', 'بوابة مركزية ثانية تفتح مسيرة ميدانية متزامنة إضافية (+1 مسيرة)', 'Second gate unlocking +1 additional concurrent march slot', 1, 6, 'mil_guards_hp', 2, 32000, 600, 100, 900, NULL, 15),

  ('mil_guards_speed', 'military', 7, 0, 'تكتيكات الصدام', 'Assault Tempo', 'يرفع سرعة الضرب لدى الحراس +3% لكل مستوى', 'Boosts Guards combat strike speed +3% per level', 5, 7, 'mil_leadership_2', 1, 24000, 480, 300, 310, 'guards', 16),
  ('mil_hackers_speed', 'military', 7, 1, 'سرعة الاختراق', 'Zero-Day Blitz', 'يرفع سرعة الضرب لدى المخترقين +3% لكل مستوى', 'Boosts Hackers combat strike speed +3% per level', 5, 7, 'mil_leadership_2', 1, 24000, 480, 300, 310, 'hackers', 17),
  ('mil_media_evasion', 'military', 7, 2, 'مناورات التضليل', 'Decoy Maneuvers', 'يزيد معدل التفادي لدى فرق الإعلام +3% لكل مستوى', 'Increases Media Teams combat evasion +3% per level', 5, 7, 'mil_leadership_2', 1, 24000, 480, 300, 310, 'media', 18),
  ('mil_cargo_evasion', 'military', 7, 3, 'تفادي القوافل', 'Evasive Convoys', 'يزيد معدل التفادي لدى عربات النقل +3% لكل مستوى', 'Increases Cargo Vehicles combat evasion +3% per level', 5, 7, 'mil_leadership_2', 1, 24000, 480, 300, 310, 'cargo', 19),

  ('mil_guards_train_speed', 'military', 8, 0, 'تدريب الحراس السريع', 'Rapid Guards Drills', 'يسرّع تدريب الحراس في الثكنة +3% لكل مستوى', 'Accelerates Guards barracks training +3% per level', 10, 8, 'mil_guards_speed', 2, 28000, 540, 300, 320, 'guards', 20),
  ('mil_hackers_train_speed', 'military', 8, 1, 'تجنيد المخترقين', 'Cyber Recruitment', 'يسرّع تدريب المخترقين في الثكنة +3% لكل مستوى', 'Accelerates Hackers barracks training +3% per level', 10, 8, 'mil_hackers_speed', 2, 28000, 540, 300, 320, 'hackers', 21),
  ('mil_media_train_speed', 'military', 8, 2, 'تعبئة الإعلام', 'Media Mobilization', 'يسرّع تدريب فرق الإعلام في الثكنة +3% لكل مستوى', 'Accelerates Media barracks training +3% per level', 10, 8, 'mil_media_evasion', 2, 28000, 540, 300, 320, 'media', 22),
  ('mil_cargo_train_speed', 'military', 8, 3, 'حشد القوافل', 'Swift Convoy Drills', 'يسرّع تدريب عربات النقل في الثكنة +3% لكل مستوى', 'Accelerates Cargo barracks training +3% per level', 10, 8, 'mil_cargo_evasion', 2, 28000, 540, 300, 320, 'cargo', 23),

  ('mil_leadership_3', 'military', 9, 1, 'قيادة المسيرة III', 'March Leadership III', 'بوابة القيادة العليا تفتح مسيرة خامسة متزامنة (+1 مسيرة)', 'Supreme leadership gate unlocking your 5th concurrent march', 1, 10, 'mil_guards_train_speed', 2, 54000, 960, 100, 1400, NULL, 24),
  ('mil_march_capacity', 'military', 10, 1, 'قيادة الفيالق', 'Legion Command', 'يزيد سعة المسيرة +5% والهجوم والدفاع الشامل +2% لكل مستوى', 'Expands march capacity +5% and all troop atk/def +2% per level', 10, 12, 'mil_leadership_3', 1, 68000, 1200, 500, 480, NULL, 25),

  -- ==========================================================================
  -- BRANCH 2: DEFENSE TECH (10 Nodes, Tier Rows 1..6)
  -- ==========================================================================
  ('dev_wall_durability', 'defense', 1, 1, 'أسوار التيتانيوم', 'Titanium Perimeter', 'يرفع متانة سور الأمن الدفاعي +6% لكل مستوى', 'Boosts city perimeter wall durability +6% per level', 5, 1, NULL, 0, 9000, 200, 600, 260, NULL, 30),

  ('dev_legal_traps', 'defense', 2, 0, 'حصار قانوني', 'Legal Deterrence', 'يزيد ضرر الفخاخ القانونية +5% لكل مستوى', 'Boosts Legal Traps damage +5% per level', 5, 2, 'dev_wall_durability', 1, 14000, 300, 500, 280, NULL, 31),
  ('dev_media_traps', 'defense', 2, 1, 'تشويش إعلامي', 'Media Counter-Ops', 'يزيد ضرر الفخاخ الإعلامية +5% لكل مستوى', 'Boosts Media Traps damage +5% per level', 5, 2, 'dev_wall_durability', 1, 14000, 300, 500, 280, NULL, 32),
  ('dev_financial_traps', 'defense', 2, 2, 'مصيدة الإفلاس', 'Financial Counter-Ops', 'يزيد ضرر الفخاخ المالية +5% لكل مستوى', 'Boosts Financial Traps damage +5% per level', 5, 2, 'dev_wall_durability', 1, 14000, 300, 500, 280, NULL, 33),

  ('def_garrison_command', 'defense', 3, 1, 'عقيدة الحامية', 'Garrison Doctrine', 'بوابة مركزية ترفع دفاع قوات الحامية +8% ودفاع المدينة العام +3%', 'Central gate raising garrison defense +8% and all defense +3%', 1, 4, 'dev_wall_durability', 3, 24000, 480, 800, 700, NULL, 34),

  ('def_trap_capacity', 'defense', 4, 0, 'توسعة شبكة الفخاخ', 'Trap Grid Expansion', 'يزيد السعة القصوى لفخاخ السور +6% لكل مستوى', 'Expands maximum wall trap capacity +6% per level', 10, 5, 'def_garrison_command', 1, 22000, 460, 600, 300, NULL, 35),
  ('def_garrison_vitality', 'defense', 4, 2, 'تحصين الحامية', 'Bastion Vitality', 'يرفع حيوية القوات المدافعة عن المقر +3.5% لكل مستوى', 'Boosts garrison troop vitality when defending HQ +3.5% per level', 10, 5, 'def_garrison_command', 1, 22000, 460, 350, 310, NULL, 36),

  ('def_garrison_evasion', 'defense', 5, 0, 'مراوغة الدفاعات', 'Perimeter Evasion', 'يزيد تفادي الحامية أثناء الدفاع عن المدينة +3% لكل مستوى', 'Boosts garrison evasion while defending HQ +3% per level', 10, 7, 'def_trap_capacity', 2, 34000, 660, 300, 340, NULL, 37),
  ('def_counter_siege', 'defense', 5, 2, 'مدفعية صد الحصار', 'Counter-Siege Turrets', 'يرفع ضرر أبراج الدفاع وفخاخ السور ضد الغزاة +4% لكل مستوى', 'Boosts defensive trap/wall counter-siege power +4% per level', 10, 7, 'def_garrison_vitality', 2, 34000, 660, 400, 340, NULL, 38),

  ('dev_city_fortress', 'defense', 6, 1, 'الحصن المنيع', 'Sovereign Citadel', 'يرفع الدفاع الكلي عن المدينة ضد الغزاة +4% لكل مستوى', 'Boosts overall city defense against attackers +4% per level', 10, 9, 'def_garrison_vitality', 3, 52000, 1020, 400, 440, NULL, 39),

  -- ==========================================================================
  -- BRANCH 3: ART OF WAR — Enemy Debuffs (12 Nodes, Tier Rows 1..6)
  -- ==========================================================================
  ('aow_war_doctrine', 'art_of_war', 1, 1, 'عقيدة الحرب', 'Art of War Doctrine', 'يخفض هجوم ودفاع جيش الخصم -1.5% لكل مستوى', 'Reduces enemy army attack & defense by -1.5% per level', 5, 2, NULL, 0, 12000, 260, 150, 280, NULL, 40),

  ('aow_debuff_guards_def', 'art_of_war', 2, 0, 'كسر دروع الحراس', 'Shatter Guards Armor', 'يقلل دفاع حراس الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Guards defense by -2.5% per level', 5, 3, 'aow_war_doctrine', 1, 16000, 340, 250, 290, 'guards', 41),
  ('aow_debuff_hackers_def', 'art_of_war', 2, 1, 'تعطيل حماية الشبكة', 'Breach Cyber Shield', 'يقلل دفاع مخترقي الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Hackers defense by -2.5% per level', 5, 3, 'aow_war_doctrine', 1, 16000, 340, 250, 290, 'hackers', 42),
  ('aow_debuff_media_def', 'art_of_war', 2, 2, 'تشويش الخطوط الخلفية', 'Jam Media Lines', 'يقلل دفاع فرق إعلام الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Media Teams defense by -2.5% per level', 5, 3, 'aow_war_doctrine', 1, 16000, 340, 250, 290, 'media', 43),
  ('aow_debuff_cargo_def', 'art_of_war', 2, 3, 'تخريب قوافل الخصم', 'Armor Sabotage', 'يقلل دفاع عربات نقل الخصم بمقدار -2.5% لكل مستوى', 'Reduces enemy Cargo defense by -2.5% per level', 5, 3, 'aow_war_doctrine', 1, 16000, 340, 250, 290, 'cargo', 44),

  ('aow_tactical_disruption', 'art_of_war', 3, 1, 'إرباك القيادة', 'Tactical Disruption', 'بوابة مركزية تقلل دفاع جيش الخصم بالكامل بمقدار -5%', 'Central gate reducing all enemy defense by -5%', 1, 5, 'aow_war_doctrine', 3, 28000, 560, 500, 800, NULL, 45),

  ('aow_debuff_guards_atk', 'art_of_war', 4, 0, 'إضعاف هجوم الحراس', 'Suppress Guards Strikes', 'يخفض قوة هجوم حراس الخصم -2% لكل مستوى', 'Reduces enemy Guards attack by -2% per level', 10, 6, 'aow_tactical_disruption', 1, 26000, 520, 200, 320, 'guards', 46),
  ('aow_debuff_hackers_atk', 'art_of_war', 4, 2, 'تثبيط الهجوم السيبراني', 'Dampen Cyber Strikes', 'يخفض قوة هجوم مخترقي الخصم -2% لكل مستوى', 'Reduces enemy Hackers attack by -2% per level', 10, 6, 'aow_tactical_disruption', 1, 26000, 520, 200, 320, 'hackers', 47),

  ('aow_debuff_enemy_hp', 'art_of_war', 5, 0, 'استنزاف حيوية الخصم', 'Attrition Doctrine', 'يخفض حيوية جميع قوات الخصم -2% لكل مستوى', 'Reduces all enemy troop vitality by -2% per level', 10, 8, 'aow_debuff_guards_atk', 2, 38000, 740, 200, 360, NULL, 48),
  ('aow_debuff_enemy_evasion', 'art_of_war', 5, 1, 'تتبع الأهداف', 'Target Lock', 'يخفض تفادي قوات الخصم -2.5% لكل مستوى', 'Reduces enemy troop evasion by -2.5% per level', 10, 8, 'aow_tactical_disruption', 1, 38000, 740, 250, 360, NULL, 49),
  ('aow_debuff_enemy_speed', 'art_of_war', 5, 2, 'تعطيل سرعة الخصم', 'Tempo Interference', 'يخفض سرعة ضرب قوات الخصم -2% لكل مستوى', 'Reduces enemy combat speed by -2% per level', 10, 8, 'aow_debuff_hackers_atk', 2, 38000, 740, 200, 360, NULL, 50),

  ('aow_grand_sabotage', 'art_of_war', 6, 1, 'التخريب الشامل', 'Grand Sabotage', 'يخفض هجوم وحيوية جميع قوات الخصم -2% إضافية لكل مستوى', 'Reduces enemy army attack & vitality by -2% more per level', 10, 10, 'aow_debuff_enemy_hp', 3, 62000, 1100, 200, 480, NULL, 51),

  -- ==========================================================================
  -- BRANCH 4: SUPPORT — Gathering, Hospital, Healing, Marches (11 Nodes)
  -- ==========================================================================
  ('sup_gather_speed', 'support', 1, 1, 'تقنيات التنقيب السريع', 'Swift Extraction', 'يرفع سرعة جمع الموارد من خريطة العالم +6% لكل مستوى', 'Increases World Map resource gathering speed +6% per level', 5, 1, NULL, 0, 8000, 180, 600, 240, NULL, 60),

  ('sup_hospital_capacity', 'support', 2, 0, 'توسعة أجنحة المستشفى', 'Hospital Expansion', 'يزيد سعة المستشفى لاستيعاب الجرحى +8% لكل مستوى', 'Expands hospital wounded capacity +8% per level', 10, 2, 'sup_gather_speed', 1, 15000, 320, 800, 270, NULL, 61),
  ('sup_heal_speed', 'support', 2, 1, 'الاستشفاء السريع', 'Rapid Triage', 'يسرّع علاج الجرحى في المستشفى +4% لكل مستوى', 'Speeds up wounded troop healing +4% per level', 10, 2, 'sup_gather_speed', 1, 14000, 300, 400, 260, NULL, 62),
  ('sup_heal_cost', 'support', 2, 2, 'ترشيد الدواء', 'Medical Logistics', 'يخفض تكلفة علاج الجرحى +4% لكل مستوى', 'Reduces hospital healing costs +4% per level', 5, 2, 'sup_gather_speed', 1, 13000, 280, 400, 250, NULL, 63),

  ('sup_field_logistics', 'support', 3, 1, 'الإمداد الميداني', 'Field Logistics Gate', 'بوابة مركزية ترفع سرعة الجمع +10% وسرعة المسير +5%', 'Central gate adding +10% gathering speed and +5% march speed', 1, 4, 'sup_gather_speed', 3, 22000, 440, 1000, 650, NULL, 64),

  ('sup_march_speed', 'support', 4, 0, 'مسير القوافل السريع', 'Forced March', 'يزيد سرعة سير الجنود والمسيرات +4% لكل مستوى', 'Boosts world march travel speed +4% per level', 10, 5, 'sup_field_logistics', 1, 20000, 420, 400, 290, NULL, 65),
  ('sup_return_speed', 'support', 4, 1, 'انسحاب تكتيكي', 'Swift Return', 'يزيد سرعة عودة المسيرات +5% لكل مستوى', 'Accelerates march return speed +5% per level', 10, 5, 'sup_field_logistics', 1, 20000, 420, 500, 290, NULL, 66),
  ('sup_gather_speed_2', 'support', 4, 2, 'التنقيب المتقدم', 'Deep Vein Extraction', 'يرفع سرعة جمع الموارد من الخريطة +7% لكل مستوى', 'Boosts World Map gathering speed +7% per level', 10, 5, 'sup_field_logistics', 1, 22000, 460, 700, 310, NULL, 67),

  ('sup_hideout_capacity', 'support', 5, 0, 'توسعة المخبأ', 'Deep Bunker', 'يرفع سعة المخبأ لإيواء القوات +6% لكل مستوى', 'Expands troop shelter capacity +6% per level', 10, 7, 'sup_hospital_capacity', 3, 30000, 620, 600, 330, NULL, 68),
  ('sup_rally_logistics', 'support', 5, 2, 'لوجستيات الحشود', 'Rally Logistics', 'يعزز تنسيق وسرعة حشود التحالف +5% لكل مستوى', 'Boosts alliance rally coordination & speed +5% per level', 10, 7, 'sup_march_speed', 3, 34000, 700, 500, 350, NULL, 69),

  ('sup_vault_protection', 'support', 6, 1, 'تشفير الخزينة', 'Vault Encryption', 'يزيد سعة الحماية بالخزينة والمستودع +6% لكل مستوى', 'Strengthens protected vault & storage caps +6% per level', 10, 9, 'sup_hideout_capacity', 3, 46000, 880, 600, 390, NULL, 70),

  -- ==========================================================================
  -- BRANCH 5: RESOURCES & DEVELOPMENT (11 Nodes, Tier Rows 1..6)
  -- ==========================================================================
  ('eco_city_revenue', 'economy', 1, 1, 'إيرادات المشاريع', 'Project Revenues', 'يرفع عوائد مشاريع المدينة عند التحصيل +3% لكل مستوى', 'Boosts city operating revenue on collection +3% per level', 5, 1, NULL, 0, 8500, 200, 300, 240, NULL, 80),

  ('dev_construction_speed', 'economy', 2, 0, 'هندسة التشييد', 'Construction Speed', 'يسرّع بناء وتطوير جميع المباني +3.5% لكل مستوى', 'Accelerates all building upgrades +3.5% per level', 10, 1, 'eco_city_revenue', 1, 11000, 240, 350, 260, NULL, 81),
  ('dev_research_speed', 'economy', 2, 1, 'منهجية الأبحاث', 'Research Acceleration', 'يسرّع جميع الأبحاث العلمية في المعهد +4% لكل مستوى', 'Accelerates all institute science research +4% per level', 10, 1, 'eco_city_revenue', 1, 11000, 240, 400, 260, NULL, 82),
  ('dev_construction_cost', 'economy', 2, 2, 'اقتصاد المواد', 'Cost Architecture', 'يخفض تكلفة ترقية المباني +3% لكل مستوى', 'Reduces building upgrade resource & cash cost +3% per level', 5, 2, 'eco_city_revenue', 1, 12000, 260, 300, 250, NULL, 83),

  ('eco_supply_efficiency', 'economy', 3, 1, 'سلاسل التوريد المتكاملة', 'Supply Chain Gate', 'بوابة مركزية ترفع سرعة الجمع +5% وعائد التوريد +6%', 'Central gate adding +5% gather speed and +6% supply efficiency', 1, 3, 'eco_city_revenue', 2, 20000, 400, 600, 620, NULL, 84),

  ('eco_agro_yield', 'economy', 4, 0, 'الهندسة الزراعية', 'Agro Engineering', 'يرفع إنتاج المزارع والصوامع +3% لكل مستوى', 'Boosts farm & grain silo output +3% per level', 10, 4, 'eco_supply_efficiency', 1, 18000, 380, 300, 280, NULL, 85),
  ('eco_industrial_output', 'economy', 4, 1, 'الأتمتة الصناعية', 'Industrial Automation', 'يعزز أرباح المصانع والمسابك +3% لكل مستوى', 'Enhances factories & iron foundry output +3% per level', 10, 5, 'eco_supply_efficiency', 1, 24000, 520, 300, 300, NULL, 86),
  ('eco_cargo_load', 'economy', 4, 2, 'حمولة القوافل', 'Heavy Cargo Payload', 'يزيد حمولة الغنائم والجمع في المسيرات +5% لكل مستوى', 'Increases march loot & gather load capacity +5% per level', 10, 4, 'eco_supply_efficiency', 1, 18000, 380, 500, 280, NULL, 87),

  ('eco_aviation_profit', 'economy', 5, 0, 'اقتصاديات الطيران', 'Aviation Economics', 'يزيد أرباح رحلات المطار الدولي +3% لكل مستوى', 'Increases International Airport flight revenue +3% per level', 10, 6, 'eco_cargo_load', 3, 30000, 640, 300, 320, NULL, 88),
  ('eco_space_mining', 'economy', 5, 2, 'التعدين الكوني', 'Cosmic Mining', 'يرفع عوائد المحطة الفضائية والمعادن +3% لكل مستوى', 'Boosts cosmic exchange & mining payouts +3% per level', 10, 8, 'eco_industrial_output', 3, 46000, 900, 300, 360, NULL, 89),

  ('eco_empire_treasury', 'economy', 6, 1, 'الخزينة الملكية', 'Royal Treasury', 'مضاعف شامل لأرباح المدينة +4% لكل مستوى', 'Extra global city revenue multiplier +4% per level', 10, 10, 'eco_space_mining', 3, 58000, 1100, 400, 440, NULL, 90)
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

UPDATE public.science_tech_configs
SET branch_key = 'economy'
WHERE branch_key NOT IN ('military', 'defense', 'art_of_war', 'support', 'economy');

ALTER TABLE public.science_tech_configs
  ADD CONSTRAINT science_tech_configs_branch_key_check
    CHECK (branch_key IN ('military', 'defense', 'art_of_war', 'support', 'economy')),
  ADD CONSTRAINT science_tech_configs_tier_row_check
    CHECK (tier_row BETWEEN 1 AND 16);

-- 3. Update _science_finalize_due_locked & speedup_science_research to clamp by science_tech_configs.max_level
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
  UPDATE public.player_science_research r
  SET level = LEAST(COALESCE(c.max_level, 10), r.level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = p_now
  FROM public.science_tech_configs c
  WHERE c.tech_key = r.tech_key
    AND r.user_id = p_user_id
    AND r.upgrading_ends_at IS NOT NULL
    AND r.upgrading_ends_at <= p_now;
  GET DIAGNOSTICS v_completed = ROW_COUNT;

  IF v_completed > 0 THEN
    PERFORM public.recalculate_player_power_score(p_user_id);
  END IF;
  RETURN v_completed;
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

-- 4. Update get_player_research_bonuses(uuid) with 5-Branch Stats, Debuffs, Gather Speed & Extra Marches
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
  v_guards_atk int := 0;
  v_guards_def int := 0;
  v_guards_hp int := 0;
  v_guards_spd int := 0;
  v_guards_trn int := 0;
  v_hackers_atk int := 0;
  v_hackers_def int := 0;
  v_hackers_hp int := 0;
  v_hackers_spd int := 0;
  v_hackers_trn int := 0;
  v_media_atk int := 0;
  v_media_def int := 0;
  v_media_hp int := 0;
  v_media_eva int := 0;
  v_media_trn int := 0;
  v_cargo_atk int := 0;
  v_cargo_def int := 0;
  v_cargo_hp int := 0;
  v_cargo_eva int := 0;
  v_cargo_trn int := 0;
  v_mil_all_atk int := 0;
  v_mil_all_def int := 0;

  v_def_wall int := 0;
  v_def_legal int := 0;
  v_def_media int := 0;
  v_def_fin int := 0;
  v_def_garrison_def int := 0;
  v_def_trap_cap int := 0;
  v_def_garrison_vit int := 0;
  v_def_garrison_eva int := 0;
  v_def_counter_siege int := 0;
  v_def_fortress int := 0;

  v_debuff_all_atk int := 0;
  v_debuff_all_def int := 0;
  v_debuff_guards_def int := 0;
  v_debuff_hackers_def int := 0;
  v_debuff_media_def int := 0;
  v_debuff_cargo_def int := 0;
  v_debuff_guards_atk int := 0;
  v_debuff_hackers_atk int := 0;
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
    CASE v_row.tech_key
      WHEN 'mil_combat_doctrine' THEN v_doctrine := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_leadership_1' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_2' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_3' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_march_capacity' THEN
        v_legion_cap := v_row.level * v_row.bonus_bps_per_level;
        v_mil_all_atk := v_mil_all_atk + (v_row.level * 200);
        v_mil_all_def := v_mil_all_def + (v_row.level * 200);
      WHEN 'mil_guards_attack' THEN v_guards_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_defense' THEN v_guards_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_hp' THEN v_guards_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_speed' THEN v_guards_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_guards_train_speed' THEN v_guards_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_attack' THEN v_hackers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_defense' THEN v_hackers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_hp' THEN v_hackers_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_speed' THEN v_hackers_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_hackers_train_speed' THEN v_hackers_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_attack' THEN v_media_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_defense' THEN v_media_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_hp' THEN v_media_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_evasion' THEN v_media_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_media_train_speed' THEN v_media_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_attack' THEN v_cargo_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_defense' THEN v_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_hp' THEN v_cargo_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_evasion' THEN v_cargo_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_train_speed' THEN v_cargo_trn := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'dev_wall_durability' THEN v_def_wall := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_legal_traps' THEN v_def_legal := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_media_traps' THEN v_def_media := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_financial_traps' THEN v_def_fin := v_row.level * v_row.bonus_bps_per_level;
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
      WHEN 'aow_debuff_guards_def' THEN v_debuff_guards_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_hackers_def' THEN v_debuff_hackers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_media_def' THEN v_debuff_media_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_cargo_def' THEN v_debuff_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_tactical_disruption' THEN v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_guards_atk' THEN v_debuff_guards_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_hackers_atk' THEN v_debuff_hackers_atk := v_row.level * v_row.bonus_bps_per_level;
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
    'guards_attack_bps', v_guards_atk,
    'guards_defense_bps', v_guards_def,
    'guards_hp_bps', v_guards_hp,
    'guards_speed_bps', v_guards_spd,
    'guards_train_speed_bps', v_guards_trn,
    'hackers_attack_bps', v_hackers_atk,
    'hackers_defense_bps', v_hackers_def,
    'hackers_hp_bps', v_hackers_hp,
    'hackers_speed_bps', v_hackers_spd,
    'hackers_train_speed_bps', v_hackers_trn,
    'media_attack_bps', v_media_atk,
    'media_defense_bps', v_media_def,
    'media_hp_bps', v_media_hp,
    'media_evasion_bps', v_media_eva,
    'media_train_speed_bps', v_media_trn,
    'cargo_attack_bps', v_cargo_atk,
    'cargo_defense_bps', v_cargo_def,
    'cargo_hp_bps', v_cargo_hp,
    'cargo_evasion_bps', v_cargo_eva,
    'cargo_train_speed_bps', v_cargo_trn,
    'def_wall_hp_bps', v_def_wall,
    'dev_wall_hp_bps', v_def_wall,
    'dev_legal_traps_bps', v_def_legal + v_def_counter_siege,
    'dev_media_traps_bps', v_def_media + v_def_counter_siege,
    'dev_financial_traps_bps', v_def_fin + v_def_counter_siege,
    'def_garrison_defense_bps', v_def_garrison_def,
    'def_trap_capacity_bps', v_def_trap_cap,
    'def_garrison_vitality_bps', v_def_garrison_vit,
    'def_garrison_evasion_bps', v_def_garrison_eva,
    'def_counter_siege_bps', v_def_counter_siege,
    'dev_city_fortress_bps', v_def_fortress
  ) || jsonb_build_object(
    'debuff_enemy_all_attack_bps', LEAST(5500, v_debuff_all_atk),
    'debuff_enemy_all_defense_bps', LEAST(5500, v_debuff_all_def),
    'debuff_enemy_guards_defense_bps', LEAST(5500, v_debuff_guards_def),
    'debuff_enemy_hackers_defense_bps', LEAST(5500, v_debuff_hackers_def),
    'debuff_enemy_media_defense_bps', LEAST(5500, v_debuff_media_def),
    'debuff_enemy_cargo_defense_bps', LEAST(5500, v_debuff_cargo_def),
    'debuff_enemy_guards_attack_bps', LEAST(5500, v_debuff_guards_atk),
    'debuff_enemy_hackers_attack_bps', LEAST(5500, v_debuff_hackers_atk),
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

-- 5. Update start_science_research branch resource weights for all 5 branches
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
  v_res_speed_bps := COALESCE(NULLIF(v_sci_bonuses->>'dev_research_speed_bps', '')::int, 0);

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
  SET
    cash = cash - v_cost_cash,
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

-- Wire Trap Capacity research into build_defense_traps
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
  v_clean_type text := lower(trim(COALESCE(p_trap_type, '')));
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
  IF v_clean_type NOT IN ('legal_trap', 'media_trap', 'financial_trap') THEN RAISE EXCEPTION 'Invalid trap type'; END IF;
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
  v_current_total := v_defense.legal_traps + v_defense.media_traps + v_defense.financial_traps;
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
  SET legal_traps = legal_traps + CASE WHEN v_clean_type = 'legal_trap' THEN p_quantity ELSE 0 END,
      media_traps = media_traps + CASE WHEN v_clean_type = 'media_trap' THEN p_quantity ELSE 0 END,
      financial_traps = financial_traps + CASE WHEN v_clean_type = 'financial_trap' THEN p_quantity ELSE 0 END,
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

-- 6. Seed Rebel Bag Drops in bag_item_catalog so FK in player_bag_items never fails
INSERT INTO public.bag_item_catalog (
  item_key, category, name_ar, name_en, description_ar, description_en,
  effect_type, effect_value, rarity, sort_order, is_usable
) VALUES
  ('hero_shard_generic', 'hero', 'شظايا بطل عامة', 'Hero Shard', 'تُستخدم لفتح الأبطال وترقية نجومهم في المرحلة 4.', 'Used to recruit and star-up Heroes in Milestone 4.', 'hero_shard_future', 1, 'rare', 52, false),
  ('crystal_red_lv1', 'crystal', 'كريستال أحمر Lv.1 (هجوم)', 'Red Crystal Lv.1 (Attack)', 'يركّب في منافذ العتاد لزيادة الهجوم في المرحلة 4.', 'Gear socket crystal granting Attack % in Milestone 4.', 'crystal_future', 1, 'rare', 61, false),
  ('crystal_blue_lv1', 'crystal', 'كريستال أزرق Lv.1 (دفاع)', 'Blue Crystal Lv.1 (Defense)', 'يركّب في منافذ العتاد لزيادة الدفاع في المرحلة 4.', 'Gear socket crystal granting Defense % in Milestone 4.', 'crystal_future', 1, 'rare', 62, false),
  ('crystal_green_lv1', 'crystal', 'كريستال أخضر Lv.1 (حيوية)', 'Green Crystal Lv.1 (Vitality)', 'يركّب في منافذ العتاد لزيادة الحيوية في المرحلة 4.', 'Gear socket crystal granting Vitality % in Milestone 4.', 'crystal_future', 1, 'rare', 63, false),
  ('crystal_purple_lv1', 'crystal', 'كريستال بنفسجي Lv.1 (سرعة وتفادي)', 'Purple Crystal Lv.1 (Spd/Eva)', 'يركّب في منافذ العتاد لزيادة السرعة والتفادي في المرحلة 4.', 'Gear socket crystal granting Speed & Evasion % in Milestone 4.', 'crystal_future', 1, 'rare', 64, false),
  ('crystal_red_lv2', 'crystal', 'كريستال أحمر Lv.2 (هجوم)', 'Red Crystal Lv.2 (Attack)', 'كريستال مطوّر لمنافذ العتاد القتالية.', 'Upgraded Attack % gear crystal.', 'crystal_future', 2, 'epic', 65, false),
  ('crystal_blue_lv2', 'crystal', 'كريستال أزرق Lv.2 (دفاع)', 'Blue Crystal Lv.2 (Defense)', 'كريستال مطوّر لمنافذ العتاد الدفاعية.', 'Upgraded Defense % gear crystal.', 'crystal_future', 2, 'epic', 66, false)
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

-- 7. Commander Rebel Progress, Stamina Regen & Concurrent March Limit Helpers
ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS max_rebel_level_defeated int NOT NULL DEFAULT 0 CHECK (max_rebel_level_defeated BETWEEN 0 AND 30);

CREATE OR REPLACE FUNCTION public.compute_effective_stamina(
  p_stamina int,
  p_stamina_max int,
  p_updated_at timestamptz,
  p_now timestamptz DEFAULT timezone('utc', now())
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN COALESCE(p_stamina, 120) >= COALESCE(p_stamina_max, 120) THEN COALESCE(p_stamina, 120)
    ELSE LEAST(
      COALESCE(p_stamina_max, 120),
      GREATEST(0, COALESCE(p_stamina, 0)) +
      FLOOR(GREATEST(0, EXTRACT(EPOCH FROM (p_now - COALESCE(p_updated_at, p_now)))) / 300.0)::int
    )
  END;
$$;

CREATE OR REPLACE FUNCTION public.compute_player_max_marches(p_user_id uuid)
RETURNS int
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sci jsonb := '{}'::jsonb;
  v_vip jsonb := '{}'::jsonb;
  v_extra_sci int := 0;
  v_extra_vip int := 0;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN 2;
  END IF;
  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(p_user_id);
    v_extra_sci := COALESCE(NULLIF(v_sci->>'mil_extra_marches', '')::int, 0);
  END IF;
  IF to_regprocedure('public.get_player_vip_bonuses(uuid)') IS NOT NULL THEN
    v_vip := public.get_player_vip_bonuses(p_user_id);
    v_extra_vip := COALESCE(NULLIF(v_vip->>'extra_march_slots', '')::int, 0);
  END IF;
  RETURN LEAST(7, GREATEST(2, 2 + v_extra_sci + v_extra_vip));
END;
$$;

-- 8. World Map Tiles Schema (Add rebel_camp & Node Occupation), Reduced Density (-40%), Timed Gathering
DO $$
DECLARE
  v_con record;
BEGIN
  FOR v_con IN
    SELECT c.conname
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'world_map_tiles'
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ILIKE '%tile_type%'
  LOOP
    EXECUTE format('ALTER TABLE public.world_map_tiles DROP CONSTRAINT IF EXISTS %I', v_con.conname);
  END LOOP;
END
$$;

ALTER TABLE public.world_map_tiles
  ADD CONSTRAINT world_map_tiles_tile_type_check CHECK (
    tile_type IN (
      'global_exchange',
      'player_hq',
      'oil_well',
      'mineral_mine',
      'farmland',
      'power_plant',
      'pve_firm',
      'rebel_camp'
    )
  ),
  ADD COLUMN IF NOT EXISTS occupying_march_id uuid NULL,
  ADD COLUMN IF NOT EXISTS occupying_user_id uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS occupying_owner_name text NULL,
  ADD COLUMN IF NOT EXISTS occupying_alliance_tag text NULL,
  ADD COLUMN IF NOT EXISTS occupying_ends_at timestamptz NULL;

CREATE INDEX IF NOT EXISTS idx_world_map_tiles_occupier ON public.world_map_tiles (occupying_user_id) WHERE occupying_user_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.seed_world_map_chunk(
  p_chunk_x int,
  p_chunk_y int
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cx int := GREATEST(0, LEAST(19, p_chunk_x));
  v_cy int := GREATEST(0, LEAST(19, p_chunk_y));
  v_inserted_chunk int;
  v_x int;
  v_y int;
  v_hash int;
  v_roll int;
  v_dist numeric;
  v_level int;
  v_rebel_lvl int;
  v_tile_type text;
  v_capacity bigint;
  v_firm_name text;
  v_power bigint;
BEGIN
  INSERT INTO public.world_map_seeded_chunks (chunk_x, chunk_y)
  VALUES (v_cx, v_cy)
  ON CONFLICT (chunk_x, chunk_y) DO NOTHING;

  GET DIAGNOSTICS v_inserted_chunk = ROW_COUNT;
  IF v_inserted_chunk = 0 THEN
    RETURN;
  END IF;

  FOR v_x IN (v_cx * 10)..(v_cx * 10 + 9)
  LOOP
    FOR v_y IN (v_cy * 10)..(v_cy * 10 + 9)
    LOOP
      IF v_x BETWEEN 99 AND 101 AND v_y BETWEEN 99 AND 101 THEN
        CONTINUE;
      END IF;

      v_hash := abs(hashtext(v_x::text || ':' || v_y::text || ':kom_v2'));
      v_roll := v_hash % 100;
      IF v_roll >= 15 THEN
        CONTINUE;
      END IF;

      v_dist := sqrt(power(v_x - 100, 2) + power(v_y - 100, 2));
      v_level := GREATEST(1, LEAST(10, 10 - FLOOR(v_dist / 16.0)::int + (v_hash % 2)));

      IF v_roll < 9 THEN
        -- ~40% fewer resource tiles than v1 (9% vs 14.4% density)
        CASE ((v_hash / 100) % 4)
          WHEN 0 THEN
            v_tile_type := 'oil_well';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'بئر بترول';
          WHEN 1 THEN
            v_tile_type := 'mineral_mine';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'منجم معادن';
          WHEN 2 THEN
            v_tile_type := 'farmland';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'أرض زراعية';
          ELSE
            v_tile_type := 'power_plant';
            v_capacity := v_level * 25000::bigint;
            v_firm_name := 'محطة طاقة';
        END CASE;
        v_power := 0;
      ELSIF v_roll BETWEEN 9 AND 12 THEN
        -- NPC Rebel Camps Lv.1..30 (guaranteed mix of low Lv.1-10 near outer zones & up to Lv.30 inside)
        v_rebel_lvl := GREATEST(1, LEAST(30,
          CASE WHEN (v_hash / 17) % 3 = 0 THEN 1 + ((v_hash / 29) % 10)
               ELSE LEAST(30, 1 + FLOOR(GREATEST(0, 141 - v_dist) / 4.8)::int + ((v_hash / 7) % 4))
          END
        ));
        v_tile_type := 'rebel_camp';
        v_level := v_rebel_lvl;
        v_capacity := 0;
        v_firm_name := 'معسكر متمردين Lv.' || v_rebel_lvl::text;
        v_power := (250 * v_rebel_lvl + 95 * v_rebel_lvl * v_rebel_lvl)::bigint;
      ELSE
        v_tile_type := 'pve_firm';
        v_capacity := 0;
        v_firm_name := 'شركة منافسة Lv.' || v_level::text;
        v_power := v_level * 650::bigint;
      END IF;

      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level, owner_name, owner_power, resource_remaining, resource_capacity
      )
      VALUES (
        v_x, v_y, v_tile_type, v_level, v_firm_name, v_power, v_capacity, v_capacity
      )
      ON CONFLICT (x, y) DO NOTHING;
    END LOOP;
  END LOOP;
END;
$$;

-- One-time idempotent thinning (-40% unoccupied resource nodes) + Rebel seeding in already-seeded chunks
DO $$
DECLARE
  v_chunk record;
  v_x int;
  v_y int;
  v_hash int;
  v_roll int;
  v_dist numeric;
  v_rebel_lvl int;
  v_has_rebel boolean := false;
BEGIN
  IF to_regclass('public.world_map_tiles') IS NULL THEN
    RETURN;
  END IF;

  SELECT EXISTS (SELECT 1 FROM public.world_map_tiles WHERE tile_type = 'rebel_camp') INTO v_has_rebel;
  IF NOT v_has_rebel THEN
    DELETE FROM public.world_map_tiles
    WHERE tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
      AND occupying_march_id IS NULL
      AND (abs(hashtext(x::text || ':' || y::text || ':thin_v2')) % 10) < 4;

    FOR v_chunk IN SELECT chunk_x, chunk_y FROM public.world_map_seeded_chunks LOOP
      FOR v_x IN (v_chunk.chunk_x * 10)..(v_chunk.chunk_x * 10 + 9) LOOP
        FOR v_y IN (v_chunk.chunk_y * 10)..(v_chunk.chunk_y * 10 + 9) LOOP
          IF v_x BETWEEN 99 AND 101 AND v_y BETWEEN 99 AND 101 THEN CONTINUE; END IF;
          v_hash := abs(hashtext(v_x::text || ':' || v_y::text || ':kom_v2'));
          v_roll := v_hash % 100;
          IF v_roll BETWEEN 9 AND 12 THEN
            v_dist := sqrt(power(v_x - 100, 2) + power(v_y - 100, 2));
            v_rebel_lvl := GREATEST(1, LEAST(30,
              CASE WHEN (v_hash / 17) % 3 = 0 THEN 1 + ((v_hash / 29) % 10)
                   ELSE LEAST(30, 1 + FLOOR(GREATEST(0, 141 - v_dist) / 4.8)::int + ((v_hash / 7) % 4))
              END
            ));
            INSERT INTO public.world_map_tiles (
              x, y, tile_type, level, owner_name, owner_power, resource_remaining, resource_capacity
            )
            VALUES (
              v_x, v_y, 'rebel_camp', v_rebel_lvl,
              'معسكر متمردين Lv.' || v_rebel_lvl::text,
              (250 * v_rebel_lvl + 95 * v_rebel_lvl * v_rebel_lvl)::bigint,
              0, 0
            )
            ON CONFLICT (x, y) DO NOTHING;
          END IF;
        END LOOP;
      END LOOP;
    END LOOP;
  END IF;
END
$$;

-- 9. Update world_marches Schema for Timed Gathering
DO $$
DECLARE
  v_con record;
BEGIN
  FOR v_con IN
    SELECT c.conname
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'world_marches'
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ILIKE '%status%'
  LOOP
    EXECUTE format('ALTER TABLE public.world_marches DROP CONSTRAINT IF EXISTS %I', v_con.conname);
  END LOOP;
END
$$;

ALTER TABLE public.world_marches
  ADD CONSTRAINT world_marches_status_check
    CHECK (status IN ('marching', 'gathering', 'returning', 'completed', 'cancelled')),
  ADD COLUMN IF NOT EXISTS gathering_started_at timestamptz NULL,
  ADD COLUMN IF NOT EXISTS gathering_ends_at timestamptz NULL,
  ADD COLUMN IF NOT EXISTS gather_rate_per_sec numeric NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS target_resource_cap bigint NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS idx_world_marches_gathering ON public.world_marches (status, gathering_ends_at) WHERE status = 'gathering';

-- 10. Update dispatch_world_march with Max Marches, Sequential Rebel Unlock & Stamina Cost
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
  v_active_count int := 0;
  v_max_marches int := 2;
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

  -- Rebel Camp sequential level unlock & Commander Stamina check (-10 per attack)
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

  -- Only drop Peace Shield for PvP targets (player_hq, global_exchange, or resource tile PvP)
  IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type NOT IN ('rebel_camp', 'pve_firm') THEN
    UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id OR user_id = v_user_id;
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
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'dispatch_world_march', v_result);
  RETURN v_result;
END;
$$;

-- 11. Recall Active or Gathering March Anytime (Awards proportional gathered resources)
CREATE OR REPLACE FUNCTION public.recall_world_march(
  p_march_id uuid,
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
  v_existing jsonb;
  v_march public.world_marches%ROWTYPE;
  v_target public.world_map_tiles%ROWTYPE;
  v_sci jsonb;
  v_return_speed_bps int := 0;
  v_march_speed_bps int := 0;
  v_elapsed_secs int := 5;
  v_return_secs int := 10;
  v_gathered bigint := 0;
  v_loot_cash bigint := 0;
  v_loot_food bigint := 0;
  v_loot_iron bigint := 0;
  v_loot_oil bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  SELECT * INTO v_march
  FROM public.world_marches
  WHERE id = p_march_id
    AND owner_user_id = v_user_id
    AND status IN ('marching', 'gathering')
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MARCH_NOT_RECALLABLE:March is already returning or completed';
  END IF;

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0);
  v_return_speed_bps := COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0);

  IF v_march.status = 'marching' THEN
    v_elapsed_secs := GREATEST(3, CEIL(EXTRACT(EPOCH FROM (v_now - v_march.departed_at)))::int);
    v_return_secs := GREATEST(3, LEAST(600, ROUND(v_elapsed_secs::numeric / (1.0 + (v_return_speed_bps::numeric / 10000.0)))::int));

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs)
    WHERE id = v_march.id
    RETURNING * INTO v_march;
  ELSE
    -- Currently gathering on a node: retain proportional resources collected so far
    SELECT * INTO v_target
    FROM public.world_map_tiles
    WHERE x = v_march.target_x AND y = v_march.target_y
    FOR UPDATE;

    v_elapsed_secs := GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - COALESCE(v_march.gathering_started_at, v_now))))::int);
    v_gathered := LEAST(
      GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
      GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)),
      GREATEST(0::bigint, FLOOR(v_elapsed_secs::numeric * COALESCE(v_march.gather_rate_per_sec, 0))::bigint)
    );

    IF FOUND THEN
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gathered),
          occupying_march_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_march_id END,
          occupying_user_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_user_id END,
          occupying_owner_name = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_owner_name END,
          occupying_alliance_tag = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_alliance_tag END,
          occupying_ends_at = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_ends_at END,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF v_target.tile_type = 'farmland' THEN v_loot_food := v_gathered;
      ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_gathered;
      ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_gathered;
      ELSE v_loot_cash := v_gathered;
      END IF;
    END IF;

    v_return_secs := GREATEST(5, LEAST(600, ROUND(
      (GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2))) * 7)
      / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0))
    )::int));

    IF v_gathered > 0 THEN
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil, details
      )
      VALUES (
        v_march.owner_user_id, 'gather',
        'تقرير استخراج مبكر: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'gathered',
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        jsonb_build_object(
          'kingdom_code', 'K1',
          'recalled_early', true,
          'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
          'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
          'tile_type', COALESCE(v_target.tile_type, 'oil_well'),
          'tile_level', COALESCE(v_target.level, 1)
        )
      );
    END IF;

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_now,
        returns_at = v_now + make_interval(secs => v_return_secs),
        loot_cash = v_loot_cash,
        loot_food = v_loot_food,
        loot_iron = v_loot_iron,
        loot_oil = v_loot_oil
    WHERE id = v_march.id
    RETURNING * INTO v_march;
  END IF;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_march), 'gathered', v_gathered, 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'recall_world_march', v_result);
  RETURN v_result;
END;
$$;

-- 12. Upgrade resolve_due_marches() with Timed Gathering, Occupied Node PvP Raids, Rebels Lv.1-30, 5-Stat Buffs & Art of War Debuffs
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
  v_def_sci jsonb := '{}'::jsonb;
  v_att_power numeric := 0;
  v_att_power_lost bigint := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_power_lost bigint := 0;
  v_def_dominant_type text := 'guards';
  v_att_dominant_type text := 'guards';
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
  v_cls_names text[] := ARRAY['guards', 'hackers', 'media', 'cargo'];
  v_cls_idx int;
  v_att_buffs jsonb;
  v_def_buffs jsonb;
  v_rebel_rewards jsonb := NULL;
  v_xp_gain int := 0;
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
      units, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, v_now, v_now + make_interval(secs => v_travel_secs),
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
    v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
    v_return_secs := GREATEST(5, LEAST(600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));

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
    v_att_max_cnt := -1; v_att_dominant_type := 'guards';
    v_def_max_cnt := -1; v_def_dominant_type := 'guards';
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
          'traps_total', COALESCE(v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps, 0)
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
        v_ut := v_entry->>'unit_type';
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0)::numeric / 10000.0))::bigint;
      END LOOP;

      IF v_target.occupying_user_id IS NOT NULL AND v_target.occupying_user_id <> v_march.owner_user_id
         AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now) THEN
        -- Node occupied before arrival -> return cleanly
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
                        + COALESCE(NULLIF(v_att_vip->>'gather_speed_bps', '')::int, 0);
      v_gather_rate := (8.0 + (v_target.level::numeric * 4.0)) * (1.0 + v_gather_spd_bps::numeric / 10000.0);
      v_gather_secs := GREATEST(15, LEAST(1800, CEIL(v_gather_cap::numeric / GREATEST(1.0, v_gather_rate))::int));
      v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
      v_return_secs := GREATEST(5, LEAST(600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));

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

    -- Fetch defender research upfront so Art of War debuffs can reduce attacker stats
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;
    ELSIF v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.occupying_user_id) ELSE '{}'::jsonb END;
    ELSE
      v_def_sci := '{}'::jsonb;
    END IF;

    -- Compute attacker 5-stat totals (with attacker buffs minus defender's Art of War debuffs)
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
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

      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0)::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (v_st.power::numeric * v_cnt);

      DECLARE
        v_a_atk_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_attack_bps'), '')::int, 0);
        v_a_def_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_defense_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
        v_a_vit_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
        v_a_spd_bps int := COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_speed_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0);
        v_a_eva_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_evasion_bps'), '')::int, 0)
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
      ), 'guards') INTO v_def_dominant_type;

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
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_attack_bps'), '')::int, 0);
          v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_defense_bps'), '')::int, 0);
          v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                        - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                        + COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0)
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

      v_traps_triggered := v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps;
      v_trap_power :=
        ((v_def_defense.legal_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_legal_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.media_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_media_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.financial_traps * 18)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_financial_traps_bps', '')::int, 0)::numeric / 10000.0))
        + ((v_def_defense.wall_level * 95)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_wall_hp_bps', '')::int, 0)::numeric / 10000.0));

      IF v_att_sent > 0 AND v_att_siege_share > 0 THEN
        v_trap_power := v_trap_power * GREATEST(0.45, 1.0 - LEAST(0.55, (v_att_siege_share / v_att_sent::numeric) * 0.35));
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
        (v_def_defense.legal_traps - FLOOR(v_def_defense.legal_traps * 0.8)::int)
        + (v_def_defense.media_traps - FLOOR(v_def_defense.media_traps * 0.8)::int)
        + (v_def_defense.financial_traps - FLOOR(v_def_defense.financial_traps * 0.8)::int);

      UPDATE public.player_city_defenses
      SET legal_traps = FLOOR(legal_traps * 0.8)::int,
          media_traps = FLOOR(media_traps * 0.8)::int,
          financial_traps = FLOOR(financial_traps * 0.8)::int,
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
        v_cls_idx := CASE v_def_stack.unit_type WHEN 'guards' THEN 1 WHEN 'hackers' THEN 2 WHEN 'media' THEN 3 ELSE 4 END;
        DECLARE
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0);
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

          v_def_squads := v_def_squads || jsonb_build_array(
            jsonb_build_object('unit_type', v_def_stack.unit_type, 'tier', v_def_stack.tier, 'sent', v_def_stack.ready_count, 'survived', v_surv_d, 'wounded', v_wounded_add, 'dead', v_dead_d, 'kills', 0)
          );
        END;
      END LOOP;

    -- Case 2: Occupied Resource Tile PvP Field Raid
    ELSIF v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      SELECT * INTO v_occ_march
      FROM public.world_marches
      WHERE id = v_target.occupying_march_id AND status = 'gathering'
      FOR UPDATE;

      IF FOUND THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_occ_march.owner_user_id OR p.user_id = v_occ_march.owner_user_id LIMIT 1;

        FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
        LOOP
          v_ut := v_entry->>'unit_type';
          v_tier := (v_entry->>'tier')::int;
          v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
          IF v_cnt <= 0 THEN CONTINUE; END IF;
          SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
          v_def_sent := v_def_sent + v_cnt;
          IF v_cnt > v_def_max_cnt THEN v_def_max_cnt := v_cnt; v_def_dominant_type := v_ut; END IF;
          v_def_power := v_def_power + (v_st.power::numeric * v_cnt);

          DECLARE
            v_da_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_attack_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0);
            v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_defense_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
            v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
            v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_speed_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
            v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_evasion_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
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

        -- Apply casualties to occupying defender's march
        v_def_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
        SELECT COALESCE(ROUND((100 + COALESCE(d.emergency_center_level, 1) * 120)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int, 220)
        INTO v_def_hosp_cap FROM public.player_city_defenses d WHERE d.user_id = v_occ_march.owner_user_id;
        v_def_hosp_cap := COALESCE(v_def_hosp_cap, 220);
        SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_def_hosp_used FROM public.player_units WHERE user_id = v_occ_march.owner_user_id;

        v_def_surviving := '[]'::jsonb;
        FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
        LOOP
          v_ut := v_entry->>'unit_type';
          v_tier := (v_entry->>'tier')::int;
          v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
          IF v_cnt <= 0 THEN CONTINUE; END IF;
          SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
          v_cls_idx := CASE v_ut WHEN 'guards' THEN 1 WHEN 'hackers' THEN 2 WHEN 'media' THEN 3 ELSE 4 END;

          DECLARE
            v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0);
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

            v_def_squads := v_def_squads || jsonb_build_array(
              jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_surv_d, 'wounded', v_w, 'dead', v_d, 'kills', 0)
            );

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
              occupying_march_id = NULL,
              occupying_user_id = NULL,
              occupying_owner_name = NULL,
              occupying_alliance_tag = NULL,
              occupying_ends_at = NULL,
              updated_at = v_now
          WHERE x = v_target.x AND y = v_target.y;

          v_return_secs := GREATEST(5, LEAST(600, ROUND((GREATEST(1.0, sqrt(power(v_occ_march.target_x - v_occ_march.origin_x, 2) + power(v_occ_march.target_y - v_occ_march.origin_y, 2))) * 7) / (1.0 + ((COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'sup_return_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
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
          -- Defender held the node
          IF v_def_survived > 0 THEN
            UPDATE public.world_marches SET units = v_def_surviving WHERE id = v_occ_march.id;
          ELSE
            UPDATE public.world_map_tiles
            SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
            WHERE x = v_target.x AND y = v_target.y;
            UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
          END IF;
        END IF;
      ELSE
        -- Fallback if occupying march just finished
        v_outcome := 'victory';
        v_att_loss_ratio := 0.0;
        UPDATE public.world_map_tiles
        SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
        WHERE x = v_target.x AND y = v_target.y;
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
      v_first_strike_side := CASE WHEN v_att_avg_spd >= v_def_avg_spd THEN 'attacker' ELSE 'defender' END;
      v_att_volley := (v_att_eff_atk * v_att_atk_vs_def::numeric * (1.0 - v_def_dodge_pct)::numeric);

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

          -- Advance sequential rebel progress & Commander XP
          v_xp_gain := 40 + (v_target.level * 25);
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

          -- Bag Rewards: Speedups, Hero XP Books, Generic Hero Shards (Lv.3+), Crystals (Lv.5+/Lv.15+)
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
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_cls_idx := CASE v_ut WHEN 'guards' THEN 1 WHEN 'hackers' THEN 2 WHEN 'media' THEN 3 ELSE 4 END;

      DECLARE
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0);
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

        v_att_squads := v_att_squads || jsonb_build_array(
          jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_rem, 'wounded', v_w, 'dead', v_d, 'kills', CASE WHEN v_att_sent > 0 THEN ROUND((v_def_wounded + v_def_dead)::numeric * (v_cnt::numeric / v_att_sent::numeric))::int ELSE 0 END)
        );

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
      'all_attack_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', -COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', -COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'guards_attack_bps', COALESCE(NULLIF(v_att_sci->>'guards_attack_bps', '')::int, 0),
      'guards_defense_bps', COALESCE(NULLIF(v_att_sci->>'guards_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_guards_defense_bps', '')::int, 0),
      'guards_vitality_bps', COALESCE(NULLIF(v_att_sci->>'guards_hp_bps', '')::int, 0),
      'hackers_attack_bps', COALESCE(NULLIF(v_att_sci->>'hackers_attack_bps', '')::int, 0),
      'hackers_defense_bps', COALESCE(NULLIF(v_att_sci->>'hackers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_hackers_defense_bps', '')::int, 0),
      'hackers_vitality_bps', COALESCE(NULLIF(v_att_sci->>'hackers_hp_bps', '')::int, 0),
      'media_attack_bps', COALESCE(NULLIF(v_att_sci->>'media_attack_bps', '')::int, 0),
      'media_defense_bps', COALESCE(NULLIF(v_att_sci->>'media_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_media_defense_bps', '')::int, 0),
      'media_vitality_bps', COALESCE(NULLIF(v_att_sci->>'media_hp_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_att_sci->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_att_sci->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_att_sci->>'cargo_hp_bps', '')::int, 0)
    );

    v_def_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'guards_attack_bps', COALESCE(NULLIF(v_def_sci->>'guards_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_guards_attack_bps', '')::int, 0),
      'guards_defense_bps', COALESCE(NULLIF(v_def_sci->>'guards_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_guards_defense_bps', '')::int, 0),
      'guards_vitality_bps', COALESCE(NULLIF(v_def_sci->>'guards_hp_bps', '')::int, 0),
      'hackers_attack_bps', COALESCE(NULLIF(v_def_sci->>'hackers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_hackers_attack_bps', '')::int, 0),
      'hackers_defense_bps', COALESCE(NULLIF(v_def_sci->>'hackers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_hackers_defense_bps', '')::int, 0),
      'hackers_vitality_bps', COALESCE(NULLIF(v_def_sci->>'hackers_hp_bps', '')::int, 0),
      'media_attack_bps', COALESCE(NULLIF(v_def_sci->>'media_attack_bps', '')::int, 0),
      'media_defense_bps', COALESCE(NULLIF(v_def_sci->>'media_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_media_defense_bps', '')::int, 0),
      'media_vitality_bps', COALESCE(NULLIF(v_def_sci->>'media_hp_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_def_sci->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_def_sci->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_def_sci->>'cargo_hp_bps', '')::int, 0)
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

    -- Write Defender report if PvP HQ OR Occupied Resource Node Raid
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

    -- Write Attacker report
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
      v_ut := v_entry->>'unit_type';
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

-- 13. Update get_combat_overview() to include 'gathering' marches & 'max_marches'
CREATE OR REPLACE FUNCTION public.get_combat_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_defense public.player_city_defenses%ROWTYPE;
  v_units jsonb := '[]'::jsonb;
  v_marches jsonb := '[]'::jsonb;
  v_rallies jsonb := '[]'::jsonb;
  v_reports jsonb := '[]'::jsonb;
  v_max_marches int := 2;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.claim_completed_training();
  PERFORM public.claim_completed_healing();
  PERFORM public.resolve_due_marches();
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  v_max_marches := public.compute_player_max_marches(v_user_id);

  SELECT COALESCE(jsonb_agg(to_jsonb(u) ORDER BY u.unit_type, u.tier), '[]'::jsonb)
  INTO v_units
  FROM public.player_units u
  WHERE u.user_id = v_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC), '[]'::jsonb)
  INTO v_marches
  FROM public.world_marches m
  WHERE m.status IN ('marching', 'gathering', 'returning')
     OR (m.owner_user_id = v_user_id AND m.created_at >= v_now - interval '24 hours');

  SELECT COALESCE(jsonb_agg(
    to_jsonb(r) || jsonb_build_object(
      'members', COALESCE((
        SELECT jsonb_agg(to_jsonb(rm) ORDER BY rm.joined_at ASC)
        FROM public.world_rally_members rm
        WHERE rm.rally_id = r.id
      ), '[]'::jsonb)
    )
    ORDER BY r.created_at DESC
  ), '[]'::jsonb)
  INTO v_rallies
  FROM public.world_rallies r
  WHERE r.status IN ('preparing', 'marching');

  SELECT COALESCE(jsonb_agg(to_jsonb(br) ORDER BY br.created_at DESC), '[]'::jsonb)
  INTO v_reports
  FROM (
    SELECT * FROM public.battle_reports
    WHERE user_id = v_user_id AND deleted_at IS NULL
    ORDER BY created_at DESC
    LIMIT 40
  ) br;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', jsonb_set(v_profile, '{hq_level}', to_jsonb(v_effective_hq), true),
    'defense', to_jsonb(v_defense),
    'units', v_units,
    'marches', v_marches,
    'rallies', v_rallies,
    'reports', v_reports,
    'max_marches', v_max_marches
  );
END;
$$;

-- 14. Security Grants
REVOKE ALL ON FUNCTION public.compute_effective_stamina(int, int, timestamptz, timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_effective_stamina(int, int, timestamptz, timestamptz) TO authenticated;

REVOKE ALL ON FUNCTION public.compute_player_max_marches(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_player_max_marches(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.recall_world_march(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recall_world_march(uuid, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_world_march(text, int, int, jsonb, uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.resolve_due_marches() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;

REVOKE ALL ON FUNCTION public.get_combat_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_combat_overview() TO authenticated;

REVOKE ALL ON FUNCTION public.get_player_research_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_research_bonuses(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.start_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.speedup_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.build_defense_traps(text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.build_defense_traps(text, int, uuid) TO authenticated;
