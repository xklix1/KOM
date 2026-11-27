-- ============================================================================
-- Kings of Money (KOM) - Step 5.7 (Phase B)
-- Industrial Supply Chains (Bottleneck Law) & Global Import/Export Company
-- 5 Sectors x 4 Lines, Free Container Conversion vs -15% Instant Factory Sell,
-- 8 International Goods (Daily Quotas), 7 Buyers (+5%..+9% or -15% Unrequested),
-- Market Saturation (-5%/3 ships, max -25%), 5% Customs, Bullion Speedup
-- ============================================================================

-- 1. Live-Tunable Config Tables
CREATE TABLE IF NOT EXISTS public.trade_global_config (
  id int PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  license_cost_cash bigint NOT NULL DEFAULT 15000 CHECK (license_cost_cash >= 0),
  base_warehouse_capacity int NOT NULL DEFAULT 10 CHECK (base_warehouse_capacity >= 5),
  warehouse_step int NOT NULL DEFAULT 10 CHECK (warehouse_step >= 1),
  max_warehouse_capacity int NOT NULL DEFAULT 50 CHECK (max_warehouse_capacity >= 10),
  max_concurrent_imports int NOT NULL DEFAULT 2 CHECK (max_concurrent_imports >= 1),
  max_concurrent_exports int NOT NULL DEFAULT 2 CHECK (max_concurrent_exports >= 1),
  max_containers_per_ship int NOT NULL DEFAULT 10 CHECK (max_containers_per_ship >= 1),
  customs_fee_pct int NOT NULL DEFAULT 5 CHECK (customs_fee_pct BETWEEN 0 AND 30),
  factory_instant_sell_fee_pct int NOT NULL DEFAULT 15 CHECK (factory_instant_sell_fee_pct BETWEEN 0 AND 50),
  unrequested_buyer_penalty_pct int NOT NULL DEFAULT 15 CHECK (unrequested_buyer_penalty_pct BETWEEN 0 AND 50),
  saturation_step_shipments int NOT NULL DEFAULT 3 CHECK (saturation_step_shipments >= 1),
  saturation_step_pct int NOT NULL DEFAULT 5 CHECK (saturation_step_pct >= 0),
  saturation_max_pct int NOT NULL DEFAULT 25 CHECK (saturation_max_pct BETWEEN 0 AND 60),
  bottleneck_penalty_per_level_pct int NOT NULL DEFAULT 5 CHECK (bottleneck_penalty_per_level_pct >= 0),
  bottleneck_min_efficiency_pct int NOT NULL DEFAULT 65 CHECK (bottleneck_min_efficiency_pct BETWEEN 25 AND 100),
  factory_base_storage int NOT NULL DEFAULT 600 CHECK (factory_base_storage >= 100),
  factory_storage_per_logistics int NOT NULL DEFAULT 100 CHECK (factory_storage_per_logistics >= 0),
  logistics_speed_pct_per_level int NOT NULL DEFAULT 15 CHECK (logistics_speed_pct_per_level >= 0),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.trade_global_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.trade_good_configs (
  good_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  transport_tier text NOT NULL CHECK (transport_tier IN ('air', 'regional', 'sea', 'ocean')),
  voyage_secs int NOT NULL CHECK (voyage_secs >= 60),
  daily_quota int NULL CHECK (daily_quota IS NULL OR daily_quota >= 1),
  import_price_cash bigint NOT NULL CHECK (import_price_cash > 0),
  export_base_price_cash bigint NOT NULL CHECK (export_base_price_cash > 0),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.trade_good_configs (
  good_key, name_ar, name_en, transport_tier, voyage_secs, daily_quota,
  import_price_cash, export_base_price_cash, sort_order
)
VALUES
  ('luxury_fashion', 'أزياء وملابس ماركات عالمية', 'Luxury Fashion & Apparel', 'air', 2700, NULL, 8000, 11200, 1),
  ('colombian_espresso', 'بن إسبريسو كولومبي فاخر', 'Colombian Espresso Coffee', 'air', 4500, NULL, 13000, 18500, 2),
  ('auto_parts', 'قطع غيار سيارات أوروبية أصلية', 'European Auto Parts', 'regional', 10800, 15, 22000, 31000, 3),
  ('solar_panels', 'ألواح وخلايا طاقة شمسية ألمانية', 'German Solar Panels', 'regional', 18000, 10, 34000, 48000, 4),
  ('luxury_cars', 'سيارات فارهة ومدرعة مستوردة', 'Luxury Armored Cars', 'sea', 28800, 6, 54000, 76000, 5),
  ('industrial_turbines', 'توربينات وخطوط إنتاج صناعية ثقيلة', 'Heavy Industrial Turbines', 'sea', 43200, 4, 82000, 116000, 6),
  ('ai_chips', 'رقائق ومعالجات ذكاء اصطناعي سيليكونية', 'AI Silicon Chips', 'ocean', 64800, 3, 125000, 178000, 7),
  ('gold_rare_metals', 'سبائك ذهب ومعادن نادرة نقية', 'Pure Gold & Rare Metals', 'ocean', 86400, 2, 190000, 272000, 8)
ON CONFLICT (good_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  transport_tier = EXCLUDED.transport_tier,
  voyage_secs = EXCLUDED.voyage_secs,
  daily_quota = EXCLUDED.daily_quota,
  import_price_cash = EXCLUDED.import_price_cash,
  export_base_price_cash = EXCLUDED.export_base_price_cash,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.trade_sector_configs (
  sector_key text PRIMARY KEY,
  sector_name_ar text NOT NULL,
  sector_name_en text NOT NULL,
  line1_name_ar text NOT NULL,
  line1_name_en text NOT NULL,
  line2_name_ar text NOT NULL,
  line2_name_en text NOT NULL,
  line3_name_ar text NOT NULL,
  line3_name_en text NOT NULL,
  line4_name_ar text NOT NULL,
  line4_name_en text NOT NULL,
  output_good_key text NOT NULL REFERENCES public.trade_good_configs(good_key),
  units_per_container int NOT NULL CHECK (units_per_container >= 1),
  base_units_per_hour int NOT NULL CHECK (base_units_per_hour >= 1),
  unit_base_sell_cash int NOT NULL CHECK (unit_base_sell_cash > 0),
  base_line_cost_cash bigint NOT NULL CHECK (base_line_cost_cash > 0),
  max_line_level int NOT NULL DEFAULT 50 CHECK (max_line_level BETWEEN 10 AND 100),
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.trade_sector_configs (
  sector_key, sector_name_ar, sector_name_en,
  line1_name_ar, line1_name_en, line2_name_ar, line2_name_en,
  line3_name_ar, line3_name_en, line4_name_ar, line4_name_en,
  output_good_key, units_per_container, base_units_per_hour,
  unit_base_sell_cash, base_line_cost_cash, max_line_level, sort_order
)
VALUES
  ('food_factory', 'الصناعات الغذائية', 'Food Industry',
   'مزارع خام', 'Raw Farms', 'مطاحن ومعالجة', 'Milling & Roasting',
   'تعبئة وتغليف', 'Packaging', 'شاحنات مبردة', 'Cold Trucks',
   'colombian_espresso', 20, 12, 850, 5000, 50, 1),
  ('car_factory', 'تجميع السيارات', 'Automotive Assembly',
   'مناجم حديد ومطاط', 'Iron & Rubber Mines', 'مسابك محركات', 'Engine Foundries',
   'تجميع روبوتي', 'Robotic Assembly', 'ناقلات مركبات', 'Vehicle Carriers',
   'auto_parts', 8, 6, 3200, 16000, 50, 2),
  ('chip_factory', 'أشباه الموصلات والـ AI', 'Semiconductors & AI',
   'تنقية السيليكون', 'Silicon Purification', 'غرف ليزرية', 'Laser Cleanrooms',
   'معالجات AI', 'AI Processors', 'طيران دبلوماسي', 'Diplomatic Air',
   'ai_chips', 40, 20, 1450, 32000, 50, 3),
  ('petrochemicals', 'البتروكيماويات', 'Petrochemicals',
   'منصات حفر', 'Drilling Rigs', 'مصافي تقطير', 'Distillation Refineries',
   'وحدات البلمرة', 'Polymerization Units', 'أنابيب وناقلات', 'Pipelines & Tankers',
   'industrial_turbines', 8, 5, 6800, 48000, 50, 4),
  ('rocket_factory', 'الصناعات الفضائية', 'Aerospace Manufacturing',
   'سبائك تيتانيوم', 'Titanium Alloys', 'محركات دفع', 'Propulsion Engines',
   'تجميع صواريخ', 'Rocket Assembly', 'منصات توجيه', 'Launch Logistics',
   'gold_rare_metals', 12, 4, 9500, 85000, 50, 5)
ON CONFLICT (sector_key) DO UPDATE SET
  sector_name_ar = EXCLUDED.sector_name_ar,
  sector_name_en = EXCLUDED.sector_name_en,
  line1_name_ar = EXCLUDED.line1_name_ar,
  line1_name_en = EXCLUDED.line1_name_en,
  line2_name_ar = EXCLUDED.line2_name_ar,
  line2_name_en = EXCLUDED.line2_name_en,
  line3_name_ar = EXCLUDED.line3_name_ar,
  line3_name_en = EXCLUDED.line3_name_en,
  line4_name_ar = EXCLUDED.line4_name_ar,
  line4_name_en = EXCLUDED.line4_name_en,
  output_good_key = EXCLUDED.output_good_key,
  units_per_container = EXCLUDED.units_per_container,
  base_units_per_hour = EXCLUDED.base_units_per_hour,
  unit_base_sell_cash = EXCLUDED.unit_base_sell_cash,
  base_line_cost_cash = EXCLUDED.base_line_cost_cash,
  max_line_level = EXCLUDED.max_line_level,
  sort_order = EXCLUDED.sort_order;

CREATE TABLE IF NOT EXISTS public.trade_buyer_configs (
  buyer_key text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  region_ar text NOT NULL,
  region_en text NOT NULL,
  bonus_multiplier numeric(6,3) NOT NULL CHECK (bonus_multiplier >= 1.000),
  requested_goods text[] NOT NULL,
  sort_order int NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true
);

INSERT INTO public.trade_buyer_configs (
  buyer_key, name_ar, name_en, region_ar, region_en, bonus_multiplier, requested_goods, sort_order
)
VALUES
  ('dubai_retail', 'دبي القابضة للتجزئة', 'Dubai Retail Holding', 'الخليج العربي', 'Arabian Gulf', 1.050, ARRAY['luxury_fashion', 'colombian_espresso'], 1),
  ('berlin_renewable', 'اتحاد برلين للطاقة المتجددة', 'Berlin Renewable Consortium', 'الاتحاد الأوروبي', 'European Union', 1.080, ARRAY['solar_panels', 'industrial_turbines'], 2),
  ('tokyo_tech', 'مجموعة طوكيو للتكنولوجيا', 'Tokyo Tech Conglomerate', 'شرق آسيا', 'East Asia', 1.080, ARRAY['ai_chips', 'auto_parts'], 3),
  ('london_metals', 'بنك وخزائن لندن للمعادن', 'London Metals Bank & Vaults', 'المملكة المتحدة', 'United Kingdom', 1.070, ARRAY['gold_rare_metals', 'luxury_cars'], 4),
  ('singapore_trade', 'منظمة سنغافورة للتجارة الحرة', 'Singapore Free Trade Org', 'جنوب شرق آسيا', 'Southeast Asia', 1.060, ARRAY['auto_parts', 'luxury_fashion', 'colombian_espresso'], 5),
  ('north_africa_supply', 'هيئة إمداد شمال أفريقيا', 'North Africa Supply Authority', 'شمال أفريقيا', 'North Africa', 1.050, ARRAY['solar_panels', 'luxury_cars', 'industrial_turbines'], 6),
  ('zurich_private', 'النخبة المصرفية الخاصة زيورخ', 'Zurich Private Banking Elite', 'سويسرا', 'Switzerland', 1.090, ARRAY['gold_rare_metals', 'ai_chips'], 7)
ON CONFLICT (buyer_key) DO UPDATE SET
  name_ar = EXCLUDED.name_ar,
  name_en = EXCLUDED.name_en,
  region_ar = EXCLUDED.region_ar,
  region_en = EXCLUDED.region_en,
  bonus_multiplier = EXCLUDED.bonus_multiplier,
  requested_goods = EXCLUDED.requested_goods,
  sort_order = EXCLUDED.sort_order;

ALTER TABLE public.trade_global_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trade_good_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trade_sector_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trade_buyer_configs ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'trade_global_config' AND policyname = 'trade_global_config_select_auth') THEN
    CREATE POLICY trade_global_config_select_auth ON public.trade_global_config FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'trade_good_configs' AND policyname = 'trade_good_configs_select_auth') THEN
    CREATE POLICY trade_good_configs_select_auth ON public.trade_good_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'trade_sector_configs' AND policyname = 'trade_sector_configs_select_auth') THEN
    CREATE POLICY trade_sector_configs_select_auth ON public.trade_sector_configs FOR SELECT TO authenticated USING (true);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'trade_buyer_configs' AND policyname = 'trade_buyer_configs_select_auth') THEN
    CREATE POLICY trade_buyer_configs_select_auth ON public.trade_buyer_configs FOR SELECT TO authenticated USING (true);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.trade_global_config TO authenticated;
