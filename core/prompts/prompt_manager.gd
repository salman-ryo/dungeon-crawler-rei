extends Node
## Global reusable HD UI prompt, live InputMap keycap hint, skill/milestone unlock banner,
## world-tracked callout, and UI spotlight highlight system.
## Any gameplay or UI system can display cohesive prompts without building custom widgets.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")

signal blocking_alert_closed(id: StringName)

const LAYER_HUD_ORDER: int = 8
const LAYER_OVERLAY_ORDER: int = 25
const KEYCAP_BG := Color(0.14, 0.16, 0.24, 0.96)
const KEYCAP_BORDER := Color(0.98, 0.84, 0.42, 0.95)
const KEYCAP_TEXT := Color(1.0, 0.93, 0.58, 1.0)
const CALLOUT_BG := Color(0.08, 0.10, 0.16, 0.94)
const HIGHLIGHT_COLOR_DEFAULT := Color(1.0, 0.86, 0.34, 1.0)

var _hud_canvas: CanvasLayer = null
var _hud_root: Control = null
var _canvas: CanvasLayer = null
var _root: Control = null

# Channel A: Action-Reactive Control Chip (max 1 active at a time)
var _active_hint_id: StringName = &""
var _active_hint_entries: Array = []
var _active_hint_options: Dictionary = {}
var _active_hint_dismiss_actions: Array[StringName] = []
var _control_bar_panel: PanelContainer = null
var _control_bar_hbox: HBoxContainer = null
var _control_bar_tween: Tween = null

# Channel B: Unlock / Milestone Banners (queued)
var _banner_queue: Array[Dictionary] = []
var _banner_panel: PanelContainer = null
var _banner_active: bool = false
var _banner_tween: Tween = null

# Channel C: Global UI Spotlight / Highlights (id -> { "targets": Array, "banner_text": String, "options": Dictionary })
var _ui_highlights: Dictionary = {}
var _highlight_canvas: Control = null
var _highlight_banner_panel: PanelContainer = null
var _highlight_banner_label: Label = null
var _highlight_badge_pool: Array[PanelContainer] = []

# Channel D: World Callout Pills (id -> { "target": Node2D, "text": String, "offset": Vector2, "action": StringName, "panel": PanelContainer })
var _world_callouts: Dictionary = {}

# Channel E: Pausing Blocking Alert Modal
var _alert_backdrop: ColorRect = null
var _alert_panel: PanelContainer = null
var _alert_title_lbl: Label = null
var _alert_msg_lbl: Label = null
var _alert_keys_panel: PanelContainer = null
var _alert_keys_hbox: HBoxContainer = null
var _alert_dismiss_hbox: HBoxContainer = null
var _alert_active: bool = false
var _alert_id: StringName = &""
var _alert_dismiss_action: StringName = &"interact"
var _alert_dismiss_text: String = "continue"
var _alert_entries: Array = []
var _alert_opened_msec: int = 0
var _alert_prev_paused: bool = false

var _pulse_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	if is_instance_valid(SettingsManager) and SettingsManager.has_signal(&"controls_changed"):
		SettingsManager.controls_changed.connect(_on_controls_changed)


func _process(delta: float) -> void:
	_pulse_time += delta
	_update_gameplay_visibility()
	_update_world_callouts()
	_update_ui_highlights()


# ==============================================================================
# PUBLIC API — Channel A: Sleek Action-Reactive Control Chip (Max 1 Active)
# ==============================================================================

func show_control_hint(id: StringName, entries: Array, options: Dictionary = {}) -> void:
	if id == &"" or entries.is_empty():
		return
	_active_hint_id = id
	_active_hint_entries = entries.duplicate(true)
	_active_hint_options = options.duplicate(true)
	_active_hint_dismiss_actions.clear()

	if options.has("dismiss_on_actions") and options["dismiss_on_actions"] is Array:
		for raw_act in (options["dismiss_on_actions"] as Array):
			var act := StringName(raw_act)
			if act != &"" and not (act in _active_hint_dismiss_actions):
				_active_hint_dismiss_actions.append(act)
	elif options.has("dismiss_on_action") and StringName(options["dismiss_on_action"]) != &"":
		_active_hint_dismiss_actions.append(StringName(options["dismiss_on_action"]))
	elif bool(options.get("auto_dismiss", true)):
		for raw_entry in _active_hint_entries:
			if raw_entry is Dictionary:
				var act := StringName((raw_entry as Dictionary).get("action", &""))
				if act != &"" and not (act in _active_hint_dismiss_actions):
					_active_hint_dismiss_actions.append(act)

	_rebuild_control_bar(true)


func hide_control_hint(id: StringName) -> void:
	if _active_hint_id == &"" or _active_hint_id != id:
		return
	_clear_active_control_hint(true)


