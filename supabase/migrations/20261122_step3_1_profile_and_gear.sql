-- Step 3.1: Executive Profile Cosmetics, 6 Gear Slots, Linked Bonuses, and Atomic RPCs

ALTER TABLE IF EXISTS public.player_profiles
  ADD COLUMN IF NOT EXISTS avatar_id text NOT NULL DEFAULT 'exec_gold',
  ADD COLUMN IF NOT EXISTS title_key text NOT NULL DEFAULT 'founder',
  ADD COLUMN IF NOT EXISTS frame_key text NOT NULL DEFAULT 'bronze_edge';

CREATE TABLE IF NOT EXISTS public.mutation_idempotency_keys (
  idempotency_key uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  action text NOT NULL,
  response jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

ALTER TABLE public.mutation_idempotency_keys ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.player_gear (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  slot text NOT NULL CHECK (slot IN ('watch', 'suit', 'phone', 'car', 'office', 'ring')),
  level int NOT NULL DEFAULT 1 CHECK (level BETWEEN 1 AND 30),
  rarity text NOT NULL DEFAULT 'common' CHECK (rarity IN ('common', 'rare', 'epic', 'legendary', 'mythic')),
  build_speed_bonus_bps int NOT NULL DEFAULT 0 CHECK (build_speed_bonus_bps >= 0),
  cost_reduction_bps int NOT NULL DEFAULT 0 CHECK (cost_reduction_bps >= 0),
  profit_bonus_bps int NOT NULL DEFAULT 0 CHECK (profit_bonus_bps >= 0),
  power_bonus int NOT NULL DEFAULT 0 CHECK (power_bonus >= 0),
  is_equipped boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  CONSTRAINT player_gear_user_slot_unique UNIQUE (user_id, slot)
);

CREATE INDEX IF NOT EXISTS idx_player_gear_user_id ON public.player_gear (user_id);

ALTER TABLE public.player_gear ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'player_gear'
      AND policyname = 'player_gear_select_own'
  ) THEN
    CREATE POLICY player_gear_select_own
      ON public.player_gear
      FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id);
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.compute_gear_rarity(p_level int)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_level >= 25 THEN 'mythic'
    WHEN p_level >= 17 THEN 'legendary'
    WHEN p_level >= 10 THEN 'epic'
    WHEN p_level >= 5 THEN 'rare'
    ELSE 'common'
  END;
$$;

