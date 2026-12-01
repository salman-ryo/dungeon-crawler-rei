extends CharacterBody2D
class_name Enemy

signal defeated

@export var max_hp: int = 3
@export var contact_damage: int = 1
@export var move_speed: float = 55.0
@export var detection_radius: float = 120.0
@export var knockback_strength: float = 180.0
@export var knockback_decay: float = 700.0
@export var flash_duration: float = 0.08
@export var hit_stop_duration: float = 0.045
@export var hit_stop_time_scale: float = 0.05
@export var shake_duration: float = 0.1
@export var shake_intensity: float = 2.5
@export var hp_bar_offset: Vector2 = Vector2(-10.0, -18.0)
@export var hp_bar_size: Vector2 = Vector2(20.0, 3.0)

@onready var visual: CanvasItem = $Visual
@onready var detection_area: Area2D = $DetectionArea
@onready var detection_shape: CollisionShape2D = $DetectionArea/CollisionShape2D

var hp: int = 0
var _is_dead: bool = false
var _base_color: Color = Color(1.0, 1.0, 1.0, 1.0)
var _target: Player = null
var _knockback_velocity: Vector2 = Vector2.ZERO
var _anim_time: float = 0.0
var _hp_bar: ProgressBar = null


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	if is_instance_valid(visual):
		_base_color = visual.modulate

	_setup_hp_bar()
	_update_hp_bar()

	var circle := detection_shape.shape as CircleShape2D
	if circle != null:
		circle.radius = detection_radius

	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)

	var chase_velocity := Vector2.ZERO
	if is_instance_valid(_target):
		var to_target: Vector2 = _target.global_position - global_position
		if to_target.length() <= detection_radius and to_target != Vector2.ZERO:
			chase_velocity = to_target.normalized() * move_speed

	velocity = chase_velocity + _knockback_velocity
	move_and_slide()
	_check_player_contact()
	_update_sprite_animation(delta)


func _update_sprite_animation(delta: float) -> void:
	if not is_instance_valid(visual):
		return
	if not (visual is Sprite2D or visual is AnimatedSprite2D):
		return

	if absf(velocity.x) > 1.0:
		if visual is Sprite2D:
			(visual as Sprite2D).flip_h = velocity.x < 0.0
		elif visual is AnimatedSprite2D:
			(visual as AnimatedSprite2D).flip_h = velocity.x < 0.0

	var sprite := visual as Node2D
	if velocity.length() > 4.0:
		_anim_time += delta * 18.0
		var hop_y: float = -absf(sin(_anim_time)) * 2.0
		var wobble: float = sin(_anim_time) * 0.12
		var squash: float = sin(_anim_time * 2.0) * 0.06
		sprite.position = Vector2(0.0, hop_y)
		sprite.rotation = wobble
		sprite.scale = Vector2(1.0 + squash, 1.0 - squash)
	else:
		_anim_time = 0.0
		var settle_weight: float = minf(1.0, delta * 14.0)
		sprite.position = sprite.position.lerp(Vector2.ZERO, settle_weight)
		sprite.rotation = lerpf(sprite.rotation, 0.0, settle_weight)
		sprite.scale = sprite.scale.lerp(Vector2.ONE, settle_weight)


func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or hp <= 0:
		return

	hp = maxi(0, hp - amount)
	_update_hp_bar()

	if knockback_dir != Vector2.ZERO:
		_knockback_velocity = knockback_dir.normalized() * knockback_strength

	_trigger_hit_feedback()

	if hp <= 0:
		_is_dead = true
		remove_from_group("enemies")
		defeated.emit()
		if is_instance_valid(visual):
			visual.modulate = _base_color
		queue_free()
		return

	_flash_white()


func _flash_white() -> void:
	var tree := get_tree()
	if tree == null or _is_dead or not is_instance_valid(visual):
		return

	visual.modulate = Color(3.0, 3.0, 3.0, 1.0)
	var base_color := _base_color
	var vis_id: int = visual.get_instance_id()
	tree.create_timer(flash_duration, true, false, true).timeout.connect(
		func() -> void:
			var vis := instance_from_id(vis_id) as CanvasItem
			if is_instance_valid(vis):
				vis.modulate = base_color
	)


func _trigger_hit_feedback() -> void:
	var tree := get_tree()
	if tree == null:
		return

	Engine.time_scale = hit_stop_time_scale
	tree.create_timer(hit_stop_duration, true, false, true).timeout.connect(
		func() -> void:
			Engine.time_scale = 1.0
	)

	var camera := get_viewport().get_camera_2d()
	if camera != null:
		var offset := Vector2(
			randf_range(-shake_intensity, shake_intensity),
			randf_range(-shake_intensity, shake_intensity)
		)
		var tween := tree.create_tween()
		tween.set_ignore_time_scale(true)
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(camera, "offset", offset, shake_duration * 0.35)
		tween.tween_property(camera, "offset", -offset * 0.5, shake_duration * 0.35)
		tween.tween_property(camera, "offset", Vector2.ZERO, shake_duration * 0.3)


func _on_detection_area_body_entered(body: Node2D) -> void:
	if body is Player:
		_target = body as Player


func _on_detection_area_body_exited(body: Node2D) -> void:
	if body == _target:
		_target = null


func _setup_hp_bar() -> void:
	_hp_bar = get_node_or_null("HPBar") as ProgressBar
	if _hp_bar == null:
		_hp_bar = ProgressBar.new()
		_hp_bar.name = "HPBar"
		_hp_bar.show_percentage = false
		_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_bar.position = hp_bar_offset
		_hp_bar.size = hp_bar_size

		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.12, 0.1, 0.16, 0.9)
		bg.border_width_left = 1
		bg.border_width_top = 1
		bg.border_width_right = 1
		bg.border_width_bottom = 1
		bg.border_color = Color(0.0, 0.0, 0.0, 0.9)

		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.88, 0.22, 0.26, 1.0)
		fill.set_content_margin_all(0)

		_hp_bar.add_theme_stylebox_override("background", bg)
		_hp_bar.add_theme_stylebox_override("fill", fill)
		add_child(_hp_bar)

	_hp_bar.min_value = 0
	_hp_bar.max_value = max_hp
	_hp_bar.step = 1


func _update_hp_bar() -> void:
	if is_instance_valid(_hp_bar):
		_hp_bar.max_value = max_hp
		_hp_bar.value = hp


func _check_player_contact() -> void:
	if contact_damage <= 0:
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is Player:
			var player := collider as Player
			var push_dir := (player.global_position - global_position).normalized()
			player.take_damage(contact_damage, push_dir)
			return
