-- ============================================================================
-- Kings of Money (KOM) - Step 5.4 (Milestone 4)
-- Alliances & 5 Sovereign Shared Projects (Corporation Mega Projects)
-- Contribution-Weighted Dividends + Anti-Inflation Caps + Member Thresholds
-- Server-Authoritative with Row Locks & UUID v4 Idempotency Keys
-- ============================================================================

-- 1. Extend centralized global economy config & player_profiles
DO $$
BEGIN
  IF to_regclass('public.economy_global_config') IS NOT NULL THEN
    ALTER TABLE public.economy_global_config
      ADD COLUMN IF NOT EXISTS alliance_create_cost_cash bigint NOT NULL DEFAULT 25000,
      ADD COLUMN IF NOT EXISTS alliance_max_members_base int NOT NULL DEFAULT 20,
      ADD COLUMN IF NOT EXISTS alliance_max_members_per_hq int NOT NULL DEFAULT 2;
  END IF;

  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    ALTER TABLE public.player_profiles
      ADD COLUMN IF NOT EXISTS alliance_id uuid NULL;
  END IF;
END
$$;

-- 2. Alliances core table
CREATE TABLE IF NOT EXISTS public.alliances (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL CHECK (char_length(trim(name)) BETWEEN 3 AND 40),
  tag text NOT NULL CHECK (tag ~ '^[A-Z0-9]{2,5}$'),
  description text NOT NULL DEFAULT '' CHECK (char_length(description) <= 240),
  leader_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  treasury_cash bigint NOT NULL DEFAULT 0 CHECK (treasury_cash >= 0),
  treasury_dark_matter bigint NOT NULL DEFAULT 0 CHECK (treasury_dark_matter >= 0),
  member_count int NOT NULL DEFAULT 1 CHECK (member_count >= 1),
  max_members int NOT NULL DEFAULT 22 CHECK (max_members >= 1),
  total_power bigint NOT NULL DEFAULT 0 CHECK (total_power >= 0),
  is_open boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_alliances_tag_lower
  ON public.alliances (lower(tag));

ALTER TABLE public.alliances ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'alliances' AND policyname = 'alliances_select_auth'
  ) THEN
    CREATE POLICY alliances_select_auth
      ON public.alliances
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.alliances TO authenticated;

-- 3. Alliance membership roster
CREATE TABLE IF NOT EXISTS public.alliance_members (
  alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name text NOT NULL DEFAULT '',
  account_code text NOT NULL DEFAULT '',
  power_score bigint NOT NULL DEFAULT 0 CHECK (power_score >= 0),
  role text NOT NULL DEFAULT 'member' CHECK (role IN ('leader', 'officer', 'member')),
  contributed_cash bigint NOT NULL DEFAULT 0 CHECK (contributed_cash >= 0),
  contributed_dark_matter bigint NOT NULL DEFAULT 0 CHECK (contributed_dark_matter >= 0),
  joined_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (alliance_id, user_id),
  UNIQUE (user_id)
);

ALTER TABLE public.alliance_members ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'alliance_members' AND policyname = 'alliance_members_select_auth'
  ) THEN
    CREATE POLICY alliance_members_select_auth
      ON public.alliance_members
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.alliance_members TO authenticated;

