# Feature Implementation Plan: Giant Slime Boss (`Crystallis` — Zone 1 Cavern Floor Boss)

> **Status:** Done (All 6 Phases Implemented & Verified)  
> **Target Zone:** Zone 1 — `Cavern` (`data/zones/zone_1_cavern.tres`, Floor 4 Boss Room)  
> **Viewport & Scale Target:** `480×270` pixel-art `SubViewport` (`Nearest` filter, pixel snapping enabled) + `1920×1080` HD HUD (`BossHealthHUD`)

---

## 1. Design Summary & Core Mechanics

- **Boss Identity:** **Crystallis — The Prism-Core Sovereign** (Royal Cavern Crystal Slime). Translucent cobalt/cyan gelatinous body housing a pulsing glowing arcane crystal core inside.
- **Physical Immunity & Magic Armor-Break Loop (Gen 0 Giant Boss):**
  - By default (`armor > 0`), Crystallis is coated in a hardened crystal-gel shell granting **`100%` Physical Immunity** (`ElementType.Element.PHYSICAL = 1.0`). Pure physical hits show **`IMMUNE`**, emit crystal deflection sparks/SFX, and deal `0` HP and `0` Armor damage.
  - **Any Elemental/Arcane damage** (Active Magic Skills like `Force Wave`, `Force Globe`, `Elemental Wave`, `Starfall Cataclysm`, etc., plus Elemental Weapons and Elemental Gem sockets) damages both HP and the **yellow Boss Armor Bar**.
  - When Armor reaches `0`, the crystal shell shatters into a **Core-Exposed Vulnerability Phase (~6.0s)**: Crystallis briefly staggers, glows brightly, and its `PHYSICAL` resistance flips to **`-0.35` (`+35%` bonus Physical damage)** so melee sword/axe/combo builds can shred it before the shell reforms (`armor = max_armor`).
  - **Zero Soft-Lock Safeguard:** Pre-boss hint / safeguard ensures players entering the Cavern boss without any learned magic skill or elemental gear still have an accessible way to deal magic damage (e.g., helpful first-`IMMUNE` prompt + starter `Force Wave` / arena mana-crystal support).
- **3-Generation Splitting (`1 → 2 → 4 → 8`, 15 Slimes Total):**
  - **Gen 0 (1× Giant Boss):** Physical-immune until Magic Armor-Break; executes all 4 signature boss attacks.
  - **Gen 1 (2× Large Slimes):** Loses physical immunity; attacks the player physically with fast hop-tackles, mini-slams, and occasional glob spits.
  - **Gen 2 (4× Medium Slimes):** Loses physical immunity; agile melee flankers with quick lunge dashes.
  - **Gen 3 (8× Normal-Sized Slimes):** Loses physical immunity; matches normal `slime_*` `32×32` size (`~16 px` body), swarms player with fast physical melee hops/bites.
- **Collective Boss Health Bar & Encounter Completion:**
  - `BossHealthHUD` stays active across **all 4 generations**, tracking the **combined remaining HP across the entire split pool** so the bar drains smoothly from `100% → 0%` with phase ticks marking each split milestone.
  - The room remains sealed (`BossSealBarrier`) and boss chests, `teleport_scroll`, Zone 2 (`Venom Thicket`) unlock, and Bestiary Calamity discovery only trigger once the **final Gen 3 slime** is defeated.

---

## 2. File & Architecture Blueprint

### New Files to Create
- **Art Assets (`assets/art/enemies/slime_boss/`):**
  - `slime_boss_base_sheet.png` (`896×1664`, `128×128` grid across 13 animations: `idle_down/right/up`, `walk_down/right/up`, `attack_down/right/up`, `hurt_down/right/up`, `death`).
  - `slime_boss_armor_sheet.png` (`896×1664`, synced faceted crystal crown & flank plate overlay for all 12 living animations).
  - `globule_projectile.png` (`64×16`, 4-frame `16×16` crystal-ooze globule sheet), `slime_puddle.png` (`128×32`, 4-frame `32×32` bubbling puddle sheet), and `crystal_shard.png` (`48×16`, 3-frame `16×16` shatter shard sheet).
