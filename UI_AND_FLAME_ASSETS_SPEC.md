# KOM 2.0 — UI Action Icons & Flame 4-Direction Sprites Spec (`UI_AND_FLAME_ASSETS_SPEC.md`)

All assets follow the **exact art style** of Kings of Money (KOM 2.0):
- **Reference style files in this repo**:
  - Icons: `assets/images/events/hud_events_icon.png`, `assets/images/events/btn_speedup_items.png`, `assets/images/events/btn_speedup_gold.png`, `assets/images/hud/dock_alliance.png` (3D metallic gold & navy-steel beveled mobile SLG medallion icons — **NO flat vector icons, NO text, transparent background**).
  - 3D Units (NE-facing counterparts): `assets/images/world_map/march_tank_3d.png`, `assets/images/world_map/march_apc_3d.png`, `assets/images/world_map/march_convoy_3d.png`, `assets/images/world_map/march_recon_jet_3d.png`, `assets/images/world_map/city_chopper_3d.png`.
- All PNGs MUST have **clean transparent alpha cutouts** (zero background, zero halo/fringe, centered with ~8% padding).

---

## 1. Illustrated UI Action Icons (24 Transparent PNGs — `256x256`)
Saved in `assets/images/ui_actions/`:

### A. City Building Radial Ring Actions (11 Icons)
| File Path | Size | Visual Description |
| :--- | :--- | :--- |
| `assets/images/ui_actions/btn_details.png` | `256x256` | 3D polished gold-and-ivory tactical scroll / exclamation info crest emblem, Conquerors style. |
| `assets/images/ui_actions/btn_upgrade.png` | `256x256` | 3D gleaming gold double upward chevron arrow with metallic architectural bevel (Upgrade icon). |
| `assets/images/ui_actions/btn_recruit.png` | `256x256` | 3D armored tactical commander helmet with gold crest and crossed bayonets behind it (Recruit Troops icon). |
| `assets/images/ui_actions/btn_alliance.png` | `256x256` | 3D royal gold-and-navy heraldic shield with golden eagle/handshake crest (Alliance icon). |
| `assets/images/ui_actions/btn_projects.png` | `256x256` | 3D golden construction hammer & architectural blueprint compass crossed (Projects icon). |
| `assets/images/ui_actions/btn_research.png` | `256x256` | 3D ornate golden astrolabe / glowing cyan tactical science sphere (Research icon). |
| `assets/images/ui_actions/btn_heal.png` | `256x256` | 3D metallic gold-rimmed emerald medical cross shield with subtle glowing heart/pulse (Hospital Heal icon). |
| `assets/images/ui_actions/btn_collect.png` | `256x256` | 3D overflowing gleaming stack of gold coins and crisp green banknotes with golden sparkle (Collect Income icon). |
| `assets/images/ui_actions/btn_bank.png` | `256x256` | 3D classical gold-and-marble bank vault emblem with golden coin seal (Bank icon). |
| `assets/images/ui_actions/btn_heroes.png` | `256x256` | 3D gleaming golden general's star medal & laurel wreath with sword (Heroes Hall / Recruit Hero icon). |
| `assets/images/ui_actions/btn_gear.png` | `256x256` | 3D forged steel-and-gold armored gauntlet & anvil/hammer crest (Gear Workshop icon). |

