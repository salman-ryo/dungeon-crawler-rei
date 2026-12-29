extends Button
class_name GemAltarSlot
## Slot widget for the side-by-side Elemental Altar UI.
## Supports drag-and-drop, double-click / right-click quick-assign or clear,
## element/rarity border styling, corner tier badges, stack counts, and hover tooltips.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")

enum SlotRole {
	BAG,
	EQUIPPED_MAIN,
	EQUIPPED_OFFHAND,
	COMBINE_IN,
	COMBINE_OUT,
	IMBUE_WEAPON,
	IMBUE_GEM,
}

var role: SlotRole = SlotRole.BAG
var slot_index: int = -1
var current_item: ItemData = null
var current_qty: int = 0
var _owner_ui: Node = null
var _empty_hint: String = ""

var _style_normal: StyleBoxFlat = null
var _style_hover: StyleBoxFlat = null
var _icon_rect: TextureRect = null
var _hint_label: Label = null
var _badge_label: Label = null
var _qty_label: Label = null


func setup_slot(owner_ui: Node, slot_role: SlotRole, index: int = -1, empty_hint: String = "") -> void:
	_owner_ui = owner_ui
	role = slot_role
	slot_index = index
	_empty_hint = empty_hint
	focus_mode = Control.FOCUS_ALL
	text = ""
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(76, 76)
	_build_visuals()
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	if not focus_entered.is_connected(_on_mouse_entered):
		focus_entered.connect(_on_mouse_entered)
	if not focus_exited.is_connected(_on_mouse_exited):
		focus_exited.connect(_on_mouse_exited)
	if not pressed.is_connected(_on_slot_pressed):
		pressed.connect(_on_slot_pressed)


func _on_slot_pressed() -> void:
	if is_instance_valid(_owner_ui) and _owner_ui.has_method("on_slot_quick_action"):
		_owner_ui.call("on_slot_quick_action", self)


func _build_visuals() -> void:
	if _style_normal != null:
		return

	_style_normal = MenuThemeScript.make_panel_style(Color(0.08, 0.095, 0.15, 0.95), Color(0.28, 0.34, 0.48, 1.0), 1, 3)
	_style_hover = MenuThemeScript.make_glow_style(MenuThemeScript.COLOR_BTN_BG_HOVER, MenuThemeScript.COLOR_GOLD_GLOW_BORDER, MenuThemeScript.COLOR_GOLD_GLOW_SHADOW, 1, 3, 4)
	var style_focus := MenuThemeScript.make_glow_style(MenuThemeScript.COLOR_BTN_BG_HOVER, MenuThemeScript.COLOR_GOLD_GLOW_BORDER, MenuThemeScript.COLOR_GOLD_GLOW_SHADOW, 2, 3, 5)
	add_theme_stylebox_override("normal", _style_normal)
	add_theme_stylebox_override("hover", _style_hover)
	add_theme_stylebox_override("pressed", _style_hover)
	add_theme_stylebox_override("focus", style_focus)

	_icon_rect = TextureRect.new()
	_icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icon_rect.offset_left = 3
	_icon_rect.offset_top = 3
	_icon_rect.offset_right = -3
	_icon_rect.offset_bottom = -3
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon_rect)

	_hint_label = Label.new()
	_hint_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color(0.55, 0.62, 0.78, 0.75))
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.text = _empty_hint
	add_child(_hint_label)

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
	_qty_label.offset_top = -10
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


func set_content(item: ItemData, qty: int = 1, border_color: Color = Color(0.32, 0.38, 0.54, 1.0), dimmed: bool = false, custom_badge: String = "") -> void:
	_build_visuals()
	current_item = item
	current_qty = qty
	if item != null:
		var tex: Texture2D = item.get_display_icon()
		_icon_rect.texture = tex
		_icon_rect.visible = (tex != null)
		_icon_rect.modulate = Color(1, 1, 1, 0.32 if dimmed else 1.0)
		_hint_label.visible = (tex == null)
		if tex == null:
			_hint_label.text = item.display_name.left(4)
			_hint_label.add_theme_color_override("font_color", border_color * Color(1, 1, 1, 0.45 if dimmed else 1.0))
		_qty_label.text = ("x%d" % qty) if qty > 1 else ""
		_qty_label.visible = (qty > 1)
		_qty_label.modulate = Color(1, 1, 1, 0.38 if dimmed else 1.0)

		var badge: String = custom_badge if not custom_badge.is_empty() else item.get_corner_badge()
		_badge_label.text = badge
		_badge_label.visible = not badge.is_empty()
		_badge_label.modulate = Color(1, 1, 1, 0.4 if dimmed else 1.0)
		if not badge.is_empty():
			_badge_label.add_theme_color_override("font_color", item.get_corner_badge_color())

		_style_normal.bg_color = Color(0.095, 0.12, 0.19, 0.96 if not dimmed else 0.58)
		_style_normal.border_color = border_color * Color(0.9, 0.9, 0.9, 0.98 if not dimmed else 0.38)
	else:
		_icon_rect.texture = null
		_icon_rect.visible = false
		_qty_label.visible = false
		_badge_label.visible = false
		_hint_label.visible = not _empty_hint.is_empty()
		_hint_label.text = _empty_hint
		_hint_label.add_theme_color_override("font_color", Color(0.55, 0.62, 0.78, 0.75))
		_style_normal.bg_color = Color(0.075, 0.088, 0.14, 0.92)
		_style_normal.border_color = border_color * Color(0.75, 0.78, 0.88, 0.85)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			var is_right: bool = (mb.button_index == MOUSE_BUTTON_RIGHT)
			var is_double: bool = (mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click)
			var is_shift_left: bool = (mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed)
			if is_right or is_double or is_shift_left:
				if is_instance_valid(_owner_ui) and (current_item != null or role in [SlotRole.COMBINE_IN, SlotRole.IMBUE_WEAPON, SlotRole.IMBUE_GEM]):
					_owner_ui.call("_on_slot_quick_action", self)
				accept_event()


func _on_mouse_entered() -> void:
	if is_instance_valid(_owner_ui):
		_owner_ui.call("_on_slot_hover_entered", self)


func _on_mouse_exited() -> void:
	if is_instance_valid(_owner_ui):
		_owner_ui.call("_on_slot_hover_exited", self)


func _is_draggable_role() -> bool:
	return role in [SlotRole.BAG, SlotRole.EQUIPPED_MAIN, SlotRole.EQUIPPED_OFFHAND]


func _is_drop_target_role() -> bool:
	return role in [SlotRole.COMBINE_IN, SlotRole.IMBUE_WEAPON, SlotRole.IMBUE_GEM]


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not _is_draggable_role() or current_item == null:
		return null
	var preview_host := Control.new()
	var preview := TextureRect.new()
	preview.size = Vector2(64, 64)
	preview.position = Vector2(-32, -32)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.texture = current_item.get_display_icon()
	preview.modulate = Color(1.0, 1.0, 1.0, 0.94)
	preview_host.add_child(preview)
	set_drag_preview(preview_host)
	return {
		"role": int(role),
		"slot_index": slot_index,
		"item": current_item,
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not _is_drop_target_role() or not (data is Dictionary):
		return false
	if is_instance_valid(_owner_ui):
		return bool(_owner_ui.call("_can_accept_drop", data as Dictionary, self))
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if is_instance_valid(_owner_ui) and data is Dictionary:
		_owner_ui.call("_handle_slot_drop", data as Dictionary, self)
