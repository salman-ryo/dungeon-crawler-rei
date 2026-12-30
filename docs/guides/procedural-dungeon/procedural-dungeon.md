# Procedural Dungeon System Guide (Zones, Floors & Rooms)

This guide explains how the procedural dungeon system works, how **Zones → Floors → Rooms** are generated lazily on entry, and how to customize floor/room counts or add new zones.

---

## 1. How the Hierarchy Works

```text
Zone (e.g. Cavern, Venom Thicket, Hell)
├── Floor 1 (generated only when you enter the Zone)
│   ├── Room A (Entrance + ReturnToTownPortal)
│   ├── Room B..E+ (Combat rooms with encounters)
│   └── Final Room (FLOOR_EXIT + NextFloorPortal -> "Enter Floor 2")
├── Floor 2 (generated lazily only when you enter NextFloorPortal)
│   └── ...
└── Final Floor (Floor 2..4, randomly chosen per zone run)
    ├── Room A..E+
    └── Final Room (BOSS arena -> Boss fight -> NextZonePortal)
```

### Why Lazy Generation?
- **Zones** (`Cavern`, `Venom Thicket`, `Hell`) are **never** all generated at startup or in town. A zone's run seed and floor count (`2–4`) are only rolled when `DungeonManager.start_zone(zone)` is called upon entering that zone.
- **Floors** are **never** all generated at once either. Entering a zone generates **only Floor 1**. Entering `NextFloorPortal` at the end of Floor 1 calls `DungeonManager.advance_to_next_floor()`, which derives a floor-specific seed and generates **Floor 2** on demand—each floor with its own random room count (`5` up to `max_subzones`).

---

## 2. Key Scripts & Resources

- **`resources/dungeon/zone_biome_data.gd` (`ZoneBiomeData`)**
  - `min_floors` / `max_floors` (`2..4`): Controls how many floors a zone can have.
  - `min_subzones` / `max_subzones` (`5..12`, default `5..9`): Controls how many rooms each floor can have.
  - `next_zone`: Optional `ZoneBiomeData` unlocked and linked after defeating the final floor's boss.
- **`resources/dungeon/subzone_node_data.gd` (`SubzoneNodeData`)**
  - Represents one room on the current floor (`grid_pos`, `label` `A..L`, `room_type`, `room_shape`, `connections`, `room_seed`).
  - `RoomType.FLOOR_EXIT` is used on the farthest room of non-final floors (`current_floor < total_floors`).
  - `RoomType.BOSS` is used on the farthest room of the final floor (`current_floor == total_floors`).
- **`systems/dungeon/dungeon_generator.gd` (`DungeonGenerator`)**
  - `derive_floor_seed(run_seed, floor_number)` creates a unique deterministic seed per floor.
  - `generate_floor_graph(zone, floor_seed, floor_number, total_floors)` builds a connected 2D grid of `5+` rooms, labels them `A..L` in BFS order, and marks the farthest room as `FLOOR_EXIT` or `BOSS`.
- **`systems/dungeon/dungeon_manager.gd` (`DungeonManager` autoload)**
  - Tracks `active_zone`, `current_floor`, `total_floors`, `subzone_graph`, and `current_grid_pos`.
  - `start_zone(zone)` rolls `total_floors` (`2..4`) and generates Floor 1.
  - `advance_to_next_floor()` increments `current_floor`, generates the next floor's graph, and emits `subzone_transition_requested`.
- **`scripts/arena/procedural_subzone_room.gd` & `scripts/arena/procedural_dungeon.gd`**
  - `ProceduralSubzoneRoom` carves the room shape, spawns directional doors, encounters, and portals (`ReturnToTownPortal`, `NextFloorPortal`, or `NextZonePortal`).
  - `ProceduralDungeon` handles room/floor fade transitions and delegates `NextFloorPortal` to `DungeonManager.advance_to_next_floor()`.
- **`ui/dungeon_minimap.gd` (`DungeonMinimap`)**
  - Shows `<Zone> F<current> - <Room>` in the header (without spoiling total floor count).
  - Unexplored adjacent rooms have a **gray outline**; explored (visited) rooms have a **white outline**; connecting corridors use matching silver/gray lines.
  - The **current room** keeps its gold fill and cream border and displays the **blue indicator dot** only on rooms without a door or boss icon.
  - Special rooms render 8×8 pixel-art icons from `assets/art/ui/`: `mini_entrance_door.png` (wooden stone-framed door) for `ENTRANCE`, `mini_exit_door.png` (glowing violet arched portal) for `FLOOR_EXIT`, and `mini_boss_crown.png` for `BOSS`.

