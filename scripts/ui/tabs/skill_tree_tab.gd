extends Control
class_name SkillTreeTab
## Skill Tree & Hotbar Slot Assignment tab for PlayerMenuUI.

const PlayerScript = preload("res://scripts/player/player.gd")

@onready var tree_scroll: ScrollContainer = $Body/TreePanel/TreeMargin/TreeScroll
@onready var branches_row: HBoxContainer = $Body/TreePanel/TreeMargin/TreeScroll/BranchesRow

@onready var detail_icon_box: PanelContainer = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailHeader/DetailIconBox
@onready var detail_icon: TextureRect = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailHeader/DetailIconBox/DetailIcon
@onready var detail_icon_code: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailHeader/DetailIconBox/DetailIconCode
@onready var detail_title: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailHeader/DetailTitle
@onready var detail_meta: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailMeta
@onready var detail_desc: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailDesc
@onready var learn_button: Button = $Body/DetailsPanel/DetailsMargin/DetailsVBox/LearnButton
@onready var assign_label: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/AssignLabel
@onready var slot_grid: GridContainer = $Body/DetailsPanel/DetailsMargin/DetailsVBox/SlotGrid

var _player: PlayerScript = null
var _progression: PlayerProgression = null
var _skills: PlayerSkills = null

var _node_widgets: Dictionary = {}
var _slot_buttons: Array[Button] = []
var _selected_skill_id: StringName = &"dash"


func _ready() -> void:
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
		if not _progression.skill_points_changed.is_connected(_on_state_changed):
			_progression.skill_points_changed.connect(_on_state_changed)
		if not _progression.level_up.is_connected(_on_level_up):
			_progression.level_up.connect(_on_level_up)
	if is_instance_valid(_skills):
		if not _skills.skills_changed.is_connected(refresh):
			_skills.skills_changed.connect(refresh)
		if not _skills.slots_changed.is_connected(refresh):
			_skills.slots_changed.connect(refresh)

	refresh()


func on_tab_selected() -> void:
	call_deferred("_scroll_to_bottom")


func _scroll_to_bottom() -> void:
	if is_instance_valid(tree_scroll):
		var v_bar := tree_scroll.get_v_scroll_bar()
		if v_bar != null:
			tree_scroll.scroll_vertical = int(v_bar.max_value)


func refresh() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_skills):
		return
	_refresh_tree_nodes()
	_refresh_details()


func _build_tree_columns() -> void:
	for child in branches_row.get_children():
		child.queue_free()
	_node_widgets.clear()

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
			btn.custom_minimum_size = Vector2(40, 40)
			btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			btn.focus_mode = Control.FOCUS_NONE
			btn.tooltip_text = skill.display_name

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

			var overlay := Control.new()
			overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
			overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(overlay)

			var icon_rect := TextureRect.new()
			icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			icon_rect.offset_left = 4
			icon_rect.offset_top = 4
			icon_rect.offset_right = -4
			icon_rect.offset_bottom = -4
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(icon_rect)

			var code_label := Label.new()
			code_label.set_anchors_preset(Control.PRESET_FULL_RECT)
			code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			code_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			code_label.add_theme_font_size_override("font_size", 8)
			code_label.add_theme_color_override("font_outline_color", Color.BLACK)
			code_label.add_theme_constant_override("outline_size", 2)
			code_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(code_label)

			var slot_badge := Label.new()
			slot_badge.position = Vector2(2, 1)
			slot_badge.add_theme_font_size_override("font_size", 6)
			slot_badge.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45, 1.0))
			slot_badge.add_theme_color_override("font_outline_color", Color.BLACK)
			slot_badge.add_theme_constant_override("outline_size", 2)
			slot_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(slot_badge)

			var kind_badge := Label.new()
			kind_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			kind_badge.offset_left = -12
			kind_badge.offset_top = 1
			kind_badge.offset_right = -2
			kind_badge.offset_bottom = 10
			kind_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			kind_badge.add_theme_font_size_override("font_size", 6)
			kind_badge.add_theme_color_override("font_color", Color(0.62, 0.85, 1.0, 0.9))
			kind_badge.add_theme_color_override("font_outline_color", Color.BLACK)
			kind_badge.add_theme_constant_override("outline_size", 2)
			kind_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(kind_badge)

			var rank_badge := Label.new()
			rank_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			rank_badge.offset_left = -20
			rank_badge.offset_top = -10
			rank_badge.offset_right = -2
			rank_badge.offset_bottom = -1
			rank_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			rank_badge.add_theme_font_size_override("font_size", 6)
			rank_badge.add_theme_color_override("font_outline_color", Color.BLACK)
			rank_badge.add_theme_constant_override("outline_size", 2)
			rank_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(rank_badge)

			btn.pressed.connect(_on_skill_node_pressed.bind(skill.id))
			col.add_child(btn)
			_node_widgets[skill.id] = {
				"btn": btn,
				"style": style,
				"icon": icon_rect,
				"code": code_label,
				"slot": slot_badge,
				"kind": kind_badge,
				"rank": rank_badge,
			}

		branches_row.add_child(col)


