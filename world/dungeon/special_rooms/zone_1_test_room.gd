extends "res://world/dungeon/special_room_base.gd"
## Dummy special room for testing random per-zone special room placement.
## Paints a cozy 24x16 stone chamber at runtime using the shared dungeon TileSet.
## Replace this room with your own TileMapLayer-painted scene later.

const TILE_SIZE: int = 16
const ROOM_W: int = 24
const ROOM_H: int = 16
const FLOOR_SOURCE_ID: int = 2
const WALL_SOURCE_ID: int = 1
const GRAY_STONE_POOL: Array = [
	{"coord": Vector2i(3, 1), "weight": 65},
	{"coord": Vector2i(0, 1), "weight": 25},
	{"coord": Vector2i(1, 2), "weight": 10},
]
const WALL_COORDS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(2, 0),
	Vector2i(3, 0),
]

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var wall_layer: TileMapLayer = $WallLayer


func _ready() -> void:
	_paint_dummy_chamber()
	super._ready()


func _paint_dummy_chamber() -> void:
	if floor_layer == null or wall_layer == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var cx: int = ROOM_W / 2
	var cy: int = ROOM_H / 2

	var open_north: bool = _subzone != null and _subzone.has_connection(&"NORTH")
	var open_south: bool = _subzone != null and _subzone.has_connection(&"SOUTH")
	var open_west: bool = _subzone != null and _subzone.has_connection(&"WEST")
	var open_east: bool = _subzone != null and _subzone.has_connection(&"EAST")
	var block_tiles: Dictionary = {}

	for y in range(ROOM_H):
		for x in range(ROOM_W):
			var is_border: bool = (x == 0 or x == ROOM_W - 1 or y == 0 or y == ROOM_H - 1)
			var is_door_gap: bool = (
				(open_north and y == 0 and (x == cx - 1 or x == cx))
				or (open_south and y == ROOM_H - 1 and (x == cx - 1 or x == cx))
				or (open_west and x == 0 and (y == cy - 1 or y == cy))
				or (open_east and x == ROOM_W - 1 and (y == cy - 1 or y == cy))
			)

			var block_pos := Vector2i(x >> 1, y >> 1)
			if not block_tiles.has(block_pos):
				block_tiles[block_pos] = _pick_weighted_tile(GRAY_STONE_POOL, rng)
			var tile_32: Vector2i = block_tiles[block_pos]
			var f_coord := Vector2i(tile_32.x * 2 + (x & 1), tile_32.y * 2 + (y & 1))
			floor_layer.set_cell(Vector2i(x, y), FLOOR_SOURCE_ID, f_coord)

			if is_border and not is_door_gap:
				var w_coord: Vector2i = WALL_COORDS[rng.randi_range(0, WALL_COORDS.size() - 1)]
				wall_layer.set_cell(Vector2i(x, y), WALL_SOURCE_ID, w_coord)


func _pick_weighted_tile(pool: Array, rng: RandomNumberGenerator) -> Vector2i:
	var total_weight: int = 0
	for entry in pool:
		total_weight += int(entry.get("weight", 1))
	var roll: int = rng.randi_range(0, total_weight - 1)
	var cumulative: int = 0
	for entry in pool:
		cumulative += int(entry.get("weight", 1))
		if roll < cumulative:
			return entry.get("coord", Vector2i(3, 1)) as Vector2i
	return Vector2i(3, 1)
