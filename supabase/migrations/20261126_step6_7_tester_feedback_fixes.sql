-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.7
-- Tester Feedback Enhancements:
--   1. Privacy-safe Server Rankings RPC (Total Power & Science Power)
--      -> Excludes all HQ coordinates & sensitive fields (zero map location leak)
--   2. Bulk Battle Reports Soft-Delete RPC (filter-aware + Favorites safety)
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_player_profiles_power_score
  ON public.player_profiles (power_score DESC);

-- 1. Privacy-Safe Server Rankings (Total Power + Science Power)
CREATE OR REPLACE FUNCTION public.get_server_rankings(
  p_category text DEFAULT 'power',
  p_limit int DEFAULT 100
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_cat text := CASE
    WHEN lower(trim(COALESCE(p_category, 'power'))) = 'science' THEN 'science'
    ELSE 'power'
  END;
  v_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 100)));
  v_total_players int := 0;
  v_entries jsonb := '[]'::jsonb;
  v_my_entry jsonb := NULL;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  WITH science_totals AS (
    SELECT
      psr.user_id,
      COALESCE(SUM(psr.level::bigint * stc.power_per_level::bigint), 0)::bigint AS science_power
    FROM public.player_science_research psr
    JOIN public.science_tech_configs stc ON stc.tech_key = psr.tech_key
    GROUP BY psr.user_id
  ),
  hq_levels AS (
    SELECT
      pb.user_id,
      COALESCE(MAX(pb.level), 1)::int AS hq_lvl
    FROM public.player_buildings pb
    WHERE pb.building_key = 'parent_hq'
    GROUP BY pb.user_id
  ),
  base_players AS (
    SELECT DISTINCT ON (COALESCE(p.user_id, p.id))
      COALESCE(p.user_id, p.id) AS player_id,
      COALESCE(
        NULLIF(trim(to_jsonb(p)->>'company_name'), ''),
        NULLIF(trim(to_jsonb(p)->>'display_name'), ''),
        'قائد'
      ) AS display_name,
      COALESCE(
        NULLIF(trim(to_jsonb(p)->>'account_code'), ''),
        'KOM-' || upper(substr(COALESCE(p.user_id, p.id)::text, 1, 8))
      ) AS account_code,
      COALESCE(NULLIF(trim(to_jsonb(p)->>'avatar_id'), ''), 'exec_gold') AS avatar_id,
      COALESCE(NULLIF(trim(to_jsonb(p)->>'title_key'), ''), 'founder') AS title_key,
      COALESCE(NULLIF(trim(to_jsonb(p)->>'frame_key'), ''), 'bronze_edge') AS frame_key,
      al.tag AS alliance_tag,
      al.name AS alliance_name,
      GREATEST(
        1,
        COALESCE(NULLIF(to_jsonb(p)->>'hq_level', '')::int, 1),
        COALESCE(hq.hq_lvl, 1)
      )::int AS hq_level,
      GREATEST(1, COALESCE(NULLIF(to_jsonb(p)->>'commander_level', '')::int, 1))::int AS commander_level,
      GREATEST(1, COALESCE(NULLIF(to_jsonb(p)->>'vip_level', '')::int, 1))::int AS vip_level,
      GREATEST(0::bigint, COALESCE(NULLIF(to_jsonb(p)->>'power_score', '')::bigint, 0::bigint)) AS total_power,
      GREATEST(0::bigint, COALESCE(st.science_power, 0::bigint)) AS science_power
    FROM public.player_profiles p
    LEFT JOIN science_totals st ON st.user_id = COALESCE(p.user_id, p.id)
    LEFT JOIN hq_levels hq ON hq.user_id = COALESCE(p.user_id, p.id)
    LEFT JOIN public.alliance_members am ON am.user_id = COALESCE(p.user_id, p.id)
    LEFT JOIN public.alliances al
      ON al.id = COALESCE(am.alliance_id, NULLIF(to_jsonb(p)->>'alliance_id', '')::uuid)
    WHERE COALESCE(p.user_id, p.id) IS NOT NULL
    ORDER BY
      COALESCE(p.user_id, p.id),
      NULLIF(to_jsonb(p)->>'updated_at', '') DESC NULLS LAST,
      NULLIF(to_jsonb(p)->>'created_at', '') DESC NULLS LAST
  ),
  ranked AS (
    SELECT
      bp.*,
      CASE WHEN v_cat = 'science' THEN bp.science_power ELSE bp.total_power END AS score,
      (bp.player_id = v_user_id) AS is_self,
      ROW_NUMBER() OVER (
        ORDER BY
          (CASE WHEN v_cat = 'science' THEN bp.science_power ELSE bp.total_power END) DESC,
          bp.total_power DESC,
          bp.science_power DESC,
          bp.hq_level DESC,
          bp.player_id ASC
      )::int AS rank
    FROM base_players bp
  )
  SELECT
    COALESCE((SELECT COUNT(*)::int FROM ranked), 0),
    COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'rank', r.rank,
            'player_id', r.player_id,
            'display_name', r.display_name,
            'account_code', r.account_code,
            'avatar_id', r.avatar_id,
            'title_key', r.title_key,
            'frame_key', r.frame_key,
            'alliance_tag', r.alliance_tag,
            'alliance_name', r.alliance_name,
            'hq_level', r.hq_level,
            'commander_level', r.commander_level,
            'vip_level', r.vip_level,
            'total_power', r.total_power,
            'science_power', r.science_power,
            'score', r.score,
            'is_self', r.is_self
          )
          ORDER BY r.rank ASC
        )
        FROM ranked r
        WHERE r.rank <= v_limit
      ),
      '[]'::jsonb
    ),
    (
      SELECT jsonb_build_object(
        'rank', r.rank,
        'player_id', r.player_id,
        'display_name', r.display_name,
        'account_code', r.account_code,
        'avatar_id', r.avatar_id,
        'title_key', r.title_key,
        'frame_key', r.frame_key,
        'alliance_tag', r.alliance_tag,
        'alliance_name', r.alliance_name,
        'hq_level', r.hq_level,
        'commander_level', r.commander_level,
        'vip_level', r.vip_level,
        'total_power', r.total_power,
        'science_power', r.science_power,
        'score', r.score,
        'is_self', r.is_self
      )
      FROM ranked r
      WHERE r.is_self = true
      LIMIT 1
    )
  INTO v_total_players, v_entries, v_my_entry;

  RETURN jsonb_build_object(
    'category', v_cat,
    'total_players', v_total_players,
    'entries', v_entries,
    'my_entry', v_my_entry
  );
