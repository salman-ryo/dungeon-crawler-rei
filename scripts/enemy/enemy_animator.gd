## Handles both procedural Sprite2D scuttle and directional AnimatedSprite2D playback for enemies.

var _owner: Node2D
var _visual: CanvasItem
var _anim_time: float = 0.0
var _hurt_timer: float = 0.0
var _is_dead: bool = false
var _use_alt_attack: bool = false
var _current_attack_anim: StringName = &"attack1"
var _facing_dir: Vector2 = Vector2.DOWN
var _base_color: Color = Color.WHITE
var _hurt_color: Color = Color(1.5, 0.35, 0.35, 1.0)


func setup(
	owner_node: Node2D,
	visual_node: CanvasItem,
	base_color: Color = Color.WHITE,
	hurt_color: Color = Color(1.5, 0.35, 0.35, 1.0)
) -> void:
	_owner = owner_node
	_visual = visual_node
	_base_color = base_color
	_hurt_color = hurt_color
	if _visual is AnimatedSprite2D:
		var anim_sprite := _visual as AnimatedSprite2D
		anim_sprite.animation_looped.connect(_on_animated_sprite_looped)
		var frames := anim_sprite.sprite_frames
		if frames != null:
			if _has_playable_anim(frames, &"idle"):
				anim_sprite.play(&"idle")
			elif _has_playable_anim(frames, &"idle_down"):
				anim_sprite.play(&"idle_down")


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
		if _hurt_timer == 0.0 and not _is_dead and is_instance_valid(_visual):
			_visual.modulate = _base_color
	if not is_instance_valid(_visual):
		return
	if _visual is AnimatedSprite2D:
		_update_animated_sprite(delta, _visual as AnimatedSprite2D, velocity, is_winding_up, is_attacking, attack_dir, attack_duration)
	elif _visual is Sprite2D:
		_update_procedural_sprite(delta, _visual as Sprite2D, Vector2.ZERO if _hurt_timer > 0.0 else velocity)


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
		if attack_dir != Vector2.ZERO:
			_facing_dir = attack_dir.normalized()
		if absf(attack_dir.x) > 0.1:
			anim_sprite.flip_h = attack_dir.x < 0.0
		var forward_angle: float = PI if anim_sprite.flip_h else 0.0
		var rel_angle: float = wrapf(attack_dir.angle() - forward_angle, -PI, PI)
		var target_tilt: float = clampf(rel_angle * 0.45, -0.45, 0.45)
		anim_sprite.rotation = lerpf(anim_sprite.rotation, target_tilt, minf(1.0, delta * 20.0))
	else:
		if velocity.length() > 4.0:
			_facing_dir = velocity.normalized()
		if not _uses_directional_anims(frames) and absf(velocity.x) > 1.0:
			anim_sprite.flip_h = velocity.x < 0.0
		anim_sprite.rotation = lerpf(anim_sprite.rotation, 0.0, minf(1.0, delta * 14.0))

	if _hurt_timer > 0.0:
		anim_sprite.speed_scale = 1.0
		_play_locomotion_anim(anim_sprite, frames, false)
		return

	if is_winding_up:
		if _has_playable_anim(frames, _current_attack_anim):
			anim_sprite.animation = _current_attack_anim
			anim_sprite.pause()
			anim_sprite.frame = 0
		else:
			_play_locomotion_anim(anim_sprite, frames, false)
		return

	if is_attacking:
		if _has_playable_anim(frames, _current_attack_anim):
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
	_play_locomotion_anim(anim_sprite, frames, velocity.length() > 4.0)


func _play_locomotion_anim(anim_sprite: AnimatedSprite2D, frames: SpriteFrames, is_moving: bool) -> void:
	if _uses_directional_anims(frames):
		var target_anim := _resolve_directional_anim(anim_sprite, frames, is_moving)
		if target_anim != &"" and (anim_sprite.animation != target_anim or not anim_sprite.is_playing()):
			anim_sprite.play(target_anim)
		return

	var move_anim: StringName = &"walk" if is_moving and _has_playable_anim(frames, &"walk") else &"idle"
	if _has_playable_anim(frames, move_anim):
		if anim_sprite.animation != move_anim or not anim_sprite.is_playing():
			anim_sprite.play(move_anim)


func _resolve_directional_anim(anim_sprite: AnimatedSprite2D, frames: SpriteFrames, is_moving: bool) -> StringName:
	if absf(_facing_dir.x) >= absf(_facing_dir.y):
		if _has_playable_anim(frames, &"idle_right") or _has_playable_anim(frames, &"walk_right"):
			anim_sprite.flip_h = _facing_dir.x < 0.0
			if is_moving and _has_playable_anim(frames, &"walk_right"):
				return &"walk_right"
			if _has_playable_anim(frames, &"idle_right"):
				return &"idle_right"
		if _has_playable_anim(frames, &"idle_left") or _has_playable_anim(frames, &"walk_left"):
			anim_sprite.flip_h = _facing_dir.x > 0.0
			if is_moving and _has_playable_anim(frames, &"walk_left"):
				return &"walk_left"
			if _has_playable_anim(frames, &"idle_left"):
				return &"idle_left"
	else:
		anim_sprite.flip_h = false
		if _facing_dir.y < 0.0:
			if is_moving and _has_playable_anim(frames, &"walk_up"):
				return &"walk_up"
			if _has_playable_anim(frames, &"idle_up"):
				return &"idle_up"
		else:
			if is_moving and _has_playable_anim(frames, &"walk_down"):
				return &"walk_down"
			if _has_playable_anim(frames, &"idle_down"):
				return &"idle_down"

	if _has_playable_anim(frames, &"idle_down"):
		anim_sprite.flip_h = false
		return &"idle_down"
	return &""


func _uses_directional_anims(frames: SpriteFrames) -> bool:
	if _has_playable_anim(frames, &"idle"):
		return false
	return (
		_has_playable_anim(frames, &"idle_down")
		or _has_playable_anim(frames, &"idle_right")
		or _has_playable_anim(frames, &"idle_up")
		or _has_playable_anim(frames, &"idle_left")
	)


func _has_playable_anim(frames: SpriteFrames, anim_name: StringName) -> bool:
	return frames.has_animation(anim_name) and frames.get_frame_count(anim_name) > 0


func _on_animated_sprite_looped() -> void:
	if _is_dead and is_instance_valid(_owner):
		_owner.queue_free()
