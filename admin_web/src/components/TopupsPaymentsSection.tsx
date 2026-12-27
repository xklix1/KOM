import { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  CreditCard,
  DollarSign,
  PlayCircle,
  RefreshCw,
  Save,
  Search,
  Send,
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

interface QuickPlayerRow {
  id: string;
  display_name: string;
  account_code: string;
  hq_level: number;
  topup_balance: number;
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

  // Unity Ads Live Config state
  const [unityAndroidId, setUnityAndroidId] = useState('');
  const [unityIosId, setUnityIosId] = useState('');
  const [unityTestMode, setUnityTestMode] = useState(true);
  const [rewardedAdsEnabled, setRewardedAdsEnabled] = useState(true);
  const [savingAds, setSavingAds] = useState(false);

  const [requests, setRequests] = useState<TopupRequestRow[]>([]);

  // Direct Store Balance Grant state
  const [playerSearch, setPlayerSearch] = useState('');
  const [searchingPlayers, setSearchingPlayers] = useState(false);
  const [foundPlayers, setFoundPlayers] = useState<QuickPlayerRow[]>([]);
  const [selectedPlayer, setSelectedPlayer] = useState<QuickPlayerRow | null>(null);
  const [directAmount, setDirectAmount] = useState('10');
  const [sendingBalance, setSendingBalance] = useState(false);

  const searchPlayersForBalance = useCallback(async (q: string) => {
    if (!supabaseClient) return;
    setSearchingPlayers(true);
    try {
      const { data, error } = await supabaseClient.rpc('admin_search_players', {
        p_query: q.trim(),
        p_limit: 20,
      });
      if (error) throw error;
      const list = ((data as { players?: QuickPlayerRow[] } | null)?.players ?? [])
        .map((p) => ({
          id: String(p.id),
          display_name: String(p.display_name ?? 'Commander'),
          account_code: String(p.account_code ?? ''),
          hq_level: Number(p.hq_level ?? 1),
          topup_balance: Number(p.topup_balance ?? 0),
        }));
      setFoundPlayers(list);
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    } finally {
      setSearchingPlayers(false);
    }
  }, []);

  useEffect(() => {
    void searchPlayersForBalance('');
  }, [searchPlayersForBalance]);

  const handleSendDirectBalance = async () => {
    if (!supabaseClient || !selectedPlayer) return;
    const amt = Number(directAmount);
    if (!Number.isFinite(amt) || amt === 0) {
      setErr(isArabic ? 'أدخل مبلغاً صحيحاً غير صفر.' : 'Enter a valid non-zero amount.');
      return;
    }
    setSendingBalance(true);
    setErr(null);
    setMsg(null);
    try {
      const { data, error } = await supabaseClient.rpc('admin_manage_player', {
        p_target_user_id: selectedPlayer.id,
        p_action: 'grant_store_balance',
        p_payload: { amount: amt },
      });
      if (error) throw error;
      const newBal = Number(
        (data as { new_topup_balance?: number } | null)?.new_topup_balance ??
          selectedPlayer.topup_balance + amt,
      );
      setSelectedPlayer({ ...selectedPlayer, topup_balance: newBal });
      setFoundPlayers((prev) =>
        prev.map((p) =>
          p.id === selectedPlayer.id ? { ...p, topup_balance: newBal } : p,
        ),
      );
      setMsg(
        isArabic
          ? `تم إرسال $${amt} رصيد متجر إلى ${selectedPlayer.display_name} بنجاح! (الرصيد الجديد: $${newBal})`
          : `Sent $${amt} store balance to ${selectedPlayer.display_name}! (New balance: $${newBal})`,
      );
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    } finally {
      setSendingBalance(false);
    }
  };

  const loadAll = useCallback(async () => {
    if (!supabaseClient) return;
    setLoading(true);
    setErr(null);
    try {
      const [telRes, reqRes, adsRes] = await Promise.all([
        supabaseClient.rpc('admin_get_live_telemetry'),
        supabaseClient.rpc('admin_list_topup_requests', { p_status: 'all' }),
        supabaseClient
          .from('system_settings')
          .select('unity_android_game_id,unity_ios_game_id,unity_test_mode,rewarded_ads_enabled')
          .eq('id', 1)
          .maybeSingle(),
      ]);
      if (telRes.error) throw telRes.error;
      if (reqRes.error) throw reqRes.error;

      if (!adsRes.error && adsRes.data) {
        const ads = adsRes.data as Record<string, unknown>;
        setUnityAndroidId(String(ads.unity_android_game_id ?? ''));
        setUnityIosId(String(ads.unity_ios_game_id ?? ''));
        setUnityTestMode(Boolean(ads.unity_test_mode ?? true));
        setRewardedAdsEnabled(Boolean(ads.rewarded_ads_enabled ?? true));
      }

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

  const handleSaveAdsSettings = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!supabaseClient) return;
    setSavingAds(true);
    setErr(null);
    setMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_update_unity_ads_settings', {
        p_android_game_id: unityAndroidId.trim(),
        p_ios_game_id: unityIosId.trim(),
        p_test_mode: unityTestMode,
        p_enabled: rewardedAdsEnabled,
      });
      if (error) throw error;
      setMsg(
        isArabic
          ? 'تم حفظ إعدادات إعلانات Unity Ads بنجاح! ستتحدث تلقائياً لدى جميع اللاعبين.'
          : 'Unity Ads settings saved successfully!',
      );
    } catch (e2) {
      setErr(e2 instanceof Error ? e2.message : String(e2));
    } finally {
      setSavingAds(false);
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

      {/* 0. Direct Send Store Balance ($) to Any Player */}
      <div className="card" style={{ borderColor: 'rgba(245, 196, 81, 0.55)' }}>
        <div className="card-header">
          <h3>
            <DollarSign size={18} style={{ marginInlineEnd: 8, color: 'var(--gold-bright)' }} />
            {isArabic
              ? 'إرسال رصيد متجر ($) مباشر لأي لاعب'
              : 'Send Direct Store Balance ($) to Any Player'}
          </h3>
        </div>

        <div style={{ display: 'flex', gap: 8, marginBottom: 10 }}>
          <input
            className="form-input"
            style={{ flex: 1 }}
            placeholder={
              isArabic
                ? 'ابحث باسم اللاعب أو الكود (مثل: ضرغام أو Mahm0ud)...'
                : 'Search player name or code...'
            }
            value={playerSearch}
            onChange={(e) => setPlayerSearch(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === 'Enter') {
                e.preventDefault();
                void searchPlayersForBalance(playerSearch);
              }
            }}
          />
          <button
            type="button"
            className="btn btn-secondary"
            onClick={() => void searchPlayersForBalance(playerSearch)}
            disabled={searchingPlayers}
          >
            <Search size={15} />
            {isArabic ? 'بحث' : 'Search'}
          </button>
        </div>

        <div
          style={{
            display: 'flex',
            flexWrap: 'wrap',
            gap: 6,
            maxHeight: 150,
            overflowY: 'auto',
            marginBottom: 12,
          }}
        >
          {foundPlayers.map((p) => {
            const active = selectedPlayer?.id === p.id;
            return (
              <button
                key={p.id}
                type="button"
                className={active ? 'btn btn-primary btn-sm' : 'btn btn-secondary btn-sm'}
                onClick={() => setSelectedPlayer(p)}
                style={{ fontSize: 12 }}
              >
                {p.display_name} (HQ {p.hq_level}) — ${p.topup_balance}
              </button>
            );
          })}
          {!searchingPlayers && foundPlayers.length === 0 && (
            <span style={{ opacity: 0.7, fontSize: 13 }}>
              {isArabic ? 'لا يوجد لاعبون مطابقون للبحث.' : 'No matching players.'}
            </span>
          )}
        </div>

        {selectedPlayer && (
          <div
            style={{
              padding: 12,
              borderRadius: 10,
              background: 'rgba(245, 196, 81, 0.08)',
              border: '1px solid rgba(245, 196, 81, 0.35)',
              display: 'grid',
              gap: 10,
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', flexWrap: 'wrap', gap: 8 }}>
              <div>
                <strong>{selectedPlayer.display_name}</strong>{' '}
                <span style={{ opacity: 0.7, fontSize: 12 }}>({selectedPlayer.account_code})</span>
              </div>
              <div style={{ color: 'var(--gold-bright)', fontWeight: 800 }}>
                {isArabic ? 'رصيد المتجر الحالي:' : 'Current Balance:'} ${selectedPlayer.topup_balance}
              </div>
            </div>

            <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', alignItems: 'center' }}>
              {[5, 10, 20, 30, 50, 100].map((preset) => (
                <button
                  key={preset}
                  type="button"
                  className={
                    Number(directAmount) === preset
                      ? 'btn btn-primary btn-sm'
                      : 'btn btn-secondary btn-sm'
                  }
                  onClick={() => setDirectAmount(String(preset))}
                >
                  +${preset}
                </button>
              ))}
              <input
                className="form-input"
                type="number"
                step="0.5"
                style={{ width: 110 }}
                value={directAmount}
                onChange={(e) => setDirectAmount(e.target.value)}
                placeholder="USD"
              />
              <button
                type="button"
                className="btn btn-primary"
                disabled={sendingBalance}
                onClick={() => void handleSendDirectBalance()}
              >
                <Send size={15} />
                {sendingBalance
                  ? isArabic
                    ? 'جارٍ الإرسال...'
                    : 'Sending...'
                  : isArabic
                    ? `إرسال $${directAmount || 0} الآن`
                    : `Send $${directAmount || 0} Now`}
              </button>
            </div>
          </div>
        )}
      </div>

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

      {/* 1.5. Unity Ads Live Config (Rewarded Free Gold Ads) */}
      <form
        className="card"
        onSubmit={handleSaveAdsSettings}
        style={{ borderColor: 'rgba(56, 189, 248, 0.45)' }}
      >
        <div className="card-header">
          <h3>
            <PlayCircle size={18} style={{ marginInlineEnd: 8, color: '#38bdf8' }} />
            {isArabic
              ? 'إعدادات إعلانات Unity Ads (الذهب المجاني الاختياري)'
              : 'Unity Ads Config (Opt-In Rewarded Gold)'}
          </h3>
        </div>

        <p style={{ fontSize: 12, color: 'var(--text-muted)', marginBottom: 12 }}>
          {isArabic
            ? 'اللاعب يشاهد حتى 5 إعلانات يومياً اختيارياً ويحصل في كل مرة على +30 سبيكة ذهب + تسريع 15د + 50K نقد. ضع معرفات Unity Ads هنا فور إنشاء حسابك.'
            : 'Players can optionally watch up to 5 rewarded ads/day for +30 Bullion + 15m Speedup + 50K Cash.'}
        </p>

        <div className="form-grid">
          <div>
            <label className="form-label">
              {isArabic ? 'Unity Android Game ID' : 'Unity Android Game ID'}
            </label>
            <input
              className="form-input"
              placeholder="مثال: 5712345"
              value={unityAndroidId}
              onChange={(e) => setUnityAndroidId(e.target.value)}
            />
          </div>

          <div>
            <label className="form-label">
              {isArabic ? 'Unity iOS Game ID' : 'Unity iOS Game ID'}
            </label>
            <input
              className="form-input"
              placeholder="مثال: 5712344"
              value={unityIosId}
              onChange={(e) => setUnityIosId(e.target.value)}
            />
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: 10, paddingTop: 20 }}>
            <input
              id="unity-ads-enabled"
              type="checkbox"
              checked={rewardedAdsEnabled}
              onChange={(e) => setRewardedAdsEnabled(e.target.checked)}
            />
            <label htmlFor="unity-ads-enabled" style={{ cursor: 'pointer', fontSize: 13 }}>
              {isArabic ? 'تفعيل زر الإعلانات المجانية في المتجر' : 'Enable Rewarded Ads in Store'}
            </label>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: 10, paddingTop: 20 }}>
            <input
              id="unity-test-mode"
              type="checkbox"
              checked={unityTestMode}
              onChange={(e) => setUnityTestMode(e.target.checked)}
            />
            <label htmlFor="unity-test-mode" style={{ cursor: 'pointer', fontSize: 13 }}>
              {isArabic ? 'وضع التجربة (Test Mode)' : 'Unity Test Mode'}
            </label>
          </div>
        </div>

        <div style={{ marginTop: 14 }}>
          <button type="submit" className="btn btn-primary" disabled={savingAds}>
            <Save size={16} />
            {savingAds
              ? isArabic
                ? 'جاري الحفظ...'
                : 'Saving...'
              : isArabic
                ? 'حفظ إعدادات الإعلانات'
                : 'Save Unity Ads Config'}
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
