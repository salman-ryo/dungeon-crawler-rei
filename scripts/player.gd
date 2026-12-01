extends CharacterBody2D
class_name Player

@export var move_speed: float = 120.0
@export var dash_speed: float = 320.0
@export var dash_duration: float = 0.14
@export var dash_cooldown: float = 0.45
@export var attack_duration: float = 0.16
@export var attack_cooldown: float = 0.28
@export var attack_damage: int = 1
@export var walk_anim_speed_scale: float = 2.0
@export var dash_anim_speed_scale: float = 4.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var melee_pivot: Node2D = $MeleePivot
@onready var melee_hitbox: Area2D = $MeleePivot/MeleeHitbox
@onready var melee_shape: CollisionShape2D = $MeleePivot/MeleeHitbox/CollisionShape2D
@onready var melee_visual: ColorRect = $MeleePivot/MeleeHitbox/SlashVisual

var facing_dir: Vector2 = Vector2.RIGHT

var _is_dashing: bool = false
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0

var _is_attacking: bool = false
var _attack_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _hit_targets: Array[Node] = []
var _stop_after_loop: bool = false


func _ready() -> void:
	melee_hitbox.monitoring = false
	melee_shape.disabled = true
	melee_visual.visible = false
	melee_hitbox.body_entered.connect(_on_melee_hitbox_body_entered)
	melee_hitbox.area_entered.connect(_on_melee_hitbox_area_entered)
	sprite.speed_scale = walk_anim_speed_scale
	sprite.animation_looped.connect(_on_sprite_animation_looped)
	_update_animation()


func _physics_process(delta: float) -> void:
	_update_timers(delta)

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir != Vector2.ZERO and not _is_dashing:
		facing_dir = input_dir.normalized()

	if Input.is_action_just_pressed("dash") and not _is_dashing and _dash_cooldown_timer <= 0.0:
		_start_dash(input_dir)

	if Input.is_action_just_pressed("attack") and not _is_attacking and _attack_cooldown_timer <= 0.0:
		_start_attack()

	if _is_dashing:
		velocity = _dash_dir * dash_speed
	else:
		velocity = input_dir * move_speed

	move_and_slide()
	_update_animation(input_dir != Vector2.ZERO or _is_dashing)


func _update_timers(delta: float) -> void:
	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)

	if _is_dashing:
		_dash_timer -= delta
		if _dash_timer <= 0.0:
			_is_dashing = false
			sprite.modulate = Color.WHITE

	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(0.0, _attack_cooldown_timer - delta)

	if _is_attacking:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_end_attack()


func _start_dash(input_dir: Vector2) -> void:
	_is_dashing = true
	_dash_dir = input_dir.normalized() if input_dir != Vector2.ZERO else facing_dir
	_dash_timer = dash_duration
	_dash_cooldown_timer = dash_cooldown
	sprite.modulate = Color(1.35, 1.5, 1.6, 1.0)


func _update_animation(is_moving: bool = false) -> void:
	var anim: StringName
	if _is_dashing:
		sprite.speed_scale = dash_anim_speed_scale
		if absf(_dash_dir.x) >= absf(_dash_dir.y):
			if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"dash_right"):
				anim = &"dash_right"
				sprite.flip_h = _dash_dir.x < 0.0
			else:
				anim = &"idle_left"
				sprite.flip_h = _dash_dir.x > 0.0
		else:
			sprite.flip_h = false
			anim = &"idle_up" if _dash_dir.y < 0.0 else &"idle_down"

		_stop_after_loop = false
		if sprite.animation != anim or not sprite.is_playing():
			sprite.play(anim)
		return

	sprite.speed_scale = walk_anim_speed_scale
	if absf(facing_dir.x) >= absf(facing_dir.y):
		anim = &"idle_left"
		sprite.flip_h = facing_dir.x > 0.0
	else:
		sprite.flip_h = false
		anim = &"idle_up" if facing_dir.y < 0.0 else &"idle_down"

	if is_moving:
		if sprite.animation != anim:
			sprite.animation = anim
		_stop_after_loop = false
		if not sprite.is_playing():
			sprite.play(anim)
	else:
		if sprite.animation != anim:
			sprite.animation = anim
			_stop_after_loop = false
			sprite.pause()
			sprite.frame = 0
		elif sprite.is_playing():
			_stop_after_loop = true
		else:
			sprite.pause()
			sprite.frame = 0


func _on_sprite_animation_looped() -> void:
	if _stop_after_loop:
		_stop_after_loop = false
		sprite.pause()
		sprite.frame = 0


func _start_attack() -> void:
	_is_attacking = true
	_attack_timer = attack_duration
	_attack_cooldown_timer = attack_cooldown
	_hit_targets.clear()

	melee_pivot.rotation = facing_dir.angle()
	melee_shape.disabled = false
	melee_hitbox.monitoring = true
	melee_visual.visible = true


func _end_attack() -> void:
	_is_attacking = false
	melee_hitbox.monitoring = false
	melee_shape.disabled = true
	melee_visual.visible = false
	_hit_targets.clear()


func _on_melee_hitbox_body_entered(body: Node2D) -> void:
	_try_hit_target(body)


func _on_melee_hitbox_area_entered(area: Area2D) -> void:
	_try_hit_target(area)


func _try_hit_target(target: Node) -> void:
	if target == self or target in _hit_targets:
		return
	if target.has_method("take_damage"):
		_hit_targets.append(target)
		var knockback_dir: Vector2 = facing_dir
		if target is Node2D:
			var delta_pos: Vector2 = (target as Node2D).global_position - global_position
			if delta_pos != Vector2.ZERO:
				knockback_dir = delta_pos.normalized()
		target.take_damage(attack_damage, knockback_dir)
