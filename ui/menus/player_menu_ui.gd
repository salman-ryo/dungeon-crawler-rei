extends Control
class_name PlayerMenuUI
## Unified tabbed player menu container for 639x270 viewport.
## Future UIs can register new tabs at runtime via register_tab().

const PlayerScript = preload("res://entities/player/player.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")

signal visibility_toggled(is_open: bool)
signal tab_changed(tab_id: StringName)
signal book_requested()

@onready var tab_bar: HBoxContainer = $Panel/Margin/RootVBox/Header/TabBar
@onready var summary_label: Label = $Panel/Margin/RootVBox/Header/SummaryLabel
@onready var book_button: Button = get_node_or_null("Panel/Margin/RootVBox/Header/BookButton") as Button
@onready var close_button: Button = $Panel/Margin/RootVBox/Header/CloseButton
@onready var tab_content: Control = $Panel/Margin/RootVBox/TabContent

var _player: PlayerScript = null
var _progression: PlayerProgression = null
var _shortcut_blocker: Callable = Callable()

# Ordered list of tab IDs and metadata dictionary keyed by StringName.
var _tab_order: Array[StringName] = []
var _tabs: Dictionary = {}
var _active_tab_id: StringName = &""


func _ready() -> void:
	visible = false
	theme = MenuThemeScript.get_theme()
	MenuThemeScript.apply_button_styles(
		close_button,
		Color(0.16, 0.12, 0.15, 1.0),
		Color(0.46, 0.3, 0.36, 1.0),
		Color(0.28, 0.15, 0.19, 1.0),
		Color(0.86, 0.46, 0.5, 1.0),
		Color(0.14, 0.09, 0.11, 1.0),
		5,
		2
	)
	close_button.pressed.connect(close)
	if is_instance_valid(book_button):
		MenuThemeScript.apply_button_styles(
			book_button,
			Color(0.14, 0.12, 0.20, 1.0),
			Color(0.55, 0.45, 0.26, 1.0),
			MenuThemeScript.COLOR_BTN_BG_HOVER,
			MenuThemeScript.COLOR_GOLD_GLOW_BORDER,
			MenuThemeScript.COLOR_BTN_BG_PRESSED,
			12,
			4,
			false
		)
		book_button.pressed.connect(func() -> void:
			close()
			book_requested.emit()
		)
		_refresh_book_button_label()
		var sm := get_node_or_null("/root/SettingsManager")
		if is_instance_valid(sm) and sm.has_signal(&"controls_changed"):
			sm.controls_changed.connect(_refresh_book_button_label)


func _unhandled_input(event: InputEvent) -> void:
	if _is_shortcut_blocked():
		return

	if visible and UINav.is_cancel(event):
		close()
		get_viewport().set_input_as_handled()
		return

	if visible:
		if UINav.is_tab_prev(event):
			_cycle_tab(-1)
			get_viewport().set_input_as_handled()
			return
		if UINav.is_tab_next(event):
			_cycle_tab(1)
			get_viewport().set_input_as_handled()
			return

	for tab_id in _tab_order:
		var entry: Dictionary = _tabs[tab_id]
		var action: StringName = entry.get("shortcut_action", &"")
		if action != &"" and event.is_action_pressed(action):
			toggle_tab(tab_id)
			get_viewport().set_input_as_handled()
			return


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_progression = _player.progression
	if is_instance_valid(_progression):
		if not _progression.level_up.is_connected(_on_progression_changed):
			_progression.level_up.connect(_on_progression_changed)
		if not _progression.attribute_points_changed.is_connected(_on_points_changed):
			_progression.attribute_points_changed.connect(_on_points_changed)
		if not _progression.skill_points_changed.is_connected(_on_points_changed):
			_progression.skill_points_changed.connect(_on_points_changed)
		if not _progression.gold_changed.is_connected(_on_points_changed):
			_progression.gold_changed.connect(_on_points_changed)

	for tab_id in _tab_order:
		var control: Control = _tabs[tab_id].get("control") as Control
		if is_instance_valid(control) and control.has_method("bind_player"):
			control.bind_player(_player)

	_refresh_summary()


