extends Button
## Reusable RPG inventory / equipment slot supporting hover callbacks,
## double-click / right-click quick equip, press-and-hold glow triggers, and drag-and-drop.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const RarityConfig = preload("res://items/rarity_config.gd")

var is_equip_slot: bool = false
var is_placeholder: bool = false
var is_bait_slot: bool = false
var is_quick_potion_slot: bool = false
var bag_index: int = -1
var equip_slot: int = 0 # ItemData.EquipSlot
var quick_potion_index: int = -1
var placeholder_name: String = ""
var placeholder_desc: String = ""
var empty_tag: String = ""

var current_item: ItemData = null
var current_qty: int = 0
var _owner_tab: Control = null

var _style_normal: StyleBoxFlat = null
var _style_hover: StyleBoxFlat = null
var _icon_rect: TextureRect = null
var _tag_label: Label = null
var _badge_label: Label = null
var _qty_label: Label = null
var _glow_rect: ColorRect = null

var _is_selected: bool = false
var _is_glowing: bool = false
var _drag_active: bool = false
var _glow_time: float = 0.0
var _base_border_color: Color = Color(0.24, 0.27, 0.38, 1.0)
var _base_bg_color: Color = Color(0.08, 0.09, 0.14, 0.95)
var _base_border_width: int = 1


func setup_slot(owner_tab: Control, equip_mode: bool, index_or_slot: int, tag: String = "", placeholder: bool = false) -> void:
	_owner_tab = owner_tab
	is_equip_slot = equip_mode
	is_placeholder = placeholder
	empty_tag = tag
	if equip_mode:
		equip_slot = index_or_slot
	else:
		bag_index = index_or_slot

	focus_mode = Control.FOCUS_ALL
	text = ""
	clip_contents = false

	_build_visuals()

	if not button_down.is_connected(_on_button_down):
		button_down.connect(_on_button_down)
	if not button_up.is_connected(_on_button_up):
		button_up.connect(_on_button_up)
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	if not focus_entered.is_connected(_on_mouse_entered):
		focus_entered.connect(_on_mouse_entered)
	if not focus_exited.is_connected(_on_mouse_exited):
		focus_exited.connect(_on_mouse_exited)


func _build_visuals() -> void:
	if _style_normal != null:
		return

	var bg := Color(0.075, 0.085, 0.125, 0.58 if is_placeholder else 0.92)
	var border := Color(0.22, 0.24, 0.34, 0.65) if is_placeholder else Color(0.3, 0.34, 0.46, 1.0)
	_base_bg_color = bg
	_base_border_color = border

	_style_normal = MenuThemeScript.make_panel_style(bg, border, 1, 2)
	_style_hover = MenuThemeScript.make_panel_style(bg.lightened(0.08), border.lightened(0.28), 1, 2)
	var style_focus := MenuThemeScript.make_panel_style(bg.lightened(0.08), MenuThemeScript.COLOR_GOLD_GLOW_BORDER, 2, 2)
	add_theme_stylebox_override("normal", _style_normal)
	add_theme_stylebox_override("hover", _style_hover)
	add_theme_stylebox_override("pressed", _style_hover)
	add_theme_stylebox_override("focus", style_focus)

	_glow_rect = ColorRect.new()
	_glow_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow_rect.offset_left = 1
	_glow_rect.offset_top = 1
	_glow_rect.offset_right = -1
	_glow_rect.offset_bottom = -1
	_glow_rect.color = Color(1.0, 0.86, 0.3, 0.0)
	_glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow_rect)

	_icon_rect = TextureRect.new()
	_icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icon_rect.offset_left = 4
	_icon_rect.offset_top = 4
	_icon_rect.offset_right = -4
	_icon_rect.offset_bottom = -4
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon_rect)

	_tag_label = Label.new()
	_tag_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tag_label.add_theme_font_size_override("font_size", 18)
	_tag_label.add_theme_color_override("font_color", Color(0.45, 0.49, 0.62, 0.88))
	_tag_label.clip_text = true
	_tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tag_label)

	_badge_label = Label.new()
	_badge_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_badge_label.offset_left = 2
	_badge_label.offset_top = 1
	_badge_label.offset_right = 20
	_badge_label.offset_bottom = 9
	_badge_label.add_theme_font_size_override("font_size", 14)
	_badge_label.add_theme_color_override("font_outline_color", Color(0.03, 0.035, 0.06, 0.96))
	_badge_label.add_theme_constant_override("outline_size", 2)
	_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_label.visible = false
	add_child(_badge_label)

	_qty_label = Label.new()
	_qty_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_qty_label.offset_left = -22
	_qty_label.offset_top = -11
	_qty_label.offset_right = -2
	_qty_label.offset_bottom = -1
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_qty_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_qty_label.add_theme_font_size_override("font_size", 16)
	_qty_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82, 1.0))
	_qty_label.add_theme_color_override("font_outline_color", Color(0.03, 0.035, 0.06, 0.96))
	_qty_label.add_theme_constant_override("outline_size", 2)
	_qty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_qty_label)