func _build_slot_buttons() -> void:
	for child in slot_grid.get_children():
		child.queue_free()
	_slot_buttons.clear()

	for i in range(PlayerSkills.SLOT_COUNT):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(88, 20)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 7)
		btn.pressed.connect(_on_assign_slot_pressed.bind(i))
		slot_grid.add_child(btn)
		_slot_buttons.append(btn)


func _refresh_tree_nodes() -> void:
	for skill in SkillDatabase.get_all_skills():
		var w: Dictionary = _node_widgets.get(skill.id, {})
		if w.is_empty():
			continue
		var style: StyleBoxFlat = w["style"]
		var icon_rect: TextureRect = w["icon"]
		var code_label: Label = w["code"]
		var slot_badge: Label = w["slot"]
		var kind_badge: Label = w["kind"]
		var rank_badge: Label = w["rank"]

		var rank: int = _skills.get_rank(skill.id)
		var slot_idx: int = _skills.get_slot_for_skill(skill.id)
		slot_badge.text = PlayerSkills.SLOT_KEYS[slot_idx] if slot_idx != -1 else ""
		kind_badge.text = "P" if skill.kind == SkillData.SkillKind.PASSIVE else ""
		rank_badge.text = "%d/%d" % [rank, skill.max_rank]

		var learn_check: Dictionary = _skills.can_learn_skill(skill.id)
		var icon_tint := Color.WHITE
		if rank > 0:
			icon_tint = Color.WHITE
			rank_badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55, 1.0) if rank >= skill.max_rank else Color.WHITE)
		elif bool(learn_check.get("ok", false)):
			icon_tint = Color(0.72, 0.78, 0.75, 0.9)
			rank_badge.add_theme_color_override("font_color", Color(0.65, 0.95, 0.75, 1.0))
		else:
			icon_tint = Color(0.4, 0.42, 0.5, 0.65)
			rank_badge.add_theme_color_override("font_color", Color(0.55, 0.57, 0.65, 0.9))

		if skill.icon != null:
			icon_rect.texture = skill.icon
			icon_rect.visible = true
			icon_rect.modulate = icon_tint
			code_label.visible = false
		else:
			icon_rect.visible = false
			code_label.visible = true
			code_label.text = skill.short_code
			code_label.add_theme_color_override("font_color", skill.accent_color.lightened(0.2) * icon_tint)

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
	if skill.icon != null:
		detail_icon.texture = skill.icon
		detail_icon.visible = true
		detail_icon_code.visible = false
	else:
		detail_icon.visible = false
		detail_icon_code.visible = true
		detail_icon_code.text = skill.short_code
		detail_icon_code.add_theme_color_override("font_color", skill.accent_color.lightened(0.2))
	var icon_box_style := detail_icon_box.get_theme_stylebox("panel") as StyleBoxFlat
	if icon_box_style != null:
		icon_box_style.border_color = skill.accent_color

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
	if is_visible_in_tree():
		refresh()


func _on_level_up(_new_level: int, _sp: int, _ap: int) -> void:
	if is_visible_in_tree():
		refresh()