---

## 3. Tuning & Customization

- **Change floor count per zone:** Open any `.tres` under `data/zones/` (e.g., `data/zones/zone_3_hell.tres`) in the Godot Inspector and adjust `min_floors` / `max_floors` (`2..4`).
- **Change room count per floor:** Adjust `min_subzones` (`>= 5`) and `max_subzones` (up to `12`) in the zone `.tres` resource.
- **Customize a zone's central theme & floor config:** Place zone-specific art under `assets/art/zones/<zone_id>/`, add the textures to `assets/tilesets/dungeon/dungeon_tile_set.tres` (without physics collision for walkable floors), create a central zone JSON config (like `data/zones/cavern.json`) defining `layers`, `theme_progression`, and `themes` (each holding `floor`, `decals`, `walls`, `water`, and `props` sub-configs), and assign it to `zone_config_path` on the zone `.tres`. `ZoneConfig` + `DungeonGenerator` assign each room's `theme_id` per floor, and `FloorSolver` paints `FloorLayer` (`z_index = -10`), with a separate `FloorDecals` `TileMapLayer` (`z_index = -9`) above it for future overlays.
- **Create a new zone:** Create a new `ZoneBiomeData` `.tres` in `data/zones/`, configure its `biome_tags`, `encounter_groups`, `boss_scene`, and `ambient_modulate`, and link it via `next_zone` on the previous zone (or add it to `Village/Portals/DungeonPortal.procedural_zones`).


## Adding Handcrafted Special Rooms to Any Zone

You can attach any number of custom `.tscn` special rooms to a zone so they appear randomly on a floor (once per run, hidden as a normal room on the minimap until discovered):

1. **Create your room scene** (e.g. `res://world/dungeon/special_rooms/my_room.tscn`):
   - Attach `res://world/dungeon/special_room_base.gd` (or a script that extends it).
   - Add a `SpawnPoints` (`Node2D`) with `Default`, `FromNorth`, `FromSouth`, `FromEast`, and `FromWest` `Marker2D` children.
   - Optionally add a `DoorAnchors` (`Node2D`) with `NORTH`, `SOUTH`, `EAST`, and `WEST` `Marker2D` children (or pre-placed `Doors/Door_NORTH`, etc.) — `SpecialRoomBase` automatically enables only the doors that match the floor graph and hides the rest.
   - Paint your custom `FloorLayer`, `WallLayer`, props, chests, shrines, or NPCs right in the scene.
   - If you also add a `DoorVisuals` (`Node2D`) with `NORTH`/`SOUTH`/`EAST`/`WEST` children, unused doorway visuals are hidden automatically.
2. **Create a `SpecialRoomData` resource** (e.g. `res://data/dungeon/special_rooms/my_room.tres`):
   - Set `room_id`, `display_name`, and `room_scene`.
   - Tune `once_per_run`, `spawn_chance` (`0.0`–`1.0`), `min_floor`/`max_floor` (`0` = no upper cap), and `peaceful` (`true` = no random enemies).
3. **Assign it to a zone** (e.g. `res://data/zones/zone_1_cavern.tres`):
   - Add your `.tres` to the **Special Rooms → Special Rooms** array.
   - Set **Max Special Rooms Per Run** (defaults to `1`).

### Dummy Test Room (Zone 1)
- Scene: `world/dungeon/special_rooms/zone_1_test_room.tscn` (+ `zone_1_test_room.gd`)
- Resource: `data/dungeon/special_rooms/zone_1_test_room.tres` (assigned to `data/zones/zone_1_cavern.tres`, `spawn_chance = 1.0`)
- NPC Dialogue: `data/dialogue/wandering_tester/wandering_tester_dialogue.tres`

---

## 4. Central Zone JSON Config Rules (Simple Guide)

