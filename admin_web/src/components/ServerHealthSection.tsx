import { useCallback, useEffect, useState } from 'react';
import {
  Cpu,
  Database,
  HardDrive,
  RefreshCw,
  Server,
  Shield,
  Swords,
  CheckCircle2,
  XCircle,
} from 'lucide-react';
import { supabaseClient } from '../lib/supabase';
import type { Locale } from '../types/admin';

interface HealthData {
  cpu: {
    cores: number;
    load_1m: number;
    load_5m: number;
    load_15m: number;
    usage_pct: number;
  };
  memory: {
    total_gb: number;
    used_gb: number;
    avail_gb: number;
    usage_pct: number;
  };
  disk: {
    total_gb: number;
    used_gb: number;
    free_gb: number;
    usage_pct: number;
  };
  uptime_secs: number;
  containers: Array<{ name: string; status: string; healthy: boolean }>;
  postgres: {
    db_size_mb: number;
    active_connections: number;
    total_players: number;
    active_24h: number;
    active_marches: number;
    total_alliances: number;
    pending_topups: number;
    total_revenue_usd: number;
  };
  latest_backup: { file: string; size_kb: number } | null;
}

interface ServerHealthSectionProps {
  locale: Locale;
}

export function ServerHealthSection({ locale }: ServerHealthSectionProps) {
  const isArabic = locale === 'ar';
  const [data, setData] = useState<HealthData | null>(null);
  const [loading, setLoading] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [warMsg, setWarMsg] = useState<string | null>(null);
  const [warBusy, setWarBusy] = useState(false);

  const loadHealth = useCallback(async () => {
    if (!supabaseClient) return;
    setLoading(true);
    setErr(null);
    try {
      const { data: sessionData } = await supabaseClient.auth.getSession();
      const token = sessionData.session?.access_token;
      if (!token) throw new Error('No active admin session');

      const res = await fetch('/api/server-health', {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (!res.ok) {
        throw new Error(`Server health API returned ${res.status}`);
      }
      const json = (await res.json()) as HealthData;
      setData(json);
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadHealth();
    const timer = window.setInterval(() => void loadHealth(), 10000);
    return () => window.clearInterval(timer);
  }, [loadHealth]);

  const toggleWar = async (siteKey: string, openWar: boolean) => {
    if (!supabaseClient) return;
    setWarBusy(true);
    setWarMsg(null);
    try {
      const { error } = await supabaseClient.rpc('admin_toggle_conquest_war', {
        p_site_key: siteKey,
        p_open_war: openWar,
      });
      if (error) throw error;
      setWarMsg(
        openWar
          ? isArabic
            ? 'تم فتح حرب العاصمة الملكية والمدن الأربع ورفع الدروع!'
            : 'Conquest war opened!'
          : isArabic
            ? 'تم إنهاء الحرب وتفعيل درع السلام على العاصمة والمدن.'
            : 'Conquest war closed & peace shield enabled.',
      );
    } catch (e) {
      setErr(e instanceof Error ? e.message : String(e));
    } finally {
      setWarBusy(false);
    }
  };

  const formatUptime = (secs: number) => {
    const d = Math.floor(secs / 86400);
    const h = Math.floor((secs % 86400) / 3600);
    const m = Math.floor((secs % 3600) / 60);
    return isArabic ? `${d} يوم ${h} ساعة ${m} دقيقة` : `${d}d ${h}h ${m}m`;
  };

  const barColor = (pct: number) =>
    pct >= 85 ? '#ef4444' : pct >= 65 ? '#f59e0b' : '#10b981';

  return (
    <div style={{ display: 'grid', gap: 18 }}>
      {err && <div className="alert alert-danger">{err}</div>}
      {warMsg && <div className="alert alert-success">{warMsg}</div>}

      {/* Header + Auto-Refresh */}
      <div className="card">
        <div className="card-header">
          <h3>
            <Server size={18} style={{ marginInlineEnd: 8 }} />
            {isArabic
              ? 'مراقبة أداء سيرفر Contabo (تحديث تلقائي كل 10 ثوانٍ)'
              : 'Live Contabo VPS Health Monitor (10s auto-refresh)'}
          </h3>
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={() => void loadHealth()}
            disabled={loading}
          >
            <RefreshCw size={14} />
            {isArabic ? 'تحديث الآن' : 'Refresh'}
          </button>
        </div>

        {!data ? (
          <p style={{ opacity: 0.7 }}>{isArabic ? 'جاري قراءة مؤشرات السيرفر...' : 'Loading telemetry...'}</p>
        ) : (
          <>
            {/* Hardware Gauges */}
            <div
              style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
                gap: 12,
                marginBottom: 16,
              }}
            >
              {/* CPU */}
              <div className="card" style={{ padding: 14, background: 'var(--bg-city-ground)' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 6 }}>
                  <span style={{ display: 'flex', alignItems: 'center', gap: 6, fontWeight: 700 }}>
                    <Cpu size={16} color="var(--gold-bright)" />
                    {isArabic ? `المعالج (${data.cpu.cores} أنوية)` : `CPU (${data.cpu.cores} Cores)`}
                  </span>
                  <strong style={{ color: barColor(data.cpu.usage_pct) }}>
                    {data.cpu.usage_pct}%
                  </strong>
                </div>
                <div style={{ height: 8, borderRadius: 99, background: '#1e293b', overflow: 'hidden' }}>
                  <div
                    style={{
                      width: `${Math.min(100, data.cpu.usage_pct)}%`,
                      height: '100%',
                      background: barColor(data.cpu.usage_pct),
                    }}
                  />
                </div>
                <div style={{ fontSize: 12, opacity: 0.7, marginTop: 6 }}>
                  Load: {data.cpu.load_1m} / {data.cpu.load_5m} / {data.cpu.load_15m}
                </div>
              </div>

              {/* RAM */}
              <div className="card" style={{ padding: 14, background: 'var(--bg-city-ground)' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 6 }}>
                  <span style={{ display: 'flex', alignItems: 'center', gap: 6, fontWeight: 700 }}>
                    <Server size={16} color="var(--gold-bright)" />
                    {isArabic ? 'الذاكرة (RAM)' : 'Memory (RAM)'}
                  </span>
                  <strong style={{ color: barColor(data.memory.usage_pct) }}>
                    {data.memory.usage_pct}%
                  </strong>
                </div>
                <div style={{ height: 8, borderRadius: 99, background: '#1e293b', overflow: 'hidden' }}>
                  <div
                    style={{
                      width: `${Math.min(100, data.memory.usage_pct)}%`,
                      height: '100%',
                      background: barColor(data.memory.usage_pct),
                    }}
                  />
                </div>
                <div style={{ fontSize: 12, opacity: 0.7, marginTop: 6 }}>
                  {data.memory.used_gb} GB / {data.memory.total_gb} GB ({isArabic ? 'متاح' : 'free'}: {data.memory.avail_gb} GB)
                </div>
              </div>

              {/* Disk */}
              <div className="card" style={{ padding: 14, background: 'var(--bg-city-ground)' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 6 }}>
                  <span style={{ display: 'flex', alignItems: 'center', gap: 6, fontWeight: 700 }}>
                    <HardDrive size={16} color="var(--gold-bright)" />
                    {isArabic ? 'قرص NVMe' : 'NVMe Disk'}
                  </span>
                  <strong style={{ color: barColor(data.disk.usage_pct) }}>
                    {data.disk.usage_pct}%
                  </strong>
                </div>
                <div style={{ height: 8, borderRadius: 99, background: '#1e293b', overflow: 'hidden' }}>
                  <div
                    style={{
                      width: `${Math.min(100, data.disk.usage_pct)}%`,
                      height: '100%',
                      background: barColor(data.disk.usage_pct),
                    }}
                  />
                </div>
                <div style={{ fontSize: 12, opacity: 0.7, marginTop: 6 }}>
                  {data.disk.used_gb} GB / {data.disk.total_gb} GB ({isArabic ? 'متاح' : 'free'}: {data.disk.free_gb} GB)
                </div>
              </div>
            </div>

            {/* Live Game & Postgres Metrics */}
            <div
              style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fit, minmax(150px, 1fr))',
                gap: 10,
                marginBottom: 14,
              }}
            >
              {[
                { label: isArabic ? 'إجمالي اللاعبين' : 'Total Players', val: data.postgres.total_players },
                { label: isArabic ? 'نشط آخر 24س' : 'Active 24h', val: data.postgres.active_24h },
                { label: isArabic ? 'حملات جارية الآن' : 'Active Marches', val: data.postgres.active_marches },
                { label: isArabic ? 'التحالفات' : 'Alliances', val: data.postgres.total_alliances },
                { label: isArabic ? 'طلبات شحن معلقة' : 'Pending Top-Ups', val: data.postgres.pending_topups },
                { label: isArabic ? 'مبيعات المتجر ($)' : 'Store Revenue ($)', val: `$${data.postgres.total_revenue_usd}` },
                { label: isArabic ? 'حجم قاعدة البيانات' : 'DB Size', val: `${data.postgres.db_size_mb} MB` },
                { label: isArabic ? 'اتصالات Postgres' : 'DB Connections', val: data.postgres.active_connections },
              ].map((stat) => (
                <div
                  key={stat.label}
                  style={{
                    padding: 12,
                    borderRadius: 10,
                    background: 'var(--bg-city-ground)',
                    border: '1px solid rgba(140, 106, 25, 0.35)',
                    textAlign: 'center',
                  }}
                >
                  <div style={{ fontSize: 20, fontWeight: 900, color: 'var(--gold-bright)' }}>
                    {stat.val}
                  </div>
                  <div style={{ fontSize: 12, opacity: 0.75, marginTop: 2 }}>{stat.label}</div>
                </div>
              ))}
            </div>

            <div style={{ display: 'flex', flexWrap: 'wrap', gap: 12, fontSize: 13, opacity: 0.85 }}>
              <span>⏱ {isArabic ? 'مدة التشغيل:' : 'Uptime:'} <strong>{formatUptime(data.uptime_secs)}</strong></span>
              <span>
                💾 {isArabic ? 'آخر نسخة احتياطية:' : 'Latest Backup:'}{' '}
                <strong>
                  {data.latest_backup
                    ? `${data.latest_backup.file} (${data.latest_backup.size_kb} KB)`
                    : isArabic
                      ? 'مجدولة يومياً الساعة 3 فجراً'
                      : 'Scheduled daily 03:00 UTC'}
                </strong>
              </span>
            </div>
          </>
        )}
      </div>

      {/* Royal Capital Conquest Control */}
      <div className="card">
        <div className="card-header">
          <h3>
            <Swords size={18} style={{ marginInlineEnd: 8 }} />
            {isArabic ? 'التحكم السريع في حرب العاصمة والمدن الأربع' : 'Royal Capital Conquest Control'}
          </h3>
        </div>
        <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
          <button
            type="button"
            className="btn btn-primary"
            disabled={warBusy}
            onClick={() => void toggleWar('all', true)}
          >
            <Swords size={16} />
            {isArabic ? 'فتح حرب العاصمة والمدن (رفع الدروع)' : 'Open Conquest War (All)'}
          </button>
          <button
            type="button"
            className="btn btn-secondary"
            disabled={warBusy}
            onClick={() => void toggleWar('all', false)}
          >
            <Shield size={16} />
            {isArabic ? 'إنهاء الحرب وتفعيل درع السلام' : 'End War & Enable Shield'}
          </button>
        </div>
      </div>

      {/* Docker Services Status */}
      {data && (
        <div className="card">
          <div className="card-header">
            <h3>
              <Database size={18} style={{ marginInlineEnd: 8 }} />
              {isArabic
                ? `حالة خدمات السيرفر (${data.containers.filter((c) => c.healthy).length}/${data.containers.length})`
                : `Docker Services (${data.containers.filter((c) => c.healthy).length}/${data.containers.length})`}
            </h3>
          </div>
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fill, minmax(220px, 1fr))',
              gap: 8,
            }}
          >
            {data.containers.map((c) => (
              <div
                key={c.name}
                style={{
                  padding: '8px 12px',
                  borderRadius: 8,
                  background: 'var(--bg-city-ground)',
                  border: `1px solid ${c.healthy ? 'rgba(16,185,129,0.45)' : 'rgba(239,68,68,0.65)'}`,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  fontSize: 12,
                }}
              >
                <span style={{ fontWeight: 700 }}>{c.name}</span>
                {c.healthy ? (
                  <CheckCircle2 size={15} color="#10b981" />
                ) : (
                  <XCircle size={15} color="#ef4444" />
                )}
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}
