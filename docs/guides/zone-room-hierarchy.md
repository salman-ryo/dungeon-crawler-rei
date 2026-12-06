# Zone & Room Hierarchy Guide

## What Was Built
Your game now uses a 3-layer scene hierarchy so the `Player`, `Camera2D`, and `UI` stay alive across room and zone transitions:

1. **`Main` (`scenes/main.tscn` / `scripts/arena/main.gd`)** — Persistent root scene. Holds `CurrentZone`, `Player`, `Camera2D`, and `UI`.
2. **`Village` (`scenes/zones/village/village.tscn` / `scripts/arena/village.gd`)** — Starting hub zone loaded into `Main/CurrentZone`. Contains `Portals/DungeonPortal` (`scripts/arena/zone_portal.gd`) to enter `Dungeon`.
3. **`Dungeon` (`scenes/zones/dungeon/dungeon.tscn` / `scripts/arena/dungeon.gd`)** — A zone loaded into `Main/CurrentZone`. Holds `CurrentRoom` and swaps rooms when you enter a door.
4. **Rooms (`room_1.tscn`, `room_2.tscn`)** — Loaded into `Dungeon/CurrentRoom`. Contain only room-specific nodes (`FloorLayer`, `WallLayer`, `FloorDecorNI`, `Entities`, `SpawnPoints`, `Doors`).

## How It Works
- **Zone Loading (`main.gd`):** On `_ready()`, `Main` calls `load_zone(starting_zone_path)` (`res://scenes/zones/village/village.tscn`), connects `room_ready` and `zone_exit_requested` before `add_child()`, and places the zone inside `CurrentZone`. Walking into `DungeonPortal` in `Village` emits `zone_exit_requested("res://scenes/zones/dungeon/dungeon.tscn")`, swapping `CurrentZone` to `Dungeon` and spawning you in `Room1`.
- **Room Loading & Caching (`dungeon.gd`):** `Dungeon` defers `load_room(starting_room_path, "Default")` (`res://scenes/zones/dungeon/room_1.tscn`). When switching rooms, it hides and disables the old room (`visible = false`, `PROCESS_MODE_DISABLED`) and detaches it from `CurrentRoom` (`remove_child`) while keeping it in `_room_instances` so old enemies leave the `"enemies"` group right away without losing room state. On revisit, the cached room is re-attached instantly; on first visit, the `.tscn` is loaded and instantiated. Doors start with `monitoring = false`, `room_ready(floor_layer, spawn_pos)` fires, and `Dungeon` waits two `physics_frame`s so Godot's physics server finishes moving `Player` before re-enabling door `monitoring` and clearing `_is_transitioning`. Detached cached rooms are freed in `_exit_tree()` when leaving the zone.
- **Door Layer Filtering (`door.gd` & `player.tscn`):** `Player` sits on physics Layer 1 (`World`) + Layer 2 (`Player`, `collision_layer = 3`), while `Door` uses `collision_layer = 0` and `collision_mask = 2` plus a `body is PlayerScript` check so enemies and walls never trigger door overlap checks.
- **Camera & Spawn Sync (`main.gd`):** `_on_room_ready` teleports `Player` and `Camera2D` to `spawn_pos`, resets `Player.velocity`, calls `force_update_transform()` and `reset_physics_interpolation()` so physics and visuals snap cleanly, calculates `Camera2D` limits from `FloorLayer.get_used_rect()`, and connects `defeated` on all enemies in the new room.

## How to Extend It
- **Add a new room:** Duplicate `room_2.tscn`, edit its tile layers and enemies, ensure it has `SpawnPoints/Default` (plus any named `Marker2D`s for specific doors), and set `target_room_path` + `target_spawn_name` on each `ExitDoor` under `Doors/`.
- **Add a Village hub & portals:** Create a `village.tscn` zone with a portal script that emits `zone_exit_requested(target_zone_path)` (pointing to `res://scenes/zones/dungeon/dungeon.tscn` or back to `village.tscn`), and `Main` will automatically swap `CurrentZone`.
