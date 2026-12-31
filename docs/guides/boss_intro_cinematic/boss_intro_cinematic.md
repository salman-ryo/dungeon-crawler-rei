# Boss Room Intro Cinematic & Red Magic Seals Guide

## What Was Built
When you step into an undefeated boss chamber:
1. Everything freezes in place (player, boss, and any enemies).
2. The camera smoothly pans to show the **boss** waiting in the center.
3. The camera pans to each doorway as a **spinning crimson magic circle** (`BossSealBarrier`) appears and seals the exit.
4. The camera returns to you and the boss fight begins. The red magic circles keep spinning on the doorways until the boss is defeated.
5. Once the boss is defeated, the camera pans back to each sealed exit and shows the spinning red magic circles slowly shrinking and fading away before returning to you.

## How It Works
- **`BossSealBarrier` (`world/props/boss_seal_barrier.gd`):** A `StaticBody2D` that replaces the old placeholder `ColorRect`. It reuses `teleport_circle.png` tinted crimson red (`Color(1.0, 0.14, 0.12)`) and rotates it in `_process(delta)` while `_is_sealed` is `true`.
- **Camera Panning (`core/main.gd`):** `ProceduralSubzoneRoom._play_boss_intro_cinematic()` awaits `Main.pan_camera_to(pos, duration)` and `Main.pan_camera_to_player(duration)` so the camera stays clamped to the room bounds.

## How to Customize
- **Seal Rotation / Color:** Edit `SEAL_RED`, `GLOW_RED`, or `_circle_sprite.rotation += delta * 2.4` in `world/props/boss_seal_barrier.gd`.
- **Pan Timings:** Adjust the durations (`0.72`, `0.65`, `0.52`, `0.45`, `0.58`) inside `_play_boss_intro_cinematic()` in `world/dungeon/procedural_subzone_room.gd`.
