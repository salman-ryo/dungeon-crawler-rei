# Weight & Gold System — Implementation Spec

## Purpose
Implements an *Arcuz 2*–inspired **Weight (Encumbrance)** and **Gold Economy** system:
- Every item has a `weight` and `buy_price` / `sell_price` (with quest-important items marked `is_quest_item = true` so they are weightless and unsellable).
- Carrying more than `100%` of `MAX_WEIGHT` proportionally reduces player movement speed (at `<= 99%`–`100%`, the player moves freely at `1.0x` speed).
- Defeated monsters drop collectible `GoldDrop` coins scaled by zone order, floor depth, and monster difficulty tier.

## Key Files
- `scripts/items/item_data.gd` — `weight`, `is_quest_item`, `buy_price`, `sell_price`, `get_unit_weight()`, `get_buy_price()`, `get_sell_price()`, `can_sell()`
- `scripts/components/stat_modifier.gd` & `scripts/components/stats_component.gd` — `Stat.MAX_WEIGHT`, `base_max_weight = 50.0`, `get_max_weight()`
- `entities/player/player_progression.gd` — `+2.0` `MAX_WEIGHT` per `STR`; `add_gold()` and `spend_gold(amount, play_sfx = true)` (plays `&"gold_spend"` via `AudioManager`)
- `entities/player/player_inventory.gd` — `weight_changed`, `get_bag_weight()`, `get_equipped_weight()`, `get_total_weight()`, `get_weight_move_speed_multiplier()`
- `entities/player/player.gd` — applies `inventory.get_weight_move_speed_multiplier()` in `_physics_process()`
- `items/gold_drop.tscn` & `items/gold_drop.gd` — `Area2D` gold pickup using `assets/art/items/coin_16x16.png` (`hframes = 15`, `0.65×` sprite scale, selecting static frames `0..3` and forming a 2–3 coin pile when `gold_amount >= 4`), spawn hop, magnet pull, `&"gold_pickup"` SFX, and floating `+G` text
- `core/audio/sfx_config.gd` — `&"gold_pickup"` and `&"gold_spend"` SFX entries (`res://assets/audio/sfx/ui/coin_collect.wav`)
- `ui/common/ui_icons.gd`, `ui/tabs/inventory_tab.gd`, & `ui/modals/stash_ui.gd` — `UiIcons.get_icon(&"gold")` slices frame `0` from `coin_16x16.png` for the Inventory Gold header (`14×14` `GoldIcon`) and Inventory/Stash item hover popups (`HoverPriceIcon` / `PriceIcon` + value)
