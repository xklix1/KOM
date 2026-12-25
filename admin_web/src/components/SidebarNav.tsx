import type { ReactNode } from 'react';
import {
  Activity,
  Ban,
  Coins,
  CreditCard,
  FileText,
  Gift,
  Languages,
  LogOut,
  Mail,
  Package,
  RefreshCw,
  Server,
  Settings,
  ShieldCheck,
  Users,
  Wrench,
} from 'lucide-react';
import type { AdminStrings } from '../lib/i18n';
import type { AdminIdentity, AdminTab, Locale } from '../types/admin';

interface SidebarNavProps {
  locale: Locale;
  strings: AdminStrings;
  identity: AdminIdentity;
  activeTab: AdminTab;
  isMaintenance: boolean;
  onSelectTab: (tab: AdminTab) => void;
  onToggleLocale: () => void;
  onRefresh: () => void;
  onSignOut: () => void;
}

export function SidebarNav({
  locale,
  strings,
  identity,
  activeTab,
  isMaintenance,
  onSelectTab,
  onToggleLocale,
  onRefresh,
  onSignOut,
}: SidebarNavProps) {
  const isArabic = locale === 'ar';

  const navItems: Array<{ tab: AdminTab; icon: ReactNode }> = [
    { tab: 'overview', icon: <Activity size={18} /> },
    { tab: 'server', icon: <Server size={18} /> },
    { tab: 'players', icon: <Users size={18} /> },
    { tab: 'payments', icon: <CreditCard size={18} /> },
    { tab: 'bundles', icon: <Package size={18} /> },
    { tab: 'referrals', icon: <Gift size={18} /> },
    { tab: 'broadcast', icon: <Mail size={18} /> },
    { tab: 'maintenance', icon: <Settings size={18} /> },
    { tab: 'sanctions', icon: <Ban size={18} /> },
    { tab: 'compensations', icon: <Coins size={18} /> },
    { tab: 'audit', icon: <FileText size={18} /> },
  ];

  return (
    <aside className="sidebar">
      <div className="sidebar-brand">
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: 8,
            marginBottom: 4,
          }}
        >
          <ShieldCheck size={20} color="var(--gold-bright)" />
          <h1>{strings.brandTitle}</h1>
        </div>
        <p>{strings.brandSubtitle}</p>
        <div style={{ marginTop: 12 }}>
          <span
            className={`badge ${isMaintenance ? 'badge-warning' : 'badge-success'}`}
            data-testid="sidebar-maintenance-badge"
          >
            <Wrench size={13} />
            {isMaintenance
              ? strings.maintenanceActiveBadge
              : strings.serverOnlineBadge}
          </span>
        </div>
      </div>

      <nav className="nav-list" aria-label="Admin sections">
        {navItems.map((item) => (
          <button
            key={item.tab}
            type="button"
            className={`nav-btn ${activeTab === item.tab ? 'active' : ''}`}
            onClick={() => onSelectTab(item.tab)}
            data-testid={`nav-tab-${item.tab}`}
          >
            {item.icon}
            <span>{strings.tabs[item.tab]}</span>
          </button>
        ))}
      </nav>

      <div className="sidebar-footer">
        <div className="chip" style={{ justifyContent: 'space-between' }}>
          <span
            style={{
              overflow: 'hidden',
              textOverflow: 'ellipsis',
              whiteSpace: 'nowrap',
            }}
          >
            {identity.email ?? '-'}
          </span>
          <span className="badge badge-gold">{identity.role ?? '-'}</span>
        </div>

        <button
          type="button"
          className="btn btn-secondary btn-sm"
          onClick={onRefresh}
          data-testid="sidebar-refresh-btn"
        >
          <RefreshCw size={15} />
          {strings.refreshButton}
        </button>

        <button
          type="button"
          className="btn btn-secondary btn-sm"
          onClick={onToggleLocale}
          data-testid="sidebar-locale-toggle"
        >
          <Languages size={15} />
          {isArabic ? 'English (LTR)' : 'العربية (RTL)'}
        </button>

        <button
          type="button"
          className="btn btn-danger btn-sm"
          onClick={onSignOut}
          data-testid="sidebar-signout-btn"
        >
          <LogOut size={15} />
          {strings.signOutButton}
        </button>
      </div>
    </aside>
  );
}
