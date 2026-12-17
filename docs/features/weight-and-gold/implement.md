# Weight & Gold System — Implementation Spec

## Purpose
Implements an *Arcuz 2*–inspired **Weight (Encumbrance)** and **Gold Economy** system:
- Every item has a `weight` and `buy_price` / `sell_price` (with quest-important items marked `is_quest_item = true` so they are weightless and unsellable).
- Carrying more than `100%` of `MAX_WEIGHT` proportionally reduces player movement speed (at `<= 99%`–`100%`, the player moves freely at `1.0x` speed).
- Defeated monsters drop collectible `GoldDrop` coins scaled by zone order, floor depth, and monster difficulty tier.

## Key Files
- `scripts/items/item_data.gd` — `weight`, `is_quest_item`, `buy_price`, `sell_price`, `get_unit_weight()`, `get_buy_price()`, `get_sell_price()`, `can_sell()`
- `scripts/components/stat_modifier.gd` & `scripts/components/stats_component.gd` — `Stat.MAX_WEIGHT`, `base_max_weight = 50.0`, `get_max_weight()`
- `scripts/player/player_progression.gd` — `+2.0` `MAX_WEIGHT` per `STR`
- `scripts/player/player_inventory.gd` — `weight_changed`, `get_bag_weight()`, `get_equipped_weight()`, `get_total_weight()`, `get_weight_move_speed_multiplier()`
- `scripts/player/player.gd` — applies `inventory.get_weight_move_speed_multiplier()` in `_physics_process()`
- `scenes/items/gold_drop.tscn` & `scripts/items/gold_drop.gd` — `Area2D` gold pickup with spawn hop, magnet pull, `&"gold_pickup"` SFX, and floating `+G` text
- `config/audio/sfx_config.gd` — `&"gold_pickup"` SFX entry
- `scripts/enemy/enemy_variant_data.gd` & `scripts/enemy/enemy.gd` — `gold_multiplier`, `gold_reward_min/max`, `_compute_gold_drop()`, `_spawn_gold_drops()`
- `scripts/ui/player_menu_ui.gd` & `scripts/ui/tabs/inventory_tab.gd` — Gold header readout, color-coded `WT` meter, and item `WT` / `Sell` details
