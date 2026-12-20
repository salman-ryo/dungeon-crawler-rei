# Implementation Plan — Arcuz 2 Style Weapons & Combat System

> **Status:** Planning (no code changes yet)
> **Scope:** Rework player melee combat, weapon class data, off-hand Shield vs. Dual Wield equipment, 3-hit combo + Final Blow finishers, formal FSM, armor-penetration damage math, and class-specific/shared active skills.
> **Deferred:** Heavy Sword / `GREATSWORD` (kept out of the active Arcuz 2 rework for a future phase).

---

## Key Design Decisions (Confirmed)

1. **Off-Hand Slot & UI:** Add `ItemData.EquipSlot.SHIELD` (or `OFFHAND`) and update `PlayerEquipment` + Inventory UI so the player can equip either a **Shield** or (when the `dual_wield` passive is unlocked) a second **1H Weapon** in the off-hand slot.
2. **Block & Parry Input:** Add a dedicated `block` input action in `project.godot` (e.g., Right Mouse Button + `K` or `Shift` — exact secondary key finalized during Phase 4) so holding blocks and pressing within the first `150ms` triggers a timed **Parry**.
3. **Existing Weapons & Skills:** Rework existing weapons and `SkillDatabase` entries around the 3-hit Arcuz 2 combo and Startup/Active/Recovery FSM. Keep compatible skills (`sprint`, `berserk`, `backstab`, `fire_elemental`, `hurricane`/`blade_storm`, `sword_lunge`, `axe_reaper`, `dash`, etc.) and defer `GREATSWORD`.
4. **Hitbox Detection:** Use **pure geometric arc + radius hit checks** (distance + dot/angle vs. facing vector) driven by weapon class data so Blade (`75°`, `40px`), Sword (`110°`, `52px`), and Axe (`160°`, `60px`) are exact and data-driven.
5. **Damage Formula:** Replace the percentage `armor_shred_pct` formula in `DamageResolver` with the flat `armor_pen * armor_damage_mult` formula while keeping the existing elemental bonus damage, resistance/weakness, and status proc pipeline intact.

---

## Current Codebase Baseline (What Already Exists)

| Area | File(s) | Current State |
| :--- | :--- | :--- |
| Player loop & input | `entities/player/player.gd` | Calls `_combat.update(...)`, handles `attack`, `skill_slot_1..4`, fishing, dash, HP/MP, invincibility. No `block` action, no `HITSTUN` state. |
| Melee combat | `entities/player/player_combat.gd` | Flag-based timers (`_is_attacking`, `_attack_timer`, `_attack_cooldown_timer`), single shared `Area2D` (`MeleeHitbox`), 4–5 hit combos, jump slam on Axe, charge slash, Final Blow random proc. No Startup/Active/Recovery phases, no Block/Parry, no Dual Wield alternating swings or Cross Slash. |
| Weapon resources | `items/weapon_data.gd`, `items/attack_step_data.gd` | Has `WeaponType` (`SWORD`, `AXE`, `FALCHION`, `SPEAR`, `UNARMED`, `GREATSWORD`, `FISHING_ROD`) and elemental imbue fields (`attack_element`, `imbued_element`, `imbued_gem_tier`, `elemental_bonus_damage`, `on_hit_procs`). Missing class-level speed/damage/poise/arc/radius/hit-stop definitions and Startup/Active/Recovery timings. |
| Equipment & slots | `entities/player/player_equipment.gd`, `items/item_data.gd` | `EquipSlot` only has `NONE`, `WEAPON`, `ARMOR`, `ACCESSORY`. `PlayerEquipment` already has `_offhand_weapon` and `is_dual_wielding()`, plus save/load hooks. |
| Stats & modifiers | `components/stats_component.gd`, `components/stat_modifier.gd` | Has `MAX_HP`, `ATTACK_DAMAGE`, `MOVE_SPEED`, `DEFENSE`, `ATTACK_SPEED`, `CRIT_CHANCE`, `MAX_MP`, elemental damages/resists, `MAX_WEIGHT`. Missing `ARMOR_PEN` (and optional poise/stagger fields). |
| Damage pipeline | `combat/damage_packet.gd`, `combat/damage_resolver.gd` | Uses `armor_shred_pct` (`target_defense * (1 - armor_shred_pct)`). Has elemental damage, resistances, crit rolls, and status procs. |
| Skills | `skills/skill_data.gd`, `skills/skill_database.gd`, `skills/skill_executor.gd`, `entities/player/player_skills.gd` | Already defines `dash`, `sprint`, `berserk`, `backstab`, `sword_lunge`, `sword_final_blow`, `axe_reaper`, `axe_final_blow`, `falchion_final_blow`, `hurricane`, `blade_storm`, `fire_elemental`, `deflection`, `divine_blessing`, etc. `WeaponReq.SHIELD` is currently soft-gated to `true`. |
| Input map | `project.godot` | Has `move_up/down/left/right`, `attack` (J / LMB), `skill_slot_1..4` (1–4), `interact` (G / Space), UI toggles. No `block` action. |
| Weapons data | `data/items/weapons/*.tres` | Existing swords, axes, elemental blades, `greatsword.tres`, and fishing rods. No shields yet. |

