extends CharacterBody2D
class_name Enemy

signal defeated

enum AttackState { CHASE, WINDUP, ATTACK, COOLDOWN }

@export var max_hp: int = 3
@export var contact_damage: int = 1
@export var move_speed: float = 55.0
@export var detection_radius: float = 120.0
@export var attack_range: float = 28.0
@export var attack_hit_radius: float = 26.0
@export var attack_lunge_speed: float = 110.0
@export var windup_duration: float = 0.4
@export var attack_duration: float = 0.14
@export var attack_cooldown: float = 1.0
@export var stagger_on_hit: bool = true
@export var separation_radius: float = 24.0
@export var separation_strength: float = 70.0
@export var knockback_strength: float = 180.0
@export var knockback_decay: float = 700.0
@export var flash_duration: float = 0.08
@export var hit_stop_duration: float = 0.045
@export var hit_stop_time_scale: float = 0.05
@export var shake_duration: float = 0.07
@export var shake_intensity: float = 0.6
@export var hp_bar_offset: Vector2 = Vector2(-10.0, -18.0)
@export var hp_bar_size: Vector2 = Vector2(20.0, 3.0)

@onready var detection_area: Area2D = $DetectionArea
@onready var detection_shape: CollisionShape2D = $DetectionArea/DetectionShape

var visual: CanvasItem = null
var hp: int = 0
var _is_dead: bool = false
var _base_color: Color = Color(1.0, 1.0, 1.0, 1.0)
var _target: Player = null
var _knockback_velocity: Vector2 = Vector2.ZERO
var _anim_time: float = 0.0
var _hp_bar: ProgressBar = null
var _state: AttackState = AttackState.CHASE
var _state_timer: float = 0.0
var _attack_dir: Vector2 = Vector2.RIGHT
var _has_hit_player: bool = false
var _hurt_anim_timer: float = 0.0
var _use_alt_attack: bool = false
var _current_attack_anim: StringName = &"attack1"


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	add_to_group("enemies")
	hp = max_hp
	visual = get_node_or_null("EnemyVisual") as CanvasItem
	if visual == null:
		visual = get_node_or_null("AnimatedSprite2D") as CanvasItem
	if is_instance_valid(visual):
		_base_color = visual.modulate
		if visual is AnimatedSprite2D:
			var anim_sprite := visual as AnimatedSprite2D
			anim_sprite.animation_looped.connect(_on_animated_sprite_looped)
			if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(&"idle"):
				anim_sprite.play(&"idle")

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
	if _hurt_anim_timer > 0.0:
		_hurt_anim_timer = maxf(0.0, _hurt_anim_timer - delta)

	if not _has_living_target():
		_target = null
		if _state != AttackState.CHASE:
			_state = AttackState.CHASE
			if is_instance_valid(visual):
				visual.modulate = _base_color

	var move_velocity := Vector2.ZERO
	match _state:
		AttackState.CHASE:
			if _has_living_target():
				var to_target: Vector2 = _target.global_position - global_position
				var dist: float = to_target.length()
				if dist <= attack_range and dist > 0.0:
					_enter_windup(to_target.normalized())
				elif dist <= detection_radius and to_target != Vector2.ZERO:
					move_velocity = to_target.normalized() * move_speed
			move_velocity += _compute_separation()
		AttackState.WINDUP:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_attack()
		AttackState.ATTACK:
			move_velocity = _attack_dir * attack_lunge_speed
			_try_hit_player()
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_cooldown()
		AttackState.COOLDOWN:
			move_velocity = _compute_separation() * 0.5
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AttackState.CHASE

	velocity = move_velocity + _knockback_velocity
	move_and_slide()
	_update_sprite_animation(delta)


func _update_sprite_animation(delta: float) -> void:
	if not is_instance_valid(visual):
		return
	if visual is AnimatedSprite2D:
		_update_animated_sprite(delta, visual as AnimatedSprite2D)
		return
	if not (visual is Sprite2D):
		return

	if absf(velocity.x) > 1.0:
		(visual as Sprite2D).flip_h = velocity.x < 0.0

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


func _update_animated_sprite(delta: float, anim_sprite: AnimatedSprite2D) -> void:
	var frames := anim_sprite.sprite_frames
	if frames == null:
		return

	if _state == AttackState.WINDUP or _state == AttackState.ATTACK:
		if absf(_attack_dir.x) > 0.1:
			anim_sprite.flip_h = _attack_dir.x < 0.0
		var forward_angle: float = PI if anim_sprite.flip_h else 0.0
		var rel_angle: float = wrapf(_attack_dir.angle() - forward_angle, -PI, PI)
		var target_tilt: float = clampf(rel_angle * 0.45, -0.45, 0.45)
		anim_sprite.rotation = lerpf(anim_sprite.rotation, target_tilt, minf(1.0, delta * 20.0))
	else:
		if absf(velocity.x) > 1.0:
			anim_sprite.flip_h = velocity.x < 0.0
		anim_sprite.rotation = lerpf(anim_sprite.rotation, 0.0, minf(1.0, delta * 14.0))

	if _hurt_anim_timer > 0.0 and frames.has_animation(&"hurt"):
		anim_sprite.speed_scale = 1.0
		if anim_sprite.animation != &"hurt" or not anim_sprite.is_playing():
			anim_sprite.play(&"hurt")
		return

	if _state == AttackState.WINDUP:
		if frames.has_animation(_current_attack_anim):
			anim_sprite.animation = _current_attack_anim
			anim_sprite.pause()
			anim_sprite.frame = 0
		elif frames.has_animation(&"idle"):
			anim_sprite.speed_scale = 1.0
			if anim_sprite.animation != &"idle" or not anim_sprite.is_playing():
				anim_sprite.play(&"idle")
		return

	if _state == AttackState.ATTACK:
		if frames.has_animation(_current_attack_anim):
			var frame_count: int = frames.get_frame_count(_current_attack_anim)
			var fps: float = frames.get_animation_speed(_current_attack_anim)
			if frame_count > 0 and fps > 0.0 and attack_duration > 0.0:
				anim_sprite.speed_scale = float(frame_count) / (fps * attack_duration)
			else:
				anim_sprite.speed_scale = 1.0
			if anim_sprite.animation != _current_attack_anim or not anim_sprite.is_playing():
				anim_sprite.frame = 0
				anim_sprite.play(_current_attack_anim)
		return

	anim_sprite.speed_scale = 1.0
	var move_anim: StringName = &"walk" if velocity.length() > 4.0 and frames.has_animation(&"walk") else &"idle"
	if frames.has_animation(move_anim):
		if anim_sprite.animation != move_anim or not anim_sprite.is_playing():
			anim_sprite.play(move_anim)


