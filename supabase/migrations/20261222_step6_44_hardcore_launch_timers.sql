-- =============================================================================
-- KOM 2.0 / Arab Empire — Step 6.44: Official Launch Hardcore SLG Timers
-- =============================================================================
-- Scales Building Upgrades & Science Research to true Conquerors / SLG launch
-- difficulty (up to 100 days base time at endgame Lv.30 / Lv.10 before VIP,
-- gear, alliance help, and research speed bonuses).
-- Safe to run multiple times (idempotent).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. compute_building_upgrade_quote (5m at Lv.2 -> 100d at Lv.30, +15% HQ/Lab)
-- -----------------------------------------------------------------------------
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
    WHEN 'parent_hq' THEN v_base_cost_seed := 1200;
    WHEN 'kiosk' THEN v_base_cost_seed := 500;
    WHEN 'coffee_cart' THEN v_base_cost_seed := 750;
    WHEN 'farm' THEN v_base_cost_seed := 2400;
    WHEN 'grain_silo' THEN v_base_cost_seed := 600;
    WHEN 'infantry_barracks' THEN v_base_cost_seed := 900;
    WHEN 'snipers_barracks' THEN v_base_cost_seed := 1400;
    WHEN 'cargo_barracks' THEN v_base_cost_seed := 1900;
    WHEN 'war_machines_barracks' THEN v_base_cost_seed := 2600;
    WHEN 'supermarket' THEN v_base_cost_seed := 4800;
    WHEN 'software_company' THEN v_base_cost_seed := 8500;
    WHEN 'shipping_company' THEN v_base_cost_seed := 14000;
    WHEN 'iron_foundry' THEN v_base_cost_seed := 1800;
    WHEN 'research_center' THEN v_base_cost_seed := 3500;
    WHEN 'hr_office' THEN v_base_cost_seed := 4600;
    WHEN 'storage' THEN v_base_cost_seed := 5800;
    WHEN 'oil_extractor' THEN v_base_cost_seed := 4200;
    WHEN 'alliance_hq' THEN v_base_cost_seed := 7200;
    WHEN 'gear_workshop' THEN v_base_cost_seed := 9000;
    WHEN 'import_export' THEN v_base_cost_seed := 18000;
    WHEN 'food_factory' THEN v_base_cost_seed := 22000;
    WHEN 'production_studio' THEN v_base_cost_seed := 28000;
    WHEN 'solar_power' THEN v_base_cost_seed := 6800;
    WHEN 'hospital' THEN v_base_cost_seed := 4800;
    WHEN 'corporate_bank' THEN v_base_cost_seed := 500;
    WHEN 'car_factory' THEN v_base_cost_seed := 85000;
    WHEN 'chip_factory' THEN v_base_cost_seed := 120000;
    WHEN 'petrochemicals' THEN v_base_cost_seed := 155000;
    WHEN 'oil_refinery' THEN v_base_cost_seed := 4200;
    WHEN 'airport' THEN v_base_cost_seed := 260000;
    WHEN 'rocket_factory' THEN v_base_cost_seed := 380000;
    WHEN 'satellites' THEN v_base_cost_seed := 520000;
    WHEN 'space_station' THEN v_base_cost_seed := 750000;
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

  -- Official Launch Hardcore SLG Building Durations:
  -- Lv.2-5:   5m -> 30m
  -- Lv.6-10:  1h -> 8h
  -- Lv.11-15: 14h -> 3d
  -- Lv.16-20: 5d -> 15d
  -- Lv.21-25: 22d -> 50d
  -- Lv.26-30: 60d -> 100d
  IF target_level <= 2 THEN
    base_duration_seconds := 300;
  ELSIF target_level = 3 THEN
    base_duration_seconds := 600;
  ELSIF target_level = 4 THEN
    base_duration_seconds := 1080;
  ELSIF target_level = 5 THEN
    base_duration_seconds := 1800;
  ELSIF target_level <= 10 THEN
    v_t := target_level - 6;
    base_duration_seconds := 3600 + (v_t * 6300);
  ELSIF target_level <= 15 THEN
    v_t := target_level - 11;
    base_duration_seconds := 50400 + (v_t * 52200);
  ELSIF target_level <= 20 THEN
    v_t := target_level - 16;
    base_duration_seconds := 432000 + (v_t * 216000);
  ELSIF target_level <= 25 THEN
    v_t := target_level - 21;
    base_duration_seconds := 1900800 + (v_t * 604800);
  ELSE
    v_t := target_level - 26;
    base_duration_seconds := 5184000 + (v_t * 864000);
  END IF;

  IF v_clean_key IN ('parent_hq', 'research_center') THEN
    base_duration_seconds := ROUND(base_duration_seconds::numeric * 1.15)::int;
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