func set_shortcut_blocker(blocker: Callable) -> void:
	_shortcut_blocker = blocker


func register_tab(
	tab_id: StringName,
	title: String,
	control: Control,
	shortcut_action: StringName = &"",
	shortcut_hint: String = ""
) -> void:
	if tab_id == &"" or not is_instance_valid(control):
		return
	if _tabs.has(tab_id):
		unregister_tab(tab_id)

	if control.get_parent() != tab_content:
		if control.get_parent() != null:
			control.get_parent().remove_child(control)
		tab_content.add_child(control)

	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.visible = false

	if is_instance_valid(_player) and control.has_method("bind_player"):
		control.bind_player(_player)

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 42)
	btn.add_theme_font_size_override("font_size", 20)
	btn.text = title
	btn.pressed.connect(_on_tab_button_pressed.bind(tab_id))

	var style_normal := MenuThemeScript.make_button_style(
		Color(0.11, 0.12, 0.17, 1.0),
		Color(0.26, 0.29, 0.4, 1.0),
		18, 6, 4
	)
	style_normal.corner_radius_bottom_left = 0
	style_normal.corner_radius_bottom_right = 0

	var style_hover := style_normal.duplicate() as StyleBoxFlat
	style_hover.bg_color = MenuThemeScript.COLOR_BTN_BG_HOVER
	style_hover.border_color = MenuThemeScript.COLOR_GOLD_GLOW_BORDER
	style_hover.shadow_color = MenuThemeScript.COLOR_GOLD_GLOW_SHADOW
	style_hover.shadow_size = 5

	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("pressed", style_hover)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	tab_bar.add_child(btn)

	_tab_order.append(tab_id)
	_tabs[tab_id] = {
		"id": tab_id,
		"title": title,
		"control": control,
		"button": btn,
		"style": style_normal,
		"hover_style": style_hover,
		"shortcut_action": shortcut_action,
		"shortcut_hint": shortcut_hint,
	}

	if _active_tab_id == &"":
		select_tab(tab_id)
	else:
		_refresh_tab_styles()


func unregister_tab(tab_id: StringName) -> void:
	if not _tabs.has(tab_id):
		return
	var entry: Dictionary = _tabs[tab_id]
	var btn: Button = entry.get("button") as Button
	var control: Control = entry.get("control") as Control
	if is_instance_valid(btn):
		btn.queue_free()
	if is_instance_valid(control) and control.get_parent() == tab_content:
		tab_content.remove_child(control)
	_tabs.erase(tab_id)
	_tab_order.erase(tab_id)

	if _active_tab_id == tab_id:
		_active_tab_id = &""
		if not _tab_order.is_empty():
			select_tab(_tab_order[0])


func has_tab(tab_id: StringName) -> bool:
	return _tabs.has(tab_id)


func get_tab_control(tab_id: StringName) -> Control:
	if not _tabs.has(tab_id):
		return null
	return _tabs[tab_id].get("control") as Control


func get_active_tab_id() -> StringName:
	return _active_tab_id


func open_tab(tab_id: StringName = &"") -> void:
	var target_id: StringName = tab_id
	if target_id == &"":
		target_id = _active_tab_id if _active_tab_id != &"" else (_tab_order[0] if not _tab_order.is_empty() else &"")

	if target_id != &"" and _tabs.has(target_id):
		select_tab(target_id)

	if not visible:
		visible = true
		_refresh_summary()
		_notify_active_tab_selected()
		visibility_toggled.emit(true)


func toggle_tab(tab_id: StringName) -> void:
	if not _tabs.has(tab_id):
		return
	if visible and _active_tab_id == tab_id:
		close()
	else:
		open_tab(tab_id)


func select_tab(tab_id: StringName) -> void:
	if not _tabs.has(tab_id):
		return
	var changed: bool = (_active_tab_id != tab_id)
	_active_tab_id = tab_id

	for id in _tab_order:
		var control: Control = _tabs[id].get("control") as Control
		if is_instance_valid(control):
			control.visible = (id == _active_tab_id)

	_refresh_tab_styles()
	if visible:
		_notify_active_tab_selected()
	if changed:
		tab_changed.emit(_active_tab_id)


