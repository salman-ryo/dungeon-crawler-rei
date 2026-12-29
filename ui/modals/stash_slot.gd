extends Button
## Compact slot widget used in StashUI for both Player Bag and Town Chest grids.
## Supports drag-and-drop across panels, right-click / double-click / Shift+click quick transfer,
## locked future-upgrade slots, and rich hover tooltips.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")

enum ContainerKind {
	BAG,
	CHEST,
}

var container_kind: ContainerKind = ContainerKind.BAG
var slot_index: int = -1
var is_locked: bool = false
var current_item: ItemData = null
var current_qty: int = 0
var _owner_ui: Control = null

var _style_normal: StyleBoxFlat = null
var _style_hover: StyleBoxFlat = null
var _icon_rect: TextureRect = null
var _tag_label: Label = null
var _badge_label: Label = null
var _qty_label: Label = null


func setup_slot(owner_ui: Control, kind: ContainerKind, index: int) -> void:
	_owner_ui = owner_ui
	container_kind = kind
	slot_index = index
	focus_mode = Control.FOCUS_ALL
	text = ""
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


func _build_visuals() -> void:
	if _style_normal != null:
		return

	_style_normal = MenuThemeScript.make_panel_style(Color(0.08, 0.09, 0.14, 0.94), Color(0.28, 0.32, 0.44, 1.0), 1, 3)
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

	_tag_label = Label.new()
	_tag_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tag_label.add_theme_font_size_override("font_size", 16)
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


func set_locked_state(locked: bool) -> void:
	is_locked = locked
	if locked:
		current_item = null
		current_qty = 0
		_icon_rect.visible = false
		_qty_label.visible = false
		if _badge_label != null:
			_badge_label.visible = false
		_tag_label.visible = true
		_tag_label.text = "LOCK"
		_tag_label.add_theme_color_override("font_color", Color(0.45, 0.42, 0.36, 0.65))
		_style_normal.bg_color = Color(0.055, 0.06, 0.09, 0.72)
		_style_normal.border_color = Color(0.24, 0.22, 0.20, 0.55)
		_style_hover.bg_color = Color(0.08, 0.085, 0.12, 0.82)
		_style_hover.border_color = Color(0.42, 0.36, 0.25, 0.75)
		disabled = false


func set_slot_content(item: ItemData, qty: int, rarity_color: Color, dimmed: bool = false) -> void:
	is_locked = false
	current_item = item
	current_qty = qty

	if item != null:
		var tex: Texture2D = item.get_display_icon()
		_icon_rect.texture = tex
		_icon_rect.visible = (tex != null)
		_icon_rect.modulate = Color(1, 1, 1, 0.28 if dimmed else 1.0)
		if tex == null:
			_tag_label.visible = true
			_tag_label.text = item.display_name.left(4)
			_tag_label.add_theme_color_override("font_color", rarity_color * Color(1, 1, 1, 0.3 if dimmed else 1.0))
		else:
			_tag_label.visible = false
		_qty_label.text = ("x%d" % qty) if qty > 1 else ""
		_qty_label.visible = (qty > 1)
		_qty_label.modulate = Color(1, 1, 1, 0.35 if dimmed else 1.0)
		if _badge_label != null:
			var badge_txt: String = item.get_corner_badge()
			_badge_label.text = badge_txt
			_badge_label.visible = not badge_txt.is_empty()
			_badge_label.modulate = Color(1, 1, 1, 0.35 if dimmed else 1.0)
			if not badge_txt.is_empty():
				_badge_label.add_theme_color_override("font_color", item.get_corner_badge_color())
		_style_normal.bg_color = Color(0.095, 0.115, 0.18, 0.96 if not dimmed else 0.6)
		_style_normal.border_color = rarity_color * Color(0.88, 0.88, 0.88, 0.96 if not dimmed else 0.4)
		_style_hover.bg_color = Color(0.15, 0.18, 0.28, 0.98)
		_style_hover.border_color = MenuThemeScript.COLOR_ACCENT_GOLD
	else:
		_icon_rect.texture = null
		_icon_rect.visible = false
		_qty_label.visible = false
		if _badge_label != null:
			_badge_label.visible = false
		_tag_label.visible = false
		_style_normal.bg_color = Color(0.075, 0.085, 0.13, 0.92)
		_style_normal.border_color = Color(0.24, 0.27, 0.39, 0.88)
		_style_hover.bg_color = Color(0.12, 0.14, 0.22, 0.95)
		_style_hover.border_color = Color(0.55, 0.6, 0.78, 1.0)


func _gui_input(event: InputEvent) -> void:
	if is_locked:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			var is_right: bool = (mb.button_index == MOUSE_BUTTON_RIGHT)
			var is_double: bool = (mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click)
			var is_shift_left: bool = (mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed)
			if is_right or is_double or is_shift_left:
				if is_instance_valid(_owner_ui) and current_item != null:
					_owner_ui.call("_on_slot_quick_transfer", self)
				accept_event()


func _on_mouse_entered() -> void:
	if is_instance_valid(_owner_ui):
		_owner_ui.call("_on_slot_hover_entered", self)


func _on_mouse_exited() -> void:
	if is_instance_valid(_owner_ui):
		_owner_ui.call("_on_slot_hover_exited", self)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if is_locked or current_item == null:
		return null
	var preview_host := Control.new()
	var preview := TextureRect.new()
	preview.size = Vector2(68, 68)
	preview.position = Vector2(-34, -34)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.texture = current_item.get_display_icon()
	preview.modulate = Color(1.0, 1.0, 1.0, 0.92)
	preview_host.add_child(preview)
	set_drag_preview(preview_host)
	return {
		"source_kind": int(container_kind),
		"slot_index": slot_index,
		"item": current_item,
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if is_locked or not (data is Dictionary):
		return false
	var d := data as Dictionary
	if d.get("item", null) == null:
		return false
	var src_kind: int = int(d.get("source_kind", -1))
	var src_idx: int = int(d.get("slot_index", -1))
	if src_kind == int(container_kind) and src_idx == slot_index:
		return false
	return src_idx >= 0


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if is_instance_valid(_owner_ui) and data is Dictionary:
		_owner_ui.call("_handle_slot_drop", data as Dictionary, self)
