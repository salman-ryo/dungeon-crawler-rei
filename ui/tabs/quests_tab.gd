extends Control
class_name QuestsTab
## [Q] Quests journal tab inside PlayerMenuUI showing Active Quests by default,
## a collapsible Completed Quests section (collapsed by default), and HUD tracking pins.

const QuestDataScript = preload("res://quests/quest_data.gd")
const MenuThemeScript = preload("res://ui/player_menu_theme.gd")
const ScrollCueScript = preload("res://ui/scroll_cue.gd")

@onready var scroll_container: ScrollContainer = $Scroll

@onready var active_header: Label = $Scroll/ContentMargin/ContentVBox/ActiveHeader
@onready var active_empty_label: Label = $Scroll/ContentMargin/ContentVBox/ActiveEmptyLabel
@onready var active_list: VBoxContainer = $Scroll/ContentMargin/ContentVBox/ActiveList
@onready var completed_toggle_btn: Button = $Scroll/ContentMargin/ContentVBox/CompletedToggleButton
@onready var completed_list: VBoxContainer = $Scroll/ContentMargin/ContentVBox/CompletedList

var _completed_expanded: bool = false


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
			2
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


func bind_player(_player: Node) -> void:
	refresh()


func refresh() -> void:
	var qm := _get_qm()
	if not is_instance_valid(qm):
		return

	_clear_container(active_list)
	_clear_container(completed_list)

	var active_quests: Array = qm.get_active_quests()
	var completed_quests: Array = qm.get_completed_quests()
	var tracked_id: StringName = qm.get_tracked_quest_id()

	if is_instance_valid(active_header):
		active_header.text = "ACTIVE QUESTS (%d)" % active_quests.size()
	if is_instance_valid(active_empty_label):
		active_empty_label.visible = active_quests.is_empty()

	for q_var in active_quests:
		var q := q_var as QuestDataScript
		if q != null:
			active_list.add_child(_build_quest_card(q, false, q.quest_id == tracked_id))

	if is_instance_valid(completed_toggle_btn):
		var arrow: String = "▼" if _completed_expanded else "▶"
		completed_toggle_btn.text = "%s Completed Quests (%d)" % [arrow, completed_quests.size()]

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
						completed_list.add_child(_build_quest_card(q, true, false))


