# Guide: Procedural Dungeon System

## What Was Built
Your game now has a complete *Arcuz 2*-style procedural dungeon system:
1. **Zones & Biomes (`ZoneBiomeData`)**: Each Zone is a `.tres` resource in `res://data/zones/` defining its name, subzone count (`2–5`), room size/shape rules, visual theme, encounter packs, elemental variants, and Boss.
2. **Subzone Graph (`DungeonGenerator`)**: Each run generates a connected 2D grid of `2–5` subzones labeled `A` through `E`, with `A` as the entrance and the farthest room as the locked `BOSS` arena.
3. **Smart Multi-Shape Rooms (`ProceduralSubzoneRoom`)**: Rooms carve different shapes (`RECTANGLE`, `L_SHAPE`, `CROSS_WING`, `ALCOVE_HALL`, `BOSS_ARENA`) and sizes, place doors only on connected edges, and run a BFS flood-fill check so every doorway is guaranteed reachable.
4. **Boss Lock & Teleport Stone Hook**: Normal rooms never lock doors; entering the Boss Arena locks all exits until the boss dies. Calling `DungeonManager.force_escape_to_town()` safely bypasses the lock and resets an undefeated boss.
5. **HUD Minimap (`DungeonMinimap`) & Portal Device (`ZoneSelectUI`)**: Shows visited and adjacent rooms in the bottom-right corner (auto-hiding during dialogue) and lets you pick any unlocked Zone from Town's `DungeonPortal`.

## How to Add a New Zone or Custom Biome Art
1. **Create a new `.tres` file** in `res://data/zones/` using `ZoneBiomeData`.
2. **Custom TileSet & Props (Optional):** Create `assets/tilesets/dungeon/<zone_id>/` for your new `TileSet` and `assets/sprites/dungeon/<zone_id>/props/` for prop sprites, then assign `tile_set`, `floor_atlas_coords`, `wall_atlas_coords`, `hazard_or_accent_coords`, and `prop_scenes` in the Inspector. Leave `tile_set` empty to reuse `dungeon_tile_set.tres`.
3. **Link Progression:** Set `next_zone` on the previous Zone's `.tres` to your new Zone, and add your new Zone to `Portals/DungeonPortal.procedural_zones` in `village.tscn`.