---

## Weapon Attack Systems & Combo Patterns (*Arcuz 2* Style)

Each weapon class must feel mechanically distinct—not just different numbers, but a distinct **attack pattern, motion arc, pacing, hitbox shape, and finisher payoff**:

| Weapon Class | Attack 1 | Attack 2 | Attack 3 (Finisher / Final Blow) | Hitbox & Feel |
| :--- | :--- | :--- | :--- | :--- |
| **Blade / Falchion** | Fast horizontal slash (`SLASH_CW`, `70/90/110ms`, `0.75x` DMG, tight `75°` / `40px` arc) | Fast reverse slash (`SLASH_CCW`, `70/90/110ms`, `0.75x` DMG, snappy follow-up) | **Blade Final Blow:** Rapid 2-hit crescent flurry (`2 × 0.6x` DMG in quick succession, low recovery lock-in, high proc frequency for elemental/crit builds) | `1.4x` speed, low knockback, `20ms` hit-stop; minimal forward drift so player stays agile and weaves in/out. |
| **Sword** | Balanced horizontal slash (`SLASH_CW`, `110/120/160ms`, `1.0x` DMG, `110°` / `52px` arc) | Balanced backhand slash (`SLASH_CCW`, `110/120/160ms`, `1.0x` DMG, medium knockback) | **Sword Final Blow:** Wide sweeping lunge (`THRUST`/wide sweep, steps player `~16px` forward, `1.35x` DMG, strong forward momentum) | `1.0x` speed, medium knockback, `40ms` hit-stop; reliable crowd spacing and easy chaining into `Sword Lunge`. |
| **Axe** | Heavy right-to-left cleave (`SLASH_CW`, `200/140/260ms`, `1.5x` DMG, wide `160°` / `60px` arc) | Heavy left-to-right cleave (`SLASH_CCW`, `200/140/260ms`, `1.5x` DMG, `2.0x` armor/poise dmg) | **Axe Final Blow:** Weighty overhead slam (`OVERHEAD_SLAM`, narrow-to-wide impact zone, `1.75x` DMG, heavy knockback + brief stagger/stun) | `0.65x` speed, high knockback, `75ms` hit-stop + slight screen shake; deliberate wind-up with armor-shredding payoff. |
| **Dual Wield (any 2 × 1H)** | Main-Hand swing (`+25%` effective ASPD, uses Main-Hand arc/element) | Off-Hand swing (alternating opposite arc, uses Off-Hand arc/element) | **Cross Slash:** X-shaped double slash hitting simultaneously with **both** weapons and rolling **both** elemental/status procs independently in the same finisher frame | Disables `BLOCK`; rewards mixing two elements (e.g., Fire + Ice) and rapid pressure. |
| **Unarmed** | Quick jab (`THRUST`, low dmg/range) | Follow-up jab (`THRUST`, slight step) | *(Preserved 2-hit fallback)* | Keeps players functional without a weapon equipped. |