func _clear_active_control_hint(animate: bool) -> void:
	_active_hint_id = &""
	_active_hint_entries.clear()
	_active_hint_options.clear()
	_active_hint_dismiss_actions.clear()
	if not is_instance_valid(_control_bar_panel):
		return
	if _control_bar_tween != null and _control_bar_tween.is_valid():
		_control_bar_tween.kill()
	if not animate or not _control_bar_panel.visible:
		_control_bar_panel.visible = false
		_control_bar_panel.modulate = Color.WHITE
		return
	_control_bar_tween = create_tween()
	_control_bar_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_control_bar_tween.tween_property(_control_bar_panel, "modulate:a", 0.0, 0.16)
	_control_bar_tween.tween_callback(func() -> void:
		if is_instance_valid(_control_bar_panel) and _active_hint_id == &"":
			_control_bar_panel.visible = false
			_control_bar_panel.modulate = Color.WHITE
	)


# ==============================================================================
# PUBLIC API — Channel B: Unlock / Milestone Banners
# ==============================================================================

func show_unlock_banner(
	id: StringName,
	title: String,
	subtitle: String = "",
	icon: Texture2D = null,
	action_name: StringName = &"",
	duration: float = 4.2
) -> void:
	_banner_queue.append({
		"id": id,
		"title": title,
		"subtitle": subtitle,
		"icon": icon,
		"action": action_name,
		"duration": maxf(1.2, duration),
	})
	if not _banner_active:
		_play_next_banner()


# ==============================================================================
# PUBLIC API — Channel C: Global UI Spotlight / Slot Highlights
# ==============================================================================

func highlight_controls(id: StringName, targets: Array, banner_text: String = "", options: Dictionary = {}) -> void:
	if id == &"":
		return
	_ui_highlights[id] = {
		"targets": targets.duplicate(),
		"banner_text": banner_text,
		"options": options.duplicate(true),
	}
	_update_ui_highlights()


func clear_ui_highlight(id: StringName) -> void:
	if _ui_highlights.has(id):
		_ui_highlights.erase(id)
		_update_ui_highlights()


# ==============================================================================
# PUBLIC API — Channel D: World Callout Pills
# ==============================================================================

func show_world_callout(
	id: StringName,
	target_node: Node2D,
	text: String,
	world_offset: Vector2 = Vector2(0.0, -56.0),
	action_name: StringName = &""
) -> void:
	if id == &"" or not is_instance_valid(target_node):
		return
	hide_world_callout(id)
	var panel := _create_world_callout_panel(text, action_name)
	_hud_root.add_child(panel)
	_world_callouts[id] = {
		"target_id": target_node.get_instance_id(),
		"text": text,
		"offset": world_offset,
		"action": action_name,
		"panel": panel,
	}
	_update_world_callouts()


func hide_world_callout(id: StringName) -> void:
	if not _world_callouts.has(id):
		return
	var entry: Dictionary = _world_callouts[id]
	var panel: Control = entry.get("panel") as Control
	if is_instance_valid(panel):
		panel.queue_free()
	_world_callouts.erase(id)


func clear_all() -> void:
	_clear_active_control_hint(false)
	_rebuild_control_bar(false)

	_banner_queue.clear()
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_active = false
	if is_instance_valid(_banner_panel):
		_banner_panel.visible = false

	_ui_highlights.clear()
	_update_ui_highlights()

	for k in _world_callouts.keys():
		var panel: Control = _world_callouts[k].get("panel") as Control
		if is_instance_valid(panel):
			panel.queue_free()
	_world_callouts.clear()

	if _alert_active:
		_dismiss_blocking_alert()


# ==============================================================================
# PUBLIC API — Channel E: Pausing Blocking Alert Modal
# ==============================================================================

func show_blocking_alert(
	id: StringName,
	title: String,
	message: String = "",
	dismiss_text: String = "continue",
	title_color: Color = Color(1.0, 0.86, 0.36, 1.0),
	control_entries: Array = [],
	dismiss_action: StringName = &"interact"
) -> void:
	if _alert_active:
		_dismiss_blocking_alert()
	_alert_id = id
	_alert_active = true
	_alert_dismiss_action = dismiss_action
	_alert_dismiss_text = dismiss_text
	_alert_entries = control_entries.duplicate(true)
	_alert_opened_msec = Time.get_ticks_msec()
	var tree := get_tree()
	if tree != null:
		_alert_prev_paused = tree.paused
		tree.paused = true

	if is_instance_valid(_alert_title_lbl):
		_alert_title_lbl.text = title
		_alert_title_lbl.add_theme_color_override("font_color", title_color)
	if is_instance_valid(_alert_msg_lbl):
		_alert_msg_lbl.text = message
		_alert_msg_lbl.visible = not message.is_empty()
	_rebuild_alert_keys()
	_rebuild_alert_dismiss_footer()
	if is_instance_valid(_alert_backdrop):
		_alert_backdrop.visible = true
	if is_instance_valid(_alert_panel):
		_alert_panel.visible = true
		_alert_panel.modulate = Color(1, 1, 1, 0)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_alert_panel, "modulate:a", 1.0, 0.18)


func is_blocking_alert_open() -> bool:
	return _alert_active


