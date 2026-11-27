import { useState, type FormEvent } from 'react';
import {
  Ban,
  CheckCircle2,
  MessageSquareWarning,
  Search,
  ShieldAlert,
  Unlock,
} from 'lucide-react';
import { formatNumber, formatUtcDateTime } from '../lib/format';
import type { AdminStrings } from '../lib/i18n';
import type {
  ChatReportRecord,
  IssueSanctionInput,
  Locale,
  PlayerSearchResult,
  SanctionRecord,
  SanctionType,
} from '../types/admin';

interface SanctionsSectionProps {
  locale: Locale;
  strings: AdminStrings;
  canModerate: boolean;
  players: PlayerSearchResult[];
  sanctions: SanctionRecord[];
  reports: ChatReportRecord[];
  isSearching: boolean;
  isMutating: boolean;
  onSearchPlayers: (query: string) => Promise<void>;
  onFilterSanctions: (
    sanctionType: SanctionType | '',
    activeOnly: boolean,
  ) => Promise<void>;
  onIssueSanction: (input: IssueSanctionInput) => Promise<boolean>;
  onRevokeSanction: (sanctionId: string, note: string | null) => Promise<void>;
  onResolveReport: (
    reportId: string,
    status: 'resolved' | 'dismissed',
  ) => Promise<void>;
}

