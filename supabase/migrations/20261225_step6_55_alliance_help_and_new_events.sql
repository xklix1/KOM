-- ============================================================================
-- Step 6.55: Alliance Help System + 3 New Recurring Events
--  Part A: Alliance Help (Build, Research, Heal)
--    - 1% remaining time reduction per help (min 60s, max 180s / 3 min)
--    - Max helps = clamp(HQ Level, 5, 25)
--    - Helper reward = +10 contribution_points per help (max 500/day UTC)
--  Part B: 3 New Recurring Events
--    - hero_development (12h): hero XP books, skill books, recruit tickets, shards
--    - rebel_hunt (8h): defeating rebel camps -> hero XP + speedups + crates
--    - resource_gathering (12h): map gathering -> crates + speedups + hero skill book
-- ============================================================================

BEGIN;

-- ============================================================================
-- PART A: ALLIANCE HELP SYSTEM
-- ============================================================================

ALTER TABLE public.alliance_members
  ADD COLUMN IF NOT EXISTS daily_help_points_earned integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS daily_help_points_date date;

CREATE TABLE IF NOT EXISTS public.alliance_help_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  requester_id uuid NOT NULL REFERENCES public.player_profiles(id) ON DELETE CASCADE,
  requester_name text NOT NULL DEFAULT 'قائد',
  help_type text NOT NULL CHECK (help_type IN ('build', 'research', 'heal')),
  target_id text NOT NULL,
  target_label text NOT NULL DEFAULT '',
  helps_received integer NOT NULL DEFAULT 0,
  max_helps integer NOT NULL DEFAULT 5,
  helper_ids uuid[] NOT NULL DEFAULT ARRAY[]::uuid[],
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'completed', 'expired')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_alliance_help_active
  ON public.alliance_help_requests (alliance_id, status, created_at DESC);

ALTER TABLE public.alliance_help_requests ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'alliance_help_requests'
      AND policyname = 'alliance_help_read_own_alliance'
  ) THEN
    CREATE POLICY alliance_help_read_own_alliance
      ON public.alliance_help_requests
      FOR SELECT
      TO authenticated
      USING (
        EXISTS (
          SELECT 1 FROM public.alliance_members am
          WHERE am.alliance_id = alliance_help_requests.alliance_id
            AND am.user_id = auth.uid()
        )
      );
  END IF;
END $$;

