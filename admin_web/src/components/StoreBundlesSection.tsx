import { useCallback, useEffect, useState } from 'react';
import { PackagePlus, Trash2, Upload, Edit3, RefreshCw } from 'lucide-react';
import { supabaseClient } from '../lib/supabase';
import type { Locale } from '../types/admin';

interface StoreBundleRow {
  id: string;
  title_ar: string;
  title_en: string;
  description_ar: string;
  price_topup: number;
  value_pct: number;
  badge_text: string;
  purchase_limit_type: string;
  max_purchases: number;
  category: string;
  banner_image_url: string;
  bonus_bullion: number;
  bonus_pct: number;
  expires_at: string | null;
  is_active: boolean;
  sort_order: number;
  total_sales_count?: number;
  rewards_json: {
    bullion?: number;
    cash?: number;
    food?: number;
    iron?: number;
    oil?: number;
    vip_points?: number;
    items?: Record<string, number>;
  };
}

const BAG_ITEMS: Array<{ key: string; label: string }> = [
  { key: 'speedup_5m', label: 'مسرّع 5 دقائق' },
  { key: 'speedup_15m', label: 'مسرّع 15 دقيقة' },
  { key: 'speedup_60m', label: 'مسرّع 1 ساعة' },
  { key: 'speedup_3h', label: 'مسرّع 3 ساعات' },
  { key: 'speedup_8h', label: 'مسرّع 8 ساعات' },
  { key: 'crate_cash_25k', label: 'حقيبة كاش (25K)' },
  { key: 'crate_cash_100k', label: 'خزينة كاش (100K)' },
  { key: 'crate_food_25k', label: 'قافلة غذاء (25K)' },
  { key: 'crate_iron_25k', label: 'سبائك حديد (25K)' },
  { key: 'crate_oil_10k', label: 'ناقلة بترول (10K)' },
  { key: 'gear_mat_titanium', label: 'سبائك التيتانيوم' },
  { key: 'gear_mat_blueprint', label: 'مخططات تكتيكية' },
  { key: 'gear_mat_microchip', label: 'شرائح إلكترونية' },
  { key: 'gear_mat_power_core', label: 'نواة طاقة عسكرية' },
  { key: 'crystal_pouch_lv1', label: 'حافظة كريستالات Lv.1' },
  { key: 'crystal_red_lv6', label: 'كريستال أحمر Lv.6' },
  { key: 'crystal_blue_lv6', label: 'كريستال أزرق Lv.6' },
  { key: 'crystal_green_lv6', label: 'كريستال أخضر Lv.6' },
  { key: 'crystal_purple_lv6', label: 'كريستال بنفسجي Lv.6' },
  { key: 'shield_8h', label: 'درع سلام 8 ساعات' },
  { key: 'shield_24h', label: 'درع سلام 24 ساعة' },
  { key: 'anti_spy_24h', label: 'مضاد تجسس 24 ساعة' },
  { key: 'atk_boost_25_24h', label: 'تعزيز الهجوم +25% (24س)' },
  { key: 'def_boost_25_24h', label: 'تعزيز الدفاع +25% (24س)' },
  { key: 'march_size_25_4h', label: 'توسعة قوات +25% (4س)' },
  { key: 'gather_boost_50_24h', label: 'تسريع الجمع +50% (24س)' },
  { key: 'production_boost_50_24h', label: 'تسريع الإنتاج +50% (24س)' },
  { key: 'training_boost_25_4h', label: 'تسريع التدريب +25% (4س)' },
  { key: 'research_boost_25_4h', label: 'سرعة الأبحاث +25% (4س)' },
  { key: 'recall_all_marches', label: 'إسترجاع جميع القوات' },
  { key: 'city_relocate', label: 'بطاقة نقل المدينة' },
  { key: 'vip_points_500', label: 'شارة VIP ذهبية (+500)' },
  { key: 'hero_xp_book_large', label: 'مخطوطة القيادة (2,500)' },
  { key: 'hero_shard_generic', label: 'شظايا بطل عامة' },
  { key: 'hero_skill_book', label: 'كتاب مهارات الأبطال' },
  { key: 'hero_recruit_ticket', label: 'مفتاح تجنيد الأبطال' },
];

interface StoreBundlesSectionProps {
  locale: Locale;
}

