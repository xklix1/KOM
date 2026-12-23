-- Step 6.48: Allow players to equip any unlocked Hero portrait as their profile avatar.
-- Reuses existing hero portraits (0 extra assets) while enforcing server-side unlock check.

CREATE OR REPLACE FUNCTION public.update_player_profile_cosmetics(
  p_avatar_id text,
  p_title_key text,
  p_frame_key text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_hq_level int := 1;
  v_required_title_hq int := 1;
  v_required_frame_hq int := 1;
  v_avatar_clean text := lower(trim(COALESCE(p_avatar_id, '')));
  v_hero_unlocked boolean := false;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_avatar_clean IN ('exec_gold', 'exec_cyber', 'exec_architect', 'exec_strategist') THEN
    -- Base executive avatars are always unlocked
    NULL;
  ELSIF v_avatar_clean LIKE 'hero_%' THEN
    SELECT EXISTS (
      SELECT 1
      FROM public.player_heroes ph
      WHERE ph.user_id = v_user_id
        AND lower(ph.hero_key) = v_avatar_clean
    )
    INTO v_hero_unlocked;

    IF NOT v_hero_unlocked THEN
      RAISE EXCEPTION 'Hero avatar is locked';
    END IF;
  ELSE
    RAISE EXCEPTION 'Invalid avatar selection';
  END IF;

  v_required_title_hq := CASE p_title_key
    WHEN 'founder' THEN 1
    WHEN 'entrepreneur' THEN 5
    WHEN 'tycoon' THEN 10
    WHEN 'magnate' THEN 20
    WHEN 'money_king' THEN 30
    ELSE -1
  END;

  IF v_required_title_hq < 0 THEN
    RAISE EXCEPTION 'Invalid title selection';
  END IF;

  v_required_frame_hq := CASE p_frame_key
    WHEN 'bronze_edge' THEN 1
    WHEN 'dark_gold' THEN 5
    WHEN 'neon_matrix' THEN 10
    WHEN 'sovereign_crown' THEN 20
    ELSE -1
  END;

  IF v_required_frame_hq < 0 THEN
    RAISE EXCEPTION 'Invalid frame selection';
  END IF;

  SELECT hq_level
  INTO v_hq_level
  FROM public.player_profiles
  WHERE id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  IF COALESCE(v_hq_level, 1) < v_required_title_hq THEN
    RAISE EXCEPTION 'Title requires HQ level %', v_required_title_hq;
  END IF;

  IF COALESCE(v_hq_level, 1) < v_required_frame_hq THEN
    RAISE EXCEPTION 'Frame requires HQ level %', v_required_frame_hq;
  END IF;

  UPDATE public.player_profiles
  SET
    avatar_id = v_avatar_clean,
    title_key = p_title_key,
    frame_key = p_frame_key
  WHERE id = v_user_id;

  RETURN jsonb_build_object(
    'success', true,
    'avatar_id', v_avatar_clean,
    'title_key', p_title_key,
    'frame_key', p_frame_key
  );
END;
$$;