export function SanctionsSection({
  locale,
  strings,
  canModerate,
  players,
  sanctions,
  reports,
  isSearching,
  isMutating,
  onSearchPlayers,
  onFilterSanctions,
  onIssueSanction,
  onRevokeSanction,
  onResolveReport,
}: SanctionsSectionProps) {
  const isArabic = locale === 'ar';

  const [searchQuery, setSearchQuery] = useState('');
  const [sanctionType, setSanctionType] = useState<SanctionType>('ban');
  const [targetUserId, setTargetUserId] = useState('');
  const [targetDeviceId, setTargetDeviceId] = useState('');
  const [isPermanent, setIsPermanent] = useState(false);
  const [durationHours, setDurationHours] = useState('24');
  const [reason, setReason] = useState('');

  const [filterType, setFilterType] = useState<SanctionType | ''>('');
  const [activeOnly, setActiveOnly] = useState(true);

  const handleSearch = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    await onSearchPlayers(searchQuery.trim());
  };

  const handleIssue = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    const hoursNum = isPermanent ? null : Math.max(1, Number(durationHours) || 24);
    const ok = await onIssueSanction({
      userId: sanctionType === 'device_ban' ? targetUserId.trim() || null : targetUserId.trim(),
      deviceId: targetDeviceId.trim() || null,
      sanctionType,
      reason: reason.trim(),
      durationHours: hoursNum,
    });
    if (ok) {
      setReason('');
    }
  };

  const selectPlayer = (player: PlayerSearchResult, prefillType?: SanctionType) => {
    setTargetUserId(player.id);
    setTargetDeviceId(player.deviceIds[0] ?? '');
    if (prefillType) {
      setSanctionType(prefillType);
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 24 }}>
      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <Search size={18} color="var(--neon-tech-accent)" />
            <span>
              {isArabic
                ? 'البحث عن اللاعبين (رقم الحساب / الاسم / UUID)'
                : 'Player Lookup (Code / Company / UUID)'}
            </span>
          </h2>
        </div>

        <form
          onSubmit={(e) => void handleSearch(e)}
          style={{ display: 'flex', gap: 8, marginBottom: 16 }}
        >
          <input
            className="input"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="KOM-XXXXXXXX..."
            data-testid="player-search-input"
          />
          <button
            type="submit"
            className="btn btn-accent"
            disabled={isSearching}
            data-testid="player-search-btn"
          >
            <Search size={16} />
            {isSearching
              ? isArabic
                ? 'جارٍ البحث...'
                : 'Searching...'
              : isArabic
                ? 'بحث'
                : 'Search'}
          </button>
        </form>

        {players.length > 0 && (
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th>{isArabic ? 'الشركة' : 'Company'}</th>
                  <th>{isArabic ? 'الحساب' : 'Code'}</th>
                  <th>{isArabic ? 'المقر' : 'HQ'}</th>
                  <th>{isArabic ? 'الكاش / الغذاء / الحديد / البترول / السبائك' : 'Cash / Food / Iron / Oil / Bullion'}</th>
                  <th>{isArabic ? 'الأجهزة' : 'Devices'}</th>
                  <th>{isArabic ? 'إجراء' : 'Action'}</th>
                </tr>
              </thead>
              <tbody>
                {players.map((p) => (
                  <tr key={p.id}>
                    <td>{p.displayName}</td>
                    <td className="tabular">{p.accountCode}</td>
                    <td className="tabular">Lv.{p.hqLevel}</td>
                    <td className="tabular">
                      {formatNumber(p.cash)} / {formatNumber(p.food)} / {formatNumber(p.iron)} / {formatNumber(p.oil)} / {formatNumber(p.bullion)}
                    </td>
                    <td className="tabular">{p.deviceIds.length}</td>
                    <td>
                      <button
                        type="button"
                        className="btn btn-secondary btn-sm"
                        onClick={() => selectPlayer(p)}
                        data-testid={`select-player-${p.accountCode}`}
                      >
                        {isArabic ? 'تحديد للعقوبة' : 'Select'}
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <form
        className="card gold-accent"
        onSubmit={(e) => void handleIssue(e)}
      >
        <div className="card-header">
          <h2 className="card-title">
            <ShieldAlert size={18} color="var(--status-danger)" />
            <span>
              {isArabic
                ? 'إصدار عقوبة (حظر / كتم / تجميد تحويلات)'
                : 'Issue Sanction (Ban / Mute / Transfer Freeze)'}
            </span>
          </h2>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <div className="form-grid">
            <div className="field">
              <label htmlFor="sanction-type-select">
                {isArabic ? 'نوع العقوبة' : 'Sanction Type'}
              </label>
              <select
                id="sanction-type-select"
                className="select"
                value={sanctionType}
                disabled={!canModerate || isMutating}
                onChange={(e) =>
                  setSanctionType(e.target.value as SanctionType)
                }
                data-testid="sanction-type-select"
              >
                <option value="ban">{strings.sanctionLabels.ban}</option>
                <option value="device_ban">
                  {strings.sanctionLabels.device_ban}
                </option>
                <option value="mute">{strings.sanctionLabels.mute}</option>
                <option value="transfer_freeze">
                  {strings.sanctionLabels.transfer_freeze}
                </option>
              </select>
            </div>

            <div className="field">
              <label htmlFor="sanction-user-id">
                {isArabic ? 'معرّف المستخدم (UUID)' : 'User ID (UUID)'}
              </label>
              <input
                id="sanction-user-id"
                dir="ltr"
                className="input tabular"
                value={targetUserId}
                disabled={!canModerate || isMutating}
                onChange={(e) => setTargetUserId(e.target.value)}
                required={sanctionType !== 'device_ban'}
                data-testid="sanction-user-id-input"
              />
            </div>

            <div className="field">
              <label htmlFor="sanction-device-id">
                {isArabic
                  ? 'معرّف الجهاز (إلزامي لحظر الجهاز)'
                  : 'Device ID (Required for device_ban)'}
              </label>
              <input
                id="sanction-device-id"
                dir="ltr"
                className="input tabular"
                value={targetDeviceId}
                disabled={!canModerate || isMutating}
                onChange={(e) => setTargetDeviceId(e.target.value)}
                required={sanctionType === 'device_ban'}
              />
            </div>
          </div>

          <div className="form-grid">
            <label className="toggle-row">
              <span>
                {isArabic ? 'عقوبة دائمة (بدون انتهاء)' : 'Permanent Sanction'}
              </span>
              <input
                type="checkbox"
                checked={isPermanent}
                disabled={!canModerate || isMutating}
                onChange={(e) => setIsPermanent(e.target.checked)}
                style={{ width: 20, height: 20 }}
              />
            </label>

            {!isPermanent && (
              <div className="field">
                <label htmlFor="sanction-hours">
                  {isArabic ? 'المدة بالساعات' : 'Duration (hours)'}
                </label>
                <input
                  id="sanction-hours"
                  type="number"
                  min={1}
                  dir="ltr"
                  className="input tabular"
                  value={durationHours}
                  disabled={!canModerate || isMutating}
                  onChange={(e) => setDurationHours(e.target.value)}
                />
              </div>
            )}
          </div>

          <div className="field">
            <label htmlFor="sanction-reason">
              {isArabic ? 'سبب العقوبة (يظهر للاعب)' : 'Sanction Reason (Shown to player)'}
            </label>
            <input
              id="sanction-reason"
              className="input"
              value={reason}
              disabled={!canModerate || isMutating}
              onChange={(e) => setReason(e.target.value)}
              required
              data-testid="sanction-reason-input"
            />
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
            <button
              type="submit"
              className="btn btn-danger"
              disabled={!canModerate || isMutating}
              data-testid="issue-sanction-btn"
            >
              <Ban size={18} />
              {isMutating
                ? isArabic
                  ? 'جارٍ التنفيذ...'
                  : 'Applying...'
                : isArabic
                  ? 'تطبيق العقوبة فوراً'
                  : 'Apply Sanction Now'}
            </button>
          </div>
        </div>
      </form>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <Ban size={18} color="var(--gold-bright)" />
            <span>{isArabic ? 'سجل العقوبات' : 'Sanctions Ledger'}</span>
          </h2>

          <div style={{ display: 'flex', flexWrap: 'wrap', gap: 8 }}>
            <select
              className="select"
              style={{ width: 'auto', minHeight: 40 }}
              value={filterType}
              onChange={(e) => {
                const nextType = e.target.value as SanctionType | '';
                setFilterType(nextType);
                void onFilterSanctions(nextType, activeOnly);
              }}
            >
              <option value="">{isArabic ? 'الكل' : 'All Types'}</option>
              <option value="ban">{strings.sanctionLabels.ban}</option>
              <option value="device_ban">
                {strings.sanctionLabels.device_ban}
              </option>
              <option value="mute">{strings.sanctionLabels.mute}</option>
              <option value="transfer_freeze">
                {strings.sanctionLabels.transfer_freeze}
              </option>
            </select>

            <button
              type="button"
              className="btn btn-secondary btn-sm"
              onClick={() => {
                const nextActive = !activeOnly;
                setActiveOnly(nextActive);
                void onFilterSanctions(filterType, nextActive);
              }}
            >
              {activeOnly
                ? isArabic
                  ? 'النشطة فقط'
                  : 'Active Only'
                : isArabic
                  ? 'عرض التاريخ الكامل'
                  : 'All History'}
            </button>
          </div>
        </div>

        {sanctions.length === 0 ? (
          <p style={{ color: 'var(--text-secondary)', margin: 0 }}>
            {isArabic ? 'لا توجد عقوبات مطابقة.' : 'No matching sanctions.'}
          </p>
        ) : (
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th>{isArabic ? 'النوع' : 'Type'}</th>
                  <th>{isArabic ? 'الحساب / الجهاز' : 'Target'}</th>
                  <th>{isArabic ? 'السبب' : 'Reason'}</th>
                  <th>{isArabic ? 'الانتهاء' : 'Expires'}</th>
                  <th>{isArabic ? 'الحالة' : 'Status'}</th>
                  <th>{isArabic ? 'إجراء' : 'Action'}</th>
                </tr>
              </thead>
              <tbody>
                {sanctions.map((s) => (
                  <tr key={s.id}>
                    <td>
                      <span className="badge badge-danger">
                        {strings.sanctionLabels[s.sanctionType]}
                      </span>
                    </td>
                    <td className="tabular">
                      <div>{s.playerName}</div>
                      <small style={{ color: 'var(--text-secondary)' }}>
                        {s.accountCode ?? s.deviceId ?? s.userId ?? '-'}
                      </small>
                    </td>
                    <td>{s.reason}</td>
                    <td className="tabular">
                      {s.expiresAtUtc
                        ? formatUtcDateTime(s.expiresAtUtc)
                        : isArabic
                          ? 'دائم'
                          : 'Permanent'}
                    </td>
                    <td>
                      <span
                        className={`badge ${s.isActive ? 'badge-warning' : 'badge-success'}`}
                      >
                        {s.isActive
                          ? isArabic
                            ? 'نشط'
                            : 'Active'
                          : isArabic
                            ? 'مرفوع'
                            : 'Revoked'}
                      </span>
                    </td>
                    <td>
                      {s.isActive && canModerate && (
                        <button
                          type="button"
                          className="btn btn-secondary btn-sm"
                          disabled={isMutating}
                          onClick={() => void onRevokeSanction(s.id, null)}
                          data-testid={`revoke-sanction-${s.id}`}
                        >
                          <Unlock size={14} />
                          {isArabic ? 'رفع العقوبة' : 'Revoke'}
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <MessageSquareWarning size={18} color="var(--status-warning)" />
            <span>
              {isArabic ? 'بلاغات الدردشة المفتوحة' : 'Open Chat Reports'}
            </span>
          </h2>
        </div>

        {reports.length === 0 ? (
          <p style={{ color: 'var(--text-secondary)', margin: 0 }}>
            {isArabic ? 'لا توجد بلاغات مفتوحة حالياً.' : 'No open chat reports.'}
          </p>
        ) : (
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th>{isArabic ? 'المُبلّغ عنه' : 'Reported User'}</th>
                  <th>{isArabic ? 'النص' : 'Message'}</th>
                  <th>{isArabic ? 'السبب' : 'Reason'}</th>
                  <th>{isArabic ? 'التوقيت' : 'Time'}</th>
                  <th>{isArabic ? 'إجراءات' : 'Actions'}</th>
                </tr>
              </thead>
              <tbody>
                {reports.map((r) => (
                  <tr key={r.id}>
                    <td className="tabular">
                      <div>{r.reportedName}</div>
                      <small style={{ color: 'var(--text-secondary)' }}>
                        {r.reportedAccountCode}
                      </small>
                    </td>
                    <td>{r.messageBody}</td>
                    <td>
                      <span className="badge badge-warning">{r.reason}</span>
                    </td>
                    <td className="tabular">
                      {formatUtcDateTime(r.createdAtUtc)}
                    </td>
                    <td>
                      {canModerate && (
                        <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            onClick={() => {
                              setSanctionType('mute');
                              setTargetUserId(r.reportedUserId);
                              setReason(
                                isArabic
                                  ? `كتم إثر بلاغ دردشة (${r.reason})`
                                  : `Chat report mute (${r.reason})`,
                              );
                            }}
                          >
                            {isArabic ? 'تجهيز كتم' : 'Prefill Mute'}
                          </button>
                          <button
                            type="button"
                            className="btn btn-accent btn-sm"
                            disabled={isMutating}
                            onClick={() => void onResolveReport(r.id, 'resolved')}
                          >
                            <CheckCircle2 size={14} />
                            {isArabic ? 'معالجة' : 'Resolve'}
                          </button>
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            disabled={isMutating}
                            onClick={() =>
                              void onResolveReport(r.id, 'dismissed')
                            }
                          >
                            {isArabic ? 'تجاهل' : 'Dismiss'}
                          </button>
                        </div>
                      )}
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