func _input(event: InputEvent) -> void:
	if _alert_active:
		if Time.get_ticks_msec() - _alert_opened_msec < 180:
			return
		var should_dismiss: bool = false
		if _alert_dismiss_action != &"" and InputMap.has_action(_alert_dismiss_action):
			if event.is_action_pressed(_alert_dismiss_action) and not event.is_echo():
				should_dismiss = true
		else:
			if event is InputEventKey:
				var kev := event as InputEventKey
				if kev.pressed and not kev.echo:
					should_dismiss = true
			elif event is InputEventMouseButton:
				var mev := event as InputEventMouseButton
				if mev.pressed:
					should_dismiss = true
		if should_dismiss:
			get_viewport().set_input_as_handled()
			_dismiss_blocking_alert()
		elif (event is InputEventKey and (event as InputEventKey).pressed) or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
			get_viewport().set_input_as_handled()
		return

	if _active_hint_id != &"" and not _active_hint_dismiss_actions.is_empty():
		var allow_in_menu: bool = bool(_active_hint_options.get("show_in_menus", false))
		if allow_in_menu or not _is_gameplay_modal_open():
			for act in _active_hint_dismiss_actions:
				if act != &"" and InputMap.has_action(act) and event.is_action_pressed(act) and not event.is_echo():
					_clear_active_control_hint(true)
					break


func _dismiss_blocking_alert() -> void:
	if not _alert_active:
		return
	var closed_id: StringName = _alert_id
	_alert_active = false
	_alert_id = &""
	_alert_entries.clear()
	if is_instance_valid(_alert_backdrop):
		_alert_backdrop.visible = false
	if is_instance_valid(_alert_panel):
		_alert_panel.visible = false
	var tree := get_tree()
	if tree != null:
		tree.paused = _alert_prev_paused
	blocking_alert_closed.emit(closed_id)


# ==============================================================================
# LIVE INPUTMAP KEYCAP FORMATTING
# ==============================================================================

static func format_action_keys(action_name: StringName, max_keys: int = 2) -> Array[String]:
	var out: Array[String] = []
	if action_name == &"" or not InputMap.has_action(action_name):
		return out
	for ev in InputMap.action_get_events(action_name):
		var lbl := _format_single_event(ev)
		if not lbl.is_empty() and not (lbl in out):
			out.append(lbl)
			if out.size() >= max_keys:
				break
	return out


static func format_movement_keys() -> Array[String]:
	var up_keys := format_action_keys(&"move_up", 1)
	var left_keys := format_action_keys(&"move_left", 1)
	var down_keys := format_action_keys(&"move_down", 1)
	var right_keys := format_action_keys(&"move_right", 1)
	var u: String = up_keys[0] if not up_keys.is_empty() else "W"
	var l: String = left_keys[0] if not left_keys.is_empty() else "A"
	var d: String = down_keys[0] if not down_keys.is_empty() else "S"
	var r: String = right_keys[0] if not right_keys.is_empty() else "D"
	if u == "W" and l == "A" and d == "S" and r == "D":
		return ["WASD", "Arrows"]
	return ["%s/%s/%s/%s" % [u, l, d, r]]


