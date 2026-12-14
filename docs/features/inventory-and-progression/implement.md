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
- **Level 1 Defaults:** `level = 1`, `current_exp = 0`, `exp_to_next_level = 50 * level`, `skill_points = 1`, `attribute_points = 0`, starting attributes `STR = 5`, `AGI = 5`, `VIT = 5`, `INT = 5`.
- **Per Level-Up:** `+1` `skill_points`, `+5` `attribute_points` (configurable via `@export var attribute_points_per_level`), plus innate growth (`+10` Max HP, `+4` Max MP, `+1` ATK per level above 1).
- **Allocatable Attributes (linked to `StatsComponent` under source `&"attributes"`):**
  - `STR`: `+2` Attack Damage per point
  - `AGI`: `+3` Move Speed, `+2%` Attack Speed, `+1%` Crit Chance per point
  - `VIT`: `+15` Max HP, `+1` Defense per point
  - `INT`: `+6` Max MP, `+1%` Crit Chance per point (and scales `Arcane Bolt` / `Frost Nova` in `SkillExecutor`)

## Inventory & Equipment Visuals
- `PlayerInventory` manages `max_slots = 16` slots (`{ "item": ItemData, "quantity": int }`), supporting stacking (`max_stack > 1`), slot swapping, `equip_from_slot()`, and `unequip_to_bag()`.
- `PlayerCombat.set_weapon(weapon)` displays `WeaponSprite` when a weapon is equipped and hides `WeaponSprite` when `weapon == null`.
- `Player._on_equipment_changed()` re-sheathes immediately when a weapon changes and applies optional `equip_tint` for `ARMOR`.
