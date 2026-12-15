extends Control
class_name SkillTreeTab
## Arcuz-2-inspired Skill Tree & Hotbar Slot Assignment tab for PlayerMenuUI.

const PlayerScript = preload("res://scripts/player/player.gd")
const SkillSlotScript = preload("res://scripts/ui/tabs/skill_slot.gd")
const SkillTreeCanvasScript = preload("res://scripts/ui/tabs/skill_tree_canvas.gd")
const PLACEHOLDER_ACTIVE_PATH := "res://assets/sprites/ui/skills/placeholder_active.png"
const PLACEHOLDER_PASSIVE_PATH := "res://assets/sprites/ui/skills/placeholder_passive.png"

@onready var tree_scroll: ScrollContainer = $Body/TreePanel/TreeMargin/TreeScroll
@onready var tree_canvas: SkillTreeCanvasScript = $Body/TreePanel/TreeMargin/TreeScroll/TreeCanvas
@onready var branches_row: HBoxContainer = $Body/TreePanel/TreeMargin/TreeScroll/TreeCanvas/BranchesRow

@onready var detail_icon_box: PanelContainer = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailHeader/DetailIconBox
@onready var detail_icon: TextureRect = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailHeader/DetailIconBox/DetailIcon
@onready var detail_title: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailHeader/DetailHeaderText/DetailTitle
@onready var detail_rank_tag: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailHeader/DetailHeaderText/DetailRankTag
@onready var detail_meta: RichTextLabel = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailMeta
@onready var detail_desc: RichTextLabel = $Body/DetailsPanel/DetailsMargin/DetailsVBox/DetailDesc
@onready var learn_button: Button = $Body/DetailsPanel/DetailsMargin/DetailsVBox/LearnButton
@onready var assign_label: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/AssignLabel
@onready var slot_grid: GridContainer = $Body/DetailsPanel/DetailsMargin/DetailsVBox/SlotGrid

var _player: PlayerScript = null
var _progression: PlayerProgression = null
var _skills: PlayerSkills = null

var _node_slots: Dictionary = {}
var _slot_buttons: Array[Button] = []
var _selected_skill_id: StringName = &"dash"
var _placeholder_active_icon: Texture2D = null
var _placeholder_passive_icon: Texture2D = null


func _ready() -> void:
	_placeholder_active_icon = _load_icon_texture(PLACEHOLDER_ACTIVE_PATH)
	_placeholder_passive_icon = _load_icon_texture(PLACEHOLDER_PASSIVE_PATH)
	learn_button.pressed.connect(_on_learn_pressed)
	branches_row.sort_children.connect(_on_branches_sorted)
	_build_tree_columns()
	_build_slot_buttons()


func _load_icon_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var tex := load(res_path) as Texture2D
		if tex != null:
			return tex
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	return null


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
	call_deferred("_sync_canvas_connections")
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
	call_deferred("_sync_canvas_connections")


func _build_tree_columns() -> void:
	for child in branches_row.get_children():
		child.queue_free()
	_node_slots.clear()

	# Leftmost vertical tier indicator rail (T5 at top -> T1 at bottom).
	var tier_rail := VBoxContainer.new()
	tier_rail.custom_minimum_size = Vector2(18, 0)
	tier_rail.add_theme_constant_override("separation", 14)

	var rail_header := Label.new()
	rail_header.custom_minimum_size = Vector2(0, 12)
	rail_header.text = "TIERS"
	rail_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rail_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rail_header.add_theme_font_size_override("font_size", 6)
	rail_header.add_theme_color_override("font_color", Color(0.5, 0.54, 0.68, 0.85))
	tier_rail.add_child(rail_header)

	for t in range(5, 0, -1):
		var tier_lbl := Label.new()
		tier_lbl.custom_minimum_size = Vector2(18, 36)
		tier_lbl.text = "T%d" % t
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tier_lbl.add_theme_font_size_override("font_size", 7)
		tier_lbl.add_theme_color_override("font_color", Color(0.58, 0.64, 0.78, 0.9))
		tier_rail.add_child(tier_lbl)
	branches_row.add_child(tier_rail)

	var branches: Array[int] = [
		SkillData.Branch.MOBILITY,
		SkillData.Branch.BLADE_ARTS,
		SkillData.Branch.ARCANE_GRIT,
	]

	for branch in branches:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 14)

		var header := Label.new()
		header.custom_minimum_size = Vector2(0, 12)
		header.text = SkillData.get_branch_label(branch).to_upper()
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_theme_font_size_override("font_size", 7)
		header.add_theme_color_override("font_color", Color(0.88, 0.9, 1.0, 1.0))
		col.add_child(header)

		var branch_skills: Array[SkillData] = SkillDatabase.get_skills_for_branch(branch)
		branch_skills.reverse()
		for skill in branch_skills:
			var slot := SkillSlotScript.new()
			slot.setup(skill, _placeholder_active_icon, _placeholder_passive_icon)
			slot.pressed.connect(_on_skill_node_pressed.bind(skill.id))
			col.add_child(slot)
			_node_slots[skill.id] = slot

		branches_row.add_child(col)

	call_deferred("_sync_canvas_connections")


