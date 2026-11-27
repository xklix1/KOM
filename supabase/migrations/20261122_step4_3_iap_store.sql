-- ============================================================================
-- Kings of Money (KOM) - Step 4.3
-- Server-Verified In-App Purchases (IAP) & Bullion Store
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.iap_products (
  product_id text PRIMARY KEY,
  title_ar text NOT NULL,
  title_en text NOT NULL,
  subtitle_ar text NOT NULL,
  subtitle_en text NOT NULL,
  bullion_amount int NOT NULL CHECK (bullion_amount > 0),
  bonus_bullion int NOT NULL DEFAULT 0 CHECK (bonus_bullion >= 0),
  price_usd_cents int NOT NULL CHECK (price_usd_cents > 0),
  sort_order int NOT NULL DEFAULT 0,
  is_popular boolean NOT NULL DEFAULT false,
  is_best_value boolean NOT NULL DEFAULT false,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

INSERT INTO public.iap_products (
  product_id,
  title_ar,
  title_en,
  subtitle_ar,
  subtitle_en,
  bullion_amount,
  bonus_bullion,
  price_usd_cents,
  sort_order,
  is_popular,
  is_best_value,
  is_active
) VALUES
  (
    'kom_bullion_100',
    'حزمة البداية',
    'Starter Vault',
    'دفعة سريعة لتسريع ترقيات البداية',
    'Quick boost for early upgrades',
    100,
    15,
    99,
    1,
    false,
    false,
    true
  ),
  (
    'kom_bullion_550',
    'حزمة المستثمر',
    'Investor Crate',
    'مثالية لتجهيز المشاريع والعتاد',
    'Ideal for projects and executive gear',
    550,
    100,
    499,
    2,
    false,
    false,
    true
  ),
  (
    'kom_bullion_1200',
    'خزينة النخبة',
    'Executive Safe',
    'الأكثر اختياراً بين القادة في البورصة',
    'Most popular pack among top executives',
    1200,
    250,
    999,
    3,
    true,
    false,
    true
  ),
  (
    'kom_bullion_2600',
    'سبائك القمة',
    'Syndicate Reserve',
    'احتياطي استراتيجي للحروب والدروع',
    'Strategic reserve for wars and shields',
    2600,
    600,
    1999,
    4,
    false,
    false,
    true
  ),
  (
    'kom_bullion_6800',
    'الاحتياطي السيادي',
    'Sovereign Treasury',
    'أعلى قيمة لملوك المال والبورصة العالمية',
    'Maximum value for Exchange rulers',
    6800,
    1800,
    4999,
    5,
    false,
    true,
    true
  )
ON CONFLICT (product_id) DO UPDATE SET
  title_ar = EXCLUDED.title_ar,
  title_en = EXCLUDED.title_en,
  subtitle_ar = EXCLUDED.subtitle_ar,
  subtitle_en = EXCLUDED.subtitle_en,
  bullion_amount = EXCLUDED.bullion_amount,
  bonus_bullion = EXCLUDED.bonus_bullion,
  price_usd_cents = EXCLUDED.price_usd_cents,
  sort_order = EXCLUDED.sort_order,
  is_popular = EXCLUDED.is_popular,
  is_best_value = EXCLUDED.is_best_value,
  is_active = EXCLUDED.is_active;

ALTER TABLE public.iap_products ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS iap_products_select_auth ON public.iap_products;
CREATE POLICY iap_products_select_auth
  ON public.iap_products
  FOR SELECT
  TO authenticated
  USING (is_active = true);

CREATE TABLE IF NOT EXISTS public.iap_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  product_id text NOT NULL REFERENCES public.iap_products(product_id),
  platform text NOT NULL CHECK (platform IN ('android', 'ios')),
  store_transaction_id text NOT NULL,
  idempotency_key uuid NOT NULL,
  environment text NOT NULL DEFAULT 'production'
    CHECK (environment IN ('production', 'sandbox', 'sandbox_mock')),
  bullion_credited int NOT NULL CHECK (bullion_credited > 0),
  first_purchase_bonus_applied boolean NOT NULL DEFAULT false,
  verification_status text NOT NULL DEFAULT 'verified',
  verification_payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  CONSTRAINT iap_transactions_unique_receipt UNIQUE (platform, store_transaction_id),
  CONSTRAINT iap_transactions_unique_idem UNIQUE (idempotency_key)
);

CREATE INDEX IF NOT EXISTS idx_iap_transactions_user_created
  ON public.iap_transactions (user_id, created_at DESC);

ALTER TABLE public.iap_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS iap_transactions_select_own ON public.iap_transactions;
CREATE POLICY iap_transactions_select_own
  ON public.iap_transactions
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

