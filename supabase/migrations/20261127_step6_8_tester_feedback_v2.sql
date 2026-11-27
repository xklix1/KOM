-- ============================================================================
-- Kings of Money (KOM) 2.0 - Step 6.8
-- Tester Feedback V2 Fixes:
--   Q2: Idempotent backfill of any leftover legacy barracks keys in player_buildings
--   Q3: p_max_bullion_cost server-side safety guard on all 9 speedup_* RPCs
--       (prevents silent paid speedup when a client thought the action was FREE
--        or when speedup cost increases between preview & RPC execution)
--   Q4: Automatic immutable Bullion ledger (public.bullion_transactions),
--       PgBouncer-safe transaction-local reason context (_set_bullion_tx_context),
--       AFTER INSERT OR UPDATE OF bullion trigger on player_profiles, and
--       public.get_my_bullion_transactions(p_limit) reader RPC.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Q2 Defense-in-Depth: Backfill any leftover legacy barracks keys safely
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_owner_col text;
  v_pair record;
BEGIN
  IF to_regclass('public.player_buildings') IS NOT NULL THEN
    IF EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'user_id'
    ) THEN
      v_owner_col := 'user_id';
    ELSIF EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'player_buildings' AND column_name = 'player_id'
    ) THEN
      v_owner_col := 'player_id';
    END IF;

    IF v_owner_col IS NOT NULL THEN
      FOR v_pair IN
        SELECT * FROM (VALUES
          ('guards_barracks', 'infantry_barracks'),
          ('hackers_barracks', 'snipers_barracks'),
          ('media_barracks', 'war_machines_barracks')
        ) AS m(old_key, new_key)
      LOOP
        EXECUTE format(
          'UPDATE public.player_buildings legacy
           SET building_key = $1
           WHERE legacy.building_key = $2
             AND NOT EXISTS (
               SELECT 1 FROM public.player_buildings canonical
               WHERE canonical.%1$I = legacy.%1$I
                 AND canonical.building_key = $1
             )',
          v_owner_col
        ) USING v_pair.new_key, v_pair.old_key;
      END LOOP;
    END IF;
  END IF;
END
$$;

-- ----------------------------------------------------------------------------
-- 2. Q4: Bullion Ledger Table, RLS, Session Context Helper, Trigger & Reader
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.bullion_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  delta bigint NOT NULL,
  balance_before bigint NOT NULL,
  balance_after bigint NOT NULL,
  reason_code text NOT NULL DEFAULT 'system_adjustment',
  reason_ar text NOT NULL DEFAULT 'تعديل رصيد السبائك',
  reason_en text NOT NULL DEFAULT 'Bullion balance update',
  ref_id text NULL,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE INDEX IF NOT EXISTS idx_bullion_transactions_user_created
  ON public.bullion_transactions (user_id, created_at DESC);

ALTER TABLE public.bullion_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "bullion_transactions_select_own" ON public.bullion_transactions;
CREATE POLICY "bullion_transactions_select_own"
  ON public.bullion_transactions
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

REVOKE ALL ON TABLE public.bullion_transactions FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.bullion_transactions TO authenticated;