CREATE OR REPLACE FUNCTION public.compute_gear_stats(p_slot text, p_level int)
RETURNS TABLE (
  rarity text,
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  profit_bonus_bps int,
  power_bonus int,
  next_upgrade_cost int
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_lvl int := GREATEST(1, LEAST(30, p_level));
  v_base_cost int;
BEGIN
  rarity := public.compute_gear_rarity(v_lvl);

  CASE p_slot
    WHEN 'watch' THEN
      build_speed_bonus_bps := 150 + (v_lvl - 1) * 55;
      cost_reduction_bps := 0;
      profit_bonus_bps := 0;
      power_bonus := 40 * v_lvl;
      v_base_cost := 400;
    WHEN 'suit' THEN
      build_speed_bonus_bps := 0;
      cost_reduction_bps := 120 + (v_lvl - 1) * 45;
      profit_bonus_bps := 0;
      power_bonus := 45 * v_lvl;
      v_base_cost := 500;
    WHEN 'phone' THEN
      build_speed_bonus_bps := 60 + (v_lvl - 1) * 25;
      cost_reduction_bps := 0;
      profit_bonus_bps := 100 + (v_lvl - 1) * 40;
      power_bonus := 40 * v_lvl;
      v_base_cost := 450;
    WHEN 'car' THEN
      build_speed_bonus_bps := 80 + (v_lvl - 1) * 35;
      cost_reduction_bps := 0;
      profit_bonus_bps := 0;
      power_bonus := 65 * v_lvl;
      v_base_cost := 650;
    WHEN 'office' THEN
      build_speed_bonus_bps := 0;
      cost_reduction_bps := 90 + (v_lvl - 1) * 35;
      profit_bonus_bps := 140 + (v_lvl - 1) * 50;
      power_bonus := 55 * v_lvl;
      v_base_cost := 750;
    WHEN 'ring' THEN
      build_speed_bonus_bps := 0;
      cost_reduction_bps := 0;
      profit_bonus_bps := 180 + (v_lvl - 1) * 65;
      power_bonus := 85 * v_lvl;
      v_base_cost := 900;
    ELSE
      RAISE EXCEPTION 'Invalid gear slot: %', p_slot;
  END CASE;

  IF v_lvl >= 30 THEN
    next_upgrade_cost := 0;
  ELSE
    next_upgrade_cost := ROUND(v_base_cost * POWER(1.38::numeric, v_lvl - 1))::int;
  END IF;

  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_player_gear_bonuses(p_user_id uuid)
RETURNS TABLE (
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  profit_bonus_bps int,
  total_gear_power int
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    COALESCE(SUM(g.build_speed_bonus_bps), 0)::int AS build_speed_bonus_bps,
    LEAST(5000, COALESCE(SUM(g.cost_reduction_bps), 0))::int AS cost_reduction_bps,
    COALESCE(SUM(g.profit_bonus_bps), 0)::int AS profit_bonus_bps,
    COALESCE(SUM(g.power_bonus), 0)::int AS total_gear_power
  FROM public.player_gear g
  WHERE g.user_id = p_user_id
    AND g.is_equipped = true;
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
  v_total_power int := 0;
BEGIN
  SELECT total_gear_power
  INTO v_gear_power
  FROM public.get_player_gear_bonuses(p_user_id);

  SELECT COALESCE(SUM(b.level * 100), 0)::int
  INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = p_user_id;

  v_total_power := GREATEST(0, COALESCE(v_gear_power, 0) + COALESCE(v_building_power, 0));

  UPDATE public.player_profiles
  SET power_score = v_total_power
  WHERE id = p_user_id;

  RETURN v_total_power;
END;
$$;

CREATE OR REPLACE FUNCTION public.initialize_player_gear()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_slot text;
  v_stats record;
  v_power int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM 1
  FROM public.player_profiles
  WHERE id = v_user_id
  FOR UPDATE;

  FOREACH v_slot IN ARRAY ARRAY['watch', 'suit', 'phone', 'car', 'office', 'ring']
  LOOP
    SELECT * INTO v_stats FROM public.compute_gear_stats(v_slot, 1);
    INSERT INTO public.player_gear (
      user_id,
      slot,
      level,
      rarity,
      build_speed_bonus_bps,
      cost_reduction_bps,
      profit_bonus_bps,
      power_bonus,
      is_equipped
    )
    VALUES (
      v_user_id,
      v_slot,
      1,
      v_stats.rarity,
      v_stats.build_speed_bonus_bps,
      v_stats.cost_reduction_bps,
      v_stats.profit_bonus_bps,
      v_stats.power_bonus,
      true
    )
    ON CONFLICT (user_id, slot) DO NOTHING;
  END LOOP;

  v_power := public.recalculate_player_power_score(v_user_id);

  RETURN jsonb_build_object(
    'success', true,
    'power_score', v_power
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.update_player_profile_cosmetics(
  p_avatar_id text,
  p_title_key text,
  p_frame_key text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_hq_level int := 1;
  v_required_title_hq int := 1;
  v_required_frame_hq int := 1;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_avatar_id NOT IN ('exec_gold', 'exec_cyber', 'exec_architect', 'exec_strategist') THEN
    RAISE EXCEPTION 'Invalid avatar selection';
  END IF;

  v_required_title_hq := CASE p_title_key
    WHEN 'founder' THEN 1
    WHEN 'entrepreneur' THEN 5
    WHEN 'tycoon' THEN 10
    WHEN 'magnate' THEN 20
    WHEN 'money_king' THEN 30
    ELSE -1
  END;

  IF v_required_title_hq < 0 THEN
    RAISE EXCEPTION 'Invalid title selection';
  END IF;

  v_required_frame_hq := CASE p_frame_key
    WHEN 'bronze_edge' THEN 1
    WHEN 'dark_gold' THEN 5
    WHEN 'neon_matrix' THEN 10
    WHEN 'sovereign_crown' THEN 20
    ELSE -1
  END;

  IF v_required_frame_hq < 0 THEN
    RAISE EXCEPTION 'Invalid frame selection';
  END IF;

  SELECT hq_level
  INTO v_hq_level
  FROM public.player_profiles
  WHERE id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  IF COALESCE(v_hq_level, 1) < v_required_title_hq THEN
    RAISE EXCEPTION 'Title requires HQ level %', v_required_title_hq;
  END IF;

  IF COALESCE(v_hq_level, 1) < v_required_frame_hq THEN
    RAISE EXCEPTION 'Frame requires HQ level %', v_required_frame_hq;
  END IF;

  UPDATE public.player_profiles
  SET
    avatar_id = p_avatar_id,
    title_key = p_title_key,
    frame_key = p_frame_key
  WHERE id = v_user_id;

  RETURN jsonb_build_object(
    'success', true,
    'avatar_id', p_avatar_id,
    'title_key', p_title_key,
    'frame_key', p_frame_key
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.upgrade_executive_gear(
  p_slot text,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_existing_response jsonb;
  v_profile public.player_profiles%ROWTYPE;
  v_gear public.player_gear%ROWTYPE;
  v_current_stats record;
  v_next_stats record;
  v_cost int;
  v_new_level int;
  v_new_power int;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'idempotency_key is required';
  END IF;

  SELECT m.response
  INTO v_existing_response
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key
    AND m.user_id = v_user_id;

  IF FOUND THEN
    RETURN v_existing_response;
  END IF;

  SELECT *
  INTO v_profile
  FROM public.player_profiles
  WHERE id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  SELECT *
  INTO v_gear
  FROM public.player_gear
  WHERE user_id = v_user_id
    AND slot = p_slot
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Gear slot not initialized: %', p_slot;
  END IF;

  IF v_gear.level >= 30 THEN
    RAISE EXCEPTION 'Gear slot already at max level 30';
  END IF;

  SELECT * INTO v_current_stats FROM public.compute_gear_stats(p_slot, v_gear.level);
  v_cost := v_current_stats.next_upgrade_cost;

  IF COALESCE(v_profile.cash, 0) < v_cost THEN
    RAISE EXCEPTION 'Insufficient cash balance';
  END IF;

  v_new_level := v_gear.level + 1;
  SELECT * INTO v_next_stats FROM public.compute_gear_stats(p_slot, v_new_level);

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id;

  UPDATE public.player_gear
  SET
    level = v_new_level,
    rarity = v_next_stats.rarity,
    build_speed_bonus_bps = v_next_stats.build_speed_bonus_bps,
    cost_reduction_bps = v_next_stats.cost_reduction_bps,
    profit_bonus_bps = v_next_stats.profit_bonus_bps,
    power_bonus = v_next_stats.power_bonus,
    updated_at = timezone('utc', now())
  WHERE id = v_gear.id;

  v_new_power := public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'slot', p_slot,
    'new_level', v_new_level,
    'rarity', v_next_stats.rarity,
    'cash_spent', v_cost,
    'power_score', v_new_power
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
    'upgrade_executive_gear',
    v_result
  );

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.toggle_gear_equipped(
  p_slot text,
  p_equipped boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_gear public.player_gear%ROWTYPE;
  v_new_power int;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM 1
  FROM public.player_profiles
  WHERE id = v_user_id
  FOR UPDATE;

  SELECT *
  INTO v_gear
  FROM public.player_gear
  WHERE user_id = v_user_id
    AND slot = p_slot
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Gear slot not found: %', p_slot;
  END IF;

  UPDATE public.player_gear
  SET
    is_equipped = p_equipped,
    updated_at = timezone('utc', now())
  WHERE id = v_gear.id;

  v_new_power := public.recalculate_player_power_score(v_user_id);

  RETURN jsonb_build_object(
    'success', true,
    'slot', p_slot,
    'is_equipped', p_equipped,
    'power_score', v_new_power
  );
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
        AND tablename = 'player_gear'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.player_gear;
    END IF;
  END IF;
END
$$;
