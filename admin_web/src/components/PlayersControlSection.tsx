import { useCallback, useEffect, useState } from 'react';
import { Eye, Gift, Search, Shield, UserCog } from 'lucide-react';
import { supabaseClient } from '../lib/supabase';
import type { Locale } from '../types/admin';

interface PlayerRow {
  id: string;
  display_name: string;
  account_code: string;
  hq_level: number;
  vip_level?: number;
  power_score: number;
  bullion: number;
  topup_balance?: number;
  cash: number;
  food: number;
  iron: number;
  oil: number;
}

interface PlayerDossier {
  email: string;
  profile: Record<string, unknown>;
  alliance: { name: string; tag: string; rank_tier: string; role: string } | null;
  buildings: Array<{ building_key: string; level: number; is_upgrading: boolean }>;
  units: Array<{ unit_type: string; tier: number; ready_count: number; training_count: number; wounded_count: number }>;
  heroes: Array<{ hero_key: string; level: number; stars: number }>;
  bag: Array<{ item_key: string; quantity: number }>;
  purchases: Array<{ bundle_title: string; price_paid: number; purchased_at: string }>;
  topups: Array<{ method: string; amount: number; sender_ref: string; status: string; created_at: string }>;
  marches: Array<{ march_type: string; status: string; target_x: number; target_y: number; created_at: string }>;
  sanctions: Array<{ sanction_type: string; reason: string; is_active: boolean; created_at: string }>;
}

const QUICK_ITEMS: Array<{ key: string; label: string }> = [
  { key: 'speedup_60m', label: 'مسرّع 1 ساعة' },
  { key: 'speedup_3h', label: 'مسرّع 3 ساعات' },
  { key: 'speedup_8h', label: 'مسرّع 8 ساعات' },
  { key: 'gear_mat_titanium', label: 'سبائك التيتانيوم' },
  { key: 'gear_mat_blueprint', label: 'مخططات تكتيكية' },
  { key: 'gear_mat_microchip', label: 'شرائح إلكترونية' },
  { key: 'gear_mat_power_core', label: 'نواة طاقة عسكرية' },
  { key: 'crystal_red_lv6', label: 'كريستال أحمر Lv.6' },
  { key: 'crystal_blue_lv6', label: 'كريستال أزرق Lv.6' },
  { key: 'crystal_green_lv6', label: 'كريستال أخضر Lv.6' },
  { key: 'crystal_purple_lv6', label: 'كريستال بنفسجي Lv.6' },
  { key: 'shield_24h', label: 'درع سلام 24 ساعة' },
  { key: 'hero_shard_generic', label: 'شظايا بطل عامة' },
  { key: 'hero_recruit_ticket', label: 'مفتاح تجنيد الأبطال' },
  { key: 'hero_xp_book_large', label: 'مخطوطة القيادة (2,500)' },
  { key: 'hero_skill_book', label: 'كتاب مهارات الأبطال' },
];

function formatErr(e: unknown): string {
  if (e instanceof Error) return e.message;
  if (e && typeof e === 'object' && 'message' in e) {
    const obj = e as { message?: unknown; details?: unknown; hint?: unknown };
    return [obj.message, obj.details, obj.hint].filter(Boolean).join(' — ');
  }
  return String(e);
}

interface PlayersControlSectionProps {
  locale: Locale;
}

