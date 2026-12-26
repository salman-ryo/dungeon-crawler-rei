extends Node
class_name BookMonstersPage
## Compendium Book controller for the Monsters section.
## Displays defeated monster species only (sorted by family then name) with animated portraits & stats.

const Helper = preload("res://ui/modals/book_pages/book_page_helper.gd")
const BestiaryRegistryScript = preload("res://core/records/bestiary_registry.gd")
const BestiaryEntryScript = preload("res://core/records/bestiary_entry_data.gd")
const ElementTypeScript = preload("res://combat/element_type.gd")

const ENTRIES_PER_PAGE: int = 6

var _book_ui: Node = null
var _left_root: Control = null
var _right_root: Control = null

var _header_count_lbl: Label = null
var _list_vbox: VBoxContainer = null
var _detail_vbox: VBoxContainer = null

var _discovered: Array[Dictionary] = []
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
	_load_discovered_monsters()
	var total_pages: int = maxi(1, ceili(float(_discovered.size()) / float(ENTRIES_PER_PAGE)))
	_current_page = clampi(page_index, 0, total_pages - 1)
	if is_instance_valid(_book_ui) and _book_ui.has_method("set_page_pagination"):
		_book_ui.call("set_page_pagination", &"monsters", _current_page, total_pages)

	var start_idx: int = _current_page * ENTRIES_PER_PAGE
	var end_idx: int = mini(_discovered.size(), start_idx + ENTRIES_PER_PAGE)
	var visible_slice: Array[Dictionary] = []
	for i in range(start_idx, end_idx):
		visible_slice.append(_discovered[i])

	var selected_in_slice := false
	for item in visible_slice:
		if (item["entry"] as BestiaryEntryScript).id == _selected_id:
			selected_in_slice = true
			break
	if not selected_in_slice and not visible_slice.is_empty():
		_selected_id = (visible_slice[0]["entry"] as BestiaryEntryScript).id

	_rebuild_left_list(visible_slice)
	_rebuild_right_detail()


func _build_left_page(parent: Control) -> void:
	_left_root = Control.new()
	_left_root.name = "MonstersLeftPage"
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
	var title := Helper.make_ink_label("MONSTER BESTIARY", 30, Helper.INK_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_header_count_lbl = Helper.make_ink_label("0 Species", 22, Helper.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_header_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_header_count_lbl)

	root_vbox.add_child(Helper.make_ornate_divider(false))

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	root_vbox.add_child(_list_vbox)


func _build_right_page(parent: Control) -> void:
	_right_root = Control.new()
	_right_root.name = "MonstersRightPage"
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


func _load_discovered_monsters() -> void:
	_discovered.clear()
	var rm := get_node_or_null("/root/RecordsManager")
	if not is_instance_valid(rm) or not rm.has_method("get_all_records"):
		return
	var all_rec: Dictionary = rm.call("get_all_records", &"monsters")
	for key in all_rec.keys():
		var rec: Variant = all_rec[key]
		if not (rec is Dictionary):
			continue
		var entry := BestiaryRegistryScript.resolve_entry(&"monsters", StringName(key), rec as Dictionary)
		_discovered.append({
			"entry": entry,
			"record": rec as Dictionary,
		})

	_discovered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ea := a["entry"] as BestiaryEntryScript
		var eb := b["entry"] as BestiaryEntryScript
		if ea.family != eb.family:
			return ea.family.naturalnocasecmp_to(eb.family) < 0
		return ea.display_name.naturalnocasecmp_to(eb.display_name) < 0
	)
	_header_count_lbl.text = "%d Species" % _discovered.size()


