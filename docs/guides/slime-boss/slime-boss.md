# Guide: Giant Slime Boss (`Crystallis` — Zone 1 Cavern Boss)

This guide explains how **Crystallis — The Prism-Core Sovereign** works under the hood, how the Aseprite pixel art and Godot nodes fit together, and how you can tune stats or build new splitting bosses.

---

## 1. What Was Built
- **Zone 1 Boss Replacement:** Cavern's floor 4 boss (`data/zones/zone_1_cavern.tres`) now spawns `entities/enemies/bosses/slime_boss/slime_boss.tscn` instead of the `orc.tscn` placeholder.
- **Custom Pixel Art (`assets/art/enemies/slime_boss/`):**
  - `slime_boss_base_sheet.png` (`896×1664`, `128×128` grid) — translucent cobalt slime with a pulsing magenta crystal core across 13 animations (`idle_*`, `walk_*`, `attack_*`, `hurt_*`, and a 7-frame `death` split animation).
  - `slime_boss_armor_sheet.png` — synced faceted crystal crown and flank armor plates rendered by a child `ArmorOverlay` `AnimatedSprite2D` whenever Crystal Shell Armor is active.
  - `globule_projectile.png`, `slime_puddle.png`, and `crystal_shard.png` — projectile, bubbling floor hazard, and shatter particle sprites.
- **Physical Immunity + Magic Armor-Break:**
  - While Gen 0 has Crystal Shell Armor (`armor > 0`), pure physical hits resolve as `IMMUNE` with crystal deflection sparks and zero knockback.
  - Any Elemental or Arcane damage (Magic Skills, Elemental Weapons, or socketed Elemental Gems) damages both HP and the yellow Armor Bar. Breaking Armor opens a **6.0-second `CORE EXPOSED!` window** (`+35%` Physical weakness) before the shell reforms.
  - If a player hits the armored boss physically with no magic skill or elemental weapon, `SlimeBoss` automatically unlocks **Force Wave (Rank 1)** and spawns collectible `+12 MP` **Mana Orbs** so pure melee builds never get soft-locked.
- **4 Signature Boss Attacks:**
  1. **Gelatinous Leap Slam** (`slime_leap_slam`) — Ground target telegraph + `ElevationComponent.jump(230.0)` launch + shockwave & puddle on impact.
  2. **Elastic Slingshot Wall-Bounce Charge** (`slime_wall_charge`) — Charge lane telegraph + rubber-band pullback + high-speed dash that bounces off 1 cavern wall and drops `SlimePuddle` trails.
  3. **Acid/Slime Globule Volley** (`slime_glob_volley`) — Cone telegraph firing 4–5 lobbed `SlimeGlobuleProjectile`s that turn into `4.5s` slowing floor puddles (`0.72×` speed via `CHILL`).
  4. **Expanding Slime Wave Ring** (`slime_wave_ring`) — Close-range knockback pulse when the player hugs melee range.
- **Recursive `1 → 2 → 4 → 8` Splitting:**
  - Killing Gen 0 (`1× Giant`) spawns `2× Large` (Gen 1) → `4× Medium` (Gen 2) → `8× Normal-sized` (Gen 3) slimes (`15` slimes total).
  - Splits lose physical immunity and fight the player physically, shrinking smoothly (`1.00× → 0.68× → 0.46× → 0.26×`) until Gen 3 matches normal `32×32` slimes.
  - Only the **8th Gen 3 slime** triggers room unsealing, boss chests, `teleport_scroll`, `Venom Thicket` unlock, and the Bestiary Calamity entry.

---

## 2. How the Godot Patterns Work

### A. Keeping the Boss HP Bar Alive Across Splits (`SlimeEncounterController`)
Normally, when a boss node dies and calls `queue_free()`, `BossHealthHUD` hides and `ProceduralSubzoneRoom` ends the encounter. Because Gen 0 splits and frees itself long before the 8th Gen 3 slime dies, a lightweight `RefCounted` object (`slime_encounter_controller.gd`) acts as the shared brain:
1. Gen 0 creates `SlimeEncounterController` in `_ready()` and passes the exact same reference to every child split.
2. `BossHealthHUD` and `ProceduralSubzoneRoom` connect to signals on the **controller** (`collective_health_changed`, `wave_changed`, `encounter_cleared`) instead of Gen 0's `defeated` signal.
3. Each living slime contributes `hp + unspawned_descendant_hp` (`668` for Gen 0, `214` for Gen 1, `52` for Gen 2, `0` for Gen 3), so the total bar drains smoothly from **`1,118 → 0`** with zero upward jumps when splitting!

### B. Safe Split Spawning (`_perform_split_death`)
When `split_generation < 3`, `SlimeBoss` intercepts `_handle_death()` before `super._handle_death()`:
- Validates 2 opposing perpendicular spawn positions with `RoomNavGrid.is_local_pos_walkable()` and `EnemyArchetypeAI.has_clear_los()` so children never spawn inside dungeon walls.
- Uses `parent_node.call_deferred("add_child", child)` (required in Godot whenever spawning physics bodies during collision/projectile callbacks) and gives each child `0.35s` spawn grace (`_spawn_grace_timer`) so an AoE blast doesn't immediately kill newborn splits.
- Adds `split_generation > 0` slimes to `"boss_splits"` so `EnemyBarManager` hides cluttered overhead bars while the bottom `BossHealthHUD` tracks the whole pack.

### C. Syncing `ArmorOverlay` & `ElevationComponent`
`Enemy` (`enemy.gd`) attaches an `ElevationComponent` that moves `EnemyVisual.position.y` during jumps. `SlimeBoss._sync_visual_overlays()` copies `EnemyVisual`'s animation, frame, `flip_h`, rotation, and position onto `ArmorOverlay` every physics frame so the crystal crown bounces in lockstep with the slime body.

---

## 3. How to Tune or Customize

- **Tune Split Sizes, HP & Speeds:** Edit `GEN_CONFIG` at the top of `entities/enemies/bosses/slime_boss/slime_boss.gd` (`scale`, `max_hp`, `max_armor`, `move_speed`, `contact_damage`, `body_radius`). Note: if you change `max_hp` per generation, update `COLLECTIVE_MAX_HP` and `PENDING_DESCENDANT_HP` in `slime_encounter_controller.gd` to match!
- **Tune Core Vulnerability Window:** Adjust `core_exposed_duration` (`6.0` seconds) in `slime_boss.tscn` Inspector or `CORE_EXPOSED_DURATION` in `slime_boss.gd`.
- **Tune Elemental Weaknesses:** Edit `data/combat/profiles/slime_boss_armored.tres` (`0: 1.0` keeps Physical Immune; `5: -0.2` gives +20% Arcane weakness) and `slime_boss_exposed.tres` (`0: -0.35` gives +35% Physical weakness).
- **Swap Art:** Replace `assets/art/enemies/slime_boss/slime_boss_base_sheet.png` and `slime_boss_armor_sheet.png` keeping the `128×128` grid (`7` columns × `13` rows), or update the `AtlasTexture` regions in `data/enemies/sprite_frames/slime_boss.tres` and `slime_boss_armor.tres`.
