-- ============================================================================
-- Step 6.57: Alliance Resource Supply Convoys (إمداد موارد للحليف)
--  - Requires Parent HQ Lv.5+
--  - Same-alliance members only (sender != receiver)
--  - Max cargo per convoy = HQ Level * 100,000 total resources
--  - Daily cap = 10 convoys/day (UTC)
--  - Transfer tax = 15% (ally receives 85% upon arrival)
--  - Consumes 1 march slot while traveling (based on distance, 15s..600s)
--  - Auto-delivered atomically via resolve_due_supply_convoys() (+ 1-min cron)
-- ============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS public.alliance_supply_convoys (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  alliance_id uuid NOT NULL REFERENCES public.alliances(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES public.player_profiles(id) ON DELETE CASCADE,
  sender_name text NOT NULL DEFAULT 'قائد',
  receiver_id uuid NOT NULL REFERENCES public.player_profiles(id) ON DELETE CASCADE,
  receiver_name text NOT NULL DEFAULT 'حليف',
  origin_x integer NOT NULL,
  origin_y integer NOT NULL,
  target_x integer NOT NULL,
  target_y integer NOT NULL,
  sent_cash bigint NOT NULL DEFAULT 0 CHECK (sent_cash >= 0),
  sent_food bigint NOT NULL DEFAULT 0 CHECK (sent_food >= 0),
  sent_iron bigint NOT NULL DEFAULT 0 CHECK (sent_iron >= 0),
  sent_oil bigint NOT NULL DEFAULT 0 CHECK (sent_oil >= 0),
  delivered_cash bigint NOT NULL DEFAULT 0 CHECK (delivered_cash >= 0),
  delivered_food bigint NOT NULL DEFAULT 0 CHECK (delivered_food >= 0),
  delivered_iron bigint NOT NULL DEFAULT 0 CHECK (delivered_iron >= 0),
  delivered_oil bigint NOT NULL DEFAULT 0 CHECK (delivered_oil >= 0),
  tax_percent integer NOT NULL DEFAULT 15,
  departs_at timestamptz NOT NULL DEFAULT now(),
  arrives_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'marching' CHECK (status IN ('marching', 'delivered')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_supply_convoys_due
  ON public.alliance_supply_convoys (status, arrives_at);

CREATE INDEX IF NOT EXISTS idx_supply_convoys_sender_day
  ON public.alliance_supply_convoys (sender_id, created_at DESC);

ALTER TABLE public.alliance_supply_convoys ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'alliance_supply_convoys'
      AND policyname = 'supply_convoys_read_own'
  ) THEN
    CREATE POLICY supply_convoys_read_own
      ON public.alliance_supply_convoys
      FOR SELECT
      TO authenticated
      USING (sender_id = auth.uid() OR receiver_id = auth.uid());
  END IF;
END $$;

-- 1. Atomic Delivery Resolver (safe to call from cron or any client RPC)
CREATE OR REPLACE FUNCTION public.resolve_due_supply_convoys()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_convoy record;
  v_count integer := 0;
BEGIN
  FOR v_convoy IN
    SELECT *
      FROM public.alliance_supply_convoys
     WHERE status = 'marching'
       AND arrives_at <= now()
     FOR UPDATE SKIP LOCKED
  LOOP
    UPDATE public.player_profiles
       SET cash = COALESCE(cash, 0) + v_convoy.delivered_cash,
           food = COALESCE(food, 0) + v_convoy.delivered_food,
           iron = COALESCE(iron, 0) + v_convoy.delivered_iron,
           oil  = COALESCE(oil, 0)  + v_convoy.delivered_oil,
           updated_at = now()
     WHERE id = v_convoy.receiver_id;

    UPDATE public.alliance_supply_convoys
       SET status = 'delivered'
     WHERE id = v_convoy.id;

    v_count := v_count + 1;
  END LOOP;

  RETURN v_count;
END;
$$;

-- 2. Get Supply Quota & Travel Preview for Target Ally
CREATE OR REPLACE FUNCTION public.get_ally_supply_status(
  p_target_x integer,
  p_target_y integer
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_sender record;
  v_receiver record;
  v_today_start timestamptz := date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  v_daily_used integer := 0;
  v_active_convoys jsonb;
  v_dist numeric;
  v_travel_secs integer;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  PERFORM public.resolve_due_supply_convoys();

  SELECT id, COALESCE(display_name, username, 'قائد') AS dname,
         COALESCE(hq_level, 1) AS hq_level, alliance_id,
         COALESCE(map_x, 0) AS map_x, COALESCE(map_y, 0) AS map_y,
         COALESCE(cash, 0) AS cash, COALESCE(food, 0) AS food,
         COALESCE(iron, 0) AS iron, COALESCE(oil, 0) AS oil
    INTO v_sender
    FROM public.player_profiles
   WHERE id = v_uid
   LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ملف اللاعب غير موجود.';
  END IF;

  SELECT id, COALESCE(display_name, username, 'حليف') AS dname, alliance_id
    INTO v_receiver
    FROM public.player_profiles
   WHERE map_x = p_target_x AND map_y = p_target_y
   LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'لم يتم العثور على مدينة الحليف في هذه الإحداثيات.';
  END IF;

  IF v_sender.alliance_id IS NULL OR v_sender.alliance_id IS DISTINCT FROM v_receiver.alliance_id THEN
    RAISE EXCEPTION 'يمكن إرسال الموارد لأعضاء نفس التحالف فقط.';
  END IF;

  SELECT COUNT(*)::int
    INTO v_daily_used
    FROM public.alliance_supply_convoys
   WHERE sender_id = v_uid
     AND created_at >= v_today_start;

  v_dist := sqrt(power(p_target_x - v_sender.map_x, 2) + power(p_target_y - v_sender.map_y, 2));
  v_travel_secs := LEAST(600, GREATEST(15, ROUND(v_dist * 3.0)::int));

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', c.id,
      'receiver_name', c.receiver_name,
      'delivered_cash', c.delivered_cash,
      'delivered_food', c.delivered_food,
      'delivered_iron', c.delivered_iron,
      'delivered_oil', c.delivered_oil,
      'arrives_at', c.arrives_at
    ) ORDER BY c.arrives_at ASC
  ), '[]'::jsonb)
  INTO v_active_convoys
  FROM public.alliance_supply_convoys c
  WHERE c.sender_id = v_uid
    AND c.status = 'marching';

  RETURN jsonb_build_object(
    'hq_level', v_sender.hq_level,
    'min_hq_level', 5,
    'max_per_convoy', v_sender.hq_level * 100000,
    'daily_used', v_daily_used,
    'daily_max', 10,
    'tax_percent', 15,
    'travel_seconds', v_travel_secs,
    'receiver_id', v_receiver.id,
    'receiver_name', v_receiver.dname,
    'sender_cash', v_sender.cash,
    'sender_food', v_sender.food,
    'sender_iron', v_sender.iron,
    'sender_oil', v_sender.oil,
    'active_convoys', v_active_convoys
  );