GRANT SELECT ON TABLE public.trade_good_configs TO authenticated;
GRANT SELECT ON TABLE public.trade_sector_configs TO authenticated;
GRANT SELECT ON TABLE public.trade_buyer_configs TO authenticated;

-- 2. Player State Tables
CREATE TABLE IF NOT EXISTS public.player_trade_companies (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  license_active boolean NOT NULL DEFAULT false,
  license_activated_at timestamptz NULL,
  warehouse_capacity int NOT NULL DEFAULT 10 CHECK (warehouse_capacity BETWEEN 10 AND 50),
  daily_containers_used int NOT NULL DEFAULT 0,
  daily_usage_date date NULL,
  shipments_completed int NOT NULL DEFAULT 0,
  total_trade_revenue_cash bigint NOT NULL DEFAULT 0,
  trade_reputation bigint NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.player_trade_sectors (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sector_key text NOT NULL REFERENCES public.trade_sector_configs(sector_key),
  stage1_level int NOT NULL DEFAULT 1 CHECK (stage1_level BETWEEN 1 AND 50),
  stage2_level int NOT NULL DEFAULT 1 CHECK (stage2_level BETWEEN 1 AND 50),
  stage3_level int NOT NULL DEFAULT 1 CHECK (stage3_level BETWEEN 1 AND 50),
  logistics_level int NOT NULL DEFAULT 1 CHECK (logistics_level BETWEEN 1 AND 50),
  units_stored numeric(12,2) NOT NULL DEFAULT 0 CHECK (units_stored >= 0),
  last_sync_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, sector_key)
);

