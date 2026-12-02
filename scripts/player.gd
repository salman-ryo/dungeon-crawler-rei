extends CharacterBody2D
class_name Player

signal health_changed(current_hp: int, max_hp: int)
signal died

@export var max_hp: int = 5
@export var invincibility_duration: float = 0.6
@export var hurt_knockback_strength: float = 160.0
@export var hurt_knockback_decay: float = 700.0
@export var move_speed: float = 120.0
@export var dash_speed: float = 320.0
@export var dash_duration: float = 0.14
@export var dash_cooldown: float = 0.45
@export var attack_duration: float = 0.16
@export var attack_cooldown: float = 0.28
@export var attack_damage: int = 1
@export var weapon_swing_arc: float = 2.7
@export var walk_anim_speed_scale: float = 2.0
@export var dash_anim_speed_scale: float = 4.0

@onready var sprite: AnimatedSprite2D = $CharacterSprite
@onready var melee_pivot: Node2D = $MeleePivot
@onready var melee_hitbox: Area2D = $MeleePivot/MeleeHitbox
@onready var melee_shape: CollisionShape2D = $MeleePivot/MeleeHitbox/HitboxShape
@onready var melee_visual: AnimatedSprite2D = $MeleePivot/SlashVisual
@onready var weapon_marker: Marker2D = $MeleePivot/Marker2D
@onready var weapon_sprite: Sprite2D = $MeleePivot/Marker2D/WeaponSprite

var facing_dir: Vector2 = Vector2.RIGHT
var hp: int = 0

var _is_dead: bool = false
var _invincibility_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO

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
	motion_mode = MOTION_MODE_FLOATING
	hp = max_hp
	health_changed.emit(hp, max_hp)
	melee_hitbox.monitoring = false
	melee_shape.disabled = true
	melee_visual.visible = false
	melee_visual.stop()
	weapon_sprite.visible = true
	_sheathe_weapon()
	melee_hitbox.body_entered.connect(_on_melee_hitbox_body_entered)
	melee_hitbox.area_entered.connect(_on_melee_hitbox_area_entered)
	sprite.speed_scale = walk_anim_speed_scale
	sprite.animation_looped.connect(_on_sprite_animation_looped)
	_update_animation()


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_update_timers(delta)
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, hurt_knockback_decay * delta)

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir != Vector2.ZERO and not _is_dashing:
		facing_dir = input_dir.normalized()

	if not _is_attacking:
		_sheathe_weapon()

	if Input.is_action_just_pressed("dash") and not _is_dashing and _dash_cooldown_timer <= 0.0:
		_start_dash(input_dir)

	if Input.is_action_just_pressed("attack") and not _is_attacking and _attack_cooldown_timer <= 0.0:
		_start_attack()

	if _is_dashing:
		velocity = _dash_dir * dash_speed
	else:
		velocity = input_dir * move_speed + _knockback_velocity

	move_and_slide()
	_update_animation(input_dir != Vector2.ZERO or _is_dashing)


func _update_timers(delta: float) -> void:
	if _invincibility_timer > 0.0:
		_invincibility_timer = maxf(0.0, _invincibility_timer - delta)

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
		var t: float = clampf(1.0 - (_attack_timer / maxf(attack_duration, 0.001)), 0.0, 1.0)
		var eased_t: float = 1.0 - pow(1.0 - t, 3.0)
		var half_arc: float = weapon_swing_arc * 0.5
		weapon_marker.rotation = lerpf(-half_arc, half_arc, eased_t)
		if _attack_timer <= 0.0:
			_end_attack()


func is_dead() -> bool:
	return _is_dead


func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or _is_dashing or _invincibility_timer > 0.0 or hp <= 0:
		return

	hp = maxi(0, hp - amount)
	health_changed.emit(hp, max_hp)

	if knockback_dir != Vector2.ZERO:
		_knockback_velocity = knockback_dir.normalized() * hurt_knockback_strength

	if hp <= 0:
		_is_dead = true
		_is_dashing = false
		_is_attacking = false
		_stop_after_loop = false
		velocity = Vector2.ZERO
		melee_hitbox.set_deferred("monitoring", false)
		melee_shape.set_deferred("disabled", true)
		melee_visual.visible = false
		melee_visual.stop()
		weapon_sprite.visible = false
		sprite.modulate = Color.WHITE
		sprite.speed_scale = 1.0
		sprite.flip_h = false
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"death"):
			sprite.play(&"death")
		else:
			sprite.modulate = Color(1.0, 0.35, 0.35, 0.65)
		died.emit()
		return

	_invincibility_timer = invincibility_duration
	_flash_hurt()


