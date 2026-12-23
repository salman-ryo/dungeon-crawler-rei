# Portal Swirl Animation Guide

## What Was Built
We added a reusable `Sprite2D` script at `scripts/components/portal_swirl.gd` and attached it to `Portals/DungeonPortal/Sprite2D` in `scenes/zones/village/village.tscn` (`assets/sprites/village/others/dungeon_portal-export.png`).

When the game runs, the stone arch of the portal stays completely still while the purple and cyan vortex pixels inside the archway continuously swirl round and round.

---

## How It Works
Instead of rotating the `Sprite2D` node or modifying the `.png` file on disk, the script animates **pixel colors inside a circle** in memory:

1. **Keep a clean copy of the original image (`_source_image`):**
   - In `_ready()`, the script reads `texture.get_image()` into `_source_image`, makes a writable copy `_animated_image`, and wraps `_animated_image` in a runtime `ImageTexture`.
   - Why copy from `_source_image` instead of copying from the *already-changed* `_animated_image`? If pixels kept copying from the previous frame on a small `48x48` grid, rounding errors would quickly smear and lose colors! Sampling from `_source_image` at an increasing angle keeps the pixel art razor-sharp forever.

2. **Find only the pixels inside the swirl circle (`_build_swirl_pixels()`):**
   - For each pixel `(x, y)`, we measure the distance from its center `(x + 0.5, y + 0.5)` to `swirl_center` (`Vector2(24.0, 22.5)`).
   - If `dist <= swirl_radius` (`7.5` pixels), we save its coordinates, distance `dist`, and starting `angle`.
   - Every pixel outside `swirl_radius` (the stone pillars, arch, shadow, and steps) is ignored and stays untouched.

3. **Slide the sample spots round and round (`_advance_swirl()` & `_apply_swirl()`):**
   - Over time, `_angle_offset` increases by `swirl_speed * step_delta`.
   - Each pixel inside the circle looks up a spot further along the circle at the same `dist`:
     ```gdscript
     var source_angle: float = pixel["angle"] - _angle_offset - twist
     var source_pos: Vector2 = swirl_center + Vector2(cos(source_angle), sin(source_angle)) * dist
     ```
   - It copies the color of that pixel from `_source_image` into `_animated_image` and calls `_runtime_texture.update(_animated_image)`.

---

## How to Tune or Reuse It
Select `Portals/DungeonPortal/Sprite2D` in `scenes/zones/village/village.tscn` and adjust the **Inspector** exports:
- **`Swirl Center`**: Pixel coordinates of the circle center (`(24, 22.5)` for `dungeon_portal-export.png`).
- **`Swirl Radius`**: Radius in pixels (`7.5` keeps the swirl strictly inside the archway opening).
- **`Swirl Speed`**: Speed in radians/second. Make it negative (e.g. `-2.5`) to spin the opposite direction.
- **`Swirl Twist`**: Set to `0.0` for pure circular rotation, or raise it (e.g. `0.8`) to twist the inner core faster than the outer edge.
- **`Animation Fps`**: Controls the pixel-art step cadence (`15.0` by default; `0.0` updates every render frame).

To use this on another portal `Sprite2D`, attach `res://scripts/components/portal_swirl.gd` to that `Sprite2D` and set `swirl_center` and `swirl_radius` to match its sprite.