CREATE OR REPLACE FUNCTION public.get_iap_store_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_profile jsonb;
  v_products jsonb;
  v_transactions jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT to_jsonb(p)
  INTO v_profile
  FROM public.player_profiles p
  WHERE p.id = v_user_id;

  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT COALESCE(
    jsonb_agg(
      to_jsonb(pr) || jsonb_build_object(
        'first_purchase_eligible',
        NOT EXISTS (
          SELECT 1
          FROM public.iap_transactions tx
          WHERE tx.user_id = v_user_id
            AND tx.product_id = pr.product_id
            AND tx.verification_status = 'verified'
        )
      )
      ORDER BY pr.sort_order ASC
    ),
    '[]'::jsonb
  )
  INTO v_products
  FROM public.iap_products pr
  WHERE pr.is_active = true;

  SELECT COALESCE(
    jsonb_agg(sub.tx_json ORDER BY sub.created_at DESC),
    '[]'::jsonb
  )
  INTO v_transactions
  FROM (
    SELECT
      tx.created_at,
      jsonb_build_object(
        'id', tx.id,
        'user_id', tx.user_id,
        'product_id', tx.product_id,
        'platform', tx.platform,
        'store_transaction_id', tx.store_transaction_id,
        'environment', tx.environment,
        'bullion_credited', tx.bullion_credited,
        'first_purchase_bonus_applied', tx.first_purchase_bonus_applied,
        'verification_status', tx.verification_status,
        'created_at', tx.created_at
      ) AS tx_json
    FROM public.iap_transactions tx
    WHERE tx.user_id = v_user_id
    ORDER BY tx.created_at DESC
    LIMIT 20
  ) sub;

  RETURN jsonb_build_object(
    'profile', v_profile,
    'products', v_products,
    'recent_transactions', v_transactions
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_iap_store_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_iap_store_overview() TO authenticated;

CREATE OR REPLACE FUNCTION public.credit_verified_iap_purchase(
  p_user_id uuid,
  p_product_id text,
  p_platform text,
  p_store_transaction_id text,
  p_idempotency_key uuid,
  p_environment text DEFAULT 'production',
  p_verification_payload jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_platform text := lower(trim(COALESCE(p_platform, '')));
  v_clean_product text := trim(COALESCE(p_product_id, ''));
  v_clean_tx_id text := trim(COALESCE(p_store_transaction_id, ''));
  v_clean_env text := lower(trim(COALESCE(p_environment, 'production')));
  v_profile public.player_profiles%ROWTYPE;
  v_existing public.iap_transactions%ROWTYPE;
  v_product public.iap_products%ROWTYPE;
  v_first_bonus boolean := false;
  v_bullion_credit int := 0;
  v_inserted public.iap_transactions%ROWTYPE;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'user_id is required';
  END IF;

  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;

  IF v_clean_platform NOT IN ('android', 'ios') THEN
    RAISE EXCEPTION 'Invalid IAP platform';
  END IF;

  IF v_clean_product = '' OR v_clean_tx_id = '' THEN
    RAISE EXCEPTION 'product_id and store_transaction_id are required';
  END IF;

  IF v_clean_env NOT IN ('production', 'sandbox', 'sandbox_mock') THEN
    v_clean_env := 'production';
  END IF;

  SELECT *
  INTO v_profile
  FROM public.player_profiles
  WHERE id = p_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT *
  INTO v_existing
  FROM public.iap_transactions
  WHERE (platform = v_clean_platform AND store_transaction_id = v_clean_tx_id)
     OR idempotency_key = p_idempotency_key
  LIMIT 1;

  IF FOUND THEN
    IF v_existing.user_id <> p_user_id THEN
      RAISE EXCEPTION 'Receipt has already been claimed by another account';
    END IF;

    RETURN jsonb_build_object(
      'already_processed', true,
      'transaction_id', v_existing.id,
      'bullion_credited', v_existing.bullion_credited,
      'first_purchase_bonus_applied', v_existing.first_purchase_bonus_applied,
      'profile', to_jsonb(v_profile)
    );
  END IF;

  SELECT *
  INTO v_product
  FROM public.iap_products
  WHERE product_id = v_clean_product
    AND is_active = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unknown or inactive IAP product';
  END IF;

  v_first_bonus := NOT EXISTS (
    SELECT 1
    FROM public.iap_transactions tx
    WHERE tx.user_id = p_user_id
      AND tx.product_id = v_clean_product
      AND tx.verification_status = 'verified'
  );

  v_bullion_credit := v_product.bullion_amount +
    CASE WHEN v_first_bonus THEN v_product.bonus_bullion ELSE 0 END;

  INSERT INTO public.iap_transactions (
    user_id,
    product_id,
    platform,
    store_transaction_id,
    idempotency_key,
    environment,
    bullion_credited,
    first_purchase_bonus_applied,
    verification_status,
    verification_payload
  ) VALUES (
    p_user_id,
    v_clean_product,
    v_clean_platform,
    v_clean_tx_id,
    p_idempotency_key,
    v_clean_env,
    v_bullion_credit,
    v_first_bonus,
    'verified',
    COALESCE(p_verification_payload, '{}'::jsonb)
  )
  RETURNING * INTO v_inserted;

  UPDATE public.player_profiles
  SET
    bullion = bullion + v_bullion_credit,
    updated_at = timezone('utc', now())
  WHERE id = p_user_id
  RETURNING * INTO v_profile;

  RETURN jsonb_build_object(
    'already_processed', false,
    'transaction_id', v_inserted.id,
    'bullion_credited', v_bullion_credit,
    'first_purchase_bonus_applied', v_first_bonus,
    'profile', to_jsonb(v_profile)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.credit_verified_iap_purchase(
  uuid,
  text,
  text,
  text,
  uuid,
  text,
  jsonb
) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.credit_verified_iap_purchase(
  uuid,
  text,
  text,
  text,
  uuid,
  text,
  jsonb
) TO service_role;
