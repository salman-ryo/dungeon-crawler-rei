extends Control
class_name DialogueUI
## Final Fantasy-style bottom dialogue panel with portrait, typewriter text,
## talking blip SFX (stopped on skip), branching choices, item gifts, and optional NPC BGM.

const DialogueDataScript = preload("res://scripts/dialogue/dialogue_data.gd")
const DialogueNodeScript = preload("res://scripts/dialogue/dialogue_node.gd")
const DialogueChoiceScript = preload("res://scripts/dialogue/dialogue_choice.gd")
const DialogueGiftScript = preload("res://scripts/dialogue/dialogue_gift.gd")
const ItemDataScript = preload("res://scripts/items/item_data.gd")

signal dialogue_started(dialogue: DialogueDataScript)
signal dialogue_finished(dialogue: DialogueDataScript)
signal choice_selected(action_id: StringName)

@export var chars_per_second: float = 42.0
@export var talk_sfx_interval: float = 0.068

@onready var box_panel: PanelContainer = $DialogueBox
@onready var portrait_rect: TextureRect = $DialogueBox/Margin/Row/PortraitFrame/PortraitRect
@onready var portrait_fallback: Label = $DialogueBox/Margin/Row/PortraitFrame/PortraitFallback
@onready var speaker_label: Label = $DialogueBox/Margin/Row/Content/Header/SpeakerLabel
@onready var gift_toast_label: Label = $DialogueBox/Margin/Row/Content/Header/GiftToastLabel
@onready var body_text: RichTextLabel = $DialogueBox/Margin/Row/Content/BodyText
@onready var choices_box: VBoxContainer = $DialogueBox/Margin/Row/Content/ChoicesBox
@onready var continue_hint: Label = $DialogueBox/Margin/Row/Content/ContinueHint

var _player: Node = null
var _active_dialogue: DialogueDataScript = null
var _current_node: DialogueNodeScript = null
var _is_open: bool = false
var _is_typing: bool = false
var _total_chars: int = 0
var _revealed_chars: float = 0.0
var _last_visible_int: int = 0
var _sfx_cooldown: float = 0.0
var _previous_music_id: StringName = &""
var _overrode_music: bool = false
var _choice_buttons: Array[Button] = []
var _hint_pulse_time: float = 0.0
var _just_opened_frame: bool = false
var _talk_sfx_override: StringName = &""


func _ready() -> void:
	add_to_group(&"dialogue_ui")
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(gift_toast_label):
		gift_toast_label.text = ""
	if is_instance_valid(choices_box):
		choices_box.visible = false
	if is_instance_valid(continue_hint):
		continue_hint.visible = false


func bind_player(player: Node) -> void:
	_player = player


func is_open() -> bool:
	return _is_open


func start_dialogue(
	dialogue: DialogueDataScript,
	talk_sfx_override: StringName = &"",
	talk_bgm_override: StringName = &"",
	previous_music_override: StringName = &"__USE_CURRENT__"
) -> void:
	if dialogue == null:
		return
	var start_node: DialogueNodeScript = dialogue.get_node_by_id(dialogue.start_node_id)
	if start_node == null and not dialogue.nodes.is_empty():
		start_node = dialogue.nodes[0]
	if start_node == null:
		return

	_active_dialogue = dialogue
	_talk_sfx_override = talk_sfx_override
	_is_open = true
	_just_opened_frame = true
	visible = true

	if is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(false)

	_previous_music_id = AudioManager.get_current_music_id() if previous_music_override == &"__USE_CURRENT__" else previous_music_override
	_overrode_music = false
	var target_bgm: StringName = talk_bgm_override
	if target_bgm == &"":
		target_bgm = dialogue.bgm_id
	if target_bgm == &"":
		target_bgm = &"npc_talk_bgm_default"
	if target_bgm != &"__NONE__":
		if target_bgm != AudioManager.get_current_music_id():
			AudioManager.play_music(target_bgm)
		_overrode_music = (target_bgm != _previous_music_id)

	dialogue_started.emit(dialogue)
	_enter_node(start_node)


