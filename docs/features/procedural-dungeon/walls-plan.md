# Implementation Plan — Rule-Based WallLayer Tiles & Aseprite Pipeline

> **Status:** Phases 1–5 Complete (`WARM_DIRT` Pilot Implemented & Verified); Phase 6 (Remaining Themes & Zones) Pending
> **Scope:** Build a config-driven, theme-aware `WallLayer` solver (`WallSolver`) and JSON schema parallel to `FloorSolver`, paired with a 2.5D (`16x16` grid, 2-tile-tall `16x32` south-facing north walls) pixel-art wall atlas created via Aseprite MCP—piloted on `WARM_DIRT` in Zone 1 (`cavern.json`) and designed to scale cleanly across all themes and future zones.

---

## Confirmed Design Decisions

1. **Grid & Perspective (`16x16` cells, `16x32` south-facing north walls):**
   - Walls stay on the `16x16` tile grid (`tile_size_cells: [1, 1]`), matching the 1-cell room borders and `2`-tile (`32px`) doorways in `ProceduralSubzoneRoom` (`world/dungeon/procedural_subzone_room.gd`).
   - Any wall segment exposing `FLOOR` directly to its **South** renders as **2 tiles tall (`16x32`)**: a `16x16` **Wall Cap / Top** row directly above a `16x16` **Wall Front Face** row.
2. **Theme-Integrated Rule System (Pilot First on `WARM_DIRT`):**
   - Uses the existing per-theme architecture in `data/zones/zone_config.schema.json`, `world/dungeon/zone_config.gd`, and `data/zones/cavern.json` (`themes.<THEME>.walls`).
   - Combines **topology classification** (bitmask/role for north cap, north face, side edges, south lip, outer/inner corners, doorway jambs, and interior pillars) with **weighted variant selection** (`weight`, `allow_adjacent_same`, `min_spacing`, `forbid_door_adjacent`, and `pair_with` vertical cap-to-face pairing).
   - **Pilot scope:** Paint and wire `WARM_DIRT` walls first; themes with an empty `"walls": {}` block (`DAMP_MINE`, `DEEP_SLATE`, `ANCIENT_STONE`) gracefully fall back to a configured `fallback_wall_theme` (`WARM_DIRT`) until their wall rows are painted in Phase 6.
3. **Aseprite MCP Asset Pipeline:**
   - Generate theme-matched cavern wall spritesheets via Aseprite MCP matching `assets/art/zones/cavern/cavern_floors.png` in palette, brush texture, and lighting.
   - Store the editable source at `assets/art/zones/cavern/cavern_walls.aseprite`, export `assets/art/zones/cavern/cavern_walls.png`, and register it as a dedicated `TileSetAtlasSource` in `assets/tilesets/dungeon/dungeon_tile_set.tres` with `physics_layer_0` collision polygons.
4. **Open Doorway Passages:**
   - Leave the `2`-tile doorway gaps (`NORTH`, `SOUTH`, `EAST`, `WEST`) completely open (no doors, gates, or blocking archways inside the passage) so rooms visually flow into the next room, flanked by clean wall end-caps / jamb tiles.

---

## Current Baseline (What Already Exists)