- **Resources (`data/`):**
  - `data/enemies/sprite_frames/slime_boss.tres` (`SpriteFrames` slicing `slime_boss_base_sheet.png`) & `data/enemies/sprite_frames/slime_boss_armor.tres` (`SpriteFrames` slicing `slime_boss_armor_sheet.png`)
  - `data/combat/profiles/slime_boss_armored.tres` (`ElementalProfile`: `PHYSICAL = 1.0`, `ARCANE = -0.20`)
  - `data/combat/profiles/slime_boss_exposed.tres` (`ElementalProfile`: `PHYSICAL = -0.35`, `ARCANE = -0.25`)
  - `data/combat/profiles/slime_split_physical.tres` (`ElementalProfile`: `PHYSICAL = 0.0`, `ARCANE = 0.0`)
- **Boss & Split Entities (`entities/enemies/bosses/slime_boss/`):**
  - `slime_boss.tscn` & `slime_boss.gd` (inherits `enemy.gd`, handles Gen 0–3 stats, scale, immunity/armor-break state machine, 4 signature attacks, and split spawning)
  - `slime_encounter_controller.gd` (`RefCounted` / lightweight coordinator shared by all splits for collective `BossHealthHUD` HP/Armor reporting and final victory dispatch)
  - `slime_globule_projectile.tscn` & `slime_globule_projectile.gd` (arcing/lobbed crystal slime projectile that spawns a temporary floor puddle on impact)
  - `slime_puddle.tscn` & `slime_puddle.gd` (short-lived `Area2D` floor hazard applying light tick damage + movement slow)

### Existing Files to Modify
- `data/zones/zone_1_cavern.tres` — Replace `boss_scene` placeholder (`orc.tscn`) with `slime_boss.tscn` (`orc.tscn` stays in `miniboss_scenes` and Zone 2).
- `world/dungeon/procedural_subzone_room.gd` — Connect boss `encounter_cleared` (when present) instead of raw Gen 0 `defeated` so boss outro cinematic, unsealing, and exit portal awakening wait for the last Gen 3 slime.
- `entities/enemies/enemy.gd` — Ensure split spawns inherit room `nav_grid`, skip duplicate boss loot/scroll drops until final wave, and support collective/custom `BossHealthHUD` registration cleanly.
- `ui/hud/health_bars/boss_health_hud.gd` — Support registering a collective boss proxy / wave subtitle (e.g., `"Split Wave: 4 Remaining"` / `"CORE EXPOSED!"`) and clean phase ticks.
- `core/audio/sfx_config.gd` — Register Slime Boss SFX (`slime_shell_immune`, `slime_shell_break`, `slime_split`, `slime_leap_slam`, `slime_glob_spit`) inheriting `AudioDefaults`.
- `core/records/bestiary_registry.gd` & `core/records/records_manager.gd` — Add `slime_boss` (`Crystallis`) Calamity entry and record discovery only on true encounter completion.

---

## 3. Size, Stats & Scaling Table (`1 → 2 → 4 → 8`)

Because `480×270` has a `270 px` height and normal slimes (`slime_acid`, etc.) normalize down to `32×32` (`~14–16 px` body), each generation scales smoothly by roughly `~0.70×` linear scale (`~50%` visual mass per split) so Gen 3 lands directly at normal slime size:

