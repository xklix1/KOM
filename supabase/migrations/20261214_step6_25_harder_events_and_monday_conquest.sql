-- =============================================================================
-- KOM 2 — Step 6.25: Harder Recurring Events (x3 Thresholds) &
-- Weekly Royal Capital + 4 Cities Conquest Every Monday 16:00-22:00 UTC
-- =============================================================================

-- 1. Harder Event Minimum Leaderboard Qualification Scores (x3)
CREATE OR REPLACE FUNCTION public._event_min_rank_score(p_event_key text)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE p_event_key
    WHEN 'construction_race' THEN 12000::bigint
    WHEN 'house_of_wisdom'   THEN 12000::bigint
    WHEN 'troop_training'    THEN 16000::bigint
    WHEN 'pvp_kill_event'    THEN 35000::bigint
    ELSE 12000::bigint
  END;
$$;

-- 2. Harder Event Chest Point Thresholds (5 Chests per Event, x3)
CREATE OR REPLACE FUNCTION public._event_chest_thresholds(p_event_key text)
RETURNS bigint[]
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE p_event_key
    WHEN 'construction_race' THEN ARRAY[2500, 6000, 12000, 22000, 36000]::bigint[]
    WHEN 'house_of_wisdom'   THEN ARRAY[2500, 6000, 12000, 22000, 36000]::bigint[]
    WHEN 'troop_training'    THEN ARRAY[3500, 8500, 16000, 30000, 50000]::bigint[]
    WHEN 'pvp_kill_event'    THEN ARRAY[7500, 18000, 35000, 65000, 100000]::bigint[]
    ELSE ARRAY[2500, 6000, 12000, 22000, 36000]::bigint[]
  END;
$$;

-- 3. Deterministic Helper: Next Monday 16:00 UTC (ISO week starts Monday 00:00 UTC)
CREATE OR REPLACE FUNCTION public._next_monday_16_utc(p_from timestamptz)
RETURNS timestamptz
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_mon_16 timestamptz;
BEGIN
  v_mon_16 := (date_trunc('week', p_from AT TIME ZONE 'UTC') AT TIME ZONE 'UTC') + interval '16 hours';
  IF p_from >= v_mon_16 + interval '6 hours' THEN
    RETURN v_mon_16 + interval '7 days';
  END IF;
  RETURN v_mon_16;
END;
$$;

-- 4. Update resolve_conquest_cycles so every weekly war opens strictly on Monday 16:00-22:00 UTC
CREATE OR REPLACE FUNCTION public.resolve_conquest_cycles()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_site public.conquest_sites%ROWTYPE;
  v_hold_secs int := 0;
  v_winner record;
  v_next_start timestamptz;
BEGIN
  FOR v_site IN SELECT * FROM public.conquest_sites FOR UPDATE
  LOOP
    IF v_site.status = 'peace' AND v_now >= v_site.war_starts_at AND v_now < v_site.war_ends_at THEN
      UPDATE public.conquest_sites
      SET status = 'war',
          occupying_alliance_id = NULL,
          occupying_alliance_tag = NULL,
          occupying_alliance_name = NULL,
          occupying_leader_id = NULL,
          occupying_leader_name = NULL,
          occupied_since = NULL,
          garrison_units = '[]'::jsonb,
          updated_at = v_now
      WHERE site_key = v_site.site_key;

    ELSIF v_site.status = 'war' THEN
      v_hold_secs := CASE
        WHEN v_site.occupying_alliance_id IS NOT NULL AND v_site.occupied_since IS NOT NULL
        THEN GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - v_site.occupied_since)))::int)
        ELSE 0
      END;

      IF v_hold_secs >= v_site.hold_required_secs OR v_now >= v_site.war_ends_at THEN
        IF v_site.occupying_alliance_id IS NOT NULL AND v_hold_secs > 0 THEN
          INSERT INTO public.conquest_hold_progress (
            site_key, cycle_id, alliance_id, alliance_tag, alliance_name,
            leader_user_id, leader_name, accumulated_secs, updated_at
          )
          VALUES (
            v_site.site_key, v_site.cycle_id, v_site.occupying_alliance_id,
            COALESCE(v_site.occupying_alliance_tag, ''), COALESCE(v_site.occupying_alliance_name, ''),
            v_site.occupying_leader_id, COALESCE(v_site.occupying_leader_name, ''),
            v_hold_secs, v_now
          )
          ON CONFLICT (site_key, cycle_id, alliance_id) DO UPDATE
          SET accumulated_secs = public.conquest_hold_progress.accumulated_secs + EXCLUDED.accumulated_secs,
              updated_at = v_now;
        END IF;

        v_next_start := public._next_monday_16_utc(v_now + interval '6 hours');

        IF v_hold_secs >= v_site.hold_required_secs THEN
          UPDATE public.conquest_sites
          SET status = 'peace',
              ruler_alliance_id = v_site.occupying_alliance_id,
              ruler_alliance_tag = v_site.occupying_alliance_tag,
              ruler_alliance_name = v_site.occupying_alliance_name,
              ruler_user_id = v_site.occupying_leader_id,
              ruler_name = v_site.occupying_leader_name,
              ruled_since = v_now,
              cycle_id = v_site.cycle_id + 1,
              war_starts_at = v_next_start,
              war_ends_at = v_next_start + interval '6 hours',
              updated_at = v_now
          WHERE site_key = v_site.site_key;
        ELSE
          SELECT * INTO v_winner
          FROM public.conquest_hold_progress p
          WHERE p.site_key = v_site.site_key AND p.cycle_id = v_site.cycle_id
          ORDER BY p.accumulated_secs DESC
          LIMIT 1;

          UPDATE public.conquest_sites
          SET status = 'peace',
              ruler_alliance_id = COALESCE(v_winner.alliance_id, ruler_alliance_id),
              ruler_alliance_tag = COALESCE(NULLIF(v_winner.alliance_tag, ''), ruler_alliance_tag),
              ruler_alliance_name = COALESCE(NULLIF(v_winner.alliance_name, ''), ruler_alliance_name),
              ruler_user_id = COALESCE(v_winner.leader_user_id, ruler_user_id),
              ruler_name = COALESCE(NULLIF(v_winner.leader_name, ''), ruler_name),
              ruled_since = CASE WHEN v_winner.alliance_id IS NOT NULL THEN v_now ELSE ruled_since END,
              cycle_id = v_site.cycle_id + 1,
              war_starts_at = v_next_start,
              war_ends_at = v_next_start + interval '6 hours',
              updated_at = v_now
          WHERE site_key = v_site.site_key;
        END IF;
      END IF;

    ELSIF v_site.status = 'peace' AND v_now >= v_site.war_ends_at THEN
      v_next_start := public._next_monday_16_utc(v_now);
      UPDATE public.conquest_sites
      SET war_starts_at = v_next_start,
          war_ends_at = v_next_start + interval '6 hours',
          updated_at = v_now
      WHERE site_key = v_site.site_key;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'server_now_utc', v_now);
END;
$$;

-- 5. Align all peaceful conquest_sites right now to the upcoming Monday 16:00-22:00 UTC
UPDATE public.conquest_sites
SET war_starts_at = public._next_monday_16_utc(timezone('utc', now())),
    war_ends_at = public._next_monday_16_utc(timezone('utc', now())) + interval '6 hours',
    updated_at = timezone('utc', now())
WHERE status = 'peace';
