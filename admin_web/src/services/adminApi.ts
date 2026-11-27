import type { SupabaseClient } from '@supabase/supabase-js';
import type {
  AdminIdentity,
  AdminRole,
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

export interface AdminApi {
  readonly isConfigured: boolean;
  signInWithPassword(email: string, password: string): Promise<AdminIdentity>;
  getCurrentAdminIdentity(): Promise<AdminIdentity>;
  signOut(): Promise<void>;
  fetchDashboardSummary(): Promise<DashboardSummary>;
  updateSystemSettings(input: SystemSettingsData): Promise<SystemSettingsData>;
  updateBankSettings(input: BankSettingsData): Promise<BankSettingsData>;
  listProfanityTerms(): Promise<ProfanityTerm[]>;
  upsertProfanityTerm(term: string, isActive: boolean): Promise<ProfanityTerm>;
  searchPlayers(query: string): Promise<PlayerSearchResult[]>;
  listSanctions(
    sanctionType: SanctionType | '',
    activeOnly: boolean,
  ): Promise<SanctionRecord[]>;
  issueSanction(input: IssueSanctionInput): Promise<SanctionRecord>;
  revokeSanction(sanctionId: string, note: string | null): Promise<void>;
  listChatReports(status: string): Promise<ChatReportRecord[]>;
  resolveChatReport(
    reportId: string,
    status: 'resolved' | 'dismissed',
  ): Promise<void>;
  sendCompensation(input: SendCompensationInput): Promise<CompensationRecord>;
  listCompensations(): Promise<CompensationRecord[]>;
  listAuditLogs(): Promise<AuditLogRecord[]>;
}

type RawRecord = Record<string, unknown>;

function asRecord(value: unknown): RawRecord {
  if (value !== null && typeof value === 'object' && !Array.isArray(value)) {
    return value as RawRecord;
  }
  return {};
}

function asArray(value: unknown): RawRecord[] {
  if (!Array.isArray(value)) {
    return [];
  }
  return value.filter(
    (item): item is RawRecord =>
      item !== null && typeof item === 'object' && !Array.isArray(item),
  );
}

function readString(raw: RawRecord, key: string, fallback = ''): string {
  const val = raw[key];
  if (typeof val === 'string') {
    return val;
  }
  if (typeof val === 'number' || typeof val === 'boolean') {
    return String(val);
  }
  return fallback;
}

function readNullableString(raw: RawRecord, key: string): string | null {
  const val = raw[key];
  if (typeof val === 'string') {
    const trimmed = val.trim();
    return trimmed.length > 0 ? trimmed : null;
  }
  return null;
}

function readNumber(raw: RawRecord, key: string, fallback = 0): number {
  const val = raw[key];
  if (typeof val === 'number' && Number.isFinite(val)) {
    return val;
  }
  if (typeof val === 'string' && val.trim().length > 0) {
    const parsed = Number(val);
    if (Number.isFinite(parsed)) {
      return parsed;
    }
  }
  return fallback;
}

function readBoolean(raw: RawRecord, key: string, fallback = false): boolean {
  const val = raw[key];
  if (typeof val === 'boolean') {
    return val;
  }
  return fallback;
}

function readStringList(raw: RawRecord, key: string): string[] {
  const val = raw[key];
  if (!Array.isArray(val)) {
    return [];
  }
  return val
    .map((item) => (typeof item === 'string' ? item.trim() : String(item)))
    .filter((item) => item.length > 0);
}

function parseSystemSettings(rawInput: unknown): SystemSettingsData {
  const raw = asRecord(rawInput);
  return {
    isMaintenance: readBoolean(raw, 'is_maintenance', false),
    maintenanceMessage: readString(raw, 'maintenance_message', ''),
    maintenanceEndsAtUtc: readNullableString(raw, 'maintenance_ends_at'),
    whitelistedDevices: readStringList(raw, 'whitelisted_devices'),
    androidMinVersion: readString(raw, 'android_min_version', '1.0.0'),
    androidLatestVersion: readString(raw, 'android_latest_version', '1.0.0'),
    androidStoreUrl: readString(raw, 'android_store_url', ''),
    iosMinVersion: readString(raw, 'ios_min_version', '1.0.0'),
    iosLatestVersion: readString(raw, 'ios_latest_version', '1.0.0'),
    iosStoreUrl: readString(raw, 'ios_store_url', ''),
    activeConfigVersion: readString(raw, 'active_config_version', '1.0.0'),
    updatedAtUtc: readNullableString(raw, 'updated_at'),
  };
}

function parseBankSettings(rawInput: unknown): BankSettingsData {
  const raw = asRecord(rawInput);
  return {
    isEnabled: readBoolean(raw, 'is_enabled', true),
    minAccountAgeHours: readNumber(raw, 'min_account_age_hours', 24),
    minHqLevel: readNumber(raw, 'min_hq_level', 3),
    minTransferAmount: readNumber(raw, 'min_transfer_amount', 500),
    maxSingleTransferAmount: readNumber(raw, 'max_single_transfer_amount', 500000),
    taxBps: readNumber(raw, 'tax_bps', 800),
    dailySendCap: readNumber(raw, 'daily_send_cap', 1000000),
    dailyReceiveCap: readNumber(raw, 'daily_receive_cap', 1000000),
    dailyTransferCountLimit: readNumber(raw, 'daily_transfer_count_limit', 5),
    transferCooldownSeconds: readNumber(raw, 'transfer_cooldown_seconds', 300),
    enforceDeviceProtection: readBoolean(raw, 'enforce_device_protection', true),
    enforceIpProtection: readBoolean(raw, 'enforce_ip_protection', true),
    updatedAtUtc: readNullableString(raw, 'updated_at'),
  };
}

function parseAuditLog(raw: RawRecord): AuditLogRecord {
  return {
    id: readString(raw, 'id'),
    adminUserId: readString(raw, 'admin_user_id'),
    adminEmail: readString(raw, 'admin_email'),
    action: readString(raw, 'action'),
    targetType: readString(raw, 'target_type'),
    targetId: readNullableString(raw, 'target_id'),
    payload: asRecord(raw['payload']),
    createdAtUtc: readString(raw, 'created_at'),
  };
}

function parseSanction(rawInput: unknown): SanctionRecord {
  const raw = asRecord(rawInput);
  const rawType = readString(raw, 'sanction_type', 'ban');
  const sanctionType: SanctionType =
    rawType === 'device_ban' ||
    rawType === 'mute' ||
    rawType === 'transfer_freeze'
      ? rawType
      : 'ban';
  return {
    id: readString(raw, 'id'),
    userId: readNullableString(raw, 'user_id'),
    deviceId: readNullableString(raw, 'device_id'),
    playerName: readString(raw, 'player_name', 'لاعب'),
    accountCode: readNullableString(raw, 'account_code'),
    sanctionType,
    reason: readString(raw, 'reason'),
    isActive: readBoolean(raw, 'is_active', true),
    expiresAtUtc: readNullableString(raw, 'expires_at'),
    revokedAtUtc: readNullableString(raw, 'revoked_at'),
    revokeNote: readNullableString(raw, 'revoke_note'),
    createdAtUtc: readString(raw, 'created_at'),
  };
}

function parseCompensation(rawInput: unknown): CompensationRecord {
  const raw = asRecord(rawInput);
  const rawScope = readString(raw, 'target_scope', 'single_player');
  return {
    id: readString(raw, 'id'),
    idempotencyKey: readString(raw, 'idempotency_key'),
    adminUserId: readString(raw, 'admin_user_id'),
    adminEmail: readString(raw, 'admin_email'),
    targetScope: rawScope === 'all_players' ? 'all_players' : 'single_player',
    targetUserId: readNullableString(raw, 'target_user_id'),
    targetAccountCode: readNullableString(raw, 'target_account_code'),
    cashAmount: readNumber(raw, 'cash_amount', 0),
    foodAmount: readNumber(raw, 'food_amount', 0),
    ironAmount: readNumber(raw, 'iron_amount', 0),
    oilAmount: readNumber(raw, 'oil_amount', 0),
    bullionAmount: readNumber(raw, 'bullion_amount', 0),
    title: readString(raw, 'title'),
    reason: readString(raw, 'reason'),
    recipientsCount: readNumber(raw, 'recipients_count', 0),
    createdAtUtc: readString(raw, 'created_at'),
  };
}

export class SupabaseAdminApi implements AdminApi {
  constructor(private readonly client: SupabaseClient | null) {}

  get isConfigured(): boolean {
    return this.client !== null;
  }

  private requireClient(): SupabaseClient {
    if (!this.client) {
      throw new Error('Supabase client is not configured');
    }
    return this.client;
  }

  private async rpc(name: string, params?: RawRecord): Promise<unknown> {
    const client = this.requireClient();
    const { data, error } = await client.rpc(name, params);
    if (error) {
      throw new Error(error.message);
    }
    return data;
  }

  async signInWithPassword(
    email: string,
    password: string,
  ): Promise<AdminIdentity> {
    const client = this.requireClient();
    const { error } = await client.auth.signInWithPassword({ email, password });
    if (error) {
      throw new Error(error.message);
    }
    return this.getCurrentAdminIdentity();
  }

  async getCurrentAdminIdentity(): Promise<AdminIdentity> {
    const client = this.client;
    if (!client) {
      return { isAdmin: false, userId: null, email: null, role: null };
    }
    const { data: sessionData } = await client.auth.getSession();
    if (!sessionData.session) {
      return { isAdmin: false, userId: null, email: null, role: null };
    }
    const data = asRecord(await this.rpc('admin_whoami'));
    const roleRaw = readNullableString(data, 'role');
    const role: AdminRole | null =
      roleRaw === 'super_admin' ||
      roleRaw === 'moderator' ||
      roleRaw === 'support'
        ? roleRaw
        : null;
    return {
      isAdmin: readBoolean(data, 'is_admin', false),
      userId: readNullableString(data, 'user_id'),
      email: readNullableString(data, 'email'),
      role,
    };
  }

  async signOut(): Promise<void> {
    if (!this.client) {
      return;
    }
    await this.client.auth.signOut();
  }

  async fetchDashboardSummary(): Promise<DashboardSummary> {
    const raw = asRecord(await this.rpc('admin_get_dashboard_summary'));
    return {
      serverNowUtc: readString(raw, 'server_now_utc'),
      totalPlayers: readNumber(raw, 'total_players', 0),
      activeSanctions: readNumber(raw, 'active_sanctions', 0),
      openChatReports: readNumber(raw, 'open_chat_reports', 0),
      transfers24hCount: readNumber(raw, 'transfers_24h_count', 0),
      taxBurned24h: readNumber(raw, 'tax_burned_24h', 0),
      compensationsCount: readNumber(raw, 'compensations_count', 0),
      systemSettings: parseSystemSettings(raw['system_settings']),
      bankSettings: parseBankSettings(raw['bank_settings']),
      recentAuditLogs: asArray(raw['recent_audit_logs']).map(parseAuditLog),
    };
  }

  async updateSystemSettings(
    input: SystemSettingsData,
  ): Promise<SystemSettingsData> {
    const res = await this.rpc('admin_update_system_settings', {
      p_is_maintenance: input.isMaintenance,
      p_maintenance_message: input.maintenanceMessage,
      p_maintenance_ends_at: input.maintenanceEndsAtUtc,
      p_whitelisted_devices: input.whitelistedDevices,
      p_android_min_version: input.androidMinVersion,
      p_android_latest_version: input.androidLatestVersion,
      p_android_store_url: input.androidStoreUrl,
      p_ios_min_version: input.iosMinVersion,
      p_ios_latest_version: input.iosLatestVersion,
      p_ios_store_url: input.iosStoreUrl,
      p_active_config_version: input.activeConfigVersion,
    });
    return parseSystemSettings(res);
  }

  async updateBankSettings(
    input: BankSettingsData,
  ): Promise<BankSettingsData> {
    const res = await this.rpc('admin_update_bank_settings', {
      p_is_enabled: input.isEnabled,
      p_min_account_age_hours: input.minAccountAgeHours,
      p_min_hq_level: input.minHqLevel,
      p_min_transfer_amount: input.minTransferAmount,
      p_max_single_transfer_amount: input.maxSingleTransferAmount,
      p_tax_bps: input.taxBps,
      p_daily_send_cap: input.dailySendCap,
      p_daily_receive_cap: input.dailyReceiveCap,
      p_daily_transfer_count_limit: input.dailyTransferCountLimit,
      p_transfer_cooldown_seconds: input.transferCooldownSeconds,
      p_enforce_device_protection: input.enforceDeviceProtection,
      p_enforce_ip_protection: input.enforceIpProtection,
    });
    return parseBankSettings(res);
  }

  async listProfanityTerms(): Promise<ProfanityTerm[]> {
    const rows = asArray(await this.rpc('admin_list_profanity_terms'));
    return rows.map((raw) => ({
      term: readString(raw, 'term'),
      isActive: readBoolean(raw, 'is_active', true),
      createdAtUtc: readNullableString(raw, 'created_at'),
    }));
  }

  async upsertProfanityTerm(
    term: string,
    isActive: boolean,
  ): Promise<ProfanityTerm> {
    const raw = asRecord(
      await this.rpc('admin_upsert_profanity_term', {
        p_term: term,
        p_is_active: isActive,
      }),
    );
    return {
      term: readString(raw, 'term'),
      isActive: readBoolean(raw, 'is_active', true),
      createdAtUtc: readNullableString(raw, 'created_at'),
    };
  }

  async searchPlayers(query: string): Promise<PlayerSearchResult[]> {
    const rows = asArray(
      await this.rpc('admin_search_players', {
        p_query: query,
        p_limit: 20,
      }),
    );
    return rows.map((raw) => ({
      id: readString(raw, 'id'),
      accountCode: readString(raw, 'account_code'),
      displayName: readString(raw, 'display_name'),
      hqLevel: readNumber(raw, 'hq_level', 1),
      cash: readNumber(raw, 'cash', 0),
      food: readNumber(raw, 'food', 0),
      iron: readNumber(raw, 'iron', 0),
      oil: readNumber(raw, 'oil', 0),
      bullion: readNumber(raw, 'bullion', 0),
      powerScore: readNumber(raw, 'power_score', 0),
      createdAtUtc: readNullableString(raw, 'created_at'),
      deviceIds: readStringList(raw, 'device_ids'),
      activeSanctionsCount: readNumber(raw, 'active_sanctions_count', 0),
    }));
  }

  async listSanctions(
    sanctionType: SanctionType | '',
    activeOnly: boolean,
  ): Promise<SanctionRecord[]> {
    const rows = asArray(
      await this.rpc('admin_list_sanctions', {
        p_sanction_type: sanctionType === '' ? null : sanctionType,
        p_active_only: activeOnly,
        p_limit: 50,
      }),
    );
    return rows.map(parseSanction);
  }

  async issueSanction(input: IssueSanctionInput): Promise<SanctionRecord> {
    const res = await this.rpc('admin_issue_sanction', {
      p_user_id: input.userId,
      p_device_id: input.deviceId,
      p_sanction_type: input.sanctionType,
      p_reason: input.reason,
      p_duration_hours: input.durationHours,
    });
    return parseSanction(res);
  }

  async revokeSanction(
    sanctionId: string,
    note: string | null,
  ): Promise<void> {
    await this.rpc('admin_revoke_sanction', {
      p_sanction_id: sanctionId,
      p_note: note,
    });
  }

  async listChatReports(status: string): Promise<ChatReportRecord[]> {
    const rows = asArray(
      await this.rpc('admin_list_chat_reports', {
        p_status: status === '' ? null : status,
        p_limit: 40,
      }),
    );
    return rows.map((raw) => ({
      id: readString(raw, 'id'),
      reporterId: readString(raw, 'reporter_id'),
      reportedUserId: readString(raw, 'reported_user_id'),
      reportedName: readString(raw, 'reported_name'),
      reportedAccountCode: readString(raw, 'reported_account_code'),
      messageId: readString(raw, 'message_id'),
      messageBody: readString(raw, 'message_body'),
      channel: readString(raw, 'channel'),
      reason: readString(raw, 'reason'),
      details: readNullableString(raw, 'details'),
      status: readString(raw, 'status'),
      createdAtUtc: readString(raw, 'created_at'),
    }));
  }

  async resolveChatReport(
    reportId: string,
    status: 'resolved' | 'dismissed',
  ): Promise<void> {
    await this.rpc('admin_resolve_chat_report', {
      p_report_id: reportId,
      p_status: status,
    });
  }

  async sendCompensation(
    input: SendCompensationInput,
  ): Promise<CompensationRecord> {
    const res = await this.rpc('admin_send_compensation', {
      p_target_scope: input.targetScope,
      p_target_account_code: input.targetAccountCode,
      p_cash_amount: input.cashAmount,
      p_bullion_amount: input.bullionAmount,
      p_title: input.title,
      p_reason: input.reason,
      p_idempotency_key: input.idempotencyKey,
      p_food_amount: input.foodAmount,
      p_iron_amount: input.ironAmount,
      p_oil_amount: input.oilAmount,
    });
    return parseCompensation(res);
  }

  async listCompensations(): Promise<CompensationRecord[]> {
    const rows = asArray(
      await this.rpc('admin_list_compensations', { p_limit: 30 }),
    );
    return rows.map(parseCompensation);
  }

  async listAuditLogs(): Promise<AuditLogRecord[]> {
    const rows = asArray(
      await this.rpc('admin_list_audit_logs', { p_limit: 50 }),
    );
    return rows.map(parseAuditLog);
  }
}
