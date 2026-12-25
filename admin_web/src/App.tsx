import { useCallback, useEffect, useState } from 'react';
import { AlertTriangle, CheckCircle2 } from 'lucide-react';
import { AuditLogsSection } from './components/AuditLogsSection';
import { CompensationsSection } from './components/CompensationsSection';
import { LoginScreen } from './components/LoginScreen';
import { MaintenanceSettingsSection } from './components/MaintenanceSettingsSection';
import { OverviewSection } from './components/OverviewSection';
import { SanctionsSection } from './components/SanctionsSection';
import { BroadcastMailSection } from './components/BroadcastMailSection';
import { PlayersControlSection } from './components/PlayersControlSection';
import { ServerHealthSection } from './components/ServerHealthSection';
import { SidebarNav } from './components/SidebarNav';
import { StoreBundlesSection } from './components/StoreBundlesSection';
import { TesterReferralsSection } from './components/TesterReferralsSection';
import { TopupsPaymentsSection } from './components/TopupsPaymentsSection';
import { getStrings } from './lib/i18n';
import { supabaseClient } from './lib/supabase';
import { SupabaseAdminApi, type AdminApi } from './services/adminApi';
import type {
  AdminIdentity,
  AdminTab,
  AuditLogRecord,
  BankSettingsData,
  ChatReportRecord,
  CompensationRecord,
  DashboardSummary,
  IssueSanctionInput,
  Locale,
  PlayerSearchResult,
  ProfanityTerm,
  SanctionRecord,
  SanctionType,
  SendCompensationInput,
  SystemSettingsData,
} from './types/admin';

interface AppProps {
  api?: AdminApi;
}

const DEFAULT_API = new SupabaseAdminApi(supabaseClient);

