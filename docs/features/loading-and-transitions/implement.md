# Loading & Transitions Specification

## Purpose
Eliminates main-thread freeze/stuck frames during zone and room transitions using a 3-phase pipeline:
1. **Phase 1 — Curtain / Radial Warp Transition, Input Lock & Async Threaded Loading:** Immediately locks player input/menus and closes the screen via either a smooth dark `fade_out()` (doors/retries) or a centered arcane radial iris `warp_out()` (`warp_transition.gdshader` for portals and teleport circles), then polls `ResourceLoader.load_threaded_request()` / `load_threaded_get_status()` in the background. If loading exceeds `loader_show_delay` (`0.15s`), a pixel-art spinner, contextual loading label, and progress bar appear.
2. **Phase 2 — Background Preloading, Cached Fast-Path & Warp Arrival:** `Dungeon` silently preloads unvisited `Doors/*` targets and reuses `_room_instances`, while `Main` and `ProceduralDungeon` delegate portal/circle arrivals to `TeleportWarpVFX.run_arrival_sequence()` so the hero beams down or emerges from the portal concurrently as `warp_in()` opens.
3. **Phase 3 — Location Banner:** Displays a non-blocking top-center two-line or single-line location banner (`"Oakhaven Village"`, `"CAVERN\nFloor 1 – Area A"`) after the curtain reveals.

## Key Files
- `ui/overlays/transition_overlay.tscn` & `ui/overlays/transition_overlay.gd` — High-layer (`layer = 100`, `PROCESS_MODE_ALWAYS`) `CanvasLayer` holding `Curtain`, `LoadingPanel`, and `LocationBanner`.
- `assets/shaders/warp_transition.gdshader` — Radial spiral iris wipe with glowing arcane rim centered on `center_uv`.
- `core/main.tscn`, `core/main.gd`, `world/dungeon/procedural_dungeon.gd`, `world/dungeon/dungeon.gd` — Drive `fade_out`/`fade_in` and `warp_out`/`warp_in` + `TeleportWarpVFX.run_arrival_sequence()`.

## Exports & Methods (`transition_overlay.gd`)
- `signal transition_started` / `signal transition_finished`
- `@export var loader_show_delay: float = 0.15`
- `@export var banner_hold_seconds: float = 1.6`
- `fade_out(duration, loading_text)` / `fade_in(duration, location_title, location_subtitle)`
- `warp_out(duration, center_uv, warp_color, loading_text)` / `warp_in(duration, center_uv, warp_color, location_title, location_subtitle)`
- `load_scene_async(scene_path)` / `show_location_banner(title, subtitle)` / `is_transitioning()`
