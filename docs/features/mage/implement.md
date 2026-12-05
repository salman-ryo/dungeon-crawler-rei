# Mage Enemy — Implementation Spec

## Purpose
Mage enemy variant extending `Enemy` (`scripts/enemy/enemy.gd`) with directional idle/walk animations from `mage_idle.png`, currently reusing Orc placeholder animations for `attack1`, `hurt`, and `death` until custom mage combat/death sprites are added.

## Files
- Scene: `scenes/mage.tscn`
- Script: `scripts/enemy/mage/mage.gd` (`extends Enemy`)
- Shared Animator: `scripts/enemy/enemy_animator.gd`
- Sprite Sheet: `assets/spritesheets/characters/enemies/mage/mage_idle.png`

## Node Hierarchy
- `Mage` (`CharacterBody2D`, `scripts/enemy/mage/mage.gd`)
  - `AnimatedSprite2D` (`scale = Vector2(1.5, 1.5)`, directional `idle_down`, `idle_right`, `idle_up`, `walk_down`, `walk_right`, `walk_up`; Orc placeholders for `attack1`, `hurt`, `death`)
  - `BodyCollision` (`CollisionShape2D` / `RectangleShape2D`, `20x28`)
  - `Hurtbox` (`Area2D`, `monitoring = false`, `monitorable = true`)
    - `HurtboxShape` (`CollisionShape2D` / `RectangleShape2D`, `22x30`)
  - `DetectionArea` (`Area2D`, `monitorable = false`)
    - `DetectionShape` (`CollisionShape2D` / `CircleShape2D`, `radius = 180.0`)

## Requirements & Behavior
- **Stats & Overrides:**
  - `scenes/mage.tscn` sets `max_hp = 10`, `attack_duration = 0.3`, `hp_bar_offset = Vector2(-12, -23)`, `hp_bar_size = Vector2(24, 4)`.
  - `scenes/arena.tscn` instances `scenes/mage.tscn` at `(441, 37)` with `max_hp = 7`.
  - `scripts/enemy/mage/mage.gd` sets `move_speed = 500.0` in `_ready()`.
- **Directional Animation Playback (`EnemyAnimator`):**
  - `EnemyAnimator` detects directional `SpriteFrames` when `&"idle"` is absent and `&"idle_down"` / `&"idle_right"` / `&"idle_up"` / `&"idle_left"` are present with > 0 frames.
  - Tracks `_facing_dir` (defaulting to `Vector2.DOWN`, updated from `velocity` when moving or `attack_dir` when winding up/attacking).
  - Plays `idle_right` / `walk_right` (with `flip_h = true` when facing left), `idle_up` / `walk_up`, and `idle_down` / `walk_down`.
  - Safely skips animations with 0 frames (such as the currently empty `walk_right`), falling back to `idle_right`.
