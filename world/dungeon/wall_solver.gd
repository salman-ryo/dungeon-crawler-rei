extends RefCounted
class_name WallSolver
## Zone-agnostic procedural wall solver using external ZoneConfig data.
## Classifies perimeter walls (with 2-row south-facing north caps/faces),
## overhang corners, thin wall spurs, open doorway jambs, multi-tile rock/monolith
## structures, and organic multi-tier cave rock outcrops, then paints weighted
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

	var walls_layer_cfg: Dictionary = config.resolve_walls_layer_settings(theme_name)
	var ts_path: String = String(walls_layer_cfg.get("tileset_path", config.tileset_path))
	if not ts_path.is_empty() and ResourceLoader.exists(ts_path):
		var custom_ts: TileSet = load(ts_path) as TileSet
		if custom_ts != null:
			wall_layer.tile_set = custom_ts
	if wall_layer.tile_set != null and wall_layer.tile_set.tile_size.x > 0 and wall_layer.tile_set.tile_size.y > 0:
		wall_layer.scale = Vector2(
			16.0 / float(wall_layer.tile_set.tile_size.x),
			16.0 / float(wall_layer.tile_set.tile_size.y)
		)
	else:
		wall_layer.scale = Vector2.ONE

	var source_id: int = int(walls_layer_cfg.get("source_id", 1))
	var north_height: int = int(walls_theme.get("north_wall_height", 2))
	var door_openings: Array = layout.get("door_openings", []) as Array
	var room_size: Vector2i = layout.get("room_size", Vector2i.ZERO) as Vector2i

	var pillar_info: Dictionary = _detect_interior_pillar_components(wall_cells, floor_cells_set)
	var pillar_cells: Dictionary = pillar_info["cells"] as Dictionary
	var pillar_components: Array = pillar_info["components"] as Array

	var classified: Dictionary = {} # Vector2i -> { "role": String, "near_door": bool }
	var direct_coords: Dictionary = {} # Vector2i -> Vector2i (stamped multi-tile structures)

	_classify_interior_components(pillar_components, walls_theme, classified, direct_coords, rng)
	_classify_perimeter_and_void(
		wall_cells, floor_cells_set, pillar_cells, door_openings, north_height, room_size, walls_theme, classified
	)

	var assigned: Dictionary = _assign_tiles(walls_theme, classified, rng)

	for raw_pos in assigned.keys():
		var pos: Vector2i = raw_pos as Vector2i
		var tile: Dictionary = assigned[pos] as Dictionary
		wall_layer.set_cell(pos, source_id, tile["coords"] as Vector2i)

	for raw_pos in direct_coords.keys():
		var pos: Vector2i = raw_pos as Vector2i
		wall_layer.set_cell(pos, source_id, direct_coords[pos] as Vector2i)

	return true


static func _detect_interior_pillar_components(wall_cells: Dictionary, floor_cells_set: Dictionary) -> Dictionary:
	## Any connected component of wall_cells that never touches VOID (only borders FLOOR or WALL)
	## is an interior cave formation / pillar obstacle.
	var pillar_cells: Dictionary = {}
	var components: Array = []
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
			components.append(comp)
			for c in comp:
				pillar_cells[c] = true

	return {"cells": pillar_cells, "components": components}


