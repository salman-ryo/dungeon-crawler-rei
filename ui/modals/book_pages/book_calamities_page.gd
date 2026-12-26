extends Node
class_name BookCalamitiesPage
## Special full two-page boss spread controller for the Calamities section.
## Displays one vanquished Boss/Calamity per spread with crimson-gold framing,
## live composite rig/animated showcase, combat stats, elemental profile, lore, and attack patterns.

const Helper = preload("res://ui/modals/book_pages/book_page_helper.gd")
const BestiaryRegistryScript = preload("res://core/records/bestiary_registry.gd")
const BestiaryEntryScript = preload("res://core/records/bestiary_entry_data.gd")
const ElementTypeScript = preload("res://combat/element_type.gd")

var _book_ui: Node = null
var _left_root: Control = null
var _right_root: Control = null

var _left_vbox: VBoxContainer = null
var _right_vbox: VBoxContainer = null

var _discovered: Array[Dictionary] = []
var _current_page: int = 0


func setup(book_ui: Node, left_parent: Control, right_parent: Control) -> void:
	_book_ui = book_ui
	_build_pages(left_parent, right_parent)
	set_page_visible(false)


func set_page_visible(is_visible: bool) -> void:
	if is_instance_valid(_left_root):
		_left_root.visible = is_visible
	if is_instance_valid(_right_root):
		_right_root.visible = is_visible


func refresh_spread(page_index: int) -> void:
	_load_discovered_calamities()
	var total_pages: int = maxi(1, _discovered.size())
	_current_page = clampi(page_index, 0, total_pages - 1)
	if is_instance_valid(_book_ui) and _book_ui.has_method("set_page_pagination"):
		_book_ui.call("set_page_pagination", &"calamities", _current_page, total_pages)

	_rebuild_spread()


func _build_pages(left_parent: Control, right_parent: Control) -> void:
	_left_root = Control.new()
	_left_root.name = "CalamitiesLeftPage"
	_left_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_left_root.offset_left = 22.0
	_left_root.offset_top = 12.0
	_left_root.offset_right = -22.0
	_left_root.offset_bottom = -56.0
	left_parent.add_child(_left_root)

	_left_vbox = VBoxContainer.new()
	_left_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_left_vbox.add_theme_constant_override("separation", 10)
	_left_root.add_child(_left_vbox)

	_right_root = Control.new()
	_right_root.name = "CalamitiesRightPage"
	_right_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_right_root.offset_left = 22.0
	_right_root.offset_top = 12.0
	_right_root.offset_right = -22.0
	_right_root.offset_bottom = -56.0
	right_parent.add_child(_right_root)

	_right_vbox = VBoxContainer.new()
	_right_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_right_vbox.add_theme_constant_override("separation", 12)
	_right_root.add_child(_right_vbox)


func _load_discovered_calamities() -> void:
	_discovered.clear()
	var rm := get_node_or_null("/root/RecordsManager")
	if not is_instance_valid(rm) or not rm.has_method("get_all_records"):
		return
	var all_rec: Dictionary = rm.call("get_all_records", &"calamities")
	for key in all_rec.keys():
		var rec: Variant = all_rec[key]
		if not (rec is Dictionary):
			continue
		var entry := BestiaryRegistryScript.resolve_entry(&"calamities", StringName(key), rec as Dictionary)
		_discovered.append({
			"entry": entry,
			"record": rec as Dictionary,
		})

	_discovered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := int((a["record"] as Dictionary).get("first_discovered_unix", 0))
		var tb := int((b["record"] as Dictionary).get("first_discovered_unix", 0))
		if ta != tb:
			return ta < tb
		return (a["entry"] as BestiaryEntryScript).display_name.naturalnocasecmp_to((b["entry"] as BestiaryEntryScript).display_name) < 0
	)