static func _format_single_event(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var kev := ev as InputEventKey
		var code: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		match code:
			KEY_SPACE:
				return "Space"
			KEY_TAB:
				return "Tab"
			KEY_SHIFT:
				return "Shift"
			KEY_CTRL:
				return "Ctrl"
			KEY_UP:
				return "Up"
			KEY_DOWN:
				return "Down"
			KEY_LEFT:
				return "Left"
			KEY_RIGHT:
				return "Right"
			_:
				var s := OS.get_keycode_string(code)
				return s if not s.is_empty() else ""
	elif ev is InputEventMouseButton:
		var mev := ev as InputEventMouseButton
		match mev.button_index:
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
	return ""


# ==============================================================================
# INTERNAL UI CONSTRUCTION & UPDATES
# ==============================================================================

func _build_ui() -> void:
	_hud_canvas = CanvasLayer.new()
	_hud_canvas.name = "PromptManagerHudCanvas"
	_hud_canvas.layer = LAYER_HUD_ORDER
	add_child(_hud_canvas)

	_hud_root = Control.new()
	_hud_root.name = "HudRoot"
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.theme = MenuThemeScript.get_theme()
	_hud_canvas.add_child(_hud_root)

	_canvas = CanvasLayer.new()
	_canvas.name = "PromptManagerCanvas"
	_canvas.layer = LAYER_OVERLAY_ORDER
	add_child(_canvas)

	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = MenuThemeScript.get_theme()
	_canvas.add_child(_root)

	# Channel C highlight canvas sits behind banners/callouts
	_highlight_canvas = Control.new()
	_highlight_canvas.name = "HighlightCanvas"
	_highlight_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_highlight_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_canvas.draw.connect(_on_highlight_canvas_draw)
	_root.add_child(_highlight_canvas)

	_highlight_banner_panel = PanelContainer.new()
	_highlight_banner_panel.name = "HighlightBanner"
	_highlight_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_banner_panel.visible = false
	_highlight_banner_panel.add_theme_stylebox_override(
		"panel",
		MenuThemeScript.make_glow_style(Color(0.08, 0.10, 0.16, 0.96), KEYCAP_BORDER, Color(1.0, 0.82, 0.25, 0.35), 2, 8, 8)
	)
	var hb_margin := MarginContainer.new()
	hb_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb_margin.add_theme_constant_override("margin_left", 18)
	hb_margin.add_theme_constant_override("margin_right", 18)
	hb_margin.add_theme_constant_override("margin_top", 8)
	hb_margin.add_theme_constant_override("margin_bottom", 8)
	_highlight_banner_panel.add_child(hb_margin)
	_highlight_banner_label = Label.new()
	_highlight_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_banner_label.add_theme_font_size_override("font_size", 22)
	_highlight_banner_label.add_theme_color_override("font_color", KEYCAP_TEXT)
	_highlight_banner_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_highlight_banner_label.add_theme_constant_override("outline_size", 4)
	hb_margin.add_child(_highlight_banner_label)
	_root.add_child(_highlight_banner_panel)

	# Channel A: Sleek action-reactive keycap chip (bottom-right corner)
	_control_bar_panel = PanelContainer.new()
	_control_bar_panel.name = "ControlHintChip"
	_control_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_control_bar_panel.visible = false
	_control_bar_panel.anchor_left = 1.0
	_control_bar_panel.anchor_right = 1.0
	_control_bar_panel.anchor_top = 1.0
	_control_bar_panel.anchor_bottom = 1.0
	_control_bar_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_control_bar_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_control_bar_panel.offset_right = -26.0
	_control_bar_panel.offset_bottom = -26.0
	_control_bar_panel.add_theme_stylebox_override(
		"panel",
		MenuThemeScript.make_glow_style(Color(0.06, 0.075, 0.12, 0.92), Color(0.86, 0.72, 0.36, 0.85), Color(0, 0, 0, 0.45), 2, 8, 8)
	)
	var cb_margin := MarginContainer.new()
	cb_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb_margin.add_theme_constant_override("margin_left", 14)
	cb_margin.add_theme_constant_override("margin_right", 16)
	cb_margin.add_theme_constant_override("margin_top", 8)
	cb_margin.add_theme_constant_override("margin_bottom", 8)
	_control_bar_panel.add_child(cb_margin)
	_control_bar_hbox = HBoxContainer.new()
	_control_bar_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_control_bar_hbox.add_theme_constant_override("separation", 12)
	_control_bar_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cb_margin.add_child(_control_bar_hbox)
	_hud_root.add_child(_control_bar_panel)

	# Channel B unlock banner (top-center)
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "UnlockBanner"
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.visible = false
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.anchor_top = 0.0
	_banner_panel.anchor_bottom = 0.0
	_banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner_panel.offset_top = 92.0
	_banner_panel.add_theme_stylebox_override(
		"panel",
		MenuThemeScript.make_modal_panel_style(KEYCAP_BORDER, 10)
	)
	_root.add_child(_banner_panel)

	# Channel E pausing alert modal
	_alert_backdrop = ColorRect.new()
	_alert_backdrop.name = "BlockingAlertBackdrop"
	_alert_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_alert_backdrop.color = Color(0.02, 0.025, 0.05, 0.62)
	_alert_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_alert_backdrop.visible = false
	_root.add_child(_alert_backdrop)

	_alert_panel = PanelContainer.new()
	_alert_panel.name = "BlockingAlertPanel"
	_alert_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_panel.visible = false
	_alert_panel.anchor_left = 0.5
	_alert_panel.anchor_right = 0.5
	_alert_panel.anchor_top = 0.5
	_alert_panel.anchor_bottom = 0.5
	_alert_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_alert_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_alert_panel.custom_minimum_size = Vector2(560.0, 0.0)
	_alert_panel.add_theme_stylebox_override(
		"panel",
		MenuThemeScript.make_modal_panel_style(KEYCAP_BORDER, 12)
	)
	var al_margin := MarginContainer.new()
	al_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	al_margin.add_theme_constant_override("margin_left", 36)
	al_margin.add_theme_constant_override("margin_right", 36)
	al_margin.add_theme_constant_override("margin_top", 28)
	al_margin.add_theme_constant_override("margin_bottom", 24)
	_alert_panel.add_child(al_margin)

	var al_vbox := VBoxContainer.new()
	al_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	al_vbox.add_theme_constant_override("separation", 12)
	al_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	al_margin.add_child(al_vbox)

	_alert_title_lbl = Label.new()
	_alert_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_title_lbl.add_theme_font_size_override("font_size", 42)
	_alert_title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_alert_title_lbl.add_theme_constant_override("outline_size", 6)
	al_vbox.add_child(_alert_title_lbl)

	_alert_msg_lbl = Label.new()
	_alert_msg_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alert_msg_lbl.custom_minimum_size = Vector2(480.0, 0.0)
	_alert_msg_lbl.add_theme_font_size_override("font_size", 22)
	_alert_msg_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
	_alert_msg_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_alert_msg_lbl.add_theme_constant_override("outline_size", 4)
	al_vbox.add_child(_alert_msg_lbl)

	_alert_keys_panel = PanelContainer.new()
	_alert_keys_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_keys_panel.visible = false
	_alert_keys_panel.add_theme_stylebox_override(
		"panel",
		MenuThemeScript.make_panel_style(Color(0.05, 0.065, 0.11, 0.92), Color(0.38, 0.42, 0.56, 0.85), 1, 8)
	)
	var ak_margin := MarginContainer.new()
	ak_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ak_margin.add_theme_constant_override("margin_left", 18)
	ak_margin.add_theme_constant_override("margin_right", 18)
	ak_margin.add_theme_constant_override("margin_top", 10)
	ak_margin.add_theme_constant_override("margin_bottom", 10)
	_alert_keys_panel.add_child(ak_margin)

	_alert_keys_hbox = HBoxContainer.new()
	_alert_keys_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_keys_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_alert_keys_hbox.add_theme_constant_override("separation", 18)
	ak_margin.add_child(_alert_keys_hbox)
	al_vbox.add_child(_alert_keys_panel)

	_alert_dismiss_hbox = HBoxContainer.new()
	_alert_dismiss_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_dismiss_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_alert_dismiss_hbox.add_theme_constant_override("separation", 8)
	al_vbox.add_child(_alert_dismiss_hbox)

	_root.add_child(_alert_panel)


func _on_controls_changed() -> void:
	_rebuild_control_bar(false)
	if _alert_active:
		_rebuild_alert_keys()
		_rebuild_alert_dismiss_footer()
	for k in _world_callouts.keys():
		var entry: Dictionary = _world_callouts[k]
		var old_panel: Control = entry.get("panel") as Control
		if is_instance_valid(old_panel):
			old_panel.queue_free()
		var new_panel := _create_world_callout_panel(String(entry.get("text", "")), entry.get("action", &""))
		_hud_root.add_child(new_panel)
		entry["panel"] = new_panel


func _rebuild_alert_keys() -> void:
	if not is_instance_valid(_alert_keys_hbox) or not is_instance_valid(_alert_keys_panel):
		return
	for c in _alert_keys_hbox.get_children():
		c.queue_free()
	if _alert_entries.is_empty():
		_alert_keys_panel.visible = false
	else:
		_populate_entries_row(_alert_keys_hbox, _alert_entries)
		_alert_keys_panel.visible = true


func _rebuild_alert_dismiss_footer() -> void:
	if not is_instance_valid(_alert_dismiss_hbox):
		return
	for c in _alert_dismiss_hbox.get_children():
		c.queue_free()
	if _alert_dismiss_action != &"" and InputMap.has_action(_alert_dismiss_action):
		var keys := format_action_keys(_alert_dismiss_action, 1)
		var pre_lbl := Label.new()
		pre_lbl.text = "Press"
		pre_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pre_lbl.add_theme_font_size_override("font_size", 18)
		pre_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
		pre_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		pre_lbl.add_theme_constant_override("outline_size", 3)
		_alert_dismiss_hbox.add_child(pre_lbl)

		if not keys.is_empty():
			_alert_dismiss_hbox.add_child(_make_keycap_pill(keys[0]))

		var post_lbl := Label.new()
		var suffix: String = _alert_dismiss_text if not _alert_dismiss_text.is_empty() else "continue"
		post_lbl.text = "to %s" % suffix
		post_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		post_lbl.add_theme_font_size_override("font_size", 18)
		post_lbl.add_theme_color_override("font_color", KEYCAP_TEXT)
		post_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		post_lbl.add_theme_constant_override("outline_size", 3)
		_alert_dismiss_hbox.add_child(post_lbl)
	else:
		var lbl := Label.new()
		lbl.text = _alert_dismiss_text if not _alert_dismiss_text.is_empty() else "Press any key or click to continue"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", KEYCAP_TEXT)
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 3)
		_alert_dismiss_hbox.add_child(lbl)


