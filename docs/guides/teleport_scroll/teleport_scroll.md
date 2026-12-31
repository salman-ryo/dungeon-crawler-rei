# Town Teleportation Scroll Guide

## What Was Built
The **Teleportation Scroll** (`data/items/consumables/teleport_scroll.tres`) is a consumable item you can use from your Inventory (`[I]` → **Use**, double-click, or right-click) while exploring a dungeon.

When used:
1. It checks that you are inside a dungeon and not locked in a boss fight.
2. It consumes 1 scroll, closes the inventory menu, and spawns a glowing `TeleportCircle` right under your feet.
3. It plays the same arcane pillar + ring departure animation (`TeleportWarpVFX.play_circle_departure`) as the town's Teleportation Circle, then cleans up the temporary dungeon circle.
4. You arrive back in Oakhaven Village directly on top of the town's permanent `TeleportCircle` (`SpawnPoints/TeleportCircleSpawn`).

Using the **Teleportation Circle** in town to warp to a dungeon floor also requires and consumes **1× Teleportation Scroll** upon confirming a destination.

For testing, new characters start with **3× Teleportation Scrolls** in their bag (`Player._grant_starter_teleport_scrolls()`).

## How It Works in Godot
- **Data-Driven Consumable (`ItemData.teleports_to_town`):** Instead of hardcoding an item ID check everywhere, `items/item_data.gd` exposes a boolean `@export var teleports_to_town: bool = false`. Any `.tres` consumable with this flag checked will automatically be usable from the bag and show its tooltip description.
- **Reusing `TeleportWarpVFX`:** `entities/player/player_consumables.gd` instantiates `world/props/teleport_circle.tscn` at the player's position and passes it to `TeleportWarpVFX.play_circle_departure()`, so the scroll shares the exact same visual choreography, shader dissolve, and audio as the permanent town circle.
- **Targeted Town Spawn (`TeleportCircleSpawn`):** `world/village/village.tscn` has a `Marker2D` named `TeleportCircleSpawn` placed at `(448, 412)`—the exact coordinates of `Portals/TeleportCircle`. `DungeonManager.escape_to_town_at_circle()` loads the village targeting that marker.

## How to Customize or Extend
- **Swap the Icon:** Replace `assets/art/items/consumables/teleport_scroll.png` with your own 16×16 pixel-art sprite (or edit it in Aseprite and export over the same path).
- **Tune Stack Size or Price:** Open `data/items/consumables/teleport_scroll.tres` in the Godot Inspector to adjust `max_stack`, `buy_price`, `weight`, or `consume_cooldown`.
- **Add to Shops or Loot Tables:** Reference `res://data/items/consumables/teleport_scroll.tres` in any `LootTable` or merchant inventory.