CREATE OR REPLACE FUNCTION public._set_bullion_tx_context(
  p_code text,
  p_ar text,
  p_en text,
  p_ref text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM set_config('kom.bullion_tx_code', COALESCE(NULLIF(trim(p_code), ''), 'system_adjustment'), true);
  PERFORM set_config('kom.bullion_tx_ar', COALESCE(NULLIF(trim(p_ar), ''), 'تعديل رصيد السبائك'), true);
  PERFORM set_config('kom.bullion_tx_en', COALESCE(NULLIF(trim(p_en), ''), 'Bullion balance update'), true);
  PERFORM set_config('kom.bullion_tx_ref', COALESCE(trim(p_ref), ''), true);
END;
$$;

REVOKE ALL ON FUNCTION public._set_bullion_tx_context(text, text, text, text) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public._trg_log_player_bullion_delta()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_before bigint := CASE WHEN TG_OP = 'INSERT' THEN 0 ELSE COALESCE(OLD.bullion, 0) END;
  v_after bigint := COALESCE(NEW.bullion, 0);
  v_delta bigint := v_after - v_before;
  v_uid uuid;
  v_code text;
  v_ar text;
  v_en text;
  v_ref text;
BEGIN
  IF v_delta = 0 THEN
    RETURN NEW;
  END IF;

  v_uid := COALESCE(
    auth.uid(),
    NULLIF(to_jsonb(NEW)->>'user_id', '')::uuid,
    NEW.id
  );
  IF v_uid IS NULL THEN
    RETURN NEW;
  END IF;

  v_code := NULLIF(trim(current_setting('kom.bullion_tx_code', true)), '');
  v_ar := NULLIF(trim(current_setting('kom.bullion_tx_ar', true)), '');
  v_en := NULLIF(trim(current_setting('kom.bullion_tx_en', true)), '');
  v_ref := NULLIF(trim(current_setting('kom.bullion_tx_ref', true)), '');

  IF v_code IS NULL THEN
    IF TG_OP = 'INSERT' THEN
      v_code := 'starter_grant';
      v_ar := COALESCE(v_ar, 'رصيد ترحيبي للحساب الجديد');
      v_en := COALESCE(v_en, 'Starter Bullion grant');
    ELSIF v_delta > 0 THEN
      v_code := 'bullion_credit';
      v_ar := COALESCE(v_ar, 'إضافة سبائك ذهبية');
      v_en := COALESCE(v_en, 'Bullion credited');
    ELSE
      v_code := 'system_deduction';
      v_ar := COALESCE(v_ar, 'خصم سبائك ذهبية');
      v_en := COALESCE(v_en, 'Bullion spent');
    END IF;
  END IF;

  INSERT INTO public.bullion_transactions (
    user_id,
    delta,
    balance_before,
    balance_after,
    reason_code,
    reason_ar,
    reason_en,
    ref_id
  )
  VALUES (
    v_uid,
    v_delta,
    v_before,
    v_after,
    v_code,
    COALESCE(v_ar, v_code),
    COALESCE(v_en, v_code),
    v_ref
  );

  -- Clear transaction-local context after logging so chained updates don't reuse stale labels.
  PERFORM set_config('kom.bullion_tx_code', '', true);
  PERFORM set_config('kom.bullion_tx_ar', '', true);
  PERFORM set_config('kom.bullion_tx_en', '', true);
  PERFORM set_config('kom.bullion_tx_ref', '', true);

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public._trg_log_player_bullion_delta() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_log_player_bullion_delta ON public.player_profiles;
CREATE TRIGGER trg_log_player_bullion_delta
  AFTER INSERT OR UPDATE OF bullion ON public.player_profiles
  FOR EACH ROW
  EXECUTE FUNCTION public._trg_log_player_bullion_delta();

CREATE OR REPLACE FUNCTION public.get_my_bullion_transactions(
  p_limit int DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_profile_id uuid;
  v_limit int := GREATEST(1, LEAST(100, COALESCE(p_limit, 50)));
  v_now timestamptz := timezone('utc', now());
  v_rows jsonb := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  SELECT p.id
  INTO v_profile_id
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC), '[]'::jsonb)
  INTO v_rows
  FROM (
    SELECT
      t.id,
      t.delta,
      t.balance_before,
      t.balance_after,
      t.reason_code,
      t.reason_ar,
      t.reason_en,
      t.ref_id,
      t.created_at
    FROM public.bullion_transactions t
    WHERE t.user_id = v_user_id
       OR (v_profile_id IS NOT NULL AND t.user_id = v_profile_id)
    ORDER BY t.created_at DESC
    LIMIT v_limit
  ) r;

  RETURN jsonb_build_object(
    'success', true,
    'transactions', v_rows,
    'server_now_utc', v_now
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_bullion_transactions(int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_bullion_transactions(int) TO authenticated;

-- ----------------------------------------------------------------------------
-- 3. Q3: Server-Side Speedup Budget Guard Helper & 9 Guarded speedup_* RPCs
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._enforce_max_bullion_cost(
  p_max_bullion_cost int,
  p_actual_cost int
)
RETURNS void
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
  IF p_max_bullion_cost IS NULL THEN
    RETURN;
  END IF;

  IF COALESCE(p_actual_cost, 0) > GREATEST(0, p_max_bullion_cost) THEN
    IF p_max_bullion_cost <= 0 THEN
      RAISE EXCEPTION 'FREE_WINDOW_EXPIRED:انتهت نافذة التسريع المجاني قبل تنفيذ الطلب (التكلفة الفعلية % سبيكة).', COALESCE(p_actual_cost, 0);
    ELSE
      RAISE EXCEPTION 'BULLION_COST_CHANGED:تغيرت تكلفة التسريع إلى % سبيكة قبل تنفيذ الطلب.', COALESCE(p_actual_cost, 0);
    END IF;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public._enforce_max_bullion_cost(int, int) FROM PUBLIC, anon, authenticated;

-- 3.1 speedup_building_upgrade(uuid, text, int)
DROP FUNCTION IF EXISTS public.speedup_building_upgrade(uuid, text);
DROP FUNCTION IF EXISTS public.speedup_building_upgrade(uuid, text, int);

CREATE OR REPLACE FUNCTION public.speedup_building_upgrade(
  p_building_id uuid,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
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
  v_owner_col text;
  v_profile_json jsonb;
  v_building_json jsonb;
  v_building_key text;
  v_curr_level int := 1;
  v_target_level int := 2;
  v_new_level int := 2;
  v_ends_at timestamptz;
  v_remaining_secs int := 0;
  v_vip jsonb;
  v_free_window_secs int := 30;
  v_cost int := 0;
  v_bullion bigint := 0;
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

  v_owner_col := public.resolve_player_buildings_owner_col();
  EXECUTE format(
    'SELECT to_jsonb(b) FROM public.player_buildings b WHERE b.id = $1 AND b.%I = $2 FOR UPDATE',
    v_owner_col
  ) INTO v_building_json USING p_building_id, v_user_id;

  IF v_building_json IS NULL THEN
    RAISE EXCEPTION 'BUILDING_NOT_FOUND:Building does not belong to player';
  END IF;

  v_ends_at := NULLIF(v_building_json->>'upgrade_ends_at', '')::timestamptz;
  IF v_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_UPGRADE:This building is not currently upgrading';
  END IF;

  v_building_key := lower(trim(COALESCE(v_building_json->>'building_key', 'parent_hq')));
  v_curr_level := GREATEST(1, COALESCE(NULLIF(v_building_json->>'level', '')::int, 1));
  v_target_level := COALESCE(NULLIF(v_building_json->>'target_level', '')::int, v_curr_level + 1);
  v_new_level := LEAST(30, GREATEST(v_curr_level + 1, v_target_level));

  v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_ends_at - v_now)))::int);
  v_vip := public.get_player_vip_bonuses(v_user_id);
  v_free_window_secs := GREATEST(
    30,
    COALESCE(NULLIF(v_vip->>'free_speedup_minutes', '')::int, 0) * 60
  );

  IF v_remaining_secs <= v_free_window_secs THEN
    v_cost := 0;
  ELSE
    v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  END IF;

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_building_upgrade',
      'تسريع ترقية مبنى (' || v_building_key || ')',
      'Building upgrade speedup (' || v_building_key || ')',
      p_building_id::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  EXECUTE format(
    'UPDATE public.player_buildings
     SET level = $1,
         is_upgrading = false,
         status = ''idle'',
         target_level = NULL,
         upgrade_started_at = NULL,
         upgrade_ends_at = NULL,
         updated_at = $2
     WHERE id = $3 AND %I = $4',
    v_owner_col
  ) USING v_new_level, v_now, p_building_id, v_user_id;

  IF to_regclass('public.build_queue') IS NOT NULL THEN
    BEGIN
      DELETE FROM public.build_queue
      WHERE user_id = v_user_id AND (building_id = p_building_id OR building_key = v_building_key);
    EXCEPTION
      WHEN undefined_column THEN
        BEGIN
          DELETE FROM public.build_queue WHERE user_id = v_user_id;
        EXCEPTION
          WHEN undefined_column THEN NULL;
        END;
    END;
  END IF;

  IF v_building_key = 'parent_hq' THEN
    UPDATE public.player_profiles
    SET hq_level = GREATEST(COALESCE(hq_level, 1), v_new_level)
    WHERE id = v_user_id OR user_id = v_user_id;

    IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
      UPDATE public.world_map_tiles
      SET level = GREATEST(COALESCE(level, 1), v_new_level),
          updated_at = v_now
      WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
    END IF;
  END IF;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'building_id', p_building_id,
    'building_key', v_building_key,
    'new_level', v_new_level,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'vip_free_window_seconds', v_free_window_secs,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_building_upgrade', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_building_upgrade(uuid, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_building_upgrade(uuid, text, int) TO authenticated;

