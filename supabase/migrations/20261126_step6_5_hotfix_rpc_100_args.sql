-- =============================================================================
-- KOM 2.0 Hotfix Step 6.5: Fix PostgreSQL 100-Argument Limit in Science Bonuses
-- Purpose: Splits the 67-key (134-arg) jsonb_build_object inside
--          public.get_player_research_bonuses(uuid) into two concatenated
--          jsonb_build_object calls (<= 70 args each), eliminating:
--          "cannot pass more than 100 arguments to a function"
--          on Combat & Defense (get_combat_overview) and Science Hub.
-- =============================================================================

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

REVOKE ALL ON FUNCTION public.get_player_research_bonuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_player_research_bonuses(uuid) TO authenticated;
