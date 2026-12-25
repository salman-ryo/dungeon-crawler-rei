# Feature: Monster Pack Enemies

## Purpose
Provide 25 ready-to-instance 4-directional animated enemy variants (8 monster families) using a maintainable, scalable Godot 4 architecture without duplicating node hierarchies or embedding hundreds of texture references inside `.tscn` files.

## Files & Directory Layout
- **Raw Frames:** `assets/spritesheets/characters/enemies/frames/<monster>/` (25 folders, 104 `64x64` PNGs each, 2,600 frames total)
- **SpriteFrames Resources:** `data/enemies/sprite_frames/<monster>.tres` (25 `SpriteFrames` resources mapping `idle_*`, `walk_*`/`fly_*`, `attack_*`, `hurt_*`, `death_*` across `down`, `left`, `right`, `up`)
- **Base Scene:** `scenes/enemies/monster_base.tscn` (`CharacterBody2D` using `scripts/enemy/enemy.gd`)
- **Inherited Enemy Scenes:** `scenes/enemies/<family>/<monster>.tscn`
  - `bat/`: `bat_cave`, `bat_jade`, `bat_night`
  - `ghost/`: `ghost_bog`, `ghost_ember`, `ghost_shade`
  - `goblin_archer/`: `goblin_archer_desert`, `goblin_archer_dusk`, `goblin_archer_forest`
  - `ladybird/`: `ladybird_mint`, `ladybird_ruby`, `ladybird_sun`
  - `mushroom/`: `mushroom_chanterelle`, `mushroom_inkcap`, `mushroom_moss`
  - `rhino_beetle/`: `rhino_beetle_mahogany`, `rhino_beetle_rose`, `rhino_beetle_scarab`
  - `slime/`: `slime_acid`, `slime_ember`, `slime_grape`, `slime_honey`
  - `stag_beetle/`: `stag_beetle_amethyst`, `stag_beetle_emerald`, `stag_beetle_verdigris`
- **Animator:** `scripts/enemy/enemy_animator.gd`

## Node Hierarchy (`monster_base.tscn`)
```text
MonsterBase (CharacterBody2D, enemy.gd)
├── BodyCollision (CollisionShape2D, foot-aligned CapsuleShape2D r=6 h=18 rotated 90° at (0, -6))
├── Hurtbox (Area2D, monitoring=false, monitorable=true)
│   └── HurtboxShape (CollisionShape2D, 26x30 RectangleShape2D at (0, -15))
├── DetectionArea (Area2D, monitorable=false)
│   └── DetectionShape (CollisionShape2D, r=120 CircleShape2D)
└── EnemyVisual (AnimatedSprite2D, position=(0, -28), animation="idle_down")
```

Per-family overrides in `entities/enemies/variants/<family>/*.tscn` align `BodyCollision`, `HurtboxShape`, `hp_bar_offset`, `body_height`, and `EnemyVisual.position` (`(0, -24)` for `ghost_*`, `(0, -10)` for `bat_*`) so every enemy's `(0, 0)` origin sits at its ground contact point.

## Animation & Behavior
- `SpriteFrames` resources standardize `fly` frames to `walk_<dir>` so all 25 monsters share one locomotion convention.
- `scripts/enemy/enemy_animator.gd` resolves dedicated `left`/`right`/`up`/`down` animations without `flip_h` mirroring when both `left` and `right` exist, supports directional `attack_<dir>`, `hurt_<dir>`, and `death_<dir>`, and connects both `animation_looped` and `animation_finished` for death cleanup.
- Existing non-directional (`orc.tscn`) and 3-way (`mage.tscn`) enemies remain backwards-compatible.
