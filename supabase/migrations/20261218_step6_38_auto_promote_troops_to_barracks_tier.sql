-- =============================================================================
-- KOM 2 - Step 6.38: Auto-Promote Troops to Highest Unlocked Barracks Tier
-- =============================================================================
-- Ensures every commander's troops of each class (infantry, snipers,
-- war_machines, cargo) are ALWAYS automatically promoted for FREE to the
-- highest tier unlocked by that class's Barracks level (T1..T10):
--   - Tier unlock curve: required_barracks_level = 1 + (tier - 1) * 3
--     (Lv.1=T1, Lv.4=T2, Lv.7=T3, ..., Lv.28+=T10)
--   - Promotes ready_count, sheltered_count, and wounded_count automatically
--     whenever a barracks upgrades, AND when any lower-tier march returns home.
--   - Backfills all existing players immediately and recalculates power_score.
-- =============================================================================

CREATE OR REPLACE FUNCTION public.compute_barracks_max_tier(p_barracks_level int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT LEAST(10, GREATEST(1, 1 + FLOOR(GREATEST(0, COALESCE(p_barracks_level, 1) - 1) / 3.0)::int));
$$;

CREATE OR REPLACE FUNCTION public.barracks_key_to_unit_type(p_building_key text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE lower(trim(COALESCE(p_building_key, '')))
    WHEN 'infantry_barracks' THEN 'infantry'
    WHEN 'guards_barracks' THEN 'infantry'
    WHEN 'snipers_barracks' THEN 'snipers'
    WHEN 'hackers_barracks' THEN 'snipers'
    WHEN 'war_machines_barracks' THEN 'war_machines'
    WHEN 'media_barracks' THEN 'war_machines'
    WHEN 'cargo_barracks' THEN 'cargo'
    ELSE NULL
  END;
$$;

CREATE OR REPLACE FUNCTION public.promote_player_class_troops(
  p_user_id uuid,
  p_unit_type text,
  p_target_tier int
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_type text := lower(trim(COALESCE(p_unit_type, '')));
  v_tier int := LEAST(10, GREATEST(1, COALESCE(p_target_tier, 1)));
  v_ready bigint := 0;
  v_sheltered bigint := 0;
  v_wounded bigint := 0;
  v_total_moved bigint := 0;
  v_now timestamptz := timezone('utc', now());
BEGIN
  IF p_user_id IS NULL OR v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') OR v_tier <= 1 THEN
    RETURN 0;
  END IF;

  IF to_regclass('public.player_units') IS NULL THEN
    RETURN 0;
  END IF;

  SELECT
    COALESCE(SUM(u.ready_count), 0)::bigint,
    COALESCE(SUM(u.sheltered_count), 0)::bigint,
    COALESCE(SUM(u.wounded_count), 0)::bigint
  INTO v_ready, v_sheltered, v_wounded
  FROM public.player_units u
  WHERE u.user_id = p_user_id
    AND u.unit_type = v_clean_type
    AND u.tier < v_tier;

  v_total_moved := v_ready + v_sheltered + v_wounded;
  IF v_total_moved <= 0 THEN
    RETURN 0;
  END IF;

  INSERT INTO public.player_units (
    user_id, unit_type, tier, ready_count, sheltered_count, wounded_count, updated_at
  )
  VALUES (
    p_user_id, v_clean_type, v_tier, v_ready, v_sheltered, v_wounded, v_now
  )
  ON CONFLICT (user_id, unit_type, tier) DO UPDATE
  SET ready_count = public.player_units.ready_count + EXCLUDED.ready_count,
      sheltered_count = public.player_units.sheltered_count + EXCLUDED.sheltered_count,
      wounded_count = public.player_units.wounded_count + EXCLUDED.wounded_count,
      updated_at = v_now;

  UPDATE public.player_units
  SET ready_count = 0,
      sheltered_count = 0,
      wounded_count = 0,
      updated_at = v_now
  WHERE user_id = p_user_id
    AND unit_type = v_clean_type
    AND tier < v_tier;

  DELETE FROM public.player_units
  WHERE user_id = p_user_id
    AND unit_type = v_clean_type
    AND tier < v_tier
    AND ready_count = 0
    AND sheltered_count = 0
    AND wounded_count = 0
    AND COALESCE(marching_count, 0) = 0
    AND COALESCE(training_count, 0) = 0
    AND COALESCE(healing_count, 0) = 0;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    PERFORM public.recalculate_player_power_score(p_user_id);
  END IF;

  RETURN v_total_moved;
END;
$$;

REVOKE ALL ON FUNCTION public.promote_player_class_troops(uuid, text, int) FROM PUBLIC, anon, authenticated;

-- Trigger 1: Auto-promote troops whenever a Barracks is built or upgraded
CREATE OR REPLACE FUNCTION public._trg_barracks_auto_promote_troops()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_unit_type text;
  v_max_tier int;
BEGIN
  v_unit_type := public.barracks_key_to_unit_type(NEW.building_key);
  IF v_unit_type IS NULL THEN
    RETURN NEW;
  END IF;

  v_max_tier := public.compute_barracks_max_tier(NEW.level);
  IF v_max_tier > 1 THEN
    PERFORM public.promote_player_class_troops(NEW.user_id, v_unit_type, v_max_tier);
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_player_buildings_auto_promote_troops ON public.player_buildings;
CREATE TRIGGER trg_player_buildings_auto_promote_troops
AFTER INSERT OR UPDATE OF level ON public.player_buildings
FOR EACH ROW
EXECUTE FUNCTION public._trg_barracks_auto_promote_troops();

-- Trigger 2: Auto-promote lower-tier troops if a legacy march returns or finishes training
CREATE OR REPLACE FUNCTION public._trg_units_auto_promote_on_return()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_barracks_lvl int := 1;
  v_max_tier int := 1;
BEGIN
  IF pg_trigger_depth() > 1 THEN
    RETURN NEW;
  END IF;

  IF COALESCE(NEW.ready_count, 0) <= 0
     AND COALESCE(NEW.sheltered_count, 0) <= 0
     AND COALESCE(NEW.wounded_count, 0) <= 0 THEN
    RETURN NEW;
  END IF;

  SELECT COALESCE(MAX(b.level), 1)::int
  INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = NEW.user_id
    AND public.barracks_key_to_unit_type(b.building_key) = NEW.unit_type;

  v_max_tier := public.compute_barracks_max_tier(v_barracks_lvl);
  IF NEW.tier < v_max_tier THEN
    PERFORM public.promote_player_class_troops(NEW.user_id, NEW.unit_type, v_max_tier);
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_player_units_auto_promote_on_return ON public.player_units;
CREATE TRIGGER trg_player_units_auto_promote_on_return
AFTER INSERT OR UPDATE OF ready_count, sheltered_count, wounded_count ON public.player_units
FOR EACH ROW
EXECUTE FUNCTION public._trg_units_auto_promote_on_return();

-- One-time backfill: promote ALL existing players' lower-tier troops to their highest unlocked barracks tier
DO $$
DECLARE
  v_rec record;
  v_unit_type text;
  v_max_tier int;
BEGIN
  FOR v_rec IN
    SELECT b.user_id, b.building_key, MAX(b.level)::int AS lvl
    FROM public.player_buildings b
    WHERE public.barracks_key_to_unit_type(b.building_key) IS NOT NULL
    GROUP BY b.user_id, b.building_key
  LOOP
    v_unit_type := public.barracks_key_to_unit_type(v_rec.building_key);
    v_max_tier := public.compute_barracks_max_tier(v_rec.lvl);
    IF v_max_tier > 1 THEN
      PERFORM public.promote_player_class_troops(v_rec.user_id, v_unit_type, v_max_tier);
    END IF;
  END LOOP;
END;
$$;
