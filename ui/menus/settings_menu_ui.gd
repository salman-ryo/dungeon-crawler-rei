extends Control
class_name SettingsMenuUI
## Escape/Pause menu overlay with Resume, Save/Load placeholders, Settings, Help, and Quit.
## Runs with PROCESS_MODE_ALWAYS so it stays responsive while the scene tree is paused.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const SettingsRowsScript = preload("res://ui/menus/settings_panel_rows.gd")
const ControlsRebindTabScript = preload("res://ui/menus/controls_rebind_tab.gd")

signal visibility_toggled(is_open: bool)
signal save_requested
signal load_requested

enum View {
	PAUSE,
	SETTINGS,
	HELP,
}

@onready var pause_panel: PanelContainer = $PausePanel
@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var help_panel: PanelContainer = $HelpPanel

@onready var resume_button: Button = $PausePanel/Margin/VBox/ResumeButton
@onready var save_button: Button = $PausePanel/Margin/VBox/SaveButton
@onready var load_button: Button = $PausePanel/Margin/VBox/LoadButton
@onready var settings_button: Button = $PausePanel/Margin/VBox/SettingsButton
@onready var help_button: Button = $PausePanel/Margin/VBox/HelpButton
@onready var quit_button: Button = $PausePanel/Margin/VBox/QuitButton
@onready var toast_label: Label = $PausePanel/Margin/VBox/ToastLabel

@onready var settings_tab_bar: HBoxContainer = $SettingsPanel/Margin/RootVBox/Header/TabBar
@onready var settings_back_button: Button = $SettingsPanel/Margin/RootVBox/Header/BackButton
@onready var settings_tab_content: Control = $SettingsPanel/Margin/RootVBox/TabContent
@onready var settings_reset_button: Button = $SettingsPanel/Margin/RootVBox/Footer/ResetTabButton
@onready var settings_status_label: Label = $SettingsPanel/Margin/RootVBox/Footer/StatusLabel

@onready var help_back_button: Button = $HelpPanel/Margin/RootVBox/Header/BackButton
@onready var help_scroll: ScrollContainer = $HelpPanel/Margin/RootVBox/HelpScroll
@onready var help_content: VBoxContainer = $HelpPanel/Margin/RootVBox/HelpScroll/HelpContent