func _rebuild_control_bar(animate_in: bool = false) -> void:
	if not is_instance_valid(_control_bar_hbox) or not is_instance_valid(_control_bar_panel):
		return
	for child in _control_bar_hbox.get_children():
		child.queue_free()

	if _active_hint_id == &"" or _active_hint_entries.is_empty():
		_control_bar_panel.visible = false
		return

	_populate_entries_row(_control_bar_hbox, _active_hint_entries)
	_control_bar_panel.reset_size()
	if animate_in:
		if _control_bar_tween != null and _control_bar_tween.is_valid():
			_control_bar_tween.kill()
		_control_bar_panel.modulate = Color(1, 1, 1, 0)
		_control_bar_panel.offset_bottom = -16.0
		_control_bar_tween = create_tween()
		_control_bar_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_control_bar_tween.set_parallel(true)
		_control_bar_tween.tween_property(_control_bar_panel, "modulate:a", 1.0, 0.18)
		_control_bar_tween.tween_property(_control_bar_panel, "offset_bottom", -26.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_control_bar_panel.modulate = Color.WHITE
		_control_bar_panel.offset_bottom = -26.0


func _populate_entries_row(target_hbox: HBoxContainer, entries: Array) -> void:
	for i in range(entries.size()):
		if i > 0:
			var sep := Label.new()
			sep.text = "·"
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep.add_theme_font_size_override("font_size", 22)
			sep.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
			target_hbox.add_child(sep)

		var item: Dictionary = entries[i]
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		target_hbox.add_child(row)

		var key_labels: Array[String] = []
		if bool(item.get("movement", false)):
			key_labels = format_movement_keys()
		elif item.has("action") and StringName(item["action"]) != &"":
			key_labels = format_action_keys(StringName(item["action"]))
		elif item.has("keys"):
			for k in item["keys"]:
				key_labels.append(String(k))

		for ki in range(key_labels.size()):
			if ki > 0:
				var slash := Label.new()
				slash.text = "/"
				slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slash.add_theme_font_size_override("font_size", 18)
				slash.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
				row.add_child(slash)
			row.add_child(_make_keycap_pill(key_labels[ki]))

		var text_str: String = String(item.get("text", ""))
		if not text_str.is_empty():
			var lbl := Label.new()
			lbl.text = text_str
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbl.add_theme_font_size_override("font_size", 22)
			lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
			lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			lbl.add_theme_constant_override("outline_size", 4)
			row.add_child(lbl)


func _make_keycap_pill(key_text: String) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = KEYCAP_BG
	style.border_color = KEYCAP_BORDER
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 3
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 5
	style.corner_radius_bottom_right = 5
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = key_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", KEYCAP_TEXT)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	pill.add_child(lbl)
	return pill


func _play_next_banner() -> void:
	if _banner_queue.is_empty():
		_banner_active = false
		if is_instance_valid(_banner_panel):
			_banner_panel.visible = false
		return

	_banner_active = true
	var data: Dictionary = _banner_queue.pop_front()
	for c in _banner_panel.get_children():
		c.queue_free()

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_banner_panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 16)
	margin.add_child(hbox)

	var icon_tex: Texture2D = data.get("icon", null) as Texture2D
	if icon_tex != null:
		var icon_frame := PanelContainer.new()
		icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_frame.custom_minimum_size = Vector2(56, 56)
		icon_frame.add_theme_stylebox_override("panel", MenuThemeScript.make_panel_style(Color(0.11, 0.13, 0.2, 1.0), KEYCAP_BORDER, 2, 6))
		var tex_rect := TextureRect.new()
		tex_rect.texture = icon_tex
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_frame.add_child(tex_rect)
		hbox.add_child(icon_frame)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	hbox.add_child(vbox)

	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 10)
	vbox.add_child(title_row)

	var title_lbl := Label.new()
	title_lbl.text = String(data.get("title", ""))
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override("font_size", 26)
	title_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
	title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	title_lbl.add_theme_constant_override("outline_size", 5)
	title_row.add_child(title_lbl)

	var action_name: StringName = data.get("action", &"")
	if action_name != &"":
		for k in format_action_keys(action_name, 1):
			title_row.add_child(_make_keycap_pill(k))

	var sub_str: String = String(data.get("subtitle", ""))
	if not sub_str.is_empty():
		var sub_lbl := Label.new()
		sub_lbl.text = sub_str
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.add_theme_font_size_override("font_size", 19)
		sub_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
		sub_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		sub_lbl.add_theme_constant_override("outline_size", 3)
		vbox.add_child(sub_lbl)

	_banner_panel.visible = true
	_banner_panel.modulate = Color(1, 1, 1, 0)
	_banner_panel.offset_top = 74.0

	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.22)
	_banner_tween.tween_property(_banner_panel, "offset_top", 94.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_banner_tween.set_parallel(false)
	_banner_tween.tween_interval(float(data.get("duration", 4.2)))
	_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.28)
	_banner_tween.tween_callback(_play_next_banner)


