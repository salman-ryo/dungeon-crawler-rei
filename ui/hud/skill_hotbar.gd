extends Control
class_name SkillHotbar
## Compact HUD hotbar showing the 4 assigned skill slots plus 2 quick-potion slots,
## with live keybind labels, MP/quantity badges, and cooldown overlays.

const PlayerScript = preload("res://entities/player/player.gd")
const PlayerSkills = preload("res://entities/player/player_skills.gd")
const PlayerInventory = preload("res://entities/player/player_inventory.gd")
const SkillData = preload("res://skills/skill_data.gd")
const SkillDatabase = preload("res://skills/skill_database.gd")
const ItemDataScript = preload("res://items/item_data.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")

@onready var slots_row: HBoxContainer = $SlotsRow

var _player: PlayerScript = null
var _skills: PlayerSkills = null
var _inventory: PlayerInventory = null
var _consumables: Node = null
var _slot_widgets: Array[Dictionary] = []
var _potion_widgets: Array[Dictionary] = []


func _ready() -> void:
	MenuThemeScript.apply_bottom_safe_margin(self, 84.0)
	_build_slots()
	if is_instance_valid(SettingsManager) and SettingsManager.has_signal(&"controls_changed"):
		if not SettingsManager.controls_changed.is_connected(_refresh_keybind_labels):
			SettingsManager.controls_changed.connect(_refresh_keybind_labels)


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_skills = _player.skills
	_inventory = _player.inventory
	_consumables = _player.get("consumables") as Node

	if not _player.mana_changed.is_connected(_on_mana_changed):
		_player.mana_changed.connect(_on_mana_changed)
	if is_instance_valid(_skills):
		if not _skills.skills_changed.is_connected(refresh):
			_skills.skills_changed.connect(refresh)
		if not _skills.slots_changed.is_connected(refresh):
			_skills.slots_changed.connect(refresh)
		if not _skills.cooldowns_updated.is_connected(_refresh_cooldowns):
			_skills.cooldowns_updated.connect(_refresh_cooldowns)
	if is_instance_valid(_inventory):
		if not _inventory.inventory_changed.is_connected(_refresh_potions):
			_inventory.inventory_changed.connect(_refresh_potions)
		if not _inventory.quick_potions_changed.is_connected(_refresh_potions):
			_inventory.quick_potions_changed.connect(_refresh_potions)
	if is_instance_valid(_consumables) and _consumables.has_signal(&"cooldown_updated"):
		if not _consumables.is_connected(&"cooldown_updated", _on_potion_cooldown_updated):
			_consumables.connect(&"cooldown_updated", _on_potion_cooldown_updated)
	refresh()


func _build_slots() -> void:
	for child in slots_row.get_children():
		child.queue_free()
	_slot_widgets.clear()
	_potion_widgets.clear()

	for i in range(PlayerSkills.SLOT_COUNT):
		var w := _create_slot_widget(PlayerSkills.SLOT_KEYS[i], Color(0.55, 0.85, 1.0, 1.0))
		slots_row.add_child(w["panel"])
		_slot_widgets.append(w)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(10, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots_row.add_child(spacer)

	for p_idx in range(PlayerInventory.QUICK_POTION_SLOT_COUNT):
		var action_name := StringName("quick_potion_%d" % (p_idx + 1))
		var key_txt := _get_action_key_label(action_name, str(5 + p_idx))
		var pw := _create_slot_widget(key_txt, Color(0.95, 0.92, 0.82, 1.0))
		pw["action"] = action_name
		slots_row.add_child(pw["panel"])
		_potion_widgets.append(pw)


func _create_slot_widget(key_text: String, corner_color: Color) -> Dictionary:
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
	icon_rect.offset_left = 8
	icon_rect.offset_top = 8
	icon_rect.offset_right = -8
	icon_rect.offset_bottom = -8
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	key_label.text = key_text
	key_label.add_theme_font_size_override("font_size", 16)
	key_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45, 1.0))
	key_label.add_theme_color_override("font_outline_color", Color.BLACK)
	key_label.add_theme_constant_override("outline_size", 4)
	key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(key_label)

	var corner_label := Label.new()
	corner_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	corner_label.offset_left = -44
	corner_label.offset_top = -24
	corner_label.offset_right = -4
	corner_label.offset_bottom = -2
	corner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	corner_label.add_theme_font_size_override("font_size", 14)
	corner_label.add_theme_color_override("font_color", corner_color)
	corner_label.add_theme_color_override("font_outline_color", Color.BLACK)
	corner_label.add_theme_constant_override("outline_size", 3)
	corner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(corner_label)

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

	return {
		"panel": panel,
		"style": style,
		"icon": icon_rect,
		"code": code_label,
		"key_label": key_label,
		"mp": corner_label,
		"cd_overlay": cd_overlay,
		"cd_label": cd_label,
	}