### Motion & Visual Differentiation
- Add `MotionType.OVERHEAD_SLAM` and `MotionType.CROSS_SLASH` (or keep `JUMP_SLAM` dedicated to `Axe Reaper` so normal `Axe ATTACK_3` feels grounded and weighty while `Axe Reaper` is the airborne leap slam).
- Each step carries its own **slash visual tint/scale/flip**, **weapon marker swing path**, **forward lunge/step offset**, **hit-stop**, and **screen shake**, so every class reads clearly on screen even at `480×270` / `639×270`.
- Each weapon's **3-hit combo cadence** also defines whether `ATTACK_3` uses a distinct finisher motion/hitbox (e.g., multi-hit flurry vs. lunging sweep vs. narrow-to-wide overhead slam vs. X-shaped Cross Slash).

---

## Architecture Overview

```text
WeaponClassProfile (data-driven defaults per WeaponType: BLADE/FALCHION, SWORD, AXE)
  ├── speed_mult, damage_mult, armor_damage_mult
  ├── startup_ms, active_ms, recovery_ms
  ├── hitbox_arc_deg, hitbox_radius_px
  ├── knockback_force, hit_stop_ms, screen_shake
  └── 3-hit combo step definitions (hit 1, hit 2, Final Blow hit 3)

PlayerCombatFSM (replaces ad-hoc flags in player_combat.gd)
  States: IDLE | MOVE | ATTACK_1 | ATTACK_2 | ATTACK_3 | BLOCK | SKILL | HITSTUN | DEAD
  Attack sub-phases: STARTUP -> ACTIVE -> RECOVERY
  Input buffer: last 40% of ACTIVE or anytime in RECOVERY
  Cancels (during RECOVERY): -> BLOCK (if Shield), -> DASH, -> SKILL (off CD)
```

---

## Phase-by-Phase Implementation Plan

### Phase 1 — Data-Driven Weapon Classes, Stats & Damage Formula
**Goal:** Establish the math and data model so Blade, Sword, and Axe naturally create the *Arcuz 2* weapon dynamic without touching player control flow yet.

**Files to create / modify:**
- `components/stat_modifier.gd` — Add `ARMOR_PEN` to `StatModifier.Stat` (and keep enum order backwards-compatible by appending at the end).
- `components/stats_component.gd` — Add `base_armor_pen` and `get_armor_pen()`.
- `items/attack_step_data.gd` — Extend `AttackStepData` with:
  - New `MotionType` values: `OVERHEAD_SLAM` (grounded Axe Final Blow narrow-to-wide slam) and `CROSS_SLASH` (Dual Wield X-shaped finisher); keep `JUMP_SLAM` dedicated to `Axe Reaper`.
  - `startup_duration: float`
  - `active_duration: float`
  - `recovery_duration: float`
  - `hit_arc_deg: float`
  - `hit_radius: float`
  - `armor_damage_mult: float`
  - `hit_stop_duration: float`
  - `screen_shake_intensity: float`
  - `multi_hit_count: int` (for Blade Final Blow 2-hit flurry)
  - `stun_duration: float` (for Axe Final Blow stagger)
  - `forward_step_distance: float` (for Sword Final Blow `~16px` step)
- `items/weapon_data.gd` — Add weapon-class baseline fields (or static class profile lookup for `FALCHION` / `SWORD` / `AXE`):
  - **Blade / Falchion:** `1.4x` speed, `0.75x` dmg, `0.6x` armor/poise dmg, `70/90/110ms`, `75°` arc / `40px` radius, low knockback, `20ms` hit-stop.
  - **Sword:** `1.0x` speed, `1.0x` dmg, `1.0x` armor/poise dmg, `110/120/160ms`, `110°` arc / `52px` radius, medium knockback, `40ms` hit-stop.
  - **Axe:** `0.65x` speed, `1.5x` dmg, `2.0x` armor/poise dmg, `200/140/260ms`, `160°` arc / `60px` radius, high knockback, `75ms` hit-stop + slight screen shake.
  - Update default combo builders to the **3-hit Arcuz 2 combos** (keep `build_default_greatsword_combo()` untouched/deferred and `build_unarmed_combo()` intact).
  - Add `weapon_damage: int` (or clearly map weapon flat damage + player base ATK into the formula).
  - Keep `attack_element`, `imbued_gem_tier`, `elemental_bonus_damage`, `on_hit_procs` untouched.
