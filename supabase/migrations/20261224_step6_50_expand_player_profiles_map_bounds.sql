-- Step 6.50: Expand player_profiles map_x/map_y check constraints to match 600x600 world map (0..599).
ALTER TABLE public.player_profiles
  DROP CONSTRAINT IF EXISTS player_profiles_map_x_check,
  DROP CONSTRAINT IF EXISTS player_profiles_map_y_check;

ALTER TABLE public.player_profiles
  ADD CONSTRAINT player_profiles_map_x_check CHECK (map_x IS NULL OR (map_x >= 0 AND map_x <= 599)),
  ADD CONSTRAINT player_profiles_map_y_check CHECK (map_y IS NULL OR (map_y >= 0 AND map_y <= 599));
