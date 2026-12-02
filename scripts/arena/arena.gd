extends Node2D

const PlayerScript = preload("res://scripts/player/player.gd")
const EnemyScript = preload("res://scripts/enemy/enemy.gd")

@onready var player: PlayerScript = $Entities/Player
@onready var win_label: Label = $UI/WinLabel
@onready var retry_button: Button = $UI/RetryButton
@onready var player_hp_bar: ProgressBar = $UI/PlayerHPBar
@onready var player_hp_label: Label = $UI/PlayerHPLabel

var _match_ended: bool = false


func _ready() -> void:
	$UI.visible = true
	win_label.visible = false
	retry_button.visible = false
	retry_button.pressed.connect(_on_retry_button_pressed)
	if is_instance_valid(player):
		player.health_changed.connect(_on_player_health_changed)
		player.died.connect(_on_player_died)
		_on_player_health_changed(player.hp, player.max_hp)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is EnemyScript:
			(enemy as EnemyScript).defeated.connect(_on_enemy_defeated)


func _on_player_health_changed(current_hp: int, max_hp: int) -> void:
	player_hp_bar.max_value = max_hp
	player_hp_bar.value = current_hp
	player_hp_label.text = "HP %d/%d" % [current_hp, max_hp]


func _on_player_died() -> void:
	if _match_ended:
		return
	_match_ended = true
	win_label.text = "You died!"
	win_label.modulate = Color(1.0, 0.35, 0.35, 1.0)
	win_label.visible = true
	retry_button.visible = true
	retry_button.grab_focus()


func _on_enemy_defeated() -> void:
	if _match_ended:
		return
	if get_tree().get_nodes_in_group("enemies").is_empty():
		_match_ended = true
		win_label.text = "You win!"
		win_label.modulate = Color.WHITE
		win_label.visible = true
		retry_button.visible = true
		retry_button.grab_focus()


func _on_retry_button_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
