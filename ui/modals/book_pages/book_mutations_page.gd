extends Node
class_name BookMutationsPage
## Compendium Book controller for the Mutations section (Elemental Variants, Elites & Mini-Bosses).
## Shows discovered anomalous mutations, multiplier scaling, extra abilities, and host species.

const Helper = preload("res://ui/modals/book_pages/book_page_helper.gd")
const BestiaryRegistryScript = preload("res://core/records/bestiary_registry.gd")
const BestiaryEntryScript = preload("res://core/records/bestiary_entry_data.gd")
const VariantDataScript = preload("res://entities/enemies/enemy_variant_data.gd")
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
	_load_discovered_mutations()
	var total_pages: int = maxi(1, ceili(float(_discovered.size()) / float(ENTRIES_PER_PAGE)))
	_current_page = clampi(page_index, 0, total_pages - 1)
	if is_instance_valid(_book_ui) and _book_ui.has_method("set_page_pagination"):
		_book_ui.call("set_page_pagination", &"mutations", _current_page, total_pages)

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
	_left_root.name = "MutationsLeftPage"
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
	var title := Helper.make_ink_label("ANOMALOUS MUTATIONS", 29, Helper.INK_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_header_count_lbl = Helper.make_ink_label("0 Recorded", 22, Helper.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_header_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_header_count_lbl)

	root_vbox.add_child(Helper.make_ornate_divider(false))

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	root_vbox.add_child(_list_vbox)


func _build_right_page(parent: Control) -> void:
	_right_root = Control.new()
	_right_root.name = "MutationsRightPage"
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


func _load_discovered_mutations() -> void:
	_discovered.clear()
	var rm := get_node_or_null("/root/RecordsManager")
	if not is_instance_valid(rm) or not rm.has_method("get_all_records"):
		return
	var all_rec: Dictionary = rm.call("get_all_records", &"mutations")
	for key in all_rec.keys():
		var rec: Variant = all_rec[key]
		if not (rec is Dictionary):
			continue
		var entry := BestiaryRegistryScript.resolve_entry(&"mutations", StringName(key), rec as Dictionary)
		_discovered.append({
			"entry": entry,
			"record": rec as Dictionary,
		})

	_discovered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ea := a["entry"] as BestiaryEntryScript
		var eb := b["entry"] as BestiaryEntryScript
		if ea.mutation_tier != eb.mutation_tier:
			return ea.mutation_tier > eb.mutation_tier
		return ea.display_name.naturalnocasecmp_to(eb.display_name) < 0
	)
	_header_count_lbl.text = "%d Recorded" % _discovered.size()


