extends Control
class_name SkillTreeTab
## Arcuz-2-inspired Unified Scrollable Skill Tree & Hotbar Slot Assignment tab for PlayerMenuUI.

const PlayerScript = preload("res://entities/player/player.gd")
const SkillSlotScript = preload("res://ui/tabs/skill_slot.gd")
const SkillTreeCanvasScript = preload("res://ui/tabs/skill_tree_canvas.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const ScrollCueScript = preload("res://ui/common/scroll_cue.gd")
const PLACEHOLDER_ACTIVE_PATH := "res://assets/art/ui/skills/placeholder_active.png"
const PLACEHOLDER_PASSIVE_PATH := "res://assets/art/ui/skills/placeholder_passive.png"

const MAX_TIER: int = 7
const NODE_SIZE := Vector2(72, 72)
const ROW_SEP: int = 44
const SUBCOL_SEP: int = 18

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
@onready var assign_row: HBoxContainer = $Body/DetailsPanel/DetailsMargin/DetailsVBox/AssignRow
@onready var assign_label: Label = $Body/DetailsPanel/DetailsMargin/DetailsVBox/AssignRow/AssignLabel
@onready var slot_grid: GridContainer = $Body/DetailsPanel/DetailsMargin/DetailsVBox/SlotGrid

var _player: PlayerScript = null
var _progression: PlayerProgression = null
var _skills: PlayerSkills = null

var _node_slots: Dictionary = {}
var _slot_buttons: Array[Button] = []
var _selected_skill_id: StringName = &""
var _placeholder_active_icon: Texture2D = null
var _placeholder_passive_icon: Texture2D = null

var _is_panning: bool = false
var _pan_last_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	_placeholder_active_icon = _load_icon_texture(PLACEHOLDER_ACTIVE_PATH)
	_placeholder_passive_icon = _load_icon_texture(PLACEHOLDER_PASSIVE_PATH)
	ScrollCueScript.attach_inline(assign_row, detail_desc)
	learn_button.pressed.connect(_on_learn_pressed)
	branches_row.sort_children.connect(_on_branches_sorted)
	tree_scroll.gui_input.connect(_on_tree_scroll_gui_input)
	tree_canvas.gui_input.connect(_on_tree_scroll_gui_input)
	_build_tree_columns()
	_build_slot_buttons()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_visible_in_tree():
			if _is_skill_tutorial_active():
				var flags_node := get_node_or_null("/root/StoryFlags")
				if is_instance_valid(flags_node):
					flags_node.set_flag(&"skill_tree_tutorial_opened", true)
			if is_instance_valid(PromptManager):
				PromptManager.hide_control_hint(&"skill_tree_tutorial")
			call_deferred("_scroll_to_bottom")
			call_deferred("_sync_skill_tutorial_highlight")


func _on_tree_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning = mb.pressed
			_pan_last_pos = mb.global_position
	elif event is InputEventMouseMotion and _is_panning:
		var mm := event as InputEventMouseMotion
		var delta: Vector2 = mm.global_position - _pan_last_pos
		_pan_last_pos = mm.global_position
		tree_scroll.scroll_horizontal -= int(roundf(delta.x))
		tree_scroll.scroll_vertical -= int(roundf(delta.y))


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
	_selected_skill_id = &""
	refresh()
	call_deferred("_sync_canvas_connections")
	call_deferred("_scroll_to_bottom")
	call_deferred("_sync_skill_tutorial_highlight")
	call_deferred("focus_first")


func focus_first() -> void:
	for skill in SkillDatabase.get_all_skills():
		var slot: Control = _node_slots.get(skill.id, null) as Control
		if UINav.is_focusable(slot):
			slot.grab_focus()
			_on_skill_node_pressed(skill.id)
			_ensure_slot_visible(slot)
			return


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is SkillSlotScript:
		var dir := Vector2.ZERO
		if UINav.is_nav_up(event):
			dir = Vector2.UP
		elif UINav.is_nav_down(event):
			dir = Vector2.DOWN
		elif UINav.is_nav_left(event):
			dir = Vector2.LEFT
		elif UINav.is_nav_right(event):
			dir = Vector2.RIGHT
		if dir != Vector2.ZERO:
			var next_slot := _find_nearest_slot_in_dir(focused as Control, dir)
			if next_slot != null:
				next_slot.grab_focus()
				if next_slot.skill_data != null:
					_on_skill_node_pressed(next_slot.skill_data.id)
				_ensure_slot_visible(next_slot)
				get_viewport().set_input_as_handled()
				return

	if _selected_skill_id != &"":
		if UINav.is_secondary(event) and is_instance_valid(learn_button) and not learn_button.disabled:
			_on_learn_pressed()
			get_viewport().set_input_as_handled()
			return
		for i in range(PlayerSkills.SLOT_COUNT):
			var action_name := StringName("skill_slot_%d" % (i + 1))
			if InputMap.has_action(action_name) and event.is_action_pressed(action_name):
				if i < _slot_buttons.size() and not _slot_buttons[i].disabled:
					_on_assign_slot_pressed(i)
					get_viewport().set_input_as_handled()
					return


func _find_nearest_slot_in_dir(from_ctrl: Control, dir: Vector2) -> SkillSlotScript:
	var from_center := from_ctrl.global_position + from_ctrl.size * 0.5
	var best: SkillSlotScript = null
	var best_score: float = INF
	for s_var in _node_slots.values():
		var slot := s_var as SkillSlotScript
		if slot == null or slot == from_ctrl or not UINav.is_focusable(slot):
			continue
		var to_center := slot.global_position + slot.size * 0.5
		var delta := to_center - from_center
		var proj := delta.dot(dir)
		if proj <= 8.0:
			continue
		var perp := absf(delta.cross(dir))
		var score := proj + perp * 2.5
		if score < best_score:
			best_score = score
			best = slot
	return best


func _ensure_slot_visible(slot: Control) -> void:
	if not is_instance_valid(tree_scroll) or not is_instance_valid(slot):
		return
	UINav.ensure_visible_in_scroll(tree_scroll, slot)
	var scroll_rect := tree_scroll.get_global_rect()
	var target_rect := slot.get_global_rect()
	var pad := 16.0
	if target_rect.position.x < scroll_rect.position.x + pad:
		tree_scroll.scroll_horizontal = maxi(0, tree_scroll.scroll_horizontal - int(ceilf((scroll_rect.position.x + pad) - target_rect.position.x)))
	elif target_rect.end.x > scroll_rect.end.x - pad:
		tree_scroll.scroll_horizontal = tree_scroll.scroll_horizontal + int(ceilf(target_rect.end.x - (scroll_rect.end.x - pad)))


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
	if is_visible_in_tree():
		call_deferred("_sync_skill_tutorial_highlight")


func _build_tree_columns() -> void:
	for child in branches_row.get_children():
		child.queue_free()
	_node_slots.clear()

	# Leftmost vertical tier indicator rail (T6 at top -> T1 at bottom + SET row).
	var tier_rail := VBoxContainer.new()
	tier_rail.custom_minimum_size = Vector2(48, 0)
	tier_rail.add_theme_constant_override("separation", ROW_SEP)
	tier_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var rail_header := Label.new()
	rail_header.custom_minimum_size = Vector2(0, 26)
	rail_header.text = "TIERS"
	rail_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rail_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rail_header.add_theme_font_size_override("font_size", 22)
	rail_header.add_theme_color_override("font_color", Color(0.5, 0.54, 0.68, 0.85))
	tier_rail.add_child(rail_header)

	for t in range(MAX_TIER, 0, -1):
		var tier_lbl := Label.new()
		tier_lbl.custom_minimum_size = Vector2(48, NODE_SIZE.y)
		tier_lbl.text = "T%d" % t
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tier_lbl.add_theme_font_size_override("font_size", 22)
		tier_lbl.add_theme_color_override("font_color", Color(0.58, 0.64, 0.78, 0.9))
		tier_rail.add_child(tier_lbl)

	var set_lbl := Label.new()
	set_lbl.custom_minimum_size = Vector2(48, NODE_SIZE.y)
	set_lbl.text = "SET"
	set_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	set_lbl.add_theme_font_size_override("font_size", 22)
	set_lbl.add_theme_color_override("font_color", Color(0.52, 0.92, 0.65, 0.95))
	tier_rail.add_child(set_lbl)
	branches_row.add_child(tier_rail)

	# 4 Main Branches (each with explicit sub-columns mapped by tier T6..T1).
	_add_branch_group("MOBILITY", [
		{1: &"dash", 2: &"sprint", 5: &"deflection", 6: &"damage_reflection"},
		{2: &"inner_strength", 3: &"heroic_stamina", 4: &"enlightenment"},
	], [&"poison_orbs", &"chain_lightning"])

	_add_branch_group("COMBAT", [
		{1: &"charge_slash", 2: &"assassin", 3: &"backstab", 4: &"battle_frenzy", 5: &"berserk", 6: &"divine_blessing"},
	])

	_add_branch_group("WEAPONRY", [
		{1: &"sword_proficiency", 2: &"sword_lunge", 3: &"sword_final_blow"},
		{1: &"axe_proficiency", 2: &"axe_reaper", 3: &"axe_final_blow"},
		{1: &"falchion_proficiency", 2: &"falchion_flurry", 3: &"falchion_final_blow"},
		{4: &"dual_wield", 5: &"cross_slash"},
		{4: &"hurricane", 6: &"blade_storm", 7: &"dimension_sever"},
	])

	_add_branch_group("ARCANE", [
		{1: &"force_wave", 2: &"force_globe", 3: &"elemental_wave", 4: &"fire_elemental", 5: &"summon_storm", 6: &"guardian", 7: &"starfall_cataclysm"},
		{7: &"abyssal_singularity"},
	])

	_add_branch_group("MYTHIC", [
		{1: &"chain_detonation", 3: &"glacial_prison"},
	])

	call_deferred("_sync_canvas_connections")


func _add_branch_group(title: String, sub_columns: Array[Dictionary], set_row_ids: Array[StringName] = []) -> void:
	var group_vbox := VBoxContainer.new()
	group_vbox.add_theme_constant_override("separation", ROW_SEP)
	group_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var header := Label.new()
	header.custom_minimum_size = Vector2(0, 26)
	header.text = title
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	header.add_theme_color_override("font_color", Color(0.88, 0.9, 1.0, 1.0))
	group_vbox.add_child(header)

	var cols_hbox := HBoxContainer.new()
	cols_hbox.add_theme_constant_override("separation", SUBCOL_SEP)
	cols_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for col_map in sub_columns:
		var col_vbox := VBoxContainer.new()
		col_vbox.add_theme_constant_override("separation", ROW_SEP)
		col_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for t in range(MAX_TIER, 0, -1):
			var skill_id: StringName = col_map.get(t, &"")
			if skill_id != &"":
				var skill: SkillData = SkillDatabase.get_skill(skill_id)
				if skill != null:
					var slot := SkillSlotScript.new()
					slot.setup(skill, _placeholder_active_icon, _placeholder_passive_icon)
					slot.pressed.connect(_on_skill_node_pressed.bind(skill.id))
					col_vbox.add_child(slot)
					_node_slots[skill.id] = slot
					continue
			var spacer := Control.new()
			spacer.custom_minimum_size = NODE_SIZE
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col_vbox.add_child(spacer)
		cols_hbox.add_child(col_vbox)

	group_vbox.add_child(cols_hbox)

	# Optional Set Bonus row aligned below T1
	var set_hbox := HBoxContainer.new()
	set_hbox.add_theme_constant_override("separation", SUBCOL_SEP)
	set_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if set_row_ids.is_empty():
		var empty_set := Control.new()
		empty_set.custom_minimum_size = NODE_SIZE
		empty_set.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_hbox.add_child(empty_set)
	else:
		for s_id in set_row_ids:
			var skill: SkillData = SkillDatabase.get_skill(s_id)
			if skill != null:
				var slot := SkillSlotScript.new()
				slot.setup(skill, _placeholder_active_icon, _placeholder_passive_icon)
				slot.pressed.connect(_on_skill_node_pressed.bind(skill.id))
				set_hbox.add_child(slot)
				_node_slots[skill.id] = slot
	group_vbox.add_child(set_hbox)

	branches_row.add_child(group_vbox)


func _build_slot_buttons() -> void:
	for child in slot_grid.get_children():
		child.queue_free()
	_slot_buttons.clear()

	for i in range(PlayerSkills.SLOT_COUNT):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 44)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", 22)
		btn.pressed.connect(_on_assign_slot_pressed.bind(i))
		MenuThemeScript.apply_button_styles(
			btn,
			Color(0.11, 0.13, 0.2, 1.0),
			Color(0.32, 0.36, 0.48, 1.0),
			Color(0.17, 0.21, 0.32, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD_DIM,
			Color(0.09, 0.11, 0.17, 1.0),
			4,
			2,
			true
		)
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
	tree_canvas.custom_minimum_size = Vector2(min_sz.x + 18.0, min_sz.y + 14.0)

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
	var skill: SkillData = SkillDatabase.get_skill(_selected_skill_id) if _selected_skill_id != &"" else null
	if skill == null:
		detail_title.text = "Select a Skill"
		detail_title.tooltip_text = ""
		detail_rank_tag.text = ""
		detail_icon.texture = null
		detail_meta.text = ""
		detail_desc.text = "Click any skill node in the tree to view its details, unlock ranks, or assign it to your hotbar."
		learn_button.disabled = true
		learn_button.text = "Select a Skill"
		assign_label.text = "Assign to Hotbar:"
		for i in range(PlayerSkills.SLOT_COUNT):
			var slot_btn: Button = _slot_buttons[i]
			var current_id: StringName = _skills.get_slot_skill(i)
			var current_skill: SkillData = SkillDatabase.get_skill(current_id) if current_id != &"" else null
			var current_name: String = current_skill.display_name if current_skill != null else "Empty"
			slot_btn.text = "[%s] %s" % [PlayerSkills.SLOT_KEYS[i], current_name]
			slot_btn.tooltip_text = slot_btn.text
			slot_btn.disabled = true
		return

	var rank: int = _skills.get_rank(skill.id)
	var kind_str: String = "Active"
	if skill.kind == SkillData.SkillKind.PASSIVE:
		kind_str = "Passive"
	elif skill.kind == SkillData.SkillKind.SET_BONUS:
		kind_str = "Set Bonus"
	detail_title.text = skill.display_name
	detail_title.tooltip_text = skill.display_name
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

	var wpn_tag: String = ""
	if skill.required_weapon_type != SkillData.WeaponReq.ANY:
		var req_label: String = SkillData.get_weapon_req_label(skill.required_weapon_type)
		var met: bool = _skills.is_weapon_requirement_met(skill.id)
		var wpn_col: String = "#9ce8a8" if met else "#ff8888"
		wpn_tag = "   [color=%s]WPN: %s[/color]" % [wpn_col, req_label]

	var next_sp_tag: String = ""
	if skill.kind != SkillData.SkillKind.SET_BONUS and rank < skill.max_rank:
		next_sp_tag = "   [color=#ffd966]COST: %d SP[/color]" % skill.get_sp_cost(rank + 1)
	var target_tag: String = "   [color=#d8a6ff]GROUND AOE[/color]" if skill.is_ground_targeted else ""

	if skill.kind == SkillData.SkillKind.ACTIVE or skill.kind == SkillData.SkillKind.SET_BONUS:
		var eff_cd: float = _skills.get_effective_cooldown(skill.id)
		detail_meta.text = "[color=#6ad4ff]MP: %d[/color]   [color=#ffd966]CD: %.2fs[/color]   [color=#b8c4e0]REQ LV: %d[/color]%s%s%s" % [
			skill.mp_cost, eff_cd, skill.required_level, next_sp_tag, target_tag, wpn_tag
		]
	else:
		detail_meta.text = "[color=#7ee8a6]PASSIVE[/color]   [color=#b8c4e0]REQ LV: %d[/color]%s%s" % [
			skill.required_level, next_sp_tag, wpn_tag
		]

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
	detail_desc.scroll_to_line(0)

	if skill.kind == SkillData.SkillKind.SET_BONUS:
		learn_button.disabled = true
		learn_button.text = "Set Bonus (Active)" if rank > 0 else "Requires Full Gear Set"
	else:
		var check: Dictionary = _skills.can_learn_skill(skill.id)
		learn_button.disabled = not bool(check.get("ok", false))
		learn_button.text = String(check.get("reason", "Learn"))

	var can_assign: bool = (skill.kind == SkillData.SkillKind.ACTIVE or skill.kind == SkillData.SkillKind.SET_BONUS) and rank > 0
	if skill.kind == SkillData.SkillKind.PASSIVE:
		assign_label.text = "Passive (Always Active)"
	elif can_assign:
		assign_label.text = "Assign to Hotbar:"
	else:
		assign_label.text = "Learn Rank 1 to assign" if skill.kind == SkillData.SkillKind.ACTIVE else "Equip Full Set to assign"

	for i in range(PlayerSkills.SLOT_COUNT):
		var slot_btn: Button = _slot_buttons[i]
		var current_id: StringName = _skills.get_slot_skill(i)
		var current_skill: SkillData = SkillDatabase.get_skill(current_id) if current_id != &"" else null
		var current_name: String = current_skill.display_name if current_skill != null else "Empty"
		slot_btn.text = "[%s] %s" % [PlayerSkills.SLOT_KEYS[i], current_name]
		slot_btn.tooltip_text = slot_btn.text
		slot_btn.disabled = not can_assign


func _on_skill_node_pressed(skill_id: StringName) -> void:
	_selected_skill_id = skill_id
	refresh()


func _on_learn_pressed() -> void:
	if is_instance_valid(_skills) and _skills.learn_skill(_selected_skill_id):
		if (_selected_skill_id == &"dash" or _selected_skill_id == &"sprint") and _is_skill_tutorial_active():
			_complete_sprint_tutorial(_selected_skill_id)
		refresh()


func _is_skill_tutorial_active() -> bool:
	var qm := get_node_or_null("/root/QuestManager")
	if not is_instance_valid(qm) or not qm.has_method("get_quest_state"):
		return false
	return int(qm.get_quest_state(&"side_skill_points_intro")) == 1


func _sync_skill_tutorial_highlight() -> void:
	if not is_visible_in_tree() or not _is_skill_tutorial_active() or not is_instance_valid(_skills):
		return

	if _skills.is_unlocked(&"dash") and _skills.is_unlocked(&"sprint"):
		_complete_sprint_tutorial(&"sprint")
		return

	# Ensure player has at least 1 SP so the quest can never softlock if SP was spent earlier.
	if is_instance_valid(_progression) and _progression.skill_points <= 0:
		_progression.skill_points = 1
		_progression.skill_points_changed.emit(_progression.skill_points)
		refresh()


func _complete_sprint_tutorial(_learned_id: StringName = &"dash") -> void:
	var qm := get_node_or_null("/root/QuestManager")
	if is_instance_valid(qm) and qm.has_method("report_object_interacted"):
		qm.report_object_interacted(&"learn_sprint_skill")
	if is_instance_valid(PromptManager):
		PromptManager.clear_ui_highlight(&"skill_tutorial")
		PromptManager.hide_control_hint(&"skill_tree_tutorial")


func _on_assign_slot_pressed(slot_index: int) -> void:
	if is_instance_valid(_skills) and _skills.assign_slot(slot_index, _selected_skill_id):
		refresh()


func _on_state_changed(_val: int) -> void:
	if is_visible_in_tree():
		refresh()


func _on_level_up(_new_level: int, _sp: int, _ap: int) -> void:
	if is_visible_in_tree():
		refresh()