| Area | File(s) | Current State |
| :--- | :--- | :--- |
| Zone JSON & Schema | `data/zones/cavern.json`, `data/zones/zone_config.schema.json` | Defines `layers.walls` (`source_id: 1`) and empty `"walls": {}` placeholders inside each theme (`WARM_DIRT`, `DAMP_MINE`, `DEEP_SLATE`, `ANCIENT_STONE`). |
| Zone Config Loader | `world/dungeon/zone_config.gd` | Parses `layers`, `theme_progression`, and `themes.<NAME>.floor`; currently copies `themes.<NAME>.walls` as a raw empty Dictionary without parsing/validation. |
| Floor Solver | `world/dungeon/floor_solver.gd` | Zone-agnostic solver reading `ZoneConfig` and `SubzoneNodeData.theme_id` to paint `FloorLayer`. |
| Room Builder | `world/dungeon/procedural_subzone_room.gd`, `procedural_subzone_room.tscn` | `_carve_rect()` keeps floor inside `2 .. _width-3` and `2 .. _height-3` (leaving `y=0` and `y=1` empty). `_build_outer_walls()` places 1-cell `Cell.WALL` borders, `_setup_doors_and_spawns()` carves 2-tile doorways, `_place_interior_obstacles()` places `2x2`–`4x3` pillars, and `_paint_tilemaps()` picks random tiles from `wall_atlas_coords`. |
| Dungeon TileSet | `assets/tilesets/dungeon/dungeon_tile_set.tres` | `sources/0` (`Dungeon_Tiles.png`), `sources/1` (`Dungeon_Tileset.png`), `sources/2` (`cavern_floors.png` without collision). `physics_layer_0` (`collision_layer = 1`) is already configured. |

---

## Phase 1 — Wall Grid Geometry, 2-Row North Expansion & Doorway Gaps

**Goal:** Prepare the room cell grid in `ProceduralSubzoneRoom` so 2-tile-tall (`16x32`) south-facing walls, interior pillars, and open doorway passages have exact, unambiguous cell geometry before any solver or art is wired.

### 1.1 North-Facing 2-Row Wall Footprint
- Because `_carve_shape()` clamps all `Cell.FLOOR` tiles to `x in [2, _width - 3]` and `y in [2, _height - 3]`, `_build_outer_walls()` places the north perimeter wall at `y = 1`, leaving `y = 0` as `Cell.VOID`.
- Add a clean post-doorway wall classification / expansion step (or logical wall-cap cell tracking) in `ProceduralSubzoneRoom`:
  - Any `Cell.WALL` at `(x, y)` that has `Cell.FLOOR` at `(x, y + 1)` (south-facing wall) requires a **Wall Cap** cell at `(x, y - 1)` directly above the **Wall Front Face** at `(x, y)`:
    - **Perimeter north walls & `ALCOVE_HALL` / `CROSS_WING` / `L_SHAPE` outer ledges:** `(x, y - 1)` is `Cell.VOID`, so expanding the visual cap 1 cell upward into `VOID` costs **zero walkable floor space** and keeps existing door anchors and spawn points intact.
    - **Interior pillars (`_try_place_pillar_block`):** Already spawned at `2..4` wide × `2..3` tall (`ph >= 2`), so the top row (`y0`) naturally acts as the Wall Cap and the bottom row (`y0 + ph - 1`) acts as the Wall Front Face.
    - **Corner bevels (`BOSS_ARENA`):** Ensure diagonal 1-cell bevel steps either get a 2-row cap into `VOID` or use dedicated corner-step tiles so no 1-tile-tall horizontal face looks squashed.

### 1.2 Open 2-Tile Doorway Passages
- Keep `_setup_doors_and_spawns()` carving `2`-tile-wide openings (`threshold` + neighbor) completely clear of wall tiles:
  - **North doorway (`y_wall`):** Carve **both** the front-face row (`y_wall`) and the cap row (`y_wall - 1`) across the 2-tile doorway width so the passage opens cleanly off the top edge of the room. Mark the adjacent left/right wall columns as `door_jamb` cells on both rows (`cap` + `face`).
  - **South doorway:** Carve the 2-tile opening through the south perimeter wall and mark the left/right adjacent south-lip cells as `door_jamb` end-caps.
  - **West / East doorways:** Carve the 2-tile tall opening through the side wall (`y` and `y + 1`). Note that the wall cell at `y - 1` above the doorway now faces `FLOOR` to its south—treat it cleanly as a `door_jamb_top` (which blends into the vertical side wall above it) and `y + 2` as `door_jamb_bottom`.

