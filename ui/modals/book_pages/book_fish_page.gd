extends Node
class_name BookFishPage
## Compendium Book controller for the Fish section (Angler's Ledger).
## Displays only caught fish species (sorted by rarity then name) with personal-best records.

const Helper = preload("res://ui/modals/book_pages/book_page_helper.gd")
const FishDataScript = preload("res://items/fish_data.gd")
const FishRegistryScript = preload("res://items/fish_registry.gd")
const RarityConfigScript = preload("res://items/rarity_config.gd")

const ENTRIES_PER_PAGE: int = 6

var _book_ui: Node = null
var _left_root: Control = null
var _right_root: Control = null

var _header_count_lbl: Label = null
var _list_vbox: VBoxContainer = null
var _detail_vbox: VBoxContainer = null

var _caught_fish: Array[Dictionary] = []
var _selected_id: StringName = &""
var _current_page: int = 0


func setup(book_ui: Node, left_parent: Control, right_parent: Control) -> void:
	_book_ui = book_ui
	_build_left_page(left_parent)
	_build_right_page(right_parent)
	set_page_visible(false)


func set_page_visible(is_visible: bool) -> void:
	if is_instance_valid(_left_root):
		_left_root.visible = is_visible
	if is_instance_valid(_right_root):
		_right_root.visible = is_visible


func refresh_spread(page_index: int) -> void:
	_load_caught_fish()
	var total_pages: int = maxi(1, ceili(float(_caught_fish.size()) / float(ENTRIES_PER_PAGE)))
	_current_page = clampi(page_index, 0, total_pages - 1)
	if is_instance_valid(_book_ui) and _book_ui.has_method("set_page_pagination"):
		_book_ui.call("set_page_pagination", &"fish", _current_page, total_pages)

	var start_idx: int = _current_page * ENTRIES_PER_PAGE
	var end_idx: int = mini(_caught_fish.size(), start_idx + ENTRIES_PER_PAGE)
	var visible_slice: Array[Dictionary] = []
	for i in range(start_idx, end_idx):
		visible_slice.append(_caught_fish[i])

	var selected_in_slice := false
	for item in visible_slice:
		if (item["fish"] as FishDataScript).id == _selected_id:
			selected_in_slice = true
			break
	if not selected_in_slice and not visible_slice.is_empty():
		_selected_id = (visible_slice[0]["fish"] as FishDataScript).id

	_rebuild_left_list(visible_slice)
	_rebuild_right_detail()


func _build_left_page(parent: Control) -> void:
	_left_root = Control.new()
	_left_root.name = "FishLeftPage"
	_left_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_left_root.offset_left = 22.0
	_left_root.offset_top = 12.0
	_left_root.offset_right = -22.0
	_left_root.offset_bottom = -56.0
	parent.add_child(_left_root)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 8)
	_left_root.add_child(root_vbox)

	var header := HBoxContainer.new()
	root_vbox.add_child(header)
	var title := Helper.make_ink_label("ANGLER'S LEDGER", 30, Helper.INK_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_header_count_lbl = Helper.make_ink_label("0 Caught", 22, Helper.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_header_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_header_count_lbl)

	root_vbox.add_child(Helper.make_ornate_divider(false))

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	root_vbox.add_child(_list_vbox)


func _build_right_page(parent: Control) -> void:
	_right_root = Control.new()
	_right_root.name = "FishRightPage"
	_right_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_right_root.offset_left = 22.0
	_right_root.offset_top = 12.0
	_right_root.offset_right = -22.0
	_right_root.offset_bottom = -56.0
	parent.add_child(_right_root)

	_detail_vbox = VBoxContainer.new()
	_detail_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail_vbox.add_theme_constant_override("separation", 10)
	_right_root.add_child(_detail_vbox)


func _load_caught_fish() -> void:
	_caught_fish.clear()
	var rm := get_node_or_null("/root/RecordsManager")
	if not is_instance_valid(rm) or not rm.has_method("get_all_records"):
		return
	var all_rec: Dictionary = rm.call("get_all_records", &"fish")
	var pool: Array[FishDataScript] = FishRegistryScript.load_default_pool()
	var pool_by_id: Dictionary = {}
	for f in pool:
		if f != null and f.id != &"":
			pool_by_id[String(f.id)] = f

	for key in all_rec.keys():
		var rec: Variant = all_rec[key]
		if not (rec is Dictionary):
			continue
		var fish_res: FishDataScript = pool_by_id.get(String(key), null) as FishDataScript
		if fish_res == null:
			continue
		_caught_fish.append({
			"fish": fish_res,
			"record": rec as Dictionary,
		})

	_caught_fish.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fa := a["fish"] as FishDataScript
		var fb := b["fish"] as FishDataScript
		if int(fa.rarity) != int(fb.rarity):
			return int(fa.rarity) < int(fb.rarity)
		return fa.display_name.naturalnocasecmp_to(fb.display_name) < 0
	)
	_header_count_lbl.text = "%d Species" % _caught_fish.size()


