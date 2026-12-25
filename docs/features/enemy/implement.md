# Enemy — Implementation Spec

## Purpose
Reusable `16x16` top-down hack-and-slash enemy with player detection, chase movement, knockback, hit flash, hit-stop, camera shake, and death cleanup.

## Files
- Scene: `scenes/enemy.tscn`
- Scripts: `scripts/enemy/enemy.gd` (`class_name Enemy`), `scripts/enemy/enemy_animator.gd` (`EnemyAnimator`), `scripts/enemy/enemy_hp_bar.gd` (`EnemyHPBar`), `scripts/components/hit_feedback.gd` (`HitFeedback`)

## Node Hierarchy
- `Enemy` (`CharacterBody2D`)
  - `EnemyVisual` (`Sprite2D`, spider sprite `res://assets/sprites/enemies/spider/east.png`; `scripts/enemy.gd` types `EnemyVisual` as `CanvasItem` so `MiniBoss` can still use `ColorRect`)
  - `BodyCollision` (`CollisionShape2D` / `RectangleShape2D`, `18x18`)
  - `Hurtbox` (`Area2D`, `monitoring = false`, `monitorable = true`)
    - `HurtboxShape` (`CollisionShape2D` / `RectangleShape2D`, `22x22`)
  - `DetectionArea` (`Area2D`, `monitorable = false`)
    - `DetectionShape` (`CollisionShape2D` / `CircleShape2D`, `radius = 120.0`)

## Requirements & Behavior
- **Stats & Exports:**
  - `max_hp = 3`, `contact_damage = 1`, `move_speed = 55.0`, `detection_radius = 120.0`
  - `attack_range = 28.0`, `attack_hit_radius = 26.0`, `attack_lunge_speed = 110.0`
  - `windup_duration = 0.4`, `attack_duration = 0.14`, `attack_cooldown = 1.0`, `stagger_on_hit = true`
  - `separation_radius = 24.0`, `separation_strength = 70.0`
  - `knockback_strength = 180.0`, `knockback_decay = 700.0`
  - `flash_duration = 0.08`, `hurt_duration = 0.28`, `hurt_color = Color(1.5, 0.35, 0.35, 1.0)`, `hit_stop_duration = 0.045`, `hit_stop_time_scale = 0.05`
  - `shake_duration = 0.07`, `shake_intensity = 0.6`
  - `hp_bar_offset = Vector2(-10.0, -18.0)`, `hp_bar_size = Vector2(20.0, 3.0)`
- **Overhead HP Bar, Separation & Telegraphed Attack State Machine:**
  - `_setup_hp_bar()` creates a pixel-styled `ProgressBar` (`HPBar`) above the enemy if not already present, updated in `_ready()` and `take_damage()`.
  - `AttackState` (`CHASE` -> `WINDUP` -> `ATTACK` -> `COOLDOWN`): enemies pause in windup pose for `windup_duration`, lunge along the locked `_attack_dir` during `attack_duration` (dealing `contact_damage` once if within `attack_hit_radius`), then pause for `attack_cooldown`.
  - Taking a hit during `WINDUP` staggers the enemy into `COOLDOWN` (`stagger_on_hit = true`), and `_compute_separation()` pushes nearby enemies apart so swarms don't stack on one pixel.
  - `_has_living_target()` checks `is_instance_valid(_target) and not _target.is_dead()`; when the player dies, enemies clear `_target` and return to `CHASE` with `_base_color`.
- **Combat, Separation & Flying Elevation Collision (`entities/enemies/enemy.gd`):**
  - `_ensure_unique_collision_shapes()` duplicates `BodyCollision.shape` and `HurtboxShape.shape` per instance so `EnemyVariantApplier` scaling never mutates shared scene subresources.
  - `get_body_radius()` and `get_reach_bonus()` report each enemy's horizontal footprint radius so `PlayerCombat`, skills, enemy `attack_range`/`attack_hit_radius`, and `_compute_separation()` scale cleanly with wide or Elite/Mini-Boss enemies.
  - Flying enemies (`domain == EnemyDomain.FLYING`) dynamically add/remove collision exceptions with the grounded `Player` when their vertical `[z_min, z_max]` bands do not overlap, re-engaging collision only once separated.
  - `_try_hit_player()` validates vertical elevation overlap (`ElevationComponent.overlaps_band`) and stops melee lunge velocity once touching the player.
  - `DetectionArea` tracks `Player` via `body_entered` / `body_exited`.
  - Sets `CircleShape2D.radius = detection_radius` in `_ready()`.
  - Moves toward `_target.global_position` at `move_speed` while within `detection_radius`, combined with `_knockback_velocity`.
- **Procedural Sprite Animation (`_update_sprite_animation`):**
  - Runs only when `visual is Sprite2D or visual is AnimatedSprite2D` (leaving `MiniBoss`'s `ColorRect` unaffected).
  - Flips `flip_h` based on `velocity.x < 0.0` when `absf(velocity.x) > 1.0`.
  - When moving (`velocity.length() > 4.0`), animates a brisk spider scuttle (`position.y` hop up to `-2.0` px, `rotation` wobble `±0.12` rad, `scale` squash-and-stretch `Vector2(1.06, 0.94)` to `Vector2(0.94, 1.06)`).
  - When idle (`velocity.length() <= 4.0`), smoothly lerps `position`, `rotation`, and `scale` back to rest (`Vector2.ZERO`, `0.0`, `Vector2.ONE`).
- **Damage & Hit Feedback (`take_damage(amount, knockback_dir)`):**
  - Subtracts `amount` from `hp` (clamped at `0`).
  - Applies `_knockback_velocity = knockback_dir.normalized() * knockback_strength`, decayed smoothly via `move_toward(Vector2.ZERO, knockback_decay * delta)`.
  - Triggers hit-stop (`Engine.time_scale = hit_stop_time_scale`) and resets `Engine.time_scale = 1.0` via a real-time `SceneTreeTimer` (`process_always = true`, `ignore_time_scale = true`).
  - Triggers subtle `Camera2D` shake via a single tracked `Tween` (`_shake_tween` metadata on `Camera2D`, killing any prior shake tween on multi-hit) with `set_ignore_time_scale(true)` and `Tween.TWEEN_PAUSE_PROCESS`.
  - On lethal hits (`hp <= 0`), resets `visual.color` and calls `queue_free()` immediately.
  - On non-lethal hits (`hp > 0`), flashes `visual` white for `flash_duration`, transitions to `hurt_color` (red shade) for `hurt_duration` while playing the current-direction idle animation (`EnemyAnimator`), and restores `_base_color` when `_hurt_timer` expires. The flash timer uses `get_instance_id()` (`int`) and checks `is_instance_valid(enemy) and not enemy._is_dead` so freed or dying enemies never trigger lambda capture errors or overwrite death `modulate`.