-- 4. Centralized live-tunable config for the 5 Sovereign Shared Projects
CREATE TABLE IF NOT EXISTS public.sovereign_project_configs (
  project_key text PRIMARY KEY,
  sort_order int NOT NULL CHECK (sort_order >= 1),
  name_ar text NOT NULL,
  name_en text NOT NULL,
  subtitle_ar text NOT NULL,
  subtitle_en text NOT NULL,
  min_members int NOT NULL DEFAULT 1 CHECK (min_members >= 1),
  min_hq_level int NOT NULL DEFAULT 1 CHECK (min_hq_level BETWEEN 1 AND 30),
  target_cash bigint NOT NULL CHECK (target_cash > 0),
  target_dark_matter int NOT NULL DEFAULT 0 CHECK (target_dark_matter >= 0),
  cash_yield_per_hour bigint NOT NULL CHECK (cash_yield_per_hour >= 0),
  bullion_yield_per_day int NOT NULL DEFAULT 0 CHECK (bullion_yield_per_day >= 0),
  dividend_cap_hours int NOT NULL DEFAULT 24 CHECK (dividend_cap_hours BETWEEN 1 AND 168),
  enabled boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.sovereign_project_configs (
  project_key,
  sort_order,
  name_ar,
  name_en,
  subtitle_ar,
  subtitle_en,
  min_members,
  min_hq_level,
  target_cash,
  target_dark_matter,
  cash_yield_per_hour,
  bullion_yield_per_day,
  dividend_cap_hours
)
VALUES
  (
    'gigafactory',
    1,
    'مجمع أشباه الموصلات والرقائق',
    'Semiconductor Gigafactory',
    'أول مشروع سيادي للتحالف ينتج عائدا مستمرا من الكاش والسبائك.',
    'First sovereign alliance hub generating steady cash and bullion.',
    1,
    10,
    2500000,
    0,
    180000,
    2,
    24
  ),
  (
    'zohr_field',
    2,
    'امتياز حقل غاز ظهر الطبيعي',
    'Zohr Offshore Gas Field',
    'امتياز طاقة بحري يضاعف تدفقات السيولة الدورية للمساهمين.',
    'Offshore energy concession multiplying periodic shareholder dividends.',
    1,
    14,
    8000000,
    0,
    620000,
    4,
    24
  ),
  (
    'asteroid_mining',
    3,
    'وكالة تعدين الكويكبات الفضائية',
    'Asteroid Mining Agency',
    'مشروع تعدين مداري يدمج تمويل الكاش والمادة المظلمة لعائد فضائي.',
    'Orbital extraction project combining cash and dark matter funding.',
    1,
    18,
    22000000,
    150,
    1850000,
    8,
    24
  ),
  (
    'submarine_cables',
    4,
    'شبكة الألياف البحرية العالمية',
    'Global Submarine Cable Grid',
    'شريان اتصالات عابر للقارات يتطلب تحالفا من عضوين على الأقل.',
    'Intercontinental data backbone requiring an alliance with 2+ members.',
    2,
    22,
    55000000,
    400,
    4800000,
    12,
    24
  ),
  (
    'medical_city',
    5,
    'المدينة الطبية العالمية المتكاملة',
    'Global Integrated Medical City',
    'قمة المشاريع السيادية في KOM ويتطلب تحالفا من 3 أعضاء على الأقل.',
    'Apex sovereign KOM project requiring an alliance with 3+ members.',
    3,
    26,
    120000000,
    900,
    11000000,
    20,
    24
  )
ON CONFLICT (project_key) DO NOTHING;

ALTER TABLE public.sovereign_project_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'sovereign_project_configs' AND policyname = 'sovereign_project_configs_select_auth'
  ) THEN
    CREATE POLICY sovereign_project_configs_select_auth
      ON public.sovereign_project_configs
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.sovereign_project_configs TO authenticated;

-- 5. Per-alliance sovereign project state
CREATE TABLE IF NOT EXISTS public.alliance_sovereign_projects (
  alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  project_key text NOT NULL REFERENCES public.sovereign_project_configs(project_key) ON DELETE CASCADE,
  funded_cash bigint NOT NULL DEFAULT 0 CHECK (funded_cash >= 0),
  funded_dark_matter int NOT NULL DEFAULT 0 CHECK (funded_dark_matter >= 0),
  status text NOT NULL DEFAULT 'funding' CHECK (status IN ('funding', 'active')),
  activated_at timestamptz NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (alliance_id, project_key)
);

ALTER TABLE public.alliance_sovereign_projects ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'alliance_sovereign_projects' AND policyname = 'alliance_sovereign_projects_select_member'
  ) THEN
    CREATE POLICY alliance_sovereign_projects_select_member
      ON public.alliance_sovereign_projects
      FOR SELECT
      TO authenticated
      USING (
        EXISTS (
          SELECT 1
          FROM public.alliance_members m
          WHERE m.alliance_id = alliance_sovereign_projects.alliance_id
            AND m.user_id = auth.uid()
        )
      );
  END IF;