func _rebuild_left_list(entries: Array[Dictionary]) -> void:
	for child in _list_vbox.get_children():
		child.queue_free()

	for item in entries:
		var fish := item["fish"] as FishDataScript
		var rec := item["record"] as Dictionary
		var is_selected: bool = (fish.id == _selected_id)
		var rarity_color: Color = RarityConfigScript.get_rarity_color(int(fish.rarity))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 86)
		Helper.apply_row_button_styles(btn, is_selected, rarity_color)
		btn.pressed.connect(_on_fish_selected.bind(fish.id))

		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 14.0
		row.offset_top = 8.0
		row.offset_right = -16.0
		row.offset_bottom = -8.0
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(row)

		var icon_box := PanelContainer.new()
		icon_box.custom_minimum_size = Vector2(64, 64)
		icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_theme_stylebox_override("panel", Helper.make_parchment_box_style(
			Color(0.96, 0.90, 0.76, 0.95),
			rarity_color,
			2,
			4,
			6,
			6
		))
		row.add_child(icon_box)

		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = fish.get_display_icon()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_child(icon)

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		text_col.add_theme_constant_override("separation", 2)
		text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(text_col)

		var name_lbl := Helper.make_ink_label(fish.display_name, 23, Helper.INK_DARK)
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_child(name_lbl)

		var sub_lbl := Helper.make_ink_label(
			"%s  •  Best %.1f cm" % [RarityConfigScript.get_rarity_name(int(fish.rarity)), float(rec.get("best_size_cm", 0.0))],
			18,
			Helper.INK_MUTED
		)
		sub_lbl.clip_text = true
		sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_child(sub_lbl)

		var count_lbl := Helper.make_ink_label("x%d" % int(rec.get("count", 1)), 23, Helper.INK_GOLD_DARK, HORIZONTAL_ALIGNMENT_RIGHT)
		count_lbl.custom_minimum_size = Vector2(54, 0)
		count_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(count_lbl)

		_list_vbox.add_child(btn)


