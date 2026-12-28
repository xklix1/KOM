-- Step 6.64: Rebalance all Store Bundles from 4x down to 2x (divide all numeric rewards & bonus_bullion by 2).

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

    -- Halve top-level numeric fields (4x -> 2x)
    FOR v_k, v_v IN
      SELECT key, value
      FROM jsonb_each_text(v_new_rewards)
      WHERE key <> 'items' AND value ~ '^[0-9]+$'
    LOOP
      v_new_rewards := jsonb_set(
        v_new_rewards,
        ARRAY[v_k],
        to_jsonb(GREATEST(1, ROUND((v_v::numeric) / 2.0)::bigint))
      );
    END LOOP;

    -- Halve every item quantity inside rewards_json->'items' (4x -> 2x)
    IF jsonb_typeof(v_new_rewards->'items') = 'object' THEN
      v_new_items := '{}'::jsonb;
      FOR v_k, v_v IN
        SELECT key, value
        FROM jsonb_each_text(v_new_rewards->'items')
        WHERE value ~ '^[0-9]+$'
      LOOP
        v_new_items := v_new_items || jsonb_build_object(v_k, GREATEST(1, ROUND((v_v::numeric) / 2.0)::bigint));
      END LOOP;
      v_new_rewards := jsonb_set(v_new_rewards, '{items}', v_new_items);
    END IF;

    UPDATE public.store_bundles
    SET
      rewards_json = v_new_rewards,
      bonus_bullion = GREATEST(0, ROUND((COALESCE(r.bonus_bullion, 0)::numeric) / 2.0)::int),
      updated_at = now()
    WHERE id = r.id;
  END LOOP;
END $$;

-- Sync hardcoded numbers in bundle Arabic descriptions with the new 2x rewards
UPDATE public.store_bundles
SET description_ar = 'قيمة مضاعفة 2×! 1,000 ذهب + 30 شظية بطل + 10 مفاتيح تجنيد + 2 درع 24س + 2M كاش وغذاء'
WHERE title_en = 'Golden Starter Pack';

UPDATE public.store_bundles
SET description_ar = '700 ذهب + 32× مسرّع 60د + 1.6M كاش وغذاء + 800K حديد وبترول'
WHERE title_en = 'Rapid Dev Pack';

UPDATE public.store_bundles
SET description_ar = '1,500 ذهب + 40 شظية بطل + 16 مفتاح تجنيد + 10 كتب مهارة + 15 كتاب خبرة + 12× مسرّع 60د + 2M موارد'
WHERE title_en = 'Daily Heroes Pack';

UPDATE public.store_bundles
SET description_ar = 'قيمة مضاعفة 2×! 3,000 ذهب + 50 شظية بطل + 16 مفتاح تجنيد + 30 كتاب خبرة + 12× مسرّع 3س + 4M موارد'
WHERE title_en = 'Imperial Value Pack';