-- Request Alliance Help RPC
CREATE OR REPLACE FUNCTION public.request_alliance_help(
  p_help_type text,
  p_target_id text,
  p_target_label text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_member record;
  v_profile record;
  v_max_helps integer;
  v_existing_id uuid;
  v_has_active_timer boolean := false;
  v_new_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  IF p_help_type NOT IN ('build', 'research', 'heal') THEN
    RAISE EXCEPTION 'نوع المساعدة غير صالح.';
  END IF;

  SELECT alliance_id, display_name
    INTO v_member
    FROM public.alliance_members
   WHERE user_id = v_uid
   LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'يجب أن تكون عضواً في تحالف لطلب المساعدة.';
  END IF;

  SELECT hq_level, COALESCE(display_name, username, 'قائد') AS dname
    INTO v_profile
    FROM public.player_profiles
   WHERE id = v_uid
   LIMIT 1;

  v_max_helps := LEAST(25, GREATEST(5, COALESCE(v_profile.hq_level, 5)));

  -- Verify an active timer exists for this target
  IF p_help_type = 'build' THEN
    SELECT EXISTS (
      SELECT 1 FROM public.player_buildings
      WHERE user_id = v_uid
        AND (id::text = p_target_id OR building_key = p_target_id)
        AND is_upgrading = true
        AND upgrade_ends_at > now()
    ) INTO v_has_active_timer;
  ELSIF p_help_type = 'research' THEN
    SELECT EXISTS (
      SELECT 1 FROM public.player_science_research
      WHERE user_id = v_uid
        AND tech_key = p_target_id
        AND upgrading_ends_at > now()
    ) INTO v_has_active_timer;
  ELSIF p_help_type = 'heal' THEN
    SELECT EXISTS (
      SELECT 1 FROM public.player_units
      WHERE user_id = v_uid
        AND healing_count > 0
        AND healing_ends_at > now()
    ) INTO v_has_active_timer;
  END IF;

  IF NOT v_has_active_timer THEN
    RAISE EXCEPTION 'لا يوجد مؤقت نشط لطلب المساعدة عليه حالياً.';
  END IF;

  -- Prevent duplicate active help request for same target
  SELECT id INTO v_existing_id
    FROM public.alliance_help_requests
   WHERE requester_id = v_uid
     AND help_type = p_help_type
     AND target_id = p_target_id
     AND status = 'active'
   LIMIT 1;

  IF v_existing_id IS NOT NULL THEN
    RETURN jsonb_build_object(
      'success', true,
      'already_requested', true,
      'request_id', v_existing_id
    );
  END IF;

  INSERT INTO public.alliance_help_requests (
    alliance_id,
    requester_id,
    requester_name,
    help_type,
    target_id,
    target_label,
    helps_received,
    max_helps,
    status
  ) VALUES (
    v_member.alliance_id,
    v_uid,
    COALESCE(v_profile.dname, v_member.display_name, 'قائد'),
    p_help_type,
    p_target_id,
    COALESCE(NULLIF(trim(p_target_label), ''), p_target_id),
    0,
    v_max_helps,
    'active'
  )
  RETURNING id INTO v_new_id;

  RETURN jsonb_build_object(
    'success', true,
    'already_requested', false,
    'request_id', v_new_id,
    'max_helps', v_max_helps
  );
END;
$$;

-- Get Alliance Help Requests RPC
CREATE OR REPLACE FUNCTION public.get_alliance_help_requests()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_member record;
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_daily_pts integer := 0;
  v_requests jsonb;
  v_helpable_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('in_alliance', false, 'helpable_count', 0, 'requests', '[]'::jsonb);
  END IF;

  SELECT alliance_id, daily_help_points_earned, daily_help_points_date
    INTO v_member
    FROM public.alliance_members
   WHERE user_id = v_uid
   LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('in_alliance', false, 'helpable_count', 0, 'requests', '[]'::jsonb);
  END IF;

  IF v_member.daily_help_points_date = v_today THEN
    v_daily_pts := COALESCE(v_member.daily_help_points_earned, 0);
  END IF;

  -- Expire stale requests (>24h old or already finished)
  UPDATE public.alliance_help_requests r
     SET status = 'expired', updated_at = now()
   WHERE r.alliance_id = v_member.alliance_id
     AND r.status = 'active'
     AND (
       r.created_at < now() - interval '24 hours'
       OR (r.help_type = 'build' AND NOT EXISTS (
            SELECT 1 FROM public.player_buildings pb
            WHERE pb.user_id = r.requester_id
              AND (pb.id::text = r.target_id OR pb.building_key = r.target_id)
              AND pb.is_upgrading = true
              AND pb.upgrade_ends_at > now()
          ))
       OR (r.help_type = 'research' AND NOT EXISTS (
            SELECT 1 FROM public.player_science_research psr
            WHERE psr.user_id = r.requester_id
              AND psr.tech_key = r.target_id
              AND psr.upgrading_ends_at > now()
          ))
       OR (r.help_type = 'heal' AND NOT EXISTS (
            SELECT 1 FROM public.player_units pu
            WHERE pu.user_id = r.requester_id
              AND pu.healing_count > 0
              AND pu.healing_ends_at > now()
          ))
     );

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', r.id,
      'requester_id', r.requester_id,
      'requester_name', r.requester_name,
      'help_type', r.help_type,
      'target_id', r.target_id,
      'target_label', r.target_label,
      'helps_received', r.helps_received,
      'max_helps', r.max_helps,
      'can_help', (r.requester_id <> v_uid AND NOT (v_uid = ANY(r.helper_ids)) AND r.helps_received < r.max_helps),
      'created_at', r.created_at
    ) ORDER BY r.created_at DESC
  ), '[]'::jsonb)
  INTO v_requests
  FROM public.alliance_help_requests r
  WHERE r.alliance_id = v_member.alliance_id
    AND r.status = 'active';

  SELECT COUNT(*)::int
    INTO v_helpable_count
    FROM public.alliance_help_requests r
   WHERE r.alliance_id = v_member.alliance_id
     AND r.status = 'active'
     AND r.requester_id <> v_uid
     AND NOT (v_uid = ANY(r.helper_ids))
     AND r.helps_received < r.max_helps;

  RETURN jsonb_build_object(
    'in_alliance', true,
    'helpable_count', v_helpable_count,
    'daily_help_points_earned', v_daily_pts,
    'daily_help_points_max', 500,
    'requests', v_requests
  );
