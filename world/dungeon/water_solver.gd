extends RefCounted
class_name WaterSolver
## Zone-agnostic procedural pond/water solver using external ZoneConfig data.
## Only spawns water in themes that explicitly define an enabled `water` section.
## Uses exact open-basin detection, asymmetric recentering, Simplex noise + rotated
## radial falloff, Moore Cellular Automata smoothing, and 47-tile Blob autotiling.

const ZoneConfigScript = preload("res://world/dungeon/zone_config.gd")

const DIR_N  := Vector2i(0, -1)
const DIR_NE := Vector2i(1, -1)
const DIR_E  := Vector2i(1, 0)
const DIR_SE := Vector2i(1, 1)
const DIR_S  := Vector2i(0, 1)
const DIR_SW := Vector2i(-1, 1)
const DIR_W  := Vector2i(-1, 0)
const DIR_NW := Vector2i(-1, -1)
const CARDINALS := [DIR_N, DIR_E, DIR_S, DIR_W]
const MOORE_DIRS := [DIR_N, DIR_NE, DIR_E, DIR_SE, DIR_S, DIR_SW, DIR_W, DIR_NW]


static func solve_and_paint(
	config: ZoneConfigScript,
	water_layer: TileMapLayer,
	layout: Dictionary,
	rng: RandomNumberGenerator
) -> Array[Vector2i]:
	var painted_cells: Array[Vector2i] = []
	if config == null or water_layer == null:
		return painted_cells

	var room_type: String = String(layout.get("room_type", "combat"))
	var depth: int = maxi(1, int(layout.get("depth", 1)))
	var theme_name: String = String(layout.get("theme_id", ""))
	if theme_name.is_empty():
		theme_name = config.resolve_fallback_theme(room_type, depth, rng)

	# Strict theme check: if this theme has no `water` config, do not spawn water.
	var water_theme: Dictionary = config.get_water_theme(theme_name)
	if water_theme.is_empty() or not bool(water_theme.get("enabled", false)):
		return painted_cells

	var allowed_types: Array = water_theme.get("allowed_room_types", []) as Array
	if not allowed_types.is_empty() and not allowed_types.has(room_type):
		return painted_cells

	var force_water: bool = bool(layout.get("force_water_chokepoint", false))
	var chance: float = float(water_theme.get("room_chance", 0.08))
	if not force_water and rng.randf() > chance:
		return painted_cells

	var water_layer_cfg: Dictionary = config.get_layer_config("water")
	var ts_path: String = String(water_layer_cfg.get("tileset_path", config.tileset_path))
	if not ts_path.is_empty() and ResourceLoader.exists(ts_path):
		var custom_ts: TileSet = load(ts_path) as TileSet
		if custom_ts != null:
			water_layer.tile_set = custom_ts

	var floor_cells_set: Dictionary = layout.get("floor_cells_set", {}) as Dictionary
	var wall_cells: Dictionary = layout.get("wall_cells", {}) as Dictionary
	var protected_cells: Dictionary = layout.get("protected_cells", {}) as Dictionary
	if floor_cells_set.is_empty():
		return painted_cells

	var margin: int = maxi(2, int(water_theme.get("wall_margin", 3)))
	var eligible: Dictionary = _collect_eligible_cells(floor_cells_set, wall_cells, protected_cells, margin)
	if eligible.size() < 20:
		return painted_cells

	var min_cells: int = maxi(14, int(water_theme.get("min_cells", 24)))
	var max_cells: int = maxi(min_cells, int(water_theme.get("max_cells", 72)))
	var preferred_center: Vector2i = layout.get("preferred_pond_center", Vector2i(-1, -1)) as Vector2i
	var pond_set: Dictionary = _generate_pond_noise_ca(eligible, min_cells, max_cells, rng, preferred_center)
	if pond_set.size() < mini(14, min_cells):
		return painted_cells

	var source_id: int = int(water_layer_cfg.get("source_id", 4))
	var uses_blob: bool = bool(water_theme.get("uses_blob_mask", false))
	var tiles_by_mask: Dictionary = water_theme.get("tiles_by_mask", {}) as Dictionary
	var fallback_tile: Dictionary = water_theme.get("fallback_tile", {}) as Dictionary

	for raw_cell in pond_set.keys():
		var cell: Vector2i = raw_cell as Vector2i
		var mask: int = _compute_blob_mask(pond_set, cell) if uses_blob else _compute_cardinal_mask(pond_set, cell)
		var pool: Array = tiles_by_mask.get(mask, []) as Array
		var tile: Dictionary = _pick_weighted(pool, rng) if not pool.is_empty() else fallback_tile
		if not tile.is_empty():
			water_layer.set_cell(cell, source_id, tile["coords"] as Vector2i)
			painted_cells.append(cell)

	return painted_cells


static func _compute_cardinal_mask(pond_set: Dictionary, cell: Vector2i) -> int:
	var mask: int = 0
	if pond_set.has(cell + DIR_N): mask |= 1
	if pond_set.has(cell + DIR_E): mask |= 2
	if pond_set.has(cell + DIR_S): mask |= 4
	if pond_set.has(cell + DIR_W): mask |= 8
	return mask


