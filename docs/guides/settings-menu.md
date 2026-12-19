# Settings Menu System — Learning Guide

This guide explains how our persistent settings and audio bus system works (Phase 1), and how future UI phases plug into it.

## What Was Built in Phase 1
1. **`default_bus_layout.tres` (Audio Buses)**
   - Godot's `AudioServer` mixes audio through named buses. Previously everything went straight to `Master`, so you couldn't lower music without lowering sword swings.
   - We added two sub-buses that both send into `Master`: **`Music`** and **`SFX`**.
   - `core/audio/audio_defaults.gd` now routes `MusicCategory` tracks to `&"Music"` and `SfxCategory` sounds (weapons, hits, footsteps, UI, NPC voices) to `&"SFX"`.
2. **`AudioManager.set_music_paused()`**
   - Uses `AudioStreamPlayer.stream_paused` so pressing Escape pauses the song in place and resumes at the exact same timestamp instead of restarting it.
3. **`SettingsManager` Autoload (`core/settings/settings_manager.gd`)**
   - Registered as an autoload in `project.godot` so it exists in every scene and can be called anywhere via `SettingsManager.get_value(...)` or `SettingsManager.set_value(...)`.
   - Uses Godot's built-in `ConfigFile` to save settings at `user://settings.cfg` (an OS-specific per-user folder that works in both editor and exported builds).
   - **Always runs while paused:** `process_mode = Node.PROCESS_MODE_ALWAYS`.
   - **Default InputMap snapshot:** Before loading any saved custom keybindings, `_snapshot_default_bindings()` copies the original `InputMap` events so `reset_controls()` can always restore the game's original keys.

## Key GDScript Patterns Used
- **Linear Volume → Decibels:** Human hearing is logarithmic, so a `0.0–1.0` slider uses `linear_to_db(volume)` instead of passing the slider value directly as dB. When volume is `0.0`, we mute the bus explicitly (`set_bus_mute(idx, true)`).
- **Signal-Driven Updates:** Instead of checking `SettingsManager` every frame, systems connect to `settings_changed` or `controls_changed` once and react only when the user actually changes a setting.
- **Event Serialization:** `ConfigFile` cannot safely store raw `InputEvent` objects across versions in plain text, so `_serialize_event()` / `_deserialize_event()` convert keys and mouse buttons into simple Dictionaries (`{"type": "key", "physical_keycode": ...}`).

## How to Add a New Setting Later
1. Add the key and default value inside `DEFAULTS` in `core/settings/settings_manager.gd`.
2. If it affects an engine API (audio, window, FPS), handle it in `_apply_setting()`.
3. From any gameplay script, read it with `SettingsManager.get_value("section", "key", default)` or listen to `SettingsManager.settings_changed`.
