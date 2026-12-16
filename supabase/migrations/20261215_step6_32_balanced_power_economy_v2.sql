-- =============================================================================
-- KOM 2 - Step 6.32: Unified Balanced Power Economy (Option A)
-- =============================================================================
-- Mirrors Flutter/Dart UI formulas 1-to-1 across ALL 6 power sources:
--   1. Buildings (~22M maxed Lv.30 city): HQ Lv.30 = 3,639,660 | RC Lv.30 = 4,185,610
--   2. Science (~37M maxed 69 nodes): exponential via compute_science_total_power
--   3. Troops (T1..T10 exponential): Inf/WM [2..165], Snipers [2..170], Cargo [2..132]
--   4. Heroes (~16M for 16 maxed Lv.60 5*): (level * 12500) + (stars * 50000) = 1M each
--   5. Gear + Crystals (~14M maxed active set): level * 28000 + crystal curve [0..225K]
--   6. Traps (25 power each -> 100K traps = 2.5M)
-- =============================================================================

-- 1. Balanced Building Power Curve (2x Step 6.24 -> ~22M maxed city)
CREATE OR REPLACE FUNCTION public.compute_building_power(
  p_building_key text,
  p_level int
)
RETURNS bigint
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_lvl int := GREATEST(0, LEAST(30, COALESCE(p_level, 0)));
  v_clean text := lower(trim(COALESCE(p_building_key, '')));
  v_hq_table bigint[] := ARRAY[
    400, 1040, 2100, 3700, 6200,
    9900, 15200, 22800, 33600, 48400,
    67600, 92400, 123800, 163000, 211600,
    271200, 316000, 360000, 396000, 424000,
    451680, 580260, 733620, 911760, 1131760,
    1393620, 1697340, 2042920, 2510360, 3639660
  ];
  v_res_table bigint[] := ARRAY[
    460, 1200, 2420, 4260, 7120,
    11400, 17500, 26200, 38600, 55600,
    77800, 106200, 142400, 187400, 243400,
    311800, 363400, 414000, 455400, 487600,
    519440, 667300, 843670, 1048530, 1301530,
    1602670, 1951950, 2349360, 2886920, 4185610
  ];
  v_base bigint;
BEGIN
  IF v_lvl <= 0 THEN
    RETURN 0;
  END IF;

  IF v_clean = 'research_center' THEN
    RETURN v_res_table[v_lvl];
  END IF;

  v_base := v_hq_table[v_lvl];

  IF v_clean = 'parent_hq' THEN
    RETURN v_base;
  ELSIF v_clean IN (
    'infantry_barracks', 'snipers_barracks', 'war_machines_barracks', 'cargo_barracks',
    'hospital', 'corporate_bank', 'gear_workshop', 'alliance_hq'
  ) THEN
    RETURN ROUND(v_base::numeric * 0.75)::bigint;
  ELSE
    RETURN ROUND(v_base::numeric * 0.55)::bigint;
  END IF;
END;
$$;

