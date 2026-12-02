# Project State Tracker

## Current Project State
- **Engine:** Godot `4.7.2.stable.official.ed1daf0bf` (Forward Mobile / D3D12)
- **Main Scene:** `res://scenes/arena.tscn`
- **Resolution:** `480x270` (`viewport` stretch mode, `keep` aspect, `Nearest` texture filter, 2D pixel snapping enabled)
- **Status:** Playable prototype with player movement/dash/melee, chase enemies, mini boss, and bounded arena.

## Implemented Features
| Feature | Spec | Key Files | Status |
| :--- | :--- | :--- | :--- |
| Project Setup | [implement.md](features/project-setup/implement.md) | `project.godot`, `scenes/`, `scripts/`, `assets/`, `data/` | Done |
| Player | [implement.md](features/player/implement.md) | `scenes/player.tscn`, `scripts/player.gd` | Done |
| Enemy | [implement.md](features/enemy/implement.md) | `scenes/enemy.tscn`, `scripts/enemy.gd` | Done |
| Mini Boss | [implement.md](features/mini-boss/implement.md) | `scenes/mini_boss.tscn`, `scripts/enemy.gd` | Done |
| Arena | [implement.md](features/arena/implement.md) | `scenes/arena.tscn` | Done |

## Change & Decision Log
- **2026-11-30 — Project & Core Directories:** Configured `project.godot` for `480x270` pixel-art rendering, added `move_up`, `move_down`, `move_left`, `move_right`, `attack`, and `dash` input actions, and created `scenes/`, `scripts/`, `assets/`, and `data/`.
- **2026-11-30 — Player Prototype:** Implemented `Player` (`CharacterBody2D`) with 8-way movement, cooldown-gated dash, and directional `MeleePivot/MeleeHitbox` (`Area2D`) passing outward knockback vectors to `take_damage`.
- **2026-11-30 — Enemy Prototype:** Implemented `Enemy` (`CharacterBody2D`) with `max_hp = 3`, `DetectionArea` chase behavior, knockback decay, white hit-flash, real-time hit-stop (`Engine.time_scale`), subtle `Camera2D` shake, and `queue_free()` at `0` HP.
- **2026-11-30 — Freed Lambda Capture Fix:** Fixed `Lambda capture at index 0 was freed` in `scripts/enemy.gd` by skipping `_flash_white()` on lethal hits and capturing `visual.get_instance_id()` (`int`) instead of an `Object` reference in the real-time timer callback.
- **2026-11-30 — Mini Boss Added:** Added `scenes/mini_boss.tscn` (`MiniBoss` reusing `scripts/enemy.gd` with `max_hp = 10`, `move_speed = 20.0`, `20x32` visual, `20x28` body, `22x30` hurtbox) and placed it in `scenes/arena.tscn` at `(240, 75)` alongside wall visuals.
- **2026-11-30 — Documentation & State Rules:** Created `AGENTS.md`, `docs/STATE_TRACKER.md`, and `docs/features/*/implement.md` specs.
- **2026-11-30 — Game Design & Feature Roadmap:** Created `docs/GAME_DESIGN.md` defining the Arcuz-inspired hybrid hub + procedural room-and-corridor dungeon crawler vision, vertical slice scope, and 23-feature implementation roadmap.
- **2026-11-30 — Learning Guides & Rule Added:** Created `docs/guides/` (`adding-custom-art.md`, `player.md`, `enemy-and-arena.md`) and updated `AGENTS.md` to require beginner-friendly Godot learning guides alongside feature implementations.
- **2026-11-30 — Git Repository Initialized:** Ran `git init` and configured `.gitignore` for Godot 4+ (`.godot/`, `/android/`, exports, and OS/editor temp files).
- **2026-11-30 — Spider Sprite & Hit-Stop Slowdown Fix:** Updated `scenes/enemy.tscn` with spider `Sprite2D` (`assets/sprites/enemies/spider/east.png`, `18x18` body, `22x22` hurtbox) and `scripts/enemy.gd` (`CanvasItem` `modulate` + `flip_h`). Fixed `Engine.time_scale` getting stuck at `0.05` on enemy death by removing `is_instance_valid(self)` from the `SceneTreeTimer` reset callback.
- **2026-11-30 — Arena Win Condition:** Added `signal defeated` and `"enemies"` group management in `scripts/enemy.gd`, created `scripts/arena.gd`, and added `UI/WinLabel` (`"You win!"`) to `scenes/arena.tscn` when all enemies (including `MiniBoss`) are defeated.
- **2026-11-30 — Spider Procedural Movement Animation:** Added `_update_sprite_animation(delta)` in `scripts/enemy.gd` (scoped to `Sprite2D`/`AnimatedSprite2D` so `MiniBoss` `ColorRect` is unaffected) with `-2.0` px hop, `±0.12` rad wobble, squash-and-stretch, and smooth idle reset.
- **2026-12-01 — Player AnimatedSprite2D & Idle Animations:** Updated `scripts/player.gd` to reference `AnimatedSprite2D` (`sprite`), use `modulate` for the dash tint, and play directional idle animations (`idle_down`, `idle_up`, `idle_left` with `flip_h = true` for right) based on `facing_dir`.
- **2026-12-01 — Player Frame-0 Idle Pose:** Updated `_update_animation(is_moving)` in `scripts/player.gd` so the 4-frame directional animations play only while moving or dashing, and pause on `frame = 0` when idle.
- **2026-12-01 — Player Finish-Loop Walk Transition:** Added `_stop_after_loop` + `animation_looped` handling and `@export var walk_anim_speed_scale = 2.0` in `scripts/player.gd` so short directional taps complete at least one full 4-frame walk cycle before pausing on `frame = 0`.
- **2026-12-01 — Player Dash Animations:** Updated `_update_animation()` in `scripts/player.gd` with `@export var dash_anim_speed_scale = 4.0` to play `dash_right` (with `flip_h = true` for left, falling back to `idle_left` if `dash_right` is absent) on horizontal dashes, and sped-up `idle_up`/`idle_down` on vertical dashes.
- **2026-12-01 — Enemy HP Bars, Player HP & Top-Left HUD:** Added `ProgressBar` HP bars above enemies (`scripts/enemy.gd`, customized on `scenes/mini_boss.tscn`) and contact damage via slide collisions. Added `max_hp = 5`, `hp`, `invincibility_duration = 0.6`, `take_damage()`, `health_changed`, and `died` to `scripts/player.gd`, plus a top-left `PlayerHPBar` + `PlayerHPLabel` and `"You died!"` state in `scenes/arena.tscn` / `scripts/arena.gd`.
- **2026-12-01 — Player Death Animation:** Updated `scripts/player.gd` so reaching `0` HP plays the `death` animation (`scenes/player.tscn`) once and pauses on its final frame via `_on_sprite_animation_looped()`.
- **2026-12-01 — Arena Retry Button:** Added `UI/RetryButton` to `scenes/arena.tscn` and `scripts/arena.gd`, shown when either the player dies or all enemies are defeated, reloading the current scene on press.
- **2026-12-01 — Player Centering & Hitbox Alignment Fix:** Centered `AnimatedSprite2D` at `(0, 0)` and `CollisionShape2D` (`14x18`) at `(0, 4)` in `scenes/player.tscn` so `MeleePivot` rotates around the character's center in all 8 directions (`MeleeHitbox` `22x24` at `(20, 0)`). Enabled `monitorable = true` on `Enemy`/`MiniBoss` `Hurtbox` and updated `_try_hit_target()` in `scripts/player.gd` to resolve `Area2D` hurtbox parents cleanly.
- **2026-12-01 — Telegraphed Enemy Attacks, Separation & Dash i-Frames:** Replaced instant contact damage in `scripts/enemy.gd` with an `AttackState` state machine (`CHASE`, `WINDUP` with orange telegraph, `ATTACK` lunge, `COOLDOWN`), hit-interrupt stagger during `WINDUP`, and anti-clump separation force. Added dash invulnerability frames (`_is_dashing`) in `scripts/player.gd`.
- **2026-12-01 — Stop Enemy Attacks on Player Death:** Added `Player.is_dead()` in `scripts/player.gd` and `_has_living_target()` in `scripts/enemy.gd` so enemies clear `_target`, reset out of `WINDUP`/`ATTACK`, and stop chasing once the player dies.
- **2026-12-01 — Meaningful Scene Node Names:** Renamed generic `AnimatedSprite2D`/`Visual`/`CollisionShape2D` nodes to `CharacterSprite`, `EnemyVisual`, `BodyCollision`, `HitboxShape`, `HurtboxShape`, and `DetectionShape` across `player.tscn`, `enemy.tscn`, `mini_boss.tscn`, `player.gd`, and `enemy.gd`.
- **2026-12-02 — Animated Sword Slash Visual:** Updated `scripts/player.gd` for the new `AnimatedSprite2D` `SlashVisual` at `$MeleePivot/SlashVisual`, playing `&"sword_attack"` scaled to `attack_duration` on attack and stopping/hiding it on `_ready()`, `_end_attack()`, and death.
- **2026-12-02 — Sword Slash Effect Rename & Persistent WeaponSprite:** Renamed `SlashVisual` animation to `&"sword_attack_effect"` in `scenes/player.tscn` and `scripts/player.gd`, and added `$MeleePivot/Marker2D/WeaponSprite` tracking so the sword stays visible and rotates with `facing_dir` at all times while alive (hidden on death) while `SlashVisual` only plays during attacks.
- **2026-12-02 — Sword Grip Position & Swing Arc:** Repositioned `Marker2D` to `(6, ±3)` and `WeaponSprite` to `(10, 0)` at `PI/4` rotation in `scenes/player.tscn` so the hilt anchors at the hand, and added `weapon_idle_angle` (`-0.95`) + `weapon_swing_arc` (`2.7`) cubic ease-out swing in `scripts/player.gd` synchronized with `_attack_timer`.
- **2026-12-02 — Upward-Facing Sword Depth Order:** Added `_update_melee_order()` in `scripts/player.gd` to reorder `MeleePivot` before `CharacterSprite` via `move_child()` when `facing_dir.y < 0.0` so the character naturally covers the sword and slash when looking up without falling behind the arena floor.
- **2026-12-02 — Back-Sheathed Sword & Draw-on-Attack:** Added `_sheathe_weapon()` in `scripts/player.gd` so the sword rests diagonally across the hero's back when not attacking (behind `CharacterSprite` when facing down/sideways, in front when facing up) and moves to the hand grip `(6, ±3)` to swing only during attacks.
- **2026-12-02 — Subtle Camera Hit-Shake:** Reduced `Enemy` `shake_intensity` (`2.5` -> `0.6`) and `shake_duration` (`0.1` -> `0.07`) in `scripts/enemy.gd` and added a single-tween guard (`_shake_tween` metadata on `Camera2D`) so multi-hits do not stack competing shake tweens.
