# Feature Spec: Audio System & Config

## Purpose
Centralize all SFX and background music configuration in `res://config/audio/` with category-level defaults (`audio_defaults.gd`) and optional per-sound overrides (`sfx_config.gd`, `music_config.gd`), played globally via the `AudioManager` autoload (`res://systems/audio/audio_manager.gd`).

## Files
- `config/audio/audio_defaults.gd` — `SfxCategory` and `MusicCategory` default `volume_db`, `pitch_min`/`pitch_max`, `fade_in`/`fade_out`, `loop`, and `bus`.
- `config/audio/sfx_config.gd` — Individual SFX entries (`&"sword_swing"`, `&"sword_enemy_hit"`, `&"player_dash"`) with `get_resolved(id)` merging category defaults and entry overrides.
- `config/audio/music_config.gd` — Individual BGM entries (`&"village"`) with `get_resolved(id)` merging category defaults and entry overrides.
- `systems/audio/audio_manager.gd` — Autoload (`AudioManager` in `project.godot`) managing a 12-player `AudioStreamPlayer` SFX pool, a BGM `AudioStreamPlayer` with fade-in/fade-out tweens and looping, and an `AudioStream` cache.

## Required Behavior
1. Calling `AudioManager.play_sfx(id, overrides)` resolves `SfxConfig.get_resolved(id)` (falling back to `AudioDefaults.SFX_DEFAULTS[category]` for any omitted field), applies optional call-site overrides, and plays on a pooled `AudioStreamPlayer` with randomized pitch between `pitch_min` and `pitch_max`.
2. Calling `AudioManager.play_music(id)` resolves `MusicConfig.get_resolved(id)`, sets `AudioStreamOggVorbis.loop` (with `finished` fallback), fades in over `fade_in` seconds, and skips restarting if `id` is already playing.
3. Calling `AudioManager.stop_music()` fades out over `fade_out` seconds (or stops immediately when `0.0`).
