# Feature Spec — Central Loot Management System

## Purpose
Centralize enemy item drops behind a two-stage percentile ARPG loot system (`LootManager` autoload + editable `.tres` `LootTable` resources) with optional per-enemy overrides, independent guaranteed/bonus drops, and automatic bonus affix rolling on dropped equipment.

## Key Files
- `loot/loot_entry.gd` — Single loot entry (`item`, `drop_chance_percent` `0..100%`, `weight`, `min_quantity..max_quantity`, `roll_affixes`).
- `loot/loot_table.gd` — Editable two-stage percentile table:
  - **Stage 1:** `drop_chance_percent` (`0..100%`) rolled `min_rolls..max_rolls` times.
  - **Stage 2:** Rarity tier percentages (`common_percent`, `uncommon_percent`, `rare_percent`, `epic_percent`, `legendary_percent` — auto-normalized if sum ≠ 100%) select a rarity bucket, then a weighted item is picked from `pool_entries` (falling back gracefully to the nearest lower populated tier if empty).
  - **Guaranteed / Bonus Entries:** Each item in `guaranteed_or_bonus_entries` rolls its own independent `0..100%` chance (e.g., `100%` boss key drop).
- `loot/loot_manager.gd` — Registered as autoload `LootManager` in `project.godot`. Loads default tier tables from `data/loot/` and exposes `roll_loot()` and `spawn_loot_for_enemy()`.
- `data/loot/`:
  - `tier_normal.tres` (`35%`, 1 roll, `60 / 25 / 10 / 4 / 1`)
  - `tier_elite.tres` (`75%`, 1–2 rolls, `35 / 35 / 20 / 8 / 2`)
  - `tier_mini_boss.tres` (`100%`, 2–3 rolls, `10 / 30 / 35 / 18 / 7`)
  - `tier_boss.tres` (`100%`, 2–4 rolls, `0 / 15 / 40 / 30 / 15`)
- `entities/enemies/enemy.gd` — Added `@export_group("Loot")` (`loot_table_override`, `bonus_loot_entries`, `loot_chance_multiplier`) and `_spawn_item_drops()` called on death.

## Behavior Notes
- Dropped equipment with `roll_affixes = true` calls `ItemRoller.roll_item_copy()` so `.tres` resources on disk are never mutated. Set items and non-equipment remain untouched.
- Default rolled affixes and rarity-ladder weapon drops contain **no elements** (reserved for future gem socketing) — only core RPG attributes and optional `granted_skill_id` bonuses.
- Spawned pickups use `res://items/item_drop.tscn` so rarity beams, quest/key beacons, and `AudioManager` chimes trigger automatically.
