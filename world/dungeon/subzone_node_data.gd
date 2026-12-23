extends RefCounted
class_name SubzoneNodeData
## Runtime graph node representing a single subzone (A..E) in a procedural Zone run.

enum RoomType {
	ENTRANCE,
	COMBAT,
	BOSS,
	TREASURE,
	SHRINE,
	SHOP,
	FLOOR_EXIT,
	SPECIAL,
}

enum RoomShape {
	RECTANGLE,
	L_SHAPE,
	CROSS_WING,
	ALCOVE_HALL,
	BOSS_ARENA,
}

const DIR_NORTH: StringName = &"NORTH"
const DIR_SOUTH: StringName = &"SOUTH"
const DIR_EAST: StringName = &"EAST"
const DIR_WEST: StringName = &"WEST"

const ALL_DIRS: Array[StringName] = [DIR_NORTH, DIR_SOUTH, DIR_EAST, DIR_WEST]

var grid_pos: Vector2i = Vector2i.ZERO
var label: String = "A"
var room_type: RoomType = RoomType.COMBAT
var room_shape: RoomShape = RoomShape.RECTANGLE
var room_tile_size: Vector2i = Vector2i(56, 36)
## Maps direction StringName (NORTH/SOUTH/EAST/WEST) -> neighbor Vector2i.
var connections: Dictionary = {}
var room_seed: int = 0
## Resolved zone theme name from ZoneConfig (e.g. "WARM_DIRT", "DEEP_SLATE").
var theme_id: String = ""
var visited: bool = false
var cleared: bool = false
var boss_defeated: bool = false
var enemies_initialized: bool = false
## Optional SpecialRoomData resource when room_type == RoomType.SPECIAL.
var special_room_data: Resource = null
## Serialized enemy descriptors so backtracking remembers skipped vs. defeated monsters.
var remaining_enemies_data: Array[Dictionary] = []


static func dir_to_offset(dir: StringName) -> Vector2i:
	match dir:
		DIR_NORTH:
			return Vector2i(0, -1)
		DIR_SOUTH:
			return Vector2i(0, 1)
		DIR_EAST:
			return Vector2i(1, 0)
		DIR_WEST:
			return Vector2i(-1, 0)
	return Vector2i.ZERO


static func opposite_dir(dir: StringName) -> StringName:
	match dir:
		DIR_NORTH:
			return DIR_SOUTH
		DIR_SOUTH:
			return DIR_NORTH
		DIR_EAST:
			return DIR_WEST
		DIR_WEST:
			return DIR_EAST
	return &""


static func dir_to_spawn_name(dir: StringName) -> String:
	match dir:
		DIR_NORTH:
			return "FromNorth"
		DIR_SOUTH:
			return "FromSouth"
		DIR_EAST:
			return "FromEast"
		DIR_WEST:
			return "FromWest"
	return "Default"


func has_connection(dir: StringName) -> bool:
	return connections.has(dir)


func get_neighbor(dir: StringName) -> Vector2i:
	return connections.get(dir, grid_pos) as Vector2i


func mark_enemy_defeated(spawn_uid: StringName) -> void:
	for i in range(remaining_enemies_data.size() - 1, -1, -1):
		var entry: Dictionary = remaining_enemies_data[i]
		if StringName(entry.get("spawn_uid", &"")) == spawn_uid:
			remaining_enemies_data.remove_at(i)
			break
	if enemies_initialized and remaining_enemies_data.is_empty():
		cleared = true
