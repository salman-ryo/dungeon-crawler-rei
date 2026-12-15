# Monster VFX Plan — Attacks, Projectiles, Statuses & Auras

> **Status:** Planning & Design Document (No game code modified yet)  
> **Depends On:** [`docs/elemental_system_plan.md`](elemental_system_plan.md) & [`docs/monster_roster_and_variants.md`](monster_roster_and_variants.md)  
> **Core Principle:** Keep hand-drawn sprite assets **as lean as possible**. Use **Shaders**, **`GPUParticles2D`** (with a single `2x2` or `4x4` white pixel texture), and **`_draw()`** primitives parameterized by `ElementType.Element` for ~90% of effects, reserving new sprites strictly for distinct physical projectile silhouettes.

---

## 1. Reuse Architecture (One System, All 6 Elements)

Instead of authoring separate spritesheets for Fire, Ice, Lightning, Poison, and Arcane versions of every effect, all non-silhouette VFX are driven by **Elemental Color & Motion Presets** (`ElementType`):

- **Single Pixel Particle Texture:** One `2x2` (or `4x4`) white square `ImageTexture` shared by all `GPUParticles2D` emitters. With `texture_filter = Nearest` and `snap_2d_transforms_to_pixel = true`, every spark, ember, frost crystal, and poison droplet stays crisp at `639x270`.
- **Two Reusable Shaders:**
  1. `assets/shaders/enemy_variant.gdshader` — Combines `variant_tint` (outline-preserving), `status_tint`, `hit_flash`, and optional `freeze_overlay` in one pass.
  2. `assets/shaders/elemental_glow.gdshader` — Lightweight additive/rim-pulse shader for energy projectiles, telegraphs, and ground auras.

---

## 2. VFX Catalog & Classification

### 2.1 Monster Attacks & Telegraphs

| VFX | Used By | Classification | Implementation Details |
| :--- | :--- | :--- | :--- |
| **Melee Lunge / Charge Telegraph** | All Melee & Charge enemies (`Spider`, `Orc`, `Bats`, `Beetles`, `Slimes`) | **Shader / `_draw()`** | Ground-level pulsing danger line/arrow or target-circle under the enemy during `AttackState.WINDUP` (`z_index = -1`), fading in over `windup_duration`. |
| **AoE Slam Telegraph** | Mini-Bosses (`Orc`, `Beetles`, `Mushrooms`) | **Shader / `_draw()`** | Outer `max_radius` border ring + inner expanding fill circle showing exact timing before `Shockwave Slam` detonates. |
| **Heavy Slash Arc** | `Orc`, `Goblin` Backstep Strike | **Existing Sprite + Shader/Particles** | Reuse `SlashVisual` (`sword_attack_effect` in `scenes/player.tscn`) tinted by `ElementType` via `elemental_glow.gdshader`, plus a directional `GPUParticles2D` spark burst. |
| **Bite / Swoop / Horn Charge Trail** | `Spider`, `Bats`, `Ladybirds`, `Rhino/Stag Beetles` | **GPUParticles2D / Shader** | Brief `GPUParticles2D` dash dust/elemental trail during `AttackState.ATTACK` lunge + directional impact burst on hit. |
| **Spore Puff / Ooze Splash** | `Inkcap/Moss Mushroom`, `Slimes` | **GPUParticles2D + `_draw()`** | Expanding `_draw()` ring (reusing `SkillAoeRing` pattern) + radial `GPUParticles2D` droplets colored by `POISON` / `FIRE` / `ARCANE`. |

---

### 2.2 Monster Projectiles

| Projectile VFX | Used By | Classification | Implementation Details |
| :--- | :--- | :--- | :--- |
| **Goblin Arrow / Bolt** | `goblin_archer_desert`, `goblin_archer_dusk`, `goblin_archer_forest` (+ Spread Shot) | **New Sprite** + Particles | **1 shared `16x16` pixel arrow sprite** (`arrow_bolt.png`), rotated to velocity, tinted by `ElementType` (`PHYSICAL`, `ARCANE`, `POISON`, or variant element), with a `2x2` `GPUParticles2D` trail. |
| **Thrown Spinning Axe** | `Orc` Elite / Mini-Boss (Hybrid unlock) | **New Sprite** + Particles | **1 `16x16` pixel throwing axe sprite** (`thrown_axe.png`), rotated continuously in `_physics_process()`, with an elemental `GPUParticles2D` spin trail. |
| **Elemental Energy Bolt / Wisp** | `Mage`, `Ghost` family (`Ember`, `Bog`, `Shade`), Variant casters | **Shader + GPUParticles2D** | **0 new sprites.** Procedural `_draw()` glowing core + `elemental_glow.gdshader` + trailing `GPUParticles2D` sparks parameterized by `ElementType`. |
| **Dragon Fireball** | `DragonBoss` (`dragon_projectile.tscn`) | **Existing Scene + Particles** | **0 new sprites.** Keep existing `dragon_projectile.tscn` visual and attach a rising ember `GPUParticles2D` trail + fire impact burst on hit/wall collision. |

---

### 2.3 Elemental Hit & Death VFX

