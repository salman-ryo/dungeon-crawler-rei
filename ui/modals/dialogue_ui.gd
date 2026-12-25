extends Control
class_name DialogueUI
## Final Fantasy-style bottom dialogue panel with floating nameplate, royal-blue
## gradient window, portrait frame, typewriter text, talking blip SFX (stopped on skip),
## floating choice window with FF cursor, Esc/Cancel support, item gifts, and optional NPC BGM.

const DialogueDataScript = preload("res://entities/npc/dialogue/dialogue_data.gd")
const DialogueNodeScript = preload("res://entities/npc/dialogue/dialogue_node.gd")
const DialogueChoiceScript = preload("res://entities/npc/dialogue/dialogue_choice.gd")
const DialogueGiftScript = preload("res://entities/npc/dialogue/dialogue_gift.gd")
const ItemDataScript = preload("res://items/item_data.gd")

signal dialogue_started(dialogue: DialogueDataScript)
signal dialogue_finished(dialogue: DialogueDataScript)
signal choice_selected(action_id: StringName)

@export var chars_per_second: float = 42.0
@export var talk_sfx_interval: float = 0.068

@onready var box_panel: PanelContainer = $DialogueBox
@onready var portrait_rect: TextureRect = $PortraitFrame/PortraitRect
@onready var portrait_fallback: Label = $PortraitFrame/PortraitFallback
@onready var speaker_badge: PanelContainer = $SpeakerBadge
@onready var speaker_label: Label = $SpeakerBadge/Margin/SpeakerLabel
@onready var gift_toast_badge: PanelContainer = $GiftToastBadge
@onready var gift_toast_label: Label = $GiftToastBadge/Margin/GiftToastLabel
@onready var body_text: RichTextLabel = $DialogueBox/Margin/Content/TextContainer/BodyText
@onready var choice_hint_label: Label = $DialogueBox/Margin/Content/FooterRow/ChoiceHintLabel
@onready var cancel_button: Button = $DialogueBox/Margin/Content/FooterRow/CancelButton
@onready var continue_hint: Label = $DialogueBox/Margin/Content/FooterRow/ContinueHint
@onready var choices_panel: PanelContainer = $ChoicesPanel
@onready var choices_scroll: ScrollContainer = $ChoicesPanel/Margin/ChoicesScroll
@onready var choices_box: VBoxContainer = $ChoicesPanel/Margin/ChoicesScroll/ChoicesBox
@onready var quest_card: PanelContainer = get_node_or_null("QuestCard") as PanelContainer
@onready var quest_card_header: Label = get_node_or_null("QuestCard/Margin/VBox/HeaderLabel") as Label
@onready var quest_card_objectives: Label = get_node_or_null("QuestCard/Margin/VBox/ObjectivesLabel") as Label
@onready var quest_card_rewards: Label = get_node_or_null("QuestCard/Margin/VBox/RewardsLabel") as Label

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
var _choice_labels: Array[String] = []
var _hint_pulse_time: float = 0.0
var _just_opened_frame: bool = false
var _talk_sfx_override: StringName = &""
var _pages: Array[String] = []
var _page_index: int = 0

var _choice_style_normal: StyleBoxFlat
var _choice_style_focus: StyleBoxFlat


func _ready() -> void:
	add_to_group(&"dialogue_ui")
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_choice_styles()
	if is_instance_valid(cancel_button):
		cancel_button.pressed.connect(_close_dialogue)
	if is_instance_valid(gift_toast_label):
		gift_toast_label.text = ""
	if is_instance_valid(gift_toast_badge):
		gift_toast_badge.visible = false
	if is_instance_valid(choices_panel):
		choices_panel.visible = false
	if is_instance_valid(quest_card):
		quest_card.visible = false
	if is_instance_valid(continue_hint):
		continue_hint.visible = false


func _init_choice_styles() -> void:
	_choice_style_normal = StyleBoxFlat.new()
	_choice_style_normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_choice_style_normal.content_margin_left = 4.0
	_choice_style_normal.content_margin_right = 6.0
	_choice_style_normal.content_margin_top = 2.0
	_choice_style_normal.content_margin_bottom = 2.0

	_choice_style_focus = StyleBoxFlat.new()
	_choice_style_focus.bg_color = Color(0.22, 0.36, 0.72, 0.58)
	_choice_style_focus.border_width_left = 2
	_choice_style_focus.border_color = Color(0.98, 0.85, 0.45, 1.0)
	_choice_style_focus.corner_radius_top_left = 2
	_choice_style_focus.corner_radius_top_right = 2
	_choice_style_focus.corner_radius_bottom_right = 2
	_choice_style_focus.corner_radius_bottom_left = 2
	_choice_style_focus.content_margin_left = 4.0
	_choice_style_focus.content_margin_right = 6.0
	_choice_style_focus.content_margin_top = 2.0
	_choice_style_focus.content_margin_bottom = 2.0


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


