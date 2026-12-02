# Arena — Implementation Spec

## Purpose
Main playable `480x270` test arena containing bounded walls, the player, 3 standard enemies, 1 mini boss, and a centered camera.

## Files
- Scene: `scenes/arena.tscn` (configured as `run/main_scene` in `project.godot`)
- Script: `scripts/arena/arena.gd`

## Node Hierarchy
- `Arena` (`Node2D`, `y_sort_enabled = true`, script `res://scripts/arena/arena.gd`)
  - `FloorLayer` (`TileMapLayer`, `res://assets/tilesets/new_tile_set.tres`)
  - `WallLayer` (`TileMapLayer`, `res://assets/tilesets/new_tile_set.tres` with `physics_layer_0` collision polygons)
  - `FloorDecorNI` (`TileMapLayer`, non-interactive floor decor layer)
  - `Entities` (`Node2D`, `y_sort_enabled = true`)
    - `Player` (`res://scenes/player.tscn` at `(240, 135)`)
    - `Enemy1` (`res://scenes/enemy.tscn` at `(110, 85)`)
    - `Enemy2` (`res://scenes/enemy.tscn` at `(365, 95)`)
    - `Enemy3` (`res://scenes/enemy.tscn` at `(330, 205)`)
    - `MiniBoss` (`res://scenes/orc.tscn` at `(240, 75)`)
  - `Camera2D` (at `(240, 135)`)
  - `UI` (`CanvasLayer`)
    - `PlayerHPBar` (`ProgressBar`, top-left at `(10, 10)`, `84x10`)
    - `PlayerHPLabel` (`Label`, top-left at `(10, 21)`, `"HP 5/5"`)
    - `WinLabel` (`Label`, centered `"You win!"` / `"You died!"`, `visible = false`)
    - `RetryButton` (`Button`, centered below `WinLabel` at `(200, 158)`, `80x22`, `"Retry"`, `visible = false`)

## Requirements & Behavior
- Encloses the `480x270` arena with `WallLayer` (`TileMapLayer` + `physics_layer_0` colliders) over `FloorLayer` so `Player`, `Enemy`, and `Orc` cannot leave the arena.
- Ensures `$UI.visible = true` in `_ready()` so the HUD/outcome UI always displays at runtime even if hidden in the editor.
- Places `Player`, `Enemy1`–`Enemy3`, and `MiniBoss` inside `Entities` (`Node2D` with `y_sort_enabled = true`) after `Floor` and `Walls`, so characters and enemies dynamically Y-sort by `position.y` without overlapping bugs against the floor or walls.
- Connects to `$Entities/Player.health_changed` and `$Entities/Player.died` to keep `UI/PlayerHPBar` + `UI/PlayerHPLabel` in sync and display `"You died!"` + `UI/RetryButton` on defeat.
- Connects to `defeated` on every `Enemy` in the `"enemies"` group and displays `UI/WinLabel` (`"You win!"`) + `UI/RetryButton` once `get_tree().get_nodes_in_group("enemies").is_empty()` is `true`.
- Pressing `UI/RetryButton` resets `Engine.time_scale = 1.0` and calls `get_tree().reload_current_scene()`.
- Serves as the entry point (`run/main_scene`) for testing movement, dash, melee combat, knockback, and enemy/mini-boss encounters.
