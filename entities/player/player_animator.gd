## Drives the player's directional walk, idle, dash, and death animations.

var _sprite: AnimatedSprite2D
var _walk_speed_scale: float = 2.0
var _dash_speed_scale: float = 4.0
var _is_dead: bool = false
var _stop_after_loop: bool = false


func setup(sprite: AnimatedSprite2D, walk_speed_scale: float, dash_speed_scale: float) -> void:
	_sprite = sprite
	_walk_speed_scale = walk_speed_scale
	_dash_speed_scale = dash_speed_scale
	_sprite.speed_scale = _walk_speed_scale
	_sprite.animation_looped.connect(_on_animation_looped)


func update_movement(is_moving: bool, is_dashing: bool, facing_dir: Vector2, dash_dir: Vector2) -> void:
	if _is_dead or not is_instance_valid(_sprite):
		return

	var anim: StringName
	if is_dashing:
		_sprite.speed_scale = _dash_speed_scale
		if absf(dash_dir.x) >= absf(dash_dir.y):
			if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"dash_right"):
				anim = &"dash_right"
				_sprite.flip_h = dash_dir.x < 0.0
			else:
				anim = &"idle_left"
				_sprite.flip_h = dash_dir.x > 0.0
		else:
			_sprite.flip_h = false
			anim = &"idle_up" if dash_dir.y < 0.0 else &"idle_down"

		_stop_after_loop = false
		if _sprite.animation != anim or not _sprite.is_playing():
			_sprite.play(anim)
		return

	_sprite.speed_scale = _walk_speed_scale
	if absf(facing_dir.x) >= absf(facing_dir.y):
		anim = &"idle_left"
		_sprite.flip_h = facing_dir.x > 0.0
	else:
		_sprite.flip_h = false
		anim = &"idle_up" if facing_dir.y < 0.0 else &"idle_down"

	if is_moving:
		if _sprite.animation != anim:
			_sprite.animation = anim
		_stop_after_loop = false
		if not _sprite.is_playing():
			_sprite.play(anim)
	else:
		if _sprite.animation != anim:
			_sprite.animation = anim
			_stop_after_loop = false
			_sprite.pause()
			_sprite.frame = 0
		elif _sprite.is_playing():
			_stop_after_loop = true
		else:
			_sprite.pause()
			_sprite.frame = 0


func force_pose(dir: Vector2) -> void:
	if _is_dead or not is_instance_valid(_sprite):
		return
	var anim: StringName
	if absf(dir.x) >= absf(dir.y):
		anim = &"idle_left"
		_sprite.flip_h = dir.x > 0.0
	else:
		_sprite.flip_h = false
		anim = &"idle_up" if dir.y < 0.0 else &"idle_down"
	_stop_after_loop = false
	_sprite.animation = anim
	_sprite.pause()
	_sprite.frame = 0


func revive() -> void:
	_is_dead = false
	_stop_after_loop = false
	if is_instance_valid(_sprite):
		_sprite.modulate = Color.WHITE
		_sprite.speed_scale = _walk_speed_scale


func play_death() -> void:
	_is_dead = true
	_stop_after_loop = false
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