func refresh() -> void:
	if is_instance_valid(_skills):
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

	_refresh_potions()
	_refresh_cooldowns()


func _refresh_potions() -> void:
	if not is_instance_valid(_inventory):
		return
	for p_idx in range(_potion_widgets.size()):
		var w: Dictionary = _potion_widgets[p_idx]
		var style: StyleBoxFlat = w["style"]
		var icon_rect: TextureRect = w["icon"]
		var code_label: Label = w["code"]
		var qty_label: Label = w["mp"]
		var panel: PanelContainer = w["panel"]

		var item: ItemDataScript = _inventory.get_quick_potion_item(p_idx)
		var count: int = _inventory.get_quick_potion_count(p_idx)
		if item == null:
			style.border_color = Color(0.28, 0.3, 0.38, 0.85)
			icon_rect.visible = false
			code_label.text = "-"
			code_label.add_theme_color_override("font_color", Color(0.45, 0.45, 0.55, 0.8))
			qty_label.text = ""
			panel.modulate = Color.WHITE
		else:
			var accent: Color = item.consume_tint if item.consume_tint != Color.WHITE else item.get_display_color()
			style.border_color = accent
			var tex: Texture2D = item.get_display_icon()
			if tex != null:
				icon_rect.texture = tex
				icon_rect.visible = true
				code_label.text = ""
			else:
				icon_rect.visible = false
				code_label.text = item.display_name.substr(0, 3).to_upper()
				code_label.add_theme_color_override("font_color", accent)
			qty_label.text = "x%d" % count
			qty_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42) if count <= 0 else Color(0.96, 0.95, 0.88))
			panel.modulate = Color.WHITE if count > 0 else Color(0.55, 0.55, 0.62, 0.88)
	_refresh_potion_cooldowns()


func _refresh_cooldowns() -> void:
	if is_instance_valid(_skills):
		for i in range(PlayerSkills.SLOT_COUNT):
			var w: Dictionary = _slot_widgets[i]
			var skill_id: StringName = _skills.get_slot_skill(i)
			var rem: float = _skills.get_cooldown_remaining(skill_id) if skill_id != &"" else 0.0
			var cd_overlay: ColorRect = w["cd_overlay"]
			var cd_label: Label = w["cd_label"]

			if rem > 0.01:
				cd_overlay.visible = true
				cd_label.visible = true
				cd_label.text = "%.1f" % rem
			else:
				cd_overlay.visible = false
				cd_label.visible = false
	_refresh_potion_cooldowns()


func _refresh_potion_cooldowns() -> void:
	var rem: float = float(_consumables.call("get_cooldown_remaining")) if is_instance_valid(_consumables) and _consumables.has_method("get_cooldown_remaining") else 0.0
	for p_idx in range(_potion_widgets.size()):
		var w: Dictionary = _potion_widgets[p_idx]
		var cd_overlay: ColorRect = w["cd_overlay"]
		var cd_label: Label = w["cd_label"]
		var has_item: bool = is_instance_valid(_inventory) and _inventory.get_quick_potion_id(p_idx) != &""
		if has_item and rem > 0.01:
			cd_overlay.visible = true
			cd_label.visible = true
			cd_label.text = "%.1f" % rem
		else:
			cd_overlay.visible = false
			cd_label.visible = false


func _on_potion_cooldown_updated(_rem: float, _total: float) -> void:
	_refresh_potion_cooldowns()


func _refresh_keybind_labels() -> void:
	for p_idx in range(_potion_widgets.size()):
		var w: Dictionary = _potion_widgets[p_idx]
		var action_name: StringName = w.get("action", &"")
		var lbl: Label = w.get("key_label", null) as Label
		if is_instance_valid(lbl) and action_name != &"":
			lbl.text = _get_action_key_label(action_name, str(5 + p_idx))


func _on_mana_changed(_current_mp: int, _max_mp: int) -> void:
	refresh()


static func _get_action_key_label(action_name: StringName, fallback: String) -> String:
	if InputMap.has_action(action_name):
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey:
				var kev := ev as InputEventKey
				var txt: String = kev.as_text_physical_keycode()
				if txt.is_empty():
					txt = OS.get_keycode_string(kev.keycode)
				if not txt.is_empty():
					return txt
	return fallback
