import { useCallback, useEffect, useState } from 'react';
import { Award, Gift, RefreshCw, Save, Search, ShieldAlert, UserPlus } from 'lucide-react';
import { supabaseClient } from '../lib/supabase';
import type { Locale } from '../types/admin';

interface ReferralConfig {
  is_active: boolean;
  starts_at: string;
  ends_at: string;
  required_hq_level: number;
  cashback_percent: number;
  welcome_bullion: number;
  welcome_speedups_15m: number;
  welcome_resources: number;
}

interface TesterRankRow {
  rank: number;
  user_id: string;
  display_name: string;
  account_code: string;
  code: string;
  is_active: boolean;
  total_invited: number;
  hq10_count: number;
  paid_count: number;
  total_points: number;
  flagged_count: number;
  total_topup_volume: number;
  total_cashback_awarded: number;
}

interface CashbackLogRow {
  id: string;
  referrer_name: string;
  invitee_name: string;
  topup_amount: number;
  cashback_amount: number;
  created_at: string;
}

interface PlayerCandidate {
  id: string;
  display_name: string;
  account_code: string;
  hq_level: number;
}

function formatErr(e: unknown): string {
  if (e instanceof Error) return e.message;
  if (e && typeof e === 'object' && 'message' in e) {
    const o = e as { message?: unknown; details?: unknown };
    return [o.message, o.details].filter(Boolean).join(' — ');
  }
  return String(e);
}