-- 3.2 speedup_unit_training(text, int, text, int)
DROP FUNCTION IF EXISTS public.speedup_unit_training(text, int, text);
DROP FUNCTION IF EXISTS public.speedup_unit_training(text, int, text, int);

CREATE OR REPLACE FUNCTION public.speedup_unit_training(
  p_unit_type text,
  p_tier int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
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

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.training_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_TRAINING:No active unit training in this tier';
  END IF;

  IF v_unit.training_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.training_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_unit_training',
      format('تسريع تدريب وحدات (%s T%s)', v_clean_type, p_tier),
      format('Unit training speedup (%s T%s)', v_clean_type, p_tier),
      v_clean_type || ':T' || p_tier::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.training_count;

  UPDATE public.player_units
  SET ready_count = ready_count + training_count,
      training_count = 0,
      training_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_training', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_unit_training(text, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_unit_training(text, int, text, int) TO authenticated;

-- 3.3 speedup_unit_healing(text, int, text, int)
DROP FUNCTION IF EXISTS public.speedup_unit_healing(text, int, text);
DROP FUNCTION IF EXISTS public.speedup_unit_healing(text, int, text, int);

CREATE OR REPLACE FUNCTION public.speedup_unit_healing(
  p_unit_type text,
  p_tier int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_unit public.player_units%ROWTYPE;
  v_remaining_secs int := 0;
  v_cost int := 0;
  v_bullion bigint := 0;
  v_completed_count int := 0;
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

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id
    AND u.unit_type = v_clean_type
    AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.healing_count <= 0 THEN
    RAISE EXCEPTION 'NO_ACTIVE_HEALING:No active unit healing in this tier';
  END IF;

  IF v_unit.healing_ends_at IS NULL THEN
    v_remaining_secs := 0;
  ELSE
    v_remaining_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_unit.healing_ends_at - v_now)))::int);
  END IF;

  v_cost := public.compute_bullion_speedup_cost(v_remaining_secs);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant healing finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_unit_healing',
      format('تسريع علاج وحدات (%s T%s)', v_clean_type, p_tier),
      format('Unit healing speedup (%s T%s)', v_clean_type, p_tier),
      v_clean_type || ':T' || p_tier::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  v_completed_count := v_unit.healing_count;

  UPDATE public.player_units
  SET ready_count = ready_count + healing_count,
      healing_count = 0,
      healing_ends_at = NULL,
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    BEGIN
      PERFORM public.recalculate_player_power_score(v_user_id);
    EXCEPTION
      WHEN undefined_column THEN NULL;
      WHEN undefined_function THEN NULL;
    END;
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'completed_count', v_completed_count,
    'remaining_seconds', v_remaining_secs,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_unit_healing', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_unit_healing(text, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_unit_healing(text, int, text, int) TO authenticated;