export function App({ api = DEFAULT_API }: AppProps) {
  const [locale, setLocale] = useState<Locale>('ar');
  const [identity, setIdentity] = useState<AdminIdentity>({
    isAdmin: false,
    userId: null,
    email: null,
    role: null,
  });
  const [booting, setBooting] = useState(true);
  const [authLoading, setAuthLoading] = useState(false);
  const [activeTab, setActiveTab] = useState<AdminTab>('overview');

  const [summary, setSummary] = useState<DashboardSummary | null>(null);
  const [profanityTerms, setProfanityTerms] = useState<ProfanityTerm[]>([]);
  const [players, setPlayers] = useState<PlayerSearchResult[]>([]);
  const [sanctions, setSanctions] = useState<SanctionRecord[]>([]);
  const [reports, setReports] = useState<ChatReportRecord[]>([]);
  const [compensations, setCompensations] = useState<CompensationRecord[]>([]);
  const [auditLogs, setAuditLogs] = useState<AuditLogRecord[]>([]);

  const [sanctionFilterType, setSanctionFilterType] = useState<
    SanctionType | ''
  >('');
  const [sanctionActiveOnly, setSanctionActiveOnly] = useState(true);

  const [isSavingSystem, setIsSavingSystem] = useState(false);
  const [isSavingBank, setIsSavingBank] = useState(false);
  const [isSearchingPlayers, setIsSearchingPlayers] = useState(false);
  const [isMutatingSanctions, setIsMutatingSanctions] = useState(false);
  const [isSendingCompensation, setIsSendingCompensation] = useState(false);

  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [feedbackMessage, setFeedbackMessage] = useState<string | null>(null);

  const strings = getStrings(locale);
  const isArabic = locale === 'ar';

  useEffect(() => {
    document.documentElement.lang = locale;
    document.documentElement.dir = locale === 'ar' ? 'rtl' : 'ltr';
  }, [locale]);

  const loadWorkspaceData = useCallback(
    async (role: AdminIdentity['role']) => {
      const [dashRes, sanctionsRes, reportsRes, compsRes, logsRes] =
        await Promise.allSettled([
          api.fetchDashboardSummary(),
          api.listSanctions(sanctionFilterType, sanctionActiveOnly),
          api.listChatReports('open'),
          api.listCompensations(),
          api.listAuditLogs(),
        ]);

      const firstError = [
        dashRes,
        sanctionsRes,
        reportsRes,
        compsRes,
        logsRes,
      ].find(
        (res): res is PromiseRejectedResult => res.status === 'rejected',
      );

      if (dashRes.status === 'fulfilled') setSummary(dashRes.value);
      if (sanctionsRes.status === 'fulfilled') setSanctions(sanctionsRes.value);
      if (reportsRes.status === 'fulfilled') setReports(reportsRes.value);
      if (compsRes.status === 'fulfilled') setCompensations(compsRes.value);
      if (logsRes.status === 'fulfilled') setAuditLogs(logsRes.value);

      let extraError: string | null = null;
      if (role === 'super_admin' || role === 'moderator') {
        try {
          const terms = await api.listProfanityTerms();
          setProfanityTerms(terms);
        } catch (err) {
          extraError =
            err instanceof Error ? err.message : 'Failed to load profanity list';
        }
      } else {
        setProfanityTerms([]);
      }

      if (firstError) {
        setErrorMessage(
          firstError.reason instanceof Error
            ? firstError.reason.message
            : String(firstError.reason),
        );
      } else if (extraError) {
        setErrorMessage(extraError);
      }
    },
    [api, sanctionActiveOnly, sanctionFilterType],
  );

  useEffect(() => {
    let active = true;
    const init = async () => {
      try {
        const who = await api.getCurrentAdminIdentity();
        if (!active) {
          return;
        }
        setIdentity(who);
        if (who.isAdmin) {
          await loadWorkspaceData(who.role);
        }
      } catch (err) {
        if (active) {
          setErrorMessage(
            err instanceof Error ? err.message : 'Failed to load admin session',
          );
        }
      } finally {
        if (active) {
          setBooting(false);
        }
      }
    };
    void init();
    return () => {
      active = false;
    };
  }, [api, loadWorkspaceData]);

  const handleSignIn = async (email: string, password: string) => {
    setAuthLoading(true);
    setErrorMessage(null);
    setFeedbackMessage(null);
    try {
      const who = await api.signInWithPassword(email, password);
      setIdentity(who);
      if (who.isAdmin) {
        await loadWorkspaceData(who.role);
      }
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Sign-in failed');
    } finally {
      setAuthLoading(false);
    }
  };

  const handleSignOut = async () => {
    await api.signOut();
    setIdentity({ isAdmin: false, userId: null, email: null, role: null });
    setSummary(null);
    setPlayers([]);
    setSanctions([]);
    setReports([]);
    setCompensations([]);
    setAuditLogs([]);
    setErrorMessage(null);
    setFeedbackMessage(null);
  };

  const handleRefresh = async () => {
    if (!identity.isAdmin) {
      return;
    }
    setErrorMessage(null);
    try {
      await loadWorkspaceData(identity.role);
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Refresh failed');
    }
  };

  const handleSaveSystemSettings = async (next: SystemSettingsData) => {
    setIsSavingSystem(true);
    setErrorMessage(null);
    setFeedbackMessage(null);
    try {
      await api.updateSystemSettings(next);
      await loadWorkspaceData(identity.role);
      setFeedbackMessage(
        isArabic
          ? 'تم حفظ إعدادات الصيانة والنظام على الخادم.'
          : 'System and maintenance settings saved on server.',
      );
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Save failed');
    } finally {
      setIsSavingSystem(false);
    }
  };

  const handleSaveBankSettings = async (next: BankSettingsData) => {
    setIsSavingBank(true);
    setErrorMessage(null);
    setFeedbackMessage(null);
    try {
      await api.updateBankSettings(next);
      await loadWorkspaceData(identity.role);
      setFeedbackMessage(
        isArabic
          ? 'تم تحديث ضوابط البنك والتحويلات على الخادم.'
          : 'Bank transfer rules updated on server.',
      );
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Save failed');
    } finally {
      setIsSavingBank(false);
    }
  };

  const handleUpsertProfanityTerm = async (term: string, isActive: boolean) => {
    setErrorMessage(null);
    setFeedbackMessage(null);
    try {
      await api.upsertProfanityTerm(term, isActive);
      const updated = await api.listProfanityTerms();
      setProfanityTerms(updated);
      setFeedbackMessage(
        isArabic
          ? 'تم تحديث قائمة الكلمات الممنوعة.'
          : 'Profanity filter updated.',
      );
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Update failed');
    }
  };

  const handleSearchPlayers = async (query: string) => {
    setIsSearchingPlayers(true);
    setErrorMessage(null);
    try {
      const found = await api.searchPlayers(query);
      setPlayers(found);
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Search failed');
    } finally {
      setIsSearchingPlayers(false);
    }
  };

  const handleFilterSanctions = async (
    nextType: SanctionType | '',
    nextActiveOnly: boolean,
  ) => {
    setSanctionFilterType(nextType);
    setSanctionActiveOnly(nextActiveOnly);
    setErrorMessage(null);
    try {
      const rows = await api.listSanctions(nextType, nextActiveOnly);
      setSanctions(rows);
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Filter failed');
    }
  };

  const handleIssueSanction = async (
    input: IssueSanctionInput,
  ): Promise<boolean> => {
    setIsMutatingSanctions(true);
    setErrorMessage(null);
    setFeedbackMessage(null);
    try {
      await api.issueSanction(input);
      await loadWorkspaceData(identity.role);
      setFeedbackMessage(
        isArabic ? 'تم تنفيذ العقوبة وتسجيلها.' : 'Sanction applied.',
      );
      return true;
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Sanction failed');
      return false;
    } finally {
      setIsMutatingSanctions(false);
    }
  };

  const handleRevokeSanction = async (
    sanctionId: string,
    note: string | null,
  ) => {
    setIsMutatingSanctions(true);
    setErrorMessage(null);
    setFeedbackMessage(null);
    try {
      await api.revokeSanction(sanctionId, note);
      await loadWorkspaceData(identity.role);
      setFeedbackMessage(
        isArabic ? 'تم رفع العقوبة عن اللاعب.' : 'Sanction revoked.',
      );
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Revoke failed');
    } finally {
      setIsMutatingSanctions(false);
    }
  };

  const handleResolveReport = async (
    reportId: string,
    status: 'resolved' | 'dismissed',
  ) => {
    setIsMutatingSanctions(true);
    setErrorMessage(null);
    setFeedbackMessage(null);
    try {
      await api.resolveChatReport(reportId, status);
      await loadWorkspaceData(identity.role);
      setFeedbackMessage(
        isArabic ? 'تم تحديث حالة البلاغ.' : 'Chat report updated.',
      );
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Update failed');
    } finally {
      setIsMutatingSanctions(false);
    }
  };

  const handleSendCompensation = async (
    input: SendCompensationInput,
  ): Promise<boolean> => {
    setIsSendingCompensation(true);
    setErrorMessage(null);
    setFeedbackMessage(null);
    try {
      const confirmed = await api.sendCompensation(input);
      setCompensations((prev) =>
        prev.some((c) => c.id === confirmed.id) ? prev : [confirmed, ...prev],
      );
      await loadWorkspaceData(identity.role);
      setFeedbackMessage(
        isArabic
          ? `تم صرف التعويض بنجاح (${confirmed.recipientsCount} مستفيد).`
          : `Compensation dispatched (${confirmed.recipientsCount} recipients).`,
      );
      return true;
    } catch (err) {
      setErrorMessage(
        err instanceof Error ? err.message : 'Compensation failed',
      );
      return false;
    } finally {
      setIsSendingCompensation(false);
    }
  };

  if (booting) {
    return (
      <div className="login-shell">
        <div className="card elevated">
          <span>{isArabic ? 'جارٍ تحميل بوابة الإدارة...' : 'Loading Admin Portal...'}</span>
        </div>
      </div>
    );
  }

  if (!identity.isAdmin) {
    return (
      <LoginScreen
        locale={locale}
        strings={strings}
        isConfigured={api.isConfigured}
        authenticatedNonAdmin={identity.userId !== null && !identity.isAdmin}
        nonAdminEmail={identity.email}
        loading={authLoading}
        error={errorMessage}
        onSignIn={handleSignIn}
        onSignOut={handleSignOut}
        onToggleLocale={() => setLocale(isArabic ? 'en' : 'ar')}
      />
    );
  }

  const canEditSettings = identity.role === 'super_admin';
  const canModerate =
    identity.role === 'super_admin' || identity.role === 'moderator';
  const canSendCompensation =
    identity.role === 'super_admin' || identity.role === 'support';

  return (
    <div className="app-shell">
      <SidebarNav
        locale={locale}
        strings={strings}
        identity={identity}
        activeTab={activeTab}
        isMaintenance={summary?.systemSettings.isMaintenance ?? false}
        onSelectTab={(tab) => {
          setErrorMessage(null);
          setFeedbackMessage(null);
          setActiveTab(tab);
        }}
        onToggleLocale={() => setLocale(isArabic ? 'en' : 'ar')}
        onRefresh={() => void handleRefresh()}
        onSignOut={() => void handleSignOut()}
      />

      <main className="main-content">
        <header className="topbar">
          <div>
            <h2 className="topbar-title">{strings.tabs[activeTab]}</h2>
            <p className="topbar-subtitle">
              {isArabic
                ? 'ملوك المال — تحكم لحظي مرتبط بـ Supabase'
                : 'Kings of Money — Live Server-Authoritative Control'}
            </p>
          </div>
          <div className="topbar-actions">
            <span className="badge badge-gold">{identity.role}</span>
          </div>
        </header>

        {errorMessage && (
          <div className="alert alert-danger" role="alert">
            <AlertTriangle size={18} />
            <span>{errorMessage}</span>
          </div>
        )}

        {feedbackMessage && (
          <div className="alert alert-success" role="status">
            <CheckCircle2 size={18} />
            <span>{feedbackMessage}</span>
          </div>
        )}

        {activeTab === 'overview' && summary && (
          <OverviewSection locale={locale} summary={summary} />
        )}

        {activeTab === 'server' && <ServerHealthSection locale={locale} />}

        {activeTab === 'players' && <PlayersControlSection locale={locale} />}

        {activeTab === 'payments' && <TopupsPaymentsSection locale={locale} />}

        {activeTab === 'bundles' && <StoreBundlesSection locale={locale} />}

        {activeTab === 'referrals' && <TesterReferralsSection locale={locale} />}

        {activeTab === 'broadcast' && <BroadcastMailSection locale={locale} />}

        {activeTab === 'maintenance' && summary && (
          <MaintenanceSettingsSection
            locale={locale}
            systemSettings={summary.systemSettings}
            bankSettings={summary.bankSettings}
            profanityTerms={profanityTerms}
            canEditSettings={canEditSettings}
            canModerate={canModerate}
            isSavingSystem={isSavingSystem}
            isSavingBank={isSavingBank}
            onSaveSystemSettings={handleSaveSystemSettings}
            onSaveBankSettings={handleSaveBankSettings}
            onUpsertProfanityTerm={handleUpsertProfanityTerm}
          />
        )}

        {activeTab === 'sanctions' && (
          <SanctionsSection
            locale={locale}
            strings={strings}
            canModerate={canModerate}
            players={players}
            sanctions={sanctions}
            reports={reports}
            isSearching={isSearchingPlayers}
            isMutating={isMutatingSanctions}
            onSearchPlayers={handleSearchPlayers}
            onFilterSanctions={handleFilterSanctions}
            onIssueSanction={handleIssueSanction}
            onRevokeSanction={handleRevokeSanction}
            onResolveReport={handleResolveReport}
          />
        )}

        {activeTab === 'compensations' && (
          <CompensationsSection
            locale={locale}
            canSendCompensation={canSendCompensation}
            compensations={compensations}
            isSending={isSendingCompensation}
            onSendCompensation={handleSendCompensation}
          />
        )}

        {activeTab === 'audit' && (
          <AuditLogsSection locale={locale} logs={auditLogs} />
        )}
      </main>
    </div>
  );
}

export default App;
