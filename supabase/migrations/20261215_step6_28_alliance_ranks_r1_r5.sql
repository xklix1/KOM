-- =============================================================================
-- KOM 2 - Step 6.28: Alliance Ranks R1-R5 Hierarchy, Permissions & Management RPCs
-- =============================================================================
-- Standard AAA RTS 5-tier alliance hierarchy:
--   R5 = Alliance Leader (full control, transfer leadership, cannot leave while
--        other members exist without transferring R5 first)
--   R4 = Officers (promote/demote & kick R1-R3, build alliance base, declare war,
--        edit alliance announcement)
--   R3 = Elites
--   R2 = Veterans
--   R1 = Recruits (default on join)
--
-- Also updates build_alliance_base map coordinate bounds to 0..599 (600x600 map).
-- =============================================================================

-- 1. Migrate alliance_members.role constraint and existing rows to r1..r5
DO $$
DECLARE
  v_con record;
BEGIN
  FOR v_con IN
    SELECT conname
    FROM pg_constraint
    WHERE conrelid = 'public.alliance_members'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) ILIKE '%role%'
  LOOP
    EXECUTE format('ALTER TABLE public.alliance_members DROP CONSTRAINT IF EXISTS %I', v_con.conname);
  END LOOP;
END
$$;

UPDATE public.alliance_members
SET role = CASE lower(trim(role))
  WHEN 'leader' THEN 'r5'
  WHEN 'officer' THEN 'r4'
  WHEN 'member' THEN 'r1'
  WHEN 'r5' THEN 'r5'
  WHEN 'r4' THEN 'r4'
  WHEN 'r3' THEN 'r3'
  WHEN 'r2' THEN 'r2'
  ELSE 'r1'
END;

ALTER TABLE public.alliance_members
  ALTER COLUMN role SET DEFAULT 'r1';

ALTER TABLE public.alliance_members
  ADD CONSTRAINT alliance_members_role_r1_r5_check
  CHECK (role IN ('r5', 'r4', 'r3', 'r2', 'r1'));

-- Ensure every alliance's leader_id has role = 'r5'
UPDATE public.alliance_members m
SET role = 'r5'
FROM public.alliances a
WHERE a.id = m.alliance_id
  AND a.leader_id = m.user_id
  AND m.role <> 'r5';

-- Helper: numeric rank weight (r5=5, r4=4, r3=3, r2=2, r1=1)
CREATE OR REPLACE FUNCTION public._alliance_rank_weight(p_role text)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_role, 'r1')))
    WHEN 'r5' THEN 5
    WHEN 'leader' THEN 5
    WHEN 'r4' THEN 4
    WHEN 'officer' THEN 4
    WHEN 'r3' THEN 3
    WHEN 'r2' THEN 2
    ELSE 1
  END;
$$;

