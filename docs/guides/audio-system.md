# Guide: Audio System & Config

## How It Works
Instead of adding `AudioStreamPlayer` nodes to every scene and hardcoding volumes, all audio goes through **`AudioManager`** (an Autoload in `project.godot`) backed by three config files in `config/audio/`:

1. **`config/audio/audio_defaults.gd`** — Sets default `volume_db`, `pitch_min`/`pitch_max`, `fade_in`/`fade_out`, and `loop` per category (`WEAPON_SWING`, `HIT_IMPACT`, `PLAYER_MOVEMENT`, `TOWN`, etc.).
2. **`config/audio/sfx_config.gd`** — Maps SFX IDs (`&"sword_swing"`, `&"sword_enemy_hit"`, `&"player_dash"`) to their `.wav` paths and categories. Any field omitted from an entry automatically uses its category default.
3. **`config/audio/music_config.gd`** — Maps BGM IDs (`&"village"`) to their `.ogg` paths and categories.

## How to Add or Tune a Sound
- **Change all hit sounds at once:** Edit `SfxCategory.HIT_IMPACT` in `config/audio/audio_defaults.gd`.
- **Override one specific sound:** Add `"volume_db": -18.0` (or `"pitch_min"`/`"pitch_max"`) to its dictionary in `config/audio/sfx_config.gd`.
- **Play a sound in any script:**
  ```gdscript
  AudioManager.play_sfx(&"player_dash")
  AudioManager.play_music(&"village")
  ```