END;
$$;

-- Help All Alliance Members RPC (1-tap Help All!)
CREATE OR REPLACE FUNCTION public.help_all_alliance_members()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_member record;
  v_req record;
  v_today date := (now() AT TIME ZONE 'UTC')::date;
  v_daily_pts integer := 0;
  v_helped_count integer := 0;
  v_points_awarded integer := 0;
  v_remaining_secs numeric;
  v_reduce_secs integer;
  v_new_ends timestamptz;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  SELECT *
    INTO v_member
    FROM public.alliance_members
   WHERE user_id = v_uid
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'لست عضواً في أي تحالف.';
  END IF;

  IF v_member.daily_help_points_date = v_today THEN
    v_daily_pts := COALESCE(v_member.daily_help_points_earned, 0);
  ELSE
    v_daily_pts := 0;
  END IF;

  FOR v_req IN
    SELECT *
      FROM public.alliance_help_requests
     WHERE alliance_id = v_member.alliance_id
       AND status = 'active'
       AND requester_id <> v_uid
       AND NOT (v_uid = ANY(helper_ids))
       AND helps_received < max_helps
     FOR UPDATE
  LOOP
    v_remaining_secs := 0;

    IF v_req.help_type = 'build' THEN
      SELECT EXTRACT(EPOCH FROM (upgrade_ends_at - now()))
        INTO v_remaining_secs
        FROM public.player_buildings
       WHERE user_id = v_req.requester_id
         AND (id::text = v_req.target_id OR building_key = v_req.target_id)
         AND is_upgrading = true
         AND upgrade_ends_at > now()
       LIMIT 1;

      IF v_remaining_secs IS NOT NULL AND v_remaining_secs > 0 THEN
        v_reduce_secs := LEAST(180, GREATEST(60, FLOOR(v_remaining_secs * 0.01)::int));
        v_new_ends := GREATEST(now(), now() + make_interval(secs => GREATEST(0, v_remaining_secs - v_reduce_secs)));

        UPDATE public.player_buildings
           SET upgrade_ends_at = v_new_ends,
               updated_at = now()
         WHERE user_id = v_req.requester_id
           AND (id::text = v_req.target_id OR building_key = v_req.target_id)
           AND is_upgrading = true;

        UPDATE public.build_queue
           SET ends_at = v_new_ends
         WHERE user_id = v_req.requester_id
           AND (building_id::text = v_req.target_id OR building_key = v_req.target_id);
      END IF;

    ELSIF v_req.help_type = 'research' THEN
      SELECT EXTRACT(EPOCH FROM (upgrading_ends_at - now()))
        INTO v_remaining_secs
        FROM public.player_science_research
       WHERE user_id = v_req.requester_id
         AND tech_key = v_req.target_id
         AND upgrading_ends_at > now()
       LIMIT 1;

      IF v_remaining_secs IS NOT NULL AND v_remaining_secs > 0 THEN
        v_reduce_secs := LEAST(180, GREATEST(60, FLOOR(v_remaining_secs * 0.01)::int));
        v_new_ends := GREATEST(now(), now() + make_interval(secs => GREATEST(0, v_remaining_secs - v_reduce_secs)));

        UPDATE public.player_science_research
           SET upgrading_ends_at = v_new_ends,
               updated_at = now()
         WHERE user_id = v_req.requester_id
           AND tech_key = v_req.target_id
           AND upgrading_ends_at > now();
      END IF;

    ELSIF v_req.help_type = 'heal' THEN
      SELECT MAX(EXTRACT(EPOCH FROM (healing_ends_at - now())))
        INTO v_remaining_secs
        FROM public.player_units
       WHERE user_id = v_req.requester_id
         AND healing_count > 0
         AND healing_ends_at > now();

      IF v_remaining_secs IS NOT NULL AND v_remaining_secs > 0 THEN
        v_reduce_secs := LEAST(180, GREATEST(60, FLOOR(v_remaining_secs * 0.01)::int));

        UPDATE public.player_units
           SET healing_ends_at = GREATEST(now(), healing_ends_at - make_interval(secs => v_reduce_secs)),
               updated_at = now()
         WHERE user_id = v_req.requester_id
           AND healing_count > 0
           AND healing_ends_at > now();
      END IF;
    END IF;

    IF v_remaining_secs IS NOT NULL AND v_remaining_secs > 0 THEN
      UPDATE public.alliance_help_requests
         SET helps_received = helps_received + 1,
             helper_ids = array_append(helper_ids, v_uid),
             status = CASE WHEN helps_received + 1 >= max_helps THEN 'completed' ELSE 'active' END,
             updated_at = now()
       WHERE id = v_req.id;

      v_helped_count := v_helped_count + 1;

      IF v_daily_pts + 10 <= 500 THEN
        v_daily_pts := v_daily_pts + 10;
        v_points_awarded := v_points_awarded + 10;
      END IF;
    ELSE
      UPDATE public.alliance_help_requests
         SET status = 'expired', updated_at = now()
       WHERE id = v_req.id;
    END IF;
  END LOOP;

  IF v_points_awarded > 0 THEN
    UPDATE public.alliance_members
       SET contribution_points = COALESCE(contribution_points, 0) + v_points_awarded,
           daily_help_points_earned = v_daily_pts,
           daily_help_points_date = v_today
     WHERE alliance_id = v_member.alliance_id
       AND user_id = v_uid;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'helped_count', v_helped_count,
    'points_awarded', v_points_awarded,
    'daily_help_points_earned', v_daily_pts,
    'daily_help_points_max', 500
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.request_alliance_help(text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_alliance_help_requests() TO authenticated;
GRANT EXECUTE ON FUNCTION public.help_all_alliance_members() TO authenticated;

-- ============================================================================
-- PART B: 3 NEW RECURRING EVENTS (hero_development, rebel_hunt, resource_gathering)
-- ============================================================================

ALTER TABLE public.event_cycle_scores
  DROP CONSTRAINT IF EXISTS event_cycle_scores_event_key_check;

ALTER TABLE public.event_cycle_scores
  ADD CONSTRAINT event_cycle_scores_event_key_check
  CHECK (event_key IN (
    'construction_race',
    'house_of_wisdom',
    'troop_training',
    'hero_development',
    'rebel_hunt',
    'resource_gathering',
    'pvp_kill_event'
  ));

CREATE OR REPLACE FUNCTION public._event_period_seconds(p_event_key text)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $function$
  SELECT CASE p_event_key
    WHEN 'construction_race'  THEN 14400::bigint  -- 4 hours
    WHEN 'house_of_wisdom'    THEN 21600::bigint  -- 6 hours
    WHEN 'troop_training'     THEN 28800::bigint  -- 8 hours
    WHEN 'hero_development'   THEN 43200::bigint  -- 12 hours
    WHEN 'rebel_hunt'         THEN 28800::bigint  -- 8 hours
    WHEN 'resource_gathering' THEN 43200::bigint  -- 12 hours
    WHEN 'pvp_kill_event'     THEN 86400::bigint  -- 24 hours
    ELSE 14400::bigint
  END;
$function$;

CREATE OR REPLACE FUNCTION public._event_chest_thresholds(p_event_key text)
RETURNS bigint[]
LANGUAGE sql
IMMUTABLE
AS $function$
  SELECT CASE p_event_key
    WHEN 'construction_race'  THEN ARRAY[2500, 6000, 12000, 22000, 36000]::bigint[]
    WHEN 'house_of_wisdom'    THEN ARRAY[2500, 6000, 12000, 22000, 36000]::bigint[]
    WHEN 'troop_training'     THEN ARRAY[3500, 8500, 16000, 30000, 50000]::bigint[]
    WHEN 'hero_development'   THEN ARRAY[2000, 5000, 10000, 18000, 30000]::bigint[]
    WHEN 'rebel_hunt'         THEN ARRAY[2000, 5000, 10000, 18000, 30000]::bigint[]
    WHEN 'resource_gathering' THEN ARRAY[3000, 7500, 15000, 28000, 45000]::bigint[]
    WHEN 'pvp_kill_event'     THEN ARRAY[7500, 18000, 35000, 65000, 100000]::bigint[]
    ELSE ARRAY[2500, 6000, 12000, 22000, 36000]::bigint[]
  END;
$function$;

CREATE OR REPLACE FUNCTION public._event_min_rank_score(p_event_key text)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $function$
  SELECT CASE p_event_key
    WHEN 'construction_race'  THEN 12000::bigint
    WHEN 'house_of_wisdom'    THEN 12000::bigint
    WHEN 'troop_training'     THEN 16000::bigint
    WHEN 'hero_development'   THEN 10000::bigint
    WHEN 'rebel_hunt'         THEN 10000::bigint
    WHEN 'resource_gathering' THEN 15000::bigint
    WHEN 'pvp_kill_event'     THEN 35000::bigint
    ELSE 12000::bigint
  END;
$function$;

-- Update get_active_events_status to include all 7 events
CREATE OR REPLACE FUNCTION public.get_active_events_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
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
    'hero_development',
    'rebel_hunt',
    'resource_gathering',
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
$function$;

-- Update claim_event_chest with tailored Hero Development & New Event rewards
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

  IF p_event_key = 'hero_development' THEN
    IF p_chest_index = 1 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'crate_cash_25k', 1);
    ELSIF p_chest_index = 2 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_small', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_skill_book', 1);
    ELSIF p_chest_index = 3 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_large', 1);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_skill_book', 1);
    ELSIF p_chest_index = 4 THEN
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_large', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_recruit_ticket', 1);
    ELSE
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_large', 3);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 5);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_skill_book', 2);
      PERFORM public._grant_event_bag_item(v_user_id, 'hero_recruit_ticket', 2);
    END IF;
  ELSIF p_event_key = 'pvp_kill_event' THEN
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
      IF p_event_key = 'construction_race' THEN
        PERFORM public._grant_event_bag_item(v_user_id, 'def_boost_15_8h', 1);
      ELSIF p_event_key = 'house_of_wisdom' THEN
        PERFORM public._grant_event_bag_item(v_user_id, 'anti_spy_8h', 1);
      ELSIF p_event_key = 'troop_training' THEN
        PERFORM public._grant_event_bag_item(v_user_id, 'atk_boost_15_8h', 1);
      ELSIF p_event_key = 'rebel_hunt' THEN
        PERFORM public._grant_event_bag_item(v_user_id, 'hero_xp_book_large', 1);
        PERFORM public._grant_event_bag_item(v_user_id, 'hero_shard_generic', 2);
      ELSIF p_event_key = 'resource_gathering' THEN
        PERFORM public._grant_event_bag_item(v_user_id, 'hero_skill_book', 1);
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

