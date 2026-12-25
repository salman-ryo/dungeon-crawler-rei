extends RefCounted
class_name SettingsPanelRows
## Reusable pixel-art row builders for SettingsMenuUI tabs (639x270 viewport).

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")


class SettingsPage extends ScrollContainer:
	var content: VBoxContainer = null
	var _refreshers: Array[Callable] = []

	func add_refresher(cb: Callable) -> void:
		_refreshers.append(cb)

	func refresh() -> void:
		for cb in _refreshers:
			if cb.is_valid():
				cb.call()


static func make_page() -> SettingsPage:
	var page := SettingsPage.new()
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 6)
	page.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)
	page.content = vbox
	return page


static func add_section_header(page: SettingsPage, text: String) -> void:
	var lbl := Label.new()
	lbl.text = text.to_upper()
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
	page.content.add_child(lbl)


static func add_slider_row(
	page: SettingsPage,
	label_text: String,
	getter: Callable,
	setter: Callable,
	min_val: float = 0.0,
	max_val: float = 1.0,
	step: float = 0.05
) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := MenuThemeScript.make_panel_style(Color(0.075, 0.085, 0.135, 0.92), Color(0.20, 0.23, 0.34, 0.85), 1, 4)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = min_val
	slider.max_value = max_val
	slider.step = step
	slider.custom_minimum_size = Vector2(300, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value = float(getter.call())
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(76, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 22)
	val_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_SECONDARY)
	val_lbl.text = "%d%%" % roundi(slider.value * 100.0)
	row.add_child(val_lbl)

	var updating := {"flag": false}
	slider.value_changed.connect(func(v: float) -> void:
		if updating["flag"]:
			return
		val_lbl.text = "%d%%" % roundi(v * 100.0)
		setter.call(v)
	)
	page.add_refresher(func() -> void:
		updating["flag"] = true
		var cur: float = float(getter.call())
		slider.value = cur
		val_lbl.text = "%d%%" % roundi(cur * 100.0)
		updating["flag"] = false
	)
	page.content.add_child(card)


static func add_toggle_row(
	page: SettingsPage,
	label_text: String,
	getter: Callable,
	setter: Callable
) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := MenuThemeScript.make_panel_style(Color(0.075, 0.085, 0.135, 0.92), Color(0.20, 0.23, 0.34, 0.85), 1, 4)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
	row.add_child(lbl)

	var btn := CheckButton.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(110, 38)
	btn.button_pressed = bool(getter.call())
	btn.text = "ON" if btn.button_pressed else "OFF"
	btn.add_theme_font_size_override("font_size", 22)
	row.add_child(btn)

	var updating := {"flag": false}
	btn.toggled.connect(func(pressed: bool) -> void:
		btn.text = "ON" if pressed else "OFF"
		if updating["flag"]:
			return
		setter.call(pressed)
	)
	page.add_refresher(func() -> void:
		updating["flag"] = true
		var cur: bool = bool(getter.call())
		btn.button_pressed = cur
		btn.text = "ON" if cur else "OFF"
		updating["flag"] = false
	)
	page.content.add_child(card)


static func add_option_row(
	page: SettingsPage,
	label_text: String,
	options: Array[Dictionary],
	getter: Callable,
	setter: Callable
) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := MenuThemeScript.make_panel_style(Color(0.075, 0.085, 0.135, 0.92), Color(0.20, 0.23, 0.34, 0.85), 1, 4)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
	row.add_child(lbl)

	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.custom_minimum_size = Vector2(260, 40)
	opt.add_theme_font_size_override("font_size", 22)
	for i in options.size():
		opt.add_item(String(options[i]["label"]), i)
	row.add_child(opt)

	var sync_selection := func() -> void:
		var cur: Variant = getter.call()
		for i in options.size():
			if options[i]["value"] == cur:
				opt.select(i)
				return
		if options.size() > 0:
			opt.select(0)

	sync_selection.call()

	var updating := {"flag": false}
	opt.item_selected.connect(func(index: int) -> void:
		if updating["flag"]:
			return
		if index >= 0 and index < options.size():
			setter.call(options[index]["value"])
	)
	page.add_refresher(func() -> void:
		updating["flag"] = true
		sync_selection.call()
		updating["flag"] = false
	)
	page.content.add_child(card)
