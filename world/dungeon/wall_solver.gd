extends RefCounted
class_name WallSolver
## Zone-agnostic procedural wall solver using external ZoneConfig data.
## Classifies perimeter walls (with 2-row south-facing north caps/faces),
## open doorway jambs, corners, and interior pillars, then paints weighted
## constrained variants onto the target TileMapLayer.

const ZoneConfigScript = preload("res://world/dungeon/zone_config.gd")

const DIR_N := Vector2i(0, -1)
const DIR_S := Vector2i(0, 1)
const DIR_W := Vector2i(-1, 0)
const DIR_E := Vector2i(1, 0)
const DIR_NW := Vector2i(-1, -1)
const DIR_NE := Vector2i(1, -1)
const DIR_SW := Vector2i(-1, 1)
const DIR_SE := Vector2i(1, 1)
const ORTHO_DIRS := [DIR_N, DIR_E, DIR_S, DIR_W]
const ALL_DIRS := [DIR_N, DIR_NE, DIR_E, DIR_SE, DIR_S, DIR_SW, DIR_W, DIR_NW]


static func solve_and_paint(
	config: ZoneConfigScript,
	wall_layer: TileMapLayer,
	layout: Dictionary,
	rng: RandomNumberGenerator
) -> bool:
	if config == null or wall_layer == null:
		return false

	var wall_cells: Dictionary = layout.get("wall_cells", {}) as Dictionary
	var floor_cells_set: Dictionary = layout.get("floor_cells_set", {}) as Dictionary
	if wall_cells.is_empty() or floor_cells_set.is_empty():
		return false

	var room_type: String = String(layout.get("room_type", "combat"))
	var depth: int = maxi(1, int(layout.get("depth", 1)))
	var theme_name: String = String(layout.get("theme_id", ""))
	if theme_name.is_empty():
		theme_name = config.resolve_fallback_theme(room_type, depth, rng)

	var walls_theme: Dictionary = config.get_effective_walls_theme(theme_name)
	if walls_theme.is_empty():
		return false

	var walls_layer_cfg: Dictionary = config.get_layer_config("walls")
	var ts_path: String = String(walls_layer_cfg.get("tileset_path", config.tileset_path))
	if not ts_path.is_empty() and ResourceLoader.exists(ts_path):
		var custom_ts: TileSet = load(ts_path) as TileSet
		if custom_ts != null:
			wall_layer.tile_set = custom_ts

	var source_id: int = int(walls_layer_cfg.get("source_id", 1))
	var north_height: int = int(walls_theme.get("north_wall_height", 2))
	var door_openings: Array = layout.get("door_openings", []) as Array
	var room_size: Vector2i = layout.get("room_size", Vector2i.ZERO) as Vector2i

	var pillar_cells: Dictionary = _detect_interior_pillar_cells(wall_cells, floor_cells_set)
	var classified: Dictionary = _classify_cells(
		wall_cells, floor_cells_set, pillar_cells, door_openings, north_height, room_size, walls_theme
	)
	var assigned: Dictionary = _assign_tiles(walls_theme, classified, rng)

	for raw_pos in assigned.keys():
		var pos: Vector2i = raw_pos as Vector2i
		var tile: Dictionary = assigned[pos] as Dictionary
		wall_layer.set_cell(pos, source_id, tile["coords"] as Vector2i)

	return true


static func _detect_interior_pillar_cells(wall_cells: Dictionary, floor_cells_set: Dictionary) -> Dictionary:
	## Any connected component of wall_cells that never touches VOID (only borders FLOOR or WALL)
	## is an interior pillar obstacle.
	var pillar_cells: Dictionary = {}
	var visited: Dictionary = {}

	for raw_pos in wall_cells.keys():
		var start: Vector2i = raw_pos as Vector2i
		if visited.has(start):
			continue
		var comp: Array[Vector2i] = []
		var queue: Array[Vector2i] = [start]
		visited[start] = true
		var touches_void: bool = false

		while not queue.is_empty():
			var curr: Vector2i = queue.pop_front()
			comp.append(curr)
			for d in ALL_DIRS:
				var nb: Vector2i = curr + (d as Vector2i)
				if wall_cells.has(nb):
					if not visited.has(nb):
						visited[nb] = true
						queue.append(nb)
				elif not floor_cells_set.has(nb):
					touches_void = true

		if not touches_void:
			for c in comp:
				pillar_cells[c] = true

	return pillar_cells


