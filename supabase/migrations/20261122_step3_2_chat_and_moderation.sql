-- Step 3.2: Live Chat Channels, Realtime Messaging, Profanity Filter, Anti-Spam, Report & Block

CREATE TABLE IF NOT EXISTS public.chat_profanity_terms (
  term text PRIMARY KEY,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.chat_profanity_terms ENABLE ROW LEVEL SECURITY;

INSERT INTO public.chat_profanity_terms (term)
VALUES
  ('scam'),
  ('cheat'),
  ('idiot'),
  ('نصاب'),
  ('سارق'),
  ('غبي'),
  ('حمار'),
  ('كلب'),
  ('تافه')
ON CONFLICT (term) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.chat_blocks (
  blocker_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked_name text NOT NULL DEFAULT 'لاعب',
  blocked_account_code text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (blocker_id, blocked_id),
  CONSTRAINT chat_blocks_no_self CHECK (blocker_id <> blocked_id)
);

CREATE INDEX IF NOT EXISTS idx_chat_blocks_blocker ON public.chat_blocks (blocker_id);

ALTER TABLE public.chat_blocks ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'chat_blocks' AND policyname = 'chat_blocks_select_own'
  ) THEN
    CREATE POLICY chat_blocks_select_own
      ON public.chat_blocks
      FOR SELECT
      TO authenticated
      USING (auth.uid() = blocker_id);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.chat_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  channel text NOT NULL CHECK (channel IN ('global', 'deals', 'alliance', 'dm')),
  sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sender_name text NOT NULL,
  sender_account_code text NOT NULL,
  sender_avatar_id text NOT NULL DEFAULT 'exec_gold',
  sender_title_key text NOT NULL DEFAULT 'founder',
  sender_frame_key text NOT NULL DEFAULT 'bronze_edge',
  recipient_id uuid NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  alliance_id uuid NULL,
  body text NOT NULL CHECK (char_length(trim(body)) BETWEEN 1 AND 300),
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  CONSTRAINT chat_messages_dm_recipient_check CHECK (
    (channel = 'dm' AND recipient_id IS NOT NULL AND recipient_id <> sender_id)
    OR (channel <> 'dm')
  )
);

CREATE INDEX IF NOT EXISTS idx_chat_messages_channel_created
  ON public.chat_messages (channel, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_chat_messages_dm_pair
  ON public.chat_messages (sender_id, recipient_id, created_at DESC);

ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'chat_messages' AND policyname = 'chat_messages_select_visible'
  ) THEN
    CREATE POLICY chat_messages_select_visible
      ON public.chat_messages
      FOR SELECT
      TO authenticated
      USING (
        (
          channel IN ('global', 'deals', 'alliance')
          OR auth.uid() IN (sender_id, recipient_id)
        )
        AND NOT EXISTS (
          SELECT 1
          FROM public.chat_blocks b
          WHERE b.blocker_id = auth.uid()
            AND b.blocked_id = chat_messages.sender_id
        )
      );
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.chat_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  reported_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  message_id uuid NOT NULL REFERENCES public.chat_messages(id) ON DELETE CASCADE,
  channel text NOT NULL,
  reason text NOT NULL CHECK (reason IN ('spam', 'profanity', 'scam', 'harassment', 'other')),
  details text NULL,
  status text NOT NULL DEFAULT 'open',
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  CONSTRAINT chat_reports_unique_reporter_message UNIQUE (reporter_id, message_id)
);

CREATE INDEX IF NOT EXISTS idx_chat_reports_status ON public.chat_reports (status, created_at DESC);