export function StoreBundlesSection({ locale }: StoreBundlesSectionProps) {
  const isArabic = locale === 'ar';
  const [bundles, setBundles] = useState<StoreBundleRow[]>([]);
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [msg, setMsg] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);

  // Form state
  const [editingId, setEditingId] = useState<string | null>(null);
  const [titleAr, setTitleAr] = useState('');
  const [descAr, setDescAr] = useState('');
  const [category, setCategory] = useState<'value' | 'offer' | 'hero'>('value');
  const [priceUsd, setPriceUsd] = useState('4.99');
  const [badgeText, setBadgeText] = useState('الأكثر طلباً');
  const [bannerUrl, setBannerUrl] = useState('');
  const [limitType, setLimitType] = useState('total');
  const [maxPurchases, setMaxPurchases] = useState('2');
  const [durationDays, setDurationDays] = useState('0'); // 0 = permanent
  const [bullion, setBullion] = useState('1200');
  const [bonusBullion, setBonusBullion] = useState('600');
  const [bonusPct, setBonusPct] = useState('50');
  const [cash, setCash] = useState('0');
  const [food, setFood] = useState('0');
  const [iron, setIron] = useState('0');
  const [oil, setOil] = useState('0');
  const [vipPoints, setVipPoints] = useState('0');
  const [isActive, setIsActive] = useState(true);
  const [sortOrder, setSortOrder] = useState('10');
  const [items, setItems] = useState<Record<string, number>>({});
  const [pickerKey, setPickerKey] = useState(BAG_ITEMS[0].key);
  const [pickerQty, setPickerQty] = useState('5');

  const loadBundles = useCallback(async () => {
    if (!supabaseClient) return;
    setLoading(true);
    setErr(null);
    try {
      const { data, error } = await supabaseClient.rpc('admin_list_all_bundles');
      if (error) throw error;
      const list = (data as { bundles?: StoreBundleRow[] } | null)?.bundles ?? [];
      setBundles(list);
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadBundles();
  }, [loadBundles]);

  const resetForm = () => {
    setEditingId(null);
    setTitleAr('');
    setDescAr('');
    setCategory('value');
    setPriceUsd('4.99');
    setBadgeText('الأكثر طلباً');
    setBannerUrl('');
    setLimitType('total');
    setMaxPurchases('2');
    setDurationDays('0');
    setBullion('1200');
    setBonusBullion('600');
    setBonusPct('50');
    setCash('0');
    setFood('0');
    setIron('0');
    setOil('0');
    setVipPoints('0');
    setIsActive(true);
    setSortOrder('10');
    setItems({});
  };

  const startEdit = (b: StoreBundleRow) => {
    setEditingId(b.id);
    setTitleAr(b.title_ar ?? '');
    setDescAr(b.description_ar ?? '');
    setCategory(
      b.category === 'offer' || b.category === 'hero' ? b.category : 'value',
    );
    setPriceUsd(String(b.price_topup ?? 4.99));
    setBadgeText(b.badge_text ?? 'عرض مميز');
    setBannerUrl(b.banner_image_url ?? '');
    setLimitType(b.purchase_limit_type === 'once' ? 'total' : b.purchase_limit_type ?? 'total');
    setMaxPurchases(String(b.max_purchases ?? 1));
    if (b.expires_at) {
      const diffDays = Math.max(
        1,
        Math.ceil(
          (new Date(b.expires_at).getTime() - Date.now()) / (1000 * 60 * 60 * 24),
        ),
      );
      setDurationDays(String(diffDays));
    } else {
      setDurationDays('0');
    }
    setBullion(String(b.rewards_json?.bullion ?? 0));
    setBonusBullion(String(b.bonus_bullion ?? 0));
    setBonusPct(String(b.bonus_pct ?? 0));
    setCash(String(b.rewards_json?.cash ?? 0));
    setFood(String(b.rewards_json?.food ?? 0));
    setIron(String(b.rewards_json?.iron ?? 0));
    setOil(String(b.rewards_json?.oil ?? 0));
    setVipPoints(String(b.rewards_json?.vip_points ?? 0));
    setIsActive(b.is_active !== false);
    setSortOrder(String(b.sort_order ?? 10));
    setItems({ ...(b.rewards_json?.items ?? {}) });
  };

  const handleUploadBanner = async (file: File | undefined) => {
    if (!file || !supabaseClient) return;
    setUploading(true);
    setErr(null);
    try {
      const ext = file.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      const path = `banner_${Date.now()}.${ext}`;
      const { error } = await supabaseClient.storage
        .from('bundle-banners')
        .upload(path, file, { upsert: true, contentType: file.type });
      if (error) throw error;
      const { data } = supabaseClient.storage
        .from('bundle-banners')
        .getPublicUrl(path);
      setBannerUrl(data.publicUrl);
      setMsg(isArabic ? 'تم رفع صورة البانر بنجاح!' : 'Banner uploaded!');
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    } finally {
      setUploading(false);
    }
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!supabaseClient || !titleAr.trim()) return;
    setSaving(true);
    setErr(null);
    setMsg(null);
    try {
      const days = Number(durationDays) || 0;
      const expiresAt =
        days > 0 ? new Date(Date.now() + days * 86400 * 1000).toISOString() : null;
      const rewards: Record<string, unknown> = {
        bullion: Number(bullion) || 0,
        items,
      };
      if (Number(cash) > 0) rewards.cash = Number(cash);
      if (Number(food) > 0) rewards.food = Number(food);
      if (Number(iron) > 0) rewards.iron = Number(iron);
      if (Number(oil) > 0) rewards.oil = Number(oil);
      if (Number(vipPoints) > 0) rewards.vip_points = Number(vipPoints);

      const { error } = await supabaseClient.rpc('admin_upsert_store_bundle', {
        p_id: editingId,
        p_title_ar: titleAr.trim(),
        p_title_en: titleAr.trim(),
        p_desc_ar: descAr.trim(),
        p_price: Number(priceUsd) || 4.99,
        p_value_pct: 400,
        p_badge: badgeText.trim(),
        p_limit_type: limitType,
        p_rewards: rewards,
        p_is_active: isActive,
        p_sort_order: Number(sortOrder) || 10,
        p_category: category,
        p_banner_image_url: bannerUrl.trim(),
        p_max_purchases: limitType === 'unlimited' ? 0 : Math.max(1, Number(maxPurchases) || 1),
        p_bonus_bullion: Number(bonusBullion) || 0,
        p_bonus_pct: Number(bonusPct) || 0,
        p_starts_at: null,
        p_expires_at: expiresAt,
      });
      if (error) throw error;
      setMsg(isArabic ? 'تم حفظ الحزمة ونشرها في المتجر!' : 'Bundle saved!');
      resetForm();
      await loadBundles();
    } catch (e2) {
      setErr(e2 instanceof Error ? e2.message : String(e2));
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async (id: string) => {
    if (!supabaseClient) return;
    try {
      const { error } = await supabaseClient.rpc('admin_delete_store_bundle', {
        p_id: id,
      });
      if (error) throw error;
      await loadBundles();
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    }
  };

  return (
    <div style={{ display: 'grid', gap: 18 }}>
      {err && <div className="alert alert-danger">{err}</div>}
      {msg && <div className="alert alert-success">{msg}</div>}

      <form className="card" onSubmit={(e) => void handleSave(e)}>
        <div className="card-header">
          <h3>
            <PackagePlus size={18} style={{ marginInlineEnd: 8 }} />
            {editingId
              ? isArabic
                ? 'تعديل الحزمة'
                : 'Edit Bundle'
              : isArabic
                ? 'إنشاء حزمة متجر جديدة'
                : 'Create Store Bundle'}
          </h3>
          {editingId && (
            <button type="button" className="btn btn-secondary btn-sm" onClick={resetForm}>
              {isArabic ? 'حزمة جديدة' : 'New Bundle'}
            </button>
          )}
        </div>

        {/* Banner Preview & Upload (16:9 - 1200x675) */}
        <div style={{ marginBottom: 14 }}>
          <label className="form-label">
            {isArabic
              ? 'صورة البانر (الأبعاد المثالية: 1200×675 — نسبة 16:9)'
              : 'Banner Image (Recommended: 1200×675 — 16:9)'}
          </label>
          <div
            style={{
              aspectRatio: '16 / 9',
              maxWidth: 420,
              background: '#0d1424',
              border: '1px solid var(--border-subtle)',
              borderRadius: 10,
              overflow: 'hidden',
              marginBottom: 8,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            {bannerUrl ? (
              <img
                src={bannerUrl}
                alt="Banner preview"
                style={{ width: '100%', height: '100%', objectFit: 'cover' }}
              />
            ) : (
              <span style={{ opacity: 0.6, fontSize: 13 }}>1200 × 675 (16:9)</span>
            )}
          </div>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            <label className="btn btn-secondary btn-sm" style={{ cursor: 'pointer' }}>
              <Upload size={14} />
              {uploading
                ? isArabic
                  ? 'جاري الرفع...'
                  : 'Uploading...'
                : isArabic
                  ? 'رفع صورة من الجهاز'
                  : 'Upload Image'}
              <input
                type="file"
                accept="image/png,image/jpeg,image/webp"
                style={{ display: 'none' }}
                onChange={(e) => void handleUploadBanner(e.target.files?.[0])}
              />
            </label>
            <input
              className="form-input"
              style={{ flex: 1, minWidth: 220 }}
              placeholder="https://... (أو الصق رابط الصورة)"
              value={bannerUrl}
              onChange={(e) => setBannerUrl(e.target.value)}
            />
          </div>
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))', gap: 10 }}>
          <div>
            <label className="form-label">{isArabic ? 'اسم الحزمة' : 'Title'}</label>
            <input className="form-input" required value={titleAr} onChange={(e) => setTitleAr(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'القسم' : 'Category'}</label>
            <select className="form-input" value={category} onChange={(e) => setCategory(e.target.value as 'value' | 'offer' | 'hero')}>
              <option value="value">القيمة</option>
              <option value="offer">العرض</option>
              <option value="hero">عرض البطل</option>
            </select>
          </div>
          <div>
            <label className="form-label">{isArabic ? 'السعر ($ USD)' : 'Price ($ USD)'}</label>
            <input className="form-input" type="number" step="0.01" value={priceUsd} onChange={(e) => setPriceUsd(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'الشارة' : 'Badge'}</label>
            <input className="form-input" value={badgeText} onChange={(e) => setBadgeText(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'نوع حد الشراء' : 'Limit Type'}</label>
            <select className="form-input" value={limitType} onChange={(e) => setLimitType(e.target.value)}>
              <option value="total">إجمالي (تختفي بعد الاستنفاد)</option>
              <option value="daily">يومي</option>
              <option value="weekly">أسبوعي</option>
              <option value="unlimited">غير محدود</option>
            </select>
          </div>
          {limitType !== 'unlimited' && (
            <div>
              <label className="form-label">{isArabic ? 'عدد مرات الشراء' : 'Max Purchases'}</label>
              <input className="form-input" type="number" min="1" value={maxPurchases} onChange={(e) => setMaxPurchases(e.target.value)} />
            </div>
          )}
          <div>
            <label className="form-label">{isArabic ? 'مدة التوفر بالأيام (0 = دائمة)' : 'Duration Days (0 = permanent)'}</label>
            <input className="form-input" type="number" min="0" value={durationDays} onChange={(e) => setDurationDays(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'ذهب أساسي' : 'Base Gold'}</label>
            <input className="form-input" type="number" value={bullion} onChange={(e) => setBullion(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'ذهب إضافي' : 'Bonus Gold'}</label>
            <input className="form-input" type="number" value={bonusBullion} onChange={(e) => setBonusBullion(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'نسبة الإضافي %' : 'Bonus %'}</label>
            <input className="form-input" type="number" value={bonusPct} onChange={(e) => setBonusPct(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'نقاط VIP' : 'VIP Points'}</label>
            <input className="form-input" type="number" value={vipPoints} onChange={(e) => setVipPoints(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'كاش مباشر' : 'Cash'}</label>
            <input className="form-input" type="number" value={cash} onChange={(e) => setCash(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'غذاء مباشر' : 'Food'}</label>
            <input className="form-input" type="number" value={food} onChange={(e) => setFood(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'حديد مباشر' : 'Iron'}</label>
            <input className="form-input" type="number" value={iron} onChange={(e) => setIron(e.target.value)} />
          </div>
          <div>
            <label className="form-label">{isArabic ? 'بترول مباشر' : 'Oil'}</label>
            <input className="form-input" type="number" value={oil} onChange={(e) => setOil(e.target.value)} />
          </div>
        </div>

        {/* Visual Item Picker */}
        <div style={{ marginTop: 14, paddingTop: 12, borderTop: '1px solid var(--border-subtle)' }}>
          <label className="form-label">{isArabic ? 'عناصر الحقيبة داخل الحزمة' : 'Bundle Bag Items'}</label>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 8 }}>
            <select className="form-input" style={{ flex: 2, minWidth: 200 }} value={pickerKey} onChange={(e) => setPickerKey(e.target.value)}>
              {BAG_ITEMS.map((it) => (
                <option key={it.key} value={it.key}>{it.label}</option>
              ))}
            </select>
            <input className="form-input" style={{ width: 90 }} type="number" min="1" value={pickerQty} onChange={(e) => setPickerQty(e.target.value)} />
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => {
                const q = Number(pickerQty) || 0;
                if (q <= 0) return;
                setItems((prev) => ({ ...prev, [pickerKey]: (prev[pickerKey] ?? 0) + q }));
              }}
            >
              {isArabic ? '+ إضافة' : '+ Add'}
            </button>
          </div>
          <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
            {Object.entries(items).map(([k, q]) => {
              const label = BAG_ITEMS.find((x) => x.key === k)?.label ?? k;
              return (
                <span key={k} className="chip" style={{ gap: 6 }}>
                  <span>{label} ×{q}</span>
                  <button
                    type="button"
                    style={{ background: 'none', border: 'none', color: '#f87171', cursor: 'pointer' }}
                    onClick={() =>
                      setItems((prev) => {
                        const copy = { ...prev };
                        delete copy[k];
                        return copy;
                      })
                    }
                  >
                    ✕
                  </button>
                </span>
              );
            })}
          </div>
        </div>

        <div style={{ marginTop: 14, display: 'flex', gap: 12, alignItems: 'center' }}>
          <label style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
            <input type="checkbox" checked={isActive} onChange={(e) => setIsActive(e.target.checked)} />
            <span>{isArabic ? 'مفعّلة في المتجر' : 'Active in Store'}</span>
          </label>
          <button type="submit" className="btn btn-primary" disabled={saving}>
            {saving ? '...' : isArabic ? 'حفظ ونشر الحزمة' : 'Save Bundle'}
          </button>
        </div>
      </form>

      {/* Existing Bundles List */}
      <div className="card">
        <div className="card-header">
          <h3>{isArabic ? `الحزم الحالية (${bundles.length})` : `Bundles (${bundles.length})`}</h3>
          <button type="button" className="btn btn-secondary btn-sm" onClick={() => void loadBundles()} disabled={loading}>
            <RefreshCw size={14} />
          </button>
        </div>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(280px, 1fr))', gap: 12 }}>
          {bundles.map((b) => (
            <div key={b.id} className="card" style={{ padding: 12 }}>
              {b.banner_image_url && (
                <img
                  src={b.banner_image_url}
                  alt={b.title_ar}
                  style={{ width: '100%', aspectRatio: '16 / 9', objectFit: 'cover', borderRadius: 8, marginBottom: 8 }}
                />
              )}
              <div style={{ fontWeight: 800, color: 'var(--gold-bright)' }}>
                {b.title_ar} — ${b.price_topup}
              </div>
              <div style={{ fontSize: 12, opacity: 0.75, margin: '4px 0 8px' }}>
                {b.category} | {b.purchase_limit_type} ({b.max_purchases}) |{' '}
                {b.expires_at ? b.expires_at.slice(0, 10) : isArabic ? 'دائمة' : 'Permanent'} |{' '}
                {isArabic ? `مبيعات: ${b.total_sales_count ?? 0}` : `Sales: ${b.total_sales_count ?? 0}`}
              </div>
              <div style={{ display: 'flex', gap: 8 }}>
                <button type="button" className="btn btn-secondary btn-sm" onClick={() => startEdit(b)}>
                  <Edit3 size={13} /> {isArabic ? 'تعديل' : 'Edit'}
                </button>
                <button type="button" className="btn btn-danger btn-sm" onClick={() => void handleDelete(b.id)}>
                  <Trash2 size={13} /> {isArabic ? 'حذف' : 'Delete'}
                </button>
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
