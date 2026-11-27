# Kings of Money (KOM) — ملوك المال
## Game Design Bible (Single Source of Truth)

### 1. Identity & Platform
- **Title:** ملوك المال (KOM — Kings of Money)
- **Genre:** Online Economic SLG / Corporate Tycoon (Android & iOS, Portrait Mode, RTL Arabic Primary, English Secondary).
- **Premise:** Player starts with a small startup and expands their Parent Company (الشركة الأم) through 30 levels, building interconnected supply-chain projects, crafting executive gear, trading/chatting with players, and competing on an open world map.

### 2. Progression & 30-Level Structure
- **HQ Building:** الشركة الأم (Levels 1–30). No other building can exceed HQ level.
- **6 Corporate Tiers (Visual tier every 5 levels):**
  - Lv 1–5: الكشك، عربة القهوة
  - Lv 6–10: المزرعة، السوبرماركت، شركة البرمجة
  - Lv 11–15: شركة الشحن، الاستيراد والتصدير، مصنع الأغذية، استوديو الإنتاج
  - Lv 16–20: الطاقة الشمسية، المستشفى، البنك، مصنع السيارات
  - Lv 21–25: مصنع الرقائق، البتروكيماويات، مصفاة البترول، المطار
  - Lv 26–30: مصنع الصواريخ، الأقمار الصناعية، محطة الفضاء
- **Support Buildings (Lv 1–30):**
  - مركز الأبحاث، مكتب التوظيف، المخزن، مقر التحالف، ورشة العتاد.
- **Pacing & Currencies:**
  - Long SLG pacing curve: Lv 1–5 (seconds–15m), Lv 6–10 (30m–4h), Lv 11–15 (6h–24h), Lv 16–20 (1.5d–5d), Lv 21–25 (7d–18d), Lv 26–30 (22d–65d).
  - Time formula: `T_actual = T_base / (1 + B_total)`.
  - Currencies: Cash (كاش), Bullion (سبائك).

### 3. Bootstrapping Pipeline (0% to 100%)
1. `0-15%` Gatekeeper (`GET /boot` or RPC/config check): Separate Android/iOS version check (`min_supported` forced update, `latest` soft update), maintenance mode with countdown + Admin Whitelist.
2. `15-35%` Auth & Sanction check (Active Ban / Device Ban / Mute / Transfer Freeze).
3. `35-60%` Live Config Sync via `config_version` hash (cached locally).
4. `60-85%` Load Server-calculated Player State + UTC Time Offset Sync.
5. `85-100%` Open Realtime channels (Chat, Live Kick, Alerts) + preload initial screen.

### 4. Profile, Executive Gear & Social
- **6 Gear Slots:** الساعة، البدلة، الهاتف، السيارة، المكتب، الخاتم.
- **Chat:** عام، الصفقات، التحالف، خاص. Mandatory moderation: Report, Block, Profanity Filter, Anti-spam cooldown.
- **P2P Transfers:** Account age + min HQ level, daily receive cap, tax sink, daily count/cooldown, device/IP multi-account protection, atomic DB transactions + `idempotency_key`.

### 5. World Map & Combat (Phase 4)
- **Map:** Coordinate grid `(X, Y)` with center البورصة العالمية (winner title: ملك المال). Nodes: Player HQs, Mines (بئر بترول، منجم معادن، أرض زراعية، محطة طاقة), PvE firms.
- **4 Units (T1–T10):** المشاة، القناصة، آلات الحرب، فرق الشحن. Counter: المشاة > آلات الحرب > القناصة > المشاة.
- **Defense:** السور الأمني + 3 Traps (متاريس وألغام مشاة، رادار تشويش وكشف قنص، مضادات دروع وطيران), مركز الطوارئ، الخزنة، المخبأ، درع الحماية.

### 6. Phased Delivery (STRICT)
- **Phase 1:** Project setup, Night Metropolis & Dark Gold Design System, 0-100% Boot Gatekeeper, Auth.
- **Phase 2:** HQ (30 levels), first 6 projects, Server-authoritative build queue, Cash/Operating cycle, Speed-ups & Bullion.
- **Phase 3:** Profile & 6 Gear slots, Global/DM Chat (Report/Block), Bank Transfers with anti-abuse rules, Web Admin Panel.
- **Phase 4:** Flame 2D World Map, Mines, 4 Units, Spy/Attack/Rally, Alliance HQ, Central Exchange Tower.