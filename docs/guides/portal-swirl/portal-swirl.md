# Portal Swirl & Warp Animation Guide

## What Was Built
We added a reusable `Sprite2D` script at `components/portal_swirl.gd` and attached it to `Portals/DungeonPortal/Sprite2D` in `world/village/village.tscn`, `VillagePortal` in `world/dungeon/room_2.tscn`, and every dynamically spawned portal in `world/dungeon/procedural_subzone_room.gd` (`assets/art/village/others/dungeon_portal-export.png`).

When the game runs, the stone arch of each portal stays completely still while the purple and cyan vortex pixels inside the archway continuously swirl round and round — and surge into high-speed twist motion whenever a player warps in or out!

---

## How It Works
Instead of rotating the `Sprite2D` node or modifying the `.png` file on disk, the script animates **pixel colors inside a circle** in memory:

1. **Keep a clean copy of the original image (`_source_image`):**
   - In `_ready()`, the script reads `texture.get_image()` into `_source_image`, makes a writable copy `_animated_image`, and wraps `_animated_image` in a runtime `ImageTexture`.
   - Sampling from `_source_image` at an increasing angle keeps the `48x48` pixel art razor-sharp forever without smearing.

2. **Find only the pixels inside the swirl circle (`_build_swirl_pixels()`):**
   - For each pixel `(x, y)`, we measure distance from `(x + 0.5, y + 0.5)` to `swirl_center` (`Vector2(24.0, 22.5)`).
   - Pixels within `swirl_radius` (`7.5` px) rotate; the stone pillars, arch, shadow, and steps remain untouched.

3. **Slide the sample spots and surge during warps (`set_warp_surge()`):**
   - Over time, `_angle_offset` advances by `swirl_speed * step_delta` plus optional radial `swirl_twist`.
   - When `ZonePortal` or `TeleportWarpVFX` calls `set_warp_surge(true)`, `PortalSwirl` smoothly ramps `swirl_speed` (`2.5 -> 16+` rad/s), `swirl_twist` (`0 -> 2.4`), and `animation_fps` (`15 -> 60`), then eases back to idle after the warp finishes.

---

## How to Tune or Reuse It
Select a portal's `Sprite2D` in the Inspector and adjust:
- **`Swirl Center` / `Swirl Radius`**: Center (`(24, 22.5)`) and pixel radius (`7.5`) of the vortex opening.
- **`Swirl Speed` / `Swirl Twist`**: Idle rotation velocity (negative reverses spin) and center-to-rim twist.
- **`Animation Fps`**: Idle pixel-art step cadence (`15.0` by default; `0.0` updates every frame).
