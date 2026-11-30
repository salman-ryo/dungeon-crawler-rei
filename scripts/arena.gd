extends Node2D

@onready var win_label: Label = $UI/WinLabel


func _ready() -> void:
	win_label.visible = false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy:
			(enemy as Enemy).defeated.connect(_on_enemy_defeated)


func _on_enemy_defeated() -> void:
	if get_tree().get_nodes_in_group("enemies").is_empty():
		win_label.visible = true