export function PlayersControlSection({ locale }: PlayersControlSectionProps) {
  const isArabic = locale === 'ar';
  const [query, setQuery] = useState('');
  const [players, setPlayers] = useState<PlayerRow[]>([]);
  const [loading, setLoading] = useState(false);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [dossier, setDossier] = useState<PlayerDossier | null>(null);
  const [dossierTab, setDossierTab] = useState<'overview' | 'army' | 'logs' | 'actions'>('overview');
  const [msg, setMsg] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);

  // Admin action fields
  const [grantTopup, setGrantTopup] = useState('0');
  const [grantBullion, setGrantBullion] = useState('0');
  const [grantCash, setGrantCash] = useState('0');
  const [grantFood, setGrantFood] = useState('0');
  const [grantIron, setGrantIron] = useState('0');
  const [grantOil, setGrantOil] = useState('0');
  const [setVip, setSetVip] = useState('');
  const [shieldHours, setShieldHours] = useState('24');
  const [giftItemKey, setGiftItemKey] = useState(QUICK_ITEMS[0].key);
  const [giftItemQty, setGiftItemQty] = useState('10');

  const searchPlayers = useCallback(async (q: string) => {
    if (!supabaseClient) return;
    setLoading(true);
    setErr(null);
    try {
      const { data, error } = await supabaseClient.rpc('admin_search_players', {
        p_query: q.trim(),
      });
      if (error) throw error;
      const list = Array.isArray(data)
        ? (data as PlayerRow[])
        : ((data as { players?: PlayerRow[] } | null)?.players ?? []);
      setPlayers(list);
    } catch (e) {
      setErr(formatErr(e));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void searchPlayers('');
  }, [searchPlayers]);

  const inspectPlayer = async (uid: string) => {
    if (!supabaseClient) return;
    setSelectedId(uid);
    setErr(null);
    setMsg(null);
    try {
      const { data, error } = await supabaseClient.rpc('admin_inspect_player', {
        p_user_id: uid,
      });
      if (error) throw error;
      setDossier(data as PlayerDossier);
    } catch (e) {
      setErr(formatErr(e));
    }
  };

  const handleGrantResources = async () => {
    if (!supabaseClient || !selectedId) return;
    setErr(null);
    setMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_manage_player', {
        p_target_user_id: selectedId,
        p_action: 'grant_resources',
        p_payload: {
          topup_balance: Number(grantTopup) || 0,
          bullion: Number(grantBullion) || 0,
          cash: Number(grantCash) || 0,
          food: Number(grantFood) || 0,
          iron: Number(grantIron) || 0,
          oil: Number(grantOil) || 0,
        },
      });
      if (error) throw error;
      setMsg(isArabic ? 'تم إضافة الموارد/الرصيد للاعب بنجاح!' : 'Resources granted!');
      await inspectPlayer(selectedId);
      await searchPlayers(query);
    } catch (e) {
      setErr(formatErr(e));
    }
  };

  const handleSetVip = async () => {
    if (!supabaseClient || !selectedId || !setVip.trim()) return;
    setErr(null);
    setMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_manage_player', {
        p_target_user_id: selectedId,
        p_action: 'set_vip',
        p_payload: { vip_level: Number(setVip) || 1 },
      });
      if (error) throw error;
      setMsg(isArabic ? 'تم تحديث مستوى VIP بنجاح!' : 'VIP updated!');
      await inspectPlayer(selectedId);
    } catch (e) {
      setErr(formatErr(e));
    }
  };

  const handleGrantShield = async () => {
    if (!supabaseClient || !selectedId) return;
    setErr(null);
    setMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_manage_player', {
        p_target_user_id: selectedId,
        p_action: 'grant_shield',
        p_payload: { hours: Number(shieldHours) || 24 },
      });
      if (error) throw error;
      setMsg(isArabic ? 'تم تفعيل درع السلام للاعب!' : 'Shield activated!');
      await inspectPlayer(selectedId);
    } catch (e) {
      setErr(formatErr(e));
    }
  };

  const handleSendItemGift = async () => {
    if (!supabaseClient || !selectedId) return;
    setErr(null);
    setMsg(null);
    try {
      const qty = Math.max(1, Number(giftItemQty) || 1);
      const { error } = await supabaseClient.rpc('admin_send_system_mail', {
        p_target_user_id: selectedId,
        p_title_ar: 'هدية خاصة من الإدارة',
        p_body_ar: 'تم إرسال هدية إدارية خاصة إلى بريدك — اضغط استلام لإضافتها لحقيبتك.',
        p_rewards: { items: { [giftItemKey]: qty } },
      });
      if (error) throw error;
      setMsg(isArabic ? 'تم إرسال العنصر إلى بريد اللاعب بنجاح!' : 'Item sent to player mail!');
    } catch (e) {
      setErr(formatErr(e));
    }
  };

  return (
    <div style={{ display: 'grid', gap: 18 }}>
      {err && <div className="alert alert-danger">{err}</div>}
      {msg && <div className="alert alert-success">{msg}</div>}

      {/* Search Bar */}
      <div className="card">
        <div className="card-header">
          <h3>
            <UserCog size={18} style={{ marginInlineEnd: 8 }} />
            {isArabic ? 'إدارة وسجل اللاعبين (بحث كامل)' : 'Player Inspector & Control'}
          </h3>
        </div>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            void searchPlayers(query);
          }}
          style={{ display: 'flex', gap: 8, marginBottom: 12 }}
        >
          <input
            className="form-input"
            placeholder={
              isArabic
                ? 'ابحث باسم المدينة أو كود الحساب (مثال: Mahm0ud أو خالد)...'
                : 'Search by city name or account code...'
            }
            value={query}
            onChange={(e) => setQuery(e.target.value)}
          />
          <button type="submit" className="btn btn-primary" disabled={loading}>
            <Search size={16} />
            {isArabic ? 'بحث' : 'Search'}
          </button>
        </form>

        <div style={{ display: 'grid', gap: 8, maxHeight: 280, overflowY: 'auto' }}>
          {players.map((p) => (
            <div
              key={p.id}
              onClick={() => void inspectPlayer(p.id)}
              style={{
                padding: '10px 14px',
                borderRadius: 10,
                cursor: 'pointer',
                background:
                  selectedId === p.id
                    ? 'rgba(212, 175, 55, 0.16)'
                    : 'var(--bg-city-ground)',
                border:
                  selectedId === p.id
                    ? '1px solid var(--gold-bright)'
                    : '1px solid rgba(140, 106, 25, 0.35)',
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                flexWrap: 'wrap',
                gap: 8,
              }}
            >
              <div>
                <strong style={{ color: 'var(--gold-bright)' }}>{p.display_name}</strong>{' '}
                <span style={{ fontSize: 12, opacity: 0.7 }}>({p.account_code})</span>
                <div style={{ fontSize: 12, opacity: 0.8 }}>
                  HQ Lv.{p.hq_level} | {isArabic ? 'القوة' : 'Power'}: {(p.power_score ?? 0).toLocaleString()} |{' '}
                  {isArabic ? 'ذهب' : 'Gold'}: {(p.bullion ?? 0).toLocaleString()} | ${p.topup_balance ?? 0}
                </div>
              </div>
              <span className="btn btn-secondary btn-sm">
                <Eye size={14} />
                {isArabic ? 'عرض السجل' : 'Inspect'}
              </span>
            </div>
          ))}
        </div>
      </div>

      {/* Player Full Dossier */}
      {dossier && (
        <div className="card">
          <div className="card-header" style={{ flexWrap: 'wrap' }}>
            <h3>
              {String(dossier.profile.display_name ?? '')} ({String(dossier.profile.account_code ?? '')}) — {dossier.email}
            </h3>
            <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
              {(
                [
                  ['overview', isArabic ? 'الملف والموارد' : 'Profile'],
                  ['army', isArabic ? 'المباني والجيوش والأبطال' : 'Buildings & Army'],
                  ['logs', isArabic ? 'المشتريات والحقيبة والنشاط' : 'Bag & History'],
                  ['actions', isArabic ? 'تحكم وإرسال هدايا' : 'Admin Actions'],
                ] as const
              ).map(([k, label]) => (
                <button
                  key={k}
                  type="button"
                  className={`btn btn-sm ${dossierTab === k ? 'btn-primary' : 'btn-secondary'}`}
                  onClick={() => setDossierTab(k)}
                >
                  {label}
                </button>
              ))}
            </div>
          </div>

          {dossierTab === 'overview' && (
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(160px, 1fr))', gap: 10 }}>
              {[
                ['HQ Level', dossier.profile.hq_level],
                ['VIP Level', dossier.profile.vip_level ?? 1],
                [isArabic ? 'القوة الإجمالية' : 'Power', Number(dossier.profile.power_score ?? 0).toLocaleString()],
                [isArabic ? 'رصيد الشحن ($)' : 'Top-Up ($)', `$${dossier.profile.topup_balance ?? 0}`],
                [isArabic ? 'الذهب' : 'Bullion', Number(dossier.profile.bullion ?? 0).toLocaleString()],
                [isArabic ? 'كاش' : 'Cash', Number(dossier.profile.cash ?? 0).toLocaleString()],
                [isArabic ? 'غذاء' : 'Food', Number(dossier.profile.food ?? 0).toLocaleString()],
                [isArabic ? 'حديد' : 'Iron', Number(dossier.profile.iron ?? 0).toLocaleString()],
                [isArabic ? 'بترول' : 'Oil', Number(dossier.profile.oil ?? 0).toLocaleString()],
                [
                  isArabic ? 'التحالف' : 'Alliance',
                  dossier.alliance ? `[${dossier.alliance.tag}] ${dossier.alliance.name} (${dossier.alliance.rank_tier})` : '-',
                ],
              ].map(([k, v]) => (
                <div key={String(k)} style={{ padding: 10, borderRadius: 8, background: 'var(--bg-city-ground)' }}>
                  <div style={{ fontSize: 12, opacity: 0.7 }}>{String(k)}</div>
                  <div style={{ fontWeight: 800, color: 'var(--gold-bright)', marginTop: 2 }}>{String(v)}</div>
                </div>
              ))}
            </div>
          )}

          {dossierTab === 'army' && (
            <div style={{ display: 'grid', gap: 14 }}>
              <div>
                <h4 style={{ color: 'var(--gold-bright)', marginBottom: 6 }}>
                  {isArabic ? `المباني (${dossier.buildings.length})` : `Buildings (${dossier.buildings.length})`}
                </h4>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                  {dossier.buildings.map((b) => (
                    <span key={b.building_key} className="chip">
                      {b.building_key}: Lv.{b.level} {b.is_upgrading ? '⏳' : ''}
                    </span>
                  ))}
                </div>
              </div>

              <div>
                <h4 style={{ color: 'var(--gold-bright)', marginBottom: 6 }}>
                  {isArabic ? `الجيوش (${dossier.units.length})` : `Troops (${dossier.units.length})`}
                </h4>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                  {dossier.units.map((u, idx) => (
                    <span key={idx} className="chip">
                      {u.unit_type} T{u.tier}: {u.ready_count.toLocaleString()} {isArabic ? 'جاهز' : 'ready'}
                      {u.wounded_count > 0 ? ` | ${u.wounded_count} جريح` : ''}
                    </span>
                  ))}
                </div>
              </div>

              <div>
                <h4 style={{ color: 'var(--gold-bright)', marginBottom: 6 }}>
                  {isArabic ? `الأبطال المفتوحون (${dossier.heroes.length})` : `Heroes (${dossier.heroes.length})`}
                </h4>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                  {dossier.heroes.map((h) => (
                    <span key={h.hero_key} className="chip">
                      {h.hero_key} — Lv.{h.level} ({'★'.repeat(h.stars)})
                    </span>
                  ))}
                </div>
              </div>
            </div>
          )}

          {dossierTab === 'logs' && (
            <div style={{ display: 'grid', gap: 14 }}>
              <div>
                <h4 style={{ color: 'var(--gold-bright)', marginBottom: 6 }}>
                  {isArabic ? `محتويات الحقيبة (${dossier.bag.length})` : `Bag Items (${dossier.bag.length})`}
                </h4>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                  {dossier.bag.map((it) => (
                    <span key={it.item_key} className="chip">
                      {it.item_key} ×{it.quantity}
                    </span>
                  ))}
                </div>
              </div>

              <div>
                <h4 style={{ color: 'var(--gold-bright)', marginBottom: 6 }}>
                  {isArabic ? `مشتريات الحزم (${dossier.purchases.length})` : `Bundle Purchases (${dossier.purchases.length})`}
                </h4>
                {dossier.purchases.length === 0 ? (
                  <p style={{ opacity: 0.6, fontSize: 13 }}>-</p>
                ) : (
                  dossier.purchases.map((p, i) => (
                    <div key={i} style={{ fontSize: 13, padding: '4px 0' }}>
                      • {p.bundle_title} — <strong>${p.price_paid}</strong> ({p.purchased_at.slice(0, 16)})
                    </div>
                  ))
                )}
              </div>

              <div>
                <h4 style={{ color: 'var(--gold-bright)', marginBottom: 6 }}>
                  {isArabic ? `آخر الحملات (${dossier.marches.length})` : `Recent Marches (${dossier.marches.length})`}
                </h4>
                {dossier.marches.length === 0 ? (
                  <p style={{ opacity: 0.6, fontSize: 13 }}>-</p>
                ) : (
                  dossier.marches.map((m, i) => (
                    <div key={i} style={{ fontSize: 13, padding: '4px 0' }}>
                      • {m.march_type} → ({m.target_x}, {m.target_y}) — <strong>{m.status}</strong> ({m.created_at.slice(0, 16)})
                    </div>
                  ))
                )}
              </div>
            </div>
          )}

          {dossierTab === 'actions' && (
            <div style={{ display: 'grid', gap: 16 }}>
              <div>
                <h4 style={{ color: 'var(--gold-bright)', marginBottom: 8 }}>
                  {isArabic ? '1) شحن رصيد / إضافة موارد وذهب' : '1) Grant Balance / Resources'}
                </h4>
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(130px, 1fr))', gap: 8 }}>
                  <div><label className="form-label">رصيد شحن ($)</label><input className="form-input" type="number" value={grantTopup} onChange={(e) => setGrantTopup(e.target.value)} /></div>
                  <div><label className="form-label">ذهب (Bullion)</label><input className="form-input" type="number" value={grantBullion} onChange={(e) => setGrantBullion(e.target.value)} /></div>
                  <div><label className="form-label">كاش</label><input className="form-input" type="number" value={grantCash} onChange={(e) => setGrantCash(e.target.value)} /></div>
                  <div><label className="form-label">غذاء</label><input className="form-input" type="number" value={grantFood} onChange={(e) => setGrantFood(e.target.value)} /></div>
                  <div><label className="form-label">حديد</label><input className="form-input" type="number" value={grantIron} onChange={(e) => setGrantIron(e.target.value)} /></div>
                  <div><label className="form-label">بترول</label><input className="form-input" type="number" value={grantOil} onChange={(e) => setGrantOil(e.target.value)} /></div>
                </div>
                <button type="button" className="btn btn-primary" style={{ marginTop: 10 }} onClick={() => void handleGrantResources()}>
                  <Gift size={16} />
                  {isArabic ? 'إضافة للاعب الآن' : 'Grant Now'}
                </button>
              </div>

              <div style={{ display: 'flex', gap: 12, flexWrap: 'wrap', paddingTop: 10, borderTop: '1px solid rgba(140,106,25,0.3)' }}>
                <div style={{ display: 'flex', gap: 6, alignItems: 'flex-end' }}>
                  <div>
                    <label className="form-label">تحديد مستوى VIP (1-15)</label>
                    <input className="form-input" style={{ width: 120 }} type="number" min="1" max="15" value={setVip} onChange={(e) => setSetVip(e.target.value)} />
                  </div>
                  <button type="button" className="btn btn-secondary" onClick={() => void handleSetVip()}>تطبيق VIP</button>
                </div>

                <div style={{ display: 'flex', gap: 6, alignItems: 'flex-end' }}>
                  <div>
                    <label className="form-label">درع سلام (ساعات)</label>
                    <input className="form-input" style={{ width: 120 }} type="number" min="1" value={shieldHours} onChange={(e) => setShieldHours(e.target.value)} />
                  </div>
                  <button type="button" className="btn btn-secondary" onClick={() => void handleGrantShield()}>
                    <Shield size={15} /> تفعيل درع
                  </button>
                </div>
              </div>

              <div style={{ paddingTop: 10, borderTop: '1px solid rgba(140,106,25,0.3)' }}>
                <h4 style={{ color: 'var(--gold-bright)', marginBottom: 8 }}>
                  {isArabic ? '2) إرسال عنصر حقيبة / كريستال / مواد عتاد لبريد اللاعب' : '2) Send Bag Item to Player Mail'}
                </h4>
                <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                  <select className="form-input" style={{ flex: 2, minWidth: 200 }} value={giftItemKey} onChange={(e) => setGiftItemKey(e.target.value)}>
                    {QUICK_ITEMS.map((it) => (
                      <option key={it.key} value={it.key}>{it.label}</option>
                    ))}
                  </select>
                  <input className="form-input" style={{ width: 90 }} type="number" min="1" value={giftItemQty} onChange={(e) => setGiftItemQty(e.target.value)} />
                  <button type="button" className="btn btn-primary" onClick={() => void handleSendItemGift()}>
                    {isArabic ? 'إرسال هدية' : 'Send Gift'}
                  </button>
                </div>
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