static func _compute_blob_mask(pond_set: Dictionary, cell: Vector2i) -> int:
	var n: bool = pond_set.has(cell + DIR_N)
	var e: bool = pond_set.has(cell + DIR_E)
	var s: bool = pond_set.has(cell + DIR_S)
	var w: bool = pond_set.has(cell + DIR_W)
	var mask: int = 0
	if n: mask |= 1
	if n and e and pond_set.has(cell + DIR_NE): mask |= 2
	if e: mask |= 4
	if s and e and pond_set.has(cell + DIR_SE): mask |= 8
	if s: mask |= 16
	if s and w and pond_set.has(cell + DIR_SW): mask |= 32
	if w: mask |= 64
	if n and w and pond_set.has(cell + DIR_NW): mask |= 128
	return mask


static func _collect_eligible_cells(
	floor_cells_set: Dictionary,
	wall_cells: Dictionary,
	protected_cells: Dictionary,
	margin: int
) -> Dictionary:
	## Keep `margin` walkable tiles away from walls/pillars/void, while respecting
	## `protected_cells` directly (since spawns/doors/portals already use a generous radius).
	var eligible: Dictionary = {}
	for raw_cell in floor_cells_set.keys():
		var c: Vector2i = raw_cell as Vector2i
		if protected_cells.has(c):
			continue
		var ok: bool = true
		for dy in range(-margin, margin + 1):
			for dx in range(-margin, margin + 1):
				var nc := c + Vector2i(dx, dy)
				if wall_cells.has(nc) or not floor_cells_set.has(nc):
					ok = false
					break
			if not ok:
				break
		if ok:
			eligible[c] = true
	return eligible


static func _generate_pond_noise_ca(
	eligible: Dictionary,
	min_cells: int,
	max_cells: int,
	rng: RandomNumberGenerator,
	preferred_center: Vector2i = Vector2i(-1, -1)
) -> Dictionary:
	# 1. Exact scan of every eligible cell's square clearance radius (no random misses).
	var candidates: Array[Dictionary] = []
	var best_r: int = 0

	for raw_c in eligible.keys():
		var c: Vector2i = raw_c as Vector2i
		var r: int = 0
		while r < 8:
			var next_r: int = r + 1
			var full_ring: bool = true
			for dy in range(-next_r, next_r + 1):
				for dx in range(-next_r, next_r + 1):
					if absi(dx) != next_r and absi(dy) != next_r:
						continue
					if not eligible.has(c + Vector2i(dx, dy)):
						full_ring = false
						break
				if not full_ring:
					break
			if not full_ring:
				break
			r = next_r
		if r >= 2:
			candidates.append({"pos": c, "r": r})
			best_r = maxi(best_r, r)

	if candidates.is_empty():
		return {}

	var chosen: Dictionary = {}
	if preferred_center.x >= 0 and preferred_center.y >= 0:
		var best_dist_sq: float = INF
		for entry in candidates:
			var pos: Vector2i = entry["pos"] as Vector2i
			var d_sq: float = Vector2(pos - preferred_center).length_squared()
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				chosen = entry
	if chosen.is_empty():
		var top_candidates: Array[Dictionary] = []
		var min_pick_r: int = maxi(2, best_r - 1)
		for entry in candidates:
			if int(entry["r"]) >= min_pick_r:
				top_candidates.append(entry)
		chosen = top_candidates[rng.randi_range(0, top_candidates.size() - 1)]
	var center: Vector2i = chosen["pos"] as Vector2i
	var open_r: int = int(chosen["r"])

	# Expand asymmetrically left/right/up/down and recenter to the true basin midpoint.
	var box: Rect2i = _expand_open_box(eligible, center, open_r)
	center = Vector2i(box.position.x + box.size.x / 2, box.position.y + box.size.y / 2)
	var rx_avail: float = maxf(2.0, float(box.size.x - 1) * 0.5)
	var ry_avail: float = maxf(2.0, float(box.size.y - 1) * 0.5)

	var target_area: float = rng.randf_range(float(min_cells), float(max_cells))
	var base_r: float = sqrt(target_area / (PI * 0.68))
	var aspect: float = rng.randf_range(0.78, 1.32)
	var rx: float = clampf(base_r * aspect, 2.8, rx_avail)
	var ry: float = clampf(base_r / aspect, 2.5, ry_avail)
	if rx > ry * 1.75:
		rx = ry * 1.75
	elif ry > rx * 1.75:
		ry = rx * 1.75

	# Try up to 3 noise seeds / slightly relaxed threshold if noise dips below min_cells.
	var best_pond: Dictionary = {}
	var thresholds := [0.39, 0.36, 0.33]
	for attempt in range(3):
		var pond: Dictionary = _sample_noise_and_smooth(
			eligible, center, rx, ry, float(thresholds[attempt]), rng
		)
		if pond.size() > best_pond.size():
			best_pond = pond
		if best_pond.size() >= min_cells:
			break

	return best_pond