- `combat/damage_packet.gd` — Replace `armor_shred_pct` with `armor_pen: float` and `armor_damage_mult: float` (default `1.0`), plus `stun_duration: float` and `hit_stop_duration: float`.
- `combat/damage_resolver.gd` — Implement the confirmed formula:
  ```text
  raw_dmg = (base_atk + weapon_dmg) * attack_mult * (is_crit ? crit_mult : 1.0)
  effective_def = max(0, target_defense - (player_armor_pen * armor_damage_mult))
  final_dmg = max(1, raw_dmg - effective_def)
  ```
  - Preserve elemental bonus damage, elemental resistances/weaknesses, `IMMUNE` / `WEAK` / `RESISTED` effectiveness, and status proc rolls.
- `data/items/weapons/*.tres` — Re-balance existing Blade/Sword/Axe `.tres` files as needed (`iron_sword.tres`, `heavy_axe.tres`, `tempered_blade.tres`, `ember_blade.tres`, `frostbrand.tres`, `frostfang_edge.tres`, `cinder_reaver.tres`, `blade_of_seven_seas.tres`). Leave `greatsword.tres` and fishing rods out of scope (deferred / preserved).

**Verification:**
- Unit/sanity check (or temporary arena test print) verifying raw damage vs. high-DEF targets for Blade, Sword, and Axe with identical `player_armor_pen`.
- Run project via `godot` MCP and confirm 0 script/parse errors.

---

### Phase 2 — Player Combat FSM & Geometric Arc Hit Detection
**Goal:** Replace flag-based combat in `player_combat.gd` with a clean, synchronized Finite State Machine and exact arc/radius hit checks.

**Files to modify:**
- `entities/player/player_combat.gd` — Refactor into an explicit FSM:
  - **States:** `IDLE`, `MOVE`, `ATTACK_1`, `ATTACK_2`, `ATTACK_3`, `BLOCK`, `SKILL`, `HITSTUN`, `DEAD`.
  - **Attack Sub-Phases:** `STARTUP` (wind-up, hitbox off) → `ACTIVE` (geometric hit checks enabled, per-target dedupe list) → `RECOVERY` (buffer & cancel window).
  - **Input Buffering:** Pressing `attack` during the **last 40% of `ACTIVE`** or anytime during `RECOVERY` buffers the next combo step (`ATTACK_1 -> ATTACK_2 -> ATTACK_3`).
  - **Combo Reset:** If `RECOVERY` finishes with no buffered input, transition to `IDLE` and reset combo index to `0`.
  - **Animation Canceling:** During `RECOVERY`, immediately allow canceling into `BLOCK` (if Shield equipped), `DASH`, or any off-cooldown `SKILL`.
  - **Geometric Arc/Radius Check:** Query enemies in the `"enemies"` group (or physics overlap circle query filtered to enemies) and test:
    - `dist <= effective_radius`
    - `angle_to_target <= deg_to_rad(hitbox_arc_deg * 0.5)` (using `attack_facing` vector)
    - Support Axe Final Blow's narrow-to-wide impact zone and `multi_hit_count` for Blade Final Blow (2 rapid hits at `0.6x` each).
  - **Hit-Stop & Screen Shake:** Trigger class-specific hit-stop (`20ms` Blade / `40ms` Sword / `75ms` Axe + slight rumble) using real-time timers (`process_always = true`, `ignore_time_scale = true`) per project guidelines.
  - **Super-Armor Flag:** Expose `has_super_armor()` so skills like `Axe Reaper` can ignore `HITSTUN` stagger.
  - **3-Hit Class Finishers:**
    - Blade `ATTACK_3`: 2 rapid hits at `0.6x` each, low recovery lock-in.
    - Sword `ATTACK_3`: wide sweeping lunge stepping `~16px` forward, `1.35x` damage.
    - Axe `ATTACK_3`: overhead slam, `1.75x` damage, heavy knockback, brief stun/stagger.
- `entities/player/player.gd` — Route movement, attack input, dash/skill cancellation, incoming hitstun, and death through the FSM state. Preserve fishing rod handling cleanly.

**Verification:**
- Test all 3 weapon classes in the arena/dungeon: confirm startup delay, exact arc/radius hits (no phantom hits behind the player), 40% active / recovery buffering, combo reset, dash cancel during recovery, and hit-stop feel.