static func _classify_interior_components(
	components: Array,
	walls_theme: Dictionary,
	classified: Dictionary,
	direct_coords: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var structures: Dictionary = walls_theme.get("structures", {}) as Dictionary

	for raw_comp in components:
		var comp: Array[Vector2i] = raw_comp as Array[Vector2i]
		if comp.is_empty():
			continue

		var min_x: int = 999999
		var max_x: int = -999999
		var min_y: int = 999999
		var max_y: int = -999999
		var comp_set: Dictionary = {}
		for p in comp:
			comp_set[p] = true
			min_x = mini(min_x, p.x)
			max_x = maxi(max_x, p.x)
			min_y = mini(min_y, p.y)
			max_y = maxi(max_y, p.y)

		var w: int = max_x - min_x + 1
		var h: int = max_y - min_y + 1
		var is_rect: bool = (comp.size() == w * h)

		# Try stamping a dedicated multi-tile cave structure (monoliths, buttresses, spires).
		var struct_key: String = "%dx%d" % [w, h]
		if is_rect and structures.has(struct_key):
			var variants: Array = structures[struct_key] as Array
			var picked_struct: Dictionary = _pick_weighted_dict(variants, rng)
			var grid: Array = picked_struct.get("grid", []) as Array
			if grid.size() == h:
				var valid_grid: bool = true
				for ry in range(h):
					if not (grid[ry] is Array) or (grid[ry] as Array).size() != w:
						valid_grid = false
						break
				if valid_grid:
					for ry in range(h):
						var row_arr: Array = grid[ry] as Array
						for rx in range(w):
							var raw_c = row_arr[rx]
							if raw_c is Array and (raw_c as Array).size() >= 2:
								var pos := Vector2i(min_x + rx, min_y + ry)
								direct_coords[pos] = Vector2i(int(raw_c[0]), int(raw_c[1]))
					continue

		# Organic / multi-tier cave rock outcrop solver:
		# 1. Separate lower/upper cliff tiers cleanly from the plateau ceiling above so adjacent
		#    stepped columns never collide between Top Rim, Overhang, and Upper Cliff rows.
		var min_col_h: int = 999
		var col_ys: Dictionary = {}
		for p in comp:
			if not col_ys.has(p.x):
				col_ys[p.x] = []
			(col_ys[p.x] as Array).append(p.y)
		for raw_x in col_ys.keys():
			min_col_h = mini(min_col_h, (col_ys[raw_x] as Array).size())

		var cliff_depth: int = 2 if min_col_h >= 4 else (1 if min_col_h >= 3 else 0)
		var cliff_lower_set: Dictionary = {}
		var cliff_upper_set: Dictionary = {}
		var plateau_set: Dictionary = {}

		if cliff_depth == 0:
			# Fallback for thin <=2-tall shapes.
			for p in comp:
				var has_n: bool = comp_set.has(p + DIR_N)
				var has_s: bool = comp_set.has(p + DIR_S)
				var has_w: bool = comp_set.has(p + DIR_W)
				var has_e: bool = comp_set.has(p + DIR_E)
				var role: String = "solid_fill"
				if not has_s and not has_n:
					role = "pillar_single" if (not has_w and not has_e) else ("thin_horiz_l" if not has_w else ("thin_horiz_r" if not has_e else "thin_horiz_mid"))
				elif not has_s:
					role = "pillar_s_face" if (not has_w and not has_e) else ("pillar_sw_face" if not has_w else ("pillar_se_face" if not has_e else "cliff_s_face"))
				else:
					role = "pillar_n_cap_solo" if (not has_w and not has_e) else ("thin_back_l" if not has_w else ("thin_back_r" if not has_e else "thin_back_mid"))
				classified[p] = {"role": role, "near_door": false}
			continue

		for p in comp:
			if not comp_set.has(p + DIR_S):
				cliff_lower_set[p] = true
				if cliff_depth >= 2 and comp_set.has(p + DIR_N):
					cliff_upper_set[p + DIR_N] = true

		for p in comp:
			if not cliff_lower_set.has(p) and not cliff_upper_set.has(p):
				plateau_set[p] = true

		# 2. Classify Lower Cliff, Upper Cliff, and 8-neighbor Plateau Autotile.
		for raw_p in cliff_lower_set.keys():
			var p: Vector2i = raw_p as Vector2i
			var has_w: bool = cliff_lower_set.has(p + DIR_W)
			var has_e: bool = cliff_lower_set.has(p + DIR_E)
			var role: String = "pillar_s_face" if (not has_w and not has_e) else ("pillar_sw_face" if not has_w else ("pillar_se_face" if not has_e else "cliff_s_face"))
			classified[p] = {"role": role, "near_door": false}

		for raw_p in cliff_upper_set.keys():
			var p: Vector2i = raw_p as Vector2i
			var has_w: bool = cliff_upper_set.has(p + DIR_W)
			var has_e: bool = cliff_upper_set.has(p + DIR_E)
			var role: String = "pillar_upper_mid" if (not has_w and not has_e) else ("cliff_upper_sw" if not has_w else ("cliff_upper_se" if not has_e else "cliff_upper_mid"))
			classified[p] = {"role": role, "near_door": false}

		for raw_p in plateau_set.keys():
			var p: Vector2i = raw_p as Vector2i
			var p_n: bool = plateau_set.has(p + DIR_N)
			var p_s: bool = plateau_set.has(p + DIR_S)
			var p_w: bool = plateau_set.has(p + DIR_W)
			var p_e: bool = plateau_set.has(p + DIR_E)
			var p_nw: bool = plateau_set.has(p + DIR_NW)
			var p_ne: bool = plateau_set.has(p + DIR_NE)
			var p_sw: bool = plateau_set.has(p + DIR_SW)
			var p_se: bool = plateau_set.has(p + DIR_SE)

			var role: String = "solid_fill"
			if not p_s:
				# South overhang lip directly above Upper/Lower Cliff.
				if not p_w and not p_e:
					role = "thin_pillar_solo"
				elif not p_w:
					role = "overhang_sw"
				elif not p_e:
					role = "overhang_se"
				else:
					role = "north_cap"
			elif not p_n:
				# Top plateau rim.
				if not p_w and not p_e:
					role = "thin_pillar_solo"
				elif not p_w:
					role = "bevel_nw" if (p_e and not p_se) else "pillar_nw_cap"
				elif not p_e:
					role = "bevel_ne" if (p_w and not p_sw) else "pillar_ne_cap"
				else:
					role = "pillar_n_cap"
			else:
				# Middle plateau & concave stepped corners.
				if not p_w and not p_e:
					role = "thin_vert_mid"
				elif not p_w:
					role = "pillar_w_mid"
				elif not p_e:
					role = "pillar_e_mid"
				elif not p_nw:
					role = "plateau_inner_nw"
				elif not p_ne:
					role = "plateau_inner_ne"
				elif not p_sw:
					role = "plateau_inner_sw"
				elif not p_se:
					role = "plateau_inner_se"
				else:
					role = "solid_fill"

			classified[p] = {"role": role, "near_door": false}


static func _classify_perimeter_and_void(
	wall_cells: Dictionary,
	floor_cells_set: Dictionary,
	pillar_cells: Dictionary,
	door_openings: Array,
	north_height: int,
	room_size: Vector2i,
	walls_theme: Dictionary,
	classified: Dictionary
) -> void:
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
			if wall_cells.has(jl) and floor_cells_set.has(jl + DIR_S) and not floor_cells_set.has(jl + DIR_W):
				classified[jl] = {"role": "door_jamb_n_face_l", "near_door": true}
				if north_height >= 2 and not floor_cells_set.has(jl + DIR_N) and not wall_cells.has(jl + DIR_N):
					classified[jl + DIR_N] = {"role": "door_jamb_n_cap_l", "near_door": true}
			if wall_cells.has(jr) and floor_cells_set.has(jr + DIR_S) and not floor_cells_set.has(jr + DIR_E):
				classified[jr] = {"role": "door_jamb_n_face_r", "near_door": true}
				if north_height >= 2 and not floor_cells_set.has(jr + DIR_N) and not wall_cells.has(jr + DIR_N):
					classified[jr + DIR_N] = {"role": "door_jamb_n_cap_r", "near_door": true}

		elif dir_str == "SOUTH":
			var left_c: Vector2i = c0 if c0.x < c1.x else c1
			var right_c: Vector2i = c1 if c0.x < c1.x else c0
			var jl: Vector2i = left_c + DIR_W
			var jr: Vector2i = right_c + DIR_E
			if wall_cells.has(jl) and floor_cells_set.has(jl + DIR_N) and not floor_cells_set.has(jl + DIR_W):
				classified[jl] = {"role": "door_jamb_s_l", "near_door": true}
			if wall_cells.has(jr) and floor_cells_set.has(jr + DIR_N) and not floor_cells_set.has(jr + DIR_E):
				classified[jr] = {"role": "door_jamb_s_r", "near_door": true}

		elif dir_str == "WEST":
			var top_c: Vector2i = c0 if c0.y < c1.y else c1
			var bot_c: Vector2i = c1 if c0.y < c1.y else c0
			var jt: Vector2i = top_c + DIR_N
			var jb: Vector2i = bot_c + DIR_S
			if wall_cells.has(jt) and floor_cells_set.has(jt + DIR_E) and not wall_cells.has(jt + DIR_E):
				classified[jt] = {"role": "door_jamb_w_top", "near_door": true}
			if wall_cells.has(jb) and floor_cells_set.has(jb + DIR_E) and not wall_cells.has(jb + DIR_E):
				classified[jb] = {"role": "door_jamb_w_bot", "near_door": true}

		elif dir_str == "EAST":
			var top_c: Vector2i = c0 if c0.y < c1.y else c1
			var bot_c: Vector2i = c1 if c0.y < c1.y else c0
			var jt: Vector2i = top_c + DIR_N
			var jb: Vector2i = bot_c + DIR_S
			if wall_cells.has(jt) and floor_cells_set.has(jt + DIR_W) and not wall_cells.has(jt + DIR_W):
				classified[jt] = {"role": "door_jamb_e_top", "near_door": true}
			if wall_cells.has(jb) and floor_cells_set.has(jb + DIR_W) and not wall_cells.has(jb + DIR_W):
				classified[jb] = {"role": "door_jamb_e_bot", "near_door": true}

	# Classify perimeter walls and synthesize 2-row north caps into VOID.
	for raw_pos in wall_cells.keys():
		var p: Vector2i = raw_pos as Vector2i
		if pillar_cells.has(p) or classified.has(p):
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

		if f_n and f_s and f_w and f_e:
			role = "thin_pillar_solo"
		elif f_n and f_s:
			if f_w and not f_e:
				role = "thin_horiz_l"
			elif f_e and not f_w:
				role = "thin_horiz_r"
			else:
				role = "thin_horiz_mid"
		elif f_w and f_e:
			if f_n and not f_s:
				role = "thin_vert_n"
			elif f_s and not f_n:
				role = "thin_vert_s"
			else:
				role = "thin_vert_mid"
		elif f_s and not f_n and not f_w and not f_e:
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
			elif f_se and f_sw:
				role = "north_face"
				cap_role = "north_cap"
			elif f_ne and f_nw:
				role = "south_lip"

		classified[p] = {"role": role, "near_door": near_door}

		if north_height >= 2 and not cap_role.is_empty():
			var cap_pos: Vector2i = p + DIR_N
			if not wall_cells.has(cap_pos) and not floor_cells_set.has(cap_pos) and not forbidden_caps.has(cap_pos) and not classified.has(cap_pos):
				classified[cap_pos] = {"role": cap_role, "near_door": near_door}

	# Corner transition pass: connect vertical wall rims smoothly into horizontal overhang lips
	# directly above protruding corners (`inner_nw` and `inner_ne`), and convert `west_edge`/`east_edge`
	# above `door_jamb_n_face_*` as well.
	var tiles_by_role: Dictionary = walls_theme.get("tiles_by_role", {}) as Dictionary
	for raw_pos in classified.keys():
		var pos: Vector2i = raw_pos as Vector2i
		var info: Dictionary = classified[pos] as Dictionary
		var r: String = String(info["role"])
		if r == "west_edge" and classified.has(pos + DIR_S):
			var south_role: String = String((classified[pos + DIR_S] as Dictionary)["role"])
			if (south_role == "inner_nw" or south_role == "door_jamb_n_face_l") and tiles_by_role.has("west_overhang_corner"):
				info["role"] = "west_overhang_corner"
		elif r == "east_edge" and classified.has(pos + DIR_S):
			var south_role: String = String((classified[pos + DIR_S] as Dictionary)["role"])
			if (south_role == "inner_ne" or south_role == "door_jamb_n_face_r") and tiles_by_role.has("east_overhang_corner"):
				info["role"] = "east_overhang_corner"

	# Fill remaining exterior VOID cells inside room bounds with carved bedrock (leaving doorway lanes open),
	# and line the outer edges of doorway lanes with matching plateau rims so corridors extend cleanly to room bounds.
	if room_size.x > 0 and room_size.y > 0 and tiles_by_role.has("void_fill"):
		var forbidden_void: Dictionary = forbidden_caps.duplicate()
		var lane_border_roles: Dictionary = {} # Vector2i -> String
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

			if dir_str == "NORTH":
				var left_x: int = mini(c0.x, c1.x)
				var right_x: int = maxi(c0.x, c1.x)
				var top_y: int = mini(c0.y, c1.y)
				for y in range(0, top_y):
					lane_border_roles[Vector2i(left_x - 1, y)] = "west_edge"
					lane_border_roles[Vector2i(right_x + 1, y)] = "east_edge"
			elif dir_str == "SOUTH":
				var left_x: int = mini(c0.x, c1.x)
				var right_x: int = maxi(c0.x, c1.x)
				var bot_y: int = maxi(c0.y, c1.y)
				for y in range(bot_y + 1, room_size.y):
					lane_border_roles[Vector2i(left_x - 1, y)] = "west_edge"
					lane_border_roles[Vector2i(right_x + 1, y)] = "east_edge"
			elif dir_str == "WEST":
				var top_y: int = mini(c0.y, c1.y)
				var bot_y: int = maxi(c0.y, c1.y)
				var left_x: int = mini(c0.x, c1.x)
				for x in range(0, left_x):
					lane_border_roles[Vector2i(x, top_y - 1)] = "north_cap"
					lane_border_roles[Vector2i(x, bot_y + 1)] = "south_lip"
			elif dir_str == "EAST":
				var top_y: int = mini(c0.y, c1.y)
				var bot_y: int = maxi(c0.y, c1.y)
				var right_x: int = maxi(c0.x, c1.x)
				for x in range(right_x + 1, room_size.x):
					lane_border_roles[Vector2i(x, top_y - 1)] = "north_cap"
					lane_border_roles[Vector2i(x, bot_y + 1)] = "south_lip"

		for raw_bp in lane_border_roles.keys():
			var bp: Vector2i = raw_bp as Vector2i
			if bp.x < 0 or bp.x >= room_size.x or bp.y < 0 or bp.y >= room_size.y:
				continue
			if classified.has(bp) or floor_cells_set.has(bp) or wall_cells.has(bp) or forbidden_void.has(bp):
				continue
			classified[bp] = {"role": String(lane_border_roles[bp]), "near_door": true}

		for y in range(room_size.y):
			for x in range(room_size.x):
				var vp := Vector2i(x, y)
				if classified.has(vp) or floor_cells_set.has(vp) or wall_cells.has(vp) or forbidden_void.has(vp):
					continue
				classified[vp] = {"role": "void_fill", "near_door": false}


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

	# Pass A: Solve all non-cap and non-upper-cliff cells first so north_face can lock
	# paired north_cap tiles above via `pair_with`, and lower cliff faces can lock
	# matching Upper Cliff tiles above via `pair_upper`.
	for raw_pos in sorted_positions:
		var pos: Vector2i = raw_pos as Vector2i
		var info: Dictionary = classified[pos] as Dictionary
		var role: String = String(info["role"])
		if role == "north_cap" or role == "cliff_upper_mid" or role == "cliff_upper_sw" or role == "cliff_upper_se":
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

		if role == "cliff_s_face" or role == "pillar_sw_face" or role == "pillar_se_face":
			var up_pos: Vector2i = pos + DIR_N
			if classified.has(up_pos):
				var up_role: String = String((classified[up_pos] as Dictionary)["role"])
				if up_role == "cliff_upper_mid" or up_role == "cliff_upper_sw" or up_role == "cliff_upper_se":
					var pair_upper_id: String = String(picked.get("pair_upper", ""))
					if not pair_upper_id.is_empty() and tiles_by_id.has(pair_upper_id):
						var upper_tile: Dictionary = tiles_by_id[pair_upper_id] as Dictionary
						assigned[up_pos] = upper_tile
						_record_placement(placed_positions_by_id, String(upper_tile["id"]), up_pos)

	# Pass B: Fill remaining north_cap and cliff_upper_* cells not locked by pairing.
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
		# Graceful fallbacks for extended roles on older zone configs.
		var fallback_role: String = _get_role_fallback(role)
		if not fallback_role.is_empty():
			pool = tiles_by_role.get(fallback_role, []) as Array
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
		for raw_t in pool:
			var t: Dictionary = raw_t as Dictionary
			if float(t.get("weight", 0.0)) > 0.0:
				candidates.append(t)
		if candidates.is_empty():
			return pool[0] as Dictionary

	return _pick_weighted_dict(candidates, rng)


static func _get_role_fallback(role: String) -> String:
	match role:
		"west_overhang_corner": return "west_edge"
		"east_overhang_corner": return "east_edge"
		"cliff_s_face": return "pillar_s_face"
		"cliff_upper_mid", "cliff_upper_sw", "cliff_upper_se": return "solid_fill"
		"overhang_sw", "overhang_se": return "north_cap"
		"thin_back_l", "thin_back_r", "thin_back_mid": return "pillar_n_cap"
		"bevel_nw": return "pillar_nw_cap"
		"bevel_ne": return "pillar_ne_cap"
		"plateau_inner_nw", "plateau_inner_ne", "plateau_inner_sw", "plateau_inner_se": return "solid_fill"
		"pillar_n_cap_solo", "pillar_upper_mid", "thin_pillar_solo": return "pillar_single"
		"thin_horiz_l", "thin_horiz_r", "thin_horiz_mid": return "north_face"
		"thin_vert_n", "thin_vert_s", "thin_vert_mid": return "pillar_single"
		_: return ""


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


static func _pick_weighted_dict(candidates: Array, rng: RandomNumberGenerator) -> Dictionary:
	if candidates.is_empty():
		return {}
	var total_weight: float = 0.0
	for raw_c in candidates:
		if raw_c is Dictionary:
			total_weight += maxf(0.0, float((raw_c as Dictionary).get("weight", 0.0)))
	if total_weight <= 0.0:
		return candidates[0] as Dictionary
	var roll: float = rng.randf_range(0.0, total_weight)
	var cumulative: float = 0.0
	for raw_c in candidates:
		if not (raw_c is Dictionary):
			continue
		var c: Dictionary = raw_c as Dictionary
		cumulative += maxf(0.0, float(c.get("weight", 0.0)))
		if roll < cumulative:
			return c
	return candidates[candidates.size() - 1] as Dictionary