func _build_quest_card(quest: QuestDataScript, is_completed: bool, is_tracked: bool) -> PanelContainer:
	var qm := _get_qm()
	var q_state: int = int(qm.get_quest_state(quest.quest_id)) if is_instance_valid(qm) else 0
	var is_ready: bool = (q_state == 2) # READY_TO_TURN_IN

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	var bg := Color(0.06, 0.072, 0.115, 0.96) if not is_completed else Color(0.055, 0.062, 0.095, 0.85)
	var border := Color(0.28, 0.32, 0.44, 1.0)
	if is_ready:
		border = MenuThemeScript.COLOR_ACCENT_GOLD
	elif is_tracked:
		border = Color(0.84, 0.71, 0.42, 0.95)
	var style := MenuThemeScript.make_panel_style(bg, border, 1, 2)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	# Header row: badge + title + actions
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	vbox.add_child(header)

	var badge := Label.new()
	var is_main: bool = (quest.category == QuestDataScript.Category.MAIN)
	badge.text = "[MAIN]" if is_main else "[SIDE]"
	badge.add_theme_font_size_override("font_size", 18)
	badge.add_theme_color_override(
		"font_color",
		Color(1.0, 0.86, 0.25, 1.0) if is_main else Color(0.88, 0.62, 0.28, 1.0)
	)
	header.add_child(badge)

	var title_lbl := Label.new()
	title_lbl.text = quest.title
	title_lbl.tooltip_text = quest.title
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override(
		"font_color",
		Color(0.96, 0.94, 0.86, 1.0) if not is_completed else Color(0.68, 0.72, 0.8, 1.0)
	)
	header.add_child(title_lbl)

	if not is_completed:
		if is_ready:
			var ready_lbl := Label.new()
			ready_lbl.text = "TURN IN"
			ready_lbl.add_theme_font_size_override("font_size", 16)
			ready_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35, 1.0))
			header.add_child(ready_lbl)

		var pin_btn := Button.new()
		pin_btn.text = "Pinned" if is_tracked else "Pin"
		pin_btn.add_theme_font_size_override("font_size", 18)
		pin_btn.custom_minimum_size = Vector2(36, 14)
		if is_tracked:
			MenuThemeScript.apply_button_styles(
				pin_btn,
				Color(0.22, 0.19, 0.1, 1.0),
				MenuThemeScript.COLOR_ACCENT_GOLD_DIM,
				Color(0.28, 0.24, 0.12, 1.0),
				MenuThemeScript.COLOR_ACCENT_GOLD,
				Color(0.18, 0.15, 0.08, 1.0),
				4,
				1
			)
			pin_btn.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
		else:
			MenuThemeScript.apply_button_styles(pin_btn, MenuThemeScript.COLOR_BTN_BG, MenuThemeScript.COLOR_BTN_BORDER, MenuThemeScript.COLOR_BTN_BG_HOVER, MenuThemeScript.COLOR_BTN_BORDER_HOVER, MenuThemeScript.COLOR_BTN_BG_PRESSED, 4, 1)
		pin_btn.pressed.connect(_on_pin_pressed.bind(quest.quest_id, is_tracked))
		header.add_child(pin_btn)

		if not is_main:
			var abandon_btn := Button.new()
			abandon_btn.text = "Drop"
			abandon_btn.add_theme_font_size_override("font_size", 18)
			abandon_btn.custom_minimum_size = Vector2(30, 14)
			MenuThemeScript.apply_button_styles(
				abandon_btn,
				Color(0.14, 0.1, 0.12, 1.0),
				Color(0.42, 0.26, 0.3, 1.0),
				Color(0.25, 0.13, 0.16, 1.0),
				Color(0.84, 0.42, 0.46, 1.0),
				Color(0.12, 0.08, 0.1, 1.0),
				4,
				1
			)
			abandon_btn.pressed.connect(_on_abandon_pressed.bind(quest.quest_id))
			header.add_child(abandon_btn)

	if not quest.description.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.text = quest.description
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 18)
		desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.8, 0.9, 1.0))
		vbox.add_child(desc_lbl)

	# Objectives
	for obj in quest.objectives:
		if obj == null:
			continue
		var cur: int = int(qm.get_objective_progress(quest.quest_id, obj.id)) if is_instance_valid(qm) else 0
		if is_completed:
			cur = obj.target_count
		var obj_lbl := Label.new()
		var done: bool = obj.is_complete(cur)
		obj_lbl.text = ("✓ " if done else "• ") + obj.get_progress_text(cur)
		obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		obj_lbl.add_theme_font_size_override("font_size", 18)
		obj_lbl.add_theme_color_override(
			"font_color",
			Color(0.55, 0.9, 0.62, 1.0) if done else Color(0.9, 0.92, 0.98, 1.0)
		)
		vbox.add_child(obj_lbl)

	# Reward preview
	var reward_texts: Array[String] = []
	for rew in quest.rewards:
		if rew != null:
			var t: String = rew.get_display_text()
			if not t.is_empty():
				reward_texts.append(t)
	if not reward_texts.is_empty():
		var rew_lbl := Label.new()
		rew_lbl.text = "Rewards: " + ", ".join(reward_texts)
		rew_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rew_lbl.add_theme_font_size_override("font_size", 18)
		rew_lbl.add_theme_color_override("font_color", Color(0.94, 0.82, 0.44, 1.0))
		vbox.add_child(rew_lbl)

	if not is_completed and is_instance_valid(qm) and qm.has_method("get_npc_display_name"):
		var turn_in_id: StringName = quest.turn_in_npc_id if quest.turn_in_npc_id != &"" else quest.giver_npc_id
		var npc_label: String = str(qm.get_npc_display_name(turn_in_id))
		if not npc_label.is_empty():
			var turn_lbl := Label.new()
			turn_lbl.text = ("Return to: " if is_ready else "Turn in: ") + npc_label
			turn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			turn_lbl.add_theme_font_size_override("font_size", 18)
			turn_lbl.add_theme_color_override("font_color", Color(0.66, 0.86, 0.96, 1.0))
			vbox.add_child(turn_lbl)

	return card


func _on_pin_pressed(quest_id: StringName, currently_tracked: bool) -> void:
	var qm := _get_qm()
	if not is_instance_valid(qm):
		return
	qm.set_tracked_quest(&"" if currently_tracked else quest_id)


func _on_abandon_pressed(quest_id: StringName) -> void:
	var qm := _get_qm()
	if is_instance_valid(qm) and qm.has_method("abandon_quest"):
		qm.abandon_quest(quest_id)


func _on_completed_toggle_pressed() -> void:
	_completed_expanded = not _completed_expanded
	refresh()


func _on_quests_changed(_quest_id: StringName) -> void:
	refresh()


func _clear_container(box: Control) -> void:
	if not is_instance_valid(box):
		return
	for child in box.get_children():
		child.queue_free()


func _get_qm() -> Node:
	return get_node_or_null("/root/QuestManager")
