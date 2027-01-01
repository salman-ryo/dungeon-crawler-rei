extends Node2D
class_name ProceduralSubzoneRoom
## Smart multi-shape, multi-size procedural subzone room builder.
## Generates perimeter walls, varied room shapes, interior obstacles, props,
## directional doors, portals, and guarantees walkability via BFS.

const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const SubzoneNodeDataScript = preload("res://world/dungeon/subzone_node_data.gd")
const ZoneConfigScript = preload("res://world/dungeon/zone_config.gd")
const FloorSolverScript = preload("res://world/dungeon/floor_solver.gd")
const WallSolverScript = preload("res://world/dungeon/wall_solver.gd")
const WaterSolverScript = preload("res://world/dungeon/water_solver.gd")
const PropSolverScript = preload("res://world/dungeon/prop_solver.gd")
const WaterFishHelperScript = preload("res://world/props/water_fish_helper.gd")
const LANDMARK_SHADER_PATH := "res://assets/shaders/landmark_outline_soften.gdshader"
const RIPPLE_SHEET_PATH := "res://assets/art/props/fishing_spot/fishing_ripple_sheet.png"
const DirectionalDoorScript = preload("res://world/props/directional_door.gd")
const ZonePortalScript = preload("res://world/props/zone_portal.gd")
const BossSealBarrierScript = preload("res://world/props/boss_seal_barrier.gd")
const PortalSwirlScript = preload("res://components/portal_swirl.gd")
const PortalTexture = preload("res://assets/art/village/others/dungeon_portal-export.png")
const PortalGlowTexture = preload("res://assets/art/village/props/glow_portal.png")
const PlayerScript = preload("res://entities/player/player.gd")
const EncounterGroupDataScript = preload("res://world/props/encounter_group_data.gd")
const EncounterSlotScript = preload("res://world/props/encounter_slot.gd")
const EnemyVariantDataScript = preload("res://entities/enemies/enemy_variant_data.gd")
const EnemyVariantApplierScript = preload("res://entities/enemies/enemy_variant_applier.gd")
const RoomNavGridScript = preload("res://world/dungeon/room_nav_grid.gd")
const FallbackBossScene = preload("res://entities/enemies/legacy/orc.tscn")
const ENCOUNTERS_DIR := "res://data/encounters/"

const TILE_SIZE: int = 16
const MIN_LANDMARK_HEIGHT_PX: int = 96
const MIN_LANDMARK_AREA_PX: int = 3072
const MIN_MESA_WIDTH_CELLS: int = 6
const MIN_MESA_HEIGHT_CELLS: int = 4
const MIN_MESA_CELLS: int = 22
const DEFAULT_FLOOR_SOURCE_ID: int = 1
const DEFAULT_WALL_SOURCE_ID: int = 1
const DEFAULT_FLOOR_COORDS: Array[Vector2i] = [
	Vector2i(1, 1),
	Vector2i(2, 1),
	Vector2i(3, 1),
	Vector2i(1, 2),
	Vector2i(2, 2),
	Vector2i(3, 2),
]
const DEFAULT_WALL_COORDS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(2, 0),
	Vector2i(3, 0),
]

enum Cell {
	VOID = 0,
	FLOOR = 1,
	WALL = 2,
}

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var floor_decals_layer: TileMapLayer = $FloorDecals
@onready var water_layer: TileMapLayer = $WaterLayer
@onready var wall_layer: TileMapLayer = $WallLayer
@onready var floor_decor_layer: TileMapLayer = $FloorDecorNI
@onready var props_container: Node2D = $Props
@onready var doors_container: Node2D = $Doors
@onready var barriers_container: Node2D = $DoorBarriers
@onready var portals_container: Node2D = $Portals
@onready var spawn_points_container: Node2D = $SpawnPoints
@onready var entities_container: Node2D = $Entities
@onready var ambient_modulate_node: CanvasModulate = $AmbientModulate

var _zone: ZoneBiomeDataScript = null
var _subzone: SubzoneNodeDataScript = null
var _grid: Array = [] # Array of PackedInt32Array [y][x]
var _width: int = 56
var _height: int = 36
var _door_cells: Dictionary = {} # StringName -> Vector2i
var _door_openings: Array[Dictionary] = [] # Array of { "dir": String, "cells": Array[Vector2i] }
var _protected_cells: Dictionary = {} # Vector2i -> true
var _floor_cells_list: Array[Vector2i] = []
var _last_wall_cells: Dictionary = {} # Vector2i -> true
var _last_floor_cells_set: Dictionary = {} # Vector2i -> true
var _last_pond_cells: Array[Vector2i] = []
var _landmark_blocked_cells: Dictionary = {} # Vector2i -> true
var _center_feature_rects: Array[Dictionary] = [] # { "rect": Rect2i, "tier": String }
var _layout_archetype: String = ""
var _layout_rules: Dictionary = {}
var _preferred_pond_center: Vector2i = Vector2i(-1, -1)
var _force_water_chokepoint: bool = false
var _landmark_material: ShaderMaterial = null
var _nav_grid: RoomNavGridScript = null
var _active_boss_controller: RefCounted = null


func configure(zone: ZoneBiomeDataScript, subzone: SubzoneNodeDataScript) -> void:
	_zone = zone
	_subzone = subzone


func _ready() -> void:
	if _subzone == null:
		return
	_build_room()


func get_walkable_floor_cells() -> Array[Vector2i]:
	return _floor_cells_list


func is_cell_protected(cell: Vector2i) -> bool:
	return _protected_cells.has(cell)


func get_room_pixel_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(_width * TILE_SIZE, _height * TILE_SIZE))


func get_nav_grid() -> RoomNavGridScript:
	return _nav_grid


func _build_room() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _subzone.room_seed

	_width = maxi(36, _subzone.room_tile_size.x)
	_height = maxi(24, _subzone.room_tile_size.y)

	_init_grid(_width, _height)
	_carve_shape(_subzone.room_shape, rng)
	_resolve_layout_rules(rng)
	_layout_archetype = _select_layout_archetype(rng)
	if _layout_archetype == "wall_peninsulas":
		_carve_wall_peninsulas(rng)
	_build_outer_walls()
	_setup_doors_and_spawns()
	_place_interior_obstacles(rng)
	_ensure_walkability_bfs()
	_collect_floor_cells()
	_paint_tilemaps(rng)
	_spawn_center_landmarks(rng)
	_ensure_default_spawn_clear()
	_spawn_props(rng)
	_setup_portals()
	_build_nav_grid()
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.BOSS:
		_setup_boss_arena()
	else:
		_populate_subzone_enemies(rng)

	if is_instance_valid(ambient_modulate_node) and _zone != null:
		ambient_modulate_node.color = _zone.ambient_modulate


func _init_grid(w: int, h: int) -> void:
	_grid.clear()
	_door_cells.clear()
	_door_openings.clear()
	_protected_cells.clear()
	_landmark_blocked_cells.clear()
	_center_feature_rects.clear()
	_layout_archetype = ""
	_layout_rules.clear()
	_preferred_pond_center = Vector2i(-1, -1)
	_force_water_chokepoint = false
	for y in range(h):
		var row := PackedInt32Array()
		row.resize(w)
		row.fill(Cell.VOID)
		_grid.append(row)


func _set_cell(x: int, y: int, val: int) -> void:
	if x < 0 or x >= _width or y < 0 or y >= _height:
		return
	var row: PackedInt32Array = _grid[y]
	row[x] = val
	_grid[y] = row


func _get_cell(x: int, y: int) -> int:
	if x < 0 or x >= _width or y < 0 or y >= _height:
		return Cell.VOID
	return (_grid[y] as PackedInt32Array)[x]


func _carve_rect(x0: int, y0: int, x1: int, y1: int) -> void:
	var min_x: int = clampi(x0, 2, _width - 3)
	var max_x: int = clampi(x1, 2, _width - 3)
	var min_y: int = clampi(y0, 2, _height - 3)
	var max_y: int = clampi(y1, 2, _height - 3)
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			_set_cell(x, y, Cell.FLOOR)


func _carve_shape(shape: SubzoneNodeDataScript.RoomShape, rng: RandomNumberGenerator) -> void:
	match shape:
		SubzoneNodeDataScript.RoomShape.L_SHAPE:
			var flip_x: bool = rng.randf() < 0.5
			var flip_y: bool = rng.randf() < 0.5
			var mid_x: int = int(_width * 0.56)
			var mid_y: int = int(_height * 0.56)
			if not flip_x and not flip_y:
				_carve_rect(2, 2, mid_x, _height - 3)
				_carve_rect(2, mid_y, _width - 3, _height - 3)
			elif flip_x and not flip_y:
				_carve_rect(_width - 1 - mid_x, 2, _width - 3, _height - 3)
				_carve_rect(2, mid_y, _width - 3, _height - 3)
			elif not flip_x and flip_y:
				_carve_rect(2, 2, mid_x, _height - 3)
				_carve_rect(2, 2, _width - 3, _height - 1 - mid_y)
			else:
				_carve_rect(_width - 1 - mid_x, 2, _width - 3, _height - 3)
				_carve_rect(2, 2, _width - 3, _height - 1 - mid_y)

		SubzoneNodeDataScript.RoomShape.CROSS_WING:
			var hx0: int = int(_width * 0.22)
			var hx1: int = int(_width * 0.78)
			var hy0: int = int(_height * 0.22)
			var hy1: int = int(_height * 0.78)
			_carve_rect(hx0, 2, hx1, _height - 3)
			_carve_rect(2, hy0, _width - 3, hy1)

		SubzoneNodeDataScript.RoomShape.ALCOVE_HALL:
			_carve_rect(4, 4, _width - 5, _height - 5)
			var mid_x: int = _width / 2
			var mid_y: int = _height / 2
			_carve_rect(mid_x - 7, 2, mid_x + 7, 6)
			_carve_rect(mid_x - 7, _height - 7, mid_x + 7, _height - 3)
			_carve_rect(2, mid_y - 5, 6, mid_y + 5)
			_carve_rect(_width - 7, mid_y - 5, _width - 3, mid_y + 5)

		SubzoneNodeDataScript.RoomShape.BOSS_ARENA:
			_carve_rect(2, 2, _width - 3, _height - 3)
			# Bevel the 4 corners for a grand octagonal boss chamber feel.
			var bevel: int = 4
			for by in range(bevel):
				for bx in range(bevel - by):
					_set_cell(2 + bx, 2 + by, Cell.VOID)
					_set_cell(_width - 3 - bx, 2 + by, Cell.VOID)
					_set_cell(2 + bx, _height - 3 - by, Cell.VOID)
					_set_cell(_width - 3 - bx, _height - 3 - by, Cell.VOID)

		_: # RECTANGLE
			_carve_rect(2, 2, _width - 3, _height - 3)


func _build_outer_walls() -> void:
	var wall_cells: Array[Vector2i] = []
	for y in range(_height):
		for x in range(_width):
			if _get_cell(x, y) != Cell.VOID:
				continue
			var touches_floor: bool = false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					if _get_cell(x + dx, y + dy) == Cell.FLOOR:
						touches_floor = true
						break
				if touches_floor:
					break
			if touches_floor:
				wall_cells.append(Vector2i(x, y))

	for cell in wall_cells:
		_set_cell(cell.x, cell.y, Cell.WALL)


func _setup_doors_and_spawns() -> void:
	var center_cell: Vector2i = _find_nearest_floor_cell(Vector2i(_width / 2, _height / 2))
	var default_spawn_pos: Vector2 = _cell_to_world_center(center_cell)
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.ENTRANCE:
		var offset_cell: Vector2i = center_cell + Vector2i(0, 2)
		if _get_cell(offset_cell.x, offset_cell.y) == Cell.FLOOR:
			default_spawn_pos = _cell_to_world_center(offset_cell)
	_create_spawn_marker("Default", default_spawn_pos)
	# Reserve the 5-tile center plaza for portals/bosses; COMBAT rooms may build center bastions/chokepoints.
	if _subzone.room_type != SubzoneNodeDataScript.RoomType.COMBAT:
		_mark_protected_radius(center_cell, 5)

	for dir in _subzone.connections.keys():
		var dir_sn: StringName = StringName(dir)
		var door_pair: Dictionary = _find_door_anchor(dir_sn)
		if door_pair.is_empty():
			continue

		var threshold_cell: Vector2i = door_pair["threshold"]
		var inside_cell: Vector2i = door_pair["inside"]

		# Carve a 2-tile-wide opening through the wall.
		var threshold_pair: Array[Vector2i] = []
		if dir_sn == SubzoneNodeDataScript.DIR_NORTH or dir_sn == SubzoneNodeDataScript.DIR_SOUTH:
			_set_cell(threshold_cell.x, threshold_cell.y, Cell.FLOOR)
			_set_cell(threshold_cell.x + 1, threshold_cell.y, Cell.FLOOR)
			_set_cell(inside_cell.x, inside_cell.y, Cell.FLOOR)
			_set_cell(inside_cell.x + 1, inside_cell.y, Cell.FLOOR)
			threshold_pair = [threshold_cell, threshold_cell + Vector2i(1, 0)]
		else:
			_set_cell(threshold_cell.x, threshold_cell.y, Cell.FLOOR)
			_set_cell(threshold_cell.x, threshold_cell.y + 1, Cell.FLOOR)
			_set_cell(inside_cell.x, inside_cell.y, Cell.FLOOR)
			_set_cell(inside_cell.x, inside_cell.y + 1, Cell.FLOOR)
			threshold_pair = [threshold_cell, threshold_cell + Vector2i(0, 1)]

		_door_openings.append({"dir": String(dir_sn), "cells": threshold_pair})

		_door_cells[dir_sn] = inside_cell
		_mark_protected_radius(inside_cell, 5)

		var door_world: Vector2 = _cell_to_door_world(threshold_cell, dir_sn)
		var spawn_world: Vector2 = _cell_to_world_center(inside_cell)
		_create_spawn_marker(SubzoneNodeDataScript.dir_to_spawn_name(dir_sn), spawn_world)
		_spawn_directional_door(dir_sn, door_world)
		_spawn_door_barrier(dir_sn, door_world)


