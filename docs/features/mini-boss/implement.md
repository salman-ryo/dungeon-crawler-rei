# Mini Boss — Implementation Spec

## Purpose
A larger, tankier, slower enemy variant placed in the arena that reuses `scripts/enemy.gd` with exported stat overrides and larger hit/visual dimensions.

## Files
- Scene: `scenes/mini_boss.tscn`
- Script: `scripts/enemy/enemy.gd` (shared with `Enemy`)

## Node Hierarchy & Overrides
- `Orc` (`CharacterBody2D`, script `res://scripts/enemy.gd`)
  - Exported overrides: `max_hp = 10`, `move_speed = 20.0`, `attack_duration = 0.3`, `hp_bar_offset = Vector2(-12, -23)`, `hp_bar_size = Vector2(24, 4)`
  - `AnimatedSprite2D` (`SpriteFrames` with `idle`, `walk`, `attack1`, `attack2`, `hurt`, `death` from `assets/spritesheets/characters/enemies/Orc/Orc/`)
  - `BodyCollision` (`RectangleShape2D`, `20x28`)
  - `Hurtbox` (`Area2D`, `monitoring = false`, `monitorable = true`)
    - `HurtboxShape` (`RectangleShape2D`, `22x30`)
  - `DetectionArea` (`Area2D`, `monitorable = false`)
    - `DetectionShape` (`CircleShape2D`, `radius = 180.0` in `.tscn`)

## Implementation Notes
- Shares chase, knockback, hit-flash, hit-stop, camera shake, and attack state machine logic from `scripts/enemy.gd`.
- `scripts/enemy.gd` detects `AnimatedSprite2D` (fallback when `EnemyVisual` is absent) and drives `idle`, `walk`, alternating `attack1`/`attack2` (scaled to `attack_duration`), `hurt`, and `death` (playing once before `queue_free()`).
- Side-view direction matching: sets `flip_h` from `_attack_dir.x` during `WINDUP`/`ATTACK` (or `velocity.x` while moving) and tilts `AnimatedSprite2D.rotation` (`±0.45` rad) toward `_attack_dir` so upward/downward swings aim toward the player.
- Placed in `scenes/arena.tscn` as `Entities/MiniBoss` at `(240, 75)`.
