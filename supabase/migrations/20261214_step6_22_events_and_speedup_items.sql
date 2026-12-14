-- =============================================================================
-- KOM 2.0 — Step 6.22: Recurring Competitive Events (4 Cycles) &
-- Conquerors Multi-Activity Speedup by Items RPC
-- =============================================================================
-- Events (deterministic UTC cycles — auto-roll without external cron):
--   1. construction_race  (every 4h  = 14400s) — Building upgrades
--   2. house_of_wisdom    (every 6h  = 21600s) — Science research
--   3. troop_training     (every 8h  = 28800s) — Unit recruitment
--   4. pvp_kill_event     (every 24h = 86400s) — PvP enemy player kills ONLY
-- Tight hardcore economy:
--   - 5 progressive milestone chests per event (crates, 5m/15m speedups, VIP)
--   - Top 15 leaderboard rewards (requires reaching Chest 3 min score):
--     Short events: Rank 1=150, 2=100, 3=60, 4-10=30, 11-15=15 Bullion + items
--     PvP Kill 24h: Rank 1=300, 2=200, 3=120, 4-10=60, 11-15=30 Bullion + items
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.event_cycle_scores (
  event_key text NOT NULL CHECK (
    event_key IN (
      'construction_race',
      'house_of_wisdom',
      'troop_training',
      'pvp_kill_event'
    )
  ),
  cycle_id bigint NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  score bigint NOT NULL DEFAULT 0 CHECK (score >= 0),
  claimed_chests jsonb NOT NULL DEFAULT '[]'::jsonb,
  rank_reward_claimed boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (event_key, cycle_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_event_cycle_scores_board
  ON public.event_cycle_scores (event_key, cycle_id, score DESC, updated_at ASC);

CREATE INDEX IF NOT EXISTS idx_event_cycle_scores_user
  ON public.event_cycle_scores (user_id, event_key, cycle_id DESC);

ALTER TABLE public.event_cycle_scores ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'event_cycle_scores'
      AND policyname = 'event_cycle_scores_select_auth'
  ) THEN
    CREATE POLICY event_cycle_scores_select_auth
      ON public.event_cycle_scores
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END $$;

-- -----------------------------------------------------------------------------
-- Helper: Event period in seconds & minimum qualifying leaderboard score
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._event_period_seconds(p_event_key text)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE p_event_key
    WHEN 'construction_race' THEN 14400::bigint  -- 4 hours
    WHEN 'house_of_wisdom'   THEN 21600::bigint  -- 6 hours
    WHEN 'troop_training'    THEN 28800::bigint  -- 8 hours
    WHEN 'pvp_kill_event'    THEN 86400::bigint  -- 24 hours
    ELSE 14400::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._event_min_rank_score(p_event_key text)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE p_event_key
    WHEN 'construction_race' THEN 3000::bigint
    WHEN 'house_of_wisdom'   THEN 4000::bigint
    WHEN 'troop_training'    THEN 5000::bigint
    WHEN 'pvp_kill_event'    THEN 10000::bigint
    ELSE 3000::bigint
  END;
$$;

CREATE OR REPLACE FUNCTION public._event_chest_thresholds(p_event_key text)
RETURNS bigint[]
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE p_event_key
    WHEN 'construction_race' THEN ARRAY[600, 1500, 3000, 5500, 9000]::bigint[]
    WHEN 'house_of_wisdom'   THEN ARRAY[800, 2000, 4000, 7500, 12000]::bigint[]
    WHEN 'troop_training'    THEN ARRAY[1000, 2500, 5000, 9000, 15000]::bigint[]
    WHEN 'pvp_kill_event'    THEN ARRAY[2000, 5000, 10000, 18000, 30000]::bigint[]
    ELSE ARRAY[600, 1500, 3000, 5500, 9000]::bigint[]
  END;
$$;

-- -----------------------------------------------------------------------------
-- Helper: Grant bag item safely into player_bag_items
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._grant_event_bag_item(
  p_user_id uuid,
  p_item_key text,
  p_qty int
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_qty <= 0 OR p_item_key IS NULL OR trim(p_item_key) = '' THEN
    RETURN;
  END IF;
  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES (p_user_id, p_item_key, p_qty, timezone('utc', now()))
  ON CONFLICT (user_id, item_key) DO UPDATE
    SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
        updated_at = timezone('utc', now());
END;
$$;

-- -----------------------------------------------------------------------------
-- Helper: Award points into the live UTC cycle
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.award_event_points(
  p_user_id uuid,
  p_event_key text,
  p_points bigint
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_period bigint;
  v_cycle bigint;
BEGIN
  IF p_user_id IS NULL OR p_points IS NULL OR p_points <= 0 THEN
    RETURN;
  END IF;
  v_period := public._event_period_seconds(p_event_key);
  v_cycle := floor(extract(epoch FROM timezone('utc', now())) / v_period)::bigint;

  INSERT INTO public.event_cycle_scores (event_key, cycle_id, user_id, score, updated_at)
  VALUES (p_event_key, v_cycle, p_user_id, p_points, timezone('utc', now()))
  ON CONFLICT (event_key, cycle_id, user_id) DO UPDATE
    SET score = public.event_cycle_scores.score + EXCLUDED.score,
        updated_at = timezone('utc', now());
END;
$$;

-- -----------------------------------------------------------------------------
-- Automatic Server-Authoritative Event Scoring Triggers
-- -----------------------------------------------------------------------------
-- 1) Construction Race: fires whenever a building's level increases
CREATE OR REPLACE FUNCTION public._trg_event_score_building()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_old_lvl int := COALESCE(OLD.level, 0);
  v_new_lvl int := COALESCE(NEW.level, 0);
  v_pts bigint;
BEGIN
  IF v_new_lvl > v_old_lvl THEN
    v_pts := GREATEST(150, (v_new_lvl::bigint * v_new_lvl::bigint * 120));
    PERFORM public.award_event_points(NEW.user_id, 'construction_race', v_pts);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_score_building ON public.player_buildings;
CREATE TRIGGER trg_event_score_building
  AFTER UPDATE OF level ON public.player_buildings
  FOR EACH ROW
  WHEN (NEW.level > OLD.level)
  EXECUTE FUNCTION public._trg_event_score_building();

-- 2) House of Wisdom: fires whenever a science research level increases
CREATE OR REPLACE FUNCTION public._trg_event_score_research()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_old_lvl int := COALESCE(OLD.level, 0);
  v_new_lvl int := COALESCE(NEW.level, 0);
  v_pts bigint;
BEGIN
  IF v_new_lvl > v_old_lvl THEN
    v_pts := GREATEST(250, (v_new_lvl::bigint * v_new_lvl::bigint * 220));
    PERFORM public.award_event_points(NEW.user_id, 'house_of_wisdom', v_pts);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_score_research ON public.player_science_research;
CREATE TRIGGER trg_event_score_research
  AFTER INSERT OR UPDATE OF level ON public.player_science_research
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_event_score_research();

-- 3) Troop Training Race: fires whenever ready_count increases via recruitment
CREATE OR REPLACE FUNCTION public._trg_event_score_training()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_delta int := COALESCE(NEW.ready_count, 0) - COALESCE(OLD.ready_count, 0);
  v_tier_mult bigint;
