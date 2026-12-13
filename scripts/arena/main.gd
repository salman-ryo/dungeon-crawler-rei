extends Node2D

const PlayerScript = preload("res://scripts/player/player.gd")
const EnemyScript = preload("res://scripts/enemy/enemy.gd")

@onready var zone_container: Node2D = $CurrentZone
@onready var player: PlayerScript = $Player
@onready var camera: Camera2D = $Camera2D
@onready var win_label: Label = $UI/WinLabel
@onready var retry_button: Button = $UI/RetryButton
@onready var player_hp_bar: ProgressBar = $UI/PlayerHPBar
@onready var player_hp_label: Label = $UI/PlayerHPLabel
@onready var iris_reveal: ColorRect = get_node_or_null("UI/IrisReveal") as ColorRect

@export_file("*.tscn") var starting_zone_path: String = "res://scenes/zones/village/village.tscn"
@export var camera_follow_speed: float = 10.0
@export var intro_hold_seconds: float = 0.25
@export var intro_expand_seconds: float = 0.7

var _current_zone: Node2D = null
var _match_ended: bool = false
var _intro_played: bool = false
var _intro_tween: Tween = null


func _ready() -> void:
	$UI.visible = true
	win_label.visible = false
	retry_button.visible = false
	retry_button.pressed.connect(_on_retry_button_pressed)

	if is_instance_valid(player):
		player.health_changed.connect(_on_player_health_changed)
		player.died.connect(_on_player_died)
		_on_player_health_changed(player.hp, player.get_max_hp())
		if is_instance_valid(iris_reveal) and iris_reveal.material is ShaderMaterial:
			player.set_input_enabled(false)
			iris_reveal.visible = true
			(iris_reveal.material as ShaderMaterial).set_shader_parameter("radius", 0.06)

	load_zone(starting_zone_path)


func _process(delta: float) -> void:
	if is_instance_valid(player) and is_instance_valid(camera):
		var weight: float = 1.0 - exp(-camera_follow_speed * delta)
		camera.global_position = camera.global_position.lerp(player.global_position, weight)


func load_zone(zone_path: String, spawn_name: String = "Default") -> void:
	if is_instance_valid(_current_zone):
		if _current_zone.get_parent() == zone_container:
			zone_container.remove_child(_current_zone)
		_current_zone.queue_free()
		_current_zone = null

	var packed_zone: PackedScene = load(zone_path) as PackedScene
	if packed_zone == null:
		push_error("Could not load zone: " + zone_path)
		return

	_current_zone = packed_zone.instantiate() as Node2D
	if _current_zone == null:
		push_error("Zone root is not a Node2D: " + zone_path)
		return

	if _current_zone.has_method("set_spawn_name"):
		_current_zone.set_spawn_name(spawn_name)

	if _current_zone.has_signal("room_ready"):
		_current_zone.connect("room_ready", _on_room_ready)
	if _current_zone.has_signal("zone_exit_requested"):
		_current_zone.connect("zone_exit_requested", _on_zone_exit_requested)

	zone_container.add_child(_current_zone)


func _on_zone_exit_requested(target_zone_path: String, target_spawn_name: String = "Default") -> void:
	call_deferred("load_zone", target_zone_path, target_spawn_name)


func _on_room_ready(floor_layer: TileMapLayer, spawn_position: Vector2) -> void:
	if is_instance_valid(player):
		player.global_position = spawn_position
		player.velocity = Vector2.ZERO
		player.force_update_transform()
		player.reset_physics_interpolation()
		if is_instance_valid(camera):
			camera.global_position = player.global_position
			camera.reset_physics_interpolation()

	_apply_camera_limits(floor_layer)
	_connect_room_enemies()
	if not _intro_played:
		_intro_played = true
		call_deferred("_play_intro_iris")


func _play_intro_iris() -> void:
	if not is_instance_valid(iris_reveal) or not (iris_reveal.material is ShaderMaterial):
		if is_instance_valid(player):
			player.set_input_enabled(true)
		return

	_update_iris_center()
	var mat: ShaderMaterial = iris_reveal.material as ShaderMaterial
	mat.set_shader_parameter("radius", 0.06)

	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()

	_intro_tween = create_tween()
	if intro_hold_seconds > 0.0:
		_intro_tween.tween_interval(intro_hold_seconds)
	_intro_tween.tween_method(_set_iris_radius, 0.06, 1.6, maxf(0.05, intro_expand_seconds)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_callback(_finish_intro_iris)


func _set_iris_radius(value: float) -> void:
	_update_iris_center()
	if is_instance_valid(iris_reveal) and iris_reveal.material is ShaderMaterial:
		(iris_reveal.material as ShaderMaterial).set_shader_parameter("radius", value)


func _update_iris_center() -> void:
	if not is_instance_valid(iris_reveal) or not (iris_reveal.material is ShaderMaterial):
		return
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	var mat: ShaderMaterial = iris_reveal.material as ShaderMaterial
	mat.set_shader_parameter("aspect_ratio", vp_size.x / vp_size.y)
	if is_instance_valid(player):
		var screen_pos: Vector2 = player.get_global_transform_with_canvas().origin
		mat.set_shader_parameter("center_uv", Vector2(clampf(screen_pos.x / vp_size.x, 0.0, 1.0), clampf(screen_pos.y / vp_size.y, 0.0, 1.0)))


func _finish_intro_iris() -> void:
	if is_instance_valid(iris_reveal):
		iris_reveal.visible = false
	if is_instance_valid(player):
		player.set_input_enabled(true)


func _connect_room_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is EnemyScript:
			var enemy_node: EnemyScript = enemy as EnemyScript
			if not enemy_node.defeated.is_connected(_on_enemy_defeated):
				enemy_node.defeated.connect(_on_enemy_defeated)


func _apply_camera_limits(floor_layer: TileMapLayer) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(floor_layer) or floor_layer.tile_set == null:
		return

	var used_rect: Rect2i = floor_layer.get_used_rect()
	if used_rect.size == Vector2i.ZERO:
		return

	var tile_size: Vector2 = Vector2(floor_layer.tile_set.tile_size)
	var top_left: Vector2 = floor_layer.to_global(floor_layer.map_to_local(used_rect.position) - tile_size * 0.5)
	var bottom_right: Vector2 = floor_layer.to_global(floor_layer.map_to_local(used_rect.end - Vector2i.ONE) + tile_size * 0.5)

	camera.limit_enabled = true
	camera.limit_left = int(minf(top_left.x, bottom_right.x))
	camera.limit_right = int(maxf(top_left.x, bottom_right.x))
	camera.limit_top = int(minf(top_left.y, bottom_right.y))
	camera.limit_bottom = int(maxf(top_left.y, bottom_right.y))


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
