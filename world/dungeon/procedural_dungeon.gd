extends Node2D
## Procedural dungeon zone runner hosted inside Main/CurrentZone.
## Loads ProceduralSubzoneRoom instances for the active SubzoneNodeData and
## coordinates discrete fade transitions between connected subzones.

const TransitionOverlayScript = preload("res://ui/overlays/transition_overlay.gd")
const SubzoneNodeDataScript = preload("res://world/dungeon/subzone_node_data.gd")
const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const TeleportWarpVFX = preload("res://combat/vfx/teleport_warp_vfx.gd")

const SUBZONE_ROOM_SCENE_PATH := "res://world/dungeon/procedural_subzone_room.tscn"

signal room_ready(floor_layer: TileMapLayer, spawn_position: Vector2)
signal zone_exit_requested(target_zone_path: String, target_spawn_name: String)

@onready var room_container: Node2D = $CurrentRoom

@export var transition_grace_seconds: float = 0.35

var _starting_spawn_name: String = "Default"
var _current_room: Node2D = null
var _is_transitioning: bool = false
var _transition_overlay: TransitionOverlayScript = null
var _room_scene: PackedScene = null
var _last_announced_floor: int = -1


func set_spawn_name(spawn_name: String) -> void:
	_starting_spawn_name = spawn_name if not spawn_name.is_empty() else "Default"


func set_transition_overlay(overlay: TransitionOverlayScript) -> void:
	_transition_overlay = overlay


func _ready() -> void:
	var zone: ZoneBiomeDataScript = DungeonManager.active_zone
	var music_id: StringName = zone.music_id if (zone != null and zone.music_id != &"") else &"dungeon"
	AudioManager.play_music(music_id)

	DungeonManager.subzone_transition_requested.connect(_on_subzone_transition_requested)

	var start_subzone: SubzoneNodeDataScript = DungeonManager.get_current_subzone()
	if start_subzone != null:
		_last_announced_floor = DungeonManager.current_floor
		call_deferred("load_subzone", start_subzone, _starting_spawn_name, false)
	else:
		push_warning("ProceduralDungeon: No active subzone in DungeonManager.")


func _exit_tree() -> void:
	if DungeonManager.subzone_transition_requested.is_connected(_on_subzone_transition_requested):
		DungeonManager.subzone_transition_requested.disconnect(_on_subzone_transition_requested)
	AudioManager.stop_music(0.0)


