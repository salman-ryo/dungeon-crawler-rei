extends Node2D

const TransitionOverlayScript = preload("res://ui/overlays/transition_overlay.gd")
const TeleportWarpVFX = preload("res://combat/vfx/teleport_warp_vfx.gd")

signal room_ready(floor_layer: TileMapLayer, spawn_position: Vector2)
signal zone_exit_requested(target_zone_path: String, target_spawn_name: String)

@onready var room_container: Node2D = $CurrentRoom

@export_file("*.tscn") var starting_room_path: String = "res://world/dungeon/room_2.tscn"
@export var transition_grace_seconds: float = 0.35

var _starting_spawn_name: String = "Default"
var _current_room: Node2D = null
var _current_room_path: String = ""
var _room_instances: Dictionary = {}
var _is_transitioning: bool = false
var _transition_overlay: TransitionOverlayScript = null


func set_spawn_name(spawn_name: String) -> void:
	_starting_spawn_name = spawn_name if not spawn_name.is_empty() else "Default"


func set_transition_overlay(overlay: TransitionOverlayScript) -> void:
	_transition_overlay = overlay


func _ready() -> void:
	AudioManager.play_music(&"dungeon")
	call_deferred("load_room", starting_room_path, _starting_spawn_name, false)


func _exit_tree() -> void:
	AudioManager.stop_music(0.0)
	for room in _room_instances.values():
		if is_instance_valid(room) and not (room as Node).is_inside_tree():
			(room as Node).queue_free()
	_room_instances.clear()


