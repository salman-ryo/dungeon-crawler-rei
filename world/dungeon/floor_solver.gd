extends RefCounted
class_name FloorSolver
## 100% zone-agnostic procedural floor solver using external FloorZoneConfig data.
## Assigns cohesive per-room themes, optional portal pads, directional paths,
## and socket/wall-adjacency constrained 32x32 tiles onto a 16x16 TileMapLayer.

const FloorZoneConfigScript = preload("res://world/dungeon/floor_zone_config.gd")

const CARDINAL_DIRS := [
	{"dir": "N", "opp": "S", "offset": Vector2i(0, -1)},
	{"dir": "E", "opp": "W", "offset": Vector2i(1, 0)},
	{"dir": "S", "opp": "N", "offset": Vector2i(0, 1)},
	{"dir": "W", "opp": "E", "offset": Vector2i(-1, 0)},
]


static func solve_and_paint(
	config: FloorZoneConfigScript,
	floor_layer: TileMapLayer,
	layout: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	if config == null or floor_layer == null:
		return

	if not config.tileset_path.is_empty() and ResourceLoader.exists(config.tileset_path):
		var custom_ts: TileSet = load(config.tileset_path) as TileSet
		if custom_ts != null:
			floor_layer.tile_set = custom_ts

	var floor_cells: Array = layout.get("floor_cells", []) as Array
	if floor_cells.is_empty():
		return
	var wall_cells: Dictionary = layout.get("wall_cells", {}) as Dictionary
	var room_type: String = String(layout.get("room_type", "combat"))
	var depth: int = maxi(1, int(layout.get("depth", 1)))
	var portal_cell: Vector2i = layout.get("portal_cell", Vector2i(-1, -1)) as Vector2i

	var theme_name: String = _select_room_theme(config, room_type, depth, rng)
	var main_theme: Dictionary = config.get_theme(theme_name)
	if main_theme.is_empty():
		return

	# Build 32x32 logical block metadata from 16x16 floor cells.
	var blocks: Dictionary = {} # Vector2i -> Dictionary
	var min_b := Vector2i(999999, 999999)
	var max_b := Vector2i(-999999, -999999)

	for raw_cell in floor_cells:
		var cell: Vector2i = raw_cell as Vector2i
		var bpos := Vector2i(cell.x >> 1, cell.y >> 1)
		if not blocks.has(bpos):
			blocks[bpos] = {
				"pos": bpos,
				"is_wall_adj": false,
				"is_portal_pad": false,
			}
			min_b.x = mini(min_b.x, bpos.x)
			min_b.y = mini(min_b.y, bpos.y)
			max_b.x = maxi(max_b.x, bpos.x)
			max_b.y = maxi(max_b.y, bpos.y)

		var info: Dictionary = blocks[bpos]
		if not bool(info["is_wall_adj"]):
			for d in CARDINAL_DIRS:
				var nc: Vector2i = cell + (d["offset"] as Vector2i)
				if wall_cells.has(nc):
					info["is_wall_adj"] = true
					break

	# Mark optional portal pad blocks.
	var portal_pad: Dictionary = config.room_rules.get("portal_pad", {}) as Dictionary
	var pad_enabled: bool = bool(portal_pad.get("enabled", false))
	var pad_theme_name: String = String(portal_pad.get("theme", ""))
	var pad_theme: Dictionary = config.get_theme(pad_theme_name) if (pad_enabled and not pad_theme_name.is_empty()) else {}
	if pad_enabled and not pad_theme.is_empty() and portal_cell.x >= 0 and portal_cell.y >= 0:
		var center_b := Vector2i(portal_cell.x >> 1, portal_cell.y >> 1)
		var radius: int = maxi(0, int(portal_pad.get("radius", 1)))
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var bp := center_b + Vector2i(dx, dy)
				if blocks.has(bp):
					(blocks[bp] as Dictionary)["is_portal_pad"] = true

	var assigned: Dictionary = {} # Vector2i -> Dictionary (tile entry)

	# Optional directional path pre-pass (e.g. vertical mine track/path).
	_apply_path_rules(main_theme, blocks, min_b, max_b, assigned, rng)

	# Deterministic scanline solve across all remaining blocks.
	var sorted_blocks: Array = blocks.keys()
	sorted_blocks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x
	)

	for raw_bp in sorted_blocks:
		var bp: Vector2i = raw_bp as Vector2i
		if assigned.has(bp):
			continue
		var info: Dictionary = blocks[bp]
		var active_theme: Dictionary = pad_theme if (bool(info["is_portal_pad"]) and not pad_theme.is_empty()) else main_theme
		assigned[bp] = _pick_constrained_tile(active_theme, bp, info, assigned, rng)

	# Paint every 16x16 floor cell from its 32x32 block's assigned tile.
	for raw_cell in floor_cells:
		var cell: Vector2i = raw_cell as Vector2i
		var bp := Vector2i(cell.x >> 1, cell.y >> 1)
		var tile: Dictionary = assigned.get(bp, main_theme["base_tile"]) as Dictionary
		var base_coord: Vector2i = tile["coords"] as Vector2i
		var sub_coord := Vector2i(base_coord.x * 2 + (cell.x & 1), base_coord.y * 2 + (cell.y & 1))
		floor_layer.set_cell(cell, config.source_id, sub_coord)


