# Weight & Gold System Guide

## What Was Built
1. **Item Weight & Encumbrance:** Every item in `data/items/` now has a `weight` (and `is_quest_item` for weightless quest items). Your total carried weight is the sum of your bag items plus equipped gear.
   - Up to `100%` capacity (including `99%`), you move at full speed.
   - Above `100%`, your movement speed decreases proportionally (floored at `25%` speed) and `InventoryTab` highlights `OVERWEIGHT`.
   - Investing attribute points into **STR** increases your max carry weight by `+2.0` per point.
2. **Gold Drops & Item Pricing:**
   - Monsters drop `GoldDrop` coins on death. The amount scales with **Zone Order**, **Floor Depth**, and **Monster Difficulty Tier** (`NORMAL`, `ELEMENTAL_VARIANT`, `ELITE`, `MINI_BOSS`).
   - Items have `buy_price` and `sell_price` (defaulting to `40%` of `buy_price`) ready for the future Shop UI.

## How to Customize
- **Tune Item Weight/Price:** Open any `.tres` file under `data/items/` in the Godot Inspector and edit `weight`, `buy_price`, `sell_price` (`-1` = auto 40%), or `is_quest_item`.
- **Replace the Gold Sprite:** Assign your custom `16x16` sprite to `Sprite2D.texture` in `scenes/items/gold_drop.tscn` (currently uses a procedural fallback coin texture if `texture` is null).
