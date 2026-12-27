-- Step 6.62: Multiply ALL Store Bundles rewards (bullion, bonus_bullion, resources, vip_points & every item) by 4x!

DO $$
DECLARE
  r record;
  v_new_rewards jsonb;
  v_new_items jsonb;
  v_k text;
  v_v text;
BEGIN
  FOR r IN SELECT id, rewards_json, bonus_bullion FROM public.store_bundles LOOP
    v_new_rewards := COALESCE(r.rewards_json, '{}'::jsonb);

    -- Multiply top-level numeric fields by 4
    FOR v_k, v_v IN
      SELECT key, value
      FROM jsonb_each_text(v_new_rewards)
      WHERE key <> 'items' AND value ~ '^[0-9]+$'
    LOOP
      v_new_rewards := jsonb_set(
        v_new_rewards,
        ARRAY[v_k],
        to_jsonb((v_v::bigint) * 4)
      );
    END LOOP;

    -- Multiply every item quantity inside rewards_json->'items' by 4
    IF jsonb_typeof(v_new_rewards->'items') = 'object' THEN
      v_new_items := '{}'::jsonb;
      FOR v_k, v_v IN
        SELECT key, value
        FROM jsonb_each_text(v_new_rewards->'items')
        WHERE value ~ '^[0-9]+$'
      LOOP
        v_new_items := v_new_items || jsonb_build_object(v_k, (v_v::bigint) * 4);
      END LOOP;
      v_new_rewards := jsonb_set(v_new_rewards, '{items}', v_new_items);
    END IF;

    UPDATE public.store_bundles
    SET
      rewards_json = v_new_rewards,
      bonus_bullion = COALESCE(r.bonus_bullion, 0) * 4,
      updated_at = now()
    WHERE id = r.id;
  END LOOP;
END $$;

-- Sync hardcoded numbers in bundle Arabic descriptions with the new 4x rewards
UPDATE public.store_bundles
SET description_ar = 'قيمة أسطورية 4×! 2,000 ذهب + 60 شظية بطل + 20 مفتاح تجنيد + 4 دروع 24س + 4M كاش وغذاء'
WHERE title_en = 'Golden Starter Pack';

UPDATE public.store_bundles
SET description_ar = '1,400 ذهب + 64× مسرّع 60د + 3.2M كاش وغذاء + 1.6M حديد وبترول'
WHERE title_en = 'Rapid Dev Pack';

UPDATE public.store_bundles
SET description_ar = '3,000 ذهب + 80 شظية بطل + 32 مفتاح تجنيد + 20 كتاب مهارة + 24× مسرّع 60د + 4M موارد'
WHERE title_en = 'Daily Heroes Pack';

UPDATE public.store_bundles
SET description_ar = 'قيمة أسطورية 4×! 6,000 ذهب + 100 شظية بطل + 32 مفتاح تجنيد + 24× مسرّع 3س + 8M موارد'
WHERE title_en = 'Imperial Value Pack';
