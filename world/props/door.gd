extends Area2D

const PlayerScript = preload("res://entities/player/player.gd")

signal player_entered_door(target_room_path: String, target_spawn_name: String)

@export_file("*.tscn") var target_room_path: String = ""
@export var target_spawn_name: String = "Default"


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerScript and not (body as PlayerScript).is_dead() and not target_room_path.is_empty():
		print("Door '%s' -> %s (spawn=%s)" % [name, target_room_path, target_spawn_name])
		player_entered_door.emit(target_room_path, target_spawn_name)