var _current_view: View = View.PAUSE
var _active_settings_tab: StringName = &"audio"
var _settings_tabs: Dictionary = {}
var _settings_tab_order: Array[StringName] = []
var _toast_timer: float = 0.0
var _rebind_cancel_handler: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	theme = MenuThemeScript.get_theme()
	_apply_panel_styles()

	resume_button.pressed.connect(_on_resume_pressed)
	save_button.pressed.connect(_on_save_pressed)
	load_button.pressed.connect(_on_load_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	help_button.pressed.connect(_on_help_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

	settings_back_button.pressed.connect(_on_back_to_pause)
	settings_reset_button.pressed.connect(_on_reset_tab_pressed)
	help_back_button.pressed.connect(_on_back_to_pause)

	toast_label.text = ""
	settings_status_label.text = ""

	_setup_default_settings_tabs()
	_wire_pause_focus()
	_rebuild_help_content()
	if is_instance_valid(SettingsManager):
		SettingsManager.controls_changed.connect(_rebuild_help_content)


func _wire_pause_focus() -> void:
	var pause_buttons: Array[Control] = [
		resume_button,
		save_button,
		load_button,
		settings_button,
		help_button,
		quit_button,
	]
	UINav.wire_vertical_list(pause_buttons, true)
	settings_back_button.focus_mode = Control.FOCUS_ALL
	settings_reset_button.focus_mode = Control.FOCUS_ALL
	help_back_button.focus_mode = Control.FOCUS_ALL


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.text = ""
			settings_status_label.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if UINav.is_cancel(event):
		if _rebind_cancel_handler.is_valid() and bool(_rebind_cancel_handler.call()):
			get_viewport().set_input_as_handled()
			return
		if _current_view == View.SETTINGS or _current_view == View.HELP:
			_show_view(View.PAUSE)
		else:
			close()
		get_viewport().set_input_as_handled()
		return

	if _current_view == View.SETTINGS:
		if UINav.is_tab_prev(event):
			_cycle_settings_tab(-1)
			get_viewport().set_input_as_handled()
			return
		if UINav.is_tab_next(event):
			_cycle_settings_tab(1)
			get_viewport().set_input_as_handled()
			return
	elif _current_view == View.HELP and is_instance_valid(help_scroll):
		if UINav.is_nav_down(event):
			help_scroll.scroll_vertical += 48
			get_viewport().set_input_as_handled()
			return
		if UINav.is_nav_up(event):
			help_scroll.scroll_vertical = maxi(0, help_scroll.scroll_vertical - 48)
			get_viewport().set_input_as_handled()
			return


func _cycle_settings_tab(step: int) -> void:
	if _settings_tab_order.is_empty():
		return
	if _rebind_cancel_handler.is_valid():
		_rebind_cancel_handler.call()
	var idx := _settings_tab_order.find(_active_settings_tab)
	if idx < 0:
		idx = 0
	var next_idx := (idx + step + _settings_tab_order.size()) % _settings_tab_order.size()
	_select_settings_tab(_settings_tab_order[next_idx])


func is_open() -> bool:
	return visible


func open(initial_view: View = View.PAUSE) -> void:
	if not visible:
		visible = true
		toast_label.text = ""
		settings_status_label.text = ""
		_show_view(initial_view)
		visibility_toggled.emit(true)
	else:
		_show_view(initial_view)


func close() -> void:
	if not visible:
		return
	if _rebind_cancel_handler.is_valid():
		_rebind_cancel_handler.call()
	visible = false
	toast_label.text = ""
	settings_status_label.text = ""
	visibility_toggled.emit(false)


func set_rebind_cancel_handler(handler: Callable) -> void:
	_rebind_cancel_handler = handler


func show_toast(message: String, duration: float = 2.0) -> void:
	toast_label.text = message
	settings_status_label.text = message
	_toast_timer = duration


func register_settings_tab(tab_id: StringName, title: String, control: Control) -> void:
	if tab_id == &"" or not is_instance_valid(control):
		return
	if _settings_tabs.has(tab_id):
		var old_entry: Dictionary = _settings_tabs[tab_id]
		var old_btn: Button = old_entry.get("button") as Button
		var old_ctrl: Control = old_entry.get("control") as Control
		if is_instance_valid(old_btn):
			old_btn.queue_free()
		if is_instance_valid(old_ctrl):
			old_ctrl.queue_free()
		_settings_tabs.erase(tab_id)
		_settings_tab_order.erase(tab_id)

	if control.get_parent() != settings_tab_content:
		if control.get_parent() != null:
			control.get_parent().remove_child(control)
		settings_tab_content.add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.visible = false

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 42)
	btn.add_theme_font_size_override("font_size", 22)
	btn.text = title
	btn.pressed.connect(_select_settings_tab.bind(tab_id))

	var style_normal := MenuThemeScript.make_button_style(
		Color(0.11, 0.12, 0.17, 1.0),
		Color(0.26, 0.29, 0.4, 1.0),
		7, 2, 2
	)
	style_normal.corner_radius_bottom_left = 0
	style_normal.corner_radius_bottom_right = 0

	var style_hover := style_normal.duplicate() as StyleBoxFlat
	style_hover.bg_color = Color(0.17, 0.19, 0.28, 1.0)
	style_hover.border_color = Color(0.52, 0.58, 0.78, 1.0)

	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("pressed", style_hover)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	settings_tab_bar.add_child(btn)

	_settings_tab_order.append(tab_id)
	_settings_tabs[tab_id] = {
		"title": title,
		"control": control,
		"button": btn,
		"style": style_normal,
		"hover_style": style_hover,
	}

	if _active_settings_tab == tab_id or _settings_tab_order.size() == 1:
		_select_settings_tab(tab_id)
	else:
		_refresh_settings_tab_styles()


func _rebuild_help_content() -> void:
	if not is_instance_valid(help_content) or not is_instance_valid(SettingsManager):
		return
	for child in help_content.get_children():
		child.queue_free()

	var tip_lbl := Label.new()
	tip_lbl.text = "Showing your live key bindings. Customize them anytime under Settings -> Controls."
	tip_lbl.add_theme_font_size_override("font_size", 20)
	tip_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_content.add_child(tip_lbl)

	var current_category: String = ""
	for entry in SettingsManager.get_rebindable_actions():
		var cat: String = String(entry["category"])
		if cat != current_category:
			current_category = cat
			var hdr := Label.new()
			hdr.text = cat.to_upper()
			hdr.add_theme_font_size_override("font_size", 22)
			hdr.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
			help_content.add_child(hdr)

		var action: StringName = entry["action"]
		var binding_text: String = SettingsManager.format_action_bindings(action)
		_add_help_row(String(entry["label"]), String(entry["description"]), binding_text)

	var sys_hdr := Label.new()
	sys_hdr.text = "SYSTEM"
	sys_hdr.add_theme_font_size_override("font_size", 22)
	sys_hdr.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
	help_content.add_child(sys_hdr)
	_add_help_row("Pause / Back / Close", "Pause the game, open this menu, or close active windows", "Esc")


func _add_help_row(title: String, description: String, key_text: String) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := MenuThemeScript.make_panel_style(Color(0.075, 0.085, 0.135, 0.92), Color(0.20, 0.23, 0.34, 0.85), 1, 4)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 2)

	var name_lbl := Label.new()
	name_lbl.text = title
	name_lbl.add_theme_font_size_override("font_size", 24)
	name_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
	info_vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = description
	desc_lbl.add_theme_font_size_override("font_size", 20)
	desc_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_SECONDARY)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vbox.add_child(desc_lbl)

	row.add_child(info_vbox)

	var key_badge := PanelContainer.new()
	key_badge.custom_minimum_size = Vector2(180, 40)
	key_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key_badge.add_theme_stylebox_override("panel", MenuThemeScript.make_button_style(
		Color(0.11, 0.13, 0.2, 1.0),
		Color(0.36, 0.42, 0.58, 1.0),
		5, 2, 2
	))

	var key_lbl := Label.new()
	key_lbl.text = key_text
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_lbl.add_theme_font_size_override("font_size", 22)
	key_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
	key_badge.add_child(key_lbl)
	row.add_child(key_badge)

	help_content.add_child(card)