func _rebuild_spread() -> void:
	for child in _left_vbox.get_children():
		child.queue_free()
	for child in _right_vbox.get_children():
		child.queue_free()

	if _discovered.is_empty() or _current_page >= _discovered.size():
		return

	var item: Dictionary = _discovered[_current_page]
	var entry := item["entry"] as BestiaryEntryScript
	var rec := item["record"] as Dictionary
	var profile := Helper.load_elemental_profile(entry.elemental_profile_path)
	var elem: ElementTypeScript.Element = profile.innate_attack_element if profile != null else ElementTypeScript.Element.PHYSICAL
	var elem_color: Color = ElementTypeScript.get_color(elem)

	# --- LEFT SPREAD: Calamity Showcase & Combat Stats ---
	var left_header := HBoxContainer.new()
	_left_vbox.add_child(left_header)
	var h_lbl := Helper.make_ink_label("CALAMITY DOSSIER", 28, Helper.INK_CRIMSON)
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_header.add_child(h_lbl)
	var num_lbl := Helper.make_ink_label("Archive #%d" % (_current_page + 1), 21, Helper.INK_GOLD_DARK, HORIZONTAL_ALIGNMENT_RIGHT)
	num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	left_header.add_child(num_lbl)

	_left_vbox.add_child(Helper.make_ornate_divider(true))

	var portrait_box := Helper.make_portrait_frame(Vector2(188, 188), true)
	var frame := portrait_box["frame"] as NinePatchRect
	var content := portrait_box["content"] as Control
	content.add_child(Helper.build_boss_showcase(entry.scene_path, entry.sprite_frames_path, Vector2(156, 156)))
	_left_vbox.add_child(frame)

	var name_lbl := Helper.make_ink_label(entry.display_name.to_upper(), 30, Helper.INK_CRIMSON, HORIZONTAL_ALIGNMENT_CENTER)
	_left_vbox.add_child(name_lbl)

	if not entry.epithet.is_empty():
		var ep_lbl := Helper.make_ink_label(entry.epithet, 20, Helper.INK_GOLD_DARK, HORIZONTAL_ALIGNMENT_CENTER)
		_left_vbox.add_child(ep_lbl)

	var pills := HBoxContainer.new()
	pills.alignment = BoxContainer.ALIGNMENT_CENTER
	pills.add_theme_constant_override("separation", 8)
	pills.add_child(Helper.make_pill_badge(entry.family, Color(1.0, 0.80, 0.36, 1.0), 15))
	pills.add_child(Helper.make_pill_badge(entry.domain_label, Color(0.96, 0.62, 0.56, 1.0), 15))
	pills.add_child(Helper.make_pill_badge(ElementTypeScript.get_label(elem), elem_color, 15))
	_left_vbox.add_child(pills)

	var stats_panel := PanelContainer.new()
	stats_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style(
		Color(0.86, 0.72, 0.62, 0.55),
		Color(0.56, 0.14, 0.18, 0.85),
		2,
		4
	))
	_left_vbox.add_child(stats_panel)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 8)
	stats_panel.add_child(stats_vbox)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	stats_vbox.add_child(grid)

	var hp_display := maxi(entry.base_hp, int(rec.get("max_hp_seen", entry.base_hp)))
	_add_stat_pair(grid, "Vanquished:", "%d Time%s" % [int(rec.get("count", 1)), "s" if int(rec.get("count", 1)) != 1 else ""])
	_add_stat_pair(grid, "First Slain:", Helper.format_unix_date(int(rec.get("first_discovered_unix", 0))))
	_add_stat_pair(grid, "Vitality:", "%d HP" % hp_display)
	_add_stat_pair(grid, "Threat Rating:", "%d ATK  /  %d DEF" % [entry.base_attack, entry.base_defense])

	var aff_text := ", ".join(Helper.format_elemental_notes(profile))
	stats_vbox.add_child(Helper.make_ink_label("Elemental Profile: %s" % aff_text, 19, Helper.INK_CRIMSON, HORIZONTAL_ALIGNMENT_LEFT, true))

	# --- RIGHT SPREAD: Chronicle, Signature Attacks & Spoils ---
	var right_header := Helper.make_ink_label("CHRONICLE & TACTICS", 28, Helper.INK_CRIMSON)
	_right_vbox.add_child(right_header)
	_right_vbox.add_child(Helper.make_ornate_divider(true))

	var lore_panel := PanelContainer.new()
	lore_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style(
		Color(0.86, 0.72, 0.62, 0.45),
		Color(0.56, 0.14, 0.18, 0.80),
		2,
		4
	))
	_right_vbox.add_child(lore_panel)
	var lore_lbl := Helper.make_ink_label(entry.lore, 21, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true)
	lore_lbl.add_theme_constant_override("line_spacing", 4)
	lore_panel.add_child(lore_lbl)

	var moves_panel := PanelContainer.new()
	moves_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	moves_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style(
		Color(0.86, 0.72, 0.62, 0.55),
		Color(0.56, 0.14, 0.18, 0.85),
		2,
		4
	))
	_right_vbox.add_child(moves_panel)

	var moves_vbox := VBoxContainer.new()
	moves_vbox.add_theme_constant_override("separation", 8)
	moves_panel.add_child(moves_vbox)

	moves_vbox.add_child(Helper.make_ink_label("Signature Mechanics", 22, Helper.INK_CRIMSON))
	if entry.signature_moves.is_empty():
		moves_vbox.add_child(Helper.make_ink_label("• Relentless boss onslaught.", 19, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true))
	else:
		for mv in entry.signature_moves:
			moves_vbox.add_child(Helper.make_ink_label("• %s" % mv, 19, Helper.INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true))

	var spoils_panel := PanelContainer.new()
	spoils_panel.add_theme_stylebox_override("panel", Helper.make_parchment_box_style(
		Color(0.92, 0.82, 0.64, 0.65),
		Color(0.68, 0.48, 0.12, 0.90),
		2,
		4
	))
	_right_vbox.add_child(spoils_panel)

	var spoils_vbox := VBoxContainer.new()
	spoils_vbox.add_theme_constant_override("separation", 4)
	spoils_panel.add_child(spoils_vbox)

	var hab_text := ", ".join(entry.habitats) if not entry.habitats.is_empty() else "Deep Sanctum"
	spoils_vbox.add_child(Helper.make_ink_label("Domain: %s" % hab_text, 19, Helper.INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true))
	if not entry.loot_hint.is_empty():
		spoils_vbox.add_child(Helper.make_ink_label("Spoils: %s" % entry.loot_hint, 19, Helper.INK_GOLD_DARK, HORIZONTAL_ALIGNMENT_LEFT, true))


func _add_stat_pair(grid: GridContainer, label_text: String, val_text: String) -> void:
	var k := Helper.make_ink_label(label_text, 19, Helper.INK_MUTED)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := Helper.make_ink_label(val_text, 19, Helper.INK_DARK, HORIZONTAL_ALIGNMENT_RIGHT)
	grid.add_child(k)
	grid.add_child(v)
