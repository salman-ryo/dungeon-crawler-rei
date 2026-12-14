extends Node2D

const PlayerScript = preload("res://scripts/player/player.gd")
const EnemyScript = preload("res://scripts/enemy/enemy.gd")
const InventoryUIScript = preload("res://scripts/ui/inventory_ui.gd")
const SkillHotbarScript = preload("res://scripts/ui/skill_hotbar.gd")
const SkillTreeUIScript = preload("res://scripts/ui/skill_tree_ui.gd")

@onready var zone_container: Node2D = $CurrentZone
@onready var player: PlayerScript = $Player
@onready var camera: Camera2D = $Camera2D
@onready var win_label: Label = $UI/WinLabel
@onready var retry_button: Button = $UI/RetryButton
@onready var player_level_label: Label = $UI/PlayerLevelLabel
@onready var player_hp_bar: ProgressBar = $UI/PlayerHPBar
@onready var player_hp_label: Label = $UI/PlayerHPLabel
@onready var player_mp_bar: ProgressBar = $UI/PlayerMPBar
@onready var player_mp_label: Label = $UI/PlayerMPLabel
@onready var player_points_label: Label = $UI/PlayerPointsLabel
@onready var bag_button: Button = $UI/BagButton
@onready var skills_button: Button = $UI/SkillsButton
@onready var skill_hotbar: SkillHotbarScript = $UI/SkillHotbar
@onready var inventory_ui: InventoryUIScript = $UI/InventoryUI
@onready var skill_tree_ui: SkillTreeUIScript = $UI/SkillTreeUI
@onready var iris_reveal: ColorRect = get_node_or_null("UI/IrisReveal") as ColorRect

@export_file("*.tscn") var starting_zone_path: String = "res://scenes/zones/village/village.tscn"
@export var camera_follow_speed: float = 10.0
@export var intro_hold_seconds: float = 0.25
@export var intro_expand_seconds: float = 0.7

var _current_zone: Node2D = null
var _match_ended: bool = false
var _intro_played: bool = false
var _intro_tween: Tween = null
var _camera_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	$UI.visible = true
	win_label.visible = false
	retry_button.visible = false
	retry_button.pressed.connect(_on_retry_button_pressed)
	bag_button.pressed.connect(_on_bag_button_pressed)
	if is_instance_valid(skills_button):
		skills_button.pressed.connect(_on_skills_button_pressed)

	if is_instance_valid(player):
		player.health_changed.connect(_on_player_health_changed)
		player.mana_changed.connect(_on_player_mana_changed)
		player.died.connect(_on_player_died)
		_on_player_health_changed(player.hp, player.get_max_hp())
		_on_player_mana_changed(player.mp, player.get_max_mp())
		if is_instance_valid(player.progression):
			player.progression.exp_changed.connect(_on_player_exp_changed)
			player.progression.level_up.connect(_on_player_level_up)
			player.progression.skill_points_changed.connect(_on_player_points_changed)
			player.progression.attribute_points_changed.connect(_on_player_points_changed)
			_refresh_hud_progression()
		if is_instance_valid(inventory_ui):
			inventory_ui.bind_player(player)
			inventory_ui.visibility_toggled.connect(_on_inventory_visibility_toggled)
		if is_instance_valid(skill_hotbar):
			skill_hotbar.bind_player(player)
		if is_instance_valid(skill_tree_ui):
			skill_tree_ui.bind_player(player)
			skill_tree_ui.visibility_toggled.connect(_on_skill_tree_visibility_toggled)
		if is_instance_valid(iris_reveal) and iris_reveal.material is ShaderMaterial:
			player.set_input_enabled(false)
			iris_reveal.visible = true
			(iris_reveal.material as ShaderMaterial).set_shader_parameter("radius", 0.06)

	load_zone(starting_zone_path)


func _unhandled_input(event: InputEvent) -> void:
	if _match_ended or (is_instance_valid(player) and player.is_dead()):
		return
	if is_instance_valid(iris_reveal) and iris_reveal.visible:
		return
	if event.is_action_pressed("toggle_inventory") and is_instance_valid(inventory_ui):
		if is_instance_valid(skill_tree_ui) and skill_tree_ui.visible:
			skill_tree_ui.close()
		inventory_ui.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_skill_tree") and is_instance_valid(skill_tree_ui):
		if is_instance_valid(inventory_ui) and inventory_ui.visible:
			inventory_ui.close()
		skill_tree_ui.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if is_instance_valid(skill_tree_ui) and skill_tree_ui.visible:
			skill_tree_ui.close()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(inventory_ui) and inventory_ui.visible:
			inventory_ui.close()
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if is_instance_valid(player) and is_instance_valid(camera):
		var weight: float = 1.0 - exp(-camera_follow_speed * delta)
		_camera_pos = _camera_pos.lerp(player.global_position, weight)
		if _camera_pos.distance_squared_to(player.global_position) < 0.04:
			_camera_pos = player.global_position
		camera.global_position = _camera_pos.round()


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
			_camera_pos = player.global_position
			camera.global_position = _camera_pos.round()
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
			if not enemy_node.get_meta(&"main_defeated_connected", false):
				enemy_node.set_meta(&"main_defeated_connected", true)
				enemy_node.defeated.connect(_on_enemy_defeated.bind(enemy_node.exp_reward))


