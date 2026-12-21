-- =============================================================================
-- KOM 2 - Step 6.41: Ensure player_profiles.is_admin & Grant Admin Access
-- =============================================================================
ALTER TABLE public.player_profiles
  ADD COLUMN IF NOT EXISTS is_admin boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.is_kom_admin(p_uid uuid DEFAULT auth.uid())
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ok boolean := false;
BEGIN
  IF p_uid IS NULL THEN
    RETURN false;
  END IF;

  IF to_regclass('public.admin_users') IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.admin_users
      WHERE user_id = p_uid AND COALESCE(is_active, true) = true
    ) INTO v_ok;
    IF v_ok THEN
      RETURN true;
    END IF;
  END IF;

  SELECT COALESCE(p.is_admin, false) INTO v_ok
  FROM public.player_profiles p
  WHERE p.id = p_uid OR p.user_id = p_uid
  LIMIT 1;

  RETURN COALESCE(v_ok, false);
END;
$$;

GRANT EXECUTE ON FUNCTION public.is_kom_admin(uuid) TO authenticated;

-- Grant admin access to tester@test.test in both admin_users & player_profiles
DO $$
DECLARE
  v_admin_uid uuid;
BEGIN
  SELECT id INTO v_admin_uid FROM auth.users WHERE lower(email) = 'tester@test.test' LIMIT 1;
  IF v_admin_uid IS NOT NULL THEN
    UPDATE public.player_profiles
    SET is_admin = true
    WHERE id = v_admin_uid OR user_id = v_admin_uid;

    IF to_regclass('public.admin_users') IS NOT NULL THEN
      INSERT INTO public.admin_users (user_id, email, role, is_active)
      VALUES (v_admin_uid, 'tester@test.test', 'super_admin', true)
      ON CONFLICT (user_id) DO UPDATE SET is_active = true, role = 'super_admin';
    END IF;
  END IF;
END $$;
