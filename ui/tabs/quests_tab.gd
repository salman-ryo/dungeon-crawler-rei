extends Control
class_name QuestsTab
## Modern two-pane Quest Journal tab inside PlayerMenuUI:
## Left pane: selectable quest list cards (Active + collapsible Completed).
## Right pane: rich quest details with lore box, objective progress bars, and reward chips.

const QuestDataScript = preload("res://quests/quest_data.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const ScrollCueScript = preload("res://ui/common/scroll_cue.gd")

@onready var scroll_container: ScrollContainer = $Body/LeftPanel/LeftMargin/LeftVBox/Scroll
@onready var active_header: Label = $Body/LeftPanel/LeftMargin/LeftVBox/ActiveHeader
@onready var active_empty_label: Label = $Body/LeftPanel/LeftMargin/LeftVBox/Scroll/ListVBox/ActiveEmptyLabel
@onready var active_list: VBoxContainer = $Body/LeftPanel/LeftMargin/LeftVBox/Scroll/ListVBox/ActiveList
@onready var completed_toggle_btn: Button = $Body/LeftPanel/LeftMargin/LeftVBox/Scroll/ListVBox/CompletedToggleButton
@onready var completed_list: VBoxContainer = $Body/LeftPanel/LeftMargin/LeftVBox/Scroll/ListVBox/CompletedList
@onready var detail_vbox: VBoxContainer = $Body/DetailPanel/DetailMargin/DetailScroll/DetailVBox

var _completed_expanded: bool = false
var _selected_quest_id: StringName = &""
var _selected_is_completed: bool = false
var _selected_card_btn: Button = null
var _left_nav_controls: Array[Control] = []
var _detail_action_buttons: Array[Control] = []


func _ready() -> void:
	if is_instance_valid(completed_toggle_btn):
		MenuThemeScript.apply_button_styles(
			completed_toggle_btn,
			Color(0.085, 0.095, 0.145, 0.95),
			Color(0.24, 0.27, 0.38, 1.0),
			Color(0.13, 0.15, 0.23, 0.98),
			Color(0.42, 0.48, 0.66, 1.0),
			Color(0.075, 0.085, 0.13, 1.0),
			6,
			2,
			true
		)
		completed_toggle_btn.pressed.connect(_on_completed_toggle_pressed)
	if is_instance_valid(completed_list):
		completed_list.visible = false
	if is_instance_valid(scroll_container):
		ScrollCueScript.attach_overlay(self, scroll_container, 2.0, 4.0)

	var qm := _get_qm()
	if is_instance_valid(qm):
		qm.quest_started.connect(_on_quests_changed)
		qm.quest_updated.connect(_on_quests_changed)
		qm.quest_ready_to_turn_in.connect(_on_quests_changed)
		qm.quest_completed.connect(_on_quests_changed)
		qm.tracked_quest_changed.connect(_on_quests_changed)
	refresh()


func on_tab_selected() -> void:
	call_deferred("focus_first")


func focus_first() -> void:
	if is_instance_valid(_selected_card_btn) and UINav.is_focusable(_selected_card_btn):
		_selected_card_btn.grab_focus()
		return
	UINav.focus_first(_left_nav_controls)


func bind_player(_player: Node) -> void:
	refresh()


func refresh() -> void:
	var qm := _get_qm()
	if not is_instance_valid(qm):
		return

	_clear_container(active_list)
	_clear_container(completed_list)
	_selected_card_btn = null
	_left_nav_controls.clear()

	var active_quests: Array = qm.get_active_quests()
	var completed_quests: Array = qm.get_completed_quests()
	var tracked_id: StringName = qm.get_tracked_quest_id()

	if is_instance_valid(active_header):
		active_header.text = "ACTIVE QUESTS (%d)" % active_quests.size()
	if is_instance_valid(active_empty_label):
		active_empty_label.visible = active_quests.is_empty()

	# Ensure valid selection
	var selected_quest: QuestDataScript = _find_selected_quest(active_quests, completed_quests, tracked_id)

	for q_var in active_quests:
		var q := q_var as QuestDataScript
		if q != null:
			var is_sel: bool = (selected_quest != null and q.quest_id == selected_quest.quest_id and not _selected_is_completed)
			var card := _build_list_item(q, false, q.quest_id == tracked_id, is_sel)
			active_list.add_child(card)
			_left_nav_controls.append(card)
			if is_sel:
				_selected_card_btn = card

	if is_instance_valid(completed_toggle_btn):
		var arrow: String = "▼" if _completed_expanded else "▶"
		completed_toggle_btn.text = "%s Completed (%d)" % [arrow, completed_quests.size()]
		_left_nav_controls.append(completed_toggle_btn)

	if is_instance_valid(completed_list):
		completed_list.visible = _completed_expanded
		if _completed_expanded:
			if completed_quests.is_empty():
				var empty_lbl := Label.new()
				empty_lbl.text = "No completed quests yet."
				empty_lbl.add_theme_font_size_override("font_size", 18)
				empty_lbl.add_theme_color_override("font_color", Color(0.55, 0.58, 0.68, 1.0))
				completed_list.add_child(empty_lbl)
			else:
				for q_var in completed_quests:
					var q := q_var as QuestDataScript
					if q != null:
						var is_sel: bool = (selected_quest != null and q.quest_id == selected_quest.quest_id and _selected_is_completed)
						var card := _build_list_item(q, true, false, is_sel)
						completed_list.add_child(card)
						_left_nav_controls.append(card)
						if is_sel:
							_selected_card_btn = card

	UINav.wire_vertical_list(_left_nav_controls, false)
	UINav.connect_scroll_on_focus(scroll_container, _left_nav_controls)

	_render_details(selected_quest, _selected_is_completed, tracked_id)
	_wire_cross_pane_focus()


func _wire_cross_pane_focus() -> void:
	if _detail_action_buttons.is_empty():
		return
	UINav.wire_horizontal_list(_detail_action_buttons, false)
	var first_detail: Control = _detail_action_buttons[0]
	for ctrl in _left_nav_controls:
		if is_instance_valid(ctrl):
			ctrl.focus_neighbor_right = first_detail.get_path()
	var back_target: Control = _selected_card_btn if is_instance_valid(_selected_card_btn) else (_left_nav_controls[0] if not _left_nav_controls.is_empty() else null)
	if is_instance_valid(back_target):
		first_detail.focus_neighbor_left = back_target.get_path()


func _find_selected_quest(active_quests: Array, completed_quests: Array, tracked_id: StringName) -> QuestDataScript:
	if _selected_quest_id != &"":
		var pool: Array = completed_quests if _selected_is_completed else active_quests
		for q_var in pool:
			var q := q_var as QuestDataScript
			if q != null and q.quest_id == _selected_quest_id:
				return q

	# Fallback: tracked quest, then first active, then first completed
	if tracked_id != &"":
		for q_var in active_quests:
			var q := q_var as QuestDataScript
			if q != null and q.quest_id == tracked_id:
				_selected_quest_id = q.quest_id
				_selected_is_completed = false
				return q
	if not active_quests.is_empty():
		var q := active_quests[0] as QuestDataScript
		if q != null:
			_selected_quest_id = q.quest_id
			_selected_is_completed = false
			return q
	if not completed_quests.is_empty():
		var q := completed_quests[0] as QuestDataScript
		if q != null:
			_selected_quest_id = q.quest_id
			_selected_is_completed = true
			return q
	_selected_quest_id = &""
	return null


func _build_list_item(quest: QuestDataScript, is_completed: bool, is_tracked: bool, is_selected: bool) -> Button:
	var qm := _get_qm()
	var q_state: int = int(qm.get_quest_state(quest.quest_id)) if is_instance_valid(qm) else 0
	var is_ready: bool = (q_state == 2)
	var is_main: bool = (quest.category == 0)

	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 74)

	var bg := Color(0.11, 0.13, 0.21, 0.98) if is_selected else Color(0.075, 0.085, 0.13, 0.92)
	var border := MenuThemeScript.COLOR_ACCENT_GOLD if is_selected else Color(0.22, 0.25, 0.36, 0.9)
	MenuThemeScript.apply_button_styles(
		btn,
		bg,
		border,
		Color(0.14, 0.17, 0.27, 1.0),
		Color(0.65, 0.72, 0.92, 1.0),
		bg,
		6,
		2 if is_selected else 1,
		true
	)
	btn.pressed.connect(func() -> void:
		_selected_quest_id = quest.quest_id
		_selected_is_completed = is_completed
		refresh()
	)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	btn.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	var cat_lbl := Label.new()
	cat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat_lbl.text = "MAIN" if is_main else "SIDE"
	cat_lbl.add_theme_font_size_override("font_size", 16)
	cat_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42, 1.0) if is_main else Color(0.56, 0.82, 0.98, 1.0))
	top_row.add_child(cat_lbl)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	if is_completed:
		var done_lbl := Label.new()
		done_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		done_lbl.text = "✓ DONE"
		done_lbl.add_theme_font_size_override("font_size", 16)
		done_lbl.add_theme_color_override("font_color", Color(0.55, 0.65, 0.60, 1.0))
		top_row.add_child(done_lbl)
	elif is_ready:
		var ready_lbl := Label.new()
		ready_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ready_lbl.text = "✓ READY"
		ready_lbl.add_theme_font_size_override("font_size", 16)
		ready_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55, 1.0))
		top_row.add_child(ready_lbl)
	elif is_tracked:
		var pin_lbl := Label.new()
		pin_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pin_lbl.text = "★ PINNED"
		pin_lbl.add_theme_font_size_override("font_size", 16)
		pin_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
		top_row.add_child(pin_lbl)

	var title_lbl := Label.new()
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = quest.title
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.98, 1.0) if not is_completed else Color(0.62, 0.65, 0.72, 1.0))
	vbox.add_child(title_lbl)

	return btn


