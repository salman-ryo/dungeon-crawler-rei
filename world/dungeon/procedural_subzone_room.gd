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
const RIPPLE_SHEET_PATH := "res://assets/art/props/fishing_spot/fishing_ripple_sheet.png"
const DirectionalDoorScript = preload("res://world/props/directional_door.gd")
const ZonePortalScript = preload("res://world/props/zone_portal.gd")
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
var _nav_grid: RoomNavGridScript = null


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
	_build_outer_walls()
	_setup_doors_and_spawns()
	_place_interior_obstacles(rng)
	_ensure_walkability_bfs()
	_collect_floor_cells()
	_paint_tilemaps(rng)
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
			for y in range(1, _height - 2):
				var best_x: int = -1
				var best_dist: int = 99999
				for x in range(3, _width - 4):
					if _get_cell(x, y) == Cell.WALL and _get_cell(x, y + 1) == Cell.FLOOR and _get_cell(x + 1, y + 1) == Cell.FLOOR:
						var d: int = absi(x - cx)
						if d < best_dist:
							best_dist = d
							best_x = x
				if best_x >= 0:
					return {"threshold": Vector2i(best_x, y), "inside": Vector2i(best_x, y + 2)}

		SubzoneNodeDataScript.DIR_SOUTH:
			for y in range(_height - 2, 1, -1):
				var best_x: int = -1
				var best_dist: int = 99999
				for x in range(3, _width - 4):
					if _get_cell(x, y) == Cell.WALL and _get_cell(x, y - 1) == Cell.FLOOR and _get_cell(x + 1, y - 1) == Cell.FLOOR:
						var d: int = absi(x - cx)
						if d < best_dist:
							best_dist = d
							best_x = x
				if best_x >= 0:
					return {"threshold": Vector2i(best_x, y), "inside": Vector2i(best_x, y - 2)}

		SubzoneNodeDataScript.DIR_WEST:
			for x in range(1, _width - 2):
				var best_y: int = -1
				var best_dist: int = 99999
				for y in range(3, _height - 4):
					if _get_cell(x, y) == Cell.WALL and _get_cell(x + 1, y) == Cell.FLOOR and _get_cell(x + 1, y + 1) == Cell.FLOOR:
						var d: int = absi(y - cy)
						if d < best_dist:
							best_dist = d
							best_y = y
				if best_y >= 0:
					return {"threshold": Vector2i(x, best_y), "inside": Vector2i(x + 2, best_y)}

		SubzoneNodeDataScript.DIR_EAST:
			for x in range(_width - 2, 1, -1):
				var best_y: int = -1
				var best_dist: int = 99999
				for y in range(3, _height - 4):
					if _get_cell(x, y) == Cell.WALL and _get_cell(x - 1, y) == Cell.FLOOR and _get_cell(x - 1, y + 1) == Cell.FLOOR:
						var d: int = absi(y - cy)
						if d < best_dist:
							best_dist = d
							best_y = y
				if best_y >= 0:
					return {"threshold": Vector2i(x, best_y), "inside": Vector2i(x - 2, best_y)}

	return {}


