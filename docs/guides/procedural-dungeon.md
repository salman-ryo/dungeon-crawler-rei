# Procedural Dungeon System Guide (Zones, Floors & Rooms)

This guide explains how the procedural dungeon system works, how **Zones → Floors → Rooms** are generated lazily on entry, and how to customize floor/room counts or add new zones.

---

## 1. How the Hierarchy Works

```text
Zone (e.g. Cavern, Venom Thicket, Hell)
├── Floor 1 (generated only when you enter the Zone)
│   ├── Room A (Entrance + ReturnToTownPortal)
│   ├── Room B..E+ (Combat rooms with encounters)
│   └── Final Room (FLOOR_EXIT + NextFloorPortal -> "Enter Floor 2")
├── Floor 2 (generated lazily only when you enter NextFloorPortal)
│   └── ...
└── Final Floor (Floor 2..4, randomly chosen per zone run)
    ├── Room A..E+
    └── Final Room (BOSS arena -> Boss fight -> NextZonePortal)
```

### Why Lazy Generation?
- **Zones** (`Cavern`, `Venom Thicket`, `Hell`) are **never** all generated at startup or in town. A zone's run seed and floor count (`2–4`) are only rolled when `DungeonManager.start_zone(zone)` is called upon entering that zone.
- **Floors** are **never** all generated at once either. Entering a zone generates **only Floor 1**. Entering `NextFloorPortal` at the end of Floor 1 calls `DungeonManager.advance_to_next_floor()`, which derives a floor-specific seed and generates **Floor 2** on demand—each floor with its own random room count (`5` up to `max_subzones`).

---

## 2. Key Scripts & Resources

- **`resources/dungeon/zone_biome_data.gd` (`ZoneBiomeData`)**
  - `min_floors` / `max_floors` (`2..4`): Controls how many floors a zone can have.
  - `min_subzones` / `max_subzones` (`5..12`, default `5..9`): Controls how many rooms each floor can have.
  - `next_zone`: Optional `ZoneBiomeData` unlocked and linked after defeating the final floor's boss.
- **`resources/dungeon/subzone_node_data.gd` (`SubzoneNodeData`)**
  - Represents one room on the current floor (`grid_pos`, `label` `A..L`, `room_type`, `room_shape`, `connections`, `room_seed`).
  - `RoomType.FLOOR_EXIT` is used on the farthest room of non-final floors (`current_floor < total_floors`).
  - `RoomType.BOSS` is used on the farthest room of the final floor (`current_floor == total_floors`).
- **`systems/dungeon/dungeon_generator.gd` (`DungeonGenerator`)**
  - `derive_floor_seed(run_seed, floor_number)` creates a unique deterministic seed per floor.
  - `generate_floor_graph(zone, floor_seed, floor_number, total_floors)` builds a connected 2D grid of `5+` rooms, labels them `A..L` in BFS order, and marks the farthest room as `FLOOR_EXIT` or `BOSS`.
- **`systems/dungeon/dungeon_manager.gd` (`DungeonManager` autoload)**
  - Tracks `active_zone`, `current_floor`, `total_floors`, `subzone_graph`, and `current_grid_pos`.
  - `start_zone(zone)` rolls `total_floors` (`2..4`) and generates Floor 1.
  - `advance_to_next_floor()` increments `current_floor`, generates the next floor's graph, and emits `subzone_transition_requested`.
- **`scripts/arena/procedural_subzone_room.gd` & `scripts/arena/procedural_dungeon.gd`**
  - `ProceduralSubzoneRoom` carves the room shape, spawns directional doors, encounters, and portals (`ReturnToTownPortal`, `NextFloorPortal`, or `NextZonePortal`).
  - `ProceduralDungeon` handles room/floor fade transitions and delegates `NextFloorPortal` to `DungeonManager.advance_to_next_floor()`.