static func _classify_cells(
	wall_cells: Dictionary,
	floor_cells_set: Dictionary,
	pillar_cells: Dictionary,
	door_openings: Array,
	north_height: int,
	room_size: Vector2i,
	walls_theme: Dictionary
) -> Dictionary:
	var classified: Dictionary = {} # Vector2i -> { "role": String, "near_door": bool }
	var forbidden_caps: Dictionary = {} # Vector2i -> true (keep doorway gaps clear)
	var near_door_cells: Dictionary = {} # Vector2i -> true

	# Mark doorway gaps and immediate jamb overrides first.
	for raw_door in door_openings:
		if not (raw_door is Dictionary):
			continue
		var door: Dictionary = raw_door as Dictionary
		var dir_str: String = String(door.get("dir", ""))
		var cells: Array = door.get("cells", []) as Array
		if cells.size() < 2:
			continue
		var c0: Vector2i = cells[0] as Vector2i
		var c1: Vector2i = cells[1] as Vector2i

		for c in cells:
			var cv: Vector2i = c as Vector2i
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					near_door_cells[cv + Vector2i(dx, dy)] = true

		if dir_str == "NORTH":
			var left_c: Vector2i = c0 if c0.x < c1.x else c1
			var right_c: Vector2i = c1 if c0.x < c1.x else c0
			forbidden_caps[left_c + DIR_N] = true
			forbidden_caps[right_c + DIR_N] = true
			var jl: Vector2i = left_c + DIR_W
			var jr: Vector2i = right_c + DIR_E
			if wall_cells.has(jl):
				classified[jl] = {"role": "door_jamb_n_face_l", "near_door": true}
				if north_height >= 2 and not floor_cells_set.has(jl + DIR_N) and not wall_cells.has(jl + DIR_N):
					classified[jl + DIR_N] = {"role": "door_jamb_n_cap_l", "near_door": true}
			if wall_cells.has(jr):
				classified[jr] = {"role": "door_jamb_n_face_r", "near_door": true}
				if north_height >= 2 and not floor_cells_set.has(jr + DIR_N) and not wall_cells.has(jr + DIR_N):
					classified[jr + DIR_N] = {"role": "door_jamb_n_cap_r", "near_door": true}

		elif dir_str == "SOUTH":
			var left_c: Vector2i = c0 if c0.x < c1.x else c1
			var right_c: Vector2i = c1 if c0.x < c1.x else c0
			var jl: Vector2i = left_c + DIR_W
			var jr: Vector2i = right_c + DIR_E
			if wall_cells.has(jl):
				classified[jl] = {"role": "door_jamb_s_l", "near_door": true}
			if wall_cells.has(jr):
				classified[jr] = {"role": "door_jamb_s_r", "near_door": true}

		elif dir_str == "WEST":
			var top_c: Vector2i = c0 if c0.y < c1.y else c1
			var bot_c: Vector2i = c1 if c0.y < c1.y else c0
			var jt: Vector2i = top_c + DIR_N
			var jb: Vector2i = bot_c + DIR_S
			if wall_cells.has(jt):
				classified[jt] = {"role": "door_jamb_w_top", "near_door": true}
			if wall_cells.has(jb):
				classified[jb] = {"role": "door_jamb_w_bot", "near_door": true}

		elif dir_str == "EAST":
			var top_c: Vector2i = c0 if c0.y < c1.y else c1
			var bot_c: Vector2i = c1 if c0.y < c1.y else c0
			var jt: Vector2i = top_c + DIR_N
			var jb: Vector2i = bot_c + DIR_S
			if wall_cells.has(jt):
				classified[jt] = {"role": "door_jamb_e_top", "near_door": true}
			if wall_cells.has(jb):
				classified[jb] = {"role": "door_jamb_e_bot", "near_door": true}

	# Classify interior pillars first.
	for raw_pos in pillar_cells.keys():
		var p: Vector2i = raw_pos as Vector2i
		if classified.has(p):
			continue
		var has_n: bool = pillar_cells.has(p + DIR_N)
		var has_s: bool = pillar_cells.has(p + DIR_S)
		var has_w: bool = pillar_cells.has(p + DIR_W)
		var has_e: bool = pillar_cells.has(p + DIR_E)
		var role: String = "solid_fill"

		if not has_n and not has_s and not has_w and not has_e:
			role = "pillar_single"
		elif not has_n and has_s:
			if not has_w:
				role = "pillar_nw_cap"
			elif not has_e:
				role = "pillar_ne_cap"
			else:
				role = "pillar_n_cap"
		elif not has_s:
			if not has_w:
				role = "pillar_sw_face"
			elif not has_e:
				role = "pillar_se_face"
			else:
				role = "pillar_s_face"
		else:
			if not has_w:
				role = "pillar_w_mid"
			elif not has_e:
				role = "pillar_e_mid"
			else:
				role = "solid_fill"

		classified[p] = {"role": role, "near_door": near_door_cells.has(p)}

	# Classify perimeter walls and synthesize 2-row north caps into VOID.
	for raw_pos in wall_cells.keys():
		var p: Vector2i = raw_pos as Vector2i
		if classified.has(p):
			continue

		var f_n: bool = floor_cells_set.has(p + DIR_N)
		var f_s: bool = floor_cells_set.has(p + DIR_S)
		var f_w: bool = floor_cells_set.has(p + DIR_W)
		var f_e: bool = floor_cells_set.has(p + DIR_E)
		var f_nw: bool = floor_cells_set.has(p + DIR_NW)
		var f_ne: bool = floor_cells_set.has(p + DIR_NE)
		var f_sw: bool = floor_cells_set.has(p + DIR_SW)
		var f_se: bool = floor_cells_set.has(p + DIR_SE)

		var near_door: bool = near_door_cells.has(p)
		var role: String = "solid_fill"
		var cap_role: String = ""

		if f_s and not f_n and not f_w and not f_e:
			role = "north_face"
			cap_role = "north_cap"
		elif f_n and not f_s and not f_w and not f_e:
			role = "south_lip"
		elif f_e and not f_w and not f_n and not f_s:
			role = "west_edge"
		elif f_w and not f_e and not f_n and not f_s:
			role = "east_edge"
		elif f_s and f_e:
			role = "inner_nw"
			cap_role = "north_cap"
		elif f_s and f_w:
			role = "inner_ne"
			cap_role = "north_cap"
		elif f_n and f_e:
			role = "inner_sw"
		elif f_n and f_w:
			role = "inner_se"
		elif not f_n and not f_s and not f_w and not f_e:
			if f_se and not f_sw and not f_ne and not f_nw:
				role = "outer_nw_face"
				cap_role = "outer_nw_cap"
			elif f_sw and not f_se and not f_ne and not f_nw:
				role = "outer_ne_face"
				cap_role = "outer_ne_cap"
			elif f_ne and not f_nw and not f_se and not f_sw:
				role = "outer_sw"
			elif f_nw and not f_ne and not f_se and not f_sw:
				role = "outer_se"

		classified[p] = {"role": role, "near_door": near_door}

		if north_height >= 2 and not cap_role.is_empty():
			var cap_pos: Vector2i = p + DIR_N
			if not wall_cells.has(cap_pos) and not floor_cells_set.has(cap_pos) and not forbidden_caps.has(cap_pos) and not classified.has(cap_pos):
				classified[cap_pos] = {"role": cap_role, "near_door": near_door}

	# Fill remaining exterior VOID cells inside room bounds with carved bedrock (leaving doorway lanes open).
	var tiles_by_role: Dictionary = walls_theme.get("tiles_by_role", {}) as Dictionary
	if room_size.x > 0 and room_size.y > 0 and tiles_by_role.has("void_fill"):
		var forbidden_void: Dictionary = forbidden_caps.duplicate()
		for raw_door in door_openings:
			if not (raw_door is Dictionary):
				continue
			var door: Dictionary = raw_door as Dictionary
			var dir_str: String = String(door.get("dir", ""))
			var cells: Array = door.get("cells", []) as Array
			for raw_c in cells:
				var c: Vector2i = raw_c as Vector2i
				if dir_str == "NORTH":
					for y in range(0, c.y + 1):
						forbidden_void[Vector2i(c.x, y)] = true
				elif dir_str == "SOUTH":
					for y in range(c.y, room_size.y):
						forbidden_void[Vector2i(c.x, y)] = true
				elif dir_str == "WEST":
					for x in range(0, c.x + 1):
						forbidden_void[Vector2i(x, c.y)] = true
				elif dir_str == "EAST":
					for x in range(c.x, room_size.x):
						forbidden_void[Vector2i(x, c.y)] = true

		for y in range(room_size.y):
			for x in range(room_size.x):
				var vp := Vector2i(x, y)
				if classified.has(vp) or floor_cells_set.has(vp) or wall_cells.has(vp) or forbidden_void.has(vp):
					continue
				classified[vp] = {"role": "void_fill", "near_door": false}

	return classified