func _rebuild_left_list(entries: Array[Dictionary]) -> void:
	for child in _list_vbox.get_children():
		child.queue_free()

	for item in entries:
		var entry := item["entry"] as BestiaryEntryScript
		var rec := item["record"] as Dictionary
		var is_selected: bool = (entry.id == _selected_id)
		var elem := _resolve_mutation_element(entry, rec)
		var accent: Color = ElementTypeScript.get_color(elem)
		if elem == ElementTypeScript.Element.PHYSICAL:
			accent = Color(0.75, 0.45, 0.95, 1.0)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 86)
		Helper.apply_row_button_styles(btn, is_selected, accent)
		btn.pressed.connect(_on_mutation_selected.bind(entry.id))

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
			Color(0.20, 0.14, 0.24, 0.92),
			accent,
			2,
			4,
			6,
			6
		))
		row.add_child(icon_box)

		var thumb_tex := _resolve_thumbnail_texture(entry, rec)
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = thumb_tex
		icon.modulate = entry.tint_color if entry.tint_color != Color.WHITE else Color.WHITE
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

		var tier_txt := entry.mutation_tier_label if not entry.mutation_tier_label.is_empty() else "Mutation"
		var sub_lbl := Helper.make_ink_label("%s  •  %s" % [tier_txt, ElementTypeScript.get_label(elem)], 18, Helper.INK_MUTED)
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
	var elem := _resolve_mutation_element(entry, rec)
	var elem_color: Color = ElementTypeScript.get_color(elem)
	var frames := _resolve_preview_frames(entry, rec)
	var is_miniboss := (int(rec.get("tier", entry.mutation_tier)) == VariantDataScript.Tier.MINI_BOSS)

	# Showcase Header
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	_detail_vbox.add_child(top_row)

	var frame_dict := Helper.make_portrait_frame(Vector2(142, 142), false)
	var frame := frame_dict["frame"] as NinePatchRect
	var content := frame_dict["content"] as Control
	var tint_str: float = 0.45 if entry.tint_color != Color.WHITE else 0.0
	content.add_child(Helper.build_animated_portrait(frames, Vector2(114, 114), entry.tint_color, tint_str))
	top_row.add_child(frame)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_col.add_theme_constant_override("separation", 8)
	top_row.add_child(title_col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	if is_miniboss:
		var crown := TextureRect.new()
		crown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		crown.texture = Helper.get_crown_texture()
		crown.custom_minimum_size = Vector2(28, 28)
		crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		name_row.add_child(crown)
	var title_lbl := Helper.make_ink_label(entry.display_name, 30, Helper.INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(title_lbl)
	title_col.add_child(name_row)

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	var tier_color := Color(1.0, 0.85, 0.30, 1.0) if is_miniboss else Color(0.84, 0.62, 1.0, 1.0)
	pills.add_child(Helper.make_pill_badge(entry.mutation_tier_label if not entry.mutation_tier_label.is_empty() else "Mutation", tier_color, 17))
	pills.add_child(Helper.make_pill_badge(ElementTypeScript.get_label(elem), elem_color, 17))
	if bool(rec.get("super_armor", entry.super_armor)):
		pills.add_child(Helper.make_pill_badge("Super Armor", Color(1.0, 0.65, 0.35, 1.0), 17))
	title_col.add_child(pills)

	title_col.add_child(Helper.make_ink_label(
		"Slain: %d   •   First Recorded: %s" % [int(rec.get("count", 1)), Helper.format_unix_date(int(rec.get("first_discovered_unix", 0)))],
		18,
		Helper.INK_MUTED
	))

	_detail_vbox.add_child(Helper.make_ornate_divider(false))
	var lore_lbl := Helper.make_ink_label(entry.lore, 21, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true)
	lore_lbl.add_theme_constant_override("line_spacing", 4)
	_detail_vbox.add_child(lore_lbl)

	# Modifiers / Scaling Card
	var mod_panel := PanelContainer.new()
	mod_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style())
	_detail_vbox.add_child(mod_panel)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	mod_panel.add_child(grid)

	if entry.id == &"orc_miniboss":
		_add_stat_pair(grid, "Base Vitality:", "%d HP" % entry.base_hp)
		_add_stat_pair(grid, "Base Attack:", "%d DMG" % entry.base_attack)
		_add_stat_pair(grid, "Movement Speed:", "%.0f" % entry.base_speed)
		_add_stat_pair(grid, "Spoils:", entry.loot_hint)
	else:
		_add_stat_pair(grid, "Vitality Scaling:", "x%.2f" % float(rec.get("hp_mult", entry.hp_mult)))
		_add_stat_pair(grid, "Damage Scaling:", "x%.2f" % float(rec.get("damage_mult", entry.dmg_mult)))
		_add_stat_pair(grid, "Speed Scaling:", "x%.2f" % float(rec.get("speed_mult", entry.spd_mult)))
		_add_stat_pair(grid, "Stagger Resistance:", "Unstoppable" if bool(rec.get("super_armor", entry.super_armor)) else "Standard")

	# Mutated Abilities & Observed Hosts
	var extra_panel := PanelContainer.new()
	extra_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style())
	_detail_vbox.add_child(extra_panel)

	var extra_vbox := VBoxContainer.new()
	extra_vbox.add_theme_constant_override("separation", 10)
	extra_panel.add_child(extra_vbox)

	var extras_list: Array = rec.get("extras", []) as Array if rec.get("extras") is Array else []
	if extras_list.is_empty():
		for ex in entry.default_extras:
			extras_list.append(String(ex))

	if not extras_list.is_empty():
		extra_vbox.add_child(Helper.make_ink_label("Mutated Traits:", 20, Helper.INK_DARK))
		for ex_raw in extras_list:
			var ex_id := StringName(str(ex_raw))
			var line := "• %s — %s" % [BestiaryRegistryScript.get_extra_label(ex_id), BestiaryRegistryScript.get_extra_description(ex_id)]
			extra_vbox.add_child(Helper.make_ink_label(line, 18, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true))
	else:
		extra_vbox.add_child(Helper.make_ink_label("Traits: Elemental aura & infused attacks.", 20, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true))

	var hosts_raw: Variant = rec.get("hosts", [])
	if hosts_raw is Array and not (hosts_raw as Array).is_empty():
		var host_names: Array[String] = []
		for h in (hosts_raw as Array):
			var h_entry := BestiaryRegistryScript.get_monster_entry(StringName(str(h)))
			host_names.append(h_entry.display_name if h_entry != null else String(h).capitalize())
		extra_vbox.add_child(Helper.make_ink_label("Observed Hosts: %s" % ", ".join(host_names), 19, Helper.INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))