func _build_slot_buttons() -> void:
	for child in slot_grid.get_children():
		child.queue_free()
	_slot_buttons.clear()

	for i in range(PlayerSkills.SLOT_COUNT):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(92, 20)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 7)
		btn.pressed.connect(_on_assign_slot_pressed.bind(i))

		var style_n := StyleBoxFlat.new()
		style_n.bg_color = Color(0.12, 0.14, 0.21, 1.0)
		style_n.border_width_left = 1
		style_n.border_width_top = 1
		style_n.border_width_right = 1
		style_n.border_width_bottom = 1
		style_n.border_color = Color(0.35, 0.39, 0.52, 1.0)
		style_n.corner_radius_top_left = 2
		style_n.corner_radius_top_right = 2
		style_n.corner_radius_bottom_right = 2
		style_n.corner_radius_bottom_left = 2
		btn.add_theme_stylebox_override("normal", style_n)
		btn.add_theme_stylebox_override("hover", style_n)
		btn.add_theme_stylebox_override("pressed", style_n)

		slot_grid.add_child(btn)
		_slot_buttons.append(btn)


func _refresh_tree_nodes() -> void:
	for skill in SkillDatabase.get_all_skills():
		var slot: SkillSlotScript = _node_slots.get(skill.id, null) as SkillSlotScript
		if slot == null:
			continue

		var rank: int = _skills.get_rank(skill.id)
		var slot_idx: int = _skills.get_slot_for_skill(skill.id)
		var slot_key: String = PlayerSkills.SLOT_KEYS[slot_idx] if slot_idx != -1 else ""
		var learn_check: Dictionary = _skills.can_learn_skill(skill.id)
		var is_available: bool = bool(learn_check.get("ok", false))

		slot.update_state(rank, slot_key, skill.id == _selected_skill_id, is_available)


func _on_branches_sorted() -> void:
	call_deferred("_sync_canvas_connections")


func _sync_canvas_connections() -> void:
	if not is_instance_valid(tree_canvas) or not is_instance_valid(branches_row):
		return

	var min_sz: Vector2 = branches_row.get_combined_minimum_size()
	tree_canvas.custom_minimum_size = Vector2(0.0, min_sz.y + 4.0)

	var connections: Array[Dictionary] = []
	for skill in SkillDatabase.get_all_skills():
		if skill.prerequisite_id == &"":
			continue
		var from_slot: Control = _node_slots.get(skill.prerequisite_id, null) as Control
		var to_slot: Control = _node_slots.get(skill.id, null) as Control
		if from_slot == null or to_slot == null:
			continue
		var prereq_unlocked: bool = is_instance_valid(_skills) and _skills.get_rank(skill.prerequisite_id) >= skill.prerequisite_rank
		connections.append({
			"from": from_slot,
			"to": to_slot,
			"unlocked": prereq_unlocked,
		})

	tree_canvas.set_connections(connections)


func _refresh_details() -> void:
	var skill: SkillData = SkillDatabase.get_skill(_selected_skill_id)
	if skill == null:
		return

	var rank: int = _skills.get_rank(skill.id)
	var kind_str: String = "Active" if skill.kind == SkillData.SkillKind.ACTIVE else "Passive"
	detail_title.text = skill.display_name
	detail_rank_tag.text = "%s • Rank %d/%d" % [kind_str, rank, skill.max_rank]

	if skill.icon != null:
		detail_icon.texture = skill.icon
		detail_icon.modulate = Color.WHITE
	else:
		detail_icon.texture = _placeholder_passive_icon if skill.kind == SkillData.SkillKind.PASSIVE else _placeholder_active_icon
		detail_icon.modulate = skill.accent_color.lightened(0.25)

	var icon_box_style := detail_icon_box.get_theme_stylebox("panel") as StyleBoxFlat
	if icon_box_style != null:
		icon_box_style.border_color = skill.accent_color

	if skill.kind == SkillData.SkillKind.ACTIVE:
		var eff_cd: float = _skills.get_effective_cooldown(skill.id)
		detail_meta.text = "[color=#6ad4ff]MP: %d[/color]   [color=#ffd966]CD: %.2fs[/color]   [color=#b8c4e0]REQ LV: %d[/color]" % [
			skill.mp_cost, eff_cd, skill.required_level
		]
	else:
		detail_meta.text = "[color=#7ee8a6]PASSIVE[/color]   [color=#b8c4e0]REQ LV: %d[/color]" % skill.required_level

	var desc_bbcode: String = skill.description
	if rank > 0 and rank < skill.max_rank:
		desc_bbcode += "\n\n[color=#8fd4ff]Current:[/color] %s\n[color=#ffd966]Next:[/color] %s" % [
			skill.get_rank_summary(rank),
			skill.get_rank_summary(rank + 1)
		]
	elif rank >= skill.max_rank:
		desc_bbcode += "\n\n[color=#ffd966]Maxed:[/color] %s" % skill.get_rank_summary(rank)
	else:
		desc_bbcode += "\n\n[color=#85e8a8]Unlock (Rank 1):[/color] %s" % skill.get_rank_summary(1)
	detail_desc.text = desc_bbcode

	var check: Dictionary = _skills.can_learn_skill(skill.id)
	learn_button.disabled = not bool(check.get("ok", false))
	learn_button.text = String(check.get("reason", "Learn"))

	var can_assign: bool = skill.kind == SkillData.SkillKind.ACTIVE and rank > 0
	assign_label.text = "Assign to Hotbar:" if can_assign else ("Passive (Always Active)" if skill.kind == SkillData.SkillKind.PASSIVE else "Learn Rank 1 to assign")
	for i in range(PlayerSkills.SLOT_COUNT):
		var slot_btn: Button = _slot_buttons[i]
		var current_id: StringName = _skills.get_slot_skill(i)
		var current_skill: SkillData = SkillDatabase.get_skill(current_id) if current_id != &"" else null
		var current_name: String = current_skill.display_name if current_skill != null else "Empty"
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
