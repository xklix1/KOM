-- =============================================================================
-- Arab Empire — Step 6.52: Specialized Speedups (Build/Research/Train/Heal),
-- War Pass Mission Rebalance (25 daily / 100 weekly), & Royal Research Bundle
-- =============================================================================

-- 1. Upgrade speedup_activity_with_items to accept 12 specialized speedups + 5 general speedups
CREATE OR REPLACE FUNCTION public.speedup_activity_with_items(
  p_target_type text,
  p_target_key text,
  p_item_key text,
  p_quantity integer DEFAULT 1
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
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

  -- Enforce category match for specialized speedups
  IF v_clean_item LIKE 'speedup_build_%' AND v_clean_type <> 'building' THEN
    RAISE EXCEPTION 'مسرّع البناء يُستخدم لترقية المباني فقط.';
  ELSIF v_clean_item LIKE 'speedup_research_%' AND v_clean_type NOT IN ('research', 'science') THEN
    RAISE EXCEPTION 'مسرّع الأبحاث يُستخدم للأبحاث العلمية فقط.';
  ELSIF v_clean_item LIKE 'speedup_train_%' AND v_clean_type <> 'training' THEN
    RAISE EXCEPTION 'مسرّع التجنيد يُستخدم لتدريب القوات فقط.';
  ELSIF v_clean_item LIKE 'speedup_heal_%' AND v_clean_type <> 'healing' THEN
    RAISE EXCEPTION 'مسرّع العلاج يُستخدم لعلاج الجرحى في المستشفى فقط.';
  END IF;

  v_sec_per_item := CASE v_clean_item
    WHEN 'speedup_5m'           THEN 300
    WHEN 'speedup_15m'          THEN 900
    WHEN 'speedup_60m'          THEN 3600
    WHEN 'speedup_3h'           THEN 10800
    WHEN 'speedup_8h'           THEN 28800
    WHEN 'speedup_build_15m'    THEN 900
    WHEN 'speedup_build_60m'    THEN 3600
    WHEN 'speedup_build_3h'     THEN 10800
    WHEN 'speedup_research_15m' THEN 900
    WHEN 'speedup_research_60m' THEN 3600
    WHEN 'speedup_research_3h'  THEN 10800
    WHEN 'speedup_train_15m'    THEN 900
    WHEN 'speedup_train_60m'    THEN 3600
    WHEN 'speedup_train_3h'     THEN 10800
    WHEN 'speedup_heal_15m'     THEN 900
    WHEN 'speedup_heal_60m'     THEN 3600
    WHEN 'speedup_heal_3h'      THEN 10800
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
$function$;

-- 2. Rebalance War Pass mission points: 25 pts daily, 100 pts weekly (100 pts per tier)
CREATE OR REPLACE FUNCTION public.claim_war_pass_mission(p_mission_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_season text := to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM');
  v_day text := to_char(v_now AT TIME ZONE 'UTC', 'YYYY-MM-DD');
  v_claim_id text := p_mission_key || ':' || v_day;
  v_pts int := CASE
    WHEN p_mission_key LIKE 'weekly_%' THEN 100
    ELSE 25
  END;
  v_row public.war_pass_progress%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  INSERT INTO public.war_pass_progress (user_id, season_key)
  VALUES (v_uid, v_season)
  ON CONFLICT (user_id, season_key) DO NOTHING;

  SELECT * INTO v_row FROM public.war_pass_progress
  WHERE user_id = v_uid AND season_key = v_season FOR UPDATE;

  IF v_claim_id = ANY(v_row.claimed_missions) THEN
    RAISE EXCEPTION 'MISSION_ALREADY_CLAIMED';
  END IF;

  UPDATE public.war_pass_progress
  SET points = LEAST(3000, points + v_pts),
      claimed_missions = array_append(claimed_missions, v_claim_id),
      updated_at = v_now
  WHERE user_id = v_uid AND season_key = v_season
  RETURNING * INTO v_row;

  RETURN jsonb_build_object('ok', true, 'points', v_row.points, 'current_tier', LEAST(30, 1 + (v_row.points / 100)));
END;
$function$;

-- 3. Add Dedicated Royal Research Bundle (rich in Research Speedups + Resources)
INSERT INTO public.store_bundles (
  title_ar,
  title_en,
  description_ar,
  price_topup,
  value_pct,
  badge_text,
  purchase_limit_type,
  rewards_json,
  is_active,
  sort_order,
  category,
  max_purchases,
  bonus_bullion,
  bonus_pct
)
SELECT
  'حزمة الأبحاث الملكية',
  'Royal Research Bundle',
  'دفعة ضخمة من مسرّعات الأبحاث العلمية المتخصصة + موارد كاملة لتسريع شجرة العلوم.',
  14.99,
  1800,
  'أبحاث ×2',
  'daily',
  jsonb_build_object(
    'bullion', 1500,
    'cash', 2500000,
    'food', 2500000,
    'iron', 1500000,
    'oil', 1000000,
    'items', jsonb_build_object(
      'speedup_research_3h', 12,
      'speedup_research_60m', 25,
      'speedup_research_15m', 40
    )
  ),
  true,
  35,
  'resources',
  3,
  300,
  20
WHERE NOT EXISTS (
  SELECT 1 FROM public.store_bundles WHERE title_en = 'Royal Research Bundle'
);