-- 2. Update create_alliance to assign 'r5' to the founder
CREATE OR REPLACE FUNCTION public.create_alliance(
  p_name text,
  p_tag text,
  p_description text DEFAULT '',
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean_name text := trim(COALESCE(p_name, ''));
  v_clean_tag text := upper(trim(COALESCE(p_tag, '')));
  v_clean_desc text := left(trim(COALESCE(p_description, '')), 240);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.economy_global_config%ROWTYPE;
  v_owner_col text;
  v_alliance_hq_level int := 1;
  v_max_members int := 22;
  v_cash bigint := 0;
  v_power bigint := 0;
  v_display_name text := '';
  v_account_code text := '';
  v_alliance_id uuid;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF char_length(v_clean_name) < 3 OR char_length(v_clean_name) > 40 THEN
    RAISE EXCEPTION 'INVALID_ALLIANCE_NAME:Alliance name must be 3 to 40 characters';
  END IF;

  IF v_clean_tag !~ '^[A-Z0-9]{2,5}$' THEN
    RAISE EXCEPTION 'INVALID_ALLIANCE_TAG:Alliance tag must be 2 to 5 uppercase letters or digits';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  IF EXISTS (SELECT 1 FROM public.alliance_members m WHERE m.user_id = v_user_id) THEN
    RAISE EXCEPTION 'ALREADY_IN_ALLIANCE:Player already belongs to an alliance';
  END IF;

  IF EXISTS (SELECT 1 FROM public.alliances a WHERE lower(a.tag) = lower(v_clean_tag)) THEN
    RAISE EXCEPTION 'ALLIANCE_TAG_TAKEN:Alliance tag is already taken';
  END IF;

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < GREATEST(0::bigint, COALESCE(v_glob.alliance_create_cost_cash, 25000)) THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to establish an alliance';
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT COALESCE(MAX(level), 1)::int FROM public.player_buildings WHERE %I = $1 AND building_key = ''alliance_hq''',
    v_owner_col
  ) INTO v_alliance_hq_level USING v_user_id;

  v_max_members := GREATEST(1, COALESCE(v_glob.alliance_max_members_base, 20))
    + GREATEST(1, COALESCE(v_alliance_hq_level, 1)) * GREATEST(0, COALESCE(v_glob.alliance_max_members_per_hq, 2));

  v_power := GREATEST(0::bigint, COALESCE(NULLIF(v_profile_json->>'power_score', '')::bigint, NULLIF(v_profile_json->>'power', '')::bigint, 0));
  v_display_name := COALESCE(NULLIF(v_profile_json->>'company_name', ''), NULLIF(v_profile_json->>'display_name', ''), 'Commander');
  v_account_code := COALESCE(NULLIF(v_profile_json->>'account_code', ''), NULLIF(v_profile_json->>'player_code', ''), left(v_user_id::text, 8));

  INSERT INTO public.alliances (
    name, tag, description, leader_id, member_count, max_members, total_power, created_at, updated_at
  )
  VALUES (
    v_clean_name, v_clean_tag, v_clean_desc, v_user_id, 1, v_max_members, v_power, v_now, v_now
  )
  RETURNING id INTO v_alliance_id;

  INSERT INTO public.alliance_members (
    alliance_id, user_id, display_name, account_code, power_score, role, joined_at
  )
  VALUES (
    v_alliance_id, v_user_id, v_display_name, v_account_code, v_power, 'r5', v_now
  );

  UPDATE public.player_profiles
  SET cash = cash - GREATEST(0::bigint, COALESCE(v_glob.alliance_create_cost_cash, 25000)),
      alliance_id = v_alliance_id
  WHERE id = v_user_id OR user_id = v_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET alliance_tag = v_clean_tag,
        updated_at = v_now
    WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_alliance_id,
    'tag', v_clean_tag,
    'cost_cash', GREATEST(0::bigint, COALESCE(v_glob.alliance_create_cost_cash, 25000)),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'create_alliance', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 3. Update join_alliance to assign 'r1' to new recruits
CREATE OR REPLACE FUNCTION public.join_alliance(
  p_alliance_id uuid,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_alliance public.alliances%ROWTYPE;
  v_power bigint := 0;
  v_display_name text := '';
  v_account_code text := '';
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_alliance_id IS NULL THEN
    RAISE EXCEPTION 'ALLIANCE_NOT_FOUND:Alliance not found';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  IF EXISTS (SELECT 1 FROM public.alliance_members m WHERE m.user_id = v_user_id) THEN
    RAISE EXCEPTION 'ALREADY_IN_ALLIANCE:Player already belongs to an alliance';
  END IF;

  SELECT * INTO v_alliance
  FROM public.alliances a
  WHERE a.id = p_alliance_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ALLIANCE_NOT_FOUND:Alliance does not exist';
  END IF;

  IF NOT v_alliance.is_open THEN
    RAISE EXCEPTION 'ALLIANCE_CLOSED:Alliance is currently closed';
  END IF;

  IF v_alliance.member_count >= v_alliance.max_members THEN
    RAISE EXCEPTION 'ALLIANCE_FULL:Alliance member capacity reached';
  END IF;

  v_power := GREATEST(0::bigint, COALESCE(NULLIF(v_profile_json->>'power_score', '')::bigint, NULLIF(v_profile_json->>'power', '')::bigint, 0));
  v_display_name := COALESCE(NULLIF(v_profile_json->>'company_name', ''), NULLIF(v_profile_json->>'display_name', ''), 'Commander');
  v_account_code := COALESCE(NULLIF(v_profile_json->>'account_code', ''), NULLIF(v_profile_json->>'player_code', ''), left(v_user_id::text, 8));

  INSERT INTO public.alliance_members (
    alliance_id, user_id, display_name, account_code, power_score, role, joined_at
  )
  VALUES (
    p_alliance_id, v_user_id, v_display_name, v_account_code, v_power, 'r1', v_now
  );

  UPDATE public.alliances
  SET member_count = member_count + 1,
      total_power = total_power + v_power,
      updated_at = v_now
  WHERE id = p_alliance_id;

  UPDATE public.player_profiles
  SET alliance_id = p_alliance_id
  WHERE id = v_user_id OR user_id = v_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET alliance_tag = v_alliance.tag,
        updated_at = v_now
    WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', p_alliance_id,
    'tag', v_alliance.tag,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'join_alliance', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4. Update leave_alliance: R5 MUST transfer leadership first if other members remain
CREATE OR REPLACE FUNCTION public.leave_alliance(
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_member public.alliance_members%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
  v_other_count int := 0;
  v_remaining_count int := 0;
  v_remaining_power bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  SELECT * INTO v_member
  FROM public.alliance_members m
  WHERE m.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Player is not a member of any alliance';
  END IF;

  SELECT * INTO v_alliance
  FROM public.alliances a
  WHERE a.id = v_member.alliance_id
  FOR UPDATE;

  SELECT COUNT(*)::int INTO v_other_count
  FROM public.alliance_members
  WHERE alliance_id = v_member.alliance_id AND user_id <> v_user_id;

  IF (v_member.role = 'r5' OR v_alliance.leader_id = v_user_id) AND v_other_count > 0 THEN
    RAISE EXCEPTION 'LEADER_MUST_TRANSFER:R5 leader must transfer leadership to another member before leaving';
  END IF;

  DELETE FROM public.alliance_members
  WHERE alliance_id = v_member.alliance_id AND user_id = v_user_id;

  SELECT COUNT(*)::int, COALESCE(SUM(power_score), 0)::bigint
  INTO v_remaining_count, v_remaining_power
  FROM public.alliance_members
  WHERE alliance_id = v_member.alliance_id;

  IF v_remaining_count <= 0 THEN
    DELETE FROM public.alliances WHERE id = v_member.alliance_id;
  ELSE
    UPDATE public.alliances
    SET member_count = v_remaining_count,
        total_power = v_remaining_power,
        updated_at = v_now
    WHERE id = v_member.alliance_id;
  END IF;

  UPDATE public.player_profiles
  SET alliance_id = NULL
  WHERE id = v_user_id OR user_id = v_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET alliance_tag = NULL,
        updated_at = v_now
    WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_member.alliance_id,
    'disbanded', (v_remaining_count <= 0),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'leave_alliance', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 5. Update build_alliance_base & declare_alliance_war to check ('r5', 'r4') + 600x600 bounds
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

  IF p_x < 0 OR p_x > 599 OR p_y < 0 OR p_y > 599 OR (p_x = 300 AND p_y = 300) THEN
    RAISE EXCEPTION 'INVALID_COORDS:Cannot build alliance base at (%, %)', p_x, p_y;
  END IF;

  SELECT * INTO v_member FROM public.alliance_members WHERE user_id = v_user_id LIMIT 1;
  IF NOT FOUND OR v_member.role NOT IN ('r5', 'r4') THEN
    RAISE EXCEPTION 'ALLIANCE_LEADER_REQUIRED:Only R5 Leader or R4 Officer can build the Alliance Base';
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
  IF NOT FOUND OR v_member.role NOT IN ('r5', 'r4') THEN
    RAISE EXCEPTION 'ALLIANCE_LEADER_REQUIRED:Only R5 Leader or R4 Officer can declare war';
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

-- 6. NEW RPC: set_alliance_member_rank(p_target_user_id, p_new_rank)
-- R5 can assign r1..r4 to any other member.
-- R4 can assign r1..r3 ONLY to members currently below r4 (r1..r3).
CREATE OR REPLACE FUNCTION public.set_alliance_member_rank(
  p_target_user_id uuid,
  p_new_rank text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor_id uuid := auth.uid();
  v_actor public.alliance_members%ROWTYPE;
  v_target public.alliance_members%ROWTYPE;
  v_clean_rank text := lower(trim(COALESCE(p_new_rank, '')));
  v_actor_w int;
  v_target_w int;
  v_new_w int;
BEGIN
  IF v_actor_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_clean_rank NOT IN ('r1', 'r2', 'r3', 'r4') THEN
    RAISE EXCEPTION 'INVALID_RANK:Rank must be r1, r2, r3, or r4 (use transfer_alliance_leadership for r5)';
  END IF;

  IF p_target_user_id IS NULL OR p_target_user_id = v_actor_id THEN
    RAISE EXCEPTION 'INVALID_TARGET:Cannot change your own rank';
  END IF;

  SELECT * INTO v_actor
  FROM public.alliance_members
  WHERE user_id = v_actor_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Actor is not in an alliance';
  END IF;

  SELECT * INTO v_target
  FROM public.alliance_members
  WHERE alliance_id = v_actor.alliance_id AND user_id = p_target_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MEMBER_NOT_FOUND:Target player is not in your alliance';
  END IF;

  v_actor_w := public._alliance_rank_weight(v_actor.role);
  v_target_w := public._alliance_rank_weight(v_target.role);
  v_new_w := public._alliance_rank_weight(v_clean_rank);

  IF v_actor_w < 4 THEN
    RAISE EXCEPTION 'INSUFFICIENT_RANK:Only R5 and R4 can manage member ranks';
  END IF;

  IF v_target_w >= v_actor_w THEN
    RAISE EXCEPTION 'INSUFFICIENT_RANK:Cannot modify a member of equal or higher rank';
  END IF;

  IF v_new_w >= v_actor_w THEN
    RAISE EXCEPTION 'INSUFFICIENT_RANK:Cannot promote a member to your own rank or higher';
  END IF;

  UPDATE public.alliance_members
  SET role = v_clean_rank
  WHERE alliance_id = v_actor.alliance_id AND user_id = p_target_user_id;

  RETURN jsonb_build_object(
    'success', true,
    'target_user_id', p_target_user_id,
    'new_rank', v_clean_rank
  );
END;
$$;

-- 7. NEW RPC: transfer_alliance_leadership(p_target_user_id)
-- Only R5 can transfer leadership; old R5 becomes R4, target becomes R5.
CREATE OR REPLACE FUNCTION public.transfer_alliance_leadership(
  p_target_user_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_actor public.alliance_members%ROWTYPE;
  v_target public.alliance_members%ROWTYPE;
BEGIN
  IF v_actor_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_target_user_id IS NULL OR p_target_user_id = v_actor_id THEN
    RAISE EXCEPTION 'INVALID_TARGET:Select another alliance member to receive R5 leadership';
  END IF;

  SELECT * INTO v_actor
  FROM public.alliance_members
  WHERE user_id = v_actor_id
  FOR UPDATE;

  IF NOT FOUND OR v_actor.role <> 'r5' THEN
    RAISE EXCEPTION 'LEADER_ONLY:Only the R5 Alliance Leader can transfer leadership';
  END IF;

  SELECT * INTO v_target
  FROM public.alliance_members
  WHERE alliance_id = v_actor.alliance_id AND user_id = p_target_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MEMBER_NOT_FOUND:Target player is not in your alliance';
  END IF;

  UPDATE public.alliance_members
  SET role = 'r4'
  WHERE alliance_id = v_actor.alliance_id AND user_id = v_actor_id;

  UPDATE public.alliance_members
  SET role = 'r5'
  WHERE alliance_id = v_actor.alliance_id AND user_id = p_target_user_id;

  UPDATE public.alliances
  SET leader_id = p_target_user_id,
      updated_at = v_now
  WHERE id = v_actor.alliance_id;

  RETURN jsonb_build_object(
    'success', true,
    'new_leader_id', p_target_user_id,
    'previous_leader_new_rank', 'r4'
  );
END;
$$;

-- 8. NEW RPC: kick_alliance_member(p_target_user_id)
-- R5 can kick any R1-R4; R4 can kick R1-R3 only.
CREATE OR REPLACE FUNCTION public.kick_alliance_member(
  p_target_user_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_actor public.alliance_members%ROWTYPE;
  v_target public.alliance_members%ROWTYPE;
  v_remaining_count int := 0;
  v_remaining_power bigint := 0;
BEGIN
  IF v_actor_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_target_user_id IS NULL OR p_target_user_id = v_actor_id THEN
    RAISE EXCEPTION 'INVALID_TARGET:Cannot kick yourself';
  END IF;

  SELECT * INTO v_actor
  FROM public.alliance_members
  WHERE user_id = v_actor_id
  FOR UPDATE;

  IF NOT FOUND OR public._alliance_rank_weight(v_actor.role) < 4 THEN
    RAISE EXCEPTION 'INSUFFICIENT_RANK:Only R5 and R4 can remove members';
  END IF;

  SELECT * INTO v_target
  FROM public.alliance_members
  WHERE alliance_id = v_actor.alliance_id AND user_id = p_target_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MEMBER_NOT_FOUND:Target player is not in your alliance';
  END IF;

  IF public._alliance_rank_weight(v_target.role) >= public._alliance_rank_weight(v_actor.role) THEN
    RAISE EXCEPTION 'INSUFFICIENT_RANK:Cannot kick a member of equal or higher rank';
  END IF;

  DELETE FROM public.alliance_members
  WHERE alliance_id = v_actor.alliance_id AND user_id = p_target_user_id;

  SELECT COUNT(*)::int, COALESCE(SUM(power_score), 0)::bigint
  INTO v_remaining_count, v_remaining_power
  FROM public.alliance_members
  WHERE alliance_id = v_actor.alliance_id;

  UPDATE public.alliances
  SET member_count = v_remaining_count,
      total_power = v_remaining_power,
      updated_at = v_now
  WHERE id = v_actor.alliance_id;

  UPDATE public.player_profiles
  SET alliance_id = NULL
  WHERE id = p_target_user_id OR user_id = p_target_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET alliance_tag = NULL,
        updated_at = v_now
    WHERE owner_user_id = p_target_user_id AND tile_type = 'player_hq';
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'kicked_user_id', p_target_user_id,
    'member_count', v_remaining_count
  );
END;
$$;

-- 9. NEW RPC: update_alliance_announcement(p_description)
-- R5 and R4 can update the alliance announcement/bulletin.
CREATE OR REPLACE FUNCTION public.update_alliance_announcement(
  p_description text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_actor public.alliance_members%ROWTYPE;
  v_clean_desc text := left(trim(COALESCE(p_description, '')), 240);
BEGIN
  IF v_actor_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT * INTO v_actor
  FROM public.alliance_members
  WHERE user_id = v_actor_id
  LIMIT 1;

  IF NOT FOUND OR v_actor.role NOT IN ('r5', 'r4') THEN
    RAISE EXCEPTION 'INSUFFICIENT_RANK:Only R5 and R4 can edit the alliance announcement';
  END IF;

  UPDATE public.alliances
  SET description = v_clean_desc,
      updated_at = v_now
  WHERE id = v_actor.alliance_id;

  RETURN jsonb_build_object(
    'success', true,
    'description', v_clean_desc
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.set_alliance_member_rank(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.transfer_alliance_leadership(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.kick_alliance_member(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.update_alliance_announcement(text) TO authenticated;
