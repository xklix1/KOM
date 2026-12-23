import { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  CreditCard,
  RefreshCw,
  Save,
  XCircle,
} from 'lucide-react';
import { supabaseClient } from '../lib/supabase';
import type { Locale } from '../types/admin';

interface TopupRequestRow {
  id: string;
  user_id: string;
  player_name: string;
  method: string;
  amount: number;
  sender_ref: string;
  notes: string;
  status: 'pending' | 'approved' | 'rejected';
  created_at: string;
}

interface TopupsPaymentsSectionProps {
  locale: Locale;
}

export function TopupsPaymentsSection({ locale }: TopupsPaymentsSectionProps) {
  const isArabic = locale === 'ar';
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [filter, setFilter] = useState<'all' | 'pending' | 'approved' | 'rejected'>('pending');
  const [msg, setMsg] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);

  // Payment settings form
  const [vodafone, setVodafone] = useState('');
  const [instapay, setInstapay] = useState('');
  const [paypal, setPaypal] = useState('');
  const [currency, setCurrency] = useState('USD');
  const [warPassPrice, setWarPassPrice] = useState('30');
  const [usdToEgp, setUsdToEgp] = useState('50');

  const [requests, setRequests] = useState<TopupRequestRow[]>([]);

  const loadAll = useCallback(async () => {
    if (!supabaseClient) return;
    setLoading(true);
    setErr(null);
    try {
      const [telRes, reqRes] = await Promise.all([
        supabaseClient.rpc('admin_get_live_telemetry'),
        supabaseClient.rpc('admin_list_topup_requests', { p_status: 'all' }),
      ]);
      if (telRes.error) throw telRes.error;
      if (reqRes.error) throw reqRes.error;

      const ps = (telRes.data as { payment_settings?: Record<string, unknown> } | null)
        ?.payment_settings;
      if (ps) {
        setVodafone(String(ps.vodafone_cash_number ?? ''));
        setInstapay(String(ps.instapay_link ?? ''));
        setPaypal(String(ps.paypal_email ?? ''));
        setCurrency(String(ps.currency_label ?? 'USD'));
        setWarPassPrice(String(ps.war_pass_price ?? 30));
        setUsdToEgp(String(ps.usd_to_egp_rate ?? 50));
      }

      const list =
        (reqRes.data as { requests?: TopupRequestRow[] } | null)?.requests ?? [];
      setRequests(list);
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadAll();
  }, [loadAll]);

  const handleSaveSettings = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!supabaseClient) return;
    setSaving(true);
    setErr(null);
    setMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_update_payment_settings', {
        p_vodafone: vodafone.trim(),
        p_instapay: instapay.trim(),
        p_paypal: paypal.trim(),
        p_currency: currency.trim() || 'USD',
        p_war_pass_price: Number(warPassPrice) || 30,
        p_usd_to_egp_rate: Number(usdToEgp) || 50,
      });
      if (error) throw error;
      setMsg(
        isArabic
          ? 'تم حفظ بيانات الدفع وسعر الصرف بنجاح! تظهر الآن فوراً للاعبين في شاشة الشحن.'
          : 'Payment settings & exchange rate saved!',
      );
    } catch (e2) {
      setErr(e2 instanceof Error ? e2.message : String(e2));
    } finally {
      setSaving(false);
    }
  };

  const handleReview = async (id: string, approve: boolean) => {
    if (!supabaseClient) return;
    setBusyId(id);
    setErr(null);
    setMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_review_topup_request', {
        p_request_id: id,
        p_approve: approve,
        p_admin_note: approve ? 'تمت الموافقة وشحن الرصيد' : 'مرفوض من الإدارة',
      });
      if (error) throw error;
      setMsg(
        approve
          ? isArabic
            ? 'تمت الموافقة وإضافة الرصيد للاعب فوراً!'
            : 'Approved and credited!'
          : isArabic
            ? 'تم رفض طلب الشحن.'
            : 'Request rejected.',
      );
      await loadAll();
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    } finally {
      setBusyId(null);
    }
  };

  const filtered =
    filter === 'all' ? requests : requests.filter((r) => r.status === filter);
  const pendingCount = requests.filter((r) => r.status === 'pending').length;

  const methodLabel = (m: string) => {
    if (m === 'vodafone_cash') return isArabic ? 'فودافون كاش' : 'Vodafone Cash';
    if (m === 'instapay') return isArabic ? 'إنستا باي (InstaPay)' : 'InstaPay';
    if (m === 'paypal') return isArabic ? 'باي بال (PayPal)' : 'PayPal';
    return m;
  };

  return (
    <div style={{ display: 'grid', gap: 18 }}>
      {err && <div className="alert alert-danger">{err}</div>}
      {msg && <div className="alert alert-success">{msg}</div>}

      {/* 1. Payment Methods & Exchange Rate Card */}
      <form className="card" onSubmit={(e) => void handleSaveSettings(e)}>
        <div className="card-header">
          <h3>
            <CreditCard size={18} style={{ marginInlineEnd: 8 }} />
            {isArabic
              ? 'بيانات الدفع والشحن (فودافون كاش / إنستا باي / باي بال)'
              : 'Payment Methods & Exchange Rate'}
          </h3>
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={() => void loadAll()}
            disabled={loading}
          >
            <RefreshCw size={14} />
          </button>
        </div>

        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))',
            gap: 12,
          }}
        >
          <div>
            <label className="form-label">
              {isArabic ? 'رقم محفظة فودافون كاش' : 'Vodafone Cash Number'}
            </label>
            <input
              className="form-input"
              placeholder="010XXXXXXXX"
              value={vodafone}
              onChange={(e) => setVodafone(e.target.value)}
            />
          </div>

          <div>
            <label className="form-label">
              {isArabic ? 'معرف أو رابط إنستا باي (InstaPay)' : 'InstaPay Handle / Link'}
            </label>
            <input
              className="form-input"
              placeholder="username@instapay أو رابط InstaPay"
              value={instapay}
              onChange={(e) => setInstapay(e.target.value)}
            />
          </div>

          <div>
            <label className="form-label">
              {isArabic ? 'حساب أو رابط باي بال (PayPal)' : 'PayPal Email / Link'}
            </label>
            <input
              className="form-input"
              placeholder="email@example.com أو paypal.me/..."
              value={paypal}
              onChange={(e) => setPaypal(e.target.value)}
            />
          </div>

          <div>
            <label className="form-label">
              {isArabic ? 'العملة الأساسية' : 'Base Currency'}
            </label>
            <input
              className="form-input"
              value={currency}
              onChange={(e) => setCurrency(e.target.value)}
            />
          </div>

          <div>
            <label className="form-label">
              {isArabic ? 'سعر التذكرة الملكية War Pass ($)' : 'War Pass Price ($)'}
            </label>
            <input
              className="form-input"
              type="number"
              step="0.01"
              value={warPassPrice}
              onChange={(e) => setWarPassPrice(e.target.value)}
            />
          </div>

          <div>
            <label className="form-label">
              {isArabic
                ? 'سعر صرف الدولار للجنيه (1$ = كم ج.م)'
                : 'USD to EGP Exchange Rate'}
            </label>
            <input
              className="form-input"
              type="number"
              step="0.01"
              value={usdToEgp}
              onChange={(e) => setUsdToEgp(e.target.value)}
            />
          </div>
        </div>

        <div style={{ marginTop: 16 }}>
          <button type="submit" className="btn btn-primary" disabled={saving}>
            <Save size={16} />
            {saving
              ? isArabic
                ? 'جاري الحفظ...'
                : 'Saving...'
              : isArabic
                ? 'حفظ بيانات الدفع وسعر الصرف'
                : 'Save Payment Settings'}
          </button>
        </div>
      </form>

      {/* 2. Player Top-Up Requests */}
      <div className="card">
        <div className="card-header" style={{ flexWrap: 'wrap', gap: 10 }}>
          <h3>
            {isArabic
              ? `طلبات شحن اللاعبين (${pendingCount} معلّق)`
              : `Top-Up Requests (${pendingCount} pending)`}
          </h3>
          <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
            {(
              [
                ['pending', isArabic ? `معلّق (${pendingCount})` : 'Pending'],
                ['approved', isArabic ? 'مقبول' : 'Approved'],
                ['rejected', isArabic ? 'مرفوض' : 'Rejected'],
                ['all', isArabic ? `الكل (${requests.length})` : 'All'],
              ] as const
            ).map(([k, label]) => (
              <button
                key={k}
                type="button"
                className={`btn btn-sm ${filter === k ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setFilter(k)}
              >
                {label}
              </button>
            ))}
          </div>
        </div>

        {filtered.length === 0 ? (
          <p style={{ opacity: 0.7, textAlign: 'center', padding: 20 }}>
            {isArabic
              ? 'لا توجد طلبات شحن في هذا القسم حالياً.'
              : 'No top-up requests in this filter.'}
          </p>
        ) : (
          <div style={{ display: 'grid', gap: 10 }}>
            {filtered.map((r) => (
              <div
                key={r.id}
                style={{
                  padding: 14,
                  borderRadius: 12,
                  background: 'var(--bg-city-ground)',
                  border: '1px solid rgba(140, 106, 25, 0.45)',
                  display: 'flex',
                  flexWrap: 'wrap',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  gap: 12,
                }}
              >
                <div>
                  <div style={{ fontWeight: 800, color: 'var(--gold-bright)', fontSize: 15 }}>
                    {r.player_name} — ${r.amount} ({methodLabel(r.method)})
                  </div>
                  <div style={{ fontSize: 13, opacity: 0.85, marginTop: 4 }}>
                    {isArabic ? 'رقم التحويل / المرجع:' : 'Sender Ref:'}{' '}
                    <strong>{r.sender_ref}</strong>
                  </div>
                  {r.notes && (
                    <div style={{ fontSize: 12, opacity: 0.65, marginTop: 2 }}>
                      {r.notes}
                    </div>
                  )}
                </div>

                <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
                  {r.status === 'pending' ? (
                    <>
                      <button
                        type="button"
                        className="btn btn-primary btn-sm"
                        disabled={busyId === r.id}
                        onClick={() => void handleReview(r.id, true)}
                      >
                        <CheckCircle2 size={15} />
                        {isArabic ? 'موافقة وشحن' : 'Approve'}
                      </button>
                      <button
                        type="button"
                        className="btn btn-danger btn-sm"
                        disabled={busyId === r.id}
                        onClick={() => void handleReview(r.id, false)}
                      >
                        <XCircle size={15} />
                        {isArabic ? 'رفض' : 'Reject'}
                      </button>
                    </>
                  ) : (
                    <span
                      className={`badge ${
                        r.status === 'approved' ? 'badge-success' : 'badge-danger'
                      }`}
                    >
                      {r.status === 'approved'
                        ? isArabic
                          ? 'تمت الموافقة'
                          : 'Approved'
                        : isArabic
                          ? 'مرفوض'
                          : 'Rejected'}
                    </span>
                  )}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
