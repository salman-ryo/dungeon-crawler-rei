# Feature: Arcuz 2–Style Procedural Dungeon System

## Purpose
Provide a modular, data-driven procedural dungeon system with lazy per-zone and per-floor generation, discrete room-to-room transitions, flexible Zone/Biome theming, multi-floor progression (`2–4` floors per zone), smart multi-shape rooms (`5–12` rooms per floor, labeled `A`–`L`), locked boss arenas on the final floor, elemental/scaled monster spawning, and a compact HUD minimap.

## Key Files
- **Resources (`resources/dungeon/`):**
  - `zone_biome_data.gd` (`ZoneBiomeData`) — Zone identity, floor bounds (`min_floors..max_floors`, clamped `2..4`), room-per-floor bounds (`min_subzones..max_subzones`, clamped `5..12`, default `5..9`), smart room size/shape bounds, swappable `TileSet`/atlas coords/`zone_config_path`/props/ambient tint, encounter groups, elemental variant pools, and boss/mini-boss scenes.
  - `zone_config.gd` (`ZoneConfig`) — Central JSON config loader/validator parsing per-layer settings (`layers`: `floor`, `decals`, `walls`, `water`, including `fallback_theme`), `theme_progression` (`floor_orders` with `"spread"`/`"cycle"`, `repeat_floor_orders`, `special_rooms`, `portal_pad`, `depth_rules`), and per-theme biome bundles (`floor`, `decals`, `walls`, `water`, `props`).
  - `floor_solver.gd` (`FloorSolver`) — Zone-agnostic floor solver consuming `ZoneConfig` and `SubzoneNodeData.theme_id` to paint socket/wall-adjacency constrained tiles onto `FloorLayer`.
  - `wall_solver.gd` (`WallSolver`) — Zone-agnostic wall solver consuming `ZoneConfig` (`themes.<THEME>.walls` with `layers.walls.fallback_theme` fallback) to classify perimeter edges, 2-row (`16×32`) south-facing north wall caps/faces, outer/inner corners, open `2`-tile doorway jambs, and interior pillars, then paint weighted constrained variants onto `WallLayer`.
  - `water_solver.gd` (`WaterSolver`) — Zone-agnostic procedural pond solver consuming `ZoneConfig` (`themes.<THEME>.water`, strict per-theme with no fallback so unconfigured themes spawn no ponds) to grow organic pond clusters away from walls/protected cells and paint 4-bit cardinal shoreline autotiles onto `WaterLayer` (`z_index = -8`).
  - `subzone_node_data.gd` (`SubzoneNodeData`) — Runtime graph node (`grid_pos`, `label`, `theme_id`, `RoomType` including `ENTRANCE`, `COMBAT`, `FLOOR_EXIT`, `BOSS`, `SPECIAL`, `RoomShape`, `room_tile_size`, `connections`, `room_seed`, `visited`, `cleared`, `boss_defeated`, `remaining_enemies_data`).
- **Generation & Management (`systems/dungeon/`):**
  - `dungeon_generator.gd` (`DungeonGenerator`) — Generates connected 2D grid graphs for a single floor (`N >= 5`, `A..L` labels) via `generate_floor_graph()`, BFS-ordered labels, `FLOOR_EXIT` on non-final floors / `BOSS` on the final floor, and deterministic `derive_floor_seed()` + `room_seed`s.
  - `dungeon_manager.gd` (`DungeonManager` autoload) — Lazily generates only the entered zone's Floor 1 in `start_zone()` (rolling `total_floors` in `2..4`) and lazily generates subsequent floors via `advance_to_next_floor()` when entering `NextFloorPortal`. Manages `unlocked_zone_ids`, `active_zone`, `current_floor`, `total_floors`, `subzone_graph`, `current_grid_pos`, `boss_fight_active`, `on_boss_defeated()`, `reset_run_state()`, and `force_escape_to_town()`.
- **Scenes & Room Builder:**
  - `scenes/zones/dungeon/procedural_dungeon.tscn` + `scripts/arena/procedural_dungeon.gd`
  - `scenes/zones/dungeon/procedural_subzone_room.tscn` + `scripts/arena/procedural_subzone_room.gd`
  - `scripts/arena/directional_door.gd` (`DirectionalDoor`)
  - `scripts/enemy/enemy_variant_applier.gd` (`roll_tier_for_zone`, `pick_variant_for_zone`, `apply_tier_and_variant`)
- **UI & Starter Zones:**
  - `ui/dungeon_minimap.tscn` + `ui/dungeon_minimap.gd` — Displays visited rooms with white outlines, adjacent unexplored rooms with gray outlines, edge-to-edge silver/gray connecting corridors, the current room with its gold fill, cream border, and blue indicator dot (shown only on rooms without door/boss icons), and 8×8 icons for `ENTRANCE` (`assets/art/ui/mini_entrance_door.png`), `FLOOR_EXIT` (`assets/art/ui/mini_exit_door.png`), and `BOSS` (`assets/art/ui/mini_boss_crown.png`).
  - `ui/zone_select_ui.tscn` + `ui/zone_select_ui.gd`
  - `data/zones/zone_1_cavern.tres`, `zone_2_venom_thicket.tres`, `zone_3_hell.tres` (`zone_1_cavern` uses `zone_config_path = "res://data/zones/cavern.json"` with `ZoneConfig` + `FloorSolver` + `WallSolver`, `assets/art/zones/cavern/cavern_floors.png` on `sources/2`, `assets/art/zones/cavern/cavern_walls.png` on `sources/3` (`WARM_DIRT` pilot with `fallback_theme = "WARM_DIRT"`) in `assets/tilesets/dungeon/dungeon_tile_set.tres`, and a dedicated `FloorDecals` `TileMapLayer` above `FloorLayer`)
  - `world/props/zone_portal.gd` & `world/village/village.tscn` (`Portals/DungeonPortal`)
- **Handcrafted Special Rooms:**
  - `world/dungeon/special_room_data.gd` (`SpecialRoomData`) — Resource configuring `room_id`, `display_name`, `room_scene`, `once_per_run`, `spawn_chance`, `min_floor`/`max_floor`, and `peaceful`.
  - `world/dungeon/special_room_base.gd` (`SpecialRoomBase`) — Base script for custom special room scenes that enables/creates `DirectionalDoor`s only for active `subzone.connections` and hides unused doors/door visuals.
  - `world/dungeon/special_rooms/zone_1_test_room.tscn/.gd` — Dummy test chamber assigned to Zone 1 (`data/dungeon/special_rooms/zone_1_test_room.tres`) containing NPC `WanderingTester` (`data/dialogue/wandering_tester/wandering_tester_dialogue.tres`).
  - `ZoneBiomeData` exposes `special_rooms` and `max_special_rooms_per_run` (default `1`). `DungeonManager` schedules eligible rooms onto random floors per run, `DungeonGenerator` swaps them into a combat node (preferring dead-ends), `ProceduralDungeon` instantiates `room_scene` directly, and `DungeonMinimap` renders them as normal room boxes so they remain a surprise until entered.
