-- =============================================================================
-- KOM 2 - Step 6.30: Instant Hotfix for world_map_seeded_chunks 600x600 Constraint
-- =============================================================================
-- Drops old 0..19 chunk_x / chunk_y CHECK constraints on world_map_seeded_chunks
-- and replaces them with 0..59 so Royal Capital (300,300) and all 4 Regional
-- Cities load immediately in get_world_map_viewport!
-- =============================================================================

DO $$
DECLARE
  v_con record;
BEGIN
  FOR v_con IN
    SELECT conname
    FROM pg_constraint
    WHERE conrelid = 'public.world_map_seeded_chunks'::regclass
      AND contype = 'c'
  LOOP
    EXECUTE format(
      'ALTER TABLE public.world_map_seeded_chunks DROP CONSTRAINT IF EXISTS %I',
      v_con.conname
    );
  END LOOP;
END
$$;

ALTER TABLE public.world_map_seeded_chunks
  ADD CONSTRAINT world_map_seeded_chunks_chunk_x_check CHECK (chunk_x >= 0 AND chunk_x <= 59),
  ADD CONSTRAINT world_map_seeded_chunks_chunk_y_check CHECK (chunk_y >= 0 AND chunk_y <= 59);