func transition_dialogue(dialogue: DialogueDataScript) -> void:
	## Switches to a new DialogueData while keeping the dialogue UI open and music/input lock intact.
	if not _is_open or dialogue == null:
		return
	var start_node: DialogueNodeScript = dialogue.get_node_by_id(dialogue.start_node_id)
	if start_node == null and not dialogue.nodes.is_empty():
		start_node = dialogue.nodes[0]
	if start_node == null:
		return
	_active_dialogue = dialogue
	_clear_choices()
	_enter_node(start_node)


func set_quest_card(card_info: Dictionary) -> void:
	if not is_instance_valid(quest_card):
		return
	if card_info.is_empty():
		quest_card.visible = false
		return
	var is_main: bool = bool(card_info.get("is_main", false))
	var is_ready: bool = bool(card_info.get("is_ready", false))
	if is_instance_valid(quest_card_header):
		quest_card_header.text = str(card_info.get("header", "QUEST"))
		var header_col: Color = Color(1.0, 0.92, 0.38, 1.0) if (is_ready or is_main) else Color(0.95, 0.72, 0.34, 1.0)
		quest_card_header.add_theme_color_override("font_color", header_col)

	var obj_lines: Array = card_info.get("objectives", [])
	if is_instance_valid(quest_card_objectives):
		quest_card_objectives.visible = not obj_lines.is_empty()
		quest_card_objectives.text = "\n".join(PackedStringArray(obj_lines))

	var rew_lines: Array = card_info.get("rewards", [])
	if is_instance_valid(quest_card_rewards):
		quest_card_rewards.visible = not rew_lines.is_empty()
		if not rew_lines.is_empty():
			quest_card_rewards.text = "Rewards: " + ", ".join(PackedStringArray(rew_lines))

	quest_card.visible = true


func clear_quest_card() -> void:
	if is_instance_valid(quest_card):
		quest_card.visible = false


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
		var cps: float = _get_effective_chars_per_second()
		if cps <= 0.0:
			_finish_typing()
			return
		_revealed_chars += cps * delta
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

	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_dialogue()
		return

	if event is InputEventKey and ((event as InputEventKey).keycode == KEY_SPACE or (event as InputEventKey).physical_keycode == KEY_SPACE):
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

	if _page_index + 1 < _pages.size():
		_page_index += 1
		_show_current_page()
		return

	if not _choice_buttons.is_empty():
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused is Button and _choice_buttons.has(focused):
			(focused as Button).pressed.emit()
		else:
			for btn in _choice_buttons:
				if is_instance_valid(btn) and not btn.disabled:
					btn.pressed.emit()
					return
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
	gift_toast_badge.visible = false

	var speaker: String = node.speaker_override if not node.speaker_override.is_empty() else _active_dialogue.speaker_name
	speaker_label.text = speaker
	speaker_badge.visible = not speaker.is_empty()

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

	_pages = _paginate_text(node.text, 2)
	_page_index = 0
	_show_current_page()


func _show_current_page() -> void:
	var page_text: String = _pages[_page_index] if _page_index < _pages.size() else ""
	body_text.text = page_text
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

	var has_more_pages: bool = (_page_index + 1 < _pages.size())
	if not has_more_pages and _current_node != null and not _current_node.choices.is_empty():
		continue_hint.visible = false
		_populate_choices(_current_node.choices)
	else:
		continue_hint.visible = true
		_hint_pulse_time = 0.0


func _paginate_text(full_text: String, max_lines: int = 2) -> Array[String]:
	if full_text.is_empty():
		return [""]
	if body_text.size.x <= 1.0:
		body_text.size.x = 447.0
	body_text.text = full_text
	if body_text.get_line_count() <= max_lines:
		return [full_text]

	var tokens: Array[String] = _tokenize_preserving_newlines(full_text)
	var pages: Array[String] = []
	var start: int = 0
	while start < tokens.size():
		if tokens[start] == "\n":
			start += 1
			continue
		var lo: int = 1
		var hi: int = tokens.size() - start
		var best: int = 1
		while lo <= hi:
			var mid: int = (lo + hi) >> 1
			body_text.text = _join_tokens(tokens, start, start + mid)
			if body_text.get_line_count() <= max_lines:
				best = mid
				lo = mid + 1
			else:
				hi = mid - 1
		var page_text: String = _join_tokens(tokens, start, start + best).strip_edges()
		if not page_text.is_empty():
			pages.append(page_text)
		start += best

	if pages.is_empty():
		pages.append(full_text)
	return pages


func _tokenize_preserving_newlines(text: String) -> Array[String]:
	var tokens: Array[String] = []
	var paragraphs: PackedStringArray = text.split("\n")
	for p_idx in paragraphs.size():
		if p_idx > 0:
			tokens.append("\n")
		var words: PackedStringArray = paragraphs[p_idx].split(" ", false)
		for w in words:
			tokens.append(w)
	return tokens


