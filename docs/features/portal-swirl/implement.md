# Portal Swirl Animation Specification

## Purpose
Animates the vortex inside a static portal `Sprite2D` (such as `DungeonPortal` using `assets/sprites/village/others/dungeon_portal-export.png`) without moving or rotating the sprite node itself. Only pixels within a defined circle swap colors continuously around the circle, leaving the surrounding stone arch and steps untouched.

## Key Files
- `scripts/components/portal_swirl.gd` — `Sprite2D` component script that builds an in-memory `ImageTexture` and rotates pixel colors inside `swirl_radius` around `swirl_center`.
- `scenes/zones/village/village.tscn` — Attaches `portal_swirl.gd` to `Portals/DungeonPortal/Sprite2D`.
- `assets/sprites/village/others/dungeon_portal-export.png` — `48x48` dungeon portal sprite whose vortex opening is centered near `(24.0, 22.5)` with radius `7.5` px.

## Node Hierarchy
```text
DungeonPortal (Area2D, scripts/arena/zone_portal.gd)
├── Sprite2D (Sprite2D, scripts/components/portal_swirl.gd, texture = dungeon_portal-export.png)
├── PortalLabel (Label)
└── CollisionShape2D (CollisionShape2D)
```

## Exports
- `swirl_center: Vector2 = Vector2(24.0, 22.5)` — Circle center in sprite pixel coordinates.
- `swirl_radius: float = 7.5` — Circle radius in pixels; pixels beyond this distance are never modified.
- `swirl_speed: float = 2.5` — Angular velocity in radians/second (positive = clockwise, negative = counter-clockwise).
- `swirl_twist: float = 0.0` — Optional extra angular twist (in radians) from outer rim to center.
- `animation_fps: float = 15.0` — Step rate in FPS (`0.0` updates every frame).

## Required Behavior
- In `_ready()`, clone `texture.get_image()` (decompressed and converted to `FORMAT_RGBA8` if needed) into `_source_image` and `_animated_image`, precompute all pixels whose centers `(x + 0.5, y + 0.5)` lie within `swirl_radius` of `swirl_center`, and assign a runtime `ImageTexture` (`_runtime_texture`) to `texture`.
- In `_process(delta)`, advance `_angle_offset` (stepped by `animation_fps` when `> 0.0`) and for each cached swirl pixel, sample `_source_image` at `pixel.angle - _angle_offset - twist` along the same radius `pixel.dist`, copy that pixel color into `_animated_image`, and call `_runtime_texture.update(_animated_image)`.
- Pixels outside `swirl_radius` are never rewritten, and `_source_image` is never mutated, preventing color smearing or drift over time.
