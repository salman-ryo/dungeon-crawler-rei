extends Control
class_name NPCIntroOverlay
## Full-screen Final Fantasy-style character intro overlay with centered NPC sprite,
## title/subtitle, typewriter monologue with speech blips, and skip-on-interact.

const NPCIntroDataScript = preload("res://scripts/npc/npc_intro_data.gd")

@export var chars_per_second: float = 40.0
@export var talk_sfx_interval: float = 0.068

@onready var backdrop: ColorRect = $Backdrop
@onready var center_sprite: TextureRect = $VBox/SpriteBox/CenterSprite
@onready var title_label: Label = $VBox/TitleLabel
@onready var subtitle_label: Label = $VBox/SubtitleLabel
@onready var monologue_text: RichTextLabel = $VBox/MonologuePanel/Margin/VBox/MonologueText
@onready var continue_hint: Label = $VBox/MonologuePanel/Margin/VBox/ContinueHint

var _player: Node = null
var _intro_data: NPCIntroDataScript = null
var _line_index: int = 0
var _is_open: bool = false
var _is_typing: bool = false
var _total_chars: int = 0
var _revealed_chars: float = 0.0
var _last_visible_int: int = 0
var _sfx_cooldown: float = 0.0
var _talk_sfx_id: StringName = &"npc_talk"
var _previous_music_id: StringName = &""
var _on_complete: Callable = Callable()
var _just_opened_frame: bool = false
var _pulse_time: float = 0.0
var _intro_tween: Tween = null


func _ready() -> void:
	add_to_group(&"npc_intro_overlay")
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func bind_player(player: Node) -> void:
	_player = player


func is_open() -> bool:
	return _is_open


func start_intro(
	intro_data: NPCIntroDataScript,
	fallback_sprite: Texture2D,
	fallback_talk_bgm: StringName,
	fallback_talk_sfx: StringName,
	on_complete: Callable
) -> void:
	if intro_data == null or not intro_data.enabled:
		if on_complete.is_valid():
			on_complete.call(AudioManager.get_current_music_id())
		return

	_intro_data = intro_data
	_on_complete = on_complete
	_line_index = 0
	_is_open = true
	_just_opened_frame = true
	visible = true

	if is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(false)

	_previous_music_id = AudioManager.get_current_music_id()
	var bgm_id: StringName = intro_data.intro_bgm_id
	if bgm_id == &"":
		bgm_id = fallback_talk_bgm
	if bgm_id == &"":
		bgm_id = &"npc_intro_default"
	if bgm_id != _previous_music_id:
		AudioManager.play_music(bgm_id)

	_talk_sfx_id = intro_data.talk_sfx_id
	if _talk_sfx_id == &"":
		_talk_sfx_id = fallback_talk_sfx
	if _talk_sfx_id == &"":
		_talk_sfx_id = &"npc_talk"

	var tex: Texture2D = intro_data.center_sprite if intro_data.center_sprite != null else fallback_sprite
	center_sprite.texture = tex
	title_label.text = intro_data.title
	title_label.visible = not intro_data.title.is_empty()
	subtitle_label.text = intro_data.subtitle
	subtitle_label.visible = not intro_data.subtitle.is_empty()

	if is_instance_valid(_intro_tween):
		_intro_tween.kill()
	modulate.a = 0.0
	center_sprite.modulate.a = 0.0
	center_sprite.scale = Vector2(0.72, 0.72)
	title_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0
	if is_instance_valid(backdrop) and backdrop.material is ShaderMaterial:
		var mat: ShaderMaterial = backdrop.material as ShaderMaterial
		mat.set_shader_parameter("spotlight_radius", 0.02)
		mat.set_shader_parameter("spotlight_intensity", 0.0)
	_intro_tween = create_tween()
	_intro_tween.set_parallel(true)
	_intro_tween.tween_property(self, "modulate:a", 1.0, 0.22)
	if is_instance_valid(backdrop) and backdrop.material is ShaderMaterial:
		var mat_id: int = backdrop.material.get_instance_id()
		_intro_tween.tween_method(func(v: float) -> void:
			var m: Object = instance_from_id(mat_id)
			if is_instance_valid(m):
				(m as ShaderMaterial).set_shader_parameter("spotlight_radius", v), 0.02, 0.25, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_intro_tween.tween_method(func(v: float) -> void:
			var m: Object = instance_from_id(mat_id)
			if is_instance_valid(m):
				(m as ShaderMaterial).set_shader_parameter("spotlight_intensity", v), 0.0, 0.92, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	center_sprite.pivot_offset = center_sprite.size * 0.5
	_intro_tween.tween_property(center_sprite, "modulate:a", 1.0, 0.45).set_delay(0.12)
	_intro_tween.tween_property(center_sprite, "scale", Vector2.ONE, 0.55).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(title_label, "modulate:a", 1.0, 0.35).set_delay(0.25)
	_intro_tween.tween_property(subtitle_label, "modulate:a", 1.0, 0.35).set_delay(0.35)

	if intro_data.monologue_lines.is_empty():
		_finish_intro()
		return

	_show_line(0)


func _process(delta: float) -> void:
	if not _is_open:
		return
	if _just_opened_frame:
		_just_opened_frame = false

	if _sfx_cooldown > 0.0:
		_sfx_cooldown = maxf(0.0, _sfx_cooldown - delta)

	if _is_typing:
		_revealed_chars += chars_per_second * delta
		var next_int: int = mini(int(_revealed_chars), _total_chars)
		if next_int > _last_visible_int:
			_last_visible_int = next_int
			monologue_text.visible_characters = _last_visible_int
			_maybe_play_talk_sfx()
		if _last_visible_int >= _total_chars:
			_finish_typing()
	elif continue_hint.visible:
		_pulse_time += delta * 5.0
		continue_hint.modulate.a = 0.55 + 0.45 * sin(_pulse_time)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or _just_opened_frame:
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

	_line_index += 1
	if _intro_data != null and _line_index < _intro_data.monologue_lines.size():
		_show_line(_line_index)
	else:
		_finish_intro()


func _show_line(index: int) -> void:
	monologue_text.text = _intro_data.monologue_lines[index]
	monologue_text.visible_characters = 0
	_total_chars = monologue_text.get_total_character_count()
	_revealed_chars = 0.0
	_last_visible_int = 0
	_sfx_cooldown = 0.0
	_is_typing = _total_chars > 0
	continue_hint.visible = false
	if not _is_typing:
		_finish_typing()


func _finish_typing() -> void:
	_is_typing = false
	monologue_text.visible_characters = -1
	_last_visible_int = _total_chars
	continue_hint.visible = true
	_pulse_time = 0.0


func _maybe_play_talk_sfx() -> void:
	if _talk_sfx_id == &"" or _sfx_cooldown > 0.0:
		return
	var plain: String = monologue_text.get_parsed_text()
	var idx: int = _last_visible_int - 1
	if idx >= 0 and idx < plain.length():
		var ch: String = plain[idx]
		if ch == " " or ch == "\n" or ch == "\t":
			return
	AudioManager.play_sfx(_talk_sfx_id)
	_sfx_cooldown = talk_sfx_interval


func _finish_intro() -> void:
	if _intro_data != null and _intro_data.seen_flag != &"":
		StoryFlags.set_flag(_intro_data.seen_flag, true)
	var prev_music: StringName = _previous_music_id
	var cb: Callable = _on_complete
	_intro_data = null
	_on_complete = Callable()
	_is_open = false
	_is_typing = false
	visible = false
	if cb.is_valid():
		cb.call(prev_music)
	elif is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(true)
