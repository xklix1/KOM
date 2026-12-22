import { useState } from 'react';
import {
  AlertTriangle,
  ArrowLeftRight,
  Ban,
  Coins,
  Crown,
  Flame,
  MessageSquareWarning,
  Users,
} from 'lucide-react';
import { formatNumber, formatUtcDateTime } from '../lib/format';
import { supabaseClient } from '../lib/supabase';
import type { DashboardSummary, Locale } from '../types/admin';

interface OverviewSectionProps {
  locale: Locale;
  summary: DashboardSummary;
}

export function OverviewSection({ locale, summary }: OverviewSectionProps) {
  const isArabic = locale === 'ar';
  const sys = summary.systemSettings;
  const [conquestBusy, setConquestBusy] = useState(false);
  const [conquestNote, setConquestNote] = useState<string | null>(null);

  const handleToggleConquest = async (openNow: boolean) => {
    if (!supabaseClient) return;
    setConquestBusy(true);
    setConquestNote(null);
    try {
      const { error } = await supabaseClient.rpc('admin_toggle_conquest_war', {
        p_open_war: openNow,
        p_duration_hours: 6,
      });
      if (error) {
        setConquestNote(error.message);
      } else {
        setConquestNote(
          openNow
            ? isArabic
              ? 'تم فتح حرب العاصمة الملكية والمدن الـ 4 لمدة 6 ساعات!'
              : 'Royal Capital & 4 Cities Conquest War opened for 6 hours!'
            : isArabic
              ? 'تم إنهاء حرب العاصمة وتفعيل درع السلام.'
              : 'Conquest War ended and peace shield activated.',
        );
      }
    } catch (err) {
      setConquestNote(err instanceof Error ? err.message : String(err));
    } finally {
      setConquestBusy(false);
    }
  };

  const cards = [
    {
      label: isArabic ? 'إجمالي الشركات' : 'Total Players',
      value: formatNumber(summary.totalPlayers),
      icon: <Users size={16} color="var(--gold-bright)" />,
    },
    {
      label: isArabic ? 'العقوبات النشطة' : 'Active Sanctions',
      value: formatNumber(summary.activeSanctions),
      icon: <Ban size={16} color="var(--status-danger)" />,
    },
    {
      label: isArabic ? 'بلاغات الدردشة المفتوحة' : 'Open Chat Reports',
      value: formatNumber(summary.openChatReports),
      icon: <MessageSquareWarning size={16} color="var(--status-warning)" />,
    },
    {
      label: isArabic ? 'تحويلات آخر 24 ساعة' : 'Transfers (24h)',
      value: formatNumber(summary.transfers24hCount),
      icon: <ArrowLeftRight size={16} color="var(--neon-tech-accent)" />,
    },
    {
      label: isArabic ? 'الضريبة المحروقة (24 ساعة)' : 'Tax Burned (24h)',
      value: formatNumber(summary.taxBurned24h),
      icon: <Flame size={16} color="var(--status-warning)" />,
    },
    {
      label: isArabic ? 'سجل التعويضات' : 'Compensations Sent',
      value: formatNumber(summary.compensationsCount),
      icon: <Coins size={16} color="var(--status-success)" />,
    },
  ];

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 20 }}>
      {sys.isMaintenance && (
        <div className="alert alert-warning" data-testid="overview-maintenance-banner">
          <AlertTriangle size={20} />
          <div>
            <div>
              {isArabic
                ? 'وضع الصيانة مفعل حالياً على الخادم'
                : 'Server Maintenance Mode is Currently Active'}
            </div>
            <div style={{ color: 'var(--text-secondary)', fontSize: 13 }}>
              {sys.maintenanceMessage || '-'} |{' '}
              <span className="tabular">
                {formatUtcDateTime(sys.maintenanceEndsAtUtc)}
              </span>
            </div>
          </div>
        </div>
      )}

      <div className="kpi-grid">
        {cards.map((card) => (
          <div key={card.label} className="kpi-card">
            <div className="kpi-label">
              {card.icon}
              <span>{card.label}</span>
            </div>
            <div className="kpi-value">{card.value}</div>
          </div>
        ))}
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title" style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <Crown size={18} color="var(--gold-bright)" />
            <span>
              {isArabic
                ? 'التحكم المباشر في حرب العاصمة الملكية'
                : 'Live Ops: Royal Capital Conquest Control'}
            </span>
          </h2>
          <span className="badge badge-info">
            {isArabic ? 'حدث أسبوعي (الإثنين UTC)' : 'Weekly Event (Mon UTC)'}
          </span>
        </div>
        <div style={{ display: 'flex', flexWrap: 'wrap', gap: 10 }}>
          <button
            type="button"
            className="btn btn-primary"
            disabled={conquestBusy}
            onClick={() => void handleToggleConquest(true)}
          >
            {isArabic ? 'فتح حرب العاصمة الآن (6 ساعات)' : 'Open Conquest War Now (6h)'}
          </button>
          <button
            type="button"
            className="btn btn-secondary"
            disabled={conquestBusy}
            onClick={() => void handleToggleConquest(false)}
          >
            {isArabic ? 'إنهاء الحرب وتفعيل الدرع' : 'End War & Activate Peace Shield'}
          </button>
        </div>
        {conquestNote && (
          <div style={{ marginTop: 10, fontSize: 13, color: 'var(--gold-bright)' }}>
            {conquestNote}
          </div>
        )}
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            {isArabic ? 'حالة الإصدارات والإعدادات الحية' : 'Live Client & Config Status'}
          </h2>
          <span className="badge badge-info tabular">
            {isArabic ? 'نسخة الإعدادات:' : 'Config:'} {sys.activeConfigVersion}
          </span>
        </div>

        <div className="form-grid">
          <div className="chip tabular">
            <strong>Android:</strong> {sys.androidMinVersion} ..{' '}
            {sys.androidLatestVersion}
          </div>
          <div className="chip tabular">
            <strong>iOS:</strong> {sys.iosMinVersion} .. {sys.iosLatestVersion}
          </div>
          <div className="chip tabular">
            <strong>{isArabic ? 'الأجهزة المستثناة:' : 'Whitelist:'}</strong>{' '}
            {sys.whitelistedDevices.length}
          </div>
          <div className="chip tabular">
            <strong>{isArabic ? 'ضريبة التحويل:' : 'Transfer Tax:'}</strong>{' '}
            {(summary.bankSettings.taxBps / 100).toFixed(1)}%
          </div>
        </div>
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            {isArabic ? 'أحدث إجراءات الإدارة' : 'Recent Admin Audit Activity'}
          </h2>
        </div>

        {summary.recentAuditLogs.length === 0 ? (
          <p style={{ color: 'var(--text-secondary)', margin: 0 }}>
            {isArabic ? 'لا توجد سجلات بعد.' : 'No audit entries yet.'}
          </p>
        ) : (
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th>{isArabic ? 'الإجراء' : 'Action'}</th>
                  <th>{isArabic ? 'المشرف' : 'Admin'}</th>
                  <th>{isArabic ? 'الهدف' : 'Target'}</th>
                  <th>{isArabic ? 'التوقيت (UTC)' : 'Timestamp (UTC)'}</th>
                </tr>
              </thead>
              <tbody>
                {summary.recentAuditLogs.map((log) => (
                  <tr key={log.id}>
                    <td>
                      <span className="badge badge-gold">{log.action}</span>
                    </td>
                    <td>{log.adminEmail}</td>
                    <td className="tabular">
                      {log.targetType}
                      {log.targetId ? ` (${log.targetId})` : ''}
                    </td>
                    <td className="tabular">
                      {formatUtcDateTime(log.createdAtUtc)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