func close() -> void:
	if not visible:
		return
	visible = false
	visibility_toggled.emit(false)


func _cycle_tab(step: int) -> void:
	if _tab_order.is_empty():
		return
	var idx: int = _tab_order.find(_active_tab_id)
	if idx < 0:
		idx = 0
	var next_idx: int = (idx + step + _tab_order.size()) % _tab_order.size()
	select_tab(_tab_order[next_idx])


func _notify_active_tab_selected() -> void:
	if _active_tab_id == &"" or not _tabs.has(_active_tab_id):
		return
	var control: Control = _tabs[_active_tab_id].get("control") as Control
	if is_instance_valid(control):
		if control.has_method("refresh"):
			control.refresh()
		if control.has_method("on_tab_selected"):
			control.on_tab_selected()
		elif control.has_method("focus_first"):
			control.call_deferred("focus_first")


func _refresh_tab_styles() -> void:
	for id in _tab_order:
		var entry: Dictionary = _tabs[id]
		var btn: Button = entry.get("button") as Button
		var style: StyleBoxFlat = entry.get("style") as StyleBoxFlat
		var hover_style: StyleBoxFlat = entry.get("hover_style") as StyleBoxFlat
		if not is_instance_valid(btn) or style == null:
			continue
		var is_active: bool = (id == _active_tab_id)
		if is_active:
			style.bg_color = Color(0.20, 0.175, 0.12, 1.0)
			style.border_color = MenuThemeScript.COLOR_GOLD_GLOW_BORDER
			style.shadow_color = MenuThemeScript.COLOR_GOLD_GLOW_SHADOW
			style.shadow_size = 5
			style.border_width_bottom = 2
			if hover_style != null:
				hover_style.bg_color = Color(0.23, 0.20, 0.14, 1.0)
				hover_style.border_color = MenuThemeScript.COLOR_GOLD_GLOW_BORDER
				hover_style.shadow_color = MenuThemeScript.COLOR_GOLD_GLOW_SHADOW
				hover_style.shadow_size = 6
				hover_style.border_width_bottom = 2
			btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.72, 1.0))
		else:
			style.bg_color = Color(0.1, 0.11, 0.16, 1.0)
			style.border_color = Color(0.26, 0.29, 0.4, 1.0)
			style.shadow_size = 0
			style.border_width_bottom = 1
			if hover_style != null:
				hover_style.bg_color = MenuThemeScript.COLOR_BTN_BG_HOVER
				hover_style.border_color = MenuThemeScript.COLOR_GOLD_GLOW_BORDER
				hover_style.shadow_color = MenuThemeScript.COLOR_GOLD_GLOW_SHADOW
				hover_style.shadow_size = 5
				hover_style.border_width_bottom = 1
			btn.add_theme_color_override("font_color", Color(0.72, 0.77, 0.88, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.78, 1.0))


func _refresh_summary() -> void:
	if not is_instance_valid(_progression):
		summary_label.text = ""
		return
	summary_label.text = "LV %d  |  %d G  |  AP: %d  |  SP: %d" % [
		_progression.level,
		_progression.gold,
		_progression.attribute_points,
		_progression.skill_points,
	]


func _is_shortcut_blocked() -> bool:
	if _shortcut_blocker.is_valid():
		return bool(_shortcut_blocker.call())
	return false


func _on_tab_button_pressed(tab_id: StringName) -> void:
	select_tab(tab_id)


func _on_progression_changed(_new_level: int, _sp_gained: int, _ap_gained: int) -> void:
	_refresh_summary()


func _on_points_changed(_points: int) -> void:
	_refresh_summary()


func _refresh_book_button_label() -> void:
	if not is_instance_valid(book_button):
		return
	var key_text := "B"
	var sm := get_node_or_null("/root/SettingsManager")
	if is_instance_valid(sm) and sm.has_method("get_action_key_label"):
		key_text = String(sm.get_action_key_label(&"toggle_book"))
	book_button.text = "Book [%s]" % key_text
