-- =============================================================================
-- KOM 2 - Step 6.39: Training/Healing Speedup Sync & Bag Target Support
-- =============================================================================
-- 1. Updates speedup_activity_with_items so completing troop training or
--    hospital healing immediately recalculates player power score and returns
--    new_ends_at, with explicit GRANT EXECUTE to authenticated.
-- 2. Updates use_bag_item so speedup items used from the Bag also support
--    target_type = 'training' and target_type = 'healing' (in addition to
--    'building' and 'science').
-- =============================================================================

CREATE OR REPLACE FUNCTION public.speedup_activity_with_items(
  p_target_type text,
  p_target_key text,
  p_item_key text,
  p_quantity int DEFAULT 1
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_qty int := GREATEST(1, LEAST(999, COALESCE(p_quantity, 1)));
  v_clean_type text := lower(trim(COALESCE(p_target_type, '')));
  v_clean_item text := lower(trim(COALESCE(p_item_key, '')));
  v_clean_key text := trim(COALESCE(p_target_key, ''));
  v_owned int := 0;
  v_sec_per_item int := 0;
  v_total_sec int := 0;
  v_new_ends timestamptz;
  v_bldg public.player_buildings%ROWTYPE;
  v_sci public.player_science_research%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  v_sec_per_item := CASE v_clean_item
    WHEN 'speedup_5m'  THEN 300
    WHEN 'speedup_15m' THEN 900
    WHEN 'speedup_60m' THEN 3600
    WHEN 'speedup_3h'  THEN 10800
    WHEN 'speedup_8h'  THEN 28800
    ELSE 0
  END;

  IF v_sec_per_item <= 0 THEN
    RAISE EXCEPTION 'Invalid speedup item: %', v_clean_item;
  END IF;

  SELECT quantity INTO v_owned
  FROM public.player_bag_items
  WHERE user_id = v_user_id AND item_key = v_clean_item
  FOR UPDATE;

  IF NOT FOUND OR v_owned < v_qty THEN
    RAISE EXCEPTION 'Insufficient speedup items (% owned, % requested)', COALESCE(v_owned, 0), v_qty;
  END IF;

  v_total_sec := v_sec_per_item * v_qty;

  IF v_clean_type = 'building' THEN
    SELECT * INTO v_bldg
    FROM public.player_buildings
    WHERE (user_id = v_user_id OR player_id = v_user_id)
      AND upgrade_ends_at IS NOT NULL
      AND upgrade_ends_at > v_now
      AND (v_clean_key = '' OR building_key = v_clean_key OR id::text = v_clean_key)
    ORDER BY upgrade_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active building upgrade found';
    END IF;
    v_new_ends := v_bldg.upgrade_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_buildings
      SET upgrade_ends_at = v_now - interval '1 second',
          updated_at = v_now
      WHERE id = v_bldg.id;
      PERFORM public.complete_building_upgrades();
    ELSE
      UPDATE public.player_buildings
      SET upgrade_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_bldg.id;
    END IF;

  ELSIF v_clean_type IN ('research', 'science') THEN
    SELECT * INTO v_sci
    FROM public.player_science_research
    WHERE user_id = v_user_id
      AND upgrading_ends_at IS NOT NULL
      AND upgrading_ends_at > v_now
      AND (v_clean_key = '' OR tech_key = v_clean_key)
    ORDER BY upgrading_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active research found';
    END IF;
    v_new_ends := v_sci.upgrading_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_science_research
      SET upgrading_ends_at = v_now - interval '1 second',
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci.tech_key;
      IF to_regprocedure('public._science_finalize_due_locked(uuid,timestamptz)') IS NOT NULL THEN
        PERFORM public._science_finalize_due_locked(v_user_id, v_now);
      END IF;
    ELSE
      UPDATE public.player_science_research
      SET upgrading_ends_at = v_new_ends,
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci.tech_key;
    END IF;

  ELSIF v_clean_type = 'training' THEN
    SELECT * INTO v_unit
    FROM public.player_units
    WHERE user_id = v_user_id
      AND training_count > 0
      AND training_ends_at IS NOT NULL
      AND training_ends_at > v_now
      AND (v_clean_key = '' OR unit_type = v_clean_key OR id::text = v_clean_key)
    ORDER BY training_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active troop training found';
    END IF;
    v_new_ends := v_unit.training_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_units
      SET ready_count = ready_count + training_count,
          training_count = 0,
          training_ends_at = NULL,
          updated_at = v_now
      WHERE id = v_unit.id;
      IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
        PERFORM public.recalculate_player_power_score(v_user_id);
      END IF;
    ELSE
      UPDATE public.player_units
      SET training_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_unit.id;
    END IF;

  ELSIF v_clean_type = 'healing' THEN
    SELECT * INTO v_unit
    FROM public.player_units
    WHERE user_id = v_user_id
      AND healing_count > 0
      AND healing_ends_at IS NOT NULL
      AND healing_ends_at > v_now
      AND (v_clean_key = '' OR v_clean_key = 'hospital' OR unit_type = v_clean_key OR id::text = v_clean_key)
    ORDER BY healing_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active hospital healing found';
    END IF;
    v_new_ends := v_unit.healing_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_units
      SET ready_count = ready_count + healing_count,
          healing_count = 0,
          healing_ends_at = NULL,
          updated_at = v_now
      WHERE id = v_unit.id;
      IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
        PERFORM public.recalculate_player_power_score(v_user_id);
      END IF;
    ELSE
      UPDATE public.player_units
      SET healing_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_unit.id;
    END IF;
  ELSE
    RAISE EXCEPTION 'Unsupported speedup target type: %', v_clean_type;
  END IF;

  -- Deduct consumed speedup items
  IF v_owned = v_qty THEN
    DELETE FROM public.player_bag_items
    WHERE user_id = v_user_id AND item_key = v_clean_item;
  ELSE
    UPDATE public.player_bag_items
    SET quantity = quantity - v_qty,
        updated_at = v_now
    WHERE user_id = v_user_id AND item_key = v_clean_item;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'target_type', v_clean_type,
    'item_key', v_clean_item,
    'quantity_used', v_qty,
    'seconds_reduced', v_total_sec,
    'new_ends_at', v_new_ends,
    'completed', (v_new_ends <= v_now)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_activity_with_items(text, text, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_activity_with_items(text, text, text, int) TO authenticated;

-- -----------------------------------------------------------------------------
-- Update use_bag_item to also support target_type = 'training' and 'healing'
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.use_bag_item(
  p_item_key text,
  p_quantity int DEFAULT 1,
  p_target_type text DEFAULT NULL,
  p_target_id uuid DEFAULT NULL,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_key text := lower(trim(COALESCE(p_item_key, '')));
  v_clean_target text := lower(trim(COALESCE(p_target_type, '')));
  v_qty int := GREATEST(1, LEAST(999, COALESCE(p_quantity, 1)));
  v_idem_uuid uuid;
  v_existing jsonb;
  v_cat public.bag_item_catalog%ROWTYPE;
  v_bag public.player_bag_items%ROWTYPE;
  v_profile_json jsonb;
  v_total_val bigint := 0;
  v_new_vip_points bigint := 0;
  v_new_vip_level int := 1;
  v_shield_ends timestamptz;
  v_buff_ends timestamptz;
  v_cur_bps int := 0;
  v_new_bps int := 0;
  v_owner_col text;
  v_bldg_json jsonb;
  v_bldg_id uuid;
  v_new_ends timestamptz;
  v_sci_row public.player_science_research%ROWTYPE;
  v_unit_row public.player_units%ROWTYPE;
  v_effect_summary jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  PERFORM public._grant_welcome_bag_locked(v_user_id);

  SELECT * INTO v_cat FROM public.bag_item_catalog WHERE item_key = v_clean_key;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_BAG_ITEM:Unknown bag item %', v_clean_key;
  END IF;
  IF NOT v_cat.is_usable THEN
    RAISE EXCEPTION 'ITEM_LOCKED_FUTURE:This item unlocks in a later KOM 2.0 milestone';
  END IF;

  SELECT * INTO v_bag
  FROM public.player_bag_items
  WHERE user_id = v_user_id AND item_key = v_clean_key
  FOR UPDATE;

  IF NOT FOUND OR v_bag.quantity < v_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_BAG_ITEM:Not enough % in your bag', v_clean_key;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  v_total_val := v_cat.effect_value * v_qty::bigint;

  IF v_cat.effect_type = 'grant_cash' THEN
    UPDATE public.player_profiles SET cash = cash + v_total_val WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('cash_added', v_total_val);
  ELSIF v_cat.effect_type = 'grant_food' THEN
    UPDATE public.player_profiles SET food = food + v_total_val WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('food_added', v_total_val);
  ELSIF v_cat.effect_type = 'grant_iron' THEN
    UPDATE public.player_profiles SET iron = iron + v_total_val WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('iron_added', v_total_val);
  ELSIF v_cat.effect_type = 'grant_oil' THEN
    UPDATE public.player_profiles SET oil = oil + v_total_val WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('oil_added', v_total_val);
  ELSIF v_cat.effect_type = 'vip_points' THEN
    v_new_vip_points := COALESCE(NULLIF(v_profile_json->>'vip_points', '')::bigint, 0) + v_total_val;
    v_new_vip_level := public.compute_vip_level_for_points(v_new_vip_points);
    UPDATE public.player_profiles
    SET vip_points = v_new_vip_points,
        vip_level = GREATEST(COALESCE(vip_level, 1), v_new_vip_level),
        updated_at = v_now
    WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('vip_points_added', v_total_val, 'vip_level', v_new_vip_level);
  ELSIF v_cat.effect_type = 'peace_shield_hours' THEN
    v_shield_ends := GREATEST(
      COALESCE(NULLIF(v_profile_json->>'shield_ends_at', '')::timestamptz, v_now),
      v_now
    ) + make_interval(hours => v_total_val::int);

    UPDATE public.player_profiles
    SET shield_ends_at = v_shield_ends,
        updated_at = v_now
    WHERE id = v_user_id OR user_id = v_user_id;

    IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
      UPDATE public.world_map_tiles
      SET shield_ends_at = v_shield_ends,
          updated_at = v_now
      WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
    END IF;
    v_effect_summary := jsonb_build_object('shield_ends_at', v_shield_ends);
  ELSIF v_cat.effect_type = 'anti_spy_hours' THEN
    v_buff_ends := GREATEST(
      COALESCE(NULLIF(v_profile_json->>'anti_spy_ends_at', '')::timestamptz, v_now),
      v_now
    ) + make_interval(hours => v_total_val::int);

    UPDATE public.player_profiles
    SET anti_spy_ends_at = v_buff_ends,
        updated_at = v_now
    WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('anti_spy_ends_at', v_buff_ends);
  ELSIF v_cat.effect_type IN ('attack_boost_15_hours', 'attack_boost_25_hours') THEN
    v_new_bps := CASE WHEN v_cat.effect_type = 'attack_boost_25_hours' THEN 2500 ELSE 1500 END;
    v_cur_bps := COALESCE(NULLIF(v_profile_json->>'attack_boost_bps', '')::int, 0);
    v_buff_ends := COALESCE(NULLIF(v_profile_json->>'attack_boost_ends_at', '')::timestamptz, v_now);
    IF v_buff_ends > v_now AND v_cur_bps = v_new_bps THEN
      v_buff_ends := v_buff_ends + make_interval(hours => v_total_val::int);
    ELSE
      v_buff_ends := v_now + make_interval(hours => v_total_val::int);
    END IF;
    UPDATE public.player_profiles
    SET attack_boost_bps = GREATEST(v_new_bps, CASE WHEN COALESCE(attack_boost_ends_at, v_now) > v_now THEN v_cur_bps ELSE 0 END),
        attack_boost_ends_at = v_buff_ends,
        updated_at = v_now
    WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('attack_boost_bps', v_new_bps, 'attack_boost_ends_at', v_buff_ends);
  ELSIF v_cat.effect_type IN ('defense_boost_15_hours', 'defense_boost_25_hours') THEN
    v_new_bps := CASE WHEN v_cat.effect_type = 'defense_boost_25_hours' THEN 2500 ELSE 1500 END;
    v_cur_bps := COALESCE(NULLIF(v_profile_json->>'defense_boost_bps', '')::int, 0);
    v_buff_ends := COALESCE(NULLIF(v_profile_json->>'defense_boost_ends_at', '')::timestamptz, v_now);
    IF v_buff_ends > v_now AND v_cur_bps = v_new_bps THEN
      v_buff_ends := v_buff_ends + make_interval(hours => v_total_val::int);
    ELSE
      v_buff_ends := v_now + make_interval(hours => v_total_val::int);
    END IF;
    UPDATE public.player_profiles
    SET defense_boost_bps = GREATEST(v_new_bps, CASE WHEN COALESCE(defense_boost_ends_at, v_now) > v_now THEN v_cur_bps ELSE 0 END),
        defense_boost_ends_at = v_buff_ends,
        updated_at = v_now
    WHERE id = v_user_id OR user_id = v_user_id;
    v_effect_summary := jsonb_build_object('defense_boost_bps', v_new_bps, 'defense_boost_ends_at', v_buff_ends);
  ELSIF v_cat.effect_type = 'speedup_seconds' THEN
    IF v_clean_target IN ('science', 'research') THEN
      IF to_regclass('public.player_science_research') IS NULL THEN
        RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research found';
      END IF;
      SELECT * INTO v_sci_row
      FROM public.player_science_research
      WHERE user_id = v_user_id AND upgrading_ends_at IS NOT NULL
      ORDER BY upgrading_ends_at ASC
      LIMIT 1 FOR UPDATE;

      IF NOT FOUND OR v_sci_row.upgrading_ends_at IS NULL THEN
        RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to speed up';
      END IF;

      v_new_ends := v_sci_row.upgrading_ends_at - make_interval(secs => v_total_val::int);
      UPDATE public.player_science_research
      SET upgrading_ends_at = v_new_ends,
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci_row.tech_key;

      IF v_new_ends <= v_now AND to_regprocedure('public._science_finalize_due_locked(uuid,timestamptz)') IS NOT NULL THEN
        PERFORM public._science_finalize_due_locked(v_user_id, v_now);
      END IF;
      v_effect_summary := jsonb_build_object('target', 'science', 'tech_key', v_sci_row.tech_key, 'seconds_reduced', v_total_val, 'completed', v_new_ends <= v_now);

    ELSIF v_clean_target = 'training' THEN
      SELECT * INTO v_unit_row
      FROM public.player_units
      WHERE user_id = v_user_id
        AND training_count > 0
        AND training_ends_at IS NOT NULL
        AND training_ends_at > v_now
        AND (p_target_id IS NULL OR id = p_target_id)
      ORDER BY training_ends_at ASC
      LIMIT 1 FOR UPDATE;

      IF NOT FOUND THEN
        RAISE EXCEPTION 'NO_ACTIVE_TRAINING:No active troop training to speed up';
      END IF;

      v_new_ends := v_unit_row.training_ends_at - make_interval(secs => v_total_val::int);
      IF v_new_ends <= v_now THEN
        UPDATE public.player_units
        SET ready_count = ready_count + training_count,
            training_count = 0,
            training_ends_at = NULL,
            updated_at = v_now
        WHERE id = v_unit_row.id;
        IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
          PERFORM public.recalculate_player_power_score(v_user_id);
        END IF;
      ELSE
        UPDATE public.player_units
        SET training_ends_at = v_new_ends,
            updated_at = v_now
        WHERE id = v_unit_row.id;
      END IF;
      v_effect_summary := jsonb_build_object('target', 'training', 'unit_id', v_unit_row.id, 'unit_type', v_unit_row.unit_type, 'seconds_reduced', v_total_val, 'completed', v_new_ends <= v_now);

    ELSIF v_clean_target = 'healing' THEN
      SELECT * INTO v_unit_row
      FROM public.player_units
      WHERE user_id = v_user_id
        AND healing_count > 0
        AND healing_ends_at IS NOT NULL
        AND healing_ends_at > v_now
        AND (p_target_id IS NULL OR id = p_target_id)
      ORDER BY healing_ends_at ASC
      LIMIT 1 FOR UPDATE;

      IF NOT FOUND THEN
        RAISE EXCEPTION 'NO_ACTIVE_HEALING:No active hospital healing to speed up';
      END IF;

      v_new_ends := v_unit_row.healing_ends_at - make_interval(secs => v_total_val::int);
      IF v_new_ends <= v_now THEN
        UPDATE public.player_units
        SET ready_count = ready_count + healing_count,
            healing_count = 0,
            healing_ends_at = NULL,
            updated_at = v_now
        WHERE id = v_unit_row.id;
        IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
          PERFORM public.recalculate_player_power_score(v_user_id);
        END IF;
      ELSE
        UPDATE public.player_units
        SET healing_ends_at = v_new_ends,
            updated_at = v_now
        WHERE id = v_unit_row.id;
      END IF;
      v_effect_summary := jsonb_build_object('target', 'healing', 'unit_id', v_unit_row.id, 'unit_type', v_unit_row.unit_type, 'seconds_reduced', v_total_val, 'completed', v_new_ends <= v_now);

    ELSE
      v_owner_col := public.resolve_player_buildings_owner_col();
      IF p_target_id IS NOT NULL THEN
        EXECUTE format(
          'SELECT to_jsonb(b) FROM public.player_buildings b
           WHERE b.id = $1 AND b.%I = $2 AND b.upgrade_ends_at IS NOT NULL
           FOR UPDATE',
          v_owner_col
        ) INTO v_bldg_json USING p_target_id, v_user_id;
      ELSE
        EXECUTE format(
          'SELECT to_jsonb(b) FROM public.player_buildings b
           WHERE b.%I = $1 AND b.upgrade_ends_at IS NOT NULL
           ORDER BY b.upgrade_ends_at ASC
           LIMIT 1 FOR UPDATE',
          v_owner_col
        ) INTO v_bldg_json USING v_user_id;
      END IF;

      IF v_bldg_json IS NULL THEN
        RAISE EXCEPTION 'NO_ACTIVE_UPGRADE:No active building upgrade to speed up';
      END IF;

      v_bldg_id := (v_bldg_json->>'id')::uuid;
      v_new_ends := (v_bldg_json->>'upgrade_ends_at')::timestamptz - make_interval(secs => v_total_val::int);

      EXECUTE format(
        'UPDATE public.player_buildings SET upgrade_ends_at = $1, updated_at = $2 WHERE id = $3 AND %I = $4',
        v_owner_col
      ) USING v_new_ends, v_now, v_bldg_id, v_user_id;

      IF v_new_ends <= v_now THEN
        PERFORM public.complete_building_upgrades();
      END IF;
      v_effect_summary := jsonb_build_object('target', 'building', 'building_id', v_bldg_id, 'seconds_reduced', v_total_val, 'completed', v_new_ends <= v_now);
    END IF;
  ELSE
    RAISE EXCEPTION 'UNSUPPORTED_BAG_EFFECT:Unsupported item effect %', v_cat.effect_type;
  END IF;

  UPDATE public.player_bag_items
  SET quantity = quantity - v_qty,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_clean_key;

  v_result := public._build_player_bag_payload(v_user_id, v_now) || jsonb_build_object(
    'success', true,
    'used_item_key', v_clean_key,
    'used_quantity', v_qty,
    'effect', COALESCE(v_effect_summary, '{}'::jsonb)
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'use_bag_item', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.use_bag_item(text, int, text, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.use_bag_item(text, int, text, uuid, text) TO authenticated;
