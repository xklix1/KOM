-- ============================================================================
-- Step 6.58: Fix Ally Reinforce Dispatch + Capacity Lookup (player_profiles)
-- ============================================================================

BEGIN;

-- 1. Fix get_ally_reinforce_capacity to read public.player_profiles
CREATE OR REPLACE FUNCTION public.get_ally_reinforce_capacity(p_target_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_hq_level int := 1;
  v_max_heroes int := 20;
  v_current_heroes int := 0;
BEGIN
  SELECT COALESCE(hq_level, 1)
    INTO v_hq_level
    FROM public.player_profiles
   WHERE id = p_target_user_id OR user_id = p_target_user_id
   LIMIT 1;

  v_max_heroes := public.max_ally_hero_cap(v_hq_level);

  SELECT COALESCE(SUM(cardinality(hero_keys)), 0)
    INTO v_current_heroes
    FROM public.ally_garrisons
   WHERE target_user_id = p_target_user_id
     AND status = 'stationed';

  RETURN jsonb_build_object(
    'target_user_id', p_target_user_id,
    'hq_level', v_hq_level,
    'current_heroes', v_current_heroes,
    'max_heroes', v_max_heroes,
    'remaining_heroes', GREATEST(0, v_max_heroes - v_current_heroes)
  );
END;
$$;

-- 2. Enable 'reinforce' in dispatch_world_march with same-alliance & HQ hero cap checks
CREATE OR REPLACE FUNCTION public.dispatch_world_march(
  p_march_type text,
  p_target_x integer,
  p_target_y integer,
  p_units jsonb,
  p_idempotency_key uuid,
  p_hero_keys jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_march_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_origin_x int;
  v_origin_y int;
  v_owner_name text;
  v_target public.world_map_tiles%ROWTYPE;
  v_has_target boolean := false;
  v_active_count int := 0;
  v_max_marches int := 2;
  v_max_heroes int := 2;
  v_clean_heroes jsonb := '[]'::jsonb;
  v_hero_seen text[] := ARRAY[]::text[];
  v_hkey text;
  v_hero_unlocked boolean;
  v_busy_count int := 0;
  v_hero_bonuses jsonb := '{}'::jsonb;
  v_max_rebel_defeated int := 0;
  v_cur_stamina int := 120;
  v_max_stamina int := 120;
  v_stam_updated timestamptz;
  v_stam_gained int := 0;
  v_eff_stamina int := 120;
  v_new_stam_updated timestamptz;
  v_normalized_units jsonb;
  v_distance double precision;
  v_speed_per_tile int;
  v_sci jsonb;
  v_march_speed_bps int := 0;
  v_return_speed_bps int := 0;
  v_travel_secs int;
  v_return_secs int;
  v_arrives_at timestamptz;
  v_returns_at timestamptz;
  v_inserted public.world_marches%ROWTYPE;
  v_result jsonb;
  v_sender_alliance uuid;
  v_target_alliance uuid;
  v_cap_info jsonb;
  v_remaining_heroes int := 0;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('spy', 'attack', 'gather', 'camp', 'reinforce') THEN
    RAISE EXCEPTION 'Invalid march type';
  END IF;

  IF p_target_x < 0 OR p_target_x > 599 OR p_target_y < 0 OR p_target_y > 599 THEN
    RAISE EXCEPTION 'INVALID_COORDS:Target coordinate out of map bounds';
  END IF;

  SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
   WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile
    FROM public.player_profiles p
   WHERE p.id = v_user_id OR p.user_id = v_user_id
   LIMIT 1;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  IF p_hero_keys IS NOT NULL AND jsonb_typeof(p_hero_keys) = 'array' THEN
    FOR v_hkey IN SELECT jsonb_array_elements_text(p_hero_keys) LOOP
      v_hkey := public._normalize_hero_key(v_hkey);
      IF v_hkey = '' OR v_hkey = ANY (v_hero_seen) THEN
        CONTINUE;
      END IF;
      SELECT h.is_unlocked INTO v_hero_unlocked
      FROM public.player_heroes h
      WHERE h.user_id = v_user_id AND h.hero_key = v_hkey
      FOR UPDATE;
      IF NOT FOUND OR NOT COALESCE(v_hero_unlocked, false) THEN
        RAISE EXCEPTION 'HERO_LOCKED:Hero % is not unlocked', v_hkey;
      END IF;

      SELECT COUNT(*)::int INTO v_busy_count
      FROM public.world_marches m
      WHERE m.owner_user_id = v_user_id
        AND m.status IN ('marching', 'gathering', 'camping', 'returning')
        AND COALESCE(m.hero_keys, '[]'::jsonb) ? v_hkey;
      IF v_busy_count > 0 THEN
        RAISE EXCEPTION 'HERO_BUSY_ON_MARCH:Hero % is already leading another active march', v_hkey;
      END IF;

      v_hero_seen := array_append(v_hero_seen, v_hkey);
      v_clean_heroes := v_clean_heroes || to_jsonb(v_hkey);
    END LOOP;
  END IF;

  v_max_heroes := public.compute_player_max_march_heroes(v_user_id);
  IF COALESCE(array_length(v_hero_seen, 1), 0) > v_max_heroes THEN
    RAISE EXCEPTION 'MAX_MARCH_HEROES_EXCEEDED:Maximum % heroes per march', v_max_heroes;
  END IF;

  v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
  v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  IF v_origin_x IS NULL OR v_origin_y IS NULL THEN
    PERFORM public.ensure_player_map_hq();
    SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
    v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
    v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  END IF;

  v_owner_name := COALESCE(NULLIF(v_profile->>'company_name', ''), NULLIF(v_profile->>'display_name', ''), 'شركة ناشئة');

  SELECT COUNT(*)::int INTO v_active_count
  FROM public.world_marches
  WHERE owner_user_id = v_user_id
    AND status IN ('marching', 'gathering', 'camping', 'returning');

  v_max_marches := public.compute_player_max_marches(v_user_id);
  IF v_active_count >= v_max_marches THEN
    RAISE EXCEPTION 'MAX_MARCHES_REACHED:Maximum active marches reached (%)', v_max_marches;
  END IF;

  SELECT * INTO v_target FROM public.world_map_tiles t WHERE t.x = p_target_x AND t.y = p_target_y;
  v_has_target := FOUND;

  IF v_clean_type = 'camp' THEN
    IF p_target_x BETWEEN 297 AND 303 AND p_target_y BETWEEN 297 AND 303 THEN
      RAISE EXCEPTION 'CAPITAL_PLAZA_BLOCKED:لا يمكن التخييم داخل ساحة البورصة العالمية.';
    END IF;
    IF v_has_target THEN
      RAISE EXCEPTION 'TILE_OCCUPIED:لا يمكن التخييم على موقع مشغول (%).', v_target.tile_type;
    END IF;
  ELSIF v_clean_type = 'reinforce' THEN
    IF NOT v_has_target OR v_target.tile_type <> 'player_hq' OR v_target.owner_user_id IS NULL THEN
      RAISE EXCEPTION 'لا يمكن إرسال الدعم إلا لقلعة حليف في التحالف.';
    END IF;
    IF v_target.owner_user_id = v_user_id THEN
      RAISE EXCEPTION 'لا يمكنك تعزيز مدينتك نفسها.';
    END IF;
    v_sender_alliance := NULLIF(v_profile->>'alliance_id', '')::uuid;
    SELECT alliance_id INTO v_target_alliance
      FROM public.player_profiles
     WHERE id = v_target.owner_user_id OR user_id = v_target.owner_user_id
     LIMIT 1;
    IF v_sender_alliance IS NULL OR v_sender_alliance IS DISTINCT FROM v_target_alliance THEN
      RAISE EXCEPTION 'يمكن دعم أعضاء نفس التحالف فقط.';
    END IF;
    v_cap_info := public.get_ally_reinforce_capacity(v_target.owner_user_id);
    v_remaining_heroes := COALESCE((v_cap_info->>'remaining_heroes')::int, 0);
    IF COALESCE(array_length(v_hero_seen, 1), 0) > v_remaining_heroes THEN
      RAISE EXCEPTION 'تجاوزت سعة الأبطال المتاحة في قلعة الحليف (المتبقي % بطل).', v_remaining_heroes;
    END IF;
  ELSE
    IF NOT v_has_target THEN RAISE EXCEPTION 'Target coordinate has no active node'; END IF;
    IF v_target.owner_user_id = v_user_id OR v_target.occupying_user_id = v_user_id THEN
      RAISE EXCEPTION 'Cannot march against your own headquarters or occupied node';
    END IF;
    IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type = 'player_hq' AND v_target.shield_ends_at IS NOT NULL AND v_target.shield_ends_at > v_now THEN
      RAISE EXCEPTION 'TARGET_SHIELDED:Target player has an active peace shield';
    END IF;
    IF v_clean_type = 'gather' AND v_target.tile_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
      RAISE EXCEPTION 'Gather marches can only target resource mines';
    END IF;
    IF v_clean_type = 'gather' AND v_target.occupying_user_id IS NOT NULL AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now) THEN
      RAISE EXCEPTION 'NODE_OCCUPIED:Resource node is currently occupied';
    END IF;
  END IF;

  IF v_clean_type = 'attack' AND v_has_target AND v_target.tile_type = 'rebel_camp' THEN
    v_max_rebel_defeated := COALESCE(NULLIF(v_profile->>'max_rebel_level_defeated', '')::int, 0);
    IF v_target.level > (v_max_rebel_defeated + 1) THEN
      RAISE EXCEPTION 'REBEL_LEVEL_LOCKED:Defeat rebel Lv.% before attacking Lv.%', v_max_rebel_defeated + 1, v_target.level;
    END IF;

    v_cur_stamina := COALESCE(NULLIF(v_profile->>'stamina', '')::int, 120);
    v_max_stamina := COALESCE(NULLIF(v_profile->>'stamina_max', '')::int, 120);
    v_stam_updated := COALESCE(NULLIF(v_profile->>'stamina_updated_at', '')::timestamptz, v_now);
    v_eff_stamina := public.compute_effective_stamina(v_cur_stamina, v_max_stamina, v_stam_updated, v_now);

    IF v_eff_stamina < 10 THEN
      RAISE EXCEPTION 'INSUFFICIENT_STAMINA:Requires 10 stamina (have %)', v_eff_stamina;
    END IF;

    v_stam_gained := GREATEST(0, v_eff_stamina - v_cur_stamina);
    v_new_stam_updated := CASE
      WHEN v_cur_stamina >= v_max_stamina THEN v_now
      ELSE v_stam_updated + make_interval(secs => v_stam_gained * 300)
    END;

    UPDATE public.player_profiles
    SET stamina = v_eff_stamina - 10,
        stamina_updated_at = v_new_stam_updated
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  IF v_clean_type IN ('spy', 'attack') AND v_has_target AND v_target.tile_type NOT IN ('rebel_camp', 'pve_firm') THEN
    UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id OR user_id = v_user_id;
    UPDATE public.world_map_tiles SET shield_ends_at = NULL WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_normalized_units := public.reserve_units_for_march(v_user_id, p_units);

  v_sci := public.get_player_research_bonuses(v_user_id);
  v_hero_bonuses := public.compute_heroes_combat_bonuses(v_user_id, v_clean_heroes, false);
  v_march_speed_bps := COALESCE(NULLIF(v_sci->>'sup_march_speed_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_hero_bonuses->>'march_speed_bps', '')::int, 0);
  v_return_speed_bps := COALESCE(NULLIF(v_sci->>'sup_return_speed_bps', '')::int, 0);

  v_distance := GREATEST(1.0, sqrt(power(p_target_x - v_origin_x, 2) + power(p_target_y - v_origin_y, 2)));
  v_speed_per_tile := CASE v_clean_type WHEN 'spy' THEN 3 WHEN 'attack' THEN 6 WHEN 'camp' THEN 6 WHEN 'reinforce' THEN 5 ELSE 7 END;
  v_travel_secs := GREATEST(3, LEAST(3600, ROUND((v_distance * v_speed_per_tile) / (1.0 + (v_march_speed_bps::numeric / 10000.0)))::int));
  v_return_secs := GREATEST(3, LEAST(3600, ROUND((v_distance * v_speed_per_tile) / (1.0 + ((v_march_speed_bps + v_return_speed_bps)::numeric / 10000.0)))::int));

  v_arrives_at := v_now + make_interval(secs => v_travel_secs);
  v_returns_at := v_arrives_at + make_interval(secs => v_return_secs);

  INSERT INTO public.world_marches (
    idempotency_key, owner_user_id, owner_name, march_type,
    origin_x, origin_y, target_x, target_y, target_label,
    units, hero_keys, departed_at, arrives_at, returns_at, status
  )
  VALUES (
    p_idempotency_key, v_user_id, v_owner_name, v_clean_type,
    v_origin_x, v_origin_y, p_target_x, p_target_y,
    CASE WHEN v_clean_type = 'camp' THEN format('معسكر مؤقت (%s, %s)', p_target_x, p_target_y)
         ELSE COALESCE(v_target.owner_name, v_target.tile_type) END,
    v_normalized_units, v_clean_heroes, v_now, v_arrives_at, v_returns_at, 'marching'
  )
  RETURNING * INTO v_inserted;

  -- Record stationed garrison entry for reinforce marches
  IF v_clean_type = 'reinforce' THEN
    INSERT INTO public.ally_garrisons (
      sender_user_id, target_user_id, alliance_id, march_id, hero_keys, units, status
    ) VALUES (
      v_user_id, v_target.owner_user_id, v_sender_alliance, v_inserted.id, v_hero_seen, v_normalized_units, 'stationed'
    )
    ON CONFLICT (sender_user_id, target_user_id) WHERE status = 'stationed'
    DO UPDATE SET
      march_id = EXCLUDED.march_id,
      hero_keys = EXCLUDED.hero_keys,
      units = EXCLUDED.units,
      updated_at = now();
  END IF;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_inserted), 'max_marches', v_max_marches);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'dispatch_world_march', v_result)
  ON CONFLICT (idempotency_key) DO NOTHING;
  RETURN v_result;
END;
$function$;

COMMIT;
