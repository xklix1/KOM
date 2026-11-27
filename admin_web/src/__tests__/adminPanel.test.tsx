import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it } from 'vitest';
import { App } from '../App';
import type { AdminApi } from '../services/adminApi';
import type {
  AdminIdentity,
  AuditLogRecord,
  BankSettingsData,
  ChatReportRecord,
  CompensationRecord,
  DashboardSummary,
  IssueSanctionInput,
  PlayerSearchResult,
  ProfanityTerm,
  SanctionRecord,
  SanctionType,
  SendCompensationInput,
  SystemSettingsData,
} from '../types/admin';

function createDeferred<T>() {
  let resolve!: (value: T) => void;
  let reject!: (reason?: unknown) => void;
  const promise = new Promise<T>((res, rej) => {
    resolve = res;
    reject = rej;
  });
  return { promise, resolve, reject };
}

class FakeAdminApi implements AdminApi {
  readonly isConfigured = true;
  signedInIdentity: AdminIdentity = {
    isAdmin: false,
    userId: null,
    email: null,
    role: null,
  };

  systemSettings: SystemSettingsData = {
    isMaintenance: false,
    maintenanceMessage: '',
    maintenanceEndsAtUtc: null,
    whitelistedDevices: ['dev-admin-01'],
    androidMinVersion: '1.0.0',
    androidLatestVersion: '1.2.0',
    androidStoreUrl: '',
    iosMinVersion: '1.0.0',
    iosLatestVersion: '1.2.0',
    iosStoreUrl: '',
    activeConfigVersion: '1.0.0',
    updatedAtUtc: '2026-11-22T18:00:00Z',
  };

  bankSettings: BankSettingsData = {
    isEnabled: true,
    minAccountAgeHours: 24,
    minHqLevel: 3,
    minTransferAmount: 500,
    maxSingleTransferAmount: 500000,
    taxBps: 800,
    dailySendCap: 1000000,
    dailyReceiveCap: 1000000,
    dailyTransferCountLimit: 5,
    transferCooldownSeconds: 300,
    enforceDeviceProtection: true,
    enforceIpProtection: true,
    updatedAtUtc: '2026-11-22T18:00:00Z',
  };

  terms: ProfanityTerm[] = [
    { term: 'scam', isActive: true, createdAtUtc: '2026-11-22T18:00:00Z' },
  ];

  players: PlayerSearchResult[] = [
    {
      id: '11111111-1111-4111-8111-111111111111',
      accountCode: 'KOM-11111111',
      displayName: 'شركة النسر القابضة',
      hqLevel: 7,
      cash: 250000,
      food: 120000,
      iron: 65000,
      oil: 30000,
      bullion: 45,
      powerScore: 4200,
      createdAtUtc: '2026-11-20T12:00:00Z',
      deviceIds: ['dev-target-99'],
      activeSanctionsCount: 0,
    },
  ];

  sanctions: SanctionRecord[] = [];
  reports: ChatReportRecord[] = [
    {
      id: 'rep-1',
      reporterId: 'u-rep',
      reportedUserId: '11111111-1111-4111-8111-111111111111',
      reportedName: 'شركة النسر القابضة',
      reportedAccountCode: 'KOM-11111111',
      messageId: 'msg-1',
      messageBody: 'spam_test',
      channel: 'global',
      reason: 'spam',
      details: null,
      status: 'open',
      createdAtUtc: '2026-11-22T19:00:00Z',
    },
  ];
  compensations: CompensationRecord[] = [];
  auditLogs: AuditLogRecord[] = [];

  pendingCompDeferred: ReturnType<typeof createDeferred<CompensationRecord>> | null =
    null;
  transmittedCompKeys: string[] = [];
  lastCompInput: SendCompensationInput | null = null;

  async signInWithPassword(email: string): Promise<AdminIdentity> {
    if (email === 'nonadmin@kom.game') {
      this.signedInIdentity = {
        isAdmin: false,
        userId: 'non-admin-uid',
        email,
        role: null,
      };
      return this.signedInIdentity;
    }
    this.signedInIdentity = {
      isAdmin: true,
      userId: 'admin-uid-1',
      email,
      role: 'super_admin',
    };
    return this.signedInIdentity;
  }

  async getCurrentAdminIdentity(): Promise<AdminIdentity> {
    return this.signedInIdentity;
  }

  async signOut(): Promise<void> {
    this.signedInIdentity = {
      isAdmin: false,
      userId: null,
      email: null,
      role: null,
    };
  }

