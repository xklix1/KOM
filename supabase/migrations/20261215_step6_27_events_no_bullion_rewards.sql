-- =============================================================================
-- KOM 2 - Step 6.27: Remove Gold Bullion from ALL Event Rewards
-- =============================================================================
-- Gold Bullion is strictly the premium paid currency.
-- This migration updates:
--   1. public.claim_event_chest(text, int): 1-to-1 sync with EventsCatalog
--      (0 bullion; Cash crates 25K/100K, resources, speedups, VIP, hero books)
--   2. public.claim_event_rank_reward(text, bigint): removes ALL bullion grants
--      (bullion_awarded = 0) and replaces them with Cash Treasuries (100K/25K),
--      Speedups, March Speedups, Hero Shards/Books, Crystals, and Shields.
-- =============================================================================

CREATE OR REPLACE FUNCTION public.claim_event_chest(
  p_event_key text,
  p_chest_index int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_period bigint := public._event_period_seconds(p_event_key);
  v_cycle bigint := (floor(extract(epoch FROM timezone('utc', now())))::bigint / v_period);
  v_thresholds bigint[] := public._event_chest_thresholds(p_event_key);
  v_req bigint;
  v_row public.event_cycle_scores%ROWTYPE;
  v_new_claimed jsonb;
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

  -- Zero bullion in milestone chests; 1-to-1 synced with Flutter EventsCatalog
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
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'event_key', p_event_key,
    'chest_index', p_chest_index,
    'claimed_chests', v_new_claimed
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_event_rank_reward(
  p_event_key text,
  p_cycle_id bigint
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_period bigint := public._event_period_seconds(p_event_key);
  v_current_cycle bigint := (floor(extract(epoch FROM timezone('utc', now())))::bigint / v_period);
  v_min_rank bigint := public._event_min_rank_score(p_event_key);
  v_row public.event_cycle_scores%ROWTYPE;
  v_rank int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_cycle_id >= v_current_cycle THEN
    RAISE EXCEPTION 'Event cycle has not ended yet';
  END IF;

  SELECT * INTO v_row
  FROM public.event_cycle_scores
  WHERE event_key = p_event_key AND cycle_id = p_cycle_id AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_row.score < v_min_rank THEN
    RAISE EXCEPTION 'Did not qualify for ranking rewards';
  END IF;
  IF v_row.rank_reward_claimed THEN
    RAISE EXCEPTION 'Ranking reward already claimed';
  END IF;

  WITH prev_ranked AS (
    SELECT
      s.user_id,
      ROW_NUMBER() OVER (ORDER BY s.score DESC, s.updated_at ASC) AS rk
    FROM public.event_cycle_scores s
    WHERE s.event_key = p_event_key
      AND s.cycle_id = p_cycle_id
      AND s.score >= v_min_rank
  )
  SELECT pr.rk::int INTO v_rank
  FROM prev_ranked pr
  WHERE pr.user_id = v_user_id;

  IF v_rank IS NULL OR v_rank > 15 THEN
    RAISE EXCEPTION 'Rank outside Top 15';
  END IF;

  UPDATE public.event_cycle_scores
  SET rank_reward_claimed = true,
      updated_at = timezone('utc', now())
  WHERE event_key = p_event_key AND cycle_id = p_cycle_id AND user_id = v_user_id;

  -- Zero bullion in ranking rewards (premium paid currency only).
  -- 1-to-1 synced with Flutter EventsCatalog.
  IF p_event_key = 'pvp_kill_event' THEN
    IF v_rank = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_3h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'shield_8h', 1);
    ELSIF v_rank = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
    ELSIF v_rank = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'march_speedup_50', 1);
    ELSIF v_rank <= 10 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'march_speedup_25', 1);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 3);
    END IF;
  ELSE
    IF v_rank = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 2);
    ELSIF v_rank = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_100k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 1);
    ELSIF v_rank = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'vip_points_100', 1);
    ELSIF v_rank <= 10 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_food_5k', 2);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'event_key', p_event_key,
    'cycle_id', p_cycle_id,
    'rank', v_rank,
    'bullion_awarded', 0
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.claim_event_chest(text, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_event_rank_reward(text, bigint) TO authenticated;
