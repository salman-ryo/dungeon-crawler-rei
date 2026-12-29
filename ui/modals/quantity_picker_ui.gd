extends Control
class_name QuantityPickerUI
## Reusable modal quantity selector for dropping or moving stacked items.
## Supports an HSlider, direct manual numeric input, 1 / Half / Max quick presets,
## Enter to confirm, Esc to cancel, and automatic clamping of invalid/out-of-range inputs.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const ItemDataScript = preload("res://items/item_data.gd")

signal confirmed(quantity: int)
signal cancelled

var _max_qty: int = 1
var _current_qty: int = 1
var _on_confirm: Callable = Callable()
var _syncing: bool = false

var _panel: PanelContainer = null
var _title_label: Label = null
var _icon_rect: TextureRect = null
var _item_label: Label = null
var _avail_label: Label = null
var _slider: HSlider = null
var _qty_edit: LineEdit = null
var _btn_one: Button = null
var _btn_half: Button = null
var _btn_max: Button = null
var _confirm_btn: Button = null
var _cancel_btn: Button = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 90
	visible = false
	theme = MenuThemeScript.get_theme()
	_build_ui()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.025, 0.045, 0.72)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(520, 0)
	_panel.add_theme_stylebox_override("panel", MenuThemeScript.make_modal_panel_style())
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "Select Quantity"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
	vbox.add_child(_title_label)

	var item_row := HBoxContainer.new()
	item_row.add_theme_constant_override("separation", 14)
	item_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(item_row)

	_icon_rect = TextureRect.new()
	_icon_rect.custom_minimum_size = Vector2(48, 48)
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item_row.add_child(_icon_rect)

	var item_info := VBoxContainer.new()
	item_info.add_theme_constant_override("separation", 2)
	item_row.add_child(item_info)

	_item_label = Label.new()
	_item_label.add_theme_font_size_override("font_size", 24)
	item_info.add_child(_item_label)

	_avail_label = Label.new()
	_avail_label.add_theme_font_size_override("font_size", 18)
	_avail_label.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
	item_info.add_child(_avail_label)

	var control_row := HBoxContainer.new()
	control_row.add_theme_constant_override("separation", 14)
	vbox.add_child(control_row)

	_slider = HSlider.new()
	_slider.min_value = 1
	_slider.max_value = 2
	_slider.step = 1
	_slider.value = 1
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.value_changed.connect(_on_slider_changed)
	control_row.add_child(_slider)

	_qty_edit = LineEdit.new()
	_qty_edit.custom_minimum_size = Vector2(96, 44)
	_qty_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty_edit.add_theme_font_size_override("font_size", 24)
	_qty_edit.select_all_on_focus = true
	_qty_edit.text_changed.connect(_on_text_changed)
	_qty_edit.text_submitted.connect(_on_text_submitted)
	_qty_edit.focus_exited.connect(_sync_edit_text_clamped)
	control_row.add_child(_qty_edit)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 10)
	preset_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(preset_row)

	_btn_one = _make_preset_btn("1", func() -> void: _set_quantity(1))
	_btn_half = _make_preset_btn("Half", func() -> void: _set_quantity(maxi(1, _max_qty / 2)))
	_btn_max = _make_preset_btn("Max", func() -> void: _set_quantity(_max_qty))
	preset_row.add_child(_btn_one)
	preset_row.add_child(_btn_half)
	preset_row.add_child(_btn_max)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 14)
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(action_row)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(150, 46)
	_cancel_btn.add_theme_font_size_override("font_size", 22)
	MenuThemeScript.apply_selectable_button_styles(_cancel_btn, false)
	_cancel_btn.pressed.connect(cancel)
	action_row.add_child(_cancel_btn)

	_confirm_btn = Button.new()
	_confirm_btn.text = "Confirm"
	_confirm_btn.custom_minimum_size = Vector2(170, 46)
	_confirm_btn.add_theme_font_size_override("font_size", 22)
	MenuThemeScript.apply_selectable_button_styles(_confirm_btn, true)
	_confirm_btn.pressed.connect(confirm)
	action_row.add_child(_confirm_btn)

	_wire_focus_navigation()