| VFX | Trigger | Classification | Implementation Details |
| :--- | :--- | :--- | :--- |
| **Elemental Hit Burst** | Any `DamagePacket` impact (`FIRE`, `ICE`, `LIGHTNING`, `POISON`, `ARCANE`, `PHYSICAL`) | **GPUParticles2D + `_draw()`** | **1 shared `ElementalHitBurst.tscn`:**<br>- `PHYSICAL`: crisp white-gold impact sparks.<br>- `FIRE`: rising orange-red embers.<br>- `ICE`: outward-scattering cyan shards.<br>- `LIGHTNING`: high-velocity yellow-white zig-zag sparks.<br>- `POISON`: heavy downward-dripping green droplets.<br>- `ARCANE`: swirling violet motes + mini `_draw()` ring. |
| **Elemental Death Nova** | Variant / Mini-Boss `Bat`, `Slime`, `Ladybird` on death | **GPUParticles2D + `_draw()`** | Expanding `_draw()` shockwave ring (`SkillAoeRing`-style) + radial `GPUParticles2D` burst matching the enemy's element. |
| **Floating Damage Numbers** | Any `DamageResult` | **UI / Tween (`Label`)** | Pixel-font popup colored by `ElementType`, scaled up (`1.25x`) for Crits, dimmed/smaller for Resisted, `"!"` for Weak. |

---

### 2.4 Status Effect VFX (Active on Enemy & Player)

| Status | Classification | Implementation Details |
| :--- | :--- | :--- |
| **Burn (`FIRE`)** | **Shader + GPUParticles2D** | Warm orange `status_tint` in `enemy_variant.gdshader` + continuous rising `1–2 px` ember `GPUParticles2D` while active; brief flash on each `0.5s` DoT tick. |
| **Chill / Freeze (`ICE`)** | **Shader + GPUParticles2D** | Pale cyan `status_tint` + slow-falling frost `GPUParticles2D`. On **Freeze** stun, shader applies a crystalline ice-tint/rim (`freeze_overlay = 1.0`) and pauses animation frame; shatters with `ICE` particles on expiry. |
| **Shock (`LIGHTNING`)** | **Shader + GPUParticles2D** | Rapid yellow-white `GPUParticles2D` arc sparks around the body + brief brightness pulse in `enemy_variant.gdshader` on application. |
| **Poison (`POISON`)** | **Shader + GPUParticles2D** | Toxic green `status_tint` + slow-rising `2x2` bubble `GPUParticles2D` above the target. |
| **Arcane Mark (`ARCANE`)** | **`_draw()` + GPUParticles2D** | Rotating violet `_draw()` rune/diamond ring under the target's feet (`z_index = -1`); detonates in a bright violet `GPUParticles2D` burst when triggered. |

---

### 2.5 Variant, Elite & Mini-Boss Auras

| VFX | Tier | Classification | Implementation Details |
| :--- | :--- | :--- | :--- |
| **Body Elemental Tint** | Elemental Variant, Elite, Mini-Boss | **Shader** | `enemy_variant.gdshader` shifts sprite midtones toward `variant_tint` while keeping dark outlines (`luminance < 0.15`) untouched. |
| **Ground Aura Ring** | Variant (subtle), Elite (medium), Mini-Boss (bold double-ring) | **`_draw()` + Shader** | `ElementalAura` (`Node2D` at `z_index = -1`) drawing a pulsing, pixel-crisp concentric ring under the enemy's feet, scaled with `scale_multiplier`. |
| **Ambient Aura Particles** | Elite, Mini-Boss | **GPUParticles2D** | Low-count (`6–12` particles) `GPUParticles2D` emitter attached to `ElementalAura` (embers, frost motes, static sparks, poison mist, or arcane runes). |
| **Mini-Boss Badge** | Mini-Boss | **New Sprite (1 tiny icon)** or `_draw()` | **1 `8x8` pixel crown icon** (`mini_boss_crown.png`) placed beside `EnemyHPBar` to distinguish Mini-Bosses at a glance. |

---

## 3. Lean Asset Summary (What Actually Needs Art vs. Code)

### New Hand-Drawn Sprites Needed (Only 3 Tiny Files!)
1. `assets/sprites/vfx/arrow_bolt.png` (`16x16`) — Shared by all `Goblin Archer` variants and elemental arrow infusions.
2. `assets/sprites/vfx/thrown_axe.png` (`16x16`) — Shared by `Orc` / melee bruiser Elite & Mini-Boss ranged axe throws.
3. `assets/sprites/ui/mini_boss_crown.png` (`8x8`) — Overhead HP bar badge for Mini-Bosses *(optional; can also be `_draw()`).*

### Shaders & Procedural VFX Components Needed (Zero Sprite Sheets)
1. `assets/shaders/enemy_variant.gdshader` — Variant tint + Status tint + Hit flash + Freeze overlay.
2. `assets/shaders/elemental_glow.gdshader` — Additive/rim pulse for energy bolts and telegraphs.
3. `scripts/vfx/elemental_hit_burst.gd` (`GPUParticles2D` + `_draw()` ring) — All 6 elemental hit impacts + death novas.
4. `scripts/vfx/elemental_aura.gd` (`Node2D` + `GPUParticles2D`) — Variant/Elite/Mini-Boss ground rings, ambient particles, and status particles.
5. `scripts/vfx/attack_telegraph.gd` (`Node2D` `_draw()`) — Lunge direction arrows and AoE slam warning circles.
