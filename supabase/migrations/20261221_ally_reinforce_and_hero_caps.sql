-- ============================================================================
-- KOM: Ally Defensive Reinforcements & HQ-Scaled Hero Capacity Caps (20/40/60/80)
-- ============================================================================
-- HQ Lv 1–5   -> 20 Heroes max (both Ally Reinforcements & Outgoing Rallies)
-- HQ Lv 6–15  -> 40 Heroes max
-- HQ Lv 16–25 -> 60 Heroes max
-- HQ Lv 26–30 -> 80 Heroes max
-- ============================================================================

-- 1. Helper: HQ-based max ally hero capacity
CREATE OR REPLACE FUNCTION public.max_ally_hero_cap(p_hq_level int)
RETURNS int
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
  IF COALESCE(p_hq_level, 1) <= 5 THEN
    RETURN 20;
  ELSIF p_hq_level <= 15 THEN
    RETURN 40;
  ELSIF p_hq_level <= 25 THEN
    RETURN 60;
  ELSE
    RETURN 80;
  END IF;
END;
$$;

-- 2. Allow 'reinforce' in world_marches.march_type
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'world_marches_march_type_check'
  ) THEN
    ALTER TABLE public.world_marches DROP CONSTRAINT world_marches_march_type_check;
  END IF;
  ALTER TABLE public.world_marches
    ADD CONSTRAINT world_marches_march_type_check
    CHECK (march_type IN ('spy', 'attack', 'gather', 'rally', 'camp', 'reinforce'));
END $$;

-- 3. Ally Garrisons Table (defending ally heroes & troops stationed in teammate's HQ)
CREATE TABLE IF NOT EXISTS public.ally_garrisons (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  target_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  alliance_id uuid,
  march_id uuid,
  hero_keys text[] NOT NULL DEFAULT ARRAY[]::text[],
  units jsonb NOT NULL DEFAULT '[]'::jsonb,
  status text NOT NULL DEFAULT 'stationed' CHECK (status IN ('stationed', 'recalled', 'returned')),
  stationed_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_ally_garrisons_one_per_pair
  ON public.ally_garrisons (sender_user_id, target_user_id)
  WHERE status = 'stationed';

CREATE INDEX IF NOT EXISTS idx_ally_garrisons_target_active
  ON public.ally_garrisons (target_user_id)
  WHERE status = 'stationed';

ALTER TABLE public.ally_garrisons ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "ally_garrisons_read_own_or_target" ON public.ally_garrisons;
CREATE POLICY "ally_garrisons_read_own_or_target"
  ON public.ally_garrisons
  FOR SELECT
  TO authenticated
  USING (sender_user_id = auth.uid() OR target_user_id = auth.uid());

-- 4. RPC: Check ally HQ reinforcement hero capacity (returns current, max, remaining)
CREATE OR REPLACE FUNCTION public.get_ally_reinforce_capacity(p_target_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_hq_level int := 1;
  v_max_heroes int := 20;
  v_current_heroes int := 0;
BEGIN
  SELECT COALESCE(hq_level, 1)
    INTO v_hq_level
    FROM public.profiles
   WHERE id = p_target_user_id;

  v_max_heroes := public.max_ally_hero_cap(v_hq_level);

  SELECT COALESCE(SUM(cardinality(hero_keys)), 0)
    INTO v_current_heroes
    FROM public.ally_garrisons
   WHERE target_user_id = p_target_user_id
     AND status = 'stationed';

  RETURN jsonb_build_object(
    'target_user_id', p_target_user_id,
    'hq_level', v_hq_level,
    'current_heroes', v_current_heroes,
    'max_heroes', v_max_heroes,
    'remaining_heroes', GREATEST(0, v_max_heroes - v_current_heroes)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_ally_reinforce_capacity(uuid) TO authenticated;

-- 5. RPC: Recall ally reinforcement (callable by sender OR target host; also auto-called on shield/defeat)
CREATE OR REPLACE FUNCTION public.recall_ally_reinforcement(
  p_target_user_id uuid,
  p_sender_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caller uuid := auth.uid();
  v_sender uuid := COALESCE(p_sender_user_id, v_caller);
  v_recalled_count int := 0;
BEGIN
  IF v_caller IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  IF v_caller <> v_sender AND v_caller <> p_target_user_id THEN
    RAISE EXCEPTION 'Only the sender or the defended city host can recall reinforcements';
  END IF;

  UPDATE public.ally_garrisons
     SET status = 'recalled',
         updated_at = now()
   WHERE target_user_id = p_target_user_id
     AND (p_sender_user_id IS NULL OR sender_user_id = v_sender)
     AND status = 'stationed';

  GET DIAGNOSTICS v_recalled_count = ROW_COUNT;

  RETURN jsonb_build_object(
    'ok', true,
    'recalled_count', v_recalled_count
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.recall_ally_reinforcement(uuid, uuid) TO authenticated;