---

### Phase 3 — Off-Hand Slot (Shield vs. Dual Wield) & Equipment UI
**Goal:** Enable true **Weapon + Shield** vs. **Dual Wield** loadouts in equipment, save/load, and the Inventory UI.

**Files to create / modify:**
- `items/item_data.gd` — Add `EquipSlot.SHIELD` (or `OFFHAND`) enum value (appended at the end so existing `.tres` integer slot IDs stay valid!).
- `items/shield_data.gd` (new) — Lightweight `ItemData` subclass for shields (`block_damage_reduction: float = 0.70`, `parry_window_ms: float = 150.0`, `parry_heal_flat_or_pct`, `shield_texture`, `shield_region_rect`).
- `data/items/shields/*.tres` (new) — Add at least 1–2 starter shield resources (e.g., `wooden_buckler.tres`, `iron_shield.tres`) so Shield combat can be tested immediately.
- `entities/player/player_equipment.gd`:
  - Support equipping either a `ShieldData` or (when `dual_wield` is unlocked) a 1H `WeaponData` in the off-hand slot.
  - Expose `has_shield_equipped()`, `get_equipped_shield()`, `is_dual_wielding()`, `get_offhand_weapon()`.
  - Enforce mutual exclusivity (equipping a shield replaces an off-hand weapon and vice versa).
  - Ensure `export_save_data()` / `import_save_data()` persist both shield and off-hand weapon items (including gem imbue data).
- `ui/tabs/inventory_tab.gd` & `ui/tabs/inventory_tab.tscn` — Add an Off-Hand / Shield equipment slot UI widget displaying either the equipped Shield or Off-Hand weapon, with clear icon/tooltip feedback.
- `entities/player/player_skills.gd` — Replace the soft-gated `WeaponReq.SHIELD: return true` with real `eq.has_shield_equipped()`.

**Verification:**
- Equip Sword + Shield, swap to Axe + Shield, unlock `dual_wield` and equip Main-Hand + Off-Hand 1H weapons, save/reload game and confirm off-hand state persists.

---

### Phase 4 — Shield Block, Timed Parry & Dual-Wield Combat Flow
**Goal:** Implement the two distinct off-hand combat styles inside the FSM.

**Files to modify:**
- `project.godot` — Add `block` input action (e.g., Right Mouse Button + `K` or `Shift` — ensuring no conflict with `toggle_skill_tree` which is currently `K`). Let's check key bindings during implementation (`RMB` + `L` or `Shift` are free).
- `entities/player/player.gd` & `entities/player/player_combat.gd`:
  - **Single Weapon + Shield (`has_shield_equipped()`):**
    - Holding `block` enters `BLOCK` state (cancels attack chain / recovery), raises shield visual toward facing vector.
    - **Frontal Angle Check:** Incoming damage vector within `±65°` of player's `facing_dir`.
    - **Standard Block:** Reduces frontal damage by `70%` and negates knockback.
    - **Timed Parry (first `150ms` of raising shield):** Negates `100%` of frontal damage, briefly staggers the attacker (if attacker supports stagger/hitstun), heals player for a small flat amount or `% max HP`, plays distinct SFX/VFX feedback.
    - Unlocks single-wield signature skill requirement (`Sword Lunge` for Sword + Shield, `Axe Reaper` for Axe + Shield).
  - **Dual Wield (`is_dual_wielding()`):**
    - Disables `BLOCK` completely.
    - Basic combo alternates Main-Hand and Off-Hand swings with `+25%` effective attack speed.
    - **Finisher Override — `Cross Slash`:** On `ATTACK_3`, performs an X-shaped double slash hitting simultaneously with both Main-Hand and Off-Hand weapons, rolling **both** weapons' damage and elemental status procs independently in the same finisher frame.
    - Visual feedback: show off-hand weapon sprite when dual wielding, or shield sprite when shield equipped.
- `core/audio/sfx_config.gd` — Register block / parry SFX (if new audio assets are used) following `AudioDefaults` categories.

**Verification:**
- Test frontal vs. rear enemy hits while blocking.
- Test timed parry window (`<= 150ms`) vs. late block (`> 150ms`).
- Test dual-wielding two weapons with different elements (e.g., Fire + Ice) and confirm `Cross Slash` triggers both elemental procs independently.

