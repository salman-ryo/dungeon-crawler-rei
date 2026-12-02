## Handles both procedural Sprite2D scuttle and directional AnimatedSprite2D playback for enemies.

var _owner: Node2D
var _visual: CanvasItem
var _anim_time: float = 0.0
var _hurt_timer: float = 0.0
var _is_dead: bool = false
var _use_alt_attack: bool = false
var _current_attack_anim: StringName = &"attack1"


func setup(owner_node: Node2D, visual_node: CanvasItem) -> void:
	_owner = owner_node
	_visual = visual_node
	if _visual is AnimatedSprite2D:
		var anim_sprite := _visual as AnimatedSprite2D
		anim_sprite.animation_looped.connect(_on_animated_sprite_looped)
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(&"idle"):
			anim_sprite.play(&"idle")


func pick_attack_animation() -> void:
	if not (_visual is AnimatedSprite2D):
		_current_attack_anim = &"attack1"
		return
	var frames := (_visual as AnimatedSprite2D).sprite_frames
	if frames == null:
		_current_attack_anim = &"attack1"
		return
	var primary: StringName = &"attack2" if _use_alt_attack else &"attack1"
	var fallback: StringName = &"attack1" if _use_alt_attack else &"attack2"
	_use_alt_attack = not _use_alt_attack
	if frames.has_animation(primary):
		_current_attack_anim = primary
	elif frames.has_animation(fallback):
		_current_attack_anim = fallback
	else:
		_current_attack_anim = &"attack1"


func trigger_hurt(duration: float = 0.28) -> void:
	if _visual is AnimatedSprite2D:
		_hurt_timer = duration


func play_death() -> bool:
	_is_dead = true
	if not (_visual is AnimatedSprite2D):
		return false
	var anim_sprite := _visual as AnimatedSprite2D
	if anim_sprite.sprite_frames == null or not anim_sprite.sprite_frames.has_animation(&"death"):
		return false

	anim_sprite.rotation = 0.0
	anim_sprite.speed_scale = 1.0
	anim_sprite.frame = 0
	anim_sprite.play(&"death")
	return true


func update(
	delta: float,
	velocity: Vector2,
	is_winding_up: bool,
	is_attacking: bool,
	attack_dir: Vector2,
	attack_duration: float
) -> void:
	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
	if not is_instance_valid(_visual):
		return
	if _visual is AnimatedSprite2D:
		_update_animated_sprite(delta, _visual as AnimatedSprite2D, velocity, is_winding_up, is_attacking, attack_dir, attack_duration)
	elif _visual is Sprite2D:
		_update_procedural_sprite(delta, _visual as Sprite2D, velocity)


func _update_procedural_sprite(delta: float, sprite: Sprite2D, velocity: Vector2) -> void:
	if absf(velocity.x) > 1.0:
		sprite.flip_h = velocity.x < 0.0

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


func _update_animated_sprite(
	delta: float,
	anim_sprite: AnimatedSprite2D,
	velocity: Vector2,
	is_winding_up: bool,
	is_attacking: bool,
	attack_dir: Vector2,
	attack_duration: float
) -> void:
	var frames := anim_sprite.sprite_frames
	if frames == null:
		return

	if is_winding_up or is_attacking:
		if absf(attack_dir.x) > 0.1:
			anim_sprite.flip_h = attack_dir.x < 0.0
		var forward_angle: float = PI if anim_sprite.flip_h else 0.0
		var rel_angle: float = wrapf(attack_dir.angle() - forward_angle, -PI, PI)
		var target_tilt: float = clampf(rel_angle * 0.45, -0.45, 0.45)
		anim_sprite.rotation = lerpf(anim_sprite.rotation, target_tilt, minf(1.0, delta * 20.0))
	else:
		if absf(velocity.x) > 1.0:
			anim_sprite.flip_h = velocity.x < 0.0
		anim_sprite.rotation = lerpf(anim_sprite.rotation, 0.0, minf(1.0, delta * 14.0))

	if _hurt_timer > 0.0 and frames.has_animation(&"hurt"):
		anim_sprite.speed_scale = 1.0
		if anim_sprite.animation != &"hurt" or not anim_sprite.is_playing():
			anim_sprite.play(&"hurt")
		return

	if is_winding_up:
		if frames.has_animation(_current_attack_anim):
			anim_sprite.animation = _current_attack_anim
			anim_sprite.pause()
			anim_sprite.frame = 0
		elif frames.has_animation(&"idle"):
			anim_sprite.speed_scale = 1.0
			if anim_sprite.animation != &"idle" or not anim_sprite.is_playing():
				anim_sprite.play(&"idle")
		return

	if is_attacking:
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
	if _is_dead and is_instance_valid(_owner):
		_owner.queue_free()