func _rebuild_right_detail() -> void:
	for child in _detail_vbox.get_children():
		child.queue_free()

	var selected_item: Dictionary = {}
	for item in _caught_fish:
		if (item["fish"] as FishDataScript).id == _selected_id:
			selected_item = item
			break
	if selected_item.is_empty():
		return

	var fish := selected_item["fish"] as FishDataScript
	var rec := selected_item["record"] as Dictionary
	var rarity_color: Color = RarityConfigScript.get_rarity_color(int(fish.rarity))

	# Top Showcase Row: Framed Portrait + Title + Rarity Badge
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	_detail_vbox.add_child(top_row)

	var frame_dict := Helper.make_portrait_frame(Vector2(142, 142), false)
	var frame := frame_dict["frame"] as NinePatchRect
	var content := frame_dict["content"] as Control
	var sprite := TextureRect.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = fish.get_display_icon()
	sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	content.add_child(sprite)
	top_row.add_child(frame)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_col.add_theme_constant_override("separation", 8)
	top_row.add_child(title_col)

	var title_lbl := Helper.make_ink_label(fish.display_name, 30, Helper.INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true)
	title_col.add_child(title_lbl)

	var badges_row := HBoxContainer.new()
	badges_row.add_theme_constant_override("separation", 8)
	badges_row.add_child(Helper.make_pill_badge(RarityConfigScript.get_rarity_name(int(fish.rarity)), rarity_color, 17))
	badges_row.add_child(Helper.make_pill_badge(fish.get_difficulty_label(), Color(0.76, 0.88, 1.0, 1.0), 17))
	title_col.add_child(badges_row)

	var date_lbl := Helper.make_ink_label(
		"First Caught: %s" % Helper.format_unix_date(int(rec.get("first_discovered_unix", 0))),
		18,
		Helper.INK_MUTED
	)
	title_col.add_child(date_lbl)

	_detail_vbox.add_child(Helper.make_ornate_divider(false))

	# Lore / Description
	var desc_lbl := Helper.make_ink_label(fish.description, 21, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true)
	desc_lbl.add_theme_constant_override("line_spacing", 4)
	_detail_vbox.add_child(desc_lbl)

	# Angler Catch Records Card
	var records_panel := PanelContainer.new()
	records_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style())
	_detail_vbox.add_child(records_panel)

	var rec_grid := GridContainer.new()
	rec_grid.columns = 2
	rec_grid.add_theme_constant_override("h_separation", 18)
	rec_grid.add_theme_constant_override("v_separation", 10)
	records_panel.add_child(rec_grid)

	_add_stat_pair(rec_grid, "Total Caught:", "%d" % int(rec.get("count", 1)))
	_add_stat_pair(rec_grid, "Personal Best:", "%.1f cm" % float(rec.get("best_size_cm", 0.0)))
	_add_stat_pair(rec_grid, "Last Catch:", "%.1f cm" % float(rec.get("last_size_cm", 0.0)))
	_add_stat_pair(rec_grid, "Species Range:", "%.0f - %.0f cm" % [fish.size_range_cm.x, fish.size_range_cm.y])
	_add_stat_pair(rec_grid, "Sell Value:", "%d Gold" % maxi(0, fish.sell_price))
	_add_stat_pair(rec_grid, "Reel Strikes:", "%d Hit%s" % [fish.required_hits, "s" if fish.required_hits > 1 else ""])

	# Provisions & Habitat Card
	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style())
	_detail_vbox.add_child(info_panel)

	var info_vbox := VBoxContainer.new()
	info_vbox.add_theme_constant_override("separation", 10)
	info_panel.add_child(info_vbox)

	var prov_lines: Array[String] = fish.get_consumable_summary_lines()
	var prov_text := ", ".join(prov_lines) if not prov_lines.is_empty() else "Not edible"
	info_vbox.add_child(Helper.make_ink_label("Provisions: %s" % prov_text, 20, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true))
	info_vbox.add_child(Helper.make_ink_label("Habitat: %s" % _build_habitat_text(fish), 19, Helper.INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))


func _add_stat_pair(grid: GridContainer, label_text: String, val_text: String) -> void:
	var k := Helper.make_ink_label(label_text, 20, Helper.INK_MUTED)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := Helper.make_ink_label(val_text, 20, Helper.INK_DARK, HORIZONTAL_ALIGNMENT_RIGHT)
	grid.add_child(k)
	grid.add_child(v)


func _build_habitat_text(fish: FishDataScript) -> String:
	var parts: Array[String] = []
	if fish.allowed_zone_ids.is_empty():
		if fish.min_dungeon_floor > 0:
			parts.append("Dungeon Floor %d+" % fish.min_dungeon_floor)
		else:
			parts.append("Oakhaven & Dungeon Waters")
	else:
		var zones: Array[String] = []
		for z in fish.allowed_zone_ids:
			zones.append(String(z).capitalize())
		parts.append(", ".join(zones))

	if fish.min_pond_cells > 0:
		parts.append("Deep Ponds (%d+ tiles)" % fish.min_pond_cells)

	if not fish.preferred_weather.is_empty():
		var w_names: Array[String] = []
		for w in fish.preferred_weather:
			w_names.append(String(w).capitalize())
		var suffix := "Only" if fish.weather_exclusive else "Preferred"
		parts.append("Weather: %s (%s)" % [", ".join(w_names), suffix])

	return "  •  ".join(parts)


func _on_fish_selected(fish_id: StringName) -> void:
	if _selected_id == fish_id:
		return
	_selected_id = fish_id
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(&"book_page_flip")
	refresh_spread(_current_page)