func _flash_hurt() -> void:
	var tree := get_tree()
	if tree == null or not is_instance_valid(sprite):
		return

	sprite.modulate = Color(1.8, 0.45, 0.45, 1.0)
	var sprite_id: int = sprite.get_instance_id()
	tree.create_timer(0.12, true, false, true).timeout.connect(
		func() -> void:
			var spr := instance_from_id(sprite_id) as CanvasItem
			if is_instance_valid(spr) and not _is_dead:
				spr.modulate = Color.WHITE
	)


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
	if _is_dead:
		sprite.pause()
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"death"):
			sprite.frame = maxi(0, sprite.sprite_frames.get_frame_count(&"death") - 1)
		return
	if _stop_after_loop:
		_stop_after_loop = false
		sprite.pause()
		sprite.frame = 0


func _sheathe_weapon() -> void:
	melee_pivot.rotation = 0.0
	if facing_dir.x < -0.1:
		weapon_marker.position = Vector2(-7.0, -7.0)
		weapon_marker.rotation = PI * 0.25
	else:
		weapon_marker.position = Vector2(7.0, -7.0)
		weapon_marker.rotation = PI * 0.75
	_update_melee_order()


func _update_melee_order() -> void:
	var melee_behind: bool
	if _is_attacking:
		melee_behind = facing_dir.y < 0.0
	else:
		var facing_up: bool = absf(facing_dir.y) > absf(facing_dir.x) and facing_dir.y < 0.0
		melee_behind = not facing_up

	if melee_behind:
		if melee_pivot.get_index() > sprite.get_index():
			move_child(melee_pivot, sprite.get_index())
	else:
		if sprite.get_index() > melee_pivot.get_index():
			move_child(sprite, melee_pivot.get_index())


func _start_attack() -> void:
	_is_attacking = true
	_attack_timer = attack_duration
	_attack_cooldown_timer = attack_cooldown
	_hit_targets.clear()

	melee_pivot.rotation = facing_dir.angle()
	weapon_marker.position = Vector2(6.0, -3.0 if absf(melee_pivot.rotation) > PI * 0.5 else 3.0)
	weapon_marker.rotation = -weapon_swing_arc * 0.5
	_update_melee_order()
	melee_shape.disabled = false
	melee_hitbox.monitoring = true
	melee_visual.visible = true
	if melee_visual.sprite_frames != null and melee_visual.sprite_frames.has_animation(&"sword_attack_effect"):
		var frame_count: int = melee_visual.sprite_frames.get_frame_count(&"sword_attack_effect")
		var fps: float = melee_visual.sprite_frames.get_animation_speed(&"sword_attack_effect")
		if frame_count > 0 and fps > 0.0 and attack_duration > 0.0:
			melee_visual.speed_scale = float(frame_count) / (fps * attack_duration)
		else:
			melee_visual.speed_scale = 1.0
		melee_visual.frame = 0
		melee_visual.play(&"sword_attack_effect")


func _end_attack() -> void:
	_is_attacking = false
	melee_hitbox.monitoring = false
	melee_shape.disabled = true
	melee_visual.visible = false
	melee_visual.stop()
	weapon_sprite.visible = true
	_sheathe_weapon()
	_hit_targets.clear()


func _on_melee_hitbox_body_entered(body: Node2D) -> void:
	_try_hit_target(body)


func _on_melee_hitbox_area_entered(area: Area2D) -> void:
	_try_hit_target(area)


func _try_hit_target(target: Node) -> void:
	var damage_target: Node = target if target.has_method("take_damage") else target.get_parent()
	if damage_target == null or damage_target == self or damage_target in _hit_targets:
		return
	if damage_target.has_method("take_damage"):
		_hit_targets.append(damage_target)
		var knockback_dir: Vector2 = facing_dir
		if damage_target is Node2D:
			var delta_pos: Vector2 = (damage_target as Node2D).global_position - global_position
			if delta_pos != Vector2.ZERO:
				knockback_dir = delta_pos.normalized()
		damage_target.take_damage(attack_damage, knockback_dir)