func show_notice(speaker: String, text: String, portrait: Texture2D = null) -> void:
	var notice := DialogueDataScript.new()
	notice.speaker_name = speaker
	notice.portrait = portrait
	notice.talk_sfx_id = &"npc_talk"
	notice.start_node_id = &"notice"
	var node := DialogueNodeScript.new()
	node.node_id = &"notice"
	node.text = text
	notice.nodes = [node]
	start_dialogue(notice, &"", &"__NONE__")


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
			body_text.visible_characters = _last_visible_int
			_maybe_play_talk_sfx()
		if _last_visible_int >= _total_chars:
			_finish_typing()
	elif is_instance_valid(continue_hint) and continue_hint.visible:
		_hint_pulse_time += delta * 5.0
		continue_hint.modulate.a = 0.55 + 0.45 * sin(_hint_pulse_time)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or _just_opened_frame:
		return

	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_handle_advance_or_select()
		return

	if not _is_typing and not _choice_buttons.is_empty():
		if event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down"):
			get_viewport().set_input_as_handled()
			_move_choice_focus(1)
			return
		if event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"):
			get_viewport().set_input_as_handled()
			_move_choice_focus(-1)
			return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _is_typing or _choice_buttons.is_empty():
				get_viewport().set_input_as_handled()
				_handle_advance_or_select()


func _handle_advance_or_select() -> void:
	if _is_typing:
		_finish_typing()
		return

	if not _choice_buttons.is_empty():
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused is Button and _choice_buttons.has(focused):
			(focused as Button).pressed.emit()
		else:
			_choice_buttons[0].pressed.emit()
		return

	if _current_node != null and _current_node.next_node_id != &"":
		var next_node: DialogueNodeScript = _active_dialogue.get_node_by_id(_current_node.next_node_id)
		if next_node != null:
			_enter_node(next_node)
			return

	_close_dialogue()


func _enter_node(node: DialogueNodeScript) -> void:
	_current_node = node
	_clear_choices()
	gift_toast_label.text = ""

	var speaker: String = node.speaker_override if not node.speaker_override.is_empty() else _active_dialogue.speaker_name
	speaker_label.text = speaker

	var portrait_tex: Texture2D = node.portrait_override if node.portrait_override != null else _active_dialogue.portrait
	if portrait_tex != null:
		portrait_rect.texture = portrait_tex
		portrait_rect.visible = true
		portrait_fallback.visible = false
	else:
		portrait_rect.texture = null
		portrait_rect.visible = false
		portrait_fallback.visible = true
		portrait_fallback.text = speaker.substr(0, 1).to_upper() if not speaker.is_empty() else "?"

	if node.sets_flag != &"":
		StoryFlags.set_flag(node.sets_flag, true)

	if not node.gifts.is_empty():
		_grant_gifts(node.gifts)

	body_text.text = node.text
	body_text.visible_characters = 0
	_total_chars = body_text.get_total_character_count()
	_revealed_chars = 0.0
	_last_visible_int = 0
	_sfx_cooldown = 0.0
	_is_typing = _total_chars > 0
	continue_hint.visible = false

	if not _is_typing:
		_finish_typing()


func _finish_typing() -> void:
	_is_typing = false
	body_text.visible_characters = -1
	_last_visible_int = _total_chars

	if _current_node != null and not _current_node.choices.is_empty():
		continue_hint.visible = false
		_populate_choices(_current_node.choices)
	else:
		continue_hint.visible = true
		_hint_pulse_time = 0.0


func _maybe_play_talk_sfx() -> void:
	if _active_dialogue == null:
		return
	var sfx_id: StringName = _talk_sfx_override
	if sfx_id == &"":
		sfx_id = _active_dialogue.talk_sfx_id if _active_dialogue.talk_sfx_id != &"" else &"npc_talk"
	if _sfx_cooldown > 0.0:
		return
	var plain: String = body_text.get_parsed_text()
	var idx: int = _last_visible_int - 1
	if idx >= 0 and idx < plain.length():
		var ch: String = plain[idx]
		if ch == " " or ch == "\n" or ch == "\t":
			return
	AudioManager.play_sfx(sfx_id)
	_sfx_cooldown = talk_sfx_interval