func _render_details(quest: QuestDataScript, is_completed: bool, tracked_id: StringName) -> void:
	if not is_instance_valid(detail_vbox):
		return
	_clear_container(detail_vbox)

	if quest == null:
		var empty := Label.new()
		empty.text = "Select a quest to view its details."
		empty.add_theme_font_size_override("font_size", 22)
		empty.add_theme_color_override("font_color", Color(0.6, 0.65, 0.76, 1.0))
		detail_vbox.add_child(empty)
		return

	var qm := _get_qm()
	var is_main: bool = (quest.category == 0)
	var is_tracked: bool = (quest.quest_id == tracked_id)
	var q_state: int = int(qm.get_quest_state(quest.quest_id)) if is_instance_valid(qm) else 0
	var is_ready: bool = (q_state == 2)

	# 1. Header Row: Category Pill + Title + Action Buttons
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	detail_vbox.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 6)
	header.add_child(title_col)

	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 10)
	title_col.add_child(badge_row)

	badge_row.add_child(_make_pill(
		"MAIN QUEST" if is_main else "SIDE QUEST",
		Color(0.22, 0.18, 0.08, 0.95) if is_main else Color(0.08, 0.16, 0.24, 0.95),
		Color(0.98, 0.84, 0.42, 1.0) if is_main else Color(0.56, 0.82, 0.98, 1.0)
	))
	if is_ready and not is_completed:
		badge_row.add_child(_make_pill("READY TO TURN IN", Color(0.08, 0.22, 0.12, 0.95), Color(0.45, 0.95, 0.55, 1.0)))
	elif is_completed:
		badge_row.add_child(_make_pill("COMPLETED", Color(0.12, 0.14, 0.18, 0.95), Color(0.65, 0.70, 0.78, 1.0)))

	var title_lbl := Label.new()
	title_lbl.text = quest.title
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 32)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92, 1.0))
	title_col.add_child(title_lbl)

	_detail_action_buttons.clear()
	if not is_completed:
		var btn_box := HBoxContainer.new()
		btn_box.add_theme_constant_override("separation", 10)
		btn_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		header.add_child(btn_box)

		var pin_btn := Button.new()
		pin_btn.text = "★ Pinned" if is_tracked else "Pin"
		pin_btn.custom_minimum_size = Vector2(110, 42)
		pin_btn.add_theme_font_size_override("font_size", 20)
		MenuThemeScript.apply_button_styles(
			pin_btn,
			Color(0.22, 0.18, 0.08, 1.0) if is_tracked else Color(0.13, 0.15, 0.23, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD if is_tracked else Color(0.36, 0.4, 0.54, 1.0),
			Color(0.26, 0.22, 0.1, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD,
			Color(0.1, 0.12, 0.18, 1.0),
			6, 2, true
		)
		pin_btn.pressed.connect(func() -> void:
			var mgr := _get_qm()
			if is_instance_valid(mgr):
				mgr.pin_quest(&"" if is_tracked else quest.quest_id)
		)
		btn_box.add_child(pin_btn)
		_detail_action_buttons.append(pin_btn)

		if not is_main:
			var drop_btn := Button.new()
			drop_btn.text = "Drop"
			drop_btn.custom_minimum_size = Vector2(92, 42)
			drop_btn.add_theme_font_size_override("font_size", 20)
			MenuThemeScript.apply_button_styles(
				drop_btn,
				Color(0.2, 0.09, 0.1, 1.0),
				Color(0.65, 0.3, 0.32, 1.0),
				Color(0.3, 0.12, 0.13, 1.0),
				Color(0.95, 0.45, 0.45, 1.0),
				Color(0.15, 0.07, 0.08, 1.0),
				6, 2
			)
			drop_btn.pressed.connect(func() -> void:
				var mgr := _get_qm()
				if is_instance_valid(mgr):
					mgr.abandon_quest(quest.quest_id)
			)
			btn_box.add_child(drop_btn)

	# 2. Lore / Description Card
	if not quest.description.is_empty():
		var desc_card := PanelContainer.new()
		var desc_style := MenuThemeScript.make_panel_style(Color(0.08, 0.095, 0.145, 0.95), Color(0.22, 0.25, 0.36, 1.0), 1, 4)
		desc_style.content_margin_left = 18
		desc_style.content_margin_right = 18
		desc_style.content_margin_top = 14
		desc_style.content_margin_bottom = 14
		desc_card.add_theme_stylebox_override("panel", desc_style)

		var desc_lbl := Label.new()
		desc_lbl.text = quest.description
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 22)
		desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.87, 0.94, 1.0))
		desc_card.add_child(desc_lbl)
		detail_vbox.add_child(desc_card)

	# 3. Objectives Section with Progress Bars
	var obj_header := Label.new()
	obj_header.text = "OBJECTIVES"
	obj_header.add_theme_font_size_override("font_size", 20)
	obj_header.add_theme_color_override("font_color", Color(0.72, 0.77, 0.88, 1.0))
	detail_vbox.add_child(obj_header)

	for i in range(quest.objectives.size()):
		var obj := quest.objectives[i]
		if obj == null:
			continue
		var req: int = maxi(1, obj.target_count)
		var cur: int = req if is_completed else (int(qm.get_objective_progress(quest.quest_id, obj.id)) if is_instance_valid(qm) else 0)
		var done_obj: bool = is_completed or (cur >= req)

		var obj_row := PanelContainer.new()
		var obj_style := MenuThemeScript.make_panel_style(
			Color(0.07, 0.12, 0.09, 0.9) if done_obj else Color(0.075, 0.085, 0.13, 0.95),
			Color(0.35, 0.75, 0.45, 0.8) if done_obj else Color(0.22, 0.25, 0.36, 1.0),
			1, 4
		)
		obj_style.content_margin_left = 16
		obj_style.content_margin_right = 16
		obj_style.content_margin_top = 12
		obj_style.content_margin_bottom = 12
		obj_row.add_theme_stylebox_override("panel", obj_style)

		var obj_hbox := HBoxContainer.new()
		obj_hbox.add_theme_constant_override("separation", 14)
		obj_row.add_child(obj_hbox)

		var icon_lbl := Label.new()
		icon_lbl.text = "✓" if done_obj else "◆"
		icon_lbl.add_theme_font_size_override("font_size", 22)
		icon_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55, 1.0) if done_obj else MenuThemeScript.COLOR_ACCENT_GOLD)
		obj_hbox.add_child(icon_lbl)

		var text_lbl := Label.new()
		text_lbl.text = obj.description
		text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_lbl.add_theme_font_size_override("font_size", 22)
		text_lbl.add_theme_color_override("font_color", Color(0.65, 0.92, 0.70, 1.0) if done_obj else Color(0.92, 0.94, 0.98, 1.0))
		obj_hbox.add_child(text_lbl)

		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(140, 22)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = float(req)
		bar.value = float(mini(cur, req))
		bar.show_percentage = false
		var bar_bg := StyleBoxFlat.new()
		bar_bg.bg_color = Color(0.12, 0.14, 0.2, 1.0)
		bar_bg.set_corner_radius_all(3)
		var bar_fill := StyleBoxFlat.new()
		bar_fill.bg_color = Color(0.42, 0.88, 0.52, 1.0) if done_obj else Color(0.92, 0.76, 0.32, 1.0)
		bar_fill.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("background", bar_bg)
		bar.add_theme_stylebox_override("fill", bar_fill)
		obj_hbox.add_child(bar)

		var count_lbl := Label.new()
		count_lbl.text = "%d / %d" % [mini(cur, req), req]
		count_lbl.custom_minimum_size = Vector2(64, 0)
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_lbl.add_theme_font_size_override("font_size", 20)
		count_lbl.add_theme_color_override("font_color", Color(0.65, 0.92, 0.70, 1.0) if done_obj else Color(0.86, 0.88, 0.94, 1.0))
		obj_hbox.add_child(count_lbl)

		detail_vbox.add_child(obj_row)

	# 4. Rewards & Turn-In Chips
	var rew_header := Label.new()
	rew_header.text = "REWARDS"
	rew_header.add_theme_font_size_override("font_size", 20)
	rew_header.add_theme_color_override("font_color", Color(0.72, 0.77, 0.88, 1.0))
	detail_vbox.add_child(rew_header)

	var chips_flow := HFlowContainer.new()
	chips_flow.add_theme_constant_override("h_separation", 10)
	chips_flow.add_theme_constant_override("v_separation", 10)
	detail_vbox.add_child(chips_flow)

	for rew in quest.rewards:
		if rew == null:
			continue
		var rew_text: String = rew.get_display_text()
		if rew_text.is_empty():
			continue
		var pill_bg := Color(0.16, 0.14, 0.22, 0.95)
		var pill_col := Color(0.88, 0.78, 1.0, 1.0)
		if rew_text.contains("XP"):
			pill_bg = Color(0.09, 0.14, 0.24, 0.95)
			pill_col = Color(0.55, 0.84, 1.0, 1.0)
		elif rew_text.contains("Gold"):
			pill_bg = Color(0.20, 0.16, 0.07, 0.95)
			pill_col = Color(0.98, 0.84, 0.42, 1.0)
		elif rew_text.contains("Skill"):
			pill_bg = Color(0.10, 0.20, 0.14, 0.95)
			pill_col = Color(0.55, 0.96, 0.68, 1.0)
		chips_flow.add_child(_make_pill(rew_text, pill_bg, pill_col))

	if not is_completed and quest.turn_in_npc_id != &"":
		var turn_in_name: String = String(quest.turn_in_npc_id).replace("_", " ").capitalize()
		chips_flow.add_child(_make_pill("Turn in: %s" % turn_in_name, Color(0.08, 0.12, 0.18, 0.95), Color(0.62, 0.88, 1.0, 1.0)))


func _make_pill(text: String, bg: Color, border_and_text: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	var style := MenuThemeScript.make_panel_style(bg, border_and_text, 1, 4)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	pill.add_theme_stylebox_override("panel", style)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", border_and_text)
	pill.add_child(lbl)
	return pill


func _on_completed_toggle_pressed() -> void:
	_completed_expanded = not _completed_expanded
	refresh()


func _on_quests_changed(_arg1: Variant = null, _arg2: Variant = null) -> void:
	refresh()


func _clear_container(container: Node) -> void:
	if not is_instance_valid(container):
		return
	for child in container.get_children():
		child.queue_free()


func _get_qm() -> Node:
	return get_node_or_null("/root/QuestManager")