| Generation | Count | Visual Canvas / Scale | Body Collision Radius | HP Each | Total Wave HP | Physical Immunity | Combat Style |
| :--- | :---: | :--- | :---: | :---: | :---: | :--- | :--- |
| **Gen 0 (Giant Boss)** | `1` | `128×128` (`1.00×`, ~`72 px` body) | `22 px` | `450` | `450` | **Yes (`1.0`)** unless Armor (`120`) broken (`6.0s` `-0.35`) | All 4 Signature Boss Attacks + Close Slam |
| **Gen 1 (Large)** | `2` | `~0.68×` (~`48 px` body) | `14 px` | `120` | `240` | **No (`0.0`)** | Physical Hop-Tackle, Mini Leap Slam, Occasional Glob Spit |
| **Gen 2 (Medium)** | `4` | `~0.46×` (~`32 px` body) | `10 px` | `55` | `220` | **No (`0.0`)** | Physical Melee Lunge, Quick Dash Charge, Flanking |
| **Gen 3 (Normal)** | `8` | `~0.26×` (`32×32` norm, ~`16 px` body) | `6 px` | `26` | `208` | **No (`0.0`)** | Fast Physical Swarm Hop/Bite (`slime_*` footprint) |
| **Total Encounter** | **15** | — | — | — | **`1,118`** | Gen 0 only | Collective Boss HP Bar (`1,118 → 0`) |

> **Collective Boss HP Bar Phase Ticks:**  
> - Split 1 (`450` depleted): `668 / 1118` (`~0.60` tick)  
> - Split 2 (`240` depleted): `428 / 1118` (`~0.38` tick)  
> - Split 3 (`220` depleted): `208 / 1118` (`~0.19` tick)

---

## 4. Phase-by-Phase Implementation Roadmap

### Phase 1: Custom Pixel Art & Spritesheets (Aseprite MCP)
**Goal:** Draw crisp `480×270`-native pixel art for the Royal Cavern Crystal Slime, projectiles, and arena puddles using the Aseprite MCP server.
- [x] **1.1 Base Boss Sprite (`128×128` frame grid):**
  - Palette: Deep abyssal cobalt outline, translucent cyan-blue jelly layers, specular gel shine, and a pulsing faceted magenta-violet crystal core in the center.
  - Exported directional animations matching `EnemyAnimator` (`down`, `up`, `right` — mirrored via `flip_h` for `left`) into `assets/art/enemies/slime_boss/slime_boss_base_sheet.png` (`896×1664`):
    - `idle_*` (4 frames): gelatinous breathing wobble + core glow pulse.
    - `walk_*` (6 frames): rhythmic squash-and-stretch hop.
    - `attack_*` (6 frames): windup compress → explosive swell/lunge/slam → settle.
    - `hurt_*` (3 frames): directional ripple wobble.
    - `death` (7 frames): violent wobble → glowing vertical fissure tear → two rounded daughter slimes separating.
- [x] **1.2 Crystal Shell Overlay / Core-Exposed State:**
  - Created synced faceted crystal-crown & flank-plate overlay sheet `assets/art/enemies/slime_boss/slime_boss_armor_sheet.png` matching every living frame (`idle_*`, `walk_*`, `attack_*`, `hurt_*`) + `crystal_shard.png` (`48×16`, 3 shard variants) via Aseprite MCP for armor shatter VFX.
- [x] **1.3 Projectile & Hazard Art:**
  - Drew `globule_projectile.png` (`64×16`, 4 spinning `16×16` ooze frames) via Aseprite MCP.
  - Drew `slime_puddle.png` (`128×32`, 4 bubbling `32×32` floor-ooze frames) via Aseprite MCP.
- [x] **1.4 Resource Packing:**
  - Built `data/enemies/sprite_frames/slime_boss.tres` and `data/enemies/sprite_frames/slime_boss_armor.tres` (`AtlasTexture` `128×128` slices matching `EnemyAnimator` animation keys and speeds). Note: `.import` metadata for the new PNGs will generate on next Godot Editor open / Phase 3 scene hookup.

**Verification Gate (Phase 1):** All sprites render cleanly in a quick Godot scene preview with zero blurry scaling or pivot offset drift across animations.

---

