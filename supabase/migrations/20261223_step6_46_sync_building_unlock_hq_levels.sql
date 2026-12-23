-- =============================================================================
-- Arab Empire — Step 6.46: Sync get_building_unlock_hq_level with Flutter UI
-- =============================================================================
-- Fixes mismatch where SQL still had legacy KOM1 HQ gates (oil_refinery=23,
-- hospital=17, solar_power=16, corporate_bank=18, hr_office=5, gear_workshop=8,
-- alliance_hq=7) instead of the active KOM2/Arab Empire gates shown in-game.
-- Safe to run multiple times (idempotent).
-- =============================================================================

CREATE OR REPLACE FUNCTION public.get_building_unlock_hq_level(p_building_key text)
RETURNS integer
LANGUAGE sql
IMMUTABLE
AS $function$
  SELECT CASE public._normalize_barracks_key(p_building_key)
    WHEN 'parent_hq' THEN 1
    WHEN 'corporate_bank' THEN 1
    WHEN 'farm' THEN 1
    WHEN 'infantry_barracks' THEN 1
    WHEN 'kiosk' THEN 1
    WHEN 'coffee_cart' THEN 1
    WHEN 'grain_silo' THEN 1
    WHEN 'supermarket' THEN 1
    WHEN 'software_company' THEN 1
    WHEN 'shipping_company' THEN 1
    WHEN 'hr_office' THEN 2
    WHEN 'snipers_barracks' THEN 2
    WHEN 'hospital' THEN 3
    WHEN 'iron_foundry' THEN 3
    WHEN 'cargo_barracks' THEN 3
    WHEN 'research_center' THEN 4
    WHEN 'war_machines_barracks' THEN 4
    WHEN 'gear_workshop' THEN 5
    WHEN 'alliance_hq' THEN 6
    WHEN 'storage' THEN 6
    WHEN 'oil_refinery' THEN 6
    WHEN 'oil_extractor' THEN 6
    WHEN 'solar_power' THEN 8
    WHEN 'import_export' THEN 11
    WHEN 'food_factory' THEN 12
    WHEN 'production_studio' THEN 14
    WHEN 'car_factory' THEN 20
    WHEN 'chip_factory' THEN 21
    WHEN 'petrochemicals' THEN 22
    WHEN 'airport' THEN 25
    WHEN 'rocket_factory' THEN 26
    WHEN 'satellites' THEN 28
    WHEN 'space_station' THEN 30
    ELSE 1
  END;
$function$;

-- Ensure legacy `player_id` alias exists on player_buildings so speedup_activity_with_items
-- and any legacy RPC referencing player_id works seamlessly alongside user_id.
ALTER TABLE public.player_buildings
  ADD COLUMN IF NOT EXISTS player_id uuid GENERATED ALWAYS AS (user_id) STORED;

-- Fix handle_new_auth_user trigger to read `company_name` from auth signup metadata
CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_name text := COALESCE(
    NULLIF(trim(NEW.raw_user_meta_data->>'company_name'), ''),
    NULLIF(trim(NEW.raw_user_meta_data->>'display_name'), ''),
    split_part(COALESCE(NEW.email, 'Commander'), '@', 1)
  );
BEGIN
  INSERT INTO public.player_profiles (id, user_id, display_name)
  VALUES (NEW.id, NEW.id, v_name)
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

-- Fix farm -> food and oil_refinery -> oil production in economy_building_configs
UPDATE public.economy_building_configs
SET output_resource = 'food',
    worker_wage_per_hour = 0,
    supply_cost_per_hour_base = 1
WHERE building_key = 'farm';

UPDATE public.economy_building_configs
SET output_resource = 'oil',
    worker_wage_per_hour = 0,
    supply_cost_per_hour_base = 1
WHERE building_key = 'oil_refinery';

-- Ensure legacy build_queue table exists so REST polling never returns 404
CREATE TABLE IF NOT EXISTS public.build_queue (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  building_id uuid REFERENCES public.player_buildings(id) ON DELETE CASCADE,
  building_key text,
  target_level int,
  started_at timestamptz DEFAULT timezone('utc', now()),
  ends_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);
CREATE INDEX IF NOT EXISTS idx_build_queue_user_id ON public.build_queue (user_id);
ALTER TABLE public.build_queue ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='build_queue' AND policyname='build_queue_select_own') THEN
    CREATE POLICY build_queue_select_own ON public.build_queue FOR SELECT TO authenticated USING (auth.uid() = user_id);
  END IF;
END $$;
GRANT SELECT ON public.build_queue TO authenticated;