func set_slot_content(item: ItemData, qty: int, is_selected: bool, rarity_color: Color) -> void:
	current_item = item
	current_qty = qty
	_is_selected = is_selected
	tooltip_text = "" # Handled by rich hover card in InventoryTab.

	if item != null:
		var display_icon := item.get_display_icon()
		_icon_rect.texture = display_icon
		_icon_rect.visible = (display_icon != null)
		if display_icon == null:
			_tag_label.visible = true
			_tag_label.text = item.display_name.left(4)
			_tag_label.add_theme_color_override("font_color", rarity_color)
		else:
			_tag_label.visible = false
		_qty_label.text = ("x%d" % qty) if qty > 1 else ""
		_qty_label.visible = (qty > 1)
		if _badge_label != null:
			var badge_txt: String = item.get_corner_badge()
			_badge_label.text = badge_txt
			_badge_label.visible = not badge_txt.is_empty()
			if not badge_txt.is_empty():
				_badge_label.add_theme_color_override("font_color", item.get_corner_badge_color())

		if item.get_effective_category() == ItemData.ItemCategory.EQUIPMENT:
			_base_bg_color = RarityConfig.get_slot_bg_color(int(item.rarity), is_selected)
		else:
			_base_bg_color = Color(0.13, 0.16, 0.25, 0.98) if is_selected else Color(0.095, 0.115, 0.18, 0.96)
		_base_border_color = MenuThemeScript.COLOR_ACCENT_GOLD if is_selected else rarity_color * Color(0.88, 0.88, 0.88, 0.96)
		_base_border_width = 2 if is_selected else 1
	else:
		_icon_rect.texture = null
		_icon_rect.visible = false
		_qty_label.visible = false
		if _badge_label != null:
			_badge_label.visible = false
		_tag_label.visible = not empty_tag.is_empty()
		_tag_label.text = empty_tag
		_tag_label.add_theme_color_override(
			"font_color",
			Color(0.86, 0.9, 0.96, 0.95) if is_selected else (Color(0.42, 0.46, 0.58, 0.82) if is_placeholder else Color(0.55, 0.6, 0.72, 0.9))
		)
		_base_bg_color = Color(0.07, 0.08, 0.125, 0.58 if is_placeholder else (0.85 if is_selected else 0.92))
		_base_border_color = MenuThemeScript.COLOR_ACCENT_GOLD_DIM if is_selected else (Color(0.22, 0.24, 0.34, 0.65) if is_placeholder else Color(0.26, 0.29, 0.41, 0.92))
		_base_border_width = 2 if is_selected else 1

	if not _is_glowing:
		_apply_base_style()


func set_custom_badge(badge_text: String, badge_color: Color) -> void:
	if _badge_label == null:
		return
	_badge_label.text = badge_text
	_badge_label.visible = not badge_text.is_empty()
	if not badge_text.is_empty():
		_badge_label.add_theme_color_override("font_color", badge_color)


func set_glow_active(active: bool) -> void:
	if _is_glowing == active:
		return
	_is_glowing = active
	_glow_time = 0.0
	if not active:
		if _glow_rect != null:
			_glow_rect.color = Color(1.0, 0.86, 0.3, 0.0)
		_apply_base_style()


func _apply_base_style() -> void:
	if _style_normal == null:
		return
	_style_normal.bg_color = _base_bg_color
	_style_normal.border_color = _base_border_color
	_style_normal.border_width_left = _base_border_width
	_style_normal.border_width_top = _base_border_width
	_style_normal.border_width_right = _base_border_width
	_style_normal.border_width_bottom = _base_border_width
	_style_hover.bg_color = _base_bg_color.lightened(0.08)
	_style_hover.border_color = MenuThemeScript.COLOR_ACCENT_GOLD if _is_selected else _base_border_color.lightened(0.2)
	_style_hover.border_width_left = _base_border_width
	_style_hover.border_width_top = _base_border_width
	_style_hover.border_width_right = _base_border_width
	_style_hover.border_width_bottom = _base_border_width