BEGIN
  -- Only score when training queue was active/just finished (avoid double counting march returns)
  IF v_delta > 0 AND (COALESCE(OLD.training_count, 0) > 0 OR NEW.training_count > COALESCE(OLD.training_count, 0)) THEN
    v_tier_mult := CASE GREATEST(1, LEAST(10, COALESCE(NEW.tier, 1)))
      WHEN 1 THEN 2
      WHEN 2 THEN 4
      WHEN 3 THEN 7
      WHEN 4 THEN 12
      WHEN 5 THEN 20
      WHEN 6 THEN 32
      WHEN 7 THEN 50
      WHEN 8 THEN 75
      WHEN 9 THEN 110
      ELSE 160
    END;
    PERFORM public.award_event_points(NEW.user_id, 'troop_training', v_delta::bigint * v_tier_mult);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_score_training ON public.player_units;
CREATE TRIGGER trg_event_score_training
  AFTER UPDATE OF ready_count ON public.player_units
  FOR EACH ROW
  WHEN (NEW.ready_count > OLD.ready_count)
  EXECUTE FUNCTION public._trg_event_score_training();

-- 4) PvP Kill Event: fires ONLY on player-vs-player battle reports (excludes NPC rebels / PvE)
CREATE OR REPLACE FUNCTION public._trg_event_score_pvp_kills()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_target_type text := lower(COALESCE(NEW.details->>'target_type', ''));
  v_is_npc boolean := COALESCE((NEW.details->>'is_rebel')::boolean, false)
    OR COALESCE((NEW.details->>'is_npc')::boolean, false)
    OR v_target_type IN ('rebel_camp', 'pve_firm');
  v_kills bigint := 0;
