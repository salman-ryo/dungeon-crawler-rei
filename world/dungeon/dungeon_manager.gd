extends Node
## Autoload managing procedural dungeon runs, unlocked zones, subzone graph state,
## discrete room transitions, boss lock state, and Teleport Stone town escape.

const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const SubzoneNodeDataScript = preload("res://world/dungeon/subzone_node_data.gd")
const DungeonGeneratorScript = preload("res://world/dungeon/dungeon_generator.gd")

const PROCEDURAL_DUNGEON_SCENE_PATH := "res://world/dungeon/procedural_dungeon.tscn"
const VILLAGE_SCENE_PATH := "res://world/village/village.tscn"

signal run_started(zone: ZoneBiomeDataScript, subzone: SubzoneNodeDataScript)
signal run_ended
signal floor_changed(current_floor: int, total_floors: int)
signal subzone_transition_requested(target_subzone: SubzoneNodeDataScript, spawn_name: String)
signal subzone_entered(subzone: SubzoneNodeDataScript)
signal minimap_updated
signal zone_unlocked(zone: ZoneBiomeDataScript)
signal boss_lock_changed(locked: bool)
signal escape_to_town_requested

## Zone IDs unlocked for entry from Town's DungeonPortal.
var unlocked_zone_ids: Array[StringName] = [&"cavern"]
var newly_unlocked_zone_ids: Array[StringName] = []
## Cached ZoneBiomeData resources keyed by zone_id (populated as zones are registered/played).
var known_zones: Dictionary = {}

var active_zone: ZoneBiomeDataScript = null
var run_seed: int = 0
var current_floor: int = 0
var total_floors: int = 0
var subzone_graph: Dictionary = {} # Vector2i -> SubzoneNodeData
var current_grid_pos: Vector2i = Vector2i.ZERO
var is_in_dungeon: bool = false
var boss_fight_active: bool = false
var is_warping: bool = false
var pending_warp_style: int = 0
var pending_warp_screen_uv: Vector2 = Vector2(0.5, 0.5)
## Maps floor_number (1..total_floors) -> SpecialRoomData scheduled for this run.
var _scheduled_special_rooms: Dictionary = {}
var _used_special_room_ids: Dictionary = {}

const DEFAULT_ZONE_PATHS: Array[String] = [
	"res://data/zones/zone_1_cavern.tres",
	"res://data/zones/zone_2_venom_thicket.tres",
	"res://data/zones/zone_3_hell.tres",
]


func _ready() -> void:
	for path in DEFAULT_ZONE_PATHS:
		if ResourceLoader.exists(path):
			var z := load(path) as ZoneBiomeDataScript
			if z != null:
				register_zone(z)


func register_zone(zone: ZoneBiomeDataScript) -> void:
	if zone == null or zone.zone_id == &"":
		return
	known_zones[zone.zone_id] = zone


func is_zone_unlocked(zone_id: StringName) -> bool:
	return zone_id in unlocked_zone_ids


func is_zone_newly_unlocked(zone_id: StringName) -> bool:
	return zone_id in newly_unlocked_zone_ids


func clear_zone_newly_unlocked(zone_id: StringName) -> void:
	newly_unlocked_zone_ids.erase(zone_id)


func unlock_zone(zone: ZoneBiomeDataScript) -> void:
	if zone == null or zone.zone_id == &"":
		return
	register_zone(zone)
	if not (zone.zone_id in unlocked_zone_ids):
		unlocked_zone_ids.append(zone.zone_id)
		if not (zone.zone_id in newly_unlocked_zone_ids):
			newly_unlocked_zone_ids.append(zone.zone_id)
		zone_unlocked.emit(zone)


func get_unlocked_zones() -> Array[ZoneBiomeDataScript]:
	var result: Array[ZoneBiomeDataScript] = []
	for zone_id in unlocked_zone_ids:
		var z: Variant = known_zones.get(zone_id)
		if z is ZoneBiomeDataScript:
			result.append(z as ZoneBiomeDataScript)
	result.sort_custom(func(a: ZoneBiomeDataScript, b: ZoneBiomeDataScript) -> bool:
		return a.zone_order < b.zone_order
	)
	return result


