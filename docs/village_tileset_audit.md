# Village Map, Ground & Water Tileset Audit

**Audited Files:**
- Scene: `world/village/village.tscn` (`84 × 52` tiles = `1344 × 832` px at `16 × 16` px/tile)
- TileSet: `assets/tilesets/village/village_tile_set.tres`
- Atlas Textures:
  - `assets/tilesets/village/Floors_Tiles.png` (`400 × 416` px, `25 × 26` tiles)
  - `assets/tilesets/village/Water_tiles.png` (`400 × 400` px, `25 × 25` tiles)
  - `assets/tilesets/village/Wall_Tiles.png` (`400 × 400` px, `25 × 25` tiles)
  - `assets/tilesets/village/Wall_Variations.png` (`256 × 480` px, `16 × 30` tiles)
  - `assets/tilesets/village/bg_tile1.png` (`32 × 32` px, unused)
  - `assets/tilesets/village/Dungeon_Tiles.png` (`400 × 400` px, unused)

---

## Executive Summary

The blocky look, broken land/water corners, and scattered squarish spots in Oakhaven Village come from **three compounding issues**:

1. **Wrong tile selection at water corners & river bends:** `WaterLayer` (`source 4 = Water_tiles.png`) places `100%` solid water `(0, 0)` at all 8 outer lake/pool corners and several inner bends, then `FloorLayer` tries to patch over them with `(1, 1)/(3, 1)/(1, 3)/(3, 3)` from `Floors_Tiles.png` (which lack brown shorelines and don't match the bank width). Meanwhile, `Water_tiles.png` **actually already contains** the matching concave pond corner tiles at `(3, 3)`, `(1, 3)`, `(3, 1)`, and `(1, 1)`—they simply aren't being used at the outer corners!
2. **"Squarish spots" caused by using opaque swatch-edge tiles as decorations & mixing shaded rows:**
   - `FloorDecorNI` (`z_index = -7`) scatters `346` opaque `16 × 16` grass tiles from `(1..3, 10..11)` of `Floors_Tiles.png` over `FloorBg` `(2, 10)`. Row `11` (`(1, 11)` and `(3, 11)`) is much darker than `(2, 10)`, creating `94` obvious dark-green square patches—including **10 overlapping `WaterLayer` on the Shrine Island shoreline**.
   - `FloorLayer` mixes light row `10` and darker shadow row `11` on both Dirt (`(11..12, 10..11)`) and Cobblestone (`(6..7, 10..11)`), producing a harsh `16 × 16` light/dark checkerboard across roads and yards, with **zero edge/corner blending** against the grass.
3. **No Godot `TileSet` Terrains (`terrain_set` / `peering_bit`) & incomplete autotile sets in `Floors_Tiles.png`:** `village_tile_set.tres` has no terrain sets or peering bits configured. Worse, in `Floors_Tiles.png`, Dirt and Cobblestone only have *outside-in* cutout masks (`5..9, 0..9` and `10..14, 0..9`) rather than *inside-out* "blob on transparent" tiles (unlike Snow and Sand at `y = 12..21`), and they lack 1-tile-wide path strips/endcaps and sharp outer corners.

---

## Detailed Issue List

### 1. Water Corners & Land-to-Water Transitions (`WaterLayer` & `Water_tiles.png`)

| ID | Issue | Location / Coordinates | Root Cause |
| :--- | :--- | :--- | :--- |
| **W-1** | **Protruding blue square water corners** | `(47,5)`, `(56,5)`, `(47,12)`, `(56,12)`, `(47,34)`, `(78,28)`, `(49,51)`, `(78,51)` | `WaterLayer` uses solid water `(4, 0, 0)` at all 8 corners. `FloorLayer` (`z_index = -8`) overlays `Floors_Tiles.png` `(1,1)`, `(3,1)`, `(1,3)`, `(3,3)`, which cover far less than the `Water_tiles.png` `~8px` bank width and have no brown shoreline—leaving square blue water ears sticking out. |
| **W-2** | **Wrong corner tiles at river bends & pool narrowing** | `(49,12)`, `(54,12)` (pool-to-river narrows); `(54,28)` (river-to-lake bend); `(48,34)` (pier inlet) | `WaterLayer` leaves solid water `(4, 0, 0)` at `(49,12)`, `(54,12)`, and `(54,28)` instead of convex land-into-water corner tiles (`(3,4)/(4,3)`, `(1,4)/(0,3)`, `(1,3)`/`(0,3)`), creating harsh 90° cuts where the bank turns. |
| **W-3** | **Pier inlet (`BoathousePier`) lacks shoreline & exposes unbanked water** | `x = 47..52, y = 31..34` | `WaterLayer` paints flat non-colliding water `(4, 2, 6)` across `x = 47..51, y = 31..33`. Because `(47,33)` and `(48..51,31)` aren't covered by the pier sprite (`80 × 40` at `(776, 514)`), open water meets grass directly at `y = 30/31` and `y = 33/34` with no brown bank, ending in a sharp `(0,0)` corner at `(47,34)`. |
| **W-4** | **Bridges erase riverbanks above and below the deck** | `MainBridge` (`x = 49..54, y = 20..23`); `ShrineBridge` (`x = 49..57, y = 37..39`) | `(4, 2, 6)` (plain blue water, no bank, `phys = False`) replaces the bank tiles `(4,2)` and `(0,2)` across **4 rows** for `MainBridge` and **3 rows** for `ShrineBridge`, cutting rectangular blue notches out of both shorelines above/below the bridge sprites. |
| **W-5** | **South map border lake bank cut off awkwardly** | `x = 50..77, y = 51` | Bottom row uses `(4, 2, 0)` (water top, brown bank, grass bottom), placing a thin grass lip right along the bottom viewport edge with `(0,0)` square corners at `(49,51)` and `(78,51)`. |
| **W-6** | **Diagonal water banding / square ripple seams** | Open water in `WaterLayer` (`415 × (0,0)` + `51 × (4,0)`) | `WaterLayer` alternates `(4, 4, 0)` along diagonal lines inside `(4, 0, 0)`. `(4, 0)` has different edge ripples than `(0, 0)`, creating subtle diagonal/square grid patterns. Also, `Water_tiles.png` has 4 animation frames (`x = 0..4`, `6..10`, `12..16`, `18..22`), none of which are animated in `village_tile_set.tres`. |
| **W-7** | **Missing collision polygons on pond-corner tiles** | `village_tile_set.tres` → `Water_tiles.png` `(1,1)`, `(3,1)`, `(1,3)`, `(3,3)` | Those 4 corner tiles currently have `phys = False`. If placed as pond corners (with `1/4` tile water), players can clip slightly into corner water unless quadrant collision polygons are added to them. |

---

### 2. Ground Tiles, Paths & "Squarish Spots" (`FloorBg`, `FloorLayer`, `FloorDecorNI`, `Floors_Tiles.png`)

| ID | Issue | Location / Coordinates | Root Cause |
| :--- | :--- | :--- | :--- |
| **G-1** | **346 squarish green blocks scattered across grass & over water** | `FloorDecorNI` (`z_index = -7`): `143 × (1,10)`, `109 × (3,10)`, `52 × (3,11)`, `42 × (1,11)` | `(1..3, 10..11)` in `Floors_Tiles.png` are **100% opaque `16 × 16` tiles**, not transparent grass tufts! Row `11` (`(1,11)`, `(3,11)`) is much darker (`~41, 105, 4` vs `FloorBg` `(2,10)` `50, 118, 3`), creating obvious dark squares across the map. **10 of them sit directly on top of `WaterLayer`** along the Shrine Island shore (`(57,41)`, `(61,45)`, `(62,33)`, `(65,45)`, `(67,33)`, `(69,45)`, `(72,45)`, `(74,34)`, `(74,45)`, `(75,43)`). |
| **G-2** | **Hard 90° square edges on all Dirt & Cobblestone paths** | `FloorLayer`: all `268` dirt cells & `200` cobble cells | `FloorLayer` only uses solid `16 × 16` interior tiles (`(6..7, 10..11)` and `(11..12, 10..11)`). No edge, corner, or curved transition tiles are used anywhere between Grass, Dirt, Cobblestone, or Brick. |
| **G-3** | **Checkerboard square pattern inside Dirt & Cobblestone paths** | `FloorLayer`: `(11..12, 10..11)` and `(6..7, 10..11)` | In `Floors_Tiles.png`, row `10` is lit and row `11` is shaded (`~16–18` RGB darker). Alternating row `10` and row `11` tile-by-tile turns every dirt road, yard (`x = 7..15, y = 33..37`), and stone path into a visible `16 × 16` checkerboard. |
| **G-4** | **Brick plazas cut sharply & have missing corner notch** | Town Square (`x = 22..34, y = 18..24`), Dungeon pad (`x = 71..76, y = 6..10`), Shrine pad (`x = 63..68, y = 37..40`) | Brick tiles `(16..18, 1..3)` have no border/trim tiles against cobblestone. At the NE corner of Town Square (`x = 34, y = 18`), the brick rectangle is missing 1 tile and filled with cobblestone (`(6,10)`), making an asymmetric notch. |
| **G-5** | **Missing "blob-on-transparent" autotiles in `Floors_Tiles.png`** | `Floors_Tiles.png` (`5..9, 0..9` Cobble; `10..14, 0..9` Dirt; `15..19, 0..4` Brick) | Unlike Snow and Sand (`y = 12..21`), Dirt and Cobblestone lack inside-out transition tiles (where Dirt/Cobble fades onto transparent edges). They also lack 1-tile-wide path strips/endcaps and clean outer path corners, and Grass `(0..4, 0..4)` only forms a `5 × 5` ring rather than a full 47-tile Wang/blob set. |
| **G-6** | **No Terrain Sets / Peering Bits in `village_tile_set.tres`** | `assets/tilesets/village/village_tile_set.tres` | `terrain_set` and `peering_bit` are completely absent (`False`). Every tile had to be hand-placed one cell at a time with no Godot autotiling. |

---

### 3. Cliffs, Walls & Scene Seams (`WallLayer`, `Wall_Tiles.png`, `Wall_Variations.png`)

| ID | Issue | Location / Coordinates | Root Cause |
| :--- | :--- | :--- | :--- |
| **C-1** | **East cliff uses horizontal cap tiles & terminates flat in mid-air** | `WallLayer` `x = 81..83, y = 5..28` | Uses gray plateau top-cap tiles `(3, 6..8, 2)` running vertically down the map edge, then stops abruptly at `y = 28` right above grass (`y = 29`) with no cliff wall face, no corner cap, and no transition down to the lake shore. |
| **C-2** | **Horizontal green grass stripe cuts through NE cliff corner** | `WallLayer` `x = 81..83, y = 4` | The north cliff base row (`(7..9, 8)`) has green grass baked into its bottom pixels. Because the east cliff starts below it at `y = 5`, a bright green stripe slices horizontally across the gray rock wall at `y = 4`. |
| **C-3** | **Exposed water gap behind `Waterfall` & awkward left-edge seam** | `WallLayer` `x = 50..53, y = 0..4` | `WallLayer` is empty at `x = 50..51` (filled with `WaterLayer (4,0,0)` behind the `Waterfall` sprite), and `x = 53` places left-edge face `(3, 6, 5..8)` right next to `(3, 10, 5..8)`, creating a vertical seam next to the waterfall. |
| **C-4** | **Visible 3-tile vertical repeating seam across North cliffs** | `WallLayer` `x = 0..48` (`1,2,3` repeat) & `x = 54..80` (`7,8,9` repeat) | Both cliffs strictly cycle 3 columns (`1,2,3` and `7,8,9`) at `y = 0..4`, and `(1..3, 2)` have dark notch marks along the rim, making the horizontal tiling pattern obvious. |
| **C-5** | **Unused TileSet sources inflating `village_tile_set.tres`** | `source 1` (`bg_tile1.png`), `source 5` (`Dungeon_Tiles.png`) | Both are registered in `village_tile_set.tres` (`source 5` even has 1 stray physics polygon), but neither is used anywhere in `village.tscn`. |

---

## How to Fix Everything (Two-Part Plan)

### Part A — Fixes Using Existing Assets & Godot Setup (**Implemented 2026-12-31**)
1. **Fix Water Corners & River Bends Immediately (`WaterLayer` + `FloorLayer`) — Done:**
   - Removed the 8 hacky `(1,1)/(3,1)/(1,3)/(3,3)` corner patches from `FloorLayer`.
   - Replaced `(4, 0, 0)` at all 8 outer lake/pool corners with the **actual matching concave pond corners from `Water_tiles.png`**:
     - TL (`(47,5)`): `(3, 3)` | TR (`(56,5)`, `(78,28)`): `(1, 3)`
     - BL (`(47,12)`, `(49,51)`): `(3, 1)` | BR (`(56,12)`, `(78,51)`): `(1, 1)`
   - Replaced `(4, 0, 0)` at river bends `(49,12)`, `(54,12)`, `(54,28)` with the matching convex peninsula corners (`(4,1)`, `(0,1)`, `(0,3)`).
   - Added **quadrant physics polygons** in `village_tile_set.tres` for `(1,1)`, `(3,1)`, `(1,3)`, `(3,3)` covering only their water quarter so players cannot clip into corner water.
2. **Fix Bridge & Pier Shoreline Cuts (`WaterLayer` + `village_tile_set.tres`) — Done:**
   - Created **non-colliding alternative tiles** (alt ID `1`) of `(0, 0)` and shoreline bank tiles in `village_tile_set.tres`, and painted them only on the walkable bridge deck rows (`y = 21..22` under `MainBridge`, `y = 38` under `ShrineBridge`)—so the brown riverbanks stay intact right up to the bridge railings.
   - Straightened the **Boathouse Pier bank (`x = 49, y = 30..34`)** with non-colliding alt-tiles behind `BoathousePier` (`y = 31..32`) and a clean 3-row cobblestone apron.
3. **Eliminate the "Squarish Spots" (`FloorDecorNI` & `FloorLayer`) — Done:**
   - **Cleared `FloorDecorNI` (`346` opaque dark-green square cells):** Removed all opaque green squares (including the 10 sitting on Shrine Island water) and repurposed `FloorDecorNI` as a **Grass-Edge Mask Overlay** using `Floors_Tiles.png (0..4, 0..4)` along path and plaza borders, widening main roads to 3 tiles so grass-framed paths stay wide and walkable.
   - **Removed checkerboard shading on `FloorLayer`:** Replaced dark row `11` tiles with consistent lit row `10` tiles (`(6,10)/(7,10)` for cobble, `(11,10)/(12,10)` for dirt), fixed the Town Square NE brick corner, expanded `RuinedCottage`'s porch to `3×3`, and removed the stray `(44, 29)` dirt dot.
4. **Fix Water Ripples & Animate Water (`WaterLayer` + `village_tile_set.tres`) — Done:**
   - Replaced diagonal `(4, 4, 0)` stripes with clean `(4, 0, 0)` and configured Godot's **4-frame tile animation** (`animation_columns = 4`, `animation_separation = Vector2i(5, 0)`) across `Water_tiles.png` (`0..4, 0..4`), plus `terrain_set_0` (`Water Pond` & `Grass Overlay`).
5. **Clean Up Cliff Seams (`WallLayer`) — Done:**
   - Fixed the NE cliff corner (`x = 81..83, y = 0..4`) so the green grass base row no longer slices through the gray cliff, added a cliff lip + 4-tile south-facing rocky cliff face at `y = 24..28` on the East cliff, fixed the `(53, 1..4)` seam next to `Waterfall`, and removed unused `source 1` & `source 5` from `village_tile_set.tres`.

### Part B — Art & Design Upgrades (For Full Seamless Blending)
Because `Floors_Tiles.png` only has **outside-in** cutouts for Dirt and Cobblestone (and no transparent-background grass-tuft decals or cobble-to-brick border trims), full 47-tile autotile blending requires a small art update:
1. **47-Tile Blob / Wang Autotile Sets (or `Grass → Dirt → Cobble` transition tiles) in `Floors_Tiles.png`:**
   - Add **inside-out** Dirt-over-Grass and Cobble-over-Grass tiles (matching how Snow/Sand are drawn at `y = 12..21` in `Floors_Tiles.png`) with organic feathered edges for all 16/47 bitmask shapes (including 1-tile-wide paths, endcaps, and sharp L-turns).
   - Optionally add a Brick-to-Cobble trim border so Town Square, Shrine Plaza, and Dungeon Entrance merge naturally into surrounding stone paths.
2. **Transparent Ground Detail Decals (`FloorDecorNI`):**
   - Add `16 × 16` **transparent-background** grass blades, clover, pebbles, and tiny wildflowers to `Floors_Tiles.png` (or a dedicated decor atlas) to replace the removed opaque squares.
3. **East Cliff Side-Edge / Waterfall Cliff Blend (optional):**
   - Dedicated vertical East-facing cliff edge tiles (currently `Wall_Tiles.png` only has front-facing `y = 5..8` cliffs and a plateau ring `y = 0..4`) and/or a cliff-integrated waterfall alcove behind `Waterfall`.

---

## Responsibility Split: Who Does What?

### What I Can Fix On My Own (Ready Whenever You Say Go)
- Fix all **8 lake/pool corners** and **3 river bends** on `WaterLayer` using the existing corner tiles in `Water_tiles.png`, and remove the mismatched `FloorLayer` corner patches.
- Add **exact quadrant collision polygons** to `(1,1)`, `(3,1)`, `(1,3)`, `(3,3)` in `village_tile_set.tres`.
- Fix **bridge & pier water seams** (`MainBridge`, `ShrineBridge`, `BoathousePier`) by creating non-colliding riverbank alt-tiles so shorelines don't get cut into blue rectangles.
- Configure **4-frame water animation** in `village_tile_set.tres` and clean up the diagonal `(4,4,0)` ripple stripes.
- Remove the `346` opaque dark-green square tiles from `FloorDecorNI` (including the 10 overlapping Shrine Island water) and replace the dirt/cobble checkerboard on `FloorLayer` with consistent lit tiles + Town Square corner fix.
- Apply **grass-edge mask blending** from `Floors_Tiles.png (0..4, 0..4)` onto path borders/plazas where the existing `5 × 5` ring geometry supports it, and configure Godot **Terrain Sets / Peering Bits** in `village_tile_set.tres` for `Water_tiles.png`, `Wall_Tiles.png`, and `Floors_Tiles.png`.
- Fix the **NE cliff grass-stripe bug**, clean up the **waterfall cliff seam (`x = 53`)**, cap/terminate or reshape the **East cliff**, and remove unused sources (`bg_tile1.png`, `Dungeon_Tiles.png`) from `village_tile_set.tres`.
- Verify the updated map by running the project via the `godot` MCP server (`0` errors) and updating `docs/STATE_TRACKER.md` & `docs/guides/zone-room-hierarchy/village-and-dungeon-maps.md`.

### What I Need From You
1. **Decisions on Layout / Scope:**
   - **East Cliff (`x = 81..83`):** Should it turn into a full cliff ending cleanly with a cliff face around `y = 25..28`, extend all the way down to the water/bottom of the map, or be replaced by trees/boulders along the eastern boundary?
   - **South Lake Edge (`y = 51`):** Right now the bottom edge of the viewport shows a thin grass shoreline strip at `y = 51`. Should the lake extend off-screen (pure water at `y = 51`, no bottom bank) or stay enclosed with a wider grass bank (`y = 50..51`)?
   - **Path Style:** Should I use the existing `Floors_Tiles.png` grass-cutout overlay (`0..4, 0..4`) now for soft rounded edges on 2+ tile paths, OR wait until you supply expanded `Floors_Tiles.png` autotiles?
2. **Optional / Recommended Art Assets (if you want 100% seamless transitions):**
   - **Expanded `Floors_Tiles.png` (or new `Ground_Autotile.png`):** Inside-out (transparent-edge) 16-tile or 47-tile blob sheets for **Dirt** and **Cobblestone** (like the Snow/Sand sheets already in `Floors_Tiles.png` at `y = 12..21`), plus a Brick trim edge.
   - **Transparent Ground Foliage Sheet:** `16 × 16` transparent-background grass tufts, small stones, and wildflower clusters to replace the old `FloorDecorNI` squares.
   - **Side-facing East Cliff Tiles (optional):** If you want a true vertical cliff wall running down the east side of the map instead of trees/rocks.