-- 2. Balanced Gear & Crystal Power Functions
CREATE OR REPLACE FUNCTION public.compute_gear_item_power(p_level int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE WHEN COALESCE(p_level, 0) <= 0 THEN 0::bigint ELSE (p_level::bigint * 28000) END;
$$;

CREATE OR REPLACE FUNCTION public.compute_crystal_socket_power(p_socket_level int)
RETURNS bigint
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_lvl int := GREATEST(0, LEAST(6, COALESCE(p_socket_level, 0)));
  v_curve bigint[] := ARRAY[6000, 15000, 32000, 65000, 125000, 225000];
BEGIN
  IF v_lvl <= 0 THEN
    RETURN 0;
  END IF;
  RETURN v_curve[v_lvl];
END;
$$;

-- Sync stored player_gear.power_bonus column for all existing gear rows
DO $$
BEGIN
  IF to_regclass('public.player_gear') IS NOT NULL THEN
    UPDATE public.player_gear
    SET power_bonus = public.compute_gear_item_power(level)::int;
  END IF;
END;
$$;

-- Update get_player_gear_bonuses to use balanced Gear + Crystal socket power
CREATE OR REPLACE FUNCTION public.get_player_gear_bonuses(p_user_id uuid)
RETURNS TABLE (
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  profit_bonus_bps int,
  total_gear_power int
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_active text := 'dev';
BEGIN
  SELECT COALESCE(p.active_gear_loadout, 'dev') INTO v_active
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;
  v_active := COALESCE(v_active, 'dev');

  RETURN QUERY
  SELECT
    COALESCE(SUM(CASE WHEN v_active = 'dev' THEN g.build_speed_bonus_bps ELSE 0 END), 0)::int AS build_speed_bonus_bps,
    LEAST(5000, COALESCE(SUM(CASE WHEN v_active = 'dev' THEN g.cost_reduction_bps ELSE 0 END), 0))::int AS cost_reduction_bps,
    COALESCE(SUM(CASE WHEN v_active = 'dev' THEN g.profit_bonus_bps ELSE 0 END), 0)::int AS profit_bonus_bps,
    COALESCE(SUM(
      public.compute_gear_item_power(g.level)
      + public.compute_crystal_socket_power(g.socket_red_level)
      + public.compute_crystal_socket_power(g.socket_blue_level)
      + public.compute_crystal_socket_power(g.socket_green_level)
      + public.compute_crystal_socket_power(g.socket_purple_level)
    ), 0)::int AS total_gear_power
  FROM public.player_gear g
  WHERE g.user_id = p_user_id
    AND g.loadout_type = v_active
    AND g.is_equipped = true;
END;
$$;

-- 3. Balanced Exponential Troop Power (T1..T10) matching CombatCatalog 1-to-1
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
  v_inf_power int[] := ARRAY[2, 4, 8, 14, 24, 38, 58, 85, 120, 165];
  v_snp_power int[] := ARRAY[2, 4, 8, 15, 25, 40, 60, 88, 125, 170];
  v_crg_power int[] := ARRAY[2, 3, 6, 11, 19, 30, 46, 68, 96, 132];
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
      power := v_inf_power[v_tier];
      train_cash_cost := ROUND(90 * v_cost_mult)::int;
      train_seconds := 6 + v_tier * 4;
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
      power := v_snp_power[v_tier];
      train_cash_cost := ROUND(110 * v_cost_mult)::int;
      train_seconds := 7 + v_tier * 4;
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
      power := v_inf_power[v_tier];
      train_cash_cost := ROUND(100 * v_cost_mult)::int;
      train_seconds := 6 + v_tier * 4;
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
      power := v_crg_power[v_tier];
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

-- 4. Unified recalculate_player_power_score (Option A Balanced Economy)
CREATE OR REPLACE FUNCTION public.recalculate_player_power_score(p_user_id uuid)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_gear_power bigint := 0;
  v_building_power bigint := 0;
  v_troop_power bigint := 0;
  v_traps_power bigint := 0;
  v_farm_power bigint := 0;
  v_trade_power bigint := 0;
  v_airport_power bigint := 0;
  v_space_power bigint := 0;
  v_science_tree_power bigint := 0;
  v_heroes_power bigint := 0;
  v_total_power bigint := 0;
BEGIN
  IF to_regprocedure('public.get_player_gear_bonuses(uuid)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(total_gear_power, 0)::bigint INTO v_gear_power
      FROM public.get_player_gear_bonuses(p_user_id);
    EXCEPTION WHEN OTHERS THEN
      v_gear_power := 0;
    END;
  END IF;

  SELECT COALESCE(SUM(public.compute_building_power(b.building_key, b.level)), 0)::bigint
  INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = p_user_id;

  IF to_regclass('public.player_units') IS NOT NULL
     AND to_regprocedure('public.compute_unit_tier_stats(text,int)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(
        SUM((u.ready_count + u.sheltered_count + u.marching_count)::bigint * st.power::bigint),
        0
      )::bigint
      INTO v_troop_power
      FROM public.player_units u
      CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
      WHERE u.user_id = p_user_id;
    EXCEPTION WHEN OTHERS THEN
      v_troop_power := 0;
    END;
  END IF;

  IF to_regclass('public.player_city_defenses') IS NOT NULL THEN
    SELECT COALESCE(
      (d.anti_armor_traps + d.anti_sniper_traps + d.anti_infantry_traps)::bigint * 25,
      0
    )::bigint
    INTO v_traps_power
    FROM public.player_city_defenses d
    WHERE d.user_id = p_user_id
    LIMIT 1;
    v_traps_power := COALESCE(v_traps_power, 0);
  END IF;

  IF to_regclass('public.player_farms') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN f.license_active THEN
        f.reputation
        + ((f.land_level - 1) * 2500)
        + ((f.irrigation_level - 1) * 2000)
        + ((f.fertilizer_level - 1) * 2000)
        + ((f.silo_level - 1) * 2000)
        + (f.workers_count * 1200)
        + (f.cows_count * 800)
        + (f.hens_count * 500)
      ELSE 0 END,
      0
    )::bigint
    INTO v_farm_power
    FROM public.player_farms f
    WHERE f.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_trade_companies') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN c.license_active THEN
        c.trade_reputation + ((c.warehouse_capacity - 10) * 300)
      ELSE 0 END,
      0
    )::bigint
    INTO v_trade_power
    FROM public.player_trade_companies c
    WHERE c.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_airports') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN a.license_active THEN
        a.aviation_xp
        + ((a.runway_level - 1) * 3500)
        + ((a.terminal_level - 1) * 3000)
        + ((a.hangar_level - 1) * 3000)
        + (a.duty_free_level * 2500)
      ELSE 0 END,
      0
    )::bigint
    INTO v_airport_power
    FROM public.player_airports a
    WHERE a.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_space_agencies') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN sp.license_active THEN
        sp.space_reputation
        + ((sp.launch_pad_level - 1) * 4500)
        + ((sp.control_center_level - 1) * 4000)
      ELSE 0 END,
      0
    )::bigint
    INTO v_space_power
    FROM public.player_space_agencies sp
    WHERE sp.user_id = p_user_id;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(
        NULLIF(public.get_player_research_bonuses(p_user_id)->>'research_power', '')::bigint,
        NULLIF(public.get_player_research_bonuses(p_user_id)->>'total_science_power', '')::bigint,
        0
      )
      INTO v_science_tree_power;
    EXCEPTION WHEN OTHERS THEN
      v_science_tree_power := 0;
    END;
  END IF;

  -- Balanced Hero Power: (level * 12500) + (stars * 50000) -> Lv.60 5* = 1,000,000
  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    SELECT COALESCE(
      SUM(CASE WHEN h.is_unlocked THEN (h.level::bigint * 12500) + (h.stars::bigint * 50000) ELSE 0 END),
      0
    )::bigint
    INTO v_heroes_power
    FROM public.player_heroes h
    WHERE h.user_id = p_user_id;
  END IF;

  v_total_power := GREATEST(
    1000,
    v_gear_power + v_building_power + v_troop_power + v_traps_power
    + v_farm_power + v_trade_power + v_airport_power + v_space_power
    + v_science_tree_power + v_heroes_power
  );

  UPDATE public.player_profiles
  SET power_score = v_total_power,
      updated_at = timezone('utc', now())
  WHERE id = p_user_id OR user_id = p_user_id;

  IF to_regclass('public.alliance_members') IS NOT NULL THEN
    UPDATE public.alliance_members
    SET power_score = v_total_power
    WHERE user_id = p_user_id;
  END IF;

  RETURN v_total_power;
