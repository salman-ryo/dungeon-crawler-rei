# Feature Spec: Town Teleportation Scroll

## Purpose
Allow the player to consume a **Teleportation Scroll** from their inventory while inside a dungeon (outside of active boss fights) to conjure a `TeleportCircle` beneath their feet, play the full `TeleportWarpVFX.play_circle_departure` animation, and warp one-way back to Oakhaven Village—arriving directly on top of the town's `TeleportCircle`.

## Files
- `assets/art/items/consumables/teleport_scroll.png` — 16×16 pixel-art scroll icon.
- `data/items/consumables/teleport_scroll.tres` — `ItemData` consumable resource (`id = &"teleport_scroll"`, `teleports_to_town = true`, `max_stack = 10`, `buy_price = 75`).
- `items/item_data.gd` — `@export var teleports_to_town: bool = false`, `is_usable_consumable()`, `get_consumable_summary_lines()`.
- `entities/player/player_consumables.gd` — `_try_use_town_teleport_scroll()` and `_begin_town_scroll_warp()`.
- `entities/player/player.gd` — `_grant_starter_teleport_scrolls()` grants 3 starter scrolls if not already present.
- `ui/tabs/inventory_tab.gd` — Closes `PlayerMenuUI` when `item.teleports_to_town` is consumed so the departure animation is visible.
- `world/dungeon/dungeon_manager.gd` — `escape_to_town_at_circle()` clears run state and loads `village.tscn` at `"TeleportCircleSpawn"`.
- `world/village/village.tscn` — `SpawnPoints/TeleportCircleSpawn` (`Marker2D` at `Vector2(448, 412)`).

- `world/props/teleport_circle.gd` & `ui/modals/zone_select_ui.gd` — Require and consume 1× `teleport_scroll` when activating the town `TeleportCircle` to warp to a dungeon floor.
- `entities/enemies/enemy.gd` — `_spawn_boss_teleport_scroll_drop()` drops 1× `teleport_scroll` as guaranteed boss loot on defeat.

## Required Behavior & Guards
1. **Usable Context (Dungeon → Town):** Only usable when `DungeonManager.is_in_dungeon == true`, `DungeonManager.boss_fight_active == false`, and `DungeonManager.is_warping == false`. Attempting to use it in town or during a boss fight shows floating feedback text and plays `&"altar_error"` without consuming the scroll.
2. **Consumption & UI:** Consumes 1 scroll from the bag slot, applies `consume_cooldown` (`1.5s`), and closes `PlayerMenuUI`.
3. **Departure & Arrival:** Disables player input, spawns `world/props/teleport_circle.tscn` inside the active room/zone at `player.global_position` (with `required_flag = &""` and prompt disabled), awaits `TeleportWarpVFX.play_circle_departure(player, temp_circle)`, frees `temp_circle` so no duplicate circle remains, sets `DungeonManager.pending_warp_style = TeleportWarpVFX.WarpStyle.CIRCLE`, and calls `DungeonManager.escape_to_town_at_circle()` to arrive on Oakhaven Village's `TeleportCircle`.
4. **Town → Dungeon Cost:** Interacting with `Portals/TeleportCircle` in town requires at least 1× `teleport_scroll` in the player's inventory and consumes 1 scroll upon confirming a destination in `ZoneSelectUI`.
