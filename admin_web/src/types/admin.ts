export type Locale = 'ar' | 'en';

export type AdminRole = 'super_admin' | 'moderator' | 'support';

export type AdminTab =
  | 'overview'
  | 'server'
  | 'players'
  | 'payments'
  | 'bundles'
  | 'referrals'
  | 'broadcast'
  | 'maintenance'
  | 'sanctions'
  | 'compensations'
  | 'audit';

export type SanctionType = 'ban' | 'device_ban' | 'mute' | 'transfer_freeze';

export interface AdminIdentity {
  isAdmin: boolean;
  userId: string | null;
  email: string | null;
  role: AdminRole | null;
}

export interface SystemSettingsData {
  isMaintenance: boolean;
  maintenanceMessage: string;
  maintenanceEndsAtUtc: string | null;
  whitelistedDevices: string[];
  androidMinVersion: string;
  androidLatestVersion: string;
  androidStoreUrl: string;
  iosMinVersion: string;
  iosLatestVersion: string;
  iosStoreUrl: string;
  activeConfigVersion: string;
  updatedAtUtc: string | null;
}

export interface BankSettingsData {
  isEnabled: boolean;
  minAccountAgeHours: number;
  minHqLevel: number;
  minTransferAmount: number;
  maxSingleTransferAmount: number;
  taxBps: number;
  dailySendCap: number;
  dailyReceiveCap: number;
  dailyTransferCountLimit: number;
  transferCooldownSeconds: number;
  enforceDeviceProtection: boolean;
  enforceIpProtection: boolean;
  updatedAtUtc: string | null;
}

export interface AuditLogRecord {
  id: string;
  adminUserId: string;
  adminEmail: string;
  action: string;
  targetType: string;
  targetId: string | null;
  payload: Record<string, unknown>;
  createdAtUtc: string;
}

export interface DashboardSummary {
  serverNowUtc: string;
  totalPlayers: number;
  activeSanctions: number;
  openChatReports: number;
  transfers24hCount: number;
  taxBurned24h: number;
  compensationsCount: number;
  systemSettings: SystemSettingsData;
  bankSettings: BankSettingsData;
  recentAuditLogs: AuditLogRecord[];
}

export interface PlayerSearchResult {
  id: string;
  accountCode: string;
  displayName: string;
  hqLevel: number;
  cash: number;
  food: number;
  iron: number;
  oil: number;
  bullion: number;
  powerScore: number;
  createdAtUtc: string | null;
  deviceIds: string[];
  activeSanctionsCount: number;
}

export interface SanctionRecord {
  id: string;
  userId: string | null;
  deviceId: string | null;
  playerName: string;
  accountCode: string | null;
  sanctionType: SanctionType;
  reason: string;
  isActive: boolean;
  expiresAtUtc: string | null;
  revokedAtUtc: string | null;
  revokeNote: string | null;
  createdAtUtc: string;
}

export interface ChatReportRecord {
  id: string;
  reporterId: string;
  reportedUserId: string;
  reportedName: string;
  reportedAccountCode: string;
  messageId: string;
  messageBody: string;
  channel: string;
  reason: string;
  details: string | null;
  status: string;
  createdAtUtc: string;
}

export interface ProfanityTerm {
  term: string;
  isActive: boolean;
  createdAtUtc: string | null;
}

export interface CompensationRecord {
  id: string;
  idempotencyKey: string;
  adminUserId: string;
  adminEmail: string;
  targetScope: 'single_player' | 'all_players';
  targetUserId: string | null;
  targetAccountCode: string | null;
  cashAmount: number;
  foodAmount: number;
  ironAmount: number;
  oilAmount: number;
  bullionAmount: number;
  title: string;
  reason: string;
  recipientsCount: number;
  createdAtUtc: string;
}

export interface IssueSanctionInput {
  userId: string | null;
  deviceId: string | null;
  sanctionType: SanctionType;
  reason: string;
  durationHours: number | null;
}

export interface SendCompensationInput {
  targetScope: 'single_player' | 'all_players';
  targetAccountCode: string | null;
  cashAmount: number;
  foodAmount: number;
  ironAmount: number;
  oilAmount: number;
  bullionAmount: number;
  title: string;
  reason: string;
  idempotencyKey: string;
}
