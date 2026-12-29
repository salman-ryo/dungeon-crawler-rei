# Guide: Audio System & Config

## How It Works
Instead of adding `AudioStreamPlayer` nodes to every scene and hardcoding volumes, all audio goes through **`AudioManager`** (an Autoload in `project.godot`) backed by three config files in `core/audio/`:

1. **`core/audio/audio_defaults.gd`** — Sets default `volume_db`, `pitch_min`/`pitch_max`, optional `cooldown_sec` / `max_concurrent` / `throttle_group`, `fade_in`/`fade_out`, and `loop` per category (`WEAPON_SWING`, `HIT_IMPACT`, `ENEMY_HIT_PLAYER`, `PLAYER_MOVEMENT`, `UI`, `NPC_VOICE`, `TOWN`, etc.).
2. **`core/audio/sfx_config.gd`** — Maps SFX IDs (`&"sword_swing"`, `&"enemy_hit_light"`, `&"shield_block"`, etc.) to their `.wav` paths and categories. Any field omitted from an entry automatically uses its category default.
3. **`core/audio/music_config.gd`** — Maps BGM IDs to their `.ogg`/`.wav` paths and categories.

## How Enemy Physical Hit Sounds Work (Without Per-Monster Setup)
Rather than assigning a separate `.wav` file to each of the 26+ monster scenes, **`CombatAudio`** (`combat/combat_audio.gd`) resolves the hit sound automatically when `Player.take_damage_packet()` applies unblocked, non-DoT damage:

- **3 Weight Classes:** Enemy archetypes map to `enemy_hit_light` (`bat`, `ladybird`, `slime`), `enemy_hit_medium` (`mushroom`, `beetle`, `archer`, `ghost`, `mage`, `generic`), or `enemy_hit_heavy` (`orc`, `dragon`), with mini-bosses/bosses automatically promoted one weight tier.
- **Crowd Protection:** All three weight sounds share `SfxCategory.ENEMY_HIT_PLAYER` (`-11.0 dB` base volume, `0.09s` cooldown, max `2` concurrent voices in `throttle_group: &"enemy_hit_player"`), so a pack of enemies hitting you at once never stacks loudly. Elemental-affinity enemies (`SlimeAcid`, `SlimeEmber`, etc.) still use their physical weight sound on melee/contact hits until dedicated elemental SFX are added to `CombatAudio.ELEMENT_HIT_SFX`.
- **Shield Block Separation:** Blocking an attack plays `&"shield_block"` (`assets/audio/sfx/combat/shield_block.wav`) in `PlayerCombat.resolve_incoming_block()` and skips the unblocked physical hit sound.

## How to Customize or Swap Sounds
- **Swap in your own generated `.wav` files:** Replace `assets/audio/sfx/enemies/hit_light.wav`, `hit_medium.wav`, `hit_heavy.wav`, or `assets/audio/sfx/combat/shield_block.wav` with files of the same name—no scripts need to change.
- **Add future elemental hit sounds:** Add an entry in `core/audio/sfx_config.gd` (e.g. `&"enemy_hit_lightning"`) and map `ElementType.Element.LIGHTNING: &"enemy_hit_lightning"` in `CombatAudio.ELEMENT_HIT_SFX` (`combat/combat_audio.gd`).
- **Tune volume or overlap limits:** Edit `SfxCategory.ENEMY_HIT_PLAYER` in `core/audio/audio_defaults.gd` (`volume_db`, `cooldown_sec`, `max_concurrent`).
- **Play a sound in any script:**
  ```gdscript
  AudioManager.play_sfx(&"player_dash")
  AudioManager.play_music(&"village")
  ```
