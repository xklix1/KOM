# KOM Design System — Night Metropolis & Dark Gold Edition (Flutter + Flame)

### 1. Visual Direction
- **Theme:** Night Metropolis & Dark Gold — full-screen living 2.5D isometric business city at night with glowing building windows, warm gold architectural accents, dark harbor reflections, and floating SLG HUD elements around the edges.
- **Orientation:** Portrait-only mobile layout for comfortable one-handed thumb navigation.
- **Localization:** Arabic (RTL) is default primary, with English support. Always use directional layout (`EdgeInsetsDirectional`, `AlignmentDirectional`, `BorderDirectional`).

### 2. Color Tokens
- `bgNightSky`: `#070C16`
- `bgCityGround`: `#0E1626`
- `hudPanelDark`: `#121826`
- `hudPanelElevated`: `#1B2438`
- `borderGoldDark`: `#8C6A19`
- `goldPrimary`: `#D4AF37`
- `goldBright`: `#F6D365`
- `neonTechAccent`: `#22D3EE`
- `textPrimary`: `#F8FAFC`
- `textSecondary`: `#94A3B8`
- `statusSuccess`: `#10B981`
- `statusDanger`: `#EF4444`
- `statusWarning`: `#F59E0B`
- `statusInfo`: `#38BDF8`

### 3. Typography & Grid
- **Arabic Font:** `Cairo`. Use `FontFeature.tabularFigures()` on all timers, cash/bullion counters, coordinates, and power scores.
- **8px Grid:** All spacing uses multiples of `8px` (`4, 8, 16, 24, 32`). Cards `12-16px` radius, buttons `10px`, circular action badges with gold ring, minimum `48x48` touch target.

### 4. Strict UI Constraints
- **ZERO EMOJIS:** Never render Unicode emojis anywhere in the Flutter UI. Use vector icons (`lucide_icons_flutter`) or custom game assets.
- **No Fake Optimistic Mutations:** Never mutate balances or building levels locally before server confirmation.
- **Skeletons & Offline Banner:** Use dark skeleton loaders during loading and a top offline banner when disconnected.