func _rebuild_left_list(entries: Array[Dictionary]) -> void:
	for child in _list_vbox.get_children():
		child.queue_free()

	for item in entries:
		var entry := item["entry"] as BestiaryEntryScript
		var rec := item["record"] as Dictionary
		var is_selected: bool = (entry.id == _selected_id)
		var profile := Helper.load_elemental_profile(entry.elemental_profile_path)
		var elem: ElementTypeScript.Element = profile.innate_attack_element if profile != null else ElementTypeScript.Element.PHYSICAL
		var accent: Color = ElementTypeScript.get_color(elem)
		if elem == ElementTypeScript.Element.PHYSICAL:
			accent = Color(0.55, 0.44, 0.24, 1.0)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 86)
		Helper.apply_row_button_styles(btn, is_selected, accent)
		btn.pressed.connect(_on_monster_selected.bind(entry.id))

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
			accent,
			2,
			4,
			6,
			6
		))
		row.add_child(icon_box)

		var frames := Helper.resolve_sprite_frames(String(entry.id), entry.sprite_frames_path, entry.scene_path)
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = Helper.get_idle_frame_texture(frames)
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

		var name_lbl := Helper.make_ink_label(entry.display_name, 23, Helper.INK_DARK)
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_child(name_lbl)

		var elem_label := ElementTypeScript.get_label(elem)
		var sub_lbl := Helper.make_ink_label(
			"%s  •  %s  •  %s" % [entry.family, entry.attack_style, elem_label],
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
	for item in _discovered:
		if (item["entry"] as BestiaryEntryScript).id == _selected_id:
			selected_item = item
			break
	if selected_item.is_empty():
		return

	var entry := selected_item["entry"] as BestiaryEntryScript
	var rec := selected_item["record"] as Dictionary
	var profile := Helper.load_elemental_profile(entry.elemental_profile_path)
	var elem: ElementTypeScript.Element = profile.innate_attack_element if profile != null else ElementTypeScript.Element.PHYSICAL
	var elem_color: Color = ElementTypeScript.get_color(elem)
	var frames := Helper.resolve_sprite_frames(String(entry.id), entry.sprite_frames_path, entry.scene_path)

	# Top Showcase Row
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	_detail_vbox.add_child(top_row)

	var frame_dict := Helper.make_portrait_frame(Vector2(142, 142), false)
	var frame := frame_dict["frame"] as NinePatchRect
	var content := frame_dict["content"] as Control
	content.add_child(Helper.build_animated_portrait(frames, Vector2(114, 114)))
	top_row.add_child(frame)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_col.add_theme_constant_override("separation", 8)
	top_row.add_child(title_col)

	title_col.add_child(Helper.make_ink_label(entry.display_name, 30, Helper.INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true))

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	pills.add_child(Helper.make_pill_badge(entry.family, Color(0.86, 0.78, 0.60, 1.0), 17))
	pills.add_child(Helper.make_pill_badge(ElementTypeScript.get_label(elem), elem_color, 17))
	pills.add_child(Helper.make_pill_badge(entry.domain_label, Color(0.75, 0.88, 1.0, 1.0), 17))
	title_col.add_child(pills)

	var meta_lbl := Helper.make_ink_label(
		"Slain: %d   •   First Defeat: %s" % [int(rec.get("count", 1)), Helper.format_unix_date(int(rec.get("first_discovered_unix", 0)))],
		18,
		Helper.INK_MUTED
	)
	title_col.add_child(meta_lbl)

	_detail_vbox.add_child(Helper.make_ornate_divider(false))
	var lore_lbl := Helper.make_ink_label(entry.lore, 21, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true)
	lore_lbl.add_theme_constant_override("line_spacing", 4)
	_detail_vbox.add_child(lore_lbl)

	# Stats Grid
	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style())
	_detail_vbox.add_child(stats_panel)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	stats_panel.add_child(grid)

	_add_stat_pair(grid, "Base Vitality:", "%d HP" % entry.base_hp)
	_add_stat_pair(grid, "Base Attack:", "%d DMG" % entry.base_attack)
	_add_stat_pair(grid, "Combat Style:", entry.attack_style)
	_add_stat_pair(grid, "Movement Speed:", "%.0f" % entry.base_speed)

	# Affinities, Habitats & Drops
	var notes_panel := PanelContainer.new()
	notes_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style())
	_detail_vbox.add_child(notes_panel)

	var notes_vbox := VBoxContainer.new()
	notes_vbox.add_theme_constant_override("separation", 10)
	notes_panel.add_child(notes_vbox)

	var elem_notes := ", ".join(Helper.format_elemental_notes(profile))
	notes_vbox.add_child(Helper.make_ink_label("Affinities: %s" % elem_notes, 20, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true))
	var hab_text := ", ".join(entry.habitats) if not entry.habitats.is_empty() else "Dungeon Depths"
	notes_vbox.add_child(Helper.make_ink_label("Habitats: %s" % hab_text, 19, Helper.INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	if not entry.loot_hint.is_empty():
		notes_vbox.add_child(Helper.make_ink_label("Spoils: %s" % entry.loot_hint, 19, Helper.INK_GOLD_DARK, HORIZONTAL_ALIGNMENT_LEFT, true))


func _add_stat_pair(grid: GridContainer, label_text: String, val_text: String) -> void:
	var k := Helper.make_ink_label(label_text, 20, Helper.INK_MUTED)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := Helper.make_ink_label(val_text, 20, Helper.INK_DARK, HORIZONTAL_ALIGNMENT_RIGHT)
	grid.add_child(k)
	grid.add_child(v)


func _on_monster_selected(monster_id: StringName) -> void:
	if _selected_id == monster_id:
		return
	_selected_id = monster_id
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(&"book_page_flip")
	refresh_spread(_current_page)