Every zone can point to one central JSON file (like `data/zones/cavern.json`) via `zone_config_path` on its `.tres` resource. Include `"$schema": "./zone_config.schema.json"` at the top of any new zone JSON to get IDE autocomplete, hover documentation, and enum validation (e.g. `"mode": "spread" | "cycle"`, `"role"`, `"axis"`). Instead of duplicating theme names across separate floor, wall, decal, water, and prop files, one file defines:
1. **`layers`** — Per-layer `TileSet` source IDs, tile sizes, and excluded coordinates.
2. **`theme_progression`** — How themes transition across floors and rooms (`floor_orders`, `repeat_floor_orders`, `special_rooms`, `portal_pad`, and `depth_rules`).
3. **`themes`** — Each named theme (`WARM_DIRT`, `DAMP_MINE`, `DEEP_SLATE`, `ANCIENT_STONE`, etc.) bundles its own `floor`, `decals`, `walls`, `water`, and `props` rules under one roof.

### Top-Level & `layers` Settings
- **`zone_id`**: Name of the zone (e.g. `"cavern"`).
- **`tileset_path`**: Optional path to a custom `.tres` `TileSet` (leave `""` to keep the zone's default `TileSet`).
- **`layers.<layer_name>`** (`"floor"`, `"decals"`, `"walls"`, `"water"`):
  - **`source_id`**: Which atlas source inside the `TileSet` belongs to that layer (e.g. `2` for `cavern_floors.png` on `floor`, `1` for `walls`).
  - **`tile_size_cells`**: How many `16×16` grid cells one art tile covers (e.g. `[2, 2]` for `32×32` floor tiles).
  - **`excluded_coords`**: List of `[col, row]` tiles to **never** pick during random generation (e.g. `[[3, 2]]` for overly noisy gravel).

### `theme_progression` (How Themes Transition Across Floors & Rooms)
- **`default_theme`**: Fallback theme name if no progression or depth rule matches (e.g. `"DEEP_SLATE"`).
- **`special_rooms`**: Optional per-room-type overrides (`"entrance"`, `"portal"`, `"treasure"`, `"boss"`). Leave an entry as `""` (or omit it) so that room follows the floor's normal `floor_orders` progression; set a theme name (e.g. `"ANCIENT_STONE"`) to force that room to always use that theme. Handcrafted `SPECIAL` rooms keep their own custom scene visuals untouched.
- **`portal_pad`**: When `"enabled": true`, paints a clean square pad of `"theme"` tiles around the portal (`"radius": 1` = a `3×3` pad of `32×32` tiles).
- **`floor_orders`**: An ordered list of floor transition plans—entry `0` is for Floor 1, entry `1` is for Floor 2, and so on. Each entry has:
  - **`mode`**:
    - `"spread"` *(default)*: Splits the floor's progression rooms (ordered by graph distance from the entrance) into consecutive weighted bands so the floor smoothly transitions from early themes to late themes (e.g., on 10 rooms with weights `3, 3, 4`: first 3 rooms get theme 1, next 3 get theme 2, last 4 get theme 3).
    - `"cycle"`: Cycles through the sequence room-by-room (`A → B → C → A → B → C...`).
  - **`sequence`**: Ordered array of `{ "theme": "<NAME>", "weight": <number> }` entries.
- **`repeat_floor_orders`**:
  - `true`: If a run rolls more floors than entries in `floor_orders` (e.g., 4 floors with 2 `floor_orders`), the orders repeat cyclically (`1, 2, 1, 2`).
  - `false` *(default)*: Any floor past the end of `floor_orders` falls back to `depth_rules` / `default_theme`.
- **`depth_rules`**: Random fallback pools by floor number (`min_depth` to `max_depth`) used whenever no `floor_orders` entry applies.

### Floor Tile Rules (Inside `themes.<NAME>.floor.tiles`)
- **`id` & `coords`**: A readable name for the tile and its `[col, row]` position in the `32×32` sprite sheet. Each theme's `floor` section must also set `"base_tile_id"` to its safest fallback tile.
- **`weight`**: How often the tile is picked compared to other valid tiles in the same theme (supports decimals, e.g. `70` = common base, `10` = variation, `0.2` = very rare tile).
- **`sockets` (`N`, `E`, `S`, `W`)**: Edge labels for North, East, South, and West. Two touching tiles are only placed next to each other if their touching edges have the **same** socket name (e.g. `"slate"` connects to `"slate"`, while `"dirt_path"` only connects North/South to another `"dirt_path"`).

### Wall Tiles, Corner Transitions & Multi-Tile Cave Structures (`themes.<NAME>.walls`)
- **Per-Layer `32×32` Wall TileSets:** `layers.walls.tileset_path` can point to a dedicated `32×32` `TileSet` (such as `assets/tilesets/dungeon/cavern_walls_32x32_tile_set.tres`). `WallSolver` automatically scales `WallLayer` by `16.0 / tile_size` (`0.5×` for `32×32`) so full-resolution wall tiles align 1:1 with the `16×16` room grid and collision/nav grid.
- **Perimeter, Doorways & Corner Roles:** Uses `inner_nw`/`inner_ne` (`[4,4]`/`[0,4]`) and `west_overhang_corner`/`east_overhang_corner` (`[2,2]`/`[0,2]`) for curved protruding corners and north door jambs, `outer_nw_face`/`outer_ne_face` (`[0,9]/[2,9]` and `[1,9]/[3,9]`) paired with `[11,8]`/`[11,9]` caps for true cliff-to-ceiling concave corners, and `outer_sw`/`outer_se` (`[4,0]`/`[3,0]`) for bottom inner corners. `_find_door_anchor()` keeps doorways buffered from room corners, `FloorLayer` paints beneath doorway exit lanes (`_collect_door_lane_void_cells()`), and `WallSolver` lines the outer edges of doorway lanes (`lane_border_roles`) so corridors extend smoothly to room edges.
- **Large Cave Mesas & `1:1` Y-Sorted Landmarks:** `ProceduralSubzoneRoom._place_interior_obstacles()` carves 1–2 stepped organic cave rock hills (`6–10`×`5–6` cells, every column `>= 4` cells tall) on `WallLayer` using `WallSolver`'s decoupled **Lower/Upper Cliff Extrusion + 8-Neighbor Plateau Autotile** solver, while `_spawn_center_landmarks()` enforces `landmark_limits` (`>= 96 px` tall, `>= 3,072 px²`) and size-aware separation (`5–6` cells between major features/mesas) to place sculpted `1:1` native-scale landmarks (`64×96` Crystal Spires, Rock Monoliths, & Stepped Buttresses; `96×96` Recessed Shrines) inside `$Props` (`y_sort_enabled = true`) with ground-contact shadows, `1 px` outline softening, and base-footprint collision.
- **`allow_adjacent_same`**:
  - `true`: This tile **can** touch another copy of itself (good for plain base floors and subtle variations).
  - `false`: Never place two of this exact tile side-by-side (great for puddles, big cracks, or rubble so they don't form weird clumps).
- **`wall_adjacent_only`**:
  - `true`: Only place this tile **right next to a wall** (great for rubble or wall-skirt debris).
- **`forbid_wall_adjacent`**:
  - `true`: **Never** place this tile next to a wall (keeps puddles and paths away from wall edges so they don't look clipped).

### Cheat Sheet: Which Tile Type Needs Which Config?

| Tile Type | Example | `role` | `weight` | `allow_adjacent_same` | `wall_adjacent_only` | `forbid_wall_adjacent` |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Plain Base Floor** | Quiet bedrock / plain dirt | `"base"` | `70–85` | `true` | `false` | `false` |
| **Subtle Variation** | Light cracks / small pebbles | `"variation"` | `10–25` | `true` | `false` | `false` |
| **Eye-Catching Accent** | Puddle / large crack | `"accent"` | `5–10` | `false` | `false` | `true` (for puddles) |
| **Wall-Skirt / Debris** | Rubble along cave edges | `"wall_skirt"` | `15–20` | `false` | `true` | `false` |
| **Directional Path** | Vertical mine track / path | `"path"` | `100` | `true` | `false` | `true` |

> [!TIP]
> **Directional Paths (`path_rules`):** Tiles with `"role": "path"` are skipped during normal random fills and only placed when a theme enables `"path_rules"` (e.g. `"axis": "vertical"`, `"chance": 0.65`, `"min_room_span": 5`), drawing a clean straight path through the middle of large-enough rooms.

> [!NOTE]
> **Future Layer Readiness:** Each theme already includes empty `"decals"`, `"water"`, and `"props"` sections alongside `"layers"`. When you add decals, water/ponds, or props later, they can read from the same `ZoneConfig` and `subzone.theme_id` without duplicating theme names or progression logic.

---

## 5. Wall Tile Rules (`themes.<NAME>.walls` & `WallSolver`)

Unlike floors, walls depend on **room topology** (which sides touch walkable `FLOOR` vs. empty `VOID`, doorway openings, or interior pillars) and use a **2.5D perspective** where south-facing north walls are **2 tiles tall (`16×32`)**:
- **Top Cap Row (`north_cap`)** sits 1 cell above the wall in the empty `VOID` row (`y - 1`), so walkable floor space never shrinks.
- **Front Face Row (`north_face`)** sits directly above the floor (`y`) with full `16×16` physics collision (`physics_layer_0`).
- **Open Doorways:** `N/S/E/W` 2-tile doorways stay completely open so rooms visibly connect, while the cells directly beside the gap automatically receive clean `door_jamb_*` end-caps.
- **Interior Pillars:** Any `2×2`–`4×3` obstacle island surrounded by `FLOOR` is automatically classified into `pillar_nw_cap`/`n_cap`/`ne_cap`, optional `pillar_w_mid`/`e_mid`, and `pillar_sw_face`/`s_face`/`se_face` rows.

### Wall Tile Properties
- **`layers.walls.fallback_theme`**: If a room's theme still has `"walls": {}` (for example `DEEP_SLATE` during the `WARM_DIRT` pilot), `ZoneConfig.get_effective_walls_theme()` automatically falls back to this theme so every room stays cohesive.
- **`north_wall_height`**: Defaults to `2` (cap + face).
- **`role`**: Structural topology role assigned by `WallSolver` (e.g. `north_cap`, `north_face`, `south_lip`, `west_edge`, `east_edge`, `outer_nw_cap`/`face`, `inner_nw..se`, `door_jamb_*`, `pillar_*`, `solid_fill`, `void_fill` for carved-bedrock exterior backfill).
- **`weight`**, **`allow_adjacent_same`**, **`min_spacing`**, **`forbid_door_adjacent`**: Control variant frequency and prevent rare accents (cracks, boulders, hanging roots) from clumping or touching doorway jambs.
- **`pair_with`**: Set on a `north_face` variant (such as `"warm_north_face_roots"` → `"pair_with": "warm_north_cap_roots"`) to lock the matching cap tile directly above it across the full `16×32` cliff face. (Give paired-only cap tiles `"weight": 0` so they only appear with their matching face.)

### Adding More Wall Themes
To paint `DAMP_MINE`, `DEEP_SLATE`, or `ANCIENT_STONE` later, reuse the same `8×6` (`16×16` cell) tile layout from `assets/art/zones/cavern/cavern_walls.png` and add a matching `walls` block under that theme in `data/zones/cavern.json`—no GDScript changes needed.

---

## 6. Procedural Pond Rules (`WaterLayer` & `WaterSolver`)

Ponds are painted on a dedicated `WaterLayer` (`TileMapLayer`, `z_index = -8`, above `FloorLayer` and below `Props`/`Entities`) so future water interactions (such as fishing via `WaterFishHelper`) work naturally:
- **Strict Per-Theme Opt-In:** Unlike walls, `water` has **no fallback**. Any theme with `"water": {}` (such as `DEEP_SLATE`) will **never** spawn ponds.
- **Key Settings (`themes.<NAME>.water`):**
  - `enabled` (`true`/`false`), `room_chance` (`0.0`–`1.0`, currently `0.85` on `WARM_DIRT` for testing—lower to ~`0.06`–`0.10` for rare ponds), `min_cells` / `max_cells`, `wall_margin`, and `allowed_room_types`.
  - `tiles`: 47-tile 8-neighbor canonical `blob_mask` entries (`N=1, NE=2, E=4, SE=8, S=16, SW=32, W=64, NW=128`, plus weighted `blob_mask: 255` center water variants in `assets/art/zones/cavern/cavern_water.png`) or legacy 4-bit `mask` entries.

---

## 7. Multi-Layer Props Rules (`themes.<NAME>.props`, `PropSolver` & `DungeonProp`)

Props live as reusable `DungeonProp` scene instances (`world/props/dungeon_prop.tscn`) under `$Props` (`y_sort_enabled = true`) and are placed per layer across **floor**, **wall faces**, **water**, and **water shorelines**:
- **Strict Per-Theme Opt-In:** Like `water`, `props` has **no fallback**. Themes with `"props": {}` (such as `DEEP_SLATE`, `DAMP_MINE`, `ANCIENT_STONE`) spawn `0` props.
- **Placement Layers (`placement`):**
  - `"floor"` — Walkable open floor tiles (avoids doors, portals, ponds, and narrow 1-tile corridors when `collides: true`). Colliding props (`clay_pot`, `wooden_crate`, `stalagmite`) enable a small foot `StaticBody2D` collider on Layer 1 (`World`) and mark their cell protected before enemy spawning.
  - `"wall_face"` — South-facing `north_face` wall tiles away from doorway jambs (`wall_torch`, `wall_vines`), detached from Y-sort with `z_index = -3` so they render cleanly in front of `WallLayer` (`-4`) and behind `Player`/`Entities` (`0`).
  - `"water"` — Pond interior/surface tiles (`water_lily`, `water_rock`), only spawned when a room actually generates a pond (`z_index = -7`, right above `WaterLayer` at `-8`).
  - `"water_shore"` — Walkable floor tiles orthogonally bordering a pond (`pond_reeds`), Y-sorted alongside the player.
- **Tuning & Adding New Props:**
  - Adjust per-layer count ranges (`counts.floor`, `counts.wall_face`, `counts.water`, `counts.water_shore`) and per-item `weight`, `min_spacing`, `cluster_chance`, `wall_adjacent_only`, `forbid_wall_adjacent`, `collides`, `collision_size`, `sprite_offset`, and `region` (`[x, y, w, h]`) in `data/zones/cavern.json`.
  - Swap `assets/art/zones/cavern/cavern_props.png` (`80×48`, `5×2` slots of `16×24` px) or add per-theme prop sheets under other themes at any time.
- **Destructible Props (`clay_pot`, `wooden_crate`):**
  - Any prop item with `"destructible": true` and `"max_hp"` > `0` joins the `"destructible_props"` group and can be smashed by player melee attacks, Axe slams, AoE skills, dashes, and projectiles, playing hit flash/SFX (`pot_break`, `crate_break`), bursting debris particles, and dropping gold coins or `LootManager` items (`loot_table_id`).

---

## 8. Tactical Room Layout Archetypes & Per-Theme Wall Overrides

Instead of scattering tiny isolated rocks in open rooms, `ProceduralSubzoneRoom` shapes `COMBAT` and `FLOOR_EXIT` chambers around deliberate **chokepoints (`>= 3–4` tiles / `48–64 px` wide)** and **kiting lanes**:

1. **`wall_peninsulas`** — Carves `1–2` bedrock spurs inward from the room's outer walls before `WallSolver` paints them, creating alcoves and flank routes (`RECTANGLE` and `L_SHAPE` rooms).
2. **`twin_mesa_chokepoint`** — Places two large rock mesas (`>= 6×4` tiles each) pinching the middle into a clear battle funnel.
3. **`central_bastion`** — Anchors one wide rock ridge near the center (for `COMBAT` rooms only, keeping `FLOOR_EXIT` portals clear) with loop lanes around it and corner landmarks.
4. **`pillar_gauntlet`** — Places a symmetric colonnade of tall `1:1` cave pillars framing a central gauntlet lane.
5. **`water_split_crossing`** — Places a large rock mesa opposite a `WaterSolver`-anchored pond (`preferred_pond_center`) so fights pivot across the dry crossing in water-enabled themes.

### Customizing Layouts & Walls Per Zone or Theme
- **Default Shared Walls:** All themes in a zone automatically inherit `layers.walls` + `themes.<fallback_theme>.walls` (including `layout_rules`), so every theme works out of the box with zero duplication.
- **Per-Theme Override (Full or Partial):** To give a theme like `DEEP_SLATE` its own wall art or custom combat pacing in `data/zones/<zone>.json`, add a `"walls"` object inside `"themes.DEEP_SLATE"`. You can override `"tileset_path"` / `"source_id"`, `"landmarks"`, or `"layout_rules"` (archetype weights, `chokepoint_tiles`, peninsula sizing) **with or without** repeating the full tile catalog—`ZoneConfig` merges partial overrides cleanly onto the zone fallback!
- **Spawn Safety:** When center geometry occupies `(width/2, height/2)` in a `COMBAT` room, `_ensure_default_spawn_clear()` automatically moves `SpawnPoints/Default` to the nearest open reachable floor tile.
