extends CharacterBody2D
class_name Enemy

const HitFeedback = preload("res://scripts/components/hit_feedback.gd")
const EnemyAnimator = preload("res://scripts/enemy/enemy_animator.gd")
const EnemyHPBar = preload("res://scripts/enemy/enemy_hp_bar.gd")
const PlayerScript = preload("res://scripts/player/player.gd")

signal defeated

enum AttackState { CHASE, WINDUP, ATTACK, COOLDOWN }

@export var max_hp: int = 30
@export var contact_damage: int = 10
@export var exp_reward: int = 25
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
@export var hurt_duration: float = 0.28
@export var hurt_color: Color = Color(1.5, 0.35, 0.35, 1.0)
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
var _slow_timer: float = 0.0
var _slow_multiplier: float = 1.0
var _target: PlayerScript = null
var _knockback_velocity: Vector2 = Vector2.ZERO
var _hp_bar: ProgressBar = null
var _state: AttackState = AttackState.CHASE
var _state_timer: float = 0.0
var _attack_dir: Vector2 = Vector2.RIGHT
var _has_hit_player: bool = false
var _animator := EnemyAnimator.new()


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	add_to_group("enemies")
	hp = max_hp

	visual = get_node_or_null("EnemyVisual") as CanvasItem
	if visual == null:
		visual = get_node_or_null("AnimatedSprite2D") as CanvasItem
	if is_instance_valid(visual):
		_base_color = visual.modulate
	_animator.setup(self, visual, _base_color, hurt_color)

	_hp_bar = EnemyHPBar.create_or_get(self, hp_bar_offset, hp_bar_size, max_hp)
	EnemyHPBar.update_value(_hp_bar, hp, max_hp)

	var circle := detection_shape.shape as CircleShape2D
	if circle != null:
		circle.radius = detection_radius

	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
		if _slow_timer <= 0.0:
			_slow_multiplier = 1.0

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
					move_velocity = to_target.normalized() * (move_speed * _slow_multiplier)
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
	_animator.update(
		delta,
		velocity,
		_state == AttackState.WINDUP,
		_state == AttackState.ATTACK,
		_attack_dir,
		attack_duration
	)


func apply_slow(multiplier: float, duration: float) -> void:
	if _is_dead or hp <= 0:
		return
	_slow_multiplier = clampf(multiplier, 0.15, 1.0)
	_slow_timer = maxf(_slow_timer, duration)


func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO, knockback_multiplier: float = 1.0) -> void:
	if _is_dead or hp <= 0:
		return

	hp = maxi(0, hp - amount)
	EnemyHPBar.update_value(_hp_bar, hp, max_hp)

	if knockback_dir != Vector2.ZERO:
		_knockback_velocity = knockback_dir.normalized() * knockback_strength * knockback_multiplier

	if stagger_on_hit and _state == AttackState.WINDUP:
		_enter_cooldown(attack_cooldown * 0.6)

	var tree := get_tree()
	HitFeedback.trigger_hit_stop(tree, hit_stop_time_scale, hit_stop_duration)
	HitFeedback.shake_camera(tree, get_viewport().get_camera_2d(), shake_intensity, shake_duration)

	if hp <= 0:
		_handle_death()
		return

	_animator.trigger_hurt(hurt_duration)
	var enemy_id := get_instance_id()
	var restore_check := func() -> bool:
		var enemy := instance_from_id(enemy_id) as Enemy
		return is_instance_valid(enemy) and not enemy._is_dead
	HitFeedback.flash_node(tree, visual, Color(3.0, 3.0, 3.0, 1.0), hurt_color, flash_duration, restore_check)


func _handle_death() -> void:
	_is_dead = true
	remove_from_group("enemies")
	defeated.emit()
	if is_instance_valid(visual):
		visual.modulate = _base_color

	if _animator.play_death():
		velocity = Vector2.ZERO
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


func _on_detection_area_body_entered(body: Node2D) -> void:
	if body is PlayerScript:
		var player := body as PlayerScript
		if not player.is_dead():
			_target = player


func _on_detection_area_body_exited(body: Node2D) -> void:
	if body == _target:
		_target = null


func _enter_windup(dir: Vector2) -> void:
	_state = AttackState.WINDUP
	_state_timer = windup_duration
	_attack_dir = dir
	_has_hit_player = false
	_animator.pick_attack_animation()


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
