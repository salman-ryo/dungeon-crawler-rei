extends Node
## Global reusable HD UI prompt, live InputMap keycap hint, skill/milestone unlock banner,
## world-tracked callout, and UI spotlight highlight system.
## Any gameplay or UI system can display cohesive prompts without building custom widgets.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")

signal blocking_alert_closed(id: StringName)
signal control_hint_completed(id: StringName)

const LAYER_ORDER: int = 25
const KEYCAP_BG := Color(0.14, 0.16, 0.24, 0.96)
const KEYCAP_BORDER := Color(0.98, 0.84, 0.42, 0.95)
const KEYCAP_TEXT := Color(1.0, 0.93, 0.58, 1.0)
const KEYCAP_GREEN_BG := Color(0.10, 0.30, 0.17, 0.98)
const KEYCAP_GREEN_BORDER := Color(0.34, 0.95, 0.52, 1.0)
const KEYCAP_GREEN_TEXT := Color(0.68, 1.0, 0.76, 1.0)
const CALLOUT_BG := Color(0.08, 0.10, 0.16, 0.94)
const HIGHLIGHT_COLOR_DEFAULT := Color(1.0, 0.86, 0.34, 1.0)

var _canvas: CanvasLayer = null
var _root: Control = null

# Channel A: Control Hints (id -> { "entries": Array, "options": Dictionary })
var _control_hints: Dictionary = {}
var _control_order: Array[StringName] = []
var _control_bar_panel: PanelContainer = null
var _control_bar_hbox: HBoxContainer = null
var _control_key_groups: Array[Dictionary] = [] # [{ "actions": Array[StringName], "pills": Array[PanelContainer], "done": bool }]
var _control_active_id: StringName = &""
var _control_completing: bool = false
var _control_pause_active: bool = false
var _control_fade_tween: Tween = null
var _paused_player_id: int = 0
var _paused_player_prev_mode: int = Node.PROCESS_MODE_INHERIT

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
var _alert_hint_lbl: Label = null
var _alert_active: bool = false
var _alert_id: StringName = &""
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
# PUBLIC API — Channel A: Live Control Hints
# ==============================================================================

func show_control_hint(id: StringName, entries: Array, options: Dictionary = {}) -> void:
	if id == &"":
		return
	if _control_fade_tween != null and _control_fade_tween.is_valid():
		_control_fade_tween.kill()
		_control_fade_tween = null
	_control_completing = false
	_control_hints[id] = {
		"entries": entries.duplicate(true),
		"options": options.duplicate(true),
	}
	_control_order.erase(id)
	_control_order.append(id)
	_rebuild_control_bar()


func hide_control_hint(id: StringName) -> void:
	if not _control_hints.has(id):
		return
	if _control_active_id == id:
		_release_control_pause()
		_control_completing = false
	_control_hints.erase(id)
	_control_order.erase(id)
	_rebuild_control_bar()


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
	_root.add_child(panel)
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
	_release_control_pause()
	_control_completing = false
	_control_active_id = &""
	_control_key_groups.clear()
	_control_hints.clear()
	_control_order.clear()
	_rebuild_control_bar()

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
	dismiss_text: String = "Press any key or click to continue",
	title_color: Color = Color(1.0, 0.86, 0.36, 1.0)
) -> void:
	if _alert_active:
		_dismiss_blocking_alert()
	_alert_id = id
	_alert_active = true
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
	if is_instance_valid(_alert_hint_lbl):
		_alert_hint_lbl.text = dismiss_text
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
		return

	if not _control_key_groups.is_empty() and not _control_completing and is_instance_valid(_control_bar_panel) and _control_bar_panel.visible:
		_handle_control_hint_input(event)


