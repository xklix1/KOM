-- =============================================================================
-- Arab Empire — Step 6.51: Exclusive Tester Referral Event
-- =============================================================================
-- Rules:
-- - Exclusive to Admin-approved Testers (each tester gets a unique gift code).
-- - Eligible invitees: any account with HQ < 10 that has not redeemed a code yet.
-- - Instant welcome gift for invitee: 200 Bullion + 5x 15m speedups + 50,000 of
--   each resource (cash, food, iron, oil).
-- - +1 Play Point when invitee reaches HQ Lv.10 (automatic trigger).
-- - +1 Charge Point + 20% topup_balance cashback on EVERY approved topup of the
--   invitee during the event window (automatic trigger on topup_requests).
-- - Leaderboard is STRICTLY Admin-Only (testers see only their own stats).
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.referral_event_config (
  id int PRIMARY KEY CHECK (id = 1),
  is_active boolean NOT NULL DEFAULT false,
  starts_at timestamptz NOT NULL DEFAULT now(),
  ends_at timestamptz NOT NULL DEFAULT (now() + interval '14 days'),
  required_hq_level int NOT NULL DEFAULT 10 CHECK (required_hq_level >= 1 AND required_hq_level <= 30),
  cashback_percent numeric(5,2) NOT NULL DEFAULT 20.00 CHECK (cashback_percent >= 0 AND cashback_percent <= 100),
  welcome_bullion int NOT NULL DEFAULT 200,
  welcome_speedups_15m int NOT NULL DEFAULT 5,
  welcome_resources bigint NOT NULL DEFAULT 50000,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.referral_event_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.tester_referral_codes (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  code text NOT NULL UNIQUE,
  is_active boolean NOT NULL DEFAULT true,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tester_referral_codes_upper
  ON public.tester_referral_codes (upper(code));

CREATE TABLE IF NOT EXISTS public.player_referrals (
  invitee_user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  referrer_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  code_used text NOT NULL,
  invitee_device_id text,
  same_device_flagged boolean NOT NULL DEFAULT false,
  hq10_reached_at timestamptz,
  hq10_point_awarded boolean NOT NULL DEFAULT false,
  first_topup_point_awarded boolean NOT NULL DEFAULT false,
  total_topup_amount numeric(12,2) NOT NULL DEFAULT 0,
  total_cashback_awarded numeric(12,2) NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (invitee_user_id <> referrer_user_id)
);

CREATE INDEX IF NOT EXISTS idx_player_referrals_referrer
  ON public.player_referrals (referrer_user_id);

CREATE TABLE IF NOT EXISTS public.referral_cashback_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  referrer_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  invitee_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  topup_request_id uuid UNIQUE REFERENCES public.topup_requests(id) ON DELETE SET NULL,
  topup_amount numeric(12,2) NOT NULL,
  cashback_amount numeric(12,2) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_referral_cashback_logs_referrer
  ON public.referral_cashback_logs (referrer_user_id, created_at DESC);

ALTER TABLE public.referral_event_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tester_referral_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_referrals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.referral_cashback_logs ENABLE ROW LEVEL SECURITY;

-- Helper: Check if referral event is currently running
CREATE OR REPLACE FUNCTION public._is_referral_event_live()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.referral_event_config c
    WHERE c.id = 1
      AND c.is_active = true
      AND now() >= c.starts_at
      AND now() <= c.ends_at
  );
$$;

-- Helper: Award HQ Lv.10 play point to referrer if eligible
CREATE OR REPLACE FUNCTION public._try_award_referral_hq_point(p_invitee_id uuid, p_hq_level int)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cfg public.referral_event_config%ROWTYPE;
  v_ref public.player_referrals%ROWTYPE;
BEGIN
  IF p_invitee_id IS NULL THEN
    RETURN;
  END IF;

  SELECT * INTO v_cfg FROM public.referral_event_config WHERE id = 1;
  IF NOT FOUND OR NOT v_cfg.is_active OR now() < v_cfg.starts_at OR now() > v_cfg.ends_at THEN
    RETURN;
  END IF;

  IF COALESCE(p_hq_level, 1) < v_cfg.required_hq_level THEN
    RETURN;
  END IF;

  SELECT * INTO v_ref
  FROM public.player_referrals
  WHERE invitee_user_id = p_invitee_id
    AND hq10_point_awarded = false
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN;
  END IF;

  UPDATE public.player_referrals
  SET
    hq10_reached_at = now(),
    hq10_point_awarded = true
  WHERE invitee_user_id = p_invitee_id;
END;
$$;

-- Trigger 1: On player_profiles.hq_level update
CREATE OR REPLACE FUNCTION public._trg_referral_on_profile_hq()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF COALESCE(NEW.hq_level, 1) >= 10 AND COALESCE(NEW.hq_level, 1) > COALESCE(OLD.hq_level, 1) THEN
    PERFORM public._try_award_referral_hq_point(COALESCE(NEW.user_id, NEW.id), NEW.hq_level);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_referral_on_profile_hq ON public.player_profiles;
CREATE TRIGGER trg_referral_on_profile_hq
AFTER UPDATE OF hq_level ON public.player_profiles
FOR EACH ROW
EXECUTE FUNCTION public._trg_referral_on_profile_hq();

-- Trigger 2: On player_buildings (parent_hq) level update
CREATE OR REPLACE FUNCTION public._trg_referral_on_building_hq()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.building_key = 'parent_hq' AND COALESCE(NEW.level, 1) >= 10 AND COALESCE(NEW.level, 1) > COALESCE(OLD.level, 1) THEN
    PERFORM public._try_award_referral_hq_point(NEW.user_id, NEW.level);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_referral_on_building_hq ON public.player_buildings;
CREATE TRIGGER trg_referral_on_building_hq
AFTER UPDATE OF level ON public.player_buildings
FOR EACH ROW
EXECUTE FUNCTION public._trg_referral_on_building_hq();

-- Trigger 3: Automatic 20% cashback + 1 charge point when invitee topup is approved
CREATE OR REPLACE FUNCTION public._trg_referral_on_topup_approved()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cfg public.referral_event_config%ROWTYPE;
  v_ref public.player_referrals%ROWTYPE;
  v_cashback numeric(12,2);
  v_invitee_name text;
BEGIN
  IF NEW.status <> 'approved' OR COALESCE(OLD.status, '') = 'approved' THEN
    RETURN NEW;
  END IF;

  SELECT * INTO v_cfg FROM public.referral_event_config WHERE id = 1;
  IF NOT FOUND OR NOT v_cfg.is_active OR now() < v_cfg.starts_at OR now() > v_cfg.ends_at THEN
    RETURN NEW;
  END IF;

  SELECT * INTO v_ref
  FROM public.player_referrals
  WHERE invitee_user_id = NEW.user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN NEW;
  END IF;

  -- Idempotency check
  IF EXISTS (SELECT 1 FROM public.referral_cashback_logs WHERE topup_request_id = NEW.id) THEN
    RETURN NEW;
  END IF;

  v_cashback := ROUND((COALESCE(NEW.amount, 0)::numeric * v_cfg.cashback_percent) / 100.0, 2);

  INSERT INTO public.referral_cashback_logs (
    referrer_user_id, invitee_user_id, topup_request_id, topup_amount, cashback_amount
  ) VALUES (
    v_ref.referrer_user_id, NEW.user_id, NEW.id, COALESCE(NEW.amount, 0), v_cashback
  );

  UPDATE public.player_referrals
  SET
    first_topup_point_awarded = true,
    total_topup_amount = total_topup_amount + COALESCE(NEW.amount, 0),
    total_cashback_awarded = total_cashback_awarded + v_cashback
  WHERE invitee_user_id = NEW.user_id;

  IF v_cashback > 0 THEN
    UPDATE public.player_profiles
    SET topup_balance = COALESCE(topup_balance, 0) + v_cashback
    WHERE id = v_ref.referrer_user_id OR user_id = v_ref.referrer_user_id;
  END IF;

  -- Notify tester via in-game system mail if player_mail table exists
  IF to_regclass('public.player_mail') IS NOT NULL THEN
    SELECT COALESCE(NULLIF(trim(company_name), ''), NULLIF(trim(display_name), ''), 'قائد')
    INTO v_invitee_name
    FROM public.player_profiles
    WHERE id = NEW.user_id OR user_id = NEW.user_id
    LIMIT 1;

    INSERT INTO public.player_mail (
      user_id, category, title_ar, title_en, body_ar, body_en
    ) VALUES (
      v_ref.referrer_user_id,
      'system',
      'مكافأة دعوة تيستر (+$' || trim(to_char(v_cashback, 'FM999999990.00')) || ')',
      'Tester Referral Cashback (+$' || trim(to_char(v_cashback, 'FM999999990.00')) || ')',
      'قام القائد (' || COALESCE(v_invitee_name, 'قائد') || ') المدعو عبر كودك بشحن رصيد في اللعبة! تمت إضافة $' || trim(to_char(v_cashback, 'FM999999990.00')) || ' (20%) إلى رصيد متجرك تلقائياً واحتساب نقطة الشحن.',
      'Your invited commander (' || COALESCE(v_invitee_name, 'Commander') || ') completed a top-up! $' || trim(to_char(v_cashback, 'FM999999990.00')) || ' (20%) store balance has been credited automatically.'
    );
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_referral_on_topup_approved ON public.topup_requests;
CREATE TRIGGER trg_referral_on_topup_approved
AFTER UPDATE OF status ON public.topup_requests
FOR EACH ROW
EXECUTE FUNCTION public._trg_referral_on_topup_approved();

-- =============================================================================
-- Player RPC 1: Get my personal referral status (NO public leaderboard!)
-- =============================================================================
CREATE OR REPLACE FUNCTION public.get_my_referral_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_cfg public.referral_event_config%ROWTYPE;
  v_tester public.tester_referral_codes%ROWTYPE;
  v_my_redeem public.player_referrals%ROWTYPE;
  v_hq_level int := 1;
  v_is_live boolean := false;
  v_invitees jsonb := '[]'::jsonb;
  v_total_invited int := 0;
  v_hq10_count int := 0;
  v_paid_count int := 0;
  v_total_cashback numeric(12,2) := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT * INTO v_cfg FROM public.referral_event_config WHERE id = 1;
  v_is_live := v_cfg.is_active AND now() >= v_cfg.starts_at AND now() <= v_cfg.ends_at;

  SELECT GREATEST(
    COALESCE(p.hq_level, 1),
    COALESCE((SELECT MAX(b.level) FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq'), 1)
  )
  INTO v_hq_level
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT * INTO v_tester
  FROM public.tester_referral_codes
  WHERE user_id = v_user_id AND is_active = true;

  SELECT * INTO v_my_redeem
  FROM public.player_referrals
  WHERE invitee_user_id = v_user_id;

  IF v_tester.user_id IS NOT NULL THEN
    SELECT
      COUNT(*)::int,
      COUNT(*) FILTER (WHERE r.hq10_point_awarded)::int,
      COUNT(*) FILTER (WHERE r.first_topup_point_awarded)::int,
      COALESCE(SUM(r.total_cashback_awarded), 0)::numeric(12,2),
      COALESCE(jsonb_agg(
        jsonb_build_object(
          'display_name', COALESCE(NULLIF(trim(p.company_name), ''), NULLIF(trim(p.display_name), ''), 'قائد'),
          'hq_level', GREATEST(COALESCE(p.hq_level, 1), COALESCE((SELECT MAX(b.level) FROM public.player_buildings b WHERE b.user_id = r.invitee_user_id AND b.building_key = 'parent_hq'), 1)),
          'hq10_awarded', r.hq10_point_awarded,
          'topup_awarded', r.first_topup_point_awarded,
          'cashback_earned', r.total_cashback_awarded,
          'joined_at', r.created_at
        ) ORDER BY r.created_at DESC
      ), '[]'::jsonb)
    INTO v_total_invited, v_hq10_count, v_paid_count, v_total_cashback, v_invitees
    FROM public.player_referrals r
    LEFT JOIN public.player_profiles p ON p.id = r.invitee_user_id OR p.user_id = r.invitee_user_id
    WHERE r.referrer_user_id = v_user_id;
  END IF;

  RETURN jsonb_build_object(
    'event', jsonb_build_object(
      'is_active', v_cfg.is_active,
      'is_live', v_is_live,
      'starts_at', v_cfg.starts_at,
      'ends_at', v_cfg.ends_at,
      'required_hq_level', v_cfg.required_hq_level,
      'cashback_percent', v_cfg.cashback_percent,
      'welcome_bullion', v_cfg.welcome_bullion,
      'welcome_speedups_15m', v_cfg.welcome_speedups_15m,
      'welcome_resources', v_cfg.welcome_resources
    ),
    'my_hq_level', COALESCE(v_hq_level, 1),
    'is_tester', (v_tester.user_id IS NOT NULL),
    'my_code', v_tester.code,
    'my_stats', jsonb_build_object(
      'total_invited', v_total_invited,
      'hq10_count', v_hq10_count,
      'paid_count', v_paid_count,
      'total_points', v_hq10_count + v_paid_count,
      'total_cashback', v_total_cashback
    ),
    'my_invitees', v_invitees,
    'redeemed_code', v_my_redeem.code_used,
    'can_redeem', (
      v_is_live
      AND v_my_redeem.invitee_user_id IS NULL
      AND COALESCE(v_hq_level, 1) < v_cfg.required_hq_level
    )
  );
END;
$$;

-- =============================================================================
-- Player RPC 2: Redeem a tester's referral code + grant instant welcome gift
-- =============================================================================
CREATE OR REPLACE FUNCTION public.redeem_tester_referral_code(
  p_code text,
  p_device_id text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_clean_code text := upper(trim(COALESCE(p_code, '')));
  v_cfg public.referral_event_config%ROWTYPE;
  v_tester public.tester_referral_codes%ROWTYPE;
  v_hq_level int := 1;
  v_device text := NULLIF(trim(COALESCE(p_device_id, '')), '');
  v_same_device boolean := false;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_clean_code = '' THEN
    RAISE EXCEPTION 'INVALID_CODE:يرجى إدخال كود الدعوة أولاً.';
  END IF;

  SELECT * INTO v_cfg FROM public.referral_event_config WHERE id = 1;
  IF NOT FOUND OR NOT v_cfg.is_active OR now() < v_cfg.starts_at OR now() > v_cfg.ends_at THEN
    RAISE EXCEPTION 'EVENT_INACTIVE:حدث دعوة التيسترز غير نشط حالياً.';
  END IF;

  IF EXISTS (SELECT 1 FROM public.player_referrals WHERE invitee_user_id = v_user_id) THEN
    RAISE EXCEPTION 'ALREADY_REDEEMED:لقد قمت باستخدام كود دعوة من قبل.';
  END IF;

  SELECT GREATEST(
    COALESCE(p.hq_level, 1),
    COALESCE((SELECT MAX(b.level) FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq'), 1)
  )
  INTO v_hq_level
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  IF COALESCE(v_hq_level, 1) >= v_cfg.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_HIGH:هذا الكود متاح فقط للاعبين الذين لم يصل مقرهم بعد إلى مستوى %.', v_cfg.required_hq_level;
  END IF;

  SELECT * INTO v_tester
  FROM public.tester_referral_codes
  WHERE upper(code) = v_clean_code AND is_active = true
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'CODE_NOT_FOUND:كود الدعوة غير صحيح أو غير مفعّل.';
  END IF;

  IF v_tester.user_id = v_user_id THEN
    RAISE EXCEPTION 'SELF_REFERRAL:لا يمكنك استخدام كود الدعوة الخاص بك.';
  END IF;

  -- Resolve latest bound device if not passed
  IF v_device IS NULL AND to_regclass('public.player_device_bindings') IS NOT NULL THEN
    SELECT db.device_id INTO v_device
    FROM public.player_device_bindings db
    WHERE db.user_id = v_user_id
    ORDER BY db.last_seen_at DESC
    LIMIT 1;
  END IF;

  -- Check if invitee shares exact same device_id with the referrer (block self-alt!)
  IF v_device IS NOT NULL AND to_regclass('public.player_device_bindings') IS NOT NULL THEN
    IF EXISTS (
      SELECT 1 FROM public.player_device_bindings db
      WHERE db.user_id = v_tester.user_id AND db.device_id = v_device
    ) THEN
      RAISE EXCEPTION 'SAME_DEVICE:لا يمكن استخدام كود دعوة من نفس جهاز صاحب الكود.';
    END IF;

    -- Flag if another invitee already used this exact device
    IF EXISTS (
      SELECT 1 FROM public.player_referrals r
      WHERE r.invitee_device_id = v_device
    ) THEN
      v_same_device := true;
    END IF;
  END IF;

  INSERT INTO public.player_referrals (
    invitee_user_id, referrer_user_id, code_used, invitee_device_id, same_device_flagged
  ) VALUES (
    v_user_id, v_tester.user_id, v_tester.code, v_device, v_same_device
  );

  -- Grant instant welcome gift: 200 bullion + 50,000 of each resource
  UPDATE public.player_profiles
  SET
    bullion = COALESCE(bullion, 0) + v_cfg.welcome_bullion,
    cash = COALESCE(cash, 0) + v_cfg.welcome_resources,
    food = COALESCE(food, 0) + v_cfg.welcome_resources,
    iron = COALESCE(iron, 0) + v_cfg.welcome_resources,
    oil = COALESCE(oil, 0) + v_cfg.welcome_resources
  WHERE id = v_user_id OR user_id = v_user_id;

  -- Grant 5x 15m speedups in bag
  IF to_regclass('public.player_bag_items') IS NOT NULL AND v_cfg.welcome_speedups_15m > 0 THEN
    INSERT INTO public.player_bag_items (user_id, item_key, quantity)
    VALUES (v_user_id, 'speedup_15m', v_cfg.welcome_speedups_15m)
    ON CONFLICT (user_id, item_key)
    DO UPDATE SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = now();
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'code_used', v_tester.code,
    'welcome_bullion', v_cfg.welcome_bullion,
    'welcome_speedups_15m', v_cfg.welcome_speedups_15m,
    'welcome_resources', v_cfg.welcome_resources
  );
END;
$$;

-- =============================================================================
-- Admin RPCs (Strictly guarded by public.is_kom_admin())
-- =============================================================================
CREATE OR REPLACE FUNCTION public.admin_get_referral_dashboard()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cfg public.referral_event_config%ROWTYPE;
  v_leaderboard jsonb := '[]'::jsonb;
  v_logs jsonb := '[]'::jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN:Admin only';
  END IF;

  SELECT * INTO v_cfg FROM public.referral_event_config WHERE id = 1;

  WITH agg AS (
    SELECT
      t.user_id,
      t.code,
      t.is_active,
      t.created_at,
      COALESCE(NULLIF(trim(p.company_name), ''), NULLIF(trim(p.display_name), ''), 'قائد') AS display_name,
      COALESCE(p.account_code, 'AE-' || upper(substr(t.user_id::text, 1, 6))) AS account_code,
      COUNT(r.invitee_user_id)::int AS total_invited,
      COUNT(r.invitee_user_id) FILTER (WHERE r.hq10_point_awarded)::int AS hq10_count,
      COUNT(r.invitee_user_id) FILTER (WHERE r.first_topup_point_awarded)::int AS paid_count,
      COUNT(r.invitee_user_id) FILTER (WHERE r.same_device_flagged)::int AS flagged_count,
      COALESCE(SUM(r.total_topup_amount), 0)::numeric(12,2) AS total_topup_volume,
      COALESCE(SUM(r.total_cashback_awarded), 0)::numeric(12,2) AS total_cashback_awarded
    FROM public.tester_referral_codes t
    LEFT JOIN public.player_profiles p ON p.id = t.user_id OR p.user_id = t.user_id
    LEFT JOIN public.player_referrals r ON r.referrer_user_id = t.user_id
    GROUP BY t.user_id, t.code, t.is_active, t.created_at, p.company_name, p.display_name, p.account_code
  )
  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'rank', rn,
      'user_id', user_id,
      'display_name', display_name,
      'account_code', account_code,
      'code', code,
      'is_active', is_active,
      'total_invited', total_invited,
      'hq10_count', hq10_count,
      'paid_count', paid_count,
      'total_points', hq10_count + paid_count,
      'flagged_count', flagged_count,
      'total_topup_volume', total_topup_volume,
      'total_cashback_awarded', total_cashback_awarded
    ) ORDER BY rn ASC
  ), '[]'::jsonb)
  INTO v_leaderboard
  FROM (
    SELECT *, ROW_NUMBER() OVER (
      ORDER BY (hq10_count + paid_count) DESC, total_cashback_awarded DESC, total_invited DESC, created_at ASC
    )::int AS rn
    FROM agg
  ) ranked;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', l.id,
      'referrer_name', COALESCE(NULLIF(trim(pr.company_name), ''), NULLIF(trim(pr.display_name), ''), 'تيستر'),
      'invitee_name', COALESCE(NULLIF(trim(pi.company_name), ''), NULLIF(trim(pi.display_name), ''), 'لاعب'),
      'topup_amount', l.topup_amount,
      'cashback_amount', l.cashback_amount,
      'created_at', l.created_at
    ) ORDER BY l.created_at DESC
  ), '[]'::jsonb)
  INTO v_logs
  FROM (SELECT * FROM public.referral_cashback_logs ORDER BY created_at DESC LIMIT 30) l
  LEFT JOIN public.player_profiles pr ON pr.id = l.referrer_user_id OR pr.user_id = l.referrer_user_id
  LEFT JOIN public.player_profiles pi ON pi.id = l.invitee_user_id OR pi.user_id = l.invitee_user_id;

  RETURN jsonb_build_object(
    'config', to_jsonb(v_cfg),
    'is_live', (v_cfg.is_active AND now() >= v_cfg.starts_at AND now() <= v_cfg.ends_at),
    'leaderboard', v_leaderboard,
    'recent_cashbacks', v_logs
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_referral_event_config(
  p_is_active boolean,
  p_starts_at timestamptz,
  p_ends_at timestamptz,
  p_required_hq_level int DEFAULT 10,
  p_cashback_percent numeric DEFAULT 20.00
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cfg public.referral_event_config%ROWTYPE;
BEGIN
  IF NOT public.is_kom_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN:Admin only';
  END IF;

  UPDATE public.referral_event_config
  SET
    is_active = COALESCE(p_is_active, is_active),
    starts_at = COALESCE(p_starts_at, starts_at),
    ends_at = COALESCE(p_ends_at, ends_at),
    required_hq_level = GREATEST(1, LEAST(30, COALESCE(p_required_hq_level, 10))),
    cashback_percent = GREATEST(0, LEAST(100, COALESCE(p_cashback_percent, 20.00))),
    updated_at = now()
  WHERE id = 1
  RETURNING * INTO v_cfg;

  RETURN to_jsonb(v_cfg);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_tester_code(
  p_user_id uuid,
  p_code text DEFAULT NULL,
  p_is_active boolean DEFAULT true
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean text := upper(regexp_replace(trim(COALESCE(p_code, '')), '[^A-Za-z0-9_-]', '', 'g'));
  v_row public.tester_referral_codes%ROWTYPE;
BEGIN
  IF NOT public.is_kom_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN:Admin only';
  END IF;

  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'USER_ID_REQUIRED';
  END IF;

  IF v_clean = '' THEN
    v_clean := 'AE-' || upper(substr(replace(p_user_id::text, '-', ''), 1, 6));
  END IF;

  INSERT INTO public.tester_referral_codes (user_id, code, is_active, created_by, updated_at)
  VALUES (p_user_id, v_clean, COALESCE(p_is_active, true), auth.uid(), now())
  ON CONFLICT (user_id)
  DO UPDATE SET
    code = EXCLUDED.code,
    is_active = EXCLUDED.is_active,
    updated_at = now()
  RETURNING * INTO v_row;

  RETURN to_jsonb(v_row);
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_referral_status() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_my_referral_status() TO authenticated;

REVOKE ALL ON FUNCTION public.redeem_tester_referral_code(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.redeem_tester_referral_code(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_get_referral_dashboard() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_get_referral_dashboard() TO authenticated;

REVOKE ALL ON FUNCTION public.admin_update_referral_event_config(boolean, timestamptz, timestamptz, int, numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_update_referral_event_config(boolean, timestamptz, timestamptz, int, numeric) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_set_tester_code(uuid, text, boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_set_tester_code(uuid, text, boolean) TO authenticated;
