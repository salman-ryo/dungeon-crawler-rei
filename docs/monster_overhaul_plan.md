# Monster & Elemental Combat Overhaul — Master Implementation Plan

> **Status:** Planning & Design Document (No game code modified yet)  
> **Synthesizes:**
> - [`docs/elemental_system_plan.md`](elemental_system_plan.md) (Elemental damage, resistances, statuses, player gear/skills)
> - [`docs/monster_roster_and_variants.md`](monster_roster_and_variants.md) (29-monster classification, variant/mini-boss modifiers, dungeon mob groups)
> - [`docs/monster_vfx_plan.md`](monster_vfx_plan.md) (Shaders, `GPUParticles2D`, `_draw()` telegraphs/auras, 3 lean sprites)

---

## Implementation Order Overview

The overhaul is ordered by **strict technical dependencies** so the game remains playable and testable at the end of every single stage:

```
Stage 1: Elemental Damage Core & Resolver
   │
   ▼
Stage 2: Resistances, Profiles & StatusEffectComponent
   │
   ▼
Stage 3: Monster Attack Types (Ranged & Hybrid AI)
   │
   ▼
Stage 4: Lean VFX, Shaders & 3 Projectile/Badge Sprites
   │
   ▼
Stage 5: Variant, Elite & Mini-Boss Modifier System
   │
   ▼
Stage 6: Player Weapons, Skills & UI Feedback
   │
   ▼
Stage 7: Encounter Group Data & Dungeon Tier Wiring
```

---

## Stage 1: Elemental Damage Core & Resolver
*Source: [`elemental_system_plan.md`](elemental_system_plan.md) — Phase 1*

1. Create `scripts/combat/element_type.gd` (`PHYSICAL`, `FIRE`, `ICE`, `LIGHTNING`, `POISON`, `ARCANE`, plus color/label metadata).
2. Create `scripts/combat/status_proc_data.gd`, `damage_packet.gd`, `damage_result.gd`, and `damage_resolver.gd` (crit roll, physical `DEF` mitigation, elemental resist/weakness multiplier, proc roll).
3. Add `take_damage_packet(packet: DamagePacket) -> DamageResult` to `Enemy` (`scripts/enemy/enemy.gd`) and `Player` (`scripts/player/player.gd`), keeping `take_damage(amount, ...)` as a backward-compatible `PHYSICAL` wrapper.
- **Gate:** Run project via Godot MCP; existing combat works identically with 0 errors.

---

## Stage 2: Resistances, `ElementalProfile` & `StatusEffectComponent`
*Source: [`elemental_system_plan.md`](elemental_system_plan.md) — Phases 2 & 3*

1. Create `scripts/combat/elemental_profile.gd` (`@tool Resource`) and starter `.tres` profiles in `data/combat/profiles/`.
2. Extend `StatModifier.Stat` and `StatsComponent` (`scripts/components/stat_modifier.gd`, `stats_component.gd`) with elemental damage bonuses and resistances (`*_DAMAGE`, `*_RESIST`, `ALL_RESIST`).
3. Create `scripts/components/status_effect_component.gd` (`BURN`, `CHILL`, `FREEZE`, `SHOCK`, `POISON`, `ARCANE_MARK`) and attach it to both `Enemy` and `Player`.
4. Replace `Enemy._slow_timer` / `_slow_multiplier` with `StatusEffectComponent` (keeping `apply_slow()` as a `CHILL` wrapper), and pause `Enemy` AI while `is_stunned()`.
5. Assign default `ElementalProfile` resources to the 29 existing monsters (`slime_acid` -> `POISON`, `slime_ember` -> `FIRE`, `dragon_boss` -> `FIRE` + Freeze-stun immunity, etc.).
- **Gate:** Verify Burn/Poison DoT ticks, Chill/Freeze, Shock interrupt, and elemental weakness/resistance math in-game.

---

## Stage 3: Monster Attack Types (Ranged & Hybrid AI)
*Source: [`monster_roster_and_variants.md`](monster_roster_and_variants.md) — Section 1 & 2.4*

1. Create a reusable `scripts/enemy/enemy_projectile.gd` (supports `DamagePacket`, piercing/non-piercing, spin rotation for thrown axes, and wall collision).
2. Add an `AttackMode` (`MELEE`, `RANGED`, `HYBRID`) and optional `RangedAttackConfig` to `scripts/enemy/enemy.gd` (or a modular `EnemyAttackController` helper):
   - **Ranged:** Keeps preferred distance, enters `WINDUP`, fires `EnemyProjectile` (used by `Goblin Archer` family, `Mage`, `Ember Ghost`).
   - **Hybrid:** Uses ranged attack at mid-range and melee/backstep at close range (used by `Bog Ghost`, `Shade Ghost`, `Inkcap Mushroom`, and promoted `HYBRID` Elites/Mini-Bosses).
   - **AoE Slam Module:** Reusable telegraphed `SkillAoeRing`-style slam for Mini-Bosses.