func _dismiss_blocking_alert() -> void:
	if not _alert_active:
		return
	var closed_id: StringName = _alert_id
	_alert_active = false
	_alert_id = &""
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
	_canvas = CanvasLayer.new()
	_canvas.name = "PromptManagerCanvas"
	_canvas.layer = LAYER_ORDER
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

	# Channel A control hint bar (bottom-center above SkillHotbar)
	_control_bar_panel = PanelContainer.new()
	_control_bar_panel.name = "ControlHintBar"
	_control_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_control_bar_panel.visible = false
	_control_bar_panel.anchor_left = 0.5
	_control_bar_panel.anchor_right = 0.5
	_control_bar_panel.anchor_top = 1.0
	_control_bar_panel.anchor_bottom = 1.0
	_control_bar_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_control_bar_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_control_bar_panel.offset_top = -188.0
	_control_bar_panel.offset_bottom = -132.0
	_control_bar_panel.add_theme_stylebox_override(
		"panel",
		MenuThemeScript.make_glow_style(Color(0.06, 0.075, 0.12, 0.90), Color(0.45, 0.50, 0.66, 0.95), Color(0, 0, 0, 0.45), 2, 10, 8)
	)
	var cb_margin := MarginContainer.new()
	cb_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb_margin.add_theme_constant_override("margin_left", 22)
	cb_margin.add_theme_constant_override("margin_right", 22)
	cb_margin.add_theme_constant_override("margin_top", 10)
	cb_margin.add_theme_constant_override("margin_bottom", 10)
	_control_bar_panel.add_child(cb_margin)
	_control_bar_hbox = HBoxContainer.new()
	_control_bar_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_control_bar_hbox.add_theme_constant_override("separation", 20)
	_control_bar_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cb_margin.add_child(_control_bar_hbox)
	_root.add_child(_control_bar_panel)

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

	_alert_hint_lbl = Label.new()
	_alert_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_hint_lbl.add_theme_font_size_override("font_size", 18)
	_alert_hint_lbl.add_theme_color_override("font_color", KEYCAP_TEXT)
	_alert_hint_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_alert_hint_lbl.add_theme_constant_override("outline_size", 3)
	al_vbox.add_child(_alert_hint_lbl)

	_root.add_child(_alert_panel)


func _on_controls_changed() -> void:
	_rebuild_control_bar()
	for k in _world_callouts.keys():
		var entry: Dictionary = _world_callouts[k]
		var old_panel: Control = entry.get("panel") as Control
		if is_instance_valid(old_panel):
			old_panel.queue_free()
		var new_panel := _create_world_callout_panel(String(entry.get("text", "")), entry.get("action", &""))
		_root.add_child(new_panel)
		entry["panel"] = new_panel


func _rebuild_control_bar() -> void:
	if not is_instance_valid(_control_bar_hbox) or not is_instance_valid(_control_bar_panel):
		return
	for child in _control_bar_hbox.get_children():
		child.queue_free()
	_control_key_groups.clear()

	if _control_order.is_empty():
		_control_active_id = &""
		_release_control_pause()
		_control_bar_panel.visible = false
		return

	var active_id: StringName = _control_order[_control_order.size() - 1]
	_control_active_id = active_id
	var data: Dictionary = _control_hints.get(active_id, {})
	var entries: Array = data.get("entries", [])
	var opts: Dictionary = data.get("options", {})
	if entries.is_empty():
		_release_control_pause()
		_control_bar_panel.visible = false
		return

	_control_bar_panel.modulate = Color.WHITE

	for i in range(entries.size()):
		if i > 0:
			var sep := Label.new()
			sep.text = "·"
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep.add_theme_font_size_override("font_size", 22)
			sep.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
			_control_bar_hbox.add_child(sep)

		var item: Dictionary = entries[i]
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		_control_bar_hbox.add_child(row)

		if bool(item.get("movement", false)):
			var move_actions: Array[StringName] = [&"move_up", &"move_left", &"move_down", &"move_right"]
			var fallback_labels: Array[String] = ["W", "A", "S", "D"]
			for mi in range(move_actions.size()):
				var act: StringName = move_actions[mi]
				var keys: Array[String] = format_action_keys(act, 1)
				var klbl: String = keys[0] if not keys.is_empty() else fallback_labels[mi]
				var pill := _make_keycap_pill(klbl)
				row.add_child(pill)
				_control_key_groups.append({
					"actions": [act],
					"pills": [pill],
					"done": false,
				})
		elif item.has("action") and StringName(item["action"]) != &"":
			var act: StringName = StringName(item["action"])
			var key_labels: Array[String] = format_action_keys(act)
			var group_pills: Array[PanelContainer] = []
			for ki in range(key_labels.size()):
				if ki > 0:
					var slash := Label.new()
					slash.text = "/"
					slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
					slash.add_theme_font_size_override("font_size", 18)
					slash.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
					row.add_child(slash)
				var pill := _make_keycap_pill(key_labels[ki])
				row.add_child(pill)
				group_pills.append(pill)
			if not group_pills.is_empty():
				_control_key_groups.append({
					"actions": [act],
					"pills": group_pills,
					"done": false,
				})
		elif item.has("keys"):
			for k in item["keys"]:
				row.add_child(_make_keycap_pill(String(k)))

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

	if bool(opts.get("auto_pause", true)) and not _control_key_groups.is_empty() and not _is_gameplay_modal_open():
		_acquire_control_pause()
	else:
		_release_control_pause()


