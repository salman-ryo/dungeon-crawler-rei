extends Node2D

@onready var player: Player = $Player
@onready var win_label: Label = $UI/WinLabel
@onready var player_hp_bar: ProgressBar = $UI/PlayerHPBar
@onready var player_hp_label: Label = $UI/PlayerHPLabel


func _ready() -> void:
	win_label.visible = false
	if is_instance_valid(player):
		player.health_changed.connect(_on_player_health_changed)
		player.died.connect(_on_player_died)
		_on_player_health_changed(player.hp, player.max_hp)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy:
			(enemy as Enemy).defeated.connect(_on_enemy_defeated)


func _on_player_health_changed(current_hp: int, max_hp: int) -> void:
	player_hp_bar.max_value = max_hp
	player_hp_bar.value = current_hp
	player_hp_label.text = "HP %d/%d" % [current_hp, max_hp]


func _on_player_died() -> void:
	win_label.text = "You died!"
	win_label.modulate = Color(1.0, 0.35, 0.35, 1.0)
	win_label.visible = true


func _on_enemy_defeated() -> void:
	if get_tree().get_nodes_in_group("enemies").is_empty():
		win_label.text = "You win!"
		win_label.modulate = Color.WHITE
		win_label.visible = true
