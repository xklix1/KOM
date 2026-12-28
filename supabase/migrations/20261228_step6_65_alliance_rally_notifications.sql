-- Step 6.65: Automatic Alliance Rally Notifications (System Mail + Alliance Chat Alert)

CREATE OR REPLACE FUNCTION public._trg_notify_alliance_on_rally()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_alliance_id uuid;
  v_leader_name text := COALESCE(NEW.leader_name, 'قائد التحالف');
  v_target_label text := COALESCE(NEW.target_label, 'هدف معادي');
  v_account_code text := '';
  v_avatar_id text := '';
BEGIN
  SELECT alliance_id
    INTO v_alliance_id
    FROM public.alliance_members
   WHERE user_id = NEW.leader_user_id
   LIMIT 1;

  IF v_alliance_id IS NULL THEN
    RETURN NEW;
  END IF;

  -- 1. Send instant notification mail to every alliance teammate
  INSERT INTO public.player_system_mails (
    user_id,
    folder,
    title_ar,
    title_en,
    body_ar,
    body_en,
    rewards_json,
    is_read,
    is_starred,
    rewards_claimed,
    created_at
  )
  SELECT
    am.user_id,
    'notifications',
    '⚔️ حشد هجومي جديد من التحالف!',
    '⚔️ New Alliance Rally Launched!',
    'أطلق القائد ' || v_leader_name || ' حشداً هجومياً على «' || v_target_label || '» عند الإحداثيات (' || NEW.target_x || ', ' || NEW.target_y || '). انضم الآن من واجهة التحالف ← الحشود والمعارك!',
    'Commander ' || v_leader_name || ' launched a rally against ' || v_target_label || ' at (' || NEW.target_x || ', ' || NEW.target_y || '). Join now from Alliance -> Rallies & Battles!',
    '{}'::jsonb,
    false,
    false,
    true,
    now()
  FROM public.alliance_members am
  WHERE am.alliance_id = v_alliance_id
    AND am.user_id <> NEW.leader_user_id;

  -- 2. Post instant rally alert in Alliance Chat so online members see it immediately
  SELECT COALESCE(account_code, ''), COALESCE(avatar_id, '')
    INTO v_account_code, v_avatar_id
    FROM public.player_profiles
   WHERE id = NEW.leader_user_id;

  INSERT INTO public.chat_messages (
    channel,
    sender_id,
    sender_name,
    sender_account_code,
    sender_avatar_id,
    alliance_id,
    body,
    created_at
  )
  VALUES (
    'alliance',
    NEW.leader_user_id,
    v_leader_name,
    v_account_code,
    v_avatar_id,
    v_alliance_id,
    '⚔️ [حشد هجومي] أطلقت حشداً على «' || v_target_label || '» (' || NEW.target_x || ', ' || NEW.target_y || ') — انضموا الآن من واجهة التحالف!',
    now()
  );

  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_alliance_on_rally ON public.world_rallies;
CREATE TRIGGER trg_notify_alliance_on_rally
  AFTER INSERT ON public.world_rallies
  FOR EACH ROW EXECUTE FUNCTION public._trg_notify_alliance_on_rally();
