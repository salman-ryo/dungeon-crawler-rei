# Guide: Player Attributes & Equipment System

## What Was Built
We separated the player's attributes and equipped gear into clean, reusable pieces:
1. **`StatModifier` (`scripts/components/stat_modifier.gd`)** — A small `Resource` that says *"add +3 to `MAX_HP`"* or *"add +2 to `ATTACK_DAMAGE`"*.
2. **`StatsComponent` (`scripts/components/stats_component.gd`)** — Stores the player's base stats and combines them with active `StatModifier`s from each equipment slot.
3. **`ItemData` & `WeaponData` (`scripts/items/`)** — `Resource` templates for creating weapons, armor, and rings as `.tres` files in `data/items/`.
4. **`PlayerEquipment` (`scripts/player/player_equipment.gd`)** — Tracks what is equipped in `WEAPON`, `ARMOR`, and `ACCESSORY` slots and tells `StatsComponent` to add or remove that slot's modifiers whenever you equip or unequip.

## How Equipping & Unequipping Works
Instead of doing `max_hp += 3` and `max_hp -= 3` manually (which can easily get out of sync), `StatsComponent` tracks modifiers **by slot key** (`&"equip_weapon"`, `&"equip_armor"`, `&"equip_accessory"`):
- **Equip `vitality_ring.tres` (`+3 MAX_HP`):** `PlayerEquipment` registers its modifiers under `&"equip_accessory"` and `StatsComponent` recalculates `5 + 3 = 8` Max HP.
- **Unequip `ACCESSORY`:** `PlayerEquipment` clears `&"equip_accessory"`, `StatsComponent` recalculates back to `5` Max HP, and `Player` clamps `hp = mini(hp, 5)` so your current HP never exceeds Max HP.
- **Swap weapons:** Equipping `heavy_axe.tres` while `iron_sword.tres` is equipped automatically replaces `&"equip_weapon"`'s modifiers and swaps `WeaponSprite` and swing timings.

## How to Create New Weapons or Items
1. In the Godot FileSystem dock, right-click `data/items/` (or `data/items/weapons/`) and choose **Create New → Resource**.
2. Pick **`WeaponData`** (for weapons) or **`ItemData`** (for armor/rings).
3. Fill in `id`, `display_name`, `slot`, and `stat_modifiers` (click **Add Element** → **New StatModifier**, pick `stat`, `op`, and `value`).
4. In code, call `player.equip_item(preload("res://data/items/your_item.tres"))` or `player.unequip_slot(ItemData.EquipSlot.WEAPON)`.
