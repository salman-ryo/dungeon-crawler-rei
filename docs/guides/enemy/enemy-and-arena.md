# Guide: How `Enemy`, `MiniBoss`, and `Arena` Work

This guide explains how `Enemy`, `MiniBoss`, and `Arena` work together in Godot 4.7.

---

## 1. `Enemy` (`scenes/enemy.tscn` & `scripts/enemy.gd`)
- **`CharacterBody2D`:** Moves with `move_and_slide()`, colliding cleanly with `Arena/Walls` and `Player`.
- **`DetectionArea` (`Area2D` with `CircleShape2D`):**
  - Has `monitorable = false` so `Player`'s `MeleeHitbox` doesn't mistake the detection circle for a hurtbox.
  - Listens to `body_entered` and `body_exited`. When `body is Player`, it stores `_target = body` and chases `_target.global_position`.
- **Knockback & Chase:**
  - `take_damage(amount, knockback_dir)` sets `_knockback_velocity = knockback_dir.normalized() * knockback_strength`.
  - Every physics frame, `_knockback_velocity` smoothly shrinks toward `Vector2.ZERO` via `move_toward(..., knockback_decay * delta)` and is added to `chase_velocity`.
- **Procedural Spider Scuttle (`_update_sprite_animation`):**
  - Checks `visual is Sprite2D or visual is AnimatedSprite2D` so `MiniBoss` (still a `ColorRect`) is untouched.
  - Uses `sin(_anim_time)` for a `-2.0` px hop, `±0.12` rad tilt, and `±6%` squash-and-stretch while moving, then smoothly lerps back to rest when idle.

---

## 2. Hit-Stop, Camera Shake & Why We Use `get_instance_id()`
- **Hit-Stop (`Engine.time_scale`):** Setting `Engine.time_scale = 0.05` slows down the game briefly on impact to make hits feel weighty.
- **Real-Time Timers:** Because `Engine.time_scale` is slowed down, a normal timer would also run 20x slower! Passing `(duration, true, false, true)` to `get_tree().create_timer(...)` sets `process_always = true` and `ignore_time_scale = true`, so `Engine.time_scale` always resets to `1.0` in real time.
- **Avoiding Freed Lambda Capture Errors:** If an enemy dies (`queue_free()`), its child `EnemyVisual` node is freed too. If a timer lambda captured `visual` directly as an `Object`, Godot would log `Lambda capture at index 0 was freed`. Instead, we capture `var vis_id := visual.get_instance_id()` (just an integer) and safely look it up with `instance_from_id(vis_id)` + `is_instance_valid(vis)`.

---

## 3. How `MiniBoss` Reuses `enemy.gd` (`scenes/mini_boss.tscn`)
- `MiniBoss` (`Orc` in `scenes/mini_boss.tscn`) uses the **exact same script** (`scripts/enemy.gd`) as `Enemy`, but overrides exported properties in the `.tscn` Inspector (`max_hp = 10`, `move_speed = 20.0`, `attack_duration = 0.3`) and uses an `AnimatedSprite2D` (`idle`, `walk`, `attack1`, `attack2`, `hurt`, `death`) instead of a static `Sprite2D`.
- Because the Orc sprite sheet is side-view (facing right), `scripts/enemy.gd` flips `flip_h` to face `_attack_dir.x` / `velocity.x` and tilts `rotation` slightly (`±0.45` rad) toward `_attack_dir` during windup/attack so upward and downward swings aim toward the player.
- This is a core Godot pattern: **one script, multiple scene variants** configured via `@export` variables.

---

## 4. `Arena` (`scenes/arena.tscn` & `scripts/arena.gd`)
- `Arena` is a `Node2D` that keeps `Floor` and `Walls` in the background layer and groups `player.tscn`, three `enemy.tscn` nodes, and `mini_boss.tscn` inside an `Entities` (`Node2D`, `y_sort_enabled = true`) node so characters and enemies automatically draw in front of or behind each other based on their Y position.
- `Walls` (`StaticBody2D`) holds 4 `CollisionShape2D` rectangles around the `480x270` edges so nothing can walk off-screen.
- `Camera2D` sits at `(240, 135)` (the center of `480x270`).
- **Win/Loss & Retry (`CanvasLayer` + Signals + Groups):** Each `Enemy` (including `MiniBoss`) adds itself to the `"enemies"` group in `_ready()` and emits `signal defeated` right after `remove_from_group("enemies")` on death. `scripts/arena.gd` listens to `defeated` and `player.died`: when either outcome triggers, it shows `UI/WinLabel` (`"You win!"` or `"You died!"`) and `UI/RetryButton`, which reloads the arena via `get_tree().reload_current_scene()`.
- **Overhead Enemy HP Bars & Fair Swarm Combat:** `scripts/enemy.gd` creates a small `ProgressBar` (`HPBar`) above each enemy (with `hp_bar_offset` and `hp_bar_size` tuned in `mini_boss.tscn` for the larger boss). Instead of instant contact damage, enemies use a 4-state `AttackState` machine (`CHASE` -> `WINDUP` -> `ATTACK` -> `COOLDOWN`) with an orange wind-up telegraph (`0.4s`), a short lunge, hit-interrupt stagger during wind-up, and `_compute_separation()` so swarms spread out around the player.