func _on_animated_sprite_looped() -> void:
	if _is_dead:
		queue_free()


func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or hp <= 0:
		return

	hp = maxi(0, hp - amount)
	_update_hp_bar()

	if knockback_dir != Vector2.ZERO:
		_knockback_velocity = knockback_dir.normalized() * knockback_strength

	if stagger_on_hit and _state == AttackState.WINDUP:
		_enter_cooldown(attack_cooldown * 0.6)

	_trigger_hit_feedback()

	if hp <= 0:
		_is_dead = true
		remove_from_group("enemies")
		defeated.emit()
		if is_instance_valid(visual):
			visual.modulate = _base_color
		if visual is AnimatedSprite2D:
			var anim_sprite := visual as AnimatedSprite2D
			if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(&"death"):
				velocity = Vector2.ZERO
				anim_sprite.rotation = 0.0
				anim_sprite.speed_scale = 1.0
				anim_sprite.frame = 0
				anim_sprite.play(&"death")
				var body_col := get_node_or_null("BodyCollision") as CollisionShape2D
				if body_col != null:
					body_col.set_deferred("disabled", true)
				var hurtbox := get_node_or_null("Hurtbox") as Area2D
				if hurtbox != null:
					hurtbox.set_deferred("monitoring", false)
					hurtbox.set_deferred("monitorable", false)
				if is_instance_valid(_hp_bar):
					_hp_bar.visible = false
				return
		queue_free()
		return

	if visual is AnimatedSprite2D:
		_hurt_anim_timer = 0.28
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
	if camera != null and shake_intensity > 0.0 and shake_duration > 0.0:
		if camera.has_meta("_shake_tween"):
			var prev_tween := camera.get_meta("_shake_tween") as Tween
			if is_instance_valid(prev_tween):
				prev_tween.kill()
		var offset := Vector2(
			randf_range(-shake_intensity, shake_intensity),
			randf_range(-shake_intensity, shake_intensity)
		)
		var tween := tree.create_tween()
		camera.set_meta("_shake_tween", tween)
		tween.set_ignore_time_scale(true)
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(camera, "offset", offset, shake_duration * 0.4)
		tween.tween_property(camera, "offset", Vector2.ZERO, shake_duration * 0.6)


func _on_detection_area_body_entered(body: Node2D) -> void:
	if body is Player:
		var player := body as Player
		if not player.is_dead():
			_target = player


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
		_hp_bar.z_index = 1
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


func _enter_windup(dir: Vector2) -> void:
	_state = AttackState.WINDUP
	_state_timer = windup_duration
	_attack_dir = dir
	_has_hit_player = false
	_current_attack_anim = _pick_attack_animation()
	if is_instance_valid(visual):
		visual.modulate = Color(1.8, 0.85, 0.35, 1.0)


func _pick_attack_animation() -> StringName:
	if visual is AnimatedSprite2D:
		var frames := (visual as AnimatedSprite2D).sprite_frames
		if frames != null:
			var primary: StringName = &"attack2" if _use_alt_attack else &"attack1"
			var fallback: StringName = &"attack1" if _use_alt_attack else &"attack2"
			_use_alt_attack = not _use_alt_attack
			if frames.has_animation(primary):
				return primary
			if frames.has_animation(fallback):
				return fallback
	return &"attack1"


func _enter_attack() -> void:
	_state = AttackState.ATTACK
	_state_timer = attack_duration
	_has_hit_player = false
	if is_instance_valid(visual):
		visual.modulate = _base_color


func _enter_cooldown(duration: float = -1.0) -> void:
	_state = AttackState.COOLDOWN
	_state_timer = duration if duration >= 0.0 else attack_cooldown
	if is_instance_valid(visual):
		visual.modulate = _base_color


func _try_hit_player() -> void:
	if _has_hit_player or contact_damage <= 0 or not _has_living_target():
		return
	if global_position.distance_to(_target.global_position) <= attack_hit_radius:
		_has_hit_player = true
		var push_dir := (_target.global_position - global_position).normalized()
		_target.take_damage(contact_damage, push_dir)


func _has_living_target() -> bool:
	return is_instance_valid(_target) and not _target.is_dead()


func _compute_separation() -> Vector2:
	if separation_radius <= 0.0 or separation_strength <= 0.0:
		return Vector2.ZERO
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not (other is Node2D):
			continue
		var diff: Vector2 = global_position - (other as Node2D).global_position
		var dist: float = diff.length()
		if dist > 0.001 and dist < separation_radius:
			push += diff.normalized() * ((separation_radius - dist) / separation_radius)
	if push == Vector2.ZERO:
		return Vector2.ZERO
	return push.limit_length(1.0) * separation_strength
