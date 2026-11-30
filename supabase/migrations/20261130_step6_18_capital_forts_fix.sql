-- =========================================================================
-- Step 6.18: Rename Global Exchange -> Royal Capital & Seed 4 Regional Cities
-- =========================================================================

-- 1. Rename center tile (100, 100) owner_name to Royal Capital (العاصمة الملكية)
UPDATE public.world_map_tiles
SET owner_name = 'العاصمة الملكية',
    occupant_title = COALESCE(NULLIF(occupant_title, 'ملك المال'), 'ملك السيرفر'),
    updated_at = timezone('utc', now())
WHERE x = 100
  AND y = 100
  AND tile_type = 'global_exchange';

-- 2. Extend world_map_tiles_tile_type_check to allow 'regional_city'
DO $$
DECLARE
  v_cname text;
BEGIN
  FOR v_cname IN
    SELECT c.conname
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'world_map_tiles'
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ILIKE '%tile_type%'
  LOOP
    EXECUTE format('ALTER TABLE public.world_map_tiles DROP CONSTRAINT IF EXISTS %I', v_cname);
  END LOOP;

  ALTER TABLE public.world_map_tiles
    ADD CONSTRAINT world_map_tiles_tile_type_check CHECK (
      tile_type IN (
        'global_exchange',
        'regional_city',
        'alliance_base',
        'player_hq',
        'oil_well',
        'mineral_mine',
        'farmland',
        'power_plant',
        'pve_firm',
        'rebel_camp',
        'camp',
        'empty'
      )
    );
END;
$$;

-- 3. Seed 4 Regional Cities in the 4 quadrants of the 200x200 World Map
INSERT INTO public.world_map_tiles (
  x, y, tile_type, level, owner_name, owner_power, metadata, updated_at
)
VALUES
  (
    50, 50, 'regional_city', 25, 'مدينة الشمال الاقتصادية', 30000,
    jsonb_build_object('city_slot', 1, 'buff_ar', '+15% إنتاج الموارد للتحالف', 'buff_en', '+15% Alliance Resource Output'),
    timezone('utc', now())
  ),
  (
    150, 50, 'regional_city', 25, 'مدينة الشرق العسكرية', 30000,
    jsonb_build_object('city_slot', 2, 'buff_ar', '+10% هجوم قوات التحالف', 'buff_en', '+10% Alliance Attack'),
    timezone('utc', now())
  ),
  (
    50, 150, 'regional_city', 25, 'مدينة الغرب الدفاعية', 30000,
    jsonb_build_object('city_slot', 3, 'buff_ar', '+10% دفاع قوات التحالف', 'buff_en', '+10% Alliance Defense'),
    timezone('utc', now())
  ),
  (
    150, 150, 'regional_city', 25, 'مدينة الجنوب اللوجستية', 30000,
    jsonb_build_object('city_slot', 4, 'buff_ar', '+15% سرعة مسير التحالف', 'buff_en', '+15% Alliance March Speed'),
    timezone('utc', now())
  )
ON CONFLICT (x, y) DO UPDATE
SET tile_type = 'regional_city',
    level = 25,
    owner_name = COALESCE(NULLIF(public.world_map_tiles.owner_name, ''), EXCLUDED.owner_name),
    owner_power = GREATEST(COALESCE(public.world_map_tiles.owner_power, 0), 30000),
    metadata = COALESCE(public.world_map_tiles.metadata, '{}'::jsonb) || EXCLUDED.metadata,
    updated_at = timezone('utc', now());