function toLocalInput(iso: string): string {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

export function TesterReferralsSection({ locale }: { locale: Locale }) {
  const isArabic = locale === 'ar';
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [isLive, setIsLive] = useState(false);
  const [config, setConfig] = useState<ReferralConfig | null>(null);
  const [leaderboard, setLeaderboard] = useState<TesterRankRow[]>([]);
  const [logs, setLogs] = useState<CashbackLogRow[]>([]);
  const [err, setErr] = useState<string | null>(null);
  const [msg, setMsg] = useState<string | null>(null);

  // Config draft
  const [draftActive, setDraftActive] = useState(false);
  const [draftStart, setDraftStart] = useState('');
  const [draftEnd, setDraftEnd] = useState('');
  const [draftHq, setDraftHq] = useState('10');
  const [draftPct, setDraftPct] = useState('20');

  // Add tester form
  const [searchQuery, setSearchQuery] = useState('');
  const [candidates, setCandidates] = useState<PlayerCandidate[]>([]);
  const [customCode, setCustomCode] = useState('');

  const loadDashboard = useCallback(async () => {
    if (!supabaseClient) return;
    setLoading(true);
    setErr(null);
    try {
      const { data, error } = await supabaseClient.rpc('admin_get_referral_dashboard');
      if (error) throw error;
      const d = data as {
        config: ReferralConfig;
        is_live: boolean;
        leaderboard: TesterRankRow[];
        recent_cashbacks: CashbackLogRow[];
      };
      setConfig(d.config);
      setIsLive(Boolean(d.is_live));
      setLeaderboard(d.leaderboard ?? []);
      setLogs(d.recent_cashbacks ?? []);
      setDraftActive(Boolean(d.config.is_active));
      setDraftStart(toLocalInput(d.config.starts_at));
      setDraftEnd(toLocalInput(d.config.ends_at));
      setDraftHq(String(d.config.required_hq_level ?? 10));
      setDraftPct(String(d.config.cashback_percent ?? 20));
    } catch (e) {
      setErr(formatErr(e));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadDashboard();
  }, [loadDashboard]);

  const handleSaveConfig = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!supabaseClient) return;
    setSaving(true);
    setErr(null);
    setMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_update_referral_event_config', {
        p_is_active: draftActive,
        p_starts_at: draftStart ? new Date(draftStart).toISOString() : new Date().toISOString(),
        p_ends_at: draftEnd ? new Date(draftEnd).toISOString() : new Date(Date.now() + 14 * 86400000).toISOString(),
        p_required_hq_level: Number(draftHq) || 10,
        p_cashback_percent: Number(draftPct) || 20,
      });
      if (error) throw error;
      setMsg(isArabic ? 'تم حفظ إعدادات حدث التيسترز بنجاح!' : 'Referral event config saved!');
      await loadDashboard();
    } catch (e2) {
      setErr(formatErr(e2));
    } finally {
      setSaving(false);
    }
  };

  const handleSearchPlayers = async () => {
    if (!supabaseClient) return;
    setErr(null);
    try {
      const { data, error } = await supabaseClient.rpc('admin_search_players', {
        p_query: searchQuery.trim(),
      });
      if (error) throw error;
      const list = Array.isArray(data)
        ? (data as PlayerCandidate[])
        : ((data as { players?: PlayerCandidate[] } | null)?.players ?? []);
      setCandidates(list.slice(0, 10));
    } catch (e) {
      setErr(formatErr(e));
    }
  };

  const handleSetTester = async (userId: string, code: string, active: boolean) => {
    if (!supabaseClient) return;
    setErr(null);
    setMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_set_tester_code', {
        p_user_id: userId,
        p_code: code.trim() || null,
        p_is_active: active,
      });
      if (error) throw error;
      setMsg(
        active
          ? isArabic
            ? 'تم تفعيل اللاعب كتيستر وتجهيز كوده بنجاح!'
            : 'Tester code activated!'
          : isArabic
            ? 'تم تعطيل كود التيستر.'
            : 'Tester code disabled.',
      );
      setCustomCode('');
      await loadDashboard();
    } catch (e) {
      setErr(formatErr(e));
    }
  };

  return (
    <div className="stack">
      {err && <div className="alert alert-danger">{err}</div>}
      {msg && <div className="alert alert-success">{msg}</div>}

      {/* 1. Event Config Card */}
      <section className="panel">
        <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <Gift size={20} color="var(--gold-bright)" />
            <h3>{isArabic ? 'إعدادات حدث دعوة التيسترز (سري للإدارة)' : 'Tester Referral Event Config'}</h3>
          </div>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <span className={`badge ${isLive ? 'badge-success' : 'badge-warning'}`}>
              {isLive
                ? isArabic
                  ? 'الحدث نشط الآن'
                  : 'LIVE'
                : isArabic
                  ? 'متوقف حالياً'
                  : 'PAUSED'}
            </span>
            <button type="button" className="btn btn-secondary" onClick={() => void loadDashboard()} disabled={loading}>
              <RefreshCw size={15} />
            </button>
          </div>
        </div>

        <form onSubmit={handleSaveConfig} className="form-grid" style={{ marginTop: 12 }}>
          <div className="field">
            <label>
              <input
                type="checkbox"
                checked={draftActive}
                onChange={(e) => setDraftActive(e.target.checked)}
                style={{ marginInlineEnd: 8 }}
              />
              {isArabic ? 'تفعيل الحدث للاعبين والتيسترز' : 'Enable Referral Event'}
            </label>
          </div>
          <div className="field">
            <label>{isArabic ? 'تاريخ البداية' : 'Start Date'}</label>
            <input type="datetime-local" className="input" dir="ltr" value={draftStart} onChange={(e) => setDraftStart(e.target.value)} />
          </div>
          <div className="field">
            <label>{isArabic ? 'تاريخ النهاية' : 'End Date'}</label>
            <input type="datetime-local" className="input" dir="ltr" value={draftEnd} onChange={(e) => setDraftEnd(e.target.value)} />
          </div>
          <div className="field">
            <label>{isArabic ? 'مستوى المقر المطلوب لنقطة اللعب' : 'Required HQ Level'}</label>
            <input type="number" min={1} max={30} className="input tabular" value={draftHq} onChange={(e) => setDraftHq(e.target.value)} />
          </div>
          <div className="field">
            <label>{isArabic ? 'نسبة رصيد المتجر للتيستر (%)' : 'Cashback %'}</label>
            <input type="number" min={0} max={100} className="input tabular" value={draftPct} onChange={(e) => setDraftPct(e.target.value)} />
          </div>
          <div className="field" style={{ display: 'flex', alignItems: 'flex-end' }}>
            <button type="submit" className="btn btn-primary" disabled={saving}>
              <Save size={16} />
              {saving ? (isArabic ? 'جارٍ الحفظ...' : 'Saving...') : isArabic ? 'حفظ إعدادات الحدث' : 'Save Event Config'}
            </button>
          </div>
        </form>
        {config && (
          <p className="muted" style={{ marginTop: 8, fontSize: 12 }}>
            {isArabic
              ? `هدية اللاعب الجديد الفورية: ${config.welcome_bullion} ذهب + ${config.welcome_speedups_15m} مسرّع 15د + ${config.welcome_resources.toLocaleString()} من كل مورد.`
              : `Welcome Gift: ${config.welcome_bullion} bullion + ${config.welcome_speedups_15m}x 15m speedups + ${config.welcome_resources.toLocaleString()} each resource.`}
          </p>
        )}
      </section>

      {/* 2. Add / Activate Tester */}
      <section className="panel">
        <div className="panel-header" style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <UserPlus size={19} color="var(--gold-bright)" />
          <h3>{isArabic ? 'تفعيل تيستر جديد وتعيين كود الهدايا' : 'Activate Tester & Assign Code'}</h3>
        </div>
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 10 }}>
          <input
            className="input"
            style={{ flex: 2, minWidth: 200 }}
            placeholder={isArabic ? 'ابحث باسم اللاعب أو كود الحساب...' : 'Search player name or code...'}
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            onKeyDown={(e) => e.key === 'Enter' && void handleSearchPlayers()}
          />
          <input
            className="input"
            dir="ltr"
            style={{ flex: 1, minWidth: 140 }}
            placeholder={isArabic ? 'كود مخصص (اختياري مثلاً SAIF)' : 'Custom code (optional)'}
            value={customCode}
            onChange={(e) => setCustomCode(e.target.value.toUpperCase())}
          />
          <button type="button" className="btn btn-primary" onClick={() => void handleSearchPlayers()}>
            <Search size={16} />
            {isArabic ? 'بحث' : 'Search'}
          </button>
        </div>
        {candidates.length > 0 && (
          <div className="table-wrap" style={{ marginTop: 10 }}>
            <table className="table">
              <thead>
                <tr>
                  <th>{isArabic ? 'اللاعب' : 'Player'}</th>
                  <th>{isArabic ? 'الكود' : 'Account'}</th>
                  <th>HQ</th>
                  <th>{isArabic ? 'إجراء' : 'Action'}</th>
                </tr>
              </thead>
              <tbody>
                {candidates.map((c) => (
                  <tr key={c.id}>
                    <td><strong>{c.display_name}</strong></td>
                    <td className="tabular" dir="ltr">{c.account_code}</td>
                    <td className="tabular">Lv.{c.hq_level}</td>
                    <td>
                      <button
                        type="button"
                        className="btn btn-primary"
                        onClick={() => void handleSetTester(c.id, customCode, true)}
                      >
                        {isArabic ? 'تفعيل كتيستر' : 'Activate Tester'}
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {/* 3. Secret Admin-Only Leaderboard */}
      <section className="panel">
        <div className="panel-header" style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <Award size={20} color="var(--gold-bright)" />
          <h3>{isArabic ? 'ترتيب توبات التيسترز السري (يظهر للأدمن فقط)' : 'Secret Tester Leaderboard (Admin Only)'}</h3>
        </div>
        <div className="table-wrap" style={{ marginTop: 10 }}>
          <table className="table">
            <thead>
              <tr>
                <th>#</th>
                <th>{isArabic ? 'التيستر' : 'Tester'}</th>
                <th>{isArabic ? 'كود الدعوة' : 'Code'}</th>
                <th>{isArabic ? 'مدعوين' : 'Invited'}</th>
                <th>{isArabic ? 'وصلوا HQ10' : 'HQ10+'}</th>
                <th>{isArabic ? 'شحنوا' : 'Paid'}</th>
                <th>{isArabic ? 'إجمالي النقاط' : 'Points'}</th>
                <th>{isArabic ? 'رصيد 20% المكتسب' : '20% Cashback'}</th>
                <th>{isArabic ? 'تنبيه جهاز' : 'Flags'}</th>
                <th>{isArabic ? 'الحالة' : 'Status'}</th>
              </tr>
            </thead>
            <tbody>
              {leaderboard.length === 0 ? (
                <tr>
                  <td colSpan={10} style={{ textAlign: 'center', opacity: 0.7 }}>
                    {isArabic ? 'لا يوجد تيسترز مفعّلين بعد — ابحث عن لاعب بالأعلى لتفعيله.' : 'No testers yet.'}
                  </td>
                </tr>
              ) : (
                leaderboard.map((row) => (
                  <tr key={row.user_id}>
                    <td className="tabular"><strong>#{row.rank}</strong></td>
                    <td><strong>{row.display_name}</strong></td>
                    <td className="tabular" dir="ltr">
                      <span className="badge badge-warning">{row.code}</span>
                    </td>
                    <td className="tabular">{row.total_invited}</td>
                    <td className="tabular">{row.hq10_count}</td>
                    <td className="tabular">{row.paid_count}</td>
                    <td className="tabular"><strong style={{ color: 'var(--gold-bright)' }}>{row.total_points}</strong></td>
                    <td className="tabular">${Number(row.total_cashback_awarded).toFixed(2)}</td>
                    <td className="tabular">
                      {row.flagged_count > 0 ? (
                        <span className="badge badge-danger" style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                          <ShieldAlert size={12} /> {row.flagged_count}
                        </span>
                      ) : (
                        '0'
                      )}
                    </td>
                    <td>
                      <button
                        type="button"
                        className="btn btn-secondary"
                        onClick={() => void handleSetTester(row.user_id, row.code, !row.is_active)}
                      >
                        {row.is_active ? (isArabic ? 'تعطيل' : 'Disable') : isArabic ? 'تفعيل' : 'Enable'}
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </section>

      {/* 4. Recent 20% Cashback Logs */}
      {logs.length > 0 && (
        <section className="panel">
          <h3>{isArabic ? 'آخر عمولات الـ 20% المضافة تلقائياً' : 'Recent Automatic 20% Cashbacks'}</h3>
          <div className="table-wrap" style={{ marginTop: 8 }}>
            <table className="table">
              <thead>
                <tr>
                  <th>{isArabic ? 'التيستر' : 'Tester'}</th>
                  <th>{isArabic ? 'اللاعب المدعو' : 'Invitee'}</th>
                  <th>{isArabic ? 'قيمة الشحنة' : 'Top-up'}</th>
                  <th>{isArabic ? 'عمولة 20%' : '20% Cashback'}</th>
                  <th>{isArabic ? 'التاريخ' : 'Date'}</th>
                </tr>
              </thead>
              <tbody>
                {logs.map((l) => (
                  <tr key={l.id}>
                    <td><strong>{l.referrer_name}</strong></td>
                    <td>{l.invitee_name}</td>
                    <td className="tabular">${Number(l.topup_amount).toFixed(2)}</td>
                    <td className="tabular" style={{ color: 'var(--status-success)' }}>+${Number(l.cashback_amount).toFixed(2)}</td>
                    <td className="tabular" dir="ltr">{new Date(l.created_at).toLocaleString()}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}
    </div>
  );
}