### Phase 2: Physical Immunity, Magic Armor-Break & Core-Exposed Loop
**Goal:** Implement the core physical immunity puzzle, visual/audio deflection feedback, and zero-soft-lock safeguard cleanly inside the `DamageResolver` pipeline.
- [x] **2.1 Combat Profiles:**
  - Created `data/combat/profiles/slime_boss_armored.tres` (`PHYSICAL: 1.0`, `ARCANE: -0.20`), `slime_boss_exposed.tres` (`PHYSICAL: -0.35`, `ARCANE: -0.25`), and `slime_split_physical.tres` (`PHYSICAL: 0.0`).
- [x] **2.2 Armor-Break & Immunity Override in `slime_boss.gd`:**
  - Created `entities/enemies/bosses/slime_boss/slime_boss.gd` & `slime_boss.tscn` inheriting `enemy.gd` with synced `ArmorOverlay` (`AnimatedSprite2D`) and `CoreExposedGlow` radial pulse.
  - While `split_generation == 0` and `_is_core_exposed == false` (`armor > 0`), pure physical packets resolve to `IMMUNE` (`0` HP, `0` Armor, zero knockback/hit-stop), rattle `ArmorOverlay`, spawn cyan deflection sparks (`ElementalHitBurst`), and play `&"slime_shell_immune"` (`assets/audio/sfx/enemies/slime_shell_immune.wav`).
  - Elemental/Arcane packets (`packet.elemental_damage` non-empty) melt Armor (`armor_damage_mult >= 1.55`); breaking `armor == 0` triggers `_enter_core_exposed()` (`6.0s`, swaps to `slime_boss_exposed.tres`, hides `ArmorOverlay`, bursts 8 `crystal_shard.png` particles, plays `&"slime_shell_break"`, staggers `0.85s`, and spawns 2 Mana Orbs). After `6.0s`, `_reform_crystal_shell()` restores `max_armor` and `slime_boss_armored.tres`.
- [x] **2.3 Melee Player Anti-Soft-Lock Safeguard:**
  - On first physical `IMMUNE` deflection, `_ensure_magic_access_and_hint()` inspects `player.skills`, `player.equipment`, and `player.stats`; if the player has zero elemental offense, it grants Rank 1 `force_wave` via `unlock_free_skill`, restores MP, and surfaces a `PromptManager` unlock banner + slot hint (otherwise shows a slotted magic hint). Collectible `+12 MP` `SlimeManaOrb` pickups also spawn on armor break and when player MP drops low during the armored phase.

**Verification Gate (Phase 2):** Pure physical sword hits show `IMMUNE` and `0` armor loss; `Force Wave` / elemental gems drain the yellow Armor bar; breaking Armor opens a clear 6-second Physical Vulnerability phase where sword combos deal boosted damage (`!` weak popups) before the shell reforms.

---

### Phase 3: Signature Boss Attacks & Arena Hazards
**Goal:** Give Gen 0 Crystallis (and pared-down split variants) readable, telegraphed, fun ARPG attacks using `AttackTelegraph` and `ElevationComponent`.
- [x] **3.1 `SlimeGlobuleProjectile` & `SlimePuddle` Scenes:**
  - Created `entities/enemies/bosses/slime_boss/slime_globule_projectile.gd/.tscn` with 2.5D parabolic `z_height` lob arc, ground shadow, mid-air player impact, and `SlimePuddle` spawning on landing or wall impact.
  - Created `entities/enemies/bosses/slime_boss/slime_puddle.gd/.tscn` (`Area2D` floor hazard lasting `4.5s`, cycling 4 bubbling frames, applying `0.72×` slow via `StatusProcData.StatusType.CHILL` and `0.60s`-interval light `POISON` tick damage while grounded inside).
- [x] **3.2 Attack 1 — Gelatinous Leap Slam (`&"slime_leap_slam"`):**
  - `0.85s` `AttackTelegraph.spawn_ground_target()` (`72 px` radius, lightly tracks player for first `0.42s` then locks), launches via `ElevationComponent.jump(230.0)` with dynamic shadow, and triggers camera rumble + radial `72 px` shockwave + center puddle on landing.
