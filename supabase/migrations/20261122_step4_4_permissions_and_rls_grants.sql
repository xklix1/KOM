-- ============================================================================
-- Kings of Money (KOM) - Step 4.4
-- Idempotent Schema, Table & RPC Grants + Boot Gatekeeper Safeguards
-- ============================================================================

-- 1. Schema usage for PostgREST roles
GRANT USAGE ON SCHEMA public TO anon, authenticated;

-- 2. Boot Gatekeeper: server_now() UTC endpoint
CREATE OR REPLACE FUNCTION public.server_now()
RETURNS timestamptz
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT timezone('utc', now());
$$;

REVOKE ALL ON FUNCTION public.server_now() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.server_now() TO anon, authenticated;

-- 3. Boot Gatekeeper: system_settings public read access + default row
DO $$
BEGIN
  IF to_regclass('public.system_settings') IS NOT NULL THEN
    ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;

    GRANT SELECT ON TABLE public.system_settings TO anon, authenticated;

    DROP POLICY IF EXISTS system_settings_select_public ON public.system_settings;
    CREATE POLICY system_settings_select_public
      ON public.system_settings
      FOR SELECT
      TO anon, authenticated
      USING (true);

    IF NOT EXISTS (SELECT 1 FROM public.system_settings LIMIT 1) THEN
      BEGIN
        INSERT INTO public.system_settings (id) VALUES (1)
        ON CONFLICT DO NOTHING;
      EXCEPTION
        WHEN undefined_column THEN
          NULL;
      END;
    END IF;
  END IF;
END
$$;

-- 4. Least-privilege table grants & own-row RLS checks for authenticated players
DO $$
DECLARE
  v_read_only_tables text[] := ARRAY[
    'player_sanctions',
    'build_queue',
    'player_gear',
    'chat_messages',
    'chat_blocks',
    'chat_reports',
    'bank_transfer_settings',
    'player_device_bindings',
    'bank_transfers',
    'admin_users',
    'world_map_tiles',
    'world_map_bookmarks',
    'player_units',
    'player_city_defenses',
    'world_rallies',
    'world_rally_members',
    'world_marches',
    'battle_reports',
    'iap_products',
    'iap_transactions'
  ];
  v_tbl text;
  v_has_user_id boolean;
  v_has_id boolean;
BEGIN
  FOREACH v_tbl IN ARRAY v_read_only_tables LOOP
    IF to_regclass('public.' || v_tbl) IS NOT NULL THEN
      EXECUTE format('GRANT SELECT ON TABLE public.%I TO authenticated', v_tbl);
    END IF;
  END LOOP;

  -- player_profiles: authenticated users can read and auto-create own starter row at Boot
  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    ALTER TABLE public.player_profiles ENABLE ROW LEVEL SECURITY;
    GRANT SELECT, INSERT ON TABLE public.player_profiles TO authenticated;

    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'id'
    ) INTO v_has_id;

    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_profiles'
        AND column_name = 'user_id'
    ) INTO v_has_user_id;

    IF NOT EXISTS (
      SELECT 1 FROM pg_policies
      WHERE schemaname = 'public'
        AND tablename = 'player_profiles'
        AND cmd = 'SELECT'
    ) THEN
      IF v_has_id THEN
        CREATE POLICY player_profiles_select_own
          ON public.player_profiles
          FOR SELECT
          TO authenticated
          USING (auth.uid() = id);
      ELSIF v_has_user_id THEN
        CREATE POLICY player_profiles_select_own
          ON public.player_profiles
          FOR SELECT
          TO authenticated
          USING (auth.uid() = user_id);
      END IF;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_policies
      WHERE schemaname = 'public'
        AND tablename = 'player_profiles'
        AND cmd = 'INSERT'
    ) THEN
      IF v_has_id THEN
        CREATE POLICY player_profiles_insert_own
          ON public.player_profiles
          FOR INSERT
          TO authenticated
          WITH CHECK (auth.uid() = id);
      ELSIF v_has_user_id THEN
        CREATE POLICY player_profiles_insert_own
          ON public.player_profiles
          FOR INSERT
          TO authenticated
          WITH CHECK (auth.uid() = user_id);
      END IF;
    END IF;
  END IF;

  -- player_buildings: authenticated users can read and initialize starter buildings
  IF to_regclass('public.player_buildings') IS NOT NULL THEN
    ALTER TABLE public.player_buildings ENABLE ROW LEVEL SECURITY;
    GRANT SELECT, INSERT ON TABLE public.player_buildings TO authenticated;

    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_buildings'
        AND column_name = 'user_id'
    ) INTO v_has_user_id;

    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'player_buildings'
        AND column_name = 'player_id'
    ) INTO v_has_id;

    IF NOT EXISTS (
      SELECT 1 FROM pg_policies
      WHERE schemaname = 'public'
        AND tablename = 'player_buildings'
        AND cmd = 'SELECT'
    ) THEN
      IF v_has_user_id THEN
        CREATE POLICY player_buildings_select_own
          ON public.player_buildings
          FOR SELECT
          TO authenticated
          USING (auth.uid() = user_id);
      ELSIF v_has_id THEN
        CREATE POLICY player_buildings_select_own
          ON public.player_buildings
          FOR SELECT
          TO authenticated
          USING (auth.uid() = player_id);
      END IF;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_policies
      WHERE schemaname = 'public'
        AND tablename = 'player_buildings'
        AND cmd = 'INSERT'
    ) THEN
      IF v_has_user_id THEN
        CREATE POLICY player_buildings_insert_own
          ON public.player_buildings
          FOR INSERT
          TO authenticated
          WITH CHECK (auth.uid() = user_id);
      ELSIF v_has_id THEN
        CREATE POLICY player_buildings_insert_own
          ON public.player_buildings
          FOR INSERT
          TO authenticated
          WITH CHECK (auth.uid() = player_id);
      END IF;
    END IF;
  END IF;
