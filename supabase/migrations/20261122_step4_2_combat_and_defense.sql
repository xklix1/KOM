-- Step 4.2: 4 Unit Types (T1-T10), Counter Triangle Combat, Rallies, Marches, Security Wall, 3 Traps, Emergency Center, Vault, Hideout & Peace Shield

ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS shield_ends_at timestamptz NULL;

CREATE TABLE IF NOT EXISTS public.mutation_idempotency_keys (
  idempotency_key uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  action text NOT NULL,
  response jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.mutation_idempotency_keys ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.player_units (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  unit_type text NOT NULL CHECK (unit_type IN ('guards', 'hackers', 'media', 'cargo')),
  tier int NOT NULL CHECK (tier BETWEEN 1 AND 10),
  ready_count int NOT NULL DEFAULT 0 CHECK (ready_count >= 0),
  wounded_count int NOT NULL DEFAULT 0 CHECK (wounded_count >= 0),
  sheltered_count int NOT NULL DEFAULT 0 CHECK (sheltered_count >= 0),
  marching_count int NOT NULL DEFAULT 0 CHECK (marching_count >= 0),
  training_count int NOT NULL DEFAULT 0 CHECK (training_count >= 0),
  training_ends_at timestamptz NULL,
  healing_count int NOT NULL DEFAULT 0 CHECK (healing_count >= 0),
  healing_ends_at timestamptz NULL,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  CONSTRAINT player_units_user_type_tier_unique UNIQUE (user_id, unit_type, tier)
);

CREATE INDEX IF NOT EXISTS idx_player_units_user ON public.player_units (user_id);

ALTER TABLE public.player_units ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'player_units' AND policyname = 'player_units_select_own'
  ) THEN
    CREATE POLICY player_units_select_own
      ON public.player_units
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.player_city_defenses (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  wall_level int NOT NULL DEFAULT 1 CHECK (wall_level BETWEEN 1 AND 30),
  wall_hp int NOT NULL DEFAULT 2000 CHECK (wall_hp >= 0),
  emergency_center_level int NOT NULL DEFAULT 1 CHECK (emergency_center_level BETWEEN 1 AND 30),
  vault_level int NOT NULL DEFAULT 1 CHECK (vault_level BETWEEN 1 AND 30),
  vault_cash bigint NOT NULL DEFAULT 0 CHECK (vault_cash >= 0),
  hideout_level int NOT NULL DEFAULT 1 CHECK (hideout_level BETWEEN 1 AND 30),
  legal_traps int NOT NULL DEFAULT 0 CHECK (legal_traps >= 0),
  media_traps int NOT NULL DEFAULT 0 CHECK (media_traps >= 0),
  financial_traps int NOT NULL DEFAULT 0 CHECK (financial_traps >= 0),
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.player_city_defenses ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'player_city_defenses' AND policyname = 'player_city_defenses_select_own'
  ) THEN
    CREATE POLICY player_city_defenses_select_own
      ON public.player_city_defenses
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.world_rallies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  leader_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  leader_name text NOT NULL,
  target_x int NOT NULL CHECK (target_x BETWEEN 0 AND 199),
  target_y int NOT NULL CHECK (target_y BETWEEN 0 AND 199),
  target_label text NOT NULL,
  prep_ends_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'preparing' CHECK (status IN ('preparing', 'marching', 'completed', 'cancelled')),
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.world_rallies ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'world_rallies' AND policyname = 'world_rallies_select_auth'
  ) THEN
    CREATE POLICY world_rallies_select_auth
      ON public.world_rallies
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.world_rally_members (
  rally_id uuid NOT NULL REFERENCES public.world_rallies(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  player_name text NOT NULL,
  units jsonb NOT NULL DEFAULT '[]'::jsonb,
  joined_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (rally_id, user_id)
);

ALTER TABLE public.world_rally_members ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'world_rally_members' AND policyname = 'world_rally_members_select_auth'
  ) THEN
    CREATE POLICY world_rally_members_select_auth
      ON public.world_rally_members
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.world_marches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  idempotency_key uuid NOT NULL UNIQUE,
  owner_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  owner_name text NOT NULL,
  march_type text NOT NULL CHECK (march_type IN ('spy', 'attack', 'gather', 'rally')),
  origin_x int NOT NULL CHECK (origin_x BETWEEN 0 AND 199),
  origin_y int NOT NULL CHECK (origin_y BETWEEN 0 AND 199),
  target_x int NOT NULL CHECK (target_x BETWEEN 0 AND 199),
  target_y int NOT NULL CHECK (target_y BETWEEN 0 AND 199),
  target_label text NOT NULL,
  units jsonb NOT NULL DEFAULT '[]'::jsonb,
  departed_at timestamptz NOT NULL,
  arrives_at timestamptz NOT NULL,
  returns_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'marching' CHECK (status IN ('marching', 'returning', 'completed', 'cancelled')),
  loot_cash bigint NOT NULL DEFAULT 0 CHECK (loot_cash >= 0),
  rally_id uuid NULL REFERENCES public.world_rallies(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE INDEX IF NOT EXISTS idx_world_marches_status ON public.world_marches (status, arrives_at);
CREATE INDEX IF NOT EXISTS idx_world_marches_owner ON public.world_marches (owner_user_id, created_at DESC);

ALTER TABLE public.world_marches ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'world_marches' AND policyname = 'world_marches_select_auth'
  ) THEN
    CREATE POLICY world_marches_select_auth
      ON public.world_marches
      FOR SELECT
      TO authenticated
      USING (true);
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.battle_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  report_type text NOT NULL CHECK (report_type IN ('spy', 'attack', 'rally', 'gather', 'defense')),
  title text NOT NULL,
  target_x int NOT NULL,
  target_y int NOT NULL,
  attacker_name text NOT NULL,
  defender_name text NOT NULL,
  outcome text NOT NULL CHECK (outcome IN ('victory', 'defeat', 'intel', 'gathered')),
  loot_cash bigint NOT NULL DEFAULT 0,
  attacker_losses int NOT NULL DEFAULT 0,
  defender_losses int NOT NULL DEFAULT 0,
  traps_triggered int NOT NULL DEFAULT 0,
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  is_read boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE INDEX IF NOT EXISTS idx_battle_reports_user_created ON public.battle_reports (user_id, created_at DESC);