func _place_interior_obstacles(rng: RandomNumberGenerator) -> void:
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.BOSS:
		# Keep Boss Arena clean in the center; place 4 symmetric 2x3 spires/monoliths in the corners.
		var offsets: Array[Vector2i] = [
			Vector2i(_width / 4 - 1, _height / 4 - 1),
			Vector2i((_width * 3) / 4 - 1, _height / 4 - 1),
			Vector2i(_width / 4 - 1, (_height * 3) / 4 - 1),
			Vector2i((_width * 3) / 4 - 1, (_height * 3) / 4 - 1),
		]
		for p in offsets:
			if not _try_place_pillar_block(p.x, p.y, 2, 3):
				_try_place_pillar_block(p.x, p.y, 1, 2)
		return

	var cluster_count: int = rng.randi_range(5, 8)
	var attempts: int = cluster_count * 4
	var placed: int = 0
	var shrine_placed: bool = false
	for _i in range(attempts):
		if placed >= cluster_count:
			break
		var px: int = rng.randi_range(5, maxi(5, _width - 8))
		var py: int = rng.randi_range(5, maxi(5, _height - 8))
		var roll: float = rng.randf()
		var ok: bool = false
		if roll < 0.36:
			# 2x3 Tapered Rock Monolith, Crystal Spire, or Stepped Buttress (+ optional satellite boulder).
			ok = _try_place_pillar_block(px, py, 2, 3)
			if ok and rng.randf() < 0.65:
				_try_place_satellite_prop(px, py, 2, 3, rng)
		elif roll < 0.50 and not shrine_placed:
			# 3x3 Recessed Wall Shrine (at most once per room).
			ok = _try_place_pillar_block(px, py, 3, 3)
			if ok:
				shrine_placed = true
		elif roll < 0.76:
			# 1x2 Slender Cliff Column (+ optional adjacent companion boulder/column).
			ok = _try_place_pillar_block(px, py, 1, 2)
			if ok and rng.randf() < 0.50:
				_try_place_satellite_prop(px, py, 1, 2, rng)
		else:
			# 1x1 Round Rock or Crystal Boulder (+ optional mini cluster).
			ok = _try_place_pillar_block(px, py, 1, 1)
			if ok and rng.randf() < 0.60:
				_try_place_satellite_prop(px, py, 1, 1, rng)
		if ok:
			placed += 1


func _try_place_satellite_prop(bx: int, by: int, bw: int, bh: int, rng: RandomNumberGenerator) -> void:
	## Places a nearby 1x1 round boulder or 1x2 cliff column separated by a 2-tile walkable gap
	## so obstacles form organic clusters without merging into boxy wall shapes.
	var offsets: Array[Vector2i] = [
		Vector2i(bx - 3, by + bh - 1),
		Vector2i(bx + bw + 2, by + bh - 1),
		Vector2i(bx - 3, by),
		Vector2i(bx + bw + 2, by),
		Vector2i(bx, by + bh + 2),
	]
	var pick: Vector2i = offsets[rng.randi_range(0, offsets.size() - 1)]
	if rng.randf() < 0.35:
		_try_place_pillar_block(pick.x, pick.y, 1, 2)
	else:
		_try_place_pillar_block(pick.x, pick.y, 1, 1)


func _try_place_pillar_block(x0: int, y0: int, w: int, h: int) -> bool:
	var cells: Array[Vector2i] = []
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			cells.append(Vector2i(x, y))
	return _try_place_obstacle_cells(cells)


func _try_place_obstacle_cells(cells: Array[Vector2i]) -> bool:
	if cells.is_empty():
		return false
	# Enforce a 2-tile walkable clearance around every interior obstacle so
	# narrow ways never pinch below 2 tiles (32px) or trap the player.
	var checked: Dictionary = {}
	for cell in cells:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var c := Vector2i(cell.x + dx, cell.y + dy)
				if checked.has(c):
					continue
				checked[c] = true
				if _protected_cells.has(c) or _get_cell(c.x, c.y) != Cell.FLOOR:
					return false
	for cell in cells:
		_set_cell(cell.x, cell.y, Cell.WALL)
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
	if _subzone.room_type == SubzoneNodeDataScript.RoomType.ENTRANCE:
		var center_cell: Vector2i = _find_nearest_floor_cell(Vector2i(_width / 2, _height / 2))
		var portal_cell: Vector2i = center_cell + Vector2i(0, -2)
		if _get_cell(portal_cell.x, portal_cell.y) != Cell.FLOOR:
			portal_cell = center_cell + Vector2i(-2, 0)
		var town_pos: Vector2 = _cell_to_world_center(portal_cell)
		_spawn_portal("ReturnToTownPortal", town_pos, "res://world/village/village.tscn", "DungeonExit", "Return to Town", true)
	elif _subzone.room_type == SubzoneNodeDataScript.RoomType.FLOOR_EXIT:
		var center_pos: Vector2 = _cell_to_world_center(_find_nearest_floor_cell(Vector2i(_width / 2, _height / 2)))
		var next_floor_num: int = DungeonManager.current_floor + 1
		var floor_label: String = "Enter Floor %d" % next_floor_num
		var portal: Area2D = _spawn_portal("NextFloorPortal", center_pos, "", "Default", floor_label, true)
		portal.set("is_internal_portal", true)
		portal.set("interact_verb", floor_label)
	elif _subzone.room_type == SubzoneNodeDataScript.RoomType.BOSS:
		var center_pos: Vector2 = _cell_to_world_center(_find_nearest_floor_cell(Vector2i(_width / 2, _height / 2)))
		var next_zone_label: String = "Return to Town"
		if _zone != null and _zone.next_zone != null:
			next_zone_label = "Enter %s" % _zone.next_zone.display_name
		var visible_now: bool = _subzone.boss_defeated
		_spawn_portal("NextZonePortal", center_pos + Vector2(0, -48), "res://world/village/village.tscn", "DungeonExit", next_zone_label, visible_now)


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

	# Subtle glowing doorway indicator so exits are clear in any biome tint.
	var marker_rect := ColorRect.new()
	marker_rect.color = Color(0.95, 0.82, 0.38, 0.35)
	marker_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker_rect.size = shape.size
	marker_rect.position = -shape.size * 0.5
	door.add_child(marker_rect)

	doors_container.add_child(door)


