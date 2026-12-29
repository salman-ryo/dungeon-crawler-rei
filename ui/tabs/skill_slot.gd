extends Button
class_name SkillSlot
## Pixel-art RPG skill node tile for SkillTreeTab.

var skill_data: SkillData = null

var _style: StyleBoxFlat = null
var _icon_rect: TextureRect = null
var _slot_badge: Label = null
var _kind_badge: Label = null
var _rank_badge: Label = null

var _is_available: bool = false
var _is_selected: bool = false
var _is_unlocked: bool = false
var _pulse_time: float = 0.0
var _base_icon_tint: Color = Color.WHITE


func _init() -> void:
	custom_minimum_size = Vector2(88, 88)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_ALL

	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.08, 0.09, 0.14, 1.0)
	_style.border_width_left = 2
	_style.border_width_top = 2
	_style.border_width_right = 2
	_style.border_width_bottom = 2
	_style.border_color = Color(0.24, 0.27, 0.36, 1.0)
	_style.corner_radius_top_left = 2
	_style.corner_radius_top_right = 2
	_style.corner_radius_bottom_right = 2
	_style.corner_radius_bottom_left = 2
	_style.shadow_size = 1
	_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	_style.shadow_offset = Vector2(0, 1)
	var focus_style := _style.duplicate() as StyleBoxFlat
	focus_style.border_color = Color(1.0, 0.90, 0.35, 1.0)
	focus_style.border_width_left = 3
	focus_style.border_width_top = 3
	focus_style.border_width_right = 3
	focus_style.border_width_bottom = 3
	add_theme_stylebox_override("normal", _style)
	add_theme_stylebox_override("hover", _style)
	add_theme_stylebox_override("pressed", _style)
	add_theme_stylebox_override("focus", focus_style)

	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	_icon_rect = TextureRect.new()
	_icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icon_rect.offset_left = 4
	_icon_rect.offset_top = 4
	_icon_rect.offset_right = -4
	_icon_rect.offset_bottom = -4
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_icon_rect)

	_slot_badge = Label.new()
	_slot_badge.position = Vector2(6, 4)
	_slot_badge.add_theme_font_size_override("font_size", 16)
	_slot_badge.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45, 1.0))
	_slot_badge.add_theme_color_override("font_outline_color", Color.BLACK)
	_slot_badge.add_theme_constant_override("outline_size", 2)
	_slot_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_slot_badge)

	_kind_badge = Label.new()
	_kind_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_kind_badge.offset_left = -24
	_kind_badge.offset_top = 1
	_kind_badge.offset_right = -2
	_kind_badge.offset_bottom = 12
	_kind_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_kind_badge.add_theme_font_size_override("font_size", 16)
	_kind_badge.add_theme_color_override("font_color", Color(0.62, 0.85, 1.0, 0.95))
	_kind_badge.add_theme_color_override("font_outline_color", Color.BLACK)
	_kind_badge.add_theme_constant_override("outline_size", 2)
	_kind_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_kind_badge)

	_rank_badge = Label.new()
	_rank_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_rank_badge.offset_left = -22
	_rank_badge.offset_top = -10
	_rank_badge.offset_right = -2
	_rank_badge.offset_bottom = -1
	_rank_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rank_badge.add_theme_font_size_override("font_size", 16)
	_rank_badge.add_theme_color_override("font_outline_color", Color.BLACK)
	_rank_badge.add_theme_constant_override("outline_size", 2)
	_rank_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_rank_badge)


func setup(skill: SkillData, placeholder_active: Texture2D, placeholder_passive: Texture2D) -> void:
	skill_data = skill
	tooltip_text = skill.display_name
	var is_capstone: bool = skill.tier >= 7 or skill.branch == SkillData.Branch.MYTHIC
	if skill.kind == SkillData.SkillKind.PASSIVE:
		_kind_badge.text = "P★" if is_capstone else "P"
	elif skill.kind == SkillData.SkillKind.SET_BONUS:
		_kind_badge.text = "S"
	else:
		_kind_badge.text = "★" if is_capstone else ""
	if is_capstone:
		_kind_badge.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36, 1.0))

	if skill.icon != null:
		_icon_rect.texture = skill.icon
	else:
		_icon_rect.texture = placeholder_passive if skill.kind == SkillData.SkillKind.PASSIVE else placeholder_active


func update_state(rank: int, slot_key: String, is_selected: bool, is_available: bool) -> void:
	if skill_data == null:
		return

	_is_selected = is_selected
	_is_available = is_available
	_is_unlocked = rank > 0
	var is_maxed: bool = rank >= skill_data.max_rank

	_slot_badge.text = slot_key
	_rank_badge.text = "%d/%d" % [rank, skill_data.max_rank]

	var has_custom_icon: bool = skill_data.icon != null
	var full_tint: Color = Color.WHITE if has_custom_icon else skill_data.accent_color.lightened(0.25)

	if _is_unlocked:
		_base_icon_tint = full_tint
		_rank_badge.add_theme_color_override(
			"font_color",
			Color(1.0, 0.88, 0.35, 1.0) if is_maxed else Color.WHITE
		)
	elif _is_available:
		_base_icon_tint = full_tint * Color(0.85, 0.92, 0.88, 0.95)
		_rank_badge.add_theme_color_override("font_color", Color(0.65, 0.95, 0.75, 1.0))
	else:
		_base_icon_tint = full_tint * Color(0.36, 0.38, 0.46, 0.65)
		_rank_badge.add_theme_color_override("font_color", Color(0.55, 0.57, 0.65, 0.9))

	_icon_rect.modulate = _base_icon_tint

	if _is_selected:
		_style.border_color = Color(1.0, 0.88, 0.32, 1.0)
		_style.bg_color = Color(0.16, 0.18, 0.28, 1.0)
	elif _is_unlocked:
		_style.border_color = skill_data.accent_color
		_style.bg_color = Color(0.11, 0.15, 0.22, 1.0)
	elif _is_available:
		_style.border_color = Color(0.36, 0.9, 0.55, 1.0)
		_style.bg_color = Color(0.10, 0.15, 0.15, 1.0)
	else:
		var is_capstone: bool = skill_data.tier >= 7 or skill_data.branch == SkillData.Branch.MYTHIC
		_style.border_color = Color(0.52, 0.38, 0.72, 1.0) if is_capstone else Color(0.24, 0.27, 0.36, 1.0)
		_style.bg_color = Color(0.11, 0.08, 0.17, 1.0) if is_capstone else Color(0.08, 0.09, 0.13, 1.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _is_available and not _is_unlocked:
		_pulse_time += delta * 3.5
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time)
		_icon_rect.modulate = _base_icon_tint.lerp(Color.WHITE, pulse * 0.22)
		if not _is_selected:
			_style.border_color = Color(0.32, 0.85, 0.52, 1.0).lerp(Color(0.82, 0.96, 0.45, 1.0), pulse)