ALTER TABLE public.battle_reports ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'battle_reports' AND policyname = 'battle_reports_select_own'
  ) THEN
    CREATE POLICY battle_reports_select_own
      ON public.battle_reports
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.compute_unit_tier_stats(
  p_unit_type text,
  p_tier int
)
RETURNS TABLE (
  required_hq_level int,
  attack int,
  defense int,
  load_capacity int,
  power int,
  train_cash_cost int,
  train_seconds int,
  heal_cash_cost int
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_tier int := GREATEST(1, LEAST(10, p_tier));
  v_mult numeric := POWER(1.38::numeric, v_tier - 1);
  v_cost_mult numeric;
BEGIN
  required_hq_level := 1 + (v_tier - 1) * 3;

  CASE p_unit_type
    WHEN 'guards' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(14 * v_mult)::int;
      defense := ROUND(18 * v_mult)::int;
      load_capacity := ROUND(30 * v_mult)::int;
      power := 12 * v_tier;
      train_cash_cost := ROUND(90 * v_cost_mult)::int;
      train_seconds := 10 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
    WHEN 'hackers' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(20 * v_mult)::int;
      defense := ROUND(12 * v_mult)::int;
      load_capacity := ROUND(20 * v_mult)::int;
      power := 13 * v_tier;
      train_cash_cost := ROUND(110 * v_cost_mult)::int;
      train_seconds := 12 + v_tier * 9;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
    WHEN 'media' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(17 * v_mult)::int;
      defense := ROUND(15 * v_mult)::int;
      load_capacity := ROUND(25 * v_mult)::int;
      power := 12 * v_tier;
      train_cash_cost := ROUND(100 * v_cost_mult)::int;
      train_seconds := 11 + v_tier * 8;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
    WHEN 'cargo' THEN
      v_cost_mult := POWER(1.30::numeric, v_tier - 1);
      attack := ROUND(5 * v_mult)::int;
      defense := ROUND(10 * v_mult)::int;
      load_capacity := ROUND(280 * v_mult)::int;
      power := 8 * v_tier;
      train_cash_cost := ROUND(80 * v_cost_mult)::int;
      train_seconds := 9 + v_tier * 6;
      heal_cash_cost := GREATEST(10, train_cash_cost / 3);
    ELSE
      RAISE EXCEPTION 'Invalid unit type: %', p_unit_type;
  END CASE;

  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public.compute_counter_multiplier(
  p_attacker_type text,
  p_defender_type text
)
RETURNS numeric
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN (p_attacker_type = 'hackers' AND p_defender_type = 'media')
      OR (p_attacker_type = 'media' AND p_defender_type = 'guards')
      OR (p_attacker_type = 'guards' AND p_defender_type = 'hackers') THEN 1.25::numeric
    WHEN (p_defender_type = 'hackers' AND p_attacker_type = 'media')
      OR (p_defender_type = 'media' AND p_attacker_type = 'guards')
      OR (p_defender_type = 'guards' AND p_attacker_type = 'hackers') THEN 0.85::numeric
    ELSE 1.00::numeric
  END;
$$;

CREATE OR REPLACE FUNCTION public.recalculate_player_power_score(p_user_id uuid)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_gear_power int := 0;
  v_building_power int := 0;
  v_troop_power int := 0;
  v_total_power int := 0;
BEGIN
  SELECT COALESCE(total_gear_power, 0)::int
  INTO v_gear_power
  FROM public.get_player_gear_bonuses(p_user_id);

  SELECT COALESCE(SUM(b.level * 100), 0)::int
  INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = p_user_id;

  SELECT COALESCE(
    SUM((u.ready_count + u.sheltered_count + u.marching_count) * st.power),
    0
  )::int
  INTO v_troop_power
  FROM public.player_units u
  CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
  WHERE u.user_id = p_user_id;

  v_total_power := GREATEST(0, COALESCE(v_gear_power, 0) + COALESCE(v_building_power, 0) + COALESCE(v_troop_power, 0));

  UPDATE public.player_profiles
  SET power_score = v_total_power
  WHERE id = p_user_id;

  UPDATE public.world_map_tiles
  SET owner_power = v_total_power,
      updated_at = timezone('utc', now())
  WHERE owner_user_id = p_user_id
    AND tile_type = 'player_hq';

  RETURN v_total_power;
END;
$$;

CREATE OR REPLACE FUNCTION public.ensure_defense_row(p_user_id uuid)
RETURNS public.player_city_defenses
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row public.player_city_defenses%ROWTYPE;
BEGIN
  INSERT INTO public.player_city_defenses (user_id)
  VALUES (p_user_id)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT *
  INTO v_row
  FROM public.player_city_defenses
  WHERE user_id = p_user_id;

  RETURN v_row;
END;
$$;

CREATE OR REPLACE FUNCTION public.reserve_units_for_march(
  p_user_id uuid,
  p_units jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_entry jsonb;
  v_unit_type text;
  v_tier int;
  v_count int;
  v_row public.player_units%ROWTYPE;
  v_normalized jsonb := '[]'::jsonb;
  v_total_count int := 0;
BEGIN
  IF p_units IS NULL OR jsonb_typeof(p_units) <> 'array' THEN
    RAISE EXCEPTION 'Units payload must be an array';
  END IF;

  FOR v_entry IN SELECT * FROM jsonb_array_elements(p_units)
  LOOP
    v_unit_type := lower(trim(COALESCE(v_entry->>'unit_type', '')));
    v_tier := COALESCE(NULLIF(v_entry->>'tier', '')::int, 1);
    v_count := COALESCE(NULLIF(v_entry->>'count', '')::int, 0);

    IF v_unit_type NOT IN ('guards', 'hackers', 'media', 'cargo') OR v_tier < 1 OR v_tier > 10 THEN
      RAISE EXCEPTION 'Invalid unit entry in march';
    END IF;

    IF v_count <= 0 THEN
      CONTINUE;
    END IF;

    SELECT *
    INTO v_row
    FROM public.player_units u
    WHERE u.user_id = p_user_id
      AND u.unit_type = v_unit_type
      AND u.tier = v_tier
    FOR UPDATE;

    IF NOT FOUND OR v_row.ready_count < v_count THEN
      RAISE EXCEPTION 'INSUFFICIENT_UNITS:Not enough ready % T% units', v_unit_type, v_tier;
    END IF;

    UPDATE public.player_units
    SET ready_count = ready_count - v_count,
        marching_count = marching_count + v_count,
        updated_at = timezone('utc', now())
    WHERE id = v_row.id;

    v_total_count := v_total_count + v_count;
    v_normalized := v_normalized || jsonb_build_array(
      jsonb_build_object(
        'unit_type', v_unit_type,
        'tier', v_tier,
        'count', v_count
      )
    );
  END LOOP;

  IF v_total_count <= 0 THEN
    RAISE EXCEPTION 'At least one unit is required for dispatch';
  END IF;

  RETURN v_normalized;
END;
$$;

CREATE OR REPLACE FUNCTION public.train_units(
  p_unit_type text,
  p_tier int,
  p_quantity int,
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_existing_idem jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_cash bigint := 0;
  v_stats record;
  v_total_cost bigint;
  v_total_seconds int;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;

  IF v_clean_type NOT IN ('guards', 'hackers', 'media', 'cargo') THEN
    RAISE EXCEPTION 'Invalid unit type';
  END IF;

  IF p_tier < 1 OR p_tier > 10 THEN
    RAISE EXCEPTION 'Unit tier must be between 1 and 10';
  END IF;

  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN
    RAISE EXCEPTION 'Quantity must be between 1 and 500';
  END IF;

  SELECT m.response
  INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key
    AND m.user_id = v_user_id;

  IF FOUND THEN
    RETURN v_existing_idem;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT COALESCE(MAX(b.level), 1)
  INTO v_building_hq
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';

  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);
  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_effective_hq < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Requires Parent HQ Lv.% for T%', v_stats.required_hq_level, p_tier;
  END IF;

  v_total_cost := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(5, v_stats.train_seconds * p_quantity);
  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);

  IF v_cash < v_total_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for unit training';
  END IF;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  SELECT *
  INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units
    SET ready_count = ready_count + training_count,
        training_count = 0,
        training_ends_at = NULL
    WHERE id = v_unit.id;
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_total_cost
  WHERE id = v_user_id;

  UPDATE public.player_units
  SET training_count = p_quantity,
      training_ends_at = v_now + make_interval(secs => v_total_seconds),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'cash_spent', v_total_cost,
    'server_now_utc', v_now
  );

  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_completed_training()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_claimed int := 0;
  v_power int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  UPDATE public.player_units
  SET
    ready_count = ready_count + training_count,
    training_count = 0,
    training_ends_at = NULL,
    updated_at = v_now
  WHERE user_id = v_user_id
    AND training_count > 0
    AND (training_ends_at IS NULL OR training_ends_at <= v_now);

  GET DIAGNOSTICS v_claimed = ROW_COUNT;
  v_power := public.recalculate_player_power_score(v_user_id);

  RETURN jsonb_build_object(
    'success', true,
    'claimed_stacks', v_claimed,
    'power_score', v_power
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.start_heal_wounded_units(
  p_unit_type text,
  p_tier int,
  p_quantity int,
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
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
  v_stats record;
  v_total_cost bigint;
  v_heal_secs int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;
  IF p_quantity IS NULL OR p_quantity < 1 THEN
    RAISE EXCEPTION 'Heal quantity must be positive';
  END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT *
  INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND OR v_unit.wounded_count < p_quantity THEN
    RAISE EXCEPTION 'Not enough wounded units';
  END IF;

  IF v_unit.healing_count > 0 AND v_unit.healing_ends_at IS NOT NULL AND v_unit.healing_ends_at > v_now THEN
    RAISE EXCEPTION 'Healing already in progress for this unit tier';
  END IF;

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);
  v_total_cost := v_stats.heal_cash_cost::bigint * p_quantity;
  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_total_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for hospital treatment';
  END IF;

  v_heal_secs := GREATEST(5, ((v_stats.train_seconds * p_quantity) / (2 + v_defense.emergency_center_level))::int);

  UPDATE public.player_profiles SET cash = cash - v_total_cost WHERE id = v_user_id;
  UPDATE public.player_units
  SET
    wounded_count = wounded_count - p_quantity,
    healing_count = p_quantity,
    healing_ends_at = v_now + make_interval(secs => v_heal_secs),
    updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object('success', true, 'unit', to_jsonb(v_unit), 'cash_spent', v_total_cost);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'start_heal_wounded_units', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.claim_completed_healing()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_power int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  UPDATE public.player_units
  SET
    ready_count = ready_count + healing_count,
    healing_count = 0,
    healing_ends_at = NULL,
    updated_at = v_now
  WHERE user_id = v_user_id
    AND healing_count > 0
    AND (healing_ends_at IS NULL OR healing_ends_at <= v_now);

  v_power := public.recalculate_player_power_score(v_user_id);
  RETURN jsonb_build_object('success', true, 'power_score', v_power);
END;
$$;

CREATE OR REPLACE FUNCTION public.upgrade_defense_structure(
  p_structure_key text,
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
  v_clean_key text := lower(trim(COALESCE(p_structure_key, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_defense public.player_city_defenses%ROWTYPE;
  v_current_lvl int;
  v_base_cost int;
  v_cost bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;
  IF v_clean_key NOT IN ('security_wall', 'emergency_center', 'vault', 'hideout') THEN
    RAISE EXCEPTION 'Invalid defense structure key';
  END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_defense := public.ensure_defense_row(v_user_id);
  SELECT * INTO v_defense FROM public.player_city_defenses WHERE user_id = v_user_id FOR UPDATE;

  SELECT COALESCE(MAX(b.level), 1)
  INTO v_building_hq
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';

  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);

  CASE v_clean_key
    WHEN 'security_wall' THEN
      v_current_lvl := v_defense.wall_level;
      v_base_cost := 600;
    WHEN 'emergency_center' THEN
      v_current_lvl := v_defense.emergency_center_level;
      v_base_cost := 500;
    WHEN 'vault' THEN
      v_current_lvl := v_defense.vault_level;
      v_base_cost := 550;
    WHEN 'hideout' THEN
      v_current_lvl := v_defense.hideout_level;
      v_base_cost := 450;
  END CASE;

  IF v_current_lvl >= 30 THEN
    RAISE EXCEPTION 'Structure already at max level 30';
  END IF;
  IF (v_current_lvl + 1) > v_effective_hq THEN
    RAISE EXCEPTION 'HQ_TOO_LOW:Cannot exceed Parent HQ level %', v_effective_hq;
  END IF;

  v_cost := ROUND(v_base_cost * POWER(1.34::numeric, v_current_lvl - 1))::bigint;
  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for upgrade';
  END IF;

  UPDATE public.player_profiles SET cash = cash - v_cost WHERE id = v_user_id;

  IF v_clean_key = 'security_wall' THEN
    UPDATE public.player_city_defenses
    SET wall_level = wall_level + 1,
        wall_hp = 1200 + (wall_level + 1) * 800,
        updated_at = v_now
    WHERE user_id = v_user_id
    RETURNING * INTO v_defense;
  ELSIF v_clean_key = 'emergency_center' THEN
    UPDATE public.player_city_defenses
    SET emergency_center_level = emergency_center_level + 1,
        updated_at = v_now
    WHERE user_id = v_user_id
    RETURNING * INTO v_defense;
  ELSIF v_clean_key = 'vault' THEN
    UPDATE public.player_city_defenses
    SET vault_level = vault_level + 1,
        updated_at = v_now
    WHERE user_id = v_user_id
    RETURNING * INTO v_defense;
  ELSE
    UPDATE public.player_city_defenses
    SET hideout_level = hideout_level + 1,
        updated_at = v_now
    WHERE user_id = v_user_id
    RETURNING * INTO v_defense;
  END IF;

  v_result := jsonb_build_object('success', true, 'defense', to_jsonb(v_defense), 'cash_spent', v_cost);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'upgrade_defense_structure', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.build_defense_traps(
  p_trap_type text,
  p_quantity int,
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
  v_clean_type text := lower(trim(COALESCE(p_trap_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_trap_cap int;
  v_current_total int;
  v_cost bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;
  IF v_clean_type NOT IN ('legal_trap', 'media_trap', 'financial_trap') THEN
    RAISE EXCEPTION 'Invalid trap type';
  END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN
    RAISE EXCEPTION 'Trap quantity must be between 1 and 500';
  END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_defense := public.ensure_defense_row(v_user_id);
  SELECT * INTO v_defense FROM public.player_city_defenses WHERE user_id = v_user_id FOR UPDATE;

  v_trap_cap := 50 + v_defense.wall_level * 40;
  v_current_total := v_defense.legal_traps + v_defense.media_traps + v_defense.financial_traps;
  IF (v_current_total + p_quantity) > v_trap_cap THEN
    RAISE EXCEPTION 'TRAP_CAPACITY_EXCEEDED:Wall trap capacity is %', v_trap_cap;
  END IF;

  v_cost := 75::bigint * p_quantity;
  IF COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0) < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for traps';
  END IF;

  UPDATE public.player_profiles SET cash = cash - v_cost WHERE id = v_user_id;
  UPDATE public.player_city_defenses
  SET
    legal_traps = legal_traps + CASE WHEN v_clean_type = 'legal_trap' THEN p_quantity ELSE 0 END,
    media_traps = media_traps + CASE WHEN v_clean_type = 'media_trap' THEN p_quantity ELSE 0 END,
    financial_traps = financial_traps + CASE WHEN v_clean_type = 'financial_trap' THEN p_quantity ELSE 0 END,
    updated_at = v_now
  WHERE user_id = v_user_id
  RETURNING * INTO v_defense;

  v_result := jsonb_build_object('success', true, 'defense', to_jsonb(v_defense), 'cash_spent', v_cost);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'build_defense_traps', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.vault_transfer_cash(
  p_direction text,
  p_amount bigint,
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
  v_dir text := lower(trim(COALESCE(p_direction, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_defense public.player_city_defenses%ROWTYPE;
  v_vault_cap bigint;
  v_cash bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;
  IF v_dir NOT IN ('deposit', 'withdraw') THEN
    RAISE EXCEPTION 'Invalid vault direction';
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Vault amount must be positive';
  END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_defense := public.ensure_defense_row(v_user_id);
  SELECT * INTO v_defense FROM public.player_city_defenses WHERE user_id = v_user_id FOR UPDATE;

  v_vault_cap := 25000::bigint + (v_defense.vault_level::bigint * 25000::bigint);
  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);

  IF v_dir = 'deposit' THEN
    IF v_cash < p_amount THEN
      RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient wallet cash';
    END IF;
    IF (v_defense.vault_cash + p_amount) > v_vault_cap THEN
      RAISE EXCEPTION 'VAULT_CAPACITY_EXCEEDED:Vault limit is %', v_vault_cap;
    END IF;
    UPDATE public.player_profiles SET cash = cash - p_amount WHERE id = v_user_id;
    UPDATE public.player_city_defenses
    SET vault_cash = vault_cash + p_amount, updated_at = v_now
    WHERE user_id = v_user_id
    RETURNING * INTO v_defense;
  ELSE
    IF v_defense.vault_cash < p_amount THEN
      RAISE EXCEPTION 'Insufficient vault cash';
    END IF;
    UPDATE public.player_city_defenses
    SET vault_cash = vault_cash - p_amount, updated_at = v_now
    WHERE user_id = v_user_id
    RETURNING * INTO v_defense;
    UPDATE public.player_profiles SET cash = cash + p_amount WHERE id = v_user_id;
  END IF;

  v_result := jsonb_build_object('success', true, 'defense', to_jsonb(v_defense));
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'vault_transfer_cash', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_hideout_shelter(
  p_unit_type text,
  p_tier int,
  p_sheltered_count int
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_defense public.player_city_defenses%ROWTYPE;
  v_unit public.player_units%ROWTYPE;
  v_hideout_cap int;
  v_other_sheltered int;
  v_total_pool int;
  v_delta int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_sheltered_count IS NULL OR p_sheltered_count < 0 THEN
    RAISE EXCEPTION 'Sheltered count must be non-negative';
  END IF;

  v_defense := public.ensure_defense_row(v_user_id);
  v_hideout_cap := 40 + v_defense.hideout_level * 35;

  SELECT *
  INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unit stack not found';
  END IF;

  v_total_pool := v_unit.ready_count + v_unit.sheltered_count;
  IF p_sheltered_count > v_total_pool THEN
    RAISE EXCEPTION 'Cannot shelter more units than ready + sheltered';
  END IF;

  SELECT COALESCE(SUM(u.sheltered_count), 0)::int
  INTO v_other_sheltered
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.id <> v_unit.id;

  IF (v_other_sheltered + p_sheltered_count) > v_hideout_cap THEN
    RAISE EXCEPTION 'HIDEOUT_CAPACITY_EXCEEDED:Hideout capacity is %', v_hideout_cap;
  END IF;

  v_delta := p_sheltered_count - v_unit.sheltered_count;
  UPDATE public.player_units
  SET
    sheltered_count = p_sheltered_count,
    ready_count = ready_count - v_delta,
    updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  RETURN jsonb_build_object('success', true, 'unit', to_jsonb(v_unit));
END;
$$;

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

CREATE OR REPLACE FUNCTION public.dispatch_world_march(
  p_march_type text,
  p_target_x int,
  p_target_y int,
  p_units jsonb,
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
  v_clean_type text := lower(trim(COALESCE(p_march_type, '')));
  v_existing jsonb;
  v_profile jsonb;
  v_origin_x int;
  v_origin_y int;
  v_owner_name text;
  v_target public.world_map_tiles%ROWTYPE;
  v_normalized_units jsonb;
  v_distance double precision;
  v_speed_per_tile int;
  v_travel_secs int;
  v_arrives_at timestamptz;
  v_returns_at timestamptz;
  v_inserted public.world_marches%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;
  IF v_clean_type NOT IN ('spy', 'attack', 'gather') THEN
    RAISE EXCEPTION 'Invalid march type';
  END IF;

  SELECT m.response INTO v_existing
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;

  v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
  v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  IF v_origin_x IS NULL OR v_origin_y IS NULL THEN
    PERFORM public.ensure_player_map_hq();
    SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
    v_origin_x := NULLIF(v_profile->>'map_x', '')::int;
    v_origin_y := NULLIF(v_profile->>'map_y', '')::int;
  END IF;

  v_owner_name := COALESCE(
    NULLIF(v_profile->>'company_name', ''),
    NULLIF(v_profile->>'display_name', ''),
    'شركة ناشئة'
  );

  SELECT *
  INTO v_target
  FROM public.world_map_tiles t
  WHERE t.x = p_target_x AND t.y = p_target_y;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target coordinate has no active node';
  END IF;

  IF v_target.owner_user_id = v_user_id THEN
    RAISE EXCEPTION 'Cannot march against your own headquarters';
  END IF;

  IF v_clean_type IN ('spy', 'attack') AND v_target.tile_type = 'player_hq' AND v_target.shield_ends_at IS NOT NULL AND v_target.shield_ends_at > v_now THEN
    RAISE EXCEPTION 'TARGET_SHIELDED:Target player has an active peace shield';
  END IF;

  IF v_clean_type = 'gather' AND v_target.tile_type NOT IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant') THEN
    RAISE EXCEPTION 'Gather marches can only target resource mines';
  END IF;

  IF v_clean_type IN ('spy', 'attack') THEN
    UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id;
    UPDATE public.world_map_tiles SET shield_ends_at = NULL WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';
  END IF;

  v_normalized_units := public.reserve_units_for_march(v_user_id, p_units);

  v_distance := GREATEST(1.0, sqrt(power(p_target_x - v_origin_x, 2) + power(p_target_y - v_origin_y, 2)));
  v_speed_per_tile := CASE v_clean_type WHEN 'spy' THEN 3 WHEN 'attack' THEN 6 ELSE 7 END;
  v_travel_secs := GREATEST(8, LEAST(600, ROUND(v_distance * v_speed_per_tile)::int));
  v_arrives_at := v_now + make_interval(secs => v_travel_secs);
  v_returns_at := v_arrives_at + make_interval(secs => v_travel_secs);

  INSERT INTO public.world_marches (
    idempotency_key,
    owner_user_id,
    owner_name,
    march_type,
    origin_x,
    origin_y,
    target_x,
    target_y,
    target_label,
    units,
    departed_at,
    arrives_at,
    returns_at,
    status
  )
  VALUES (
    p_idempotency_key,
    v_user_id,
    v_owner_name,
    v_clean_type,
    v_origin_x,
    v_origin_y,
    p_target_x,
    p_target_y,
    COALESCE(v_target.owner_name, v_target.tile_type),
    v_normalized_units,
    v_now,
    v_arrives_at,
    v_returns_at,
    'marching'
  )
  RETURNING * INTO v_inserted;

  v_result := jsonb_build_object('success', true, 'march', to_jsonb(v_inserted), 'server_now_utc', v_now);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'dispatch_world_march', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.launch_world_rally(
  p_target_x int,
  p_target_y int,
  p_prep_minutes int,
  p_units jsonb,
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
  v_leader_name text;
  v_target public.world_map_tiles%ROWTYPE;
  v_normalized_units jsonb;
  v_safe_minutes int := GREATEST(1, LEAST(30, COALESCE(p_prep_minutes, 5)));
  v_rally public.world_rallies%ROWTYPE;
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

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_leader_name := COALESCE(
    NULLIF(v_profile->>'company_name', ''),
    NULLIF(v_profile->>'display_name', ''),
    'قائد حشد'
  );

  SELECT * INTO v_target FROM public.world_map_tiles t WHERE t.x = p_target_x AND t.y = p_target_y;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target tile not found';
  END IF;
  IF v_target.owner_user_id = v_user_id THEN
    RAISE EXCEPTION 'Cannot rally against your own HQ';
  END IF;
  IF v_target.tile_type = 'player_hq' AND v_target.shield_ends_at IS NOT NULL AND v_target.shield_ends_at > v_now THEN
    RAISE EXCEPTION 'TARGET_SHIELDED:Target player has an active peace shield';
  END IF;

  UPDATE public.player_profiles SET shield_ends_at = NULL WHERE id = v_user_id;
  UPDATE public.world_map_tiles SET shield_ends_at = NULL WHERE owner_user_id = v_user_id AND tile_type = 'player_hq';

  v_normalized_units := public.reserve_units_for_march(v_user_id, p_units);

  INSERT INTO public.world_rallies (
    leader_user_id,
    leader_name,
    target_x,
    target_y,
    target_label,
    prep_ends_at,
    status
  )
  VALUES (
    v_user_id,
    v_leader_name,
    p_target_x,
    p_target_y,
    COALESCE(v_target.owner_name, v_target.tile_type),
    v_now + make_interval(mins => v_safe_minutes),
    'preparing'
  )
  RETURNING * INTO v_rally;

  INSERT INTO public.world_rally_members (rally_id, user_id, player_name, units)
  VALUES (v_rally.id, v_user_id, v_leader_name, v_normalized_units);

  v_result := jsonb_build_object('success', true, 'rally', to_jsonb(v_rally));
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'launch_world_rally', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.join_world_rally(
  p_rally_id uuid,
  p_units jsonb,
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
  v_rally public.world_rallies%ROWTYPE;
  v_profile jsonb;
  v_name text;
  v_normalized_units jsonb;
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

  SELECT * INTO v_rally FROM public.world_rallies r WHERE r.id = p_rally_id FOR UPDATE;
  IF NOT FOUND OR v_rally.status <> 'preparing' OR v_rally.prep_ends_at <= v_now THEN
    RAISE EXCEPTION 'Rally is no longer accepting members';
  END IF;

  IF EXISTS (SELECT 1 FROM public.world_rally_members rm WHERE rm.rally_id = p_rally_id AND rm.user_id = v_user_id) THEN
    RAISE EXCEPTION 'Already joined this rally';
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  v_name := COALESCE(NULLIF(v_profile->>'company_name', ''), NULLIF(v_profile->>'display_name', ''), 'عضو حشد');

  v_normalized_units := public.reserve_units_for_march(v_user_id, p_units);
  INSERT INTO public.world_rally_members (rally_id, user_id, player_name, units)
  VALUES (p_rally_id, v_user_id, v_name, v_normalized_units);

  v_result := jsonb_build_object('success', true, 'rally_id', p_rally_id);
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'join_world_rally', v_result);
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.resolve_due_marches()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_rally public.world_rallies%ROWTYPE;
  v_march public.world_marches%ROWTYPE;
  v_merged_units jsonb;
  v_leader_profile jsonb;
  v_ox int;
  v_oy int;
  v_dist double precision;
  v_travel_secs int;
  v_target public.world_map_tiles%ROWTYPE;
  v_entry jsonb;
  v_ut text;
  v_tier int;
  v_cnt int;
  v_st record;
  v_att_power numeric := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_dominant_type text := 'guards';
  v_def_stack record;
  v_trap_power numeric := 0;
  v_traps_triggered int := 0;
  v_def_defense public.player_city_defenses%ROWTYPE;
  v_def_profile jsonb;
  v_def_cash bigint := 0;
  v_loot bigint := 0;
  v_outcome text;
  v_att_loss_ratio double precision;
  v_def_loss_ratio double precision;
  v_surviving jsonb;
  v_total_att_losses int := 0;
  v_total_def_losses int := 0;
  v_hosp_cap int := 0;
  v_wounded_add int;
  v_resolved_count int := 0;
BEGIN
  -- 1. Launch rallies whose prep window ended
  FOR v_rally IN
    SELECT * FROM public.world_rallies
    WHERE status = 'preparing' AND prep_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    SELECT COALESCE(jsonb_agg(elem), '[]'::jsonb)
    INTO v_merged_units
    FROM public.world_rally_members rm,
         LATERAL jsonb_array_elements(rm.units) elem
    WHERE rm.rally_id = v_rally.id;

    SELECT to_jsonb(p) INTO v_leader_profile
    FROM public.player_profiles p WHERE p.id = v_rally.leader_user_id;
    v_ox := COALESCE(NULLIF(v_leader_profile->>'map_x', '')::int, 100);
    v_oy := COALESCE(NULLIF(v_leader_profile->>'map_y', '')::int, 100);
    v_dist := GREATEST(1.0, sqrt(power(v_rally.target_x - v_ox, 2) + power(v_rally.target_y - v_oy, 2)));
    v_travel_secs := GREATEST(10, LEAST(600, ROUND(v_dist * 6)::int));

    UPDATE public.world_rallies SET status = 'marching' WHERE id = v_rally.id;

    INSERT INTO public.world_marches (
      idempotency_key,
      owner_user_id,
      owner_name,
      march_type,
      origin_x,
      origin_y,
      target_x,
      target_y,
      target_label,
      units,
      departed_at,
      arrives_at,
      returns_at,
      status,
      rally_id
    )
    VALUES (
      gen_random_uuid(),
      v_rally.leader_user_id,
      v_rally.leader_name,
      'rally',
      v_ox,
      v_oy,
      v_rally.target_x,
      v_rally.target_y,
      v_rally.target_label,
      v_merged_units,
      v_now,
      v_now + make_interval(secs => v_travel_secs),
      v_now + make_interval(secs => v_travel_secs * 2),
      'marching',
      v_rally.id
    );
  END LOOP;

  -- 2. Resolve arriving marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'marching' AND arrives_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    v_att_power := 0;
    v_att_load := 0;
    v_total_att_losses := 0;
    v_total_def_losses := 0;
    v_traps_triggered := 0;
    v_loot := 0;

    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;

    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_att_load := v_att_load + (v_st.load_capacity::bigint * v_cnt);
      v_att_power := v_att_power + (v_st.attack * v_cnt);
    END LOOP;

    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0;
      IF v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id;
        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      END IF;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome, details
      )
      VALUES (
        v_march.owner_user_id, 'spy',
        'تقرير استطلاع: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'intel',
        jsonb_build_object(
          'tile_type', v_target.tile_type,
          'level', v_target.level,
          'unvaulted_cash', v_def_cash,
          'vault_cash', COALESCE(v_def_defense.vault_cash, 0),
          'wall_level', COALESCE(v_def_defense.wall_level, 1),
          'traps_total', COALESCE(v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps, 0)
        )
      );

      UPDATE public.world_marches
      SET status = 'returning'
      WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    IF v_march.march_type = 'gather' THEN
      v_loot := LEAST(v_att_load, GREATEST(0, COALESCE(v_target.resource_remaining, 0)));
      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_loot),
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome, loot_cash
      )
      VALUES (
        v_march.owner_user_id, 'gather',
        'تقرير استخراج موارد: ' || v_march.target_label,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label, 'gathered', v_loot
      );

      UPDATE public.world_marches
      SET status = 'returning',
          loot_cash = v_loot
      WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Combat march ('attack' or 'rally')
    IF v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id FOR UPDATE;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      SELECT * INTO v_def_defense FROM public.player_city_defenses WHERE user_id = v_target.owner_user_id FOR UPDATE;

      SELECT COALESCE((
        SELECT u.unit_type
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        ORDER BY u.ready_count DESC
        LIMIT 1
      ), 'guards') INTO v_def_dominant_type;

      -- Recompute attacker power with counter multiplier against defender dominant unit
      v_att_power := 0;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
      LOOP
        v_ut := v_entry->>'unit_type';
        v_tier := (v_entry->>'tier')::int;
        v_cnt := (v_entry->>'count')::int;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_power := v_att_power + (v_st.attack * v_cnt * public.compute_counter_multiplier(v_ut, v_def_dominant_type));
      END LOOP;

      SELECT COALESCE(SUM(u.ready_count * st.defense), 0)
      INTO v_def_power
      FROM public.player_units u
      CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
      WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0;

      v_traps_triggered := v_def_defense.legal_traps + v_def_defense.media_traps + v_def_defense.financial_traps;
      v_trap_power := (v_traps_triggered * 18) + (v_def_defense.wall_level * 90);
      v_def_power := GREATEST(100, v_def_power + v_trap_power);

      IF v_att_power >= v_def_power THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(0.35, 0.08 + (v_def_power / GREATEST(1.0, v_att_power)) * 0.22);
        v_def_loss_ratio := 0.45;
        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_loot := LEAST(v_att_load, FLOOR(v_def_cash * 0.25)::bigint);
        IF v_loot > 0 THEN
          UPDATE public.player_profiles SET cash = GREATEST(0, cash - v_loot) WHERE id = v_target.owner_user_id;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.50;
        v_def_loss_ratio := LEAST(0.30, (v_att_power / GREATEST(1.0, v_def_power)) * 0.25);
        v_loot := 0;
      END IF;

      -- Trigger 20% traps depletion
      UPDATE public.player_city_defenses
      SET legal_traps = FLOOR(legal_traps * 0.8)::int,
          media_traps = FLOOR(media_traps * 0.8)::int,
          financial_traps = FLOOR(financial_traps * 0.8)::int,
          updated_at = v_now
      WHERE user_id = v_target.owner_user_id;

      -- Apply defender casualties & emergency hospital recovery (70% saved into wounded)
      v_hosp_cap := 100 + v_def_defense.emergency_center_level * 120;
      FOR v_def_stack IN
        SELECT u.id, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        v_cnt := FLOOR(v_def_stack.ready_count * v_def_loss_ratio)::int;
        IF v_cnt > 0 THEN
          v_wounded_add := LEAST(FLOOR(v_cnt * 0.7)::int, GREATEST(0, v_hosp_cap - v_def_stack.wounded_count));
          UPDATE public.player_units
          SET ready_count = ready_count - v_cnt,
              wounded_count = wounded_count + v_wounded_add,
              updated_at = v_now
          WHERE id = v_def_stack.id;
          v_total_def_losses := v_total_def_losses + v_cnt;
        END IF;
      END LOOP;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, attacker_losses, defender_losses, traps_triggered
      )
      VALUES (
        v_target.owner_user_id, 'defense',
        'تقرير دفاع عن المقر ضد ' || v_march.owner_name,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot, v_total_att_losses, v_total_def_losses, v_traps_triggered
      );
    ELSE
      -- PvE Firm or Global Exchange
      v_def_power := CASE
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;

      IF v_att_power >= v_def_power THEN
        v_outcome := 'victory';
        v_att_loss_ratio := 0.12;
        v_loot := LEAST(v_att_load, (v_target.level::bigint * 2500));
        IF v_target.tile_type = 'global_exchange' THEN
          UPDATE public.world_map_tiles
          SET owner_user_id = v_march.owner_user_id,
              owner_name = v_march.owner_name,
              occupant_title = 'ملك المال',
              updated_at = v_now
          WHERE x = v_target.x AND y = v_target.y;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.45;
        v_loot := 0;
      END IF;
    END IF;

    -- Apply attacker casualties & return remainder
    v_surviving := '[]'::jsonb;
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      v_total_def_losses := v_total_def_losses;
      DECLARE
        v_lost int := FLOOR(v_cnt * v_att_loss_ratio)::int;
        v_rem int := GREATEST(0, v_cnt - v_lost);
      BEGIN
        v_total_att_losses := v_total_att_losses + v_lost;
        UPDATE public.player_units
        SET marching_count = GREATEST(0, marching_count - v_lost),
            wounded_count = wounded_count + FLOOR(v_lost * 0.5)::int,
            updated_at = v_now
        WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

        IF v_rem > 0 THEN
          v_surviving := v_surviving || jsonb_build_array(
            jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_rem)
          );
        END IF;
      END;
    END LOOP;

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, attacker_losses, defender_losses, traps_triggered
    )
    VALUES (
      v_march.owner_user_id,
      CASE WHEN v_march.march_type = 'rally' THEN 'rally' ELSE 'attack' END,
      CASE WHEN v_march.march_type = 'rally' THEN 'تقرير حشد: ' ELSE 'تقرير هجوم: ' END || v_march.target_label,
      v_march.target_x, v_march.target_y,
      v_march.owner_name, v_march.target_label, v_outcome,
      v_loot, v_total_att_losses, v_total_def_losses, v_traps_triggered
    );

    UPDATE public.world_marches
    SET status = 'returning',
        loot_cash = v_loot,
        units = v_surviving
    WHERE id = v_march.id;
    IF v_march.rally_id IS NOT NULL THEN
      UPDATE public.world_rallies SET status = 'completed' WHERE id = v_march.rally_id;
    END IF;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 3. Complete returning marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'returning' AND returns_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := v_entry->>'unit_type';
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      UPDATE public.player_units
      SET marching_count = GREATEST(0, marching_count - v_cnt),
          ready_count = ready_count + v_cnt,
          updated_at = v_now
      WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;
    END LOOP;

    IF v_march.loot_cash > 0 THEN
      UPDATE public.player_profiles
      SET cash = cash + v_march.loot_cash
      WHERE id = v_march.owner_user_id;
    END IF;

    UPDATE public.world_marches SET status = 'completed' WHERE id = v_march.id;
    PERFORM public.recalculate_player_power_score(v_march.owner_user_id);
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'resolved_count', v_resolved_count, 'server_now_utc', v_now);
END;
$$;

CREATE OR REPLACE FUNCTION public.mark_battle_report_read(p_report_id uuid)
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

  UPDATE public.battle_reports
  SET is_read = true
  WHERE id = p_report_id AND user_id = v_user_id;

  RETURN jsonb_build_object('success', true, 'report_id', p_report_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.get_combat_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_profile jsonb;
  v_building_hq int := 1;
  v_effective_hq int := 1;
  v_defense public.player_city_defenses%ROWTYPE;
  v_units jsonb := '[]'::jsonb;
  v_marches jsonb := '[]'::jsonb;
  v_rallies jsonb := '[]'::jsonb;
  v_reports jsonb := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public.claim_completed_training();
  PERFORM public.claim_completed_healing();
  PERFORM public.resolve_due_marches();
  v_defense := public.ensure_defense_row(v_user_id);

  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id;
  SELECT COALESCE(MAX(b.level), 1) INTO v_building_hq
  FROM public.player_buildings b WHERE b.user_id = v_user_id AND b.building_key = 'parent_hq';
  v_effective_hq := GREATEST(COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1), v_building_hq);

  SELECT COALESCE(jsonb_agg(to_jsonb(u) ORDER BY u.unit_type, u.tier), '[]'::jsonb)
  INTO v_units
  FROM public.player_units u
  WHERE u.user_id = v_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at DESC), '[]'::jsonb)
  INTO v_marches
  FROM public.world_marches m
  WHERE m.status IN ('marching', 'returning')
     OR (m.owner_user_id = v_user_id AND m.created_at >= v_now - interval '24 hours');

  SELECT COALESCE(jsonb_agg(
    to_jsonb(r) || jsonb_build_object(
      'members', COALESCE((
        SELECT jsonb_agg(to_jsonb(rm) ORDER BY rm.joined_at ASC)
        FROM public.world_rally_members rm
        WHERE rm.rally_id = r.id
      ), '[]'::jsonb)
    )
    ORDER BY r.created_at DESC
  ), '[]'::jsonb)
  INTO v_rallies
  FROM public.world_rallies r
  WHERE r.status IN ('preparing', 'marching');

  SELECT COALESCE(jsonb_agg(to_jsonb(br) ORDER BY br.created_at DESC), '[]'::jsonb)
  INTO v_reports
  FROM (
    SELECT * FROM public.battle_reports
    WHERE user_id = v_user_id
    ORDER BY created_at DESC
    LIMIT 40
  ) br;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'profile', jsonb_set(v_profile, '{hq_level}', to_jsonb(v_effective_hq), true),
    'defense', to_jsonb(v_defense),
    'units', v_units,
    'marches', v_marches,
    'rallies', v_rallies,
    'reports', v_reports
  );
END;
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'world_marches'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.world_marches;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'world_rallies'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.world_rallies;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'battle_reports'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.battle_reports;
    END IF;
  END IF;
END
$$;
