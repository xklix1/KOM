# Engineering & AI Supervision Rules (Google Antigravity)

### 1. Tech Stack (Locked)
- **Mobile Client:** Flutter (Latest Stable) + Dart (Strict Null Safety, strong typing, no `dynamic` unless strictly required for JSON parsing).
- **State Management:** `flutter_riverpod` (Riverpod 2.x). Do not mix with BLoC, Provider, or GetX.
- **Navigation:** `go_router` with clean auth/boot redirect guards.
- **2D World Map (Phase 4 only):** `flame` engine embedded inside Flutter.
- **Backend & DB:** Supabase (PostgreSQL, Auth, Realtime, RPC Functions, Edge Functions).
- **Local Storage:** `shared_preferences` (config cache) and `flutter_secure_storage` (sensitive tokens).

### 2. Architecture (Feature-First)
Organize `lib/` strictly by isolated features so modifying one feature never breaks another:
- `lib/core/` (theme, constants, network, time_sync, widgets, error_handling)
- `lib/features/boot/` (0-100% loader, version/maintenance/ban gatekeeper)
- `lib/features/auth/`
- `lib/features/hq/`
- `lib/features/projects/`
- `lib/features/gear/`
- `lib/features/chat/`
- `lib/features/bank/`
- `lib/features/map/` (Phase 4)

### 3. Security & Server-Authoritative Mandate
- **Never Trust the Client:** Flutter only renders state and dispatches user *intents* (e.g., `upgrade_building(building_id)`).
- All balance deductions, upgrade timers, resource calculations, transfers, reward claims, and IAP receipt validations MUST execute inside PostgreSQL RPC functions or Edge Functions.
- Use `SELECT ... FOR UPDATE` row locking and `idempotency_key` (UUID) for all financial/claim mutations to eliminate race conditions.
- All timers must use UTC server timestamps synced during boot; never rely on `DateTime.now()` for authoritative countdowns.
- **Zero Hardcoded Secrets:** Never place service_role keys, admin credentials, or private API secrets in the Flutter codebase. Only the public Supabase anon key (protected by strict RLS) is allowed.

### 4. Code Hygiene & Supervision Protocol
- **Read Context First:** Before writing code, check `docs/GAME_BIBLE.md`, `docs/DESIGN_SYSTEM.md`, and `docs/AGENT_RULES.md`.
- **Single-Task Discipline:** Only implement the exact feature requested by the Director. Do not refactor unrelated working features.
- **Production Cleanliness:** Strip AI-style meta comments (e.g., `// Added by AI`, `// TODO: implement later`, verbose obvious comments). Use clear, production-grade naming.
- **Modularity:** Split large widgets into clean sub-widgets; keep files concise and readable.
- **Checkpointing:** After completing and verifying a task, always remind the Director to commit the working state to Git with a clear commit message.