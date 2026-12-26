# Feature Spec — Central Loot Management & Treasure Chest System

## Purpose
Centralize enemy item drops behind a two-stage percentile ARPG loot system (`LootManager` autoload + editable `.tres` `LootTable` resources) and physical rarity-tiered **Treasure Chests** (`TreasureChest`) dropped on monster defeat, inspired by **Arcuz 2**.

## Key Files
- `items/treasure_chest.tscn` & `items/treasure_chest.gd` (`TreasureChest`) — Physical 2-step ground chest with 5 rarity tiers (`Wooden`, `Emerald`, `Sapphire`, `Amethyst`, `Royal`), closed/open sprites, rarity beam/glow, particle sparkles, item reveal inside the open chest cavity, and gradual fade-out once emptied.
- `assets/art/props/treasure_chest/<tier>/` (`common`, `uncommon`, `rare`, `epic`, `legendary`) — `24×24` pixel-art `closed.png` & `open.png` sprites per chest tier.
- `items/rarity_config.gd` (`RarityConfig`) — Added chest tier display names, texture path resolvers, and chest beam heights (`get_chest_name`, `get_chest_closed_texture_path`, `get_chest_open_texture_path`, `get_chest_beam_height`).
- `loot/loot_entry.gd` — Single loot entry (`item`, `drop_chance_percent` `0..100%`, `weight`, `min_quantity..max_quantity`, `roll_affixes`).
- `loot/loot_table.gd` — Editable two-stage percentile table with `pick_entry_for_chest_rarity()` so higher-tier chests drop matching higher-tier items.
- `loot/loot_manager.gd` — Registered as autoload `LootManager` in `project.godot`. Loads default tier tables from `data/loot/` and exposes:
  - `roll_chest_drops()` & `spawn_chests_for_enemy()` — Rolls chest rarity & tier-matched single-item chests for monsters/bosses (non-boss enemies cap at `1` chest; bosses drop `min_rolls..max_rolls` scattered chests).
  - `roll_loot()` & `spawn_direct_loot()` — Direct `ItemDrop` spawning retained for destructible props (`DungeonProp`).
- `data/loot/`:
  - `tier_normal.tres` (`35%`, 1 roll, `60 / 25 / 10 / 4 / 1`)
  - `tier_elite.tres` (`75%`, 1–2 rolls, `35 / 35 / 20 / 8 / 2`)
  - `tier_mini_boss.tres` (`100%`, 2–3 rolls, `10 / 30 / 35 / 18 / 7`)
  - `tier_boss.tres` (`100%`, 2–4 rolls, `0 / 15 / 40 / 30 / 15`)
- `entities/enemies/enemy.gd` — `@export_group("Loot")` (`loot_table_override`, `bonus_loot_entries`, `loot_chance_multiplier`, `max_loot_chests`), spawning direct `GoldDrop` coins + `LootManager.spawn_chests_for_enemy()` on death.
- `entities/enemies/bosses/dragon_boss.gd` & `world/dungeon/procedural_subzone_room.gd` — Ensure floor bosses belong to `"bosses"` group (`SourceTier.BOSS`) for multi-chest drops.
- `core/audio/sfx_config.gd` — Registered `&"chest_drop"` and `&"chest_open"` under `AudioDefaults.SfxCategory.UI`.

## Behavior Notes
- **Gold vs. Items:** Defeated monsters continue dropping `GoldDrop` coins directly on the ground, while item drops spawn inside physical `TreasureChest` nodes (`1` item or item stack per chest). Destructible dungeon props (`clay_pot`, `wooden_crate`) still drop coins and `ItemDrop` pickups directly.
- **Enemy vs. Boss Chest Limits:** Normal, Elemental Variant, Elite, and Mini-Boss enemies drop at most **1 chest** (`max_loot_chests = -1` auto). Enemies with `2+` rolls (Elites/Mini-Bosses) roll multiple attempts and keep the highest chest rarity rolled. Bosses (`"bosses"` group) drop multiple chests scattered radially around the defeat point.
- **Two-Step Ground Interaction (`TreasureChest`):**
  1. Drops **closed** on the ground with solid prop-style foot collision (`StaticBody2D` `16×8` on `collision_layer = 1`), a bounce hop (safe-probed against `collision_mask = 1` walls/water), and an optional rarity beam. Interacting (`[G] <Tier> Chest`) pops the lid open, plays `&"chest_open"` + sparkles, and reveals the item sprite inside the open chest cavity.
  2. Interacting again (`[G] <Item>`) transfers the item into `PlayerInventory`. If the bag is full or overweight, `"Bag Full!"` / `"Too Heavy!"` displays and the chest remains open with its item intact. Once emptied, its foot collision disables and the chest fades out slowly (`0.85s`) before freeing itself.
- **Guaranteed Rarity Consistency:** `LootManager._roll_chest_for_rarity()` syncs the spawned chest's tier to the rolled item's rarity so a higher-tier chest always contains a matching-tier item (with rolled bonus affixes via `ItemRoller.roll_item_copy()` on equipment).
