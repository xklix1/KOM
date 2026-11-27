-- Step 3.3: Controlled P2P Bank Transfers, Device/IP Anti-Abuse Bindings, Daily Caps, Burn Tax Sink, and Atomic RPCs

CREATE TABLE IF NOT EXISTS public.mutation_idempotency_keys (
  idempotency_key uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  action text NOT NULL,
  response jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.mutation_idempotency_keys ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.bank_transfer_settings (
  id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  is_enabled boolean NOT NULL DEFAULT true,
  min_account_age_hours int NOT NULL DEFAULT 24 CHECK (min_account_age_hours >= 0),
  min_hq_level int NOT NULL DEFAULT 3 CHECK (min_hq_level BETWEEN 1 AND 30),
  min_transfer_amount int NOT NULL DEFAULT 500 CHECK (min_transfer_amount >= 1),
  max_single_transfer_amount int NOT NULL DEFAULT 500000 CHECK (max_single_transfer_amount >= min_transfer_amount),
  tax_bps int NOT NULL DEFAULT 800 CHECK (tax_bps BETWEEN 0 AND 5000),
  daily_send_cap int NOT NULL DEFAULT 1000000 CHECK (daily_send_cap >= 0),
  daily_receive_cap int NOT NULL DEFAULT 1000000 CHECK (daily_receive_cap >= 0),
  daily_transfer_count_limit int NOT NULL DEFAULT 5 CHECK (daily_transfer_count_limit >= 1),
  transfer_cooldown_seconds int NOT NULL DEFAULT 300 CHECK (transfer_cooldown_seconds >= 0),
  enforce_device_protection boolean NOT NULL DEFAULT true,
  enforce_ip_protection boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

INSERT INTO public.bank_transfer_settings (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.bank_transfer_settings ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'bank_transfer_settings'
      AND policyname = 'bank_transfer_settings_select_authenticated'
  ) THEN
    CREATE POLICY bank_transfer_settings_select_authenticated
      ON public.bank_transfer_settings
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.player_device_bindings (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  device_id text NOT NULL CHECK (char_length(trim(device_id)) BETWEEN 4 AND 128),
  last_ip_hash text NULL,
  first_seen_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  last_seen_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (user_id, device_id)
);

CREATE INDEX IF NOT EXISTS idx_player_device_bindings_device
  ON public.player_device_bindings (device_id);

CREATE INDEX IF NOT EXISTS idx_player_device_bindings_ip
  ON public.player_device_bindings (last_ip_hash)
  WHERE last_ip_hash IS NOT NULL;

ALTER TABLE public.player_device_bindings ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'player_device_bindings'
      AND policyname = 'player_device_bindings_select_own'
  ) THEN
    CREATE POLICY player_device_bindings_select_own
      ON public.player_device_bindings
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.bank_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  idempotency_key uuid NOT NULL UNIQUE,
  sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sender_name text NOT NULL,
  sender_account_code text NOT NULL,
  recipient_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  recipient_name text NOT NULL,
  recipient_account_code text NOT NULL,
  gross_amount bigint NOT NULL CHECK (gross_amount > 0),
  tax_bps int NOT NULL CHECK (tax_bps >= 0),
  tax_burned bigint NOT NULL CHECK (tax_burned >= 0),
  net_amount bigint NOT NULL CHECK (net_amount > 0),
  note text NULL CHECK (note IS NULL OR char_length(note) <= 120),
  sender_device_id text NOT NULL,
  sender_ip_hash text NULL,
  status text NOT NULL DEFAULT 'completed' CHECK (status IN ('completed', 'reversed')),
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  CONSTRAINT bank_transfers_no_self CHECK (sender_id <> recipient_id),
  CONSTRAINT bank_transfers_math_check CHECK (gross_amount = tax_burned + net_amount)
);

CREATE INDEX IF NOT EXISTS idx_bank_transfers_sender_created
  ON public.bank_transfers (sender_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_bank_transfers_recipient_created
  ON public.bank_transfers (recipient_id, created_at DESC);

ALTER TABLE public.bank_transfers ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'bank_transfers'
      AND policyname = 'bank_transfers_select_participant'
  ) THEN
    CREATE POLICY bank_transfers_select_participant
      ON public.bank_transfers
      FOR SELECT
      TO authenticated
      USING (auth.uid() = sender_id OR auth.uid() = recipient_id);
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.extract_client_ip_hash()
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_headers jsonb;
  v_raw_ip text;
  v_clean_ip text;
