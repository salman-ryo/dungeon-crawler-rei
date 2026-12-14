# Guide: Inventory, Progression & Equipment UI

## What Was Built
We added an **Arcuz 2–inspired** RPG progression and inventory system on top of `StatsComponent` and `PlayerEquipment`:
1. **Leveling, EXP, Skill Points & Attribute Points** (`scripts/player/player_progression.gd`)
2. **16-Slot Inventory Bag** (`scripts/player/player_inventory.gd`)
3. **Visible Equipped Weapons** (`scripts/player/player_combat.gd`)
4. **Top-Left HUD & Toggleable Character/Bag Window** (`scenes/main.tscn`, `scenes/ui/inventory_ui.tscn`)

---

## How the Pieces Work Together

### 1. Skill Points vs. Attribute Points (`PlayerProgression`)
- **Skill Points (`skill_points`)**: You start at **Level 1 with 1 Skill Point** (`starting_skill_points = 1`) and gain `+1` per level-up. These are **saved for the future Skill Tree** and are displayed in the HUD and Character sheet.
- **Attribute Points (`attribute_points`)**: On each level-up, you gain **3 Attribute Points** (`attribute_points_per_level = 3`). You spend these on `STR`, `AGI`, `VIT`, and `INT` using the `+` buttons in the Character & Bag window (`[I]` or `Tab`).
- Whenever you allocate a point, `PlayerProgression._sync_stats()` pushes a `StatModifier` list into `StatsComponent` under the source key `&"attributes"`, keeping equipment bonuses (`&"equip_weapon"`, etc.) and attribute bonuses cleanly separated.

### 2. Inventory & Equipping (`PlayerInventory`)
- `PlayerInventory` holds 16 slots (`max_slots = 16`).
- Clicking a bag item selects it and shows its stats in the bottom **Details** panel; clicking it again (or pressing **Equip**) calls `equip_from_slot(index)`, which swaps it with whatever is currently in `PlayerEquipment`.
- Clicking an equipped slot (`WPN`, `ARM`, `ACC`) inspects it; clicking again (or pressing **Unequip**) moves it back into the bag.

### 3. Seeing Equipped Items on the Player
- `PlayerCombat.set_weapon(weapon)` updates `$MeleePivot/Marker2D/WeaponSprite` with the equipped `WeaponData`'s texture and region—and **hides** `WeaponSprite` when no weapon is equipped.
- `Player._on_equipment_changed()` immediately calls `_combat.sheathe(facing_dir)` so weapon swaps appear on your hero's back right away.

---

## How to Customize & Extend
- **Tune EXP & Points:** Select `Player/PlayerProgression` in `scenes/player.tscn` and adjust `base_exp_to_level`, `attribute_points_per_level`, or `skill_points_per_level` in the Inspector.
- **Change Enemy EXP:** Select any enemy scene (e.g. `orc.tscn`, `mage.tscn`) and adjust `exp_reward` in the Inspector.
- **Add New Items:** Create a new `.tres` resource extending `ItemData` or `WeaponData` under `data/items/`, set its `icon` (or `icon_path`), `slot`, `rarity`, and `stat_modifiers`, and add it to `Player.starting_inventory` to test!