func get_help_content() -> VBoxContainer:
	return help_content


func _setup_default_settings_tabs() -> void:
	register_settings_tab(&"audio", "Audio", _build_audio_tab())
	register_settings_tab(&"display", "Display", _build_display_tab())
	register_settings_tab(&"gameplay", "Gameplay", _build_gameplay_tab())
	register_settings_tab(&"performance", "Performance", _build_performance_tab())

	var controls_tab := ControlsRebindTabScript.new()
	controls_tab.toast_requested.connect(show_toast)
	set_rebind_cancel_handler(controls_tab.cancel_listening)
	register_settings_tab(&"controls", "Controls", controls_tab)


func _build_audio_tab() -> Control:
	var page := SettingsRowsScript.make_page()
	SettingsRowsScript.add_section_header(page, "Volume Mix")
	SettingsRowsScript.add_slider_row(
		page, "Master Volume",
		func() -> float: return float(SettingsManager.get_value("audio", "master_volume", 1.0)),
		func(v: float) -> void: SettingsManager.set_value("audio", "master_volume", v)
	)
	SettingsRowsScript.add_slider_row(
		page, "Music (BGM)",
		func() -> float: return float(SettingsManager.get_value("audio", "music_volume", 1.0)),
		func(v: float) -> void: SettingsManager.set_value("audio", "music_volume", v)
	)
	SettingsRowsScript.add_slider_row(
		page, "Sound Effects & Voices",
		func() -> float: return float(SettingsManager.get_value("audio", "sfx_volume", 1.0)),
		func(v: float) -> void: SettingsManager.set_value("audio", "sfx_volume", v)
	)
	SettingsRowsScript.add_toggle_row(
		page, "Mute All Audio",
		func() -> bool: return bool(SettingsManager.get_value("audio", "muted", false)),
		func(v: bool) -> void: SettingsManager.set_value("audio", "muted", v)
	)
	page.wire_focus()
	return page


