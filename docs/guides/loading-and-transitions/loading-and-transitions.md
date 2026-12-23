# Loading & Transitions — Beginner's Guide

## Why the Game Used to Feel "Stuck"
Previously, walking through a door or portal called Godot's `load(scene_path)` **synchronously** on the main thread. For large rooms like `Room1` (which contains 25+ monster `SpriteFrames` and thousands of PNG frames), Godot had to read and decode everything in a single frame—freezing the screen right in front of the door with no visual feedback.

## How Professional Games Solve This (3 Phases)

### Phase 1: Curtain + Input Lock + Background Threaded Loading
`TransitionOverlay` (`scenes/ui/transition_overlay.tscn`, `scripts/ui/transition_overlay.gd`) sits on `CanvasLayer` `layer = 100` above all gameplay and UI:
1. **Instant Response:** As soon as you touch a `Door` or `ZonePortal`, `transition_started` locks `Player` input (`set_input_enabled(false)`) and `Curtain` fades to dark (`0.15s–0.24s`).
2. **Non-Blocking Load:** `load_scene_async()` uses `ResourceLoader.load_threaded_request()` and checks `load_threaded_get_status()` each frame.
3. **Smart Delay (`loader_show_delay = 0.15`):** Fast/cached transitions finish before `0.15s`, so you never see an unnecessary loading bar flash. Slower loads smoothly fade in the pixel-art spinner, `"Entering Crucible Depths..."` label, and progress bar.
4. **Behind-the-Curtain Settle:** After instantiating the new room/zone and teleporting `Player` + `Camera2D`, `Main`/`Dungeon` waits 2 `physics_frame`s behind the curtain before fading back in.

### Phase 2: Adjacent Room Preloading
When `Dungeon` loads a room (such as `Room2`), `_preload_adjacent_rooms()` inspects every `Door` in `Doors/` and quietly starts `ResourceLoader.load_threaded_request()` for unvisited rooms while you walk across the hall. By the time you reach the door, `Room1` is already mostly or completely loaded!

### Phase 3: Location Banner
After `fade_in()` completes, `TransitionOverlay.show_location_banner()` fades in a non-blocking top-center plaque (`"Oakhaven Village"`, `"Dungeon — Entry Hall"`, `"Dungeon — Crucible Depths"`) for `1.6s`.

## Customizing
- **Timing & Thresholds:** Select `TransitionOverlay` in `scenes/main.tscn` and tune `loader_show_delay` or `banner_hold_seconds` in the Inspector.
- **New Room/Zone Names:** Update `_get_zone_loading_label()` / `_get_zone_title()` in `scripts/arena/main.gd` or `_get_room_loading_label()` / `_get_room_title()` in `scripts/arena/dungeon.gd`.