func _create_world_callout_panel(text: String, action_name: StringName) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(
		"panel",
		MenuThemeScript.make_glow_style(CALLOUT_BG, KEYCAP_BORDER, Color(1.0, 0.84, 0.3, 0.32), 2, 8, 6)
	)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	margin.add_child(hbox)

	if action_name != &"":
		for k in format_action_keys(action_name, 1):
			hbox.add_child(_make_keycap_pill(k))

	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", KEYCAP_TEXT)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	hbox.add_child(lbl)
	return panel


func _is_gameplay_modal_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	if tree.paused:
		return true
	for grp in [&"dialogue_ui", &"npc_intro_overlay", &"shrine_cinematic_overlay", &"zone_select_ui", &"stash_ui", &"fishing_ui", &"save_load_ui", &"settings_menu_ui"]:
		var node := tree.get_first_node_in_group(grp)
		if is_instance_valid(node):
			if node.has_method("is_open") and bool(node.call("is_open")):
				return true
			if node is CanvasItem and (node as CanvasItem).visible and (grp == &"save_load_ui" or grp == &"settings_menu_ui"):
				return true
	var cur := tree.current_scene
	if is_instance_valid(cur):
		for rel_path in [
			"UI/IrisReveal",
			"UI/PlayerMenuUI",
			"UI/DialogueUI",
			"UI/NPCIntroOverlay",
			"UI/ShrineCinematicOverlay",
			"UI/ZoneSelectUI",
			"UI/SettingsMenuUI",
			"UI/StashUI",
			"UI/SaveLoadUI",
			"UI/GemAltarUI",
			"UI/FishingUI",
		]:
			var ui_node := cur.get_node_or_null(rel_path)
			if is_instance_valid(ui_node):
				if ui_node.has_method("is_open") and bool(ui_node.call("is_open")):
					return true
				if ui_node is CanvasItem and (ui_node as CanvasItem).visible:
					return true
	return false