func _populate_choices(choices: Array[DialogueChoiceScript]) -> void:
	choices_box.visible = true
	var first_enabled: Button = null
	for i in choices.size():
		var choice: DialogueChoiceScript = choices[i]
		if choice == null:
			continue
		var btn := Button.new()
		btn.text = "> " + choice.label
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 9)
		btn.disabled = choice.disabled
		if choice.disabled:
			btn.focus_mode = Control.FOCUS_NONE
			btn.modulate = Color(0.6, 0.6, 0.65, 0.72)
		else:
			if first_enabled == null:
				first_enabled = btn
			btn.pressed.connect(_on_choice_pressed.bind(choice.next_node_id, choice.action_id))
		choices_box.add_child(btn)
		_choice_buttons.append(btn)

	if first_enabled != null:
		first_enabled.grab_focus()


func _clear_choices() -> void:
	for btn in _choice_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	_choice_buttons.clear()
	choices_box.visible = false


func _move_choice_focus(step: int) -> void:
	if _choice_buttons.is_empty():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var current_idx: int = _choice_buttons.find(focused as Button)
	var count: int = _choice_buttons.size()
	if current_idx < 0:
		for btn in _choice_buttons:
			if is_instance_valid(btn) and not btn.disabled:
				btn.grab_focus()
				return
		return
	for offset in range(1, count + 1):
		var next_idx: int = wrapi(current_idx + step * offset, 0, count)
		var candidate: Button = _choice_buttons[next_idx]
		if is_instance_valid(candidate) and not candidate.disabled:
			candidate.grab_focus()
			return


func _on_choice_pressed(next_node_id: StringName, action_id: StringName = &"") -> void:
	if not _is_open or _active_dialogue == null:
		return
	if action_id != &"":
		choice_selected.emit(action_id)
	if next_node_id == &"":
		_close_dialogue()
		return
	var next_node: DialogueNodeScript = _active_dialogue.get_node_by_id(next_node_id)
	if next_node == null:
		_close_dialogue()
		return
	_enter_node(next_node)


func _grant_gifts(gifts: Array[DialogueGiftScript]) -> void:
	if not is_instance_valid(_player):
		return
	var granted_names: Array[String] = []
	for gift in gifts:
		if gift == null or gift.item == null:
			continue
		var item_res: ItemDataScript = gift.item as ItemDataScript
		if item_res == null:
			continue
		var count: int = maxi(1, gift.quantity)
		for i in count:
			if i == 0 and gift.auto_equip and _player.has_method("equip_item"):
				var previous: ItemDataScript = _player.equip_item(item_res)
				if previous != null and is_instance_valid(_player.inventory):
					_player.inventory.add_item(previous)
			elif is_instance_valid(_player.inventory):
				_player.inventory.add_item(item_res)
		var label_text: String = item_res.display_name if not item_res.display_name.is_empty() else "Item"
		if count > 1:
			label_text += " x%d" % count
		granted_names.append(label_text)

	if not granted_names.is_empty():
		gift_toast_label.text = "Received: " + ", ".join(granted_names)


func _close_dialogue() -> void:
	var finished_dialogue: DialogueDataScript = _active_dialogue
	_clear_choices()
	_active_dialogue = null
	_current_node = null
	_is_open = false
	_is_typing = false
	visible = false

	if _overrode_music:
		if _previous_music_id != &"":
			AudioManager.play_music(_previous_music_id)
		else:
			AudioManager.stop_music()
	_overrode_music = false

	var shrine_overlay: Node = get_tree().get_first_node_in_group(&"shrine_cinematic_overlay") if get_tree() != null else null
	var shrine_open: bool = is_instance_valid(shrine_overlay) and shrine_overlay.has_method("is_open") and bool(shrine_overlay.is_open())
	if not shrine_open and is_instance_valid(_player) and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(true)

	dialogue_finished.emit(finished_dialogue)
