-- Step 3.4: Web Admin Panel RBAC, Audit Logs, Compensations, Maintenance & Live Settings RPCs

CREATE TABLE IF NOT EXISTS public.system_settings (
  id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  is_maintenance boolean NOT NULL DEFAULT false,
  maintenance_message text NULL,
  maintenance_ends_at timestamptz NULL,
  whitelisted_devices text[] NOT NULL DEFAULT ARRAY[]::text[],
  android_min_version text NOT NULL DEFAULT '1.0.0',
  android_latest_version text NOT NULL DEFAULT '1.0.0',
  android_store_url text NULL,
  ios_min_version text NOT NULL DEFAULT '1.0.0',
  ios_latest_version text NOT NULL DEFAULT '1.0.0',
  ios_store_url text NULL,
  active_config_version text NOT NULL DEFAULT '1.0.0',
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.system_settings
  ADD COLUMN IF NOT EXISTS is_maintenance boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS maintenance_message text NULL,
  ADD COLUMN IF NOT EXISTS maintenance_ends_at timestamptz NULL,
  ADD COLUMN IF NOT EXISTS whitelisted_devices text[] NOT NULL DEFAULT ARRAY[]::text[],
  ADD COLUMN IF NOT EXISTS android_min_version text NOT NULL DEFAULT '1.0.0',
  ADD COLUMN IF NOT EXISTS android_latest_version text NOT NULL DEFAULT '1.0.0',
  ADD COLUMN IF NOT EXISTS android_store_url text NULL,
  ADD COLUMN IF NOT EXISTS ios_min_version text NOT NULL DEFAULT '1.0.0',
  ADD COLUMN IF NOT EXISTS ios_latest_version text NOT NULL DEFAULT '1.0.0',
  ADD COLUMN IF NOT EXISTS ios_store_url text NULL,
  ADD COLUMN IF NOT EXISTS active_config_version text NOT NULL DEFAULT '1.0.0',
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT timezone('utc', now());

INSERT INTO public.system_settings (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'system_settings'
      AND cmd = 'SELECT'
  ) THEN
    CREATE POLICY system_settings_select_public
      ON public.system_settings
      FOR SELECT
      TO anon, authenticated
      USING (true);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.player_sanctions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  device_id text NULL,
  sanction_type text NOT NULL CHECK (sanction_type IN ('ban', 'device_ban', 'mute', 'transfer_freeze')),
  reason text NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  expires_at timestamptz NULL,
  issued_by uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  revoked_at timestamptz NULL,
  revoked_by uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  revoke_note text NULL,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.player_sanctions
  ALTER COLUMN user_id DROP NOT NULL;

ALTER TABLE public.player_sanctions
  ADD COLUMN IF NOT EXISTS device_id text NULL,
  ADD COLUMN IF NOT EXISTS sanction_type text NOT NULL DEFAULT 'ban',
  ADD COLUMN IF NOT EXISTS reason text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS expires_at timestamptz NULL,
  ADD COLUMN IF NOT EXISTS issued_by uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS revoked_at timestamptz NULL,
  ADD COLUMN IF NOT EXISTS revoked_by uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS revoke_note text NULL,
  ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT timezone('utc', now());

ALTER TABLE public.player_sanctions ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'player_sanctions'
      AND cmd = 'SELECT'
  ) THEN
    CREATE POLICY player_sanctions_select_own
      ON public.player_sanctions
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.mutation_idempotency_keys (
  idempotency_key uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  action text NOT NULL,
  response jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.mutation_idempotency_keys ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.admin_users (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL,
  role text NOT NULL DEFAULT 'moderator' CHECK (role IN ('super_admin', 'moderator', 'support')),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.admin_users ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'admin_users'
      AND policyname = 'admin_users_select_own'
  ) THEN
    CREATE POLICY admin_users_select_own
      ON public.admin_users
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.admin_audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  admin_email text NOT NULL,
  action text NOT NULL,
  target_type text NOT NULL,
  target_id text NULL,
  payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE INDEX IF NOT EXISTS idx_admin_audit_logs_created
  ON public.admin_audit_logs (created_at DESC);

ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.player_compensations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  idempotency_key uuid NOT NULL UNIQUE,
  admin_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  admin_email text NOT NULL,
  target_scope text NOT NULL CHECK (target_scope IN ('single_player', 'all_players')),
  target_user_id uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  target_account_code text NULL,
  cash_amount bigint NOT NULL DEFAULT 0 CHECK (cash_amount >= 0),
  bullion_amount bigint NOT NULL DEFAULT 0 CHECK (bullion_amount >= 0),
  title text NOT NULL,
  reason text NOT NULL,
  recipients_count int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  CONSTRAINT player_compensations_positive_reward CHECK (cash_amount > 0 OR bullion_amount > 0)
);