static func _sample_noise_and_smooth(
	eligible: Dictionary,
	center: Vector2i,
	rx: float,
	ry: float,
	threshold: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	var rot: float = rng.randf_range(-0.65, 0.65)
	var cos_a: float = cos(rot)
	var sin_a: float = sin(rot)

	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.18
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 2

	var bound: int = int(ceilf(maxf(rx, ry))) + 1
	var pond: Dictionary = {}

	for dy in range(-bound, bound + 1):
		for dx in range(-bound, bound + 1):
			var c: Vector2i = center + Vector2i(dx, dy)
			if not eligible.has(c):
				continue
			var ux: float = float(dx) * cos_a - float(dy) * sin_a
			var uy: float = float(dx) * sin_a + float(dy) * cos_a
			var d: float = sqrt((ux / rx) * (ux / rx) + (uy / ry) * (uy / ry))
			if d >= 1.0:
				continue
			var n01: float = (noise.get_noise_2d(float(c.x), float(c.y)) + 1.0) * 0.5
			var score: float = (1.0 - d) * 0.78 + n01 * 0.38
			if score >= threshold:
				pond[c] = true

	if pond.is_empty():
		return pond

	for _pass in range(2):
		var to_add: Array[Vector2i] = []
		var to_remove: Array[Vector2i] = []
		for dy in range(-bound, bound + 1):
			for dx in range(-bound, bound + 1):
				var c: Vector2i = center + Vector2i(dx, dy)
				if not eligible.has(c):
					continue
				if absi(dx) >= bound or absi(dy) >= bound:
					continue
				var moore: int = 0
				for mdir in MOORE_DIRS:
					if pond.has(c + (mdir as Vector2i)):
						moore += 1
				var card: int = 0
				for cdir in CARDINALS:
					if pond.has(c + (cdir as Vector2i)):
						card += 1

				if pond.has(c):
					if moore < 4 or card < 2:
						to_remove.append(c)
				else:
					if moore >= 5 and card >= 3:
						to_add.append(c)

		for c in to_add:
			pond[c] = true
		for c in to_remove:
			pond.erase(c)

	return _largest_connected_component(pond)


static func _expand_open_box(eligible: Dictionary, center: Vector2i, open_r: int) -> Rect2i:
	var x0: int = center.x - open_r
	var x1: int = center.x + open_r
	var y0: int = center.y - open_r
	var y1: int = center.y + open_r

	for _step in range(8):
		var grew: bool = false
		if (x1 - x0) < 14 and _col_ok(eligible, x0 - 1, y0, y1):
			x0 -= 1
			grew = true
		if (x1 - x0) < 14 and _col_ok(eligible, x1 + 1, y0, y1):
			x1 += 1
			grew = true
		if (y1 - y0) < 12 and _row_ok(eligible, y0 - 1, x0, x1):
			y0 -= 1
			grew = true
		if (y1 - y0) < 12 and _row_ok(eligible, y1 + 1, x0, x1):
			y1 += 1
			grew = true
		if not grew:
			break

	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


static func _col_ok(eligible: Dictionary, x: int, y0: int, y1: int) -> bool:
	for y in range(y0, y1 + 1):
		if not eligible.has(Vector2i(x, y)):
			return false
	return true


static func _row_ok(eligible: Dictionary, y: int, x0: int, x1: int) -> bool:
	for x in range(x0, x1 + 1):
		if not eligible.has(Vector2i(x, y)):
			return false
	return true


static func _largest_connected_component(pond: Dictionary) -> Dictionary:
	if pond.is_empty():
		return pond
	var visited: Dictionary = {}
	var best_comp: Dictionary = {}

	for raw_start in pond.keys():
		var start: Vector2i = raw_start as Vector2i
		if visited.has(start):
			continue
		var comp: Dictionary = {}
		var queue: Array[Vector2i] = [start]
		visited[start] = true
		while not queue.is_empty():
			var curr: Vector2i = queue.pop_front()
			comp[curr] = true
			for d in CARDINALS:
				var nb: Vector2i = curr + (d as Vector2i)
				if pond.has(nb) and not visited.has(nb):
					visited[nb] = true
					queue.append(nb)
		if comp.size() > best_comp.size():
			best_comp = comp

	return best_comp


static func _pick_weighted(candidates: Array, rng: RandomNumberGenerator) -> Dictionary:
	var total_weight: float = 0.0
	for raw_c in candidates:
		total_weight += maxf(0.0, float((raw_c as Dictionary).get("weight", 0.0)))
	if total_weight <= 0.0:
		return candidates[0] as Dictionary
	var roll: float = rng.randf_range(0.0, total_weight)
	var cumulative: float = 0.0
	for raw_c in candidates:
		var c: Dictionary = raw_c as Dictionary
		cumulative += maxf(0.0, float(c.get("weight", 0.0)))
		if roll < cumulative:
			return c
	return candidates[candidates.size() - 1] as Dictionary