- [x] **3.3 Attack 2 — Elastic Slingshot Wall-Bounce Charge (`&"slime_wall_charge"`):**
  - `0.80s` `AttackTelegraph.show_charge_lane()` (`165×48 px`) with slingshot pullback offset, dashes at `275 px/s`, rebounds off 1 cavern wall via `get_slide_collision()` normal bounce, and drops up to `3` `SlimePuddle` trails.
- [x] **3.4 Attack 3 — Acid/Slime Globule Volley (`&"slime_glob_volley"`):**
  - `0.72s` `AttackTelegraph.show_cone()` warning, firing 4–5 lobbed `SlimeGlobuleProjectile`s (`5` when `<= 60%` HP or Core-Exposed) with `&"slime_glob_spit"` SFX.
- [x] **3.5 Attack 4 — Expanding Slime Wave Ring (`&"slime_wave_ring"`):**
  - Close-range spacing punisher (`dist <= 56 px`, `4.5s` cooldown) telegraphing a `68 px` `AOE_CIRCLE` for `0.68s` and knocking the player back (`1.85×` knockback).
- [x] **3.6 Split Generation AI & Physical Attacks (`Gen 1–3`):**
  - **Gen 1 (2× Large):** Physical hop-tackles, downsized `44 px` Leap Slam (`&"slime_mini_leap"`), and single globule spit (`&"slime_single_spit"`).
  - **Gen 2 (4× Medium):** Physical melee lunges, flank slot spacing, and short `88 px` dash charge (`&"slime_mini_charge"`).
  - **Gen 3 (8× Normal):** Pure physical swarm hop-tackles with no projectile/puddle spam.

**Verification Gate (Phase 3):** All 4 attacks telegraph cleanly with `AttackTelegraph`, wall-bounce never clips out of bounds, puddles expire cleanly, and Gen 1–3 slimes attack the player physically.

---

### Phase 4: 3-Generation Splitting (`1 → 2 → 4 → 8`) & Spawn Safety
**Goal:** Build rock-solid recursive splitting (`1 → 2 → 4 → 8`) with safe wall-aware positioning, anti-double-hit grace, and clean memory management.
- [x] **4.1 `SlimeEncounterController` Coordinator:**
  - Created `entities/enemies/bosses/slime_boss/slime_encounter_controller.gd` (`RefCounted` shared across Gen 0–3) tracking `active_slimes`, exact unspawned descendant HP (`668 / 214 / 52 / 0`), `COLLECTIVE_MAX_HP = 1118`, armor updates, wave counts, and `encounter_cleared`.
- [x] **4.2 Safe Split Spawning (`_perform_split_death()`):**
  - Intercepted `_handle_death()` when `split_generation < 3`: skips `defeated`, `LootManager`, and `RecordsManager` hooks, plays `&"slime_split"` (`assets/audio/sfx/enemies/slime_split.wav`) + `ElementalHitBurst` + 7-frame split-death animation.
  - Computes opposing perpendicular offsets validated via `RoomNavGrid.is_local_pos_walkable()` and `EnemyArchetypeAI.has_clear_los()`, spawns 2 `split_generation + 1` children via `call_deferred("add_child", ...)` with `0.35s` spawn invulnerability grace (`_spawn_grace_timer`), outward knockback impulse (`165.0`), jump pop (`105.0`), inherited room context, and immediate player aggro.
- [x] **4.3 True Encounter Clear (Last Gen 3 Slime Dies):**
  - Intermediate Gen 3 slimes suppress chests/Compendium entries (`loot_chance_multiplier = 0.0`, `enemy_id = &""`); when the 8th Gen 3 slime dies, it promotes to full boss reward status (`enemy_id = &"slime_boss"`, `"bosses"` group, `loot_chance_multiplier = 1.0`), runs `super._handle_death()` (chests, `teleport_scroll`, `RecordsManager` Calamity), and emits `encounter_cleared` via `finalize_encounter_clear()`.

