-- =============================================================================
-- Arab Empire — Step 6.53: Balanced City Buffs in Event Chest 5
-- =============================================================================
-- Adds 1 balanced 8h city buff (never OP 24h buffs) strictly to Chest 5 of each
-- recurring event:
-- - construction_race Chest 5: +1x def_boost_15_8h (Defense +15% 8h)
-- - research_race Chest 5:     +1x anti_spy_8h     (Anti-Spy Jammer 8h)
-- - training_race Chest 5:     +1x atk_boost_15_8h (Attack +15% 8h)
-- - pvp_kill_event Chest 5:    +1x atk_boost_15_8h & +1x def_boost_15_8h
-- =============================================================================

CREATE OR REPLACE FUNCTION public.claim_event_chest(
  p_event_key text,
  p_chest_index integer
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_period bigint := public._event_period_seconds(p_event_key);
  v_cycle bigint := (floor(extract(epoch FROM timezone('utc', now())))::bigint / v_period);
  v_thresholds bigint[] := public._event_chest_thresholds(p_event_key);
  v_req bigint;
  v_row public.event_cycle_scores%ROWTYPE;
  v_new_claimed jsonb;
  v_dm_reward int := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_chest_index < 1 OR p_chest_index > 5 THEN
    RAISE EXCEPTION 'Invalid chest index: %', p_chest_index;
  END IF;

  v_req := v_thresholds[p_chest_index];

  SELECT * INTO v_row
  FROM public.event_cycle_scores
  WHERE event_key = p_event_key AND cycle_id = v_cycle AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_row.score < v_req THEN
    RAISE EXCEPTION 'Insufficient event score for chest % (need %)', p_chest_index, v_req;
  END IF;

  IF v_row.claimed_chests @> to_jsonb(p_chest_index) THEN
    RAISE EXCEPTION 'Chest already claimed';
  END IF;

  v_new_claimed := v_row.claimed_chests || to_jsonb(p_chest_index);
  UPDATE public.event_cycle_scores
  SET claimed_chests = v_new_claimed,
      updated_at = timezone('utc', now())
  WHERE event_key = p_event_key AND cycle_id = v_cycle AND user_id = v_user_id;

  v_dm_reward := CASE p_chest_index
    WHEN 3 THEN 10
    WHEN 4 THEN 25
    WHEN 5 THEN 50
    ELSE 0
  END;

  IF v_dm_reward > 0 THEN
    UPDATE public.player_profiles
    SET dark_matter = COALESCE(dark_matter, 0) + v_dm_reward
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  IF p_event_key = 'pvp_kill_event' THEN
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    ELSIF p_chest_index = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_food_5k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
    ELSIF p_chest_index = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_iron_5k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'vip_points_100', 1);
    ELSIF p_chest_index = 4 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'shield_4h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_oil_2k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'atk_boost_15_8h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'def_boost_15_8h', 1);
    END IF;
  ELSE
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    ELSIF p_chest_index = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_food_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 3);
    ELSIF p_chest_index = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_iron_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
    ELSIF p_chest_index = 4 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_oil_2k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'vip_points_100', 1);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 1);
      -- 1 balanced 8h City Buff in Chest 5 tailored to the event type
      IF p_event_key = 'construction_race' THEN
        PERFORM public._grant_event_bag_item(v_user_id, 'def_boost_15_8h', 1);
      ELSIF p_event_key = 'house_of_wisdom' THEN
        PERFORM public._grant_event_bag_item(v_user_id, 'anti_spy_8h', 1);
      ELSIF p_event_key = 'troop_training' THEN
        PERFORM public._grant_event_bag_item(v_user_id, 'atk_boost_15_8h', 1);
      END IF;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'event_key', p_event_key,
    'chest_index', p_chest_index,
    'claimed_chests', v_new_claimed,
    'dark_matter_granted', v_dm_reward
  );
END;
$function$;
