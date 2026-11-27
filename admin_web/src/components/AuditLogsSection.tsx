import { useState } from 'react';
import { FileText } from 'lucide-react';
import { formatUtcDateTime } from '../lib/format';
import type { AuditLogRecord, Locale } from '../types/admin';

interface AuditLogsSectionProps {
  locale: Locale;
  logs: AuditLogRecord[];
}

export function AuditLogsSection({ locale, logs }: AuditLogsSectionProps) {
  const isArabic = locale === 'ar';
  const [filterText, setFilterText] = useState('');

  const normalizedFilter = filterText.trim().toLowerCase();
  const visible = logs.filter((log) => {
    if (!normalizedFilter) {
      return true;
    }
    return (
      log.action.toLowerCase().includes(normalizedFilter) ||
      log.adminEmail.toLowerCase().includes(normalizedFilter) ||
      log.targetType.toLowerCase().includes(normalizedFilter) ||
      (log.targetId ?? '').toLowerCase().includes(normalizedFilter)
    );
  });

  return (
    <div className="card">
      <div className="card-header">
        <h2 className="card-title">
          <FileText size={18} color="var(--gold-bright)" />
          <span>{isArabic ? 'سجل التدقيق الإداري' : 'Admin Audit Trail'}</span>
        </h2>
        <input
          className="input"
          style={{ maxWidth: 280, minHeight: 40 }}
          value={filterText}
          onChange={(e) => setFilterText(e.target.value)}
          placeholder={
            isArabic ? 'تصفية بالإجراء أو البريد...' : 'Filter by action or admin...'
          }
        />
      </div>

      {visible.length === 0 ? (
        <p style={{ color: 'var(--text-secondary)', margin: 0 }}>
          {isArabic ? 'لا توجد سجلات مطابقة.' : 'No matching audit entries.'}
        </p>
      ) : (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th>{isArabic ? 'التوقيت (UTC)' : 'UTC Time'}</th>
                <th>{isArabic ? 'المشرف' : 'Admin'}</th>
                <th>{isArabic ? 'الإجراء' : 'Action'}</th>
                <th>{isArabic ? 'الهدف' : 'Target'}</th>
                <th>{isArabic ? 'التفاصيل' : 'Payload'}</th>
              </tr>
            </thead>
            <tbody>
              {visible.map((log) => (
                <tr key={log.id}>
                  <td className="tabular">
                    {formatUtcDateTime(log.createdAtUtc)}
                  </td>
                  <td>{log.adminEmail}</td>
                  <td>
                    <span className="badge badge-gold">{log.action}</span>
                  </td>
                  <td className="tabular">
                    {log.targetType}
                    {log.targetId ? ` #${log.targetId}` : ''}
                  </td>
                  <td
                    dir="ltr"
                    className="tabular"
                    style={{
                      maxWidth: 320,
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                      whiteSpace: 'nowrap',
                      color: 'var(--text-secondary)',
                    }}
                  >
                    {JSON.stringify(log.payload)}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