func start_zone(zone: ZoneBiomeDataScript, seed_override: int = -1) -> bool:
	if zone == null:
		push_error("DungeonManager: Cannot start null ZoneBiomeData.")
		return false

	register_zone(zone)
	clear_zone_newly_unlocked(zone.zone_id)
	if zone.next_zone != null:
		register_zone(zone.next_zone)

	var rng := RandomNumberGenerator.new()
	if seed_override >= 0:
		run_seed = seed_override
		rng.seed = run_seed
	else:
		rng.randomize()
		run_seed = int(rng.seed & 0x7FFFFFFF)
		rng.seed = run_seed

	active_zone = zone
	var floor_bounds: Vector2i = zone.get_clamped_floor_bounds()
	total_floors = rng.randi_range(floor_bounds.x, floor_bounds.y)
	current_floor = 1
	_schedule_special_rooms_for_run(zone, total_floors, rng)

	var floor_seed: int = DungeonGeneratorScript.derive_floor_seed(run_seed, current_floor)
	subzone_graph = DungeonGeneratorScript.generate_floor_graph(
		zone,
		floor_seed,
		current_floor,
		total_floors,
		_scheduled_special_rooms.get(current_floor, null)
	)
	if subzone_graph.is_empty():
		return false

	current_grid_pos = Vector2i.ZERO
	boss_fight_active = false
	is_in_dungeon = true

	var start_subzone: SubzoneNodeDataScript = get_current_subzone()
	if start_subzone != null:
		start_subzone.visited = true
	floor_changed.emit(current_floor, total_floors)
	run_started.emit(active_zone, start_subzone)
	minimap_updated.emit()
	return true


func advance_to_next_floor() -> bool:
	if not is_in_dungeon or active_zone == null or boss_fight_active:
		return false
	if current_floor >= total_floors:
		return false

	current_floor += 1
	var floor_seed: int = DungeonGeneratorScript.derive_floor_seed(run_seed, current_floor)
	subzone_graph = DungeonGeneratorScript.generate_floor_graph(
		active_zone,
		floor_seed,
		current_floor,
		total_floors,
		_scheduled_special_rooms.get(current_floor, null)
	)
	if subzone_graph.is_empty():
		return false

	current_grid_pos = Vector2i.ZERO
	boss_fight_active = false

	var start_subzone: SubzoneNodeDataScript = get_current_subzone()
	if start_subzone != null:
		start_subzone.visited = true
	floor_changed.emit(current_floor, total_floors)
	minimap_updated.emit()
	subzone_transition_requested.emit(start_subzone, "Default")
	return true


func enter_zone_from_town(zone: ZoneBiomeDataScript, seed_override: int = -1) -> void:
	if not start_zone(zone, seed_override):
		clear_warp_state()
		return
	_request_main_load_zone(PROCEDURAL_DUNGEON_SCENE_PATH, "Default", true)


func get_current_subzone() -> SubzoneNodeDataScript:
	return subzone_graph.get(current_grid_pos, null) as SubzoneNodeDataScript


func get_subzone_at(grid_pos: Vector2i) -> SubzoneNodeDataScript:
	return subzone_graph.get(grid_pos, null) as SubzoneNodeDataScript


func transition_to_subzone(direction: StringName) -> void:
	if not is_in_dungeon or boss_fight_active:
		return
	var current: SubzoneNodeDataScript = get_current_subzone()
	if current == null or not current.has_connection(direction):
		return

	var target_pos: Vector2i = current.get_neighbor(direction)
	var target: SubzoneNodeDataScript = get_subzone_at(target_pos)
	if target == null:
		return

	current_grid_pos = target_pos
	target.visited = true
	var entry_dir: StringName = SubzoneNodeDataScript.opposite_dir(direction)
	var spawn_name: String = SubzoneNodeDataScript.dir_to_spawn_name(entry_dir)

	minimap_updated.emit()
	subzone_transition_requested.emit(target, spawn_name)


func notify_subzone_entered(subzone: SubzoneNodeDataScript) -> void:
	subzone_entered.emit(subzone)
	minimap_updated.emit()


func set_boss_fight_active(active: bool) -> void:
	if boss_fight_active == active:
		return
	boss_fight_active = active
	boss_lock_changed.emit(boss_fight_active)


func on_boss_defeated() -> void:
	set_boss_fight_active(false)
	var current: SubzoneNodeDataScript = get_current_subzone()
	if current != null:
		current.boss_defeated = true
		current.cleared = true
	if active_zone != null and active_zone.next_zone != null:
		unlock_zone(active_zone.next_zone)
	minimap_updated.emit()


