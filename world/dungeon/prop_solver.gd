extends RefCounted
class_name PropSolver
## Rule-driven prop placement solver for procedural dungeon rooms.
## Reads theme-specific `props` rules from ZoneConfig and places props across
## floor, south-facing wall_face, water, and water_shore layers while protecting
## door lanes, portals, ponds, and walkable corridors.

const ZoneConfigScript = preload("res://world/dungeon/zone_config.gd")
const DungeonPropScene = preload("res://world/props/dungeon_prop.tscn")
const DungeonPropScript = preload("res://world/props/dungeon_prop.gd")

const TILE_SIZE: int = 16
const DIR_N := Vector2i(0, -1)
const DIR_S := Vector2i(0, 1)
const DIR_W := Vector2i(-1, 0)
const DIR_E := Vector2i(1, 0)
const CARDINALS: Array[Vector2i] = [DIR_N, DIR_S, DIR_W, DIR_E]


## Solves and spawns props under `props_container` for the room described by `layout`.
## Returns the total number of props spawned.
static func solve_and_spawn(
	config: ZoneConfigScript,
	props_container: Node2D,
	layout: Dictionary,
	rng: RandomNumberGenerator
) -> int:
	if config == null or not is_instance_valid(props_container):
		return 0

	var room_type: String = String(layout.get("room_type", "combat"))
	var depth: int = maxi(1, int(layout.get("depth", 1)))
	var theme_name: String = String(layout.get("theme_id", ""))
	if theme_name.is_empty():
		theme_name = config.resolve_fallback_theme(room_type, depth, rng)

	# Strict per-theme lookup: unconfigured themes spawn 0 theme props.
	var props_theme: Dictionary = config.get_props_theme(theme_name)
	if props_theme.is_empty() or not bool(props_theme.get("enabled", false)):
		return 0

	var allowed_types: Array = props_theme.get("allowed_room_types", []) as Array
	if not allowed_types.is_empty() and not allowed_types.has(room_type):
		return 0

	var tile_size: int = maxi(8, int(layout.get("tile_size", TILE_SIZE)))
	var floor_cells: Array = layout.get("floor_cells", []) as Array
	var floor_cells_set: Dictionary = layout.get("floor_cells_set", {}) as Dictionary
	var wall_cells: Dictionary = layout.get("wall_cells", {}) as Dictionary
	var protected_cells: Dictionary = layout.get("protected_cells", {}) as Dictionary
	var pond_cells: Array = layout.get("pond_cells", []) as Array
	var door_openings: Array = layout.get("door_openings", []) as Array
	var portal_cell: Vector2i = layout.get("portal_cell", Vector2i(-1, -1)) as Vector2i

	var pond_set: Dictionary = {}
	for raw_p in pond_cells:
		pond_set[raw_p as Vector2i] = true

	var door_adjacent_cells: Dictionary = _build_door_adjacent_set(door_openings, 2)
	var portal_guard_cells: Dictionary = _build_radius_set(portal_cell, 2) if portal_cell.x >= 0 else {}

	var base_pools: Dictionary = {
		"floor": _collect_floor_candidates(floor_cells, protected_cells, pond_set, portal_guard_cells),
		"wall_face": _collect_wall_face_candidates(wall_cells, floor_cells_set),
		"water": _collect_water_candidates(pond_cells),
		"water_shore": _collect_water_shore_candidates(floor_cells, floor_cells_set, protected_cells, pond_set, portal_guard_cells),
	}

	var counts: Dictionary = props_theme.get("counts", {}) as Dictionary
	var items_by_placement: Dictionary = props_theme.get("items_by_placement", {}) as Dictionary
	var occupied_all: Dictionary = {} # Vector2i -> true
	var colliding_occupied: Dictionary = {} # Vector2i -> true
	var occupied_by_id: Dictionary = {} # String -> Array[Vector2i]
	var scene_cache: Dictionary = {} # String -> PackedScene
	var total_spawned: int = 0

	var placement_order: Array[String] = ["wall_face", "water", "water_shore", "floor"]
	for placement in placement_order:
		var items: Array = items_by_placement.get(placement, []) as Array
		var pool: Array[Vector2i] = base_pools.get(placement, []) as Array[Vector2i]
		if items.is_empty() or pool.is_empty():
			continue

		var range_vec: Vector2i = counts.get(placement, Vector2i(2, 4)) as Vector2i
		var raw_target: int = rng.randi_range(range_vec.x, maxi(range_vec.x, range_vec.y))
		var target_count: int = mini(raw_target, maxi(1, pool.size()))
		if raw_target <= 0:
			continue

		var spawned_in_layer: int = 0
		var attempts: int = 0
		var max_attempts: int = target_count * 6 + 6
		while spawned_in_layer < target_count and attempts < max_attempts:
			attempts += 1
			var item: Dictionary = _pick_weighted_item(items, rng)
			if item.is_empty():
				break

			var chosen_cell: Vector2i = _pick_valid_cell(
				item,
				pool,
				placement,
				floor_cells_set,
				wall_cells,
				pond_set,
				door_adjacent_cells,
				occupied_all,
				colliding_occupied,
				occupied_by_id,
				rng
			)
			if chosen_cell.x < 0:
				continue

			if _spawn_single_prop(
				item,
				chosen_cell,
				props_container,
				tile_size,
				protected_cells,
				occupied_all,
				colliding_occupied,
				occupied_by_id,
				scene_cache
			):
				spawned_in_layer += 1
				total_spawned += 1

				var cluster_chance: float = float(item.get("cluster_chance", 0.0))
				if cluster_chance > 0.0 and spawned_in_layer < target_count and rng.randf() < cluster_chance:
					var neighbor_cell: Vector2i = _pick_cluster_neighbor(
						item,
						chosen_cell,
						pool,
						placement,
						floor_cells_set,
						wall_cells,
						pond_set,
						door_adjacent_cells,
						occupied_all,
						colliding_occupied,
						rng
					)
					if neighbor_cell.x >= 0:
						if _spawn_single_prop(
							item,
							neighbor_cell,
							props_container,
							tile_size,
							protected_cells,
							occupied_all,
							colliding_occupied,
							occupied_by_id,
							scene_cache
						):
							spawned_in_layer += 1
							total_spawned += 1

	return total_spawned