- **`ui/dungeon_minimap.gd` (`DungeonMinimap`)**
  - Shows `<Zone> F<current> - <Room>` in the header (without spoiling total floor count).
  - Unexplored adjacent rooms have a **gray outline**; explored (visited) rooms have a **white outline**; connecting corridors use matching silver/gray lines.
  - The **current room** keeps its gold fill and cream border and displays the **blue indicator dot** only on rooms without a door or boss icon.
  - Special rooms render 8×8 pixel-art icons from `assets/art/ui/`: `mini_entrance_door.png` (wooden stone-framed door) for `ENTRANCE`, `mini_exit_door.png` (glowing violet arched portal) for `FLOOR_EXIT`, and `mini_boss_crown.png` for `BOSS`.

---

## 3. Tuning & Customization

- **Change floor count per zone:** Open any `.tres` under `data/zones/` (e.g., `data/zones/zone_3_hell.tres`) in the Godot Inspector and adjust `min_floors` / `max_floors` (`2..4`).
- **Change room count per floor:** Adjust `min_subzones` (`>= 5`) and `max_subzones` (up to `12`) in the zone `.tres` resource.
- **Customize a zone's floor tile:** Place zone-specific art under `assets/art/zones/<zone_id>/`, add the texture to `assets/tilesets/dungeon/dungeon_tile_set.tres` (without physics collision so the player can walk on it), create a JSON floor config (like `data/zones/cavern_floors.json`) defining `themes`, `room_rules`, `depth_rules`, `portal_pad`, `path_rules`, and `sockets`, and assign it to `floor_config_path` on the zone `.tres`. `FloorZoneConfig` + `FloorSolver` are 100% zone-agnostic and drive `FloorLayer` (`z_index = -10`), with a separate `FloorDecals` `TileMapLayer` (`z_index = -9`) above it for future transparent decal overlays.
- **Create a new zone:** Create a new `ZoneBiomeData` `.tres` in `data/zones/`, configure its `biome_tags`, `encounter_groups`, `boss_scene`, and `ambient_modulate`, and link it via `next_zone` on the previous zone (or add it to `Village/Portals/DungeonPortal.procedural_zones`).


## Adding Handcrafted Special Rooms to Any Zone

You can attach any number of custom `.tscn` special rooms to a zone so they appear randomly on a floor (once per run, hidden as a normal room on the minimap until discovered):

1. **Create your room scene** (e.g. `res://world/dungeon/special_rooms/my_room.tscn`):
   - Attach `res://world/dungeon/special_room_base.gd` (or a script that extends it).
   - Add a `SpawnPoints` (`Node2D`) with `Default`, `FromNorth`, `FromSouth`, `FromEast`, and `FromWest` `Marker2D` children.
   - Optionally add a `DoorAnchors` (`Node2D`) with `NORTH`, `SOUTH`, `EAST`, and `WEST` `Marker2D` children (or pre-placed `Doors/Door_NORTH`, etc.) — `SpecialRoomBase` automatically enables only the doors that match the floor graph and hides the rest.
   - Paint your custom `FloorLayer`, `WallLayer`, props, chests, shrines, or NPCs right in the scene.
   - If you also add a `DoorVisuals` (`Node2D`) with `NORTH`/`SOUTH`/`EAST`/`WEST` children, unused doorway visuals are hidden automatically.
2. **Create a `SpecialRoomData` resource** (e.g. `res://data/dungeon/special_rooms/my_room.tres`):
   - Set `room_id`, `display_name`, and `room_scene`.
   - Tune `once_per_run`, `spawn_chance` (`0.0`–`1.0`), `min_floor`/`max_floor` (`0` = no upper cap), and `peaceful` (`true` = no random enemies).
3. **Assign it to a zone** (e.g. `res://data/zones/zone_1_cavern.tres`):
   - Add your `.tres` to the **Special Rooms → Special Rooms** array.
   - Set **Max Special Rooms Per Run** (defaults to `1`).

### Dummy Test Room (Zone 1)
- Scene: `world/dungeon/special_rooms/zone_1_test_room.tscn` (+ `zone_1_test_room.gd`)
- Resource: `data/dungeon/special_rooms/zone_1_test_room.tres` (assigned to `data/zones/zone_1_cavern.tres`, `spawn_chance = 1.0`)
- NPC Dialogue: `data/dialogue/wandering_tester/wandering_tester_dialogue.tres`
