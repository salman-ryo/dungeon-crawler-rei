# Zone & Room Hierarchy Specification

## Purpose
Separates persistent game state (`Main`) from swappable world zones (`CurrentZone`, e.g., `Dungeon` or future `Village`) and swappable dungeon rooms (`CurrentRoom`, e.g., `Room1`, `Room2`).

## Key Files
- `scenes/main.tscn` & `scripts/arena/main.gd` — Persistent top-level scene holding `CurrentZone`, `Player`, `Camera2D`, and `UI`.
- `scenes/zones/village/village.tscn` & `scripts/arena/village.gd` — `84x52` (`1344x832` px) starting hub zone using `assets/tilesets/village/village_tile_set.tres` (`terrain_set_0` with `Water Pond` & `Grass Overlay`, 4-frame animated `Water_tiles.png`, quadrant corner colliders, and non-colliding `/1` alt-tiles for bridge/pier banks) with `FloorBg`, `WaterLayer` (river/lake with concave/convex shore corners and non-colliding `/1` water & shoreline tiles under bridges/pier), `FloorLayer` (consistent lit dirt/cobble/brick paths and plazas), `FloorDecorNI` (grass-edge mask overlay blending paths/plazas smoothly into `FloorBg`), `WallLayer`, `Waterfall`, `Bridges/` (`MainBridge`, `ShrineBridge`, `BoathousePier`), `WorldBounds`, `SpawnPoints/` (`Default` `(448, 360)`, `DungeonExit` `(1184, 156)`), `Portals/DungeonPortal` (`(1184, 114)`), `Buildings/` (`y_sort_enabled = true` `StaticBody2D` buildings + `CatGodStatue`), `Props/` (`y_sort_enabled = true` trees, bushes, well, notice board, lanterns, fences, boulders, crates, reeds, lily pads), and `VillageMusic`.
- `scripts/arena/zone_portal.gd` — `Area2D` zone-transition trigger (`collision_layer = 0`, `collision_mask = 2`) emitting `player_entered_portal(target_zone_path, target_spawn_name)`.
- `scenes/zones/dungeon/dungeon.tscn` & `scripts/arena/dungeon.gd` — Dungeon zone runner holding `CurrentRoom`.
- `scenes/zones/dungeon/room_1.tscn` & `scenes/zones/dungeon/room_2.tscn` — Redesigned dungeon rooms using `assets/tilesets/dungeon/dungeon_tile_set.tres`:
  - `room_2.tscn` (`36x26` tiles = `576x416` px): Safe threshold entry hall with `Portals/VillagePortal` (`(288, 356)`, `dungeon_portal-export.png` + `portal_swirl.gd`), `SpawnPoints/Default` (`(288, 304)`), `SpawnPoints/FromRoom1` (`(288, 100)`), and north `Doors/ExitDoor` (`(288, 68)`).
  - `room_1.tscn` (`72x46` tiles = `1152x736` px): Multi-wing combat dungeon (`SW Entry Gatehouse`, `West Guardroom`, `NW Crypt Wing`, `Central Crucible Arena`, and `East Dragon Sanctum` across an abyssal chasm spanned by two 32px wooden bridges) with `SpawnPoints/Default` & `FromRoom2` (`(160, 608)`), south `Doors/ExitDoor` (`(160, 668)`), `TorchGlows`, `WallDecorNI`, and `Entities` (`Enemy1`–`Enemy3`, `MiniBoss`, `Mage`, `DragonBoss`, and `MonsterShowcase`).
- `scripts/arena/door.gd` — `Area2D` door trigger emitting `player_entered_door(target_room_path, target_spawn_name)`.

