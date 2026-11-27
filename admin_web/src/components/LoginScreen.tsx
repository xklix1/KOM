import { useState, type FormEvent } from 'react';
import { AlertTriangle, Languages, Lock, ShieldCheck } from 'lucide-react';
import type { AdminStrings } from '../lib/i18n';
import type { Locale } from '../types/admin';

interface LoginScreenProps {
  locale: Locale;
  strings: AdminStrings;
  isConfigured: boolean;
  authenticatedNonAdmin: boolean;
  nonAdminEmail: string | null;
  loading: boolean;
  error: string | null;
  onSignIn: (email: string, password: string) => Promise<void>;
  onSignOut: () => Promise<void>;
  onToggleLocale: () => void;
}

export function LoginScreen({
  locale,
  strings,
  isConfigured,
  authenticatedNonAdmin,
  nonAdminEmail,
  loading,
  error,
  onSignIn,
  onSignOut,
  onToggleLocale,
}: LoginScreenProps) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const isArabic = locale === 'ar';

  const handleSubmit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!email.trim() || !password) {
      return;
    }
    await onSignIn(email.trim(), password);
  };

  return (
    <div className="login-shell">
      <div className="card elevated gold-accent login-card">
        <div className="card-header">
          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <ShieldCheck size={24} color="var(--gold-bright)" />
            <div>
              <h1 style={{ margin: 0, fontSize: 20 }}>{strings.loginTitle}</h1>
              <p className="topbar-subtitle">{strings.loginSubtitle}</p>
            </div>
          </div>
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={onToggleLocale}
            data-testid="login-locale-toggle"
          >
            <Languages size={16} />
            {isArabic ? 'EN' : 'AR'}
          </button>
        </div>

        {!isConfigured && (
          <div className="alert alert-warning" style={{ marginBottom: 16 }}>
            <AlertTriangle size={18} />
            <div>
              <div>{strings.envMissingTitle}</div>
              <small style={{ color: 'var(--text-secondary)' }}>
                {strings.envMissingBody}
              </small>
            </div>
          </div>
        )}

        {error && (
          <div
            className="alert alert-danger"
            role="alert"
            style={{ marginBottom: 16 }}
          >
            <AlertTriangle size={18} />
            <span>{error}</span>
          </div>
        )}

        {authenticatedNonAdmin ? (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
            <div className="alert alert-danger" role="alert">
              <Lock size={18} />
              <div>
                <div>{strings.notAdminTitle}</div>
                <small style={{ color: 'var(--text-secondary)' }}>
                  {strings.notAdminBody}
                  {nonAdminEmail ? ` (${nonAdminEmail})` : ''}
                </small>
              </div>
            </div>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => {
                setEmail('');
                setPassword('');
                void onSignOut();
              }}
            >
              {strings.signOutButton}
            </button>
          </div>
        ) : (
          <form
            onSubmit={(e) => void handleSubmit(e)}
            style={{ display: 'flex', flexDirection: 'column', gap: 16 }}
          >
            <div className="field">
              <label htmlFor="admin-login-email">{strings.emailLabel}</label>
              <input
                id="admin-login-email"
                type="email"
                dir="ltr"
                className="input"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="admin@yourdomain.com"
                disabled={!isConfigured || loading}
                required
              />
            </div>

            <div className="field">
              <label htmlFor="admin-login-password">
                {strings.passwordLabel}
              </label>
              <input
                id="admin-login-password"
                type="password"
                dir="ltr"
                className="input"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                disabled={!isConfigured || loading}
                required
              />
            </div>

            <button
              type="submit"
              className="btn btn-primary"
              disabled={!isConfigured || loading}
              data-testid="login-submit-btn"
            >
              <ShieldCheck size={18} />
              {loading ? strings.signingInButton : strings.signInButton}
            </button>
          </form>
        )}
      </div>
    </div>
  );
}