END
$$;

GRANT SELECT ON TABLE public.alliance_sovereign_projects TO authenticated;

-- 6. Member-level contributions & dividend claim tracking
CREATE TABLE IF NOT EXISTS public.sovereign_project_contributions (
  alliance_id uuid NOT NULL,
  project_key text NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  contributed_cash bigint NOT NULL DEFAULT 0 CHECK (contributed_cash >= 0),
  contributed_dark_matter int NOT NULL DEFAULT 0 CHECK (contributed_dark_matter >= 0),
  last_claimed_at timestamptz NULL,
  last_bullion_claimed_at timestamptz NULL,
  total_claimed_cash bigint NOT NULL DEFAULT 0 CHECK (total_claimed_cash >= 0),
  total_claimed_bullion int NOT NULL DEFAULT 0 CHECK (total_claimed_bullion >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (alliance_id, project_key, user_id),
  FOREIGN KEY (alliance_id, project_key)
    REFERENCES public.alliance_sovereign_projects(alliance_id, project_key)
    ON DELETE CASCADE
);

ALTER TABLE public.sovereign_project_contributions ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'sovereign_project_contributions' AND policyname = 'sovereign_project_contributions_select_member'
  ) THEN
    CREATE POLICY sovereign_project_contributions_select_member
      ON public.sovereign_project_contributions
      FOR SELECT
      TO authenticated
      USING (
        EXISTS (
          SELECT 1
          FROM public.alliance_members m
          WHERE m.alliance_id = sovereign_project_contributions.alliance_id
            AND m.user_id = auth.uid()
        )
      );
  END IF;
END
$$;

GRANT SELECT ON TABLE public.sovereign_project_contributions TO authenticated;

-- Add alliance tables to Supabase Realtime publication when present
DO $$
BEGIN
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.alliances;
  EXCEPTION WHEN duplicate_object THEN NULL; WHEN undefined_object THEN NULL;
  END;
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.alliance_members;
  EXCEPTION WHEN duplicate_object THEN NULL; WHEN undefined_object THEN NULL;
  END;
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.alliance_sovereign_projects;
  EXCEPTION WHEN duplicate_object THEN NULL; WHEN undefined_object THEN NULL;
  END;
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.sovereign_project_contributions;
  EXCEPTION WHEN duplicate_object THEN NULL; WHEN undefined_object THEN NULL;
  END;
END
$$;

