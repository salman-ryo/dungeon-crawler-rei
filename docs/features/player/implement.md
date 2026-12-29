# Player — Implementation Spec

## Purpose
Top-down `CharacterBody2D` player with responsive 8-directional movement, a cooldown-gated dash, and a directional melee attack hitbox.

## Files
- Scene: `scenes/player.tscn`
- Scripts: `scripts/player/player.gd` (`class_name Player`), `scripts/player/player_animator.gd` (`PlayerAnimator`), `scripts/player/player_combat.gd` (`PlayerCombat`), `scripts/components/hit_feedback.gd` (`HitFeedback`)

## Node Hierarchy
- `Player` (`CharacterBody2D`)
  - `CharacterSprite` (`AnimatedSprite2D` at `(0, 0)`, `SpriteFrames` with `idle_down`, `idle_left`, `idle_up`, `dash_right`, `death`)
  - `BodyCollision` (`CollisionShape2D` / `RectangleShape2D`, `14x18` at `(0, 4)`)
  - `MeleePivot` (`Node2D` at `(0, 0)`)
    - `MeleeHitbox` (`Area2D`, `position = (20, 0)`, `monitoring = false`)
      - `HitboxShape` (`CollisionShape2D` / `RectangleShape2D`, `22x24`, `disabled = true`)
    - `SlashVisual` (`AnimatedSprite2D` at `(28, 0)`, `SpriteFrames` with `sword_attack_effect`, hidden/stopped when idle)
    - `Marker2D` (`Marker2D` — sheathed diagonally across the back when idle/moving, moved to `(6, ±3)` in the hand when attacking)
      - `WeaponSprite` (`Sprite2D` at `(10, 0)`, `rotation = PI/4`, always visible while alive; sweeps across `weapon_swing_arc = 2.7` rad during attacks)

## Requirements & Behavior
- **Movement, Jump & Directional Animation (`PlayerAnimator` + `ElevationComponent`):**
  - Uses `Input.get_vector("move_left", "move_right", "move_up", "move_down")` at `move_speed = 120.0` and `jump` (`jump_velocity = 165.0`, `jump_gravity = 520.0`) via `ElevationComponent`.
  - Updates `facing_dir` (defaults to `Vector2.RIGHT`) whenever movement input is non-zero and not dashing.
  - `Player._sync_elevation_visuals()` is the single source of truth for `CharacterSprite`, `MeleePivot`, and `BackEquipmentRig` `position.y` (`_base_y - (elevation.z + _combat.get_extra_visual_z())`), updated on elevation changes and at the end of `_physics_process()`.
  - `PlayerAnimator.update_movement()` resolves direction cleanly (`down`, `up`, `right` with `flip_h` for west) with priority `Dead > Dash > Attack > Airborne > Grounded Move > Grounded Idle`:
    - **Grounded Idle / Move:** Plays `idle_*` (1 frame) or `walk_*` (4 frames at `walk_anim_speed_scale = 2.0`), with a brief landing squash (`notify_landed()`) easing back to `_base_scale`.
    - **Airborne (Idle or Moving):** Holds phase-selected `walk_*` jump poses based on `z_velocity` (rising leap stride -> apex tuck -> falling brace) with takeoff stretch (`notify_jump()`) and fall stretch—never air-walking or snapping to `idle_*` when releasing movement mid-air.
    - **Attacking (Armed or Unarmed, Grounded or Airborne):** Phase-locks `attack_*` frames (`STARTUP` 0–1, `ACTIVE` 2–3, `RECOVERY` 4) to `PlayerCombat.get_attack_phase()` / `get_attack_phase_progress()`, while `PlayerCombat` drives weapon/body pose and spawns all world-space VFX at `_get_air_origin()` (`- elevation.z`) with a single gentle air-attack stall per jump (`_air_attack_stall_used`).
- **Dash:**
  - Triggered by `dash` (`dash_speed = 320.0`, `dash_duration = 0.14`, `dash_cooldown = 0.45`, `dash_anim_speed_scale = 4.0`).
  - Dashes in the current input direction if non-zero, otherwise `facing_dir`.
  - Plays `dash_right` (with `flip_h = _dash_dir.x < 0.0` for left; falls back to `idle_left` if `dash_right` is not in `SpriteFrames`) on horizontal dashes, and sped-up `idle_up`/`idle_down` on vertical dashes.
  - Briefly tints `AnimatedSprite2D.modulate` lighter during the dash and restores `Color.WHITE` on completion.
  - Adds temporary physics collision exceptions (`add_collision_exception_with()`) for all `"enemies"` during the dash so the player can dash through crowds to safety while still colliding with arena walls, clearing the exceptions when the dash ends or on death.
- **Health & Damage (`take_damage(amount, knockback_dir)`):**
  - `max_hp = 5`, `invincibility_duration = 0.6`, `hurt_knockback_strength = 160.0`, `hurt_knockback_decay = 700.0`.
  - Emits `health_changed(current_hp, max_hp)` on `_ready()` and whenever `hp` changes.
  - Ignores damage while `_invincibility_timer > 0.0`, `_is_dashing`, or `_is_dead`.
  - Flashes `AnimatedSprite2D.modulate` red briefly via a real-time timer (`get_instance_id()`), applies knockback, and at `0` HP plays `death` once (pausing on the last frame via `animation_looped`) and emits `died`.
- **Melee Attack:**
  - While not attacking, `_sheathe_weapon()` resets `MeleePivot.rotation = 0.0` and straps `Marker2D` diagonally across the hero's back (`(7, -7)` at `3*PI/4` rad, or `(-7, -7)` at `PI/4` rad when facing left). `_update_melee_order()` places `MeleePivot` in front of `CharacterSprite` when facing up (back visible to camera) and behind `CharacterSprite` when facing down or sideways.
  - Triggered by `attack` (`attack_duration = 0.16`, `attack_cooldown = 0.28`, `attack_damage = 1`, `weapon_swing_arc = 2.7`).
  - `_start_attack()` draws the sword into the hand (`Marker2D` at `(6, ±3)`), rotates `MeleePivot` to `facing_dir.angle()`, sweeps `Marker2D.rotation` from `-weapon_swing_arc * 0.5` to `+weapon_swing_arc * 0.5` with cubic ease-out over `attack_duration` (with `MeleePivot` behind `CharacterSprite` when `facing_dir.y < 0.0`), enables `MeleeHitbox` (`monitoring = true`, `CollisionShape2D.disabled = false`), and shows and plays `SlashVisual` (`sword_attack_effect`, with `speed_scale` scaled to complete all frames within `attack_duration`), then hides/stops `SlashVisual` and returns the sword to the back on `_end_attack()`.
  - Tracks `_hit_targets` per swing so each target is hit at most once per attack.
  - Connects `body_entered` and `area_entered`; if `target.has_method("take_damage")`, computes the outward normalized knockback vector `(target.global_position - global_position).normalized()` (falling back to `facing_dir`) and calls `target.take_damage(attack_damage, knockback_dir)`.
