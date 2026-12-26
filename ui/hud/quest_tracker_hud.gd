extends Control
class_name QuestTrackerHUD
## Compact right-side HUD tracker displaying the currently pinned quest's title
## and live objective counts, plus a brief reward toast on quest completion.

const QuestDataScript = preload("res://quests/quest_data.gd")

@onready var tracker_panel: PanelContainer = $TrackerPanel
@onready var title_label: Label = $TrackerPanel/Margin/VBox/TitleLabel
@onready var objectives_box: VBoxContainer = $TrackerPanel/Margin/VBox/ObjectivesBox
@onready var toast_panel: PanelContainer = $ToastPanel
@onready var toast_label: Label = $ToastPanel/Margin/ToastLabel

var _dialogue_hidden: bool = false
var _toast_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(toast_panel):
		toast_panel.visible = false
	var qm := _get_qm()
	if is_instance_valid(qm):
		qm.quest_started.connect(_on_quest_changed)
		qm.quest_updated.connect(_on_quest_changed)
		qm.quest_ready_to_turn_in.connect(_on_quest_changed)
		qm.quest_completed.connect(_on_quest_changed)
		qm.tracked_quest_changed.connect(_on_quest_changed)
		if qm.has_signal("reward_toast_requested"):
			qm.reward_toast_requested.connect(_on_reward_toast_requested)
	if is_instance_valid(SettingsManager):
		SettingsManager.settings_changed.connect(_on_setting_changed)
	refresh()


func _on_setting_changed(section: String, key: String, _value: Variant) -> void:
	if section == "gameplay" and key == "show_quest_tracker":
		refresh()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and is_instance_valid(toast_panel):
			toast_panel.visible = false


func set_dialogue_hidden(hidden: bool) -> void:
	_dialogue_hidden = hidden
	refresh()


func refresh() -> void:
	if not is_instance_valid(tracker_panel):
		return
	if _dialogue_hidden:
		tracker_panel.visible = false
		_position_toast_panel()
		return
	if is_instance_valid(SettingsManager) and not bool(SettingsManager.get_value("gameplay", "show_quest_tracker", true)):
		tracker_panel.visible = false
		_position_toast_panel()
		return

	var qm := _get_qm()
	if not is_instance_valid(qm):
		tracker_panel.visible = false
		_position_toast_panel()
		return

	var tracked_id: StringName = qm.get_tracked_quest_id()
	if tracked_id == &"":
		tracker_panel.visible = false
		_position_toast_panel()
		return

	var quest: QuestDataScript = qm.get_quest(tracked_id) as QuestDataScript
	var q_state: int = int(qm.get_quest_state(tracked_id))
	if quest == null or (q_state != 1 and q_state != 2):
		tracker_panel.visible = false
		_position_toast_panel()
		return

	tracker_panel.visible = true
	title_label.text = quest.title
	title_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.90, 0.35, 1.0) if q_state == 2 else Color(0.96, 0.83, 0.47, 1.0)
	)

	for child in objectives_box.get_children():
		child.queue_free()

	if q_state == 2:
		var ready_lbl := Label.new()
		var turn_in_id: StringName = quest.turn_in_npc_id if quest.turn_in_npc_id != &"" else quest.giver_npc_id
		var npc_label: String = str(qm.get_npc_display_name(turn_in_id)) if qm.has_method("get_npc_display_name") else ""
		ready_lbl.text = ("✓ Return to %s!" % npc_label) if not npc_label.is_empty() else "✓ Ready to turn in!"
		ready_lbl.add_theme_font_size_override("font_size", 16)
		ready_lbl.add_theme_color_override("font_color", Color(0.62, 0.94, 0.65, 1.0))
		objectives_box.add_child(ready_lbl)
		call_deferred("_position_toast_panel")
		return

	for obj in quest.objectives:
		if obj == null:
			continue
		var cur: int = int(qm.get_objective_progress(tracked_id, obj.id))
		var lbl := Label.new()
		var done: bool = obj.is_complete(cur)
		lbl.text = ("✓ " if done else "• ") + obj.get_progress_text(cur)
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override(
			"font_color",
			Color(0.55, 0.90, 0.62, 1.0) if done else Color(0.88, 0.91, 0.98, 1.0)
		)
		objectives_box.add_child(lbl)
	call_deferred("_position_toast_panel")


func _on_quest_changed(_quest_id: StringName) -> void:
	refresh()


func _on_reward_toast_requested(reward_labels: Array[String]) -> void:
	if reward_labels.is_empty() or not is_instance_valid(toast_panel) or not is_instance_valid(toast_label):
		return
	toast_label.text = "★ Quest Complete! " + ", ".join(reward_labels)
	toast_panel.reset_size()
	toast_panel.visible = true
	_toast_timer = 3.5
	call_deferred("_position_toast_panel")


func _position_toast_panel() -> void:
	if not is_instance_valid(toast_panel):
		return
	var top_y: float = 0.0
	if is_instance_valid(tracker_panel) and tracker_panel.visible:
		tracker_panel.reset_size()
		top_y = tracker_panel.position.y + tracker_panel.size.y + 10.0
	var min_sz: Vector2 = toast_panel.get_combined_minimum_size()
	toast_panel.offset_left = -min_sz.x
	toast_panel.offset_right = 0.0
	toast_panel.offset_top = top_y
	toast_panel.offset_bottom = top_y + min_sz.y


func _get_qm() -> Node:
	return get_node_or_null("/root/QuestManager")
