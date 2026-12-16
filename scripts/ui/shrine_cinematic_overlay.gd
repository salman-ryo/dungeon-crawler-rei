extends Control
class_name ShrineCinematicOverlay
## Full-screen spotlight blessing cinematic for the Cat God Statue.
## Darkens the screen, illuminates the glowing statue in the center, plays the
## mystic meow SFX, restores full HP/MP, and displays recovery text.

@export var chars_per_second: float = 42.0

@onready var backdrop: ColorRect = $Backdrop
@onready var title_label: Label = $VBox/TitleLabel
@onready var subtitle_label: Label = $VBox/SubtitleLabel
@onready var glow_aura: TextureRect = $VBox/SpriteBox/GlowAura
@onready var center_sprite: TextureRect = $VBox/SpriteBox/CenterSprite
@onready var recovery_text: RichTextLabel = $VBox/MessagePanel/Margin/VBox/RecoveryText
@onready var continue_hint: Label = $VBox/MessagePanel/Margin/VBox/ContinueHint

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


func _ready() -> void:
	add_to_group(&"shrine_cinematic_overlay")
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func bind_player(player: Node) -> void:
	_player = player


func is_open() -> bool:
	return _is_open


func play_blessing(
	statue_texture: Texture2D,
	title: String,
	subtitle: String,
	message: String
) -> void:
	if _is_open:
		return

	_is_open = true
	_is_closing = false
	_just_opened_frame = true
	_pulse_time = 0.0
	visible = true

	if is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(false)

	_previous_music_id = AudioManager.get_current_music_id()
	if _previous_music_id != &"":
		AudioManager.stop_music()

	if is_instance_valid(center_sprite):
		center_sprite.texture = statue_texture
		center_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
		center_sprite.scale = Vector2(0.75, 0.75)
		center_sprite.pivot_offset = center_sprite.size * 0.5
	if is_instance_valid(glow_aura):
		glow_aura.modulate = Color(1.0, 0.9, 0.5, 0.0)
		glow_aura.scale = Vector2(0.6, 0.6)
		glow_aura.pivot_offset = glow_aura.size * 0.5
	if is_instance_valid(title_label):
		title_label.text = title
		title_label.visible = not title.is_empty()
		title_label.modulate.a = 0.0
	if is_instance_valid(subtitle_label):
		subtitle_label.text = subtitle
		subtitle_label.visible = not subtitle.is_empty()
		subtitle_label.modulate.a = 0.0

	if is_instance_valid(recovery_text):
		recovery_text.text = message
		recovery_text.visible_characters = 0
		_total_chars = recovery_text.get_total_character_count()
		_revealed_chars = 0.0
		_last_visible_int = 0
		_is_typing = _total_chars > 0
	if is_instance_valid(continue_hint):
		continue_hint.visible = not _is_typing

	if is_instance_valid(_cinematic_tween):
		_cinematic_tween.kill()

	modulate.a = 0.0
	if is_instance_valid(backdrop) and backdrop.material is ShaderMaterial:
		var mat: ShaderMaterial = backdrop.material as ShaderMaterial
		mat.set_shader_parameter("spotlight_radius", 0.02)
		mat.set_shader_parameter("spotlight_intensity", 0.0)

	_cinematic_tween = create_tween()
	_cinematic_tween.set_parallel(true)
	_cinematic_tween.tween_property(self, "modulate:a", 1.0, 0.3)

	if is_instance_valid(backdrop) and backdrop.material is ShaderMaterial:
		var mat_id: int = backdrop.material.get_instance_id()
		_cinematic_tween.tween_method(func(v: float) -> void:
			var m: Object = instance_from_id(mat_id)
			if is_instance_valid(m):
				(m as ShaderMaterial).set_shader_parameter("spotlight_radius", v), 0.02, 0.28, 0.65).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_cinematic_tween.tween_method(func(v: float) -> void:
			var m: Object = instance_from_id(mat_id)
			if is_instance_valid(m):
				(m as ShaderMaterial).set_shader_parameter("spotlight_intensity", v), 0.0, 1.05, 0.6).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if is_instance_valid(center_sprite):
		_cinematic_tween.tween_property(center_sprite, "modulate", Color(1.28, 1.22, 1.04, 1.0), 0.5).set_delay(0.15)
		_cinematic_tween.tween_property(center_sprite, "scale", Vector2.ONE, 0.55).set_delay(0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(glow_aura):
		_cinematic_tween.tween_property(glow_aura, "modulate", Color(1.0, 0.9, 0.5, 0.65), 0.55).set_delay(0.15)
		_cinematic_tween.tween_property(glow_aura, "scale", Vector2.ONE, 0.65).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_instance_valid(title_label):
		_cinematic_tween.tween_property(title_label, "modulate:a", 1.0, 0.35).set_delay(0.25)
	if is_instance_valid(subtitle_label):
		_cinematic_tween.tween_property(subtitle_label, "modulate:a", 1.0, 0.35).set_delay(0.32)

	var self_id: int = get_instance_id()
	_cinematic_tween.tween_callback(func() -> void:
		var inst: Object = instance_from_id(self_id)
		if is_instance_valid(inst):
			(inst as ShrineCinematicOverlay)._trigger_blessing_effects()).set_delay(0.22)


func _trigger_blessing_effects() -> void:
	if not _is_open or _is_closing:
		return
	AudioManager.play_sfx(&"cat_god_meow")
	if is_instance_valid(_player):
		if _player.has_method("restore_hp") and _player.has_method("get_max_hp"):
			_player.restore_hp(_player.get_max_hp())
		if _player.has_method("restore_mp") and _player.has_method("get_max_mp"):
			_player.restore_mp(_player.get_max_mp())


func _process(delta: float) -> void:
	if not _is_open:
		return
	if _just_opened_frame:
		_just_opened_frame = false

	_pulse_time += delta
	if not _is_closing:
		var glow_wave: float = 0.5 + 0.5 * sin(_pulse_time * 3.2)
		if is_instance_valid(glow_aura) and glow_aura.modulate.a > 0.05:
			glow_aura.modulate.a = 0.45 + 0.3 * glow_wave
			var aura_scale: float = 0.96 + 0.08 * glow_wave
			glow_aura.scale = Vector2(aura_scale, aura_scale)
		if is_instance_valid(center_sprite) and center_sprite.modulate.a > 0.9:
			var boost: float = 1.18 + 0.18 * glow_wave
			center_sprite.modulate = Color(boost * 1.05, boost, boost * 0.88, 1.0)

	if _is_typing and is_instance_valid(recovery_text):
		_revealed_chars += chars_per_second * delta
		var next_int: int = mini(int(_revealed_chars), _total_chars)
		if next_int > _last_visible_int:
			_last_visible_int = next_int
			recovery_text.visible_characters = _last_visible_int
		if _last_visible_int >= _total_chars:
			_finish_typing()
	elif is_instance_valid(continue_hint) and continue_hint.visible:
		continue_hint.modulate.a = 0.55 + 0.45 * sin(_pulse_time * 5.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or _just_opened_frame or _is_closing:
		return

	var advance: bool = event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")
	if not advance and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		advance = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if not advance:
		return

	get_viewport().set_input_as_handled()
	if _is_typing:
		_finish_typing()
		return
	_close_cinematic()


func _finish_typing() -> void:
	_is_typing = false
	if is_instance_valid(recovery_text):
		recovery_text.visible_characters = -1
	_last_visible_int = _total_chars
	if is_instance_valid(continue_hint):
		continue_hint.visible = true


func _close_cinematic() -> void:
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
			(inst as ShrineCinematicOverlay)._finalize_close())


func _finalize_close() -> void:
	_is_open = false
	_is_closing = false
	_is_typing = false
	visible = false
	modulate.a = 1.0
	if _previous_music_id != &"":
		AudioManager.play_music(_previous_music_id)
		_previous_music_id = &""
	if is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(true)