-- 3.4 speedup_building_research(text, text, int)
DROP FUNCTION IF EXISTS public.speedup_building_research(text, text);
DROP FUNCTION IF EXISTS public.speedup_building_research(text, text, int);

CREATE OR REPLACE FUNCTION public.speedup_building_research(
  p_track_key text,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean text := lower(trim(COALESCE(p_track_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_track public.player_research_progress%ROWTYPE;
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_track FROM public.player_research_progress WHERE user_id = v_user_id AND track_key = v_clean FOR UPDATE;
  IF NOT FOUND OR v_track.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active research to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_track.upgrading_ends_at - v_now)))::int);
  v_cost_bullion := CASE WHEN v_rem_secs <= 0 THEN 0 ELSE public.compute_bullion_speedup_cost(v_rem_secs) END;

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost_bullion);

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for research speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_building_research',
      'تسريع تطوير قطاع (' || v_clean || ')',
      'Building research speedup (' || v_clean || ')',
      v_clean
    );
    UPDATE public.player_profiles SET bullion = bullion - v_cost_bullion WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_research_progress
  SET level = LEAST(10, level + 1),
      upgrading_ends_at = NULL,
      updated_at = v_now
  WHERE user_id = v_user_id AND track_key = v_clean;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._specialties_build_payload(v_user_id, v_now) || jsonb_build_object('bullion_spent', v_cost_bullion);
  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_building_research', v_result) ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_building_research(text, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_building_research(text, text, int) TO authenticated;

-- 3.5 speedup_science_research(text, text, int)
DROP FUNCTION IF EXISTS public.speedup_science_research(text, text);
DROP FUNCTION IF EXISTS public.speedup_science_research(text, text, int);

