# Learning Guide: Monster Variants & Ranged/Hybrid AI

## What Was Built
1. **Ranged & Hybrid Enemies (`AttackMode`):**
   - `Enemy` now supports `MELEE`, `RANGED` (keeps distance and fires `EnemyProjectile`), and `HYBRID` (fires projectiles at range, switches to melee up close).
   - `EnemyProjectile` draws crisp pixel-art arrows, spinning thrown axes, or elemental orbs and damages `Player` via `DamagePacket`.
2. **Variant, Elite & Mini-Boss Promotion (`EnemyVariantApplier`):**
   - Any base monster scene (like `orc.tscn` or `goblin_archer_forest.tscn`) can be promoted at spawn time with `EnemyVariantApplier.roll_and_apply(enemy, floor_depth)`.
   - Promoted monsters get an outline-preserving shader tint (`enemy_variant.gdshader`), a ground aura + particles (`ElementalAura`), scaled stats/size, a Mini-Boss badge on `EnemyHPBar`, and unlocked extra attacks (`ranged_throw`, `spread_shot`, `shockwave_slam`, `death_nova`).
3. **Encounter Group Packs (`EncounterGroupData`):**
   - Reusable `.tres` packs under `data/encounters/` tag enemies by `RoleTag` (`FRONTLINE`, `SWARMER`, `RANGED`, `ELEMENTAL_THREAT`, `MINI_BOSS`) and floor range (`min_floor`–`max_floor`) for future procedural dungeon rooms.

## How to Test or Customize
- **Promote any enemy in a scene:** Select an enemy in the Godot Inspector and assign `variant_data` to one of the `.tres` files in `data/enemies/variants/`, or call `EnemyVariantApplier.roll_and_apply(enemy, 6)` from a spawner script.
- **Add new encounter packs:** Duplicate any `.tres` in `data/encounters/` and swap `enemy_scene` / `role_tag` / `forced_tier` slots.
