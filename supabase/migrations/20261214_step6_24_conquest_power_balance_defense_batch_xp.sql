-- =============================================================================
-- KOM 2 — Step 6.24: Royal Capital & 4 Regional Cities Weekly Conquest Event,
-- Conquerors Exponential Building & Research Power + Tiered Durations,
-- Hospital-First PvP Defense, Military Batch Training Research (+350/lv),
-- and Bulk Hero XP Book Usage (up to 999)
-- =============================================================================

-- 1. Register Military Batch Training Research Node (mil_batch_training)
INSERT INTO public.science_research_catalog (
  tech_key, branch_key, row_index, col_index,
  name_ar, name_en, description_ar, description_en,
  max_level, required_center_level, prereq_tech_key, prereq_min_level,
  base_cost_cash, base_duration_secs, bonus_bps_per_level, power_per_level,
  target_unit_type, sort_order
)
VALUES (
  'mil_batch_training', 'military', 2, 3,
  'توسعة دفعات التجنيد', 'Mass Conscription',
  'يزيد الحد الأقصى لعدد الجنود في دفعة التجنيد الواحدة +350 جندي لكل مستوى (+3,500 عند المستوى 10).',
  'Increases max troops trainable per batch by +350 per level (+3,500 at Lv.10).',
  10, 4, 'mil_infantry_attack', 1,
  18000, 360, 350, 320,
  NULL, 28
)
ON CONFLICT (tech_key) DO UPDATE SET
  branch_key = EXCLUDED.branch_key,
  row_index = EXCLUDED.row_index,
  col_index = EXCLUDED.col_index,
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  description_ar = EXCLUDED.description_ar,
  description_en = EXCLUDED.description_en,
  max_level = EXCLUDED.max_level,
  required_center_level = EXCLUDED.required_center_level,
  prereq_tech_key = EXCLUDED.prereq_tech_key,
  prereq_min_level = EXCLUDED.prereq_min_level,
  base_cost_cash = EXCLUDED.base_cost_cash,
  base_duration_secs = EXCLUDED.base_duration_secs,
  bonus_bps_per_level = EXCLUDED.bonus_bps_per_level,
  power_per_level = EXCLUDED.power_per_level,
  sort_order = EXCLUDED.sort_order;

-- 2. Conquerors Exponential Building Power Curve (HQ Lv.30 = 1,819,830, Research Center Lv.30 = 2,092,805)
CREATE OR REPLACE FUNCTION public.compute_building_power(
  p_building_key text,
  p_level int
)
RETURNS bigint
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_lvl int := GREATEST(0, LEAST(30, COALESCE(p_level, 0)));
  v_clean text := lower(trim(COALESCE(p_building_key, '')));
  v_hq_table bigint[] := ARRAY[
    200, 520, 1050, 1850, 3100,
    4950, 7600, 11400, 16800, 24200,
    33800, 46200, 61900, 81500, 105800,
    135600, 158000, 180000, 198000, 212000,
    225840, 290130, 366810, 455880, 565880,
    696810, 848670, 1021460, 1255180, 1819830
  ];
  v_res_table bigint[] := ARRAY[
    230, 600, 1210, 2130, 3560,
    5700, 8750, 13100, 19300, 27800,
    38900, 53100, 71200, 93700, 121700,
    155900, 181700, 207000, 227700, 243800,
    259720, 333650, 421835, 524265, 650765,
    801335, 975975, 1174680, 1443460, 2092805
  ];
  v_base bigint;
BEGIN
  IF v_lvl <= 0 THEN
    RETURN 0;
  END IF;

  IF v_clean = 'research_center' THEN
    RETURN v_res_table[v_lvl];
  END IF;

  v_base := v_hq_table[v_lvl];

  IF v_clean = 'parent_hq' THEN
    RETURN v_base;
  ELSIF v_clean IN (
    'infantry_barracks', 'snipers_barracks', 'war_machines_barracks', 'cargo_barracks',
    'hospital', 'corporate_bank', 'gear_workshop', 'alliance_hq'
  ) THEN
    RETURN ROUND(v_base::numeric * 0.75)::bigint;
  ELSE
    RETURN ROUND(v_base::numeric * 0.55)::bigint;
  END IF;
END;
$$;

-- 3. Update recalculate_player_power_score to use Conquerors Exponential Building & Research Power
CREATE OR REPLACE FUNCTION public.recalculate_player_power_score(p_user_id uuid)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_gear_power bigint := 0;
  v_building_power bigint := 0;
  v_troop_power bigint := 0;
  v_farm_power bigint := 0;
  v_trade_power bigint := 0;
  v_airport_power bigint := 0;
  v_space_power bigint := 0;
  v_science_tree_power bigint := 0;
  v_heroes_power bigint := 0;
  v_total_power bigint := 0;
BEGIN
  IF to_regprocedure('public.get_player_gear_bonuses(uuid)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(total_gear_power, 0)::bigint INTO v_gear_power
      FROM public.get_player_gear_bonuses(p_user_id);
    EXCEPTION WHEN OTHERS THEN
      v_gear_power := 0;
    END;
  END IF;

  SELECT COALESCE(SUM(public.compute_building_power(b.building_key, b.level)), 0)::bigint
  INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = p_user_id;

  IF to_regclass('public.player_units') IS NOT NULL
     AND to_regprocedure('public.compute_unit_tier_stats(text,int)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(
        SUM((u.ready_count + u.sheltered_count + u.marching_count)::bigint * st.power::bigint),
        0
      )::bigint
      INTO v_troop_power
      FROM public.player_units u
      CROSS JOIN LATERAL public.compute_unit_tier_stats(u.unit_type, u.tier) st
      WHERE u.user_id = p_user_id;
    EXCEPTION WHEN OTHERS THEN
      v_troop_power := 0;
    END;
  END IF;

  IF to_regclass('public.player_farms') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN f.license_active THEN
        f.reputation
        + ((f.land_level - 1) * 2500)
        + ((f.irrigation_level - 1) * 2000)
        + ((f.fertilizer_level - 1) * 2000)
        + ((f.silo_level - 1) * 2000)
        + (f.workers_count * 1200)
        + (f.cows_count * 800)
        + (f.hens_count * 500)
      ELSE 0 END,
      0
    )::bigint
    INTO v_farm_power
    FROM public.player_farms f
    WHERE f.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_trade_companies') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN c.license_active THEN
        c.trade_reputation + ((c.warehouse_capacity - 10) * 300)
      ELSE 0 END,
      0
    )::bigint
    INTO v_trade_power
    FROM public.player_trade_companies c
    WHERE c.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_airports') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN a.license_active THEN
        a.aviation_xp
        + ((a.runway_level - 1) * 3500)
        + ((a.terminal_level - 1) * 3000)
        + ((a.hangar_level - 1) * 3000)
        + (a.duty_free_level * 2500)
      ELSE 0 END,
      0
    )::bigint
    INTO v_airport_power
    FROM public.player_airports a
    WHERE a.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_space_agencies') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN sp.license_active THEN
        sp.space_reputation
        + ((sp.launch_pad_level - 1) * 4500)
        + ((sp.control_center_level - 1) * 4000)
      ELSE 0 END,
      0
    )::bigint
    INTO v_space_power
    FROM public.player_space_agencies sp
    WHERE sp.user_id = p_user_id;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(NULLIF(public.get_player_research_bonuses(p_user_id)->>'research_power', '')::bigint, 0)
      INTO v_science_tree_power;
    EXCEPTION WHEN OTHERS THEN
      v_science_tree_power := 0;
    END;
  END IF;

  IF to_regclass('public.player_heroes') IS NOT NULL THEN
    SELECT COALESCE(
      SUM(CASE WHEN h.is_unlocked THEN (h.level::bigint * 4500) + (h.stars::bigint * 12000) ELSE 0 END),
      0
    )::bigint
    INTO v_heroes_power
    FROM public.player_heroes h
    WHERE h.user_id = p_user_id;
  END IF;

  v_total_power := GREATEST(
    1000,
    v_gear_power + v_building_power + v_troop_power + v_farm_power
    + v_trade_power + v_airport_power + v_space_power
    + v_science_tree_power + v_heroes_power
  );

  UPDATE public.player_profiles
  SET power_score = v_total_power,
      updated_at = timezone('utc', now())
  WHERE id = p_user_id OR user_id = p_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET owner_power = v_total_power
    WHERE owner_user_id = p_user_id AND tile_type = 'player_hq';
  END IF;

  RETURN v_total_power;
END;
$$;

-- 4. Royal Capital & 4 Regional Cities Weekly Conquest Event Schema & RPCs
CREATE TABLE IF NOT EXISTS public.conquest_sites (
  site_key text PRIMARY KEY,
  tile_x int NOT NULL,
  tile_y int NOT NULL,
  tile_type text NOT NULL CHECK (tile_type IN ('global_exchange', 'regional_city')),
  name_ar text NOT NULL,
  name_en text NOT NULL,
  buff_ar text NOT NULL,
  buff_en text NOT NULL,
  status text NOT NULL DEFAULT 'peace' CHECK (status IN ('peace', 'war')),
  cycle_id bigint NOT NULL DEFAULT 1,
  war_starts_at timestamptz NOT NULL DEFAULT (timezone('utc', now()) + interval '1 day'),
  war_ends_at timestamptz NOT NULL DEFAULT (timezone('utc', now()) + interval '1 day 6 hours'),
  hold_required_secs int NOT NULL DEFAULT 3600,
  occupying_alliance_id uuid,
  occupying_alliance_tag text,
  occupying_alliance_name text,
  occupying_leader_id uuid,
  occupying_leader_name text,
  occupied_since timestamptz,
  garrison_units jsonb NOT NULL DEFAULT '[]'::jsonb,
  ruler_alliance_id uuid,
  ruler_alliance_tag text,
  ruler_alliance_name text,
  ruler_user_id uuid,
  ruler_name text,
  ruled_since timestamptz,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE TABLE IF NOT EXISTS public.conquest_hold_progress (
  site_key text NOT NULL REFERENCES public.conquest_sites(site_key) ON DELETE CASCADE,
  cycle_id bigint NOT NULL,
  alliance_id uuid NOT NULL,
  alliance_tag text NOT NULL DEFAULT '',
  alliance_name text NOT NULL DEFAULT '',
  leader_user_id uuid,
  leader_name text NOT NULL DEFAULT '',
  accumulated_secs int NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  PRIMARY KEY (site_key, cycle_id, alliance_id)
);

ALTER TABLE public.conquest_sites ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conquest_hold_progress ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "conquest_sites_read_all" ON public.conquest_sites;
CREATE POLICY "conquest_sites_read_all" ON public.conquest_sites
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "conquest_hold_progress_read_all" ON public.conquest_hold_progress;
CREATE POLICY "conquest_hold_progress_read_all" ON public.conquest_hold_progress
  FOR SELECT TO authenticated USING (true);

INSERT INTO public.conquest_sites (
  site_key, tile_x, tile_y, tile_type, name_ar, name_en, buff_ar, buff_en,
  status, war_starts_at, war_ends_at, hold_required_secs
)
VALUES
  (
    'royal_capital', 100, 100, 'global_exchange',
    'العاصمة الملكية', 'Royal Capital',
    'حكم السيرفر + تعيين الألقاب الملكية +15% هجوم ودفاع لجميع أعضاء التحالف',
    'Server Sovereignty + Royal Titles +15% Attack & Defense for Alliance',
    'peace',
    date_trunc('week', timezone('utc', now())) + interval '5 days 18 hours',
    date_trunc('week', timezone('utc', now())) + interval '6 days',
    3600
  ),
  (
    'city_north_econ', 50, 50, 'regional_city',
    'مدينة الشمال الاقتصادية', 'Northern Economic City',
    '+15% إنتاج الموارد وسرعة الجمع للتحالف',
    '+15% Alliance Resource Output & Gather Speed',
    'peace',
    date_trunc('week', timezone('utc', now())) + interval '5 days 18 hours',
    date_trunc('week', timezone('utc', now())) + interval '6 days',
    3600
  ),
  (
    'city_east_mil', 150, 50, 'regional_city',
    'مدينة الشرق العسكرية', 'Eastern Military City',
    '+10% هجوم جميع قوات التحالف',
    '+10% Alliance All Troops Attack',
    'peace',
    date_trunc('week', timezone('utc', now())) + interval '5 days 18 hours',
    date_trunc('week', timezone('utc', now())) + interval '6 days',
    3600
  ),
  (
    'city_west_def', 50, 150, 'regional_city',
    'مدينة الغرب الدفاعية', 'Western Fortress City',
    '+10% دفاع وحيوية قوات التحالف',
    '+10% Alliance Defense & Vitality',
    'peace',
    date_trunc('week', timezone('utc', now())) + interval '5 days 18 hours',
    date_trunc('week', timezone('utc', now())) + interval '6 days',
    3600
  ),
  (
    'city_south_log', 150, 150, 'regional_city',
    'مدينة الجنوب اللوجستية', 'Southern Logistics City',
    '+15% سرعة مسير وتدريب قوات التحالف',
    '+15% Alliance March & Training Speed',
    'peace',
    date_trunc('week', timezone('utc', now())) + interval '5 days 18 hours',
    date_trunc('week', timezone('utc', now())) + interval '6 days',
    3600
  )
ON CONFLICT (site_key) DO NOTHING;

CREATE OR REPLACE FUNCTION public._capture_conquest_site_locked(
  p_x int,
  p_y int,
  p_user_id uuid,
  p_owner_name text,
  p_units jsonb
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_site public.conquest_sites%ROWTYPE;
  v_alliance_id uuid;
  v_alliance_tag text := '';
  v_alliance_name text := '';
  v_prev_secs int := 0;
BEGIN
  SELECT * INTO v_site
  FROM public.conquest_sites
  WHERE tile_x = p_x AND tile_y = p_y
  FOR UPDATE;

  IF NOT FOUND OR v_site.status <> 'war' THEN
    RETURN;
  END IF;

  SELECT p.alliance_id INTO v_alliance_id
  FROM public.player_profiles p
  WHERE p.id = p_user_id OR p.user_id = p_user_id
  LIMIT 1;

  IF v_alliance_id IS NOT NULL AND to_regclass('public.alliances') IS NOT NULL THEN
    SELECT COALESCE(a.tag, ''), COALESCE(a.name, '')
    INTO v_alliance_tag, v_alliance_name
    FROM public.alliances a
    WHERE a.id = v_alliance_id
    LIMIT 1;
  END IF;

  IF v_site.occupying_alliance_id IS NOT NULL AND v_site.occupied_since IS NOT NULL THEN
    v_prev_secs := GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - v_site.occupied_since)))::int);
    INSERT INTO public.conquest_hold_progress (
      site_key, cycle_id, alliance_id, alliance_tag, alliance_name,
      leader_user_id, leader_name, accumulated_secs, updated_at
    )
    VALUES (
      v_site.site_key, v_site.cycle_id, v_site.occupying_alliance_id,
      COALESCE(v_site.occupying_alliance_tag, ''), COALESCE(v_site.occupying_alliance_name, ''),
      v_site.occupying_leader_id, COALESCE(v_site.occupying_leader_name, ''),
      v_prev_secs, v_now
    )
    ON CONFLICT (site_key, cycle_id, alliance_id) DO UPDATE
    SET accumulated_secs = public.conquest_hold_progress.accumulated_secs + EXCLUDED.accumulated_secs,
        updated_at = v_now;
  END IF;

  UPDATE public.conquest_sites
  SET occupying_alliance_id = COALESCE(v_alliance_id, p_user_id),
      occupying_alliance_tag = CASE WHEN v_alliance_tag <> '' THEN v_alliance_tag ELSE 'SOLO' END,
      occupying_alliance_name = CASE WHEN v_alliance_name <> '' THEN v_alliance_name ELSE COALESCE(p_owner_name, 'قائد') END,
      occupying_leader_id = p_user_id,
      occupying_leader_name = COALESCE(p_owner_name, 'قائد'),
      occupied_since = v_now,
      garrison_units = COALESCE(p_units, '[]'::jsonb),
      updated_at = v_now
  WHERE site_key = v_site.site_key;

  UPDATE public.world_map_tiles
  SET alliance_tag = CASE WHEN v_alliance_tag <> '' THEN v_alliance_tag ELSE NULL END,
      occupying_user_id = p_user_id,
      occupying_owner_name = COALESCE(p_owner_name, 'قائد'),
      updated_at = v_now
  WHERE x = p_x AND y = p_y;
END;
$$;

CREATE OR REPLACE FUNCTION public.resolve_conquest_cycles()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_site public.conquest_sites%ROWTYPE;
  v_hold_secs int := 0;
  v_winner record;
  v_next_start timestamptz;
BEGIN
  FOR v_site IN SELECT * FROM public.conquest_sites FOR UPDATE
  LOOP
    IF v_site.status = 'peace' AND v_now >= v_site.war_starts_at AND v_now < v_site.war_ends_at THEN
      UPDATE public.conquest_sites
      SET status = 'war',
          occupying_alliance_id = NULL,
          occupying_alliance_tag = NULL,
          occupying_alliance_name = NULL,
          occupying_leader_id = NULL,
          occupying_leader_name = NULL,
          occupied_since = NULL,
          garrison_units = '[]'::jsonb,
          updated_at = v_now
      WHERE site_key = v_site.site_key;

    ELSIF v_site.status = 'war' THEN
      v_hold_secs := CASE
        WHEN v_site.occupying_alliance_id IS NOT NULL AND v_site.occupied_since IS NOT NULL
        THEN GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - v_site.occupied_since)))::int)
        ELSE 0
      END;

      IF v_hold_secs >= v_site.hold_required_secs OR v_now >= v_site.war_ends_at THEN
        IF v_site.occupying_alliance_id IS NOT NULL AND v_hold_secs > 0 THEN
          INSERT INTO public.conquest_hold_progress (
            site_key, cycle_id, alliance_id, alliance_tag, alliance_name,
            leader_user_id, leader_name, accumulated_secs, updated_at
          )
          VALUES (
            v_site.site_key, v_site.cycle_id, v_site.occupying_alliance_id,
            COALESCE(v_site.occupying_alliance_tag, ''), COALESCE(v_site.occupying_alliance_name, ''),
            v_site.occupying_leader_id, COALESCE(v_site.occupying_leader_name, ''),
            v_hold_secs, v_now
          )
          ON CONFLICT (site_key, cycle_id, alliance_id) DO UPDATE
          SET accumulated_secs = public.conquest_hold_progress.accumulated_secs + EXCLUDED.accumulated_secs,
              updated_at = v_now;
        END IF;

        IF v_hold_secs >= v_site.hold_required_secs THEN
          v_next_start := v_now + interval '7 days';
          UPDATE public.conquest_sites
          SET status = 'peace',
              ruler_alliance_id = v_site.occupying_alliance_id,
              ruler_alliance_tag = v_site.occupying_alliance_tag,
              ruler_alliance_name = v_site.occupying_alliance_name,
              ruler_user_id = v_site.occupying_leader_id,
              ruler_name = v_site.occupying_leader_name,
              ruled_since = v_now,
              cycle_id = v_site.cycle_id + 1,
              war_starts_at = v_next_start,
              war_ends_at = v_next_start + interval '6 hours',
              updated_at = v_now
          WHERE site_key = v_site.site_key;
        ELSE
          SELECT * INTO v_winner
          FROM public.conquest_hold_progress p
          WHERE p.site_key = v_site.site_key AND p.cycle_id = v_site.cycle_id
          ORDER BY p.accumulated_secs DESC
          LIMIT 1;

          v_next_start := v_now + interval '7 days';
          UPDATE public.conquest_sites
          SET status = 'peace',
              ruler_alliance_id = COALESCE(v_winner.alliance_id, ruler_alliance_id),
              ruler_alliance_tag = COALESCE(NULLIF(v_winner.alliance_tag, ''), ruler_alliance_tag),
              ruler_alliance_name = COALESCE(NULLIF(v_winner.alliance_name, ''), ruler_alliance_name),
              ruler_user_id = COALESCE(v_winner.leader_user_id, ruler_user_id),
              ruler_name = COALESCE(NULLIF(v_winner.leader_name, ''), ruler_name),
              ruled_since = CASE WHEN v_winner.alliance_id IS NOT NULL THEN v_now ELSE ruled_since END,
              cycle_id = v_site.cycle_id + 1,
              war_starts_at = v_next_start,
              war_ends_at = v_next_start + interval '6 hours',
              updated_at = v_now
          WHERE site_key = v_site.site_key;
        END IF;
      END IF;
    ELSIF v_site.status = 'peace' AND v_now >= v_site.war_ends_at THEN
      v_next_start := date_trunc('week', v_now) + interval '12 days 18 hours';
      UPDATE public.conquest_sites
      SET war_starts_at = v_next_start,
          war_ends_at = v_next_start + interval '6 hours',
          updated_at = v_now
      WHERE site_key = v_site.site_key;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'server_now_utc', v_now);
