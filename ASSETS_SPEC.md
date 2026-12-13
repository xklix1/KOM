# KOM 2.0 — Visual Assets Generation Spec (`ASSETS_SPEC.md`)

> **Instructions for Image Generator / Collaborator:**
> 1. **Branch rule:** Create a new branch named `assets/generated` from `main`.
> 2. **Scope rule:** Add/replace **ONLY** the 15 image files listed below. **Do NOT modify any `.dart`, `.sql`, or config files.**
> 3. **Style Consistency:** Match the exact art direction of the reference files already committed in this repository!

---

## Part 1: 7 Remaining 3D Isometric RTS City Buildings

### Visual References (Already in Repo — Match These Exactly!)
- **City Base Map:** `assets/images/city/modern_city_base.jpg` (sunlit 38° 3D isometric daylight RTS city)
- **Reference Buildings (Already Upgraded):**
  - `assets/images/buildings/parent_hq.png`
  - `assets/images/buildings/corporate_bank.png`
  - `assets/images/buildings/hospital.png`
  - `assets/images/buildings/oil_refinery.png`
  - `assets/images/buildings/research_center.png`

### Global Technical Requirements (Buildings)
- **Format:** Transparent PNG (`640x640`) — OR solid `#FF00FF` magenta background with zero magenta spill if transparency is unavailable (Antigravity will chroma-key cleanly).
- **Camera Angle:** Exact 35°–40° 3D Isometric RTS view (same top-left warm sunlight & soft bottom-right contact shadows as `parent_hq.png` and `corporate_bank.png`).
- **Palette:** Clean sunlit white/light-grey reinforced concrete, brushed steel, deep navy-blue glass, warm gold/amber architectural accents, lush small greenery accents around base, NO dark night background, NO text/letters/watermarks, NO large rectangular baseplate (fit neatly on an isometric diamond pad).

### Exact 7 Building Files to Generate

1. **`assets/images/buildings/infantry_barracks.png`**
   - **Building:** Infantry Barracks (`ثكنة المشاة`)
   - **Prompt:** Sunlit 3D isometric RTS military Infantry Barracks building, 38-degree isometric camera, modern reinforced white-grey concrete barracks with deep navy armored roof, gold-trimmed tactical shield emblem on facade, small fenced training courtyard with sandbag barriers and rifle racks, crisp warm daylight lighting matching mobile strategy game Clash/Conquerors modern RTS style, isolated single building on transparent background, no text, 640x640 PNG.

2. **`assets/images/buildings/snipers_barracks.png`**
   - **Building:** Sniper Academy (`أكاديمية القناصة`)
   - **Prompt:** Sunlit 3D isometric RTS military Sniper Academy & Recon Tower, 38-degree isometric camera, sleek modern concrete and dark-steel watchtower with glass observation deck, cyan-accented radar dish and camouflage netting awning, tactical shooting range bay at base, crisp warm daylight lighting, isolated single building on transparent background, no text, 640x640 PNG.

3. **`assets/images/buildings/war_machines_barracks.png`**
   - **Building:** War Machines Base (`قاعدة آلات الحرب`)
   - **Prompt:** Sunlit 3D isometric RTS heavy armored War Machines Hangar & Tank Depot, 38-degree isometric camera, wide ribbed steel & concrete military hangar with open blast doors showing a sleek modern battle tank nose inside, overhead gantry crane, yellow-black hazard stripes, crisp warm daylight lighting, isolated single building on transparent background, no text, 640x640 PNG.

4. **`assets/images/buildings/cargo_barracks.png`**
   - **Building:** Cargo Fleet Yard (`مرآب فرق الشحن`)
   - **Prompt:** Sunlit 3D isometric RTS military Cargo Fleet Yard & Armored Logistics Depot, 38-degree isometric camera, sturdy concrete logistics garage with 2 parked armored military supply trucks, stacked olive and gold supply crates, small loading crane, crisp warm daylight lighting, isolated single building on transparent background, no text, 640x640 PNG.

5. **`assets/images/buildings/farm.png`**
   - **Building:** Modern Hydroponic Farm (`المزرعة`)
   - **Prompt:** Sunlit 3D isometric RTS modern agricultural Farm complex, 38-degree isometric camera, glass-roofed sunlit greenhouse barn with warm terracotta/wood accents, cylindrical silver grain silo beside it, lush green crop rows and tiny irrigation sprinklers, crisp warm daylight lighting, isolated single building on transparent background, no text, 640x640 PNG.

6. **`assets/images/buildings/iron_foundry.png`**
   - **Building:** Iron Foundry (`مصهر الحديد`)
   - **Prompt:** Sunlit 3D isometric RTS industrial Iron Foundry & Steel Mill, 38-degree isometric camera, heavy dark-steel and concrete blast furnace building with twin smokestacks, glowing molten orange-gold crucible vent, stacked steel I-beams in yard, crisp warm daylight lighting, isolated single building on transparent background, no text, 640x640 PNG.

7. **`assets/images/buildings/solar_power.png`**
   - **Building:** Solar Power Plant (`الطاقة الشمسية`)
   - **Prompt:** Sunlit 3D isometric RTS clean Solar Power Plant, 38-degree isometric camera, modern white concrete transformer control station with glowing cyan energy core surrounded by angled glossy deep-blue photovoltaic solar panel arrays with gold-trimmed frames, crisp warm daylight lighting, isolated single building on transparent background, no text, 640x640 PNG.