func _update_gameplay_visibility() -> void:
	var suppress: bool = _is_gameplay_modal_open()
	if is_instance_valid(_control_bar_panel):
		var is_fading_out: bool = _active_hint_id == &"" and _control_bar_tween != null and _control_bar_tween.is_valid()
		if is_fading_out:
			if suppress:
				_control_bar_panel.visible = false
			return
		var has_hints: bool = _active_hint_id != &"" and not _active_hint_entries.is_empty()
		var allow_in_menu: bool = bool(_active_hint_options.get("show_in_menus", false)) if has_hints else false
		_control_bar_panel.visible = has_hints and (not suppress or allow_in_menu)


func _update_world_callouts() -> void:
	if _world_callouts.is_empty():
		return
	var suppress: bool = _is_gameplay_modal_open()
	var tree := get_tree()
	var main_node := tree.current_scene if tree != null else null
	var to_remove: Array[StringName] = []

	for id in _world_callouts.keys():
		var entry: Dictionary = _world_callouts[id]
		var target_inst: Object = instance_from_id(int(entry.get("target_id", 0)))
		var panel: Control = entry.get("panel") as Control
		if not is_instance_valid(target_inst) or not (target_inst is Node2D) or not is_instance_valid(panel):
			to_remove.append(id)
			continue
		if suppress or not (target_inst as Node2D).is_visible_in_tree():
			panel.visible = false
			continue
		var ip_node: Node = (target_inst as Node).get_node_or_null("InteractPromptComponent")
		if is_instance_valid(ip_node):
			var ip_visible: bool = ip_node.has_method("is_prompt_visible") and bool(ip_node.call("is_prompt_visible"))
			var ip_in_range: bool = ip_node.has_method("is_player_in_range") and bool(ip_node.call("is_player_in_range"))
			if ip_visible or ip_in_range:
				panel.visible = false
				continue
		var world_pos: Vector2 = (target_inst as Node2D).global_position + (entry.get("offset", Vector2(0, -56)) as Vector2)
		var screen_pos: Vector2 = main_node.call("world_to_hd_screen", world_pos) if is_instance_valid(main_node) and main_node.has_method("world_to_hd_screen") else world_pos
		var vp_size := _root.get_viewport_rect().size
		var bob: float = sin(_pulse_time * 3.5) * 4.0
		var clamped := Vector2(
			clampf(screen_pos.x - panel.size.x * 0.5, 24.0, vp_size.x - panel.size.x - 24.0),
			clampf(screen_pos.y - panel.size.y + bob, 24.0, vp_size.y - panel.size.y - 24.0)
		)
		panel.position = clamped
		panel.visible = true

	for id in to_remove:
		hide_world_callout(id)


func _update_ui_highlights() -> void:
	if not is_instance_valid(_highlight_canvas):
		return
	var has_active: bool = false
	var banner_text: String = ""
	var badge_idx: int = 0

	for id in _ui_highlights.keys():
		var entry: Dictionary = _ui_highlights[id]
		var targets: Array = entry.get("targets", [])
		for raw_t in targets:
			var ctrl: Control = null
			var badge_str: String = ""
			if raw_t is Dictionary:
				ctrl = raw_t.get("control") as Control
				badge_str = String(raw_t.get("badge", ""))
			elif raw_t is Control:
				ctrl = raw_t as Control
			if is_instance_valid(ctrl) and ctrl.is_visible_in_tree():
				has_active = true
				if not badge_str.is_empty():
					var badge := _get_or_create_badge(badge_idx)
					badge_idx += 1
					var r := ctrl.get_global_rect()
					var lbl := badge.get_node("Margin/Label") as Label
					if lbl != null:
						lbl.text = badge_str
					badge.reset_size()
					badge.position = Vector2(r.position.x + (r.size.x - badge.size.x) * 0.5, r.position.y - badge.size.y - 6.0 + sin(_pulse_time * 4.5) * 3.0)
					badge.visible = true
		var b_txt := String(entry.get("banner_text", ""))
		if has_active and not b_txt.is_empty():
			banner_text = b_txt

	for i in range(badge_idx, _highlight_badge_pool.size()):
		if is_instance_valid(_highlight_badge_pool[i]):
			_highlight_badge_pool[i].visible = false

	if is_instance_valid(_highlight_banner_panel) and is_instance_valid(_highlight_banner_label):
		if has_active and not banner_text.is_empty():
			_highlight_banner_label.text = banner_text
			_highlight_banner_panel.reset_size()
			var vp_size := _root.get_viewport_rect().size
			_highlight_banner_panel.position = Vector2((vp_size.x - _highlight_banner_panel.size.x) * 0.5, vp_size.y - _highlight_banner_panel.size.y - 26.0)
			_highlight_banner_panel.visible = true
		else:
			_highlight_banner_panel.visible = false

	_highlight_canvas.visible = has_active
	if has_active:
		_highlight_canvas.queue_redraw()