END;
$$;

-- 5. Sync get_commander_city_details() 1-to-1 with recalculate_player_power_score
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

  PERFORM public.recalculate_player_power_score(v_user_id);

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

  SELECT COALESCE(SUM(public.compute_building_power(b.building_key, b.level)), 0)::bigint
  INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id;

  IF to_regclass('public.player_units') IS NOT NULL THEN
    SELECT
      COALESCE(SUM(u.ready_count + u.sheltered_count), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'infantry' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'snipers' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'war_machines' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(CASE WHEN u.unit_type = 'cargo' THEN u.ready_count + u.sheltered_count ELSE 0 END), 0)::bigint,
      COALESCE(SUM(u.marching_count), 0)::bigint,
      COALESCE(SUM(u.wounded_count), 0)::bigint,
      COALESCE(SUM((u.ready_count + u.sheltered_count + u.marching_count)::bigint * st.power::bigint), 0)::bigint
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
      COALESCE(SUM((h.level::bigint * 12500) + (h.stars::bigint * 50000)), 0)::bigint,
      COALESCE(MAX((h.level::bigint * 12500) + (h.stars::bigint * 50000)), 0)::bigint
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
  )::bigint * 25;

  v_commander_power := COALESCE(NULLIF(v_profile->>'commander_level', '')::bigint, 1) * 2500
                     + COALESCE(NULLIF(v_profile->>'vip_level', '')::bigint, 1) * 1500;

  v_total_power := GREATEST(
    COALESCE(NULLIF(v_profile->>'power_score', '')::bigint, 0),
    v_gear_power + v_building_power + v_troop_power + v_traps_power + v_heroes_power + v_science_power
  );
  v_mega_power := GREATEST(
    0,
    v_total_power - v_gear_power - v_building_power - v_troop_power - v_traps_power - v_heroes_power - v_science_power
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

-- 6. Recalculate power_score for ALL existing players & alliance rosters
DO $$
DECLARE
  v_uid uuid;
BEGIN
  FOR v_uid IN SELECT id FROM public.player_profiles
  LOOP
    PERFORM public.recalculate_player_power_score(v_uid);
  END LOOP;
END;
$$;
