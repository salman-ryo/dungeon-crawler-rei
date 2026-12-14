# Feature Spec: Inventory, Progression & Equipment UI

## Purpose
Provide an Arcuz 2–inspired RPG progression, inventory, and equipment UI system integrated with `StatsComponent` and `PlayerEquipment`, plus visible equipped weapon updates on the player character.

## Key Files
- `scripts/player/player_progression.gd` (`PlayerProgression`)
- `scripts/player/player_inventory.gd` (`PlayerInventory`)
- `scripts/player/player.gd` (`Player` wiring, `starting_inventory`, `gain_exp()`)
- `scripts/player/player_combat.gd` (`set_weapon()` visibility when equipped vs unequipped)
- `scripts/items/item_data.gd` (`max_stack`, `equip_tint`, `icon_path`, `get_display_icon()`)
- `scripts/enemy/enemy.gd` (`@export var exp_reward: int = 15`)
- `scripts/ui/inventory_ui.gd` & `scenes/ui/inventory_ui.tscn` (`InventoryUI`)
- `scenes/main.tscn` & `scripts/arena/main.gd` (HUD `LV`/`EXP`/`AP`/`SP` display + `toggle_inventory` handling)
- `project.godot` (`toggle_inventory` input action on `I` and `Tab`)
- `assets/sprites/items/` (`leather_vest.png`, `vitality_ring.png`) & `data/items/*.tres`

## Node Hierarchy
```text
Player (CharacterBody2D)
├── StatsComponent
├── PlayerEquipment
├── PlayerProgression
└── PlayerInventory

Main (Node2D)
└── UI (CanvasLayer)
    ├── PlayerLevelLabel / PlayerHPBar / PlayerHPLabel
    ├── PlayerMPBar / PlayerMPLabel / PlayerPointsLabel
    ├── BagButton
    └── InventoryUI (Control)
```

## Progression & Attributes (`PlayerProgression`)
- **Level 1 Defaults:** `level = 1`, `current_exp = 0`, `exp_to_next_level = 50 * level`, `skill_points = 1`, `attribute_points = 0`.
- **Per Level-Up:** `+1` `skill_points` (reserved for future Skill Tree), `+3` `attribute_points` (configurable via `@export var attribute_points_per_level`).
- **Allocatable Attributes (via Attribute Points):**
  - `STR`: `+1` Attack Damage per point
  - `AGI`: `+5` Move Speed, `+5%` Attack Speed, `+2%` Crit Chance per point
  - `VIT`: `+2` Max HP per point, `+1` Defense per 2 points
  - `INT`: `+1%` Crit Chance per point (ready for future MP/skill scaling)
- Syncs modifiers to `StatsComponent` under source `&"attributes"`.

## Inventory & Equipment Visuals
- `PlayerInventory` manages `max_slots = 16` slots (`{ "item": ItemData, "quantity": int }`), supporting stacking (`max_stack > 1`), slot swapping, `equip_from_slot()`, and `unequip_to_bag()`.
- `PlayerCombat.set_weapon(weapon)` displays `WeaponSprite` when a weapon is equipped and hides `WeaponSprite` when `weapon == null`.
- `Player._on_equipment_changed()` re-sheathes immediately when a weapon changes and applies optional `equip_tint` for `ARMOR`.
