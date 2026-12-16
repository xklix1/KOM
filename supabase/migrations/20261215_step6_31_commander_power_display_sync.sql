-- =============================================================================
-- KOM 2 - Step 6.31: Sync Building & Exponential Research Power Across Server & UI
-- =============================================================================
-- 1. Adds public.compute_science_level_power / public.compute_science_total_power
--    mirroring Dart ScienceCalculator.powerForSingleLevel / totalPowerForNode 1-to-1.
-- 2. Updates public.get_player_research_bonuses() to use exponential science power,
--    return BOTH 'research_power' and 'total_science_power', and wire mil_batch_training.
-- 3. Updates public.get_commander_city_details() so "معلومات الأمير والمدينة" matches
--    recalculate_player_power_score() 1-to-1 (Buildings, Science, Heroes).
-- 4. Recalculates power_score for all existing players.
-- =============================================================================

CREATE OR REPLACE FUNCTION public.compute_science_level_power(
  p_power_per_level int,
  p_tier_row int,
  p_level int
)
RETURNS bigint
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_lvl int := GREATEST(0, COALESCE(p_level, 0));
  v_tier int := GREATEST(1, COALESCE(p_tier_row, 1));
  v_base numeric := GREATEST(100, COALESCE(p_power_per_level, 250))::numeric;
  v_tier_factor numeric;
  v_level_factor numeric;
BEGIN
  IF v_lvl <= 0 THEN
    RETURN 0;
  END IF;
  v_tier_factor := 1.0 + (v_tier - 1)::numeric * 0.45;
  v_level_factor := POWER(1.42::numeric, (v_lvl - 1)::numeric);
  RETURN ROUND(v_base * v_tier_factor * v_level_factor * 12.0)::bigint;
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_science_total_power(
  p_power_per_level int,
  p_tier_row int,
  p_level int
)
RETURNS bigint
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_lvl int := GREATEST(0, LEAST(20, COALESCE(p_level, 0)));
  v_sum bigint := 0;
  v_i int;