CREATE OR REPLACE FUNCTION public.speedup_science_research(
  p_tech_key text,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
  v_clean text := public._normalize_science_tech_key(p_tech_key);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_cfg public.science_tech_configs%ROWTYPE;
  v_prog public.player_science_research%ROWTYPE;
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_profile_json jsonb;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean;
  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF NOT FOUND OR v_prog.upgrading_ends_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_RESEARCH:No active science research to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_prog.upgrading_ends_at - v_now)))::int);
  v_cost_bullion := CASE WHEN v_rem_secs <= 0 THEN 0 ELSE public.compute_bullion_speedup_cost(v_rem_secs) END;

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost_bullion);

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;
  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

  IF v_cost_bullion > 0 AND v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for research speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_science_research',
      'تسريع بحث علمي (' || v_clean || ')',
      'Science research speedup (' || v_clean || ')',
      v_clean
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost_bullion
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_science_research
  SET level = LEAST(COALESCE(v_cfg.max_level, 10), level + 1),
      upgrading_ends_at = NULL,
      upgrading_cost_cash = 0,
      upgrading_cost_food = 0,
      upgrading_cost_iron = 0,
      upgrading_cost_oil = 0,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._science_build_payload(v_user_id, v_now)
    || jsonb_build_object('bullion_spent', v_cost_bullion, 'tech_key', v_clean);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_science_research(text, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_science_research(text, text, int) TO authenticated;

-- 3.6 speedup_farm_plot(int, text, int)
DROP FUNCTION IF EXISTS public.speedup_farm_plot(int, text);
DROP FUNCTION IF EXISTS public.speedup_farm_plot(int, text, int);

CREATE OR REPLACE FUNCTION public.speedup_farm_plot(
  p_plot_index int,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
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
  v_plot public.player_farm_plots%ROWTYPE;
  v_rem_secs int;
  v_cost int;
  v_bullion bigint;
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
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  SELECT * INTO v_plot
  FROM public.player_farm_plots
  WHERE user_id = v_user_id AND plot_index = p_plot_index
  FOR UPDATE;

  IF NOT FOUND OR v_plot.crop_key IS NULL OR v_plot.ready_at IS NULL THEN
    RAISE EXCEPTION 'NO_GROWING_PLOTS:This plot has no active crop';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_plot.ready_at - v_now)))::int);
  v_cost := public.compute_bullion_speedup_cost(v_rem_secs);

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant plot finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_farm_plot',
      format('تسريع حصاد قطعة زراعية #%s', p_plot_index),
      format('Farm plot #%s speedup', p_plot_index),
      p_plot_index::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_farm_plots
  SET ready_at = v_now,
      updated_at = v_now
  WHERE user_id = v_user_id AND plot_index = p_plot_index;

  v_result := jsonb_build_object(
    'success', true,
    'plot_index', p_plot_index,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_farm_plot', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_farm_plot(int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_farm_plot(int, text, int) TO authenticated;

-- 3.7 speedup_trade_shipment(uuid, text, int)
DROP FUNCTION IF EXISTS public.speedup_trade_shipment(uuid, text);
DROP FUNCTION IF EXISTS public.speedup_trade_shipment(uuid, text, int);

CREATE OR REPLACE FUNCTION public.speedup_trade_shipment(
  p_shipment_id uuid,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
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
  v_ship public.player_trade_shipments%ROWTYPE;
  v_rem_secs int;
  v_cost int;
  v_bullion bigint;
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
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1
  FOR UPDATE;

  SELECT * INTO v_ship
  FROM public.player_trade_shipments
  WHERE id = p_shipment_id AND user_id = v_user_id AND claimed = false
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'SHIPMENT_NOT_FOUND:Active shipment not found';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_ship.arrives_at - v_now)))::int);
  v_cost := public.compute_bullion_speedup_cost(v_rem_secs);

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant shipment finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_trade_shipment',
      'تسريع شحنة تجارية',
      'Trade shipment speedup',
      p_shipment_id::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_trade_shipments
  SET arrives_at = v_now
  WHERE id = p_shipment_id;

  v_result := jsonb_build_object(
    'success', true,
    'shipment_id', p_shipment_id,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_trade_shipment', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_trade_shipment(uuid, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_trade_shipment(uuid, text, int) TO authenticated;

-- 3.8 speedup_airport_flight(uuid, text, int)
DROP FUNCTION IF EXISTS public.speedup_airport_flight(uuid, text);
DROP FUNCTION IF EXISTS public.speedup_airport_flight(uuid, text, int);

CREATE OR REPLACE FUNCTION public.speedup_airport_flight(
  p_aircraft_id uuid,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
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
  v_ac public.player_aircraft%ROWTYPE;
  v_rem_secs int;
  v_cost int;
  v_bullion bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_ac FROM public.player_aircraft WHERE id = p_aircraft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR v_ac.status <> 'in_flight' OR v_ac.flight_arrives_at IS NULL THEN
    RAISE EXCEPTION 'FLIGHT_NOT_ACTIVE:Aircraft is not in flight';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_ac.flight_arrives_at - v_now)))::int);
  v_cost := public.compute_bullion_speedup_cost(v_rem_secs);

  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant flight finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_airport_flight',
      'تسريع رحلة جوية',
      'Airport flight speedup',
      p_aircraft_id::text
    );
    UPDATE public.player_profiles SET bullion = bullion - v_cost WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_aircraft SET flight_arrives_at = v_now, updated_at = v_now WHERE id = p_aircraft_id;

  v_result := jsonb_build_object(
    'success', true,
    'aircraft_id', p_aircraft_id,
    'bullion_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_airport_flight', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_airport_flight(uuid, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_airport_flight(uuid, text, int) TO authenticated;

-- 3.9 speedup_space_mission(uuid, text, int)
DROP FUNCTION IF EXISTS public.speedup_space_mission(uuid, text);
DROP FUNCTION IF EXISTS public.speedup_space_mission(uuid, text, int);

CREATE OR REPLACE FUNCTION public.speedup_space_mission(
  p_craft_id uuid,
  p_idempotency_key text DEFAULT NULL,
  p_max_bullion_cost int DEFAULT NULL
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
  v_craft public.player_spacecraft%ROWTYPE;
  v_rem_secs int := 0;
  v_cost_bullion int := 0;
  v_bullion bigint := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_craft FROM public.player_spacecraft WHERE id = p_craft_id AND user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR v_craft.status <> 'in_mission' OR v_craft.mission_arrives_at IS NULL THEN
    RAISE EXCEPTION 'NO_ACTIVE_MISSION:No active mission to speed up';
  END IF;

  v_rem_secs := GREATEST(0, CEIL(EXTRACT(EPOCH FROM (v_craft.mission_arrives_at - v_now)))::int);
  IF v_rem_secs <= 0 THEN
    RAISE EXCEPTION 'MISSION_ALREADY_RETURNED:Mission has already returned';
  END IF;

  v_cost_bullion := public.compute_bullion_speedup_cost(v_rem_secs);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_cost_bullion);

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost_bullion THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for space speedup';
  END IF;

  IF v_cost_bullion > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'speedup_space_mission',
      'تسريع مهمة فضائية',
      'Space mission speedup',
      p_craft_id::text
    );
    UPDATE public.player_profiles
    SET bullion = bullion - v_cost_bullion
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_spacecraft
  SET mission_arrives_at = v_now,
      updated_at = v_now
  WHERE id = p_craft_id;

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object('bullion_spent', v_cost_bullion, 'craft_id', p_craft_id);

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'speedup_space_mission', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.speedup_space_mission(uuid, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.speedup_space_mission(uuid, text, int) TO authenticated;

-- ----------------------------------------------------------------------------
-- 4. Q4 Context-Tagged Bullion Spend / Credit RPCs (preserve exact signatures)
-- ----------------------------------------------------------------------------

-- 4.1 activate_peace_shield(int, uuid)
CREATE OR REPLACE FUNCTION public.activate_peace_shield(
  p_duration_hours int,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_existing jsonb;
  v_profile jsonb;
  v_cost int;
  v_bullion bigint;
  v_ends_at timestamptz;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  v_cost := CASE p_duration_hours
    WHEN 8 THEN 25
    WHEN 24 THEN 60
    WHEN 72 THEN 150
    ELSE -1
  END;
  IF v_cost < 0 THEN
    RAISE EXCEPTION 'Invalid shield duration (supported: 8, 24, 72)';
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_bullion := COALESCE(NULLIF(v_profile->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'Insufficient bullion for peace shield';
  END IF;

  v_ends_at := v_now + make_interval(hours => p_duration_hours);

  PERFORM public._set_bullion_tx_context(
    'activate_peace_shield',
    format('تفعيل درع حماية (%s ساعة)', p_duration_hours),
    format('Activate %sh Peace Shield', p_duration_hours),
    p_duration_hours::text || 'h'
  );

  UPDATE public.player_profiles
  SET bullion = bullion - v_cost,
      shield_ends_at = v_ends_at
  WHERE id = v_user_id;

  UPDATE public.world_map_tiles
  SET shield_ends_at = v_ends_at,
      updated_at = v_now
  WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';

  v_result := jsonb_build_object(
    'success', true,
    'shield_ends_at', v_ends_at,
    'bullion_spent', v_cost
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'activate_peace_shield', v_result);
  RETURN v_result;
END;
$$;

-- 4.2 buy_vip_points_with_bullion(int, text)
CREATE OR REPLACE FUNCTION public.buy_vip_points_with_bullion(
  p_points int,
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
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile_json jsonb;
  v_bullion bigint := 0;
  v_new_points bigint := 0;
  v_new_level int := 1;
  v_updated jsonb;
  v_tiers jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_points NOT IN (100, 500, 1000, 5000) THEN
    RAISE EXCEPTION 'INVALID_VIP_PACK:Supported VIP packs are 100, 500, 1000, 5000';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < p_points THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for VIP pack';
  END IF;

  v_new_points := COALESCE(NULLIF(v_profile_json->>'vip_points', '')::bigint, 0) + p_points;
  v_new_level := public.compute_vip_level_for_points(v_new_points);

  PERFORM public._set_bullion_tx_context(
    'buy_vip_points',
    format('شراء %s نقطة VIP', p_points),
    format('Buy %s VIP points', p_points),
    p_points::text
  );

  UPDATE public.player_profiles
  SET
    bullion = bullion - p_points,
    vip_points = v_new_points,
    vip_level = GREATEST(COALESCE(vip_level, 1), v_new_level),
    updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  SELECT to_jsonb(p) INTO v_updated
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers FROM public.vip_tier_configs t;

  v_result := jsonb_build_object(
    'success', true,
    'points_purchased', p_points,
    'bullion_spent', p_points,
    'vip_level', COALESCE(NULLIF(v_updated->>'vip_level', '')::int, v_new_level),
    'profile', v_updated,
    'tiers', v_tiers,
    'can_claim_daily_login', COALESCE(NULLIF(v_updated->>'vip_last_daily_claim_date', '')::date < v_today, true),
    'can_claim_daily_chest', COALESCE(NULLIF(v_updated->>'vip_last_chest_claim_date', '')::date < v_today, true),
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'buy_vip_points_with_bullion', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4.3 claim_daily_vip_chest(text)
CREATE OR REPLACE FUNCTION public.claim_daily_vip_chest(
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
  v_today date := (v_now AT TIME ZONE 'UTC')::date;
  v_idem_uuid uuid;
  v_existing jsonb;
  v_profile_json jsonb;
  v_last_chest date;
  v_vip_level int := 1;
  v_cfg public.vip_tier_configs%ROWTYPE;
  v_updated jsonb;
  v_tiers jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF v_profile_json IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_last_chest := NULLIF(v_profile_json->>'vip_last_chest_claim_date', '')::date;
  IF v_last_chest = v_today THEN
    RAISE EXCEPTION 'VIP_CHEST_ALREADY_CLAIMED:Daily VIP chest already claimed today';
  END IF;

  v_vip_level := GREATEST(1, LEAST(15, COALESCE(NULLIF(v_profile_json->>'vip_level', '')::int, 1)));
  SELECT * INTO v_cfg FROM public.vip_tier_configs WHERE vip_level = v_vip_level;

  IF COALESCE(v_cfg.daily_chest_bullion, 0) > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'vip_daily_chest',
      format('صندوق VIP %s اليومي', v_vip_level),
      format('VIP %s Daily Chest', v_vip_level),
      v_today::text
    );
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash + v_cfg.daily_chest_cash,
    bullion = bullion + v_cfg.daily_chest_bullion,
    vip_last_chest_claim_date = v_today,
    updated_at = v_now
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
  VALUES (v_user_id, v_cfg.daily_chest_speedup_key, v_cfg.daily_chest_speedup_qty, v_now)
  ON CONFLICT (user_id, item_key) DO UPDATE SET
    quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
    updated_at = v_now;

  SELECT to_jsonb(p) INTO v_updated
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.vip_level ASC), '[]'::jsonb)
  INTO v_tiers FROM public.vip_tier_configs t;

  v_result := jsonb_build_object(
    'success', true,
    'cash_granted', v_cfg.daily_chest_cash,
    'bullion_granted', v_cfg.daily_chest_bullion,
    'speedup_item_key', v_cfg.daily_chest_speedup_key,
    'speedup_qty', v_cfg.daily_chest_speedup_qty,
    'profile', v_updated,
    'tiers', v_tiers,
    'can_claim_daily_login', COALESCE(NULLIF(v_updated->>'vip_last_daily_claim_date', '')::date < v_today, true),
    'can_claim_daily_chest', false,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_daily_vip_chest', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4.4 credit_verified_iap_purchase(uuid, text, text, text, uuid, text, jsonb)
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
  v_new_vip_points bigint := 0;
  v_new_vip_level int := 1;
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
    user_id, product_id, platform, store_transaction_id, idempotency_key,
    environment, bullion_credited, first_purchase_bonus_applied, verification_status, verification_payload
  ) VALUES (
    p_user_id, v_clean_product, v_clean_platform, v_clean_tx_id, p_idempotency_key,
    v_clean_env, v_bullion_credit, v_first_bonus, 'verified', COALESCE(p_verification_payload, '{}'::jsonb)
  )
  RETURNING * INTO v_inserted;

  v_new_vip_points := COALESCE(v_profile.vip_points, 0) + v_bullion_credit;
  v_new_vip_level := public.compute_vip_level_for_points(v_new_vip_points);

  PERFORM public._set_bullion_tx_context(
    'iap_purchase',
    'شراء حزمة متجر (' || v_clean_product || ')',
    'Store IAP purchase (' || v_clean_product || ')',
    v_inserted.id::text
  );

  UPDATE public.player_profiles
  SET
    bullion = bullion + v_bullion_credit,
    vip_points = v_new_vip_points,
    vip_level = GREATEST(COALESCE(vip_level, 1), v_new_vip_level),
    updated_at = timezone('utc', now())
  WHERE id = p_user_id
  RETURNING * INTO v_profile;

  RETURN jsonb_build_object(
    'already_processed', false,
    'transaction_id', v_inserted.id,
    'bullion_credited', v_bullion_credit,
    'vip_points_credited', v_bullion_credit,
    'vip_level', v_profile.vip_level,
    'first_purchase_bonus_applied', v_first_bonus,
    'profile', to_jsonb(v_profile)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.credit_verified_iap_purchase(uuid, text, text, text, uuid, text, jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.credit_verified_iap_purchase(uuid, text, text, text, uuid, text, jsonb) TO service_role;

-- 4.5 hire_airport_manager(text, text)
CREATE OR REPLACE FUNCTION public.hire_airport_manager(
  p_manager_key text,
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
  v_clean text := lower(trim(COALESCE(p_manager_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.airport_global_config%ROWTYPE;
  v_airport public.player_airports%ROWTYPE;
  v_mgr public.airport_manager_configs%ROWTYPE;
  v_already_unlocked boolean := false;
  v_cash bigint;
  v_bullion bigint;
  v_cash_spent bigint := 0;
  v_bullion_spent int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_glob FROM public.airport_global_config WHERE id = 1;
  SELECT * INTO v_airport FROM public.player_airports WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_airport.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the airport license first';
  END IF;

  SELECT * INTO v_mgr FROM public.airport_manager_configs WHERE manager_key = v_clean AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_MANAGER_KEY:Unknown manager %', v_clean;
  END IF;

  v_already_unlocked := v_clean = ANY(v_airport.unlocked_managers);
  IF NOT v_already_unlocked THEN
    v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
    v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

    IF v_mgr.cost_cash > 0 AND v_cash < v_mgr.cost_cash THEN
      RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to hire manager';
    END IF;
    IF v_mgr.cost_bullion > 0 AND v_bullion < v_mgr.cost_bullion THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for VIP manager';
    END IF;

    IF v_mgr.cost_cash > 0 THEN
      UPDATE public.player_profiles SET cash = cash - v_mgr.cost_cash WHERE id = v_user_id OR user_id = v_user_id;
      v_cash_spent := v_mgr.cost_cash;
    END IF;
    IF v_mgr.cost_bullion > 0 THEN
      PERFORM public._set_bullion_tx_context(
        'hire_airport_manager',
        'تعيين مدير مطار VIP (' || v_clean || ')',
        'Hire VIP Airport Manager (' || v_clean || ')',
        v_clean
      );
      UPDATE public.player_profiles SET bullion = bullion - v_mgr.cost_bullion WHERE id = v_user_id OR user_id = v_user_id;
      v_bullion_spent := v_mgr.cost_bullion;
    END IF;
  END IF;

  UPDATE public.player_airports
  SET unlocked_managers = CASE WHEN v_already_unlocked THEN unlocked_managers ELSE array_append(unlocked_managers, v_clean) END,
      active_manager_key = v_clean,
      autopilot_until = CASE WHEN v_mgr.has_autopilot THEN v_now + make_interval(hours => v_glob.autopilot_max_hours) ELSE NULL END,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'manager_key', v_clean,
    'cash_spent', v_cash_spent,
    'bullion_spent', v_bullion_spent,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'hire_airport_manager', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4.6 hire_space_manager(text, text)
CREATE OR REPLACE FUNCTION public.hire_space_manager(
  p_manager_key text,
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
  v_clean text := lower(trim(COALESCE(p_manager_key, '')));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.space_global_config%ROWTYPE;
  v_station public.player_space_stations%ROWTYPE;
  v_mgr public.space_manager_configs%ROWTYPE;
  v_already_unlocked boolean := false;
  v_cash bigint;
  v_bullion bigint;
  v_cash_spent bigint := 0;
  v_bullion_spent int := 0;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;

  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT to_jsonb(p) INTO v_profile_json FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1 FOR UPDATE;
  SELECT * INTO v_glob FROM public.space_global_config WHERE id = 1;
  SELECT * INTO v_station FROM public.player_space_stations WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_station.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the space hub license first';
  END IF;

  SELECT * INTO v_mgr FROM public.space_manager_configs WHERE manager_key = v_clean AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_MANAGER_KEY:Unknown space manager %', v_clean;
  END IF;

  v_already_unlocked := v_clean = ANY(v_station.unlocked_managers);
  IF NOT v_already_unlocked THEN
    v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
    v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);

    IF v_mgr.cost_cash > 0 AND v_cash < v_mgr.cost_cash THEN
      RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash to hire space manager';
    END IF;
    IF v_mgr.cost_bullion > 0 AND v_bullion < v_mgr.cost_bullion THEN
      RAISE EXCEPTION 'INSUFFICIENT_BULLION:Insufficient bullion for VIP space manager';
    END IF;

    IF v_mgr.cost_cash > 0 THEN
      UPDATE public.player_profiles SET cash = cash - v_mgr.cost_cash WHERE id = v_user_id OR user_id = v_user_id;
      v_cash_spent := v_mgr.cost_cash;
    END IF;
    IF v_mgr.cost_bullion > 0 THEN
      PERFORM public._set_bullion_tx_context(
        'hire_space_manager',
        'تعيين قائد محطة فضاء VIP (' || v_clean || ')',
        'Hire VIP Space Commander (' || v_clean || ')',
        v_clean
      );
      UPDATE public.player_profiles SET bullion = bullion - v_mgr.cost_bullion WHERE id = v_user_id OR user_id = v_user_id;
      v_bullion_spent := v_mgr.cost_bullion;
    END IF;
  END IF;

  UPDATE public.player_space_stations
  SET unlocked_managers = CASE WHEN v_already_unlocked THEN unlocked_managers ELSE array_append(unlocked_managers, v_clean) END,
      active_manager_key = v_clean,
      autopilot_until = CASE WHEN v_mgr.has_autopilot THEN v_now + make_interval(hours => v_glob.autopilot_max_hours) ELSE NULL END,
      updated_at = v_now
  WHERE user_id = v_user_id;

  v_result := public._space_build_sync_payload(v_user_id, v_now, '{}'::jsonb)
    || jsonb_build_object(
      'manager_key', v_clean,
      'cash_spent', v_cash_spent,
      'bullion_spent', v_bullion_spent
    );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'hire_space_manager', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 4.7 update_player_name(text, text)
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

  IF v_cost_bullion > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'update_player_name',
      'تغيير اسم اللاعب إلى ' || v_val.clean_name,
      'Rename player to ' || v_val.clean_name,
      v_val.norm_name
    );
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

NOTIFY pgrst, 'reload schema';