END;
$$;

CREATE OR REPLACE FUNCTION public.get_conquest_overview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_sites jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  PERFORM public.resolve_conquest_cycles();

  SELECT COALESCE(jsonb_agg(
    to_jsonb(s) || jsonb_build_object(
      'current_hold_secs', CASE
        WHEN s.status = 'war' AND s.occupied_since IS NOT NULL
        THEN GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - s.occupied_since)))::int)
        ELSE 0
      END
    )
    ORDER BY CASE WHEN s.site_key = 'royal_capital' THEN 0 ELSE 1 END, s.site_key
  ), '[]'::jsonb)
  INTO v_sites
  FROM public.conquest_sites s;

  RETURN jsonb_build_object(
    'server_now_utc', v_now,
    'is_admin', COALESCE((SELECT p.is_admin FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1), false),
    'sites', v_sites
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_conquest_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_conquest_overview() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_toggle_conquest_war(
  p_site_key text DEFAULT NULL,
  p_open_war boolean DEFAULT true
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_is_admin boolean := false;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  SELECT COALESCE(p.is_admin, false) INTO v_is_admin
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1;
  IF NOT v_is_admin THEN RAISE EXCEPTION 'FORBIDDEN:Admin only'; END IF;

  IF p_open_war THEN
    UPDATE public.conquest_sites
    SET status = 'war',
        war_starts_at = v_now,
        war_ends_at = v_now + interval '6 hours',
        occupying_alliance_id = NULL,
        occupying_alliance_tag = NULL,
        occupying_alliance_name = NULL,
        occupying_leader_id = NULL,
        occupying_leader_name = NULL,
        occupied_since = NULL,
        updated_at = v_now
    WHERE p_site_key IS NULL OR site_key = p_site_key;
  ELSE
    UPDATE public.conquest_sites
    SET status = 'peace',
        war_starts_at = v_now + interval '7 days',
        war_ends_at = v_now + interval '7 days 6 hours',
        updated_at = v_now
    WHERE p_site_key IS NULL OR site_key = p_site_key;
  END IF;

  RETURN public.get_conquest_overview();
END;
$$;

REVOKE ALL ON FUNCTION public.admin_toggle_conquest_war(text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_toggle_conquest_war(text, boolean) TO authenticated;

-- 5. Updated Research Bonuses (includes mil_batch_training_cap & exponential research_power)
CREATE OR REPLACE FUNCTION public.get_player_research_bonuses(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_doctrine int := 0;
  v_legion_cap int := 0;
  v_extra_marches int := 0;
  v_batch_train_cap int := 0;
  v_infantry_atk int := 0;
  v_infantry_def int := 0;
  v_infantry_hp int := 0;
  v_infantry_spd int := 0;
  v_infantry_trn int := 0;
  v_snipers_atk int := 0;
  v_snipers_def int := 0;
  v_snipers_hp int := 0;
  v_snipers_spd int := 0;
  v_snipers_trn int := 0;
  v_war_machines_atk int := 0;
  v_war_machines_def int := 0;
  v_war_machines_hp int := 0;
  v_war_machines_eva int := 0;
  v_war_machines_trn int := 0;
  v_cargo_atk int := 0;
  v_cargo_def int := 0;
  v_cargo_hp int := 0;
  v_cargo_eva int := 0;
  v_cargo_trn int := 0;
  v_mil_all_atk int := 0;
  v_mil_all_def int := 0;

  v_def_wall int := 0;
  v_def_anti_armor int := 0;
  v_def_anti_sniper int := 0;
  v_def_anti_infantry int := 0;
  v_def_garrison_def int := 0;
  v_def_trap_cap int := 0;
  v_def_garrison_vit int := 0;
  v_def_garrison_eva int := 0;
  v_def_counter_siege int := 0;
  v_def_fortress int := 0;

  v_debuff_all_atk int := 0;
  v_debuff_all_def int := 0;
  v_debuff_infantry_def int := 0;
  v_debuff_snipers_def int := 0;
  v_debuff_war_machines_def int := 0;
  v_debuff_cargo_def int := 0;
  v_debuff_infantry_atk int := 0;
  v_debuff_snipers_atk int := 0;
  v_debuff_all_hp int := 0;
  v_debuff_eva int := 0;
  v_debuff_spd int := 0;

  v_sup_heal_spd int := 0;
  v_sup_heal_cost int := 0;
  v_sup_hosp_cap int := 0;
  v_sup_march_spd int := 0;
  v_sup_return_spd int := 0;
  v_sup_hideout_cap int := 0;
  v_sup_vault_prot int := 0;
  v_sup_rally int := 0;
  v_sup_gather_spd int := 0;

  v_eco_city_rev int := 0;
  v_eco_supply_eff int := 0;
  v_eco_cargo_load int := 0;
  v_eco_agro int := 0;
  v_eco_ind int := 0;
  v_eco_air int := 0;
  v_eco_space int := 0;
  v_eco_treasury int := 0;
  v_dev_build_spd int := 0;
  v_dev_build_cost int := 0;
  v_dev_res_spd int := 0;

  v_power int := 0;
  v_row record;
BEGIN
  IF p_user_id IS NULL OR to_regclass('public.player_science_research') IS NULL THEN
    RETURN jsonb_build_object('total_science_power', 0, 'mil_extra_marches', 0);
  END IF;

  FOR v_row IN
    SELECT r.tech_key, r.level, c.bonus_bps_per_level, c.power_per_level
    FROM public.player_science_research r
    JOIN public.science_tech_configs c ON c.tech_key = r.tech_key
    WHERE r.user_id = p_user_id AND r.level > 0
  LOOP
    v_power := v_power + (v_row.level * v_row.power_per_level);
    CASE public._normalize_science_tech_key(v_row.tech_key)
      WHEN 'mil_combat_doctrine' THEN v_doctrine := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_leadership_1' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_2' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_leadership_3' THEN v_extra_marches := v_extra_marches + 1;
      WHEN 'mil_march_capacity' THEN
        v_legion_cap := v_row.level * v_row.bonus_bps_per_level;
        v_mil_all_atk := v_mil_all_atk + (v_row.level * 200);
        v_mil_all_def := v_mil_all_def + (v_row.level * 200);
      WHEN 'mil_infantry_attack' THEN v_infantry_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_defense' THEN v_infantry_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_hp' THEN v_infantry_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_speed' THEN v_infantry_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_infantry_train_speed' THEN v_infantry_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_attack' THEN v_snipers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_defense' THEN v_snipers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_hp' THEN v_snipers_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_speed' THEN v_snipers_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_snipers_train_speed' THEN v_snipers_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_attack' THEN v_war_machines_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_defense' THEN v_war_machines_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_hp' THEN v_war_machines_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_evasion' THEN v_war_machines_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_war_machines_train_speed' THEN v_war_machines_trn := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_attack' THEN v_cargo_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_defense' THEN v_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_hp' THEN v_cargo_hp := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_evasion' THEN v_cargo_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'mil_cargo_train_speed' THEN v_cargo_trn := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'dev_wall_durability' THEN v_def_wall := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_armor_traps' THEN v_def_anti_armor := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_sniper_traps' THEN v_def_anti_sniper := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_anti_infantry_traps' THEN v_def_anti_infantry := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_command' THEN
        v_def_garrison_def := v_def_garrison_def + (v_row.level * 800);
        v_mil_all_def := v_mil_all_def + (v_row.level * 300);
      WHEN 'def_trap_capacity' THEN v_def_trap_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_vitality' THEN v_def_garrison_vit := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_garrison_evasion' THEN v_def_garrison_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'def_counter_siege' THEN v_def_counter_siege := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_city_fortress' THEN v_def_fortress := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'aow_war_doctrine' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_infantry_def' THEN v_debuff_infantry_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_snipers_def' THEN v_debuff_snipers_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_war_machines_def' THEN v_debuff_war_machines_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_cargo_def' THEN v_debuff_cargo_def := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_tactical_disruption' THEN v_debuff_all_def := v_debuff_all_def + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_infantry_atk' THEN v_debuff_infantry_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_snipers_atk' THEN v_debuff_snipers_atk := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_hp' THEN v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'aow_debuff_enemy_evasion' THEN v_debuff_eva := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_debuff_enemy_speed' THEN v_debuff_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'aow_grand_sabotage' THEN
        v_debuff_all_atk := v_debuff_all_atk + (v_row.level * v_row.bonus_bps_per_level);
        v_debuff_all_hp := v_debuff_all_hp + (v_row.level * v_row.bonus_bps_per_level);

      WHEN 'sup_gather_speed' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_heal_speed' THEN v_sup_heal_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_heal_cost' THEN v_sup_heal_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_hospital_capacity' THEN v_sup_hosp_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_field_logistics' THEN
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
        v_sup_march_spd := v_sup_march_spd + (v_row.level * 500);
      WHEN 'sup_march_speed' THEN v_sup_march_spd := v_sup_march_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_return_speed' THEN v_sup_return_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_gather_speed_2' THEN v_sup_gather_spd := v_sup_gather_spd + (v_row.level * v_row.bonus_bps_per_level);
      WHEN 'sup_hideout_capacity' THEN v_sup_hideout_cap := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_vault_protection' THEN v_sup_vault_prot := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'sup_rally_logistics' THEN v_sup_rally := v_row.level * v_row.bonus_bps_per_level;

      WHEN 'eco_city_revenue' THEN v_eco_city_rev := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_supply_efficiency' THEN
        v_eco_supply_eff := v_row.level * v_row.bonus_bps_per_level;
        v_sup_gather_spd := v_sup_gather_spd + (v_row.level * 500);
      WHEN 'eco_cargo_load' THEN v_eco_cargo_load := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_agro_yield' THEN v_eco_agro := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_industrial_output' THEN v_eco_ind := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_aviation_profit' THEN v_eco_air := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_space_mining' THEN v_eco_space := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'eco_empire_treasury' THEN v_eco_treasury := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_speed' THEN v_dev_build_spd := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_construction_cost' THEN v_dev_build_cost := v_row.level * v_row.bonus_bps_per_level;
      WHEN 'dev_research_speed' THEN v_dev_res_spd := v_row.level * v_row.bonus_bps_per_level;
      ELSE NULL;
    END CASE;
  END LOOP;

  v_mil_all_atk := v_mil_all_atk + v_doctrine;
  v_mil_all_def := v_mil_all_def + v_doctrine;

  RETURN jsonb_build_object(
    'mil_all_attack_bps', v_mil_all_atk,
    'mil_all_defense_bps', v_mil_all_def,
    'mil_march_capacity_bps', v_legion_cap,
    'mil_extra_marches', v_extra_marches,
    'mil_batch_training_cap', v_batch_train_cap,
    'infantry_attack_bps', v_infantry_atk,
    'infantry_defense_bps', v_infantry_def,
    'infantry_hp_bps', v_infantry_hp,
    'infantry_speed_bps', v_infantry_spd,
    'infantry_train_speed_bps', v_infantry_trn,
    'snipers_attack_bps', v_snipers_atk,
    'snipers_defense_bps', v_snipers_def,
    'snipers_hp_bps', v_snipers_hp,
    'snipers_speed_bps', v_snipers_spd,
    'snipers_train_speed_bps', v_snipers_trn,
    'war_machines_attack_bps', v_war_machines_atk,
    'war_machines_defense_bps', v_war_machines_def,
    'war_machines_hp_bps', v_war_machines_hp,
    'war_machines_evasion_bps', v_war_machines_eva,
    'war_machines_train_speed_bps', v_war_machines_trn,
    'cargo_attack_bps', v_cargo_atk,
    'cargo_defense_bps', v_cargo_def,
    'cargo_hp_bps', v_cargo_hp,
    'cargo_evasion_bps', v_cargo_eva,
    'cargo_train_speed_bps', v_cargo_trn,
    'def_wall_hp_bps', v_def_wall,
    'dev_wall_hp_bps', v_def_wall,
    'dev_anti_armor_traps_bps', v_def_anti_armor + v_def_counter_siege,
    'dev_anti_sniper_traps_bps', v_def_anti_sniper + v_def_counter_siege,
    'dev_anti_infantry_traps_bps', v_def_anti_infantry + v_def_counter_siege,
    'def_garrison_defense_bps', v_def_garrison_def,
    'def_trap_capacity_bps', v_def_trap_cap,
    'def_garrison_vitality_bps', v_def_garrison_vit,
    'def_garrison_evasion_bps', v_def_garrison_eva,
    'def_counter_siege_bps', v_def_counter_siege,
    'dev_city_fortress_bps', v_def_fortress
  ) || jsonb_build_object(
    'debuff_enemy_all_attack_bps', LEAST(5500, v_debuff_all_atk),
    'debuff_enemy_all_defense_bps', LEAST(5500, v_debuff_all_def),
    'debuff_enemy_infantry_defense_bps', LEAST(5500, v_debuff_infantry_def),
    'debuff_enemy_snipers_defense_bps', LEAST(5500, v_debuff_snipers_def),
    'debuff_enemy_war_machines_defense_bps', LEAST(5500, v_debuff_war_machines_def),
    'debuff_enemy_cargo_defense_bps', LEAST(5500, v_debuff_cargo_def),
    'debuff_enemy_infantry_attack_bps', LEAST(5500, v_debuff_infantry_atk),
    'debuff_enemy_snipers_attack_bps', LEAST(5500, v_debuff_snipers_atk),
    'debuff_enemy_all_hp_bps', LEAST(5500, v_debuff_all_hp),
    'debuff_enemy_evasion_bps', LEAST(5500, v_debuff_eva),
    'debuff_enemy_speed_bps', LEAST(5500, v_debuff_spd),
    'sup_gather_speed_bps', v_sup_gather_spd,
    'sup_heal_speed_bps', v_sup_heal_spd,
    'sup_heal_cost_reduction_bps', LEAST(5000, v_sup_heal_cost),
    'sup_hospital_cap_bps', v_sup_hosp_cap,
    'sup_march_speed_bps', v_sup_march_spd,
    'sup_return_speed_bps', v_sup_return_spd,
    'sup_hideout_cap_bps', v_sup_hideout_cap,
    'sup_vault_prot_bps', v_sup_vault_prot,
    'sup_rally_logistics_bps', v_sup_rally,
    'eco_city_revenue_bps', v_eco_city_rev,
    'eco_supply_efficiency_bps', LEAST(4000, v_eco_supply_eff),
    'eco_cargo_load_bps', v_eco_cargo_load,
    'eco_agro_yield_bps', v_eco_agro,
    'eco_industrial_output_bps', v_eco_ind,
    'eco_aviation_profit_bps', v_eco_air,
    'eco_space_mining_bps', v_eco_space,
    'eco_empire_treasury_bps', v_eco_treasury,
    'dev_construction_speed_bps', v_dev_build_spd,
    'dev_construction_cost_bps', LEAST(4000, v_dev_build_cost),
    'dev_research_speed_bps', v_dev_res_spd,
    'total_science_power', v_power
  );
END;
$$;


-- 6. Updated start_science_research (tiered Conquerors research durations)
CREATE OR REPLACE FUNCTION public.start_science_research(
  p_tech_key text,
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
  v_clean text := public._normalize_science_tech_key(p_tech_key);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_cfg public.science_tech_configs%ROWTYPE;
  v_prog public.player_science_research%ROWTYPE;
  v_center_lvl int := 0;
  v_prereq_lvl int := 0;
  v_busy_count int := 0;
  v_sci_bonuses jsonb;
  v_gear_bonuses jsonb := '{}'::jsonb;
  v_res_speed_bps int := 0;
  v_cost_cash bigint := 0;
  v_cost_food bigint := 0;
  v_cost_iron bigint := 0;
  v_cost_oil bigint := 0;
  v_w_food numeric;
  v_w_iron numeric;
  v_w_oil numeric;
  v_unlock_oil boolean := false;
  v_dur_secs int := 60;
  v_profile_json jsonb;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NOT NULL AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem FROM public.mutation_idempotency_keys m WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN RETURN v_existing_idem; END IF;
  END IF;

  SELECT * INTO v_cfg FROM public.science_tech_configs WHERE tech_key = v_clean AND enabled = true;
  IF NOT FOUND THEN RAISE EXCEPTION 'INVALID_TECH_KEY:Unknown technology %', v_clean; END IF;

  PERFORM public._science_finalize_due_locked(v_user_id, v_now);

  v_center_lvl := public._science_research_center_level(v_user_id);
  IF v_center_lvl < v_cfg.required_center_level THEN
    RAISE EXCEPTION 'CENTER_LEVEL_TOO_LOW:Requires Research Center Lv %', v_cfg.required_center_level;
  END IF;

  IF v_cfg.prereq_tech_key IS NOT NULL AND v_cfg.prereq_min_level > 0 THEN
    SELECT COALESCE(r.level, 0) INTO v_prereq_lvl
    FROM public.player_science_research r
    WHERE r.user_id = v_user_id AND r.tech_key = v_cfg.prereq_tech_key;
    IF COALESCE(v_prereq_lvl, 0) < v_cfg.prereq_min_level THEN
      RAISE EXCEPTION 'PREREQ_NOT_MET:Requires % Lv % first', v_cfg.prereq_tech_key, v_cfg.prereq_min_level;
    END IF;
  END IF;

  SELECT COUNT(*)::int INTO v_busy_count
  FROM public.player_science_research
  WHERE user_id = v_user_id AND upgrading_ends_at IS NOT NULL;
  IF v_busy_count > 0 THEN
    RAISE EXCEPTION 'SCIENCE_QUEUE_BUSY:Another research project is already active';
  END IF;

  INSERT INTO public.player_science_research (user_id, tech_key, level, updated_at)
  VALUES (v_user_id, v_clean, 0, v_now)
  ON CONFLICT (user_id, tech_key) DO NOTHING;

  SELECT * INTO v_prog
  FROM public.player_science_research
  WHERE user_id = v_user_id AND tech_key = v_clean
  FOR UPDATE;

  IF v_prog.level >= v_cfg.max_level THEN
    RAISE EXCEPTION 'TECH_MAX_LEVEL:Technology has reached max level';
  END IF;

  v_sci_bonuses := public.get_player_research_bonuses(v_user_id);
  v_gear_bonuses := public.get_player_combat_gear_bonuses(v_user_id);
  v_res_speed_bps := COALESCE(NULLIF(v_sci_bonuses->>'dev_research_speed_bps', '')::int, 0)
                   + COALESCE(NULLIF(v_gear_bonuses->>'research_speed_bps', '')::int, 0);

  v_cost_cash := ROUND(v_cfg.base_cost_cash::numeric * POWER(1.55::numeric, v_prog.level))::bigint;
  v_unlock_oil := (v_cfg.required_center_level >= 6 OR v_prog.level >= 3);

  CASE v_cfg.branch_key
    WHEN 'military' THEN v_w_food := 0.45; v_w_iron := 0.35; v_w_oil := 0.20;
    WHEN 'defense' THEN v_w_food := 0.25; v_w_iron := 0.45; v_w_oil := 0.18;
    WHEN 'art_of_war' THEN v_w_food := 0.35; v_w_iron := 0.35; v_w_oil := 0.25;
    WHEN 'support' THEN v_w_food := 0.45; v_w_iron := 0.15; v_w_oil := 0.12;
    ELSE v_w_food := 0.20; v_w_iron := 0.30; v_w_oil := 0.22;
  END CASE;

  v_cost_food := ROUND(v_cost_cash::numeric * v_w_food)::bigint;
  v_cost_iron := ROUND(v_cost_cash::numeric * v_w_iron)::bigint;
  v_cost_oil := CASE WHEN v_unlock_oil THEN ROUND(v_cost_cash::numeric * v_w_oil)::bigint ELSE 0::bigint END;

  v_dur_secs := GREATEST(
    60,
    LEAST(
      172800,
      ROUND(
        (GREATEST(180, v_cfg.base_duration_secs)::numeric * 2.4 * (1.0 + (COALESCE(v_cfg.required_center_level, 1)::numeric * 0.18)) * POWER(1.58::numeric, v_prog.level))
        / (1.0::numeric + (v_res_speed_bps::numeric / 10000.0::numeric))
      )::int
    )
  );

  SELECT to_jsonb(p) INTO v_profile_json
  FROM public.player_profiles p
  WHERE p.id = v_user_id OR p.user_id = v_user_id
  LIMIT 1 FOR UPDATE;

  IF COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0) < v_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'food', '')::bigint, 0) < v_cost_food THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'iron', '')::bigint, 0) < v_cost_iron THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for research';
  END IF;
  IF COALESCE(NULLIF(v_profile_json->>'oil', '')::bigint, 0) < v_cost_oil THEN
    RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for research';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost_cash,
      food = food - v_cost_food,
      iron = iron - v_cost_iron,
      oil = oil - v_cost_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_science_research
  SET upgrading_ends_at = v_now + make_interval(secs => v_dur_secs),
      upgrading_cost_cash = v_cost_cash,
      upgrading_cost_food = v_cost_food,
      upgrading_cost_iron = v_cost_iron,
      upgrading_cost_oil = v_cost_oil,
      updated_at = v_now
  WHERE user_id = v_user_id AND tech_key = v_clean;

  v_result := public._science_build_payload(v_user_id, v_now) || jsonb_build_object(
    'cash_spent', v_cost_cash,
    'food_spent', v_cost_food,
    'iron_spent', v_cost_iron,
    'oil_spent', v_cost_oil,
    'tech_key', v_clean,
    'duration_secs', v_dur_secs
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_science_research', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.speedup_science_research(

-- 7. Updated compute_building_upgrade_quote (tiered Conquerors build durations)
CREATE OR REPLACE FUNCTION public.compute_building_upgrade_quote(
  p_building_key text,
  p_current_level int,
  p_user_id uuid DEFAULT auth.uid()
)
RETURNS TABLE (
  target_level int,
  base_cash_cost bigint,
  effective_cash_cost bigint,
  base_duration_seconds int,
  effective_duration_seconds int,
  build_speed_bonus_bps int,
  cost_reduction_bps int,
  base_food_cost bigint,
  effective_food_cost bigint,
  base_iron_cost bigint,
  effective_iron_cost bigint,
  base_oil_cost bigint,
  effective_oil_cost bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clean_key text := public._normalize_barracks_key(COALESCE(NULLIF(trim(p_building_key), ''), 'parent_hq'));
  v_clamped int := GREATEST(1, LEAST(30, COALESCE(p_current_level, 1)));
  v_base_cost_seed bigint;
  v_base_secs_seed int;
  v_t int;
  v_speed_bps int := 0;
  v_cost_bps int := 0;
  v_sci jsonb;
  v_vip jsonb;
  v_unlock_hq int;
  v_eff_gate int;
  v_w_food numeric;
  v_w_iron numeric;
  v_w_oil numeric;
BEGIN
  IF v_clamped >= 30 THEN
    target_level := 30;
    base_cash_cost := 0;
    effective_cash_cost := 0;
    base_duration_seconds := 0;
    effective_duration_seconds := 0;
    build_speed_bonus_bps := 0;
    cost_reduction_bps := 0;
    base_food_cost := 0;
    effective_food_cost := 0;
    base_iron_cost := 0;
    effective_iron_cost := 0;
    base_oil_cost := 0;
    effective_oil_cost := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  CASE v_clean_key
    WHEN 'parent_hq' THEN v_base_cost_seed := 1200; v_base_secs_seed := 45;
    WHEN 'kiosk' THEN v_base_cost_seed := 500; v_base_secs_seed := 20;
    WHEN 'coffee_cart' THEN v_base_cost_seed := 750; v_base_secs_seed := 30;
    WHEN 'farm' THEN v_base_cost_seed := 2400; v_base_secs_seed := 120;
    WHEN 'grain_silo' THEN v_base_cost_seed := 600; v_base_secs_seed := 25;
    WHEN 'infantry_barracks' THEN v_base_cost_seed := 900; v_base_secs_seed := 35;
    WHEN 'snipers_barracks' THEN v_base_cost_seed := 1400; v_base_secs_seed := 55;
    WHEN 'cargo_barracks' THEN v_base_cost_seed := 1900; v_base_secs_seed := 80;
    WHEN 'war_machines_barracks' THEN v_base_cost_seed := 2600; v_base_secs_seed := 120;
    WHEN 'supermarket' THEN v_base_cost_seed := 4800; v_base_secs_seed := 240;
    WHEN 'software_company' THEN v_base_cost_seed := 8500; v_base_secs_seed := 360;
    WHEN 'shipping_company' THEN v_base_cost_seed := 14000; v_base_secs_seed := 600;
    WHEN 'iron_foundry' THEN v_base_cost_seed := 1800; v_base_secs_seed := 60;
    WHEN 'research_center' THEN v_base_cost_seed := 3500; v_base_secs_seed := 180;
    WHEN 'hr_office' THEN v_base_cost_seed := 4600; v_base_secs_seed := 220;
    WHEN 'storage' THEN v_base_cost_seed := 5800; v_base_secs_seed := 260;
    WHEN 'oil_extractor' THEN v_base_cost_seed := 4200; v_base_secs_seed := 150;
    WHEN 'alliance_hq' THEN v_base_cost_seed := 7200; v_base_secs_seed := 320;
    WHEN 'gear_workshop' THEN v_base_cost_seed := 9000; v_base_secs_seed := 420;
    WHEN 'import_export' THEN v_base_cost_seed := 18000; v_base_secs_seed := 600;
    WHEN 'food_factory' THEN v_base_cost_seed := 22000; v_base_secs_seed := 660;
    WHEN 'production_studio' THEN v_base_cost_seed := 28000; v_base_secs_seed := 720;
    WHEN 'solar_power' THEN v_base_cost_seed := 42000; v_base_secs_seed := 780;
    WHEN 'hospital' THEN v_base_cost_seed := 52000; v_base_secs_seed := 810;
    WHEN 'corporate_bank' THEN v_base_cost_seed := 68000; v_base_secs_seed := 840;
    WHEN 'car_factory' THEN v_base_cost_seed := 85000; v_base_secs_seed := 870;
    WHEN 'chip_factory' THEN v_base_cost_seed := 120000; v_base_secs_seed := 900;
    WHEN 'petrochemicals' THEN v_base_cost_seed := 155000; v_base_secs_seed := 900;
    WHEN 'oil_refinery' THEN v_base_cost_seed := 195000; v_base_secs_seed := 900;
    WHEN 'airport' THEN v_base_cost_seed := 260000; v_base_secs_seed := 900;
    WHEN 'rocket_factory' THEN v_base_cost_seed := 380000; v_base_secs_seed := 900;
    WHEN 'satellites' THEN v_base_cost_seed := 520000; v_base_secs_seed := 900;
    WHEN 'space_station' THEN v_base_cost_seed := 750000; v_base_secs_seed := 900;
    ELSE
      RAISE EXCEPTION 'INVALID_BUILDING_KEY:Invalid building key %', v_clean_key;
  END CASE;

  target_level := v_clamped + 1;
  base_cash_cost := ROUND(
    v_base_cost_seed::numeric * POWER(1.42::numeric, v_clamped - 1)
  )::bigint;

  v_unlock_hq := public.get_building_unlock_hq_level(v_clean_key);
  v_eff_gate := GREATEST(target_level, v_unlock_hq);

  IF v_clean_key IN ('infantry_barracks', 'snipers_barracks', 'war_machines_barracks', 'cargo_barracks') THEN
    v_w_food := 0.35; v_w_iron := 0.45; v_w_oil := 0.16;
  ELSIF v_clean_key IN ('farm', 'food_factory', 'grain_silo', 'supermarket', 'hospital') THEN
    v_w_food := 0.35; v_w_iron := 0.25; v_w_oil := 0.12;
  ELSIF v_clean_key IN ('iron_foundry', 'shipping_company', 'import_export', 'car_factory', 'chip_factory', 'rocket_factory', 'storage', 'gear_workshop') THEN
    v_w_food := 0.30; v_w_iron := 0.45; v_w_oil := 0.18;
  ELSIF v_clean_key IN ('oil_extractor', 'solar_power', 'petrochemicals', 'oil_refinery', 'airport', 'satellites', 'space_station') THEN
    v_w_food := 0.28; v_w_iron := 0.35; v_w_oil := 0.28;
  ELSE
    v_w_food := 0.40; v_w_iron := 0.30; v_w_oil := 0.16;
  END IF;

  base_food_cost := ROUND(base_cash_cost::numeric * v_w_food)::bigint;
  base_iron_cost := CASE WHEN v_eff_gate >= 3 THEN ROUND(base_cash_cost::numeric * v_w_iron)::bigint ELSE 0::bigint END;
  base_oil_cost := CASE WHEN v_eff_gate >= 6 THEN ROUND(base_cash_cost::numeric * v_w_oil)::bigint ELSE 0::bigint END;

  -- Tiered Conquerors build durations: Lv.1-10 (2-30m), Lv.11-20 (1-6h), Lv.21-30 (8-48h)
  IF target_level <= 10 THEN
    base_duration_seconds := GREATEST(120, ROUND(120.0 * POWER(1.36::numeric, target_level - 2))::int);
    base_duration_seconds := LEAST(1800, base_duration_seconds);
  ELSIF target_level <= 20 THEN
    v_t := target_level - 11;
    base_duration_seconds := 3600 + (v_t * 2000);
  ELSE
    v_t := target_level - 21;
    base_duration_seconds := 28800 + ROUND(16000.0 * v_t)::int;
  END IF;
  IF v_clean_key IN ('parent_hq', 'research_center') THEN
    base_duration_seconds := ROUND(base_duration_seconds::numeric * 1.15)::int;
  END IF;

  IF to_regclass('public.player_gear') IS NOT NULL AND p_user_id IS NOT NULL THEN
    SELECT
      COALESCE(SUM(g.build_speed_bonus_bps), 0)::int,
      COALESCE(SUM(g.cost_reduction_bps), 0)::int
    INTO v_speed_bps, v_cost_bps
    FROM public.player_gear g
    WHERE g.user_id = p_user_id
      AND g.is_equipped = true;
  END IF;

  IF p_user_id IS NOT NULL AND to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(p_user_id);
    v_speed_bps := COALESCE(v_speed_bps, 0) + COALESCE(NULLIF(v_sci->>'dev_construction_speed_bps', '')::int, 0);
    v_cost_bps := COALESCE(v_cost_bps, 0) + COALESCE(NULLIF(v_sci->>'dev_construction_cost_bps', '')::int, 0);
  END IF;

  IF p_user_id IS NOT NULL THEN
    v_vip := public.get_player_vip_bonuses(p_user_id);
    v_speed_bps := COALESCE(v_speed_bps, 0) + COALESCE(NULLIF(v_vip->>'build_speed_bps', '')::int, 0);
  END IF;

  build_speed_bonus_bps := GREATEST(0, COALESCE(v_speed_bps, 0));
  cost_reduction_bps := LEAST(5000, GREATEST(0, COALESCE(v_cost_bps, 0)));

  IF cost_reduction_bps <= 0 THEN
    effective_cash_cost := base_cash_cost;
    effective_food_cost := base_food_cost;
    effective_iron_cost := base_iron_cost;
    effective_oil_cost := base_oil_cost;
  ELSE
    effective_cash_cost := GREATEST(1, LEAST(base_cash_cost, ROUND(base_cash_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint));
    effective_food_cost := CASE WHEN base_food_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_food_cost, ROUND(base_food_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
    effective_iron_cost := CASE WHEN base_iron_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_iron_cost, ROUND(base_iron_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
    effective_oil_cost := CASE WHEN base_oil_cost <= 0 THEN 0 ELSE GREATEST(1, LEAST(base_oil_cost, ROUND(base_oil_cost::numeric * (1.0::numeric - (cost_reduction_bps::numeric / 10000.0::numeric)))::bigint)) END;
  END IF;

  IF build_speed_bonus_bps <= 0 THEN
    effective_duration_seconds := base_duration_seconds;
  ELSE
    effective_duration_seconds := GREATEST(
      1,
      LEAST(
        base_duration_seconds,
        ROUND(
          base_duration_seconds::numeric / (1.0::numeric + (build_speed_bonus_bps::numeric / 10000.0::numeric))
        )::int
      )
    );
  END IF;

  RETURN NEXT;

-- 8. Updated compute_unit_tier_stats & train_units / train_units_instant (dynamic batch limit up to 10,000+)
CREATE OR REPLACE FUNCTION public.compute_unit_tier_stats(
  p_unit_type text,
  p_tier int
)
RETURNS TABLE (
  required_hq_level int,
  attack int,
  defense int,
  vitality int,
  speed int,
  evasion int,
  load_capacity int,
  power int,
  train_cash_cost int,
  train_seconds int,
  heal_cash_cost int,
  train_food_cost int,
  train_iron_cost int,
  train_oil_cost int,
  heal_food_cost int,
  heal_iron_cost int,
  heal_oil_cost int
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

  CASE public._normalize_unit_class(p_unit_type)
    WHEN 'infantry' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(14 * v_mult)::int;
      defense := ROUND(22 * v_mult)::int;
      vitality := ROUND(42 * v_mult)::int;
      speed := 18 + (v_tier - 1) * 4;
      evasion := 12 + (v_tier - 1) * 3;
      load_capacity := ROUND(32 * v_mult)::int;
      power := 14 * v_tier;
      train_cash_cost := ROUND(90 * v_cost_mult)::int;
      train_seconds := 6 + v_tier * 4;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(80 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(55 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(16 * v_cost_mult)::int ELSE 0 END;
    WHEN 'snipers' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(23 * v_mult)::int;
      defense := ROUND(13 * v_mult)::int;
      vitality := ROUND(28 * v_mult)::int;
      speed := 26 + (v_tier - 1) * 5;
      evasion := 20 + (v_tier - 1) * 4;
      load_capacity := ROUND(22 * v_mult)::int;
      power := 15 * v_tier;
      train_cash_cost := ROUND(110 * v_cost_mult)::int;
      train_seconds := 7 + v_tier * 4;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(45 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(25 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(38 * v_cost_mult)::int ELSE 0 END;
    WHEN 'war_machines' THEN
      v_cost_mult := POWER(1.32::numeric, v_tier - 1);
      attack := ROUND(19 * v_mult)::int;
      defense := ROUND(15 * v_mult)::int;
      vitality := ROUND(32 * v_mult)::int;
      speed := 32 + (v_tier - 1) * 6;
      evasion := 28 + (v_tier - 1) * 5;
      load_capacity := ROUND(26 * v_mult)::int;
      power := 14 * v_tier;
      train_cash_cost := ROUND(100 * v_cost_mult)::int;
      train_seconds := 6 + v_tier * 4;
      heal_cash_cost := GREATEST(15, train_cash_cost / 3);
      train_food_cost := ROUND(70 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(30 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(18 * v_cost_mult)::int ELSE 0 END;
    WHEN 'cargo' THEN
      v_cost_mult := POWER(1.30::numeric, v_tier - 1);
      attack := ROUND(10 * v_mult)::int;
      defense := ROUND(14 * v_mult)::int;
      vitality := ROUND(36 * v_mult)::int;
      speed := 14 + (v_tier - 1) * 3;
      evasion := 8 + (v_tier - 1) * 2;
      load_capacity := ROUND(300 * v_mult)::int;
      power := 10 * v_tier;
      train_cash_cost := ROUND(80 * v_cost_mult)::int;
      train_seconds := 9 + v_tier * 6;
      heal_cash_cost := GREATEST(10, train_cash_cost / 3);
      train_food_cost := ROUND(50 * v_cost_mult)::int;
      train_iron_cost := CASE WHEN v_tier >= 2 THEN ROUND(50 * v_cost_mult)::int ELSE 0 END;
      train_oil_cost := CASE WHEN v_tier >= 3 THEN ROUND(32 * v_cost_mult)::int ELSE 0 END;
    ELSE
      RAISE EXCEPTION 'Invalid unit type: %', p_unit_type;
  END CASE;

  heal_food_cost := CASE WHEN train_food_cost > 0 THEN GREATEST(5, train_food_cost / 3) ELSE 0 END;
  heal_iron_cost := CASE WHEN train_iron_cost > 0 THEN GREATEST(5, train_iron_cost / 3) ELSE 0 END;
  heal_oil_cost := CASE WHEN train_oil_cost > 0 THEN GREATEST(5, train_oil_cost / 3) ELSE 0 END;

  RETURN NEXT;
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
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_existing_idem jsonb;
  v_profile jsonb;
  v_barracks_key text;
  v_legacy_barracks_key text;
  v_barracks_lvl int := 0;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_hq_lvl int := 1;
  v_batch_bonus int := 0;
  v_max_batch int := 10000;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated request'; END IF;
  IF p_idempotency_key IS NULL THEN RAISE EXCEPTION 'idempotency_key is required'; END IF;
  IF v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') THEN RAISE EXCEPTION 'Invalid unit type'; END IF;
  IF p_tier < 1 OR p_tier > 10 THEN RAISE EXCEPTION 'Unit tier must be between 1 and 10'; END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 25000 THEN RAISE EXCEPTION 'Quantity must be between 1 and 25000'; END IF;

  SELECT m.response INTO v_existing_idem
  FROM public.mutation_idempotency_keys m
  WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
  IF FOUND THEN RETURN v_existing_idem; END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN RAISE EXCEPTION 'Player profile not found'; END IF;

  v_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'infantry_barracks'
    WHEN 'snipers' THEN 'snipers_barracks'
    WHEN 'war_machines' THEN 'war_machines_barracks'
    ELSE 'cargo_barracks'
  END;
  v_legacy_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'guards_barracks'
    WHEN 'snipers' THEN 'hackers_barracks'
    WHEN 'war_machines' THEN 'media_barracks'
    ELSE 'cargo_barracks'
  END;

  SELECT COALESCE(MAX(b.level), 0) INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id
    AND b.building_key IN (v_barracks_key, v_legacy_barracks_key);

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_barracks_lvl < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'BARRACKS_TOO_LOW:Requires % Lv.% for T%', v_barracks_key, v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;
  v_train_speed_bps := v_train_speed_bps + (GREATEST(0, v_barracks_lvl) * 200);
  v_hq_lvl := GREATEST(1, COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1));
  v_batch_bonus := COALESCE(NULLIF(v_sci->>'mil_batch_training_cap', '')::int, 0);
  v_max_batch := 500 + (v_hq_lvl * 120) + (GREATEST(1, v_barracks_lvl) * 80) + v_batch_bonus;
  IF p_quantity > v_max_batch THEN RAISE EXCEPTION 'BATCH_LIMIT_EXCEEDED:Max training batch is % troops', v_max_batch; END IF;

  v_total_cash := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_food := v_stats.train_food_cost::bigint * p_quantity;
  v_total_iron := v_stats.train_iron_cost::bigint * p_quantity;
  v_total_oil := v_stats.train_oil_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for unit training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for unit training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for unit training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for unit training'; END IF;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  SELECT * INTO v_unit
  FROM public.player_units u
  WHERE u.user_id = v_user_id AND u.unit_type = v_clean_type AND u.tier = p_tier
  FOR UPDATE;

  IF v_unit.training_count > 0 AND v_unit.training_ends_at IS NOT NULL AND v_unit.training_ends_at > v_now THEN
    RAISE EXCEPTION 'Training queue already active for this unit tier';
  END IF;

  IF v_unit.training_count > 0 THEN
    UPDATE public.player_units
    SET ready_count = ready_count + training_count, training_count = 0, training_ends_at = NULL
    WHERE id = v_unit.id;
  END IF;

  UPDATE public.player_profiles
  SET
    cash = cash - v_total_cash,
    food = food - v_total_food,
    iron = iron - v_total_iron,
    oil = oil - v_total_oil
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_units
  SET training_count = p_quantity,
      training_ends_at = v_now + make_interval(secs => v_total_seconds),
      updated_at = v_now
  WHERE id = v_unit.id
  RETURNING * INTO v_unit;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'barracks_level', v_barracks_lvl,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );
  INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
  VALUES (p_idempotency_key, v_user_id, 'train_units', v_result);
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.train_units(text, int, int, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.train_units(text, int, int, uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.train_units_instant(
  p_unit_type text,
  p_tier int,
  p_quantity int,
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
  v_now timestamptz := timezone('utc', now());
  v_clean_type text := public._normalize_unit_class(p_unit_type);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile jsonb;
  v_barracks_key text;
  v_legacy_barracks_key text;
  v_barracks_lvl int := 0;
  v_cash bigint := 0;
  v_food bigint := 0;
  v_iron bigint := 0;
  v_oil bigint := 0;
  v_bullion bigint := 0;
  v_stats record;
  v_total_cash bigint;
  v_total_food bigint;
  v_total_iron bigint;
  v_total_oil bigint;
  v_total_seconds int;
  v_bullion_cost int := 0;
  v_sci jsonb;
  v_train_speed_bps int := 0;
  v_hq_lvl int := 1;
  v_batch_bonus int := 0;
  v_max_batch int := 10000;
  v_unit public.player_units%ROWTYPE;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;
  IF v_clean_type NOT IN ('infantry', 'snipers', 'war_machines', 'cargo') THEN
    RAISE EXCEPTION 'Invalid unit type';
  END IF;
  IF p_tier IS NULL OR p_tier < 1 OR p_tier > 10 THEN
    RAISE EXCEPTION 'Unit tier must be between 1 and 10';
  END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 500 THEN
    RAISE EXCEPTION 'Quantity must be between 1 and 500';
  END IF;

  IF p_idempotency_key IS NOT NULL
     AND trim(p_idempotency_key) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_idem_uuid := trim(p_idempotency_key)::uuid;
    SELECT m.response INTO v_existing_idem
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = v_idem_uuid AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing_idem;
    END IF;
  END IF;

  PERFORM 1 FROM public.player_profiles WHERE id = v_user_id OR user_id = v_user_id FOR UPDATE;
  SELECT to_jsonb(p) INTO v_profile FROM public.player_profiles p WHERE p.id = v_user_id OR p.user_id = v_user_id LIMIT 1;
  IF v_profile IS NULL THEN
    RAISE EXCEPTION 'Player profile not found';
  END IF;

  v_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'infantry_barracks'
    WHEN 'snipers' THEN 'snipers_barracks'
    WHEN 'war_machines' THEN 'war_machines_barracks'
    ELSE 'cargo_barracks'
  END;
  v_legacy_barracks_key := CASE v_clean_type
    WHEN 'infantry' THEN 'guards_barracks'
    WHEN 'snipers' THEN 'hackers_barracks'
    WHEN 'war_machines' THEN 'media_barracks'
    ELSE 'cargo_barracks'
  END;

  SELECT COALESCE(MAX(b.level), 0) INTO v_barracks_lvl
  FROM public.player_buildings b
  WHERE b.user_id = v_user_id AND b.building_key IN (v_barracks_key, v_legacy_barracks_key);

  SELECT * INTO v_stats FROM public.compute_unit_tier_stats(v_clean_type, p_tier);

  IF v_barracks_lvl < v_stats.required_hq_level THEN
    RAISE EXCEPTION 'BARRACKS_TOO_LOW:Requires % Lv.% for T%', v_barracks_key, v_stats.required_hq_level, p_tier;
  END IF;

  IF to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL THEN
    v_sci := public.get_player_research_bonuses(v_user_id);
    v_train_speed_bps := COALESCE(NULLIF(v_sci->>(v_clean_type || '_train_speed_bps'), '')::int, 0);
  END IF;
  v_train_speed_bps := v_train_speed_bps + (GREATEST(0, v_barracks_lvl) * 200);
  v_hq_lvl := GREATEST(1, COALESCE(NULLIF(v_profile->>'hq_level', '')::int, 1));
  v_batch_bonus := COALESCE(NULLIF(v_sci->>'mil_batch_training_cap', '')::int, 0);
  v_max_batch := 500 + (v_hq_lvl * 120) + (GREATEST(1, v_barracks_lvl) * 80) + v_batch_bonus;
  IF p_quantity > v_max_batch THEN RAISE EXCEPTION 'BATCH_LIMIT_EXCEEDED:Max training batch is % troops', v_max_batch; END IF;

  v_total_cash := v_stats.train_cash_cost::bigint * p_quantity;
  v_total_food := v_stats.train_food_cost::bigint * p_quantity;
  v_total_iron := v_stats.train_iron_cost::bigint * p_quantity;
  v_total_oil := v_stats.train_oil_cost::bigint * p_quantity;
  v_total_seconds := GREATEST(
    5,
    ROUND((v_stats.train_seconds * p_quantity)::numeric / (1.0::numeric + (v_train_speed_bps::numeric / 10000.0::numeric)))::int
  );

  v_bullion_cost := public.compute_bullion_speedup_cost(v_total_seconds);
  PERFORM public._enforce_max_bullion_cost(p_max_bullion_cost, v_bullion_cost);

  v_cash := COALESCE(NULLIF(v_profile->>'cash', '')::bigint, 0);
  v_food := COALESCE(NULLIF(v_profile->>'food', '')::bigint, 0);
  v_iron := COALESCE(NULLIF(v_profile->>'iron', '')::bigint, 0);
  v_oil := COALESCE(NULLIF(v_profile->>'oil', '')::bigint, 0);
  v_bullion := COALESCE(NULLIF(v_profile->>'bullion', '')::bigint, 0);

  IF v_cash < v_total_cash THEN RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for instant training'; END IF;
  IF v_food < v_total_food THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient food for instant training'; END IF;
  IF v_iron < v_total_iron THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient iron for instant training'; END IF;
  IF v_oil < v_total_oil THEN RAISE EXCEPTION 'INSUFFICIENT_RESOURCES:Insufficient oil for instant training'; END IF;
  IF v_bullion < v_bullion_cost THEN RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant training', v_bullion_cost; END IF;

  IF v_bullion_cost > 0 THEN
    PERFORM public._set_bullion_tx_context(
      'train_units_instant',
      format('تجنيد فوري (%s × %s T%s)', p_quantity, v_clean_type, p_tier),
      format('Instant train (%sx %s T%s)', p_quantity, v_clean_type, p_tier),
      v_clean_type || ':T' || p_tier::text
    );
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_total_cash,
      food = food - v_total_food,
      iron = iron - v_total_iron,
      oil = oil - v_total_oil,
      bullion = bullion - v_bullion_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  INSERT INTO public.player_units (user_id, unit_type, tier)
  VALUES (v_user_id, v_clean_type, p_tier)
  ON CONFLICT (user_id, unit_type, tier) DO NOTHING;

  UPDATE public.player_units
  SET ready_count = ready_count + p_quantity,
      updated_at = v_now
  WHERE user_id = v_user_id AND unit_type = v_clean_type AND tier = p_tier
  RETURNING * INTO v_unit;

  IF to_regprocedure('public.recalculate_player_power_score(uuid)') IS NOT NULL THEN
    PERFORM public.recalculate_player_power_score(v_user_id);
  END IF;

  v_result := jsonb_build_object(
    'success', true,
    'unit', to_jsonb(v_unit),
    'barracks_level', v_barracks_lvl,
    'completed_count', p_quantity,
    'train_seconds', v_total_seconds,
    'bullion_spent', v_bullion_cost,
    'cash_spent', v_total_cash,
    'food_spent', v_total_food,
    'iron_spent', v_total_iron,
    'oil_spent', v_total_oil,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'train_units_instant', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.train_units_instant(text, int, int, text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.train_units_instant(text, int, int, text, int) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- 9. Updated grant_hero_xp (bulk up to 999 books)
CREATE OR REPLACE FUNCTION public.grant_hero_xp(
  p_hero_key text,
  p_book_item_key text,
  p_quantity int DEFAULT 1,
  p_idempotency_key uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := timezone('utc', now());
  v_clean_hero text := public._normalize_hero_key(p_hero_key);
  v_clean_book text := lower(trim(COALESCE(p_book_item_key, '')));
  v_qty int := GREATEST(1, LEAST(999, COALESCE(p_quantity, 1)));
  v_existing jsonb;
  v_hero public.player_heroes%ROWTYPE;
  v_bag_qty int := 0;
  v_xp_per_book bigint := 500;
  v_awarded record;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT m.response INTO v_existing
    FROM public.mutation_idempotency_keys m
    WHERE m.idempotency_key = p_idempotency_key AND m.user_id = v_user_id;
    IF FOUND THEN
      RETURN v_existing;
    END IF;
  END IF;

  IF v_clean_book NOT IN ('hero_xp_book_small', 'hero_xp_book_large') THEN
    RAISE EXCEPTION 'INVALID_XP_BOOK:Unsupported book item %', v_clean_book;
  END IF;
  v_xp_per_book := CASE WHEN v_clean_book = 'hero_xp_book_large' THEN 2500::bigint ELSE 500::bigint END;

  PERFORM public.ensure_player_heroes_locked(v_user_id);

  SELECT * INTO v_hero
  FROM public.player_heroes
  WHERE user_id = v_user_id AND hero_key = v_clean_hero
  FOR UPDATE;

  IF NOT FOUND OR NOT v_hero.is_unlocked THEN
    RAISE EXCEPTION 'HERO_LOCKED:Recruit hero before granting XP';
  END IF;
  IF v_hero.level >= 60 THEN
    RAISE EXCEPTION 'MAX_LEVEL_REACHED:Hero is already at max level 60';
  END IF;

  SELECT COALESCE(b.quantity, 0)::int INTO v_bag_qty
  FROM public.player_bag_items b
  WHERE b.user_id = v_user_id AND b.item_key = v_clean_book
  FOR UPDATE;

  IF COALESCE(v_bag_qty, 0) < v_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_XP_BOOKS:Need % of % (have %)', v_qty, v_clean_book, COALESCE(v_bag_qty, 0);
  END IF;

  UPDATE public.player_bag_items
  SET quantity = quantity - v_qty,
      updated_at = v_now
  WHERE user_id = v_user_id AND item_key = v_clean_book;

  SELECT * INTO v_awarded
  FROM public.award_hero_xp_locked(v_user_id, v_clean_hero, v_xp_per_book * v_qty::bigint);

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := public._build_heroes_payload_locked(v_user_id) || jsonb_build_object(
    'success', true,
    'hero_key', v_clean_hero,
    'new_level', v_awarded.new_level,
    'new_xp', v_awarded.new_xp
  );

  IF p_idempotency_key IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (p_idempotency_key, v_user_id, 'grant_hero_xp', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.assign_garrison_heroes(
  p_hero_keys text[]

-- 10. Updated resolve_due_marches (Defender Hospital-First casualties + Conquest Site capture)
CREATE OR REPLACE FUNCTION public.resolve_due_marches()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := timezone('utc', now());
  v_gather_start timestamptz;
  v_gather_end timestamptz;
  v_return_start timestamptz;
  v_rally public.world_rallies%ROWTYPE;
  v_march public.world_marches%ROWTYPE;
  v_occ_march public.world_marches%ROWTYPE;
  v_merged_units jsonb;
  v_leader_profile jsonb;
  v_att_profile jsonb;
  v_ox int;
  v_oy int;
  v_dist double precision;
  v_travel_secs int;
  v_return_secs int;
  v_target public.world_map_tiles%ROWTYPE;
  v_has_target boolean := false;
  v_is_pvp_hq boolean := false;
  v_is_pvp_field boolean := false;
  v_is_pvp_defender boolean := false;
  v_entry jsonb;
  v_ut text;
  v_tier int;
  v_cnt int;
  v_st record;
  v_att_sci jsonb;
  v_att_vip jsonb;
  v_att_gear jsonb := '{}'::jsonb;
  v_att_hero jsonb := '{}'::jsonb;
  v_def_sci jsonb := '{}'::jsonb;
  v_def_gear jsonb := '{}'::jsonb;
  v_def_hero jsonb := '{}'::jsonb;
  v_att_city_atk_bps int := 0;
  v_att_city_def_bps int := 0;
  v_def_city_atk_bps int := 0;
  v_def_city_def_bps int := 0;
  v_spy_blocked boolean := false;
  v_spy_troops jsonb := '[]'::jsonb;
  v_spy_total_troops int := 0;
  v_spy_total_power bigint := 0;
  v_att_power numeric := 0;
  v_att_power_lost bigint := 0;
  v_att_load bigint := 0;
  v_def_power numeric := 0;
  v_def_power_lost bigint := 0;
  v_camp_troops_cnt int := 0;
  v_camp_power bigint := 0;
  v_def_dominant_type text := 'infantry';
  v_att_dominant_type text := 'infantry';
  v_att_max_cnt int := -1;
  v_def_max_cnt int := -1;
  v_def_stack record;
  v_trap_power numeric := 0;
  v_traps_triggered int := 0;
  v_traps_lost int := 0;
  v_def_defense public.player_city_defenses%ROWTYPE;
  v_def_profile jsonb;
  v_def_storage_lvl int := 0;
  v_caps record;
  v_def_cash bigint := 0;
  v_def_food bigint := 0;
  v_def_iron bigint := 0;
  v_def_oil bigint := 0;
  v_avail_cash bigint := 0;
  v_avail_food bigint := 0;
  v_avail_iron bigint := 0;
  v_avail_oil bigint := 0;
  v_avail_sum bigint := 0;
  v_loot_cash bigint := 0;
  v_loot_food bigint := 0;
  v_loot_iron bigint := 0;
  v_loot_oil bigint := 0;
  v_gather_amt bigint := 0;
  v_gather_cap bigint := 0;
  v_gather_spd_bps int := 0;
  v_gather_rate numeric := 10;
  v_gather_secs int := 30;
  v_def_keep bigint := 0;
  v_plunder bigint := 0;
  v_outcome text;
  v_att_loss_ratio double precision;
  v_def_loss_ratio double precision;
  v_surviving jsonb;
  v_def_surviving jsonb;
  v_att_sent int := 0;
  v_att_survived int := 0;
  v_att_wounded int := 0;
  v_att_dead int := 0;
  v_def_sent int := 0;
  v_def_survived int := 0;
  v_def_wounded int := 0;
  v_def_dead int := 0;
  v_att_hosp_cap int := 220;
  v_att_hosp_used int := 0;
  v_def_hosp_cap int := 220;
  v_def_hosp_used int := 0;
  v_def_hosp_bps int := 0;
  v_att_hosp_bps int := 0;
  v_wounded_add int;
  v_att_eff_atk numeric := 0;
  v_att_eff_def numeric := 0;
  v_att_eff_vit numeric := 0;
  v_att_spd_sum numeric := 0;
  v_att_eva_sum numeric := 0;
  v_att_siege_share numeric := 0;
  v_def_eff_atk numeric := 0;
  v_def_eff_def numeric := 0;
  v_def_eff_vit numeric := 0;
  v_def_spd_sum numeric := 0;
  v_def_eva_sum numeric := 0;
  v_att_avg_spd double precision := 18;
  v_def_avg_spd double precision := 16;
  v_att_avg_eva double precision := 12;
  v_def_avg_eva double precision := 10;
  v_att_atk_vs_def double precision := 1.0;
  v_def_atk_vs_def double precision := 1.0;
  v_def_dodge_pct double precision := 0.0;
  v_att_dodge_pct double precision := 0.0;
  v_att_first_mult double precision := 1.0;
  v_def_first_mult double precision := 1.0;
  v_first_strike_side text := 'attacker';
  v_att_volley numeric := 0;
  v_def_volley numeric := 0;
  v_att_squads jsonb;
  v_def_squads jsonb;
  v_att_classes jsonb;
  v_def_classes jsonb;
  v_att_cls_sent int[];
  v_att_cls_surv int[];
  v_att_cls_wounded int[];
  v_att_cls_dead int[];
  v_def_cls_sent int[];
  v_def_cls_surv int[];
  v_def_cls_wounded int[];
  v_def_cls_dead int[];
  v_cls_names text[] := ARRAY['infantry', 'snipers', 'war_machines', 'cargo'];
  v_cls_idx int;
  v_hero_meta jsonb;
  v_sq_obj jsonb;
  v_hkey text;
  v_hero_xp_gain bigint := 0;
  v_att_buffs jsonb;
  v_def_buffs jsonb;
  v_details jsonb;
  v_def_details jsonb;
  v_rebel_rewards jsonb;
  v_drop_crystal text;
  v_crystal_keys text[] := ARRAY['crystal_red_lv1', 'crystal_blue_lv1', 'crystal_green_lv1', 'crystal_purple_lv1'];
  v_xp_gain bigint := 0;
  v_new_xp bigint := 0;
  v_new_cmd_lvl int := 1;
  v_alliance_tag text;
  v_resolved_count int := 0;
BEGIN
  -- 1. Transition due rallies into marches
  FOR v_rally IN
    SELECT * FROM public.world_rallies
    WHERE status = 'preparing' AND prep_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    SELECT COALESCE(jsonb_agg(e), '[]'::jsonb) INTO v_merged_units
    FROM public.world_rally_members rm
    CROSS JOIN LATERAL jsonb_array_elements(rm.units) AS e
    WHERE rm.rally_id = v_rally.id;

    SELECT to_jsonb(p) INTO v_leader_profile
    FROM public.player_profiles p
    WHERE p.id = v_rally.leader_user_id OR p.user_id = v_rally.leader_user_id
    LIMIT 1;
    v_ox := COALESCE(NULLIF(v_leader_profile->>'map_x', '')::int, 100);
    v_oy := COALESCE(NULLIF(v_leader_profile->>'map_y', '')::int, 100);
    v_dist := GREATEST(1.0, sqrt(power(v_rally.target_x - v_ox, 2) + power(v_rally.target_y - v_oy, 2)));
    v_travel_secs := GREATEST(5, LEAST(600, ROUND(v_dist * 6)::int));

    INSERT INTO public.world_marches (
      idempotency_key, owner_user_id, owner_name, march_type,
      origin_x, origin_y, target_x, target_y, target_label,
      units, departed_at, arrives_at, returns_at, status, rally_id
    )
    VALUES (
      gen_random_uuid(), v_rally.leader_user_id, v_rally.leader_name, 'rally',
      v_ox, v_oy, v_rally.target_x, v_rally.target_y, v_rally.target_label,
      v_merged_units, v_now,
      v_now + make_interval(secs => v_travel_secs),
      v_now + make_interval(secs => v_travel_secs * 2),
      'marching', v_rally.id
    );

    UPDATE public.world_rallies SET status = 'marching' WHERE id = v_rally.id;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 2B. Resolve arriving 'marching' marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'marching' AND arrives_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    v_att_power := 0; v_att_power_lost := 0; v_att_load := 0;
    v_def_power := 0; v_def_power_lost := 0;
    v_att_sent := 0; v_att_survived := 0; v_att_wounded := 0; v_att_dead := 0;
    v_def_sent := 0; v_def_survived := 0; v_def_wounded := 0; v_def_dead := 0;
    v_traps_triggered := 0; v_traps_lost := 0;
    v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
    v_att_eff_atk := 0; v_att_eff_def := 0; v_att_eff_vit := 0;
    v_att_spd_sum := 0; v_att_eva_sum := 0; v_att_siege_share := 0;
    v_def_eff_atk := 0; v_def_eff_def := 0; v_def_eff_vit := 0;
    v_def_spd_sum := 0; v_def_eva_sum := 0;
    v_att_max_cnt := -1; v_att_dominant_type := 'infantry';
    v_def_max_cnt := -1; v_def_dominant_type := 'infantry';
    v_att_squads := '[]'::jsonb; v_def_squads := '[]'::jsonb;
    v_att_classes := '[]'::jsonb; v_def_classes := '[]'::jsonb;
    v_att_cls_sent := ARRAY[0, 0, 0, 0]; v_att_cls_surv := ARRAY[0, 0, 0, 0];
    v_att_cls_wounded := ARRAY[0, 0, 0, 0]; v_att_cls_dead := ARRAY[0, 0, 0, 0];
    v_def_cls_sent := ARRAY[0, 0, 0, 0]; v_def_cls_surv := ARRAY[0, 0, 0, 0];
    v_def_cls_wounded := ARRAY[0, 0, 0, 0]; v_def_cls_dead := ARRAY[0, 0, 0, 0];
    v_rebel_rewards := NULL;
    v_def_profile := NULL;
    v_occ_march := NULL;
    v_def_defense := NULL;
    v_trap_power := 0;
    v_def_dodge_pct := 0.0;
    v_att_dodge_pct := 0.0;
    v_att_first_mult := 1.0;
    v_def_first_mult := 1.0;
    v_first_strike_side := 'attacker';
    v_att_avg_spd := 18;
    v_def_avg_spd := 16;
    v_att_avg_eva := 12;
    v_def_avg_eva := 10;
    v_is_pvp_hq := false;
    v_is_pvp_field := false;
    v_is_pvp_defender := false;

    SELECT to_jsonb(p) INTO v_att_profile
    FROM public.player_profiles p WHERE p.id = v_march.owner_user_id OR p.user_id = v_march.owner_user_id LIMIT 1;

    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_vip := CASE WHEN to_regprocedure('public.get_player_vip_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_vip_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_gear := public.get_player_combat_gear_bonuses(v_march.owner_user_id);
    v_att_hero := public.compute_heroes_combat_bonuses(v_march.owner_user_id, v_march.hero_keys, false);

    SELECT * INTO v_target
    FROM public.world_map_tiles t
    WHERE t.x = v_march.target_x AND t.y = v_march.target_y
    FOR UPDATE;
    v_has_target := FOUND;

    -- Camp (Occupy empty tile) branch -> set up camp banner on empty tile
    IF v_march.march_type = 'camp' THEN
      IF v_has_target OR (v_march.target_x BETWEEN 99 AND 101 AND v_march.target_y BETWEEN 99 AND 101) THEN
        v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
        v_return_secs := GREATEST(5, LEAST(600, ROUND(v_dist * 6)::int));
        UPDATE public.world_marches
        SET status = 'returning',
            arrives_at = v_now,
            returns_at = v_now + make_interval(secs => v_return_secs)
        WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_camp_troops_cnt := 0;
      v_camp_power := 0;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units) LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt > 0 THEN
          SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
          v_camp_troops_cnt := v_camp_troops_cnt + v_cnt;
          v_camp_power := v_camp_power + (v_st.power::bigint * v_cnt);
        END IF;
      END LOOP;

      v_alliance_tag := NULL;
      IF NULLIF(v_att_profile->>'alliance_id', '') IS NOT NULL AND to_regclass('public.alliances') IS NOT NULL THEN
        EXECUTE 'SELECT a.tag FROM public.alliances a WHERE a.id = $1 LIMIT 1'
          INTO v_alliance_tag USING (v_att_profile->>'alliance_id')::uuid;
      END IF;

      INSERT INTO public.world_map_tiles (
        x, y, tile_type, level,
        owner_user_id, owner_name, owner_power, alliance_tag,
        occupying_march_id, occupying_user_id, occupying_owner_name, occupying_alliance_tag,
        occupying_ends_at, metadata
      )
      VALUES (
        v_march.target_x, v_march.target_y, 'camp', 1,
        v_march.owner_user_id, v_march.owner_name, v_camp_power, v_alliance_tag,
        v_march.id, v_march.owner_user_id, v_march.owner_name, v_alliance_tag,
        NULL, jsonb_build_object('troops_count', v_camp_troops_cnt, 'started_at', v_now)
      );

      UPDATE public.world_marches
      SET status = 'camping',
          arrives_at = v_now
      WHERE id = v_march.id;

      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Spy march branch (Detailed troops breakdown + Anti-Spy protection)
    IF v_march.march_type = 'spy' THEN
      v_def_cash := 0; v_def_food := 0; v_def_iron := 0; v_def_oil := 0;
      v_def_storage_lvl := 0;
      v_spy_blocked := false;
      v_spy_troops := '[]'::jsonb;
      v_spy_total_troops := 0;
      v_spy_total_power := 0;
      v_def_defense := NULL;

      IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
        SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
        IF (NULLIF(v_def_profile->>'anti_spy_ends_at', '')::timestamptz IS NOT NULL AND (v_def_profile->>'anti_spy_ends_at')::timestamptz > v_now)
           OR (NULLIF(v_def_profile->>'shield_ends_at', '')::timestamptz IS NOT NULL AND (v_def_profile->>'shield_ends_at')::timestamptz > v_now) THEN
          v_spy_blocked := true;
        ELSE
          SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
          FROM public.player_buildings b
          WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
          SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);
          v_def_cash := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0) - v_caps.safe_cash);
          v_def_food := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0) - v_caps.safe_food);
          v_def_iron := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0) - v_caps.safe_iron);
          v_def_oil := GREATEST(0, COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0) - v_caps.safe_oil);
          v_def_defense := public.ensure_defense_row(v_target.owner_user_id);

          FOR v_def_stack IN
            SELECT u.unit_type, u.tier, u.ready_count
            FROM public.player_units u
            WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
            ORDER BY u.unit_type, u.tier DESC
          LOOP
            SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
            v_spy_total_troops := v_spy_total_troops + v_def_stack.ready_count;
            v_spy_total_power := v_spy_total_power + (v_st.power::bigint * v_def_stack.ready_count);
            v_spy_troops := v_spy_troops || jsonb_build_array(
              jsonb_build_object(
                'unit_type', v_def_stack.unit_type,
                'tier', v_def_stack.tier,
                'count', v_def_stack.ready_count,
                'power', (v_st.power::bigint * v_def_stack.ready_count)
              )
            );
          END LOOP;
        END IF;
      ELSIF v_has_target AND v_target.occupying_march_id IS NOT NULL THEN
        SELECT * INTO v_occ_march
        FROM public.world_marches
        WHERE id = v_target.occupying_march_id AND status IN ('gathering', 'camping');
        IF FOUND THEN
          SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_occ_march.owner_user_id OR p.user_id = v_occ_march.owner_user_id LIMIT 1;
          IF NULLIF(v_def_profile->>'anti_spy_ends_at', '')::timestamptz IS NOT NULL AND (v_def_profile->>'anti_spy_ends_at')::timestamptz > v_now THEN
            v_spy_blocked := true;
          ELSE
            FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
            LOOP
              v_ut := public._normalize_unit_class(v_entry->>'unit_type');
              v_tier := (v_entry->>'tier')::int;
              v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
              IF v_cnt <= 0 THEN CONTINUE; END IF;
              SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
              v_spy_total_troops := v_spy_total_troops + v_cnt;
              v_spy_total_power := v_spy_total_power + (v_st.power::bigint * v_cnt);
              v_spy_troops := v_spy_troops || jsonb_build_array(
                jsonb_build_object(
                  'unit_type', v_ut,
                  'tier', v_tier,
                  'count', v_cnt,
                  'power', (v_st.power::bigint * v_cnt)
                )
              );
            END LOOP;
          END IF;
        END IF;
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(0);
      ELSE
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(0);
      END IF;

      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome, details
      )
      VALUES (
        v_march.owner_user_id, 'spy',
        CASE WHEN v_spy_blocked THEN 'فشل استطلاع (مضاد تجسس): ' || v_march.target_label
             ELSE 'تقرير استطلاع: ' || v_march.target_label END,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_spy_blocked THEN 'blocked' ELSE 'intel' END,
        CASE WHEN v_spy_blocked THEN
          jsonb_build_object(
            'kingdom_code', 'K1',
            'anti_spy_blocked', true,
            'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
            'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
            'tile_type', COALESCE(v_target.tile_type, 'empty'),
            'level', COALESCE(v_target.level, 1)
          )
        ELSE
          jsonb_build_object(
            'kingdom_code', 'K1',
            'anti_spy_blocked', false,
            'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
            'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
            'tile_type', COALESCE(v_target.tile_type, 'empty'),
            'level', COALESCE(v_target.level, 1),
            'camp_troops', COALESCE(NULLIF(v_target.metadata->>'troops_count', '')::int, 0),
            'troops', v_spy_troops,
            'total_troops', v_spy_total_troops,
            'total_power', v_spy_total_power,
            'unvaulted_cash', v_def_cash,
            'exposed_food', v_def_food,
            'exposed_iron', v_def_iron,
            'exposed_oil', v_def_oil,
            'safe_cash', COALESCE(v_caps.safe_cash, 0),
            'safe_food', COALESCE(v_caps.safe_food, 0),
            'safe_iron', COALESCE(v_caps.safe_iron, 0),
            'safe_oil', COALESCE(v_caps.safe_oil, 0),
            'vault_cash', COALESCE(v_def_defense.vault_cash, 0),
            'wall_level', COALESCE(v_def_defense.wall_level, 1),
            'traps_total', COALESCE(v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps, 0)
          )
        END
      );

      UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Gather march branch -> transition into TIMED 'gathering' status!
    IF v_march.march_type = 'gather' THEN
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
      LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + (COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_load_bps', '')::int, 0))::numeric / 10000.0))::bigint;
      END LOOP;

      IF NOT v_has_target OR (v_target.occupying_user_id IS NOT NULL AND v_target.occupying_user_id <> v_march.owner_user_id
         AND (v_target.occupying_ends_at IS NULL OR v_target.occupying_ends_at > v_now)) THEN
        UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_gather_cap := LEAST(v_att_load, GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)));
      IF v_gather_cap <= 0 THEN
        UPDATE public.world_marches SET status = 'returning' WHERE id = v_march.id;
        v_resolved_count := v_resolved_count + 1;
        CONTINUE;
      END IF;

      v_gather_spd_bps := COALESCE(NULLIF(v_att_sci->>'sup_gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_vip->>'gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_gear->>'gather_speed_bps', '')::int, 0)
                        + COALESCE(NULLIF(v_att_hero->>'gather_speed_bps', '')::int, 0);
      v_gather_rate := (24.0 + (v_target.level::numeric * 4.0)) * (1.0 + v_gather_spd_bps::numeric / 10000.0);
      v_gather_secs := GREATEST(15, LEAST(14400, CEIL(v_gather_cap::numeric / GREATEST(1.0, v_gather_rate))::int));
      v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
      v_return_secs := GREATEST(3, LEAST(3600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
      v_gather_start := LEAST(v_now, COALESCE(v_march.arrives_at, v_now));
      v_gather_end := v_gather_start + make_interval(secs => v_gather_secs);

      v_alliance_tag := NULL;
      IF NULLIF(v_att_profile->>'alliance_id', '') IS NOT NULL AND to_regclass('public.alliances') IS NOT NULL THEN
        EXECUTE 'SELECT a.tag FROM public.alliances a WHERE a.id = $1 LIMIT 1'
          INTO v_alliance_tag USING (v_att_profile->>'alliance_id')::uuid;
      END IF;

      UPDATE public.world_map_tiles
      SET occupying_march_id = v_march.id,
          occupying_user_id = v_march.owner_user_id,
          occupying_owner_name = v_march.owner_name,
          occupying_alliance_tag = v_alliance_tag,
          occupying_ends_at = v_gather_end,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      UPDATE public.world_marches
      SET status = 'gathering',
          gathering_started_at = v_gather_start,
          gathering_ends_at = v_gather_end,
          gather_rate_per_sec = ROUND(v_gather_rate, 3),
          target_resource_cap = v_gather_cap,
          returns_at = v_gather_end + make_interval(secs => v_return_secs)
      WHERE id = v_march.id;

      v_resolved_count := v_resolved_count + 1;
      CONTINUE;
    END IF;

    -- Fetch defender research, active gear + crystals, and Garrison/March heroes upfront
    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_is_pvp_hq := true;
      v_is_pvp_defender := true;
      v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
        THEN public.get_player_research_bonuses(v_target.owner_user_id) ELSE '{}'::jsonb END;
      v_def_gear := public.get_player_combat_gear_bonuses(v_target.owner_user_id);
      v_def_hero := public.compute_heroes_combat_bonuses(v_target.owner_user_id, NULL, true);
    ELSIF v_has_target
          AND v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant', 'camp')
          AND v_target.occupying_march_id IS NOT NULL
          AND v_target.occupying_user_id IS NOT NULL
          AND v_target.occupying_user_id <> v_march.owner_user_id THEN
      SELECT * INTO v_occ_march
      FROM public.world_marches
      WHERE id = v_target.occupying_march_id
        AND status IN ('gathering', 'camping')
      FOR UPDATE;
      IF v_occ_march.id IS NOT NULL THEN
        v_is_pvp_field := true;
        v_is_pvp_defender := true;
        v_def_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
          THEN public.get_player_research_bonuses(v_occ_march.owner_user_id) ELSE '{}'::jsonb END;
        v_def_gear := public.get_player_combat_gear_bonuses(v_occ_march.owner_user_id);
        v_def_hero := public.compute_heroes_combat_bonuses(v_occ_march.owner_user_id, v_occ_march.hero_keys, false);
      ELSE
        v_def_sci := '{}'::jsonb;
        v_def_gear := '{}'::jsonb;
        v_def_hero := '{}'::jsonb;
      END IF;
    ELSE
      v_def_sci := '{}'::jsonb;
      v_def_gear := '{}'::jsonb;
      v_def_hero := '{}'::jsonb;
    END IF;

    -- Compute active City Attack & Defense buffs for attacker
    v_att_city_atk_bps := CASE
      WHEN NULLIF(v_att_profile->>'attack_boost_ends_at', '')::timestamptz IS NOT NULL
           AND (v_att_profile->>'attack_boost_ends_at')::timestamptz > v_now
      THEN GREATEST(0, COALESCE(NULLIF(v_att_profile->>'attack_boost_bps', '')::int, 0))
      ELSE 0
    END;
    v_att_city_def_bps := CASE
      WHEN NULLIF(v_att_profile->>'defense_boost_ends_at', '')::timestamptz IS NOT NULL
           AND (v_att_profile->>'defense_boost_ends_at')::timestamptz > v_now
      THEN GREATEST(0, COALESCE(NULLIF(v_att_profile->>'defense_boost_bps', '')::int, 0))
      ELSE 0
    END;
    v_def_city_atk_bps := 0;
    v_def_city_def_bps := 0;

    -- Compute attacker 5-stat totals
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);

      v_att_sent := v_att_sent + v_cnt;
      IF v_cnt > v_att_max_cnt THEN
        v_att_max_cnt := v_cnt;
        v_att_dominant_type := v_ut;
      END IF;
      IF v_ut = 'cargo' THEN
        v_att_siege_share := v_att_siege_share + v_cnt;
      END IF;

      v_att_load := v_att_load + ROUND((v_st.load_capacity::numeric * v_cnt) * (1.0 + (COALESCE(NULLIF(v_att_sci->>'eco_cargo_load_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_load_bps', '')::int, 0))::numeric / 10000.0))::bigint;
      v_att_power := v_att_power + (v_st.power::numeric * v_cnt);

      DECLARE
        v_a_atk_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_attack_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_attack_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_attack_bps'), '')::int, 0)
                         + v_att_city_atk_bps
                         + (CASE WHEN v_ut = 'cargo' THEN COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0) ELSE 0 END)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_attack_bps'), '')::int, 0);
        v_a_def_bps int := COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_defense_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_defense_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_defense_bps'), '')::int, 0)
                         + v_att_city_def_bps
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_defense_bps', '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
        v_a_vit_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_vitality_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
        v_a_spd_bps int := COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_sci->>(v_ut || '_speed_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_speed_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0);
        v_a_eva_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_evasion_bps'), '')::int, 0)
                         + COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0)
                         + COALESCE(NULLIF(v_att_hero->>(v_ut || '_evasion_bps'), '')::int, 0)
                         - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
      BEGIN
        v_att_eff_atk := v_att_eff_atk + (v_st.attack * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_atk_bps::numeric / 10000.0);
        v_att_eff_def := v_att_eff_def + (v_st.defense * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_def_bps::numeric / 10000.0);
        v_att_eff_vit := v_att_eff_vit + (v_st.vitality * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_a_vit_bps::numeric / 10000.0);
        v_att_spd_sum := v_att_spd_sum + (v_st.speed * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_a_spd_bps::numeric / 10000.0);
        v_att_eva_sum := v_att_eva_sum + (v_st.evasion * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_a_eva_bps::numeric / 10000.0);
      END;
    END LOOP;

    v_att_avg_spd := CASE WHEN v_att_sent > 0 THEN (v_att_spd_sum / v_att_sent)::double precision ELSE 18.0 END;
    v_att_avg_eva := CASE WHEN v_att_sent > 0 THEN (v_att_eva_sum / v_att_sent)::double precision ELSE 12.0 END;

    -- Case 1: PvP HQ Attack
    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_target.owner_user_id OR p.user_id = v_target.owner_user_id LIMIT 1;
      v_def_defense := public.ensure_defense_row(v_target.owner_user_id);
      v_def_city_atk_bps := CASE
        WHEN NULLIF(v_def_profile->>'attack_boost_ends_at', '')::timestamptz IS NOT NULL
             AND (v_def_profile->>'attack_boost_ends_at')::timestamptz > v_now
        THEN GREATEST(0, COALESCE(NULLIF(v_def_profile->>'attack_boost_bps', '')::int, 0))
        ELSE 0
      END;
      v_def_city_def_bps := CASE
        WHEN NULLIF(v_def_profile->>'defense_boost_ends_at', '')::timestamptz IS NOT NULL
             AND (v_def_profile->>'defense_boost_ends_at')::timestamptz > v_now
        THEN GREATEST(0, COALESCE(NULLIF(v_def_profile->>'defense_boost_bps', '')::int, 0))
        ELSE 0
      END;

      FOR v_def_stack IN SELECT u.unit_type, u.tier, u.ready_count FROM public.player_units u WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0 LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_def_sent := v_def_sent + v_def_stack.ready_count;
        IF v_def_stack.ready_count > v_def_max_cnt THEN v_def_max_cnt := v_def_stack.ready_count; v_def_dominant_type := v_def_stack.unit_type; END IF;
        v_def_power := v_def_power + (v_st.power::numeric * v_def_stack.ready_count);

        DECLARE
          v_d_atk_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_attack_bps'), '')::int, 0)
                           + v_def_city_atk_bps
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_attack_bps'), '')::int, 0);
          v_d_def_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_defense_bps'), '')::int, 0)
                           + v_def_city_def_bps
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_def_stack.unit_type || '_defense_bps'), '')::int, 0);
          v_d_vit_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_vitality_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_d_spd_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_speed_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_d_eva_bps int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                           + COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0)
                           + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_evasion_bps'), '')::int, 0)
                           - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_atk_bps::numeric / 10000.0);
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_def_bps::numeric / 10000.0);
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_def_stack.ready_count)::numeric * GREATEST(0.35::numeric, 1.0 + v_d_vit_bps::numeric / 10000.0);
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_d_spd_bps::numeric / 10000.0);
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_def_stack.ready_count)::numeric * GREATEST(0.45::numeric, 1.0 + v_d_eva_bps::numeric / 10000.0);
        END;
      END LOOP;

      v_def_eff_def := v_def_eff_def + (v_def_defense.wall_level * 220)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0)::numeric / 10000.0) / (1.0 + CASE WHEN v_att_sent > 0 THEN (v_att_siege_share / v_att_sent) * 0.45 ELSE 0.0 END);
      v_def_eff_vit := v_def_eff_vit + (v_def_defense.wall_level * 480)::numeric;

      v_trap_power := ((v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps) * 28)::numeric * (1.0 + COALESCE(NULLIF(v_def_sci->>'def_traps_power_bps', '')::int, 0)::numeric / 10000.0);
      v_traps_triggered := LEAST(
        v_def_defense.anti_armor_traps + v_def_defense.anti_sniper_traps + v_def_defense.anti_infantry_traps,
        GREATEST(0, (v_att_sent / 4))
      );

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 10.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, ((v_def_eff_atk::double precision + v_trap_power::double precision) / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker'; v_att_first_mult := 1.08; v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender'; v_att_first_mult := 0.94; v_def_first_mult := 1.08;
      END IF;

      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_att_avg_eva / GREATEST(1.0, v_att_avg_eva + v_def_avg_spd * 1.45)) * 0.65));

      v_att_volley := (v_att_eff_atk * public.compute_counter_multiplier(v_att_dominant_type, v_def_dominant_type) * v_att_atk_vs_def::numeric * v_att_first_mult::numeric * (1.0 - v_def_dodge_pct)::numeric);
      v_def_volley := ((v_def_eff_atk + v_trap_power) * public.compute_counter_multiplier(v_def_dominant_type, v_att_dominant_type) * v_def_atk_vs_def::numeric * v_def_first_mult::numeric * (1.0 - v_att_dodge_pct)::numeric);

      v_def_power := GREATEST(100, v_def_power + v_trap_power);
      v_att_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_def_volley::double precision / GREATEST(100.0, v_att_eff_vit::double precision * 1.35)) * 0.42));
      v_def_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_att_volley::double precision / GREATEST(100.0, v_def_eff_vit::double precision * 1.35)) * 0.42));

      IF v_att_volley >= v_def_volley THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(v_att_loss_ratio, 0.35);
        v_def_loss_ratio := GREATEST(v_def_loss_ratio, 0.25);

        SELECT COALESCE(MAX(b.level), 0)::int INTO v_def_storage_lvl
        FROM public.player_buildings b WHERE b.user_id = v_target.owner_user_id AND b.building_key = 'storage';
        SELECT * INTO v_caps FROM public.compute_storage_safe_caps(v_def_storage_lvl);

        v_def_cash := COALESCE(NULLIF(v_def_profile->>'cash', '')::bigint, 0);
        v_def_food := COALESCE(NULLIF(v_def_profile->>'food', '')::bigint, 0);
        v_def_iron := COALESCE(NULLIF(v_def_profile->>'iron', '')::bigint, 0);
        v_def_oil := COALESCE(NULLIF(v_def_profile->>'oil', '')::bigint, 0);

        v_avail_cash := FLOOR(GREATEST(0, v_def_cash - v_caps.safe_cash)::numeric * 0.25::numeric)::bigint;
        v_avail_food := FLOOR(GREATEST(0, v_def_food - v_caps.safe_food)::numeric * 0.25::numeric)::bigint;
        v_avail_iron := FLOOR(GREATEST(0, v_def_iron - v_caps.safe_iron)::numeric * 0.25::numeric)::bigint;
        v_avail_oil := FLOOR(GREATEST(0, v_def_oil - v_caps.safe_oil)::numeric * 0.25::numeric)::bigint;
        v_avail_sum := v_avail_cash + v_avail_food + v_avail_iron + v_avail_oil;

        IF v_avail_sum <= 0 OR v_att_load <= 0 THEN
          v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
        ELSIF v_avail_sum <= v_att_load THEN
          v_loot_cash := v_avail_cash; v_loot_food := v_avail_food; v_loot_iron := v_avail_iron; v_loot_oil := v_avail_oil;
        ELSE
          v_loot_cash := FLOOR((v_avail_cash::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_food := FLOOR((v_avail_food::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_iron := FLOOR((v_avail_iron::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
          v_loot_oil := FLOOR((v_avail_oil::numeric / v_avail_sum::numeric) * v_att_load::numeric)::bigint;
        END IF;

        IF (v_loot_cash + v_loot_food + v_loot_iron + v_loot_oil) > 0 THEN
          UPDATE public.player_profiles
          SET cash = GREATEST(0, cash - v_loot_cash),
              food = GREATEST(0, food - v_loot_food),
              iron = GREATEST(0, iron - v_loot_iron),
              oil = GREATEST(0, oil - v_loot_oil)
          WHERE id = v_target.owner_user_id OR user_id = v_target.owner_user_id;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := GREATEST(v_att_loss_ratio, 0.30);
        v_def_loss_ratio := LEAST(v_def_loss_ratio, 0.30);
      END IF;

      v_traps_lost :=
        (v_def_defense.anti_armor_traps - FLOOR(v_def_defense.anti_armor_traps * 0.8)::int)
        + (v_def_defense.anti_sniper_traps - FLOOR(v_def_defense.anti_sniper_traps * 0.8)::int)
        + (v_def_defense.anti_infantry_traps - FLOOR(v_def_defense.anti_infantry_traps * 0.8)::int);

      UPDATE public.player_city_defenses
      SET anti_armor_traps = FLOOR(anti_armor_traps * 0.8)::int,
          anti_sniper_traps = FLOOR(anti_sniper_traps * 0.8)::int,
          anti_infantry_traps = FLOOR(anti_infantry_traps * 0.8)::int,
          updated_at = v_now
      WHERE user_id = v_target.owner_user_id;

      v_def_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      v_def_hosp_cap := ROUND((1000 + v_def_defense.emergency_center_level * 2500)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int;
      SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_def_hosp_used FROM public.player_units WHERE user_id = v_target.owner_user_id;
      FOR v_def_stack IN
        SELECT u.id, u.unit_type, u.tier, u.ready_count, u.wounded_count
        FROM public.player_units u
        WHERE u.user_id = v_target.owner_user_id AND u.ready_count > 0
        FOR UPDATE
      LOOP
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_def_stack.unit_type, v_def_stack.tier);
        v_cls_idx := CASE v_def_stack.unit_type WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;
        DECLARE
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_def_stack.unit_type || '_hp_bps'), '')::int, 0)
                     + COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_hero->>(v_def_stack.unit_type || '_vitality_bps'), '')::int, 0)
                     - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_eff_dl double precision := v_def_loss_ratio / GREATEST(0.35::double precision, 1.0 + v_dhp::double precision / 10000.0);
          v_lost_d int := LEAST(v_def_stack.ready_count, FLOOR(v_def_stack.ready_count * v_eff_dl)::int);
          v_surv_d int := GREATEST(0, v_def_stack.ready_count - v_lost_d);
          v_w_room_d int := GREATEST(0, v_def_hosp_cap - v_def_hosp_used);
          v_wounded_d int := LEAST(v_lost_d, v_w_room_d);
          v_dead_d int := GREATEST(0, v_lost_d - v_wounded_d);
        BEGIN
          v_wounded_add := v_wounded_d;
          IF v_lost_d > 0 THEN
            UPDATE public.player_units
            SET ready_count = ready_count - v_lost_d,
                wounded_count = wounded_count + v_wounded_add,
                updated_at = v_now
            WHERE id = v_def_stack.id;
            v_def_power_lost := v_def_power_lost + (v_st.power::bigint * v_lost_d);
          END IF;
          v_def_hosp_used := v_def_hosp_used + v_wounded_add;
          v_def_wounded := v_def_wounded + v_wounded_add;
          v_def_dead := v_def_dead + v_dead_d;
          v_def_survived := v_def_survived + v_surv_d;

          v_def_cls_sent[v_cls_idx] := v_def_cls_sent[v_cls_idx] + v_def_stack.ready_count;
          v_def_cls_surv[v_cls_idx] := v_def_cls_surv[v_cls_idx] + v_surv_d;
          v_def_cls_wounded[v_cls_idx] := v_def_cls_wounded[v_cls_idx] + v_wounded_add;
          v_def_cls_dead[v_cls_idx] := v_def_cls_dead[v_cls_idx] + v_dead_d;

          v_hero_meta := public._resolve_hero_for_unit_class(v_target.owner_user_id, v_def_stack.unit_type, NULL, true);
          v_sq_obj := jsonb_build_object('unit_type', v_def_stack.unit_type, 'tier', v_def_stack.tier, 'sent', v_def_stack.ready_count, 'survived', v_surv_d, 'wounded', v_wounded_add, 'dead', v_dead_d, 'kills', 0);
          IF v_hero_meta IS NOT NULL THEN
            v_sq_obj := v_sq_obj || v_hero_meta;
          END IF;
          v_def_squads := v_def_squads || jsonb_build_array(v_sq_obj);
        END;
      END LOOP;

    -- Case 2: Occupied Resource Tile or Player Camp PvP Field Battle
    ELSIF v_has_target
          AND v_target.tile_type IN ('oil_well', 'mineral_mine', 'farmland', 'power_plant', 'camp')
          AND v_occ_march.id IS NOT NULL THEN
      SELECT to_jsonb(p) INTO v_def_profile FROM public.player_profiles p WHERE p.id = v_occ_march.owner_user_id OR p.user_id = v_occ_march.owner_user_id LIMIT 1;
      v_def_city_atk_bps := CASE
        WHEN NULLIF(v_def_profile->>'attack_boost_ends_at', '')::timestamptz IS NOT NULL
             AND (v_def_profile->>'attack_boost_ends_at')::timestamptz > v_now
        THEN GREATEST(0, COALESCE(NULLIF(v_def_profile->>'attack_boost_bps', '')::int, 0))
        ELSE 0
      END;
      v_def_city_def_bps := CASE
        WHEN NULLIF(v_def_profile->>'defense_boost_ends_at', '')::timestamptz IS NOT NULL
             AND (v_def_profile->>'defense_boost_ends_at')::timestamptz > v_now
        THEN GREATEST(0, COALESCE(NULLIF(v_def_profile->>'defense_boost_bps', '')::int, 0))
        ELSE 0
      END;

      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
      LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_def_sent := v_def_sent + v_cnt;
        IF v_cnt > v_def_max_cnt THEN v_def_max_cnt := v_cnt; v_def_dominant_type := v_ut; END IF;
        v_def_power := v_def_power + (v_st.power::numeric * v_cnt);

        DECLARE
          v_da_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_attack_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_attack_bps'), '')::int, 0) + v_def_city_atk_bps - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_ut || '_attack_bps'), '')::int, 0);
          v_dd_bps int := COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_defense_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_defense_bps'), '')::int, 0) + v_def_city_def_bps - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>('debuff_enemy_' || v_ut || '_defense_bps'), '')::int, 0);
          v_dv_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_vitality_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_ds_bps int := COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>(v_ut || '_speed_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_speed_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0);
          v_de_bps int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_evasion_bps'), '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>(v_ut || '_evasion_bps'), '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0);
        BEGIN
          v_def_eff_atk := v_def_eff_atk + (v_st.attack * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_da_bps::numeric / 10000.0);
          v_def_eff_def := v_def_eff_def + (v_st.defense * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_dd_bps::numeric / 10000.0);
          v_def_eff_vit := v_def_eff_vit + (v_st.vitality * v_cnt)::numeric * GREATEST(0.35::numeric, 1.0 + v_dv_bps::numeric / 10000.0);
          v_def_spd_sum := v_def_spd_sum + (v_st.speed * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_ds_bps::numeric / 10000.0);
          v_def_eva_sum := v_def_eva_sum + (v_st.evasion * v_cnt)::numeric * GREATEST(0.45::numeric, 1.0 + v_de_bps::numeric / 10000.0);
        END;
      END LOOP;

      v_def_avg_spd := CASE WHEN v_def_sent > 0 THEN (v_def_spd_sum / v_def_sent)::double precision ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_def_sent > 0 THEN (v_def_eva_sum / v_def_sent)::double precision ELSE 12.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      v_def_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_def_eff_atk::double precision / GREATEST(1.0, v_att_eff_def::double precision)) * 0.72));

      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker'; v_att_first_mult := 1.08; v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender'; v_att_first_mult := 0.94; v_def_first_mult := 1.08;
      END IF;

      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_att_avg_eva / GREATEST(1.0, v_att_avg_eva + v_def_avg_spd * 1.45)) * 0.65));

      v_att_volley := (v_att_eff_atk * public.compute_counter_multiplier(v_att_dominant_type, v_def_dominant_type) * v_att_atk_vs_def::numeric * v_att_first_mult::numeric * (1.0 - v_def_dodge_pct)::numeric);
      v_def_volley := (v_def_eff_atk * public.compute_counter_multiplier(v_def_dominant_type, v_att_dominant_type) * v_def_atk_vs_def::numeric * v_def_first_mult::numeric * (1.0 - v_att_dodge_pct)::numeric);

      v_att_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_def_volley::double precision / GREATEST(100.0, v_att_eff_vit::double precision * 1.35)) * 0.42));
      v_def_loss_ratio := LEAST(0.65, GREATEST(0.05, (v_att_volley::double precision / GREATEST(100.0, v_def_eff_vit::double precision * 1.35)) * 0.42));

      IF v_att_volley >= v_def_volley THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(v_att_loss_ratio, 0.35);
        v_def_loss_ratio := GREATEST(v_def_loss_ratio, 0.28);
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := GREATEST(v_att_loss_ratio, 0.30);
        v_def_loss_ratio := LEAST(v_def_loss_ratio, 0.25);
      END IF;

      v_def_hosp_bps := COALESCE(NULLIF(v_def_sci->>'sup_hospital_cap_bps', '')::int, 0);
      SELECT COALESCE(ROUND((1000 + COALESCE(d.emergency_center_level, 1) * 2500)::numeric * (1.0 + v_def_hosp_bps::numeric / 10000.0))::int, 3500)
      INTO v_def_hosp_cap FROM public.player_city_defenses d WHERE d.user_id = v_occ_march.owner_user_id;
      v_def_hosp_cap := COALESCE(v_def_hosp_cap, 220);
      SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_def_hosp_used FROM public.player_units WHERE user_id = v_occ_march.owner_user_id;

      v_def_surviving := '[]'::jsonb;
      FOR v_entry IN SELECT * FROM jsonb_array_elements(v_occ_march.units)
      LOOP
        v_ut := public._normalize_unit_class(v_entry->>'unit_type');
        v_tier := (v_entry->>'tier')::int;
        v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
        IF v_cnt <= 0 THEN CONTINUE; END IF;
        SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
        v_cls_idx := CASE v_ut WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;

        DECLARE
          v_dhp int := COALESCE(NULLIF(v_def_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                     + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0)
                     + COALESCE(NULLIF(v_def_hero->>(v_ut || '_vitality_bps'), '')::int, 0)
                     - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0);
          v_eff_dl double precision := v_def_loss_ratio / GREATEST(0.35::double precision, 1.0 + v_dhp::double precision / 10000.0);
          v_lost_d int := LEAST(v_cnt, FLOOR(v_cnt * v_eff_dl)::int);
          v_surv_d int := GREATEST(0, v_cnt - v_lost_d);
          v_w_room int := GREATEST(0, v_def_hosp_cap - v_def_hosp_used);
          v_w int := LEAST(FLOOR(v_lost_d * 0.65)::int, v_w_room);
          v_d int := GREATEST(0, v_lost_d - v_w);
        BEGIN
          v_def_hosp_used := v_def_hosp_used + v_w;
          v_def_wounded := v_def_wounded + v_w;
          v_def_dead := v_def_dead + v_d;
          v_def_survived := v_def_survived + v_surv_d;
          v_def_power_lost := v_def_power_lost + (v_st.power::bigint * v_lost_d);

          v_def_cls_sent[v_cls_idx] := v_def_cls_sent[v_cls_idx] + v_cnt;
          v_def_cls_surv[v_cls_idx] := v_def_cls_surv[v_cls_idx] + v_surv_d;
          v_def_cls_wounded[v_cls_idx] := v_def_cls_wounded[v_cls_idx] + v_w;
          v_def_cls_dead[v_cls_idx] := v_def_cls_dead[v_cls_idx] + v_d;

          v_hero_meta := public._resolve_hero_for_unit_class(v_occ_march.owner_user_id, v_ut, v_occ_march.hero_keys, false);
          v_sq_obj := jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_surv_d, 'wounded', v_w, 'dead', v_d, 'kills', 0);
          IF v_hero_meta IS NOT NULL THEN
            v_sq_obj := v_sq_obj || v_hero_meta;
          END IF;
          v_def_squads := v_def_squads || jsonb_build_array(v_sq_obj);

          UPDATE public.player_units
          SET marching_count = GREATEST(0, marching_count - v_lost_d),
              wounded_count = wounded_count + v_w,
              updated_at = v_now
          WHERE user_id = v_occ_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

          IF v_surv_d > 0 THEN
            v_def_surviving := v_def_surviving || jsonb_build_array(
              jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_surv_d)
            );
          END IF;
        END;
      END LOOP;

      IF v_outcome = 'victory' THEN
        IF v_target.tile_type = 'camp' THEN
          DELETE FROM public.world_map_tiles WHERE x = v_target.x AND y = v_target.y AND tile_type = 'camp';
          v_return_secs := GREATEST(5, LEAST(600, ROUND((GREATEST(1.0, sqrt(power(v_occ_march.target_x - v_occ_march.origin_x, 2) + power(v_occ_march.target_y - v_occ_march.origin_y, 2))) * 6) / (1.0 + ((COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
          IF v_def_survived > 0 THEN
            UPDATE public.world_marches
            SET status = 'returning',
                arrives_at = v_now,
                returns_at = v_now + make_interval(secs => v_return_secs),
                units = v_def_surviving
            WHERE id = v_occ_march.id;
          ELSE
            UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
          END IF;
        ELSE
          v_gather_amt := LEAST(
            GREATEST(0::bigint, COALESCE(v_occ_march.target_resource_cap, 0)),
            GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0)),
            GREATEST(0::bigint, FLOOR(EXTRACT(EPOCH FROM (v_now - COALESCE(v_occ_march.gathering_started_at, v_now))) * COALESCE(v_occ_march.gather_rate_per_sec, 0))::bigint)
          );
          v_def_keep := FLOOR(v_gather_amt::numeric * 0.5)::bigint;
          v_plunder := LEAST(v_att_load, GREATEST(0::bigint, v_gather_amt - v_def_keep));

          IF v_target.tile_type = 'farmland' THEN v_loot_food := v_plunder;
          ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_plunder;
          ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_plunder;
          ELSE v_loot_cash := v_plunder;
          END IF;

          UPDATE public.world_map_tiles
          SET resource_remaining = GREATEST(0, resource_remaining - (v_def_keep + v_plunder)),
              occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL,
              occupying_alliance_tag = NULL, occupying_ends_at = NULL, updated_at = v_now
          WHERE x = v_target.x AND y = v_target.y;

          IF GREATEST(0, COALESCE(v_target.resource_remaining, 0) - (v_def_keep + v_plunder)) <= 0 THEN
            PERFORM public._cleanup_and_respawn_resource_tile(v_target.x, v_target.y, v_target.tile_type, COALESCE(v_target.level, 1));
          END IF;

          v_return_secs := GREATEST(5, LEAST(600, ROUND((GREATEST(1.0, sqrt(power(v_occ_march.target_x - v_occ_march.origin_x, 2) + power(v_occ_march.target_y - v_occ_march.origin_y, 2))) * 7) / (1.0 + ((COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
          UPDATE public.world_marches
          SET status = 'returning',
              arrives_at = v_now,
              returns_at = v_now + make_interval(secs => v_return_secs),
              units = v_def_surviving,
              loot_cash = CASE WHEN v_target.tile_type = 'power_plant' THEN v_def_keep ELSE 0 END,
              loot_food = CASE WHEN v_target.tile_type = 'farmland' THEN v_def_keep ELSE 0 END,
              loot_iron = CASE WHEN v_target.tile_type = 'mineral_mine' THEN v_def_keep ELSE 0 END,
              loot_oil = CASE WHEN v_target.tile_type = 'oil_well' THEN v_def_keep ELSE 0 END
          WHERE id = v_occ_march.id;
        END IF;
      ELSE
        IF v_def_survived > 0 THEN
          UPDATE public.world_marches SET units = v_def_surviving WHERE id = v_occ_march.id;
          IF v_target.tile_type = 'camp' THEN
            UPDATE public.world_map_tiles
            SET owner_power = GREATEST(0, ROUND(v_def_power)::bigint - v_def_power_lost),
                metadata = COALESCE(metadata, '{}'::jsonb) || jsonb_build_object('troops_count', v_def_survived),
                updated_at = v_now
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
        ELSE
          IF v_target.tile_type = 'camp' THEN
            DELETE FROM public.world_map_tiles WHERE x = v_target.x AND y = v_target.y AND tile_type = 'camp';
          ELSE
            UPDATE public.world_map_tiles
            SET occupying_march_id = NULL, occupying_user_id = NULL, occupying_owner_name = NULL, occupying_alliance_tag = NULL, occupying_ends_at = NULL
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
          UPDATE public.world_marches SET status = 'completed', units = '[]'::jsonb WHERE id = v_occ_march.id;
        END IF;
      END IF;

    -- Case 3: NPC Rebel Camp Lv.1-30 / PvE Firm / Global Exchange / Unoccupied Tile
    ELSE
      v_def_power := CASE
        WHEN NOT v_has_target THEN 200
        WHEN v_target.tile_type = 'global_exchange' THEN 45000
        WHEN v_target.tile_type = 'rebel_camp' THEN GREATEST(400, (250 * v_target.level + 95 * v_target.level * v_target.level))
        ELSE GREATEST(300, COALESCE(v_target.owner_power, v_target.level * 650))
      END;
      v_def_eff_atk := v_def_power * 0.55;
      v_def_eff_def := v_def_power * 0.65;
      v_def_eff_vit := v_def_power * 1.40;
      v_def_sent := GREATEST(10, (v_def_power / 12)::int);
      v_def_avg_spd := CASE WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN (14.0 + v_target.level * 0.4) ELSE 16.0 END;
      v_def_avg_eva := CASE WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN (8.0 + v_target.level * 0.3) ELSE 10.0 END;

      v_att_atk_vs_def := LEAST(1.85, GREATEST(0.15, (v_att_eff_atk::double precision / GREATEST(1.0, v_def_eff_def::double precision)) * 0.72));
      IF v_att_avg_spd >= v_def_avg_spd THEN
        v_first_strike_side := 'attacker'; v_att_first_mult := 1.08; v_def_first_mult := 0.94;
      ELSE
        v_first_strike_side := 'defender'; v_att_first_mult := 0.94; v_def_first_mult := 1.08;
      END IF;
      v_def_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_def_avg_eva / GREATEST(1.0, v_def_avg_eva + v_att_avg_spd * 1.45)) * 0.65));
      v_att_dodge_pct := LEAST(0.45, GREATEST(0.0, (v_att_avg_eva / GREATEST(1.0, v_att_avg_eva + v_def_avg_spd * 1.45)) * 0.65));
      v_att_volley := v_att_eff_atk * v_att_atk_vs_def::numeric * (1.0 - v_def_dodge_pct)::numeric;

      IF v_att_power >= v_def_power OR v_att_volley >= v_def_eff_def THEN
        v_outcome := 'victory';
        v_att_loss_ratio := LEAST(0.25, GREATEST(0.04, (v_def_power::double precision / GREATEST(1.0, v_att_power::double precision)) * 0.16));
        v_def_wounded := FLOOR(v_def_sent * 0.35)::int;
        v_def_dead := GREATEST(1, v_def_sent - v_def_wounded);
        v_def_survived := 0;
        v_def_power_lost := ROUND(v_def_power)::bigint;

        IF v_has_target AND v_target.tile_type = 'rebel_camp' THEN
          v_gather_amt := LEAST(v_att_load, (2000::bigint + v_target.level::bigint * 1800::bigint));
          v_loot_cash := FLOOR(v_gather_amt::numeric * 0.40::numeric)::bigint;
          v_loot_food := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_iron := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_oil := GREATEST(0::bigint, v_gather_amt - v_loot_cash - v_loot_food - v_loot_iron);

          v_xp_gain := 40 + (v_target.level * 25);
          v_hero_xp_gain := (30 + (v_target.level * 20))::bigint;
          v_new_xp := COALESCE(NULLIF(v_att_profile->>'commander_xp', '')::bigint, 0) + v_xp_gain;
          v_new_cmd_lvl := GREATEST(1, COALESCE(NULLIF(v_att_profile->>'commander_level', '')::int, 1));
          WHILE v_new_xp >= (v_new_cmd_lvl::bigint * 100) AND v_new_cmd_lvl < 100 LOOP
            v_new_xp := v_new_xp - (v_new_cmd_lvl::bigint * 100);
            v_new_cmd_lvl := v_new_cmd_lvl + 1;
          END LOOP;

          UPDATE public.player_profiles
          SET max_rebel_level_defeated = GREATEST(COALESCE(max_rebel_level_defeated, 0), v_target.level),
              commander_xp = v_new_xp,
              commander_level = v_new_cmd_lvl
          WHERE id = v_march.owner_user_id OR user_id = v_march.owner_user_id;

          IF v_march.hero_keys IS NOT NULL AND jsonb_typeof(v_march.hero_keys) = 'array' THEN
            FOR v_hkey IN SELECT jsonb_array_elements_text(v_march.hero_keys) LOOP
              PERFORM public.award_hero_xp_locked(v_march.owner_user_id, public._normalize_hero_key(v_hkey), v_hero_xp_gain);
            END LOOP;
          END IF;

          INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
          VALUES
            (v_march.owner_user_id, 'speedup_5m', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END, v_now),
            (v_march.owner_user_id, 'hero_xp_book_small', CASE WHEN v_target.level >= 10 THEN 2 ELSE 1 END, v_now)
          ON CONFLICT (user_id, item_key) DO UPDATE SET
            quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
            updated_at = v_now;

          IF v_target.level >= 3 THEN
            INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
            VALUES (v_march.owner_user_id, 'hero_shard_generic', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END, v_now)
            ON CONFLICT (user_id, item_key) DO UPDATE SET
              quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
              updated_at = v_now;
          END IF;

          v_drop_crystal := NULL;
          IF v_target.level >= 15 THEN
            v_drop_crystal := CASE WHEN (v_target.level % 2) = 0 THEN 'crystal_red_lv2' ELSE 'crystal_blue_lv2' END;
          ELSIF v_target.level >= 5 THEN
            v_drop_crystal := v_crystal_keys[1 + ((v_target.x + v_target.y + v_target.level) % 4)];
          END IF;

          IF v_drop_crystal IS NOT NULL THEN
            INSERT INTO public.player_bag_items (user_id, item_key, quantity, updated_at)
            VALUES (v_march.owner_user_id, v_drop_crystal, 1, v_now)
            ON CONFLICT (user_id, item_key) DO UPDATE SET
              quantity = public.player_bag_items.quantity + EXCLUDED.quantity,
              updated_at = v_now;
          END IF;

          v_rebel_rewards := jsonb_build_object(
            'rebel_level', v_target.level,
            'commander_xp', v_xp_gain,
            'hero_xp', CASE WHEN jsonb_array_length(COALESCE(v_march.hero_keys, '[]'::jsonb)) > 0 THEN v_hero_xp_gain ELSE 0 END,
            'speedup_5m', CASE WHEN v_target.level >= 15 THEN 2 ELSE 1 END,
            'hero_xp_book_small', CASE WHEN v_target.level >= 10 THEN 2 ELSE 1 END,
            'hero_shard_generic', CASE WHEN v_target.level >= 15 THEN 2 WHEN v_target.level >= 3 THEN 1 ELSE 0 END,
            'crystal_key', v_drop_crystal
          );
        ELSIF v_has_target THEN
          v_gather_amt := LEAST(v_att_load, (v_target.level::bigint * 2500));
          v_loot_cash := FLOOR(v_gather_amt::numeric * 0.50::numeric)::bigint;
          v_loot_food := FLOOR(v_gather_amt::numeric * 0.25::numeric)::bigint;
          v_loot_iron := FLOOR(v_gather_amt::numeric * 0.15::numeric)::bigint;
          v_loot_oil := GREATEST(0::bigint, v_gather_amt - v_loot_cash - v_loot_food - v_loot_iron);
          IF v_target.tile_type = 'global_exchange' THEN
            UPDATE public.world_map_tiles
            SET owner_user_id = v_march.owner_user_id, owner_name = v_march.owner_name,
                occupant_title = 'ملك المال', updated_at = v_now
            WHERE x = v_target.x AND y = v_target.y;
          END IF;
        END IF;
      ELSE
        v_outcome := 'defeat';
        v_att_loss_ratio := 0.42;
        v_def_wounded := FLOOR(v_def_sent * 0.12)::int;
        v_def_dead := FLOOR(v_def_sent * 0.08)::int;
        v_def_survived := GREATEST(0, v_def_sent - v_def_wounded - v_def_dead);
        v_def_power_lost := FLOOR(v_def_power * 0.20)::bigint;
      END IF;
      v_def_cls_sent[1] := v_def_sent;
      v_def_cls_surv[1] := v_def_survived;
      v_def_cls_wounded[1] := v_def_wounded;
      v_def_cls_dead[1] := v_def_dead;
    END IF;

    -- Apply attacker casualties with hospital cap check & update player_units
    v_att_hosp_bps := COALESCE(NULLIF(v_att_sci->>'sup_hospital_cap_bps', '')::int, 0);
    SELECT COALESCE(ROUND((100 + COALESCE(d.emergency_center_level, 1) * 120)::numeric * (1.0 + v_att_hosp_bps::numeric / 10000.0))::int, 220)
    INTO v_att_hosp_cap FROM public.player_city_defenses d WHERE d.user_id = v_march.owner_user_id;
    v_att_hosp_cap := COALESCE(v_att_hosp_cap, 220);

    SELECT COALESCE(SUM(wounded_count), 0)::int INTO v_att_hosp_used FROM public.player_units WHERE user_id = v_march.owner_user_id;

    v_surviving := '[]'::jsonb;
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
      v_tier := (v_entry->>'tier')::int;
      v_cnt := GREATEST(0, COALESCE((v_entry->>'count')::int, 0));
      IF v_cnt <= 0 THEN CONTINUE; END IF;
      SELECT * INTO v_st FROM public.compute_unit_tier_stats(v_ut, v_tier);
      v_cls_idx := CASE v_ut WHEN 'infantry' THEN 1 WHEN 'snipers' THEN 2 WHEN 'war_machines' THEN 3 ELSE 4 END;

      DECLARE
        v_att_hp_bps int := COALESCE(NULLIF(v_att_sci->>(v_ut || '_hp_bps'), '')::int, 0)
                          + COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0)
                          + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0)
                          + COALESCE(NULLIF(v_att_hero->>(v_ut || '_vitality_bps'), '')::int, 0)
                          - (CASE WHEN v_is_pvp_defender THEN COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0) ELSE 0 END);
        v_eff_att_loss double precision := v_att_loss_ratio / GREATEST(0.35::double precision, 1.0 + v_att_hp_bps::double precision / 10000.0);
        v_lost int := LEAST(v_cnt, FLOOR(v_cnt * v_eff_att_loss)::int);
        v_rem int := GREATEST(0, v_cnt - v_lost);
        v_w_room int := GREATEST(0, v_att_hosp_cap - v_att_hosp_used);
        v_w int := LEAST(FLOOR(v_lost * 0.65)::int, v_w_room);
        v_d int := GREATEST(0, v_lost - v_w);
      BEGIN
        v_att_hosp_used := v_att_hosp_used + v_w;
        v_att_wounded := v_att_wounded + v_w;
        v_att_dead := v_att_dead + v_d;
        v_att_survived := v_att_survived + v_rem;
        v_att_power_lost := v_att_power_lost + (v_st.power::bigint * v_lost);

        v_att_cls_sent[v_cls_idx] := v_att_cls_sent[v_cls_idx] + v_cnt;
        v_att_cls_surv[v_cls_idx] := v_att_cls_surv[v_cls_idx] + v_rem;
        v_att_cls_wounded[v_cls_idx] := v_att_cls_wounded[v_cls_idx] + v_w;
        v_att_cls_dead[v_cls_idx] := v_att_cls_dead[v_cls_idx] + v_d;

        v_hero_meta := public._resolve_hero_for_unit_class(v_march.owner_user_id, v_ut, v_march.hero_keys, false);
        v_sq_obj := jsonb_build_object(
          'unit_type', v_ut, 'tier', v_tier, 'sent', v_cnt, 'survived', v_rem, 'wounded', v_w, 'dead', v_d,
          'kills', CASE WHEN v_att_sent > 0 THEN ROUND((v_def_wounded + v_def_dead)::numeric * (v_cnt::numeric / v_att_sent::numeric))::int ELSE 0 END
        );
        IF v_hero_meta IS NOT NULL THEN
          v_sq_obj := v_sq_obj || v_hero_meta;
        END IF;
        v_att_squads := v_att_squads || jsonb_build_array(v_sq_obj);

        UPDATE public.player_units
        SET marching_count = GREATEST(0, marching_count - v_lost),
            wounded_count = wounded_count + v_w,
            updated_at = v_now
        WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;

        IF v_rem > 0 THEN
          v_surviving := v_surviving || jsonb_build_array(jsonb_build_object('unit_type', v_ut, 'tier', v_tier, 'count', v_rem));
        END IF;
      END;
    END LOOP;

    FOR i IN 1..4 LOOP
      v_att_classes := v_att_classes || jsonb_build_array(jsonb_build_object('unit_type', v_cls_names[i], 'sent', v_att_cls_sent[i], 'survived', v_att_cls_surv[i], 'wounded', v_att_cls_wounded[i], 'dead', v_att_cls_dead[i]));
      v_def_classes := v_def_classes || jsonb_build_array(jsonb_build_object('unit_type', v_cls_names[i], 'sent', v_def_cls_sent[i], 'survived', v_def_cls_surv[i], 'wounded', v_def_cls_wounded[i], 'dead', v_def_cls_dead[i]));
    END LOOP;

    v_att_buffs := jsonb_build_object(
      'all_attack_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_attack_bps', '')::int, 0) + v_att_city_atk_bps - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
      'all_defense_bps', COALESCE(NULLIF(v_att_sci->>'mil_all_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_defense_bps', '')::int, 0) + v_att_city_def_bps - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
      'all_vitality_bps', COALESCE(NULLIF(v_att_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
      'all_speed_bps', COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_speed_bps', '')::int, 0),
      'all_evasion_bps', COALESCE(NULLIF(v_att_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
      'infantry_attack_bps', COALESCE(NULLIF(v_att_sci->>'infantry_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_infantry_attack_bps', '')::int, 0),
      'infantry_defense_bps', COALESCE(NULLIF(v_att_sci->>'infantry_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_infantry_defense_bps', '')::int, 0),
      'infantry_vitality_bps', COALESCE(NULLIF(v_att_sci->>'infantry_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_vitality_bps', '')::int, 0),
      'infantry_speed_bps', COALESCE(NULLIF(v_att_sci->>'infantry_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'infantry_speed_bps', '')::int, 0),
      'infantry_evasion_bps', COALESCE(NULLIF(v_att_hero->>'infantry_evasion_bps', '')::int, 0),
      'snipers_attack_bps', COALESCE(NULLIF(v_att_sci->>'snipers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_snipers_attack_bps', '')::int, 0),
      'snipers_defense_bps', COALESCE(NULLIF(v_att_sci->>'snipers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_snipers_defense_bps', '')::int, 0),
      'snipers_vitality_bps', COALESCE(NULLIF(v_att_sci->>'snipers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_vitality_bps', '')::int, 0)
    ) || jsonb_build_object(
      'snipers_speed_bps', COALESCE(NULLIF(v_att_sci->>'snipers_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'snipers_speed_bps', '')::int, 0),
      'snipers_evasion_bps', COALESCE(NULLIF(v_att_hero->>'snipers_evasion_bps', '')::int, 0),
      'war_machines_attack_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_attack_bps', '')::int, 0),
      'war_machines_defense_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_war_machines_defense_bps', '')::int, 0),
      'war_machines_vitality_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_vitality_bps', '')::int, 0),
      'war_machines_speed_bps', COALESCE(NULLIF(v_att_hero->>'war_machines_speed_bps', '')::int, 0),
      'war_machines_evasion_bps', COALESCE(NULLIF(v_att_sci->>'war_machines_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'war_machines_evasion_bps', '')::int, 0),
      'cargo_attack_bps', COALESCE(NULLIF(v_att_sci->>'cargo_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_attack_bps', '')::int, 0),
      'cargo_defense_bps', COALESCE(NULLIF(v_att_sci->>'cargo_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_def_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
      'cargo_vitality_bps', COALESCE(NULLIF(v_att_sci->>'cargo_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_vitality_bps', '')::int, 0),
      'cargo_speed_bps', COALESCE(NULLIF(v_att_hero->>'cargo_speed_bps', '')::int, 0),
      'cargo_evasion_bps', COALESCE(NULLIF(v_att_sci->>'cargo_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'cargo_evasion_bps', '')::int, 0),
      'siege_attack_bps', COALESCE(NULLIF(v_att_hero->>'siege_attack_bps', '')::int, 0)
    );

    IF v_is_pvp_defender THEN
      v_def_buffs := jsonb_build_object(
        'all_attack_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_attack_bps', '')::int, 0) + v_def_city_atk_bps - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_attack_bps', '')::int, 0),
        'all_defense_bps', COALESCE(NULLIF(v_def_sci->>'mil_all_defense_bps', '')::int, 0) + (CASE WHEN v_is_pvp_hq THEN COALESCE(NULLIF(v_def_sci->>'dev_city_fortress_bps', '')::int, 0) + COALESCE(NULLIF(v_def_sci->>'def_garrison_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'garrison_defense_bps', '')::int, 0) ELSE 0 END) + COALESCE(NULLIF(v_def_gear->>'defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_defense_bps', '')::int, 0) + v_def_city_def_bps - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_hero->>'debuff_enemy_all_defense_bps', '')::int, 0),
        'all_vitality_bps', (CASE WHEN v_is_pvp_hq THEN COALESCE(NULLIF(v_def_sci->>'def_garrison_vitality_bps', '')::int, 0) ELSE 0 END) + COALESCE(NULLIF(v_def_gear->>'vitality_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_vitality_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_all_hp_bps', '')::int, 0),
        'all_speed_bps', COALESCE(NULLIF(v_def_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_gear->>'speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'march_speed_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_speed_bps', '')::int, 0),
        'all_evasion_bps', (CASE WHEN v_is_pvp_hq THEN COALESCE(NULLIF(v_def_sci->>'def_garrison_evasion_bps', '')::int, 0) ELSE 0 END) + COALESCE(NULLIF(v_def_gear->>'evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'all_evasion_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_evasion_bps', '')::int, 0),
        'infantry_attack_bps', COALESCE(NULLIF(v_def_sci->>'infantry_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_infantry_attack_bps', '')::int, 0),
        'infantry_defense_bps', COALESCE(NULLIF(v_def_sci->>'infantry_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_infantry_defense_bps', '')::int, 0),
        'infantry_vitality_bps', COALESCE(NULLIF(v_def_sci->>'infantry_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_vitality_bps', '')::int, 0),
        'infantry_speed_bps', COALESCE(NULLIF(v_def_sci->>'infantry_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'infantry_speed_bps', '')::int, 0),
        'infantry_evasion_bps', COALESCE(NULLIF(v_def_hero->>'infantry_evasion_bps', '')::int, 0),
        'snipers_attack_bps', COALESCE(NULLIF(v_def_sci->>'snipers_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_attack_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_snipers_attack_bps', '')::int, 0),
        'snipers_defense_bps', COALESCE(NULLIF(v_def_sci->>'snipers_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_snipers_defense_bps', '')::int, 0),
        'snipers_vitality_bps', COALESCE(NULLIF(v_def_sci->>'snipers_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_vitality_bps', '')::int, 0)
      ) || jsonb_build_object(
        'snipers_speed_bps', COALESCE(NULLIF(v_def_sci->>'snipers_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'snipers_speed_bps', '')::int, 0),
        'snipers_evasion_bps', COALESCE(NULLIF(v_def_hero->>'snipers_evasion_bps', '')::int, 0),
        'war_machines_attack_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_attack_bps', '')::int, 0),
        'war_machines_defense_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_war_machines_defense_bps', '')::int, 0),
        'war_machines_vitality_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_vitality_bps', '')::int, 0),
        'war_machines_speed_bps', COALESCE(NULLIF(v_def_hero->>'war_machines_speed_bps', '')::int, 0),
        'war_machines_evasion_bps', COALESCE(NULLIF(v_def_sci->>'war_machines_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'war_machines_evasion_bps', '')::int, 0),
        'cargo_attack_bps', COALESCE(NULLIF(v_def_sci->>'cargo_attack_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_attack_bps', '')::int, 0),
        'cargo_defense_bps', COALESCE(NULLIF(v_def_sci->>'cargo_defense_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_defense_bps', '')::int, 0) - COALESCE(NULLIF(v_att_sci->>'debuff_enemy_cargo_defense_bps', '')::int, 0),
        'cargo_vitality_bps', COALESCE(NULLIF(v_def_sci->>'cargo_hp_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_vitality_bps', '')::int, 0),
        'cargo_speed_bps', COALESCE(NULLIF(v_def_hero->>'cargo_speed_bps', '')::int, 0),
        'cargo_evasion_bps', COALESCE(NULLIF(v_def_sci->>'cargo_evasion_bps', '')::int, 0) + COALESCE(NULLIF(v_def_hero->>'cargo_evasion_bps', '')::int, 0),
        'siege_attack_bps', 0
      );
    ELSE
      v_def_buffs := jsonb_build_object(
        'all_attack_bps', 0,
        'all_defense_bps', 0,
        'all_vitality_bps', 0,
        'all_speed_bps', 0,
        'all_evasion_bps', 0,
        'infantry_attack_bps', 0,
        'infantry_defense_bps', 0,
        'infantry_vitality_bps', 0,
        'snipers_attack_bps', 0,
        'snipers_defense_bps', 0,
        'snipers_vitality_bps', 0,
        'war_machines_attack_bps', 0,
        'war_machines_defense_bps', 0,
        'war_machines_vitality_bps', 0,
        'cargo_attack_bps', 0,
        'cargo_defense_bps', 0,
        'cargo_vitality_bps', 0,
        'siege_attack_bps', 0
      );
    END IF;

    v_details := jsonb_build_object(
      'kingdom_code', 'K1',
      'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
      'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
      'attacker_avatar_id', COALESCE(NULLIF(v_att_profile->>'avatar_id', ''), 'exec_gold'),
      'defender_avatar_id', COALESCE(NULLIF(v_def_profile->>'avatar_id', ''), 'exec_gold'),
      'attacker_power_before', ROUND(v_att_power)::bigint,
      'attacker_power_lost', v_att_power_lost,
      'defender_power_before', ROUND(v_def_power)::bigint,
      'defender_power_lost', v_def_power_lost,
      'attacker_totals', jsonb_build_object('sent', v_att_sent, 'survived', v_att_survived, 'wounded', v_att_wounded, 'dead', v_att_dead, 'kills', v_def_wounded + v_def_dead, 'traps_lost', 0, 'wall_level', 0),
      'defender_totals', jsonb_build_object('sent', v_def_sent, 'survived', v_def_survived, 'wounded', v_def_wounded, 'dead', v_def_dead, 'kills', v_att_wounded + v_att_dead, 'traps_lost', v_traps_lost, 'wall_level', COALESCE(v_def_defense.wall_level, 0)),
      'attacker_buffs', v_att_buffs,
      'defender_buffs', v_def_buffs,
      'attacker_classes', v_att_classes,
      'defender_classes', v_def_classes,
      'attacker_squads', v_att_squads,
      'defender_squads', v_def_squads,
      'combat_highlights', jsonb_build_object(
        'first_strike_side', v_first_strike_side,
        'avg_attacker_speed', ROUND(v_att_avg_spd::numeric, 1),
        'avg_defender_speed', ROUND(v_def_avg_spd::numeric, 1),
        'avg_attacker_evasion', ROUND(v_att_avg_eva::numeric, 1),
        'avg_defender_evasion', ROUND(v_def_avg_eva::numeric, 1),
        'att_dodge_pct', ROUND((v_att_dodge_pct * 100)::numeric, 1),
        'avg_dodge_pct', ROUND((v_def_dodge_pct * 100)::numeric, 1),
        'rounds_fought', 3
      )
    );

    IF v_rebel_rewards IS NOT NULL THEN
      v_details := v_details || jsonb_build_object('rebel_rewards', v_rebel_rewards);
    END IF;

    IF v_has_target AND v_target.tile_type = 'player_hq' AND v_target.owner_user_id IS NOT NULL THEN
      v_def_details := v_details || jsonb_build_object('viewer_side', 'defender');
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil,
        attacker_losses, defender_losses, traps_triggered, details
      )
      VALUES (
        v_target.owner_user_id, 'defense',
        'تقرير دفاع عن المقر ضد ' || v_march.owner_name,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_march.target_label,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, v_traps_triggered, v_def_details
      );
    ELSIF v_occ_march.id IS NOT NULL THEN
      v_def_details := v_details || jsonb_build_object('viewer_side', 'defender');
      INSERT INTO public.battle_reports (
        user_id, report_type, title, target_x, target_y,
        attacker_name, defender_name, outcome,
        loot_cash, loot_food, loot_iron, loot_oil,
        attacker_losses, defender_losses, traps_triggered, details
      )
      VALUES (
        v_occ_march.owner_user_id, 'defense',
        CASE WHEN v_has_target AND v_target.tile_type = 'camp'
             THEN 'دفاع عن المعسكر المؤقت ضد ' || v_march.owner_name
             ELSE 'دفاع عن نقطة الجمع ضد ' || v_march.owner_name END,
        v_march.target_x, v_march.target_y,
        v_march.owner_name, v_occ_march.owner_name,
        CASE WHEN v_outcome = 'victory' THEN 'defeat' ELSE 'victory' END,
        v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
        v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, 0, v_def_details
      );
    END IF;

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, loot_food, loot_iron, loot_oil,
      attacker_losses, defender_losses, traps_triggered, details
    )
    VALUES (
      v_march.owner_user_id,
      CASE WHEN v_march.march_type = 'rally' THEN 'rally' ELSE 'attack' END,
      CASE
        WHEN v_has_target AND v_target.tile_type = 'rebel_camp' THEN 'تقرير معركة متمردين Lv.' || v_target.level::text
        WHEN v_has_target AND v_target.tile_type = 'camp' THEN 'تقرير هجوم على معسكر: ' || COALESCE(v_occ_march.owner_name, v_march.target_label)
        WHEN v_march.march_type = 'rally' THEN 'تقرير حشد: ' || v_march.target_label
        ELSE 'تقرير هجوم: ' || v_march.target_label
      END,
      v_march.target_x, v_march.target_y,
      v_march.owner_name,
      COALESCE(v_occ_march.owner_name, v_march.target_label),
      v_outcome,
      v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
      v_att_wounded + v_att_dead, v_def_wounded + v_def_dead, v_traps_triggered,
      v_details || jsonb_build_object('viewer_side', 'attacker')
    );

    IF v_outcome = 'victory' AND v_has_target AND v_target.tile_type IN ('global_exchange', 'regional_city') THEN
      PERFORM public._capture_conquest_site_locked(
        v_target.x, v_target.y, v_march.owner_user_id, v_march.owner_name, v_surviving
      );
    END IF;

    UPDATE public.world_marches
    SET status = 'returning',
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil,
        units = v_surviving
    WHERE id = v_march.id;
    IF v_march.rally_id IS NOT NULL THEN
      UPDATE public.world_rallies SET status = 'completed' WHERE id = v_march.rally_id;
    END IF;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 2A. Finish due 'gathering' marches
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'gathering' AND gathering_ends_at IS NOT NULL AND gathering_ends_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    v_loot_cash := 0; v_loot_food := 0; v_loot_iron := 0; v_loot_oil := 0;
    SELECT * INTO v_target FROM public.world_map_tiles WHERE x = v_march.target_x AND y = v_march.target_y FOR UPDATE;

    IF FOUND THEN
      v_gather_amt := LEAST(
        GREATEST(0::bigint, COALESCE(v_march.target_resource_cap, 0)),
        GREATEST(0::bigint, COALESCE(v_target.resource_remaining, 0))
      );

      UPDATE public.world_map_tiles
      SET resource_remaining = GREATEST(0, resource_remaining - v_gather_amt),
          occupying_march_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_march_id END,
          occupying_user_id = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_user_id END,
          occupying_owner_name = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_owner_name END,
          occupying_alliance_tag = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_alliance_tag END,
          occupying_ends_at = CASE WHEN occupying_march_id = v_march.id THEN NULL ELSE occupying_ends_at END,
          updated_at = v_now
      WHERE x = v_target.x AND y = v_target.y;

      IF GREATEST(0, COALESCE(v_target.resource_remaining, 0) - v_gather_amt) <= 0 THEN
        PERFORM public._cleanup_and_respawn_resource_tile(v_target.x, v_target.y, v_target.tile_type, COALESCE(v_target.level, 1));
      END IF;

      IF v_target.tile_type = 'farmland' THEN v_loot_food := v_gather_amt;
      ELSIF v_target.tile_type = 'mineral_mine' THEN v_loot_iron := v_gather_amt;
      ELSIF v_target.tile_type = 'oil_well' THEN v_loot_oil := v_gather_amt;
      ELSE v_loot_cash := v_gather_amt;
      END IF;
    END IF;

    v_att_sci := CASE WHEN to_regprocedure('public.get_player_research_bonuses(uuid)') IS NOT NULL
      THEN public.get_player_research_bonuses(v_march.owner_user_id) ELSE '{}'::jsonb END;
    v_att_hero := public.compute_heroes_combat_bonuses(v_march.owner_user_id, v_march.hero_keys, false);
    v_dist := GREATEST(1.0, sqrt(power(v_march.target_x - v_march.origin_x, 2) + power(v_march.target_y - v_march.origin_y, 2)));
    v_return_secs := GREATEST(3, LEAST(3600, ROUND((v_dist * 7) / (1.0 + ((COALESCE(NULLIF(v_att_sci->>'sup_march_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_sci->>'sup_return_speed_bps', '')::int, 0) + COALESCE(NULLIF(v_att_hero->>'march_speed_bps', '')::int, 0))::numeric / 10000.0)))::int));
    v_return_start := LEAST(v_now, COALESCE(v_march.gathering_ends_at, v_now));

    INSERT INTO public.battle_reports (
      user_id, report_type, title, target_x, target_y,
      attacker_name, defender_name, outcome,
      loot_cash, loot_food, loot_iron, loot_oil, details
    )
    VALUES (
      v_march.owner_user_id, 'gather',
      'تقرير استخراج موارد: ' || v_march.target_label,
      v_march.target_x, v_march.target_y,
      v_march.owner_name, v_march.target_label, 'gathered',
      v_loot_cash, v_loot_food, v_loot_iron, v_loot_oil,
      jsonb_build_object(
        'kingdom_code', 'K1',
        'attacker_coord', jsonb_build_object('x', v_march.origin_x, 'y', v_march.origin_y),
        'defender_coord', jsonb_build_object('x', v_march.target_x, 'y', v_march.target_y),
        'tile_type', COALESCE(v_target.tile_type, 'oil_well'),
        'tile_level', COALESCE(v_target.level, 1)
      )
    );

    UPDATE public.world_marches
    SET status = 'returning',
        arrives_at = v_return_start,
        returns_at = v_return_start + make_interval(secs => v_return_secs),
        loot_cash = v_loot_cash, loot_food = v_loot_food,
        loot_iron = v_loot_iron, loot_oil = v_loot_oil
    WHERE id = v_march.id;
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  -- 3. Complete returning marches & credit resources
  FOR v_march IN
    SELECT * FROM public.world_marches
    WHERE status = 'returning' AND returns_at <= v_now
    FOR UPDATE SKIP LOCKED
  LOOP
    FOR v_entry IN SELECT * FROM jsonb_array_elements(v_march.units)
    LOOP
      v_ut := public._normalize_unit_class(v_entry->>'unit_type');
      v_tier := (v_entry->>'tier')::int;
      v_cnt := (v_entry->>'count')::int;
      UPDATE public.player_units
      SET marching_count = GREATEST(0, marching_count - v_cnt),
          ready_count = ready_count + v_cnt,
          updated_at = v_now
      WHERE user_id = v_march.owner_user_id AND unit_type = v_ut AND tier = v_tier;
    END LOOP;

    IF (COALESCE(v_march.loot_cash, 0) + COALESCE(v_march.loot_food, 0) + COALESCE(v_march.loot_iron, 0) + COALESCE(v_march.loot_oil, 0)) > 0 THEN
      UPDATE public.player_profiles
      SET cash = cash + COALESCE(v_march.loot_cash, 0),
          food = food + COALESCE(v_march.loot_food, 0),
          iron = iron + COALESCE(v_march.loot_iron, 0),
          oil = oil + COALESCE(v_march.loot_oil, 0)
      WHERE id = v_march.owner_user_id OR user_id = v_march.owner_user_id;
    END IF;

    UPDATE public.world_marches SET status = 'completed' WHERE id = v_march.id;
    PERFORM public.recalculate_player_power_score(v_march.owner_user_id);
    v_resolved_count := v_resolved_count + 1;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'resolved_count', v_resolved_count, 'server_now_utc', v_now);
END;
$$;

REVOKE ALL ON FUNCTION public.resolve_due_marches() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resolve_due_marches() TO authenticated;

-- 11. Recalculate power_score for ALL existing commanders with the new Conquerors exponential curves
DO $$
DECLARE
  v_uid uuid;
BEGIN
  FOR v_uid IN SELECT id FROM public.player_profiles
  LOOP
    PERFORM public.recalculate_player_power_score(v_uid);
  END LOOP;
END;
$$;