END
$$;

-- 4B. Safe defaults trigger & initializer RPC for public.player_buildings
CREATE OR REPLACE FUNCTION public.resolve_player_building_category(
  p_building_key text
)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := lower(trim(COALESCE(p_building_key, '')));
  v_type_oid oid;
  v_type_kind "char";
  v_candidates text[];
  v_preferred text[];
  v_pick text;
BEGIN
  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN CASE WHEN v_clean_key = 'parent_hq' THEN 'hq' ELSE 'project' END;
  END IF;

  SELECT a.atttypid, t.typtype
  INTO v_type_oid, v_type_kind
  FROM pg_attribute a
  JOIN pg_type t ON t.oid = a.atttypid
  WHERE a.attrelid = to_regclass('public.player_buildings')
    AND a.attname = 'category'
    AND NOT a.attisdropped;

  IF v_clean_key = 'parent_hq' THEN
    v_preferred := ARRAY['hq', 'headquarters', 'parent', 'core', 'command', 'main'];
  ELSIF v_clean_key IN ('shipping_company', 'software_company') THEN
    v_preferred := ARRAY['enterprise', 'corporate', 'commercial', 'business', 'project', 'industry', 'logistics'];
  ELSE
    v_preferred := ARRAY['project', 'business', 'commercial', 'retail', 'starter', 'economic', 'production'];
  END IF;

  IF v_type_kind = 'e' THEN
    SELECT array_agg(e.enumlabel ORDER BY e.enumsortorder)
    INTO v_candidates
    FROM pg_enum e
    WHERE e.enumtypid = v_type_oid;
  ELSE
    SELECT array_agg(DISTINCT m[1])
    INTO v_candidates
    FROM pg_constraint c,
         regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''', 'g') AS m
    WHERE c.conrelid = to_regclass('public.player_buildings')
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ~* '\ycategory\y';
  END IF;

  IF v_candidates IS NOT NULL AND array_length(v_candidates, 1) > 0 THEN
    FOREACH v_pick IN ARRAY v_preferred LOOP
      IF v_pick = ANY (v_candidates) THEN
        RETURN v_pick;
      END IF;
    END LOOP;
    RETURN v_candidates[1];
  END IF;

  RETURN v_preferred[1];
END;
$$;

CREATE OR REPLACE FUNCTION public.trg_player_buildings_fill_defaults()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row jsonb := to_jsonb(NEW);
  v_patch jsonb := '{}'::jsonb;
  v_clean_key text := lower(trim(COALESCE(v_row->>'building_key', v_row->>'key', '')));
  v_tier int;
BEGIN
  IF (v_row ? 'category') AND NULLIF(trim(COALESCE(v_row->>'category', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object(
      'category',
      public.resolve_player_building_category(v_clean_key)
    );
  END IF;

  IF (v_row ? 'tier') AND NULLIF(trim(COALESCE(v_row->>'tier', '')), '') IS NULL THEN
    v_tier := CASE
      WHEN v_clean_key IN ('parent_hq', 'kiosk', 'coffee_cart') THEN 1
      WHEN v_clean_key IN ('farm', 'supermarket', 'software_company') THEN 2
      ELSE 3
    END;
    v_patch := v_patch || jsonb_build_object('tier', v_tier);
  END IF;

  IF (v_row ? 'status') AND NULLIF(trim(COALESCE(v_row->>'status', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object('status', 'idle');
  END IF;

  IF (v_row ? 'max_level') AND NULLIF(trim(COALESCE(v_row->>'max_level', '')), '') IS NULL THEN
    v_patch := v_patch || jsonb_build_object('max_level', 30);
  END IF;

  IF v_patch <> '{}'::jsonb THEN
    NEW := jsonb_populate_record(NEW, v_patch);
  END IF;

  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF to_regclass('public.player_buildings') IS NOT NULL THEN
    DROP TRIGGER IF EXISTS trg_player_buildings_fill_defaults ON public.player_buildings;
    CREATE TRIGGER trg_player_buildings_fill_defaults
      BEFORE INSERT ON public.player_buildings
      FOR EACH ROW
      EXECUTE FUNCTION public.trg_player_buildings_fill_defaults();
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.initialize_player_buildings(
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_keys text[] := ARRAY[
    'parent_hq',
    'kiosk',
    'coffee_cart',
    'farm',
    'supermarket',
    'software_company',
    'shipping_company'
  ];
  v_key text;
  v_has_user_id boolean;
  v_has_player_id boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_user_id IS NOT NULL AND p_user_id <> v_uid THEN
    RAISE EXCEPTION 'Forbidden user_id mismatch';
  END IF;

  IF to_regclass('public.player_buildings') IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'player_buildings table missing');
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'user_id'
  ) INTO v_has_user_id;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_buildings'
      AND column_name = 'player_id'
  ) INTO v_has_player_id;

  FOREACH v_key IN ARRAY v_keys LOOP
    IF v_has_user_id THEN
      INSERT INTO public.player_buildings (user_id, building_key, level)
      VALUES (v_uid, v_key, 1)
      ON CONFLICT DO NOTHING;
    ELSIF v_has_player_id THEN
      INSERT INTO public.player_buildings (player_id, building_key, level)
      VALUES (v_uid, v_key, 1)
      ON CONFLICT DO NOTHING;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok', true, 'user_id', v_uid);
END;
$$;

-- 5. Grant EXECUTE on client RPCs (preserving service_role lock on credit_verified_iap_purchase)
DO $$
DECLARE
  v_proc record;
BEGIN
  FOR v_proc IN
    SELECT
      n.nspname AS schema_name,
      p.proname AS func_name,
      pg_get_function_identity_arguments(p.oid) AS arg_list
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prokind = 'f'
      AND p.prorettype <> 'trigger'::regtype
      AND p.proname NOT IN ('credit_verified_iap_purchase')
  LOOP
    EXECUTE format(
      'GRANT EXECUTE ON FUNCTION %I.%I(%s) TO authenticated',
      v_proc.schema_name,
      v_proc.func_name,
      v_proc.arg_list
    );
  END LOOP;
END
$$;

-- 6. Ensure critical Boot & HQ tables emit Realtime updates
DO $$
DECLARE
  v_rt_tables text[] := ARRAY[
    'system_settings',
    'player_sanctions',
    'player_profiles',
    'player_buildings'
  ];
  v_tbl text;
BEGIN
  FOREACH v_tbl IN ARRAY v_rt_tables LOOP
    IF to_regclass('public.' || v_tbl) IS NOT NULL THEN
      BEGIN
        EXECUTE format(
          'ALTER PUBLICATION supabase_realtime ADD TABLE public.%I',
          v_tbl
        );
      EXCEPTION
        WHEN duplicate_object THEN NULL;
        WHEN undefined_object THEN NULL;
      END;
    END IF;
  END LOOP;
END
$$;

-- 7. Reload PostgREST schema & privileges cache immediately
NOTIFY pgrst, 'reload schema';