func load_subzone(subzone: SubzoneNodeDataScript, spawn_name: String = "Default", use_transition: bool = false) -> void:
	if subzone == null:
		return
	_is_transitioning = true
	var using_overlay: bool = use_transition and is_instance_valid(_transition_overlay)
	var warp_style: int = DungeonManager.pending_warp_style if using_overlay else 0
	var warp_uv: Vector2 = DungeonManager.pending_warp_screen_uv
	var zone: ZoneBiomeDataScript = DungeonManager.active_zone

	if using_overlay:
		var floor_text: String = "Floor %d - " % DungeonManager.current_floor if DungeonManager.current_floor >= 1 else ""
		var loading_label: String = "Entering %s %s%s..." % [zone.display_name if zone != null else "Dungeon", floor_text, subzone.label]
		if warp_style != TeleportWarpVFX.WarpStyle.NONE:
			await _transition_overlay.warp_out(0.24, warp_uv, TeleportWarpVFX.get_style_color(warp_style), loading_label)
		else:
			await _transition_overlay.fade_out(0.16, loading_label)
		if not is_inside_tree():
			DungeonManager.clear_warp_state()
			return

	if is_instance_valid(_current_room):
		if _current_room.get_parent() == room_container:
			room_container.remove_child(_current_room)
		_current_room.queue_free()
		_current_room = null

	var is_special_room: bool = (
		subzone.room_type == SubzoneNodeDataScript.RoomType.SPECIAL
		and subzone.special_room_data != null
		and subzone.special_room_data.get("room_scene") is PackedScene
	)

	if is_special_room:
		var special_scene: PackedScene = subzone.special_room_data.get("room_scene") as PackedScene
		_current_room = special_scene.instantiate() as Node2D
	else:
		if _room_scene == null and ResourceLoader.exists(SUBZONE_ROOM_SCENE_PATH):
			_room_scene = load(SUBZONE_ROOM_SCENE_PATH) as PackedScene

		if _room_scene == null:
			push_error("ProceduralDungeon: Missing room scene at " + SUBZONE_ROOM_SCENE_PATH)
			DungeonManager.clear_warp_state()
			if using_overlay:
				await _transition_overlay.fade_in(0.2)
			_is_transitioning = false
			return

		_current_room = _room_scene.instantiate() as Node2D

	if _current_room == null:
		DungeonManager.clear_warp_state()
		_is_transitioning = false
		return

	if _current_room.has_method("configure"):
		_current_room.configure(zone, subzone)

	room_container.add_child(_current_room)

	var room_doors: Array[Area2D] = []
	var doors_node: Node = _current_room.get_node_or_null("Doors")
	if doors_node != null:
		for door in doors_node.get_children():
			if door is Area2D:
				var door_area: Area2D = door as Area2D
				door_area.monitoring = false
				if door_area.has_signal("directional_door_entered") and not door_area.is_connected("directional_door_entered", _on_directional_door_entered):
					door_area.connect("directional_door_entered", _on_directional_door_entered)
				room_doors.append(door_area)

	var room_portals: Array[Area2D] = []
	var portals_node: Node = _current_room.get_node_or_null("Portals")
	if portals_node != null:
		if not portals_node.child_entered_tree.is_connected(_on_runtime_portal_added):
			portals_node.child_entered_tree.connect(_on_runtime_portal_added)
		for portal in portals_node.get_children():
			if portal is Area2D:
				var portal_area: Area2D = portal as Area2D
				portal_area.monitoring = false
				if portal_area.has_signal("player_entered_portal") and not portal_area.is_connected("player_entered_portal", _on_portal_entered):
					portal_area.connect("player_entered_portal", _on_portal_entered.bind(portal_area.name))
				room_portals.append(portal_area)

	var spawn_pos: Vector2 = _resolve_spawn_position(_current_room, spawn_name)
	var floor_layer: TileMapLayer = _current_room.get_node_or_null("FloorLayer") as TileMapLayer
	room_ready.emit(floor_layer, spawn_pos)
	DungeonManager.notify_subzone_entered(subzone)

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
		var title: String = ""
		if subzone.room_type == SubzoneNodeDataScript.RoomType.ENTRANCE and DungeonManager.current_floor != _last_announced_floor:
			_last_announced_floor = DungeonManager.current_floor
			var zone_name: String = zone.display_name.to_upper() if zone != null else "DUNGEON"
			if DungeonManager.current_floor >= 1:
				title = "%s\nFloor %d – Area %s" % [zone_name, DungeonManager.current_floor, subzone.label]
			else:
				title = "%s\nArea %s" % [zone_name, subzone.label]
		if warp_style != TeleportWarpVFX.WarpStyle.NONE:
			var player := tree.get_first_node_in_group(&"player") as Node2D
			await TeleportWarpVFX.run_arrival_sequence(tree, player, _transition_overlay, warp_style, warp_uv, _current_room, title)
		else:
			await _transition_overlay.fade_in(0.2, title)
		if not is_inside_tree() or _current_room != loaded_room:
			return

	if transition_grace_seconds > 0.0:
		await tree.create_timer(transition_grace_seconds).timeout
		if not is_inside_tree() or _current_room != loaded_room:
			return

	var boss_locked: bool = DungeonManager.boss_fight_active
	for door_area in room_doors:
		if is_instance_valid(door_area) and not boss_locked:
			door_area.monitoring = true
	for portal_area in room_portals:
		if is_instance_valid(portal_area) and portal_area.visible:
			portal_area.monitoring = true
	_is_transitioning = false


func _resolve_spawn_position(room: Node2D, spawn_name: String) -> Vector2:
	var marker: Marker2D = room.get_node_or_null("SpawnPoints/" + spawn_name) as Marker2D
	if not is_instance_valid(marker) and spawn_name != "Default":
		marker = room.get_node_or_null("SpawnPoints/Default") as Marker2D
	if is_instance_valid(marker):
		return marker.global_position
	return Vector2.ZERO


func _on_directional_door_entered(direction: StringName) -> void:
	if _is_transitioning or DungeonManager.boss_fight_active:
		return
	_is_transitioning = true
	DungeonManager.transition_to_subzone(direction)


func _on_subzone_transition_requested(target_subzone: SubzoneNodeDataScript, spawn_name: String) -> void:
	call_deferred("load_subzone", target_subzone, spawn_name, true)


func _on_runtime_portal_added(node: Node) -> void:
	if node is Area2D and node.has_signal("player_entered_portal") and not node.is_connected("player_entered_portal", _on_portal_entered):
		node.connect("player_entered_portal", _on_portal_entered.bind(node.name))


func _on_portal_entered(target_zone_path: String, target_spawn_name: String, portal_name: String = "") -> void:
	if _is_transitioning or DungeonManager.boss_fight_active:
		return
	_is_transitioning = true
	if portal_name == "NextFloorPortal":
		if not DungeonManager.advance_to_next_floor():
			DungeonManager.clear_warp_state()
			_is_transitioning = false
		return
	if portal_name == "NextZonePortal" and DungeonManager.active_zone != null and DungeonManager.active_zone.next_zone != null:
		DungeonManager.enter_zone_from_town(DungeonManager.active_zone.next_zone)
		return
	if target_zone_path.contains("village"):
		DungeonManager.exit_to_town()
		return
	zone_exit_requested.emit(target_zone_path, target_spawn_name)
