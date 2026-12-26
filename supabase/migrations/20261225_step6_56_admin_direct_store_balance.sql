-- ============================================================================
-- Step 6.56: Fix admin_manage_player ('grant_resources' alias + COALESCE)
--            & Add Direct Store Balance Grant ('grant_store_balance')
-- ============================================================================

CREATE OR REPLACE FUNCTION public.admin_manage_player(
  p_target_user_id uuid,
  p_action text,
  p_payload jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_item_key text;
  v_qty int;
  v_hours int;
  v_amount numeric;
  v_new_balance numeric;
BEGIN
  IF NOT public.is_kom_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN:Admin only';
  END IF;

  IF p_action IN ('add_resources', 'grant_resources') THEN
    UPDATE public.player_profiles
    SET cash = COALESCE(cash, 0) + COALESCE((p_payload->>'cash')::bigint, 0),
        food = COALESCE(food, 0) + COALESCE((p_payload->>'food')::bigint, 0),
        iron = COALESCE(iron, 0) + COALESCE((p_payload->>'iron')::bigint, 0),
        oil = COALESCE(oil, 0) + COALESCE((p_payload->>'oil')::bigint, 0),
        bullion = COALESCE(bullion, 0) + COALESCE((p_payload->>'bullion')::int, 0),
        topup_balance = GREATEST(0, COALESCE(topup_balance, 0) + COALESCE((p_payload->>'topup_balance')::numeric, 0)),
        updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id
    RETURNING topup_balance INTO v_new_balance;

  ELSIF p_action = 'grant_store_balance' THEN
    v_amount := COALESCE((p_payload->>'amount')::numeric, 0);
    IF v_amount = 0 THEN
      RAISE EXCEPTION 'المبلغ يجب ألا يساوي صفراً.';
    END IF;

    UPDATE public.player_profiles
    SET topup_balance = GREATEST(0, COALESCE(topup_balance, 0) + v_amount),
        updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id
    RETURNING topup_balance INTO v_new_balance;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'اللاعب غير موجود.';
    END IF;

    RETURN jsonb_build_object(
      'ok', true,
      'action', p_action,
      'amount', v_amount,
      'new_topup_balance', COALESCE(v_new_balance, 0)
    );

  ELSIF p_action = 'set_vip' THEN
    UPDATE public.player_profiles
    SET vip_level = GREATEST(1, LEAST(20, COALESCE((p_payload->>'vip_level')::int, 1))),
        updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id;

  ELSIF p_action = 'grant_shield' THEN
    v_hours := GREATEST(1, COALESCE((p_payload->>'hours')::int, 24));
    UPDATE public.player_profiles
    SET shield_ends_at = v_now + make_interval(hours => v_hours), updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id;
    UPDATE public.world_map_tiles
    SET shield_ends_at = v_now + make_interval(hours => v_hours), updated_at = v_now
    WHERE owner_user_id = p_target_user_id AND tile_type = 'player_hq';

  ELSIF p_action = 'grant_item' THEN
    v_item_key := lower(trim(COALESCE(p_payload->>'item_key', '')));
    v_qty := GREATEST(1, COALESCE((p_payload->>'quantity')::int, 1));
    INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
    VALUES (p_target_user_id, v_item_key, v_qty, v_now)
    ON CONFLICT (user_id, item_key) DO UPDATE
    SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;

  ELSIF p_action = 'clear_timers' THEN
    UPDATE public.player_buildings
    SET upgrade_ends_at = v_now - interval '1 second', updated_at = v_now
    WHERE (user_id = p_target_user_id OR player_id = p_target_user_id) AND upgrade_ends_at IS NOT NULL;
    UPDATE public.player_science_research
    SET upgrading_ends_at = v_now - interval '1 second', updated_at = v_now
    WHERE user_id = p_target_user_id AND upgrading_ends_at IS NOT NULL;
    UPDATE public.player_units
    SET ready_count = ready_count + training_count + healing_count,
        training_count = 0, training_ends_at = NULL,
        healing_count = 0, healing_ends_at = NULL,
        updated_at = v_now
    WHERE user_id = p_target_user_id;

  ELSIF p_action = 'set_ban' THEN
    UPDATE public.player_profiles
    SET is_banned = COALESCE((p_payload->>'is_banned')::boolean, false),
        ban_reason = COALESCE(p_payload->>'reason', ''),
        updated_at = v_now
    WHERE id = p_target_user_id OR user_id = p_target_user_id;

  ELSE
    RAISE EXCEPTION 'Unknown admin action: %', p_action;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'action', p_action,
    'new_topup_balance', v_new_balance
  );
END;
$function$;
