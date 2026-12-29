# Guide: How `Player` Works (`scenes/player.tscn` & `scripts/player.gd`)

This guide explains the Godot concepts behind the `Player` feature so you can read, tweak, and extend it comfortably.

---

## 1. Scene Tree (`scenes/player.tscn`)
- **`Player` (`CharacterBody2D`):** Godot's built-in 2D physics body for player/enemy movement. Calling `move_and_slide()` moves it smoothly and slides along walls (`StaticBody2D`) instead of getting stuck.
- **`CharacterSprite` (`AnimatedSprite2D`):** Displays the player's 32×32 chibi sprite sheets (`idle_*`, `walk_*`, `attack_*` for South/North/East, with `flip_h = true` for West). `PlayerAnimator` handles state transitions cleanly in priority order: `Dead > Dash > Attack > Airborne > Grounded Move > Grounded Idle`.
  - On the ground, moving loops `walk_*` at `walk_anim_speed_scale` (`2.0`) and stopping switches to `idle_*`.
  - In the air (`elevation.z > 0`), both moving and stationary jumps hold phase-matched `walk_*` frames (rising leap stride → apex tuck → falling brace) with subtle takeoff/landing squash-and-stretch instead of playing a ground walk loop in mid-air.
  - During any attack (armed or unarmed, on ground or in the air), `attack_*` frames (`0..4`) stay phase-locked to `PlayerCombat` (`Startup` → `Active` → `Recovery`), while `Player._sync_elevation_visuals()` keeps `CharacterSprite`, `MeleePivot`, and `BackEquipmentRig` vertically aligned at `_base_y - total_z` and all attack VFX spawn at the player's airborne height.
- **`modulate` for Dash Tint:** Since `AnimatedSprite2D` doesn't have a `.color` property like `ColorRect`, we tint it with `sprite.modulate = Color(1.35, 1.5, 1.6, 1.0)` during a dash and reset it to `Color.WHITE` when the dash ends.
- **`BodyCollision` (`CollisionShape2D` / `RectangleShape2D`, `14x18` at `(0, 4)`):** Centered on the player's lower body/feet so `Player` origin `(0, 0)` matches the sprite center and movement feels forgiving around corners.
- **`MeleePivot` (`Node2D`) -> `MeleeHitbox` (`Area2D`), `SlashVisual` (`AnimatedSprite2D`), & `Marker2D/WeaponSprite` (`Sprite2D`):**
  - `MeleePivot` sits at the player's center `(0, 0)`.
  - `MeleeHitbox` sits at `(20, 0)` and `SlashVisual` sits at `(28, 0)`.
  - When not attacking, `_sheathe_weapon()` keeps `MeleePivot` unrotated and places `Marker2D` at `(±7, -7)` angled diagonally across the hero's back (drawn behind `CharacterSprite` when facing down/sideways, and in front of `CharacterSprite` when facing up so it rests over the back/cape).
  - During an attack, `MeleePivot` rotates to `facing_dir.angle()`, `Marker2D` moves to the hand grip `(6, ±3)`, and `Marker2D.rotation` sweeps across `weapon_swing_arc` (`2.7` rad) in sync with `_attack_timer` (with `MeleePivot` behind `CharacterSprite` when swinging upward) before sheathing back onto the back in `_end_attack()`.

---

## 2. Key GDScript Concepts in `scripts/player.gd`
- **`@export var ...`:** Exposes variables (`move_speed`, `dash_speed`, `attack_damage`, etc.) in the Godot Inspector so you can tune game feel without editing code.
- **`@onready var ...`:** Grabs child nodes (like `$MeleePivot/MeleeHitbox`) right when the scene enters the tree.
- **`_physics_process(delta)`:** Runs at a fixed physics tick (60 FPS by default). Always put `CharacterBody2D` movement and `move_and_slide()` here, multiplied or scaled properly using `delta` (seconds since last frame).
- **`Input.get_vector("move_left", "move_right", "move_up", "move_down")`:** Returns a normalized `Vector2` (length `1.0` even diagonally, so diagonal movement isn't faster than cardinal movement).
- **Timers as floats:** Instead of creating many `Timer` nodes, we count down `_dash_timer`, `_dash_cooldown_timer`, `_attack_timer`, and `_attack_cooldown_timer` by subtracting `delta` each frame.

---

## 3. How the Melee Hitbox Prevents Double-Hits
- `MeleeHitbox` (`Area2D`) has `monitoring = false` and its `CollisionShape2D` has `disabled = true` when idle.
- When `attack` is pressed, `_start_attack()` clears `_hit_targets`, enables `monitoring` and the shape, and plays `SlashVisual`'s `sword_attack_effect` animation (automatically scaling `speed_scale` so all frames finish within `attack_duration`). When the attack ends (or the player dies), `SlashVisual` is hidden and stopped.
- When an enemy enters (`body_entered` or `area_entered`), `_try_hit_target(target)` checks:
  1. `target != self` and `target not in _hit_targets` (so one swing only hits each enemy once).
  2. `target.has_method("take_damage")` (duck-typing: any enemy or breakable object with `take_damage` works!).
  3. Calculates the outward vector `(target.global_position - global_position).normalized()` and calls `target.take_damage(attack_damage, knockback_dir)`.

---

## 4. Player Health, Invincibility & Signals
- `Player` has `max_hp = 5` and `invincibility_duration = 0.6`.
- When an enemy's attack lands, `take_damage(amount, knockback_dir)` subtracts HP, emits `health_changed(hp, max_hp)` so the HUD updates automatically, and grants brief invincibility frames (`_invincibility_timer`), while dashing (`_is_dashing`) also grants i-frames and temporarily ignores `"enemies"` body collisions (`add_collision_exception_with()`) so you can dash out of crowds while still stopping at walls.
- At `0` HP, `Player` plays the `death` animation once (stopping on the last frame in `_on_sprite_animation_looped()`), emits `died`, and stops processing movement/attacks.

## Weapon Combos & Jump-Slam Finisher
- Each `WeaponData` (`scripts/items/weapon_data.gd`) defines a `weapon_type` (`SWORD`, `AXE`, `GREATSWORD`, `FALCHION`, `SPEAR`, `UNARMED`) and returns an array of `AttackStepData` (`scripts/items/attack_step_data.gd`) from `get_combo_steps()`.
  - **Sword (`build_default_sword_combo`):** 4 fast alternating slashes + a lunging thrust finisher.
  - **Axe (`build_default_axe_combo`):** 3 sword-style slashes followed by a `JUMP_SLAM` finisher where the player leaps into the air (`jump_height`) and slams down, spawning a circular `SkillAoeRing` (`slam_radius`) that damages and knocks back all nearby enemies.
  - **Greatsword (`build_default_greatsword_combo`):** 3 slow, wide, high-damage swings with strong knockback.
- To customize any weapon's combo in the Godot Inspector, populate its `combo_steps` array on the `.tres` resource (leaving `combo_steps` empty uses the weapon type's default combo).
