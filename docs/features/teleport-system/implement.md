# Teleportation Circle System — Implementation Spec

## Purpose
Allows the player to teleport directly from Oakhaven Town Square to **Floor 1** of any unlocked dungeon zone via a dedicated ground Teleportation Circle, while keeping the cliffside `DungeonPortal` as a direct Zone 1 (`Cavern`) entrance.

## Files
- `assets/art/props/teleport_circle/teleport_circle.png` — `48×48` pixel-art 2.5D arcane rune circle (drawn via Aseprite MCP).
- `world/props/teleport_circle.tscn` / `world/props/teleport_circle.gd` — `TeleportCircle` (`Area2D`, `z_index = -3`) with pulsing glow, `InteractPromptComponent` (`[G] Teleport`, `ColorVariant.PORTAL`), quest gate check (`received_starter_gear`, bypassed by `DevTools`), and `ZoneSelectUI` launch.
- `world/village/village.tscn` — Places `TeleportCircle` under `Portals` at `(448, 412)` in Town Square.
- `world/props/zone_portal.gd` — Adds `@export var open_zone_selector: bool = false` so `DungeonPortal` enters Zone 1 directly.
- `world/dungeon/dungeon_manager.gd` — Auto-registers default zones (`zone_1_cavern.tres`, `zone_2_venom_thicket.tres`, `zone_3_hell.tres`) in `_ready()` and unlocks `active_zone.next_zone` in `on_boss_defeated()`.
- `ui/modals/zone_select_ui.tscn` / `ui/modals/zone_select_ui.gd` — Styled `PlayerMenuTheme` modal listing **only currently unlocked zones** and warping to Floor 1 of the chosen zone.

## Required Behavior
- Standing inside `TeleportCircle` shows `[G] Teleport`; pressing `G` opens `ZoneSelectUI` with unlocked zones only (starting with `Zone 1: Cavern — Floor 1`, adding `Zone 2: Venom Thicket` and `Zone 3: Hell` as bosses are defeated).
- Selecting a zone calls `DungeonManager.enter_zone_from_town(zone)` which always generates and enters **Floor 1** of that zone.
- `DungeonPortal` at `(1184, 114)` continues to enter Zone 1 (`Cavern`) directly.