func _join_tokens(tokens: Array[String], from_idx: int, to_idx: int) -> String:
	var result: String = ""
	var need_space: bool = false
	for i in range(from_idx, mini(to_idx, tokens.size())):
		var tok: String = tokens[i]
		if tok == "\n":
			result += "\n"
			need_space = false
		else:
			if need_space:
				result += " "
			result += tok
			need_space = true
	return result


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
	choices_panel.visible = true
	choices_scroll.scroll_vertical = 0
	if is_instance_valid(cancel_button):
		cancel_button.visible = false
	if is_instance_valid(choice_hint_label):
		choice_hint_label.visible = true
	var first_enabled: Button = null
	var valid_count: int = 0

	for i in choices.size():
		var choice: DialogueChoiceScript = choices[i]
		if choice == null:
			continue
		var btn := Button.new()
		var idx: int = _choice_buttons.size()
		btn.text = "   " + choice.label
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 44)
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_color_override("font_shadow_color", Color(0.015, 0.025, 0.09, 0.95))
		btn.add_theme_constant_override("shadow_offset_x", 1)
		btn.add_theme_constant_override("shadow_offset_y", 1)
		btn.add_theme_stylebox_override("normal", _choice_style_normal)
		btn.add_theme_stylebox_override("hover", _choice_style_focus)
		btn.add_theme_stylebox_override("pressed", _choice_style_focus)
		btn.add_theme_stylebox_override("focus", _choice_style_focus)
		btn.add_theme_stylebox_override("disabled", _choice_style_normal)
		btn.disabled = choice.disabled
		if choice.disabled:
			btn.focus_mode = Control.FOCUS_NONE
			btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.68, 0.65))
		else:
			btn.add_theme_color_override("font_color", Color(0.88, 0.91, 0.98, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.58, 1.0))
			btn.add_theme_color_override("font_focus_color", Color(1.0, 0.92, 0.58, 1.0))
			if first_enabled == null:
				first_enabled = btn
			btn.focus_entered.connect(_on_choice_focus_changed.bind(idx, true))
			btn.focus_exited.connect(_on_choice_focus_changed.bind(idx, false))
			btn.mouse_entered.connect(_on_choice_mouse_entered.bind(idx))
			btn.pressed.connect(_on_choice_pressed.bind(choice.next_node_id, choice.action_id))
		choices_box.add_child(btn)
		_choice_buttons.append(btn)
		_choice_labels.append(choice.label)
		valid_count += 1

	var needed_h: float = float(valid_count) * 44.0 + float(maxi(0, valid_count - 1)) * 8.0
	choices_scroll.custom_minimum_size = Vector2(420.0, needed_h)

	if first_enabled != null:
		first_enabled.grab_focus()


func _on_choice_focus_changed(idx: int, is_focused: bool) -> void:
	if idx < 0 or idx >= _choice_buttons.size() or idx >= _choice_labels.size():
		return
	var btn: Button = _choice_buttons[idx]
	if not is_instance_valid(btn):
		return
	btn.text = ("▶ " if is_focused else "   ") + _choice_labels[idx]


func _on_choice_mouse_entered(idx: int) -> void:
	if idx < 0 or idx >= _choice_buttons.size():
		return
	var btn: Button = _choice_buttons[idx]
	if is_instance_valid(btn) and not btn.disabled:
		btn.grab_focus()


func _clear_choices() -> void:
	for btn in _choice_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	_choice_buttons.clear()
	_choice_labels.clear()
	choices_panel.visible = false
	if is_instance_valid(choice_hint_label):
		choice_hint_label.visible = false
	if is_instance_valid(cancel_button):
		cancel_button.visible = true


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
	var prev_dialogue: DialogueDataScript = _active_dialogue
	if action_id != &"":
		choice_selected.emit(action_id)
	if not _is_open or _active_dialogue != prev_dialogue:
		return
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
		show_reward_toast(granted_names)


func show_reward_toast(reward_labels: Array[String]) -> void:
	if reward_labels.is_empty():
		return
	if is_instance_valid(gift_toast_label) and is_instance_valid(gift_toast_badge):
		gift_toast_label.text = "★ Received: " + ", ".join(reward_labels)
		gift_toast_badge.visible = true


func _get_effective_chars_per_second() -> float:
	if is_instance_valid(SettingsManager):
		var speed: String = String(SettingsManager.get_value("gameplay", "dialogue_speed", "normal"))
		match speed:
			"slow":
				return 24.0
			"fast":
				return 88.0
			"instant":
				return 0.0
	return chars_per_second


func _close_dialogue() -> void:
	if not _is_open:
		return
	var finished_dialogue: DialogueDataScript = _active_dialogue
	_clear_choices()
	clear_quest_card()
	_active_dialogue = null
	_current_node = null
	_pages.clear()
	_page_index = 0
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
