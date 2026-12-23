import { useEffect, useState, type FormEvent } from 'react';
import {
  Landmark,
  Plus,
  Save,
  Shield,
  SlidersHorizontal,
  Trash2,
  Wrench,
} from 'lucide-react';
import {
  fromDatetimeLocalUtcValue,
  toDatetimeLocalUtcValue,
} from '../lib/format';
import type {
  BankSettingsData,
  Locale,
  ProfanityTerm,
  SystemSettingsData,
} from '../types/admin';

interface MaintenanceSettingsSectionProps {
  locale: Locale;
  systemSettings: SystemSettingsData;
  bankSettings: BankSettingsData;
  profanityTerms: ProfanityTerm[];
  canEditSettings: boolean;
  canModerate: boolean;
  isSavingSystem: boolean;
  isSavingBank: boolean;
  onSaveSystemSettings: (next: SystemSettingsData) => Promise<void>;
  onSaveBankSettings: (next: BankSettingsData) => Promise<void>;
  onUpsertProfanityTerm: (term: string, isActive: boolean) => Promise<void>;
}

export function MaintenanceSettingsSection({
  locale,
  systemSettings,
  bankSettings,
  profanityTerms,
  canEditSettings,
  canModerate,
  isSavingSystem,
  isSavingBank,
  onSaveSystemSettings,
  onSaveBankSettings,
  onUpsertProfanityTerm,
}: MaintenanceSettingsSectionProps) {
  const isArabic = locale === 'ar';

  const [sysDraft, setSysDraft] = useState<SystemSettingsData>(systemSettings);
  const [endsAtInput, setEndsAtInput] = useState<string>(
    toDatetimeLocalUtcValue(systemSettings.maintenanceEndsAtUtc),
  );
  const [whitelistDeviceInput, setWhitelistDeviceInput] = useState('');

  const [bankDraft, setBankDraft] = useState<BankSettingsData>(bankSettings);
  const [newTermInput, setNewTermInput] = useState('');

  useEffect(() => {
    setSysDraft(systemSettings);
    setEndsAtInput(toDatetimeLocalUtcValue(systemSettings.maintenanceEndsAtUtc));
  }, [systemSettings]);

  useEffect(() => {
    setBankDraft(bankSettings);
  }, [bankSettings]);

  const setRelativeMaintenanceEnd = (minutesToAdd: number) => {
    const target = new Date(Date.now() + minutesToAdd * 60 * 1000).toISOString();
    setEndsAtInput(toDatetimeLocalUtcValue(target));
  };

  const addWhitelistDevice = () => {
    const clean = whitelistDeviceInput.trim();
    if (!clean) {
      return;
    }
    if (!sysDraft.whitelistedDevices.includes(clean)) {
      setSysDraft({
        ...sysDraft,
        whitelistedDevices: [...sysDraft.whitelistedDevices, clean],
      });
    }
    setWhitelistDeviceInput('');
  };

  const removeWhitelistDevice = (deviceId: string) => {
    setSysDraft({
      ...sysDraft,
      whitelistedDevices: sysDraft.whitelistedDevices.filter(
        (d) => d !== deviceId,
      ),
    });
  };

  const handleSaveSystem = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    await onSaveSystemSettings({
      ...sysDraft,
      maintenanceEndsAtUtc: fromDatetimeLocalUtcValue(endsAtInput),
    });
  };

  const handleSaveBank = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    await onSaveBankSettings(bankDraft);
  };

  const handleAddTerm = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    const clean = newTermInput.trim();
    if (!clean) {
      return;
    }
    await onUpsertProfanityTerm(clean, true);
    setNewTermInput('');
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 24 }}>
      <form
        className="card gold-accent"
        onSubmit={(e) => void handleSaveSystem(e)}
      >
        <div className="card-header">
          <h2 className="card-title">
            <Wrench size={18} color="var(--gold-bright)" />
            <span>
              {isArabic
                ? 'وضع الصيانة وإصدارات التطبيق'
                : 'Maintenance Mode & Client Versions'}
            </span>
          </h2>
          {!canEditSettings && (
            <span className="badge badge-warning">
              {isArabic ? 'للقراءة فقط (super_admin للتعديل)' : 'Read-only (super_admin required)'}
            </span>
          )}
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <label className="toggle-row">
            <div>
              <div style={{ fontWeight: 700 }}>
                {isArabic
                  ? 'تفعيل وضع الصيانة الفوري (يطرد اللاعبين غير المستثنين)'
                  : 'Enable Live Maintenance Mode (Kicks non-whitelisted clients)'}
              </div>
              <small style={{ color: 'var(--text-secondary)' }}>
                {isArabic
                  ? 'يُبث التغيير لحظياً عبر Supabase Realtime بمجرد الحفظ.'
                  : 'Broadcast instantly via Supabase Realtime upon server save.'}
              </small>
            </div>
            <input
              type="checkbox"
              checked={sysDraft.isMaintenance}
              disabled={!canEditSettings || isSavingSystem}
              onChange={(e) =>
                setSysDraft({ ...sysDraft, isMaintenance: e.target.checked })
              }
              data-testid="maintenance-toggle"
              style={{ width: 22, height: 22, accentColor: 'var(--gold-primary)' }}
            />
          </label>

          <div className="form-grid">
            <div className="field">
              <label htmlFor="sys-maint-msg">
                {isArabic ? 'رسالة الصيانة' : 'Maintenance Message'}
              </label>
              <input
                id="sys-maint-msg"
                className="input"
                value={sysDraft.maintenanceMessage}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) =>
                  setSysDraft({
                    ...sysDraft,
                    maintenanceMessage: e.target.value,
                  })
                }
                placeholder={
                  isArabic
                    ? 'جارٍ إجراء صيانة مجدولة وتحسين الأداء...'
                    : 'Scheduled maintenance in progress...'
                }
              />
            </div>

            <div className="field">
              <label htmlFor="sys-maint-ends">
                {isArabic ? 'موعد الانتهاء (UTC)' : 'Maintenance Ends (UTC)'}
              </label>
              <input
                id="sys-maint-ends"
                type="datetime-local"
                dir="ltr"
                className="input tabular"
                value={endsAtInput}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) => setEndsAtInput(e.target.value)}
              />
              <div className="chip-list" style={{ marginTop: 4 }}>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  disabled={!canEditSettings || isSavingSystem}
                  onClick={() => setRelativeMaintenanceEnd(30)}
                >
                  +30m
                </button>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  disabled={!canEditSettings || isSavingSystem}
                  onClick={() => setRelativeMaintenanceEnd(60)}
                >
                  +1h
                </button>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  disabled={!canEditSettings || isSavingSystem}
                  onClick={() => setRelativeMaintenanceEnd(120)}
                >
                  +2h
                </button>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  disabled={!canEditSettings || isSavingSystem}
                  onClick={() => setEndsAtInput('')}
                >
                  {isArabic ? 'مسح' : 'Clear'}
                </button>
              </div>
            </div>
          </div>

          <div className="field">
            <label htmlFor="sys-whitelist-input">
              {isArabic
                ? 'القائمة البيضاء للأجهزة وقت الصيانة (whitelisted_devices)'
                : 'Whitelisted Admin Device IDs'}
            </label>
            <div style={{ display: 'flex', gap: 8 }}>
              <input
                id="sys-whitelist-input"
                dir="ltr"
                className="input tabular"
                value={whitelistDeviceInput}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) => setWhitelistDeviceInput(e.target.value)}
                placeholder="device-uuid..."
              />
              <button
                type="button"
                className="btn btn-secondary"
                disabled={!canEditSettings || isSavingSystem}
                onClick={addWhitelistDevice}
              >
                <Plus size={16} />
                {isArabic ? 'إضافة' : 'Add'}
              </button>
            </div>
            {sysDraft.whitelistedDevices.length > 0 && (
              <div className="chip-list" style={{ marginTop: 8 }}>
                {sysDraft.whitelistedDevices.map((dev) => (
                  <span key={dev} className="chip tabular">
                    <span>{dev}</span>
                    {canEditSettings && (
                      <button
                        type="button"
                        onClick={() => removeWhitelistDevice(dev)}
                        aria-label={`Remove ${dev}`}
                        style={{
                          background: 'transparent',
                          border: 'none',
                          color: 'var(--status-danger)',
                          cursor: 'pointer',
                        }}
                      >
                        <Trash2 size={14} />
                      </button>
                    )}
                  </span>
                ))}
              </div>
            )}
          </div>

          <div className="form-grid">
            <div className="field">
              <label htmlFor="sys-and-min">Android Min Version</label>
              <input
                id="sys-and-min"
                dir="ltr"
                className="input tabular"
                value={sysDraft.androidMinVersion}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) =>
                  setSysDraft({ ...sysDraft, androidMinVersion: e.target.value })
                }
              />
            </div>
            <div className="field">
              <label htmlFor="sys-and-latest">Android Latest Version</label>
              <input
                id="sys-and-latest"
                dir="ltr"
                className="input tabular"
                value={sysDraft.androidLatestVersion}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) =>
                  setSysDraft({
                    ...sysDraft,
                    androidLatestVersion: e.target.value,
                  })
                }
              />
            </div>
            <div className="field">
              <label htmlFor="sys-ios-min">iOS Min Version</label>
              <input
                id="sys-ios-min"
                dir="ltr"
                className="input tabular"
                value={sysDraft.iosMinVersion}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) =>
                  setSysDraft({ ...sysDraft, iosMinVersion: e.target.value })
                }
              />
            </div>
            <div className="field">
              <label htmlFor="sys-ios-latest">iOS Latest Version</label>
              <input
                id="sys-ios-latest"
                dir="ltr"
                className="input tabular"
                value={sysDraft.iosLatestVersion}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) =>
                  setSysDraft({ ...sysDraft, iosLatestVersion: e.target.value })
                }
              />
            </div>
            <div className="field">
              <label htmlFor="sys-and-url">
                {isArabic
                  ? 'رابط تحديث أندرويد (قناة تليجرام أو المتجر)'
                  : 'Android Update URL (Telegram / Store)'}
              </label>
              <input
                id="sys-and-url"
                dir="ltr"
                type="url"
                placeholder="https://t.me/your_channel"
                className="input"
                value={sysDraft.androidStoreUrl}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) =>
                  setSysDraft({ ...sysDraft, androidStoreUrl: e.target.value })
                }
              />
            </div>
            <div className="field">
              <label htmlFor="sys-ios-url">
                {isArabic
                  ? 'رابط تحديث آيفون (قناة تليجرام أو المتجر)'
                  : 'iOS Update URL (Telegram / Store)'}
              </label>
              <input
                id="sys-ios-url"
                dir="ltr"
                type="url"
                placeholder="https://t.me/your_channel"
                className="input"
                value={sysDraft.iosStoreUrl}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) =>
                  setSysDraft({ ...sysDraft, iosStoreUrl: e.target.value })
                }
              />
            </div>
            <div className="field">
              <label htmlFor="sys-config-ver">
                {isArabic
                  ? 'إصدار الإعدادات الحية (active_config_version)'
                  : 'Active Config Version'}
              </label>
              <input
                id="sys-config-ver"
                dir="ltr"
                className="input tabular"
                value={sysDraft.activeConfigVersion}
                disabled={!canEditSettings || isSavingSystem}
                onChange={(e) =>
                  setSysDraft({
                    ...sysDraft,
                    activeConfigVersion: e.target.value,
                  })
                }
              />
            </div>
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
            <button
              type="submit"
              className="btn btn-primary"
              disabled={!canEditSettings || isSavingSystem}
              data-testid="save-system-settings-btn"
            >
              <Save size={18} />
              {isSavingSystem
                ? isArabic
                  ? 'جارٍ الحفظ...'
                  : 'Saving...'
                : isArabic
                  ? 'حفظ إعدادات النظام والصيانة'
                  : 'Save System & Maintenance'}
            </button>
          </div>
        </div>
      </form>

      <form className="card" onSubmit={(e) => void handleSaveBank(e)}>
        <div className="card-header">
          <h2 className="card-title">
            <Landmark size={18} color="var(--neon-tech-accent)" />
            <span>
              {isArabic
                ? 'ضوابط البنك والتحويلات الحية'
                : 'Live Bank Transfer Controls'}
            </span>
          </h2>
          <span className="badge badge-gold tabular">
            <SlidersHorizontal size={13} />
            {isArabic ? 'ضريبة الحرق:' : 'Burn Tax:'}{' '}
            {(bankDraft.taxBps / 100).toFixed(1)}%
          </span>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <label className="toggle-row">
            <span>
              {isArabic ? 'تفعيل التحويلات البنكية' : 'Enable P2P Bank Transfers'}
            </span>
            <input
              type="checkbox"
              checked={bankDraft.isEnabled}
              disabled={!canEditSettings || isSavingBank}
              onChange={(e) =>
                setBankDraft({ ...bankDraft, isEnabled: e.target.checked })
              }
              style={{ width: 20, height: 20 }}
            />
          </label>

          <div className="form-grid">
            <div className="field">
              <label htmlFor="bank-age">
                {isArabic ? 'الحد الأدنى لعمر الحساب (ساعة)' : 'Min Account Age (hours)'}
              </label>
              <input
                id="bank-age"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={bankDraft.minAccountAgeHours}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    minAccountAgeHours: Number(e.target.value) || 0,
                  })
                }
              />
            </div>

            <div className="field">
              <label htmlFor="bank-hq">
                {isArabic ? 'الحد الأدنى لمستوى الشركة الأم' : 'Min Parent HQ Level'}
              </label>
              <input
                id="bank-hq"
                type="number"
                min={1}
                max={30}
                dir="ltr"
                className="input tabular"
                value={bankDraft.minHqLevel}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    minHqLevel: Number(e.target.value) || 1,
                  })
                }
              />
            </div>

            <div className="field">
              <label htmlFor="bank-tax-bps">
                {isArabic ? 'نسبة ضريبة الحرق (نقطة أساس)' : 'Burn Tax (bps)'}
              </label>
              <input
                id="bank-tax-bps"
                type="number"
                min={0}
                max={5000}
                dir="ltr"
                className="input tabular"
                value={bankDraft.taxBps}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    taxBps: Number(e.target.value) || 0,
                  })
                }
                data-testid="bank-tax-bps-input"
              />
            </div>

            <div className="field">
              <label htmlFor="bank-min-amount">
                {isArabic ? 'أدنى مبلغ للتحويل' : 'Min Transfer Amount'}
              </label>
              <input
                id="bank-min-amount"
                type="number"
                min={1}
                dir="ltr"
                className="input tabular"
                value={bankDraft.minTransferAmount}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    minTransferAmount: Number(e.target.value) || 1,
                  })
                }
              />
            </div>

            <div className="field">
              <label htmlFor="bank-max-amount">
                {isArabic ? 'أقصى مبلغ للعملية الواحدة' : 'Max Single Transfer'}
              </label>
              <input
                id="bank-max-amount"
                type="number"
                min={1}
                dir="ltr"
                className="input tabular"
                value={bankDraft.maxSingleTransferAmount}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    maxSingleTransferAmount: Number(e.target.value) || 1,
                  })
                }
              />
            </div>

            <div className="field">
              <label htmlFor="bank-daily-send">
                {isArabic ? 'سقف الإرسال اليومي' : 'Daily Send Cap'}
              </label>
              <input
                id="bank-daily-send"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={bankDraft.dailySendCap}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    dailySendCap: Number(e.target.value) || 0,
                  })
                }
              />
            </div>

            <div className="field">
              <label htmlFor="bank-daily-receive">
                {isArabic ? 'سقف الاستلام اليومي' : 'Daily Receive Cap'}
              </label>
              <input
                id="bank-daily-receive"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={bankDraft.dailyReceiveCap}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    dailyReceiveCap: Number(e.target.value) || 0,
                  })
                }
              />
            </div>

            <div className="field">
              <label htmlFor="bank-daily-count">
                {isArabic ? 'عدد العمليات اليومي' : 'Daily Transfer Count'}
              </label>
              <input
                id="bank-daily-count"
                type="number"
                min={1}
                dir="ltr"
                className="input tabular"
                value={bankDraft.dailyTransferCountLimit}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    dailyTransferCountLimit: Number(e.target.value) || 1,
                  })
                }
              />
            </div>

            <div className="field">
              <label htmlFor="bank-cooldown">
                {isArabic ? 'فترة التهدئة (ثانية)' : 'Cooldown (seconds)'}
              </label>
              <input
                id="bank-cooldown"
                type="number"
                min={0}
                dir="ltr"
                className="input tabular"
                value={bankDraft.transferCooldownSeconds}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    transferCooldownSeconds: Number(e.target.value) || 0,
                  })
                }
              />
            </div>
          </div>

          <div className="form-grid">
            <label className="toggle-row">
              <span>
                {isArabic
                  ? 'منع التحويل على نفس الجهاز'
                  : 'Block Same-Device Transfers'}
              </span>
              <input
                type="checkbox"
                checked={bankDraft.enforceDeviceProtection}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    enforceDeviceProtection: e.target.checked,
                  })
                }
                style={{ width: 20, height: 20 }}
              />
            </label>

            <label className="toggle-row">
              <span>
                {isArabic
                  ? 'منع التحويل على نفس الشبكة (IP)'
                  : 'Block Same-Network (IP) Transfers'}
              </span>
              <input
                type="checkbox"
                checked={bankDraft.enforceIpProtection}
                disabled={!canEditSettings || isSavingBank}
                onChange={(e) =>
                  setBankDraft({
                    ...bankDraft,
                    enforceIpProtection: e.target.checked,
                  })
                }
                style={{ width: 20, height: 20 }}
              />
            </label>
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
            <button
              type="submit"
              className="btn btn-primary"
              disabled={!canEditSettings || isSavingBank}
              data-testid="save-bank-settings-btn"
            >
              <Save size={18} />
              {isSavingBank
                ? isArabic
                  ? 'جارٍ الحفظ...'
                  : 'Saving...'
                : isArabic
                  ? 'حفظ إعدادات البنك'
                  : 'Save Bank Settings'}
            </button>
          </div>
        </div>
      </form>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <Shield size={18} color="var(--gold-bright)" />
            <span>
              {isArabic
                ? 'فلتر الكلمات الممنوعة في الدردشة'
                : 'Chat Profanity Filter Terms'}
            </span>
          </h2>
        </div>

        <form
          onSubmit={(e) => void handleAddTerm(e)}
          style={{ display: 'flex', gap: 8, marginBottom: 16 }}
        >
          <input
            className="input"
            value={newTermInput}
            disabled={!canModerate}
            onChange={(e) => setNewTermInput(e.target.value)}
            placeholder={
              isArabic ? 'أضف كلمة ممنوعة جديدة...' : 'Add blocked chat term...'
            }
          />
          <button
            type="submit"
            className="btn btn-secondary"
            disabled={!canModerate}
          >
            <Plus size={16} />
            {isArabic ? 'إضافة' : 'Add'}
          </button>
        </form>

        <div className="chip-list">
          {profanityTerms.map((item) => (
            <div key={item.term} className="chip">
              <span
                style={{
                  textDecoration: item.isActive ? 'none' : 'line-through',
                  color: item.isActive
                    ? 'var(--text-primary)'
                    : 'var(--text-secondary)',
                }}
              >
                {item.term}
              </span>
              {canModerate && (
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  style={{ minHeight: 32, padding: '0 8px' }}
                  onClick={() => void onUpsertProfanityTerm(item.term, !item.isActive)}
                >
                  {item.isActive
                    ? isArabic
                      ? 'تعطيل'
                      : 'Disable'
                    : isArabic
                      ? 'تفعيل'
                      : 'Enable'}
                </button>
              )}
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
