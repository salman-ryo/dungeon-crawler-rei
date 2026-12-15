# Learning Guide: Elemental Damage System

## What Was Built
Instead of passing a single `int` when someone gets hit, attacks now send a **`DamagePacket`** through **`DamageResolver`**. This lets a single sword swing or spell deal **Physical + Elemental** damage at the same time, roll critical hits, check the target's resistances/weaknesses, and trigger status effects like **Burn**, **Chill/Freeze**, **Shock**, **Poison**, or **Arcane Mark**.

## How the Pieces Connect
1. **`ElementType` (`scripts/combat/element_type.gd`):** Defines the 6 elements (`PHYSICAL`, `FIRE`, `ICE`, `LIGHTNING`, `POISON`, `ARCANE`) and their colors/labels.
2. **`DamagePacket` & `DamageResolver` (`scripts/combat/`):**
   - `PlayerCombat` or `SkillExecutor` builds a `DamagePacket` with physical damage, elemental bonuses, crit chance, and any `StatusProcData` procs.
   - `Enemy.take_damage_packet()` (or `Player.take_damage_packet()`) passes that packet to `DamageResolver.resolve()`, which returns a `DamageResult` with the final damage and any procs that succeeded.
3. **`StatusEffectComponent` (`scripts/components/status_effect_component.gd`):**
   - Automatically added to both `Player` and `Enemy` in `_ready()`.
   - Tracks active timers and stacks for Burn (`0.5s` DoT), Poison (`0.75s` DoT), Chill (movement/attack slow), Freeze (stun), Shock (`+15%` damage taken), and Arcane Mark (detonates for bonus Arcane damage on skills/finishers).
4. **`ElementalProfile` & `EnemyVariantData`:**
   - Attach an `ElementalProfile` `.tres` to any `Enemy` in the Inspector to give it resistances/weaknesses (e.g., `-0.5` = takes `1.5x` damage, `0.5` = takes `0.5x` damage).
   - Attach or call `enemy.apply_variant(variant_data)` at spawn time to turn any base monster into a *Blazing*, *Frozen*, *Storm*, *Venomous*, or *Arcane* variant!

## How to Customize & Extend
- **Make a new Elemental Weapon:** Duplicate `data/items/weapons/ember_blade.tres`, change `attack_element`, `elemental_bonus_damage`, and `on_hit_procs` in the Inspector.
- **Add Elemental Resists to Armor/Rings:** Add a `StatModifier` entry on any `ItemData` `.tres` using `FIRE_RESIST`, `ICE_RESIST`, `LIGHTNING_RESIST`, `POISON_RESIST`, `ARCANE_RESIST`, or `ALL_RESIST` (e.g., `0.15` = `+15%`).
- **Create a New Enemy Variant:** Duplicate any `.tres` in `data/enemies/variants/`, tweak `tint_color`, `scale_multiplier`, `hp_multiplier`, and `elemental_profile`.
