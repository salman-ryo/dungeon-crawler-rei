# Mini Boss — Implementation Spec

## Purpose
A larger, tankier, slower enemy variant placed in the arena that reuses `scripts/enemy.gd` with exported stat overrides and larger hit/visual dimensions.

## Files
- Scene: `scenes/mini_boss.tscn`
- Script: `scripts/enemy.gd` (shared with `Enemy`)

## Node Hierarchy & Overrides
- `MiniBoss` (`CharacterBody2D`, script `res://scripts/enemy.gd`)
  - Exported overrides: `max_hp = 10`, `move_speed = 20.0`
  - `Visual` (`ColorRect`, `20x32` centered, magenta `Color(0.8695585, 0.019319009, 0.61687833, 1)`)
  - `CollisionShape2D` (`RectangleShape2D`, `20x28`)
  - `Hurtbox` (`Area2D`, `monitoring = false`, `monitorable = false`)
    - `CollisionShape2D` (`RectangleShape2D`, `22x30`)
  - `DetectionArea` (`Area2D`, `monitorable = false`)
    - `CollisionShape2D` (`CircleShape2D`, `radius = 180.0` in `.tscn`)

## Implementation Notes
- Shares all chase, knockback, hit-flash, hit-stop, camera shake, and death logic from `scripts/enemy.gd`.
- Note: `scripts/enemy.gd` currently sets `circle.radius = detection_radius` in `_ready()`, so `MiniBoss` uses `detection_radius` (`120.0` default) at runtime unless `detection_radius = 180.0` is also set on the `MiniBoss` root node.
- Placed in `scenes/arena.tscn` as `MiniBoss` at `(240, 75)`.
