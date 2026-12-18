extends Node2D

const PlayerScript = preload("res://entities/player/player.gd")
const EnemyScript = preload("res://entities/enemies/enemy.gd")

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var camera: Camera2D = $Camera2D
@onready var player: PlayerScript = $Entities/Player
@onready var win_label: Label = $UI/WinLabel
@onready var retry_button: Button = $UI/RetryButton
@onready var player_hp_bar: ProgressBar = $UI/PlayerHPBar
@onready var player_hp_label: Label = $UI/PlayerHPLabel

@export var camera_follow_speed: float = 10.0
@export var clamp_camera_to_floor: bool = true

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
		if is_instance_valid(camera):
			camera.global_position = player.global_position

	_apply_camera_limits()

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is EnemyScript:
			(enemy as EnemyScript).defeated.connect(_on_enemy_defeated)


func _process(delta: float) -> void:
	if is_instance_valid(player) and is_instance_valid(camera):
		var weight: float = 1.0 - exp(-camera_follow_speed * delta)
		camera.global_position = camera.global_position.lerp(player.global_position, weight)


func _apply_camera_limits() -> void:
	if not is_instance_valid(camera) or not is_instance_valid(floor_layer):
		return

	if not clamp_camera_to_floor or floor_layer.tile_set == null:
		camera.limit_enabled = false
		return

	var used_rect: Rect2i = floor_layer.get_used_rect()
	if used_rect.size == Vector2i.ZERO:
		return

	var tile_size: Vector2 = Vector2(floor_layer.tile_set.tile_size)
	var top_left_local: Vector2 = floor_layer.map_to_local(used_rect.position) - tile_size * 0.5
	var bottom_right_local: Vector2 = floor_layer.map_to_local(used_rect.end - Vector2i.ONE) + tile_size * 0.5

	var top_left_global: Vector2 = floor_layer.to_global(top_left_local)
	var bottom_right_global: Vector2 = floor_layer.to_global(bottom_right_local)

	camera.limit_enabled = true
	camera.limit_left = int(minf(top_left_global.x, bottom_right_global.x))
	camera.limit_right = int(maxf(top_left_global.x, bottom_right_global.x))
	camera.limit_top = int(minf(top_left_global.y, bottom_right_global.y))
	camera.limit_bottom = int(maxf(top_left_global.y, bottom_right_global.y))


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