static func _assign_tiles(
	walls_theme: Dictionary,
	classified: Dictionary,
	rng: RandomNumberGenerator
) -> Dictionary:
	var assigned: Dictionary = {} # Vector2i -> Dictionary (tile entry)
	var placed_positions_by_id: Dictionary = {} # tile_id -> Array[Vector2i]
	var tiles_by_id: Dictionary = walls_theme.get("tiles_by_id", {}) as Dictionary

	var sorted_positions: Array = classified.keys()
	sorted_positions.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x
	)

	# Pass A: Solve all non-north_cap cells first (including north_face), so north_face
	# can lock paired north_cap tiles directly above via `pair_with`.
	for raw_pos in sorted_positions:
		var pos: Vector2i = raw_pos as Vector2i
		var info: Dictionary = classified[pos] as Dictionary
		var role: String = String(info["role"])
		if role == "north_cap":
			continue

		var picked: Dictionary = _pick_variant(
			walls_theme, role, pos, bool(info["near_door"]), assigned, placed_positions_by_id, rng
		)
		assigned[pos] = picked
		_record_placement(placed_positions_by_id, String(picked["id"]), pos)

		if role == "north_face":
			var cap_pos: Vector2i = pos + DIR_N
			if classified.has(cap_pos) and String((classified[cap_pos] as Dictionary)["role"]) == "north_cap":
				var pair_id: String = String(picked.get("pair_with", ""))
				if not pair_id.is_empty() and tiles_by_id.has(pair_id):
					var paired_tile: Dictionary = tiles_by_id[pair_id] as Dictionary
					assigned[cap_pos] = paired_tile
					_record_placement(placed_positions_by_id, String(paired_tile["id"]), cap_pos)

	# Pass B: Fill remaining north_cap cells that were not locked by pair_with.
	for raw_pos in sorted_positions:
		var pos: Vector2i = raw_pos as Vector2i
		if assigned.has(pos):
			continue
		var info: Dictionary = classified[pos] as Dictionary
		var role: String = String(info["role"])
		var picked: Dictionary = _pick_variant(
			walls_theme, role, pos, bool(info["near_door"]), assigned, placed_positions_by_id, rng
		)
		assigned[pos] = picked
		_record_placement(placed_positions_by_id, String(picked["id"]), pos)

	return assigned