### 1.3 Collision & Depth Sorting
- Keep `WallLayer` (`TileMapLayer`) with `physics_layer_0` enabled on all solid wall base/face/edge/corner/pillar tiles so player and enemy movement + projectile collisions remain identical to today.
- Decide on **South Perimeter & Pillar Cap Overhang** during implementation:
  - **Standard (cleanest):** All wall cells sit on `WallLayer` with full `16x16` collision boxes; `WallCap` tiles on north perimeter (`y = 0`) never block the player anyway because they sit in `VOID` above the front face.
  - **Optional polish (deferrable):** If players should be able to walk slightly behind the top lip of south walls or interior pillars, move non-colliding top-edge overhang pixels to a `WallOverhang` `TileMapLayer` (`z_index` above entities, `collision_enabled = false`) in a follow-up pass.

### Phase 1 Exit Criteria
- Documented cell-classification truth table covering perimeter walls, `L_SHAPE` / `CROSS_WING` / `ALCOVE_HALL` / `BOSS_ARENA` corners, `2x2`–`4x3` interior pillars, and `N/S/E/W` open doorway gaps.

---

## Phase 2 — Standardized Wall Atlas Layout & Aseprite MCP Art (`WARM_DIRT`)

**Goal:** Design a reusable per-theme wall atlas layout and generate the `WARM_DIRT` cavern wall tileset via Aseprite MCP, matching `cavern_floors.png`.

### 2.1 Standardized Per-Theme Atlas Block (`8 cols × 6 rows` of `16x16` tiles = `128×96` per theme)
Every theme occupies the exact same relative `(col, row)` grid inside its atlas block (or `row_offset = theme_index * 6` in a shared `cavern_walls.png`), so adding `DAMP_MINE`, `DEEP_SLATE`, and `ANCIENT_STONE` later requires **zero** solver changes:

| Row | Contents (`16x16` cells) |
| :--- | :--- |
| **Row 0 — North Wall Caps** (`y_cap`) | `base` ×2, `variation` (cracked/pebbles), `accent` (roots/moss), `jamb_left_cap`, `jamb_right_cap`, `outer_nw_cap`, `outer_ne_cap` |
| **Row 1 — North Wall Faces** (`y_face`, paired directly below Row 0) | `base` ×2, `variation` (layered strata), `accent` (recess/boulder/roots), `jamb_left_face`, `jamb_right_face`, `outer_nw_face`, `outer_ne_face` |
| **Row 2 — Side Walls & South Wall Lip** | `west_edge` ×2, `east_edge` ×2, `south_lip` ×2, `south_jamb_left`, `south_jamb_right` |
| **Row 3 — Corners & Door Jambs (E/W)** | `outer_sw`, `outer_se`, `inner_nw`, `inner_ne`, `inner_sw`, `inner_se`, `ew_jamb_top`, `ew_jamb_bottom` |
| **Row 4 — Interior Pillars & Void Fill** | `pillar_nw_cap`, `pillar_n_cap`, `pillar_ne_cap`, `pillar_sw_face`, `pillar_s_face`, `pillar_se_face`, `solid_rock_fill`, `pillar_mid` |
| **Row 5 — Theme Accents / Future Expansion** | Extra `north_face` / `south_lip` / `west_edge` / `east_edge` variations (cracks, embedded ore, damp drips, rubble base) |

*(Exact slot coordinates will be finalized in the Aseprite sprite sheet and mirrored 1:1 in `cavern.json`.)*

### 2.2 Aseprite MCP Production Workflow (`WARM_DIRT` Pilot)
1. **Color & Style Reference:** Sample the exact warm brown earth/rock tones, shadow values, and painterly pixel-cluster style from `assets/art/zones/cavern/cavern_floors.png` (`[0,0]`–`[2,2]`) so walls and floors read as one cohesive hand-painted cavern.
2. **Create `.aseprite` Source via MCP:**
   - Use `create_sprite` (`128×96` for single-theme pilot or `128×384` multi-theme sheet with named layers: `BaseRock`, `LightingCap`, `CracksAndRoots`, `GridGuide` hidden on export).
   - Draw top-down 2.5D lighting: **brighter warm ochre/tan top cap** (Row 0), **crisp ledge highlight** at the cap-to-face seam, **darker vertical stratified rock face** (Row 1) with subtle contact shadow along its bottom edge where it meets the floor, and **clean dark void/silhouette edges** on outer/inner turns.
   - Verify tileability across adjacent `base` / `variation` / `cap+face` pairs directly in Aseprite before exporting.
