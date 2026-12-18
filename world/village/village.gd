extends Node2D

signal room_ready(floor_layer: TileMapLayer, spawn_position: Vector2)
signal zone_exit_requested(target_zone_path: String, target_spawn_name: String)

@onready var floor_layer: TileMapLayer = $FloorBg

var _spawn_name: String = "Default"
var _is_transitioning: bool = false


func set_spawn_name(spawn_name: String) -> void:
	_spawn_name = spawn_name if not spawn_name.is_empty() else "Default"


func _ready() -> void:
	AudioManager.play_music(&"village")
	call_deferred("_activate_village")


func _exit_tree() -> void:
	AudioManager.stop_music(0.0)


func _activate_village() -> void:
	_is_transitioning = true

	var portals: Array[Area2D] = []
	var portals_node: Node = get_node_or_null("Portals")
	if portals_node != null:
		for portal in portals_node.get_children():
			if portal is Area2D and portal.has_signal("player_entered_portal"):
				var portal_area: Area2D = portal as Area2D
				portal_area.monitoring = false
				if not portal_area.is_connected("player_entered_portal", _on_portal_entered):
					portal_area.connect("player_entered_portal", _on_portal_entered)
				portals.append(portal_area)

	var spawn_marker: Marker2D = get_node_or_null("SpawnPoints/" + _spawn_name) as Marker2D
	if not is_instance_valid(spawn_marker) and _spawn_name != "Default":
		spawn_marker = get_node_or_null("SpawnPoints/Default") as Marker2D
	var spawn_pos: Vector2 = spawn_marker.global_position if is_instance_valid(spawn_marker) else Vector2.ZERO
	print("Village: ready, spawn=%s (%s)" % [spawn_pos, _spawn_name])
	room_ready.emit(floor_layer, spawn_pos)

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.physics_frame
	if not is_inside_tree():
		return
	await tree.physics_frame
	if not is_inside_tree():
		return

	for portal_area in portals:
		if is_instance_valid(portal_area):
			portal_area.monitoring = true
	_is_transitioning = false


func _on_portal_entered(target_zone_path: String, target_spawn_name: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	AudioManager.stop_music()
	zone_exit_requested.emit(target_zone_path, target_spawn_name)