func _wire_focus_navigation() -> void:
	_slider.focus_mode = Control.FOCUS_ALL
	UINav.wire_horizontal_list([_btn_one, _btn_half, _btn_max], true)
	UINav.wire_horizontal_list([_cancel_btn, _confirm_btn], true)

	_slider.focus_neighbor_bottom = _btn_half.get_path()
	_slider.focus_neighbor_top = _confirm_btn.get_path()

	for b in [_btn_one, _btn_half, _btn_max]:
		b.focus_neighbor_top = _slider.get_path()
	_btn_one.focus_neighbor_bottom = _cancel_btn.get_path()
	_btn_half.focus_neighbor_bottom = _confirm_btn.get_path()
	_btn_max.focus_neighbor_bottom = _confirm_btn.get_path()

	_cancel_btn.focus_neighbor_top = _btn_one.get_path()
	_confirm_btn.focus_neighbor_top = _btn_max.get_path()
	_cancel_btn.focus_neighbor_bottom = _slider.get_path()
	_confirm_btn.focus_neighbor_bottom = _slider.get_path()


func _make_preset_btn(label_txt: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.custom_minimum_size = Vector2(100, 38)
	btn.add_theme_font_size_override("font_size", 20)
	MenuThemeScript.apply_selectable_button_styles(btn, false)
	btn.pressed.connect(cb)
	return btn


## Opens the modal for `max_qty`. If `max_qty <= 1`, immediately invokes `on_confirm(1)`.
func open_for_item(
	title: String,
	item: ItemDataScript,
	max_qty: int,
	confirm_label: String,
	on_confirm: Callable,
	initial_qty: int = -1
) -> void:
	if max_qty <= 1:
		if on_confirm.is_valid():
			on_confirm.call(maxi(1, max_qty))
		return

	_max_qty = maxi(2, max_qty)
	_on_confirm = on_confirm
	_title_label.text = title
	_confirm_btn.text = confirm_label

	if item != null:
		_icon_rect.texture = item.get_display_icon()
		_item_label.text = item.display_name
		_item_label.add_theme_color_override("font_color", item.get_display_color())
	else:
		_icon_rect.texture = null
		_item_label.text = "Item"
		_item_label.add_theme_color_override("font_color", Color.WHITE)

	_avail_label.text = "Available: %d" % _max_qty
	_slider.min_value = 1
	_slider.max_value = _max_qty
	var start_val: int = _max_qty if initial_qty <= 0 else clampi(initial_qty, 1, _max_qty)
	_set_quantity(start_val)
	visible = true
	_slider.grab_focus()


func _set_quantity(qty: int) -> void:
	_current_qty = clampi(qty, 1, _max_qty)
	_syncing = true
	_slider.value = _current_qty
	_qty_edit.text = str(_current_qty)
	_syncing = false


func _on_slider_changed(val: float) -> void:
	if _syncing:
		return
	_set_quantity(int(roundf(val)))


func _on_text_changed(new_text: String) -> void:
	if _syncing:
		return
	if new_text.strip_edges().is_empty():
		return
	var filtered := ""
	for i in range(new_text.length()):
		var ch := new_text[i]
		if ch >= "0" and ch <= "9":
			filtered += ch
	if filtered != new_text:
		_syncing = true
		_qty_edit.text = filtered
		_qty_edit.caret_column = filtered.length()
		_syncing = false
	if filtered.is_empty():
		return
	var parsed: int = clampi(int(filtered), 1, _max_qty)
	_current_qty = parsed
	_syncing = true
	_slider.value = parsed
	if int(filtered) > _max_qty:
		_qty_edit.text = str(_max_qty)
		_qty_edit.caret_column = _qty_edit.text.length()
	_syncing = false


func _on_text_submitted(_text: String) -> void:
	_sync_edit_text_clamped()
	confirm()


func _sync_edit_text_clamped() -> void:
	var txt := _qty_edit.text.strip_edges()
	var val: int = int(txt) if txt.is_valid_int() else _current_qty
	_set_quantity(val)


func confirm() -> void:
	if not visible:
		return
	_sync_edit_text_clamped()
	var chosen: int = clampi(_current_qty, 1, _max_qty)
	var cb := _on_confirm
	_on_confirm = Callable()
	visible = false
	confirmed.emit(chosen)
	if cb.is_valid():
		cb.call(chosen)


func cancel() -> void:
	if not visible:
		return
	_on_confirm = Callable()
	visible = false
	cancelled.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if UINav.is_cancel(event):
		cancel()
		get_viewport().set_input_as_handled()
	elif UINav.is_confirm(event):
		var focused := get_viewport().gui_get_focus_owner()
		if focused == _slider or focused == null:
			confirm()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and (kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER):
			confirm()
			get_viewport().set_input_as_handled()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			cancel()
