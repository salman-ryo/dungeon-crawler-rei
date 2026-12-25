# Loading & Transitions — Beginner's Guide

## Why the Game Uses Async Transitions + Warp Wipes
Previously, walking through a door or portal called `load(scene_path)` synchronously on the main thread, freezing the screen. Now all zone and room transitions run through a 3-phase non-blocking pipeline in `ui/overlays/transition_overlay.gd` (`TransitionOverlay`, `layer = 100`, `PROCESS_MODE_ALWAYS`).

## How It Works (3 Phases)

### Phase 1: Curtain or Radial Warp Wipe + Threaded Loading
1. **Standard Door / Retry Transitions (`fade_out` / `fade_in`):** Locks `Player` input (`set_input_enabled(false)`), fades a dark `Curtain` smoothly, and runs `load_scene_async()` with `ResourceLoader.load_threaded_request()`.
2. **Portal & Teleport Circle Warps (`warp_out` / `warp_in`):** Uses `assets/shaders/warp_transition.gdshader` to collapse and reopen a glowing cyan or violet vortex iris centered on the exact screen position (`Main.world_to_hd_uv()`) of the portal or teleport circle.
3. **Smart Spinner Delay (`loader_show_delay = 0.15`):** Fast/cached transitions finish before `0.15s`, so the loading bar only appears when loading genuinely takes noticeable time.

### Phase 2: Behind-the-Curtain Settle & Concurrent Arrival
After instantiating the destination zone/room and snapping `Player` + `Camera2D`, `Main` and `ProceduralDungeon` wait 2 `physics_frame`s behind the curtain. For warps, `TeleportWarpVFX.run_arrival_sequence()` pre-hides the hero and starts the beam-down / portal-emergence animation concurrently as `warp_in()` opens the iris.

### Phase 3: Location Banner
After revealing the area, `TransitionOverlay.show_location_banner()` fades in the top-center plaque (single-line `"Oakhaven Village"` or two-line `"CAVERN\nFloor 1 – Area A"`).

## Customizing
- **Timing:** Adjust `loader_show_delay` or `banner_hold_seconds` on `TransitionOverlay` in `core/main.tscn`.
- **Warp Rim Shader:** Tune `rim_width` or `swirl_ripples` in `assets/shaders/warp_transition.gdshader`.