3. Update `Mage` (`scripts/enemy/mage/mage.gd`), `Goblin Archer` scenes, and `Ghost` scenes with their assigned `AttackMode` and default `ElementType`.
- **Gate:** Verify `Goblin Archer` fires arrows, `Mage` fires `ARCANE` bolts, `DragonBoss` fires `FIRE` projectiles, and melee enemies still lunge cleanly.

---

## Stage 4: Lean VFX, Shaders & 3 Sprites
*Source: [`monster_vfx_plan.md`](monster_vfx_plan.md) — Sections 2 & 3*

1. Add the **3 minimal pixel-art sprites**:
   - `assets/sprites/vfx/arrow_bolt.png` (`16x16`)
   - `assets/sprites/vfx/thrown_axe.png` (`16x16`)
   - `assets/sprites/ui/mini_boss_crown.png` (`8x8`)
2. Create the **2 reusable shaders**:
   - `assets/shaders/enemy_variant.gdshader` (outline-preserving `variant_tint`, `status_tint`, `hit_flash`, `freeze_overlay`).
   - `assets/shaders/elemental_glow.gdshader` (energy bolts, telegraphs, ground rings).
3. Create the **3 procedural VFX components** (using a shared `2x2` white pixel particle texture + `_draw()`):
   - `scripts/vfx/attack_telegraph.gd` (lunge arrows + AoE slam warning rings during `WINDUP`).
   - `scripts/vfx/elemental_hit_burst.gd` (all 6 elemental hit impacts + death novas).
   - `scripts/vfx/elemental_aura.gd` (Variant/Elite/Mini-Boss ground rings, ambient particles, and active status particles).
4. Wire `dragon_projectile.tscn` and `EnemyProjectile` to `elemental_glow.gdshader` + `GPUParticles2D` trails.
- **Gate:** Visually verify telegraphs, elemental hit bursts, status particles, and shader flashes at `639x270` (`Nearest` filtering) with 0 freed-lambda errors.

---

## Stage 5: Variant, Elite & Mini-Boss Modifier System
*Source: [`monster_roster_and_variants.md`](monster_roster_and_variants.md) — Section 2*

1. Create `scripts/enemy/elemental_infusion_data.gd` (`@tool Resource` per element: prefix, shader tint, aura color, `ElementalProfile`, bonus elemental ratio, on-hit `StatusProcData`).
2. Create `scripts/enemy/enemy_variant_data.gd` (`@tool Resource` per tier: `Variant`, `Elite`, `Mini-Boss` scale, HP/DMG/SPD/EXP multipliers, `super_armor`, `unlocked_attacks`).
3. Create `scripts/enemy/enemy_variant_applier.gd` to apply tier + infusion at spawn time (attaches `enemy_variant.gdshader`, scales sprite/collision/HP-bar offset, spawns `ElementalAura`, unlocks `Ranged Axe Throw` / `Shockwave Slam` / `3-Way Spread`, updates nameplate + crown badge).
- **Gate:** Spawn a base `Orc` and `Goblin Archer` as Elemental Variants, Elites, and Elemental Mini-Bosses in `arena.tscn` / `room_1.tscn` and verify tinting, scale, aura, extra attacks, and rewards.

---

## Stage 6: Player Weapons, Skills & UI Integration
*Source: [`elemental_system_plan.md`](elemental_system_plan.md) — Phases 4 & 5*

1. Update `WeaponData` (`scripts/items/weapon_data.gd`) and `PlayerCombat` (`scripts/player/player_combat.gd`) to roll `CRIT_CHANCE`, build `DamagePacket`s with weapon element/procs + `StatsComponent` elemental bonuses, and spawn `ElementalHitBurst`.
2. Update `SkillData`, `SkillExecutor`, `SkillProjectile`, and `SkillAoeRing` to send elemental `DamagePacket`s (`Frost Nova` -> `ICE`, `Arcane Bolt`/`Surge` -> `ARCANE`, `Tempest Rush` -> `LIGHTNING`).
3. Add `scripts/vfx/floating_damage_number.gd` (element-colored, crit-scaled, weak/resist tags) and status icon badges on `EnemyHPBar` + Player HUD.
4. Update `AttributesTab` & `InventoryTab` in `PlayerMenuUI` to display elemental damage bonuses, resistances, and weapon procs.
- **Gate:** Full end-to-end combat loop test with elemental weapons, skills, floating numbers, and status indicators.

---

## Stage 7: Encounter Group Data & Dungeon Tier Wiring
*Source: [`monster_roster_and_variants.md`](monster_roster_and_variants.md) — Section 4*

1. Create `scripts/arena/encounter_group_data.gd` (`@tool Resource` with `RoleTag`, `min_floor`/`max_floor`, `biome_tags`, `EncounterSlot`s, and `mini_boss_rule`).
2. Author starter `EncounterGroupData` `.tres` packs for Tiers 1–4 under `data/encounters/` so the future `procedural-dungeon` generator can query them directly.
3. Update `docs/STATE_TRACKER.md`, `docs/features/`, and `docs/guides/` per `AGENTS.md` as each stage completes.