func _build_display_tab() -> Control:
	var page := SettingsRowsScript.make_page()
	SettingsRowsScript.add_section_header(page, "Window & Video")
	SettingsRowsScript.add_option_row(
		page, "Display Mode",
		[
			{"label": "Windowed", "value": "windowed"},
			{"label": "Borderless", "value": "borderless"},
			{"label": "Fullscreen", "value": "fullscreen"},
		],
		func() -> Variant: return String(SettingsManager.get_value("display", "display_mode", "windowed")),
		func(v: Variant) -> void: SettingsManager.set_value("display", "display_mode", String(v))
	)
	SettingsRowsScript.add_option_row(
		page, "Window Scale",
		[
			{"label": "2x (960x540)", "value": 2},
			{"label": "3x (1440x810)", "value": 3},
			{"label": "4x (1920x1080)", "value": 4},
		],
		func() -> Variant: return int(SettingsManager.get_value("display", "window_scale", 3)),
		func(v: Variant) -> void: SettingsManager.set_value("display", "window_scale", int(v))
	)
	SettingsRowsScript.add_toggle_row(
		page, "V-Sync",
		func() -> bool: return bool(SettingsManager.get_value("display", "vsync", true)),
		func(v: bool) -> void: SettingsManager.set_value("display", "vsync", v)
	)
	page.wire_focus()
	return page


func _build_gameplay_tab() -> Control:
	var page := SettingsRowsScript.make_page()
	SettingsRowsScript.add_section_header(page, "Combat & Feedback")
	SettingsRowsScript.add_toggle_row(
		page, "Floating Damage Numbers",
		func() -> bool: return bool(SettingsManager.get_value("gameplay", "damage_numbers", true)),
		func(v: bool) -> void: SettingsManager.set_value("gameplay", "damage_numbers", v)
	)
	SettingsRowsScript.add_slider_row(
		page, "Screen Shake Intensity",
		func() -> float: return float(SettingsManager.get_value("gameplay", "screen_shake", 1.0)),
		func(v: float) -> void: SettingsManager.set_value("gameplay", "screen_shake", v)
	)
	SettingsRowsScript.add_toggle_row(
		page, "Impact Hit-Stop",
		func() -> bool: return bool(SettingsManager.get_value("gameplay", "hitstop", true)),
		func(v: bool) -> void: SettingsManager.set_value("gameplay", "hitstop", v)
	)
	SettingsRowsScript.add_section_header(page, "HUD & Dialogue")
	SettingsRowsScript.add_toggle_row(
		page, "Show Quest Tracker",
		func() -> bool: return bool(SettingsManager.get_value("gameplay", "show_quest_tracker", true)),
		func(v: bool) -> void: SettingsManager.set_value("gameplay", "show_quest_tracker", v)
	)
	SettingsRowsScript.add_toggle_row(
		page, "Show Dungeon Minimap",
		func() -> bool: return bool(SettingsManager.get_value("gameplay", "show_minimap", true)),
		func(v: bool) -> void: SettingsManager.set_value("gameplay", "show_minimap", v)
	)
	SettingsRowsScript.add_option_row(
		page, "Dialogue Text Speed",
		[
			{"label": "Slow", "value": "slow"},
			{"label": "Normal", "value": "normal"},
			{"label": "Fast", "value": "fast"},
			{"label": "Instant", "value": "instant"},
		],
		func() -> Variant: return String(SettingsManager.get_value("gameplay", "dialogue_speed", "normal")),
		func(v: Variant) -> void: SettingsManager.set_value("gameplay", "dialogue_speed", String(v))
	)
	page.wire_focus()
	return page


func _build_performance_tab() -> Control:
	var page := SettingsRowsScript.make_page()
	SettingsRowsScript.add_section_header(page, "Rendering & Performance")
	SettingsRowsScript.add_option_row(
		page, "FPS Cap",
		[
			{"label": "Unlimited", "value": 0},
			{"label": "30 FPS", "value": 30},
			{"label": "60 FPS", "value": 60},
			{"label": "120 FPS", "value": 120},
			{"label": "144 FPS", "value": 144},
		],
		func() -> Variant: return int(SettingsManager.get_value("performance", "fps_cap", 0)),
		func(v: Variant) -> void: SettingsManager.set_value("performance", "fps_cap", int(v))
	)
	SettingsRowsScript.add_option_row(
		page, "VFX / Particle Density",
		[
			{"label": "Low", "value": "low"},
			{"label": "Medium", "value": "medium"},
			{"label": "High", "value": "high"},
		],
		func() -> Variant: return String(SettingsManager.get_value("performance", "vfx_density", "high")),
		func(v: Variant) -> void: SettingsManager.set_value("performance", "vfx_density", String(v))
	)
	SettingsRowsScript.add_toggle_row(
		page, "Show FPS Counter",
		func() -> bool: return bool(SettingsManager.get_value("performance", "show_fps", false)),
		func(v: bool) -> void: SettingsManager.set_value("performance", "show_fps", v)
	)
	page.wire_focus()
	return page