---

## Part 2: 8 New Hero Commander Portraits (Step 6.21)

### Visual References (Already in Repo — Match These Exactly!)
- `assets/images/heroes/hero_guards_tariq.png`
- `assets/images/heroes/hero_guards_layla.png`
- `assets/images/heroes/hero_hackers_zaid.png`
- `assets/images/heroes/hero_media_karim.png`
- `assets/images/heroes/hero_cargo_omar.png`

### Global Technical Requirements (Heroes)
- **Format:** PNG (`768x1024`, vertical 3:4 portrait).
- **Style:** High-budget mobile strategy game (Conquerors / Rise of Kingdoms / Whiteout Survival) semi-realistic painted 2.5D/3D commander character art, dramatic rim lighting, dark-luxury obsidian/gold military aesthetic, full upper-body to knees pose centered for both showcase view and circular avatar crop (`top-center` face framing), NO text or logos.

### Exact 8 Hero Portrait Files to Generate

1. **`assets/images/heroes/hero_infantry_khalid.png`**
   - **Name:** Gen. Khalid Thunderbolt (`اللواء خالد الصاعقة`) — Legendary Infantry
   - **Prompt:** Semi-realistic strategy game portrait of an Arab male elite airborne shock infantry general in his late 30s, dark-navy and gold-trimmed tactical exo-armor, crimson cape accent, lightning gold insignia on chest, holding a tactical assault carbine, fierce confident expression, dramatic golden-hour rim lighting on dark obsidian battlefield backdrop, 768x1024 PNG, no text.

2. **`assets/images/heroes/hero_infantry_amira.png`**
   - **Name:** Col. Amira Bastion (`العقيدة أميرة الحصن`) — Epic Infantry / Medical Garrison
   - **Prompt:** Semi-realistic strategy game portrait of an Arab female military colonel and combat triage commander in her 30s, sleek white-and-navy armored tactical coat with emerald-green and gold medical-shield crest, holding a glowing holographic tactical tablet, calm determined expression, dramatic warm rim lighting on dark obsidian backdrop, 768x1024 PNG, no text.

3. **`assets/images/heroes/hero_snipers_rami.png`**
   - **Name:** Capt. Rami Falcon (`النقيب رامي الصقر`) — Legendary Sniper
   - **Prompt:** Semi-realistic strategy game portrait of an Arab male elite long-range sniper captain, charcoal tactical hood and ballistic shoulder armor with cyan-gold falcon emblem, holding a futuristic long-barrel precision sniper rifle, sharp focused eyes, glowing cyan optical lens on visor, dark atmospheric night backdrop, 768x1024 PNG, no text.

4. **`assets/images/heroes/hero_snipers_dina.png`**
   - **Name:** Specialist Dina Recon (`الخبيرة دينا الرصد`) — Epic Sniper / Thermal Recon
   - **Prompt:** Semi-realistic strategy game portrait of an Arab female tactical recon specialist, sleek matte-black stealth jacket with cyan thermal optics goggles resting on forehead, compact recon rifle slung across chest, subtle holographic radar glow behind her, dark obsidian backdrop, 768x1024 PNG, no text.

5. **`assets/images/heroes/hero_war_machines_faisal.png`**
   - **Name:** Marshal Faisal Titan (`المشير فيصل الجبار`) — Legendary War Machines
   - **Prompt:** Semi-realistic strategy game portrait of a commanding senior Arab male armored marshal in his late 40s with trimmed silver-streaked beard, heavy gold-trimmed dark-steel ceremonial trenchcoat over armored chestplate, tank commander headset, glowing ember sparks and heavy tank silhouette in dark background, 768x1024 PNG, no text.

6. **`assets/images/heroes/hero_war_machines_reem.png`**
   - **Name:** Engineer Reem Aegis (`المهندسة ريم الدرع`) — Epic War Machines / Armor Engineer
   - **Prompt:** Semi-realistic strategy game portrait of an Arab female chief military armor engineer, dark-steel technical flight suit with amber-gold shoulder guards, welding/tactical visor pushed up, holding a glowing blue-gold armored blueprint core, industrial hangar rim lighting on dark backdrop, 768x1024 PNG, no text.

7. **`assets/images/heroes/hero_cargo_sami.png`**
   - **Name:** Maj. Sami Financier (`الرائد سامي الممول`) — Legendary Cargo / Economy
   - **Prompt:** Semi-realistic strategy game portrait of a charismatic Arab male strategic financier & logistics major, luxury obsidian-black tailored military-executive coat with heavy gold bullion epaulets, holding a sleek golden encrypted ledger case, warm golden vault light glow in dark background, 768x1024 PNG, no text.

8. **`assets/images/heroes/hero_cargo_yara.png`**
   - **Name:** Cmdr. Yara Swift (`القائدة يارا السريعة`) — Epic Cargo / Swift Convoy
   - **Prompt:** Semi-realistic strategy game portrait of an Arab female armored convoy commander, sporty desert-tan and dark-navy tactical flight jacket with gold convoy wings badge, desert scarf, confident energetic expression, warm sunset dust rim lighting on dark backdrop, 768x1024 PNG, no text.
