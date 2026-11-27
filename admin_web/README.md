# KOM Web Admin Panel (`admin_web`)

Standalone React + Vite + TypeScript administration console for **Kings of Money (KOM)** connected to Supabase via authenticated RBAC (`public.admin_users`) and server-authoritative `SECURITY DEFINER` RPCs.

## Prerequisites

1. Run the SQL migrations inside your Supabase SQL Editor in order:
   - `supabase/migrations/20261122_step3_1_profile_and_gear.sql`
   - `supabase/migrations/20261122_step3_2_chat_and_moderation.sql`
   - `supabase/migrations/20261122_step3_3_bank_transfers.sql`
   - `supabase/migrations/20261122_step3_4_admin_panel.sql`
2. Create or pick an Email/Password user in **Supabase Auth -> Users**, then promote that account to `super_admin`:

```sql
INSERT INTO public.admin_users (user_id, email, role, is_active)
SELECT id, email, 'super_admin', true
FROM auth.users
WHERE email = 'admin@yourdomain.com'
ON CONFLICT (user_id) DO UPDATE SET role = 'super_admin', is_active = true;
```

## Local Setup

1. Copy `.env.example` to `.env` and fill in your public Supabase URL and `anon` key (never place `service_role` keys in client code):

```bash
cp .env.example .env
```

2. Install dependencies and start the dev server:

```bash
npm install
npm run dev
```

## Verification Commands

```bash
npx tsc --noEmit
npm test
npm run build
```