CREATE TABLE IF NOT EXISTS public.player_trade_warehouse (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  good_key text NOT NULL REFERENCES public.trade_good_configs(good_key),
  containers int NOT NULL DEFAULT 0 CHECK (containers >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, good_key)
);

CREATE TABLE IF NOT EXISTS public.player_trade_daily_usage (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  usage_date date NOT NULL,
  good_key text NOT NULL REFERENCES public.trade_good_configs(good_key),
  imported_containers int NOT NULL DEFAULT 0,
  export_shipments_count int NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, usage_date, good_key)
);

CREATE TABLE IF NOT EXISTS public.player_trade_shipments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  direction text NOT NULL CHECK (direction IN ('import', 'export')),
  good_key text NOT NULL REFERENCES public.trade_good_configs(good_key),
  buyer_key text NULL REFERENCES public.trade_buyer_configs(buyer_key),
  containers int NOT NULL CHECK (containers BETWEEN 1 AND 10),
  cost_cash bigint NOT NULL DEFAULT 0,
  payout_cash bigint NOT NULL DEFAULT 0,
  buyer_multiplier numeric(6,3) NOT NULL DEFAULT 1.000,
  saturation_penalty_pct int NOT NULL DEFAULT 0,
  started_at timestamptz NOT NULL DEFAULT now(),
  arrives_at timestamptz NOT NULL,
  claimed boolean NOT NULL DEFAULT false,
  claimed_at timestamptz NULL
);

ALTER TABLE public.player_trade_companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_trade_sectors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_trade_warehouse ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_trade_daily_usage ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_trade_shipments ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_companies' AND policyname = 'player_trade_companies_select_own') THEN
    CREATE POLICY player_trade_companies_select_own ON public.player_trade_companies FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_sectors' AND policyname = 'player_trade_sectors_select_own') THEN
    CREATE POLICY player_trade_sectors_select_own ON public.player_trade_sectors FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_warehouse' AND policyname = 'player_trade_warehouse_select_own') THEN
    CREATE POLICY player_trade_warehouse_select_own ON public.player_trade_warehouse FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_daily_usage' AND policyname = 'player_trade_daily_usage_select_own') THEN
    CREATE POLICY player_trade_daily_usage_select_own ON public.player_trade_daily_usage FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'player_trade_shipments' AND policyname = 'player_trade_shipments_select_own') THEN
    CREATE POLICY player_trade_shipments_select_own ON public.player_trade_shipments FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END
$$;

GRANT SELECT ON TABLE public.player_trade_companies TO authenticated;
GRANT SELECT ON TABLE public.player_trade_sectors TO authenticated;
GRANT SELECT ON TABLE public.player_trade_warehouse TO authenticated;
GRANT SELECT ON TABLE public.player_trade_daily_usage TO authenticated;
GRANT SELECT ON TABLE public.player_trade_shipments TO authenticated;

-- 3. Pure Formula Helpers (1-to-1 Parity with Dart TradeCalculator)
CREATE OR REPLACE FUNCTION public._trade_bottleneck_efficiency_pct(
  p_s1 int,
  p_s2 int,
  p_s3 int
)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT GREATEST(
    65,
    100 - ((GREATEST(COALESCE(p_s1, 1), COALESCE(p_s2, 1), COALESCE(p_s3, 1))
           - LEAST(COALESCE(p_s1, 1), COALESCE(p_s2, 1), COALESCE(p_s3, 1))) * 5)
  );
$$;

CREATE OR REPLACE FUNCTION public._trade_sector_storage_cap(p_logistics_level int)
RETURNS int
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT 600 + ((GREATEST(1, COALESCE(p_logistics_level, 1)) - 1) * 100);
$$;

CREATE OR REPLACE FUNCTION public._trade_sector_line_cost(
  p_base_cost bigint,
  p_current_level int
)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT GREATEST(
    1::bigint,
    ROUND(p_base_cost::numeric * POWER(1.28::numeric, GREATEST(0, p_current_level - 1)))::bigint
  );