func _show_view(view: View) -> void:
	_current_view = view
	pause_panel.visible = (view == View.PAUSE)
	settings_panel.visible = (view == View.SETTINGS)
	help_panel.visible = (view == View.HELP)
	if view == View.PAUSE:
		resume_button.grab_focus()
	elif view == View.SETTINGS:
		_select_settings_tab(_active_settings_tab)
	elif view == View.HELP:
		_rebuild_help_content()
		if is_instance_valid(help_scroll):
			help_scroll.scroll_vertical = 0
		help_back_button.grab_focus()


func _select_settings_tab(tab_id: StringName) -> void:
	if not _settings_tabs.has(tab_id):
		return
	_active_settings_tab = tab_id
	for id in _settings_tab_order:
		var ctrl: Control = _settings_tabs[id].get("control") as Control
		if is_instance_valid(ctrl):
			ctrl.visible = (id == _active_settings_tab)
			if id == _active_settings_tab and ctrl.has_method("refresh"):
				ctrl.refresh()
	_refresh_settings_tab_styles()
	if _current_view == View.SETTINGS and settings_panel.visible:
		var active_ctrl: Control = _settings_tabs[_active_settings_tab].get("control") as Control
		if is_instance_valid(active_ctrl) and active_ctrl.has_method("focus_first"):
			active_ctrl.call_deferred("focus_first")


func _refresh_settings_tab_styles() -> void:
	for id in _settings_tab_order:
		var entry: Dictionary = _settings_tabs[id]
		var btn: Button = entry.get("button") as Button
		var style: StyleBoxFlat = entry.get("style") as StyleBoxFlat
		var hover_style: StyleBoxFlat = entry.get("hover_style") as StyleBoxFlat
		if not is_instance_valid(btn) or style == null:
			continue
		var is_active: bool = (id == _active_settings_tab)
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


func _apply_panel_styles() -> void:
	var panel_style := MenuThemeScript.make_modal_panel_style()
	pause_panel.add_theme_stylebox_override("panel", panel_style)
	settings_panel.add_theme_stylebox_override("panel", panel_style)
	help_panel.add_theme_stylebox_override("panel", panel_style)

	MenuThemeScript.apply_button_styles(
		quit_button,
		Color(0.2, 0.11, 0.13, 1.0),
		Color(0.52, 0.28, 0.32, 1.0),
		Color(0.32, 0.14, 0.17, 1.0),
		Color(0.9, 0.44, 0.48, 1.0),
		Color(0.15, 0.08, 0.1, 1.0),
		6, 3, true
	)


func _on_resume_pressed() -> void:
	close()


func _on_save_pressed() -> void:
	if is_instance_valid(SaveManager):
		var check: Dictionary = SaveManager.can_save_now()
		if not bool(check.get("ok", false)):
			show_toast(String(check.get("reason", "Cannot save right now.")))
			return
	save_requested.emit()


func _on_load_pressed() -> void:
	load_requested.emit()


func _on_settings_pressed() -> void:
	_show_view(View.SETTINGS)


func _on_help_pressed() -> void:
	_show_view(View.HELP)


func _on_quit_pressed() -> void:
	get_tree().paused = false
	get_tree().quit()


func _on_back_to_pause() -> void:
	if _rebind_cancel_handler.is_valid():
		_rebind_cancel_handler.call()
	_show_view(View.PAUSE)


func _on_reset_tab_pressed() -> void:
	var section := String(_active_settings_tab)
	if is_instance_valid(SettingsManager):
		SettingsManager.reset_section(section)
	if _settings_tabs.has(_active_settings_tab):
		var ctrl: Control = _settings_tabs[_active_settings_tab].get("control") as Control
		if is_instance_valid(ctrl) and ctrl.has_method("refresh"):
			ctrl.refresh()
	show_toast("Reset %s to defaults" % section.capitalize())