func _resolve_mutation_element(entry: BestiaryEntryScript, rec: Dictionary) -> ElementTypeScript.Element:
	if rec.has("element"):
		return int(rec.get("element", 0)) as ElementTypeScript.Element
	var profile := Helper.load_elemental_profile(entry.elemental_profile_path)
	if profile != null:
		return profile.innate_attack_element
	return ElementTypeScript.Element.PHYSICAL


func _resolve_preview_frames(entry: BestiaryEntryScript, rec: Dictionary) -> SpriteFrames:
	if not entry.scene_path.is_empty() or not entry.sprite_frames_path.is_empty():
		return Helper.resolve_sprite_frames(String(entry.id), entry.sprite_frames_path, entry.scene_path)
	var hosts_raw: Variant = rec.get("hosts", [])
	if hosts_raw is Array and not (hosts_raw as Array).is_empty():
		var host_id := StringName(str((hosts_raw as Array)[0]))
		var host_entry := BestiaryRegistryScript.get_monster_entry(host_id)
		if host_entry != null:
			return Helper.resolve_sprite_frames(String(host_entry.id), host_entry.sprite_frames_path, host_entry.scene_path)
	return Helper.resolve_sprite_frames("slime_chromatic", "res://data/enemies/sprite_frames/slime_chromatic.tres", "")


func _resolve_thumbnail_texture(entry: BestiaryEntryScript, rec: Dictionary) -> Texture2D:
	if int(rec.get("tier", entry.mutation_tier)) == VariantDataScript.Tier.MINI_BOSS and entry.id != &"orc_miniboss":
		var crown := Helper.get_crown_texture()
		if crown != null:
			return crown
	var frames := _resolve_preview_frames(entry, rec)
	return Helper.get_idle_frame_texture(frames)


func _add_stat_pair(grid: GridContainer, label_text: String, val_text: String) -> void:
	var k := Helper.make_ink_label(label_text, 20, Helper.INK_MUTED)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := Helper.make_ink_label(val_text, 20, Helper.INK_DARK, HORIZONTAL_ALIGNMENT_RIGHT)
	grid.add_child(k)
	grid.add_child(v)


func _on_mutation_selected(mut_id: StringName) -> void:
	if _selected_id == mut_id:
		return
	_selected_id = mut_id
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(&"book_page_flip")
	refresh_spread(_current_page)
