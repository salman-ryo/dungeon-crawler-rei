extends Control
class_name SkillHotbar
## Compact 4-slot HUD hotbar showing assigned skills, keybinds (R/E/Q/F), MP state, and cooldowns.

const PlayerScript = preload("res://entities/player/player.gd")
const PlayerSkills = preload("res://entities/player/player_skills.gd")
const SkillData = preload("res://skills/skill_data.gd")
const SkillDatabase = preload("res://skills/skill_database.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")

@onready var slots_row: HBoxContainer = $SlotsRow

var _player: PlayerScript = null
var _skills: PlayerSkills = null
var _slot_widgets: Array[Dictionary] = []


func _ready() -> void:
	MenuThemeScript.apply_bottom_safe_margin(self, 84.0)
	_build_slots()


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_skills = _player.skills
	_player.mana_changed.connect(_on_mana_changed)
	if is_instance_valid(_skills):
		_skills.skills_changed.connect(refresh)
		_skills.slots_changed.connect(refresh)
		_skills.cooldowns_updated.connect(_refresh_cooldowns)
	refresh()


func _build_slots() -> void:
	for child in slots_row.get_children():
		child.queue_free()
	_slot_widgets.clear()

	for i in range(PlayerSkills.SLOT_COUNT):
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(76, 76)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.09, 0.09, 0.14, 0.88)
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
		style.border_color = Color(0.32, 0.34, 0.44, 1.0)
		style.corner_radius_top_left = 6
		style.corner_radius_top_right = 6
		style.corner_radius_bottom_right = 6
		style.corner_radius_bottom_left = 6
		panel.add_theme_stylebox_override("panel", style)

		var root := Control.new()
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(root)

		var icon_rect := TextureRect.new()
		icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.visible = false
		root.add_child(icon_rect)

		var code_label := Label.new()
		code_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		code_label.add_theme_font_size_override("font_size", 20)
		code_label.add_theme_color_override("font_outline_color", Color.BLACK)
		code_label.add_theme_constant_override("outline_size", 4)
		code_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(code_label)

		var key_label := Label.new()
		key_label.position = Vector2(6, 2)
		key_label.text = PlayerSkills.SLOT_KEYS[i]
		key_label.add_theme_font_size_override("font_size", 16)
		key_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45, 1.0))
		key_label.add_theme_color_override("font_outline_color", Color.BLACK)
		key_label.add_theme_constant_override("outline_size", 4)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(key_label)

		var mp_label := Label.new()
		mp_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		mp_label.offset_left = -44
		mp_label.offset_top = -24
		mp_label.offset_right = -4
		mp_label.offset_bottom = -2
		mp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mp_label.add_theme_font_size_override("font_size", 14)
		mp_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0, 1.0))
		mp_label.add_theme_color_override("font_outline_color", Color.BLACK)
		mp_label.add_theme_constant_override("outline_size", 3)
		mp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(mp_label)

		var cd_overlay := ColorRect.new()
		cd_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
		cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_overlay.visible = false
		root.add_child(cd_overlay)

		var cd_label := Label.new()
		cd_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_label.add_theme_font_size_override("font_size", 20)
		cd_label.add_theme_color_override("font_color", Color.WHITE)
		cd_label.add_theme_color_override("font_outline_color", Color.BLACK)
		cd_label.add_theme_constant_override("outline_size", 2)
		cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_label.visible = false
		root.add_child(cd_label)

		slots_row.add_child(panel)
		_slot_widgets.append({
			"panel": panel,
			"style": style,
			"icon": icon_rect,
			"code": code_label,
			"mp": mp_label,
			"cd_overlay": cd_overlay,
			"cd_label": cd_label,
		})


func refresh() -> void:
	if not is_instance_valid(_skills):
		return

	for i in range(PlayerSkills.SLOT_COUNT):
		var w: Dictionary = _slot_widgets[i]
		var skill_id: StringName = _skills.get_slot_skill(i)
		var skill: SkillData = SkillDatabase.get_skill(skill_id) if skill_id != &"" else null
		var style: StyleBoxFlat = w["style"]
		var icon_rect: TextureRect = w["icon"]
		var code_label: Label = w["code"]
		var mp_label: Label = w["mp"]
		var panel: PanelContainer = w["panel"]

		if skill == null:
			style.border_color = Color(0.28, 0.3, 0.38, 0.85)
			icon_rect.visible = false
			code_label.text = "-"
			code_label.add_theme_color_override("font_color", Color(0.45, 0.45, 0.55, 0.8))
			mp_label.text = ""
			panel.modulate = Color.WHITE
		else:
			style.border_color = skill.accent_color
			if skill.icon != null:
				icon_rect.texture = skill.icon
				icon_rect.visible = true
				code_label.text = ""
			else:
				icon_rect.visible = false
				code_label.text = skill.short_code
				code_label.add_theme_color_override("font_color", skill.accent_color.lightened(0.25))
			mp_label.text = str(skill.mp_cost) if skill.mp_cost > 0 else ""
			var has_mp: bool = not is_instance_valid(_player) or _player.has_mp(skill.mp_cost)
			panel.modulate = Color.WHITE if has_mp else Color(0.55, 0.55, 0.7, 0.9)

	_refresh_cooldowns()


func _refresh_cooldowns() -> void:
	if not is_instance_valid(_skills):
		return

	for i in range(PlayerSkills.SLOT_COUNT):
		var w: Dictionary = _slot_widgets[i]
		var skill_id: StringName = _skills.get_slot_skill(i)
		var rem: float = _skills.get_cooldown_remaining(skill_id) if skill_id != &"" else 0.0
		var cd_overlay: ColorRect = w["cd_overlay"]
		var cd_label: Label = w["cd_label"]

		if rem > 0.01:
			cd_overlay.visible = true
			cd_label.visible = true
			cd_label.text = "%.1f" % rem if rem >= 1.0 else "%.1f" % rem
		else:
			cd_overlay.visible = false
			cd_label.visible = false


func _on_mana_changed(_current_mp: int, _max_mp: int) -> void:
	refresh()