func _process(delta: float) -> void:
	if not _is_glowing or not is_visible_in_tree():
		return
	_glow_time += delta * 6.5
	var pulse: float = 0.5 + 0.5 * sin(_glow_time)
	var glow_border := Color(1.0, 0.84, 0.25, 1.0).lerp(Color(1.0, 0.98, 0.72, 1.0), pulse)
	var glow_bg := _base_bg_color.lerp(Color(0.32, 0.26, 0.12, 0.98), 0.35 + pulse * 0.35)
	_style_normal.bg_color = glow_bg
	_style_normal.border_color = glow_border
	_style_normal.border_width_left = 2
	_style_normal.border_width_top = 2
	_style_normal.border_width_right = 2
	_style_normal.border_width_bottom = 2
	_style_hover.bg_color = glow_bg
	_style_hover.border_color = glow_border
	_style_hover.border_width_left = 2
	_style_hover.border_width_top = 2
	_style_hover.border_width_right = 2
	_style_hover.border_width_bottom = 2
	if _glow_rect != null:
		_glow_rect.color = Color(1.0, 0.88, 0.35, 0.12 + pulse * 0.18)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			if is_instance_valid(_owner_tab):
				_owner_tab.call("_on_slot_quick_action", self)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
			if is_instance_valid(_owner_tab):
				_owner_tab.call("_on_slot_quick_action", self)
			accept_event()


func _on_button_down() -> void:
	if is_instance_valid(_owner_tab) and current_item != null:
		_owner_tab.call("_on_slot_hold_started", self)


func _on_button_up() -> void:
	if is_instance_valid(_owner_tab):
		_owner_tab.call("_on_slot_hold_ended", self)


func _on_mouse_entered() -> void:
	if is_instance_valid(_owner_tab):
		_owner_tab.call("_on_slot_hover_entered", self)


func _on_mouse_exited() -> void:
	if is_instance_valid(_owner_tab):
		_owner_tab.call("_on_slot_hover_exited", self)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if current_item == null or is_placeholder:
		return null

	if is_instance_valid(_owner_tab):
		_owner_tab.call("_on_slot_drag_started", self)
	_drag_active = true

	var preview_host := Control.new()
	var preview := TextureRect.new()
	preview.size = Vector2(72, 72)
	preview.position = Vector2(-36, -36)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.texture = current_item.get_display_icon()
	preview.modulate = Color(1.0, 1.0, 1.0, 0.92)
	preview_host.add_child(preview)
	set_drag_preview(preview_host)

	return {
		"from_equip": is_equip_slot,
		"from_bait": is_bait_slot,
		"from_quick_potion": is_quick_potion_slot,
		"quick_potion_index": quick_potion_index,
		"bag_index": bag_index,
		"equip_slot": equip_slot,
		"item": current_item,
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var d := data as Dictionary
	var dragged_item: ItemData = d.get("item", null) as ItemData
	if dragged_item == null:
		return false

	var from_equip: bool = bool(d.get("from_equip", false))
	var from_bait: bool = bool(d.get("from_bait", false))
	var from_quick_potion: bool = bool(d.get("from_quick_potion", false))
	if is_quick_potion_slot:
		return not from_equip and not from_bait and dragged_item.is_usable_consumable()
	if is_bait_slot:
		return not from_bait and not from_quick_potion and dragged_item.get_script() == preload("res://items/bait_data.gd")
	if is_equip_slot:
		if is_placeholder or from_equip or from_bait or from_quick_potion:
			return false
		if int(dragged_item.slot) == equip_slot:
			return true
		# Allow dropping a 1H weapon onto the Shield / Off-Hand slot when Dual Wield is unlocked.
		if equip_slot == ItemData.EquipSlot.SHIELD and dragged_item is WeaponData and (dragged_item as WeaponData).is_one_handed:
			if is_instance_valid(_owner_tab) and _owner_tab.has_method("_has_dual_wield_unlocked"):
				return bool(_owner_tab.call("_has_dual_wield_unlocked"))
		return false

	# Target is a bag slot.
	if from_equip or from_bait or from_quick_potion:
		return true
	var from_bag: int = int(d.get("bag_index", -1))
	return from_bag >= 0 and from_bag != bag_index


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if is_instance_valid(_owner_tab) and data is Dictionary:
		_owner_tab.call("_handle_slot_drop", data as Dictionary, self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_instance_valid(_owner_tab):
		var was_active: bool = _drag_active
		_drag_active = false
		var dropped_outside: bool = was_active and not is_drag_successful() and not is_equip_slot and not is_bait_slot and not is_quick_potion_slot and bag_index >= 0
		if dropped_outside:
			_owner_tab.call("_on_bag_drag_dropped_outside", self, get_viewport().get_mouse_position())
		_owner_tab.call("_on_slot_drag_ended")