static func _build_door_adjacent_set(door_openings: Array, radius: int) -> Dictionary:
	var out: Dictionary = {}
	for raw_door in door_openings:
		if not (raw_door is Dictionary):
			continue
		var cells: Array = (raw_door as Dictionary).get("cells", []) as Array
		for raw_c in cells:
			var center: Vector2i = raw_c as Vector2i
			for dy in range(-radius, radius + 1):
				for dx in range(-radius, radius + 1):
					out[Vector2i(center.x + dx, center.y + dy)] = true
	return out


static func _build_radius_set(center: Vector2i, radius: int) -> Dictionary:
	var out: Dictionary = {}
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			out[Vector2i(center.x + dx, center.y + dy)] = true
	return out


static func _collect_floor_candidates(
	floor_cells: Array,
	protected_cells: Dictionary,
	pond_set: Dictionary,
	portal_guard_cells: Dictionary
) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for raw_c in floor_cells:
		var c: Vector2i = raw_c as Vector2i
		if protected_cells.has(c) or pond_set.has(c) or portal_guard_cells.has(c):
			continue
		out.append(c)
	return out


static func _collect_wall_face_candidates(
	wall_cells: Dictionary,
	floor_cells_set: Dictionary
) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for raw_w in wall_cells.keys():
		var w: Vector2i = raw_w as Vector2i
		# Matches WallSolver's south-facing north_face wall cells.
		if (
			floor_cells_set.has(w + DIR_S)
			and not floor_cells_set.has(w + DIR_N)
			and not floor_cells_set.has(w + DIR_W)
			and not floor_cells_set.has(w + DIR_E)
		):
			out.append(w)
	return out


static func _collect_water_candidates(pond_cells: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for raw_p in pond_cells:
		out.append(raw_p as Vector2i)
	return out


static func _collect_water_shore_candidates(
	floor_cells: Array,
	_floor_cells_set: Dictionary,
	protected_cells: Dictionary,
	pond_set: Dictionary,
	portal_guard_cells: Dictionary
) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if pond_set.is_empty():
		return out
	for raw_c in floor_cells:
		var c: Vector2i = raw_c as Vector2i
		if protected_cells.has(c) or pond_set.has(c) or portal_guard_cells.has(c):
			continue
		var touches_pond: bool = false
		for d in CARDINALS:
			if pond_set.has(c + d):
				touches_pond = true
				break
		if touches_pond:
			out.append(c)
	return out


static func _pick_weighted_item(items: Array, rng: RandomNumberGenerator) -> Dictionary:
	var total_w: float = 0.0
	for raw_item in items:
		total_w += maxf(0.0, float((raw_item as Dictionary).get("weight", 1.0)))
	if total_w <= 0.0:
		return items[rng.randi_range(0, items.size() - 1)] as Dictionary
	var roll: float = rng.randf() * total_w
	var accum: float = 0.0
	for raw_item in items:
		var d: Dictionary = raw_item as Dictionary
		accum += maxf(0.0, float(d.get("weight", 1.0)))
		if roll <= accum:
			return d
	return items[items.size() - 1] as Dictionary


static func _pick_valid_cell(
	item: Dictionary,
	pool: Array[Vector2i],
	placement: String,
	floor_cells_set: Dictionary,
	wall_cells: Dictionary,
	pond_set: Dictionary,
	door_adjacent_cells: Dictionary,
	occupied_all: Dictionary,
	colliding_occupied: Dictionary,
	occupied_by_id: Dictionary,
	rng: RandomNumberGenerator
) -> Vector2i:
	var sample_limit: int = mini(24, pool.size())
	var pid: String = String(item.get("id", ""))
	var min_spacing: int = int(item.get("min_spacing", 1))
	var existing_same: Array = occupied_by_id.get(pid, []) as Array

	for _try in range(sample_limit):
		var c: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
		if _is_cell_valid_for_item(
			c,
			item,
			placement,
			min_spacing,
			existing_same,
			floor_cells_set,
			wall_cells,
			pond_set,
			door_adjacent_cells,
			occupied_all,
			colliding_occupied
		):
			return c
	return Vector2i(-1, -1)


static func _pick_cluster_neighbor(
	item: Dictionary,
	origin: Vector2i,
	pool: Array[Vector2i],
	placement: String,
	floor_cells_set: Dictionary,
	wall_cells: Dictionary,
	pond_set: Dictionary,
	door_adjacent_cells: Dictionary,
	occupied_all: Dictionary,
	colliding_occupied: Dictionary,
	rng: RandomNumberGenerator
) -> Vector2i:
	var pool_set: Dictionary = {}
	for p in pool:
		pool_set[p] = true
	var offsets: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]
	for _i in range(offsets.size()):
		var c: Vector2i = origin + offsets[rng.randi_range(0, offsets.size() - 1)]
		if not pool_set.has(c):
			continue
		if _is_cell_valid_for_item(
			c,
			item,
			placement,
			0,
			[],
			floor_cells_set,
			wall_cells,
			pond_set,
			door_adjacent_cells,
			occupied_all,
			colliding_occupied
		):
			return c
	return Vector2i(-1, -1)