func _get_or_create_badge(idx: int) -> PanelContainer:
	while _highlight_badge_pool.size() <= idx:
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", MenuThemeScript.make_glow_style(Color(0.14, 0.11, 0.05, 0.96), KEYCAP_BORDER, Color(1.0, 0.85, 0.3, 0.45), 2, 5, 6))
		var margin := MarginContainer.new()
		margin.name = "Margin"
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 8)
		margin.add_theme_constant_override("margin_right", 8)
		margin.add_theme_constant_override("margin_top", 2)
		margin.add_theme_constant_override("margin_bottom", 2)
		badge.add_child(margin)
		var lbl := Label.new()
		lbl.name = "Label"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", KEYCAP_TEXT)
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 3)
		margin.add_child(lbl)
		_root.add_child(badge)
		_highlight_badge_pool.append(badge)
	return _highlight_badge_pool[idx]


func _on_highlight_canvas_draw() -> void:
	if _ui_highlights.is_empty():
		return
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 5.0)
	var blink: float = pow(0.5 + 0.5 * sin(_pulse_time * 8.0), 1.35)

	for id in _ui_highlights.keys():
		var entry: Dictionary = _ui_highlights[id]
		var opts: Dictionary = entry.get("options", {})
		var use_blink: bool = bool(opts.get("blink", false))
		var show_arrow: bool = bool(opts.get("show_arrow", false))
		var wave: float = blink if use_blink else pulse
		var pad: float = (2.0 + wave * 3.0) if use_blink else (3.0 + pulse * 4.0)

		var targets: Array = entry.get("targets", [])
		var drawn_rects: Array[Rect2] = []
		var drawn_cols: Array[Color] = []

		for raw_t in targets:
			var ctrl: Control = null
			var col: Color = HIGHLIGHT_COLOR_DEFAULT
			if raw_t is Dictionary:
				ctrl = raw_t.get("control") as Control
				col = raw_t.get("color", HIGHLIGHT_COLOR_DEFAULT)
			elif raw_t is Control:
				ctrl = raw_t as Control
			if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
				continue
			var r := ctrl.get_global_rect().grow(pad)
			drawn_rects.append(r)
			drawn_cols.append(col)
			var glow_alpha: float = (0.10 + 0.45 * wave) if use_blink else (0.28 + 0.22 * wave)
			var ring_alpha: float = (0.20 + 0.80 * wave) if use_blink else (0.78 + 0.22 * wave)
			var glow_col := Color(col.r, col.g, col.b, glow_alpha)
			var ring_col := Color(col.r, col.g, col.b, ring_alpha)
			_highlight_canvas.draw_rect(r.grow(3.5), glow_col, false, 6.0)
			_highlight_canvas.draw_rect(r, ring_col, false, 3.0)

		if show_arrow and drawn_rects.size() >= 2:
			_draw_highlight_connector(drawn_rects[0], drawn_rects[1], drawn_cols[0], wave)


func _draw_highlight_connector(from_rect: Rect2, to_rect: Rect2, col: Color, wave: float) -> void:
	var start_center := from_rect.get_center()
	var end_center := to_rect.get_center()
	var dir := (end_center - start_center).normalized()
	if dir.length_squared() < 0.001:
		return
	var start_pt := Vector2(from_rect.position.x - 6.0, start_center.y) if end_center.x < start_center.x else Vector2(from_rect.end.x + 6.0, start_center.y)
	var end_pt := Vector2(to_rect.end.x + 8.0, end_center.y) if end_center.x < start_center.x else Vector2(to_rect.position.x - 8.0, end_center.y)
	var seg := end_pt - start_pt
	var dist := seg.length()
	if dist < 24.0:
		return
	var u := seg / dist
	var perp := Vector2(-u.y, u.x)
	var alpha: float = 0.28 + 0.65 * wave
	var line_col := Color(col.r, col.g, col.b, alpha)

	# Animated dashed guide from the item toward the target slot
	var dash_len: float = 10.0
	var gap_len: float = 8.0
	var step: float = dash_len + gap_len
	var phase: float = fmod(_pulse_time * 42.0, step)
	var t: float = phase - step
	while t < dist - 14.0:
		var a := maxf(0.0, t)
		var b := minf(dist - 12.0, t + dash_len)
		if b > a:
			_highlight_canvas.draw_line(start_pt + u * a, start_pt + u * b, line_col, 2.5, true)
		t += step

	# Arrowhead at destination slot
	var tip := end_pt
	var base := tip - u * 11.0
	_highlight_canvas.draw_line(tip, base + perp * 6.5, line_col, 3.0, true)
	_highlight_canvas.draw_line(tip, base - perp * 6.5, line_col, 3.0, true)
