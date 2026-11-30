-- Step 6.19: Seed Conquerors-style Royal Positions & Enemy Punishments + Rapid Mobilization Strategy

CREATE TABLE IF NOT EXISTS public.royal_titles (
  title_key text PRIMARY KEY,
  title_ar text NOT NULL,
  title_en text NOT NULL,
  buff_summary_ar text NOT NULL,
  buff_summary_en text NOT NULL,
  holder_user_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  holder_name text,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.royal_titles (title_key, title_ar, title_en, buff_summary_ar, buff_summary_en)
VALUES
  ('counselor', 'المستشار', 'Counselor', 'دفاع القوات +10% • سرعة البحث +8%', 'Troop Defense +10% • Research Speed +8%'),
  ('grand_vizier', 'الوزير', 'Grand Vizier', 'سرعة البناء +12% • سرعة البحث +10%', 'Build Speed +12% • Research Speed +10%'),
  ('marshal', 'المارشال', 'Field Marshal', 'هجوم القوات +12% • سعة المسيرة +8%', 'Troop Attack +12% • March Capacity +8%'),
  ('treasurer', 'أمين الخزينة', 'Royal Treasurer', 'إنتاج الكاش والموارد +15%', 'Cash & Resource Production +15%'),
  ('chief_justice', 'قاضي القضاة', 'Chief Justice', 'سرعة التدريب +12% • نقاط القوة +5%', 'Training Speed +12% • Troop HP +5%'),
  ('mufti', 'المفتي', 'Grand Mufti', 'سرعة علاج الجرحى +18% • سعة المستشفى +10%', 'Healing Speed +18% • Hospital Capacity +10%'),
  ('queen', 'الملكة', 'The Queen', 'سرعة المسيرة +15% • جمع الموارد +15%', 'March Speed +15% • Gather Speed +15%'),
  ('punish_lazy', 'كسول', 'Slacker', 'سرعة البناء -15% • إنتاج الموارد -10%', 'Build Speed -15% • Production -10%'),
  ('punish_coward', 'جبان', 'Coward', 'هجوم القوات -15%', 'Troop Attack -15%'),
  ('punish_fool', 'غبي', 'Fool', 'سرعة البحث -15%', 'Research Speed -15%'),
  ('punish_jester', 'مهرج', 'Jester', 'دفاع القوات -12%', 'Troop Defense -12%'),
  ('punish_prisoner', 'أسير', 'Prisoner', 'سرعة التدريب -20%', 'Training Speed -20%'),
  ('punish_mad', 'مجنون', 'Madman', 'سرعة المسيرة -15%', 'March Speed -15%'),
  ('punish_thief', 'لص', 'Thief', 'إنتاج الكاش والموارد -20%', 'Cash & Resource Production -20%'),
  ('punish_spy', 'جاسوس', 'Spy', 'سعة الحمولة والجمع -15%', 'Load & Gather Speed -15%')
ON CONFLICT (title_key) DO UPDATE SET
  title_ar = EXCLUDED.title_ar,
  title_en = EXCLUDED.title_en,
  buff_summary_ar = EXCLUDED.buff_summary_ar,
  buff_summary_en = EXCLUDED.buff_summary_en;