-- Automatic Scoring Trigger 1: Hero Development (player_heroes)
CREATE OR REPLACE FUNCTION public._trg_event_score_hero_development()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_points bigint := 0;
  v_old_skills integer := 0;
  v_new_skills integer := 0;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF COALESCE(NEW.is_unlocked, false) THEN
      v_points := v_points + 1500;
    END IF;
  ELSIF TG_OP = 'UPDATE' THEN
    IF COALESCE(NEW.is_unlocked, false) AND NOT COALESCE(OLD.is_unlocked, false) THEN
      v_points := v_points + 1500;
    END IF;
    IF COALESCE(NEW.level, 1) > COALESCE(OLD.level, 1) THEN
      v_points := v_points + (NEW.level - OLD.level) * 300;
    END IF;
    IF COALESCE(NEW.stars, 1) > COALESCE(OLD.stars, 1) THEN
      v_points := v_points + (NEW.stars - OLD.stars) * 2000;
    END IF;
    IF NEW.skill_levels IS DISTINCT FROM OLD.skill_levels THEN
      SELECT COALESCE(SUM((value)::int), 0) INTO v_old_skills
        FROM jsonb_each_text(COALESCE(OLD.skill_levels, '{}'::jsonb))
       WHERE value ~ '^[0-9]+$';
      SELECT COALESCE(SUM((value)::int), 0) INTO v_new_skills
        FROM jsonb_each_text(COALESCE(NEW.skill_levels, '{}'::jsonb))
       WHERE value ~ '^[0-9]+$';
      IF v_new_skills > v_old_skills THEN
        v_points := v_points + (v_new_skills - v_old_skills) * 800;
      END IF;
    END IF;
  END IF;

  IF v_points > 0 THEN
    PERFORM public.award_event_points(NEW.user_id, 'hero_development', v_points);
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_event_score_hero_development ON public.player_heroes;
CREATE TRIGGER trg_event_score_hero_development
  AFTER INSERT OR UPDATE ON public.player_heroes
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_event_score_hero_development();