CREATE INDEX IF NOT EXISTS idx_player_compensations_created
  ON public.player_compensations (created_at DESC);

ALTER TABLE public.player_compensations ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.require_admin(
  p_allowed_roles text[] DEFAULT ARRAY['super_admin', 'moderator', 'support']
)
RETURNS TABLE (
  admin_user_id uuid,
  admin_email text,
  admin_role text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_admin public.admin_users%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED:Authentication required';
  END IF;

  SELECT *
  INTO v_admin
  FROM public.admin_users a
  WHERE a.user_id = v_uid
    AND a.is_active = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ADMIN_FORBIDDEN:Account does not hold active admin access';
  END IF;

  IF p_allowed_roles IS NOT NULL AND NOT (v_admin.role = ANY(p_allowed_roles)) THEN
    RAISE EXCEPTION 'ADMIN_ROLE_DENIED:Role % cannot perform this operation', v_admin.role;
  END IF;

  admin_user_id := v_admin.user_id;
  admin_email := v_admin.email;
  admin_role := v_admin.role;
  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_whoami()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_admin public.admin_users%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object(
      'is_admin', false,
      'user_id', NULL,
      'email', NULL,
      'role', NULL
    );
  END IF;

  SELECT *
  INTO v_admin
  FROM public.admin_users a
  WHERE a.user_id = v_uid
    AND a.is_active = true;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'is_admin', false,
      'user_id', v_uid,
      'email', NULL,
      'role', NULL
    );
  END IF;

  RETURN jsonb_build_object(
    'is_admin', true,
    'user_id', v_admin.user_id,
    'email', v_admin.email,
    'role', v_admin.role
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_get_dashboard_summary()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_total_players int := 0;
  v_active_sanctions int := 0;
  v_open_chat_reports int := 0;
  v_transfers_24h_count int := 0;
  v_tax_burned_24h bigint := 0;
  v_compensations_count int := 0;
  v_sys jsonb := '{}'::jsonb;
  v_bank jsonb := '{}'::jsonb;
  v_recent_logs jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin();

  SELECT COUNT(*)::int INTO v_total_players FROM public.player_profiles;

  SELECT COUNT(*)::int
  INTO v_active_sanctions
  FROM public.player_sanctions s
  WHERE s.is_active = true
    AND s.revoked_at IS NULL
    AND (s.expires_at IS NULL OR s.expires_at > v_now);

  SELECT COUNT(*)::int
  INTO v_open_chat_reports
  FROM public.chat_reports r
  WHERE r.status = 'open';

  SELECT
    COUNT(*)::int,
    COALESCE(SUM(t.tax_burned), 0)::bigint
  INTO v_transfers_24h_count, v_tax_burned_24h
  FROM public.bank_transfers t
  WHERE t.status = 'completed'
    AND t.created_at >= v_now - interval '24 hours';

  SELECT COUNT(*)::int INTO v_compensations_count FROM public.player_compensations;

  SELECT COALESCE(to_jsonb(s), '{}'::jsonb)
  INTO v_sys
  FROM public.system_settings s
  WHERE s.id = 1;

  SELECT COALESCE(to_jsonb(b), '{}'::jsonb)
  INTO v_bank
  FROM public.bank_transfer_settings b
  WHERE b.id = 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(l)), '[]'::jsonb)
  INTO v_recent_logs
  FROM (
    SELECT *
    FROM public.admin_audit_logs
    ORDER BY created_at DESC
    LIMIT 8
  ) l;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'total_players', v_total_players,
    'active_sanctions', v_active_sanctions,
    'open_chat_reports', v_open_chat_reports,
    'transfers_24h_count', v_transfers_24h_count,
    'tax_burned_24h', v_tax_burned_24h,
    'compensations_count', v_compensations_count,
    'system_settings', v_sys,
    'bank_settings', v_bank,
    'recent_audit_logs', v_recent_logs
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_system_settings(
  p_is_maintenance boolean,
  p_maintenance_message text,
  p_maintenance_ends_at timestamptz,
  p_whitelisted_devices text[],
  p_android_min_version text,
  p_android_latest_version text,
  p_android_store_url text,
  p_ios_min_version text,
  p_ios_latest_version text,
  p_ios_store_url text,
  p_active_config_version text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_clean_whitelist text[];
  v_updated public.system_settings%ROWTYPE;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin']);

  SELECT COALESCE(array_agg(DISTINCT trim(d)), ARRAY[]::text[])
  INTO v_clean_whitelist
  FROM unnest(COALESCE(p_whitelisted_devices, ARRAY[]::text[])) d
  WHERE trim(d) <> '';

  INSERT INTO public.system_settings (id) VALUES (1)
  ON CONFLICT (id) DO NOTHING;

  UPDATE public.system_settings
  SET
    is_maintenance = COALESCE(p_is_maintenance, false),
    maintenance_message = NULLIF(trim(COALESCE(p_maintenance_message, '')), ''),
    maintenance_ends_at = p_maintenance_ends_at,
    whitelisted_devices = v_clean_whitelist,
    android_min_version = COALESCE(NULLIF(trim(p_android_min_version), ''), '1.0.0'),
    android_latest_version = COALESCE(NULLIF(trim(p_android_latest_version), ''), '1.0.0'),
    android_store_url = NULLIF(trim(COALESCE(p_android_store_url, '')), ''),
    ios_min_version = COALESCE(NULLIF(trim(p_ios_min_version), ''), '1.0.0'),
    ios_latest_version = COALESCE(NULLIF(trim(p_ios_latest_version), ''), '1.0.0'),
    ios_store_url = NULLIF(trim(COALESCE(p_ios_store_url, '')), ''),
    active_config_version = COALESCE(NULLIF(trim(p_active_config_version), ''), '1.0.0'),
    updated_at = v_now
  WHERE id = 1
  RETURNING * INTO v_updated;

  INSERT INTO public.admin_audit_logs (
    admin_user_id,
    admin_email,
    action,
    target_type,
    target_id,
    payload
  )
  VALUES (
    v_admin.admin_user_id,
    v_admin.admin_email,
    'update_system_settings',
    'system_settings',
    '1',
    to_jsonb(v_updated)
  );

  RETURN to_jsonb(v_updated);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_bank_settings(
  p_is_enabled boolean,
  p_min_account_age_hours int,
  p_min_hq_level int,
  p_min_transfer_amount int,
  p_max_single_transfer_amount int,
  p_tax_bps int,
  p_daily_send_cap int,
  p_daily_receive_cap int,
  p_daily_transfer_count_limit int,
  p_transfer_cooldown_seconds int,
  p_enforce_device_protection boolean,
  p_enforce_ip_protection boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_updated public.bank_transfer_settings%ROWTYPE;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin']);

  IF p_min_hq_level < 1 OR p_min_hq_level > 30 THEN
    RAISE EXCEPTION 'min_hq_level must be between 1 and 30';
  END IF;
  IF p_min_transfer_amount < 1 OR p_max_single_transfer_amount < p_min_transfer_amount THEN
    RAISE EXCEPTION 'Invalid single transfer bounds';
  END IF;
  IF p_tax_bps < 0 OR p_tax_bps > 5000 THEN
    RAISE EXCEPTION 'tax_bps must be between 0 and 5000';
  END IF;
  IF p_daily_transfer_count_limit < 1 THEN
    RAISE EXCEPTION 'daily_transfer_count_limit must be at least 1';
  END IF;

  INSERT INTO public.bank_transfer_settings (id) VALUES (1)
  ON CONFLICT (id) DO NOTHING;

  UPDATE public.bank_transfer_settings
  SET
    is_enabled = COALESCE(p_is_enabled, true),
    min_account_age_hours = GREATEST(0, p_min_account_age_hours),
    min_hq_level = p_min_hq_level,
    min_transfer_amount = p_min_transfer_amount,
    max_single_transfer_amount = p_max_single_transfer_amount,
    tax_bps = p_tax_bps,
    daily_send_cap = GREATEST(0, p_daily_send_cap),
    daily_receive_cap = GREATEST(0, p_daily_receive_cap),
    daily_transfer_count_limit = p_daily_transfer_count_limit,
    transfer_cooldown_seconds = GREATEST(0, p_transfer_cooldown_seconds),
    enforce_device_protection = COALESCE(p_enforce_device_protection, true),
    enforce_ip_protection = COALESCE(p_enforce_ip_protection, true),
    updated_at = v_now
  WHERE id = 1
  RETURNING * INTO v_updated;

  INSERT INTO public.admin_audit_logs (
    admin_user_id,
    admin_email,
    action,
    target_type,
    target_id,
    payload
  )
  VALUES (
    v_admin.admin_user_id,
    v_admin.admin_email,
    'update_bank_settings',
    'bank_transfer_settings',
    '1',
    to_jsonb(v_updated)
  );

  RETURN to_jsonb(v_updated);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_profanity_terms()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_rows jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin', 'moderator']);

  SELECT COALESCE(jsonb_agg(to_jsonb(t)), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT term, is_active, created_at
    FROM public.chat_profanity_terms
    ORDER BY created_at DESC, term ASC
  ) t;

  RETURN v_rows;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_upsert_profanity_term(
  p_term text,
  p_is_active boolean DEFAULT true
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_clean_term text := lower(trim(COALESCE(p_term, '')));
  v_row public.chat_profanity_terms%ROWTYPE;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin', 'moderator']);

  IF v_clean_term = '' THEN
    RAISE EXCEPTION 'Profanity term cannot be empty';
  END IF;

  INSERT INTO public.chat_profanity_terms (term, is_active)
  VALUES (v_clean_term, COALESCE(p_is_active, true))
  ON CONFLICT (term) DO UPDATE
  SET is_active = EXCLUDED.is_active
  RETURNING * INTO v_row;

  INSERT INTO public.admin_audit_logs (
    admin_user_id,
    admin_email,
    action,
    target_type,
    target_id,
    payload
  )
  VALUES (
    v_admin.admin_user_id,
    v_admin.admin_email,
    'upsert_profanity_term',
    'chat_profanity_terms',
    v_clean_term,
    to_jsonb(v_row)
  );

  RETURN to_jsonb(v_row);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_search_players(
  p_query text DEFAULT '',
  p_limit int DEFAULT 20
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_clean text := trim(COALESCE(p_query, ''));
  v_safe_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 20)));
  v_rows jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin();

  SELECT COALESCE(jsonb_agg(item), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT jsonb_build_object(
      'id', p.id,
      'account_code', COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(p.id::text, 1, 8))),
      'display_name', COALESCE(NULLIF(to_jsonb(p)->>'company_name', ''), NULLIF(to_jsonb(p)->>'display_name', ''), 'شركة ناشئة'),
      'hq_level', GREATEST(
        COALESCE(NULLIF(to_jsonb(p)->>'hq_level', '')::int, 1),
        COALESCE((SELECT MAX(b.level) FROM public.player_buildings b WHERE b.user_id = p.id AND b.building_key = 'parent_hq'), 1)
      ),
      'cash', COALESCE(NULLIF(to_jsonb(p)->>'cash', '')::bigint, 0),
      'bullion', COALESCE(NULLIF(to_jsonb(p)->>'bullion', '')::bigint, 0),
      'power_score', COALESCE(NULLIF(to_jsonb(p)->>'power_score', '')::bigint, 0),
      'created_at', COALESCE(NULLIF(to_jsonb(p)->>'created_at', '')::timestamptz, p.created_at),
      'device_ids', COALESCE((
        SELECT jsonb_agg(db.device_id ORDER BY db.last_seen_at DESC)
        FROM public.player_device_bindings db
        WHERE db.user_id = p.id
      ), '[]'::jsonb),
      'active_sanctions_count', (
        SELECT COUNT(*)::int
        FROM public.player_sanctions s
        WHERE s.user_id = p.id
          AND s.is_active = true
          AND s.revoked_at IS NULL
          AND (s.expires_at IS NULL OR s.expires_at > v_now)
      )
    ) AS item
    FROM public.player_profiles p
    WHERE v_clean = ''
       OR p.id::text ILIKE '%' || v_clean || '%'
       OR COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(p.id::text, 1, 8))) ILIKE '%' || v_clean || '%'
       OR COALESCE(NULLIF(to_jsonb(p)->>'company_name', ''), NULLIF(to_jsonb(p)->>'display_name', ''), '') ILIKE '%' || v_clean || '%'
    ORDER BY p.created_at DESC NULLS LAST
    LIMIT v_safe_limit
  ) sub;

  RETURN v_rows;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_sanctions(
  p_sanction_type text DEFAULT NULL,
  p_active_only boolean DEFAULT true,
  p_limit int DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_safe_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 50)));
  v_rows jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin();

  SELECT COALESCE(jsonb_agg(item), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT jsonb_build_object(
      'id', s.id,
      'user_id', s.user_id,
      'device_id', s.device_id,
      'player_name', COALESCE(
        NULLIF(to_jsonb(p)->>'company_name', ''),
        NULLIF(to_jsonb(p)->>'display_name', ''),
        'حساب محدد'
      ),
      'account_code', CASE
        WHEN s.user_id IS NULL THEN NULL
        ELSE COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(s.user_id::text, 1, 8)))
      END,
      'sanction_type', s.sanction_type,
      'reason', s.reason,
      'is_active', s.is_active AND s.revoked_at IS NULL AND (s.expires_at IS NULL OR s.expires_at > v_now),
      'expires_at', s.expires_at,
      'revoked_at', s.revoked_at,
      'revoke_note', s.revoke_note,
      'created_at', s.created_at
    ) AS item
    FROM public.player_sanctions s
    LEFT JOIN public.player_profiles p ON p.id = s.user_id
    WHERE (p_sanction_type IS NULL OR p_sanction_type = '' OR s.sanction_type = p_sanction_type)
      AND (
        NOT COALESCE(p_active_only, true)
        OR (s.is_active = true AND s.revoked_at IS NULL AND (s.expires_at IS NULL OR s.expires_at > v_now))
      )
    ORDER BY s.created_at DESC
    LIMIT v_safe_limit
  ) sub;

  RETURN v_rows;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_issue_sanction(
  p_user_id uuid DEFAULT NULL,
  p_device_id text DEFAULT NULL,
  p_sanction_type text DEFAULT 'ban',
  p_reason text DEFAULT '',
  p_duration_hours int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_sanction_type, '')));
  v_clean_reason text := trim(COALESCE(p_reason, ''));
  v_clean_device text := NULLIF(trim(COALESCE(p_device_id, '')), '');
  v_expires_at timestamptz := NULL;
  v_inserted public.player_sanctions%ROWTYPE;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin', 'moderator']);

  IF v_clean_type NOT IN ('ban', 'device_ban', 'mute', 'transfer_freeze') THEN
    RAISE EXCEPTION 'Invalid sanction type: %', v_clean_type;
  END IF;

  IF v_clean_reason = '' THEN
    RAISE EXCEPTION 'Sanction reason is required';
  END IF;

  IF v_clean_type = 'device_ban' AND v_clean_device IS NULL THEN
    RAISE EXCEPTION 'device_id is required for device_ban';
  END IF;

  IF v_clean_type <> 'device_ban' AND p_user_id IS NULL THEN
    RAISE EXCEPTION 'user_id is required for this sanction type';
  END IF;

  IF p_duration_hours IS NOT NULL AND p_duration_hours > 0 THEN
    v_expires_at := v_now + make_interval(hours => p_duration_hours);
  END IF;

  INSERT INTO public.player_sanctions (
    user_id,
    device_id,
    sanction_type,
    reason,
    is_active,
    expires_at,
    issued_by,
    created_at
  )
  VALUES (
    p_user_id,
    v_clean_device,
    v_clean_type,
    v_clean_reason,
    true,
    v_expires_at,
    v_admin.admin_user_id,
    v_now
  )
  RETURNING * INTO v_inserted;

  INSERT INTO public.admin_audit_logs (
    admin_user_id,
    admin_email,
    action,
    target_type,
    target_id,
    payload
  )
  VALUES (
    v_admin.admin_user_id,
    v_admin.admin_email,
    'issue_sanction',
    'player_sanctions',
    v_inserted.id::text,
    to_jsonb(v_inserted)
  );

  RETURN to_jsonb(v_inserted);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_revoke_sanction(
  p_sanction_id uuid,
  p_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_updated public.player_sanctions%ROWTYPE;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin', 'moderator']);

  UPDATE public.player_sanctions
  SET
    is_active = false,
    revoked_at = v_now,
    revoked_by = v_admin.admin_user_id,
    revoke_note = NULLIF(trim(COALESCE(p_note, '')), '')
  WHERE id = p_sanction_id
  RETURNING * INTO v_updated;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sanction not found';
  END IF;

  INSERT INTO public.admin_audit_logs (
    admin_user_id,
    admin_email,
    action,
    target_type,
    target_id,
    payload
  )
  VALUES (
    v_admin.admin_user_id,
    v_admin.admin_email,
    'revoke_sanction',
    'player_sanctions',
    p_sanction_id::text,
    jsonb_build_object('note', v_updated.revoke_note)
  );

  RETURN to_jsonb(v_updated);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_chat_reports(
  p_status text DEFAULT 'open',
  p_limit int DEFAULT 40
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_safe_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 40)));
  v_rows jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin();

  SELECT COALESCE(jsonb_agg(item), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT jsonb_build_object(
      'id', r.id,
      'reporter_id', r.reporter_id,
      'reported_user_id', r.reported_user_id,
      'reported_name', COALESCE(m.sender_name, 'لاعب'),
      'reported_account_code', COALESCE(m.sender_account_code, 'KOM-' || upper(substr(r.reported_user_id::text, 1, 8))),
      'message_id', r.message_id,
      'message_body', COALESCE(m.body, ''),
      'channel', r.channel,
      'reason', r.reason,
      'details', r.details,
      'status', r.status,
      'created_at', r.created_at
    ) AS item
    FROM public.chat_reports r
    LEFT JOIN public.chat_messages m ON m.id = r.message_id
    WHERE (p_status IS NULL OR p_status = '' OR r.status = p_status)
    ORDER BY r.created_at DESC
    LIMIT v_safe_limit
  ) sub;

  RETURN v_rows;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_resolve_chat_report(
  p_report_id uuid,
  p_status text DEFAULT 'resolved'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_clean_status text := lower(trim(COALESCE(p_status, '')));
  v_updated public.chat_reports%ROWTYPE;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin', 'moderator']);

  IF v_clean_status NOT IN ('resolved', 'dismissed') THEN
    RAISE EXCEPTION 'Invalid report resolution status';
  END IF;

  UPDATE public.chat_reports
  SET status = v_clean_status
  WHERE id = p_report_id
  RETURNING * INTO v_updated;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Chat report not found';
  END IF;

  INSERT INTO public.admin_audit_logs (
    admin_user_id,
    admin_email,
    action,
    target_type,
    target_id,
    payload
  )
  VALUES (
    v_admin.admin_user_id,
    v_admin.admin_email,
    'resolve_chat_report',
    'chat_reports',
    p_report_id::text,
    jsonb_build_object('status', v_clean_status, 'reported_user_id', v_updated.reported_user_id)
  );

  RETURN to_jsonb(v_updated);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_send_compensation(
  p_target_scope text,
  p_target_account_code text,
  p_cash_amount bigint,
  p_bullion_amount bigint,
  p_title text,
  p_reason text,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_now timestamptz := timezone('utc', now());
  v_clean_scope text := lower(trim(COALESCE(p_target_scope, '')));
  v_clean_code text := upper(trim(COALESCE(p_target_account_code, '')));
  v_clean_title text := trim(COALESCE(p_title, ''));
  v_clean_reason text := trim(COALESCE(p_reason, ''));
  v_cash bigint := GREATEST(0, COALESCE(p_cash_amount, 0));
  v_bullion bigint := GREATEST(0, COALESCE(p_bullion_amount, 0));
  v_existing_idem record;
  v_target_user_id uuid := NULL;
  v_resolved_code text := NULL;
  v_recipients_count int := 0;
  v_inserted public.player_compensations%ROWTYPE;
  v_result jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin(ARRAY['super_admin', 'support']);

  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;

  SELECT m.user_id, m.response
  INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key;

  IF FOUND THEN
    IF v_existing_idem.user_id <> v_admin.admin_user_id THEN
      RAISE EXCEPTION 'Idempotency key belongs to another admin user';
    END IF;
    RETURN v_existing_idem.response;
  END IF;

  IF v_clean_scope NOT IN ('single_player', 'all_players') THEN
    RAISE EXCEPTION 'Invalid compensation scope';
  END IF;

  IF v_cash <= 0 AND v_bullion <= 0 THEN
    RAISE EXCEPTION 'Cash or bullion reward must be positive';
  END IF;

  IF v_clean_title = '' OR v_clean_reason = '' THEN
    RAISE EXCEPTION 'Compensation title and reason are required';
  END IF;

  IF v_clean_scope = 'single_player' THEN
    IF v_clean_code = '' THEN
      RAISE EXCEPTION 'Target player account code is required';
    END IF;

    SELECT
      p.id,
      COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(p.id::text, 1, 8)))
    INTO v_target_user_id, v_resolved_code
    FROM public.player_profiles p
    WHERE upper(
      COALESCE(NULLIF(to_jsonb(p)->>'account_code', ''), 'KOM-' || upper(substr(p.id::text, 1, 8)))
    ) = v_clean_code
       OR upper(p.id::text) = v_clean_code
    LIMIT 1
    FOR UPDATE;

    IF v_target_user_id IS NULL THEN
      RAISE EXCEPTION 'Target player account not found';
    END IF;

    UPDATE public.player_profiles
    SET
      cash = cash + v_cash,
      bullion = bullion + v_bullion
    WHERE id = v_target_user_id;

    v_recipients_count := 1;
  ELSE
    PERFORM p.id
    FROM public.player_profiles p
    ORDER BY p.id ASC
    FOR UPDATE;

    UPDATE public.player_profiles
    SET
      cash = cash + v_cash,
      bullion = bullion + v_bullion;

    GET DIAGNOSTICS v_recipients_count = ROW_COUNT;
    v_resolved_code := 'ALL_PLAYERS';
  END IF;

  INSERT INTO public.player_compensations (
    idempotency_key,
    admin_user_id,
    admin_email,
    target_scope,
    target_user_id,
    target_account_code,
    cash_amount,
    bullion_amount,
    title,
    reason,
    recipients_count,
    created_at
  )
  VALUES (
    p_idempotency_key,
    v_admin.admin_user_id,
    v_admin.admin_email,
    v_clean_scope,
    v_target_user_id,
    v_resolved_code,
    v_cash,
    v_bullion,
    v_clean_title,
    v_clean_reason,
    v_recipients_count,
    v_now
  )
  RETURNING * INTO v_inserted;

  INSERT INTO public.admin_audit_logs (
    admin_user_id,
    admin_email,
    action,
    target_type,
    target_id,
    payload
  )
  VALUES (
    v_admin.admin_user_id,
    v_admin.admin_email,
    'send_compensation',
    'player_compensations',
    v_inserted.id::text,
    to_jsonb(v_inserted)
  );

  v_result := to_jsonb(v_inserted);

  INSERT INTO public.mutation_idempotency_keys (
    idempotency_key,
    user_id,
    action,
    response
  )
  VALUES (
    p_idempotency_key,
    v_admin.admin_user_id,
    'admin_send_compensation',
    v_result
  );

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_compensations(p_limit int DEFAULT 30)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_safe_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 30)));
  v_rows jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin();

  SELECT COALESCE(jsonb_agg(to_jsonb(c)), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT *
    FROM public.player_compensations
    ORDER BY created_at DESC
    LIMIT v_safe_limit
  ) c;

  RETURN v_rows;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_audit_logs(p_limit int DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin record;
  v_safe_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 50)));
  v_rows jsonb := '[]'::jsonb;
BEGIN
  SELECT * INTO v_admin FROM public.require_admin();

  SELECT COALESCE(jsonb_agg(to_jsonb(l)), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT *
    FROM public.admin_audit_logs
    ORDER BY created_at DESC
    LIMIT v_safe_limit
  ) l;

  RETURN v_rows;
END;
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'system_settings'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.system_settings;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'player_sanctions'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.player_sanctions;
    END IF;
  END IF;
END
$$;

-- Promote an existing Supabase Auth user to Super Admin (run manually with your real email):
-- INSERT INTO public.admin_users (user_id, email, role, is_active)
-- SELECT id, email, 'super_admin', true
-- FROM auth.users
-- WHERE email = 'admin@yourdomain.com'
-- ON CONFLICT (user_id) DO UPDATE SET role = 'super_admin', is_active = true;