END;
$$;

-- 2. Bulk Battle Reports Soft-Delete (respects active filter + protects Favorites)
CREATE OR REPLACE FUNCTION public.delete_battle_reports_bulk(
  p_filter text DEFAULT 'all',
  p_include_favorites boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_filter text := lower(trim(COALESCE(p_filter, 'all')));
  v_include_favorites boolean := COALESCE(p_include_favorites, false);
  v_deleted_count int := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_filter NOT IN ('all', 'battles', 'recon', 'favorites') THEN
    RAISE EXCEPTION 'INVALID_FILTER:Report filter must be all, battles, recon, or favorites';
  END IF;

  UPDATE public.battle_reports
  SET deleted_at = v_now,
      is_read = true
  WHERE user_id = v_user_id
    AND deleted_at IS NULL
    AND (
      v_filter = 'all'
      OR (v_filter = 'battles' AND report_type IN ('attack', 'defense', 'rally'))
      OR (v_filter = 'recon' AND report_type IN ('spy', 'gather'))
      OR (v_filter = 'favorites' AND is_favorite = true)
    )
    AND (
      v_filter = 'favorites'
      OR v_include_favorites = true
      OR is_favorite = false
    );

  GET DIAGNOSTICS v_deleted_count = ROW_COUNT;

  RETURN jsonb_build_object(
    'success', true,
    'deleted_count', v_deleted_count,
    'filter', v_filter
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_server_rankings(text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_server_rankings(text, int) TO authenticated;

REVOKE ALL ON FUNCTION public.delete_battle_reports_bulk(text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_battle_reports_bulk(text, boolean) TO authenticated;