func _find_door_anchor(dir: StringName) -> Dictionary:
	var cx: int = _width / 2
	var cy: int = _height / 2

	match dir:
		SubzoneNodeDataScript.DIR_NORTH:
			for strict in [true, false]:
				for y in range(1, _height - 2):
					var best_x: int = -1
					var best_dist: int = 99999
					for x in range(3, _width - 4):
						if _get_cell(x, y) == Cell.WALL and _get_cell(x + 1, y) == Cell.WALL and _get_cell(x, y + 1) == Cell.FLOOR and _get_cell(x + 1, y + 1) == Cell.FLOOR:
							if strict and not (_get_cell(x - 1, y) == Cell.WALL and _get_cell(x - 1, y + 1) == Cell.FLOOR and _get_cell(x + 2, y) == Cell.WALL and _get_cell(x + 2, y + 1) == Cell.FLOOR):
								continue
							var d: int = absi(x - cx)
							if d < best_dist:
								best_dist = d
								best_x = x
					if best_x >= 0:
						return {"threshold": Vector2i(best_x, y), "inside": Vector2i(best_x, y + 2)}

		SubzoneNodeDataScript.DIR_SOUTH:
			for strict in [true, false]:
				for y in range(_height - 2, 1, -1):
					var best_x: int = -1
					var best_dist: int = 99999
					for x in range(3, _width - 4):
						if _get_cell(x, y) == Cell.WALL and _get_cell(x + 1, y) == Cell.WALL and _get_cell(x, y - 1) == Cell.FLOOR and _get_cell(x + 1, y - 1) == Cell.FLOOR:
							if strict and not (_get_cell(x - 1, y) == Cell.WALL and _get_cell(x - 1, y - 1) == Cell.FLOOR and _get_cell(x + 2, y) == Cell.WALL and _get_cell(x + 2, y - 1) == Cell.FLOOR):
								continue
							var d: int = absi(x - cx)
							if d < best_dist:
								best_dist = d
								best_x = x
					if best_x >= 0:
						return {"threshold": Vector2i(best_x, y), "inside": Vector2i(best_x, y - 2)}

		SubzoneNodeDataScript.DIR_WEST:
			for strict in [true, false]:
				for x in range(1, _width - 2):
					var best_y: int = -1
					var best_dist: int = 99999
					for y in range(3, _height - 4):
						if _get_cell(x, y) == Cell.WALL and _get_cell(x, y + 1) == Cell.WALL and _get_cell(x + 1, y) == Cell.FLOOR and _get_cell(x + 1, y + 1) == Cell.FLOOR:
							if strict and not (_get_cell(x, y - 1) == Cell.WALL and _get_cell(x + 1, y - 1) == Cell.FLOOR and _get_cell(x, y - 2) == Cell.WALL and _get_cell(x + 1, y - 2) == Cell.FLOOR and _get_cell(x, y + 2) == Cell.WALL and _get_cell(x + 1, y + 2) == Cell.FLOOR):
								continue
							var d: int = absi(y - cy)
							if d < best_dist:
								best_dist = d
								best_y = y
					if best_y >= 0:
						return {"threshold": Vector2i(x, best_y), "inside": Vector2i(x + 2, best_y)}

		SubzoneNodeDataScript.DIR_EAST:
			for strict in [true, false]:
				for x in range(_width - 2, 1, -1):
					var best_y: int = -1
					var best_dist: int = 99999
					for y in range(3, _height - 4):
						if _get_cell(x, y) == Cell.WALL and _get_cell(x, y + 1) == Cell.WALL and _get_cell(x - 1, y) == Cell.FLOOR and _get_cell(x - 1, y + 1) == Cell.FLOOR:
							if strict and not (_get_cell(x, y - 1) == Cell.WALL and _get_cell(x - 1, y - 1) == Cell.FLOOR and _get_cell(x, y - 2) == Cell.WALL and _get_cell(x - 1, y - 2) == Cell.FLOOR and _get_cell(x, y + 2) == Cell.WALL and _get_cell(x - 1, y + 2) == Cell.FLOOR):
								continue
							var d: int = absi(y - cy)
							if d < best_dist:
								best_dist = d
								best_y = y
					if best_y >= 0:
						return {"threshold": Vector2i(x, best_y), "inside": Vector2i(x - 2, best_y)}

	return {}


func _resolve_layout_rules(rng: RandomNumberGenerator) -> void:
	_layout_rules.clear()
	if _zone == null:
		return
	var zone_cfg: ZoneConfigScript = _zone.get_zone_config()
	if zone_cfg == null:
		return
	var theme_name: String = _subzone.theme_id if _subzone != null else ""
	if theme_name.is_empty():
		theme_name = zone_cfg.resolve_fallback_theme(_get_room_type_key(), maxi(1, DungeonManager.current_floor), rng)
	_layout_rules = zone_cfg.get_effective_wall_layout_rules(theme_name)


func _is_theme_water_enabled(rng: RandomNumberGenerator) -> bool:
	if _zone == null:
		return false
	var zone_cfg: ZoneConfigScript = _zone.get_zone_config()
	if zone_cfg == null:
		return false
	var theme_name: String = _subzone.theme_id if _subzone != null else ""
	if theme_name.is_empty():
		theme_name = zone_cfg.resolve_fallback_theme(_get_room_type_key(), maxi(1, DungeonManager.current_floor), rng)
	var water_theme: Dictionary = zone_cfg.get_water_theme(theme_name)
	return not water_theme.is_empty() and bool(water_theme.get("enabled", false))


func _select_layout_archetype(rng: RandomNumberGenerator) -> String:
	if _subzone == null:
		return "twin_mesa_chokepoint"
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.BOSS:
		return "boss_arena"
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.ENTRANCE:
		return "entrance"

	var is_alcove_or_cross: bool = (
		_subzone.room_shape == SubzoneNodeDataScript.RoomShape.ALCOVE_HALL
		or _subzone.room_shape == SubzoneNodeDataScript.RoomShape.CROSS_WING
	)
	var has_water: bool = _is_theme_water_enabled(rng)
	var raw_archetypes: Variant = _layout_rules.get("archetypes", [
		{"id": "wall_peninsulas", "weight": 26},
		{"id": "twin_mesa_chokepoint", "weight": 26},
		{"id": "central_bastion", "weight": 22},
		{"id": "pillar_gauntlet", "weight": 16},
		{"id": "water_split_crossing", "weight": 10},
	])
	var candidates: Array[Dictionary] = []
	var total_w: float = 0.0
	if raw_archetypes is Array:
		for raw_a in (raw_archetypes as Array):
			if not (raw_a is Dictionary):
				continue
			var a: Dictionary = raw_a as Dictionary
			var aid: String = String(a.get("id", ""))
			var w: float = maxf(0.0, float(a.get("weight", 0.0)))
			if aid.is_empty() or w <= 0.0:
				continue
			if aid == "wall_peninsulas" and (is_alcove_or_cross or _width < 42 or _height < 26):
				continue
			if aid == "central_bastion" and (_subzone.room_type == SubzoneNodeDataScript.RoomType.FLOOR_EXIT or _width < 42 or _height < 26):
				continue
			if aid == "water_split_crossing" and (not has_water or _width < 44 or _height < 28):
				continue
			candidates.append(a)
			total_w += w

	if candidates.is_empty():
		return "pillar_gauntlet" if is_alcove_or_cross else "twin_mesa_chokepoint"
	var roll: float = rng.randf_range(0.0, total_w)
	var acc: float = 0.0
	for a in candidates:
		acc += maxf(0.0, float(a.get("weight", 0.0)))
		if roll < acc:
			return String(a["id"])
	return String(candidates[candidates.size() - 1]["id"])


