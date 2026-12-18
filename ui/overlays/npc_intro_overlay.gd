extends "res://ui/overlays/spotlight_cinematic_overlay.gd"
class_name NPCIntroOverlay
## Full-screen Final Fantasy-style character intro overlay with centered NPC sprite,
## title/subtitle, typewriter monologue with speech blips, and skip-on-interact.

const NPCIntroDataScript = preload("res://entities/npc/npc_intro_data.gd")

@export var talk_sfx_interval: float = 0.068

@onready var backdrop: ColorRect = $Backdrop
@onready var center_sprite: TextureRect = $VBox/SpriteBox/CenterSprite
@onready var title_label: Label = $VBox/TitleLabel
@onready var subtitle_label: Label = $VBox/SubtitleLabel
@onready var monologue_text: RichTextLabel = $MonologuePanel/Margin/VBox/MonologueText
@onready var continue_hint: Label = $MonologuePanel/Margin/VBox/ContinueHint

var _intro_data: NPCIntroDataScript = null
var _line_index: int = 0
var _sfx_cooldown: float = 0.0
var _talk_sfx_id: StringName = &"npc_talk"
var _on_complete: Callable = Callable()


func _ready() -> void:
	add_to_group(&"npc_intro_overlay")
	chars_per_second = 40.0
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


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
	_begin_presentation(
		backdrop,
		center_sprite,
		tex,
		title_label,
		intro_data.title,
		subtitle_label,
		intro_data.subtitle,
		0.25,
		0.95,
		Color.WHITE
	)

	if intro_data.monologue_lines.is_empty():
		_finish_intro()
		return

	_show_line(0)


func _process(delta: float) -> void:
	if not _is_open:
		return
	if _sfx_cooldown > 0.0:
		_sfx_cooldown = maxf(0.0, _sfx_cooldown - delta)
	_tick_spotlight_ui(delta, monologue_text, continue_hint)


func _unhandled_input(event: InputEvent) -> void:
	if _is_open and not _just_opened_frame and not _is_closing and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_intro_data = null
		_on_complete = Callable()
		_fade_out_and_close(true, true)
		return

	if not _handle_advance_input(event, monologue_text, continue_hint):
		return

	_line_index += 1
	if _intro_data != null and _line_index < _intro_data.monologue_lines.size():
		_show_line(_line_index)
	else:
		_finish_intro()


func _show_line(index: int) -> void:
	_sfx_cooldown = 0.0
	_start_typewriter(monologue_text, continue_hint, _intro_data.monologue_lines[index])


func _on_char_revealed(label: RichTextLabel, visible_count: int) -> void:
	if _talk_sfx_id == &"" or _sfx_cooldown > 0.0:
		return
	var plain: String = label.get_parsed_text()
	var idx: int = visible_count - 1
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
	_previous_music_id = &""
	_finalize_close(false, false)
	if cb.is_valid():
		cb.call(prev_music)
	elif is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(true)
