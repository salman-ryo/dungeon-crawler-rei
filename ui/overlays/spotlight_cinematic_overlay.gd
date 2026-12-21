extends Control
class_name SpotlightCinematicOverlay
## Shared base class for full-screen spotlight cinematic overlays (NPC intros,
## Cat God Statue blessing, etc.). Handles opaque backdrop spotlight tweening,
## centered sprite pop-in, title/subtitle fade, typewriter text reveal,
## continue-hint pulsing, and player input locking.

@export var chars_per_second: float = 42.0

var _player: Node = null
var _is_open: bool = false
var _is_closing: bool = false
var _is_typing: bool = false
var _just_opened_frame: bool = false
var _total_chars: int = 0
var _revealed_chars: float = 0.0
var _last_visible_int: int = 0
var _pulse_time: float = 0.0
var _previous_music_id: StringName = &""
var _cinematic_tween: Tween = null


func bind_player(player: Node) -> void:
	_player = player


func is_open() -> bool:
	return _is_open


func _begin_presentation(
	backdrop: ColorRect,
	center_sprite: TextureRect,
	sprite_tex: Texture2D,
	title_label: Label,
	title: String,
	subtitle_label: Label,
	subtitle: String,
	target_radius: float = 0.26,
	target_intensity: float = 0.95,
	sprite_target_color: Color = Color.WHITE
) -> Tween:
	_is_open = true
	_is_closing = false
	_just_opened_frame = true
	_pulse_time = 0.0
	visible = true

	if is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(false)

	if is_instance_valid(center_sprite):
		center_sprite.texture = sprite_tex
		center_sprite.modulate = Color(sprite_target_color.r, sprite_target_color.g, sprite_target_color.b, 0.0)
		center_sprite.scale = Vector2(0.75, 0.75)
		center_sprite.pivot_offset = center_sprite.size * 0.5
	if is_instance_valid(title_label):
		title_label.text = title
		title_label.visible = not title.is_empty()
		title_label.modulate.a = 0.0
	if is_instance_valid(subtitle_label):
		subtitle_label.text = subtitle
		subtitle_label.visible = not subtitle.is_empty()
		subtitle_label.modulate.a = 0.0

	if is_instance_valid(_cinematic_tween):
		_cinematic_tween.kill()

	modulate.a = 0.0
	if is_instance_valid(backdrop) and backdrop.material is ShaderMaterial:
		var mat: ShaderMaterial = backdrop.material as ShaderMaterial
		mat.set_shader_parameter("spotlight_radius", 0.02)
		mat.set_shader_parameter("spotlight_intensity", 0.0)

	_cinematic_tween = create_tween()
	_cinematic_tween.set_parallel(true)
	_cinematic_tween.tween_property(self, "modulate:a", 1.0, 0.26)

	if is_instance_valid(backdrop) and backdrop.material is ShaderMaterial:
		var mat_id: int = backdrop.material.get_instance_id()
		_cinematic_tween.tween_method(func(v: float) -> void:
			var m: Object = instance_from_id(mat_id)
			if is_instance_valid(m):
				(m as ShaderMaterial).set_shader_parameter("spotlight_radius", v), 0.02, target_radius, 0.65).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_cinematic_tween.tween_method(func(v: float) -> void:
			var m: Object = instance_from_id(mat_id)
			if is_instance_valid(m):
				(m as ShaderMaterial).set_shader_parameter("spotlight_intensity", v), 0.0, target_intensity, 0.58).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if is_instance_valid(center_sprite):
		_cinematic_tween.tween_property(center_sprite, "modulate", sprite_target_color, 0.48).set_delay(0.12)
		_cinematic_tween.tween_property(center_sprite, "scale", Vector2.ONE, 0.55).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(title_label):
		_cinematic_tween.tween_property(title_label, "modulate:a", 1.0, 0.35).set_delay(0.24)
	if is_instance_valid(subtitle_label):
		_cinematic_tween.tween_property(subtitle_label, "modulate:a", 1.0, 0.35).set_delay(0.32)

	return _cinematic_tween


func _start_typewriter(label: RichTextLabel, continue_hint: Control, text: String) -> void:
	if not is_instance_valid(label):
		_is_typing = false
		_total_chars = 0
		_last_visible_int = 0
		return
	label.text = text
	label.visible_characters = 0
	_total_chars = label.get_total_character_count()
	_revealed_chars = 0.0
	_last_visible_int = 0
	_is_typing = _total_chars > 0
	if is_instance_valid(continue_hint):
		continue_hint.visible = true
		continue_hint.modulate.a = 0.0 if _is_typing else 1.0
	if not _is_typing:
		_finish_typewriter(label, continue_hint)


func _finish_typewriter(label: RichTextLabel, continue_hint: Control) -> void:
	_is_typing = false
	if is_instance_valid(label):
		label.visible_characters = -1
	_last_visible_int = _total_chars
	if is_instance_valid(continue_hint):
		continue_hint.visible = true
		continue_hint.modulate.a = 1.0
	_pulse_time = 0.0


func _tick_spotlight_ui(delta: float, label: RichTextLabel, continue_hint: Control) -> void:
	if _just_opened_frame:
		_just_opened_frame = false
	_pulse_time += delta

	if _is_typing and is_instance_valid(label):
		_revealed_chars += chars_per_second * delta
		var next_int: int = mini(int(_revealed_chars), _total_chars)
		if next_int > _last_visible_int:
			_last_visible_int = next_int
			label.visible_characters = _last_visible_int
			_on_char_revealed(label, _last_visible_int)
		if _last_visible_int >= _total_chars:
			_finish_typewriter(label, continue_hint)
	elif is_instance_valid(continue_hint):
		continue_hint.modulate.a = 0.55 + 0.45 * sin(_pulse_time * 5.0)


func _on_char_revealed(_label: RichTextLabel, _visible_count: int) -> void:
	pass


## Returns true if the player pressed advance after typing was already complete.
func _handle_advance_input(event: InputEvent, label: RichTextLabel, continue_hint: Control) -> bool:
	if not _is_open or _just_opened_frame or _is_closing:
		return false

	if event is InputEventKey and ((event as InputEventKey).keycode == KEY_SPACE or (event as InputEventKey).physical_keycode == KEY_SPACE):
		return false

	var advance: bool = event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")
	if not advance and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		advance = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if not advance:
		return false

	get_viewport().set_input_as_handled()
	if _is_typing:
		_finish_typewriter(label, continue_hint)
		return false
	return true


func _fade_out_and_close(restore_music: bool = true, unlock_player: bool = true) -> void:
	if _is_closing:
		return
	_is_closing = true
	if is_instance_valid(_cinematic_tween):
		_cinematic_tween.kill()
	var self_id: int = get_instance_id()
	_cinematic_tween = create_tween()
	_cinematic_tween.tween_property(self, "modulate:a", 0.0, 0.28)
	_cinematic_tween.tween_callback(func() -> void:
		var inst: Object = instance_from_id(self_id)
		if is_instance_valid(inst):
			(inst as SpotlightCinematicOverlay)._finalize_close(restore_music, unlock_player))


func _finalize_close(restore_music: bool, unlock_player: bool) -> void:
	_is_open = false
	_is_closing = false
	_is_typing = false
	visible = false
	modulate.a = 1.0
	if restore_music and _previous_music_id != &"":
		AudioManager.play_music(_previous_music_id)
		_previous_music_id = &""
	if unlock_player and is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(true)