func _spawn_door_barrier(dir: StringName, world_pos: Vector2) -> void:
	var barrier := StaticBody2D.new()
	barrier.name = "Barrier_" + String(dir)
	barrier.position = world_pos
	barrier.visible = false

	var col := CollisionShape2D.new()
	col.disabled = true
	var shape := RectangleShape2D.new()
	if dir == SubzoneNodeDataScript.DIR_NORTH or dir == SubzoneNodeDataScript.DIR_SOUTH:
		shape.size = Vector2(32, 16)
	else:
		shape.size = Vector2(16, 32)
	col.shape = shape
	barrier.add_child(col)

	var gate_vis := ColorRect.new()
	gate_vis.color = Color(0.85, 0.22, 0.18, 0.85)
	gate_vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gate_vis.size = shape.size
	gate_vis.position = -shape.size * 0.5
	barrier.add_child(gate_vis)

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

	var trigger := Area2D.new()
	trigger.name = "BossArenaTrigger"
	trigger.collision_layer = 0
	trigger.collision_mask = 2

	var arena_center: Vector2 = _cell_to_world_center(_find_nearest_floor_cell(Vector2i(_width / 2, _height / 2)))
	trigger.position = arena_center

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(maxi(160, (_width - 14) * TILE_SIZE), maxi(120, (_height - 14) * TILE_SIZE))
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

	DungeonManager.set_boss_fight_active(true)
	_set_doors_locked(true)
	call_deferred("_spawn_boss_in_arena")


func _spawn_boss_in_arena() -> void:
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

	if boss.has_signal("defeated"):
		boss.connect("defeated", _on_boss_defeated, CONNECT_ONE_SHOT)


func _on_boss_defeated() -> void:
	DungeonManager.on_boss_defeated()
	_set_doors_locked(false)
	_reveal_boss_exit_portals()


func _set_doors_locked(locked: bool) -> void:
	for door in doors_container.get_children():
		if door is Area2D:
			(door as Area2D).set_deferred("monitoring", not locked)
	for barrier in barriers_container.get_children():
		if barrier is StaticBody2D:
			(barrier as StaticBody2D).visible = locked
			for child in barrier.get_children():
				if child is CollisionShape2D:
					(child as CollisionShape2D).set_deferred("disabled", not locked)


func _reveal_boss_exit_portals() -> void:
	var next_portal := portals_container.get_node_or_null("NextZonePortal") as Area2D
	if is_instance_valid(next_portal):
		next_portal.visible = true
		next_portal.set_deferred("monitoring", true)
	if _zone != null and _zone.next_zone != null and portals_container.get_node_or_null("ReturnToTownPortal") == null:
		var center_pos: Vector2 = _cell_to_world_center(_find_nearest_floor_cell(Vector2i(_width / 2, _height / 2)))
		_spawn_portal("ReturnToTownPortal", center_pos + Vector2(0, 48), "res://world/village/village.tscn", "DungeonExit", "Return to Town", true)