### B. World Map Radial Ring Actions (11 Icons)
| File Path | Size | Visual Description |
| :--- | :--- | :--- |
| `assets/images/ui_actions/btn_enter_city.png` | `256x256` | 3D miniature sunlit marble-and-gold fortress gatehouse emblem (Enter City icon). |
| `assets/images/ui_actions/btn_peace_shield.png` | `256x256` | 3D glowing translucent cyan-and-gold energy dome shield emblem (Peace Shield icon). |
| `assets/images/ui_actions/btn_city_boosts.png` | `256x256` | 3D golden royal citadel emblem surrounded by radiant upward golden buff aura rays (City Boosts icon). |
| `assets/images/ui_actions/btn_attack.png` | `256x256` | 3D dramatic crossed steel-and-gold war swords with crimson-gold hilt accents (Attack icon). |
| `assets/images/ui_actions/btn_rally.png` | `256x256` | 3D ornate golden war horn / battle trumpet with royal crimson war banner (Rally Attack icon). |
| `assets/images/ui_actions/btn_spy.png` | `256x256` | 3D polished brass-and-steel tactical spyglass / reconnaissance telescope with glowing cyan lens (Spy icon). |
| `assets/images/ui_actions/btn_gather.png` | `256x256` | 3D heavy metallic gold-trimmed mining pickaxe & resource crate emblem (Gather Resources icon). |
| `assets/images/ui_actions/btn_relocate.png` | `256x256` | 3D glowing golden fortress pin hovering over a blue-gold teleportation portal ring (Relocate City icon). |
| `assets/images/ui_actions/btn_camp.png` | `256x256` | 3D military tactical command tent with golden flag pennant (Deploy Camp icon). |
| `assets/images/ui_actions/btn_reinforce.png` | `256x256` | 3D emerald-and-gold armored escort shield with marching banners (Reinforce Ally icon). |
| `assets/images/ui_actions/btn_recall.png` | `256x256` | 3D gleaming golden curved U-turn return arrow with metallic bevel (Recall March / Camp icon). |

### C. World Map Left Rail HUD Icons (2 Icons)
| File Path | Size | Visual Description |
| :--- | :--- | :--- |
| `assets/images/ui_actions/btn_continent_map.png` | `256x256` | 3D antique-modern golden globe & tactical parchment continent map scroll with compass rose (Continent Map icon). |
| `assets/images/ui_actions/btn_royal_capital.png` | `256x256` | 3D majestic sovereign golden imperial crown resting on a navy-velvet and gold medallion (Royal Capital icon). |

---

## 2. Flame 4-Direction Isometric Unit Sprites & Rotor Blur (6 Transparent PNGs — `512x512`)
Saved in `assets/images/world_map/`:

These 5 **rear-3/4 NE-facing** sprites pair with our existing SE-facing sprites (`march_tank_3d.png`, etc.) so Flame automatically renders all 4 isometric travel directions (`SE`, `SW`, `NE`, `NW`) aligned accurately to roads and march vectors!

| File Path | Size | Visual Description |
| :--- | :--- | :--- |
| `assets/images/world_map/march_tank_3d_ne.png` | `512x512` | Exact same photorealistic 3D Main Battle Tank as `march_tank_3d.png`, viewed at 38-degree isometric angle from rear-left facing **UP-RIGHT (NE)** so cannon points toward top-right, matching daylight from top-left, transparent PNG. |
| `assets/images/world_map/march_apc_3d_ne.png` | `512x512` | Exact same photorealistic 3D 8x8 Armored Infantry APC as `march_apc_3d.png`, viewed at 38-degree isometric angle facing **UP-RIGHT (NE)** (rear doors visible bottom-left, front nose pointing top-right), transparent PNG. |
| `assets/images/world_map/march_convoy_3d_ne.png` | `512x512` | Exact same photorealistic 3D 6x6 Armored Supply Convoy Truck as `march_convoy_3d.png`, viewed at 38-degree isometric angle facing **UP-RIGHT (NE)** (cargo bed bottom-left, armored cab pointing top-right), transparent PNG. |
| `assets/images/world_map/march_recon_jet_3d_ne.png` | `512x512` | Exact same photorealistic 3D Stealth Recon Drone Jet as `march_recon_jet_3d.png`, viewed at 38-degree isometric angle flying **UP-RIGHT (NE)** (exhaust nozzle bottom-left, nose pointing top-right), transparent PNG. |
| `assets/images/world_map/city_chopper_3d_ne.png` | `512x512` | Exact same photorealistic 3D Attack Gunship Helicopter as `city_chopper_3d.png`, viewed at 38-degree isometric angle flying **UP-RIGHT (NE)** (tail boom bottom-left, cockpit nose pointing top-right), transparent PNG. |
| `assets/images/world_map/city_chopper_rotor_blur.png` | `512x512` | Photorealistic top-down circular motion-blurred spinning 4-blade helicopter rotor disc (translucent dark metallic blur streaks fading to soft edges, subtle gold tip glint), centered on transparent PNG for 60fps Flame rotation. |
