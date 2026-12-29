## Drives the player's directional idle, walk, jump/fall, dash, attack, and death animations.

var _sprite: AnimatedSprite2D
var _walk_speed_scale: float = 2.0
var _dash_speed_scale: float = 4.0
var _base_scale: Vector2 = Vector2.ONE
var _is_dead: bool = false
var _stop_after_loop: bool = false
var _land_squash_timer: float = 0.0
var _jump_stretch_timer: float = 0.0

const JUMP_STRETCH_DURATION: float = 0.14
const LAND_SQUASH_DURATION: float = 0.095
const JUMP_RISE_VEL_THRESHOLD: float = 28.0


func setup(sprite: AnimatedSprite2D, walk_speed_scale: float, dash_speed_scale: float) -> void:
	_sprite = sprite
	_walk_speed_scale = walk_speed_scale
	_dash_speed_scale = dash_speed_scale
	_base_scale = sprite.scale if is_instance_valid(sprite) else Vector2.ONE
	_sprite.speed_scale = _walk_speed_scale
	_sprite.animation_looped.connect(_on_animation_looped)


func notify_jump() -> void:
	_jump_stretch_timer = JUMP_STRETCH_DURATION
	_land_squash_timer = 0.0


func notify_landed() -> void:
	_jump_stretch_timer = 0.0
	_land_squash_timer = LAND_SQUASH_DURATION


func update_movement(
	is_moving: bool,
	is_dashing: bool,
	facing_dir: Vector2,
	dash_dir: Vector2,
	attack_state: int = 0,
	attack_dir: Vector2 = Vector2.ZERO,
	attack_phase: int = 0,
	attack_phase_progress: float = 0.0,
	is_airborne: bool = false,
	z_velocity: float = 0.0,
	delta: float = 0.016
) -> void:
	if _is_dead or not is_instance_valid(_sprite):
		return

	if _jump_stretch_timer > 0.0:
		_jump_stretch_timer = maxf(0.0, _jump_stretch_timer - delta)
	if _land_squash_timer > 0.0:
		_land_squash_timer = maxf(0.0, _land_squash_timer - delta)

	var anim: StringName
	var frames := _sprite.sprite_frames

	if is_dashing:
		_jump_stretch_timer = 0.0
		_land_squash_timer = 0.0
		_reset_non_attack_transform()
		_sprite.speed_scale = _dash_speed_scale
		var d_dir: Dictionary = _resolve_dir(dash_dir if dash_dir != Vector2.ZERO else facing_dir)
		var cardinal: StringName = d_dir["cardinal"]
		_sprite.flip_h = bool(d_dir["flip_h"])
		if cardinal == &"right":
			if frames != null and frames.has_animation(&"dash_right"):
				anim = &"dash_right"
			elif frames != null and frames.has_animation(&"walk_right"):
				anim = &"walk_right"
			else:
				anim = &"idle_right"
		else:
			var walk_anim := StringName("walk_" + String(cardinal))
			var idle_anim := StringName("idle_" + String(cardinal))
			anim = walk_anim if (frames != null and frames.has_animation(walk_anim)) else idle_anim

		_stop_after_loop = false
		if _sprite.animation != anim or not _sprite.is_playing():
			_sprite.play(anim)
		return

	if attack_state > 0 and frames != null:
		_jump_stretch_timer = 0.0
		_land_squash_timer = 0.0
		var dir: Vector2 = attack_dir if attack_dir != Vector2.ZERO else facing_dir
		var a_dir: Dictionary = _resolve_dir(dir)
		var cardinal: StringName = a_dir["cardinal"]
		_sprite.flip_h = bool(a_dir["flip_h"])
		anim = StringName("attack_" + String(cardinal))
		if frames.has_animation(anim):
			var count: int = frames.get_frame_count(anim)
			var target_frame: int = _resolve_attack_frame(attack_phase, attack_phase_progress, count)
			_sprite.speed_scale = 1.0
			_stop_after_loop = false
			if _sprite.animation != anim:
				_sprite.animation = anim
			_sprite.pause()
			_sprite.frame = target_frame
			return

	if is_airborne:
		_land_squash_timer = 0.0
		var f_dir: Dictionary = _resolve_dir(facing_dir)
		var cardinal: StringName = f_dir["cardinal"]
		_sprite.flip_h = bool(f_dir["flip_h"])
		var walk_anim := StringName("walk_" + String(cardinal))
		var idle_anim := StringName("idle_" + String(cardinal))
		if frames != null and frames.has_animation(walk_anim):
			var frame_idx: int = _resolve_airborne_frame(cardinal, z_velocity, frames.get_frame_count(walk_anim))
			_stop_after_loop = false
			if _sprite.animation != walk_anim:
				_sprite.animation = walk_anim
			_sprite.pause()
			_sprite.frame = frame_idx
		else:
			_play_loop_or_hold(idle_anim, 1.0)
		_apply_airborne_transform(z_velocity)
		return

	var g_dir: Dictionary = _resolve_dir(facing_dir)
	var cardinal_g: StringName = g_dir["cardinal"]
	_sprite.flip_h = bool(g_dir["flip_h"])
	anim = StringName(("walk_" if is_moving else "idle_") + String(cardinal_g))
	_play_loop_or_hold(anim, _walk_speed_scale if is_moving else 1.0)
	_apply_grounded_transform()


