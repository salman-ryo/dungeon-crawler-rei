# Guide: Adding Custom Pixel Art & Character Sprites in Godot 4.7

Right now, our scenes (`Player`, `Enemy`, `MiniBoss`, `Arena`) use `ColorRect` nodes as simple colored-box placeholders. This lets us test movement, collisions, and combat feel first. When you're ready to swap in real pixel art, here is how it works in Godot 4.7.

---

## 1. Preparing & Importing Pixel Art (`assets/`)
1. Place your `.png` spritesheets or tilesets inside `assets/` (for example, `assets/sprites/player.png`).
2. Because `project.godot` already sets `textures/canvas_textures/default_texture_filter=0` (`Nearest`), Godot will automatically render your pixel art **crisp and sharp** without blurry bilinear smoothing.
3. For a `480x270` viewport, standard character sprites are usually **`16x16`** or **`24x24`** (and mini-bosses **`32x32`**) so they match the scale of our current `ColorRect` placeholders.

---

## 2. Replacing a `ColorRect` with a Static or Spritesheet `Sprite2D`
In `scenes/player.tscn` (or `enemy.tscn` / `mini_boss.tscn`):
1. Open the scene in the Godot Editor.
2. Delete or hide the `Visual` (`ColorRect`) node.
3. Add a **`Sprite2D`** child node (you can name it `Sprite2D` or `Visual`).
4. Drag your `.png` from the FileSystem dock into **Texture** in the Inspector.
5. If it's a **spritesheet** (grid of frames):
   - Set **Animation -> Hframes** (columns) and **Vframes** (rows).
   - Change **Frame** to pick the current frame.
6. Keep `Offset -> Centered` checked (`true`) so the sprite aligns with the `CollisionShape2D` at `(0, 0)`.

> **Code note:** In `scripts/player.gd` and `scripts/enemy.gd`, the script currently references `@onready var visual: ColorRect = $Visual` to tint/flash on dash or hit. When switching to `Sprite2D`, change the type to `Sprite2D` and use `visual.modulate = Color.WHITE` (or a flash shader) instead of `visual.color`.

---

## 3. Animating Characters (`AnimatedSprite2D` or `AnimationPlayer`)
Two common ways to animate in Godot:

### Option A: `AnimatedSprite2D` (Fastest for 2D pixel art)
1. Use **`AnimatedSprite2D`** instead of `Sprite2D`.
2. In the Inspector, create a new **`SpriteFrames`** resource and click it to open the **SpriteFrames** panel at the bottom.
3. Add animations like `idle`, `run`, `dash`, `attack`, and `hit`, and slice your spritesheet using the grid icon (**Add frames from Sprite Sheet**).
4. In GDScript, call `animated_sprite.play("run")` or `animated_sprite.flip_h = facing_dir.x < 0`.

### Option B: `Sprite2D` + `AnimationPlayer` (Best for syncing hitboxes)
1. Keep `Sprite2D` and add an **`AnimationPlayer`** node.
2. Create animations (`idle`, `run`, `attack_1`, etc.) and keyframe `Sprite2D:frame` over time.
3. **Why this is great for hack-and-slash:** You can also keyframe `MeleeHitbox/CollisionShape2D:disabled` and `MeleeHitbox:monitoring` directly on the timeline so the hitbox is only active on the exact sword-swing frames!

---

## 4. Arena & Dungeon Art (`TileMapLayer`)
Instead of `Floor` and `Walls` `ColorRect`s:
1. Add a **`TileMapLayer`** node in `scenes/arena.tscn` (or future dungeon rooms).
2. Create a **`TileSet`** resource with your `16x16` dungeon tileset PNG.
3. Add a **Physics Layer** inside the `TileSet` and paint collision boxes onto wall tiles—then painting wall tiles automatically creates wall collisions!
