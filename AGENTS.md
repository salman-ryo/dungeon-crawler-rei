# AGENTS.md — Dungeon Hack & Slash

Main instruction file for AI coding agents working in `dungeon-hack-slash` (Godot 4.7.2, 2D pixel-art top-down hack-and-slash).

## Project Overview
- **Viewport & Pixel Art:** `480x270`, `viewport` stretch mode, `keep` aspect, `Nearest` (`0`) default canvas texture filter, `2d/snap/snap_2d_transforms_to_pixel = true`.
- **Main Scene:** `res://scenes/arena.tscn`
- **Input Actions:** `move_up`, `move_down`, `move_left`, `move_right`, `attack`, `dash`
- **Directory Structure:**
  - `scenes/` — `.tscn` scenes (`arena.tscn`, `player.tscn`, `enemy.tscn`, `mini_boss.tscn`)
  - `scripts/` — `.gd` scripts (`player.gd`, `enemy.gd`)
  - `assets/` — sprites, audio, and art assets
  - `data/` — game data/config resources
  - `docs/` — project documentation:
    - `docs/GAME_DESIGN.md` — main game design document, end goal, and ordered feature roadmap
    - `docs/STATE_TRACKER.md` — chronological log and current status of implemented features, fixes, and decisions
    - `docs/features/<featurename>/implement.md` — implementation spec for each feature
    - `docs/guides/` — beginner-friendly Godot & codebase learning guides (per-feature and topic guides like `adding-custom-art.md`)

## Development & Verification Workflow
1. Inspect existing scenes/scripts before editing so node paths, signals, and exported properties stay consistent.
2. When writing GDScript callbacks/timers/tweens, avoid capturing `Object` references directly in lambdas when nodes can be `queue_free()`'d; capture `get_instance_id()` or use `is_instance_valid(...)` safely, and use real-time timers (`process_always = true`, `ignore_time_scale = true`) whenever modifying `Engine.time_scale`.
3. After modifying scenes, scripts, or `project.godot`, verify via the `godot` MCP server (`run_project`, `get_debug_output`, `stop_project`) and ensure 0 errors.

## Mandatory Rule: Maintain State, Feature Docs & Learning Guides
Agents **MUST** keep project documentation in sync with the codebase on every meaningful change:
1. **Update `docs/STATE_TRACKER.md`:** Whenever you add, modify, or fix a feature, scene, script, or configuration, update the **Current Project State**, **Implemented Features** table, and **Change & Decision Log** in `docs/STATE_TRACKER.md`.
2. **Update `docs/features/<featurename>/implement.md`:**
   - For any new feature, create `docs/features/<featurename>/implement.md` covering its purpose, files, node hierarchy, exports/stats, and required behavior.
   - For any modified feature, update its existing `docs/features/<featurename>/implement.md` so the spec accurately reflects the code.
3. **Write/Update Learning Guides in `docs/guides/`:**
   - The user is learning Godot and wants to understand the codebase as it grows. For every new feature or significant change, create or update a beginner-friendly guide in `docs/guides/<featurename>.md` explaining **what** was built, **how** the Godot nodes/GDScript patterns work, and **how** to extend or customize it (e.g., swapping placeholders for custom art, tuning `@export` stats, or adding new variants).
   - Keep topic guides (such as `docs/guides/adding-custom-art.md`) up to date whenever new art/asset pipelines are introduced.
