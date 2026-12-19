# Feature Spec — Item Category & Rarity System

## Purpose
Establish a two-axis item architecture (**ItemCategory × Rarity**) inspired by Arcuz 2:
- **ItemCategory** defines *what* an item is (`EQUIPMENT`, `CONSUMABLE`, `MATERIAL`, `STONE`, `QUEST`, `KEY`).
- **Rarity** defines *how scarce/strong* it is (`COMMON`, `UNCOMMON`, `RARE`, `EPIC`, `LEGENDARY`), with **Set items** kept separate via `set_id` and **Quest/Key items** displaying dedicated protected override tags (`QUEST` / `KEY`).

## Key Files
- `items/rarity_config.gd` — Centralized palette, labels, default compose slots (`1/2/3/4/5`), bonus affix ranges, loot beam heights, SFX IDs, and `StatModifier` formatting.
- `items/item_affix_data.gd` — Lightweight Resource for bonus affixes attached to equipment.
- `items/item_roller.gd` — Non-destructive helper (`roll_item_copy`) that duplicates a base `.tres` and rolls bonus affixes matching its fixed rarity.
- `items/item_data.gd` — Core `ItemData` Resource with 5-tier `Rarity`, `ItemCategory`, `is_key_item`, `compose_slots_max`/`used`, `bonus_affixes`, and single-source-of-truth helpers.
- `items/item_drop.gd` & `items/item_drop.tscn` — World pickup with rarity glow, vertical pixel beam, quest/key beacon, and `AudioManager` chimes.
- `core/audio/sfx_config.gd` — Registered `loot_drop_common` .. `loot_drop_legendary` under `AudioDefaults.SfxCategory.UI`.
- `core/save/stash_manager.gd` — Explicit category-based sorting, filter matching (`all`, `gear`, `consumable`, `mats`, `key`), and `is_protected_item()` Deposit All protection.
- `entities/player/player_equipment.gd` — Applies `item.get_all_modifiers()` (base `stat_modifiers` + `bonus_affixes`).
- `ui/tabs/inventory_tab.gd`, `ui/tabs/inventory_slot.gd`, `ui/tabs/attributes_tab.gd`, `ui/stash_ui.gd`, `ui/stash_slot.gd` — Unified colors/tags, corner badges (`SET`, `QST`, `KEY`), filter tabs, and upgraded hover tooltips (stats, compose slots, bonus affixes).
- Sample tiered items:
  - `data/items/weapons/tempered_blade.tres` (Uncommon)
  - `data/items/weapons/frostfang_edge.tres` (Rare)
  - `data/items/weapons/cinder_reaver.tres` (Epic)
  - `data/items/weapons/blade_of_seven_seas.tres` (Legendary)
  - `data/items/consumables/health_potion_small.tres` (Consumable / Common)
  - `data/items/stones/blessing_stone.tres` (Stone / Uncommon)
  - `data/items/quest/dungeon_gate_key.tres` (Key Item / Protected)

## Rules & Behavior
- **Protected Items (`QUEST` / `KEY` / `is_quest_item` / `is_key_item`):** `0.0` weight, `0` buy/sell price, unsellable, excluded from `Deposit All`, and visually overridden with amber `QUEST`/`KEY` tags and beams.
- **Set Items (`set_id != &""`):** Displayed with a teal `SET` corner badge and default to `0` compose slots (fixed bonuses, Arcuz 2 style) unless explicitly overridden via `compose_slots_max`.
- **Single Source of Truth:** All UI panels and world drops read from `ItemData` / `RarityConfig`; no duplicated rarity color or name matches remain in UI tabs.
- **No Built-in Elements on Dropped/Tiered Weapons:** Rarity-ladder weapons and `ItemRoller`'s default affix pool intentionally omit elemental damage, resists, and elemental status procs (reserving elements for the future gem-socketing system). Instead, higher rarities roll stronger core attributes (`ATK`, `Max HP`, `Max MP`, `DEF`, `ATK SPD`, `Crit`, `SPD`) and support optional non-elemental `granted_skill_id` bonuses.
