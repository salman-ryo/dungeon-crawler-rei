# Village & Dungeon Map Design Guide

## What Was Built
Both the **Village Hub** (`scenes/zones/village/village.tscn`) and the **Dungeon Rooms** (`scenes/zones/dungeon/room_2.tscn` and `scenes/zones/dungeon/room_1.tscn`) were redesigned into classic old-school 2D top-down RPG maps:

1. **Village Hub (`84 x 52` tiles = `1344 x 832` px)** — Uses `assets/tilesets/village/village_tile_set.tres` and placeholder pixel-art prop sprites in `assets/sprites/village/props/`:
   - **Town Square:** Brick/cobblestone plaza with `well`, `notice_board`, `FixedHouse1` (Guildhall), `RuinedTavern`, and warm street lanterns (`Default` spawn at `(448, 360)`).
   - **West & North Village:** `RuinedSmithy` with forge yard & weapon rack, `RuinedStable` with fenced paddock, `RuinedCottage` garden, `RuinedHouse`, and a northern cliffside sealed mine.
   - **River, Waterfall & Bridges:** Mountain `Waterfall` feeding `WaterLayer`, `RuinedStorehouse` boathouse with walkable `BoathousePier`, `MainBridge` crossing east to `RuinedRubble` & the cliff-backed `DungeonPortal` (`(1184, 114)` / `DungeonExit` `(1184, 156)`), and `ShrineBridge` crossing to the **Cat God Shrine Island** (`CatGodStatue`).

2. **Dungeon Rooms (`assets/tilesets/dungeon/dungeon_tile_set.tres`):**
   - **`Room2` (`36 x 26` tiles = `576 x 416` px — Entry Sanctuary):** Safe threshold hall with `Portals/VillagePortal` (`(288, 356)` using `portal_swirl.gd`), blue glowing rune sconces, flanking crimson carpets, pillars, and the north arched `Doors/ExitDoor` (`(288, 68)`).
   - **`Room1` (`72 x 46` tiles = `1152 x 736` px — The Sunken Vaults):** Spacious multi-wing combat dungeon featuring a safe SW Entry Gatehouse (`(160, 608)`), West Guardroom, NW Green-Rune Crypt Wing, Central Blue-Rune Crucible Arena (`MiniBoss`, `Mage`, and monsters), and an East Abyssal Chasm spanned by **two 32px-wide wooden dungeon bridges** leading to the Red-Rune **Dragon Sanctum** (`DragonBoss` at `(976, 176)`).

---

## How the Godot Layers & Collisions Work
- **Draw Order (`z_index`) & Camera Limits:**
  - In `Village`, `scripts/arena/village.gd` passes `$FloorBg` to `Main._apply_camera_limits()` so the camera smoothly clamps to the full `84x52` valley.
  - Layer stack from back to front: `FloorBg (-10)` → `WaterLayer (-9)` → `FloorLayer (-8)` → `FloorDecorNI (-7)` → `WallLayer (-6)` → `Waterfall` & `Bridges (-5)` → Y-sorted `Buildings`, `Props`, and `Player (0)`.
  - In `Room2` & `Room1`, `WallDecorNI (z_index = -7)` sits **above** `WallLayer (-8)` so wall torches, banners, and cobwebs render on top of stone walls instead of behind them.
- **Bridges Over Colliding Water / Chasms:**
  - `WaterLayer` uses 4-frame animated water/shoreline tiles (`Water_tiles.png`, `0..4, 0..4`) with collision polygons on water, shore edges, and concave pond corners (`(1,1)`, `(3,1)`, `(1,3)`, `(3,3)`), plus **non-colliding alternative tiles (alt ID `1`)** on `(0, 0)` and shoreline bank tiles painted directly underneath `MainBridge`, `ShrineBridge`, and `BoathousePier` so the brown riverbanks stay visible behind bridge railings without blocking the player.
  - Side railing `CollisionShape2D`s on each bridge/pier `StaticBody2D` prevent walking off into the water while keeping the bridge deck smoothly walkable.
  - In `Room1`, the chasm void (`(8, 7)` in `Dungeon_Tileset.png`) has wall collision everywhere except the two `32px`-tall wooden bridge decks (`(17..19, 4)` on `FloorLayer`), bordered by colliding bridge rails (`(17..19, 3)` and `(17..19, 5)` on `WallLayer`).
- **Grass-Edge Path Blending (`FloorDecorNI`) & Terrains:**
  - `FloorDecorNI` (`z_index = -7`, drawn above `FloorLayer` at `-8`) holds the grass-cutout mask tiles from `Floors_Tiles.png (0..4, 0..4)` along path and plaza borders so Dirt and Cobblestone roads curve naturally into `FloorBg` grass instead of showing hard `16×16` square edges.
  - `village_tile_set.tres` defines `terrain_set_0` (`Water Pond` and `Grass Overlay`) so you can paint water shores or grass edge masks using the Godot TileMap **Terrains** tab.
- **Y-Sorted Props:**
  - Every tree, lantern, well, boulder, and building under `Buildings/` and `Props/` has its `Node2D`/`StaticBody2D` origin at its **ground base**, its `Sprite2D` shifted upward (`position.y < 0`), and its `CollisionShape2D` covering only the trunk/base footprint—so the player naturally walks behind tree canopies and building roofs.

---

## How to Swap Placeholder Art or Customize Maps
- **Replacing Village Props with Final Art:** Replace any PNG inside `assets/sprites/village/props/` (e.g., `tree_oak.png`, `well.png`, `bridge_main.png`, `lantern_post.png`) keeping roughly the same dimensions/base alignment, and every instance in `village.tscn` updates automatically.
- **Editing Tiles in the Godot Editor:** Select `FloorLayer`, `WaterLayer`, `WallLayer`, or `WallDecorNI` in the Scene dock and paint directly with the TileMap bottom panel (`village_tile_set.tres` for `Village`, `dungeon_tile_set.tres` for `Room1`/`Room2`).
- **Tuning Enemy Placement:** In `room_1.tscn`, move any enemy inside `Entities/` or `Entities/MonsterShowcase/`—just keep them clear of the SW Entry Gatehouse (`x < 240, y > 528`) so players spawn safely at `FromRoom2`.
