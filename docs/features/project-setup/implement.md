# Project Setup — Implementation Spec

## Purpose
Configure Godot 4.7 for a crisp `480x270` pixel-art top-down hack-and-slash game with standardized directories and input mappings.

## Requirements & Implementation
- **Configuration File:** `project.godot`
- **Display & Rendering:**
  - `window/size/viewport_width = 480`
  - `window/size/viewport_height = 270`
  - `window/stretch/mode = "viewport"`
  - `window/stretch/aspect = "keep"`
  - `textures/canvas_textures/default_texture_filter = 0` (`Nearest`)
  - `2d/snap/snap_2d_transforms_to_pixel = true`
  - `run/main_scene = "res://scenes/arena.tscn"`
- **Directory Layout:**
  - `scenes/` — `.tscn` scene files
  - `scripts/` — `.gd` GDScript files
  - `assets/` — sprites, audio, and art assets
  - `data/` — game data/config resources
  - `docs/` — feature specs (`docs/features/<featurename>/implement.md`) and `docs/STATE_TRACKER.md`
- **Input Actions (`[input]`):**
  - `move_up`: `W` / `Up`
  - `move_down`: `S` / `Down`
  - `move_left`: `A` / `Left`
  - `move_right`: `D` / `Right`
  - `attack`: `J` / `Left Click`
  - `dash`: `Space` / `Shift`
