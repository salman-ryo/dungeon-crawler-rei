# Feature: Arcuz 2–Style Procedural Dungeon System

## Purpose
Provide a modular, data-driven procedural dungeon system with discrete room-to-room transitions, flexible Zone/Biome theming, smart multi-shape subzones (`A`–`E`, `N >= 2`), locked boss arenas, elemental/scaled monster spawning, and a compact HUD minimap.

## Key Files
- **Resources (`resources/dungeon/`):**
  - `zone_biome_data.gd` (`ZoneBiomeData`) — Zone identity, subzone bounds (`2..5`), smart room size/shape bounds, swappable `TileSet`/atlas coords/props/ambient tint, encounter groups, elemental variant pools, and boss/mini-boss scenes.
  - `subzone_node_data.gd` (`SubzoneNodeData`) — Runtime graph node (`grid_pos`, `label`, `RoomType`, `RoomShape`, `room_tile_size`, `connections`, `room_seed`, `visited`, `cleared`, `boss_defeated`, `remaining_enemies_data`).
- **Generation & Management (`systems/dungeon/`):**
  - `dungeon_generator.gd` (`DungeonGenerator`) — Generates connected 2D grid graphs (`N >= 2`), BFS-ordered `A..E` labels, `BOSS` designation, and deterministic `room_seed`s.
  - `dungeon_manager.gd` (`DungeonManager` autoload) — Manages `unlocked_zone_ids`, `active_zone`, `subzone_graph`, `current_grid_pos`, `boss_fight_active`, `on_boss_defeated()`, and `force_escape_to_town()` (for Teleport Stone escape/boss reset).
- **Scenes & Room Builder:**
  - `scenes/zones/dungeon/procedural_dungeon.tscn` + `scripts/arena/procedural_dungeon.gd`
  - `scenes/zones/dungeon/procedural_subzone_room.tscn` + `scripts/arena/procedural_subzone_room.gd`
  - `scripts/arena/directional_door.gd` (`DirectionalDoor`)
  - `scripts/enemy/enemy_variant_applier.gd` (`roll_tier_for_zone`, `pick_variant_for_zone`, `apply_tier_and_variant`)
- **UI & Starter Zones:**
  - `scenes/ui/dungeon_minimap.tscn` + `scripts/ui/dungeon_minimap.gd`
  - `scenes/ui/zone_select_ui.tscn` + `scripts/ui/zone_select_ui.gd`
  - `data/zones/zone_1_cavern.tres`, `zone_2_venom_thicket.tres`, `zone_3_hell.tres`
  - `scripts/arena/zone_portal.gd` & `scenes/zones/village/village.tscn` (`Portals/DungeonPortal`)
