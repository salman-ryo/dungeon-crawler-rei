## Drives the player's directional walk, idle, dash, and death animations.

var _sprite: AnimatedSprite2D
var _walk_speed_scale: float = 2.0
var _dash_speed_scale: float = 4.0
var _is_dead: bool = false
var _stop_after_loop: bool = false
var _last_attack_state: int = -1


func setup(sprite: AnimatedSprite2D, walk_speed_scale: float, dash_speed_scale: float) -> void:
	_sprite = sprite
	_walk_speed_scale = walk_speed_scale
	_dash_speed_scale = dash_speed_scale
	_sprite.speed_scale = _walk_speed_scale
	_sprite.animation_looped.connect(_on_animation_looped)


func update_movement(
	is_moving: bool,
	is_dashing: bool,
	facing_dir: Vector2,
	dash_dir: Vector2,
	attack_state: int = 0,
	attack_dir: Vector2 = Vector2.ZERO
) -> void:
	if _is_dead or not is_instance_valid(_sprite):
		return

	var anim: StringName
	if is_dashing:
		_last_attack_state = -1
		_sprite.speed_scale = _dash_speed_scale
		if absf(dash_dir.x) >= absf(dash_dir.y):
			if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"dash_right"):
				anim = &"dash_right"
				_sprite.flip_h = dash_dir.x < 0.0
			elif _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"walk_right"):
				anim = &"walk_right"
				_sprite.flip_h = dash_dir.x < 0.0
			else:
				anim = &"idle_right"
				_sprite.flip_h = dash_dir.x < 0.0
		else:
			_sprite.flip_h = false
			if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"walk_up"):
				anim = &"walk_up" if dash_dir.y < 0.0 else &"walk_down"
			else:
				anim = &"idle_up" if dash_dir.y < 0.0 else &"idle_down"

		_stop_after_loop = false
		if _sprite.animation != anim or not _sprite.is_playing():
			_sprite.play(anim)
		return

	if attack_state > 0 and _sprite.sprite_frames != null:
		var dir: Vector2 = attack_dir if attack_dir != Vector2.ZERO else facing_dir
		if absf(dir.x) >= absf(dir.y):
			anim = &"attack_right"
			_sprite.flip_h = dir.x < 0.0
		else:
			_sprite.flip_h = false
			anim = &"attack_up" if dir.y < 0.0 else &"attack_down"
		if _sprite.sprite_frames.has_animation(anim):
			_sprite.speed_scale = 1.0
			_stop_after_loop = false
			if attack_state != _last_attack_state or _sprite.animation != anim:
				_last_attack_state = attack_state
				_sprite.animation = anim
				_sprite.frame = 0
				_sprite.play(anim)
			return

	_last_attack_state = -1
	_sprite.speed_scale = _walk_speed_scale if is_moving else 1.0
	if absf(facing_dir.x) >= absf(facing_dir.y):
		_sprite.flip_h = facing_dir.x < 0.0
		anim = &"walk_right" if is_moving else &"idle_right"
	else:
		_sprite.flip_h = false
		if is_moving:
			anim = &"walk_up" if facing_dir.y < 0.0 else &"walk_down"
		else:
			anim = &"idle_up" if facing_dir.y < 0.0 else &"idle_down"

	_stop_after_loop = false
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


func force_pose(dir: Vector2) -> void:
	if _is_dead or not is_instance_valid(_sprite):
		return
	var anim: StringName
	if absf(dir.x) >= absf(dir.y):
		anim = &"idle_right"
		_sprite.flip_h = dir.x < 0.0
	else:
		_sprite.flip_h = false
		anim = &"idle_up" if dir.y < 0.0 else &"idle_down"
	_stop_after_loop = false
	_last_attack_state = -1
	_sprite.animation = anim
	_sprite.pause()
	_sprite.frame = 0


func revive() -> void:
	_is_dead = false
	_stop_after_loop = false
	_last_attack_state = -1
	if is_instance_valid(_sprite):
		_sprite.modulate = Color.WHITE
		_sprite.speed_scale = _walk_speed_scale


func play_death() -> void:
	_is_dead = true
	_stop_after_loop = false
	_last_attack_state = -1
	if not is_instance_valid(_sprite):
		return

	_sprite.modulate = Color.WHITE
	_sprite.speed_scale = 1.0
	_sprite.flip_h = false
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
