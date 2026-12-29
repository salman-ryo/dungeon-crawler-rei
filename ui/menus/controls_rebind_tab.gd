extends ScrollContainer
class_name ControlsRebindTab
## Live InputMap key & mouse rebinding tab inside SettingsMenuUI.
## Supports Primary and Secondary bindings, Escape-to-cancel, and conflict swapping.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")

signal toast_requested(message: String)

var _content: VBoxContainer = null
var _listening_action: StringName = &""
var _listening_slot: int = -1
var _listening_button: Button = null
var _slot_buttons: Dictionary = {} # StringName -> Array[Button]
var _all_buttons: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	margin.add_child(_content)

	_build_rows()
	if is_instance_valid(SettingsManager):
		SettingsManager.controls_changed.connect(refresh)


func _input(event: InputEvent) -> void:
	if _listening_action == &"":
		return
	if not is_visible_in_tree():
		cancel_listening()
		return

	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return
		var code: int = key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
		if code == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			cancel_listening()
			toast_requested.emit("Rebind cancelled")
			return
		get_viewport().set_input_as_handled()
		_commit_binding(key_ev)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		get_viewport().set_input_as_handled()
		_commit_binding(mb)


func is_listening() -> bool:
	return _listening_action != &""


func cancel_listening() -> bool:
	if _listening_action == &"":
		return false
	_listening_action = &""
	_listening_slot = -1
	_listening_button = null
	refresh()
	return true


func refresh() -> void:
	if not is_instance_valid(SettingsManager):
		return
	for action in _slot_buttons.keys():
		var buttons: Array = _slot_buttons[action]
		var events: Array[InputEvent] = SettingsManager.get_action_events(action as StringName)
		for slot_idx in buttons.size():
			var btn: Button = buttons[slot_idx] as Button
			if not is_instance_valid(btn):
				continue
			if _listening_action == action and _listening_slot == slot_idx:
				btn.text = "Press key..."
				_apply_listening_style(btn, true)
			else:
				btn.text = SettingsManager.format_event(events[slot_idx]) if slot_idx < events.size() else "—"
				_apply_listening_style(btn, false)


func _build_rows() -> void:
	for child in _content.get_children():
		child.queue_free()
	_slot_buttons.clear()
	_all_buttons.clear()

	if not is_instance_valid(SettingsManager):
		return

	var info_lbl := Label.new()
	info_lbl.text = "Click a slot to rebind (Esc cancels). Conflicting keys swap automatically."
	info_lbl.add_theme_font_size_override("font_size", 20)
	info_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
	_content.add_child(info_lbl)

	var current_category: String = ""
	for entry in SettingsManager.get_rebindable_actions():
		var cat: String = String(entry["category"])
		if cat != current_category:
			current_category = cat
			var hdr := Label.new()
			hdr.text = cat.to_upper()
			hdr.add_theme_font_size_override("font_size", 22)
			hdr.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
			_content.add_child(hdr)

		var action: StringName = entry["action"]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := MenuThemeScript.make_panel_style(Color(0.075, 0.085, 0.135, 0.92), Color(0.20, 0.23, 0.34, 0.85), 1, 4)
		st.content_margin_left = 16
		st.content_margin_right = 16
		st.content_margin_top = 8
		st.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", st)

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var lbl := Label.new()
		lbl.text = String(entry["label"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 24)
		lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
		row.add_child(lbl)

		var buttons_for_action: Array[Button] = []
		for slot_idx in 2:
			var btn := Button.new()
			btn.focus_mode = Control.FOCUS_ALL
			btn.custom_minimum_size = Vector2(170, 40)
			btn.add_theme_font_size_override("font_size", 20)
			btn.clip_text = true
			btn.pressed.connect(_start_listening.bind(action, slot_idx, btn))
			row.add_child(btn)
			buttons_for_action.append(btn)
			_all_buttons.append(btn)

		_slot_buttons[action] = buttons_for_action
		_content.add_child(card)

	UINav.wire_grid(_all_buttons, 2, true, false)
	UINav.connect_scroll_on_focus(self, _all_buttons)
	refresh()


func focus_first() -> void:
	UINav.focus_first(_all_buttons)


func _start_listening(action: StringName, slot_idx: int, btn: Button) -> void:
	_listening_action = action
	_listening_slot = slot_idx
	_listening_button = btn
	refresh()
	toast_requested.emit("Listening for %s..." % SettingsManager.get_action_label(action))


func _commit_binding(new_event: InputEvent) -> void:
	var target_action: StringName = _listening_action
	var target_slot: int = _listening_slot
	var conflict: StringName = SettingsManager.find_conflicting_action(new_event, target_action)
	var event_text: String = SettingsManager.format_event(new_event)

	_listening_action = &""
	_listening_slot = -1
	_listening_button = null

	SettingsManager.swap_or_steal_binding(target_action, new_event, target_slot)
	refresh()

	if conflict != &"":
		toast_requested.emit("Bound %s to %s (swapped with %s)" % [
			SettingsManager.get_action_label(target_action),
			event_text,
			SettingsManager.get_action_label(conflict),
		])
	else:
		toast_requested.emit("Bound %s to %s" % [
			SettingsManager.get_action_label(target_action),
			event_text,
		])


func _apply_listening_style(btn: Button, is_active: bool) -> void:
	if is_active:
		MenuThemeScript.apply_button_styles(
			btn,
			Color(0.24, 0.2, 0.09, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD,
			Color(0.28, 0.23, 0.1, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD,
			Color(0.2, 0.16, 0.08, 1.0),
			4, 1, true
		)
		btn.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
	else:
		MenuThemeScript.apply_button_styles(
			btn,
			MenuThemeScript.COLOR_BTN_BG,
			MenuThemeScript.COLOR_BTN_BORDER,
			MenuThemeScript.COLOR_BTN_BG_HOVER,
			MenuThemeScript.COLOR_BTN_BORDER_HOVER,
			MenuThemeScript.COLOR_BTN_BG_PRESSED,
			4, 1, true
		)
		btn.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