func _resolve_dir(dir: Vector2) -> Dictionary:
	var d: Vector2 = dir if dir.length_squared() > 0.0001 else Vector2.DOWN
	if absf(d.x) >= absf(d.y):
		return {"cardinal": &"right", "flip_h": d.x < 0.0}
	return {"cardinal": &"up" if d.y < 0.0 else &"down", "flip_h": false}


func _resolve_attack_frame(attack_phase: int, progress: float, frame_count: int) -> int:
	if frame_count <= 1:
		return 0
	var p: float = clampf(progress, 0.0, 1.0)
	var target: int = 0
	match attack_phase:
		1: # STARTUP
			target = 0 if p < 0.50 else 1
		2: # ACTIVE
			target = 2 if p < 0.45 else 3
		3: # RECOVERY
			target = 4
		_:
			target = 0
	return clampi(target, 0, frame_count - 1)


func _resolve_airborne_frame(cardinal: StringName, z_velocity: float, frame_count: int) -> int:
	if frame_count <= 1:
		return 0
	var target: int
	if cardinal == &"right":
		# Side sheet: frame 1 = wide leap stride, frame 2 = compact apex pass, frame 3 = opposite landing stride.
		if z_velocity > JUMP_RISE_VEL_THRESHOLD:
			target = 1
		elif z_velocity < -JUMP_RISE_VEL_THRESHOLD:
			target = 3
		else:
			target = 2
	else:
		# South/North sheets: frame 0 = lifted-foot step, frame 1 = compact pass, frame 2 = opposite foot forward.
		if z_velocity > JUMP_RISE_VEL_THRESHOLD:
			target = 0
		elif z_velocity < -JUMP_RISE_VEL_THRESHOLD:
			target = 2
		else:
			target = 1
	return clampi(target, 0, frame_count - 1)


func _play_loop_or_hold(anim: StringName, speed: float) -> void:
	_sprite.speed_scale = speed
	_stop_after_loop = false
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


func _apply_airborne_transform(z_velocity: float) -> void:
	_sprite.position.x = 0.0
	_sprite.rotation = 0.0
	var target_scale := _base_scale
	if _jump_stretch_timer > 0.0:
		var t: float = _jump_stretch_timer / JUMP_STRETCH_DURATION
		target_scale = _base_scale * Vector2(lerpf(1.0, 0.88, t), lerpf(1.0, 1.14, t))
	elif z_velocity < -45.0:
		var fall_t: float = clampf((-z_velocity - 45.0) / 120.0, 0.0, 1.0)
		target_scale = _base_scale * Vector2(lerpf(1.0, 0.94, fall_t), lerpf(1.0, 1.07, fall_t))
	_sprite.scale = target_scale


func _apply_grounded_transform() -> void:
	_sprite.position.x = 0.0
	_sprite.rotation = 0.0
	if _land_squash_timer > 0.0:
		var t: float = _land_squash_timer / LAND_SQUASH_DURATION
		_sprite.scale = _base_scale * Vector2(lerpf(1.0, 1.14, t), lerpf(1.0, 0.88, t))
	else:
		_sprite.scale = _base_scale


func _reset_non_attack_transform() -> void:
	_sprite.position.x = 0.0
	_sprite.rotation = 0.0
	_sprite.scale = _base_scale


func force_pose(dir: Vector2) -> void:
	if _is_dead or not is_instance_valid(_sprite):
		return
	var d: Dictionary = _resolve_dir(dir)
	var anim := StringName("idle_" + String(d["cardinal"]))
	_sprite.flip_h = bool(d["flip_h"])
	_stop_after_loop = false
	_jump_stretch_timer = 0.0
	_land_squash_timer = 0.0
	_reset_non_attack_transform()
	_sprite.animation = anim
	_sprite.pause()
	_sprite.frame = 0


func revive() -> void:
	_is_dead = false
	_stop_after_loop = false
	_jump_stretch_timer = 0.0
	_land_squash_timer = 0.0
	if is_instance_valid(_sprite):
		_sprite.modulate = Color.WHITE
		_sprite.speed_scale = _walk_speed_scale
		_reset_non_attack_transform()


func play_death() -> void:
	_is_dead = true
	_stop_after_loop = false
	_jump_stretch_timer = 0.0
	_land_squash_timer = 0.0
	if not is_instance_valid(_sprite):
		return

	_sprite.modulate = Color.WHITE
	_sprite.speed_scale = 1.0
	_sprite.flip_h = false
	_reset_non_attack_transform()
	if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"death"):
		_sprite.play(&"death")
	else:
		_sprite.modulate = Color(1.0, 0.35, 0.35, 0.65)


func _on_animation_looped() -> void:
	if not is_instance_valid(_sprite):
		return
	if _is_dead:
		_sprite.pause()
		if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"death"):
			_sprite.frame = maxi(0, _sprite.sprite_frames.get_frame_count(&"death") - 1)
		return
	if _stop_after_loop:
		_stop_after_loop = false
		_sprite.pause()
		_sprite.frame = 0
