# Teleportation Circle & Warp Animations Guide

## What Was Built
- **Town Square Teleportation Circle (`world/props/teleport_circle.tscn/.gd`):** A glowing `48×48` arcane rune circle placed in Oakhaven Town Square (`(448, 412)`), using `assets/art/props/teleport_circle/teleport_circle.png`. When unlocked (`dungeon_portal_unlocked`), it gently drifts cyan-gold pixel sparkles, charges up while the zone menu is open, and launches a vertical **Beam-Up / Beam-Down** warp animation.
- **Stone Portals (`world/props/zone_portal.gd`, `world/dungeon/procedural_subzone_room.gd`):** Both the Town `DungeonPortal` and in-dungeon portals (`ReturnToTownPortal`, `NextFloorPortal`, `NextZonePortal`) pulse with color-coded glow auras and play a **Vortex Pull / Emergence** warp animation when entering or leaving a dungeon.

---

## How the Warp Animations Work (`TeleportWarpVFX`)
All in-world warp animations live in one shared script: `combat/vfx/teleport_warp_vfx.gd` (`TeleportWarpVFX`).

1. **Teleportation Circle (`WarpStyle.CIRCLE` — Cyan & Gold Pillar):**
   - **Departure:** Slides the hero onto the circle center, plays `&"teleport_charge"`, expands a 2.5D perspective ring (`y_ratio = 0.62`), and opens a layered additive **Vertical Light Pillar** with rising rune halos and upward pixel sparkles. After a quick anticipation squash, `&"teleport_spawn"` fires and `Player.set_warp_visual_state()` stretches and lifts the hero upward while `assets/shaders/teleport_warp.gdshader` peels their pixel art into bright cyan-white columns, leaving 4 luminous pixel echo afterimages before popping a 4-point star flare at the apex.
   - **Arrival:** Projects a temporary ethereal arrival sigil (`teleport_circle.png`) onto the dungeon floor, drops the vertical beam onto `spawn_pos`, plays `&"teleport_arrive"`, and beams the hero down with an elastic touchdown squash-and-stretch and ground spark burst.
2. **Stone Portal (`WarpStyle.PORTAL` — Violet & Cyan Vortex):**
   - **Departure:** Accelerates `PortalSwirl.set_warp_surge(true)` (`2.5 -> 16+` rad/s + inward twist), flares the portal's `Glow`, spawns contracting vortex arc rings and inward suction particles, then pulls, rotates, and dissolves the hero into the portal mouth (`(0, -2)`) with violet-cyan echoes and an implosion star flash.
   - **Arrival:** Finds the nearest `ZonePortal` (`find_nearest_portal()`), spins and flares it, shoots a luminous comet streak from the portal eye to the spawn tile, and emerges the hero smoothly with a landing bounce.
3. **Screen Transition (`TransitionOverlay` + `warp_transition.gdshader`):**
   - Instead of a flat fade, `TransitionOverlay.warp_out()` and `warp_in()` collapse and reopen a centered arcane vortex iris locked to the exact screen coordinates (`Main.world_to_hd_uv()`) of the portal or circle.

---

## How to Customize or Extend
- **Colors & Timing:** Edit `CIRCLE_COLOR`, `CIRCLE_ACCENT`, `PORTAL_COLOR`, `PORTAL_ACCENT`, and tween durations in `combat/vfx/teleport_warp_vfx.gd`.
- **Adding More Zones:** Create a `ZoneBiomeData` `.tres` resource in `data/zones/`, link the previous zone's `next_zone`, and add its path to `DEFAULT_ZONE_PATHS` in `world/dungeon/dungeon_manager.gd` and `world/props/teleport_circle.gd`.
- **Audio Tuning:** Adjust `&"teleport_charge"`, `&"teleport_spawn"`, or `&"teleport_arrive"` in `core/audio/sfx_config.gd`.