func _acquire_control_pause() -> void:
	if _control_pause_active:
		return
	var tree := get_tree()
	if tree == null:
		return
	_control_pause_active = true
	tree.paused = true
	var player := tree.get_first_node_in_group(&"player")
	if is_instance_valid(player):
		_paused_player_id = player.get_instance_id()
		_paused_player_prev_mode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_ALWAYS


func _release_control_pause() -> void:
	if not _control_pause_active:
		return
	_control_pause_active = false
	if _paused_player_id != 0:
		var p_inst := instance_from_id(_paused_player_id)
		if is_instance_valid(p_inst) and p_inst is Node:
			(p_inst as Node).process_mode = _paused_player_prev_mode as Node.ProcessMode
		_paused_player_id = 0
	var tree := get_tree()
	if tree != null and not _alert_active:
		tree.paused = false


func _handle_control_hint_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	var any_newly_completed: bool = false
	for grp in _control_key_groups:
		if bool(grp.get("done", false)):
			continue
		var actions: Array = grp.get("actions", [])
		for act in actions:
			if event.is_action_pressed(act):
				grp["done"] = true
				any_newly_completed = true
				_turn_pills_green(grp.get("pills", []))
				break

	if not any_newly_completed:
		return

	var all_done: bool = true
	for grp in _control_key_groups:
		if not bool(grp.get("done", false)):
			all_done = false
			break

	if all_done:
		_begin_control_hint_close()


func _turn_pills_green(pills: Array) -> void:
	for p in pills:
		var pill := p as PanelContainer
		if not is_instance_valid(pill):
			continue
		var style := StyleBoxFlat.new()
		style.bg_color = KEYCAP_GREEN_BG
		style.border_color = KEYCAP_GREEN_BORDER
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
		var lbl := pill.get_child(0) as Label if pill.get_child_count() > 0 else null
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", KEYCAP_GREEN_TEXT)
		pill.pivot_offset = pill.size * 0.5
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(pill, "scale", Vector2(1.16, 1.16), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(pill, "scale", Vector2.ONE, 0.12)


func _begin_control_hint_close() -> void:
	if _control_completing:
		return
	_control_completing = true
	var completed_id: StringName = _control_active_id
	_release_control_pause()

	if _control_fade_tween != null and _control_fade_tween.is_valid():
		_control_fade_tween.kill()
	_control_fade_tween = create_tween()
	_control_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_control_fade_tween.tween_interval(0.45)
	_control_fade_tween.tween_property(_control_bar_panel, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_control_fade_tween.tween_callback(func() -> void:
		_control_completing = false
		if _control_active_id == completed_id:
			hide_control_hint(completed_id)
		control_hint_completed.emit(completed_id)
	)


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
	for grp in [&"dialogue_ui", &"npc_intro_overlay", &"shrine_cinematic_overlay", &"zone_select_ui", &"stash_ui", &"fishing_ui", &"save_load_ui", &"settings_menu_ui"]:
		var node := tree.get_first_node_in_group(grp)
		if is_instance_valid(node):
			if node.has_method("is_open") and bool(node.call("is_open")):
				return true
			if node is CanvasItem and (node as CanvasItem).visible and (grp == &"save_load_ui" or grp == &"settings_menu_ui"):
				return true
	var cur := tree.current_scene
	if is_instance_valid(cur):
		var iris := cur.get_node_or_null("UI/IrisReveal") as CanvasItem
		if is_instance_valid(iris) and iris.visible:
			return true
		var pmenu := cur.get_node_or_null("UI/PlayerMenuUI") as CanvasItem
		if is_instance_valid(pmenu) and pmenu.visible:
			return true
	return false


func _update_gameplay_visibility() -> void:
	var suppress: bool = _is_gameplay_modal_open()
	if is_instance_valid(_control_bar_panel):
		var has_hints: bool = not _control_order.is_empty()
		var allow_in_menu: bool = false
		if has_hints:
			var top_id: StringName = _control_order[_control_order.size() - 1]
			var opts: Dictionary = _control_hints.get(top_id, {}).get("options", {})
			allow_in_menu = bool(opts.get("show_in_menus", false))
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
	var pad: float = 3.0 + pulse * 4.0

	for id in _ui_highlights.keys():
		var entry: Dictionary = _ui_highlights[id]
		var targets: Array = entry.get("targets", [])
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
			var glow_col := Color(col.r, col.g, col.b, 0.28 + 0.22 * pulse)
			var ring_col := Color(col.r, col.g, col.b, 0.78 + 0.22 * pulse)
			_highlight_canvas.draw_rect(r.grow(3.0), glow_col, false, 6.0)
			_highlight_canvas.draw_rect(r, ring_col, false, 3.0)
