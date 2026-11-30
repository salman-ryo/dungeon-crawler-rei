# Enemy — Implementation Spec

## Purpose
Reusable `16x16` top-down hack-and-slash enemy with player detection, chase movement, knockback, hit flash, hit-stop, camera shake, and death cleanup.

## Files
- Scene: `scenes/enemy.tscn`
- Script: `scripts/enemy.gd` (`class_name Enemy`)

## Node Hierarchy
- `Enemy` (`CharacterBody2D`)
  - `Visual` (`Sprite2D`, spider sprite `res://assets/sprites/enemies/spider/east.png`; `scripts/enemy.gd` types `Visual` as `CanvasItem` so `MiniBoss` can still use `ColorRect`)
  - `CollisionShape2D` (`RectangleShape2D`, `18x18`)
  - `Hurtbox` (`Area2D`, `monitoring = false`, `monitorable = false`)
    - `CollisionShape2D` (`RectangleShape2D`, `22x22`)
  - `DetectionArea` (`Area2D`, `monitorable = false`)
    - `CollisionShape2D` (`CircleShape2D`, `radius = 120.0`)

## Requirements & Behavior
- **Stats & Exports:**
  - `max_hp = 3`, `move_speed = 55.0`, `detection_radius = 120.0`
  - `knockback_strength = 180.0`, `knockback_decay = 700.0`
  - `flash_duration = 0.08`, `hit_stop_duration = 0.045`, `hit_stop_time_scale = 0.05`
  - `shake_duration = 0.1`, `shake_intensity = 2.5`
- **Detection & Chase:**
  - `DetectionArea` tracks `Player` via `body_entered` / `body_exited`.
  - Sets `CircleShape2D.radius = detection_radius` in `_ready()`.
  - Moves toward `_target.global_position` at `move_speed` while within `detection_radius`, combined with `_knockback_velocity`.
- **Damage & Hit Feedback (`take_damage(amount, knockback_dir)`):**
  - Subtracts `amount` from `hp` (clamped at `0`).
  - Applies `_knockback_velocity = knockback_dir.normalized() * knockback_strength`, decayed smoothly via `move_toward(Vector2.ZERO, knockback_decay * delta)`.
  - Triggers hit-stop (`Engine.time_scale = hit_stop_time_scale`) and resets `Engine.time_scale = 1.0` via a real-time `SceneTreeTimer` (`process_always = true`, `ignore_time_scale = true`).
  - Triggers subtle `Camera2D` shake via a `Tween` with `set_ignore_time_scale(true)` and `Tween.TWEEN_PAUSE_PROCESS`.
  - On lethal hits (`hp <= 0`), resets `visual.color` and calls `queue_free()` immediately.
  - On non-lethal hits (`hp > 0`), flashes `Visual` white and restores `_base_color` using a real-time `SceneTreeTimer` that captures `visual.get_instance_id()` (`int`) and checks `is_instance_valid(vis)` so freed enemies never trigger lambda capture errors.
