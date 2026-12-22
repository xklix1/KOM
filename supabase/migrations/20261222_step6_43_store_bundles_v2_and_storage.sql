-- =============================================================================
-- KOM 2.0 — Step 6.43: Store Bundles v2 (Banners, Limits, Timers, USD/EGP)
--                      + Supabase Storage Bucket `bundle-banners`
-- =============================================================================
-- 1. Creates public storage bucket `bundle-banners` (admin-only write, public read).
-- 2. Adds `usd_to_egp_rate` to `app_payment_settings` (default 50.00).
-- 3. Extends `store_bundles` with:
--      - category ('value' | 'offer' | 'hero')
--      - banner_image_url (text)
--      - max_purchases (int, 0 = unlimited, >= 1 = max purchases before hiding)
--      - bonus_bullion (int) & bonus_pct (int)
--      - starts_at / expires_at (timestamptz, NULL = permanent)
-- 4. Updates `get_store_and_wallet_state`, `purchase_store_bundle`,
--    `admin_upsert_store_bundle`, `admin_list_all_bundles`, and
--    `admin_update_payment_settings`.
-- Safe to run multiple times (idempotent).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Storage Bucket for Bundle Banners (16:9 recommended, max 5MB)
-- -----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'bundle-banners',
  'bundle-banners',
  true,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = true,
  file_size_limit = 5242880,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

DROP POLICY IF EXISTS "bundle_banners_public_read" ON storage.objects;
CREATE POLICY "bundle_banners_public_read"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'bundle-banners');

DROP POLICY IF EXISTS "bundle_banners_admin_insert" ON storage.objects;
CREATE POLICY "bundle_banners_admin_insert"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'bundle-banners' AND public.is_kom_admin());

DROP POLICY IF EXISTS "bundle_banners_admin_update" ON storage.objects;
CREATE POLICY "bundle_banners_admin_update"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (bucket_id = 'bundle-banners' AND public.is_kom_admin())
  WITH CHECK (bucket_id = 'bundle-banners' AND public.is_kom_admin());

DROP POLICY IF EXISTS "bundle_banners_admin_delete" ON storage.objects;
CREATE POLICY "bundle_banners_admin_delete"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (bucket_id = 'bundle-banners' AND public.is_kom_admin());

-- -----------------------------------------------------------------------------
-- 2. Payment Settings: USD -> EGP exchange rate
-- -----------------------------------------------------------------------------
ALTER TABLE public.app_payment_settings
  ADD COLUMN IF NOT EXISTS usd_to_egp_rate numeric(10,2) NOT NULL DEFAULT 50.00;

UPDATE public.app_payment_settings
SET currency_label = 'USD',
    usd_to_egp_rate = COALESCE(NULLIF(usd_to_egp_rate, 0), 50.00)
WHERE id = 1;

DROP FUNCTION IF EXISTS public.admin_update_payment_settings(text, text, text, text, numeric);
DROP FUNCTION IF EXISTS public.admin_update_payment_settings(text, text, text, text, numeric, numeric);

