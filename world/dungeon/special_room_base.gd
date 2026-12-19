extends Node2D
class_name SpecialRoomBase
## Base script for handcrafted dungeon special rooms.
## Attach this to any custom special room scene so ProceduralDungeon can
## automatically enable only the DirectionalDoors that match the floor graph.

const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const SubzoneNodeDataScript = preload("res://world/dungeon/subzone_node_data.gd")
const DirectionalDoorScript = preload("res://world/props/directional_door.gd")

@export var use_zone_ambient: bool = false

var _zone: ZoneBiomeDataScript = null
var _subzone: SubzoneNodeDataScript = null


func configure(zone: ZoneBiomeDataScript, subzone: SubzoneNodeDataScript) -> void:
	_zone = zone
	_subzone = subzone


func _ready() -> void:
	if _subzone == null:
		return

	var ambient_node: CanvasModulate = get_node_or_null("AmbientModulate") as CanvasModulate
	if use_zone_ambient and is_instance_valid(ambient_node) and _zone != null:
		ambient_node.color = _zone.ambient_modulate

	_configure_doors_for_connections()


func _configure_doors_for_connections() -> void:
	var doors_container: Node2D = get_node_or_null("Doors") as Node2D
	if doors_container == null:
		doors_container = Node2D.new()
		doors_container.name = "Doors"
		add_child(doors_container)

	var anchors_container: Node2D = get_node_or_null("DoorAnchors") as Node2D
	var visuals_container: Node2D = get_node_or_null("DoorVisuals") as Node2D

	for dir in SubzoneNodeDataScript.ALL_DIRS:
		var dir_name: String = String(dir)
		var connected: bool = _subzone.has_connection(dir)
		var door_node: Area2D = doors_container.get_node_or_null("Door_" + dir_name) as Area2D

		if connected:
			if door_node == null:
				var anchor_pos: Vector2 = _resolve_door_position(dir, anchors_container)
				door_node = _create_directional_door(dir, anchor_pos)
				doors_container.add_child(door_node)
			else:
				door_node.visible = true
				door_node.set("direction", dir)
		else:
			if door_node != null:
				door_node.visible = false
				door_node.monitoring = false
				door_node.monitorable = false

		if visuals_container != null:
			var vis_node: Node2D = visuals_container.get_node_or_null(dir_name) as Node2D
			if vis_node != null:
				vis_node.visible = connected


func _resolve_door_position(dir: StringName, anchors_container: Node2D) -> Vector2:
	if anchors_container != null:
		var anchor: Node2D = anchors_container.get_node_or_null(String(dir)) as Node2D
		if anchor != null:
			return anchor.position

	var spawn_name: String = SubzoneNodeDataScript.dir_to_spawn_name(dir)
	var marker: Marker2D = get_node_or_null("SpawnPoints/" + spawn_name) as Marker2D
	if marker != null:
		return marker.position

	return Vector2.ZERO


func _create_directional_door(dir: StringName, world_pos: Vector2) -> Area2D:
	var door := Area2D.new()
	door.name = "Door_" + String(dir)
	door.position = world_pos
	door.script = DirectionalDoorScript
	door.set("direction", dir)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	if dir == SubzoneNodeDataScript.DIR_NORTH or dir == SubzoneNodeDataScript.DIR_SOUTH:
		shape.size = Vector2(32, 18)
	else:
		shape.size = Vector2(18, 32)
	col.shape = shape
	door.add_child(col)

	var marker_rect := ColorRect.new()
	marker_rect.color = Color(0.95, 0.82, 0.38, 0.35)
	marker_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker_rect.size = shape.size
	marker_rect.position = -shape.size * 0.5
	door.add_child(marker_rect)

	return door
