extends Area2D
class_name DirectionalDoor
## Discrete room-to-room exit trigger placed on active N/S/E/W subzone edges.

const PlayerScript = preload("res://entities/player/player.gd")

signal directional_door_entered(direction: StringName)

@export var direction: StringName = &"NORTH"


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerScript and not (body as PlayerScript).is_dead():
		directional_door_entered.emit(direction)