  async fetchDashboardSummary(): Promise<DashboardSummary> {
    return {
      serverNowUtc: '2026-11-22T20:00:00Z',
      totalPlayers: 128,
      activeSanctions: this.sanctions.filter((s) => s.isActive).length,
      openChatReports: this.reports.filter((r) => r.status === 'open').length,
      transfers24hCount: 34,
      taxBurned24h: 18400,
      compensationsCount: this.compensations.length,
      systemSettings: { ...this.systemSettings },
      bankSettings: { ...this.bankSettings },
      recentAuditLogs: this.auditLogs.slice(0, 8),
    };
  }

  async updateSystemSettings(
    input: SystemSettingsData,
  ): Promise<SystemSettingsData> {
    this.systemSettings = { ...input, updatedAtUtc: '2026-11-22T20:01:00Z' };
    this.auditLogs.unshift({
      id: `audit-${this.auditLogs.length + 1}`,
      adminUserId: 'admin-uid-1',
      adminEmail: this.signedInIdentity.email ?? 'admin@kom.game',
      action: 'update_system_settings',
      targetType: 'system_settings',
      targetId: '1',
      payload: { is_maintenance: input.isMaintenance },
      createdAtUtc: '2026-11-22T20:01:00Z',
    });
    return this.systemSettings;
  }

  async updateBankSettings(input: BankSettingsData): Promise<BankSettingsData> {
    this.bankSettings = { ...input, updatedAtUtc: '2026-11-22T20:02:00Z' };
    this.auditLogs.unshift({
      id: `audit-${this.auditLogs.length + 1}`,
      adminUserId: 'admin-uid-1',
      adminEmail: this.signedInIdentity.email ?? 'admin@kom.game',
      action: 'update_bank_settings',
      targetType: 'bank_transfer_settings',
      targetId: '1',
      payload: { tax_bps: input.taxBps },
      createdAtUtc: '2026-11-22T20:02:00Z',
    });
    return this.bankSettings;
  }

  async listProfanityTerms(): Promise<ProfanityTerm[]> {
    return [...this.terms];
  }

  async upsertProfanityTerm(
    term: string,
    isActive: boolean,
  ): Promise<ProfanityTerm> {
    const clean = term.trim().toLowerCase();
    const existing = this.terms.find((t) => t.term === clean);
    if (existing) {
      existing.isActive = isActive;
      return existing;
    }
    const created: ProfanityTerm = {
      term: clean,
      isActive,
      createdAtUtc: '2026-11-22T20:03:00Z',
    };
    this.terms.unshift(created);
    return created;
  }

  async searchPlayers(query: string): Promise<PlayerSearchResult[]> {
    const clean = query.trim().toLowerCase();
    return this.players.filter(
      (p) =>
        !clean ||
        p.accountCode.toLowerCase().includes(clean) ||
        p.displayName.toLowerCase().includes(clean),
    );
  }

  async listSanctions(
    sanctionType: SanctionType | '',
    activeOnly: boolean,
  ): Promise<SanctionRecord[]> {
    return this.sanctions.filter(
      (s) =>
        (sanctionType === '' || s.sanctionType === sanctionType) &&
        (!activeOnly || s.isActive),
    );
  }

  async issueSanction(input: IssueSanctionInput): Promise<SanctionRecord> {
    const record: SanctionRecord = {
      id: `sanction-${this.sanctions.length + 1}`,
      userId: input.userId,
      deviceId: input.deviceId,
      playerName: 'شركة النسر القابضة',
      accountCode: 'KOM-11111111',
      sanctionType: input.sanctionType,
      reason: input.reason,
      isActive: true,
      expiresAtUtc:
        input.durationHours === null ? null : '2026-11-23T20:00:00Z',
      revokedAtUtc: null,
      revokeNote: null,
      createdAtUtc: '2026-11-22T20:04:00Z',
    };
    this.sanctions.unshift(record);
    return record;
  }

  async revokeSanction(sanctionId: string): Promise<void> {
    const target = this.sanctions.find((s) => s.id === sanctionId);
    if (target) {
      target.isActive = false;
      target.revokedAtUtc = '2026-11-22T20:05:00Z';
    }
  }

  async listChatReports(status: string): Promise<ChatReportRecord[]> {
    return this.reports.filter((r) => !status || r.status === status);
  }

  async resolveChatReport(
    reportId: string,
    status: 'resolved' | 'dismissed',
  ): Promise<void> {
    const target = this.reports.find((r) => r.id === reportId);
    if (target) {
      target.status = status;
    }
  }