END;
$$;

-- 3. Dispatch Resource Supply Convoy RPC
CREATE OR REPLACE FUNCTION public.dispatch_ally_resource_supply(
  p_target_x integer,
  p_target_y integer,
  p_cash bigint DEFAULT 0,
  p_food bigint DEFAULT 0,
  p_iron bigint DEFAULT 0,
  p_oil bigint DEFAULT 0
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_sender record;
  v_receiver record;
  v_today_start timestamptz := date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  v_daily_used integer := 0;
  v_total_sent bigint;
  v_max_cargo bigint;
  v_active_marches integer := 0;
  v_active_convoys integer := 0;
  v_max_marches integer := 3;
  v_dist numeric;
  v_travel_secs integer;
  v_arrives_at timestamptz;
  v_del_cash bigint;
  v_del_food bigint;
  v_del_iron bigint;
  v_del_oil bigint;
  v_convoy_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً.';
  END IF;

  PERFORM public.resolve_due_supply_convoys();

  IF COALESCE(p_cash, 0) < 0 OR COALESCE(p_food, 0) < 0 OR COALESCE(p_iron, 0) < 0 OR COALESCE(p_oil, 0) < 0 THEN
    RAISE EXCEPTION 'الكميات يجب أن تكون موجبة.';
  END IF;

  v_total_sent := COALESCE(p_cash, 0) + COALESCE(p_food, 0) + COALESCE(p_iron, 0) + COALESCE(p_oil, 0);
  IF v_total_sent <= 0 THEN
    RAISE EXCEPTION 'اختر كمية موارد لإرسالها أولاً.';
  END IF;

  SELECT id, COALESCE(display_name, username, 'قائد') AS dname,
         COALESCE(hq_level, 1) AS hq_level, alliance_id,
         COALESCE(map_x, 0) AS map_x, COALESCE(map_y, 0) AS map_y,
         COALESCE(cash, 0) AS cash, COALESCE(food, 0) AS food,
         COALESCE(iron, 0) AS iron, COALESCE(oil, 0) AS oil
    INTO v_sender
    FROM public.player_profiles
   WHERE id = v_uid
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ملف اللاعب غير موجود.';
  END IF;

  IF v_sender.hq_level < 5 THEN
    RAISE EXCEPTION 'يجب أن يكون مستوى الشركة الأم Lv.5 على الأقل لإرسال موارد للحلفاء.';
  END IF;

  SELECT id, COALESCE(display_name, username, 'حليف') AS dname, alliance_id
    INTO v_receiver
    FROM public.player_profiles
   WHERE map_x = p_target_x AND map_y = p_target_y
   LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'لم يتم العثور على مدينة الحليف.';
  END IF;

  IF v_receiver.id = v_uid THEN
    RAISE EXCEPTION 'لا يمكنك إرسال قافلة موارد إلى مدينتك.';
  END IF;

  IF v_sender.alliance_id IS NULL OR v_sender.alliance_id IS DISTINCT FROM v_receiver.alliance_id THEN
    RAISE EXCEPTION 'يمكن إرسال الموارد لأعضاء نفس التحالف فقط.';
  END IF;

  v_max_cargo := v_sender.hq_level * 100000;
  IF v_total_sent > v_max_cargo THEN
    RAISE EXCEPTION 'تجاوزت الحد الأقصى لحمولة القافلة الواحدة (% مورد).', v_max_cargo;
  END IF;

  SELECT COUNT(*)::int
    INTO v_daily_used
    FROM public.alliance_supply_convoys
   WHERE sender_id = v_uid
     AND created_at >= v_today_start;

  IF v_daily_used >= 10 THEN
    RAISE EXCEPTION 'وصلت للحد الأقصى اليومي لقوافل الإمداد (10/10). عد غداً!';
  END IF;

  -- Check march slot capacity (consumes 1 march slot while traveling)
  v_max_marches := CASE
    WHEN v_sender.hq_level >= 22 THEN 5
    WHEN v_sender.hq_level >= 15 THEN 4
    WHEN v_sender.hq_level >= 8  THEN 3
    ELSE 2
  END;

  SELECT COUNT(*)::int INTO v_active_marches
    FROM public.world_marches
   WHERE owner_user_id = v_uid
     AND status IN ('marching', 'gathering', 'camping', 'returning');

  SELECT COUNT(*)::int INTO v_active_convoys
    FROM public.alliance_supply_convoys
   WHERE sender_id = v_uid
     AND status = 'marching';

  IF (v_active_marches + v_active_convoys) >= v_max_marches THEN
    RAISE EXCEPTION 'لا توجد خانة مسير فارغة حالياً (% / %). انتظر عودة إحدى حملاتك.', (v_active_marches + v_active_convoys), v_max_marches;
  END IF;

  -- Check balances
  IF v_sender.cash < COALESCE(p_cash, 0) THEN RAISE EXCEPTION 'رصيد الكاش غير كافٍ.'; END IF;
  IF v_sender.food < COALESCE(p_food, 0) THEN RAISE EXCEPTION 'رصيد الغذاء غير كافٍ.'; END IF;
  IF v_sender.iron < COALESCE(p_iron, 0) THEN RAISE EXCEPTION 'رصيد الحديد غير كافٍ.'; END IF;
  IF v_sender.oil  < COALESCE(p_oil, 0)  THEN RAISE EXCEPTION 'رصيد البترول غير كافٍ.'; END IF;

  -- Deduct from sender
  UPDATE public.player_profiles
     SET cash = cash - COALESCE(p_cash, 0),
         food = food - COALESCE(p_food, 0),
         iron = iron - COALESCE(p_iron, 0),
         oil  = oil  - COALESCE(p_oil, 0),
         updated_at = now()
   WHERE id = v_uid;

  -- Compute 15% tax (ally gets 85%)
  v_del_cash := FLOOR(COALESCE(p_cash, 0) * 0.85)::bigint;
  v_del_food := FLOOR(COALESCE(p_food, 0) * 0.85)::bigint;
  v_del_iron := FLOOR(COALESCE(p_iron, 0) * 0.85)::bigint;
  v_del_oil  := FLOOR(COALESCE(p_oil, 0)  * 0.85)::bigint;

  v_dist := sqrt(power(p_target_x - v_sender.map_x, 2) + power(p_target_y - v_sender.map_y, 2));
  v_travel_secs := LEAST(600, GREATEST(15, ROUND(v_dist * 3.0)::int));
  v_arrives_at := now() + make_interval(secs => v_travel_secs);

  INSERT INTO public.alliance_supply_convoys (
    alliance_id, sender_id, sender_name, receiver_id, receiver_name,
    origin_x, origin_y, target_x, target_y,
    sent_cash, sent_food, sent_iron, sent_oil,
    delivered_cash, delivered_food, delivered_iron, delivered_oil,
    tax_percent, departs_at, arrives_at, status
  ) VALUES (
    v_sender.alliance_id, v_uid, v_sender.dname, v_receiver.id, v_receiver.dname,
    v_sender.map_x, v_sender.map_y, p_target_x, p_target_y,
    COALESCE(p_cash, 0), COALESCE(p_food, 0), COALESCE(p_iron, 0), COALESCE(p_oil, 0),
    v_del_cash, v_del_food, v_del_iron, v_del_oil,
    15, now(), v_arrives_at, 'marching'
  )
  RETURNING id INTO v_convoy_id;

  RETURN jsonb_build_object(
    'success', true,
    'convoy_id', v_convoy_id,
    'receiver_name', v_receiver.dname,
    'travel_seconds', v_travel_secs,
    'arrives_at', v_arrives_at,
    'delivered_cash', v_del_cash,
    'delivered_food', v_del_food,
    'delivered_iron', v_del_iron,
    'delivered_oil', v_del_oil,
    'daily_used', v_daily_used + 1,
    'daily_max', 10
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.resolve_due_supply_convoys() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_ally_supply_status(integer, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.dispatch_ally_resource_supply(integer, integer, bigint, bigint, bigint, bigint) TO authenticated;

COMMIT;