func _carve_wall_peninsulas(rng: RandomNumberGenerator) -> void:
	## Carves 1-2 wall-anchored VOID peninsulas (>= 3 cells core width so _build_outer_walls()
	## wraps them into 5-cell thick native cave spurs), keeping door midpoints and center open.
	var min_pw: int = clampi(int(_layout_rules.get("peninsula_min_width", 4)) - 2, 2, 4)
	var max_pw: int = clampi(int(_layout_rules.get("peninsula_max_width", 5)) - 2, min_pw, 5)
	var min_pd: int = clampi(int(_layout_rules.get("peninsula_min_depth", 7)) - 1, 5, 10)
	var max_pd: int = clampi(int(_layout_rules.get("peninsula_max_depth", 11)) - 1, min_pd, 12)

	var cx: int = _width / 2
	var cy: int = _height / 2
	var want_two: bool = (_width >= 48 and _height >= 28 and rng.randf() < 0.65)
	var target_peninsulas: int = 2 if want_two else 1

	var wall_sides: Array[StringName] = [
		SubzoneNodeDataScript.DIR_NORTH,
		SubzoneNodeDataScript.DIR_SOUTH,
		SubzoneNodeDataScript.DIR_WEST,
		SubzoneNodeDataScript.DIR_EAST,
	]
	# Shuffle deterministically via rng.
	for i in range(wall_sides.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: StringName = wall_sides[i]
		wall_sides[i] = wall_sides[j]
		wall_sides[j] = tmp

	var carved_count: int = 0
	for side in wall_sides:
		if carved_count >= target_peninsulas:
			break
		var pw: int = rng.randi_range(min_pw, max_pw)
		var pd: int = rng.randi_range(min_pd, max_pd)
		var rect := Rect2i()

		if side == SubzoneNodeDataScript.DIR_NORTH or side == SubzoneNodeDataScript.DIR_SOUTH:
			var max_depth_allowed: int = (_height - 10) / 2
			if max_depth_allowed < 4:
				continue
			pd = mini(pd, max_depth_allowed)
			var left_side: bool = (carved_count == 0 and rng.randf() < 0.5) or (carved_count == 1)
			var min_x: int = 7
			var max_x: int = cx - 6 - pw if left_side else (_width - 8 - pw)
			var start_x: int = min_x if left_side else maxi(cx + 6, _width - 14 - pw)
			if max_x < start_x:
				continue
			var px: int = rng.randi_range(start_x, max_x)
			var py: int = 2 if side == SubzoneNodeDataScript.DIR_NORTH else (_height - 2 - pd)
			rect = Rect2i(px, py, pw, pd)
		else:
			var max_depth_allowed: int = (_width - 14) / 2
			if max_depth_allowed < 4:
				continue
			pd = mini(pd, max_depth_allowed)
			var top_side: bool = (carved_count == 0 and rng.randf() < 0.5) or (carved_count == 1)
			var min_y: int = 6
			var max_y: int = cy - 5 - pw if top_side else (_height - 7 - pw)
			var start_y: int = min_y if top_side else maxi(cy + 5, _height - 11 - pw)
			if max_y < start_y:
				continue
			var py: int = rng.randi_range(start_y, max_y)
			var px: int = 2 if side == SubzoneNodeDataScript.DIR_WEST else (_width - 2 - pd)
			rect = Rect2i(px, py, pd, pw)

		if _can_carve_void_peninsula(rect, side, cx, cy):
			for y in range(rect.position.y, rect.position.y + rect.size.y):
				for x in range(rect.position.x, rect.position.x + rect.size.x):
					_set_cell(x, y, Cell.VOID)
			carved_count += 1


func _can_carve_void_peninsula(rect: Rect2i, attach_side: StringName, cx: int, cy: int) -> bool:
	# Keep center portal/spawn zone clear for ENTRANCE / FLOOR_EXIT.
	if _subzone.room_type != SubzoneNodeDataScript.RoomType.COMBAT:
		var center_guard := Rect2i(cx - 6, cy - 5, 13, 11)
		if rect.intersects(center_guard):
			return false

	# Keep at least 5 cells of open floor away from the non-attached 3 sides so
	# after _build_outer_walls() wraps a 1-cell border, >= 4 walkable tiles remain.
	var pad_n: int = 0 if attach_side == SubzoneNodeDataScript.DIR_NORTH else 5
	var pad_s: int = 0 if attach_side == SubzoneNodeDataScript.DIR_SOUTH else 5
	var pad_w: int = 0 if attach_side == SubzoneNodeDataScript.DIR_WEST else 5
	var pad_e: int = 0 if attach_side == SubzoneNodeDataScript.DIR_EAST else 5

	for y in range(rect.position.y - pad_n, rect.position.y + rect.size.y + pad_s):
		for x in range(rect.position.x - pad_w, rect.position.x + rect.size.x + pad_e):
			if _get_cell(x, y) != Cell.FLOOR:
				return false
	return true


func _place_interior_obstacles(rng: RandomNumberGenerator) -> void:
	if _layout_archetype == "boss_arena" or _layout_archetype == "entrance":
		return
	if _width < 36 or _height < 24:
		return

	var min_w: int = MIN_MESA_WIDTH_CELLS
	var min_h: int = MIN_MESA_HEIGHT_CELLS
	var min_cells: int = MIN_MESA_CELLS
	if _zone != null:
		var zone_cfg: ZoneConfigScript = _zone.get_zone_config()
		if zone_cfg != null:
			var theme_name: String = _subzone.theme_id if _subzone != null else ""
			if theme_name.is_empty():
				theme_name = zone_cfg.resolve_fallback_theme(_get_room_type_key(), maxi(1, DungeonManager.current_floor), rng)
			var walls_theme: Dictionary = zone_cfg.get_effective_walls_theme(theme_name)
			var limits: Dictionary = walls_theme.get("landmark_limits", {}) as Dictionary
			min_w = maxi(MIN_MESA_WIDTH_CELLS, int(limits.get("min_mesa_width", MIN_MESA_WIDTH_CELLS)))
			min_h = maxi(MIN_MESA_HEIGHT_CELLS, int(limits.get("min_mesa_height", MIN_MESA_HEIGHT_CELLS)))
			min_cells = maxi(MIN_MESA_CELLS, int(limits.get("min_mesa_cells", MIN_MESA_CELLS)))

	match _layout_archetype:
		"wall_peninsulas":
			# Peninsulas already shape the room; only add one mesa if the room is very large.
			if _width >= 58 and _height >= 36:
				_try_place_random_mesa(min_w, min_h, min_cells, 2, rng)
		"twin_mesa_chokepoint":
			if not _place_twin_mesa_chokepoint(min_w, min_h, min_cells, rng):
				_try_place_random_mesa(min_w, min_h, min_cells, 2, rng)
		"central_bastion":
			if not _place_central_bastion(min_w, min_h, min_cells, rng):
				_try_place_random_mesa(min_w, min_h, min_cells, 2, rng)
		"pillar_gauntlet":
			# Dedicated landmark colonnade; keep floor open around the pillars.
			pass
		"water_split_crossing":
			if not _place_water_split_mesa(min_w, min_h, min_cells, rng):
				_try_place_random_mesa(min_w, min_h, min_cells, 2, rng)
		_:
			_try_place_random_mesa(min_w, min_h, min_cells, 2, rng)


func _try_place_random_mesa(min_w: int, min_h: int, min_cells: int, clearance: int, rng: RandomNumberGenerator) -> bool:
	for _attempt in range(12):
		var mx: int = rng.randi_range(5, maxi(5, _width - 14))
		var my: int = rng.randi_range(5, maxi(5, _height - 11))
		var cells: Array[Vector2i] = _build_cave_mesa_cells(mx, my, min_w, min_h, min_cells, rng)
		if cells.is_empty():
			continue
		var mesa_rect: Rect2i = _cells_bounding_rect(cells)
		if not _has_size_aware_feature_spacing(mesa_rect, "mesa"):
			continue
		if _try_place_obstacle_cells(cells, clearance):
			_center_feature_rects.append({"rect": mesa_rect, "tier": "mesa"})
			return true
	return false


func _place_twin_mesa_chokepoint(min_w: int, min_h: int, min_cells: int, rng: RandomNumberGenerator) -> bool:
	## Places two stepped cave mesas separated by a 3-4 tile (48-64 px) chokepoint pass.
	var min_choke: int = clampi(int(_layout_rules.get("min_chokepoint_tiles", 3)), 3, 5)
	var target_choke: int = clampi(int(_layout_rules.get("chokepoint_tiles", 4)), min_choke, 5)
	var cx: int = _width / 2
	var cy: int = _height / 2
	var horiz_pair: bool = (_width >= _height + 8) if _subzone.room_type != SubzoneNodeDataScript.RoomType.FLOOR_EXIT else true

	if horiz_pair:
		var offset_y: int = 0
		if _subzone.room_type == SubzoneNodeDataScript.RoomType.FLOOR_EXIT:
			offset_y = -7 if cy > 14 else 6
		var left_cells: Array[Vector2i] = _build_cave_mesa_cells(0, 0, min_w, min_h, min_cells, rng)
		var right_cells: Array[Vector2i] = _build_cave_mesa_cells(0, 0, min_w, min_h, min_cells, rng)
		if left_cells.is_empty() or right_cells.is_empty():
			return false
		var lr: Rect2i = _cells_bounding_rect(left_cells)
		var rr: Rect2i = _cells_bounding_rect(right_cells)
		var half_gap: int = target_choke / 2
		var lx: int = cx - half_gap - lr.size.x
		var rx: int = cx + (target_choke - half_gap)
		var ly: int = cy - lr.size.y / 2 + offset_y
		var ry: int = cy - rr.size.y / 2 + offset_y

		var shifted_l: Array[Vector2i] = _offset_cells(left_cells, Vector2i(lx, ly))
		var shifted_r: Array[Vector2i] = _offset_cells(right_cells, Vector2i(rx, ry))
		# Validate each mesa keeps >= 3 tiles to walls/doors while keeping the exact choke gap between them.
		if not _can_place_obstacle_cells(shifted_l, 3) or not _can_place_obstacle_cells(shifted_r, 3):
			return false
		_commit_obstacle_cells(shifted_l)
		_commit_obstacle_cells(shifted_r)
		_center_feature_rects.append({"rect": _cells_bounding_rect(shifted_l), "tier": "mesa"})
		_center_feature_rects.append({"rect": _cells_bounding_rect(shifted_r), "tier": "mesa"})
		return true

	# Vertical pair (top & bottom mesas with a horizontal 3-4 tile center pass).
	var top_cells: Array[Vector2i] = _build_cave_mesa_cells(0, 0, min_w, min_h, min_cells, rng)
	var bot_cells: Array[Vector2i] = _build_cave_mesa_cells(0, 0, min_w, min_h, min_cells, rng)
	if top_cells.is_empty() or bot_cells.is_empty():
		return false
	var tr: Rect2i = _cells_bounding_rect(top_cells)
	var br: Rect2i = _cells_bounding_rect(bot_cells)
	var half_y: int = target_choke / 2
	var ty: int = cy - half_y - tr.size.y
	var by: int = cy + (target_choke - half_y)
	var tx: int = cx - tr.size.x / 2
	var bx: int = cx - br.size.x / 2
	var shifted_t: Array[Vector2i] = _offset_cells(top_cells, Vector2i(tx, ty))
	var shifted_b: Array[Vector2i] = _offset_cells(bot_cells, Vector2i(bx, by))
	if not _can_place_obstacle_cells(shifted_t, 3) or not _can_place_obstacle_cells(shifted_b, 3):
		return false
	_commit_obstacle_cells(shifted_t)
	_commit_obstacle_cells(shifted_b)
	_center_feature_rects.append({"rect": _cells_bounding_rect(shifted_t), "tier": "mesa"})
	_center_feature_rects.append({"rect": _cells_bounding_rect(shifted_b), "tier": "mesa"})
	return true


func _place_central_bastion(min_w: int, min_h: int, min_cells: int, rng: RandomNumberGenerator) -> bool:
	## Places one extra-large stepped rock ridge near the room center to create loop kiting lanes.
	var total_w: int = clampi(rng.randi_range(10, 14) if _width >= 48 else rng.randi_range(8, 10), min_w, _width - 14)
	var base_h: int = rng.randi_range(5, 6)
	var cells: Array[Vector2i] = _build_cave_mesa_cells(0, 0, min_w, min_h, min_cells, rng, total_w, base_h)
	if cells.is_empty():
		return false
	var r: Rect2i = _cells_bounding_rect(cells)
	var px: int = _width / 2 - r.size.x / 2 + rng.randi_range(-2, 2)
	var py: int = _height / 2 - r.size.y / 2 + rng.randi_range(-1, 1)
	var placed_cells: Array[Vector2i] = _offset_cells(cells, Vector2i(px, py))
	if not _try_place_obstacle_cells(placed_cells, 4):
		return false
	_center_feature_rects.append({"rect": _cells_bounding_rect(placed_cells), "tier": "mesa"})
	return true


func _place_water_split_mesa(min_w: int, min_h: int, min_cells: int, rng: RandomNumberGenerator) -> bool:
	## Places a large rock mesa on one side of the room and anchors a pond on the opposite side
	## to form a natural 4-tile dry crossing between water and stone.
	var mesa_on_left: bool = rng.randf() < 0.5
	var total_w: int = rng.randi_range(8, 11) if _width >= 50 else rng.randi_range(6, 8)
	var base_h: int = rng.randi_range(5, 6)
	var cells: Array[Vector2i] = _build_cave_mesa_cells(0, 0, min_w, min_h, min_cells, rng, total_w, base_h)
	if cells.is_empty():
		return false
	var r: Rect2i = _cells_bounding_rect(cells)
	var cx: int = _width / 2
	var cy: int = _height / 2
	var px: int = (cx - 2 - r.size.x) if mesa_on_left else (cx + 2)
	var py: int = cy - r.size.y / 2
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.FLOOR_EXIT:
		py = maxi(6, cy - r.size.y - 4) if cy > 14 else mini(_height - 6 - r.size.y, cy + 5)
	var placed_cells: Array[Vector2i] = _offset_cells(cells, Vector2i(px, py))
	if not _try_place_obstacle_cells(placed_cells, 3):
		return false
	_center_feature_rects.append({"rect": _cells_bounding_rect(placed_cells), "tier": "mesa"})
	_preferred_pond_center = Vector2i(cx + 8 if mesa_on_left else cx - 8, cy)
	_force_water_chokepoint = true
	return true


func _offset_cells(cells: Array[Vector2i], delta: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in cells:
		out.append(c + delta)
	return out


func _build_cave_mesa_cells(
	x0: int,
	y0: int,
	min_w: int,
	min_h: int,
	min_cells: int,
	rng: RandomNumberGenerator,
	forced_w: int = -1,
	forced_h: int = -1
) -> Array[Vector2i]:
	## Builds a stepped organic cave rock hill/mesa (every column >= 4 cells tall so
	## plateau ceiling >= 2 rows and cliff wall = 2 rows, guaranteeing smooth outer rounded
	## corners + [3,0]/[4,0] inner concave curves with zero squared step artifacts).
	var large_room: bool = (_width >= 50 and _height >= 32)
	var total_w: int = forced_w if forced_w > 0 else (rng.randi_range(7, 10) if large_room else rng.randi_range(6, 8))
	var base_h: int = forced_h if forced_h > 0 else rng.randi_range(5, 6)
	var shape_mode: int = rng.randi_range(0, 2) # 0=center_hill, 1=left_ridge, 2=right_ridge

	var left_step_w: int = 0
	var right_step_w: int = 0
	if shape_mode == 0 and total_w >= 7:
		left_step_w = rng.randi_range(2, maxi(2, total_w / 3))
		right_step_w = rng.randi_range(2, maxi(2, total_w / 3))
	elif shape_mode == 1:
		right_step_w = rng.randi_range(2, maxi(2, total_w / 2))
	else:
		left_step_w = rng.randi_range(2, maxi(2, total_w / 2))

	# Ensure the raised crown is at least 3 cells wide so outer NW+N+NE rims fit cleanly.
	if total_w - left_step_w - right_step_w < 3:
		if shape_mode == 0:
			left_step_w = 2
			right_step_w = 2
		elif left_step_w > 0:
			left_step_w = total_w - 3
		else:
			right_step_w = total_w - 3

	var out: Array[Vector2i] = []
	for x in range(total_w):
		var col_top: int = 0
		if x < left_step_w or x >= total_w - right_step_w:
			col_top = 1
		var col_h: int = base_h - col_top
		if col_h < 4:
			col_top = maxi(0, base_h - 4)
		for y in range(col_top, base_h):
			out.append(Vector2i(x0 + x, y0 + y))

	if total_w < min_w or base_h < min_h or out.size() < min_cells:
		return []
	return out


func _try_place_pillar_block(x0: int, y0: int, w: int, h: int) -> bool:
	var cells: Array[Vector2i] = []
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			cells.append(Vector2i(x, y))
	return _try_place_obstacle_cells(cells)


func _can_place_obstacle_cells(cells: Array[Vector2i], clearance: int = 2) -> bool:
	if cells.is_empty():
		return false
	var checked: Dictionary = {}
	for cell in cells:
		for dy in range(-clearance, clearance + 1):
			for dx in range(-clearance, clearance + 1):
				var c := Vector2i(cell.x + dx, cell.y + dy)
				if checked.has(c):
					continue
				checked[c] = true
				if _protected_cells.has(c) or _get_cell(c.x, c.y) != Cell.FLOOR:
					return false
	return true


func _commit_obstacle_cells(cells: Array[Vector2i]) -> void:
	for cell in cells:
		_set_cell(cell.x, cell.y, Cell.WALL)


func _try_place_obstacle_cells(cells: Array[Vector2i], clearance: int = 2) -> bool:
	if not _can_place_obstacle_cells(cells, clearance):
		return false
	_commit_obstacle_cells(cells)
	return true


func _ensure_walkability_bfs() -> void:
	var start_cell: Vector2i = _find_nearest_floor_cell(Vector2i(_width / 2, _height / 2))
	var visited: Dictionary = _bfs_reachable(start_cell)

	for door_cell in _door_cells.values():
		var target: Vector2i = door_cell as Vector2i
		if not visited.has(target):
			_carve_corridor(target, start_cell)
			visited = _bfs_reachable(start_cell)


func _bfs_reachable(start_cell: Vector2i) -> Dictionary:
	var visited: Dictionary = {}
	if _get_cell(start_cell.x, start_cell.y) != Cell.FLOOR:
		return visited
	var queue: Array[Vector2i] = [start_cell]
	visited[start_cell] = true
	while not queue.is_empty():
		var curr: Vector2i = queue.pop_front()
		for dir in SubzoneNodeDataScript.ALL_DIRS:
			var nxt: Vector2i = curr + SubzoneNodeDataScript.dir_to_offset(dir)
			if not visited.has(nxt) and _get_cell(nxt.x, nxt.y) == Cell.FLOOR:
				visited[nxt] = true
				queue.append(nxt)
	return visited


func _carve_corridor(from_cell: Vector2i, to_cell: Vector2i) -> void:
	var cx: int = from_cell.x
	var cy: int = from_cell.y
	while cx != to_cell.x:
		_set_cell(cx, cy, Cell.FLOOR)
		_set_cell(cx, cy + 1, Cell.FLOOR)
		cx += 1 if to_cell.x > cx else -1
	while cy != to_cell.y:
		_set_cell(cx, cy, Cell.FLOOR)
		_set_cell(cx + 1, cy, Cell.FLOOR)
		cy += 1 if to_cell.y > cy else -1


func _collect_floor_cells() -> void:
	_floor_cells_list.clear()
	for y in range(_height):
		for x in range(_width):
			if _get_cell(x, y) == Cell.FLOOR:
				_floor_cells_list.append(Vector2i(x, y))


func _get_room_type_key() -> String:
	if _subzone == null:
		return "combat"
	match _subzone.room_type:
		SubzoneNodeDataScript.RoomType.ENTRANCE:
			return "entrance"
		SubzoneNodeDataScript.RoomType.FLOOR_EXIT:
			return "portal"
		SubzoneNodeDataScript.RoomType.BOSS:
			return "boss"
		SubzoneNodeDataScript.RoomType.TREASURE:
			return "treasure"
		SubzoneNodeDataScript.RoomType.SPECIAL:
			return "special"
		_:
			return "combat"


func _get_portal_cell() -> Vector2i:
	if _subzone == null:
		return Vector2i(-1, -1)
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.ENTRANCE:
		var center_cell: Vector2i = _find_nearest_floor_cell(Vector2i(_width / 2, _height / 2))
		var portal_cell: Vector2i = center_cell + Vector2i(0, -2)
		if _get_cell(portal_cell.x, portal_cell.y) != Cell.FLOOR:
			portal_cell = center_cell + Vector2i(-2, 0)
		return portal_cell
	elif _subzone.room_type == SubzoneNodeDataScript.RoomType.FLOOR_EXIT:
		return _find_nearest_floor_cell(Vector2i(_width / 2, _height / 2))
	elif _subzone.room_type == SubzoneNodeDataScript.RoomType.BOSS:
		var center_cell: Vector2i = _find_nearest_floor_cell(Vector2i(_width / 2, _height / 2))
		return center_cell + Vector2i(0, -3)
	return Vector2i(-1, -1)


func _paint_tilemaps(rng: RandomNumberGenerator) -> void:
	var ts: TileSet = _zone.get_effective_tile_set() if _zone != null else load(ZoneBiomeDataScript.DEFAULT_DUNGEON_TILESET_PATH) as TileSet
	floor_layer.tile_set = ts
	if is_instance_valid(floor_decals_layer):
		floor_decals_layer.tile_set = ts
		floor_decals_layer.collision_enabled = false
	if is_instance_valid(water_layer):
		water_layer.tile_set = ts
		water_layer.collision_enabled = true
	wall_layer.tile_set = ts
	floor_decor_layer.tile_set = ts
	floor_layer.collision_enabled = false
	floor_decor_layer.collision_enabled = false

	var solved_floor_via_config: bool = false
	var solved_walls_via_config: bool = false
	if _zone != null:
		var zone_cfg: ZoneConfigScript = _zone.get_zone_config()
		if zone_cfg != null:
			var wall_cells: Dictionary = {}
			var floor_cells_set: Dictionary = {}
			for y in range(_height):
				for x in range(_width):
					var cv: int = _get_cell(x, y)
					if cv == Cell.WALL:
						wall_cells[Vector2i(x, y)] = true
					elif cv == Cell.FLOOR:
						floor_cells_set[Vector2i(x, y)] = true
			_last_wall_cells = wall_cells
			_last_floor_cells_set = floor_cells_set
			_last_pond_cells.clear()
			var floor_paint_cells: Array[Vector2i] = _floor_cells_list.duplicate()
			for raw_wc in wall_cells.keys():
				floor_paint_cells.append(raw_wc as Vector2i)
			for lane_c in _collect_door_lane_void_cells(wall_cells, floor_cells_set):
				floor_paint_cells.append(lane_c)
			var layout: Dictionary = {
				"floor_cells": _floor_cells_list,
				"floor_paint_cells": floor_paint_cells,
				"floor_cells_set": floor_cells_set,
				"wall_cells": wall_cells,
				"protected_cells": _protected_cells,
				"door_openings": _door_openings,
				"room_type": _get_room_type_key(),
				"theme_id": _subzone.theme_id if _subzone != null else "",
				"depth": maxi(1, DungeonManager.current_floor),
				"portal_cell": _get_portal_cell(),
				"room_size": Vector2i(_width, _height),
				"preferred_pond_center": _preferred_pond_center,
				"force_water_chokepoint": _force_water_chokepoint,
			}
			FloorSolverScript.solve_and_paint(zone_cfg, floor_layer, layout, rng)
			solved_floor_via_config = true
			solved_walls_via_config = WallSolverScript.solve_and_paint(zone_cfg, wall_layer, layout, rng)
			if is_instance_valid(water_layer):
				var pond_cells: Array[Vector2i] = WaterSolverScript.solve_and_paint(zone_cfg, water_layer, layout, rng)
				_last_pond_cells = pond_cells
				for pc in pond_cells:
					_protected_cells[pc] = true
				_spawn_dungeon_pond_ripples(pond_cells, rng)

	var use_custom_floor: bool = (_zone != null and not _zone.floor_atlas_coords.is_empty())
	var use_custom_wall: bool = (_zone != null and not _zone.wall_atlas_coords.is_empty())
	var floor_src: int = _zone.floor_source_id if use_custom_floor else DEFAULT_FLOOR_SOURCE_ID
	var wall_src: int = _zone.wall_source_id if use_custom_wall else DEFAULT_WALL_SOURCE_ID
	var accent_src: int = _zone.accent_source_id if _zone != null else DEFAULT_FLOOR_SOURCE_ID

	var floor_pool: Array[Vector2i] = _zone.floor_atlas_coords if use_custom_floor else DEFAULT_FLOOR_COORDS
	var wall_pool: Array[Vector2i] = _zone.wall_atlas_coords if use_custom_wall else DEFAULT_WALL_COORDS
	var accent_pool: Array[Vector2i] = _zone.hazard_or_accent_coords if _zone != null else []

	for y in range(_height):
		for x in range(_width):
			var cell_val: int = _get_cell(x, y)
			if cell_val == Cell.FLOOR:
				if not solved_floor_via_config:
					var f_coord: Vector2i = floor_pool[rng.randi_range(0, floor_pool.size() - 1)]
					floor_layer.set_cell(Vector2i(x, y), floor_src, f_coord)
				if not accent_pool.is_empty() and rng.randf() < 0.04 and not _protected_cells.has(Vector2i(x, y)):
					var a_coord: Vector2i = accent_pool[rng.randi_range(0, accent_pool.size() - 1)]
					floor_decor_layer.set_cell(Vector2i(x, y), accent_src, a_coord)
			elif cell_val == Cell.WALL:
				if not solved_floor_via_config:
					var f_coord_under: Vector2i = floor_pool[rng.randi_range(0, floor_pool.size() - 1)]
					floor_layer.set_cell(Vector2i(x, y), floor_src, f_coord_under)
				if not solved_walls_via_config:
					var w_coord: Vector2i = wall_pool[rng.randi_range(0, wall_pool.size() - 1)]
					wall_layer.set_cell(Vector2i(x, y), wall_src, w_coord)


func _spawn_dungeon_pond_ripples(pond_cells: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	if pond_cells.size() < WaterFishHelperScript.MIN_FISHABLE_DUNGEON_POND_CELLS:
		return
	if not is_instance_valid(props_container):
		return
	var tex: Texture2D = load(RIPPLE_SHEET_PATH) as Texture2D
	if tex == null:
		return

	var pond_set: Dictionary = {}
	for pc in pond_cells:
		pond_set[pc] = true

	var interior: Array[Vector2i] = []
	for pc in pond_cells:
		if (
			pond_set.has(pc + Vector2i(1, 0))
			and pond_set.has(pc + Vector2i(-1, 0))
			and pond_set.has(pc + Vector2i(0, 1))
			and pond_set.has(pc + Vector2i(0, -1))
		):
			interior.append(pc)
	var candidates: Array[Vector2i] = interior if not interior.is_empty() else pond_cells

	var frames := SpriteFrames.new()
	frames.add_animation(&"ripple")
	frames.set_animation_loop(&"ripple", true)
	frames.set_animation_speed(&"ripple", 2.4)
	for i in range(3):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * 16, 0, 16, 16)
		frames.add_frame(&"ripple", atlas)

	var ripple_count: int = mini(2 if pond_cells.size() >= 70 else 1, candidates.size())
	var used: Array[Vector2i] = []
	for _i in range(ripple_count):
		var chosen: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
		if used.has(chosen):
			continue
		used.append(chosen)
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = frames
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		anim.z_as_relative = false
		anim.z_index = -7
		anim.position = _cell_to_world_center(chosen)
		props_container.add_child(anim)
		anim.play(&"ripple")


func _spawn_center_landmarks(rng: RandomNumberGenerator) -> void:
	## Spawns monumental 1:1 native-scale (64x96 / 96x96 / 32x64 px) cave landmarks under $Props
	## with Y-sorting and base-footprint collision so players can walk behind tall spire tips.
	if _zone == null or not is_instance_valid(props_container):
		return
	var zone_cfg: ZoneConfigScript = _zone.get_zone_config()
	if zone_cfg == null:
		return

	var theme_name: String = _subzone.theme_id if _subzone != null else ""
	if theme_name.is_empty():
		theme_name = zone_cfg.resolve_fallback_theme(_get_room_type_key(), maxi(1, DungeonManager.current_floor), rng)
	var walls_theme: Dictionary = zone_cfg.get_effective_walls_theme(theme_name)
	var tex_path: String = String(walls_theme.get("landmarks_texture", ""))
	var raw_landmarks: Array = walls_theme.get("landmarks", []) as Array
	if tex_path.is_empty() or raw_landmarks.is_empty() or not ResourceLoader.exists(tex_path):
		return
	var atlas_source_tex: Texture2D = load(tex_path) as Texture2D
	if atlas_source_tex == null:
		return

	var limits: Dictionary = walls_theme.get("landmark_limits", {}) as Dictionary
	var min_h_px: int = maxi(MIN_LANDMARK_HEIGHT_PX, int(limits.get("min_height_px", MIN_LANDMARK_HEIGHT_PX)))
	var min_area_px: int = maxi(MIN_LANDMARK_AREA_PX, int(limits.get("min_area_px", MIN_LANDMARK_AREA_PX)))

	var majors: Array[Dictionary] = []
	var minors: Array[Dictionary] = []
	for raw_lm in raw_landmarks:
		if not (raw_lm is Dictionary):
			continue
		var lm: Dictionary = raw_lm as Dictionary
		if not _landmark_meets_min_threshold(lm, min_h_px, min_area_px):
			continue
		if String(lm.get("kind", "major")) == "minor":
			minors.append(lm)
		else:
			majors.append(lm)

	if majors.is_empty() and minors.is_empty():
		return

	var pond_set: Dictionary = {}
	for pc in _last_pond_cells:
		pond_set[pc] = true

	if _subzone.room_type == SubzoneNodeDataScript.RoomType.BOSS:
		var boss_pool: Array[Dictionary] = majors if not majors.is_empty() else minors
		var boss_lm: Dictionary = boss_pool[rng.randi_range(0, boss_pool.size() - 1)]
		var base_arr: Array = boss_lm.get("base_cells", [3, 2]) as Array
		var bw: int = maxi(1, int(base_arr[0]))
		var bh: int = maxi(1, int(base_arr[1]))
		var anchors: Array[Vector2i] = [
			Vector2i(_width / 4 - bw / 2, _height / 4 - bh / 2),
			Vector2i((_width * 3) / 4 - bw / 2, _height / 4 - bh / 2),
			Vector2i(_width / 4 - bw / 2, (_height * 3) / 4 - bh / 2),
			Vector2i((_width * 3) / 4 - bw / 2, (_height * 3) / 4 - bh / 2),
		]
		for a in anchors:
			if _can_place_landmark_at(a.x, a.y, bw, bh, pond_set, 2):
				_place_landmark_node(boss_lm, a.x, a.y, atlas_source_tex, rng)
		return

	var placed_counts: Dictionary = {} # id -> int
	var placed_total: int = 0

	if _subzone.room_type == SubzoneNodeDataScript.RoomType.ENTRANCE:
		_place_random_landmarks(1, majors, minors, pond_set, placed_counts, atlas_source_tex, rng)
		return

	if _layout_archetype == "pillar_gauntlet":
		placed_total = _place_pillar_gauntlet_landmarks(majors, minors, pond_set, placed_counts, atlas_source_tex, rng)
		if placed_total < 2:
			_place_random_landmarks(2 - placed_total, majors, minors, pond_set, placed_counts, atlas_source_tex, rng)
		return

	if _layout_archetype == "central_bastion":
		placed_total = _place_diagonal_bastion_landmarks(majors, minors, pond_set, placed_counts, atlas_source_tex, rng)
		if placed_total < 1:
			_place_random_landmarks(1, majors, minors, pond_set, placed_counts, atlas_source_tex, rng)
		return

	var target_count: int = rng.randi_range(1, 2) if not _layout_archetype.is_empty() else rng.randi_range(2, 4)
	_place_random_landmarks(target_count, majors, minors, pond_set, placed_counts, atlas_source_tex, rng)


func _place_random_landmarks(
	target_count: int,
	majors: Array[Dictionary],
	minors: Array[Dictionary],
	pond_set: Dictionary,
	placed_counts: Dictionary,
	atlas_source_tex: Texture2D,
	rng: RandomNumberGenerator
) -> int:
	var placed_total: int = 0
	for _attempt in range(maxi(1, target_count) * 16):
		if placed_total >= target_count:
			break
		var use_major: bool = not majors.is_empty() and (minors.is_empty() or rng.randf() < 0.72)
		var pool: Array[Dictionary] = majors if use_major else minors
		var lm: Dictionary = _pick_weighted_landmark(pool, placed_counts, rng)
		if lm.is_empty():
			continue

		var base_arr: Array = lm.get("base_cells", [3, 2]) as Array
		var bw: int = maxi(1, int(base_arr[0]))
		var bh: int = maxi(1, int(base_arr[1]))
		var px: int = rng.randi_range(5, maxi(5, _width - 5 - bw))
		var py: int = rng.randi_range(7, maxi(7, _height - 5 - bh))

		var tier: String = "major" if use_major else "minor"
		var lm_rect := Rect2i(px, py, bw, bh)
		if not _has_size_aware_feature_spacing(lm_rect, tier):
			continue
		if not _can_place_landmark_at(px, py, bw, bh, pond_set, 3):
			continue

		_place_landmark_node(lm, px, py, atlas_source_tex, rng)
		_center_feature_rects.append({"rect": lm_rect, "tier": tier})
		var lid: String = String(lm.get("id", ""))
		placed_counts[lid] = int(placed_counts.get(lid, 0)) + 1
		placed_total += 1
	return placed_total


func _place_pillar_gauntlet_landmarks(
	majors: Array[Dictionary],
	minors: Array[Dictionary],
	pond_set: Dictionary,
	placed_counts: Dictionary,
	atlas_source_tex: Texture2D,
	rng: RandomNumberGenerator
) -> int:
	## Places a symmetric 2x2 (or 2x1 in shorter rooms) colonnade framing a 4-5 tile center aisle.
	var pool: Array[Dictionary] = majors if not majors.is_empty() else minors
	var lm: Dictionary = _pick_weighted_landmark(pool, placed_counts, rng)
	if lm.is_empty():
		return 0

	var base_arr: Array = lm.get("base_cells", [3, 2]) as Array
	var bw: int = maxi(1, int(base_arr[0]))
	var bh: int = maxi(1, int(base_arr[1]))
	var chokepoint: int = maxi(3, int(_layout_rules.get("chokepoint_tiles", 4)))
	var aisle_half: int = maxi(2, chokepoint / 2 + 1)
	var cx: int = _width / 2
	var cy: int = _height / 2
	var x_left: int = cx - aisle_half - bw
	var x_right: int = cx + aisle_half
	var half_y: int = clampi(_height / 6, 3, 5)
	var y_top: int = cy - half_y - bh
	var y_bottom: int = cy + half_y

	var candidates: Array[Vector2i] = []
	if _height >= 26:
		candidates = [
			Vector2i(x_left, y_top),
			Vector2i(x_right, y_top),
			Vector2i(x_left, y_bottom),
			Vector2i(x_right, y_bottom),
		]
	else:
		candidates = [
			Vector2i(x_left, cy - bh / 2),
			Vector2i(x_right, cy - bh / 2),
		]

	var placed_total: int = 0
	var tier: String = "major" if not majors.is_empty() else "minor"
	for pos in candidates:
		if not _can_place_landmark_at(pos.x, pos.y, bw, bh, pond_set, 2):
			continue
		var cur_lm: Dictionary = _pick_weighted_landmark(pool, placed_counts, rng)
		if cur_lm.is_empty():
			cur_lm = lm
		var cur_base: Array = cur_lm.get("base_cells", [3, 2]) as Array
		var cbw: int = maxi(1, int(cur_base[0]))
		var cbh: int = maxi(1, int(cur_base[1]))
		if not _can_place_landmark_at(pos.x, pos.y, cbw, cbh, pond_set, 2):
			cur_lm = lm
			cbw = bw
			cbh = bh
		_place_landmark_node(cur_lm, pos.x, pos.y, atlas_source_tex, rng)
		_center_feature_rects.append({"rect": Rect2i(pos.x, pos.y, cbw, cbh), "tier": tier})
		var lid: String = String(cur_lm.get("id", ""))
		placed_counts[lid] = int(placed_counts.get(lid, 0)) + 1
		placed_total += 1
	return placed_total


func _place_diagonal_bastion_landmarks(
	majors: Array[Dictionary],
	minors: Array[Dictionary],
	pond_set: Dictionary,
	placed_counts: Dictionary,
	atlas_source_tex: Texture2D,
	rng: RandomNumberGenerator
) -> int:
	## Places two accent spires in opposite outer corners around a central bastion ridge.
	var pool: Array[Dictionary] = majors if not majors.is_empty() else minors
	var use_main_diag: bool = rng.randf() < 0.5
	var anchors: Array[Vector2i] = [
		Vector2i(_width / 4, _height / 4) if use_main_diag else Vector2i((_width * 3) / 4, _height / 4),
		Vector2i((_width * 3) / 4, (_height * 3) / 4) if use_main_diag else Vector2i(_width / 4, (_height * 3) / 4),
	]
	var tier: String = "major" if not majors.is_empty() else "minor"
	var placed_total: int = 0
	for a in anchors:
		var lm: Dictionary = _pick_weighted_landmark(pool, placed_counts, rng)
		if lm.is_empty():
			continue
		var base_arr: Array = lm.get("base_cells", [3, 2]) as Array
		var bw: int = maxi(1, int(base_arr[0]))
		var bh: int = maxi(1, int(base_arr[1]))
		var px: int = clampi(a.x - bw / 2, 5, _width - 5 - bw)
		var py: int = clampi(a.y - bh / 2, 7, _height - 5 - bh)
		var lm_rect := Rect2i(px, py, bw, bh)
		if not _has_size_aware_feature_spacing(lm_rect, tier):
			continue
		if not _can_place_landmark_at(px, py, bw, bh, pond_set, 3):
			continue
		_place_landmark_node(lm, px, py, atlas_source_tex, rng)
		_center_feature_rects.append({"rect": lm_rect, "tier": tier})
		var lid: String = String(lm.get("id", ""))
		placed_counts[lid] = int(placed_counts.get(lid, 0)) + 1
		placed_total += 1
	return placed_total


func _ensure_default_spawn_clear() -> void:
	## Ensures SpawnPoints/Default is not inside an interior mesa, landmark, or water basin
	## when a combat archetype places structural cover near the center of the room.
	if not is_instance_valid(spawn_points_container):
		return
	var default_marker := spawn_points_container.get_node_or_null("Default") as Marker2D
	if default_marker == null:
		return

	var pond_set: Dictionary = {}
	for pc in _last_pond_cells:
		pond_set[pc] = true

	var start_cell := Vector2i(
		int(floor(default_marker.position.x / float(TILE_SIZE))),
		int(floor(default_marker.position.y / float(TILE_SIZE)))
	)
	if _is_spawn_cell_clear(start_cell, pond_set):
		return

	var visited: Dictionary = {start_cell: true}
	var queue: Array[Vector2i] = [start_cell]
	var head: int = 0
	var fallback_cell := Vector2i(-1, -1)
	var dirs: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if _is_spawn_cell_clear(cur, pond_set):
			if _has_clear_neighbor_ring(cur, pond_set):
				default_marker.position = _cell_to_world_center(cur)
				return
			if fallback_cell == Vector2i(-1, -1):
				fallback_cell = cur
		for d in dirs:
			var nxt: Vector2i = cur + d
			if nxt.x < 1 or nxt.x >= _width - 1 or nxt.y < 1 or nxt.y >= _height - 1:
				continue
			if visited.has(nxt):
				continue
			visited[nxt] = true
			queue.append(nxt)

	if fallback_cell != Vector2i(-1, -1):
		default_marker.position = _cell_to_world_center(fallback_cell)


func _is_spawn_cell_clear(cell: Vector2i, pond_set: Dictionary) -> bool:
	return (
		_get_cell(cell.x, cell.y) == Cell.FLOOR
		and not _last_wall_cells.has(cell)
		and not _landmark_blocked_cells.has(cell)
		and not pond_set.has(cell)
	)


func _has_clear_neighbor_ring(cell: Vector2i, pond_set: Dictionary) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if not _is_spawn_cell_clear(cell + Vector2i(dx, dy), pond_set):
				return false
	return true


func _cells_bounding_rect(cells: Array[Vector2i]) -> Rect2i:
	var min_x: int = 999999
	var max_x: int = -999999
	var min_y: int = 999999
	var max_y: int = -999999
	for c in cells:
		min_x = mini(min_x, c.x)
		max_x = maxi(max_x, c.x)
		min_y = mini(min_y, c.y)
		max_y = maxi(max_y, c.y)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _has_size_aware_feature_spacing(rect: Rect2i, tier: String) -> bool:
	## Enforces larger separation between big cave formations (mesas / 64x96+ landmarks)
	## while allowing smaller features closer if ever introduced.
	var my_area: int = rect.size.x * rect.size.y
	for entry in _center_feature_rects:
		var other: Rect2i = entry["rect"] as Rect2i
		var other_tier: String = String(entry["tier"])
		var other_area: int = other.size.x * other.size.y
		var req_gap: int = 3
		if tier == "mesa" or other_tier == "mesa":
			req_gap = 6
		elif tier == "major" and other_tier == "major":
			req_gap = 6 if (my_area >= 8 or other_area >= 8) else 5

		var expanded := Rect2i(
			other.position.x - req_gap,
			other.position.y - req_gap,
			other.size.x + req_gap * 2,
			other.size.y + req_gap * 2
		)
		if rect.intersects(expanded):
			return false
	return true


func _collect_door_lane_void_cells(wall_cells: Dictionary, floor_cells_set: Dictionary) -> Array[Vector2i]:
	## Collects exterior corridor cells (and their 1-cell flanking wall borders) leading out of
	## doorway openings so FloorLayer paints ground beneath door exits and corridor rim margins.
	var seen: Dictionary = {}
	var out: Array[Vector2i] = []
	for raw_door in _door_openings:
		if not (raw_door is Dictionary):
			continue
		var door: Dictionary = raw_door as Dictionary
		var dir_str: String = String(door.get("dir", ""))
		var cells: Array = door.get("cells", []) as Array
		for raw_c in cells:
			var c: Vector2i = raw_c as Vector2i
			var lane: Array[Vector2i] = []
			if dir_str == "NORTH":
				for y in range(0, c.y + 1):
					lane.append(Vector2i(c.x, y))
					lane.append(Vector2i(c.x - 1, y))
					lane.append(Vector2i(c.x + 1, y))
			elif dir_str == "SOUTH":
				for y in range(c.y, _height):
					lane.append(Vector2i(c.x, y))
					lane.append(Vector2i(c.x - 1, y))
					lane.append(Vector2i(c.x + 1, y))
			elif dir_str == "WEST":
				for x in range(0, c.x + 1):
					lane.append(Vector2i(x, c.y))
					lane.append(Vector2i(x, c.y - 1))
					lane.append(Vector2i(x, c.y + 1))
			elif dir_str == "EAST":
				for x in range(c.x, _width):
					lane.append(Vector2i(x, c.y))
					lane.append(Vector2i(x, c.y - 1))
					lane.append(Vector2i(x, c.y + 1))
			for lc in lane:
				if lc.x < 0 or lc.x >= _width or lc.y < 0 or lc.y >= _height:
					continue
				if not floor_cells_set.has(lc) and not wall_cells.has(lc) and not seen.has(lc):
					seen[lc] = true
					out.append(lc)
	return out


func _landmark_meets_min_threshold(lm: Dictionary, min_h_px: int, min_area_px: int) -> bool:
	if String(lm.get("type", "atlas")) == "tall_column":
		var min_seg: int = maxi(3, int(lm.get("min_segments", 4)))
		var max_seg: int = maxi(min_seg, int(lm.get("max_segments", min_seg)))
		var max_h: int = 32 + maxi(0, max_seg - 2) * 24 + 32
		return max_h >= min_h_px and (32 * max_h) >= min_area_px
	var tiles_arr: Array = lm.get("atlas_tiles", [2, 3]) as Array
	var vw: int = maxi(1, int(tiles_arr[0])) * 32
	var vh: int = maxi(1, int(tiles_arr[1])) * 32
	return vh >= min_h_px and (vw * vh) >= min_area_px


func _pick_weighted_landmark(pool: Array[Dictionary], placed_counts: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var valid: Array[Dictionary] = []
	var total: float = 0.0
	for lm in pool:
		var lid: String = String(lm.get("id", ""))
		var max_count: int = int(lm.get("max_per_room", 0))
		if max_count > 0 and int(placed_counts.get(lid, 0)) >= max_count:
			continue
		var w: float = maxf(0.0, float(lm.get("weight", 1.0)))
		if w <= 0.0:
			continue
		valid.append(lm)
		total += w
	if valid.is_empty():
		return {}
	var roll: float = rng.randf_range(0.0, total)
	var acc: float = 0.0
	for lm in valid:
		acc += maxf(0.0, float(lm.get("weight", 1.0)))
		if roll < acc:
			return lm
	return valid[valid.size() - 1]


func _can_place_landmark_at(x0: int, y0: int, bw: int, bh: int, pond_set: Dictionary, clearance: int) -> bool:
	for y in range(y0 - clearance, y0 + bh + clearance):
		for x in range(x0 - clearance, x0 + bw + clearance):
			var c := Vector2i(x, y)
			if _get_cell(c.x, c.y) != Cell.FLOOR:
				return false
			if _protected_cells.has(c) or pond_set.has(c) or _landmark_blocked_cells.has(c):
				return false
	return true


func _place_landmark_node(lm: Dictionary, x0: int, y0: int, atlas_source_tex: Texture2D, rng: RandomNumberGenerator) -> void:
	var base_arr: Array = lm.get("base_cells", [3, 2]) as Array
	var bw: int = maxi(1, int(base_arr[0]))
	var bh: int = maxi(1, int(base_arr[1]))

	for y in range(y0, y0 + bh):
		for x in range(x0, x0 + bw):
			var c := Vector2i(x, y)
			_protected_cells[c] = true
			_landmark_blocked_cells[c] = true

	var node := Node2D.new()
	node.name = "Landmark_%s_%d_%d" % [String(lm.get("id", "rock")), x0, y0]
	node.position = Vector2(
		(float(x0) + float(bw) * 0.5) * float(TILE_SIZE),
		float(y0 + bh) * float(TILE_SIZE) - 2.0
	)
	var mat := _get_landmark_material()

	if String(lm.get("type", "atlas")) == "tall_column":
		var min_seg: int = maxi(4, int(lm.get("min_segments", 4)))
		var max_seg: int = maxi(min_seg, int(lm.get("max_segments", 5)))
		var seg_count: int = rng.randi_range(min_seg, max_seg)
		var head_c: Array = lm.get("head_coords", [10, 3]) as Array
		var shaft_c: Array = lm.get("shaft_coords", [10, 3]) as Array
		var base_c: Array = lm.get("base_coords", [10, 4]) as Array
		var mid_count: int = maxi(1, seg_count - 2)
		var total_h: float = 32.0 + float(mid_count) * 24.0 + 32.0
		var cur_y: float = -total_h + 2.0

		var regions: Array[Rect2] = [
			Rect2(float(int(head_c[0]) * 32), float(int(head_c[1]) * 32), 32.0, 32.0),
		]
		for _m in range(mid_count):
			regions.append(Rect2(float(int(shaft_c[0]) * 32), float(int(shaft_c[1]) * 32 + 8), 32.0, 24.0))
		regions.append(Rect2(float(int(base_c[0]) * 32), float(int(base_c[1]) * 32), 32.0, 32.0))

		for reg in regions:
			var seg_tex := AtlasTexture.new()
			seg_tex.atlas = atlas_source_tex
			seg_tex.region = reg
			var seg_spr := Sprite2D.new()
			seg_spr.texture = seg_tex
			seg_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			seg_spr.centered = false
			seg_spr.offset = Vector2(-16.0, cur_y)
			if mat != null:
				seg_spr.material = mat
			node.add_child(seg_spr)
			cur_y += reg.size.y
	else:
		var coords_arr: Array = lm.get("atlas_coords", [0, 0]) as Array
		var tiles_arr: Array = lm.get("atlas_tiles", [2, 3]) as Array
		var col: int = int(coords_arr[0])
		var row: int = int(coords_arr[1])
		var tw: int = maxi(1, int(tiles_arr[0]))
		var th: int = maxi(1, int(tiles_arr[1]))
		var region := Rect2(float(col * 32), float(row * 32), float(tw * 32), float(th * 32))
		var atlas_tex := AtlasTexture.new()
		atlas_tex.atlas = atlas_source_tex
		atlas_tex.region = region

		var spr := Sprite2D.new()
		spr.texture = atlas_tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = false
		spr.offset = Vector2(-region.size.x * 0.5, -region.size.y + 2.0)
		if mat != null:
			spr.material = mat
		node.add_child(spr)

	# Ground-contact shadow ellipse so the landmark sits naturally on the cavern floor.
	var shadow := Polygon2D.new()
	shadow.z_index = -1
	shadow.color = Color(0.05, 0.04, 0.06, 0.42)
	var rx: float = float(bw * TILE_SIZE) * 0.56
	var ry: float = maxf(6.0, float(bh * TILE_SIZE) * 0.28)
	var pts := PackedVector2Array()
	for i in range(16):
		var ang: float = float(i) * TAU / 16.0
		pts.append(Vector2(cos(ang) * rx, sin(ang) * ry - 2.0))
	shadow.polygon = pts
	node.add_child(shadow)

	var body := StaticBody2D.new()
	body.name = "StaticBody2D"
	body.collision_layer = 1
	body.collision_mask = 0
	var col_shape := CollisionShape2D.new()
	col_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(float(bw * TILE_SIZE) - 4.0, float(bh * TILE_SIZE) - 2.0)
	col_shape.shape = rect
	col_shape.position = Vector2(0.0, -float(bh * TILE_SIZE) * 0.5 + 2.0)
	body.add_child(col_shape)
	node.add_child(body)

	props_container.add_child(node)


func _get_landmark_material() -> ShaderMaterial:
	if _landmark_material != null:
		return _landmark_material
	if not ResourceLoader.exists(LANDMARK_SHADER_PATH):
		return null
	var sh: Shader = load(LANDMARK_SHADER_PATH) as Shader
	if sh == null:
		return null
	_landmark_material = ShaderMaterial.new()
	_landmark_material.shader = sh
	return _landmark_material


func _spawn_props(rng: RandomNumberGenerator) -> void:
	if _zone == null or _floor_cells_list.is_empty():
		return

	var zone_cfg: ZoneConfigScript = _zone.get_zone_config()
	if zone_cfg != null:
		var layout: Dictionary = {
			"floor_cells": _floor_cells_list,
			"floor_cells_set": _last_floor_cells_set,
			"wall_cells": _last_wall_cells,
			"protected_cells": _protected_cells,
			"pond_cells": _last_pond_cells,
			"door_openings": _door_openings,
			"room_type": _get_room_type_key(),
			"theme_id": _subzone.theme_id if _subzone != null else "",
			"depth": maxi(1, DungeonManager.current_floor),
			"portal_cell": _get_portal_cell(),
			"tile_size": TILE_SIZE,
		}
		PropSolverScript.solve_and_spawn(zone_cfg, props_container, layout, rng)
		return

	if _zone.prop_scenes.is_empty():
		return
	var prop_count: int = rng.randi_range(4, 10)
	for _i in range(prop_count):
		var cell: Vector2i = _floor_cells_list[rng.randi_range(0, _floor_cells_list.size() - 1)]
		if _protected_cells.has(cell):
			continue
		var prop_scene: PackedScene = _zone.prop_scenes[rng.randi_range(0, _zone.prop_scenes.size() - 1)]
		if prop_scene == null:
			continue
		var prop_inst := prop_scene.instantiate() as Node2D
		if prop_inst != null:
			prop_inst.position = _cell_to_world_center(cell)
			props_container.add_child(prop_inst)


func _setup_portals() -> void:
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.FLOOR_EXIT:
		var center_pos: Vector2 = _cell_to_world_center(_find_nearest_floor_cell(Vector2i(_width / 2, _height / 2)))
		var next_floor_num: int = DungeonManager.current_floor + 1
		var floor_label: String = "Enter Floor %d" % next_floor_num
		var portal: Area2D = _spawn_portal("NextFloorPortal", center_pos, "", "Default", floor_label, true)
		portal.set("is_internal_portal", true)
		portal.set("interact_verb", floor_label)
	elif _subzone.room_type == SubzoneNodeDataScript.RoomType.BOSS:
		var center_pos: Vector2 = _cell_to_world_center(_find_nearest_floor_cell(Vector2i(_width / 2, _height / 2)))
		var next_zone_label: String = "Return to Town"
		var target_path: String = "res://world/village/village.tscn"
		var next_biome: ZoneBiomeDataScript = _zone.next_zone if _zone != null else null
		if next_biome != null:
			next_zone_label = "Enter %s" % next_biome.display_name
			target_path = ""
		var visible_now: bool = _subzone.boss_defeated
		var boss_portal: Area2D = _spawn_portal("NextZonePortal", center_pos + Vector2(0, -48), target_path, "DungeonExit", next_zone_label, visible_now)
		if next_biome != null:
			boss_portal.set("target_biome_zone", next_biome)
			var biome_col: Color = _get_biome_portal_color(next_biome)
			var glow := boss_portal.get_node_or_null("Glow") as Sprite2D
			if is_instance_valid(glow):
				glow.modulate = Color(biome_col.r, biome_col.g, biome_col.b, 0.92)


func _spawn_portal(portal_name: String, pos: Vector2, target_zone_path: String, spawn_name: String, label_text: String, active_now: bool) -> Area2D:
	var portal := Area2D.new()
	portal.name = portal_name
	portal.position = pos
	portal.script = ZonePortalScript
	portal.set("target_zone_path", target_zone_path)
	portal.set("target_spawn_name", spawn_name)
	portal.set("interact_verb", label_text)
	portal.visible = active_now
	portal.monitoring = active_now

	var glow := Sprite2D.new()
	glow.name = "Glow"
	glow.z_index = -1
	glow.scale = Vector2(1.25, 1.25)
	glow.texture = PortalGlowTexture
	if portal_name == "ReturnToTownPortal":
		glow.modulate = Color(0.55, 0.85, 1.0, 0.88)
	elif portal_name == "NextZonePortal":
		glow.modulate = Color(1.0, 0.82, 0.48, 0.90)
	else:
		glow.modulate = Color(0.84, 0.56, 1.0, 0.88)
	portal.add_child(glow)

	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = PortalTexture
	sprite.script = PortalSwirlScript
	portal.add_child(sprite)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(24, 24)
	col.shape = shape
	portal.add_child(col)

	portals_container.add_child(portal)
	return portal


func _spawn_directional_door(dir: StringName, world_pos: Vector2) -> void:
	var door := Area2D.new()
	door.name = "Door_" + String(dir)
	door.position = world_pos
	door.script = DirectionalDoorScript
	door.set("direction", dir)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	if dir == SubzoneNodeDataScript.DIR_NORTH or dir == SubzoneNodeDataScript.DIR_SOUTH:
		shape.size = Vector2(32, 18)
	else:
		shape.size = Vector2(18, 32)
	col.shape = shape
	door.add_child(col)

	doors_container.add_child(door)


func _spawn_door_barrier(dir: StringName, world_pos: Vector2) -> void:
	var barrier := BossSealBarrierScript.new()
	barrier.setup(dir, world_pos)
	barriers_container.add_child(barrier)


func _create_spawn_marker(marker_name: String, world_pos: Vector2) -> void:
	var marker := Marker2D.new()
	marker.name = marker_name
	marker.position = world_pos
	spawn_points_container.add_child(marker)


func _find_nearest_floor_cell(target: Vector2i) -> Vector2i:
	if _get_cell(target.x, target.y) == Cell.FLOOR:
		return target
	var best: Vector2i = target
	var best_dist: int = 999999
	for y in range(_height):
		for x in range(_width):
			if _get_cell(x, y) == Cell.FLOOR:
				var d: int = absi(x - target.x) + absi(y - target.y)
				if d < best_dist:
					best_dist = d
					best = Vector2i(x, y)
	return best


func _mark_protected_radius(center: Vector2i, radius: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			_protected_cells[Vector2i(center.x + dx, center.y + dy)] = true


func _cell_to_world_center(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * TILE_SIZE, (cell.y + 0.5) * TILE_SIZE)


func _cell_to_door_world(threshold_cell: Vector2i, dir: StringName) -> Vector2:
	if dir == SubzoneNodeDataScript.DIR_NORTH or dir == SubzoneNodeDataScript.DIR_SOUTH:
		return Vector2((threshold_cell.x + 1.0) * TILE_SIZE, (threshold_cell.y + 0.5) * TILE_SIZE)
	return Vector2((threshold_cell.x + 0.5) * TILE_SIZE, (threshold_cell.y + 1.0) * TILE_SIZE)


func _populate_subzone_enemies(rng: RandomNumberGenerator) -> void:
	if not _subzone.enemies_initialized:
		_build_initial_enemy_list(rng)
		_subzone.enemies_initialized = true

	if _subzone.remaining_enemies_data.is_empty():
		_subzone.cleared = true
		return

	for entry in _subzone.remaining_enemies_data:
		_spawn_enemy_entry(entry)


func _build_initial_enemy_list(rng: RandomNumberGenerator) -> void:
	var groups: Array[EncounterGroupDataScript] = _resolve_encounter_groups()
	if groups.is_empty() or _floor_cells_list.is_empty():
		return

	var blocked: Dictionary = _collect_blocked_spawn_cells()
	var strict_cells: Array[Vector2i] = []
	var fallback_cells: Array[Vector2i] = []
	for cell in _floor_cells_list:
		if _is_cell_open_for_enemy(cell, blocked, true):
			strict_cells.append(cell)
		elif _is_cell_open_for_enemy(cell, blocked, false):
			fallback_cells.append(cell)
	var safe_cells: Array[Vector2i] = strict_cells if not strict_cells.is_empty() else fallback_cells
	if safe_cells.is_empty():
		return

	var floor_num: int = maxi(1, DungeonManager.current_floor)
	var pack_count: int = 1 if _subzone.room_type == SubzoneNodeDataScript.RoomType.ENTRANCE else (
		2 if floor_num == 1 else (rng.randi_range(2, 3) if floor_num == 2 else rng.randi_range(2, 4))
	)
	var spawn_idx: int = 0
	var used_cells: Dictionary = {}
	var pack_centers: Array[Vector2i] = []

	for p_idx in range(pack_count):
		var group: EncounterGroupDataScript = groups[rng.randi_range(0, groups.size() - 1)]
		var min_pack_dist: int = maxi(4, group.min_pack_spacing_tiles)
		var pack_center: Vector2i = _pick_spaced_pack_center(safe_cells, pack_centers, used_cells, min_pack_dist, rng)
		pack_centers.append(pack_center)
		var pack_id := StringName("pack_%d" % (p_idx + 1))
		var member_spacing: int = maxi(1, group.min_member_spacing_tiles)

		for slot in group.slots:
			if slot == null or slot.enemy_scene == null:
				continue
			var count: int = rng.randi_range(maxi(1, slot.min_count), maxi(slot.min_count, slot.max_count))
			var ring: Vector2i = slot.get_spawn_ring_tiles()
			for _c in range(count):
				var offset_cell: Vector2i = _pick_role_enemy_cell(
					pack_center, ring.x, ring.y, member_spacing,
					blocked, used_cells, safe_cells, rng
				)
				used_cells[offset_cell] = true
				var jitter := Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0)) if _is_cell_open_for_enemy(offset_cell, blocked, true) else Vector2.ZERO
				var world_pos: Vector2 = _cell_to_world_center(offset_cell) + jitter

				var tier: int = slot.forced_tier if slot.forced_tier >= 0 else int(EnemyVariantApplierScript.roll_tier_for_zone(_zone, rng))
				var base_var: EnemyVariantDataScript = EnemyVariantApplierScript.pick_variant_for_zone(_zone, rng)
				var var_path: String = base_var.resource_path if base_var != null else ""

				var patrol_r: float = _pick_patrol_radius_for_role(slot.role_tag, rng)

				spawn_idx += 1
				_subzone.remaining_enemies_data.append({
					"spawn_uid": StringName("e_%d" % spawn_idx),
					"scene_path": slot.enemy_scene.resource_path,
					"pos": world_pos,
					"home_pos": world_pos,
					"tier": tier,
					"variant_path": var_path,
					"pack_id": pack_id,
					"role_tag": int(slot.role_tag),
					"patrol_radius": patrol_r,
				})

	var current_floor: int = maxi(1, DungeonManager.current_floor)
	if _zone != null and _zone.miniboss_spawn_chance > 0.0 and not _zone.miniboss_scenes.is_empty() and current_floor >= 2:
		if rng.randf() < _zone.miniboss_spawn_chance:
			var mb_scene: PackedScene = _zone.miniboss_scenes[rng.randi_range(0, _zone.miniboss_scenes.size() - 1)]
			if mb_scene != null:
				var mb_pool: Array[Vector2i] = []
				for c in safe_cells:
					if not used_cells.has(c) and _is_cell_8way_open(c, blocked) and _is_cell_spaced_from_used(c, used_cells, 2):
						mb_pool.append(c)
				if mb_pool.is_empty():
					mb_pool = safe_cells
				var mb_cell: Vector2i = mb_pool[rng.randi_range(0, mb_pool.size() - 1)]
				used_cells[mb_cell] = true
				var mb_world: Vector2 = _cell_to_world_center(mb_cell)
				var base_var: EnemyVariantDataScript = EnemyVariantApplierScript.pick_variant_for_zone(_zone, rng)
				spawn_idx += 1
				_subzone.remaining_enemies_data.append({
					"spawn_uid": StringName("mb_%d" % spawn_idx),
					"scene_path": mb_scene.resource_path,
					"pos": mb_world,
					"home_pos": mb_world,
					"tier": int(EnemyVariantDataScript.Tier.MINI_BOSS),
					"variant_path": base_var.resource_path if base_var != null else "",
					"pack_id": &"miniboss_roam",
					"role_tag": int(EncounterSlotScript.RoleTag.MINI_BOSS),
					"patrol_radius": 32.0,
				})


func _resolve_encounter_groups() -> Array[EncounterGroupDataScript]:
	var candidates: Array[EncounterGroupDataScript] = []
	if _zone != null and not _zone.encounter_groups.is_empty():
		for g in _zone.encounter_groups:
			if g is EncounterGroupDataScript:
				candidates.append(g as EncounterGroupDataScript)

	if candidates.is_empty():
		var dir := DirAccess.open(ENCOUNTERS_DIR)
		if dir != null:
			var fallback_all: Array[EncounterGroupDataScript] = []
			dir.list_dir_begin()
			var file_name: String = dir.get_next()
			while not file_name.is_empty():
				if not dir.current_is_dir() and file_name.ends_with(".tres"):
					var grp := load(ENCOUNTERS_DIR + file_name) as EncounterGroupDataScript
					if grp != null:
						fallback_all.append(grp)
						if _matches_zone_tags(grp):
							candidates.append(grp)
				file_name = dir.get_next()
			dir.list_dir_end()
			if candidates.is_empty():
				candidates = fallback_all

	if candidates.is_empty():
		return candidates

	var floor_num: int = maxi(1, DungeonManager.current_floor)
	var floor_matched: Array[EncounterGroupDataScript] = []
	for grp in candidates:
		if floor_num >= grp.min_floor and floor_num <= grp.max_floor:
			floor_matched.append(grp)
	return floor_matched if not floor_matched.is_empty() else candidates


func _matches_zone_tags(grp: EncounterGroupDataScript) -> bool:
	if _zone == null or _zone.biome_tags.is_empty():
		return true
	for tag in grp.biome_tags:
		if tag in _zone.biome_tags:
			return true
	return false


func _spawn_enemy_entry(entry: Dictionary) -> void:
	var scene_path: String = str(entry.get("scene_path", ""))
	if scene_path.is_empty():
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return
	var enemy := packed.instantiate() as Node2D
	if enemy == null:
		return
	enemy.position = entry.get("pos", Vector2.ZERO) as Vector2
	entities_container.add_child(enemy)

	var tier: int = int(entry.get("tier", 0))
	if tier > int(EnemyVariantDataScript.Tier.NORMAL):
		var var_path: String = str(entry.get("variant_path", ""))
		var base_var: EnemyVariantDataScript = load(var_path) as EnemyVariantDataScript if not var_path.is_empty() else null
		if base_var != null:
			EnemyVariantApplierScript.apply_tier_and_variant(enemy, base_var, tier as EnemyVariantDataScript.Tier)

	if enemy.has_method("configure_room_context"):
		enemy.call("configure_room_context", _nav_grid, entry)

	var spawn_uid: StringName = StringName(entry.get("spawn_uid", &""))
	if enemy.has_signal("defeated"):
		enemy.connect("defeated", _on_subzone_enemy_defeated.bind(spawn_uid))


func _on_subzone_enemy_defeated(spawn_uid: StringName) -> void:
	if _subzone != null:
		_subzone.mark_enemy_defeated(spawn_uid)


func _is_near_any_door_or_spawn(cell: Vector2i, min_tiles: int) -> bool:
	var min_sq: int = min_tiles * min_tiles
	if _protected_cells.has(cell):
		return true
	for door_cell in _door_cells.values():
		var d: Vector2i = cell - (door_cell as Vector2i)
		if d.x * d.x + d.y * d.y < min_sq:
			return true
	return false


func _pick_nearby_floor_cell(center: Vector2i, radius: int, rng: RandomNumberGenerator) -> Vector2i:
	for _attempt in range(10):
		var c := Vector2i(
			center.x + rng.randi_range(-radius, radius),
			center.y + rng.randi_range(-radius, radius)
		)
		if _get_cell(c.x, c.y) == Cell.FLOOR and not _protected_cells.has(c):
			return c
	return center


func _collect_blocked_spawn_cells() -> Dictionary:
	var blocked: Dictionary = {}
	for c in _protected_cells.keys():
		blocked[c] = true
	for c in _last_wall_cells.keys():
		blocked[c] = true
	for c in _landmark_blocked_cells.keys():
		blocked[c] = true
	for pc in _last_pond_cells:
		blocked[pc] = true
	if is_instance_valid(wall_layer):
		for cell in wall_layer.get_used_cells():
			var td := wall_layer.get_cell_tile_data(cell)
			if td != null and td.get_collision_polygons_count(0) > 0:
				blocked[cell] = true
	if is_instance_valid(water_layer):
		for cell in water_layer.get_used_cells():
			blocked[cell] = true
	if is_instance_valid(props_container):
		for prop in props_container.get_children():
			if not is_instance_valid(prop) or not (prop is Node2D):
				continue
			var col_shape := prop.get_node_or_null("StaticBody2D/CollisionShape2D") as CollisionShape2D
			if col_shape != null and not col_shape.disabled:
				var p_cell := Vector2i(floori((prop as Node2D).position.x / TILE_SIZE), floori((prop as Node2D).position.y / TILE_SIZE))
				blocked[p_cell] = true
	return blocked


func _is_cell_open_for_enemy(cell: Vector2i, blocked: Dictionary, require_all_cardinals: bool) -> bool:
	if _get_cell(cell.x, cell.y) != Cell.FLOOR:
		return false
	if blocked.has(cell) or _is_near_any_door_or_spawn(cell, 8):
		return false
	# Always require the tile immediately north to be non-blocking so body/visual never clips into south-facing walls.
	var north := cell + Vector2i(0, -1)
	if _get_cell(north.x, north.y) != Cell.FLOOR or blocked.has(north):
		return false
	if require_all_cardinals:
		for d in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var nb: Vector2i = cell + d
			if _get_cell(nb.x, nb.y) != Cell.FLOOR or blocked.has(nb):
				return false
	return _is_world_pos_physics_clear(_cell_to_world_center(cell), 8.0)


func _is_cell_8way_open(cell: Vector2i, blocked: Dictionary) -> bool:
	if not _is_cell_open_for_enemy(cell, blocked, true):
		return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nb := cell + Vector2i(dx, dy)
			if _get_cell(nb.x, nb.y) != Cell.FLOOR or blocked.has(nb):
				return false
	return _is_world_pos_physics_clear(_cell_to_world_center(cell), 13.0)


func _is_world_pos_physics_clear(local_pos: Vector2, radius: float) -> bool:
	if not is_inside_tree() or get_world_2d() == null:
		return true
	var space := get_world_2d().direct_space_state
	if space == null:
		return true
	var circle := CircleShape2D.new()
	circle.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, to_global(local_pos + Vector2(0.0, -6.0)))
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hits := space.intersect_shape(query, 1)
	return hits.is_empty()


func _pick_nearby_enemy_cell(
	center: Vector2i,
	radius: int,
	blocked: Dictionary,
	used_cells: Dictionary,
	safe_cells: Array[Vector2i],
	rng: RandomNumberGenerator
) -> Vector2i:
	for _attempt in range(16):
		var c := Vector2i(
			center.x + rng.randi_range(-radius, radius),
			center.y + rng.randi_range(-radius, radius)
		)
		if not used_cells.has(c) and _is_cell_open_for_enemy(c, blocked, true):
			return c
	for _attempt in range(12):
		var c := Vector2i(
			center.x + rng.randi_range(-radius, radius),
			center.y + rng.randi_range(-radius, radius)
		)
		if not used_cells.has(c) and _is_cell_open_for_enemy(c, blocked, false):
			return c
	for c in safe_cells:
		if not used_cells.has(c):
			return c
	return center


func _build_nav_grid() -> void:
	_nav_grid = RoomNavGridScript.new()
	var blocked_ground: Dictionary = {}
	var blocked_flying: Dictionary = {}
	for c in _last_wall_cells.keys():
		blocked_ground[c] = true
		blocked_flying[c] = true
	for c in _landmark_blocked_cells.keys():
		blocked_ground[c] = true
		blocked_flying[c] = true
	if is_instance_valid(wall_layer):
		for cell in wall_layer.get_used_cells():
			var td := wall_layer.get_cell_tile_data(cell)
			if td != null and td.get_collision_polygons_count(0) > 0:
				blocked_ground[cell] = true
				blocked_flying[cell] = true
	for pc in _last_pond_cells:
		blocked_ground[pc] = true
	if is_instance_valid(water_layer):
		for cell in water_layer.get_used_cells():
			blocked_ground[cell] = true
	if is_instance_valid(props_container):
		for prop in props_container.get_children():
			if not is_instance_valid(prop) or not (prop is Node2D):
				continue
			var col_shape := prop.get_node_or_null("StaticBody2D/CollisionShape2D") as CollisionShape2D
			if col_shape != null and not col_shape.disabled:
				var p_cell := Vector2i(
					floori((prop as Node2D).position.x / TILE_SIZE),
					floori((prop as Node2D).position.y / TILE_SIZE)
				)
				blocked_ground[p_cell] = true
	_nav_grid.build(_width, _height, TILE_SIZE, _last_floor_cells_set, blocked_ground, blocked_flying)


func _pick_spaced_pack_center(
	safe_cells: Array[Vector2i],
	existing_centers: Array[Vector2i],
	used_cells: Dictionary,
	min_dist_tiles: int,
	rng: RandomNumberGenerator
) -> Vector2i:
	for required_dist in [min_dist_tiles, maxi(4, int(min_dist_tiles * 0.7)), 4, 0]:
		var req_sq: int = required_dist * required_dist
		var candidates: Array[Vector2i] = []
		for c in safe_cells:
			if used_cells.has(c):
				continue
			var ok: bool = true
			for prev in existing_centers:
				var d: Vector2i = c - prev
				if d.x * d.x + d.y * d.y < req_sq:
					ok = false
					break
			if ok:
				candidates.append(c)
		if not candidates.is_empty():
			return candidates[rng.randi_range(0, candidates.size() - 1)]
	return safe_cells[rng.randi_range(0, safe_cells.size() - 1)]


func _is_cell_spaced_from_used(cell: Vector2i, used_cells: Dictionary, min_spacing: int) -> bool:
	if min_spacing <= 0:
		return true
	for used_v in used_cells.keys():
		var u: Vector2i = used_v as Vector2i
		if maxi(absi(cell.x - u.x), absi(cell.y - u.y)) < min_spacing:
			return false
	return true


func _pick_role_enemy_cell(
	center: Vector2i,
	min_ring: int,
	max_ring: int,
	member_spacing: int,
	blocked: Dictionary,
	used_cells: Dictionary,
	safe_cells: Array[Vector2i],
	rng: RandomNumberGenerator
) -> Vector2i:
	var r_min: int = maxi(0, min_ring)
	var r_max: int = maxi(r_min, max_ring)
	var ring_strict: Array[Vector2i] = []
	var ring_relaxed: Array[Vector2i] = []
	for dy in range(-r_max, r_max + 1):
		for dx in range(-r_max, r_max + 1):
			var cheb: int = maxi(absi(dx), absi(dy))
			if cheb < r_min or cheb > r_max:
				continue
			var c: Vector2i = center + Vector2i(dx, dy)
			if used_cells.has(c):
				continue
			if _is_cell_open_for_enemy(c, blocked, true):
				if _is_cell_spaced_from_used(c, used_cells, member_spacing):
					ring_strict.append(c)
				else:
					ring_relaxed.append(c)
			elif _is_cell_open_for_enemy(c, blocked, false) and _is_cell_spaced_from_used(c, used_cells, member_spacing):
				ring_relaxed.append(c)
	if not ring_strict.is_empty():
		return ring_strict[rng.randi_range(0, ring_strict.size() - 1)]
	if not ring_relaxed.is_empty():
		return ring_relaxed[rng.randi_range(0, ring_relaxed.size() - 1)]
	return _pick_nearby_enemy_cell(center, r_max + 2, blocked, used_cells, safe_cells, rng)


func _pick_patrol_radius_for_role(role_tag: int, rng: RandomNumberGenerator) -> float:
	match role_tag:
		EncounterSlotScript.RoleTag.FRONTLINE, EncounterSlotScript.RoleTag.MINI_BOSS:
			return rng.randf_range(24.0, 38.0)
		EncounterSlotScript.RoleTag.RANGED:
			return rng.randf_range(34.0, 52.0)
		EncounterSlotScript.RoleTag.SWARMER, EncounterSlotScript.RoleTag.ELEMENTAL_THREAT:
			return rng.randf_range(44.0, 68.0)
	return rng.randf_range(32.0, 56.0)


func _setup_boss_arena() -> void:
	if _subzone.boss_defeated:
		_set_doors_locked(false)
		_reveal_boss_exit_portals()
		return

	call_deferred("_spawn_boss_in_arena", true)

	var trigger := Area2D.new()
	trigger.name = "BossArenaTrigger"
	trigger.collision_layer = 0
	trigger.collision_mask = 2

	var arena_center: Vector2 = _cell_to_world_center(_find_nearest_floor_cell(Vector2i(_width / 2, _height / 2)))
	trigger.position = arena_center

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(maxi(160, (_width - 4) * TILE_SIZE), maxi(120, (_height - 4) * TILE_SIZE))
	col.shape = shape
	trigger.add_child(col)

	trigger.body_entered.connect(_on_boss_arena_entered.bind(trigger.get_instance_id()), CONNECT_ONE_SHOT)
	add_child(trigger)


func _on_boss_arena_entered(body: Node2D, trigger_id: int) -> void:
	if not (body is PlayerScript) or (body as PlayerScript).is_dead():
		return
	var trigger_obj := instance_from_id(trigger_id) as Area2D
	if is_instance_valid(trigger_obj):
		trigger_obj.set_deferred("monitoring", false)

	_play_boss_intro_cinematic(body as PlayerScript)


func _set_entities_frozen(frozen: bool) -> void:
	if not is_instance_valid(entities_container):
		return
	for child in entities_container.get_children():
		if is_instance_valid(child):
			child.set_physics_process(not frozen)


func _play_boss_intro_cinematic(player: PlayerScript) -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	var main_node: Node = tree.current_scene if tree != null else null

	DungeonManager.set_boss_fight_active(true)
	for door in doors_container.get_children():
		if door is Area2D:
			(door as Area2D).set_deferred("monitoring", false)

	if is_instance_valid(player):
		player.set_input_enabled(false)
	_set_entities_frozen(true)

	# Wait briefly so room fade-in completes before camera pan begins
	await tree.create_timer(0.24).timeout
	if not is_inside_tree():
		return

	var boss_node: Node2D = null
	if is_instance_valid(entities_container):
		for child in entities_container.get_children():
			if is_instance_valid(child) and child.is_in_group("bosses") and child is Node2D:
				boss_node = child as Node2D
				break

	if is_instance_valid(boss_node) and is_instance_valid(main_node) and main_node.has_method("pan_camera_to"):
		await main_node.call("pan_camera_to", boss_node.global_position, 0.72)
		if not is_inside_tree():
			return
		await tree.create_timer(0.65).timeout
		if not is_inside_tree():
			return

	for barrier in barriers_container.get_children():
		if not is_inside_tree():
			return
		if barrier is BossSealBarrierScript:
			var b := barrier as BossSealBarrierScript
			if is_instance_valid(main_node) and main_node.has_method("pan_camera_to"):
				await main_node.call("pan_camera_to", b.global_position, 0.52)
				if not is_inside_tree():
					return
			b.play_seal_animation()
			await tree.create_timer(0.45).timeout

	if not is_inside_tree():
		return
	if is_instance_valid(main_node) and main_node.has_method("pan_camera_to_player"):
		await main_node.call("pan_camera_to_player", 0.58)
	if not is_inside_tree():
		return

	_set_entities_frozen(false)
	if is_instance_valid(player) and not player.is_dead():
		player.set_input_enabled(true)


func _spawn_boss_in_arena(start_frozen: bool = false) -> void:
	if not is_inside_tree() or not is_instance_valid(entities_container):
		return
	var boss_packed: PackedScene = _zone.boss_scene if (_zone != null and _zone.boss_scene != null) else FallbackBossScene
	var boss := boss_packed.instantiate() as Node2D
	if boss == null:
		_on_boss_defeated()
		return

	var blocked: Dictionary = _collect_blocked_spawn_cells()
	var center_cell := Vector2i(_width / 2, _height / 2)
	var boss_cell: Vector2i = _find_nearest_floor_cell(center_cell)
	if not _is_cell_8way_open(boss_cell, blocked):
		var best_dist: float = INF
		for c in _floor_cells_list:
			if _is_cell_8way_open(c, blocked):
				var d: float = Vector2(c - center_cell).length_squared()
				if d < best_dist:
					best_dist = d
					boss_cell = c
	boss.position = _cell_to_world_center(boss_cell)
	boss.add_to_group("bosses")
	if start_frozen:
		boss.set_physics_process(false)
	entities_container.add_child(boss)

	if _zone != null and _zone.zone_order == 2 and boss_packed.resource_path.ends_with("orc.tscn") and not _zone.primary_variants.is_empty():
		EnemyVariantApplierScript.apply_tier_and_variant(boss, _zone.primary_variants[0], EnemyVariantDataScript.Tier.ELITE)

	if boss.has_method("configure_room_context"):
		boss.call("configure_room_context", _nav_grid, {
			"home_pos": boss.position,
			"patrol_radius": 24.0,
			"pack_id": &"boss_arena",
			"role_tag": int(EncounterSlotScript.RoleTag.MINI_BOSS),
		})

	if boss.has_method("get_encounter_controller"):
		var ctrl: Variant = boss.call("get_encounter_controller")
		if ctrl is RefCounted and ctrl.has_signal("encounter_cleared"):
			_active_boss_controller = ctrl as RefCounted
			if not ctrl.is_connected("encounter_cleared", _on_slime_encounter_cleared):
				ctrl.connect("encounter_cleared", _on_slime_encounter_cleared, CONNECT_ONE_SHOT)
			return
	if boss.has_signal("defeated"):
		boss.connect("defeated", _on_boss_defeated, CONNECT_ONE_SHOT)


func _on_slime_encounter_cleared(_final_slime: Node) -> void:
	_active_boss_controller = null
	_on_boss_defeated()


func _on_boss_defeated() -> void:
	DungeonManager.on_boss_defeated()
	_reveal_boss_exit_portals()
	_play_boss_outro_cinematic()


func _play_boss_outro_cinematic() -> void:
	if not is_inside_tree():
		return
	var sealed_barriers: Array[BossSealBarrierScript] = []
	for barrier in barriers_container.get_children():
		if barrier is BossSealBarrierScript and (barrier as BossSealBarrierScript).is_sealed():
			sealed_barriers.append(barrier as BossSealBarrierScript)

	if sealed_barriers.is_empty():
		_set_doors_locked(false)
		return

	var tree := get_tree()
	var main_node: Node = tree.current_scene if tree != null else null
	var player := tree.get_first_node_in_group(&"player") as PlayerScript if tree != null else null
	if is_instance_valid(player):
		player.set_input_enabled(false)

	# Brief beat so boss defeat & portal awakening register before panning to exits
	await tree.create_timer(0.55).timeout
	if not is_inside_tree():
		return

	for b in sealed_barriers:
		if not is_inside_tree() or not is_instance_valid(b):
			return
		if is_instance_valid(main_node) and main_node.has_method("pan_camera_to"):
			await main_node.call("pan_camera_to", b.global_position, 0.52)
			if not is_inside_tree():
				return
		await b.play_unseal_animation()
		if not is_inside_tree():
			return

	_set_doors_locked(false)
	if is_instance_valid(main_node) and main_node.has_method("pan_camera_to_player"):
		await main_node.call("pan_camera_to_player", 0.55)
	if not is_inside_tree():
		return

	if is_instance_valid(player) and not player.is_dead():
		player.set_input_enabled(true)


func _set_doors_locked(locked: bool) -> void:
	for door in doors_container.get_children():
		if door is Area2D:
			(door as Area2D).set_deferred("monitoring", not locked)
	for barrier in barriers_container.get_children():
		if barrier is BossSealBarrierScript:
			(barrier as BossSealBarrierScript).set_locked(locked)
		elif barrier is StaticBody2D:
			(barrier as StaticBody2D).visible = locked
			for child in barrier.get_children():
				if child is CollisionShape2D:
					(child as CollisionShape2D).set_deferred("disabled", not locked)


func _reveal_boss_exit_portals() -> void:
	var next_portal := portals_container.get_node_or_null("NextZonePortal") as Area2D
	if not is_instance_valid(next_portal):
		return
	next_portal.visible = true
	next_portal.set_deferred("monitoring", true)
	_play_boss_portal_awakening(next_portal)


func _get_biome_portal_color(biome: ZoneBiomeDataScript) -> Color:
	if biome == null:
		return Color(1.0, 0.82, 0.48, 1.0)
	var zid: String = String(biome.zone_id).to_lower()
	if zid.contains("venom") or zid.contains("thicket") or zid.contains("poison"):
		return Color(0.34, 0.96, 0.48, 1.0)
	if zid.contains("hell") or zid.contains("ember") or zid.contains("fire"):
		return Color(1.0, 0.42, 0.22, 1.0)
	if zid.contains("ice") or zid.contains("frost"):
		return Color(0.42, 0.88, 1.0, 1.0)
	return Color(1.0, 0.82, 0.48, 1.0)


func _play_boss_portal_awakening(portal: Area2D) -> void:
	if not is_instance_valid(portal):
		return
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"teleport_spawn")

	var next_biome: ZoneBiomeDataScript = _zone.next_zone if _zone != null else null
	var accent: Color = _get_biome_portal_color(next_biome)

	portal.scale = Vector2(0.15, 0.15)
	var portal_id: int = portal.get_instance_id()
	var tw := portal.create_tween()
	tw.tween_property(portal, "scale", Vector2(1.18, 1.18), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(portal, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void:
		var p := instance_from_id(portal_id) as Node2D
		if is_instance_valid(p):
			p.scale = Vector2.ONE
	)

	var particles := CPUParticles2D.new()
	particles.amount = 22
	particles.lifetime = 0.75
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 12.0
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 18.0
	particles.initial_velocity_max = 46.0
	particles.gravity = Vector2(0.0, -24.0)
	particles.scale_amount_min = 1.5
	particles.scale_amount_max = 3.0
	particles.color = accent
	particles.z_index = 6
	var p_id: int = particles.get_instance_id()
	portal.add_child(particles)
	particles.emitting = true
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		var n := instance_from_id(p_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)