**Verification Gate (Phase 4):** Defeating Gen 0 → 2 Large → 4 Medium → 8 Normal always yields exactly 15 total slimes (`8` final normal slimes); no slime ever spawns stuck inside walls or triggers premature boss room victory.

---

### Phase 5: Collective `BossHealthHUD`, Zone 1 Wiring, Audio & Bestiary
**Goal:** Wire the boss seamlessly into Zone 1 Cavern, HUD, Bestiary Compendium, and AudioManager.
- [x] **5.1 Collective `BossHealthHUD` Support (`boss_health_hud.gd`):**
  - Updated `ui/hud/health_bars/boss_health_hud.gd` (`register_boss()`) to detect `get_encounter_controller()`, display `CRYSTALLIS — The Prism-Core Sovereign`, track collective HP (`1,118 → 0`) with split ticks (`0.60, 0.38, 0.19`), dynamically show `"Crystal Shell (Use Magic)"` / `"CORE EXPOSED!"` / `"Splits Alive: X"` in the epithet line, clean up on room exit (`_on_collective_room_exited()`), and fade out only on `encounter_cleared`.
  - Updated `slime_boss.gd` (`add_to_group("boss_splits")` for `split_generation > 0`) and `ui/hud/health_bars/enemy_bar_manager.gd` to suppress redundant overhead HP bars on split slimes.
- [x] **5.2 Zone 1 & Boss Room Integration:**
  - Updated `data/zones/zone_1_cavern.tres` (`boss_scene = slime_boss.tscn`).
  - Updated `world/dungeon/procedural_subzone_room.gd` (`_spawn_boss_in_arena()`) to connect `SlimeEncounterController.encounter_cleared` -> `_on_slime_encounter_cleared()` -> `_on_boss_defeated()` (preserving `defeated` fallback for `Orc` and `DragonBoss`).
- [x] **5.3 Audio & Bestiary Registration:**
  - All Slime Boss SFX registered in `core/audio/sfx_config.gd` (`slime_shell_immune`, `slime_shell_break`, `slime_leap_slam`, `slime_glob_spit`, `slime_bounce_dash`, `slime_split`).
  - Added `slime_boss` (`Crystallis — The Prism-Core Sovereign`) to `core/records/bestiary_registry.gd` (`_build_calamities()`) with `slime_boss.tres` portrait, `slime_boss_armored.tres` elemental notes, lore, and signature moves; updated `orc_lord.habitats` to `["Venom Thicket (Floor Boss)"]`.

**Verification Gate (Phase 5):** Full Cavern Boss run from room entry intro cinematic → Magic Armor-Break → Physical Vulnerability → 3 split waves → final slime kill → outro cinematic + portal unlock + Bestiary popup + `BossHealthHUD` fadeout with zero errors.

---

### Phase 6: Polish, Balancing & Documentation Sync
**Goal:** Playtest tuning, Godot MCP verification (`run_project`, `get_debug_output`, `stop_project`), and mandatory documentation updates.
- [x] **6.1 End-to-End Godot MCP Verification:**
  - Verified full Gen 0 → Gen 1 → Gen 2 → Gen 3 (`1 → 2 → 4 → 8`, `1,118 → 0` HP) flow via Godot MCP (`run_project`, `get_debug_output`, `stop_project`): confirmed `IMMUNE` deflection, automatic `force_wave` safeguard, Magic Armor-Break into `Core Exposed`, collective `BossHealthHUD` tracking, deferred `encounter_cleared` on the 8th Gen 3 slime, and **0 errors**.
- [x] **6.2 Combat Balance Pass:**
  - Tuned generation `separation_radius` and `separation_strength` in `slime_boss.gd` (`36/60 → 28/80 → 24/90 → 22/95`) so 4- and 8-slime split waves spread around the player rather than clumping.
- [x] **6.3 Documentation Sync (`AGENTS.md` Rule):**
  - Updated `docs/STATE_TRACKER.md`, finalized `docs/features/slime-boss/implement.md`, and created beginner-friendly guide `docs/guides/slime-boss/slime-boss.md`.
