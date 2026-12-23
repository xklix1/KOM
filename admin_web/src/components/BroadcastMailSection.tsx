import { useState } from 'react';
import { Mail, Send } from 'lucide-react';
import { supabaseClient } from '../lib/supabase';
import type { Locale } from '../types/admin';

const MAIL_ITEMS: Array<{ key: string; label: string }> = [
  { key: 'speedup_60m', label: 'مسرّع 1 ساعة' },
  { key: 'speedup_3h', label: 'مسرّع 3 ساعات' },
  { key: 'speedup_8h', label: 'مسرّع 8 ساعات' },
  { key: 'shield_24h', label: 'درع سلام 24 ساعة' },
  { key: 'gear_mat_titanium', label: 'سبائك التيتانيوم' },
  { key: 'gear_mat_blueprint', label: 'مخططات تكتيكية' },
  { key: 'gear_mat_microchip', label: 'شرائح إلكترونية' },
  { key: 'gear_mat_power_core', label: 'نواة طاقة عسكرية' },
  { key: 'crystal_pouch_lv1', label: 'حافظة كريستالات Lv.1' },
  { key: 'hero_shard_generic', label: 'شظايا بطل عامة' },
  { key: 'hero_recruit_ticket', label: 'مفتاح تجنيد الأبطال' },
];

interface BroadcastMailSectionProps {
  locale: Locale;
}

export function BroadcastMailSection({ locale }: BroadcastMailSectionProps) {
  const isArabic = locale === 'ar';
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [bullion, setBullion] = useState('0');
  const [cash, setCash] = useState('0');
  const [food, setFood] = useState('0');
  const [iron, setIron] = useState('0');
  const [oil, setOil] = useState('0');
  const [items, setItems] = useState<Record<string, number>>({});
  const [pickerKey, setPickerKey] = useState(MAIL_ITEMS[0].key);
  const [pickerQty, setPickerQty] = useState('5');
  const [sending, setSending] = useState(false);
  const [msg, setMsg] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);

  const handleSendBroadcast = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!supabaseClient || !title.trim() || !body.trim()) return;
    setSending(true);
    setErr(null);
    setMsg(null);
    try {
      const rewards: Record<string, unknown> = {};
      if (Number(bullion) > 0) rewards.bullion = Number(bullion);
      if (Number(cash) > 0) rewards.cash = Number(cash);
      if (Number(food) > 0) rewards.food = Number(food);
      if (Number(iron) > 0) rewards.iron = Number(iron);
      if (Number(oil) > 0) rewards.oil = Number(oil);
      if (Object.keys(items).length > 0) rewards.items = items;

      const { error } = await supabaseClient.rpc('admin_send_system_mail', {
        p_target_user_id: null,
        p_title_ar: title.trim(),
        p_body_ar: body.trim(),
        p_rewards: rewards,
      });
      if (error) throw error;
      setMsg(
        isArabic
          ? 'تم إرسال الرسالة والمكافآت لجميع لاعبي السيرفر بنجاح!'
          : 'Broadcast mail sent to all players!',
      );
      setTitle('');
      setBody('');
      setItems({});
    } catch (e2) {
      setErr(e2 instanceof Error ? e2.message : String(e2));
    } finally {
      setSending(false);
    }
  };

  return (
    <div style={{ display: 'grid', gap: 18 }}>
      {err && <div className="alert alert-danger">{err}</div>}
      {msg && <div className="alert alert-success">{msg}</div>}

      <form className="card" onSubmit={(e) => void handleSendBroadcast(e)}>
        <div className="card-header">
          <h3>
            <Mail size={18} style={{ marginInlineEnd: 8 }} />
            {isArabic
              ? 'بريد وهدايا جماعية لجميع لاعبي السيرفر'
              : 'Global System Mail & Mass Gifts'}
          </h3>
        </div>

        <div style={{ display: 'grid', gap: 12 }}>
          <div>
            <label className="form-label">{isArabic ? 'عنوان الرسالة' : 'Mail Title'}</label>
            <input
              className="form-input"
              required
              placeholder={isArabic ? 'مثال: هدية الإطلاق الرسمي لإمبراطورية العرب!' : 'Subject...'}
              value={title}
              onChange={(e) => setTitle(e.target.value)}
            />
          </div>

          <div>
            <label className="form-label">{isArabic ? 'نص الرسالة' : 'Message Body'}</label>
            <textarea
              className="textarea"
              required
              placeholder={isArabic ? 'اكتب نص الرسالة هنا...' : 'Message...'}
              value={body}
              onChange={(e) => setBody(e.target.value)}
            />
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(130px, 1fr))', gap: 8 }}>
            <div><label className="form-label">ذهب (Bullion)</label><input className="form-input" type="number" value={bullion} onChange={(e) => setBullion(e.target.value)} /></div>
            <div><label className="form-label">كاش</label><input className="form-input" type="number" value={cash} onChange={(e) => setCash(e.target.value)} /></div>
            <div><label className="form-label">غذاء</label><input className="form-input" type="number" value={food} onChange={(e) => setFood(e.target.value)} /></div>
            <div><label className="form-label">حديد</label><input className="form-input" type="number" value={iron} onChange={(e) => setIron(e.target.value)} /></div>
            <div><label className="form-label">بترول</label><input className="form-input" type="number" value={oil} onChange={(e) => setOil(e.target.value)} /></div>
          </div>

          <div>
            <label className="form-label">{isArabic ? 'إرفاق عناصر حقيبة مع الرسالة (اختياري)' : 'Attach Bag Items'}</label>
            <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 8 }}>
              <select className="form-input" style={{ flex: 2, minWidth: 200 }} value={pickerKey} onChange={(e) => setPickerKey(e.target.value)}>
                {MAIL_ITEMS.map((it) => (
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
                + إضافة
              </button>
            </div>
            <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
              {Object.entries(items).map(([k, q]) => (
                <span key={k} className="chip" style={{ gap: 6 }}>
                  {MAIL_ITEMS.find((x) => x.key === k)?.label ?? k} ×{q}
                  <button
                    type="button"
                    style={{ background: 'none', border: 'none', color: '#f87171', cursor: 'pointer' }}
                    onClick={() =>
                      setItems((prev) => {
                        const c = { ...prev };
                        delete c[k];
                        return c;
                      })
                    }
                  >
                    ✕
                  </button>
                </span>
              ))}
            </div>
          </div>

          <div>
            <button type="submit" className="btn btn-primary" disabled={sending}>
              <Send size={16} />
              {sending ? '...' : isArabic ? 'إرسال للجميع الآن' : 'Send to All Players'}
            </button>
          </div>
        </div>
      </form>
    </div>
  );
}
