extends Control
class_name SkillTreeUI
## Toggleable pixel-art Skill Tree and Hotbar Slot Assignment UI for 639x270 viewport.

const PlayerScript = preload("res://scripts/player/player.gd")
const PlayerProgression = preload("res://scripts/player/player_progression.gd")
const PlayerSkills = preload("res://scripts/player/player_skills.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillDatabase = preload("res://scripts/skills/skill_database.gd")

signal visibility_toggled(is_open: bool)

@onready var sp_summary_label: Label = $Panel/Margin/RootVBox/Header/SPSummaryLabel
@onready var close_button: Button = $Panel/Margin/RootVBox/Header/CloseButton
@onready var tree_scroll: ScrollContainer = $Panel/Margin/RootVBox/Body/TreePanel/TreeMargin/TreeScroll
@onready var branches_row: HBoxContainer = $Panel/Margin/RootVBox/Body/TreePanel/TreeMargin/TreeScroll/BranchesRow

@onready var detail_title: Label = $Panel/Margin/RootVBox/Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailTitle
@onready var detail_meta: Label = $Panel/Margin/RootVBox/Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailMeta
@onready var detail_desc: Label = $Panel/Margin/RootVBox/Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailDesc
@onready var learn_button: Button = $Panel/Margin/RootVBox/Body/DetailsPanel/DetailsMargin/DetailsVBox/LearnButton
@onready var assign_label: Label = $Panel/Margin/RootVBox/Body/DetailsPanel/DetailsMargin/DetailsVBox/AssignLabel
@onready var slot_grid: GridContainer = $Panel/Margin/RootVBox/Body/DetailsPanel/DetailsMargin/DetailsVBox/SlotGrid

var _player: PlayerScript = null
var _progression: PlayerProgression = null
var _skills: PlayerSkills = null

var _node_buttons: Dictionary = {}
var _node_styles: Dictionary = {}
var _slot_buttons: Array[Button] = []
var _selected_skill_id: StringName = &"dash"


func _ready() -> void:
	visible = false
	close_button.pressed.connect(close)
	learn_button.pressed.connect(_on_learn_pressed)
	_build_tree_columns()
	_build_slot_buttons()


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_progression = _player.progression
	_skills = _player.skills

	if is_instance_valid(_progression):
		_progression.skill_points_changed.connect(_on_state_changed)
		_progression.level_up.connect(_on_level_up)
	if is_instance_valid(_skills):
		_skills.skills_changed.connect(refresh)
		_skills.slots_changed.connect(refresh)

	refresh()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	if visible:
		return
	visible = true
	refresh()
	call_deferred("_scroll_to_bottom")
	visibility_toggled.emit(true)


func _scroll_to_bottom() -> void:
	if is_instance_valid(tree_scroll):
		var v_bar := tree_scroll.get_v_scroll_bar()
		if v_bar != null:
			tree_scroll.scroll_vertical = int(v_bar.max_value)


func close() -> void:
	if not visible:
		return
	visible = false
	visibility_toggled.emit(false)


func refresh() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_skills):
		return

	var lv: int = _progression.level if is_instance_valid(_progression) else 1
	var sp: int = _progression.skill_points if is_instance_valid(_progression) else 0
	sp_summary_label.text = "LV %d  |  SP: %d" % [lv, sp]

	_refresh_tree_nodes()
	_refresh_details()


func _build_tree_columns() -> void:
	for child in branches_row.get_children():
		child.queue_free()
	_node_buttons.clear()
	_node_styles.clear()

	var branches: Array[int] = [
		SkillData.Branch.MOBILITY,
		SkillData.Branch.BLADE_ARTS,
		SkillData.Branch.ARCANE_GRIT,
	]

	for branch in branches:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 5)

		var header := Label.new()
		header.text = SkillData.get_branch_label(branch)
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.add_theme_font_size_override("font_size", 8)
		header.add_theme_color_override("font_color", Color(0.86, 0.88, 0.98, 1.0))
		col.add_child(header)

		var branch_skills: Array[SkillData] = SkillDatabase.get_skills_for_branch(branch)
		branch_skills.reverse()
		for idx in range(branch_skills.size()):
			var skill: SkillData = branch_skills[idx]
			if idx > 0:
				var upper_skill: SkillData = branch_skills[idx - 1]
				if upper_skill.prerequisite_id == skill.id:
					var arrow := Label.new()
					arrow.text = "▲"
					arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					arrow.add_theme_font_size_override("font_size", 7)
					arrow.add_theme_color_override("font_color", Color(0.5, 0.55, 0.68, 0.9))
					col.add_child(arrow)
				else:
					var spacer := Control.new()
					spacer.custom_minimum_size = Vector2(0, 10)
					col.add_child(spacer)

			var btn := Button.new()
			btn.custom_minimum_size = Vector2(84, 38)
			btn.focus_mode = Control.FOCUS_NONE
			btn.clip_text = true
			btn.add_theme_font_size_override("font_size", 7)

			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.12, 0.13, 0.19, 1.0)
			style.border_width_left = 1
			style.border_width_top = 1
			style.border_width_right = 1
			style.border_width_bottom = 1
			style.border_color = Color(0.35, 0.37, 0.48, 1.0)
			style.corner_radius_top_left = 2
			style.corner_radius_top_right = 2
			style.corner_radius_bottom_right = 2
			style.corner_radius_bottom_left = 2
			btn.add_theme_stylebox_override("normal", style)
			btn.add_theme_stylebox_override("hover", style)
			btn.add_theme_stylebox_override("pressed", style)

			btn.pressed.connect(_on_skill_node_pressed.bind(skill.id))
			col.add_child(btn)
			_node_buttons[skill.id] = btn
			_node_styles[skill.id] = style

		branches_row.add_child(col)


