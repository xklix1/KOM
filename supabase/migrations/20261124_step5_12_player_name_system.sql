-- ============================================================================
-- Kings of Money (KOM) - Step 5.12
-- Unified Player / Commander Name Selection, Uniqueness, Profanity & Pricing
-- ============================================================================

-- 1. Columns on public.player_profiles
DO $$
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    ALTER TABLE public.player_profiles
      ADD COLUMN IF NOT EXISTS company_name text NULL,
      ADD COLUMN IF NOT EXISTS name_chosen_at timestamptz NULL,
      ADD COLUMN IF NOT EXISTS name_change_count int NOT NULL DEFAULT 0,
      ADD COLUMN IF NOT EXISTS normalized_name text NULL;
  END IF;
END
$$;

-- 2. Normalization, default-name, and reserved-name helpers
CREATE OR REPLACE FUNCTION public.normalize_player_name(p_raw text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT lower(regexp_replace(trim(COALESCE(p_raw, '')), '\s+', ' ', 'g'));
$$;

CREATE OR REPLACE FUNCTION public.is_default_player_name(p_raw text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT public.normalize_player_name(p_raw) IN (
    '',
    'شركة ناشئة',
    'رائد أعمال',
    'الشركة الأم',
    'عضو حشد',
    'لاعب',
    'commander',
    'player',
    'startup company',
    'new player',
    'parent hq'
  );
$$;

CREATE OR REPLACE FUNCTION public.is_reserved_player_name(p_raw text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT public.is_default_player_name(p_raw)
    OR public.normalize_player_name(p_raw) IN (
      'admin',
      'administrator',
      'moderator',
      'mod',
      'support',
      'system',
      'official',
      'kom',
      'kings of money',
      'ملوك المال',
      'الإدارة',
      'الادارة',
      'الدعم',
      'الدعم الفني',
      'مشرف',
      'المشرف',
      'النظام'
    );
$$;

-- 3. Server-side validation helper (parity with Dart PlayerNameValidator)
CREATE OR REPLACE FUNCTION public.validate_player_name_internal(p_raw text)
RETURNS TABLE (
  clean_name text,
  norm_name text,
  error_code text,
  error_message text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean text := regexp_replace(trim(COALESCE(p_raw, '')), '\s+', ' ', 'g');
  v_norm text := lower(v_clean);
  v_len int := char_length(v_clean);
  v_norm_prof text;
  v_has_profanity boolean := false;
  v_term text;
  v_norm_term text;
  v_fallback_terms text[] := ARRAY[
    'نصاب',
    'سارق',
    'غبي',
    'حمار',
    'كلب',
    'تافه',
    'لعنه',
    'منحط',
    'وسخ',
    'scam',
    'scammer',
    'cheat',
    'cheater',
    'idiot',
    'moron',
    'spam_scam_test'
  ];
BEGIN
  clean_name := v_clean;
  norm_name := v_norm;
  error_code := NULL;
  error_message := NULL;

  IF v_len < 3 THEN
    error_code := 'NAME_TOO_SHORT';
    error_message := 'يجب أن يكون الاسم بين 3 و20 حرفاً.';
    RETURN NEXT;
    RETURN;
  END IF;

  IF v_len > 20 THEN
    error_code := 'NAME_TOO_LONG';
    error_message := 'يجب أن لا يتجاوز الاسم 20 حرفاً.';
    RETURN NEXT;
    RETURN;
  END IF;

  -- Allowed: Arabic letters (excl. tatweel/diacritics), Arabic/Indic/Latin digits, English letters, single space, _, -
  IF v_clean !~ U&'^[A-Za-z0-9 _\0621-\063A\0641-\064A\0671-\06D3\0660-\0669\06F0-\06F9-]+$'
     OR v_clean !~ U&'[A-Za-z\0621-\063A\0641-\064A\0671-\06D3]' THEN
    error_code := 'INVALID_CHARS';
    error_message := 'يسمح فقط بالحروف العربية والإنجليزية والأرقام والشرطة والمسافات (دون رموز أو إيموجي).';
    RETURN NEXT;
    RETURN;
  END IF;

  IF public.is_reserved_player_name(v_clean) THEN
    error_code := 'RESERVED_NAME';
    error_message := 'هذا الاسم محجوز للنظام ولا يمكن استخدامه.';
    RETURN NEXT;
    RETURN;
  END IF;

  v_norm_prof := replace(
    replace(
      replace(
        replace(
          replace(
            lower(regexp_replace(v_clean, U&'[\064B-\065F\0670\0640]', '', 'g')),
            'أ', 'ا'
          ),
          'إ', 'ا'
        ),
        'آ', 'ا'
      ),
      'ة', 'ه'
    ),
    'ى', 'ي'
  );

  FOREACH v_term IN ARRAY v_fallback_terms
  LOOP
    v_norm_term := replace(
      replace(
        replace(
          replace(
            replace(
              lower(regexp_replace(trim(v_term), U&'[\064B-\065F\0670\0640]', '', 'g')),
              'أ', 'ا'
            ),
            'إ', 'ا'
          ),
          'آ', 'ا'
        ),
        'ة', 'ه'
      ),
      'ى', 'ي'
    );
    IF v_norm_term <> '' AND position(v_norm_term IN v_norm_prof) > 0 THEN
      error_code := 'PROFANITY';
      error_message := 'هذا الاسم يحتوي على ألفاظ غير لائقة.';
      RETURN NEXT;
      RETURN;
    END IF;
  END LOOP;

  IF to_regclass('public.chat_profanity_terms') IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1
      FROM public.chat_profanity_terms t
      WHERE t.is_active = true
        AND trim(t.term) <> ''
        AND position(
          replace(
            replace(
              replace(
                replace(
                  replace(
                    lower(regexp_replace(trim(t.term), U&'[\064B-\065F\0670\0640]', '', 'g')),
                    'أ', 'ا'
                  ),
                  'إ', 'ا'
                ),
                'آ', 'ا'
              ),
              'ة', 'ه'
            ),
            'ى', 'ي'
          ) IN v_norm_prof
        ) > 0
    ) INTO v_has_profanity;

    IF v_has_profanity THEN
      error_code := 'PROFANITY';
      error_message := 'هذا الاسم يحتوي على ألفاظ غير لائقة.';
      RETURN NEXT;
      RETURN;
    END IF;
  END IF;

  RETURN NEXT;
END;
$$;

-- 4. Safe backfill & partial unique index on normalized_name
DO $$
DECLARE
  v_has_display_col boolean := false;
BEGIN
  IF to_regclass('public.player_profiles') IS NULL THEN
    RETURN;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_profiles'
      AND column_name = 'display_name'
  ) INTO v_has_display_col;

  IF v_has_display_col THEN
    EXECUTE $sql$
      UPDATE public.player_profiles
      SET company_name = COALESCE(NULLIF(trim(company_name), ''), NULLIF(trim(display_name), ''))
      WHERE (company_name IS NULL OR trim(company_name) = '')
        AND display_name IS NOT NULL
        AND trim(display_name) <> ''
    $sql$;
  END IF;

  WITH ranked AS (
    SELECT
      p.ctid AS row_ctid,
      regexp_replace(trim(COALESCE(p.company_name, '')), '\s+', ' ', 'g') AS clean_name,
      public.normalize_player_name(p.company_name) AS norm_name,
      public.is_default_player_name(p.company_name) AS is_def,
      row_number() OVER (
        PARTITION BY public.normalize_player_name(p.company_name)
        ORDER BY (to_jsonb(p)->>'created_at') ASC NULLS LAST, COALESCE(NULLIF(to_jsonb(p)->>'id', ''), NULLIF(to_jsonb(p)->>'user_id', '')) ASC
      ) AS rn
    FROM public.player_profiles p
  )
  UPDATE public.player_profiles p
  SET
    company_name = CASE
      WHEN r.is_def OR r.rn > 1 THEN p.company_name
      ELSE r.clean_name
    END,
    normalized_name = CASE
      WHEN r.is_def OR r.rn > 1 OR char_length(r.clean_name) < 3 OR char_length(r.clean_name) > 20 THEN NULL
      ELSE r.norm_name
    END,
    name_chosen_at = CASE
      WHEN r.is_def OR r.rn > 1 OR char_length(r.clean_name) < 3 OR char_length(r.clean_name) > 20 THEN NULL
      ELSE COALESCE(p.name_chosen_at, NULLIF(to_jsonb(p)->>'created_at', '')::timestamptz, timezone('utc', now()))
    END
  FROM ranked r
  WHERE p.ctid = r.row_ctid;
END
$$;

CREATE UNIQUE INDEX IF NOT EXISTS idx_player_profiles_normalized_name_unique
  ON public.player_profiles (normalized_name)
  WHERE normalized_name IS NOT NULL;

-- 5. Keep normalized_name synced when profiles are inserted/updated directly
CREATE OR REPLACE FUNCTION public.sync_player_profile_normalized_name()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean text := regexp_replace(trim(COALESCE(NEW.company_name, '')), '\s+', ' ', 'g');
BEGIN
  IF public.is_default_player_name(v_clean) OR char_length(v_clean) < 3 OR char_length(v_clean) > 20 THEN
    NEW.normalized_name := NULL;
    IF TG_OP = 'INSERT' THEN
      NEW.name_chosen_at := NULL;
    END IF;
  ELSE
    NEW.company_name := v_clean;
    NEW.normalized_name := public.normalize_player_name(v_clean);
    IF NEW.name_chosen_at IS NULL THEN
      NEW.name_chosen_at := timezone('utc', now());
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF to_regclass('public.player_profiles') IS NOT NULL THEN
    DROP TRIGGER IF EXISTS trg_player_profiles_sync_normalized_name ON public.player_profiles;
    CREATE TRIGGER trg_player_profiles_sync_normalized_name
      BEFORE INSERT OR UPDATE OF company_name ON public.player_profiles
      FOR EACH ROW
      EXECUTE FUNCTION public.sync_player_profile_normalized_name();
  END IF;
END
$$;

-- 6. Public RPC: check_player_name_available(p_name)
CREATE OR REPLACE FUNCTION public.check_player_name_available(
  p_name text
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_val record;
  v_taken boolean := false;
BEGIN
  SELECT * INTO v_val FROM public.validate_player_name_internal(p_name);

  IF v_val.error_code IS NOT NULL THEN
    RETURN jsonb_build_object(
      'available', false,
      'reason', v_val.error_code,
      'message', v_val.error_message,
      'clean_name', v_val.clean_name
    );
  END IF;

  IF v_user_id IS NULL THEN
    SELECT EXISTS (
      SELECT 1
      FROM public.player_profiles p
      WHERE p.normalized_name = v_val.norm_name
    ) INTO v_taken;
  ELSE
    SELECT EXISTS (
      SELECT 1
      FROM public.player_profiles p
      WHERE p.normalized_name = v_val.norm_name
        AND COALESCE(p.id, p.user_id) <> v_user_id
        AND COALESCE(p.user_id, p.id) <> v_user_id
    ) INTO v_taken;
  END IF;

  IF v_taken THEN
    RETURN jsonb_build_object(
      'available', false,
      'reason', 'NAME_TAKEN',
      'message', 'هذا الاسم مستخدم بالفعل من لاعب آخر.',
      'clean_name', v_val.clean_name
    );
  END IF;

  RETURN jsonb_build_object(
    'available', true,
    'reason', NULL,
    'message', 'الاسم متاح ويمكنك استخدامه.',
    'clean_name', v_val.clean_name
  );
END;
$$;

-- 7. Public RPC: update_player_name(p_new_name, p_idempotency_key)
CREATE OR REPLACE FUNCTION public.update_player_name(
  p_new_name text,
  p_idempotency_key text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_val record;
  v_profile_json jsonb;
  v_current_name text;
  v_name_chosen_at timestamptz;
  v_bullion bigint := 0;
  v_change_count int := 0;
  v_is_first_choice boolean := false;
  v_cost_bullion int := 100;
  v_taken boolean := false;
  v_has_display_col boolean := false;
  v_updated_profile jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL
     AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    IF to_regclass('public.mutation_idempotency_keys') IS NOT NULL THEN
      SELECT m.response
      INTO v_existing_idem
      FROM public.mutation_idempotency_keys m
      WHERE m.idempotency_key = v_idem_uuid
        AND m.user_id = v_user_id;
      IF FOUND THEN
        RETURN v_existing_idem;
      END IF;
    END IF;
  END IF;

  SELECT * INTO v_val FROM public.validate_player_name_internal(p_new_name);
  IF v_val.error_code IS NOT NULL THEN
    RAISE EXCEPTION '%:%', v_val.error_code, v_val.error_message;
  END IF;

  SELECT to_jsonb(p)
  INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'PROFILE_NOT_FOUND:لم يتم العثور على ملف اللاعب.';
  END IF;

  v_current_name := COALESCE(
    NULLIF(v_profile_json->>'company_name', ''),
    NULLIF(v_profile_json->>'display_name', ''),
    ''
  );
  v_name_chosen_at := NULLIF(v_profile_json->>'name_chosen_at', '')::timestamptz;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  v_change_count := COALESCE(NULLIF(v_profile_json->>'name_change_count', '')::int, 0);

  v_is_first_choice := (v_name_chosen_at IS NULL) OR public.is_default_player_name(v_current_name);

  IF NOT v_is_first_choice AND public.normalize_player_name(v_current_name) = v_val.norm_name THEN
    RAISE EXCEPTION 'SAME_NAME:الاسم الجديد مطابق لاسمك الحالي بالفعل.';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.player_profiles p
    WHERE p.normalized_name = v_val.norm_name
      AND COALESCE(p.id, p.user_id) <> v_user_id
      AND COALESCE(p.user_id, p.id) <> v_user_id
  ) INTO v_taken;

  IF v_taken THEN
    RAISE EXCEPTION 'NAME_TAKEN:هذا الاسم مستخدم بالفعل من لاعب آخر.';
  END IF;

  v_cost_bullion := CASE WHEN v_is_first_choice THEN 0 ELSE 100 END;

  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:يتطلب تغيير الاسم % سبيكة ذهبية.', v_cost_bullion;
  END IF;

  BEGIN
    UPDATE public.player_profiles
    SET
      company_name = v_val.clean_name,
      normalized_name = v_val.norm_name,
      name_chosen_at = COALESCE(name_chosen_at, v_now),
      name_change_count = CASE
        WHEN v_is_first_choice THEN COALESCE(name_change_count, 0)
        ELSE COALESCE(name_change_count, 0) + 1
      END,
      bullion = GREATEST(0, COALESCE(bullion, 0) - v_cost_bullion)
    WHERE id = v_user_id OR user_id = v_user_id;
  EXCEPTION
    WHEN unique_violation THEN
      RAISE EXCEPTION 'NAME_TAKEN:هذا الاسم مستخدم بالفعل من لاعب آخر.';
  END;

  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'player_profiles'
      AND column_name = 'display_name'
  ) INTO v_has_display_col;

  IF v_has_display_col THEN
    EXECUTE 'UPDATE public.player_profiles SET display_name = $1 WHERE id = $2 OR user_id = $2'
      USING v_val.clean_name, v_user_id;
  END IF;

  -- Propagate unified name across live world & social tables (leave historical ledgers untouched)
  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET owner_name = v_val.clean_name, updated_at = v_now
    WHERE owner_user_id = v_user_id;
  END IF;

  IF to_regclass('public.alliance_members') IS NOT NULL THEN
    UPDATE public.alliance_members
    SET display_name = v_val.clean_name
    WHERE user_id = v_user_id;
  END IF;

  IF to_regclass('public.world_marches') IS NOT NULL THEN
    UPDATE public.world_marches
    SET owner_name = v_val.clean_name
    WHERE owner_user_id = v_user_id
      AND status IN ('marching', 'returning');
  END IF;

  IF to_regclass('public.world_rallies') IS NOT NULL THEN
    UPDATE public.world_rallies
    SET leader_name = v_val.clean_name
    WHERE leader_user_id = v_user_id
      AND status IN ('preparing', 'marching');
  END IF;

  IF to_regclass('public.world_rally_members') IS NOT NULL THEN
    UPDATE public.world_rally_members
    SET player_name = v_val.clean_name
    WHERE user_id = v_user_id;
  END IF;

  SELECT to_jsonb(p)
  INTO v_updated_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  v_result := jsonb_build_object(
    'success', true,
    'display_name', v_val.clean_name,
    'bullion_spent', v_cost_bullion,
    'is_first_choice', v_is_first_choice,
    'name_change_count', COALESCE(NULLIF(v_updated_profile->>'name_change_count', '')::int, v_change_count),
    'profile', COALESCE(v_updated_profile, '{}'::jsonb),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL AND to_regclass('public.mutation_idempotency_keys') IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'update_player_name', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 8. Grants & PostgREST schema reload
REVOKE ALL ON FUNCTION public.check_player_name_available(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.check_player_name_available(text) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.update_player_name(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_player_name(text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
