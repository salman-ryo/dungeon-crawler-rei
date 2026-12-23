extends RefCounted
class_name DungeonGenerator
## Generates a connected 2D grid graph of SubzoneNodeData (A..L) for a single floor of a ZoneBiomeData run.

const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const SubzoneNodeDataScript = preload("res://world/dungeon/subzone_node_data.gd")
const SpecialRoomDataScript = preload("res://world/dungeon/special_room_data.gd")
const ZoneConfigScript = preload("res://world/dungeon/zone_config.gd")

const LABELS: Array[String] = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L"]
const NORMAL_SHAPES: Array[int] = [
	SubzoneNodeDataScript.RoomShape.RECTANGLE,
	SubzoneNodeDataScript.RoomShape.L_SHAPE,
	SubzoneNodeDataScript.RoomShape.CROSS_WING,
	SubzoneNodeDataScript.RoomShape.ALCOVE_HALL,
]


static func generate_zone_graph(zone: ZoneBiomeDataScript, run_seed: int = -1) -> Dictionary:
	return generate_floor_graph(zone, run_seed, 1, 1)


static func derive_floor_seed(run_seed: int, floor_number: int) -> int:
	var mixed: int = run_seed * 2654435761 ^ floor_number * 19349663 ^ 982451653
	return absi(mixed) & 0x7FFFFFFF


