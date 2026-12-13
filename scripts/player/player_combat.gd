## Manages player melee attacks, hitbox detection, slash effect, and back-sheathed weapon pose.

const WeaponData = preload("res://scripts/items/weapon_data.gd")

var _owner: Node2D
var _sprite: AnimatedSprite2D
var _melee_pivot: Node2D
var _melee_hitbox: Area2D
var _melee_shape: CollisionShape2D
var _melee_visual: AnimatedSprite2D
var _weapon_marker: Marker2D
var _weapon_sprite: Sprite2D
var _default_weapon_texture: Texture2D
var _default_region_enabled: bool = false
var _default_region_rect: Rect2 = Rect2()

var _is_attacking: bool = false
var _attack_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _attack_duration: float = 0.16
var _attack_damage: int = 1
var _swing_arc: float = 2.7
var _attack_facing: Vector2 = Vector2.RIGHT
var _hit_targets: Array[Node] = []


func setup(
	owner_node: Node2D,
	sprite: AnimatedSprite2D,
	melee_pivot: Node2D,
	melee_hitbox: Area2D,
	melee_shape: CollisionShape2D,
	melee_visual: AnimatedSprite2D,
	weapon_marker: Marker2D,
	weapon_sprite: Sprite2D
) -> void:
	_owner = owner_node
	_sprite = sprite
	_melee_pivot = melee_pivot
	_melee_hitbox = melee_hitbox
	_melee_shape = melee_shape
	_melee_visual = melee_visual
	_weapon_marker = weapon_marker
	_weapon_sprite = weapon_sprite
	_default_weapon_texture = _weapon_sprite.texture
	_default_region_enabled = _weapon_sprite.region_enabled
	_default_region_rect = _weapon_sprite.region_rect

	_melee_hitbox.monitoring = false
	_melee_shape.disabled = true
	_melee_visual.visible = false
	_melee_visual.stop()
	_weapon_sprite.visible = true
	_melee_hitbox.body_entered.connect(_on_hitbox_body_entered)
	_melee_hitbox.area_entered.connect(_on_hitbox_area_entered)


func set_weapon(weapon: WeaponData) -> void:
	if _weapon_sprite == null:
		return
	if weapon != null and weapon.weapon_texture != null:
		_weapon_sprite.texture = weapon.weapon_texture
		if weapon.weapon_region_rect.size != Vector2.ZERO:
			_weapon_sprite.region_enabled = true
			_weapon_sprite.region_rect = weapon.weapon_region_rect
		else:
			_weapon_sprite.region_enabled = false
	else:
		_weapon_sprite.texture = _default_weapon_texture
		_weapon_sprite.region_enabled = _default_region_enabled
		_weapon_sprite.region_rect = _default_region_rect


func can_attack() -> bool:
	return not _is_attacking and _attack_cooldown_timer <= 0.0


func is_attacking() -> bool:
	return _is_attacking


func update(delta: float, facing_dir: Vector2) -> void:
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(0.0, _attack_cooldown_timer - delta)

	if _is_attacking:
		_attack_timer -= delta
		var t: float = clampf(1.0 - (_attack_timer / maxf(_attack_duration, 0.001)), 0.0, 1.0)
		var eased_t: float = 1.0 - pow(1.0 - t, 3.0)
		var half_arc: float = _swing_arc * 0.5
		_weapon_marker.rotation = lerpf(-half_arc, half_arc, eased_t)
		if _attack_timer <= 0.0:
			_end_attack(facing_dir)
	else:
		sheathe(facing_dir)


func start_attack(facing_dir: Vector2, duration: float, cooldown: float, damage: int, swing_arc: float) -> void:
	_is_attacking = true
	_attack_duration = duration
	_attack_timer = duration
	_attack_cooldown_timer = cooldown
	_attack_damage = damage
	_swing_arc = swing_arc
	_attack_facing = facing_dir
	_hit_targets.clear()

	_melee_pivot.rotation = facing_dir.angle()
	_weapon_marker.position = Vector2(6.0, -3.0 if absf(_melee_pivot.rotation) > PI * 0.5 else 3.0)
	_weapon_marker.rotation = -_swing_arc * 0.5
	_update_melee_order(facing_dir)

	_melee_shape.disabled = false
	_melee_hitbox.monitoring = true
	_melee_visual.visible = true
	if _melee_visual.sprite_frames != null and _melee_visual.sprite_frames.has_animation(&"sword_attack_effect"):
		var frame_count: int = _melee_visual.sprite_frames.get_frame_count(&"sword_attack_effect")
		var fps: float = _melee_visual.sprite_frames.get_animation_speed(&"sword_attack_effect")
		if frame_count > 0 and fps > 0.0 and _attack_duration > 0.0:
			_melee_visual.speed_scale = float(frame_count) / (fps * _attack_duration)
		else:
			_melee_visual.speed_scale = 1.0
		_melee_visual.frame = 0
		_melee_visual.play(&"sword_attack_effect")


func sheathe(facing_dir: Vector2) -> void:
	_melee_pivot.rotation = 0.0
	if facing_dir.x < -0.1:
		_weapon_marker.position = Vector2(-7.0, -7.0)
		_weapon_marker.rotation = PI * 0.25
	else:
		_weapon_marker.position = Vector2(7.0, -7.0)
		_weapon_marker.rotation = PI * 0.75
	_update_melee_order(facing_dir)


func on_death() -> void:
	_is_attacking = false
	_melee_hitbox.set_deferred("monitoring", false)
	_melee_shape.set_deferred("disabled", true)
	_melee_visual.visible = false
	_melee_visual.stop()
	_weapon_sprite.visible = false


func _end_attack(facing_dir: Vector2) -> void:
	_is_attacking = false
	_melee_hitbox.monitoring = false
	_melee_shape.disabled = true
	_melee_visual.visible = false
	_melee_visual.stop()
	_weapon_sprite.visible = true
	sheathe(facing_dir)
	_hit_targets.clear()


func _update_melee_order(facing_dir: Vector2) -> void:
	var melee_behind: bool
	if _is_attacking:
		melee_behind = facing_dir.y < 0.0
	else:
		var facing_up: bool = absf(facing_dir.y) > absf(facing_dir.x) and facing_dir.y < 0.0
		melee_behind = not facing_up

	if melee_behind:
		if _melee_pivot.get_index() > _sprite.get_index():
			_owner.move_child(_melee_pivot, _sprite.get_index())
	else:
		if _sprite.get_index() > _melee_pivot.get_index():
			_owner.move_child(_sprite, _melee_pivot.get_index())


func _on_hitbox_body_entered(body: Node2D) -> void:
	_try_hit_target(body)


func _on_hitbox_area_entered(area: Area2D) -> void:
	_try_hit_target(area)


func _try_hit_target(target: Node) -> void:
	var damage_target: Node = target if target.has_method("take_damage") else target.get_parent()
	if damage_target == null or damage_target == _owner or damage_target in _hit_targets:
		return
	if damage_target.has_method("take_damage"):
		_hit_targets.append(damage_target)
		var knockback_dir: Vector2 = _attack_facing
		if damage_target is Node2D:
			var delta_pos: Vector2 = (damage_target as Node2D).global_position - _owner.global_position
			if delta_pos != Vector2.ZERO:
				knockback_dir = delta_pos.normalized()
		damage_target.take_damage(_attack_damage, knockback_dir)
