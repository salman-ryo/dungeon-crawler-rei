# Teleportation Circle & Warp Animation System — Implementation Spec

## Purpose
Allows the player to teleport into and out of dungeons via both the cliffside **Stone Portals** (`ZonePortal`) and Town Square **Teleportation Circle** (`TeleportCircle`), backed by distinct pixel-art warp departure, radial transition wipe, and arrival animations.

## Files
- `assets/art/props/teleport_circle/teleport_circle.png` — `48×48` pixel-art 2.5D arcane rune circle.
- `assets/shaders/teleport_warp.gdshader` — Pixel-art sprite energy-flash, wave-swirl ripple, and quantized block/column dissolve shader.
- `assets/shaders/warp_transition.gdshader` — Full-screen radial arcane vortex iris curtain centered on the portal/circle's screen UV.
- `combat/vfx/teleport_warp_vfx.gd` (`TeleportWarpVFX`) — Shared departure (`play_circle_departure`, `play_portal_departure`) and arrival (`run_arrival_sequence`, `prepare_arrival`, `play_arrival`) choreography spawning 2.5D perspective ground/rising rings, vertical light pillars, comet streaks, 4-point star flares, sprite echo afterimages, `CPUParticles2D` bursts, and ethereal floor arrival sigils.
- `entities/player/player.gd` — `face_direction_for_warp()`, `set_warp_visual_state()`, `clear_warp_visual_state()`, `get_warp_sprite_snapshot()` animating `CharacterSprite`, `BackEquipmentRig`, `WeaponSprite`, and `ElevationComponent` shadow together cleanly.
- `world/props/teleport_circle.tscn` / `world/props/teleport_circle.gd` — `TeleportCircle` (`Area2D`, `z_index = -3`) with dormant vs. unlocked idle pixel motes, engaged state while `ZoneSelectUI` is open, and `ZoneSelectUI` launch.
- `world/props/zone_portal.gd` — `ZonePortal` (`group: &"zone_portals"`) with idle `Glow` pulse, `set_warp_active()` vortex surge, `open_zone_selector` option, and pre-emission `play_portal_departure()` warp sequence.
- `world/dungeon/procedural_subzone_room.gd` — `_spawn_portal()` attaches color-coded `Glow` sprites (`ReturnToTownPortal`, `NextFloorPortal`, `NextZonePortal`).
- `world/dungeon/dungeon_manager.gd` — Tracks `is_warping`, `pending_warp_style`, `pending_warp_screen_uv`, auto-registers default zones, and unlocks `active_zone.next_zone` on boss defeat.
- `ui/modals/zone_select_ui.tscn` / `ui/modals/zone_select_ui.gd` — Styled `PlayerMenuTheme` modal listing currently unlocked zones, engaging/disengaging `source_circle`, and playing `play_circle_departure()` before warping to Floor 1.
- `ui/overlays/transition_overlay.gd` — Adds `warp_out()` / `warp_in()` using `warp_transition.gdshader`.
- `core/main.gd`, `world/dungeon/procedural_dungeon.gd`, `world/dungeon/dungeon.gd` — Provide `world_to_hd_uv()`, gate input/menus during warps, and run `TeleportWarpVFX.run_arrival_sequence()` on arrival.
- `core/audio/sfx_config.gd` — Registers `&"teleport_charge"`, `&"teleport_spawn"`, and `&"teleport_arrive"` under `AudioDefaults.SfxCategory.UI`.

## Required Behavior
- **Teleportation Circle Warp (`WarpStyle.CIRCLE`):**
  - Interacting (`[G] Teleport`) engages `TeleportCircle` and opens `ZoneSelectUI`; cancelling restores idle glow.
  - Selecting a zone slides the player onto the sigil center, ignites rising 2.5D cyan-gold rings and a vertical beam pillar, plays `&"teleport_charge"` -> `&"teleport_spawn"`, stretches/dissolves the hero upward with pixel echo afterimages into an apex star flare, closes `TransitionOverlay.warp_out()` centered on the circle, then opens `warp_in()` in Floor 1 `ENTRANCE` over an ethereal arrival sigil where the hero beams down with an elastic landing bounce (`&"teleport_arrive"`).
- **Stone Portal Warp (`WarpStyle.PORTAL`):**
  - Activating `DungeonPortal`, `ReturnToTownPortal`, `NextFloorPortal`, `NextZonePortal`, or `VillagePortal` accelerates `PortalSwirl` (`2.5 -> 16.0+` rad/s + twist), flares `Glow`, spawns inward contracting vortex rings/particles, pulls & twists the hero into the portal mouth with echo trails and an implosion star flash, closes `warp_out()` centered on the portal, and on arrival flares the destination portal while shooting a comet streak + hero emergence down to the spawn point.
- **Safety:** `DungeonManager.is_warping` suppresses duplicate portal/circle interactions, `InteractPromptComponent` prompts, and menu shortcuts; `Retry` and `Save/Load` clear warp states cleanly.
