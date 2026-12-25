import type { AdminTab, Locale, SanctionType } from '../types/admin';

export interface AdminStrings {
  brandTitle: string;
  brandSubtitle: string;
  loginTitle: string;
  loginSubtitle: string;
  emailLabel: string;
  passwordLabel: string;
  signInButton: string;
  signingInButton: string;
  signOutButton: string;
  refreshButton: string;
  envMissingTitle: string;
  envMissingBody: string;
  notAdminTitle: string;
  notAdminBody: string;
  maintenanceActiveBadge: string;
  serverOnlineBadge: string;
  tabs: Record<AdminTab, string>;
  sanctionLabels: Record<SanctionType, string>;
}

const AR_STRINGS: AdminStrings = {
  brandTitle: 'إمبراطورية العرب — الإدارة',
  brandSubtitle: 'مركز القيادة والتحكم المركزي',
  loginTitle: 'تسجيل دخول المشرفين',
  loginSubtitle: 'لوحة التحكم مرتبطة بصلاحيات الخادم وسجل التدقيق في Supabase',
  emailLabel: 'البريد الإلكتروني',
  passwordLabel: 'كلمة المرور',
  signInButton: 'دخول لوحة التحكم',
  signingInButton: 'جارٍ التحقق...',
  signOutButton: 'تسجيل الخروج',
  refreshButton: 'تحديث البيانات',
  envMissingTitle: 'إعدادات الاتصال مفقودة',
  envMissingBody:
    'أضف VITE_SUPABASE_URL و VITE_SUPABASE_ANON_KEY داخل ملف admin_web/.env لتشغيل لوحة الإدارة.',
  notAdminTitle: 'صلاحيات الإدارة غير مفعلة',
  notAdminBody:
    'تم تسجيل الدخول ولكن هذا الحساب غير مضاف كمشرف نشط في جدول admin_users.',
  maintenanceActiveBadge: 'وضع الصيانة مفعل',
  serverOnlineBadge: 'الخادم يعمل بشكل طبيعي',
  tabs: {
    overview: 'نظرة عامة',
    server: 'مراقبة السيرفر',
    players: 'سجل وتحكم اللاعبين',
    payments: 'الشحن وبيانات الدفع',
    bundles: 'حزم المتجر',
    referrals: 'حدث دعوة التيسترز',
    broadcast: 'بريد وهدايا جماعية',
    maintenance: 'الصيانة والإعدادات',
    sanctions: 'العقوبات والبلاغات',
    compensations: 'التعويضات',
    audit: 'سجل التدقيق',
  },
  sanctionLabels: {
    ban: 'حظر حساب',
    device_ban: 'حظر جهاز',
    mute: 'كتم الدردشة',
    transfer_freeze: 'تجميد التحويلات',
  },
};

const EN_STRINGS: AdminStrings = {
  brandTitle: 'KOM — Admin Console',
  brandSubtitle: 'Central Command & Live Operations',
  loginTitle: 'Admin Sign In',
  loginSubtitle: 'Server-enforced RBAC and audit trail backed by Supabase',
  emailLabel: 'Email Address',
  passwordLabel: 'Password',
  signInButton: 'Sign In to Console',
  signingInButton: 'Verifying...',
  signOutButton: 'Sign Out',
  refreshButton: 'Refresh Data',
  envMissingTitle: 'Supabase Configuration Missing',
  envMissingBody:
    'Set VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY inside admin_web/.env to connect.',
  notAdminTitle: 'Admin Access Denied',
  notAdminBody:
    'Signed in, but this account is not registered as an active member in admin_users.',
  maintenanceActiveBadge: 'Maintenance Active',
  serverOnlineBadge: 'Live Operations Normal',
  tabs: {
    overview: 'Overview',
    server: 'Server Health',
    players: 'Player Inspector',
    payments: 'Payments & Top-Ups',
    bundles: 'Store Bundles',
    referrals: 'Tester Referrals',
    broadcast: 'Broadcast Mail',
    maintenance: 'Maintenance & Settings',
    sanctions: 'Sanctions & Reports',
    compensations: 'Compensations',
    audit: 'Audit Log',
  },
  sanctionLabels: {
    ban: 'Account Ban',
    device_ban: 'Device Ban',
    mute: 'Chat Mute',
    transfer_freeze: 'Transfer Freeze',
  },
};

export function getStrings(locale: Locale): AdminStrings {
  return locale === 'ar' ? AR_STRINGS : EN_STRINGS;
}