static func _select_room_theme(config: FloorZoneConfigScript, room_type: String, depth: int, rng: RandomNumberGenerator) -> String:
	var rules: Dictionary = config.room_rules
	var special_rooms: Dictionary = rules.get("special_rooms", {}) as Dictionary
	if special_rooms.has(room_type):
		var special_theme: String = String(special_rooms[room_type])
		if not config.get_theme(special_theme).is_empty():
			return special_theme

	var depth_rules: Variant = rules.get("depth_rules", [])
	if depth_rules is Array:
		for raw_rule in (depth_rules as Array):
			if not (raw_rule is Dictionary):
				continue
			var rule: Dictionary = raw_rule as Dictionary
			var min_d: int = int(rule.get("min_depth", 1))
			var max_d: int = int(rule.get("max_depth", 999))
			if depth >= min_d and depth <= max_d:
				var candidates: Variant = rule.get("themes", [])
				if candidates is Array and not (candidates as Array).is_empty():
					var arr := candidates as Array
					var chosen: String = String(arr[rng.randi_range(0, arr.size() - 1)])
					if not config.get_theme(chosen).is_empty():
						return chosen

	return String(rules.get("default_theme", ""))


static func _apply_path_rules(
	theme: Dictionary,
	blocks: Dictionary,
	min_b: Vector2i,
	max_b: Vector2i,
	assigned: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var path_rules: Dictionary = theme.get("path_rules", {}) as Dictionary
	if not bool(path_rules.get("enabled", false)):
		return

	var axis: String = String(path_rules.get("axis", "vertical"))
	var min_span: int = int(path_rules.get("min_room_span", 5))
	var span: int = (max_b.y - min_b.y + 1) if axis == "vertical" else (max_b.x - min_b.x + 1)
	if span < min_span:
		return

	var chance: float = float(path_rules.get("chance", 0.5))
	if rng.randf() > chance:
		return

	var tile_id: String = String(path_rules.get("tile_id", ""))
	var tiles_by_id: Dictionary = theme.get("tiles_by_id", {}) as Dictionary
	if not tiles_by_id.has(tile_id):
		return
	var path_tile: Dictionary = tiles_by_id[tile_id] as Dictionary

	if axis == "vertical":
		var mid_x: int = (min_b.x + max_b.x) / 2
		var target_x: int = clampi(mid_x + rng.randi_range(-1, 1), min_b.x + 1, max_b.x - 1)
		for y in range(min_b.y, max_b.y + 1):
			var bp := Vector2i(target_x, y)
			if not blocks.has(bp):
				continue
			var info: Dictionary = blocks[bp]
			if bool(info["is_wall_adj"]) or bool(info["is_portal_pad"]):
				continue
			assigned[bp] = path_tile
	else:
		var mid_y: int = (min_b.y + max_b.y) / 2
		var target_y: int = clampi(mid_y + rng.randi_range(-1, 1), min_b.y + 1, max_b.y - 1)
		for x in range(min_b.x, max_b.x + 1):
			var bp := Vector2i(x, target_y)
			if not blocks.has(bp):
				continue
			var info: Dictionary = blocks[bp]
			if bool(info["is_wall_adj"]) or bool(info["is_portal_pad"]):
				continue
			assigned[bp] = path_tile


static func _pick_constrained_tile(
	theme: Dictionary,
	bpos: Vector2i,
	info: Dictionary,
	assigned: Dictionary,
	rng: RandomNumberGenerator
) -> Dictionary:
	var is_wall_adj: bool = bool(info["is_wall_adj"])
	var candidates: Array[Dictionary] = []
	var tiles: Array = theme.get("tiles", []) as Array

	for raw_t in tiles:
		var t: Dictionary = raw_t as Dictionary
		if String(t.get("role", "")) == "path":
			continue
		if bool(t.get("wall_adjacent_only", false)) and not is_wall_adj:
			continue
		if bool(t.get("forbid_wall_adjacent", false)) and is_wall_adj:
			continue
		if not _matches_neighbors(t, bpos, assigned):
			continue
		if int(t.get("weight", 0)) > 0:
			candidates.append(t)

	if candidates.is_empty():
		return theme["base_tile"] as Dictionary

	return _pick_weighted(candidates, rng)


static func _matches_neighbors(tile: Dictionary, bpos: Vector2i, assigned: Dictionary) -> bool:
	var tid: String = String(tile["id"])
	var allow_same: bool = bool(tile.get("allow_adjacent_same", true))
	var sockets: Dictionary = tile.get("sockets", {}) as Dictionary

	for d in CARDINAL_DIRS:
		var npos: Vector2i = bpos + (d["offset"] as Vector2i)
		if not assigned.has(npos):
			continue
		var neighbor: Dictionary = assigned[npos] as Dictionary
		if not allow_same and String(neighbor["id"]) == tid:
			return false
		var my_sock: String = String(sockets.get(d["dir"], ""))
		var nb_sock: String = String((neighbor.get("sockets", {}) as Dictionary).get(d["opp"], ""))
		if not my_sock.is_empty() and not nb_sock.is_empty() and my_sock != nb_sock:
			return false

	return true


static func _pick_weighted(candidates: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var total_weight: int = 0
	for c in candidates:
		total_weight += int(c.get("weight", 0))
	if total_weight <= 0:
		return candidates[0]
	var roll: int = rng.randi_range(0, total_weight - 1)
	var cumulative: int = 0
	for c in candidates:
		cumulative += int(c.get("weight", 0))
		if roll < cumulative:
			return c
	return candidates[candidates.size() - 1]