BEGIN
  FOR v_i IN 1..v_lvl LOOP
    v_sum := v_sum + public.compute_science_level_power(p_power_per_level, p_tier_row, v_i);
  END LOOP;
  RETURN v_sum;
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
  v_batch_train_cap int := 0;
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

  v_power bigint := 0;
  v_row record;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.player_science_research') IS NULL THEN
    RETURN jsonb_build_object('total_science_power', 0, 'research_power', 0, 'mil_extra_marches', 0);
  END IF;

  FOR v_row IN
    SELECT r.tech_key, r.level, c.bonus_bps_per_level, c.power_per_level, c.tier_row
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id AND r.level > 0
  LOOP
    v_power := v_power + public.compute_science_total_power(v_row.power_per_level, v_row.tier_row, v_row.level);
    CASE public._normalize_science_tech_key(v_row.tech_key)
      WHEN 'mil_combat_doctrine' THEN v_doctrine := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_leadership_1' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_2' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_3' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_batch_training' THEN v_batch_train_cap := v_row.level * v_row.bonus_bps_per_level;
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
    'mil_batch_training_cap', v_batch_train_cap,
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
    'total_science_power', v_power,
    'research_power', v_power
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_commander_city_details()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_alliance_name text;
  v_alliance_tag text;
  v_alliance_role text;
  v_gear_power bigint := 0;
  v_building_power bigint := 0;
  v_troop_power bigint := 0;
  v_heroes_power bigint := 0;
  v_science_power bigint := 0;
  v_traps_power bigint := 0;
  v_mega_power bigint := 0;
  v_commander_power bigint := 0;
  v_total_power bigint := 0;
  v_troops_in_citadel bigint := 0;
  v_infantry_cnt bigint := 0;
  v_snipers_cnt bigint := 0;
  v_war_machines_cnt bigint := 0;
  v_cargo_cnt bigint := 0;
  v_marching_cnt bigint := 0;
  v_wounded_cnt bigint := 0;
  v_kills_total bigint := 0;
  v_wins_count int := 0;
  v_spy_count int := 0;
  v_losses_total bigint := 0;
  v_healed_total bigint := 0;
  v_strongest_hero_power bigint := 0;
  v_strongest_squad_power bigint := 0;
  v_defense public.player_city_defenses%ROWTYPE;
  v_sci jsonb := '{}'::jsonb;
  v_gear jsonb := '{}'::jsonb;
  v_garrison_hero jsonb := '{}'::jsonb;
  v_max_marches int := 2;
  v_max_heroes int := 2;
  v_food_upkeep bigint := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    PERFORM public.recalculate_player_power_score(v_user_id);
  END IF;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  IF NULLIF(v_profile->>'alliance_id', '') IS NOT NULL
     AND to_regclass('public.alliances') IS NOT NULL THEN
    SELECT a.name, a.tag INTO v_alliance_name, v_alliance_tag
    FROM public.alliances a
    WHERE a.id = (v_profile->>'alliance_id')::uuid
    LIMIT 1;
  END IF;

  IF to_regclass('public.alliance_members') IS NOT NULL THEN
    SELECT m.role INTO v_alliance_role
    FROM public.alliance_members m
    WHERE m.user_id = v_user_id
    LIMIT 1;
  END IF;

  IF to_regprocedure('public.get_player_gear_bonuses(uuid)') IS NOT NULL THEN
    SELECT COALESCE(total_gear_power, 0)::bigint INTO v_gear_power
    FROM public.get_player_gear_bonuses(v_user_id);
  END IF;

  IF to_regprocedure('public.compute_building_power(text,integer)') IS NOT NULL THEN
    SELECT COALESCE(SUM(public.compute_building_power(b.building_key, b.level)), 0)::bigint
    INTO v_building_power
    FROM public.player_buildings b
    WHERE b.user_id = v_user_id;
  ELSE
    SELECT COALESCE(SUM(b.level * 100), 0)::bigint INTO v_building_power
    FROM public.player_buildings b
    WHERE b.user_id = v_user_id;
  END IF;

  IF to_regclass('public.player_units') IS NOT NULL THEN
    SELECT
      COALESCE(SUM(u.ready_count + u.sheltered_count), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'infantry' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'snipers' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'war_machines' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'cargo' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(u.marching_count), 0)::bigint,
      COALESCE(SUM(u.wounded_count), 0)::bigint,
      COALESCE(SUM((u.ready_count + u.sheltered_count + u.marching_count) * st.power), 0)::bigint
    INTO
      v_troops_in_citadel,
      v_infantry_cnt, v_snipers_cnt, v_war_machines_cnt, v_cargo_cnt,
      v_marching_cnt, v_wounded_cnt, v_troop_power
    FROM public.player_units u
    CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
    WHERE u.user_id = v_user_id;
  END IF;

  v_food_upkeep := GREATEST(0, ROUND(v_troops_in_citadel * 1.2)::bigint);

  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    SELECT
      COALESCE(SUM((h.level::bigint * 4500) + (h.stars::bigint * 12000)), 0)::bigint,
      COALESCE(MAX((h.level::bigint * 4500) + (h.stars::bigint * 12000)), 0)::bigint
    INTO v_heroes_power, v_strongest_hero_power
    FROM public.player_heroes h
    WHERE h.user_id = v_user_id AND h.is_unlocked = true;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_science_power := COALESCE(
      NULLIF(v_sci->>'research_power', '')::bigint,
      NULLIF(v_sci->>'total_science_power', '')::bigint,
      0
    );
  END IF;

  v_defense := public.ensure_defense_row(v_user_id);
  v_traps_power := COALESCE(
    v_defense.anti_armor_traps + v_defense.anti_sniper_traps + v_defense.anti_infantry_traps,
    0
  )::bigint * 18;

  v_commander_power := COALESCE(NULLIF(v_profile->>'commander_level', '')::bigint, 1) * 2500
                     + COALESCE(NULLIF(v_profile->>'vip_level', '')::bigint, 1) * 1500;

  v_total_power := GREATEST(
    COALESCE(NULLIF(v_profile->>'power_score', '')::bigint, 0),
    v_gear_power + v_building_power + v_troop_power + v_heroes_power + v_science_power
  );
  v_mega_power := GREATEST(
    0,
    v_total_power - v_gear_power - v_building_power - v_troop_power - v_heroes_power - v_science_power
  );
  v_strongest_squad_power := v_troop_power + v_strongest_hero_power;

  IF to_regclass('public.battle_reports') IS NOT NULL THEN
    SELECT
      COALESCE(SUM(
        CASE WHEN br.report_type = 'defense'
          THEN COALESCE(NULLIF(br.details->'defender_totals'->>'kills', '')::bigint, 0)
          ELSE COALESCE(NULLIF(br.details->'attacker_totals'->>'kills', '')::bigint, 0)
        END
      ), 0)::bigint,
      COUNT(*) FILTER (WHERE br.outcome = 'victory')::int,
      COUNT(*) FILTER (WHERE br.report_type = 'spy')::int,
      COALESCE(SUM(
        CASE WHEN br.report_type = 'defense'
          THEN COALESCE(br.defender_losses, 0)
          ELSE COALESCE(br.attacker_losses, 0)
        END
      ), 0)::bigint
    INTO v_kills_total, v_wins_count, v_spy_count, v_losses_total
    FROM public.battle_reports br
    WHERE br.user_id = v_user_id AND br.deleted_at IS NULL;
  END IF;

  IF to_regprocedure('public.get_player_combat_gear_bonuses(uuid)') IS NOT NULL THEN
    v_gear := public.get_player_combat_gear_bonuses(v_user_id);
  END IF;
  IF to_regprocedure('public.compute_heroes_combat_bonuses(uuid,jsonb,boolean)') IS NOT NULL THEN
    v_garrison_hero := public.compute_heroes_combat_bonuses(v_user_id, NULL, true);
  END IF;
  IF to_regprocedure('public.compute_player_max_marches(uuid)') IS NOT NULL THEN
    v_max_marches := public.compute_player_max_marches(v_user_id);
  END IF;
  IF to_regprocedure('public.compute_player_max_march_heroes(uuid)') IS NOT NULL THEN
    v_max_heroes := public.compute_player_max_march_heroes(v_user_id);
  END IF;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', v_profile,
    'alliance', jsonb_build_object(
      'name', v_alliance_name,
      'tag', v_alliance_tag,
      'role', v_alliance_role
    ),
    'troops', jsonb_build_object(
      'total_in_citadel', v_troops_in_citadel,
      'infantry', v_infantry_cnt,
      'snipers', v_snipers_cnt,
      'war_machines', v_war_machines_cnt,
      'cargo', v_cargo_cnt,
      'marching', v_marching_cnt,
      'wounded', v_wounded_cnt
    ),
    'power_breakdown', jsonb_build_object(
      'total_power', v_total_power,
      'commander_power', v_commander_power,
      'heroes_power', v_heroes_power,
      'troops_power', v_troop_power,
      'buildings_power', v_building_power,
      'science_power', v_science_power,
      'traps_power', v_traps_power,
      'gear_power', v_gear_power,
      'mega_power', v_mega_power
    ),
    'battle_record', jsonb_build_object(
      'kills_total', v_kills_total,
      'wins_count', v_wins_count,
      'spy_count', v_spy_count,
      'losses_total', v_losses_total,
      'healed_total', v_healed_total,
      'strongest_hero_power', v_strongest_hero_power,
      'strongest_squad_power', v_strongest_squad_power
    ),
    'combat_bonuses', jsonb_build_object(
      'research', v_sci,
      'gear', v_gear,
      'garrison_heroes', v_garrison_hero,
      'max_marches', v_max_marches,
      'max_march_heroes', v_max_heroes,
      'food_upkeep_per_hour', v_food_upkeep
    )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_commander_city_details() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_commander_city_details() TO authenticated;

-- Recalculate power_score for all existing players with exponential Science Power included
DO $$
DECLARE
  v_uid uuid;
BEGIN
  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    FOR v_uid IN SELECT id FROM public.player_profiles
    LOOP
      PERFORM public.recalculate_player_power_score(v_uid);
    END LOOP;
  END IF;
END;
$$;