ALTER TABLE public.chat_reports ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'chat_reports' AND policyname = 'chat_reports_select_own'
  ) THEN
    CREATE POLICY chat_reports_select_own
      ON public.chat_reports
      FOR SELECT
      TO authenticated
      USING (auth.uid() = reporter_id);
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.send_chat_message(
  p_channel text,
  p_body text,
  p_recipient_id uuid DEFAULT NULL,
  p_recipient_account_code text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_body text := regexp_replace(trim(COALESCE(p_body, '')), '\s+', ' ', 'g');
  v_cooldown_seconds int;
  v_last_sent_at timestamptz;
  v_remaining_seconds int;
  v_sanction record;
  v_profile jsonb;
  v_sender_name text;
  v_sender_code text;
  v_sender_avatar text;
  v_sender_title text;
  v_sender_frame text;
  v_target_recipient uuid := p_recipient_id;
  v_clean_recipient_code text := upper(trim(COALESCE(p_recipient_account_code, '')));
  v_inserted public.chat_messages%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_channel NOT IN ('global', 'deals', 'alliance', 'dm') THEN
    RAISE EXCEPTION 'Invalid chat channel: %', p_channel;
  END IF;

  IF char_length(v_clean_body) < 1 OR char_length(v_clean_body) > 300 THEN
    RAISE EXCEPTION 'Message length must be between 1 and 300 characters';
  END IF;

  SELECT s.sanction_type, s.reason, s.expires_at
  INTO v_sanction
  FROM public.player_sanctions s
  WHERE s.user_id = v_user_id
    AND s.is_active = true
    AND s.sanction_type IN ('ban', 'mute')
    AND (s.expires_at IS NULL OR s.expires_at > v_now)
  ORDER BY s.created_at DESC
  LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION 'MUTED:%', COALESCE(v_sanction.reason, 'Account is muted from chat');
  END IF;

  SELECT to_jsonb(p)
  INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id
  FOR UPDATE;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_cooldown_seconds := CASE
    WHEN p_channel IN ('global', 'deals') THEN 5
    ELSE 2
  END;

  SELECT MAX(m.created_at)
  INTO v_last_sent_at
  FROM public.chat_messages m
  WHERE m.sender_id = v_user_id
    AND m.channel = p_channel;

  IF v_last_sent_at IS NOT NULL THEN
    v_remaining_seconds := CEIL(
      v_cooldown_seconds - EXTRACT(EPOCH FROM (v_now - v_last_sent_at))
    )::int;
    IF v_remaining_seconds > 0 THEN
      RAISE EXCEPTION 'COOLDOWN:%', v_remaining_seconds;
    END IF;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.chat_profanity_terms t
    WHERE t.is_active = true
      AND lower(v_clean_body) LIKE '%' || lower(t.term) || '%'
  ) THEN
    RAISE EXCEPTION 'PROFANITY:Message contains blocked terms';
  END IF;

  IF p_channel = 'dm' THEN
    IF v_target_recipient IS NULL AND v_clean_recipient_code <> '' THEN
      SELECT p.id
      INTO v_target_recipient
      FROM public.player_profiles p
      WHERE upper(
        COALESCE(
          NULLIF(to_jsonb(p)->>'account_code', ''),
          'KOM-' || upper(substr(p.id::text, 1, 8))
        )
      ) = v_clean_recipient_code
      LIMIT 1;
    END IF;

    IF v_target_recipient IS NULL THEN
      RAISE EXCEPTION 'Recipient account not found';
    END IF;

    IF v_target_recipient = v_user_id THEN
      RAISE EXCEPTION 'Cannot send direct message to yourself';
    END IF;

    IF EXISTS (
      SELECT 1
      FROM public.chat_blocks b
      WHERE (b.blocker_id = v_user_id AND b.blocked_id = v_target_recipient)
         OR (b.blocker_id = v_target_recipient AND b.blocked_id = v_user_id)
    ) THEN
      RAISE EXCEPTION 'Direct messaging unavailable due to block settings';
    END IF;
  ELSE
    v_target_recipient := NULL;
  END IF;

  v_sender_name := COALESCE(
    NULLIF(v_profile->>'company_name', ''),
    NULLIF(v_profile->>'display_name', ''),
    'شركة ناشئة'
  );
  v_sender_code := COALESCE(
    NULLIF(v_profile->>'account_code', ''),
    'KOM-' || upper(substr(v_user_id::text, 1, 8))
  );
  v_sender_avatar := COALESCE(NULLIF(v_profile->>'avatar_id', ''), 'exec_gold');
  v_sender_title := COALESCE(NULLIF(v_profile->>'title_key', ''), 'founder');
  v_sender_frame := COALESCE(NULLIF(v_profile->>'frame_key', ''), 'bronze_edge');

  INSERT INTO public.chat_messages (
    channel,
    sender_id,
    sender_name,
    sender_account_code,
    sender_avatar_id,
    sender_title_key,
    sender_frame_key,
    recipient_id,
    body
  )
  VALUES (
    p_channel,
    v_user_id,
    v_sender_name,
    v_sender_code,
    v_sender_avatar,
    v_sender_title,
    v_sender_frame,
    v_target_recipient,
    v_clean_body
  )
  RETURNING * INTO v_inserted;

  RETURN to_jsonb(v_inserted);