$$;

CREATE OR REPLACE FUNCTION public._trade_warehouse_expand_cost(p_current_capacity int)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE COALESCE(p_current_capacity, 10)
    WHEN 10 THEN 25000::bigint
    WHEN 20 THEN 60000::bigint
    WHEN 30 THEN 135000::bigint
    WHEN 40 THEN 280000::bigint
    ELSE 0::bigint
  END;
$$;

-- 4. Update recalculate_player_power_score safely (gear + buildings + troops + farm + trade)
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
  v_farm_power int := 0;
  v_trade_power int := 0;
  v_total_power int := 0;
BEGIN
  IF to_regprocedure('public.get_player_gear_bonuses(uuid)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(total_gear_power, 0)::int INTO v_gear_power
      FROM public.get_player_gear_bonuses(p_user_id);
    EXCEPTION WHEN OTHERS THEN
      v_gear_power := 0;
    END;
  END IF;

  SELECT COALESCE(SUM(b.level * 100), 0)::int
  INTO v_building_power
  FROM public.player_buildings b
  WHERE b.user_id = p_user_id;

  IF to_regclass('public.player_units') IS NOT NULL
     AND to_regprocedure('public.compute_unit_tier_stats(text,int)') IS NOT NULL THEN
    BEGIN
      SELECT COALESCE(
        SUM((u.ready_count + u.sheltered_count + u.marching_count) * st.power),
        0
      )::int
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
        + ((f.land_level - 1) * 250)
        + ((f.irrigation_level - 1) * 200)
        + ((f.fertilizer_level - 1) * 200)
        + ((f.silo_level - 1) * 200)
        + (f.workers_count * 150)
        + (f.cows_count * 100)
        + (f.hens_count * 60)
      ELSE 0 END,
      0
    )::int
    INTO v_farm_power
    FROM public.player_farms f
    WHERE f.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_trade_companies') IS NOT NULL THEN
    SELECT COALESCE(
      CASE WHEN c.license_active THEN
        c.trade_reputation + ((c.warehouse_capacity - 10) * 30)
      ELSE 0 END,
      0
    )::int
    INTO v_trade_power
    FROM public.player_trade_companies c
    WHERE c.user_id = p_user_id;
  END IF;

  IF to_regclass('public.player_trade_sectors') IS NOT NULL THEN
    v_trade_power := v_trade_power + COALESCE((
      SELECT SUM(((s.stage1_level - 1) + (s.stage2_level - 1) + (s.stage3_level - 1) + (s.logistics_level - 1)) * 40)::int
      FROM public.player_trade_sectors s
      WHERE s.user_id = p_user_id
    ), 0);
  END IF;

  v_total_power := GREATEST(
    0,
    COALESCE(v_gear_power, 0)
    + COALESCE(v_building_power, 0)
    + COALESCE(v_troop_power, 0)
    + COALESCE(v_farm_power, 0)
    + COALESCE(v_trade_power, 0)
  );

  UPDATE public.player_profiles
  SET power_score = v_total_power
  WHERE id = p_user_id OR user_id = p_user_id;

  IF to_regclass('public.world_map_tiles') IS NOT NULL THEN
    UPDATE public.world_map_tiles
    SET owner_power = v_total_power,
        updated_at = timezone('utc', now())
    WHERE owner_user_id = p_user_id
      AND tile_type = 'player_hq';
  END IF;

  RETURN v_total_power;
END;
$$;

