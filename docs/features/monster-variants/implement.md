# Feature: Monster Variants, Ranged/Hybrid AI & Encounter Packs

## Purpose
Implement the full monster roster behaviors, shader-based elemental variant/elite/mini-boss promotion, procedural auras, and dungeon encounter group data defined in `docs/monster_roster_and_variants.md`.

## Key Files
- **Variant Shader & Aura VFX:**
  - `assets/shaders/enemy_variant.gdshader` — Preserves dark pixel-art outlines while tinting midtones (`variant_tint`, `status_tint`, `hit_flash`, `freeze_overlay`).
  - `assets/shaders/elemental_glow.gdshader` — Additive/rim pulse for elemental projectiles.
  - `scripts/vfx/elemental_aura.gd` (`ElementalAura`) — Ground `_draw()` pulsing ring + `CPUParticles2D` pixels scaled for Variant (`1`), Elite (`2`), and Mini-Boss (`3`).
  - `scripts/vfx/attack_telegraph.gd` (`AttackTelegraph`) & `scripts/vfx/elemental_hit_burst.gd` (`ElementalHitBurst`) — Windup danger lines/AoE rings and 6-element hit particle bursts.
  - Pixel-art sprites: `assets/sprites/vfx/arrow_bolt.png` (`16x16`), `assets/sprites/vfx/thrown_axe.png` (`16x16`), `assets/sprites/ui/mini_boss_crown.png` (`8x8`).
- **Ranged/Hybrid AI & Projectiles:**
  - `scripts/enemy/enemy_projectile.gd` (`EnemyProjectile`) — Supports `ENERGY_ORB`, `ARROW`, and spinning `THROWN_AXE` styles with elemental `DamagePacket`s.
  - `scripts/enemy/enemy.gd` — Added `AttackMode` (`MELEE`, `RANGED`, `HYBRID`), `ranged_attack_range`, `preferred_min_range`, `projectile_speed`, `projectile_damage`, `projectile_style`, and `unlocked_extras` (`ranged_throw`, `spread_shot`, `shockwave_slam`, `death_nova`).
- **Variant Tiers & Applier:**
  - `scripts/enemy/enemy_variant_data.gd` (`EnemyVariantData`) — Added `Tier` (`NORMAL`, `ELEMENTAL_VARIANT`, `ELITE`, `MINI_BOSS`), `tint_strength`, and `unlocked_extras`.
  - `scripts/enemy/enemy_variant_applier.gd` (`EnemyVariantApplier`) — `roll_tier(floor_depth)`, `roll_and_apply(enemy, floor_depth, forced_tier)`, and `apply(enemy, variant)`.
  - `scripts/enemy/enemy_hp_bar.gd` — `set_mini_boss_badge()` for Mini-Bosses.
- **Roster Wiring & Encounter Data:**
  - `scripts/enemy/mage/mage.gd`, `scripts/dragon_boss.gd`, and 21 scenes in `scenes/enemies/` wired with default `ElementalProfile` and `AttackMode`.
  - `scripts/arena/encounter_slot.gd`, `scripts/arena/encounter_group_data.gd`, and `data/encounters/` (`tier1_cave_swarm.tres`, `tier2_venom_thicket.tres`, `tier3_arcane_squad.tres`, `tier4_miniboss_escort.tres`).