static func generate_floor_graph(
	zone: ZoneBiomeDataScript,
	floor_seed: int = -1,
	floor_number: int = 1,
	total_floors: int = 1,
	scheduled_special_room: SpecialRoomDataScript = null
) -> Dictionary:
	if zone == null:
		push_error("DungeonGenerator: Cannot generate graph with null ZoneBiomeData.")
		return {}

	var rng := RandomNumberGenerator.new()
	if floor_seed >= 0:
		rng.seed = floor_seed
	else:
		rng.randomize()
		floor_seed = int(rng.seed & 0x7FFFFFFF)

	var bounds: Vector2i = zone.get_clamped_subzone_bounds()
	var subzone_count: int = rng.randi_range(bounds.x, bounds.y)

	# 1. Build connected 2D grid positions starting at (0, 0) via constrained branching walk.
	var positions: Array[Vector2i] = [Vector2i.ZERO]
	var occupied: Dictionary = {Vector2i.ZERO: true}
	var current: Vector2i = Vector2i.ZERO
	var edges: Dictionary = {} # Vector2i -> Array[StringName]
	edges[Vector2i.ZERO] = []

	var safety: int = 0
	while positions.size() < subzone_count and safety < 128:
		safety += 1
		# Occasionally branch from an earlier node to create forks/L-bends.
		if positions.size() > 1 and rng.randf() < 0.35:
			current = positions[rng.randi_range(0, positions.size() - 1)]

		var candidates: Array[Dictionary] = []
		for dir in SubzoneNodeDataScript.ALL_DIRS:
			var next_pos: Vector2i = current + SubzoneNodeDataScript.dir_to_offset(dir)
			if not occupied.has(next_pos):
				candidates.append({"dir": dir, "pos": next_pos})

		if candidates.is_empty():
			current = positions[rng.randi_range(0, positions.size() - 1)]
			continue

		var pick: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
		var dir_picked: StringName = pick["dir"]
		var next_pos: Vector2i = pick["pos"]

		occupied[next_pos] = true
		positions.append(next_pos)
		edges[next_pos] = []
		(edges[current] as Array).append(dir_picked)
		(edges[next_pos] as Array).append(SubzoneNodeDataScript.opposite_dir(dir_picked))
		current = next_pos

	# Optional small loop connection for N >= 4 so layouts occasionally have a shortcut.
	if positions.size() >= 4 and rng.randf() < 0.3:
		_try_add_extra_loop_edge(positions, occupied, edges, rng)

	# 2. BFS from (0, 0) to order subzones by graph distance.
	var bfs_order: Array[Vector2i] = []
	var dist_map: Dictionary = {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var node_pos: Vector2i = queue.pop_front()
		bfs_order.append(node_pos)
		var node_dirs: Array = edges.get(node_pos, [])
		for dir in node_dirs:
			var neighbor: Vector2i = node_pos + SubzoneNodeDataScript.dir_to_offset(dir)
			if not dist_map.has(neighbor):
				dist_map[neighbor] = int(dist_map[node_pos]) + 1
				queue.append(neighbor)

	# 3. Instantiate SubzoneNodeData with labels A..L, room types, shapes, and deterministic seeds.
	var graph: Dictionary = {}
	var size_bounds: Dictionary = zone.get_clamped_room_size_bounds()
	var min_size: Vector2i = size_bounds["min"]
	var max_size: Vector2i = size_bounds["max"]
	var is_final_floor: bool = (floor_number >= total_floors)

	for i in range(bfs_order.size()):
		var pos: Vector2i = bfs_order[i]
		var subzone := SubzoneNodeDataScript.new()
		subzone.grid_pos = pos
		subzone.label = LABELS[i] if i < LABELS.size() else str(i + 1)
		subzone.room_seed = _derive_room_seed(floor_seed, pos, i)

		var room_rng := RandomNumberGenerator.new()
		room_rng.seed = subzone.room_seed

		var is_entrance: bool = (i == 0)
		var is_last: bool = (i == bfs_order.size() - 1)
		var is_boss: bool = is_last and is_final_floor
		var is_floor_exit: bool = is_last and not is_final_floor

		if is_entrance:
			subzone.room_type = SubzoneNodeDataScript.RoomType.ENTRANCE
			subzone.visited = true
		elif is_boss:
			subzone.room_type = SubzoneNodeDataScript.RoomType.BOSS
		elif is_floor_exit:
			subzone.room_type = SubzoneNodeDataScript.RoomType.FLOOR_EXIT
		else:
			subzone.room_type = SubzoneNodeDataScript.RoomType.COMBAT

		if is_boss:
			subzone.room_shape = SubzoneNodeDataScript.RoomShape.BOSS_ARENA
			var boss_min_w: int = maxi(min_size.x, 54)
			var boss_min_h: int = maxi(min_size.y, 36)
			subzone.room_tile_size = Vector2i(
				room_rng.randi_range(boss_min_w, maxi(boss_min_w, max_size.x)),
				room_rng.randi_range(boss_min_h, maxi(boss_min_h, max_size.y))
			)
		else:
			subzone.room_shape = _pick_room_shape(zone, room_rng)
			subzone.room_tile_size = Vector2i(
				room_rng.randi_range(min_size.x, max_size.x),
				room_rng.randi_range(min_size.y, max_size.y)
			)

		var node_dirs: Array = edges.get(pos, [])
		for dir in node_dirs:
			subzone.connections[dir] = pos + SubzoneNodeDataScript.dir_to_offset(dir)

		graph[pos] = subzone

	if scheduled_special_room != null and scheduled_special_room.room_scene != null:
		_assign_special_room(graph, scheduled_special_room, rng)

	_assign_floor_themes(zone, graph, bfs_order, floor_number, rng)

	return graph


static func _assign_floor_themes(
	zone: ZoneBiomeDataScript,
	graph: Dictionary,
	bfs_order: Array[Vector2i],
	floor_number: int,
	rng: RandomNumberGenerator
) -> void:
	var zone_cfg: ZoneConfigScript = zone.get_zone_config()
	if zone_cfg == null:
		return

	var ordered_nodes: Array = []
	for pos in bfs_order:
		var node: SubzoneNodeDataScript = graph.get(pos) as SubzoneNodeDataScript
		if node != null:
			ordered_nodes.append(node)

	var room_type_resolver := func(node: SubzoneNodeDataScript) -> String:
		match node.room_type:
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

	var resolved: Dictionary = zone_cfg.resolve_floor_room_themes(floor_number, ordered_nodes, room_type_resolver, rng)
	for pos in resolved.keys():
		var node: SubzoneNodeDataScript = graph.get(pos) as SubzoneNodeDataScript
		if node != null:
			node.theme_id = String(resolved[pos])


static func _assign_special_room(
	graph: Dictionary,
	special_room: SpecialRoomDataScript,
	rng: RandomNumberGenerator
) -> void:
	var dead_end_candidates: Array[SubzoneNodeDataScript] = []
	var fallback_candidates: Array[SubzoneNodeDataScript] = []

	for value in graph.values():
		var node: SubzoneNodeDataScript = value as SubzoneNodeDataScript
		if node == null:
			continue
		if node.room_type != SubzoneNodeDataScript.RoomType.COMBAT:
			continue
		if node.connections.size() == 1:
			dead_end_candidates.append(node)
		fallback_candidates.append(node)

	var pool: Array[SubzoneNodeDataScript] = dead_end_candidates if not dead_end_candidates.is_empty() else fallback_candidates
	if pool.is_empty():
		return

	var chosen: SubzoneNodeDataScript = pool[rng.randi_range(0, pool.size() - 1)]
	chosen.room_type = SubzoneNodeDataScript.RoomType.SPECIAL
	chosen.special_room_data = special_room
	if special_room.peaceful:
		chosen.enemies_initialized = true
		chosen.cleared = true


static func get_ordered_nodes(graph: Dictionary) -> Array[SubzoneNodeDataScript]:
	var nodes: Array[SubzoneNodeDataScript] = []
	for value in graph.values():
		if value is SubzoneNodeDataScript:
			nodes.append(value as SubzoneNodeDataScript)
	nodes.sort_custom(func(a: SubzoneNodeDataScript, b: SubzoneNodeDataScript) -> bool:
		return a.label < b.label
	)
	return nodes


static func _try_add_extra_loop_edge(
	positions: Array[Vector2i],
	occupied: Dictionary,
	edges: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var shuffled: Array[Vector2i] = positions.duplicate()
	for i in range(shuffled.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Vector2i = shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp

	for pos in shuffled:
		for dir in SubzoneNodeDataScript.ALL_DIRS:
			var neighbor: Vector2i = pos + SubzoneNodeDataScript.dir_to_offset(dir)
			if occupied.has(neighbor) and not (dir in (edges[pos] as Array)):
				(edges[pos] as Array).append(dir)
				(edges[neighbor] as Array).append(SubzoneNodeDataScript.opposite_dir(dir))
				return


static func _pick_room_shape(zone: ZoneBiomeDataScript, rng: RandomNumberGenerator) -> SubzoneNodeDataScript.RoomShape:
	var pool: Array[int] = []
	for shape_id in zone.allowed_shapes:
		if shape_id in NORMAL_SHAPES:
			pool.append(shape_id)
	if pool.is_empty():
		pool = NORMAL_SHAPES
	return pool[rng.randi_range(0, pool.size() - 1)] as SubzoneNodeDataScript.RoomShape


static func _derive_room_seed(run_seed: int, grid_pos: Vector2i, index: int) -> int:
	var mixed: int = run_seed * 73856093 ^ grid_pos.x * 19349663 ^ grid_pos.y * 83492791 ^ (index + 1) * 2654435761
	return absi(mixed) & 0x7FFFFFFF