static func _pick_variant(
	walls_theme: Dictionary,
	role: String,
	pos: Vector2i,
	near_door: bool,
	assigned: Dictionary,
	placed_positions_by_id: Dictionary,
	rng: RandomNumberGenerator
) -> Dictionary:
	var tiles_by_role: Dictionary = walls_theme.get("tiles_by_role", {}) as Dictionary
	var pool: Array = tiles_by_role.get(role, []) as Array
	if pool.is_empty():
		return walls_theme["base_tile"] as Dictionary

	var candidates: Array[Dictionary] = []
	for raw_t in pool:
		var t: Dictionary = raw_t as Dictionary
		if float(t.get("weight", 0.0)) <= 0.0:
			continue
		if near_door and bool(t.get("forbid_door_adjacent", false)):
			continue
		if not _passes_spacing(t, pos, assigned, placed_positions_by_id):
			continue
		candidates.append(t)

	if candidates.is_empty():
		# Relax spacing constraints while respecting positive weights if possible.
		for raw_t in pool:
			var t: Dictionary = raw_t as Dictionary
			if float(t.get("weight", 0.0)) > 0.0:
				candidates.append(t)
		if candidates.is_empty():
			return pool[0] as Dictionary

	return _pick_weighted(candidates, rng)


static func _passes_spacing(
	tile: Dictionary,
	pos: Vector2i,
	assigned: Dictionary,
	placed_positions_by_id: Dictionary
) -> bool:
	var tid: String = String(tile["id"])
	if not bool(tile.get("allow_adjacent_same", true)):
		for d in ORTHO_DIRS:
			var nb: Vector2i = pos + (d as Vector2i)
			if assigned.has(nb) and String((assigned[nb] as Dictionary)["id"]) == tid:
				return false

	var min_spacing: int = int(tile.get("min_spacing", 0))
	if min_spacing > 0 and placed_positions_by_id.has(tid):
		var prev_list: Array = placed_positions_by_id[tid] as Array
		for raw_prev in prev_list:
			var prev: Vector2i = raw_prev as Vector2i
			if maxi(absi(pos.x - prev.x), absi(pos.y - prev.y)) <= min_spacing:
				return false

	return true


static func _record_placement(placed_positions_by_id: Dictionary, tid: String, pos: Vector2i) -> void:
	if not placed_positions_by_id.has(tid):
		placed_positions_by_id[tid] = []
	(placed_positions_by_id[tid] as Array).append(pos)


static func _pick_weighted(candidates: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var total_weight: float = 0.0
	for c in candidates:
		total_weight += maxf(0.0, float(c.get("weight", 0.0)))
	if total_weight <= 0.0:
		return candidates[0]
	var roll: float = rng.randf_range(0.0, total_weight)
	var cumulative: float = 0.0
	for c in candidates:
		cumulative += maxf(0.0, float(c.get("weight", 0.0)))
		if roll < cumulative:
			return c
	return candidates[candidates.size() - 1]