  async sendCompensation(
    input: SendCompensationInput,
  ): Promise<CompensationRecord> {
    this.transmittedCompKeys.push(input.idempotencyKey);
    this.lastCompInput = input;
    if (this.pendingCompDeferred) {
      const result = await this.pendingCompDeferred.promise;
      this.pendingCompDeferred = null;
      this.compensations.unshift(result);
      return result;
    }
    const created: CompensationRecord = {
      id: `comp-${this.compensations.length + 1}`,
      idempotencyKey: input.idempotencyKey,
      adminUserId: 'admin-uid-1',
      adminEmail: this.signedInIdentity.email ?? 'admin@kom.game',
      targetScope: input.targetScope,
      targetUserId: '11111111-1111-4111-8111-111111111111',
      targetAccountCode:
        input.targetScope === 'all_players'
          ? 'ALL_PLAYERS'
          : input.targetAccountCode,
      cashAmount: input.cashAmount,
      foodAmount: input.foodAmount,
      ironAmount: input.ironAmount,
      oilAmount: input.oilAmount,
      bullionAmount: input.bullionAmount,
      title: input.title,
      reason: input.reason,
      recipientsCount: input.targetScope === 'all_players' ? 128 : 1,
      createdAtUtc: '2026-11-22T20:06:00Z',
    };
    this.compensations.unshift(created);
    return created;
  }

  async listCompensations(): Promise<CompensationRecord[]> {
    return [...this.compensations];
  }

  async listAuditLogs(): Promise<AuditLogRecord[]> {
    return [...this.auditLogs];
  }
}