func _build_slot_buttons() -> void:
	for child in slot_grid.get_children():
		child.queue_free()
	_slot_buttons.clear()

	for i in range(PlayerSkills.SLOT_COUNT):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(86, 20)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 7)
		btn.pressed.connect(_on_assign_slot_pressed.bind(i))
		slot_grid.add_child(btn)
		_slot_buttons.append(btn)


func _refresh_tree_nodes() -> void:
	for skill in SkillDatabase.get_all_skills():
		var btn: Button = _node_buttons.get(skill.id, null) as Button
		var style: StyleBoxFlat = _node_styles.get(skill.id, null) as StyleBoxFlat
		if btn == null or style == null:
			continue

		var rank: int = _skills.get_rank(skill.id)
		var slot_idx: int = _skills.get_slot_for_skill(skill.id)
		var slot_tag: String = " [%s]" % PlayerSkills.SLOT_KEYS[slot_idx] if slot_idx != -1 else ""
		var kind_tag: String = "ACT" if skill.kind == SkillData.SkillKind.ACTIVE else "PAS"
		btn.text = "%s%s\n%s %d/%d" % [skill.display_name, slot_tag, kind_tag, rank, skill.max_rank]

		var learn_check: Dictionary = _skills.can_learn_skill(skill.id)
		if skill.id == _selected_skill_id:
			style.border_color = Color(1.0, 0.88, 0.35, 1.0)
			style.bg_color = Color(0.18, 0.19, 0.28, 1.0)
		elif rank > 0:
			style.border_color = skill.accent_color
			style.bg_color = Color(0.13, 0.16, 0.22, 1.0)
		elif bool(learn_check.get("ok", false)):
			style.border_color = Color(0.35, 0.9, 0.55, 1.0)
			style.bg_color = Color(0.11, 0.16, 0.15, 1.0)
		else:
			style.border_color = Color(0.28, 0.3, 0.38, 1.0)
			style.bg_color = Color(0.09, 0.09, 0.13, 1.0)


func _refresh_details() -> void:
	var skill: SkillData = SkillDatabase.get_skill(_selected_skill_id)
	if skill == null:
		return

	var rank: int = _skills.get_rank(skill.id)
	var kind_str: String = "Active" if skill.kind == SkillData.SkillKind.ACTIVE else "Passive"
	detail_title.text = "%s (%s)" % [skill.display_name, kind_str]

	if skill.kind == SkillData.SkillKind.ACTIVE:
		var eff_cd: float = _skills.get_effective_cooldown(skill.id)
		detail_meta.text = "Rank %d/%d | MP: %d | CD: %.2fs | Req LV %d" % [rank, skill.max_rank, skill.mp_cost, eff_cd, skill.required_level]
	else:
		detail_meta.text = "Rank %d/%d | Passive | Req LV %d" % [rank, skill.max_rank, skill.required_level]

	var next_preview: String = skill.get_rank_summary(mini(skill.max_rank, rank + 1)) if rank < skill.max_rank else skill.get_rank_summary(rank)
	detail_desc.text = "%s\n\n%s" % [skill.description, next_preview]

	var check: Dictionary = _skills.can_learn_skill(skill.id)
	learn_button.disabled = not bool(check.get("ok", false))
	learn_button.text = String(check.get("reason", "Learn"))

	var can_assign: bool = skill.kind == SkillData.SkillKind.ACTIVE and rank > 0
	assign_label.text = "Assign to Hotbar:" if can_assign else ("Passive (Always Active)" if skill.kind == SkillData.SkillKind.PASSIVE else "Learn Rank 1 to assign")
	for i in range(PlayerSkills.SLOT_COUNT):
		var slot_btn: Button = _slot_buttons[i]
		var current_id: StringName = _skills.get_slot_skill(i)
		var current_skill: SkillData = SkillDatabase.get_skill(current_id) if current_id != &"" else null
		var current_name: String = current_skill.short_code if current_skill != null else "Empty"
		slot_btn.text = "[%s] %s" % [PlayerSkills.SLOT_KEYS[i], current_name]
		slot_btn.disabled = not can_assign


func _on_skill_node_pressed(skill_id: StringName) -> void:
	_selected_skill_id = skill_id
	refresh()


func _on_learn_pressed() -> void:
	if is_instance_valid(_skills) and _skills.learn_skill(_selected_skill_id):
		refresh()


func _on_assign_slot_pressed(slot_index: int) -> void:
	if is_instance_valid(_skills) and _skills.assign_slot(slot_index, _selected_skill_id):
		refresh()


func _on_state_changed(_val: int) -> void:
	if visible:
		refresh()


func _on_level_up(_new_level: int, _sp: int, _ap: int) -> void:
	if visible:
		refresh()