func exit_to_town() -> void:
	_clear_run_state()
	escape_to_town_requested.emit()
	_request_main_load_zone(VILLAGE_SCENE_PATH, "DungeonExit", true)


## Safely bypasses boss door locks for Teleport Stone / emergency escape; resets undefeated boss.
func force_escape_to_town() -> void:
	_clear_run_state()
	escape_to_town_requested.emit()
	_request_main_load_zone(VILLAGE_SCENE_PATH, "DungeonExit", true)


## Escapes from a dungeon and arrives directly on Oakhaven Village's TeleportCircle.
func escape_to_town_at_circle() -> void:
	_clear_run_state()
	escape_to_town_requested.emit()
	_request_main_load_zone(VILLAGE_SCENE_PATH, "TeleportCircleSpawn", true)


func get_hud_title() -> String:
	if not is_in_dungeon or active_zone == null:
		return ""
	var subzone: SubzoneNodeDataScript = get_current_subzone()
	var label: String = subzone.label if subzone != null else "A"
	if current_floor >= 1:
		return "%s F%d - %s" % [active_zone.display_name, current_floor, label]
	return "%s - %s" % [active_zone.display_name, label]


func reset_run_state() -> void:
	clear_warp_state()
	_clear_run_state()


func clear_warp_state() -> void:
	is_warping = false
	pending_warp_style = 0
	pending_warp_screen_uv = Vector2(0.5, 0.5)


func export_save_data() -> Dictionary:
	var zones_out: Array[String] = []
	for z in unlocked_zone_ids:
		zones_out.append(String(z))
	return {
		"unlocked_zone_ids": zones_out,
	}


func import_save_data(data: Dictionary) -> void:
	unlocked_zone_ids.clear()
	var saved_zones: Array = data.get("unlocked_zone_ids", ["cavern"])
	for z in saved_zones:
		var zid := StringName(String(z))
		if zid != &"" and not (zid in unlocked_zone_ids):
			unlocked_zone_ids.append(zid)
	if unlocked_zone_ids.is_empty():
		unlocked_zone_ids.append(&"cavern")


func _clear_run_state() -> void:
	set_boss_fight_active(false)
	is_in_dungeon = false
	active_zone = null
	current_floor = 0
	total_floors = 0
	subzone_graph.clear()
	_scheduled_special_rooms.clear()
	_used_special_room_ids.clear()
	current_grid_pos = Vector2i.ZERO
	run_ended.emit()
	minimap_updated.emit()


func _schedule_special_rooms_for_run(zone: ZoneBiomeDataScript, floor_count: int, rng: RandomNumberGenerator) -> void:
	_scheduled_special_rooms.clear()
	_used_special_room_ids.clear()
	if zone == null or zone.special_rooms.is_empty() or zone.max_special_rooms_per_run <= 0:
		return

	var available_floors: Array[int] = []
	for f in range(1, floor_count + 1):
		available_floors.append(f)

	var pool: Array = zone.special_rooms.duplicate()
	# Shuffle candidate rooms so multiple rooms compete fairly when capped by max_special_rooms_per_run.
	for i in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

	var scheduled_count: int = 0
	for entry in pool:
		if scheduled_count >= zone.max_special_rooms_per_run or available_floors.is_empty():
			break
		if entry == null or entry.room_scene == null:
			continue
		if entry.once_per_run and entry.room_id != &"" and _used_special_room_ids.has(entry.room_id):
			continue
		if entry.spawn_chance < 1.0 and rng.randf() > entry.spawn_chance:
			continue

		var valid_floors: Array[int] = []
		for f in available_floors:
			if f < entry.min_floor:
				continue
			if entry.max_floor > 0 and f > entry.max_floor:
				continue
			valid_floors.append(f)

		if valid_floors.is_empty():
			continue

		var picked_floor: int = valid_floors[rng.randi_range(0, valid_floors.size() - 1)]
		_scheduled_special_rooms[picked_floor] = entry
		available_floors.erase(picked_floor)
		if entry.room_id != &"":
			_used_special_room_ids[entry.room_id] = true
		scheduled_count += 1


func _request_main_load_zone(zone_path: String, spawn_name: String, use_transition: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	if tree.current_scene.has_method("load_zone"):
		tree.current_scene.call_deferred("load_zone", zone_path, spawn_name, use_transition)