## Node Hierarchy
```text
Main (Node2D, scripts/arena/main.gd)
├── CurrentZone (Node2D)
│   ├── Village (Node2D, scripts/arena/village.gd)
│   │   ├── FloorBg / WaterLayer / FloorLayer / FloorDecorNI / WallLayer (TileMapLayer)
│   │   ├── Waterfall (Sprite2D) & Bridges (Node2D) -> MainBridge, ShrineBridge, BoathousePier
│   │   ├── WorldBounds (StaticBody2D)
│   │   ├── SpawnPoints (Node2D) -> Default (Marker2D), DungeonExit (Marker2D)
│   │   ├── Portals (Node2D) -> DungeonPortal (Area2D, scripts/arena/zone_portal.gd)
│   │   ├── Buildings (Node2D, y_sort_enabled = true) -> StaticBody2D buildings & CatGodStatue
│   │   ├── Props (Node2D, y_sort_enabled = true) -> Y-sorted trees, well, lanterns, fences, etc.
│   │   └── VillageMusic (AudioStreamPlayer, village_peaceful1.ogg)
│   └── Dungeon (Node2D, scripts/arena/dungeon.gd)
│       └── CurrentRoom (Node2D)
│           └── Room1 / Room2 (Node2D)
│               ├── FloorLayer / FloorDecorNI / WallLayer / WallDecorNI (TileMapLayer)
│               ├── TorchGlows (Node2D)
│               ├── Entities (Node2D, Room1)
│               ├── SpawnPoints (Node2D) -> Default, FromRoom1 / FromRoom2
│               ├── Doors (Node2D) -> ExitDoor (Area2D, scripts/arena/door.gd)
│               └── Portals (Node2D, Room2) -> VillagePortal (Area2D, scripts/arena/zone_portal.gd)
├── Player (CharacterBody2D)
├── Camera2D
└── UI (CanvasLayer) -> ..., IrisReveal (ColorRect, iris_reveal.gdshader)
```

## Exports & Signals
- `main.gd`:
  - `@export_file("*.tscn") var starting_zone_path = "res://scenes/zones/village/village.tscn"`
  - `@export var camera_follow_speed = 10.0`
  - `load_zone(zone_path, spawn_name = "Default")` passes `spawn_name` via `set_spawn_name(spawn_name)` before `add_child()`.
  - Listens to `room_ready(floor_layer, spawn_position)` and `zone_exit_requested(target_zone_path, target_spawn_name)` on the active zone.
- `village.gd`:
  - Resolves `SpawnPoints/<spawn_name>` (falling back to `SpawnPoints/Default`) and emits `room_ready(floor_layer, spawn_position)` using `$FloorBg` bounds so `Main/Camera2D` follows `Player` across the full village, and emits `zone_exit_requested(target_zone_path, target_spawn_name)` when `DungeonPortal` triggers.
- `zone_portal.gd`:
  - `@export_file("*.tscn") var target_zone_path = ""`
  - `@export var target_spawn_name = "Default"`
  - Configures `collision_layer = 0` and `collision_mask = 2` (`Player` layer) in `_ready()`.
  - Emits `player_entered_portal(target_zone_path, target_spawn_name)` when a living `Player` (`body is PlayerScript`) enters.
- `dungeon.gd`:
  - `@export_file("*.tscn") var starting_room_path = "res://scenes/zones/dungeon/room_2.tscn"`
  - `@export var transition_grace_seconds = 0.35` (waits 2 `physics_frame`s + grace delay before re-enabling door/portal `monitoring` to prevent instant enter/exit loops).
  - Emits `room_ready(floor_layer, spawn_position)` after loading a room and wiring `Doors/*` and `Portals/*` signals, and emits `zone_exit_requested(target_zone_path, target_spawn_name)` when a `ZonePortal` (such as `Room2/Portals/VillagePortal` with `target_spawn_name = "DungeonExit"`) triggers.
- `door.gd`:
  - `@export_file("*.tscn") var target_room_path = ""`
  - `@export var target_spawn_name = "Default"`
  - Configures `collision_layer = 0` and `collision_mask = 2` (`Player` layer) in `_ready()`.
  - Emits `player_entered_door(target_room_path, target_spawn_name)` when a living `Player` (`body is PlayerScript`) enters.

## Required Behavior
- `Main` loads `starting_zone_path` into `CurrentZone`, connects `Player` health/death signals to `UI`, and smoothly follows `Player` with `Camera2D`.
- When a zone emits `room_ready`, `Main` moves `Player` and `Camera2D` to `spawn_position`, resets `player.velocity`, calls `force_update_transform()` and `reset_physics_interpolation()` on `Player` (and `reset_physics_interpolation()` on `Camera2D`), clamps `Camera2D` limits to `floor_layer.get_used_rect()`, and connects `defeated` on enemies in the `"enemies"` group.
- When `Door` triggers, `Dungeon` keeps `_is_transitioning = true`, disables (`visible = false`, `PROCESS_MODE_DISABLED`) and detaches the old room from `CurrentRoom` while keeping it cached in `_room_instances[room_path]` (freeing any detached cached rooms in `_exit_tree()`), reuses the cached room or instantiates the target room into `CurrentRoom` with door `monitoring = false`, resolves `SpawnPoints/<spawn_name>` (falling back to `SpawnPoints/Default`), emits `room_ready`, waits two `physics_frame`s for `PhysicsServer2D` to flush the player's teleported transform, and then re-enables door `monitoring` and clears `_is_transitioning`.