static func _is_cell_valid_for_item(
	c: Vector2i,
	item: Dictionary,
	placement: String,
	min_spacing: int,
	existing_same: Array,
	floor_cells_set: Dictionary,
	wall_cells: Dictionary,
	pond_set: Dictionary,
	door_adjacent_cells: Dictionary,
	occupied_all: Dictionary,
	colliding_occupied: Dictionary
) -> bool:
	if occupied_all.has(c):
		return false
	if bool(item.get("forbid_door_adjacent", true)) and door_adjacent_cells.has(c):
		return false

	if placement == "floor" or placement == "water_shore":
		var near_wall: bool = false
		for d in CARDINALS:
			if wall_cells.has(c + d):
				near_wall = true
				break
		if bool(item.get("wall_adjacent_only", false)) and not near_wall:
			return false
		if bool(item.get("forbid_wall_adjacent", false)) and near_wall:
			return false

	if bool(item.get("collides", false)):
		if not _has_walkable_clearance(c, floor_cells_set, wall_cells, pond_set, colliding_occupied):
			return false

	if min_spacing > 0:
		for prev_raw in existing_same:
			var prev: Vector2i = prev_raw as Vector2i
			var cheb: int = maxi(absi(c.x - prev.x), absi(c.y - prev.y))
			if cheb < min_spacing:
				return false

	return true


static func _has_walkable_clearance(
	c: Vector2i,
	floor_cells_set: Dictionary,
	wall_cells: Dictionary,
	pond_set: Dictionary,
	colliding_occupied: Dictionary
) -> bool:
	var open_cardinal: int = 0
	for d in CARDINALS:
		var nb: Vector2i = c + d
		if floor_cells_set.has(nb) and not wall_cells.has(nb) and not pond_set.has(nb) and not colliding_occupied.has(nb):
			open_cardinal += 1
	if open_cardinal < 3:
		return false

	var open_8: int = 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nb := Vector2i(c.x + dx, c.y + dy)
			if floor_cells_set.has(nb) and not wall_cells.has(nb) and not pond_set.has(nb) and not colliding_occupied.has(nb):
				open_8 += 1
	return open_8 >= 6


static func _spawn_single_prop(
	item: Dictionary,
	cell: Vector2i,
	props_container: Node2D,
	tile_size: int,
	protected_cells: Dictionary,
	occupied_all: Dictionary,
	colliding_occupied: Dictionary,
	occupied_by_id: Dictionary,
	scene_cache: Dictionary
) -> bool:
	var custom_scene_path: String = String(item.get("scene", ""))
	var inst: Node2D = null
	if not custom_scene_path.is_empty():
		if not scene_cache.has(custom_scene_path):
			scene_cache[custom_scene_path] = load(custom_scene_path)
		var packed: PackedScene = scene_cache.get(custom_scene_path) as PackedScene
		if packed != null:
			inst = packed.instantiate() as Node2D
	else:
		inst = DungeonPropScene.instantiate() as Node2D

	if inst == null:
		return false

	inst.position = Vector2((cell.x + 0.5) * float(tile_size), (cell.y + 0.5) * float(tile_size))
	props_container.add_child(inst)
	if inst.has_method("configure_prop"):
		inst.call("configure_prop", item)

	occupied_all[cell] = true
	var pid: String = String(item.get("id", ""))
	if not occupied_by_id.has(pid):
		occupied_by_id[pid] = []
	(occupied_by_id[pid] as Array).append(cell)

	if bool(item.get("collides", false)):
		colliding_occupied[cell] = true
		protected_cells[cell] = true

	return true
