extends RefCounted
class_name RoomNavGrid
## Dual-layer 16x16 AStarGrid2D pathfinder for procedural dungeon rooms (ground vs. flying).

var width: int = 0
var height: int = 0
var tile_size: int = 16

var _ground_grid := AStarGrid2D.new()
var _flying_grid := AStarGrid2D.new()


func build(
	p_width: int,
	p_height: int,
	p_tile_size: int,
	floor_cells_set: Dictionary,
	blocked_ground: Dictionary,
	blocked_flying: Dictionary
) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	tile_size = maxi(1, p_tile_size)

	_configure_grid(_ground_grid)
	_configure_grid(_flying_grid)

	for y in range(height):
		for x in range(width):
			var cell := Vector2i(x, y)
			var is_floor: bool = floor_cells_set.has(cell)
			if not is_floor or blocked_ground.has(cell):
				_ground_grid.set_point_solid(cell, true)
			if not is_floor or blocked_flying.has(cell):
				_flying_grid.set_point_solid(cell, true)


func _configure_grid(grid: AStarGrid2D) -> void:
	grid.region = Rect2i(0, 0, width, height)
	grid.cell_size = Vector2(float(tile_size), float(tile_size))
	grid.offset = Vector2(float(tile_size) * 0.5, float(tile_size) * 0.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()


func world_to_cell(local_pos: Vector2) -> Vector2i:
	return Vector2i(
		clampi(floori(local_pos.x / float(tile_size)), 0, width - 1),
		clampi(floori(local_pos.y / float(tile_size)), 0, height - 1)
	)


func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.x) + 0.5) * float(tile_size), (float(cell.y) + 0.5) * float(tile_size))


func is_cell_walkable(cell: Vector2i, is_flying: bool = false) -> bool:
	if cell.x < 0 or cell.x >= width or cell.y < 0 or cell.y >= height:
		return false
	var grid: AStarGrid2D = _flying_grid if is_flying else _ground_grid
	return not grid.is_point_solid(cell)


func is_local_pos_walkable(local_pos: Vector2, is_flying: bool = false) -> bool:
	return is_cell_walkable(world_to_cell(local_pos), is_flying)


func nearest_walkable_cell(cell: Vector2i, is_flying: bool = false, max_radius: int = 4) -> Vector2i:
	if is_cell_walkable(cell, is_flying):
		return cell
	for r in range(1, max_radius + 1):
		var best_cell := Vector2i(-1, -1)
		var best_dist_sq: int = 999999
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var candidate := cell + Vector2i(dx, dy)
				if is_cell_walkable(candidate, is_flying):
					var d_sq: int = dx * dx + dy * dy
					if d_sq < best_dist_sq:
						best_dist_sq = d_sq
						best_cell = candidate
		if best_cell.x >= 0:
			return best_cell
	return cell


func find_local_path(from_local: Vector2, to_local: Vector2, is_flying: bool = false) -> PackedVector2Array:
	var grid: AStarGrid2D = _flying_grid if is_flying else _ground_grid
	var start_cell: Vector2i = nearest_walkable_cell(world_to_cell(from_local), is_flying, 4)
	var end_cell: Vector2i = nearest_walkable_cell(world_to_cell(to_local), is_flying, 4)
	if not is_cell_walkable(start_cell, is_flying) or not is_cell_walkable(end_cell, is_flying):
		return PackedVector2Array()
	var path: PackedVector2Array = grid.get_point_path(start_cell, end_cell)
	if path.size() > 1 and path[0].distance_to(from_local) <= float(tile_size) * 0.85:
		path = path.slice(1)
	return path