func _apply_camera_limits(floor_layer: TileMapLayer) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(floor_layer) or floor_layer.tile_set == null:
		return

	var used_rect: Rect2i = floor_layer.get_used_rect()
	if used_rect.size == Vector2i.ZERO:
		return

	var tile_size: Vector2 = Vector2(floor_layer.tile_set.tile_size)
	var top_left: Vector2 = floor_layer.to_global(floor_layer.map_to_local(used_rect.position) - tile_size * 0.5)
	var bottom_right: Vector2 = floor_layer.to_global(floor_layer.map_to_local(used_rect.end - Vector2i.ONE) + tile_size * 0.5)

	var left_lim: float = minf(top_left.x, bottom_right.x)
	var right_lim: float = maxf(top_left.x, bottom_right.x)
	var top_lim: float = minf(top_left.y, bottom_right.y)
	var bottom_lim: float = maxf(top_left.y, bottom_right.y)

	var vp_size: Vector2 = get_viewport_rect().size
	var zoom_vec: Vector2 = camera.zoom if camera.zoom.x > 0.0 and camera.zoom.y > 0.0 else Vector2.ONE
	var view_w: float = vp_size.x / zoom_vec.x
	var view_h: float = vp_size.y / zoom_vec.y

	if (right_lim - left_lim) < view_w:
		var cx: float = (left_lim + right_lim) * 0.5
		left_lim = cx - view_w * 0.5
		right_lim = cx + view_w * 0.5
	if (bottom_lim - top_lim) < view_h:
		var cy: float = (top_lim + bottom_lim) * 0.5
		top_lim = cy - view_h * 0.5
		bottom_lim = cy + view_h * 0.5

	camera.limit_enabled = true
	camera.limit_left = floori(left_lim)
	camera.limit_right = ceili(right_lim)
	camera.limit_top = floori(top_lim)
	camera.limit_bottom = ceili(bottom_lim)


func _on_player_health_changed(current_hp: int, max_hp: int) -> void:
	player_hp_bar.max_value = max_hp
	player_hp_bar.value = current_hp
	player_hp_label.text = "HP %d/%d" % [current_hp, max_hp]


func _on_player_mana_changed(current_mp: int, max_mp: int) -> void:
	player_mp_bar.max_value = maxi(1, max_mp)
	player_mp_bar.value = current_mp
	player_mp_label.text = "MP %d/%d" % [current_mp, max_mp]


func _on_player_exp_changed(_current_exp: int, _exp_to_next: int) -> void:
	_refresh_hud_progression()


func _on_player_level_up(_new_level: int, _sp_gained: int, _ap_gained: int) -> void:
	_refresh_hud_progression()


func _on_player_points_changed(_points: int) -> void:
	_refresh_hud_progression()


func _refresh_hud_progression() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.progression):
		return
	var prog := player.progression
	player_level_label.text = "LV %d" % prog.level
	if prog.attribute_points > 0:
		player_points_label.text = "AP: %d  SP: %d  |  [I] Upgrade!" % [prog.attribute_points, prog.skill_points]
		player_points_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35, 1.0))
	elif prog.skill_points > 0:
		player_points_label.text = "SP: %d  |  [K] Skills!" % prog.skill_points
		player_points_label.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0, 1.0))
	else:
		player_points_label.text = "SP: %d  |  [K] Skills  [I] Bag" % prog.skill_points
		player_points_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.72, 1.0))


func _on_bag_button_pressed() -> void:
	if _match_ended or (is_instance_valid(player) and player.is_dead()):
		return
	if is_instance_valid(skill_tree_ui) and skill_tree_ui.visible:
		skill_tree_ui.close()
	if is_instance_valid(inventory_ui):
		inventory_ui.toggle()


func _on_skills_button_pressed() -> void:
	if _match_ended or (is_instance_valid(player) and player.is_dead()):
		return
	if is_instance_valid(inventory_ui) and inventory_ui.visible:
		inventory_ui.close()
	if is_instance_valid(skill_tree_ui):
		skill_tree_ui.toggle()


func _on_inventory_visibility_toggled(is_open: bool) -> void:
	var any_open: bool = is_open or (is_instance_valid(skill_tree_ui) and skill_tree_ui.visible)
	if is_instance_valid(player) and not player.is_dead() and not _match_ended:
		player.set_input_enabled(not any_open)


func _on_skill_tree_visibility_toggled(is_open: bool) -> void:
	var any_open: bool = is_open or (is_instance_valid(inventory_ui) and inventory_ui.visible)
	if is_instance_valid(player) and not player.is_dead() and not _match_ended:
		player.set_input_enabled(not any_open)


func _on_player_died() -> void:
	if _match_ended:
		return
	_match_ended = true
	win_label.text = "You died!"
	win_label.modulate = Color(1.0, 0.35, 0.35, 1.0)
	win_label.visible = true
	retry_button.visible = true
	retry_button.grab_focus()


func _on_enemy_defeated(exp_reward: int = 0) -> void:
	if is_instance_valid(player) and exp_reward > 0:
		player.gain_exp(exp_reward)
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