3. **Export & Register in Godot:**
   - Export `assets/art/zones/cavern/cavern_walls.png` (`export_image` / `export_spritesheet`).
   - Add `cavern_walls.png` to `assets/tilesets/dungeon/dungeon_tile_set.tres` as `sources/3` (`16x16` tile size, `physics_layer_0` full `16x16` collision polygons on all wall tiles; optional non-colliding flag only if overhang tiles are split later).

### Phase 2 Exit Criteria
- `cavern_walls.aseprite` + `cavern_walls.png` visually inspected side-by-side against `cavern_floors.png` (`WARM_DIRT`), with clean seams across 2-tile-tall north walls, corners, pillars, and doorway jambs, and `sources/3` registered in `dungeon_tile_set.tres`.

---

## Phase 3 — JSON Schema & `ZoneConfig` Wall Section (`zone_config.schema.json`, `zone_config.gd`, `cavern.json`)

**Goal:** Formalize the `walls` configuration format inside `zone_config.schema.json` and `ZoneConfig` so wall tile selection is 100% data-driven per theme.

### 3.1 `zone_config.schema.json` Updates
- Extend `layers.walls` (`layerConfig`) and add a typed `wallThemeConfig` definition under `themes.<THEME>.walls`:
  - **`fallback_wall_theme`** (optional string under `theme_progression` or `layers.walls`): theme name to use if a room's assigned theme has `"walls": {}` (e.g., `"WARM_DIRT"` during the pilot phase).
  - **`base_tile_id`**: safe fallback tile ID if a role lookup yields no candidates.
  - **`north_wall_height`**: integer (default `2`) controlling 2-row cap + face behavior.
  - **`tiles`**: array of wall tile entries:
    - `id` (string), `coords` (`[col, row]`), `role` (enum: `north_cap`, `north_face`, `south_lip`, `west_edge`, `east_edge`, `outer_nw`, `outer_ne`, `outer_sw`, `outer_se`, `inner_nw`, `inner_ne`, `inner_sw`, `inner_se`, `door_jamb_n_cap_l`, `door_jamb_n_cap_r`, `door_jamb_n_face_l`, `door_jamb_n_face_r`, `door_jamb_s_l`, `door_jamb_s_r`, `door_jamb_w_top`, `door_jamb_w_bot`, `door_jamb_e_top`, `door_jamb_e_bot`, `pillar_nw_cap`, `pillar_n_cap`, `pillar_ne_cap`, `pillar_sw_face`, `pillar_s_face`, `pillar_se_face`, `solid_fill`, etc.)
    - `weight` (float `>= 0`)
    - `allow_adjacent_same` (bool, default `true`)
    - `min_spacing` (int, default `0` — minimum cell distance between rare accents like alcoves/cracks)
    - `forbid_door_adjacent` (bool, default `false` — keeps accents away from doorway jambs)
    - `pair_with` (optional string `tile_id` — e.g. a special `north_face` accent specifies the exact `north_cap` tile ID that must sit directly above it at `(x, y - 1)`!)

### 3.2 `ZoneConfig` Loader (`world/dungeon/zone_config.gd`)
- Add `_parse_walls_section(theme_name, raw_walls, walls_excluded, path)` mirroring `_parse_floor_section()`:
  - Allows empty `"walls": {}` cleanly (stores `{}` so `WallSolver` can fall back to `fallback_wall_theme` or legacy `wall_atlas_coords`).
  - Indexes tiles by both **`id` (`tiles_by_id`)** and **`role` (`tiles_by_role`)** for fast O(1) role lookup in `WallSolver`.
  - Validates `excluded_coords` from `layers.walls`, `base_tile_id`, and `pair_with` references.
