# Feature Spec: Boss Room Intro Cinematic & Red Magic Seals

## Purpose
Play an *Arcuz*-style boss room intro cinematic when the player enters an undefeated boss chamber: freeze combat, pan the camera to the boss, pan to each doorway as an animated spinning red magic circle seals the exit, and then pan back to the player to begin the fight.

## Files
- `world/props/boss_seal_barrier.gd` (`BossSealBarrier`) — Animated crimson-red `StaticBody2D` doorway seal using `teleport_circle.png` + `glow_warm.png`, spinning continuously while locked.
- `world/dungeon/procedural_subzone_room.gd` — `_spawn_door_barrier()`, `_setup_boss_arena()`, `_set_entities_frozen()`, and `_play_boss_intro_cinematic()`.
- `core/main.gd` — Existing `pan_camera_to()` and `pan_camera_to_player()` camera tween helpers.

## Sequence & Behavior
1. **Room Setup:** For an undefeated boss room, the boss is spawned at the arena center with `set_physics_process(false)` (frozen).
2. **Entry Trigger:** `BossArenaTrigger` covers the interior floor (`(_width - 4) * TILE_SIZE` × `(_height - 4) * TILE_SIZE`). On player entry:
   - `DungeonManager.set_boss_fight_active(true)` is set and door triggers are disabled.
   - Player input is disabled (`player.set_input_enabled(false)`) and all entities in `entities_container` are frozen (`set_physics_process(false)`).
3. **Camera Pan Sequence:**
   - Pan to `boss.global_position` (`0.72s`) and hold (`0.65s`).
   - Pan to each `BossSealBarrier` (`0.52s`), call `play_seal_animation()`, and hold (`0.45s`).
   - Pan back to the player (`pan_camera_to_player(0.58)`).
4. **Fight Start & Unlock:** Unfreezes entities and re-enables player input. Seals remain spinning until `_on_boss_defeated()` runs `_play_boss_outro_cinematic()`, which pans the camera back to each sealed doorway and awaits `BossSealBarrier.play_unseal_animation()` (slowly spinning, shrinking, and fading the red magic circle away) before returning the camera to the player and re-enabling doors.
