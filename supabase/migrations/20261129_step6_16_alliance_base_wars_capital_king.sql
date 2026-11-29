-- Step 6.16: Alliance Base, Alliance Wars, Royal Capital (100,100), Server King, Decrees & Royal Titles
-- Phase 3 of KOM Roadmap

-- 1. Alliance Base & Alliance Wars tables
CREATE TABLE IF NOT EXISTS public.alliance_bases (
  alliance_id uuid PRIMARY KEY REFERENCES public.alliances(id) ON DELETE CASCADE,
  x int NOT NULL,
  y int NOT NULL,
  level int NOT NULL DEFAULT 1,
  hp int NOT NULL DEFAULT 10000,
  max_hp int NOT NULL DEFAULT 10000,
  built_by uuid NULL,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  UNIQUE (x, y)
);

CREATE TABLE IF NOT EXISTS public.alliance_wars (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  attacker_alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  defender_alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'active',
  attacker_points int NOT NULL DEFAULT 0,
  defender_points int NOT NULL DEFAULT 0,
  started_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  ends_at timestamptz NOT NULL DEFAULT (timezone('utc', now()) + interval '24 hours')
);

-- 2. Royal Capital (100, 100), Server King, Decrees & Royal Titles tables
CREATE TABLE IF NOT EXISTS public.server_capital_state (
  id int PRIMARY KEY DEFAULT 1,
  war_active boolean NOT NULL DEFAULT false,
  war_started_at timestamptz NULL,
  war_ends_at timestamptz NULL,
  next_war_at timestamptz NOT NULL DEFAULT (timezone('utc', now()) + interval '7 days'),
  king_user_id uuid NULL,
  king_alliance_id uuid NULL,
  king_name text NULL,
  king_alliance_tag text NULL,
  active_decree text NOT NULL DEFAULT 'none',
  decree_ends_at timestamptz NULL,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

INSERT INTO public.server_capital_state (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.server_capital_occupation (
  alliance_id uuid PRIMARY KEY REFERENCES public.alliances(id) ON DELETE CASCADE,
  alliance_name text NOT NULL,
  alliance_tag text NOT NULL,
  occupied_seconds int NOT NULL DEFAULT 0,
  last_tick_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE TABLE IF NOT EXISTS public.server_royal_titles (
  title_key text PRIMARY KEY,
  title_ar text NOT NULL,
  title_en text NOT NULL,
  buff_summary_ar text NOT NULL,
  buff_summary_en text NOT NULL,
  holder_user_id uuid NULL,
  holder_name text NULL,
  appointed_by uuid NULL,
  appointed_at timestamptz NULL
);

INSERT INTO public.server_royal_titles (title_key, title_ar, title_en, buff_summary_ar, buff_summary_en)
VALUES
  ('minister_dev', 'وزير التطوير', 'Minister of Development', 'سرعة البناء والبحث +10%', 'Build & Research Speed +10%'),
  ('war_commander', 'القائد الحربي', 'War Commander', 'هجوم ودفاع القوات +10%', 'Troop Attack & Defense +10%'),
  ('royal_advisor', 'المستشار الملكي', 'Royal Advisor', 'سرعة التدريب والمسيرة +10%', 'Training & March Speed +10%'),
  ('chief_economist', 'الخبير الاقتصادي', 'Chief Economist', 'إنتاج وجمع الموارد +15%', 'Resource Production & Gather +15%')
ON CONFLICT (title_key) DO NOTHING;

ALTER TABLE public.player_profiles
  ADD COLUMN IF NOT EXISTS royal_title_key text NULL;

-- Ensure (100, 100) exists and carries Royal Capital title
UPDATE public.world_map_tiles
SET occupant_title = COALESCE(NULLIF(occupant_title, ''), 'العاصمة الملكية'),
    updated_at = timezone('utc', now())
WHERE x = 100 AND y = 100;

-- 3. Alliance Base & War RPCs
CREATE OR REPLACE FUNCTION public.build_alliance_base(
  p_x int,
  p_y int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_member public.alliance_members%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
  v_tile public.world_map_tiles%ROWTYPE;
  v_base public.alliance_bases%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_x < 0 OR p_x > 199 OR p_y < 0 OR p_y > 199 OR (p_x = 100 AND p_y = 100) THEN
    RAISE EXCEPTION 'INVALID_COORDS:Cannot build alliance base at (%, %)', p_x, p_y;
  END IF;

  SELECT * INTO v_member FROM public.alliance_members WHERE user_id = v_user_id LIMIT 1;
  IF NOT FOUND OR v_member.role NOT IN ('leader', 'officer') THEN
    RAISE EXCEPTION 'ALLIANCE_LEADER_REQUIRED:Only Alliance Leader or Officer can build the Alliance Base';
  END IF;

  SELECT * INTO v_alliance FROM public.alliances WHERE id = v_member.alliance_id FOR UPDATE;

  SELECT * INTO v_base FROM public.alliance_bases WHERE alliance_id = v_alliance.id;
  IF FOUND THEN
    RAISE EXCEPTION 'BASE_ALREADY_EXISTS:Alliance already has a base at (%, %)', v_base.x, v_base.y;
  END IF;

  SELECT * INTO v_tile FROM public.world_map_tiles WHERE x = p_x AND y = p_y FOR UPDATE;
  IF FOUND AND v_tile.tile_type NOT IN ('empty') THEN
    RAISE EXCEPTION 'TILE_OCCUPIED:Target tile (%, %) is not empty', p_x, p_y;
  END IF;

  INSERT INTO public.alliance_bases (alliance_id, x, y, level, hp, max_hp, built_by, created_at, updated_at)
  VALUES (v_alliance.id, p_x, p_y, 1, 10000, 10000, v_user_id, v_now, v_now)
  RETURNING * INTO v_base;

  INSERT INTO public.world_map_tiles (
    x, y, tile_type, level, owner_user_id, owner_name, alliance_tag, occupant_title, updated_at
  )
  VALUES (
    p_x, p_y, 'alliance_base', 1, v_alliance.leader_id, v_alliance.name, v_alliance.tag, 'قاعدة التحالف', v_now
  )
  ON CONFLICT (x, y) DO UPDATE SET
    tile_type = 'alliance_base',
    level = 1,
    owner_user_id = v_alliance.leader_id,
    owner_name = v_alliance.name,
    alliance_tag = v_alliance.tag,
    occupant_title = 'قاعدة التحالف',
    updated_at = v_now;

  RETURN jsonb_build_object(
    'success', true,
    'base', to_jsonb(v_base)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.declare_alliance_war(
  p_target_alliance_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_member public.alliance_members%ROWTYPE;
  v_existing public.alliance_wars%ROWTYPE;
  v_war public.alliance_wars%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT * INTO v_member FROM public.alliance_members WHERE user_id = v_user_id LIMIT 1;
  IF NOT FOUND OR v_member.role NOT IN ('leader', 'officer') THEN
    RAISE EXCEPTION 'ALLIANCE_LEADER_REQUIRED:Only Alliance Leader or Officer can declare war';
  END IF;

  IF p_target_alliance_id IS NULL OR p_target_alliance_id = v_member.alliance_id THEN
    RAISE EXCEPTION 'INVALID_TARGET_ALLIANCE:Cannot declare war on your own alliance';
  END IF;

  SELECT * INTO v_existing
  FROM public.alliance_wars
  WHERE status = 'active'
    AND ends_at > v_now
    AND (
      (attacker_alliance_id = v_member.alliance_id AND defender_alliance_id = p_target_alliance_id)
      OR (attacker_alliance_id = p_target_alliance_id AND defender_alliance_id = v_member.alliance_id)
    )
  LIMIT 1;

  IF FOUND THEN
    RETURN jsonb_build_object('success', true, 'war', to_jsonb(v_existing));
  END IF;

  INSERT INTO public.alliance_wars (
    attacker_alliance_id, defender_alliance_id, status, started_at, ends_at
  )
  VALUES (
    v_member.alliance_id, p_target_alliance_id, 'active', v_now, v_now + interval '24 hours'
  )
  RETURNING * INTO v_war;

  RETURN jsonb_build_object('success', true, 'war', to_jsonb(v_war));
END;
$$;

CREATE OR REPLACE FUNCTION public.attack_alliance_base(
  p_target_alliance_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_member public.alliance_members%ROWTYPE;
  v_base public.alliance_bases%ROWTYPE;
  v_war public.alliance_wars%ROWTYPE;
  v_damage int := 650;
  v_points int := 120;
  v_power bigint := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT * INTO v_member FROM public.alliance_members WHERE user_id = v_user_id LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NO_ALLIANCE:Join an alliance first';
  END IF;
  IF p_target_alliance_id = v_member.alliance_id THEN
    RAISE EXCEPTION 'FRIENDLY_FIRE:Cannot attack your own alliance base';
  END IF;

  SELECT * INTO v_base FROM public.alliance_bases WHERE alliance_id = p_target_alliance_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NO_TARGET_BASE:Target alliance has no base built on the map';
  END IF;

  SELECT COALESCE(power_score, 1000) INTO v_power
  FROM public.player_profiles
  WHERE id = v_user_id OR user_id = v_user_id
  LIMIT 1;

  v_damage := GREATEST(350, LEAST(2500, (v_power / 40)::int));
  v_points := GREATEST(50, (v_damage / 5)::int);

  UPDATE public.alliance_bases
  SET hp = GREATEST(0, hp - v_damage),
      updated_at = v_now
  WHERE alliance_id = p_target_alliance_id
  RETURNING * INTO v_base;

  SELECT * INTO v_war
  FROM public.alliance_wars
  WHERE status = 'active'
    AND ends_at > v_now
    AND (
      (attacker_alliance_id = v_member.alliance_id AND defender_alliance_id = p_target_alliance_id)
      OR (attacker_alliance_id = p_target_alliance_id AND defender_alliance_id = v_member.alliance_id)
    )
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND THEN
    INSERT INTO public.alliance_wars (
      attacker_alliance_id, defender_alliance_id, status, attacker_points, started_at, ends_at
    )
    VALUES (
      v_member.alliance_id, p_target_alliance_id, 'active', v_points, v_now, v_now + interval '24 hours'
    )
    RETURNING * INTO v_war;
  ELSE
    UPDATE public.alliance_wars
    SET attacker_points = CASE WHEN attacker_alliance_id = v_member.alliance_id THEN attacker_points + v_points ELSE attacker_points END,
        defender_points = CASE WHEN defender_alliance_id = v_member.alliance_id THEN defender_points + v_points ELSE defender_points END
    WHERE id = v_war.id
    RETURNING * INTO v_war;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'damage_dealt', v_damage,
    'points_earned', v_points,
    'base', to_jsonb(v_base),
    'war', to_jsonb(v_war)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_alliance_war_hub()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_my_alliance_id uuid;
  v_my_base jsonb := NULL;
  v_wars jsonb := '[]'::jsonb;
  v_bases jsonb := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT alliance_id INTO v_my_alliance_id
  FROM public.alliance_members
  WHERE user_id = v_user_id
  LIMIT 1;

  IF v_my_alliance_id IS NOT NULL THEN
    SELECT to_jsonb(b) INTO v_my_base
    FROM public.alliance_bases b
    WHERE b.alliance_id = v_my_alliance_id;
  END IF;

  SELECT COALESCE(jsonb_agg(
    to_jsonb(w) || jsonb_build_object(
      'attacker_name', a1.name,
      'attacker_tag', a1.tag,
      'defender_name', a2.name,
      'defender_tag', a2.tag
    ) ORDER BY w.started_at DESC
  ), '[]'::jsonb)
  INTO v_wars
  FROM public.alliance_wars w
  JOIN public.alliances a1 ON a1.id = w.attacker_alliance_id
  JOIN public.alliances a2 ON a2.id = w.defender_alliance_id
  WHERE w.status = 'active' AND w.ends_at > v_now;

  SELECT COALESCE(jsonb_agg(
    to_jsonb(b) || jsonb_build_object(
      'alliance_name', a.name,
      'alliance_tag', a.tag
    )
  ), '[]'::jsonb)
  INTO v_bases
  FROM public.alliance_bases b
  JOIN public.alliances a ON a.id = b.alliance_id;

  RETURN jsonb_build_object(
    'my_base', v_my_base,
    'active_wars', v_wars,
    'all_bases', v_bases
  );
END;
$$;

-- 4. Royal Capital (100,100), King, Decrees & Royal Titles RPCs
CREATE OR REPLACE FUNCTION public.get_capital_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_state public.server_capital_state%ROWTYPE;
  v_titles jsonb := '[]'::jsonb;
  v_occ jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_state FROM public.server_capital_state WHERE id = 1;
  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.title_key ASC), '[]'::jsonb)
  INTO v_titles FROM public.server_royal_titles t;

  SELECT COALESCE(jsonb_agg(to_jsonb(o) ORDER BY o.occupied_seconds DESC), '[]'::jsonb)
  INTO v_occ FROM public.server_capital_occupation o;

  RETURN jsonb_build_object(
    'capital_state', to_jsonb(v_state),
    'royal_titles', v_titles,
    'occupation_leaderboard', v_occ
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.trigger_capital_war(
  p_duration_minutes int DEFAULT 30
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_dur int := GREATEST(5, LEAST(240, COALESCE(p_duration_minutes, 30)));
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  DELETE FROM public.server_capital_occupation;

  UPDATE public.server_capital_state
  SET war_active = true,
      war_started_at = v_now,
      war_ends_at = v_now + make_interval(mins => v_dur),
      updated_at = v_now
  WHERE id = 1;

  RETURN public.get_capital_state();
END;
$$;

CREATE OR REPLACE FUNCTION public.occupy_capital_checkpoint()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_state public.server_capital_state%ROWTYPE;
  v_member public.alliance_members%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT * INTO v_state FROM public.server_capital_state WHERE id = 1 FOR UPDATE;
  IF NOT v_state.war_active THEN
    RAISE EXCEPTION 'CAPITAL_WAR_NOT_ACTIVE:Capital War is not currently active';
  END IF;

  SELECT * INTO v_member FROM public.alliance_members WHERE user_id = v_user_id LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NO_ALLIANCE:You must belong to an alliance to contest the Capital';
  END IF;
  SELECT * INTO v_alliance FROM public.alliances WHERE id = v_member.alliance_id;

  INSERT INTO public.server_capital_occupation (
    alliance_id, alliance_name, alliance_tag, occupied_seconds, last_tick_at
  )
  VALUES (v_alliance.id, v_alliance.name, v_alliance.tag, 60, v_now)
  ON CONFLICT (alliance_id) DO UPDATE SET
    occupied_seconds = public.server_capital_occupation.occupied_seconds + 60,
    last_tick_at = v_now;

  UPDATE public.world_map_tiles
  SET owner_user_id = v_user_id,
      owner_name = v_alliance.name,
      alliance_tag = v_alliance.tag,
      occupant_title = 'مسيطر العاصمة الملكية',
      updated_at = v_now
  WHERE x = 100 AND y = 100;

  RETURN public.get_capital_state();
END;
$$;

CREATE OR REPLACE FUNCTION public.finalize_capital_war()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_top public.server_capital_occupation%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
  v_king_name text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT * INTO v_top
  FROM public.server_capital_occupation
  ORDER BY occupied_seconds DESC
  LIMIT 1;

  IF FOUND THEN
    SELECT * INTO v_alliance FROM public.alliances WHERE id = v_top.alliance_id;
    SELECT COALESCE(NULLIF(display_name, ''), 'القائد الملكي') INTO v_king_name
    FROM public.player_profiles
    WHERE id = v_alliance.leader_id OR user_id = v_alliance.leader_id
    LIMIT 1;

    UPDATE public.server_capital_state
    SET war_active = false,
        war_ends_at = v_now,
        next_war_at = v_now + interval '7 days',
        king_user_id = v_alliance.leader_id,
        king_alliance_id = v_alliance.id,
        king_name = v_king_name,
        king_alliance_tag = v_alliance.tag,
        updated_at = v_now
    WHERE id = 1;

    UPDATE public.world_map_tiles
    SET owner_user_id = v_alliance.leader_id,
        owner_name = v_king_name,
        alliance_tag = v_alliance.tag,
        occupant_title = 'ملك السيرفر',
        updated_at = v_now
    WHERE x = 100 AND y = 100;
  ELSE
    UPDATE public.server_capital_state
    SET war_active = false,
        war_ends_at = v_now,
        next_war_at = v_now + interval '7 days',
        updated_at = v_now
    WHERE id = 1;
  END IF;

  RETURN public.get_capital_state();
END;
$$;

CREATE OR REPLACE FUNCTION public.activate_server_decree(
  p_decree_key text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_state public.server_capital_state%ROWTYPE;
  v_clean text := lower(trim(COALESCE(p_decree_key, '')));
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT * INTO v_state FROM public.server_capital_state WHERE id = 1 FOR UPDATE;
  IF v_state.king_user_id IS DISTINCT FROM v_user_id THEN
    RAISE EXCEPTION 'KING_ONLY:Only the Server King can activate a Server Decree';
  END IF;

  IF v_clean NOT IN ('dev_decree', 'war_decree', 'prosperity_decree') THEN
    RAISE EXCEPTION 'INVALID_DECREE:Unknown decree %', v_clean;
  END IF;

  UPDATE public.server_capital_state
  SET active_decree = v_clean,
      decree_ends_at = v_now + interval '24 hours',
      updated_at = v_now
  WHERE id = 1;

  RETURN public.get_capital_state();
END;
$$;

CREATE OR REPLACE FUNCTION public.appoint_royal_title(
  p_title_key text,
  p_target_user_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_state public.server_capital_state%ROWTYPE;
  v_clean text := lower(trim(COALESCE(p_title_key, '')));
  v_target_name text;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT * INTO v_state FROM public.server_capital_state WHERE id = 1;
  IF v_state.king_user_id IS DISTINCT FROM v_user_id THEN
    RAISE EXCEPTION 'KING_ONLY:Only the Server King can appoint Royal Titles';
  END IF;

  IF v_clean NOT IN ('minister_dev', 'war_commander', 'royal_advisor', 'chief_economist') THEN
    RAISE EXCEPTION 'INVALID_ROYAL_TITLE:Unknown royal title %', v_clean;
  END IF;

  SELECT COALESCE(NULLIF(display_name, ''), 'قائد') INTO v_target_name
  FROM public.player_profiles
  WHERE id = p_target_user_id OR user_id = p_target_user_id
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'PLAYER_NOT_FOUND:Target player does not exist';
  END IF;

  UPDATE public.player_profiles
  SET royal_title_key = NULL
  WHERE royal_title_key = v_clean;

  UPDATE public.player_profiles
  SET royal_title_key = v_clean,
      updated_at = v_now
  WHERE id = p_target_user_id OR user_id = p_target_user_id;

  UPDATE public.server_royal_titles
  SET holder_user_id = p_target_user_id,
      holder_name = v_target_name,
      appointed_by = v_user_id,
      appointed_at = v_now
  WHERE title_key = v_clean;

  RETURN public.get_capital_state();
END;
$$;

REVOKE ALL ON FUNCTION public.build_alliance_base(int, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.build_alliance_base(int, int) TO authenticated;
REVOKE ALL ON FUNCTION public.declare_alliance_war(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.declare_alliance_war(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.attack_alliance_base(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.attack_alliance_base(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.get_alliance_war_hub() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_alliance_war_hub() TO authenticated;
REVOKE ALL ON FUNCTION public.get_capital_state() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_capital_state() TO authenticated;
REVOKE ALL ON FUNCTION public.trigger_capital_war(int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.trigger_capital_war(int) TO authenticated;
REVOKE ALL ON FUNCTION public.occupy_capital_checkpoint() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.occupy_capital_checkpoint() TO authenticated;
REVOKE ALL ON FUNCTION public.finalize_capital_war() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.finalize_capital_war() TO authenticated;
REVOKE ALL ON FUNCTION public.activate_server_decree(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.activate_server_decree(text) TO authenticated;
REVOKE ALL ON FUNCTION public.appoint_royal_title(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.appoint_royal_title(text, uuid) TO authenticated;
