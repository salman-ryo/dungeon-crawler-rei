# AGENTS.md — Dungeon Hack & Slash

Main instruction file for AI coding agents working in `dungeon-hack-slash` (Godot 4.7.2, 2D pixel-art top-down hack-and-slash).

## Project Overview
- **Viewport & Pixel Art:** `480x270`, `viewport` stretch mode, `keep` aspect, `Nearest` (`0`) default canvas texture filter, `2d/snap/snap_2d_transforms_to_pixel = true`.
- **Main Scene:** `res://core/main.tscn`
- **Input Actions:** `move_up`, `move_down`, `move_left`, `move_right`, `attack`, `dash`
- **Directory Structure (Feature-Based Co-Location):**
  - `core/` — `main.tscn`/`main.gd`, `audio/` (`audio_manager.gd`, `audio_defaults.gd`, `music_config.gd`, `sfx_config.gd`), `dev/` (`dev_tools.gd`), `story/` (`story_flags.gd`)
  - `combat/` — damage pipeline (`damage_packet/resolver/result`, `element_type`, `elemental_profile`, `status_proc_data`) and `vfx/`
  - `components/` — reusable components (`stats_component`, `stat_modifier`, `status_effect_component`, `hit_feedback`, `portal_swirl`)
  - `entities/` — `player/`, `enemies/` (`monster_base.tscn`, `bosses/`, `variants/`, `legacy/`), `npc/` (with `dialogue/`)
  - `items/` — `item_data.gd`, `weapon_data.gd`, `attack_step_data.gd`, `gold_drop.tscn/.gd`
  - `skills/` — `skill_data.gd`, `skill_database.gd`, `skill_executor.gd`, skill VFX/projectiles
  - `quests/` — `quest_manager.gd` and quest objective/reward/data resource scripts
  - `world/` — `village/`, `dungeon/`, `arena/`, `props/` (doors, portals, encounters)
  - `ui/` — UI scenes & scripts side by side (`overlays/`, `tabs/`)
  - `data/` — editable `.tres` Resource instances (combat profiles, `dialogue/<npc_id>/`, encounters, enemies, items, quests, zones)
  - `assets/` — `art/` (merged sprites & spritesheets by feature), `audio/`, `shaders/`, `tilesets/`
  - **Per-Entity Subfolder Rule:** Whenever a folder may hold multiple files per entity of a type (e.g., NPC dialogues in `data/dialogue/<npc_id>/`, enemy variant scenes in `entities/enemies/variants/<family>/`, enemy animation frames in `assets/art/enemies/frames/<variant>/`), always create a dedicated subfolder per entity instead of placing files flat in the parent folder.
  - `docs/` — project documentation:
    - `docs/GAME_DESIGN.md` — main game design document, end goal, and ordered feature roadmap
    - `docs/STATE_TRACKER.md` — chronological log and current status of implemented features, fixes, and decisions
    - `docs/features/<featurename>/implement.md` — implementation spec for each feature
    - `docs/guides/` — beginner-friendly Godot & codebase learning guides arranged by feature subfolder (`docs/guides/<featurename>/<guide>.md`, plus `docs/guides/general/` for cross-cutting guides like `adding-custom-art.md`)

## Development & Verification Workflow
1. Inspect existing scenes/scripts before editing so node paths, signals, and exported properties stay consistent.
2. When writing GDScript callbacks/timers/tweens, avoid capturing `Object` references directly in lambdas when nodes can be `queue_free()`'d; capture `get_instance_id()` or use `is_instance_valid(...)` safely, and use real-time timers (`process_always = true`, `ignore_time_scale = true`) whenever modifying `Engine.time_scale`.
3. After modifying scenes, scripts, or `project.godot`, verify via the `godot` MCP server (`run_project`, `get_debug_output`, `stop_project`) and ensure 0 errors.

## Audio & Music Rules
1. **Always use `AudioManager`:** Route all SFX and BGM through the `AudioManager` autoload (`core/audio/audio_manager.gd`). Do not add standalone `AudioStreamPlayer` nodes or hardcode volumes in gameplay/zone scripts.
2. **Register in Config & Inherit `AudioDefaults`:**
   - Register SFX in `core/audio/sfx_config.gd` and BGM in `core/audio/music_config.gd`.
   - Every entry **must** specify a category from `core/audio/audio_defaults.gd` so it inherits standard SFX vs. BGM levels:
     - **SFX (`SFX_DEFAULTS`):** `WEAPON_SWING` (`0.0` dB, pitch `0.92–1.12`), `HIT_IMPACT` (`-18.0` dB, pitch `0.95–1.06`), `PLAYER_MOVEMENT` (`-4.0` dB, pitch `0.95–1.05`), `UI` (`-2.0` dB, pitch `1.0`).
     - **BGM (`MUSIC_DEFAULTS`):** `TOWN` (`-8.0` dB), `DUNGEON` (`-8.0` dB), `BOSS` (`-6.0` dB), with `fade_in = 0.6`, `fade_out = 0.25`, `loop = true`.
   - Only add per-entry overrides (e.g. `volume_db`, `fade_in`) when a specific asset needs balancing beyond its category default.

## Mandatory Rule: Maintain State, Feature Docs & Learning Guides
Agents **MUST** keep project documentation in sync with the codebase on every meaningful change:
1. **Update `docs/STATE_TRACKER.md`:** Whenever you add, modify, or fix a feature, scene, script, or configuration, update the **Current Project State**, **Implemented Features** table, and **Change & Decision Log** in `docs/STATE_TRACKER.md`.
2. **Update `docs/features/<featurename>/implement.md`:**
   - For any new feature, create `docs/features/<featurename>/implement.md` covering its purpose, files, node hierarchy, exports/stats, and required behavior.
   - For any modified feature, update its existing `docs/features/<featurename>/implement.md` so the spec accurately reflects the code.
3. **Write/Update Learning Guides in `docs/guides/`:**
   - The user is learning Godot and wants to understand the codebase as it grows. For every new feature or significant change, create or update a beginner-friendly guide in `docs/guides/<featurename>/<featurename>.md` explaining **what** was built, **how** the Godot nodes/GDScript patterns work, and **how** to extend or customize it (e.g., swapping placeholders for custom art, tuning `@export` stats, or adding new variants).
   - Keep topic guides (such as `docs/guides/general/adding-custom-art.md`) up to date whenever new art/asset pipelines are introduced.