-- Automatic Scoring Trigger 2: Rebel Hunt (extend _trg_event_score_pvp_kills for NPC/Rebel victories)
CREATE OR REPLACE FUNCTION public._trg_event_score_pvp_kills()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_target_type text := lower(COALESCE(NEW.details->>'target_type', ''));
  v_is_npc boolean := COALESCE((NEW.details->>'is_rebel')::boolean, false)
    OR COALESCE((NEW.details->>'is_npc')::boolean, false)
    OR v_target_type IN ('rebel_camp', 'pve_firm');
  v_kills bigint := 0;
  v_rebel_lv integer := 1;
BEGIN
  IF v_is_npc THEN
    -- Award Rebel Hunt event points on rebel victories / kills
    IF COALESCE(NEW.defender_losses, 0) > 0 AND NEW.report_type IN ('attack', 'rally') THEN
      v_rebel_lv := GREATEST(
        1,
        COALESCE(
          NULLIF(NEW.details->>'rebel_level', '')::int,
          NULLIF(NEW.details->>'target_level', '')::int,
          1
        )
      );
      PERFORM public.award_event_points(
        NEW.user_id,
        'rebel_hunt',
        GREATEST(500, v_rebel_lv * 400)::bigint
      );
    END IF;
    RETURN NEW;
  END IF;

  IF NEW.report_type IN ('attack', 'rally') THEN
    v_kills := GREATEST(0, COALESCE(NEW.defender_losses, 0))::bigint;
  ELSIF NEW.report_type = 'defense' THEN
    v_kills := GREATEST(0, COALESCE(NEW.attacker_losses, 0))::bigint;
  END IF;

  IF v_kills > 0 THEN
    PERFORM public.award_event_points(NEW.user_id, 'pvp_kill_event', v_kills * 18);
  END IF;
  RETURN NEW;
END;
$function$;

-- Automatic Scoring Trigger 3: Resource Gathering (world_marches gather completion)
CREATE OR REPLACE FUNCTION public._trg_event_score_resource_gathering()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_total_loot bigint := 0;
  v_points bigint := 0;
BEGIN
  IF NEW.march_type = 'gather'
     AND NEW.status = 'completed'
     AND OLD.status IS DISTINCT FROM 'completed' THEN
    v_total_loot := GREATEST(0, COALESCE(NEW.loot_cash, 0))
                  + GREATEST(0, COALESCE(NEW.loot_food, 0))
                  + GREATEST(0, COALESCE(NEW.loot_iron, 0))
                  + GREATEST(0, COALESCE(NEW.loot_oil, 0));
    v_points := FLOOR(v_total_loot / 100.0)::bigint;
    IF v_points > 0 THEN
      PERFORM public.award_event_points(NEW.owner_user_id, 'resource_gathering', v_points);
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_event_score_resource_gathering ON public.world_marches;
CREATE TRIGGER trg_event_score_resource_gathering
  AFTER UPDATE ON public.world_marches
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_event_score_resource_gathering();

COMMIT;
