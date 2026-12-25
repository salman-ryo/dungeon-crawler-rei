# Portal Swirl & Warp Animation Specification

## Purpose
Animates the vortex inside static portal `Sprite2D` nodes (`dungeon_portal-export.png` on `DungeonPortal`, `ReturnToTownPortal`, `NextFloorPortal`, `NextZonePortal`, and `VillagePortal`) without moving or rotating the sprite node itself, and accelerates into a high-speed vortex twist surge during teleportation warps.

## Key Files
- `components/portal_swirl.gd` — `Sprite2D` component that builds an in-memory `ImageTexture`, rotates pixels inside `swirl_radius` around `swirl_center`, and exposes `set_warp_surge(active)` for departure/arrival spin bursts.
- `world/props/zone_portal.gd` — Manages `Glow` pulse, `set_warp_active()`, and `TeleportWarpVFX.play_portal_departure()`.
- `world/village/village.tscn` / `world/dungeon/procedural_subzone_room.gd` / `world/dungeon/room_2.tscn` — Attach `portal_swirl.gd` to portal `Sprite2D`s.
- `assets/art/village/others/dungeon_portal-export.png` — `48x48` dungeon portal sprite whose vortex opening is centered near `(24.0, 22.5)` with radius `7.5` px.

## Exports & Methods
- `swirl_center: Vector2 = Vector2(24.0, 22.5)` — Circle center in sprite pixel coordinates.
- `swirl_radius: float = 7.5` — Circle radius in pixels; pixels beyond this distance are never modified.
- `swirl_speed: float = 2.5` — Angular velocity in radians/second (positive = clockwise, negative = counter-clockwise).
- `swirl_twist: float = 0.0` — Optional extra angular twist (in radians) from outer rim to center.
- `animation_fps: float = 15.0` — Step rate in FPS (`0.0` updates every frame).
- `set_warp_surge(active: bool)` — Ramps `animation_fps` to `60.0`, `swirl_speed` to `max(16.0, base * 6)`, and `swirl_twist` to `2.4` during warps, then eases smoothly back to base values.
