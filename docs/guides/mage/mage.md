# Mage Enemy & Directional Enemy Animations

## What Was Built
- **Directional Animation Support (`scripts/enemy/enemy_animator.gd`):** `EnemyAnimator` now automatically detects whether an enemy's `AnimatedSprite2D` uses single-direction animations (`idle`, `walk`, like `orc.tscn`) or 4-way directional animations (`idle_down`, `idle_right`, `idle_up`, `walk_down`, `walk_right`, `walk_up`, like `mage.tscn`).
- **Arena Scene Link (`scenes/arena.tscn`):** The `Mage` node in `Entities` now instances `scenes/mage.tscn` directly instead of `orc.tscn` with a script override, so it uses the Mage's `SpriteFrames` and `AnimatedSprite2D` setup.

## How It Works in Godot
1. **Detecting Directional vs. Non-Directional Enemies:**
   `EnemyAnimator._uses_directional_anims()` checks if `&"idle"` is missing while any of `&"idle_down"`, `&"idle_right"`, `&"idle_up"`, or `&"idle_left"` has at least 1 frame (`frames.get_frame_count(anim_name) > 0`).
2. **Safe Frame-Count Guard (`_has_playable_anim`):**
   In `scenes/mage.tscn`, `walk_right` currently exists in `SpriteFrames` with `0` frames. Checking `get_frame_count(anim_name) > 0` prevents `AnimatedSprite2D` from playing an empty animation and disappearing — it falls back to `idle_right` until `walk_right` frames are added.
3. **Facing Direction & Horizontal Flipping:**
   `_facing_dir` updates from `velocity` while moving and `attack_dir` while attacking. When horizontal movement dominates (`absf(_facing_dir.x) >= absf(_facing_dir.y)`), `EnemyAnimator` plays `idle_right` / `walk_right` and sets `flip_h = _facing_dir.x < 0.0` so facing left mirrors the right-facing sprite.

## How to Customize / Finish Replacing Orc Placeholders
- **Add `walk_right` frames:** Open `scenes/mage.tscn` -> `AnimatedSprite2D` -> `SpriteFrames` -> select `walk_right` and add frames from your sprite sheet. `EnemyAnimator` will automatically start using `walk_right` as soon as it has > 0 frames.
- **Replace `attack1` and `death`:** Swap the frames in those animations in `scenes/mage.tscn` whenever your Mage sprites are ready — no script changes are needed unless you add directional attack animations later. (Hurt feedback now automatically uses the Mage's directional idle animation with a red `hurt_color` shade, so no separate `hurt` sprite sheet is required.)
- **Tune Mage & hurt stats:** Adjust `move_speed` in `scripts/enemy/mage/mage.gd` or `@export` values (`max_hp`, `hurt_duration`, `hurt_color`, `attack_range`, `detection_radius`, etc.) on the `Mage` node in `scenes/mage.tscn` or `scenes/arena.tscn`.
