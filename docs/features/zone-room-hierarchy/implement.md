# Zone & Room Hierarchy Specification

## Purpose
Separates persistent game state (`Main`) from swappable world zones (`CurrentZone`, e.g., `Dungeon` or future `Village`) and swappable dungeon rooms (`CurrentRoom`, e.g., `Room1`, `Room2`).

## Key Files
- `scenes/main.tscn` & `scripts/arena/main.gd` — Persistent top-level scene holding `CurrentZone`, `Player`, `Camera2D`, and `UI`.
- `scenes/zones/village/village.tscn` & `scripts/arena/village.gd` — Starting hub zone with `FloorBg`, `FloorLayer`, `WallLayer`, `FloorDecorNI`, `SpawnPoints/Default`, `Portals/DungeonPortal`, and `Buildings/` (`y_sort_enabled = true` `StaticBody2D` ruined buildings using `assets/sprites/village/buildings/spr_old_building_*.png`).
- `scripts/arena/zone_portal.gd` — `Area2D` zone-transition trigger (`collision_layer = 0`, `collision_mask = 2`) emitting `player_entered_portal(target_zone_path)`.
- `scenes/zones/dungeon/dungeon.tscn` & `scripts/arena/dungeon.gd` — Dungeon zone runner holding `CurrentRoom`.
- `scenes/zones/dungeon/room_1.tscn`, `scenes/zones/dungeon/room_2.tscn` — Individual room scenes with `FloorLayer`, `WallLayer`, `FloorDecorNI`, `Entities`, `SpawnPoints/`, and `Doors/`.
- `scripts/arena/door.gd` — `Area2D` door trigger emitting `player_entered_door(target_room_path, target_spawn_name)`.

## Node Hierarchy
```text
Main (Node2D, scripts/arena/main.gd)
├── CurrentZone (Node2D)
│   ├── Village (Node2D, scripts/arena/village.gd)
│   │   ├── FloorBg / FloorLayer / WallLayer / FloorDecorNI (TileMapLayer)
│   │   ├── SpawnPoints (Node2D) -> Default (Marker2D), DungeonExit (Marker2D)
│   │   ├── Portals (Node2D) -> DungeonPortal (Area2D, scripts/arena/zone_portal.gd)
│   │   ├── Buildings (Node2D, y_sort_enabled = true) -> StaticBody2D buildings (Sprite2D + base CollisionShape2D)
│   │   └── VillageMusic (AudioStreamPlayer, village_peaceful1.ogg)
│   └── Dungeon (Node2D, scripts/arena/dungeon.gd)
│       └── CurrentRoom (Node2D)
│           └── Room1 / Room2 (Node2D)
│               ├── FloorLayer (TileMapLayer)
│               ├── WallLayer (TileMapLayer)
│               ├── FloorDecorNI (TileMapLayer)
│               ├── Entities (Node2D)
│               ├── SpawnPoints (Node2D) -> Default (Marker2D), FromRoom1 / FromRoom2 (Marker2D)
│               └── Doors (Node2D) -> ExitDoor (Area2D, scripts/arena/door.gd)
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
