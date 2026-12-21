-- =============================================================================
-- KOM 2 - Step 6.42: KOM Admin v2 Live Telemetry, Player Search Fix,
--                    Full Bundle Listing & Maintenance Toggle
-- =============================================================================

-- 1. Fix submit_topup_request (use company_name / display_name via to_jsonb, never username)
CREATE OR REPLACE FUNCTION public.submit_topup_request(
  p_method text,
  p_amount numeric,
  p_sender_ref text,
  p_notes text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_name text := '';
  v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  IF p_method NOT IN ('vodafone_cash', 'instapay', 'paypal') THEN
    RAISE EXCEPTION 'Invalid payment method';
  END IF;
  IF COALESCE(p_amount, 0) <= 0 THEN RAISE EXCEPTION 'Amount must be positive'; END IF;
  IF length(trim(COALESCE(p_sender_ref, ''))) < 3 THEN
    RAISE EXCEPTION 'Sender reference is required';
  END IF;

  SELECT COALESCE(
    NULLIF(to_jsonb(p)->>'company_name', ''),
    NULLIF(to_jsonb(p)->>'display_name', ''),
    'Commander'
  )
  INTO v_name
  FROM public.player_profiles p
  WHERE p.id = v_uid OR p.user_id = v_uid
  LIMIT 1;

  INSERT INTO public.topup_requests (user_id, player_name, method, amount, sender_ref, notes)
  VALUES (v_uid, COALESCE(v_name, 'Commander'), p_method, p_amount, trim(p_sender_ref), COALESCE(p_notes, ''))
  RETURNING id INTO v_id;

  RETURN jsonb_build_object('ok', true, 'request_id', v_id);
END;
$$;

-- 2. Fix admin_search_players (use to_jsonb(p) for company_name / display_name — zero missing columns)
CREATE OR REPLACE FUNCTION public.admin_search_players(p_query text DEFAULT '')
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_q text := '%' || lower(trim(COALESCE(p_query, ''))) || '%';
  v_rows jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;

  SELECT COALESCE(jsonb_agg(row_data ORDER BY power_val DESC), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT
      COALESCE(p.power_score, 0) AS power_val,
      jsonb_build_object(
        'id', COALESCE(p.user_id, p.id),
        'display_name', COALESCE(
          NULLIF(to_jsonb(p)->>'company_name', ''),
          NULLIF(to_jsonb(p)->>'display_name', ''),
          'قائد'
        ),
        'hq_level', COALESCE((to_jsonb(p)->>'hq_level')::int, 1),
        'power_score', COALESCE(p.power_score, 0),
        'cash', COALESCE(p.cash, 0),
        'food', COALESCE(p.food, 0),
        'iron', COALESCE(p.iron, 0),
        'oil', COALESCE(p.oil, 0),
        'bullion', COALESCE(p.bullion, 0),
        'topup_balance', COALESCE(p.topup_balance, 0),
        'vip_level', COALESCE(p.vip_level, 1),
        'is_banned', COALESCE(p.is_banned, false),
        'ban_reason', COALESCE(p.ban_reason, ''),
        'shield_ends_at', p.shield_ends_at,
        'updated_at', p.updated_at
      ) AS row_data
    FROM public.player_profiles p
    WHERE v_q = '%%'
       OR lower(COALESCE(to_jsonb(p)->>'company_name', '')) LIKE v_q
       OR lower(COALESCE(to_jsonb(p)->>'display_name', '')) LIKE v_q
       OR p.id::text LIKE v_q
       OR COALESCE(p.user_id::text, '') LIKE v_q
    ORDER BY COALESCE(p.power_score, 0) DESC
    LIMIT 60
  ) sub;

  RETURN jsonb_build_object('players', v_rows);
END;
$$;

-- 3. Live Game Telemetry & Performance Monitoring RPC
CREATE OR REPLACE FUNCTION public.admin_get_live_telemetry()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_total_players int := 0;
  v_active_1h int := 0;
  v_active_24h int := 0;
  v_active_marches int := 0;
  v_active_rallies int := 0;
  v_total_alliances int := 0;
  v_pending_topups int := 0;
  v_approved_topups_sum numeric := 0;
  v_active_bundles int := 0;
  v_pending_reports int := 0;
  v_active_sanctions int := 0;
  v_total_bullion bigint := 0;
  v_total_topup_bal numeric := 0;
  v_settings jsonb := '{}'::jsonb;
  v_sys jsonb := '{}'::jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;

  SELECT
    count(*),
    count(*) FILTER (WHERE updated_at >= v_now - interval '1 hour'),
    count(*) FILTER (WHERE updated_at >= v_now - interval '24 hours'),
    COALESCE(SUM(bullion), 0),
    COALESCE(SUM(topup_balance), 0)
  INTO v_total_players, v_active_1h, v_active_24h, v_total_bullion, v_total_topup_bal
  FROM public.player_profiles;

  IF to_regclass('public.world_marches') IS NOT NULL THEN
    SELECT count(*) INTO v_active_marches
    FROM public.world_marches WHERE status IN ('marching', 'gathering', 'camping', 'returning');
  END IF;

  IF to_regclass('public.world_rallies') IS NOT NULL THEN
    SELECT count(*) INTO v_active_rallies
    FROM public.world_rallies WHERE status IN ('preparing', 'marching');
  END IF;

  IF to_regclass('public.alliances') IS NOT NULL THEN
    SELECT count(*) INTO v_total_alliances FROM public.alliances;
  END IF;

  SELECT
    count(*) FILTER (WHERE status = 'pending'),
    COALESCE(SUM(amount) FILTER (WHERE status = 'approved'), 0)
  INTO v_pending_topups, v_approved_topups_sum
  FROM public.topup_requests;

  SELECT count(*) INTO v_active_bundles FROM public.store_bundles WHERE is_active = true;

  IF to_regclass('public.chat_reports') IS NOT NULL THEN
    SELECT count(*) INTO v_pending_reports FROM public.chat_reports WHERE status = 'pending';
  END IF;

  IF to_regclass('public.player_sanctions') IS NOT NULL THEN
    SELECT count(*) INTO v_active_sanctions
    FROM public.player_sanctions
    WHERE is_active = true AND (expires_at IS NULL OR expires_at > v_now);
  END IF;

  SELECT to_jsonb(s) INTO v_settings FROM public.app_payment_settings s WHERE id = 1;

  IF to_regclass('public.system_settings') IS NOT NULL THEN
    SELECT to_jsonb(ss) INTO v_sys FROM public.system_settings ss LIMIT 1;
  END IF;

  RETURN jsonb_build_object(
    'total_players', v_total_players,
    'active_1h', v_active_1h,
    'active_24h', v_active_24h,
    'active_marches', v_active_marches,
    'active_rallies', v_active_rallies,
    'total_alliances', v_total_alliances,
    'pending_topups', v_pending_topups,
    'approved_topups_sum', v_approved_topups_sum,
    'active_bundles', v_active_bundles,
    'pending_chat_reports', v_pending_reports,
    'active_sanctions', v_active_sanctions,
    'total_bullion', v_total_bullion,
    'total_topup_balance', v_total_topup_bal,
    'payment_settings', COALESCE(v_settings, '{}'::jsonb),
    'system_settings', COALESCE(v_sys, '{}'::jsonb)
  );
END;
$$;

-- 4. List ALL store bundles (active + inactive) for Admin CRUD Editor
CREATE OR REPLACE FUNCTION public.admin_list_all_bundles()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rows jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  SELECT COALESCE(jsonb_agg(to_jsonb(b) ORDER BY b.sort_order ASC, b.created_at DESC), '[]'::jsonb)
  INTO v_rows
  FROM public.store_bundles b;
  RETURN jsonb_build_object('bundles', v_rows);
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_search_players(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_get_live_telemetry() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_all_bundles() TO authenticated;