BEGIN
  v_headers := NULLIF(current_setting('request.headers', true), '')::jsonb;
  IF v_headers IS NULL THEN
    RETURN NULL;
  END IF;

  v_raw_ip := COALESCE(
    NULLIF(trim(COALESCE(v_headers->>'cf-connecting-ip', '')), ''),
    NULLIF(trim(split_part(COALESCE(v_headers->>'x-forwarded-for', ''), ',', 1)), ''),
    NULLIF(trim(COALESCE(v_headers->>'x-real-ip', '')), '')
  );

  IF v_raw_ip IS NULL OR v_raw_ip = '' THEN
    RETURN NULL;
  END IF;

  v_clean_ip := lower(trim(v_raw_ip));
  RETURN encode(sha256(convert_to(v_clean_ip, 'UTF8')), 'hex');
EXCEPTION
  WHEN OTHERS THEN
    RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.register_player_device(p_device_id text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_clean_device_id text := trim(COALESCE(p_device_id, ''));
  v_ip_hash text := public.extract_client_ip_hash();
  v_now timestamptz := timezone('utc', now());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF char_length(v_clean_device_id) < 4 OR char_length(v_clean_device_id) > 128 THEN
    RAISE EXCEPTION 'Invalid device identifier';
  END IF;

  INSERT INTO public.player_device_bindings (
    user_id,
    device_id,
    last_ip_hash,
    first_seen_at,
    last_seen_at
  )
  VALUES (
    v_user_id,
    v_clean_device_id,
    v_ip_hash,
    v_now,
    v_now
  )
  ON CONFLICT (user_id, device_id) DO UPDATE
  SET
    last_ip_hash = COALESCE(EXCLUDED.last_ip_hash, public.player_device_bindings.last_ip_hash),
    last_seen_at = EXCLUDED.last_seen_at;

  RETURN jsonb_build_object(
    'success', true,
    'device_id', v_clean_device_id,
    'seen_at_utc', v_now
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_bank_status(p_device_id text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_utc_day_start timestamptz := date_trunc('day', v_now AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  v_clean_device_id text := trim(COALESCE(p_device_id, ''));
  v_ip_hash text := public.extract_client_ip_hash();
  v_settings public.bank_transfer_settings%ROWTYPE;
  v_profile_json jsonb;
  v_building_hq_level int := 1;
  v_effective_hq_level int := 1;
  v_created_at timestamptz;
  v_account_age_hours int := 0;
  v_daily_sent_amount bigint := 0;
  v_daily_send_count int := 0;
  v_daily_received_amount bigint := 0;
  v_last_sent_at timestamptz;
  v_cooldown_ends_at timestamptz;
  v_sanction record;
  v_is_frozen boolean := false;
  v_freeze_reason text := NULL;
  v_freeze_expires_at timestamptz := NULL;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF char_length(v_clean_device_id) BETWEEN 4 AND 128 THEN
    INSERT INTO public.player_device_bindings (
      user_id,
      device_id,
      last_ip_hash,
      first_seen_at,
      last_seen_at
    )
    VALUES (
      v_user_id,
      v_clean_device_id,
      v_ip_hash,
      v_now,
      v_now
    )
    ON CONFLICT (user_id, device_id) DO UPDATE
    SET
      last_ip_hash = COALESCE(EXCLUDED.last_ip_hash, public.player_device_bindings.last_ip_hash),
      last_seen_at = EXCLUDED.last_seen_at;
  END IF;

  SELECT *
  INTO v_settings
  FROM public.bank_transfer_settings
  WHERE id = 1;

  IF NOT FOUND THEN
    INSERT INTO public.bank_transfer_settings (id) VALUES (1)
    ON CONFLICT (id) DO NOTHING;
    SELECT * INTO v_settings FROM public.bank_transfer_settings WHERE id = 1;
  END IF;

  SELECT to_jsonb(p)
  INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT COALESCE(MAX(b.level), 1)
  INTO v_building_hq_level
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id
    AND b.building_key = 'parent_hq';

  v_effective_hq_level := GREATEST(
    COALESCE(NULLIF(v_profile_json->>'hq_level', '')::int, 1),
    COALESCE(v_building_hq_level, 1)
  );

  SELECT COALESCE(
    NULLIF(v_profile_json->>'created_at', '')::timestamptz,
    (SELECT u.created_at FROM auth.users u WHERE u.id = v_user_id),
    v_now
  )
  INTO v_created_at;

  v_account_age_hours := GREATEST(
    0,
    FLOOR(EXTRACT(EPOCH FROM (v_now - v_created_at)) / 3600.0)::int
  );

  SELECT
    COALESCE(SUM(t.gross_amount), 0)::bigint,
    COUNT(*)::int,
    MAX(t.created_at)
  INTO v_daily_sent_amount, v_daily_send_count, v_last_sent_at
  FROM public.bank_transfers t
  WHERE t.sender_id = v_user_id
    AND t.status = 'completed'
    AND t.created_at >= v_utc_day_start;

  SELECT COALESCE(SUM(t.net_amount), 0)::bigint
  INTO v_daily_received_amount
  FROM public.bank_transfers t
  WHERE t.recipient_id = v_user_id
    AND t.status = 'completed'
    AND t.created_at >= v_utc_day_start;

  IF v_last_sent_at IS NOT NULL AND v_settings.transfer_cooldown_seconds > 0 THEN
    v_cooldown_ends_at := v_last_sent_at + make_interval(secs => v_settings.transfer_cooldown_seconds);
    IF v_cooldown_ends_at <= v_now THEN
      v_cooldown_ends_at := NULL;
    END IF;
  END IF;

  SELECT s.sanction_type, s.reason, s.expires_at
  INTO v_sanction
  FROM public.player_sanctions s
  WHERE (
    s.user_id = v_user_id
    OR (v_clean_device_id <> '' AND s.device_id = v_clean_device_id)
  )
    AND s.is_active = true
    AND s.sanction_type IN ('ban', 'transfer_freeze')
    AND (s.expires_at IS NULL OR s.expires_at > v_now)
  ORDER BY s.created_at DESC
  LIMIT 1;

  IF FOUND THEN
    v_is_frozen := true;
    v_freeze_reason := COALESCE(NULLIF(trim(v_sanction.reason), ''), 'تم تجميد التحويلات البنكية لهذا الحساب.');
    v_freeze_expires_at := v_sanction.expires_at;
  END IF;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', jsonb_set(
      v_profile_json,
      '{hq_level}',
      to_jsonb(v_effective_hq_level),
      true
    ),
    'settings', to_jsonb(v_settings),
    'account_age_hours', v_account_age_hours,
    'daily_sent_amount', v_daily_sent_amount,
    'daily_send_count', v_daily_send_count,
    'daily_received_amount', v_daily_received_amount,
    'last_sent_at', v_last_sent_at,
    'cooldown_ends_at', v_cooldown_ends_at,
    'is_frozen', v_is_frozen,
    'freeze_reason', v_freeze_reason,
    'freeze_expires_at', v_freeze_expires_at
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.lookup_bank_recipient(
  p_account_code text,
  p_device_id text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_utc_day_start timestamptz := date_trunc('day', v_now AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  v_clean_code text := upper(trim(COALESCE(p_account_code, '')));
  v_clean_device_id text := trim(COALESCE(p_device_id, ''));
  v_settings public.bank_transfer_settings%ROWTYPE;
  v_recipient_id uuid;
  v_recipient_json jsonb;
  v_building_hq_level int := 1;
  v_recipient_hq_level int := 1;
  v_recipient_received_today bigint := 0;
  v_daily_receive_remaining bigint := 0;
  v_is_same_device boolean := false;
  v_is_recipient_frozen boolean := false;
  v_display_name text;
  v_account_code text;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_clean_code = '' THEN
    RAISE EXCEPTION 'RECIPIENT_NOT_FOUND:Recipient account code is required';
  END IF;

  SELECT p.id, to_jsonb(p)
  INTO v_recipient_id, v_recipient_json
  FROM public.player_profiles p
  WHERE upper(
    COALESCE(
      NULLIF(to_jsonb(p)->>'account_code', ''),
      'KOM-' || upper(substr(p.id::text, 1, 8))
    )
  ) = v_clean_code
  LIMIT 1;

  IF v_recipient_id IS NULL OR v_recipient_json IS NULL THEN
    RAISE EXCEPTION 'RECIPIENT_NOT_FOUND:Recipient account not found';
  END IF;

  IF v_recipient_id = v_user_id THEN
    RAISE EXCEPTION 'SELF_TRANSFER:Cannot transfer funds to your own account';
  END IF;

  SELECT *
  INTO v_settings
  FROM public.bank_transfer_settings
  WHERE id = 1;

  SELECT COALESCE(MAX(b.level), 1)
  INTO v_building_hq_level
  FROM public.player_buildings b
  WHERE b.user_id = v_recipient_id
    AND b.building_key = 'parent_hq';

  v_recipient_hq_level := GREATEST(
    COALESCE(NULLIF(v_recipient_json->>'hq_level', '')::int, 1),
    COALESCE(v_building_hq_level, 1)
  );

  SELECT COALESCE(SUM(t.net_amount), 0)::bigint
  INTO v_recipient_received_today
  FROM public.bank_transfers t
  WHERE t.recipient_id = v_recipient_id
    AND t.status = 'completed'
    AND t.created_at >= v_utc_day_start;

  v_daily_receive_remaining := GREATEST(
    0::bigint,
    COALESCE(v_settings.daily_receive_cap, 1000000)::bigint - v_recipient_received_today
  );

  IF COALESCE(v_settings.enforce_device_protection, true) THEN
    v_is_same_device := (
      (
        v_clean_device_id <> ''
        AND EXISTS (
          SELECT 1
          FROM public.player_device_bindings br
          WHERE br.user_id = v_recipient_id
            AND br.device_id = v_clean_device_id
        )
      )
      OR EXISTS (
        SELECT 1
        FROM public.player_device_bindings b1
        JOIN public.player_device_bindings b2
          ON b1.device_id = b2.device_id
        WHERE b1.user_id = v_user_id
          AND b2.user_id = v_recipient_id
      )
    );
  END IF;

  v_is_recipient_frozen := EXISTS (
    SELECT 1
    FROM public.player_sanctions s
    WHERE s.user_id = v_recipient_id
      AND s.is_active = true
      AND s.sanction_type IN ('ban', 'transfer_freeze')
      AND (s.expires_at IS NULL OR s.expires_at > v_now)
  );

  v_display_name := COALESCE(
    NULLIF(v_recipient_json->>'company_name', ''),
    NULLIF(v_recipient_json->>'display_name', ''),
    'شركة ناشئة'
  );
  v_account_code := COALESCE(
    NULLIF(v_recipient_json->>'account_code', ''),
    'KOM-' || upper(substr(v_recipient_id::text, 1, 8))
  );

  RETURN jsonb_build_object(
    'recipient_id', v_recipient_id,
    'display_name', v_display_name,
    'account_code', v_account_code,
    'hq_level', v_recipient_hq_level,
    'avatar_id', COALESCE(NULLIF(v_recipient_json->>'avatar_id', ''), 'exec_gold'),
    'frame_key', COALESCE(NULLIF(v_recipient_json->>'frame_key', ''), 'bronze_edge'),
    'daily_receive_remaining', v_daily_receive_remaining,
    'is_same_device', v_is_same_device,
    'is_recipient_frozen', v_is_recipient_frozen
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.execute_bank_transfer(
  p_recipient_account_code text,
  p_amount bigint,
  p_idempotency_key uuid,
  p_device_id text,
  p_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_utc_day_start timestamptz := date_trunc('day', v_now AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  v_clean_code text := upper(trim(COALESCE(p_recipient_account_code, '')));
  v_clean_device_id text := trim(COALESCE(p_device_id, ''));
  v_clean_note text := NULLIF(regexp_replace(trim(COALESCE(p_note, '')), '\s+', ' ', 'g'), '');
  v_ip_hash text := public.extract_client_ip_hash();
  v_existing_idem record;
  v_settings public.bank_transfer_settings%ROWTYPE;
  v_recipient_id uuid;
  v_sender_row public.player_profiles%ROWTYPE;
  v_recipient_row public.player_profiles%ROWTYPE;
  v_sender_json jsonb;
  v_recipient_json jsonb;
  v_sender_sanction record;
  v_sender_created_at timestamptz;
  v_account_age_hours int;
  v_building_hq_level int := 1;
  v_effective_hq_level int := 1;
  v_tax_burned bigint := 0;
  v_net_amount bigint := 0;
  v_daily_sent_amount bigint := 0;
  v_daily_send_count int := 0;
  v_last_sent_at timestamptz;
  v_remaining_cooldown int := 0;
  v_daily_received_amount bigint := 0;
  v_sender_cash bigint := 0;
  v_sender_cash_after bigint := 0;
  v_sender_name text;
  v_sender_code text;
  v_recipient_name text;
  v_recipient_code text;
  v_inserted public.bank_transfers%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'Idempotency key is required';
  END IF;

  IF char_length(v_clean_device_id) < 4 OR char_length(v_clean_device_id) > 128 THEN
    RAISE EXCEPTION 'Valid device identifier is required';
  END IF;

  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'AMOUNT_TOO_LOW:1';
  END IF;

  IF v_clean_note IS NOT NULL AND char_length(v_clean_note) > 120 THEN
    RAISE EXCEPTION 'NOTE_TOO_LONG:Transfer note must not exceed 120 characters';
  END IF;

  SELECT m.user_id, m.response
  INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key;

  IF FOUND THEN
    IF v_existing_idem.user_id <> v_user_id THEN
      RAISE EXCEPTION 'Idempotency key conflict';
    END IF;
    RETURN v_existing_idem.response;
  END IF;

  SELECT *
  INTO v_settings
  FROM public.bank_transfer_settings
  WHERE id = 1;

  IF NOT FOUND THEN
    INSERT INTO public.bank_transfer_settings (id) VALUES (1)
    ON CONFLICT (id) DO NOTHING;
    SELECT * INTO v_settings FROM public.bank_transfer_settings WHERE id = 1;
  END IF;

  IF NOT COALESCE(v_settings.is_enabled, true) THEN
    RAISE EXCEPTION 'TRANSFERS_DISABLED:Bank transfers are temporarily disabled';
  END IF;

  INSERT INTO public.player_device_bindings (
    user_id,
    device_id,
    last_ip_hash,
    first_seen_at,
    last_seen_at
  )
  VALUES (
    v_user_id,
    v_clean_device_id,
    v_ip_hash,
    v_now,
    v_now
  )
  ON CONFLICT (user_id, device_id) DO UPDATE
  SET
    last_ip_hash = COALESCE(EXCLUDED.last_ip_hash, public.player_device_bindings.last_ip_hash),
    last_seen_at = EXCLUDED.last_seen_at;

  IF v_clean_code = '' THEN
    RAISE EXCEPTION 'RECIPIENT_NOT_FOUND:Recipient account code is required';
  END IF;

  SELECT p.id
  INTO v_recipient_id
  FROM public.player_profiles p
  WHERE upper(
    COALESCE(
      NULLIF(to_jsonb(p)->>'account_code', ''),
      'KOM-' || upper(substr(p.id::text, 1, 8))
    )
  ) = v_clean_code
  LIMIT 1;

  IF v_recipient_id IS NULL THEN
    RAISE EXCEPTION 'RECIPIENT_NOT_FOUND:Recipient account not found';
  END IF;

  IF v_recipient_id = v_user_id THEN
    RAISE EXCEPTION 'SELF_TRANSFER:Cannot transfer funds to your own account';
  END IF;

  -- Lock both accounts in deterministic ascending UUID order to eliminate deadlocks.
  IF v_user_id < v_recipient_id THEN
    SELECT * INTO v_sender_row FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Sender profile not found';
    END IF;
    SELECT * INTO v_recipient_row FROM public.player_profiles WHERE id = v_recipient_id FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'RECIPIENT_NOT_FOUND:Recipient profile not found';
    END IF;
  ELSE
    SELECT * INTO v_recipient_row FROM public.player_profiles WHERE id = v_recipient_id FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'RECIPIENT_NOT_FOUND:Recipient profile not found';
    END IF;
    SELECT * INTO v_sender_row FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Sender profile not found';
    END IF;
  END IF;

  -- Re-check idempotency after row locks are acquired.
  SELECT m.user_id, m.response
  INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key;

  IF FOUND THEN
    IF v_existing_idem.user_id <> v_user_id THEN
      RAISE EXCEPTION 'Idempotency key conflict';
    END IF;
    RETURN v_existing_idem.response;
  END IF;

  v_sender_json := to_jsonb(v_sender_row);
  v_recipient_json := to_jsonb(v_recipient_row);

  SELECT s.sanction_type, s.reason, s.expires_at
  INTO v_sender_sanction
  FROM public.player_sanctions s
  WHERE (
    s.user_id = v_user_id
    OR s.device_id = v_clean_device_id
  )
    AND s.is_active = true
    AND s.sanction_type IN ('ban', 'transfer_freeze')
    AND (s.expires_at IS NULL OR s.expires_at > v_now)
  ORDER BY s.created_at DESC
  LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION 'SENDER_FROZEN:%', COALESCE(NULLIF(trim(v_sender_sanction.reason), ''), 'Account transfers are frozen');
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.player_sanctions s
    WHERE s.user_id = v_recipient_id
      AND s.is_active = true
      AND s.sanction_type IN ('ban', 'transfer_freeze')
      AND (s.expires_at IS NULL OR s.expires_at > v_now)
  ) THEN
    RAISE EXCEPTION 'RECIPIENT_FROZEN:Recipient account transfers are frozen';
  END IF;

  IF v_settings.enforce_device_protection THEN
    IF EXISTS (
      SELECT 1
      FROM public.player_device_bindings br
      WHERE br.user_id = v_recipient_id
        AND br.device_id = v_clean_device_id
    ) OR EXISTS (
      SELECT 1
      FROM public.player_device_bindings b1
      JOIN public.player_device_bindings b2
        ON b1.device_id = b2.device_id
      WHERE b1.user_id = v_user_id
        AND b2.user_id = v_recipient_id
    ) THEN
      RAISE EXCEPTION 'SAME_DEVICE:Transfers between accounts on the same device are blocked';
    END IF;
  END IF;

  IF v_settings.enforce_ip_protection AND v_ip_hash IS NOT NULL THEN
    IF EXISTS (
      SELECT 1
      FROM public.player_device_bindings br
      WHERE br.user_id = v_recipient_id
        AND br.last_ip_hash = v_ip_hash
        AND br.last_seen_at >= (v_now - interval '24 hours')
    ) THEN
      RAISE EXCEPTION 'SAME_NETWORK:Transfers between accounts on the same recent network are blocked';
    END IF;
  END IF;

  SELECT COALESCE(
    NULLIF(v_sender_json->>'created_at', '')::timestamptz,
    (SELECT u.created_at FROM auth.users u WHERE u.id = v_user_id),
    v_now
  )
  INTO v_sender_created_at;

  v_account_age_hours := GREATEST(
    0,
    FLOOR(EXTRACT(EPOCH FROM (v_now - v_sender_created_at)) / 3600.0)::int
  );

  IF v_account_age_hours < v_settings.min_account_age_hours THEN
    RAISE EXCEPTION 'ACCOUNT_TOO_NEW:%:%', v_settings.min_account_age_hours, v_account_age_hours;
  END IF;

  SELECT COALESCE(MAX(b.level), 1)
  INTO v_building_hq_level
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id
    AND b.building_key = 'parent_hq';

  v_effective_hq_level := GREATEST(
    COALESCE(NULLIF(v_sender_json->>'hq_level', '')::int, 1),
    COALESCE(v_building_hq_level, 1)
  );

  IF v_effective_hq_level < v_settings.min_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:%:%', v_settings.min_hq_level, v_effective_hq_level;
  END IF;

  IF p_amount < v_settings.min_transfer_amount THEN
    RAISE EXCEPTION 'AMOUNT_TOO_LOW:%', v_settings.min_transfer_amount;
  END IF;

  IF p_amount > v_settings.max_single_transfer_amount THEN
    RAISE EXCEPTION 'AMOUNT_TOO_HIGH:%', v_settings.max_single_transfer_amount;
  END IF;

  v_tax_burned := CASE
    WHEN v_settings.tax_bps > 0 THEN ((p_amount * v_settings.tax_bps + 9999) / 10000)
    ELSE 0
  END;
  v_net_amount := p_amount - v_tax_burned;

  IF v_net_amount <= 0 THEN
    RAISE EXCEPTION 'AMOUNT_TOO_LOW:%', v_settings.min_transfer_amount;
  END IF;

  SELECT
    COALESCE(SUM(t.gross_amount), 0)::bigint,
    COUNT(*)::int,
    MAX(t.created_at)
  INTO v_daily_sent_amount, v_daily_send_count, v_last_sent_at
  FROM public.bank_transfers t
  WHERE t.sender_id = v_user_id
    AND t.status = 'completed'
    AND t.created_at >= v_utc_day_start;

  IF v_last_sent_at IS NOT NULL AND v_settings.transfer_cooldown_seconds > 0 THEN
    v_remaining_cooldown := CEIL(
      v_settings.transfer_cooldown_seconds - EXTRACT(EPOCH FROM (v_now - v_last_sent_at))
    )::int;
    IF v_remaining_cooldown > 0 THEN
      RAISE EXCEPTION 'COOLDOWN:%', v_remaining_cooldown;
    END IF;
  END IF;

  IF v_daily_send_count >= v_settings.daily_transfer_count_limit THEN
    RAISE EXCEPTION 'DAILY_COUNT_LIMIT:%', v_settings.daily_transfer_count_limit;
  END IF;

  IF (v_daily_sent_amount + p_amount) > v_settings.daily_send_cap THEN
    RAISE EXCEPTION 'DAILY_SEND_CAP:%', GREATEST(0::bigint, v_settings.daily_send_cap::bigint - v_daily_sent_amount);
  END IF;

  SELECT COALESCE(SUM(t.net_amount), 0)::bigint
  INTO v_daily_received_amount
  FROM public.bank_transfers t
  WHERE t.recipient_id = v_recipient_id
    AND t.status = 'completed'
    AND t.created_at >= v_utc_day_start;

  IF (v_daily_received_amount + v_net_amount) > v_settings.daily_receive_cap THEN
    RAISE EXCEPTION 'DAILY_RECEIVE_CAP:%', GREATEST(0::bigint, v_settings.daily_receive_cap::bigint - v_daily_received_amount);
  END IF;

  v_sender_cash := COALESCE(NULLIF(v_sender_json->>'cash', '')::bigint, 0);
  IF v_sender_cash < p_amount THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash balance';
  END IF;

  v_sender_cash_after := v_sender_cash - p_amount;

  UPDATE public.player_profiles
  SET cash = cash - p_amount
  WHERE id = v_user_id;

  UPDATE public.player_profiles
  SET cash = cash + v_net_amount
  WHERE id = v_recipient_id;

  v_sender_name := COALESCE(
    NULLIF(v_sender_json->>'company_name', ''),
    NULLIF(v_sender_json->>'display_name', ''),
    'شركة ناشئة'
  );
  v_sender_code := COALESCE(
    NULLIF(v_sender_json->>'account_code', ''),
    'KOM-' || upper(substr(v_user_id::text, 1, 8))
  );
  v_recipient_name := COALESCE(
    NULLIF(v_recipient_json->>'company_name', ''),
    NULLIF(v_recipient_json->>'display_name', ''),
    'شركة ناشئة'
  );
  v_recipient_code := COALESCE(
    NULLIF(v_recipient_json->>'account_code', ''),
    'KOM-' || upper(substr(v_recipient_id::text, 1, 8))
  );

  INSERT INTO public.bank_transfers (
    idempotency_key,
    sender_id,
    sender_name,
    sender_account_code,
    recipient_id,
    recipient_name,
    recipient_account_code,
    gross_amount,
    tax_bps,
    tax_burned,
    net_amount,
    note,
    sender_device_id,
    sender_ip_hash,
    status,
    created_at
  )
  VALUES (
    p_idempotency_key,
    v_user_id,
    v_sender_name,
    v_sender_code,
    v_recipient_id,
    v_recipient_name,
    v_recipient_code,
    p_amount,
    v_settings.tax_bps,
    v_tax_burned,
    v_net_amount,
    v_clean_note,
    v_clean_device_id,
    v_ip_hash,
    'completed',
    v_now
  )
  RETURNING * INTO v_inserted;

  v_result := jsonb_build_object(
    'success', true,
    'transfer', to_jsonb(v_inserted),
    'sender_cash_after', v_sender_cash_after,
    'tax_burned', v_tax_burned,
    'net_amount', v_net_amount,
    'server_now_utc', v_now
  );

  INSERT INTO public.mutation_idempotency_keys (
    idempotency_key,
    user_id,
    action,
    response
  )
  VALUES (
    p_idempotency_key,
    v_user_id,
    'execute_bank_transfer',
    v_result
  );

  RETURN v_result;
END;
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'bank_transfers'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.bank_transfers;
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'bank_transfer_settings'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.bank_transfer_settings;
    END IF;
  END IF;
END
$$;
