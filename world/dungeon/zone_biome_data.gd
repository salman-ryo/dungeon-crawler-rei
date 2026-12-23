@tool
extends Resource
class_name ZoneBiomeData
## Data-driven Zone & Biome configuration for procedural dungeon runs.
## Controls subzone count, smart room dimensions/shapes, swappable visual theme,
## encounter tables, elemental variant pools, and boss assignment.

const EncounterGroupDataScript = preload("res://world/props/encounter_group_data.gd")
const EnemyVariantDataScript = preload("res://entities/enemies/enemy_variant_data.gd")
const SpecialRoomDataScript = preload("res://world/dungeon/special_room_data.gd")
const ZoneConfigScript = preload("res://world/dungeon/zone_config.gd")

const DEFAULT_DUNGEON_TILESET_PATH := "res://assets/tilesets/dungeon/dungeon_tile_set.tres"

@export_group("Identity & Structure")
@export var zone_id: StringName = &""
@export var display_name: String = ""
@export var zone_order: int = 1
@export var biome_tags: Array[StringName] = []
@export_range(2, 4, 1) var min_floors: int = 2
@export_range(2, 4, 1) var max_floors: int = 4
@export_range(5, 12, 1) var min_subzones: int = 5
@export_range(5, 12, 1) var max_subzones: int = 9
@export var next_zone: ZoneBiomeData = null

@export_group("Smart Room Layout")
@export var min_room_tiles: Vector2i = Vector2i(46, 30)
@export var max_room_tiles: Vector2i = Vector2i(68, 44)
## Optional SubzoneNodeData.RoomShape filter (leave empty to allow all non-boss shapes).
@export var allowed_shapes: Array[int] = []

@export_group("Visual Theme")
## Falls back to the shared dungeon TileSet when left null.
@export var tile_set: TileSet = null
@export var floor_source_id: int = 0
@export var wall_source_id: int = 0
@export var accent_source_id: int = 0
@export var floor_atlas_coords: Array[Vector2i] = []
## Central external JSON zone config (e.g. res://data/zones/cavern.json) for themes, progressions & layers.
@export_file("*.json") var zone_config_path: String = ""
@export var wall_atlas_coords: Array[Vector2i] = []
@export var hazard_or_accent_coords: Array[Vector2i] = []
@export var prop_scenes: Array[PackedScene] = []
@export var ambient_modulate: Color = Color.WHITE
@export var music_id: StringName = &"dungeon"

@export_group("Combat & Elemental Rules")
## Optional explicit encounter groups; when empty, matching groups are filtered by biome_tags & zone_order.
@export var encounter_groups: Array[EncounterGroupDataScript] = []
@export var primary_variants: Array[EnemyVariantDataScript] = []
@export var mixed_variants: Array[EnemyVariantDataScript] = []
@export var allow_mixed_elements: bool = false
@export_range(0.0, 1.0, 0.05) var variant_apply_chance: float = 0.15
@export_range(0.0, 1.0, 0.05) var enlarged_elite_chance: float = 0.05
@export_range(0.0, 1.0, 0.05) var miniboss_spawn_chance: float = 0.0
@export var miniboss_scenes: Array[PackedScene] = []
@export var boss_scene: PackedScene = null

@export_group("Special Rooms")
## Handcrafted special rooms that can appear randomly on floors in this zone.
@export var special_rooms: Array[SpecialRoomDataScript] = []
## Maximum number of special rooms scheduled during a single run of this zone (0 = disabled).
@export_range(0, 5, 1) var max_special_rooms_per_run: int = 1


var _cached_config_path: String = ""
var _cached_config_mtime: int = 0
var _cached_zone_config: ZoneConfigScript = null


func get_zone_config() -> ZoneConfigScript:
	if zone_config_path.is_empty():
		return null
	var mtime: int = FileAccess.get_modified_time(zone_config_path) if FileAccess.file_exists(zone_config_path) else 0
	if _cached_zone_config == null or _cached_config_path != zone_config_path or _cached_config_mtime != mtime:
		_cached_config_path = zone_config_path
		_cached_config_mtime = mtime
		_cached_zone_config = ZoneConfigScript.load_from_json(zone_config_path)
	return _cached_zone_config


func get_effective_tile_set() -> TileSet:
	if tile_set != null:
		return tile_set
	return load(DEFAULT_DUNGEON_TILESET_PATH) as TileSet


func get_clamped_floor_bounds() -> Vector2i:
	var low: int = clampi(min_floors, 2, 4)
	var high: int = clampi(maxi(low, max_floors), 2, 4)
	return Vector2i(low, high)


func get_clamped_subzone_bounds() -> Vector2i:
	var low: int = clampi(min_subzones, 5, 12)
	var high: int = clampi(maxi(low, max_subzones), 5, 12)
	return Vector2i(low, high)


func get_clamped_room_size_bounds() -> Dictionary:
	var min_w: int = clampi(min_room_tiles.x, 36, 96)
	var min_h: int = clampi(min_room_tiles.y, 24, 64)
	var max_w: int = clampi(maxi(min_w, max_room_tiles.x), 36, 96)
	var max_h: int = clampi(maxi(min_h, max_room_tiles.y), 24, 64)
	return {
		"min": Vector2i(min_w, min_h),
		"max": Vector2i(max_w, max_h),
	}
