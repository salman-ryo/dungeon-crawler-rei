# Feature Spec: Audio System & Config

## Purpose
Centralize all SFX and background music configuration in `res://core/audio/` with category-level defaults (`audio_defaults.gd`) and optional per-sound overrides (`sfx_config.gd`, `music_config.gd`), played globally via the `AudioManager` autoload (`res://core/audio/audio_manager.gd`), plus lightweight crowd-safe enemy impact routing in `CombatAudio` (`res://combat/combat_audio.gd`).

## Files
- `core/audio/audio_defaults.gd` — `SfxCategory` (`WEAPON_SWING`, `HIT_IMPACT`, `ENEMY_HIT_PLAYER`, `PLAYER_MOVEMENT`, `UI`, `NPC_VOICE`) and `MusicCategory` default `volume_db`, `pitch_min`/`pitch_max`, `cooldown_sec`, `max_concurrent`, `throttle_group`, `fade_in`/`fade_out`, `loop`, and `bus`.
- `core/audio/sfx_config.gd` — Individual SFX entries (including `&"enemy_hit_light"`, `&"enemy_hit_medium"`, `&"enemy_hit_heavy"`, and `&"shield_block"`) with `get_resolved(id)` merging category defaults and entry overrides.
- `core/audio/music_config.gd` — Individual BGM entries with `get_resolved(id)` merging category defaults and entry overrides.
- `core/audio/audio_manager.gd` — Autoload (`AudioManager` in `project.godot`) managing a 12-player `AudioStreamPlayer` SFX pool, real-time `cooldown_sec` and `max_concurrent` throttling per `throttle_group`, a BGM `AudioStreamPlayer` with fade-in/fade-out tweens and music override stack, and an `AudioStream` cache.
- `combat/combat_audio.gd` — `CombatAudio` helper mapping physical enemy hits on the player to Light/Medium/Heavy weight classes via enemy archetype and tier, while keeping `ELEMENT_HIT_SFX` ready for future per-element SFX.
- `assets/audio/sfx/enemies/hit_light.wav`, `hit_medium.wav`, `hit_heavy.wav`, and `assets/audio/sfx/combat/shield_block.wav` — Procedural retro 48 kHz 16-bit mono WAV assets.

## Required Behavior
1. Calling `AudioManager.play_sfx(id, overrides)` resolves `SfxConfig.get_resolved(id)`, enforces optional `cooldown_sec` (via `Time.get_ticks_msec()`) and `max_concurrent` per `throttle_group`, and plays on a pooled `AudioStreamPlayer` with randomized pitch between `pitch_min` and `pitch_max`.
2. Calling `AudioManager.play_music(id)` resolves `MusicConfig.get_resolved(id)`, sets loop mode, fades in over `fade_in` seconds, and skips restarting if `id` is already playing (unless overridden via `push_music_override()`).
3. When an unblocked, non-DoT enemy attack damages the player in `Player.take_damage_packet()`, `CombatAudio.play_player_hit_sfx()` plays a soft (`-11.0 dB` base, `90 ms` cooldown, max `2` concurrent voices) physical impact sound auto-selected by enemy archetype/tier (`bat`/`slime`/`ladybird` -> Light, `mushroom`/`beetle`/`archer`/`ghost`/`mage`/`generic` -> Medium, `orc`/`dragon`/mini-bosses -> Heavy). Melee/contact attacks from elemental-affinity enemies (such as `SlimeAcid` or `SlimeEmber`) also fall back to their physical weight sound until dedicated elemental SFX are mapped in `ELEMENT_HIT_SFX`, while elemental ranged projectiles (`DamagePacket.is_ranged == true`) stay silent until mapped.
4. Standard frontal shield blocks in `PlayerCombat.resolve_incoming_block()` play `&"shield_block"` instead of overlapping with unblocked flesh-hit audio.