END;
$$;

CREATE OR REPLACE FUNCTION public.block_chat_user(p_blocked_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_target_profile jsonb;
  v_name text;
  v_code text;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_blocked_user_id IS NULL OR p_blocked_user_id = v_user_id THEN
    RAISE EXCEPTION 'Invalid target user for block';
  END IF;

  SELECT to_jsonb(p)
  INTO v_target_profile
  FROM public.player_profiles p
  WHERE p.id = p_blocked_user_id;

  v_name := COALESCE(
    NULLIF(v_target_profile->>'company_name', ''),
    NULLIF(v_target_profile->>'display_name', ''),
    'لاعب'
  );
  v_code := COALESCE(
    NULLIF(v_target_profile->>'account_code', ''),
    'KOM-' || upper(substr(p_blocked_user_id::text, 1, 8))
  );

  INSERT INTO public.chat_blocks (
    blocker_id,
    blocked_id,
    blocked_name,
    blocked_account_code
  )
  VALUES (
    v_user_id,
    p_blocked_user_id,
    v_name,
    v_code
  )
  ON CONFLICT (blocker_id, blocked_id) DO NOTHING;

  RETURN jsonb_build_object(
    'success', true,
    'blocked_id', p_blocked_user_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.unblock_chat_user(p_blocked_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  DELETE FROM public.chat_blocks
  WHERE blocker_id = v_user_id
    AND blocked_id = p_blocked_user_id;

  RETURN jsonb_build_object(
    'success', true,
    'unblocked_id', p_blocked_user_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.report_chat_message(
  p_message_id uuid,
  p_reason text,
  p_details text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_msg public.chat_messages%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_reason NOT IN ('spam', 'profanity', 'scam', 'harassment', 'other') THEN
    RAISE EXCEPTION 'Invalid report reason';
  END IF;

  SELECT *
  INTO v_msg
  FROM public.chat_messages m
  WHERE m.id = p_message_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Message not found';
  END IF;

  IF v_msg.sender_id = v_user_id THEN
    RAISE EXCEPTION 'Cannot report your own message';
  END IF;

  INSERT INTO public.chat_reports (
    reporter_id,
    reported_user_id,
    message_id,
    channel,
    reason,
    details
  )
  VALUES (
    v_user_id,
    v_msg.sender_id,
    v_msg.id,
    v_msg.channel,
    p_reason,
    NULLIF(trim(COALESCE(p_details, '')), '')
  )
  ON CONFLICT (reporter_id, message_id) DO UPDATE
  SET reason = EXCLUDED.reason,
      details = EXCLUDED.details;

  RETURN jsonb_build_object(
    'success', true,
    'message_id', v_msg.id
  );
END;
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'chat_messages'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_messages;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'chat_blocks'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_blocks;
    END IF;
  END IF;
END
$$;