BEGIN
  IF v_is_npc THEN
    RETURN NEW;
  END IF;
  IF NEW.report_type IN ('attack', 'rally') THEN
    v_kills := GREATEST(0, COALESCE(NEW.defender_losses, 0))::bigint;
  ELSIF NEW.report_type = 'defense' THEN
    v_kills := GREATEST(0, COALESCE(NEW.attacker_losses, 0))::bigint;
  END IF;
  IF v_kills > 0 THEN
    -- Average 18 pts per enemy player troop killed
    PERFORM public.award_event_points(NEW.user_id, 'pvp_kill_event', v_kills * 18);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_score_pvp_kills ON public.battle_reports;
CREATE TRIGGER trg_event_score_pvp_kills
  AFTER INSERT ON public.battle_reports
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_event_score_pvp_kills();

-- -----------------------------------------------------------------------------
-- RPC: get_active_events_status()
-- Returns all 4 active event cycles, personal score, claimed chests, top 15
-- qualified leaderboard, and any unclaimed previous-cycle rank rewards.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_active_events_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_now_epoch bigint := floor(extract(epoch FROM v_now))::bigint;
  v_events jsonb := '[]'::jsonb;
  v_key text;
  v_period bigint;
  v_cycle bigint;
  v_ends_at timestamptz;
  v_min_rank bigint;
  v_my_score bigint;
  v_claimed jsonb;
  v_my_rank int;
  v_board jsonb;
  v_prev_cycle bigint;
  v_prev_score bigint;
  v_prev_claimed boolean;
  v_prev_rank int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  FOREACH v_key IN ARRAY ARRAY[
    'construction_race',
    'house_of_wisdom',
    'troop_training',
    'pvp_kill_event'
  ] LOOP
    v_period := public._event_period_seconds(v_key);
    v_cycle := (v_now_epoch / v_period)::bigint;
    v_ends_at := to_timestamp((v_cycle + 1) * v_period) AT TIME ZONE 'UTC';
    v_min_rank := public._event_min_rank_score(v_key);

    SELECT COALESCE(s.score, 0), COALESCE(s.claimed_chests, '[]'::jsonb)
    INTO v_my_score, v_claimed
    FROM public.event_cycle_scores s
    WHERE s.event_key = v_key AND s.cycle_id = v_cycle AND s.user_id = v_user_id;

    v_my_score := COALESCE(v_my_score, 0);
    v_claimed := COALESCE(v_claimed, '[]'::jsonb);

    -- Top 15 qualified players for current cycle
    WITH ranked AS (
      SELECT
        s.user_id,
        s.score,
        COALESCE(p.display_name, 'Commander') AS display_name,
        a.tag AS alliance_tag,
        ROW_NUMBER() OVER (ORDER BY s.score DESC, s.updated_at ASC) AS rk
      FROM public.event_cycle_scores s
      LEFT JOIN public.player_profiles p ON p.id = s.user_id
      LEFT JOIN public.alliances a ON a.id = p.alliance_id
      WHERE s.event_key = v_key
        AND s.cycle_id = v_cycle
        AND s.score >= v_min_rank
    )
    SELECT
      COALESCE(
        (
          SELECT jsonb_agg(
            jsonb_build_object(
              'rank', r.rk,
              'user_id', r.user_id,
              'display_name', r.display_name,
              'alliance_tag', r.alliance_tag,
              'score', r.score
            ) ORDER BY r.rk ASC
          )
          FROM ranked r
          WHERE r.rk <= 15
        ),
        '[]'::jsonb
      ),
      (SELECT r.rk::int FROM ranked r WHERE r.user_id = v_user_id LIMIT 1)
    INTO v_board, v_my_rank;

    -- Check previous cycle for unclaimed rank reward
    v_prev_cycle := v_cycle - 1;
    v_prev_rank := NULL;
    v_prev_score := 0;
    v_prev_claimed := true;

    SELECT s.score, s.rank_reward_claimed
    INTO v_prev_score, v_prev_claimed
    FROM public.event_cycle_scores s
    WHERE s.event_key = v_key AND s.cycle_id = v_prev_cycle AND s.user_id = v_user_id;

    IF FOUND AND NOT COALESCE(v_prev_claimed, true) AND COALESCE(v_prev_score, 0) >= v_min_rank THEN
      WITH prev_ranked AS (
        SELECT
          s.user_id,
          ROW_NUMBER() OVER (ORDER BY s.score DESC, s.updated_at ASC) AS rk
        FROM public.event_cycle_scores s
        WHERE s.event_key = v_key
          AND s.cycle_id = v_prev_cycle
          AND s.score >= v_min_rank
      )
      SELECT pr.rk::int INTO v_prev_rank
      FROM prev_ranked pr
      WHERE pr.user_id = v_user_id AND pr.rk <= 15;
    END IF;

    v_events := v_events || jsonb_build_array(
      jsonb_build_object(
        'event_key', v_key,
        'cycle_id', v_cycle,
        'period_seconds', v_period,
        'ends_at', v_ends_at,
        'min_rank_score', v_min_rank,
        'my_score', v_my_score,
        'my_rank', v_my_rank,
        'claimed_chests', v_claimed,
        'leaderboard', v_board,
        'previous_cycle_id', v_prev_cycle,
        'previous_unclaimed_rank', v_prev_rank
      )
    );
  END LOOP;

  RETURN jsonb_build_object(
    'server_time', v_now,
    'events', v_events
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- RPC: claim_event_chest(p_event_key, p_chest_index)
-- Tight hardcore rewards: crates, 5m/15m speedups, VIP points, small hero XP.
-- -----------------------------------------------------------------------------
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
    RAISE EXCEPTION 'Invalid chest index';
  END IF;
  v_req := v_thresholds[p_chest_index];

  SELECT * INTO v_row
  FROM public.event_cycle_scores
  WHERE event_key = p_event_key AND cycle_id = v_cycle AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_row.score < v_req THEN
    RAISE EXCEPTION 'Score threshold not reached (% required)', v_req;
  END IF;

  IF v_row.claimed_chests @> to_jsonb(p_chest_index) THEN
    RAISE EXCEPTION 'Chest already claimed';
  END IF;

  v_new_claimed := v_row.claimed_chests || to_jsonb(p_chest_index);
  UPDATE public.event_cycle_scores
  SET claimed_chests = v_new_claimed,
      updated_at = timezone('utc', now())
  WHERE event_key = p_event_key AND cycle_id = v_cycle AND user_id = v_user_id;

  -- Tight hardcore chest grants (zero bullion inflation!)
  IF p_event_key = 'pvp_kill_event' THEN
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_5k', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    ELSIF p_chest_index = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_food_5k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
    ELSIF p_chest_index = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_iron_5k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'vip_points_100', 1);
    ELSIF p_chest_index = 4 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'shield_4h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 3);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_oil_2k', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 2);
    END IF;
  ELSE
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_5k', 1);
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
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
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