-- 7. RPC 1: Create Alliance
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
    name,
    tag,
    description,
    leader_id,
    member_count,
    max_members,
    total_power,
    created_at,
    updated_at
  )
  VALUES (
    v_clean_name,
    v_clean_tag,
    v_clean_desc,
    v_user_id,
    1,
    v_max_members,
    v_power,
    v_now,
    v_now
  )
  RETURNING id INTO v_alliance_id;

  INSERT INTO public.alliance_members (
    alliance_id,
    user_id,
    display_name,
    account_code,
    power_score,
    role,
    joined_at
  )
  VALUES (
    v_alliance_id,
    v_user_id,
    v_display_name,
    v_account_code,
    v_power,
    'leader',
    v_now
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

-- 8. RPC 2: Join Alliance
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
    alliance_id,
    user_id,
    display_name,
    account_code,
    power_score,
    role,
    joined_at
  )
  VALUES (
    p_alliance_id,
    v_user_id,
    v_display_name,
    v_account_code,
    v_power,
    'member',
    v_now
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

-- 9. RPC 3: Leave Alliance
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
  v_glob public.economy_global_config%ROWTYPE;
  v_next_leader_id uuid;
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

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;

  DELETE FROM public.alliance_members
  WHERE alliance_id = v_member.alliance_id AND user_id = v_user_id;

  SELECT COUNT(*)::int, COALESCE(SUM(power_score), 0)::bigint
  INTO v_remaining_count, v_remaining_power
  FROM public.alliance_members
  WHERE alliance_id = v_member.alliance_id;

  IF v_remaining_count <= 0 THEN
    DELETE FROM public.alliances WHERE id = v_member.alliance_id;
  ELSE
    IF v_alliance.leader_id = v_user_id THEN
      SELECT m.user_id INTO v_next_leader_id
      FROM public.alliance_members m
      WHERE m.alliance_id = v_member.alliance_id
      ORDER BY
        CASE m.role WHEN 'officer' THEN 0 ELSE 1 END,
        (m.contributed_cash::numeric + m.contributed_dark_matter::numeric * GREATEST(1, COALESCE(v_glob.dark_matter_to_cash_rate, 25000))::numeric) DESC,
        m.joined_at ASC
      LIMIT 1;

      IF v_next_leader_id IS NOT NULL THEN
        UPDATE public.alliance_members
        SET role = 'leader'
        WHERE alliance_id = v_member.alliance_id AND user_id = v_next_leader_id;

        UPDATE public.alliances
        SET leader_id = v_next_leader_id,
            member_count = v_remaining_count,
            total_power = v_remaining_power,
            updated_at = v_now
        WHERE id = v_member.alliance_id;
      END IF;
    ELSE
      UPDATE public.alliances
      SET member_count = v_remaining_count,
          total_power = v_remaining_power,
          updated_at = v_now
      WHERE id = v_member.alliance_id;
    END IF;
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
    'left_alliance_id', v_member.alliance_id,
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

-- 10. RPC 4: Donate Cash or Dark Matter to Alliance Treasury
CREATE OR REPLACE FUNCTION public.donate_to_alliance_treasury(
  p_cash_amount bigint DEFAULT 0,
  p_dark_matter_amount int DEFAULT 0,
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
  v_cash_req bigint := GREATEST(0::bigint, COALESCE(p_cash_amount, 0));
  v_dm_req int := GREATEST(0, COALESCE(p_dark_matter_amount, 0));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_member public.alliance_members%ROWTYPE;
  v_cash_bal bigint := 0;
  v_dm_bal bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_cash_req <= 0 AND v_dm_req <= 0 THEN
    RAISE EXCEPTION 'INVALID_DONATION_AMOUNT:Specify cash or dark matter to donate';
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

  SELECT * INTO v_member
  FROM public.alliance_members m
  WHERE m.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Join an alliance first';
  END IF;

  v_cash_bal := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  v_dm_bal := COALESCE(NULLIF(v_profile_json->>'dark_matter', '')::bigint, 0);

  IF v_cash_bal < v_cash_req THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for treasury donation';
  END IF;
  IF v_dm_bal < v_dm_req THEN
    RAISE EXCEPTION 'INSUFFICIENT_DARK_MATTER:Insufficient dark matter for treasury donation';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cash_req,
      dark_matter = dark_matter - v_dm_req
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.alliances
  SET treasury_cash = treasury_cash + v_cash_req,
      treasury_dark_matter = treasury_dark_matter + v_dm_req,
      updated_at = v_now
  WHERE id = v_member.alliance_id;

  UPDATE public.alliance_members
  SET contributed_cash = contributed_cash + v_cash_req,
      contributed_dark_matter = contributed_dark_matter + v_dm_req
  WHERE alliance_id = v_member.alliance_id AND user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_member.alliance_id,
    'cash_contributed', v_cash_req,
    'dark_matter_contributed', v_dm_req,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'donate_to_alliance_treasury', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 11. RPC 5: Contribute to a Sovereign Shared Project
CREATE OR REPLACE FUNCTION public.contribute_sovereign_project(
  p_project_key text,
  p_cash_amount bigint DEFAULT 0,
  p_dark_matter_amount int DEFAULT 0,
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
  v_clean_key text := lower(trim(COALESCE(p_project_key, '')));
  v_cash_req bigint := GREATEST(0::bigint, COALESCE(p_cash_amount, 0));
  v_dm_req int := GREATEST(0, COALESCE(p_dark_matter_amount, 0));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_member public.alliance_members%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
  v_cfg public.sovereign_project_configs%ROWTYPE;
  v_proj public.alliance_sovereign_projects%ROWTYPE;
  v_owner_col text;
  v_hq_level int := 1;
  v_cash_bal bigint := 0;
  v_dm_bal bigint := 0;
  v_rem_cash bigint := 0;
  v_rem_dm int := 0;
  v_actual_cash bigint := 0;
  v_actual_dm int := 0;
  v_new_funded_cash bigint := 0;
  v_new_funded_dm int := 0;
  v_completed boolean := false;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_cash_req <= 0 AND v_dm_req <= 0 THEN
    RAISE EXCEPTION 'INVALID_DONATION_AMOUNT:Specify cash or dark matter to contribute';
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

  SELECT * INTO v_member
  FROM public.alliance_members m
  WHERE m.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Join an alliance first';
  END IF;

  SELECT * INTO v_alliance
  FROM public.alliances a
  WHERE a.id = v_member.alliance_id
  FOR UPDATE;

  SELECT * INTO v_cfg
  FROM public.sovereign_project_configs c
  WHERE c.project_key = v_clean_key AND c.enabled = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_PROJECT_KEY:Unknown sovereign project %', v_clean_key;
  END IF;

  IF v_alliance.member_count < v_cfg.min_members THEN
    RAISE EXCEPTION 'INSUFFICIENT_ALLIANCE_MEMBERS:Requires at least % alliance members', v_cfg.min_members;
  END IF;

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT COALESCE(MAX(level), 1)::int FROM public.player_buildings WHERE %I = $1 AND building_key = ''parent_hq''',
    v_owner_col
  ) INTO v_hq_level USING v_user_id;

  IF GREATEST(1, COALESCE(v_hq_level, 1)) < v_cfg.min_hq_level THEN
    RAISE EXCEPTION 'INSUFFICIENT_HQ_LEVEL:Requires Parent HQ level %', v_cfg.min_hq_level;
  END IF;

  INSERT INTO public.alliance_sovereign_projects (alliance_id, project_key)
  VALUES (v_alliance.id, v_clean_key)
  ON CONFLICT (alliance_id, project_key) DO NOTHING;

  SELECT * INTO v_proj
  FROM public.alliance_sovereign_projects p
  WHERE p.alliance_id = v_alliance.id AND p.project_key = v_clean_key
  FOR UPDATE;

  IF v_proj.status = 'active' THEN
    RAISE EXCEPTION 'PROJECT_ALREADY_ACTIVE:Sovereign project is already completed and active';
  END IF;

  v_rem_cash := GREATEST(0::bigint, v_cfg.target_cash - v_proj.funded_cash);
  v_rem_dm := GREATEST(0, v_cfg.target_dark_matter - v_proj.funded_dark_matter);

  v_actual_cash := LEAST(v_cash_req, v_rem_cash);
  v_actual_dm := LEAST(v_dm_req, v_rem_dm);

  IF v_actual_cash <= 0 AND v_actual_dm <= 0 THEN
    RAISE EXCEPTION 'INVALID_DONATION_AMOUNT:Remaining target for requested resource is already zero';
  END IF;

  v_cash_bal := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  v_dm_bal := COALESCE(NULLIF(v_profile_json->>'dark_matter', '')::bigint, 0);

  IF v_cash_bal < v_actual_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for sovereign contribution';
  END IF;
  IF v_dm_bal < v_actual_dm THEN
    RAISE EXCEPTION 'INSUFFICIENT_DARK_MATTER:Insufficient dark matter for sovereign contribution';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_actual_cash,
      dark_matter = dark_matter - v_actual_dm
  WHERE id = v_user_id OR user_id = v_user_id;

  v_new_funded_cash := v_proj.funded_cash + v_actual_cash;
  v_new_funded_dm := v_proj.funded_dark_matter + v_actual_dm;
  v_completed := (v_new_funded_cash >= v_cfg.target_cash AND v_new_funded_dm >= v_cfg.target_dark_matter);

  UPDATE public.alliance_sovereign_projects
  SET funded_cash = v_new_funded_cash,
      funded_dark_matter = v_new_funded_dm,
      status = CASE WHEN v_completed THEN 'active' ELSE 'funding' END,
      activated_at = CASE WHEN v_completed THEN v_now ELSE activated_at END,
      updated_at = v_now
  WHERE alliance_id = v_alliance.id AND project_key = v_clean_key;

  INSERT INTO public.sovereign_project_contributions (
    alliance_id,
    project_key,
    user_id,
    contributed_cash,
    contributed_dark_matter,
    updated_at
  )
  VALUES (
    v_alliance.id,
    v_clean_key,
    v_user_id,
    v_actual_cash,
    v_actual_dm,
    v_now
  )
  ON CONFLICT (alliance_id, project_key, user_id) DO UPDATE
  SET contributed_cash = public.sovereign_project_contributions.contributed_cash + EXCLUDED.contributed_cash,
      contributed_dark_matter = public.sovereign_project_contributions.contributed_dark_matter + EXCLUDED.contributed_dark_matter,
      updated_at = v_now;

  IF v_completed THEN
    UPDATE public.sovereign_project_contributions
    SET last_claimed_at = v_now,
        last_bullion_claimed_at = v_now,
        updated_at = v_now
    WHERE alliance_id = v_alliance.id AND project_key = v_clean_key;
  END IF;

  UPDATE public.alliance_members
  SET contributed_cash = contributed_cash + v_actual_cash,
      contributed_dark_matter = contributed_dark_matter + v_actual_dm
  WHERE alliance_id = v_alliance.id AND user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_alliance.id,
    'project_key', v_clean_key,
    'cash_contributed', v_actual_cash,
    'dark_matter_contributed', v_actual_dm,
    'activated', v_completed,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'contribute_sovereign_project', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 12. RPC 6: Claim Contribution-Weighted Sovereign Dividends (capped by anti-inflation guard)
CREATE OR REPLACE FUNCTION public.claim_sovereign_dividend(
  p_project_key text,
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
  v_clean_key text := lower(trim(COALESCE(p_project_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_member public.alliance_members%ROWTYPE;
  v_alliance public.alliances%ROWTYPE;
  v_cfg public.sovereign_project_configs%ROWTYPE;
  v_glob public.economy_global_config%ROWTYPE;
  v_proj public.alliance_sovereign_projects%ROWTYPE;
  v_contrib public.sovereign_project_contributions%ROWTYPE;
  v_dm_rate bigint := 25000;
  v_member_weight numeric := 0;
  v_total_weight numeric := 0;
  v_share_ratio numeric := 0;
  v_cap_seconds numeric := 86400;
  v_cash_anchor timestamptz;
  v_bullion_anchor timestamptz;
  v_cash_elapsed_s numeric := 0;
  v_bullion_elapsed_s numeric := 0;
  v_cash_gained bigint := 0;
  v_bullion_gained int := 0;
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

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT * INTO v_member
  FROM public.alliance_members m
  WHERE m.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_IN_ALLIANCE:Join an alliance first';
  END IF;

  SELECT * INTO v_alliance
  FROM public.alliances a
  WHERE a.id = v_member.alliance_id
  FOR UPDATE;

  SELECT * INTO v_cfg
  FROM public.sovereign_project_configs c
  WHERE c.project_key = v_clean_key AND c.enabled = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_PROJECT_KEY:Unknown sovereign project %', v_clean_key;
  END IF;

  IF v_alliance.member_count < v_cfg.min_members THEN
    RAISE EXCEPTION 'INSUFFICIENT_ALLIANCE_MEMBERS:Requires at least % alliance members', v_cfg.min_members;
  END IF;

  SELECT * INTO v_proj
  FROM public.alliance_sovereign_projects p
  WHERE p.alliance_id = v_alliance.id AND p.project_key = v_clean_key
  FOR UPDATE;

  IF NOT FOUND OR v_proj.status <> 'active' THEN
    RAISE EXCEPTION 'PROJECT_NOT_ACTIVE:Sovereign project has not finished funding yet';
  END IF;

  SELECT * INTO v_contrib
  FROM public.sovereign_project_contributions c
  WHERE c.alliance_id = v_alliance.id
    AND c.project_key = v_clean_key
    AND c.user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NO_PROJECT_CONTRIBUTION:Only contributors earn sovereign dividends';
  END IF;

  SELECT * INTO v_glob FROM public.economy_global_config WHERE id = 1;
  v_dm_rate := GREATEST(1::bigint, COALESCE(v_glob.dark_matter_to_cash_rate, 25000));

  v_member_weight := v_contrib.contributed_cash::numeric
    + v_contrib.contributed_dark_matter::numeric * v_dm_rate::numeric;

  IF v_member_weight <= 0 THEN
    RAISE EXCEPTION 'NO_PROJECT_CONTRIBUTION:Contribute to earn a dividend share';
  END IF;

  SELECT COALESCE(
    SUM(c.contributed_cash::numeric + c.contributed_dark_matter::numeric * v_dm_rate::numeric),
    0::numeric
  ) INTO v_total_weight
  FROM public.sovereign_project_contributions c
  WHERE c.alliance_id = v_alliance.id AND c.project_key = v_clean_key;

  IF v_total_weight <= 0 THEN
    RAISE EXCEPTION 'NO_PROJECT_CONTRIBUTION:No valid contributions recorded';
  END IF;

  v_share_ratio := v_member_weight / v_total_weight;
  v_cap_seconds := LEAST(
    GREATEST(1, v_cfg.dividend_cap_hours),
    GREATEST(1, COALESCE(v_glob.sovereign_dividend_cap_hours, 24))
  )::numeric * 3600.0;

  v_cash_anchor := COALESCE(v_contrib.last_claimed_at, v_proj.activated_at, v_now);
  v_bullion_anchor := COALESCE(v_contrib.last_bullion_claimed_at, v_contrib.last_claimed_at, v_proj.activated_at, v_now);

  v_cash_elapsed_s := LEAST(v_cap_seconds, GREATEST(0::numeric, EXTRACT(EPOCH FROM (v_now - v_cash_anchor))));
  v_bullion_elapsed_s := LEAST(v_cap_seconds, GREATEST(0::numeric, EXTRACT(EPOCH FROM (v_now - v_bullion_anchor))));

  v_cash_gained := FLOOR(
    v_cfg.cash_yield_per_hour::numeric * v_share_ratio * v_cash_elapsed_s / 3600.0
  )::bigint;
  v_bullion_gained := FLOOR(
    v_cfg.bullion_yield_per_day::numeric * v_share_ratio * v_bullion_elapsed_s / 86400.0
  )::int;

  IF v_cash_gained <= 0 AND v_bullion_gained <= 0 THEN
    RAISE EXCEPTION 'NOTHING_TO_CLAIM:Dividends are still accruing';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash + v_cash_gained,
      bullion = bullion + v_bullion_gained
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.sovereign_project_contributions
  SET last_claimed_at = CASE WHEN v_cash_gained > 0 THEN v_now ELSE last_claimed_at END,
      last_bullion_claimed_at = CASE WHEN v_bullion_gained > 0 THEN v_now ELSE last_bullion_claimed_at END,
      total_claimed_cash = total_claimed_cash + v_cash_gained,
      total_claimed_bullion = total_claimed_bullion + v_bullion_gained,
      updated_at = v_now
  WHERE alliance_id = v_alliance.id
    AND project_key = v_clean_key
    AND user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'alliance_id', v_alliance.id,
    'project_key', v_clean_key,
    'collected_cash', v_cash_gained,
    'collected_bullion', v_bullion_gained,
    'share_ratio', v_share_ratio,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_sovereign_dividend', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.create_alliance(text, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.join_alliance(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.leave_alliance(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.donate_to_alliance_treasury(bigint, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.contribute_sovereign_project(text, bigint, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_sovereign_dividend(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
