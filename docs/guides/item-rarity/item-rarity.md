# Guide: Item Category & Rarity System

This guide explains how items are categorized, colored, upgraded, and dropped in **Dungeon Hack & Slash**, and how to add your own items or swap placeholder sprites.

---

## 1. Two Separate Concepts: Category vs. Rarity
Every item (`ItemData` / `WeaponData`) has two independent fields:
- **`category`** — *What* the item is:
  - `EQUIPMENT` (weapons, armor, accessories)
  - `CONSUMABLE` (potions, scrolls, food)
  - `MATERIAL` (monster parts, ore, crafting drops)
  - `STONE` (upgrade/blessing/elemental stones)
  - `QUEST` (story/quest items — protected)
  - `KEY` (mandatory keys — protected)
- **`rarity`** — *How scarce/strong* it is:
  - `COMMON` (White) — 1 compose slot, 0 bonus affixes
  - `UNCOMMON` (Green) — 2 compose slots, 1 bonus affix
  - `RARE` (Blue) — 3 compose slots, 1–2 bonus affixes
  - `EPIC` (Purple) — 4 compose slots, 2 bonus affixes
  - `LEGENDARY` (Gold) — 5 compose slots, 2–3 bonus affixes

> **Tip:** Quest and Key items still have a `rarity` field under the hood, but automatically display **`QUEST`** / **`KEY`** tags in amber, weigh `0.0`, cannot be sold, and are skipped by **Deposit All** in the Stash Chest.

---

## 2. How to Add a New Tiered Weapon
1. Duplicate an existing `.tres` in `data/items/weapons/` (for example, `iron_sword.tres`).
2. Update:
   - `id` (unique `StringName`, e.g., `&"storm_sabre"`)
   - `display_name` & `description`
   - `category = 0` (`EQUIPMENT`), `slot = 1` (`WEAPON`)
   - `rarity` (`0`=Common .. `4`=Legendary)
   - `stat_modifiers` (add stronger `StatModifier` entries for higher rarities)
   - `compose_slots_max` (leave at `-1` to inherit the rarity default, or set `0` for fixed Set items)
3. **Swapping placeholder sprites later:** Open the `.tres` in the Godot Inspector and replace `weapon_texture` / `weapon_region_rect` / `icon` with your new art — no code changes required.

---

## 3. Spawning World Loot with Rarity Beams
Instance `res://items/item_drop.tscn`, call `drop.setup(item_resource, quantity)`, and add it to the current room. It automatically renders:
- A rarity-colored glow and vertical pixel beam (`Common` = none, `Uncommon` = low, `Legendary` = tall gold beam, `Quest/Key` = amber beacon).
- AudioManager drop/pickup chimes registered in `core/audio/sfx_config.gd`.

---

## 4. Rolling Bonus Affixes (Optional)
If you want a dropped piece of equipment to get random bonus affixes based on its fixed rarity:
```gdscript
const ItemRoller = preload("res://items/item_roller.gd")
var rolled_sword: ItemData = ItemRoller.roll_item_copy(base_sword_tres)
```
This duplicates the resource safely so the `.tres` file on disk is never modified. `PlayerEquipment` automatically applies both base `stat_modifiers` and `bonus_affixes` via `item.get_all_modifiers()`.

> **Elements & Gems:** Dropped weapons and rolled affixes intentionally do **not** include elements or elemental resists — those are reserved for the future gem-socketing system. Weapons can still carry strong core stats (`ATK`, `Max HP`, `Max MP`, `DEF`, `ATK SPD`, `Crit`, `SPD`) and optional `granted_skill_id` bonuses.