describe('KOM Web Admin Panel', () => {
  it('blocks non-admin accounts and signs in super_admin to Overview RTL + toggles EN LTR', async () => {
    const user = userEvent.setup();
    const api = new FakeAdminApi();

    render(<App api={api} />);

    expect(await screen.findByTestId('login-submit-btn')).toBeInTheDocument();
    expect(document.documentElement.dir).toBe('rtl');

    await user.type(screen.getByLabelText('البريد الإلكتروني'), 'nonadmin@kom.game');
    await user.type(screen.getByLabelText('كلمة المرور'), 'secret123');
    await user.click(screen.getByTestId('login-submit-btn'));

    expect(await screen.findByText('صلاحيات الإدارة غير مفعلة')).toBeInTheDocument();
    await user.click(screen.getByText('تسجيل الخروج'));

    await user.type(screen.getByLabelText('البريد الإلكتروني'), 'admin@kom.game');
    await user.type(screen.getByLabelText('كلمة المرور'), 'superpass');
    await user.click(screen.getByTestId('login-submit-btn'));

    expect(await screen.findByText('128')).toBeInTheDocument();
    expect(screen.getByText('18,400')).toBeInTheDocument();

    await user.click(screen.getByTestId('sidebar-locale-toggle'));
    expect(document.documentElement.dir).toBe('ltr');
    expect(screen.getByText('Total Players')).toBeInTheDocument();
  });

  it('toggles maintenance mode and updates bank settings cleanly via server RPCs', async () => {
    const user = userEvent.setup();
    const api = new FakeAdminApi();
    api.signedInIdentity = {
      isAdmin: true,
      userId: 'admin-uid-1',
      email: 'admin@kom.game',
      role: 'super_admin',
    };

    render(<App api={api} />);
    await user.click(await screen.findByTestId('nav-tab-maintenance'));

    await user.click(screen.getByTestId('maintenance-toggle'));
    await user.click(screen.getByTestId('save-system-settings-btn'));

    await waitFor(() => {
      expect(api.systemSettings.isMaintenance).toBe(true);
    });
    expect(screen.getByTestId('sidebar-maintenance-badge')).toHaveTextContent(
      'وضع الصيانة مفعل',
    );

    const taxInput = screen.getByTestId('bank-tax-bps-input');
    await user.clear(taxInput);
    await user.type(taxInput, '1000');
    await user.click(screen.getByTestId('save-bank-settings-btn'));

    await waitFor(() => {
      expect(api.bankSettings.taxBps).toBe(1000);
    });
  });

  it('searches players, issues transfer_freeze sanction, and revokes active sanction', async () => {
    const user = userEvent.setup();
    const api = new FakeAdminApi();
    api.signedInIdentity = {
      isAdmin: true,
      userId: 'admin-uid-1',
      email: 'admin@kom.game',
      role: 'super_admin',
    };

    render(<App api={api} />);
    await user.click(await screen.findByTestId('nav-tab-sanctions'));

    await user.type(screen.getByTestId('player-search-input'), 'KOM-11111111');
    await user.click(screen.getByTestId('player-search-btn'));

    const selectBtn = await screen.findByTestId('select-player-KOM-11111111');
    await user.click(selectBtn);

    await user.selectOptions(
      screen.getByTestId('sanction-type-select'),
      'transfer_freeze',
    );
    await user.type(
      screen.getByTestId('sanction-reason-input'),
      'تحقق أمني على التحويلات',
    );
    await user.click(screen.getByTestId('issue-sanction-btn'));

    await waitFor(() => {
      expect(api.sanctions.length).toBe(1);
    });
    expect(screen.getByText('تحقق أمني على التحويلات')).toBeInTheDocument();

    const revokeBtn = screen.getByTestId('revoke-sanction-sanction-1');
    await user.click(revokeBtn);

    await waitFor(() => {
      expect(api.sanctions[0].isActive).toBe(false);
    });
  });

  it('dispatches compensation atomically with UUID v4 idempotency_key and zero optimistic rows', async () => {
    const user = userEvent.setup();
    const api = new FakeAdminApi();
    api.signedInIdentity = {
      isAdmin: true,
      userId: 'admin-uid-1',
      email: 'admin@kom.game',
      role: 'super_admin',
    };

    const deferred = createDeferred<CompensationRecord>();
    api.pendingCompDeferred = deferred;

    render(<App api={api} />);
    await user.click(await screen.findByTestId('nav-tab-compensations'));

    await user.type(screen.getByTestId('comp-account-code-input'), 'KOM-11111111');
    const cashInput = screen.getByTestId('comp-cash-input');
    await user.clear(cashInput);
    await user.type(cashInput, '50000');
    const foodInput = screen.getByTestId('comp-food-input');
    await user.clear(foodInput);
    await user.type(foodInput, '12000');
    const ironInput = screen.getByTestId('comp-iron-input');
    await user.clear(ironInput);
    await user.type(ironInput, '8000');
    const oilInput = screen.getByTestId('comp-oil-input');
    await user.clear(oilInput);
    await user.type(oilInput, '4000');
    await user.type(screen.getByTestId('comp-title-input'), 'تعويض التوقف');
    await user.type(screen.getByTestId('comp-reason-input'), 'تحديث طارئ');

    await user.click(screen.getByTestId('comp-open-confirm-btn'));
    expect(screen.getByTestId('comp-confirm-modal')).toBeInTheDocument();

    await user.click(screen.getByTestId('comp-final-send-btn'));

    expect(api.transmittedCompKeys.length).toBe(1);
    expect(api.transmittedCompKeys[0]).toMatch(
      /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i,
    );
    expect(api.lastCompInput?.foodAmount).toBe(12000);
    expect(api.lastCompInput?.ironAmount).toBe(8000);
    expect(api.lastCompInput?.oilAmount).toBe(4000);
    // Zero optimistic ledger row while RPC is pending:
    expect(screen.getByTestId('comp-confirm-modal')).toBeInTheDocument();
    expect(screen.queryByRole('table')).not.toBeInTheDocument();

    deferred.resolve({
      id: 'comp-confirmed-1',
      idempotencyKey: api.transmittedCompKeys[0],
      adminUserId: 'admin-uid-1',
      adminEmail: 'admin@kom.game',
      targetScope: 'single_player',
      targetUserId: '11111111-1111-4111-8111-111111111111',
      targetAccountCode: 'KOM-11111111',
      cashAmount: 50000,
      foodAmount: 12000,
      ironAmount: 8000,
      oilAmount: 4000,
      bullionAmount: 0,
      title: 'تعويض التوقف',
      reason: 'تحديث طارئ',
      recipientsCount: 1,
      createdAtUtc: '2026-11-22T20:06:00Z',
    });

    await waitFor(() => {
      expect(screen.queryByTestId('comp-confirm-modal')).not.toBeInTheDocument();
    });
    expect(screen.getByRole('table')).toBeInTheDocument();
    expect(screen.getByText('50,000')).toBeInTheDocument();
    expect(screen.getByText('12,000')).toBeInTheDocument();
    expect(screen.getByText('8,000')).toBeInTheDocument();
    expect(screen.getByText('4,000')).toBeInTheDocument();
  });
});