-- -----------------------------------------------------------------------------
-- 2. start_science_research (Hardcore SLG Research Durations: up to 100 days!)
-- -----------------------------------------------------------------------------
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
  v_buff_res_bps int := 0;
  v_cost_cash bigint := 0;
  v_cost_food bigint := 0;
  v_cost_iron bigint := 0;
  v_cost_oil bigint := 0;
  v_w_food numeric;
  v_w_iron numeric;
  v_w_oil numeric;
  v_unlock_oil boolean := false;
  v_dur_secs int := 180;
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

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF COALESCE(NULLIF(v_profile_json->>'research_boost_ends_at', '')::timestamptz, to_timestamp(0)) > v_now THEN
    v_buff_res_bps := COALESCE(NULLIF(v_profile_json->>'research_boost_bps', '')::int, 0);
  END IF;

  v_sci_bonuses := public.get_player_research_bonuses(v_user_id);
  v_gear_bonuses := public.get_player_combat_gear_bonuses(v_user_id);
  v_res_speed_bps := COALESCE(NULLIF(v_sci_bonuses->>'dev_research_speed_bps', '')::int, 0)
                   + COALESCE(NULLIF(v_gear_bonuses->>'research_speed_bps', '')::int, 0)
                   + GREATEST(0, v_buff_res_bps);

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

  -- Official Launch Hardcore SLG Research Duration (scales up to 100 days = 8,640,000s)
  v_dur_secs := GREATEST(
    180,
    LEAST(
      8640000,
      ROUND(
        (GREATEST(300, v_cfg.base_duration_secs)::numeric
          * 5.5
          * (1.0 + (COALESCE(v_cfg.required_center_level, 1)::numeric * 0.45))
          * POWER(2.15::numeric, v_prog.level))
        / (1.0::numeric + (v_res_speed_bps::numeric / 10000.0::numeric))
      )::int
    )
  );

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

REVOKE ALL ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.compute_building_upgrade_quote(text, int, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.start_science_research(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_science_research(text, text) TO authenticated;

-- -----------------------------------------------------------------------------
-- 3. _science_build_payload: include live server-computed `next_durations` map
--    so any future server balance tweak updates client UI immediately (no APK!)
-- -----------------------------------------------------------------------------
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
  v_gear jsonb := '{}'::jsonb;
  v_profile jsonb;
  v_buff_res_bps int := 0;
  v_res_speed_bps int := 0;
  v_next_durations jsonb := '{}'::jsonb;
BEGIN
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.tech_key), '[]'::jsonb)
  INTO v_progress
  FROM public.player_science_research r
  WHERE r.user_id = p_user_id;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  IF COALESCE(NULLIF(v_profile->>'research_boost_ends_at', '')::timestamptz, to_timestamp(0)) > p_now THEN
    v_buff_res_bps := COALESCE(NULLIF(v_profile->>'research_boost_bps', '')::int, 0);
  END IF;

  IF to_regprocedure('public.get_player_combat_gear_bonuses(uuid)') IS NOT NULL THEN
    v_gear := public.get_player_combat_gear_bonuses(p_user_id);
  END IF;

  v_res_speed_bps := COALESCE(NULLIF(v_bonuses->>'dev_research_speed_bps', '')::int, 0)
                   + COALESCE(NULLIF(v_gear->>'research_speed_bps', '')::int, 0)
                   + GREATEST(0, v_buff_res_bps);

  SELECT COALESCE(
    jsonb_object_agg(
      c.tech_key,
      CASE
        WHEN COALESCE(r.level, 0) >= c.max_level THEN 0
        ELSE GREATEST(
          180,
          LEAST(
            8640000,
            ROUND(
              (GREATEST(300, c.base_duration_secs)::numeric
                * 5.5
                * (1.0 + (COALESCE(c.required_center_level, 1)::numeric * 0.45))
                * POWER(2.15::numeric, COALESCE(r.level, 0)))
              / (1.0::numeric + (v_res_speed_bps::numeric / 10000.0::numeric))
            )::int
          )
        )
      END
    ),
    '{}'::jsonb
  )
  INTO v_next_durations
  FROM public.science_tech_configs c
  LEFT JOIN public.player_science_research r
    ON r.user_id = p_user_id AND r.tech_key = c.tech_key
  WHERE c.enabled = true;

  RETURN jsonb_build_object(
    'success', true,
    'server_now_utc', p_now,
    'research_center_level', GREATEST(0, v_center_lvl),
    'progress', v_progress,
    'bonuses', v_bonuses,
    'next_durations', v_next_durations,
    'profile', v_profile
  );
END;
$$;