-- 5. Internal Trade & Bottleneck Sector Sync
CREATE OR REPLACE FUNCTION public._trade_sync_locked(
  p_user_id uuid,
  p_now timestamptz
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_comp public.player_trade_companies%ROWTYPE;
  v_cairo_today date := (p_now AT TIME ZONE 'Africa/Cairo')::date;
  v_owner_col text := public.resolve_player_buildings_owner_col();
  v_owned_sector record;
  v_sec record;
  v_elapsed numeric;
  v_min_line int;
  v_eff_pct int;
  v_cap int;
  v_rate_per_hour numeric;
  v_added numeric;
BEGIN
  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RETURN;
  END IF;

  IF v_comp.daily_usage_date IS DISTINCT FROM v_cairo_today THEN
    UPDATE public.player_trade_companies
    SET daily_containers_used = 0,
        daily_usage_date = v_cairo_today,
        updated_at = p_now
    WHERE user_id = p_user_id;
  END IF;

  -- Ensure any owned factory building has a trade sector row (Lv 1 across 4 lines)
  FOR v_owned_sector IN
    EXECUTE format(
      'SELECT sc.sector_key FROM public.player_buildings b
       JOIN public.trade_sector_configs sc ON sc.sector_key = b.building_key
       WHERE b.%I = $1 AND b.level >= 1 AND sc.enabled = true',
      v_owner_col
    ) USING p_user_id
  LOOP
    INSERT INTO public.player_trade_sectors (user_id, sector_key, last_sync_at)
    VALUES (p_user_id, v_owned_sector.sector_key, p_now)
    ON CONFLICT (user_id, sector_key) DO NOTHING;
  END LOOP;

  -- Sync production under Bottleneck Law
  FOR v_sec IN
    SELECT s.*, sc.base_units_per_hour
    FROM public.player_trade_sectors s
    JOIN public.trade_sector_configs sc ON sc.sector_key = s.sector_key
    WHERE s.user_id = p_user_id
    FOR UPDATE OF s
  LOOP
    v_elapsed := GREATEST(0.0, EXTRACT(EPOCH FROM (p_now - v_sec.last_sync_at)));
    IF v_elapsed > 0 THEN
      v_min_line := LEAST(v_sec.stage1_level, v_sec.stage2_level, v_sec.stage3_level);
      v_eff_pct := public._trade_bottleneck_efficiency_pct(v_sec.stage1_level, v_sec.stage2_level, v_sec.stage3_level);
      v_cap := public._trade_sector_storage_cap(v_sec.logistics_level);
      v_rate_per_hour := v_sec.base_units_per_hour::numeric
        * v_min_line::numeric
        * (v_eff_pct::numeric / 100.0)
        * (1.0 + ((v_sec.logistics_level - 1)::numeric * 0.15));
      v_added := (v_elapsed / 3600.0) * v_rate_per_hour;

      UPDATE public.player_trade_sectors
      SET units_stored = LEAST(v_cap::numeric, units_stored + v_added),
          last_sync_at = p_now,
          updated_at = p_now
      WHERE user_id = p_user_id AND sector_key = v_sec.sector_key;
    END IF;
  END LOOP;
END;
$$;

-- 6. RPC 1: Activate Trade & Industrial Logistics Hub
CREATE OR REPLACE FUNCTION public.activate_trade_hub(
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
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_owner_col text := public.resolve_player_buildings_owner_col();
  v_owned_count int := 0;
  v_profile_json jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_comp public.player_trade_companies%ROWTYPE;
  v_cash bigint;
  v_cairo_today date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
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

  EXECUTE format(
    'SELECT COUNT(*)::int FROM public.player_buildings WHERE %I = $1 AND building_key IN (''import_export'',''food_factory'',''car_factory'',''chip_factory'',''petrochemicals'',''rocket_factory'') AND level >= 1',
    v_owner_col
  ) INTO v_owned_count USING v_user_id;

  IF COALESCE(v_owned_count, 0) <= 0 THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Construct Import/Export or an Industrial Factory first';
  END IF;

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;

  INSERT INTO public.player_trade_companies (user_id, daily_usage_date)
  VALUES (v_user_id, v_cairo_today)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF v_comp.license_active THEN
    PERFORM public._trade_sync_locked(v_user_id, v_now);
    RETURN jsonb_build_object('success', true, 'already_active', true, 'server_now_utc', v_now);
  END IF;

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_glob.license_cost_cash THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for Global Trade License';
  END IF;

  IF v_glob.license_cost_cash > 0 THEN
    UPDATE public.player_profiles
    SET cash = cash - v_glob.license_cost_cash
    WHERE id = v_user_id OR user_id = v_user_id;
  END IF;

  UPDATE public.player_trade_companies
  SET license_active = true,
      license_activated_at = v_now,
      daily_usage_date = v_cairo_today,
      updated_at = v_now
  WHERE user_id = v_user_id;

  PERFORM public._trade_sync_locked(v_user_id, v_now);
  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'cash_spent', v_glob.license_cost_cash,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'activate_trade_hub', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 7. RPC 2: Sync Trade Hub
CREATE OR REPLACE FUNCTION public.sync_trade_hub()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_now timestamptz := now();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  PERFORM public._trade_sync_locked(v_user_id, v_now);
  RETURN jsonb_build_object('success', true, 'server_now_utc', v_now);
END;
$$;

-- 8. RPC 3: Upgrade Industrial Sector Line (1..4, Max Lv 50)
CREATE OR REPLACE FUNCTION public.upgrade_trade_sector_line(
  p_sector_key text,
  p_line_index int,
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
  v_clean_sector text := lower(trim(COALESCE(p_sector_key, '')));
  v_line int := COALESCE(p_line_index, 1);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_comp public.player_trade_companies%ROWTYPE;
  v_cfg public.trade_sector_configs%ROWTYPE;
  v_sec public.player_trade_sectors%ROWTYPE;
  v_curr_level int;
  v_cost bigint;
  v_cash bigint;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated request';
  END IF;

  IF v_line NOT BETWEEN 1 AND 4 THEN
    RAISE EXCEPTION 'INVALID_LINE_INDEX:Line index must be 1..4';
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the Trade Hub license first';
  END IF;

  SELECT * INTO v_cfg FROM public.trade_sector_configs WHERE sector_key = v_clean_sector AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_SECTOR_KEY:Unknown industrial sector %', v_clean_sector;
  END IF;

  SELECT * INTO v_sec FROM public.player_trade_sectors WHERE user_id = v_user_id AND sector_key = v_clean_sector FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Construct this factory building in your city first';
  END IF;

  v_curr_level := CASE v_line
    WHEN 1 THEN v_sec.stage1_level
    WHEN 2 THEN v_sec.stage2_level
    WHEN 3 THEN v_sec.stage3_level
    ELSE v_sec.logistics_level
  END;

  IF v_curr_level >= v_cfg.max_line_level THEN
    RAISE EXCEPTION 'MAX_LEVEL:Line already at max level %', v_cfg.max_line_level;
  END IF;

  v_cost := public._trade_sector_line_cost(v_cfg.base_line_cost_cash, v_curr_level);
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for industrial line upgrade';
  END IF;

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_trade_sectors
  SET stage1_level = CASE WHEN v_line = 1 THEN v_curr_level + 1 ELSE stage1_level END,
      stage2_level = CASE WHEN v_line = 2 THEN v_curr_level + 1 ELSE stage2_level END,
      stage3_level = CASE WHEN v_line = 3 THEN v_curr_level + 1 ELSE stage3_level END,
      logistics_level = CASE WHEN v_line = 4 THEN v_curr_level + 1 ELSE logistics_level END,
      updated_at = v_now
  WHERE user_id = v_user_id AND sector_key = v_clean_sector;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'sector_key', v_clean_sector,
    'line_index', v_line,
    'new_level', v_curr_level + 1,
    'cash_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'upgrade_trade_sector_line', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 9. RPC 4: Instant Factory Liquidation (-15% Operating & Maintenance Fee)
CREATE OR REPLACE FUNCTION public.sell_industrial_units(
  p_sector_key text,
  p_quantity int,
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
  v_clean_sector text := lower(trim(COALESCE(p_sector_key, '')));
  v_qty int := GREATEST(1, COALESCE(p_quantity, 1));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_cfg public.trade_sector_configs%ROWTYPE;
  v_sec public.player_trade_sectors%ROWTYPE;
  v_available int;
  v_payout bigint;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;
  SELECT * INTO v_cfg FROM public.trade_sector_configs WHERE sector_key = v_clean_sector AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_SECTOR_KEY:Unknown sector %', v_clean_sector;
  END IF;

  SELECT * INTO v_sec FROM public.player_trade_sectors WHERE user_id = v_user_id AND sector_key = v_clean_sector FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Factory not constructed';
  END IF;

  v_available := FLOOR(v_sec.units_stored)::int;
  IF v_available < v_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_UNITS:Only % factory units available', v_available;
  END IF;

  v_payout := GREATEST(
    1::bigint,
    ROUND(v_qty::numeric * v_cfg.unit_base_sell_cash::numeric * ((100 - v_glob.factory_instant_sell_fee_pct)::numeric / 100.0))::bigint
  );

  UPDATE public.player_trade_sectors
  SET units_stored = units_stored - v_qty::numeric,
      updated_at = v_now
  WHERE user_id = v_user_id AND sector_key = v_clean_sector;

  UPDATE public.player_profiles
  SET cash = cash + v_payout
  WHERE id = v_user_id OR user_id = v_user_id;

  v_result := jsonb_build_object(
    'success', true,
    'sector_key', v_clean_sector,
    'units_sold', v_qty,
    'collected_cash', v_payout,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'sell_industrial_units', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 10. RPC 5: Convert Factory Units to Export Containers (100% FREE — 0% Fee)
CREATE OR REPLACE FUNCTION public.convert_industrial_to_containers(
  p_sector_key text,
  p_containers int,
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
  v_clean_sector text := lower(trim(COALESCE(p_sector_key, '')));
  v_containers int := GREATEST(1, COALESCE(p_containers, 1));
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_comp public.player_trade_companies%ROWTYPE;
  v_cfg public.trade_sector_configs%ROWTYPE;
  v_sec public.player_trade_sectors%ROWTYPE;
  v_needed_units int;
  v_wh_used int := 0;
  v_in_transit_imports int := 0;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate the Trade Hub license first';
  END IF;

  SELECT * INTO v_cfg FROM public.trade_sector_configs WHERE sector_key = v_clean_sector AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_SECTOR_KEY:Unknown sector %', v_clean_sector;
  END IF;

  SELECT * INTO v_sec FROM public.player_trade_sectors WHERE user_id = v_user_id AND sector_key = v_clean_sector FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'BUILDING_NOT_OWNED:Factory not constructed';
  END IF;

  v_needed_units := v_containers * v_cfg.units_per_container;
  IF FLOOR(v_sec.units_stored)::int < v_needed_units THEN
    RAISE EXCEPTION 'INSUFFICIENT_UNITS:Requires % units per container', v_cfg.units_per_container;
  END IF;

  SELECT COALESCE(SUM(containers), 0)::int INTO v_wh_used
  FROM public.player_trade_warehouse
  WHERE user_id = v_user_id;

  SELECT COALESCE(SUM(containers), 0)::int INTO v_in_transit_imports
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'import' AND claimed = false;

  IF v_wh_used + v_in_transit_imports + v_containers > v_comp.warehouse_capacity THEN
    RAISE EXCEPTION 'WAREHOUSE_FULL:Not enough container space in Import/Export warehouse';
  END IF;

  UPDATE public.player_trade_sectors
  SET units_stored = units_stored - v_needed_units::numeric,
      updated_at = v_now
  WHERE user_id = v_user_id AND sector_key = v_clean_sector;

  INSERT INTO public.player_trade_warehouse (user_id, good_key, containers, updated_at)
  VALUES (v_user_id, v_cfg.output_good_key, v_containers, v_now)
  ON CONFLICT (user_id, good_key) DO UPDATE SET
    containers = public.player_trade_warehouse.containers + EXCLUDED.containers,
    updated_at = v_now;

  v_result := jsonb_build_object(
    'success', true,
    'sector_key', v_clean_sector,
    'good_key', v_cfg.output_good_key,
    'containers_added', v_containers,
    'units_consumed', v_needed_units,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'convert_industrial_to_containers', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 11. RPC 6: Expand Global Warehouse Capacity (+10 up to 50)
CREATE OR REPLACE FUNCTION public.expand_trade_warehouse(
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
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_comp public.player_trade_companies%ROWTYPE;
  v_cost bigint;
  v_cash bigint;
  v_new_cap int;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;
  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate Trade Hub license first';
  END IF;

  IF v_comp.warehouse_capacity >= v_glob.max_warehouse_capacity THEN
    RAISE EXCEPTION 'MAX_LEVEL:Warehouse is already at max capacity %', v_glob.max_warehouse_capacity;
  END IF;

  v_cost := public._trade_warehouse_expand_cost(v_comp.warehouse_capacity);
  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for warehouse expansion';
  END IF;

  v_new_cap := LEAST(v_glob.max_warehouse_capacity, v_comp.warehouse_capacity + v_glob.warehouse_step);

  UPDATE public.player_profiles
  SET cash = cash - v_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_trade_companies
  SET warehouse_capacity = v_new_cap,
      updated_at = v_now
  WHERE user_id = v_user_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'new_capacity', v_new_cap,
    'cash_spent', v_cost,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'expand_trade_warehouse', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 12. RPC 7: Start International Import Shipment (Max 2 concurrent, Max 10 containers, 5% customs, Daily Quota)
CREATE OR REPLACE FUNCTION public.start_trade_import(
  p_good_key text,
  p_containers int,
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
  v_clean_good text := lower(trim(COALESCE(p_good_key, '')));
  v_containers int := COALESCE(p_containers, 1);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_comp public.player_trade_companies%ROWTYPE;
  v_good public.trade_good_configs%ROWTYPE;
  v_cairo_today date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
  v_active_imports int := 0;
  v_wh_used int := 0;
  v_in_transit_imports int := 0;
  v_good_imported_today int := 0;
  v_total_cost bigint;
  v_cash bigint;
  v_arrives_at timestamptz;
  v_shipment_id uuid;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;
  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate Trade Hub license first';
  END IF;

  IF v_containers < 1 OR v_containers > v_glob.max_containers_per_ship THEN
    RAISE EXCEPTION 'INVALID_CONTAINERS:Shipment limited to 1..% containers', v_glob.max_containers_per_ship;
  END IF;

  SELECT * INTO v_good FROM public.trade_good_configs WHERE good_key = v_clean_good AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_GOOD_KEY:Unknown good %', v_clean_good;
  END IF;

  SELECT COUNT(*)::int INTO v_active_imports
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'import' AND claimed = false;

  IF v_active_imports >= v_glob.max_concurrent_imports THEN
    RAISE EXCEPTION 'MAX_ACTIVE_IMPORTS:Max % concurrent imports active', v_glob.max_concurrent_imports;
  END IF;

  IF v_comp.daily_containers_used + v_containers > v_comp.warehouse_capacity THEN
    RAISE EXCEPTION 'DAILY_CAP_REACHED:Cairo daily trade container cap reached';
  END IF;

  SELECT COALESCE(imported_containers, 0) INTO v_good_imported_today
  FROM public.player_trade_daily_usage
  WHERE user_id = v_user_id AND usage_date = v_cairo_today AND good_key = v_clean_good;

  IF v_good.daily_quota IS NOT NULL AND (COALESCE(v_good_imported_today, 0) + v_containers > v_good.daily_quota) THEN
    RAISE EXCEPTION 'GOOD_QUOTA_REACHED:Daily quota reached for this good';
  END IF;

  SELECT COALESCE(SUM(containers), 0)::int INTO v_wh_used
  FROM public.player_trade_warehouse
  WHERE user_id = v_user_id;

  SELECT COALESCE(SUM(containers), 0)::int INTO v_in_transit_imports
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'import' AND claimed = false;

  IF v_wh_used + v_in_transit_imports + v_containers > v_comp.warehouse_capacity THEN
    RAISE EXCEPTION 'WAREHOUSE_FULL:Not enough warehouse space for arriving containers';
  END IF;

  v_total_cost := GREATEST(
    1::bigint,
    ROUND(v_containers::numeric * v_good.import_price_cash::numeric * ((100 + v_glob.customs_fee_pct)::numeric / 100.0))::bigint
  );

  v_cash := COALESCE(NULLIF(v_profile_json->>'cash', '')::bigint, 0);
  IF v_cash < v_total_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_CASH:Insufficient cash for import and customs fee';
  END IF;

  v_arrives_at := v_now + make_interval(secs => v_good.voyage_secs);

  UPDATE public.player_profiles
  SET cash = cash - v_total_cost
  WHERE id = v_user_id OR user_id = v_user_id;

  UPDATE public.player_trade_companies
  SET daily_containers_used = daily_containers_used + v_containers,
      daily_usage_date = v_cairo_today,
      updated_at = v_now
  WHERE user_id = v_user_id;

  INSERT INTO public.player_trade_daily_usage (user_id, usage_date, good_key, imported_containers)
  VALUES (v_user_id, v_cairo_today, v_clean_good, v_containers)
  ON CONFLICT (user_id, usage_date, good_key) DO UPDATE SET
    imported_containers = public.player_trade_daily_usage.imported_containers + EXCLUDED.imported_containers;

  INSERT INTO public.player_trade_shipments (
    user_id, direction, good_key, buyer_key, containers, cost_cash, payout_cash,
    buyer_multiplier, saturation_penalty_pct, started_at, arrives_at
  )
  VALUES (
    v_user_id, 'import', v_clean_good, NULL, v_containers, v_total_cost, 0,
    1.000, 0, v_now, v_arrives_at
  )
  RETURNING id INTO v_shipment_id;

  v_result := jsonb_build_object(
    'success', true,
    'shipment_id', v_shipment_id,
    'cash_spent', v_total_cost,
    'arrives_at', v_arrives_at,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_trade_import', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 13. RPC 8: Start International Export Shipment (7 Buyers, Saturation -5%/3 max -25%, 1 Active per Buyer)
CREATE OR REPLACE FUNCTION public.start_trade_export(
  p_good_key text,
  p_buyer_key text,
  p_containers int,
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
  v_clean_good text := lower(trim(COALESCE(p_good_key, '')));
  v_clean_buyer text := lower(trim(COALESCE(p_buyer_key, '')));
  v_containers int := COALESCE(p_containers, 1);
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_glob public.trade_global_config%ROWTYPE;
  v_comp public.player_trade_companies%ROWTYPE;
  v_good public.trade_good_configs%ROWTYPE;
  v_buyer public.trade_buyer_configs%ROWTYPE;
  v_cairo_today date := (v_now AT TIME ZONE 'Africa/Cairo')::date;
  v_active_exports int := 0;
  v_buyer_busy int := 0;
  v_owned_containers int := 0;
  v_exports_today int := 0;
  v_is_requested boolean := false;
  v_buyer_mult numeric(6,3);
  v_sat_penalty_pct int := 0;
  v_payout bigint;
  v_arrives_at timestamptz;
  v_shipment_id uuid;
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

  PERFORM public._trade_sync_locked(v_user_id, v_now);

  SELECT * INTO v_glob FROM public.trade_global_config WHERE id = 1;
  SELECT * INTO v_comp FROM public.player_trade_companies WHERE user_id = v_user_id FOR UPDATE;
  IF NOT FOUND OR NOT v_comp.license_active THEN
    RAISE EXCEPTION 'LICENSE_NOT_ACTIVE:Activate Trade Hub license first';
  END IF;

  IF v_containers < 1 OR v_containers > v_glob.max_containers_per_ship THEN
    RAISE EXCEPTION 'INVALID_CONTAINERS:Shipment limited to 1..% containers', v_glob.max_containers_per_ship;
  END IF;

  SELECT * INTO v_good FROM public.trade_good_configs WHERE good_key = v_clean_good AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_GOOD_KEY:Unknown good %', v_clean_good;
  END IF;

  SELECT * INTO v_buyer FROM public.trade_buyer_configs WHERE buyer_key = v_clean_buyer AND enabled = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INVALID_BUYER_KEY:Unknown buyer %', v_clean_buyer;
  END IF;

  SELECT COUNT(*)::int INTO v_active_exports
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'export' AND claimed = false;

  IF v_active_exports >= v_glob.max_concurrent_exports THEN
    RAISE EXCEPTION 'MAX_ACTIVE_EXPORTS:Max % concurrent exports active', v_glob.max_concurrent_exports;
  END IF;

  SELECT COUNT(*)::int INTO v_buyer_busy
  FROM public.player_trade_shipments
  WHERE user_id = v_user_id AND direction = 'export' AND buyer_key = v_clean_buyer AND claimed = false;

  IF v_buyer_busy > 0 THEN
    RAISE EXCEPTION 'BUYER_BUSY:This international buyer already has an active shipment';
  END IF;

  IF v_comp.daily_containers_used + v_containers > v_comp.warehouse_capacity THEN
    RAISE EXCEPTION 'DAILY_CAP_REACHED:Cairo daily trade container cap reached';
  END IF;

  SELECT COALESCE(containers, 0) INTO v_owned_containers
  FROM public.player_trade_warehouse
  WHERE user_id = v_user_id AND good_key = v_clean_good
  FOR UPDATE;

  IF COALESCE(v_owned_containers, 0) < v_containers THEN
    RAISE EXCEPTION 'INSUFFICIENT_CONTAINERS:Not enough containers of this good in warehouse';
  END IF;

  SELECT COALESCE(export_shipments_count, 0) INTO v_exports_today
  FROM public.player_trade_daily_usage
  WHERE user_id = v_user_id AND usage_date = v_cairo_today AND good_key = v_clean_good;

  v_is_requested := v_clean_good = ANY(v_buyer.requested_goods);
  IF v_is_requested THEN
    v_buyer_mult := v_buyer.bonus_multiplier;
  ELSE
    v_buyer_mult := ((100 - v_glob.unrequested_buyer_penalty_pct)::numeric / 100.0);
  END IF;

  v_sat_penalty_pct := LEAST(
    v_glob.saturation_max_pct,
    FLOOR(COALESCE(v_exports_today, 0)::numeric / v_glob.saturation_step_shipments::numeric)::int * v_glob.saturation_step_pct
  );

  v_payout := GREATEST(
    1::bigint,
    ROUND(
      v_containers::numeric
      * v_good.export_base_price_cash::numeric
      * v_buyer_mult
      * ((100 - v_sat_penalty_pct)::numeric / 100.0)
      * ((100 - v_glob.customs_fee_pct)::numeric / 100.0)
    )::bigint
  );

  v_arrives_at := v_now + make_interval(secs => v_good.voyage_secs);

  UPDATE public.player_trade_warehouse
  SET containers = containers - v_containers,
      updated_at = v_now
  WHERE user_id = v_user_id AND good_key = v_clean_good;

  UPDATE public.player_trade_companies
  SET daily_containers_used = daily_containers_used + v_containers,
      daily_usage_date = v_cairo_today,
      updated_at = v_now
  WHERE user_id = v_user_id;

  INSERT INTO public.player_trade_daily_usage (user_id, usage_date, good_key, export_shipments_count)
  VALUES (v_user_id, v_cairo_today, v_clean_good, 1)
  ON CONFLICT (user_id, usage_date, good_key) DO UPDATE SET
    export_shipments_count = public.player_trade_daily_usage.export_shipments_count + 1;

  INSERT INTO public.player_trade_shipments (
    user_id, direction, good_key, buyer_key, containers, cost_cash, payout_cash,
    buyer_multiplier, saturation_penalty_pct, started_at, arrives_at
  )
  VALUES (
    v_user_id, 'export', v_clean_good, v_clean_buyer, v_containers, 0, v_payout,
    v_buyer_mult, v_sat_penalty_pct, v_now, v_arrives_at
  )
  RETURNING id INTO v_shipment_id;

  v_result := jsonb_build_object(
    'success', true,
    'shipment_id', v_shipment_id,
    'expected_payout_cash', v_payout,
    'arrives_at', v_arrives_at,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'start_trade_export', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

-- 14. RPC 9: Speedup Trade Shipment using Bullion (Unified Formula + 30s Free Window)
CREATE OR REPLACE FUNCTION public.speedup_trade_shipment(
  p_shipment_id uuid,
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

  v_bullion := COALESCE(NULLIF(v_profile_json->>'bullion', '')::bigint, 0);
  IF v_bullion < v_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_BULLION:Requires % bullion for instant shipment finish', v_cost;
  END IF;

  IF v_cost > 0 THEN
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

-- 15. RPC 10: Claim Arrived Trade Shipment
CREATE OR REPLACE FUNCTION public.claim_trade_shipment(
  p_shipment_id uuid,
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
  v_idem_uuid uuid;
  v_existing_idem jsonb;
  v_profile_json jsonb;
  v_ship public.player_trade_shipments%ROWTYPE;
  v_rep_gain int := 0;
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
    RAISE EXCEPTION 'SHIPMENT_NOT_FOUND:Unclaimed shipment not found';
  END IF;

  IF v_ship.arrives_at > v_now THEN
    RAISE EXCEPTION 'SHIPMENT_NOT_READY:Shipment is still in transit';
  END IF;

  IF v_ship.direction = 'import' THEN
    INSERT INTO public.player_trade_warehouse (user_id, good_key, containers, updated_at)
    VALUES (v_user_id, v_ship.good_key, v_ship.containers, v_now)
    ON CONFLICT (user_id, good_key) DO UPDATE SET
      containers = public.player_trade_warehouse.containers + EXCLUDED.containers,
      updated_at = v_now;
    v_rep_gain := v_ship.containers * 5;
  ELSE
    UPDATE public.player_profiles
    SET cash = cash + v_ship.payout_cash
    WHERE id = v_user_id OR user_id = v_user_id;
    v_rep_gain := v_ship.containers * 15;
  END IF;

  UPDATE public.player_trade_companies
  SET shipments_completed = shipments_completed + 1,
      total_trade_revenue_cash = total_trade_revenue_cash + v_ship.payout_cash,
      trade_reputation = trade_reputation + v_rep_gain,
      updated_at = v_now
  WHERE user_id = v_user_id;

  UPDATE public.player_trade_shipments
  SET claimed = true,
      claimed_at = v_now
  WHERE id = p_shipment_id;

  PERFORM public.recalculate_player_power_score(v_user_id);

  v_result := jsonb_build_object(
    'success', true,
    'shipment_id', p_shipment_id,
    'direction', v_ship.direction,
    'containers', v_ship.containers,
    'collected_cash', v_ship.payout_cash,
    'reputation_gained', v_rep_gain,
    'server_now_utc', v_now
  );

  IF v_idem_uuid IS NOT NULL THEN
    INSERT INTO public.mutation_idempotency_keys (idempotency_key, user_id, action, response)
    VALUES (v_idem_uuid, v_user_id, 'claim_trade_shipment', v_result)
    ON CONFLICT (idempotency_key) DO NOTHING;
  END IF;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.recalculate_player_power_score(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.activate_trade_hub(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_trade_hub() TO authenticated;
GRANT EXECUTE ON FUNCTION public.upgrade_trade_sector_line(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.sell_industrial_units(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.convert_industrial_to_containers(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.expand_trade_warehouse(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_trade_import(text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_trade_export(text, text, int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.speedup_trade_shipment(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_trade_shipment(uuid, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
