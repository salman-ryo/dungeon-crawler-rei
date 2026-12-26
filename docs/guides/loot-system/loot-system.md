# Guide: Central Loot Management & Treasure Chest System

This guide explains how monster treasure chest drops and loot tables work in **Dungeon Hack & Slash**, and how to tune them without touching code.

---

## 1. How Monster Drops Work (Arcuz 2 Style)
- **Gold coins** still burst directly onto the ground when you defeat a monster and magnetize to you automatically.
- **Items** drop inside physical **Treasure Chests** (`items/treasure_chest.tscn`) on the ground:
  1. **Closed Chest:** Approach and press **Interact (`[G]`)** on the chest (`<Tier> Chest`) to pop it open.
  2. **Open Chest:** The chest opens right on the ground and displays the **item sprite sitting inside it**. Press **Interact (`[G]`)** again (`<Item>`) to pick it up.
  3. **Fade Out:** Once you take the item, the empty chest's collision disables and it fades away automatically. If your bag is full or too heavy, the chest stays open so you can make room and come back!

### Chest Rarity Tiers
Chests come in 5 tiers matching item rarity — the higher the chest tier, the better the item inside:
- **Common (`Wooden Chest`)** — Potions, starter iron/leather gear
- **Uncommon (`Emerald Chest`)** — Enhanced gear, rings, shields, Blessing Stones, Small Gems
- **Rare (`Sapphire Chest`)** — Rare weapons & Medium Elemental Gems
- **Epic (`Amethyst Chest`)** — Epic gear & Large Elemental Gems
- **Legendary (`Royal Chest`)** — Legendary weapons with max bonus affixes

Regular monsters, elites, and mini-bosses drop at most **1 chest** per kill, while **Bosses** can scatter **multiple chests** (`2–4` by default) around their defeat spot.

---

## 2. Where Drop Rates Live
All default drop tables live in `data/loot/`:
- `tier_normal.tres` — regular dungeon enemies (`35%` chance, `1` roll)
- `tier_elite.tres` — elite variants (`75%` chance, up to `2` rarity upgrade rolls, max `1` chest)
- `tier_mini_boss.tres` — mini-bosses (`100%` chance, up to `3` rarity upgrade rolls, max `1` chest)
- `tier_boss.tres` — bosses (`100%` chance, `2–4` chests, `0%` Common / `15%` Uncommon / `40%` Rare / `30%` Epic / `15%` Legendary)

Click any `.tres` file in the Godot FileSystem dock to edit its **percentages directly in the Inspector**.

---

## 3. How the Two-Stage Percentile Math Works
When an enemy dies:
1. **Stage 1 — Does a chest drop?**
   Rolls `drop_chance_percent` (`0.0` to `100.0%`) between `min_rolls` and `max_rolls` times. (For single-chest monsters with `max_rolls > 1`, passing multiple rolls upgrades the single chest to the highest rarity rolled.)
2. **Stage 2 — Which chest rarity drops?**
   Rolls against `common_percent`, `uncommon_percent`, `rare_percent`, `epic_percent`, and `legendary_percent`. (They're auto-normalized if they don't add up to 100%, though keeping them summing to `100` is easiest to read.)
   `LootTable.pick_entry_for_chest_rarity()` then picks a weighted item from `pool_entries` matching that chest's rarity.
3. **Guaranteed / Bonus Entries**
   Any entry inside `guaranteed_or_bonus_entries` (or an enemy's `bonus_loot_entries`) rolls its **own** `drop_chance_percent` independently — perfect for a `100%` boss key or `15%` rare trophy chest.

---

## 4. Customizing a Specific Enemy or Boss
On any `Enemy` node in the Inspector, under **Loot**:
- **`loot_table_override`** — Assign a custom `LootTable` `.tres` to completely replace the tier default for that enemy.
- **`bonus_loot_entries`** — Add extra `LootEntry` items (e.g., `dungeon_gate_key.tres` at `100.0%`) that roll alongside the normal table.
- **`loot_chance_multiplier`** — Quick scaling dial (`2.0` doubles drop chance, `0.5` halves it, `0.0` disables chest drops).
- **`max_loot_chests`** — Override how many chests that enemy can drop (`-1` uses tier default: `1` for normal/elite/mini-boss, unlimited up to table rolls for `"bosses"`).

---

## 5. Random Bonus Affixes & Custom Chest Art
- **Affixes:** Each `LootEntry` has `roll_affixes = true` by default. For **equipment**, `LootManager` duplicates the item via `ItemRoller.roll_item_copy()` and rolls bonus affixes matching its rarity — without modifying the `.tres` asset on disk. Set `roll_affixes = false` for potions, stones, keys, or fixed-stat items.
- **Art:** All 5 chest tiers live in `assets/art/props/treasure_chest/<tier>/` as `24×24` `closed.png` and `open.png` sprites. Replace any pair with custom pixel art of the same name to restyle a tier!
