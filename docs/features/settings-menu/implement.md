# Settings Menu System — Implementation Spec

## Status
**Done** — All 6 phases implemented and verified in Godot with 0 errors.

## Purpose
Provide a modern RPG Escape/Pause menu (`SettingsMenuUI`) with:
- Full pause on `Escape` (gameplay tree + background music paused, UI interactive).
- Top-level actions: **Resume**, **Save** *(placeholder)*, **Load** *(placeholder)*, **Settings**, **Help**, **Quit Game**.
- Persistent settings (`user://settings.cfg`) across **Audio** (`Master`, `Music`, `SFX`, Mute), **Display** (Windowed/Borderless/Fullscreen, Scale, V-Sync), **Gameplay** (Damage Numbers, Screen Shake, Hitstop, HUD toggles, Dialogue Speed), **Performance** (FPS Cap, VFX Density, FPS Counter), and **Controls** (live `InputMap` key rebinding).
- Dynamic **Help** tab reading live bindings from `InputMap`.
- Removal of HUD/menu hotkey hint text while preserving world-space NPC/portal/shrine prompts (`InteractPromptHelper`).

## Phase 1 Files
- `core/settings/settings_manager.gd` — Global `SettingsManager` autoload (`process_mode = PROCESS_MODE_ALWAYS`).
- `default_bus_layout.tres` — Audio bus layout defining `Master`, `Music`, and `SFX` buses.
- `core/audio/audio_defaults.gd` — Routes `MusicCategory.*` to `&"Music"` and `SfxCategory.*` to `&"SFX"`.
- `core/audio/audio_manager.gd` — Adds `set_music_paused(paused: bool)` and `is_music_paused() -> bool`.
- `project.godot` — Registers `SettingsManager` autoload and `audio/buses/default_bus_layout`.

## `SettingsManager` Schema (`user://settings.cfg`)
| Section | Key | Type | Default | Effect |
| :--- | :--- | :--- | :--- | :--- |
| `audio` | `master_volume` | `float` | `1.0` | `Master` bus volume (`0.0–1.0`) |
| `audio` | `music_volume` | `float` | `1.0` | `Music` bus volume (`0.0–1.0`) |
| `audio` | `sfx_volume` | `float` | `1.0` | `SFX` bus volume (`0.0–1.0`) |
| `audio` | `muted` | `bool` | `false` | Global mute on `Master` bus |
| `display` | `display_mode` | `String` | `"windowed"` | `"windowed"`, `"borderless"`, `"fullscreen"` |
| `display` | `window_scale` | `int` | `2` | Integer scale multiplier of `639x270` |
| `display` | `vsync` | `bool` | `true` | `DisplayServer.window_set_vsync_mode` |
| `gameplay` | `damage_numbers` | `bool` | `true` | Show floating damage numbers |
| `gameplay` | `screen_shake` | `float` | `1.0` | Camera shake intensity (`0.0–1.0`) |
| `gameplay` | `hitstop` | `bool` | `true` | Impact hit-stop freeze frames |
| `gameplay` | `show_quest_tracker` | `bool` | `true` | Quest tracker HUD visibility |
| `gameplay` | `show_minimap` | `bool` | `true` | Dungeon minimap visibility |
| `gameplay` | `dialogue_speed` | `String` | `"normal"` | `"slow"`, `"normal"`, `"fast"`, `"instant"` |
| `performance` | `fps_cap` | `int` | `0` | `Engine.max_fps` (`0` = unlimited) |
| `performance` | `vfx_density` | `String` | `"high"` | `"low"`, `"medium"`, `"high"` |
| `performance` | `show_fps` | `bool` | `false` | Corner FPS counter toggle |
| `controls` | `<action_name>` | `Array[Dictionary]` | Snapshotted from `InputMap` | Serialized `InputEventKey` / `InputEventMouseButton` |

## Signals
- `settings_changed(section: String, key: String, value: Variant)`
- `controls_changed()`

## Phase 2 Files
- `ui/settings_menu_ui.tscn` — Full-rect pause/settings/help overlay (`process_mode = 3` / `ALWAYS`) with dimmed backdrop, centered `PausePanel`, and anchor-based `SettingsPanel` / `HelpPanel` sized for `639x270`.
- `ui/settings_menu_ui.gd` — Manages `View.PAUSE`, `View.SETTINGS`, and `View.HELP`, `register_settings_tab()`, `Reset to Defaults`, toast notifications for `Save`/`Load` placeholders, and `ui_cancel` unwind routing (including hook for Phase 4 rebind cancel).
- `core/main.tscn` — Instances `SettingsMenuUI` under `$UI`.
- `core/main.gd` — Connects `settings_menu.visibility_toggled` to `get_tree().paused`, `AudioManager.set_music_paused()`, and `player.set_input_enabled()`; opens `SettingsMenuUI` on `ui_cancel` only when no modal/overlay is open; blocks menu hotkeys while paused.

## Phase 3 Files
- `ui/settings_panel_rows.gd` — Reusable pixel-art row builders (`SettingsPage`, section header, slider, toggle, dropdown) with `refresh()` callbacks for `Reset to Defaults`.
- `ui/settings_menu_ui.gd` — Populates live `Audio`, `Display`, `Gameplay`, and `Performance` tabs.
- `components/hit_feedback.gd` — Honors `gameplay/hitstop` and scales `shake_camera` / `shake_camera_rumble` by `gameplay/screen_shake`.
- `combat/vfx/floating_damage_number.gd` — Honors `gameplay/damage_numbers`.
- `combat/vfx/elemental_hit_burst.gd` — Scales particle count by `performance/vfx_density` (`low` 0.4×, `medium` 0.7×, `high` 1.0×).
- `ui/dialogue_ui.gd` — Honors `gameplay/dialogue_speed` (`slow`, `normal`, `fast`, `instant`).
- `ui/quest_tracker_hud.gd` & `ui/dungeon_minimap.gd` — Honor `gameplay/show_quest_tracker` and `gameplay/show_minimap` live.
- `core/main.gd` — Adds corner `FPSCounter` controlled by `performance/show_fps`.

## Phase 4 Files
- `ui/controls_rebind_tab.gd` — Scrollable `Controls` tab with Primary/Secondary binding slots per action, live key/mouse capture, `Escape` cancel hook, automatic conflict swap via `SettingsManager.swap_or_steal_binding()`, and toast feedback.
- `ui/settings_menu_ui.gd` — Replaces Controls placeholder with `ControlsRebindTab` and hooks `set_rebind_cancel_handler()`.

## Phase 5 Additions
- `ui/settings_menu_ui.gd` — `_rebuild_help_content()` dynamically builds category-grouped action rows with descriptions and live key badges from `InputMap`, auto-updating on `SettingsManager.controls_changed`.

## Phase 6 Additions (Prompt Cleanup)
- Removed HUD/menu hotkey hint text in `core/main.gd/.tscn`, `ui/player_menu_ui.gd/.tscn`, `ui/tabs/inventory_tab.gd/.tscn`, `ui/dialogue_ui.tscn`, `ui/overlays/npc_intro_overlay.tscn`, and `ui/zone_select_ui.tscn`.
- Preserved all world-space interact prompts (`InteractPromptHelper` on NPCs, portals, and Cat God Shrine), which update automatically when `interact` is rebound.
