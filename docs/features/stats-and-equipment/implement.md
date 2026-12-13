# Feature Spec: Stats & Equipment System

## Purpose
Provide a modular attribute system (`StatsComponent` + `StatModifier`) for the player and a resource-driven equipment system (`ItemData`, `WeaponData`, `PlayerEquipment`) so equipping or unequipping weapons and gear cleanly adds and removes attributes.

## Files
- `scripts/components/stat_modifier.gd` (`StatModifier` `Resource`)
- `scripts/components/stats_component.gd` (`StatsComponent` `Node`)
- `scripts/items/item_data.gd` (`ItemData` `Resource`)
- `scripts/items/weapon_data.gd` (`WeaponData` `Resource` extending `ItemData`, with `WeaponType` & `combo_steps`)
- `scripts/items/attack_step_data.gd` (`AttackStepData` `Resource` for per-hit motion, timing, gap, lunge, and knockback)
- `scripts/player/player_equipment.gd` (`PlayerEquipment` `Node`)
- `scenes/player.tscn` (`StatsComponent`, `PlayerEquipment` child nodes)
- `scripts/player/player.gd`, `scripts/player/player_combat.gd`, `scripts/arena/main.gd`
- `data/items/` (`weapons/iron_sword.tres`, `weapons/heavy_axe.tres`, `vitality_ring.tres`, `leather_vest.tres`)

## Node Hierarchy (`scenes/player.tscn`)
```text
Player (CharacterBody2D)
├── ...
├── StatsComponent (Node)
└── PlayerEquipment (Node)
```

## Core Attributes (`StatModifier.Stat`)
- `MAX_HP` (int, clamped `>= 1`)
- `ATTACK_DAMAGE` (int, clamped `>= 1`)
- `MOVE_SPEED` (float, clamped `>= 0.0`)
- `DEFENSE` (int, clamped `>= 0`)
- `ATTACK_SPEED` (float, multiplier for attack cooldown, clamped `>= 0.1`)
- `CRIT_CHANCE` (float, clamped `0.0..1.0`)

## Required Behavior
1. `StatsComponent` computes `effective = (base + sum_flat) * max(0.0, 1.0 + sum_percent)` from source-keyed modifier arrays (`&"equip_weapon"`, `&"equip_armor"`, `&"equip_accessory"`).
2. `PlayerEquipment.equip(item)` replaces any existing item in `item.slot`, applies `item.stat_modifiers` to `StatsComponent`, and emits `equipment_changed(slot, new_item, old_item)`.
3. `PlayerEquipment.unequip(slot)` removes the item and clears that slot's modifiers from `StatsComponent`.
4. When `MAX_HP` changes, `Player` keeps current `hp` unchanged on equip, clamps `hp = mini(hp, new_max_hp)` on unequip, and emits `health_changed(hp, new_max_hp)` so the HUD updates immediately.
5. When a `WeaponData` is equipped or unequipped, `PlayerCombat.set_weapon()` updates `WeaponSprite` texture/region and resets the combo index. All `WeaponType.SWORD` weapons default to a 5-hit combo (`SLASH_CW` → `SLASH_CCW` → gap → `SLASH_CW` → `SLASH_CCW` → gap → forward-lunge `THRUST` finisher with `1.5x` damage and `2.2x` knockback).
6. `Player.take_damage()` mitigates incoming damage using `maxi(1, amount - stats.get_defense())`.