- Add helper `get_walls_theme(theme_name: String) -> Dictionary` and `get_effective_walls_theme(theme_name: String) -> Dictionary` (resolving `fallback_wall_theme` when a theme's `walls` block is empty).

### 3.3 `data/zones/cavern.json` Pilot Config
- Update `layers.walls.source_id` to `3` (pointing to `cavern_walls.png` in `dungeon_tile_set.tres`), set `tile_size_cells: [1, 1]`, and set `fallback_wall_theme: "WARM_DIRT"` (either in `layers.walls` or `theme_progression`).
- Populate `themes.WARM_DIRT.walls` with all structural roles, weights, `allow_adjacent_same`, `min_spacing`, and `pair_with` rules matching the `cavern_walls.png` grid.

### Phase 3 Exit Criteria
- `cavern.json` validates against `zone_config.schema.json` with zero schema warnings, and `ZoneConfig.load_from_json("res://data/zones/cavern.json")` parses `WARM_DIRT.walls` cleanly with indexed `tiles_by_role` and `tiles_by_id`.

---

## Phase 4 — `WallSolver` & `ProceduralSubzoneRoom` Integration

**Goal:** Implement the zone-agnostic wall solver (`world/dungeon/wall_solver.gd`) and hook it into `ProceduralSubzoneRoom` (`world/dungeon/procedural_subzone_room.gd`).

### 4.1 `WallSolver` (`world/dungeon/wall_solver.gd`, `class_name WallSolver`)
Design `WallSolver.solve_and_paint(config: ZoneConfigScript, wall_layer: TileMapLayer, layout: Dictionary, rng: RandomNumberGenerator) -> bool`:
1. **Inputs from `layout`:**
   - `wall_cells` (`Dictionary` of `Vector2i -> true`), `floor_cells_set` (or grid query), `door_gaps` (list/dict of carved doorway cells and their directions `N/S/E/W`), `pillar_cells` (or auto-detected interior islands vs. perimeter via `VOID` adjacency), `room_type`, `theme_id`, `depth`.
   - Returns `false` if no valid `walls` config exists (allowing `ProceduralSubzoneRoom` to keep its legacy random fallback for unconfigured zones like `zone_2` / `zone_3`).
2. **Pass 1 — Topology & 2-Row Cap Synthesis:**
   - Scan `wall_cells` + adjacent `VOID` cells above south-facing walls to build a classified cell map `classified[pos] = { "role": ..., "is_pillar": bool, "near_door": bool }`:
     - **North-facing wall (`FLOOR` at `S`):** Assign `north_face` at `(x, y)` and synthesize/assign `north_cap` at `(x, y - 1)` (unless `(x, y - 1)` is a doorway gap or already `FLOOR`).
     - **Doorway Jambs:** Override cells immediately flanking `N/S/E/W` doorway openings with `door_jamb_*` roles so passages end cleanly.
     - **Corners & Edges:** Classify outer corners (`NW`, `NE`, `SW`, `SE`), inner corners (`inner_NW..SE`), vertical edges (`west_edge`, `east_edge`), south perimeter lip (`south_lip`), interior pillar tiles (`pillar_*`), and interior `solid_fill` cells.
3. **Pass 2 — Deterministic Scanline Variant Selection:**
   - Sort cells top-to-bottom, left-to-right (`y`, then `x`) for deterministic seeded results.
   - For each cell, pull candidates from `tiles_by_role[role]` (falling back to `base_tile` if empty) and filter by:
     - `allow_adjacent_same` (check `N`/`W` already-assigned neighbors).
     - `min_spacing` (check recent placements of the same `id` within Manhattan/Chebyshev distance).
     - `forbid_door_adjacent` (skip if `near_door`).
   - **Cap-to-Face Pairing (`pair_with`):** Because scanline visits `(x, y - 1)` (`north_cap`) before `(x, y)` (`north_face`), when selecting a `north_face` with `pair_with`, either:
     - Pick the `north_face` first during a **face-before-cap pre-pass** (or solve `(cap, face)` columns together as a 2-cell vertical unit!), then retroactively assign the matching `pair_with` cap tile at `(x, y - 1)`. Solving `(cap, face)` together guarantees 100% visual alignment for 2-tile-tall wall accents!
4. **Pass 3 — Paint `WallLayer`:**
   - Call `wall_layer.set_cell(pos, source_id, tile["coords"])` for every classified wall/cap cell.

### 4.2 `ProceduralSubzoneRoom` Wiring (`world/dungeon/procedural_subzone_room.gd`)
- Pass `door_gaps` (collected in `_setup_doors_and_spawns()`) and `floor_cells_dict` into `layout` inside `_paint_tilemaps(rng)`.
- Call `var solved_walls: bool = WallSolverScript.solve_and_paint(zone_cfg, wall_layer, layout, rng)`.
- Only run the legacy random `wall_pool` loop if `not solved_walls`.
- Ensure `FloorSolver` and `WallSolver` agree on `wall_cells` (note: north-wall cap cells at `y = 0` are outside the floor, so `FloorSolver`'s `wall_adjacent_only` check on floor cells remains unaffected).

### Phase 4 Exit Criteria
- Every room in Zone 1 Cavern paints rule-driven `WARM_DIRT` walls via `WallSolver`, while unconfigured zones (`zone_2`, `zone_3`) continue using their existing fallback unchanged.

---

## Phase 5 — Runtime Verification & Documentation Sync

**Goal:** Verify visual quality, collision, doorway traversal, and zero runtime errors in Godot, then update all required project docs.

### 5.1 Godot MCP & Gameplay Verification
- Run `run_project`, `get_debug_output`, and `stop_project` via the `godot` MCP server and verify **0 errors / 0 warnings** from `ZoneConfig`, `WallSolver`, and `ProceduralSubzoneRoom`.
- Playtest / inspect multiple generated rooms in Zone 1 Cavern covering:
  - All 5 room shapes (`RECTANGLE`, `L_SHAPE`, `CROSS_WING`, `ALCOVE_HALL`, `BOSS_ARENA`).
  - All 4 open doorway directions (`NORTH`, `SOUTH`, `EAST`, `WEST`) — verify 2-tile-wide passages have clean jambs, no stray wall tiles blocking movement, and smooth room transitions.
  - Interior `2x2`–`4x3` pillars — verify 2-tile-tall front faces, clean caps, and intact `physics_layer_0` collision.
  - `FloorLayer` `wall_skirt` (`dirt_rubble`) alignment right below the new 2-tile-tall `WARM_DIRT` walls.

### 5.2 Documentation Sync (per `AGENTS.md`)
- Update `docs/STATE_TRACKER.md` (Current Project State, Implemented Features, Change & Decision Log).
- Update `docs/features/procedural-dungeon/implement.md` with `WallSolver`, `ZoneConfig` `walls` parsing, and `cavern_walls.png`.
- Update `docs/guides/procedural-dungeon/procedural-dungeon.md` explaining how the wall rule system and Aseprite atlas grid work and how to add new wall themes/variants.

---

## Phase 6 — Future Rollout: Remaining Cavern Themes & Other Zones

Once the `WARM_DIRT` pilot is verified, expanding to the rest of the game requires **zero code changes**:
1. **Remaining Cavern Themes (`cavern_walls.aseprite` + `cavern.json`):**
   - Paint `DAMP_MINE` (dark dirt + wooden mine support beams/posts), `DEEP_SLATE` (sharp dark slate strata), and `ANCIENT_STONE` (carved dungeon blocks + moss/cracks) using the exact same `8×6` tile grid layout.
   - Add their `walls` blocks to `data/zones/cavern.json`.
2. **Zone 2 (`Venom Thicket`) & Zone 3 (`Hell`):**
   - Create `venom_thicket.json` / `hell.json` with their own Aseprite-generated wall sheets following the same `ZoneConfig` + `WallSolver` contract.