---

### Phase 5 — Signature & Shared Active Skills Rework
**Goal:** Align all signature, dual-wield, and shared active skills with the Arcuz 2 spec and integrate them cleanly with the FSM `SKILL` state.

**Files to modify:**
- `skills/skill_executor.gd` & `skills/skill_database.gd` & `entities/player/player_skills.gd`:
  - **`Sword Lunge` (Sword + Shield):**
    - Dash forward `~140px` over `180ms` along facing vector.
    - Temporary enemy pass-through collision + brief i-frames.
    - Damages each enemy intersected along the dash path once (`1.3x` ATK, piercing).
    - Chains cleanly into `Sword Final Blow`.
  - **`Axe Reaper` (Axe + Shield):**
    - Phase 1 (Leap): visual Y-offset arc (shadow stays on ground) moving toward target over `280ms`, immune to low ground hazards, **super-armor active**.
    - Phase 2 (Slam): `360°` circular AoE shockwave (`80px` radius), `2.0x` ATK + `2.5x` armor/poise damage, `90ms` hit-stop, screen shake, outward knockback.
  - **`Backstab` (Dual-Wield exclusive, Levels I / II / III):**
    - Nearest alive enemy within `180px`.
    - Destination: `target_pos - (target_facing_dir * offset)`.
    - **Wall Safety Check:** Raycast / physics collision check at destination; if blocked by a wall/tilemap, fall back to nearest valid adjacent position around the target.
    - Teleport, face target, brief i-frames during teleport + strikes:
      - Level I: `1` hit at `1.6x`
      - Level II: `3` rapid hits at `0.9x` each
      - Level III: `6` rapid hits at `0.75x` each
  - **`Blade Storm / Hurricane` (Shared):**
    - Continuous `360°` spinning hitbox (`64px` radius) for `2.0s`, ticking every `0.2s` at `0.5x` ATK.
    - Player retains `60%` movement speed during the spin.
  - **`Fire Elemental` (Shared):**
    - Spawns `3` orbiting fireballs at `48px` radius (`120°` apart).
    - Passive contact damage + minor knockback with `0.5s` per-enemy hit cooldown.
  - **`Berserk` (Buff):**
    - `10s` duration: `2.0x` outgoing physical damage, `2.0x` incoming damage taken.
  - **`Sprint` (Buff):**
    - `10s` duration: `1.5x–2.0x` movement speed and attack animation speed.
- `skills/skill_orbit_orbs.gd` — Verify/update `48px` radius, `120°` spacing, `0.5s` per-enemy cooldown, and minor knockback.
- `entities/player/player_skills.gd` — Update `is_weapon_requirement_met()` so `Sword Lunge` requires Sword + Shield, `Axe Reaper` requires Axe + Shield, and `Backstab` requires Dual Wield.
- Check `entities/enemies/monster_base.gd` (or enemy base script) for stun/stagger and hitstun reception hooks used by Axe Final Blow, Axe Reaper, and timed Parry.

**Verification:**
- Test each skill individually and in combo chains (e.g., `Sword Lunge -> Sword Final Blow`, `Axe Reaper` super-armor through an attack, `Backstab` next to a dungeon wall to confirm collision fallback).

---

### Phase 6 — Polish, Documentation & Full Verification
**Goal:** Ensure zero regressions, clean visuals/audio, and up-to-date project docs.

**Tasks:**
- Run the game via `godot` MCP (`run_project`, `get_debug_output`, `stop_project`) and verify **0 errors / warnings**.
- Verify existing elemental gem imbuing (4 mutually exclusive infusions), weapon VFX (`weapon_element_vfx.gd`), save/load, and village/dungeon transitions still work.
- Update mandatory project documentation per `AGENTS.md`:
  - `docs/STATE_TRACKER.md` — Update Current Project State, Implemented Features table, and Change & Decision Log.
  - `docs/features/arcuz-combat-rework/implement.md` — Full spec matching the final implemented code.
  - `docs/guides/arcuz-combat-rework.md` — Beginner-friendly guide explaining the FSM, weapon class stats, geometric arc hitboxes, off-hand Shield/Dual Wield setup, and how to add new weapons/shields.
