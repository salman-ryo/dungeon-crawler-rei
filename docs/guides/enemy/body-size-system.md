# Body Size & Sprite Scale System

Standardized character and monster sizing for `dungeon-hack-slash` (`480x270` viewport, `Nearest` texture filter, pixel-snapped transforms).

---

## Core Rules

1. **Keep `scale = Vector2(1, 1)` whenever possible.**
   - In a `480x270` pixel-art game, non-integer scales (like `0.75` or `1.3`) cause uneven pixel sizes ("mixels") and shimmer during movement.
   - Author spritesheets at their **target in-game pixel size** so `scale` stays `Vector2(1, 1)` (or `0.5` / `2.0` only for temporary legacy assets).
2. **Use square power-of-two / multiple-of-16 frames.**
   - Standard frame sizes: `32x32`, `48x48`, `64x64`, `96x96`, `128x128`.
   - Leave ~15–25% breathing room inside the frame for weapons, capes, and swing arcs.
3. **Anchor at the feet.**
   - Align the character's feet near the bottom-center of the frame and use `sprite_offset` (e.g. `Vector2(0, -6)`) so `y_sort_enabled` sorts characters accurately by their ground contact point.

---

## Size Tiers

| Tier | Frame Size | Visual Body Height | Scale | Used For |
| :--- | :--- | :--- | :--- | :--- |
| **Tiny / Critter** | `32x32` | `14–20 px` | `1.0` | Slimes, bats, rats, small pets, projectiles |
| **Small** | `48x48` | `24–32 px` | `1.0` | Goblins, imps, child NPCs, compact enemies |
| **Standard (Default)** | `64x64` | `36–46 px` | `1.0` | **Hero (Player)**, **most NPCs** (e.g., Sir Kidnot, merchants, quest givers), standard humanoid enemies (skeletons, bandits, cultists) |
| **Large / Brute** | `96x96` | `54–72 px` | `1.0` | Ogres, minotaurs, armored knights, mini-bosses |
| **Boss / Colossal** | `128x128`+ | `80–110+ px` | `1.0` | Zone bosses, dragons, giant constructs |

---

## Quick Reference by Entity Type

- **Hero (Player):** `64x64` frame, `Vector2(1, 1)` scale (preferred standard).
- **NPCs:** `64x64` frame, `Vector2(1, 1)` scale for **most NPCs** (use `48x48` or `96x96` only for special cases like child/tiny NPCs or giant/mounted NPCs).
- **Swarm / Fodder Enemies:** `32x32` or `48x48` frame, `Vector2(1, 1)` scale.
- **Elite / Heavy Enemies:** `96x96` frame, `Vector2(1, 1)` scale.
- **Bosses:** `128x128` (or larger) frame, `Vector2(1, 1)` scale.

---

## Adjusting an Existing NPC

In `scenes/zones/village/village.tscn` (or any zone scene), select the `NPC` node and set:
- `sprite_texture`: your `64x64`-per-frame spritesheet
- `sprite_hframes`: number of columns in the sheet
- `sprite_scale`: `Vector2(1, 1)`
- `sprite_offset`: `Vector2(0, -6)` (tweak Y so the feet sit cleanly on the ground shadow)

---

## Enemy Foot-Anchoring & Variant Scaling
- All `MonsterBase` variants (`64×64` frames) offset `EnemyVisual` upward (`(0, -28)` for ground families, `(0, -24)` for ghosts, `(0, -10)` for bats) and place their `CapsuleShape2D` / `CircleShape2D` `BodyCollision` at the ground contact point (`(0, -6)` / `(0, -7)`) so `y_sort_enabled` always sorts by feet, matching `Player`.
- When `EnemyVariantApplier` scales an `ELITE` (`1.20×`) or `MINI_BOSS` (`1.40×`), it scales `EnemyVisual.position.y`, `BodyCollision`, `HurtboxShape`, `body_height`, and `ElevationComponent` shadows together so larger enemies grow upward from their feet and stay solid against the player.
