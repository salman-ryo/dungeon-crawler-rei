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
var _base_sprite_pos: Vector2 = Vector2.ZERO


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
	if is_instance_valid(_visual):
		_base_sprite_pos = _visual.position
	if _visual is AnimatedSprite2D:
		var anim_sprite := _visual as AnimatedSprite2D
		anim_sprite.animation_looped.connect(_on_animated_sprite_finished_or_looped)
		anim_sprite.animation_finished.connect(_on_animated_sprite_finished_or_looped)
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
	var frames := anim_sprite.sprite_frames
	if frames == null:
		return false

	var death_anim: StringName = &""
	if _has_playable_anim(frames, &"death"):
		death_anim = &"death"
	elif _has_directional_action(frames, "death"):
		death_anim = _resolve_directional_action(anim_sprite, frames, "death")

	if death_anim == &"":
		return false

	anim_sprite.rotation = 0.0
	anim_sprite.speed_scale = 1.0
	anim_sprite.frame = 0
	anim_sprite.play(death_anim)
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
		sprite.position = _base_sprite_pos + Vector2(0.0, hop_y)
		sprite.rotation = wobble
		sprite.scale = Vector2(1.0 + squash, 1.0 - squash)
	else:
		_anim_time = 0.0
		var settle_weight: float = minf(1.0, delta * 14.0)
		sprite.position = sprite.position.lerp(_base_sprite_pos, settle_weight)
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

	var has_dir_attack: bool = _has_directional_action(frames, "attack")

	if is_winding_up or is_attacking:
		if attack_dir != Vector2.ZERO:
			_facing_dir = attack_dir.normalized()
		if has_dir_attack:
			anim_sprite.rotation = lerpf(anim_sprite.rotation, 0.0, minf(1.0, delta * 20.0))
		else:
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
		if _has_directional_action(frames, "hurt"):
			var hurt_anim := _resolve_directional_action(anim_sprite, frames, "hurt")
			if hurt_anim != &"" and (anim_sprite.animation != hurt_anim or not anim_sprite.is_playing()):
				anim_sprite.play(hurt_anim)
		else:
			_play_locomotion_anim(anim_sprite, frames, false)
		return

	var attack_anim: StringName = _resolve_directional_action(anim_sprite, frames, "attack") if has_dir_attack else _current_attack_anim

	if is_winding_up:
		if _has_playable_anim(frames, attack_anim):
			anim_sprite.animation = attack_anim
			anim_sprite.pause()
			anim_sprite.frame = 0
		else:
			_play_locomotion_anim(anim_sprite, frames, false)
		return

	if is_attacking:
		if _has_playable_anim(frames, attack_anim):
			var frame_count: int = frames.get_frame_count(attack_anim)
			var fps: float = frames.get_animation_speed(attack_anim)
			if frame_count > 0 and fps > 0.0 and attack_duration > 0.0:
				anim_sprite.speed_scale = float(frame_count) / (fps * attack_duration)
			else:
				anim_sprite.speed_scale = 1.0
			if anim_sprite.animation != attack_anim or not anim_sprite.is_playing():
				anim_sprite.frame = 0
				anim_sprite.play(attack_anim)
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
	var action: String = "walk" if is_moving else "idle"
	var resolved := _resolve_directional_action(anim_sprite, frames, action)
	if resolved != &"":
		return resolved
	if is_moving:
		return _resolve_directional_action(anim_sprite, frames, "idle")
	return &""


func _resolve_directional_action(anim_sprite: AnimatedSprite2D, frames: SpriteFrames, action: String) -> StringName:
	if absf(_facing_dir.x) >= absf(_facing_dir.y):
		var want_left: bool = _facing_dir.x < 0.0
		var primary := StringName("%s_%s" % [action, "left" if want_left else "right"])
		var opposite := StringName("%s_%s" % [action, "right" if want_left else "left"])
		if _has_playable_anim(frames, primary):
			anim_sprite.flip_h = false
			return primary
		if _has_playable_anim(frames, opposite):
			anim_sprite.flip_h = true
			return opposite
	else:
		anim_sprite.flip_h = false
		var vertical := StringName("%s_%s" % [action, "up" if _facing_dir.y < 0.0 else "down"])
		if _has_playable_anim(frames, vertical):
			return vertical

	var fallback_down := StringName("%s_down" % action)
	if _has_playable_anim(frames, fallback_down):
		anim_sprite.flip_h = false
		return fallback_down
	return &""


func _has_directional_action(frames: SpriteFrames, action: String) -> bool:
	return (
		_has_playable_anim(frames, StringName("%s_down" % action))
		or _has_playable_anim(frames, StringName("%s_left" % action))
		or _has_playable_anim(frames, StringName("%s_right" % action))
		or _has_playable_anim(frames, StringName("%s_up" % action))
	)


func _uses_directional_anims(frames: SpriteFrames) -> bool:
	if _has_playable_anim(frames, &"idle"):
		return false
	return _has_directional_action(frames, "idle")


func _has_playable_anim(frames: SpriteFrames, anim_name: StringName) -> bool:
	return frames.has_animation(anim_name) and frames.get_frame_count(anim_name) > 0


func _on_animated_sprite_finished_or_looped() -> void:
	if _is_dead and is_instance_valid(_owner):
		_owner.queue_free()
