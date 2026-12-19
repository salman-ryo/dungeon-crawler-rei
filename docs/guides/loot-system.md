# Guide: Central Loot Management System

This guide explains how to tune enemy item drop rates in **Dungeon Hack & Slash** without touching code.

---

## 1. Where Drop Rates Live
All default drop tables live in `data/loot/`:
- `tier_normal.tres` — regular dungeon enemies (`35%` chance, `1` roll)
- `tier_elite.tres` — elite variants (`75%` chance, `1–2` rolls)
- `tier_mini_boss.tres` — mini-bosses (`100%` chance, `2–3` rolls)
- `tier_boss.tres` — bosses (`100%` chance, `2–4` rolls)

Click any `.tres` file in the Godot FileSystem dock to edit its **percentages directly in the Inspector**.

---

## 2. How the Two-Stage Percentile Math Works
When an enemy dies:
1. **Stage 1 — Does anything drop?**
   Rolls `drop_chance_percent` (`0.0` to `100.0%`) between `min_rolls` and `max_rolls` times.
2. **Stage 2 — Which rarity drops?**
   Rolls against `common_percent`, `uncommon_percent`, `rare_percent`, `epic_percent`, and `legendary_percent`. (They're auto-normalized if they don't add up to 100%, though keeping them summing to `100` is easiest to read.)
   Then it picks a random item of that rarity from `pool_entries` using each entry's `weight`.
3. **Guaranteed / Bonus Entries**
   Any entry inside `guaranteed_or_bonus_entries` (or an enemy's `bonus_loot_entries`) rolls its **own** `drop_chance_percent` independently — perfect for a `100%` boss key or `15%` rare trophy drop.

---

## 3. Customizing a Specific Enemy or Boss
On any `Enemy` node in the Inspector, under **Loot**:
- **`loot_table_override`** — Assign a custom `LootTable` `.tres` to completely replace the tier default for that enemy.
- **`bonus_loot_entries`** — Add extra `LootEntry` items (e.g., `dungeon_gate_key.tres` at `100.0%`) that roll alongside the normal table.
- **`loot_chance_multiplier`** — Quick scaling dial (`2.0` doubles drop chance, `0.5` halves it).

---

## 4. Random Bonus Affixes on Dropped Gear
Each `LootEntry` has `roll_affixes = true` by default. For **equipment**, `LootManager` duplicates the item via `ItemRoller.roll_item_copy()` and rolls bonus affixes matching its rarity — without modifying the `.tres` asset on disk. Set `roll_affixes = false` for potions, stones, keys, or fixed-stat items.
