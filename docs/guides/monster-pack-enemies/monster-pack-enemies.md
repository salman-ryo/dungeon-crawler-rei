# Guide: Managing Many Enemy Variants (Monster Pack)

## What Was Built
We imported 25 enemy variants (2,600 individual PNG frames) and set up a clean, modular Godot architecture so adding or editing enemies stays simple:

1. **Raw Art (`assets/spritesheets/characters/enemies/frames/`)**: Holds all 25 monster folders (`bat_cave`, `slime_acid`, etc.), each with 104 `64x64` PNG frames.
2. **Animation Resources (`data/enemies/sprite_frames/*.tres`)**: Each monster has one `SpriteFrames` resource file that groups its 104 PNGs into 20 named animations (`idle_down/left/right/up`, `walk_down/left/right/up`, `attack_down/left/right/up`, `hurt_down/left/right/up`, `death_down/left/right/up`).
3. **Base Scene (`scenes/enemies/monster_base.tscn`)**: Defines the shared `CharacterBody2D`, collision shapes, `Hurtbox`, `DetectionArea`, `AnimatedSprite2D` (`EnemyVisual`), and `enemy.gd` script once.
4. **Inherited Scenes (`scenes/enemies/<family>/<monster>.tscn`)**: Each of the 25 enemy scenes inherits from `monster_base.tscn` and only overrides its `sprite_frames` resource and `@export` stats (`max_hp`, `move_speed`, etc.).

## Why This Pattern Scales
- **No copy-pasted node trees:** If you resize `DetectionArea` or add a shadow sprite to `monster_base.tscn`, all 25 monsters inherit the change automatically.
- **Tiny `.tscn` files:** Each monster scene is ~12 lines instead of ~1,000 lines of inline texture references.
- **Unified animator:** `scripts/enemy/enemy_animator.gd` automatically picks `left`, `right`, `up`, or `down` animations based on movement/attack direction, while keeping `orc.tscn` and `mage.tscn` working as before.

## How to Customize or Add a New Monster
- **Tune stats:** Open any scene under `scenes/enemies/<family>/<monster>.tscn` and adjust `max_hp`, `move_speed`, `contact_damage`, or `attack_lunge_speed` in the Inspector.
- **Adjust animation speed:** Open `data/enemies/sprite_frames/<monster>.tres` in the Godot Inspector (`SpriteFrames` dock) and change FPS per animation.
- **Spawn in a level:** Drag any `.tscn` from `scenes/enemies/<family>/` into `Entities` in `scenes/arena.tscn` (or preload it in a spawner script).