-- -----------------------------------------------------------------------------
-- RPC: claim_event_rank_reward(p_event_key, p_cycle_id)
-- Claims previous ended cycle leaderboard reward (Top 1 / 2 / 3 / 4-10 / 11-15).
-- -----------------------------------------------------------------------------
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
  v_bullion int := 0;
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

  -- Tight hardcore leaderboard rewards
  IF p_event_key = 'pvp_kill_event' THEN
    IF v_rank = 1 THEN
      v_bullion := 300;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_3h', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'shield_8h', 1);
    ELSIF v_rank = 2 THEN
      v_bullion := 200;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
    ELSIF v_rank = 3 THEN
      v_bullion := 120;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 1);
    ELSIF v_rank <= 10 THEN
      v_bullion := 60;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
    ELSE
      v_bullion := 30;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 3);
    END IF;
  ELSE
    IF v_rank = 1 THEN
      v_bullion := 150;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crystal_pouch_lv1', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 2);
    ELSIF v_rank = 2 THEN
      v_bullion := 100;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_60m', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
    ELSIF v_rank = 3 THEN
      v_bullion := 60;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
    ELSIF v_rank <= 10 THEN
      v_bullion := 30;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_15m', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_5k', 1);
    ELSE
      v_bullion := 15;
      PERFORM public._grant_event_bag_item(v_user_id, 'speedup_5m', 2);
    END IF;
  END IF;

  IF v_bullion > 0 THEN
    UPDATE public.player_profiles
    SET bullion = bullion + v_bullion
    WHERE id = v_user_id;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'event_key', p_event_key,
    'cycle_id', p_cycle_id,
    'rank', v_rank,
    'bullion_awarded', v_bullion
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- RPC: speedup_activity_with_items(p_target_type, p_target_key, p_item_key, p_quantity)
-- Supports speeding up ANY active timer using bag speedup items:
--   'building' (p_target_key = building_key)
--   'research' (p_target_key = tech_key)
--   'training' (p_target_key = unit_type or unit row uuid)
--   'healing'  (p_target_key = 'hospital' or unit row uuid)
-- -----------------------------------------------------------------------------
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
    WHERE user_id = v_user_id
      AND building_key = p_target_key
      AND upgrade_ends_at IS NOT NULL
      AND upgrade_ends_at > v_now
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active building upgrade found';
    END IF;
    v_new_ends := v_bldg.upgrade_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_buildings
      SET level = GREATEST(level + 1, COALESCE(upgrade_target_level, level + 1)),
          upgrade_ends_at = NULL,
          upgrade_started_at = NULL,
          upgrade_target_level = NULL,
          updated_at = v_now
      WHERE id = v_bldg.id;
    ELSE
      UPDATE public.player_buildings
      SET upgrade_ends_at = v_new_ends,
          updated_at = v_now
      WHERE id = v_bldg.id;
    END IF;

  ELSIF v_clean_type = 'research' THEN
    SELECT * INTO v_sci
    FROM public.player_science_research
    WHERE user_id = v_user_id
      AND (p_target_key = '' OR tech_key = p_target_key)
      AND upgrading_ends_at IS NOT NULL
      AND upgrading_ends_at > v_now
    ORDER BY upgrading_ends_at ASC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'No active research found';
    END IF;
    v_new_ends := v_sci.upgrading_ends_at - make_interval(secs => v_total_sec);
    IF v_new_ends <= v_now THEN
      UPDATE public.player_science_research
      SET level = LEAST(10, level + 1),
          upgrading_ends_at = NULL,
          updated_at = v_now
      WHERE user_id = v_user_id AND tech_key = v_sci.tech_key;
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
      AND (p_target_key = '' OR unit_type = p_target_key OR id::text = p_target_key)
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
    'completed', (v_new_ends <= v_now)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_active_events_status() TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_event_chest(text, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_event_rank_reward(text, bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_activity_with_items(text, text, text, int) TO authenticated;