func load_room(room_path: String, spawn_name: String, use_transition: bool = false) -> void:
	_is_transitioning = true
	var using_overlay: bool = use_transition and is_instance_valid(_transition_overlay)
	var warp_style: int = DungeonManager.pending_warp_style if using_overlay else 0
	var warp_uv: Vector2 = DungeonManager.pending_warp_screen_uv
	var cached_room: Variant = _room_instances.get(room_path)
	var is_cached: bool = cached_room is Node2D and is_instance_valid(cached_room)

	if using_overlay:
		var fade_out_time: float = 0.15 if is_cached else 0.18
		if warp_style != TeleportWarpVFX.WarpStyle.NONE:
			await _transition_overlay.warp_out(0.24, warp_uv, TeleportWarpVFX.get_style_color(warp_style), _get_room_loading_label(room_path))
		else:
			await _transition_overlay.fade_out(fade_out_time, _get_room_loading_label(room_path))
		if not is_inside_tree():
			DungeonManager.clear_warp_state()
			return

	if is_instance_valid(_current_room):
		_current_room.visible = false
		_current_room.process_mode = Node.PROCESS_MODE_DISABLED
		if _current_room.get_parent() == room_container:
			room_container.remove_child(_current_room)
		_current_room = null

	if is_cached:
		_current_room = cached_room as Node2D
		_current_room.visible = true
		_current_room.process_mode = Node.PROCESS_MODE_INHERIT
	else:
		var packed_room: PackedScene = null
		if using_overlay:
			packed_room = await _transition_overlay.load_scene_async(room_path)
		else:
			packed_room = load(room_path) as PackedScene

		if not is_inside_tree():
			return
		if packed_room == null:
			push_error("Could not load room: " + room_path)
			if using_overlay:
				await _transition_overlay.fade_in(0.2)
			_is_transitioning = false
			return

		_current_room = packed_room.instantiate() as Node2D
		if _current_room == null:
			push_error("Room root is not a Node2D: " + room_path)
			if using_overlay:
				await _transition_overlay.fade_in(0.2)
			_is_transitioning = false
			return
		_room_instances[room_path] = _current_room

	_current_room_path = room_path

	var room_doors: Array[Area2D] = []
	var doors_node: Node = _current_room.get_node_or_null("Doors")
	if doors_node != null:
		for door in doors_node.get_children():
			if door is Area2D and door.has_signal("player_entered_door"):
				var door_area: Area2D = door as Area2D
				door_area.monitoring = false
				if not door_area.is_connected("player_entered_door", _on_door_entered):
					door_area.connect("player_entered_door", _on_door_entered)
				room_doors.append(door_area)

	var room_portals: Array[Area2D] = []
	var portals_node: Node = _current_room.get_node_or_null("Portals")
	if portals_node != null:
		for portal in portals_node.get_children():
			if portal is Area2D and portal.has_signal("player_entered_portal"):
				var portal_area: Area2D = portal as Area2D
				portal_area.monitoring = false
				if not portal_area.is_connected("player_entered_portal", _on_portal_entered):
					portal_area.connect("player_entered_portal", _on_portal_entered)
				room_portals.append(portal_area)

	room_container.add_child(_current_room)

	var spawn_pos: Vector2 = Vector2.ZERO
	var spawn_marker: Marker2D = _current_room.get_node_or_null("SpawnPoints/" + spawn_name) as Marker2D
	if not is_instance_valid(spawn_marker) and spawn_name != "Default":
		spawn_marker = _current_room.get_node_or_null("SpawnPoints/Default") as Marker2D
	if is_instance_valid(spawn_marker):
		spawn_pos = spawn_marker.global_position
	else:
		push_warning("Missing spawn marker '%s' in room: %s" % [spawn_name, room_path])

	var floor_layer: TileMapLayer = _current_room.get_node_or_null("FloorLayer") as TileMapLayer
	print("Dungeon: loaded '%s' (%s), spawn=%s" % [_current_room.name, room_path, spawn_pos])
	room_ready.emit(floor_layer, spawn_pos)
	_preload_adjacent_rooms(room_doors)

	var loaded_room: Node2D = _current_room
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.physics_frame
	if not is_inside_tree() or _current_room != loaded_room:
		return
	await tree.physics_frame
	if not is_inside_tree() or _current_room != loaded_room:
		return

	if using_overlay:
		await tree.process_frame
		if not is_inside_tree() or _current_room != loaded_room:
			return
		var fade_in_time: float = 0.18 if is_cached else 0.24
		if warp_style != TeleportWarpVFX.WarpStyle.NONE:
			var player := tree.get_first_node_in_group(&"player") as Node2D
			await TeleportWarpVFX.run_arrival_sequence(tree, player, _transition_overlay, warp_style, warp_uv, _current_room, _get_room_title(room_path))
		else:
			await _transition_overlay.fade_in(fade_in_time, _get_room_title(room_path))
		if not is_inside_tree() or _current_room != loaded_room:
			return

	if transition_grace_seconds > 0.0:
		await tree.create_timer(transition_grace_seconds).timeout
		if not is_inside_tree() or _current_room != loaded_room:
			return

	for door_area in room_doors:
		if is_instance_valid(door_area):
			door_area.monitoring = true
	for portal_area in room_portals:
		if is_instance_valid(portal_area):
			portal_area.monitoring = true
	_is_transitioning = false


func _on_door_entered(target_room_path: String, target_spawn_name: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	call_deferred("load_room", target_room_path, target_spawn_name, true)


func _preload_adjacent_rooms(room_doors: Array[Area2D]) -> void:
	for door_area in room_doors:
		if not is_instance_valid(door_area):
			continue
		var target_path_var: Variant = door_area.get("target_room_path")
		if not (target_path_var is String):
			continue
		var target_path: String = target_path_var as String
		if target_path.is_empty() or _room_instances.has(target_path):
			continue
		if ResourceLoader.load_threaded_get_status(target_path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(target_path, "PackedScene")


func _get_room_loading_label(room_path: String) -> String:
	if room_path.ends_with("room_1.tscn"):
		return "Entering Crucible Depths..."
	if room_path.ends_with("room_2.tscn"):
		return "Entering Entry Hall..."
	return "Loading Room..."


func _get_room_title(room_path: String) -> String:
	if room_path.ends_with("room_1.tscn"):
		return "Dungeon — Crucible Depths"
	if room_path.ends_with("room_2.tscn"):
		return "Dungeon — Entry Hall"
	return ""


func _on_portal_entered(target_zone_path: String, target_spawn_name: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	AudioManager.stop_music()
	zone_exit_requested.emit(target_zone_path, target_spawn_name)
