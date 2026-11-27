import { useState, type FormEvent } from 'react';
import { Coins, Send, ShieldCheck } from 'lucide-react';
import {
  formatNumber,
  formatUtcDateTime,
  generateUuidV4,
} from '../lib/format';
import type {
  CompensationRecord,
  Locale,
  SendCompensationInput,
} from '../types/admin';

interface CompensationsSectionProps {
  locale: Locale;
  canSendCompensation: boolean;
  compensations: CompensationRecord[];
  isSending: boolean;
  onSendCompensation: (input: SendCompensationInput) => Promise<boolean>;
}

export function CompensationsSection({
  locale,
  canSendCompensation,
  compensations,
  isSending,
  onSendCompensation,
}: CompensationsSectionProps) {
  const isArabic = locale === 'ar';

  const [scope, setScope] = useState<'single_player' | 'all_players'>(
    'single_player',
  );
  const [accountCode, setAccountCode] = useState('');
  const [cashAmount, setCashAmount] = useState('0');
  const [foodAmount, setFoodAmount] = useState('0');
  const [ironAmount, setIronAmount] = useState('0');
  const [oilAmount, setOilAmount] = useState('0');
  const [bullionAmount, setBullionAmount] = useState('0');
  const [title, setTitle] = useState('');
  const [reason, setReason] = useState('');
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [pendingIdempotencyKey, setPendingIdempotencyKey] = useState<
    string | null
  >(null);

  const parsedCash = Math.max(0, Math.trunc(Number(cashAmount) || 0));
  const parsedFood = Math.max(0, Math.trunc(Number(foodAmount) || 0));
  const parsedIron = Math.max(0, Math.trunc(Number(ironAmount) || 0));
  const parsedOil = Math.max(0, Math.trunc(Number(oilAmount) || 0));
  const parsedBullion = Math.max(0, Math.trunc(Number(bullionAmount) || 0));
  const canOpenConfirm =
    canSendCompensation &&
    !isSending &&
    (parsedCash > 0 ||
      parsedFood > 0 ||
      parsedIron > 0 ||
      parsedOil > 0 ||
      parsedBullion > 0) &&
    title.trim().length > 0 &&
    reason.trim().length > 0 &&
    (scope === 'all_players' || accountCode.trim().length > 0);

  const resetIdempotency = () => {
    setPendingIdempotencyKey(null);
  };

  const handleOpenConfirm = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!canOpenConfirm) {
      return;
    }
    setConfirmOpen(true);
  };

  const handleConfirmSend = async () => {
    const key = pendingIdempotencyKey ?? generateUuidV4();
    setPendingIdempotencyKey(key);

    const ok = await onSendCompensation({
      targetScope: scope,
      targetAccountCode:
        scope === 'single_player' ? accountCode.trim().toUpperCase() : null,
      cashAmount: parsedCash,
      foodAmount: parsedFood,
      ironAmount: parsedIron,
      oilAmount: parsedOil,
      bullionAmount: parsedBullion,
      title: title.trim(),
      reason: reason.trim(),
      idempotencyKey: key,
    });

    if (ok) {
      setPendingIdempotencyKey(null);
      setConfirmOpen(false);
      setAccountCode('');
      setCashAmount('0');
      setFoodAmount('0');
      setIronAmount('0');
      setOilAmount('0');
      setBullionAmount('0');
      setTitle('');
      setReason('');
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 24 }}>
      <form
        className="card gold-accent"
        onSubmit={(e) => handleOpenConfirm(e)}
      >
        <div className="card-header">
          <h2 className="card-title">
            <Coins size={18} color="var(--gold-bright)" />
            <span>
              {isArabic
                ? 'إرسال تعويض رسمي للاعبين'
                : 'Send Official Player Compensation'}
            </span>
          </h2>
          {!canSendCompensation && (
            <span className="badge badge-warning">
              {isArabic
                ? 'يتطلب صلاحية super_admin أو support'
                : 'Requires super_admin or support role'}
            </span>
          )}
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <div className="form-grid">
            <div className="field">
              <label htmlFor="comp-scope">
                {isArabic ? 'نطاق التعويض' : 'Target Scope'}
              </label>
              <select
                id="comp-scope"
                className="select"
                value={scope}
                disabled={!canSendCompensation || isSending}
                onChange={(e) => {
                  setScope(
                    e.target.value === 'all_players'
                      ? 'all_players'
                      : 'single_player',
                  );
                  resetIdempotency();
                }}
                data-testid="comp-scope-select"
              >
                <option value="single_player">
                  {isArabic ? 'لاعب محدد برقم الحساب' : 'Single Player (by Account Code)'}
                </option>
                <option value="all_players">
                  {isArabic ? 'جميع اللاعبين المسجلين' : 'All Registered Players'}
                </option>
              </select>
            </div>

            {scope === 'single_player' && (
              <div className="field">
                <label htmlFor="comp-account-code">
                  {isArabic ? 'رقم حساب اللاعب' : 'Player Account Code'}
                </label>
                <input
                  id="comp-account-code"
                  dir="ltr"
                  className="input tabular"
                  value={accountCode}
                  disabled={!canSendCompensation || isSending}
                  onChange={(e) => {
                    setAccountCode(e.target.value);
                    resetIdempotency();
                  }}
                  placeholder="KOM-XXXXXXXX"
                  data-testid="comp-account-code-input"
                />
              </div>
            )}

            <div className="field">
              <label htmlFor="comp-cash">
                {isArabic ? 'كمية الكاش' : 'Cash Amount'}
              </label>
              <input
                id="comp-cash"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={cashAmount}
                disabled={!canSendCompensation || isSending}
                onChange={(e) => {
                  setCashAmount(e.target.value);
                  resetIdempotency();
                }}
                data-testid="comp-cash-input"
              />
            </div>

            <div className="field">
              <label htmlFor="comp-food">
                {isArabic ? 'كمية الغذاء' : 'Food Amount'}
              </label>
              <input
                id="comp-food"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={foodAmount}
                disabled={!canSendCompensation || isSending}
                onChange={(e) => {
                  setFoodAmount(e.target.value);
                  resetIdempotency();
                }}
                data-testid="comp-food-input"
              />
            </div>

            <div className="field">
              <label htmlFor="comp-iron">
                {isArabic ? 'كمية الحديد' : 'Iron Amount'}
              </label>
              <input
                id="comp-iron"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={ironAmount}
                disabled={!canSendCompensation || isSending}
                onChange={(e) => {
                  setIronAmount(e.target.value);
                  resetIdempotency();
                }}
                data-testid="comp-iron-input"
              />
            </div>

            <div className="field">
              <label htmlFor="comp-oil">
                {isArabic ? 'كمية البترول' : 'Oil Amount'}
              </label>
              <input
                id="comp-oil"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={oilAmount}
                disabled={!canSendCompensation || isSending}
                onChange={(e) => {
                  setOilAmount(e.target.value);
                  resetIdempotency();
                }}
                data-testid="comp-oil-input"
              />
            </div>

            <div className="field">
              <label htmlFor="comp-bullion">
                {isArabic ? 'كمية السبائك' : 'Bullion Amount'}
              </label>
              <input
                id="comp-bullion"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={bullionAmount}
                disabled={!canSendCompensation || isSending}
                onChange={(e) => {
                  setBullionAmount(e.target.value);
                  resetIdempotency();
                }}
                data-testid="comp-bullion-input"
              />
            </div>
          </div>

          <div className="form-grid">
            <div className="field">
              <label htmlFor="comp-title">
                {isArabic ? 'عنوان التعويض' : 'Compensation Title'}
              </label>
              <input
                id="comp-title"
                className="input"
                value={title}
                disabled={!canSendCompensation || isSending}
                onChange={(e) => {
                  setTitle(e.target.value);
                  resetIdempotency();
                }}
                placeholder={
                  isArabic ? 'تعويض صيانة طارئة' : 'Emergency Maintenance Compensation'
                }
                data-testid="comp-title-input"
              />
            </div>

            <div className="field">
              <label htmlFor="comp-reason">
                {isArabic ? 'السبب الإداري' : 'Administrative Reason'}
              </label>
              <input
                id="comp-reason"
                className="input"
                value={reason}
                disabled={!canSendCompensation || isSending}
                onChange={(e) => {
                  setReason(e.target.value);
                  resetIdempotency();
                }}
                data-testid="comp-reason-input"
              />
            </div>
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
            <button
              type="submit"
              className="btn btn-primary"
              disabled={!canOpenConfirm}
              data-testid="comp-open-confirm-btn"
            >
              <Send size={18} />
              {isArabic ? 'مراجعة وصرف التعويض' : 'Review & Dispatch'}
            </button>
          </div>
        </div>
      </form>

      {confirmOpen && (
        <div className="modal-backdrop" data-testid="comp-confirm-modal">
          <div className="modal-card">
            <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
              <ShieldCheck size={22} color="var(--gold-bright)" />
              <h3 style={{ margin: 0 }}>
                {isArabic ? 'تأكيد صرف التعويض الذري' : 'Confirm Atomic Compensation'}
              </h3>
            </div>

            <div className="chip-list">
              <span className="chip tabular">
                {isArabic ? 'النطاق:' : 'Scope:'}{' '}
                {scope === 'all_players'
                  ? isArabic
                    ? 'جميع اللاعبين'
                    : 'All Players'
                  : accountCode.trim().toUpperCase()}
              </span>
              <span className="chip tabular">
                {isArabic ? 'الكاش:' : 'Cash:'} {formatNumber(parsedCash)}
              </span>
              <span className="chip tabular">
                {isArabic ? 'الغذاء:' : 'Food:'} {formatNumber(parsedFood)}
              </span>
              <span className="chip tabular">
                {isArabic ? 'الحديد:' : 'Iron:'} {formatNumber(parsedIron)}
              </span>
              <span className="chip tabular">
                {isArabic ? 'البترول:' : 'Oil:'} {formatNumber(parsedOil)}
              </span>
              <span className="chip tabular">
                {isArabic ? 'السبائك:' : 'Bullion:'} {formatNumber(parsedBullion)}
              </span>
            </div>

            <p style={{ margin: 0, color: 'var(--text-secondary)', fontSize: 13 }}>
              {isArabic
                ? 'سيتم تنفيذ الصرف عبر معاملة ذرية محمية بمفتاح عدم التكرار (idempotency_key) وتسجيلها في سجل التدقيق.'
                : 'Executed atomically inside PostgreSQL with idempotency_key protection and recorded in admin audit logs.'}
            </p>

            <div style={{ display: 'flex', gap: 10, justifyContent: 'flex-end' }}>
              <button
                type="button"
                className="btn btn-secondary"
                disabled={isSending}
                onClick={() => setConfirmOpen(false)}
              >
                {isArabic ? 'إلغاء' : 'Cancel'}
              </button>
              <button
                type="button"
                className="btn btn-primary"
                disabled={isSending}
                onClick={() => void handleConfirmSend()}
                data-testid="comp-final-send-btn"
              >
                <Send size={16} />
                {isSending
                  ? isArabic
                    ? 'جارٍ التنفيذ...'
                    : 'Dispatching...'
                  : isArabic
                    ? 'تأكيد الإرسال الآن'
                    : 'Confirm Dispatch Now'}
              </button>
            </div>
          </div>
        </div>
      )}

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            {isArabic ? 'سجل التعويضات المصروفة' : 'Compensation Payout History'}
          </h2>
        </div>

        {compensations.length === 0 ? (
          <p style={{ color: 'var(--text-secondary)', margin: 0 }}>
            {isArabic ? 'لا توجد تعويضات مصروفة بعد.' : 'No compensations sent yet.'}
          </p>
        ) : (
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th>{isArabic ? 'العنوان' : 'Title'}</th>
                  <th>{isArabic ? 'الهدف' : 'Target'}</th>
                  <th>{isArabic ? 'الكاش' : 'Cash'}</th>
                  <th>{isArabic ? 'الغذاء' : 'Food'}</th>
                  <th>{isArabic ? 'الحديد' : 'Iron'}</th>
                  <th>{isArabic ? 'البترول' : 'Oil'}</th>
                  <th>{isArabic ? 'السبائك' : 'Bullion'}</th>
                  <th>{isArabic ? 'المستفيدون' : 'Recipients'}</th>
                  <th>{isArabic ? 'المشرف' : 'Admin'}</th>
                  <th>{isArabic ? 'التوقيت' : 'UTC Time'}</th>
                </tr>
              </thead>
              <tbody>
                {compensations.map((c) => (
                  <tr key={c.id}>
                    <td>
                      <div>{c.title}</div>
                      <small style={{ color: 'var(--text-secondary)' }}>
                        {c.reason}
                      </small>
                    </td>
                    <td className="tabular">
                      {c.targetAccountCode ?? c.targetScope}
                    </td>
                    <td className="tabular">{formatNumber(c.cashAmount)}</td>
                    <td className="tabular">{formatNumber(c.foodAmount)}</td>
                    <td className="tabular">{formatNumber(c.ironAmount)}</td>
                    <td className="tabular">{formatNumber(c.oilAmount)}</td>
                    <td className="tabular">{formatNumber(c.bullionAmount)}</td>
                    <td className="tabular">{formatNumber(c.recipientsCount)}</td>
                    <td>{c.adminEmail}</td>
                    <td className="tabular">{formatUtcDateTime(c.createdAtUtc)}</td>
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
