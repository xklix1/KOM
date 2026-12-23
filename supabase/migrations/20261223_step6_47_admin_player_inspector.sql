-- =============================================================================
-- Arab Empire — Step 6.47: Deep Player Inspector RPC for Web & Mobile Admin
-- =============================================================================
-- Returns complete dossier for any player: profile, email, alliance, buildings,
-- troops, heroes, bag items, recent bundle purchases, topup requests, marches,
-- battle reports, and sanctions. Admin-only (SECURITY DEFINER + is_kom_admin).
-- =============================================================================

-- Remove legacy 2-arg overload so PostgREST resolves admin_search_players(p_query) unambiguously.
DROP FUNCTION IF EXISTS public.admin_search_players(text, integer);

CREATE OR REPLACE FUNCTION public.admin_inspect_player(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_profile jsonb;
  v_email text;
  v_alliance jsonb;
  v_buildings jsonb;
  v_units jsonb;
  v_heroes jsonb;
  v_bag jsonb;
  v_purchases jsonb;
  v_topups jsonb;
  v_marches jsonb;
  v_sanctions jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN:Admin only';
  END IF;

  SELECT to_jsonb(p) INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'PLAYER_NOT_FOUND';
  END IF;

  SELECT u.email INTO v_email FROM auth.users u WHERE u.id = p_user_id LIMIT 1;

  SELECT jsonb_build_object(
    'alliance_id', a.id,
    'name', a.name,
    'tag', a.tag,
    'rank_tier', am.role,
    'role', am.role
  ) INTO v_alliance
  FROM public.alliance_members am
  JOIN public.alliances a ON a.id = am.alliance_id
  WHERE am.user_id = p_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'building_key', b.building_key,
    'level', b.level,
    'is_upgrading', b.is_upgrading,
    'upgrade_ends_at', b.upgrade_ends_at
  ) ORDER BY b.level DESC, b.building_key ASC), '[]'::jsonb)
  INTO v_buildings
  FROM public.player_buildings b
  WHERE b.user_id = p_user_id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'unit_type', u.unit_type,
    'tier', u.tier,
    'ready_count', u.ready_count,
    'training_count', u.training_count,
    'wounded_count', u.wounded_count
  ) ORDER BY u.unit_type, u.tier), '[]'::jsonb)
  INTO v_units
  FROM public.player_units u
  WHERE u.user_id = p_user_id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'hero_key', h.hero_key,
    'level', h.level,
    'stars', h.stars,
    'xp', h.xp,
    'is_unlocked', h.is_unlocked
  ) ORDER BY h.level DESC, h.stars DESC), '[]'::jsonb)
  INTO v_heroes
  FROM public.player_heroes h
  WHERE h.user_id = p_user_id AND h.is_unlocked = true;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'item_key', bi.item_key,
    'quantity', bi.quantity
  ) ORDER BY bi.quantity DESC), '[]'::jsonb)
  INTO v_bag
  FROM public.player_bag_items bi
  WHERE bi.user_id = p_user_id AND bi.quantity > 0;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'bundle_title', COALESCE(sb.title_ar, bp.bundle_id::text),
    'price_paid', bp.price_paid,
    'purchased_at', bp.purchased_at
  ) ORDER BY bp.purchased_at DESC), '[]'::jsonb)
  INTO v_purchases
  FROM (
    SELECT * FROM public.store_bundle_purchases WHERE user_id = p_user_id ORDER BY purchased_at DESC LIMIT 20
  ) bp
  LEFT JOIN public.store_bundles sb ON sb.id = bp.bundle_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(tr) ORDER BY tr.created_at DESC), '[]'::jsonb)
  INTO v_topups
  FROM (
    SELECT id, method, amount, sender_ref, status, created_at
    FROM public.topup_requests
    WHERE user_id = p_user_id
    ORDER BY created_at DESC LIMIT 20
  ) tr;

  SELECT COALESCE(jsonb_agg(to_jsonb(wm) ORDER BY wm.created_at DESC), '[]'::jsonb)
  INTO v_marches
  FROM (
    SELECT id, march_type, status, target_x, target_y, arrives_at, created_at
    FROM public.world_marches
    WHERE owner_user_id = p_user_id
    ORDER BY created_at DESC LIMIT 15
  ) wm;

  SELECT COALESCE(jsonb_agg(to_jsonb(ps) ORDER BY ps.created_at DESC), '[]'::jsonb)
  INTO v_sanctions
  FROM (
    SELECT id, sanction_type, reason, is_active, expires_at, created_at
    FROM public.player_sanctions
    WHERE user_id = p_user_id
    ORDER BY created_at DESC LIMIT 15
  ) ps;

  RETURN jsonb_build_object(
    'ok', true,
    'email', COALESCE(v_email, ''),
    'profile', v_profile,
    'alliance', v_alliance,
    'buildings', v_buildings,
    'units', v_units,
    'heroes', v_heroes,
    'bag', v_bag,
    'purchases', v_purchases,
    'topups', v_topups,
    'marches', v_marches,
    'sanctions', v_sanctions
  );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_inspect_player(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_inspect_player(uuid) TO authenticated;