CREATE OR REPLACE FUNCTION public.admin_update_payment_settings(
  p_vodafone text,
  p_instapay text,
  p_paypal text,
  p_currency text,
  p_war_pass_price numeric,
  p_usd_to_egp_rate numeric DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  UPDATE public.app_payment_settings
  SET vodafone_cash_number = COALESCE(p_vodafone, vodafone_cash_number),
      instapay_link = COALESCE(p_instapay, instapay_link),
      paypal_email = COALESCE(p_paypal, paypal_email),
      currency_label = COALESCE(NULLIF(trim(p_currency), ''), 'USD'),
      war_pass_price = GREATEST(0.5, COALESCE(p_war_pass_price, war_pass_price)),
      usd_to_egp_rate = CASE
        WHEN p_usd_to_egp_rate IS NOT NULL AND p_usd_to_egp_rate > 0 THEN p_usd_to_egp_rate
        ELSE usd_to_egp_rate
      END,
      updated_at = timezone('utc', now())
  WHERE id = 1;
  RETURN jsonb_build_object('ok', true);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_update_payment_settings(text, text, text, text, numeric, numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_payment_settings(text, text, text, text, numeric, numeric) TO authenticated;

-- -----------------------------------------------------------------------------
-- 3. Extend store_bundles Table
-- -----------------------------------------------------------------------------
ALTER TABLE public.store_bundles
  ADD COLUMN IF NOT EXISTS category text NOT NULL DEFAULT 'value',
  ADD COLUMN IF NOT EXISTS banner_image_url text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS max_purchases int NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS bonus_bullion int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS bonus_pct int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS starts_at timestamptz,
  ADD COLUMN IF NOT EXISTS expires_at timestamptz;

-- Seed nice defaults on existing starter bundles if not yet customized
UPDATE public.store_bundles
SET category = 'value',
    max_purchases = GREATEST(max_purchases, 2),
    bonus_bullion = CASE WHEN bonus_bullion = 0 THEN 250 ELSE bonus_bullion END,
    bonus_pct = CASE WHEN bonus_pct = 0 THEN 50 ELSE bonus_pct END
WHERE title_en = 'Royal Speedup Pack';

UPDATE public.store_bundles
SET category = 'offer',
    max_purchases = GREATEST(max_purchases, 3),
    bonus_bullion = CASE WHEN bonus_bullion = 0 THEN 600 ELSE bonus_bullion END,
    bonus_pct = CASE WHEN bonus_pct = 0 THEN 50 ELSE bonus_pct END
WHERE title_en = 'Elite Gear Forge Pack';

UPDATE public.store_bundles
SET category = 'hero',
    max_purchases = GREATEST(max_purchases, 2),
    bonus_bullion = CASE WHEN bonus_bullion = 0 THEN 350 ELSE bonus_bullion END,
    bonus_pct = CASE WHEN bonus_pct = 0 THEN 50 ELSE bonus_pct END
WHERE title_en = 'Castle Shields & Buffs Pack';

-- -----------------------------------------------------------------------------
-- 4. Updated get_store_and_wallet_state() — filters expired & maxed-out bundles
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_store_and_wallet_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_bal numeric(12,2) := 0;
  v_bullion bigint := 0;
  v_settings jsonb;
  v_bundles jsonb;
  v_requests jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;

  SELECT COALESCE(topup_balance, 0), COALESCE(bullion, 0)
  INTO v_bal, v_bullion
  FROM public.player_profiles
  WHERE id = v_uid OR user_id = v_uid
  LIMIT 1;

  SELECT to_jsonb(s) INTO v_settings FROM public.app_payment_settings s WHERE id = 1;

  WITH bundle_stats AS (
    SELECT
      b.*,
      CASE
        WHEN b.purchase_limit_type = 'unlimited' OR COALESCE(b.max_purchases, 0) <= 0 THEN 0
        WHEN b.purchase_limit_type = 'daily' THEN (
          SELECT count(*)::int FROM public.store_bundle_purchases p
          WHERE p.user_id = v_uid AND p.bundle_id = b.id
            AND p.purchased_at >= date_trunc('day', v_now)
        )
        WHEN b.purchase_limit_type = 'weekly' THEN (
          SELECT count(*)::int FROM public.store_bundle_purchases p
          WHERE p.user_id = v_uid AND p.bundle_id = b.id
            AND p.purchased_at >= v_now - interval '7 days'
        )
        ELSE (
          SELECT count(*)::int FROM public.store_bundle_purchases p
          WHERE p.user_id = v_uid AND p.bundle_id = b.id
        )
      END AS user_purchased_count
    FROM public.store_bundles b
    WHERE b.is_active = true
      AND (b.starts_at IS NULL OR b.starts_at <= v_now)
      AND (b.expires_at IS NULL OR b.expires_at > v_now)
  ),
  visible_bundles AS (
    SELECT
      bs.*,
      CASE
        WHEN bs.purchase_limit_type = 'unlimited' OR COALESCE(bs.max_purchases, 0) <= 0 THEN -1
        ELSE GREATEST(0, bs.max_purchases - bs.user_purchased_count)
      END AS remaining_purchases
    FROM bundle_stats bs
  )
  SELECT COALESCE(
    jsonb_agg(
      (to_jsonb(vb) || jsonb_build_object(
        'user_purchased_count', vb.user_purchased_count,
        'remaining_purchases', vb.remaining_purchases
      ))
      ORDER BY vb.sort_order ASC, vb.created_at DESC
    ),
    '[]'::jsonb
  )
  INTO v_bundles
  FROM visible_bundles vb
  WHERE vb.remaining_purchases = -1 OR vb.remaining_purchases > 0;

  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC), '[]'::jsonb)
  INTO v_requests
  FROM (
    SELECT * FROM public.topup_requests WHERE user_id = v_uid ORDER BY created_at DESC LIMIT 20
  ) r;

  RETURN jsonb_build_object(
    'topup_balance', v_bal,
    'bullion', v_bullion,
    'server_time', v_now,
    'payment_settings', COALESCE(v_settings, '{}'::jsonb),
    'bundles', v_bundles,
    'my_requests', v_requests
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 5. Updated purchase_store_bundle() — enforces max_purchases, timer, bonus, VIP
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.purchase_store_bundle(
  p_bundle_id uuid,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_existing jsonb;
  v_bundle public.store_bundles%ROWTYPE;
  v_bal numeric(12,2) := 0;
  v_prev_count int := 0;
  v_max_allowed int := 1;
  v_cash bigint; v_food bigint; v_iron bigint; v_oil bigint;
  v_bullion int; v_vip_pts bigint;
  v_cur_vip_pts bigint := 0; v_new_vip_lvl int := 1;
  v_k text; v_v int;
  v_result jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  IF p_idempotency_key IS NOT NULL THEN
    SELECT response INTO v_existing FROM public.mutation_idempotency_keys
    WHERE idempotency_key = p_idempotency_key AND user_id = v_uid;
    IF FOUND THEN RETURN v_existing; END IF;
  END IF;

  SELECT * INTO v_bundle FROM public.store_bundles WHERE id = p_bundle_id AND is_active = true;
  IF NOT FOUND THEN RAISE EXCEPTION 'BUNDLE_UNAVAILABLE:Bundle not available'; END IF;

  IF v_bundle.starts_at IS NOT NULL AND v_bundle.starts_at > v_now THEN
    RAISE EXCEPTION 'BUNDLE_NOT_STARTED:This bundle is not active yet';
  END IF;
  IF v_bundle.expires_at IS NOT NULL AND v_bundle.expires_at <= v_now THEN
    RAISE EXCEPTION 'BUNDLE_EXPIRED:This bundle has expired';
  END IF;

  IF v_bundle.purchase_limit_type <> 'unlimited' AND COALESCE(v_bundle.max_purchases, 1) > 0 THEN
    v_max_allowed := GREATEST(1, COALESCE(v_bundle.max_purchases, 1));
    IF v_bundle.purchase_limit_type = 'daily' THEN
      SELECT count(*)::int INTO v_prev_count FROM public.store_bundle_purchases
      WHERE user_id = v_uid AND bundle_id = p_bundle_id
        AND purchased_at >= date_trunc('day', v_now);
      IF v_prev_count >= v_max_allowed THEN
        RAISE EXCEPTION 'BUNDLE_LIMIT_REACHED:Daily purchase limit reached';
      END IF;
    ELSIF v_bundle.purchase_limit_type = 'weekly' THEN
      SELECT count(*)::int INTO v_prev_count FROM public.store_bundle_purchases
      WHERE user_id = v_uid AND bundle_id = p_bundle_id
        AND purchased_at >= v_now - interval '7 days';
      IF v_prev_count >= v_max_allowed THEN
        RAISE EXCEPTION 'BUNDLE_LIMIT_REACHED:Weekly purchase limit reached';
      END IF;
    ELSE
      -- 'once' or 'total'
      SELECT count(*)::int INTO v_prev_count FROM public.store_bundle_purchases
      WHERE user_id = v_uid AND bundle_id = p_bundle_id;
      IF v_prev_count >= v_max_allowed THEN
        RAISE EXCEPTION 'BUNDLE_LIMIT_REACHED:Maximum purchases reached for this bundle';
      END IF;
    END IF;
  END IF;

  SELECT COALESCE(topup_balance, 0), COALESCE(vip_points, 0)
  INTO v_bal, v_cur_vip_pts
  FROM public.player_profiles
  WHERE id = v_uid OR user_id = v_uid
  LIMIT 1 FOR UPDATE;

  IF v_bal < v_bundle.price_topup THEN
    RAISE EXCEPTION 'INSUFFICIENT_TOPUP_BALANCE:Need $%', v_bundle.price_topup;
  END IF;

  v_cash := COALESCE((v_bundle.rewards_json->>'cash')::bigint, 0);
  v_food := COALESCE((v_bundle.rewards_json->>'food')::bigint, 0);
  v_iron := COALESCE((v_bundle.rewards_json->>'iron')::bigint, 0);
  v_oil := COALESCE((v_bundle.rewards_json->>'oil')::bigint, 0);
  v_bullion := COALESCE((v_bundle.rewards_json->>'bullion')::int, 0) + GREATEST(0, COALESCE(v_bundle.bonus_bullion, 0));
  v_vip_pts := COALESCE((v_bundle.rewards_json->>'vip_points')::bigint, 0);

  IF v_vip_pts > 0 AND to_regprocedure('public.compute_vip_level_for_points(bigint)') IS NOT NULL THEN
    v_new_vip_lvl := public.compute_vip_level_for_points(v_cur_vip_pts + v_vip_pts);
  END IF;

  UPDATE public.player_profiles
  SET topup_balance = topup_balance - v_bundle.price_topup,
      cash = cash + v_cash,
      food = food + v_food,
      iron = iron + v_iron,
      oil = oil + v_oil,
      bullion = bullion + v_bullion,
      vip_points = COALESCE(vip_points, 0) + v_vip_pts,
      vip_level = CASE WHEN v_vip_pts > 0 THEN GREATEST(COALESCE(vip_level, 1), v_new_vip_lvl) ELSE vip_level END,
      updated_at = v_now
  WHERE id = v_uid OR user_id = v_uid;

  FOR v_k, v_v IN
    SELECT key, GREATEST(0, COALESCE(value::int, 0))
    FROM jsonb_each_text(COALESCE(v_bundle.rewards_json->'items', '{}'::jsonb))
  LOOP
    IF v_v > 0 THEN
      INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
      VALUES (v_uid, v_k, v_v, v_now)
      ON CONFLICT (user_id, item_key) DO UPDATE
      SET quantity = public.player_bag_items.quantity + EXCLUDED.quantity, updated_at = v_now;
    END IF;
  END LOOP;

  INSERT INTO public.store_bundle_purchases (user_id, bundle_id, price_paid, purchased_at)
  VALUES (v_uid, p_bundle_id, v_bundle.price_topup, v_now);

  v_result := jsonb_build_object(
    'ok', true,
    'bundle_id', p_bundle_id,
    'new_topup_balance', v_bal - v_bundle.price_topup
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_uid, 'purchase_store_bundle', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- -----------------------------------------------------------------------------
-- 6. Updated admin_upsert_store_bundle() & admin_list_all_bundles()
-- -----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.admin_upsert_store_bundle(uuid, text, text, text, numeric, int, text, text, jsonb, boolean, int);
DROP FUNCTION IF EXISTS public.admin_upsert_store_bundle(uuid, text, text, text, numeric, int, text, text, jsonb, boolean, int, text, text, int, int, int, timestamptz, timestamptz);

CREATE OR REPLACE FUNCTION public.admin_upsert_store_bundle(
  p_id uuid,
  p_title_ar text,
  p_title_en text,
  p_desc_ar text,
  p_price numeric,
  p_value_pct int,
  p_badge text,
  p_limit_type text,
  p_rewards jsonb,
  p_is_active boolean,
  p_sort_order int,
  p_category text DEFAULT 'value',
  p_banner_image_url text DEFAULT '',
  p_max_purchases int DEFAULT 1,
  p_bonus_bullion int DEFAULT 0,
  p_bonus_pct int DEFAULT 0,
  p_starts_at timestamptz DEFAULT NULL,
  p_expires_at timestamptz DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id uuid;
  v_clean_cat text := CASE
    WHEN lower(trim(COALESCE(p_category, 'value'))) IN ('value', 'offer', 'hero')
      THEN lower(trim(p_category))
    ELSE 'value'
  END;
  v_clean_limit text := CASE
    WHEN lower(trim(COALESCE(p_limit_type, 'total'))) IN ('once', 'total', 'daily', 'weekly', 'unlimited')
      THEN lower(trim(p_limit_type))
    ELSE 'total'
  END;
  v_max_p int := CASE
    WHEN v_clean_limit = 'unlimited' THEN 0
    ELSE GREATEST(1, COALESCE(p_max_purchases, 1))
  END;
BEGIN
  IF NOT public.is_kom_admin() THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;
  IF p_id IS NULL THEN
    INSERT INTO public.store_bundles (
      title_ar, title_en, description_ar, price_topup, value_pct,
      badge_text, purchase_limit_type, rewards_json, is_active, sort_order,
      category, banner_image_url, max_purchases, bonus_bullion, bonus_pct,
      starts_at, expires_at
    )
    VALUES (
      p_title_ar, COALESCE(p_title_en, ''), COALESCE(p_desc_ar, ''),
      GREATEST(0.5, p_price), GREATEST(100, COALESCE(p_value_pct, 300)),
      COALESCE(p_badge, 'عرض مميز'), v_clean_limit,
      COALESCE(p_rewards, '{}'::jsonb), COALESCE(p_is_active, true), COALESCE(p_sort_order, 10),
      v_clean_cat, COALESCE(trim(p_banner_image_url), ''), v_max_p,
      GREATEST(0, COALESCE(p_bonus_bullion, 0)), GREATEST(0, COALESCE(p_bonus_pct, 0)),
      p_starts_at, p_expires_at
    )
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.store_bundles
    SET title_ar = p_title_ar,
        title_en = COALESCE(p_title_en, title_en),
        description_ar = COALESCE(p_desc_ar, description_ar),
        price_topup = GREATEST(0.5, p_price),
        value_pct = GREATEST(100, COALESCE(p_value_pct, value_pct)),
        badge_text = COALESCE(p_badge, badge_text),
        purchase_limit_type = v_clean_limit,
        rewards_json = COALESCE(p_rewards, rewards_json),
        is_active = COALESCE(p_is_active, is_active),
        sort_order = COALESCE(p_sort_order, sort_order),
        category = v_clean_cat,
        banner_image_url = COALESCE(trim(p_banner_image_url), banner_image_url),
        max_purchases = v_max_p,
        bonus_bullion = GREATEST(0, COALESCE(p_bonus_bullion, 0)),
        bonus_pct = GREATEST(0, COALESCE(p_bonus_pct, 0)),
        starts_at = p_starts_at,
        expires_at = p_expires_at,
        updated_at = timezone('utc', now())
    WHERE id = p_id
    RETURNING id INTO v_id;
  END IF;
  RETURN jsonb_build_object('ok', true, 'id', v_id);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_upsert_store_bundle(uuid, text, text, text, numeric, int, text, text, jsonb, boolean, int, text, text, int, int, int, timestamptz, timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_store_bundle(uuid, text, text, text, numeric, int, text, text, jsonb, boolean, int, text, text, int, int, int, timestamptz, timestamptz) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_all_bundles()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_list jsonb;
BEGIN
  IF NOT public.is_kom_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN:Admin only';
  END IF;
  SELECT COALESCE(
    jsonb_agg(
      (to_jsonb(b) || jsonb_build_object(
        'total_sales_count', (
          SELECT count(*)::int FROM public.store_bundle_purchases p WHERE p.bundle_id = b.id
        )
      ))
      ORDER BY b.sort_order ASC, b.created_at DESC
    ),
    '[]'::jsonb
  )
  INTO v_list
  FROM public.store_bundles b;
  RETURN jsonb_build_object('bundles', v_list);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_all_bundles() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_all_bundles() TO authenticated;
