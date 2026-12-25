# Teleportation Circle Guide

## What Was Built
- **Town Square Teleportation Circle (`world/props/teleport_circle.tscn/.gd`):** A glowing `48×48` arcane rune circle placed in Oakhaven Town Square (`(448, 412)`), using custom pixel art at `assets/art/props/teleport_circle/teleport_circle.png`.
- **Direct Dungeon Entrance vs. Zone Teleport:**
  - The cliffside **DungeonPortal** takes you straight into **Zone 1 (Cavern, Floor 1)**.
  - Standing on the **Teleportation Circle** and pressing `G` opens the **Teleport Circle** menu (`ui/modals/zone_select_ui.tscn/.gd`), listing every dungeon zone you have unlocked so far and warping you to **Floor 1** of your choice.

## How Unlocking Works
- You start with **Zone 1: Cavern** unlocked (`DungeonManager.unlocked_zone_ids`).
- Defeating a zone's final boss calls `DungeonManager.on_boss_defeated()`, which automatically unlocks `active_zone.next_zone` (e.g., `Zone 2: Venom Thicket` → `Zone 3: Hell`) and saves your unlocks inside `SaveManager`.

## How to Add More Zones
1. Create a new `ZoneBiomeData` `.tres` resource in `data/zones/` and link the previous zone's `next_zone` property to it.
2. Add its path to `DEFAULT_ZONE_PATHS` in `world/dungeon/dungeon_manager.gd` and `world/props/teleport_circle.gd`.
