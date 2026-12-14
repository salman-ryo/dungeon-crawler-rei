# Loading & Transitions Specification

## Purpose
Eliminates main-thread freeze/stuck frames during zone and room transitions using a 3-phase professional pipeline:
1. **Phase 1 — Transition Curtain, Input Lock & Async Threaded Loading:** Immediately locks player input/menus and fades a dark curtain over the viewport, then polls `ResourceLoader.load_threaded_request()` / `load_threaded_get_status()` in the background. If loading exceeds `loader_show_delay` (`0.15s`), a pixel-art spinner, contextual loading label, and progress bar appear.
2. **Phase 2 — Adjacent Room Background Preloading & Cached Room Fast-Path:** `Dungeon` silently preloads unvisited `Doors/*` targets via `ResourceLoader.load_threaded_request()` as soon as a room is entered, and reuses `_room_instances` for instant cached transitions without flashing the loading panel.
3. **Phase 3 — Location Banner:** Displays a non-blocking top-center location banner (`"Oakhaven Village"`, `"Dungeon — Entry Hall"`, `"Dungeon — Crucible Depths"`) after the curtain reveals.

## Key Files
- `scenes/ui/transition_overlay.tscn` & `scripts/ui/transition_overlay.gd` — High-layer (`layer = 100`, `PROCESS_MODE_ALWAYS`) `CanvasLayer` holding `Curtain`, `LoadingPanel` (`SpinnerBox`, `LoadingLabel`, `ProgressBar`), and `LocationBanner`.
- `scenes/main.tscn` & `scripts/arena/main.gd` — Instances `TransitionOverlay`, locks player input and menu shortcuts during transitions, awaits `fade_out` -> `load_scene_async` -> `room_ready` + 2 physics frames -> `fade_in` on zone transitions, and injects `transition_overlay` into active zones.
- `scripts/arena/dungeon.gd` — Uses `TransitionOverlay` for door transitions (`load_room(..., use_transition = true)`), settles 2 `physics_frame`s + 1 `process_frame` behind the curtain, and preloads adjacent uncached door targets in `_preload_adjacent_rooms()`.

## Exports & Signals
- `transition_overlay.gd`:
  - `signal transition_started`
  - `signal transition_finished`
  - `@export var loader_show_delay: float = 0.15`
  - `@export var banner_hold_seconds: float = 1.6`
  - `fade_out(duration, loading_text)` / `load_scene_async(scene_path)` / `fade_in(duration, location_title)` / `show_location_banner(title)` / `is_transitioning()`
