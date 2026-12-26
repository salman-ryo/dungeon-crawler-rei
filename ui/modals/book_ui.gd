extends Control
class_name BookUI
## Standalone illustrated Compendium Book overlay (1920x1080 HD UI).
## Hosts four sections: Fish, Monsters, Mutations (Elites/Mini-Bosses), and Calamities (Bosses).
## Modular page controllers plug into each tab's LeftPageArea & RightPageArea.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const BookFishPageScript = preload("res://ui/modals/book_pages/book_fish_page.gd")
const BookMonstersPageScript = preload("res://ui/modals/book_pages/book_monsters_page.gd")
const BookMutationsPageScript = preload("res://ui/modals/book_pages/book_mutations_page.gd")
const BookCalamitiesPageScript = preload("res://ui/modals/book_pages/book_calamities_page.gd")

const PATH_SPREAD := "res://assets/art/ui/book/book_spread.png"
const PATH_CALAMITY_OVERLAY := "res://assets/art/ui/book/calamity_spread_overlay.png"
const PATH_TABS := "res://assets/art/ui/book/book_tabs.png"
const PATH_ORNAMENTS := "res://assets/art/ui/book/book_ornaments.png"

static var _tex_cache: Dictionary = {}

signal visibility_toggled(is_open: bool)
signal tab_changed(tab_id: StringName)
signal page_changed(tab_id: StringName, page_index: int)

const TAB_DEFS: Array[Dictionary] = [
	{
		"id": &"fish",
		"title": "Fish",
		"col": 0,
		"empty_title": "No Fish Recorded Yet",
		"empty_hint": "Cast your line in Oakhaven's river or dungeon ponds.\nEvery unique species caught will be chronicled here.",
		"accent": Color(0.18, 0.45, 0.56, 1.0),
	},
	{
		"id": &"monsters",
		"title": "Monsters",
		"col": 1,
		"empty_title": "No Monsters Recorded Yet",
		"empty_hint": "Venture into the wilds and dungeons.\nDefeated monster species are sketched onto these pages.",
		"accent": Color(0.28, 0.46, 0.24, 1.0),
	},
	{
		"id": &"mutations",
		"title": "Mutations",
		"col": 2,
		"empty_title": "No Mutations Recorded Yet",
		"empty_hint": "Beware Elemental Variants, Elites, and Mini-Bosses.\nSlaying anomalous foes reveals their mutated traits.",
		"accent": Color(0.46, 0.24, 0.60, 1.0),
	},
	{
		"id": &"calamities",
		"title": "Calamities",
		"col": 3,
		"empty_title": "No Calamities Slain Yet",
		"empty_hint": "Floor Bosses and ancient sovereigns rule the deepest halls.\nVanquish a Calamity to break the crimson seal.",
		"accent": Color(0.62, 0.14, 0.20, 1.0),
	},
]

const INK_DARK := Color(0.21, 0.14, 0.09, 1.0)
const INK_MUTED := Color(0.42, 0.31, 0.22, 1.0)
const INK_CRIMSON := Color(0.56, 0.12, 0.16, 1.0)

@onready var backdrop: ColorRect = $Backdrop
@onready var book_root: Control = $CenterContainer/BookRoot
@onready var tab_row: HBoxContainer = $CenterContainer/BookRoot/TabRow
@onready var book_spread: TextureRect = $CenterContainer/BookRoot/BookSpread
@onready var calamity_overlay: TextureRect = $CenterContainer/BookRoot/CalamityOverlay
@onready var left_page_area: Control = $CenterContainer/BookRoot/LeftPageArea
@onready var right_page_area: Control = $CenterContainer/BookRoot/RightPageArea
@onready var empty_left_box: Control = $CenterContainer/BookRoot/LeftPageArea/EmptyLeftBox
@onready var empty_right_box: Control = $CenterContainer/BookRoot/RightPageArea/EmptyRightBox
@onready var empty_left_title: Label = $CenterContainer/BookRoot/LeftPageArea/EmptyLeftBox/VBox/TitleLabel
@onready var empty_left_count: Label = $CenterContainer/BookRoot/LeftPageArea/EmptyLeftBox/VBox/CountLabel
@onready var empty_right_title: Label = $CenterContainer/BookRoot/RightPageArea/EmptyRightBox/VBox/TitleLabel
@onready var empty_right_hint: Label = $CenterContainer/BookRoot/RightPageArea/EmptyRightBox/VBox/HintLabel
@onready var prev_button: TextureButton = $CenterContainer/BookRoot/PrevPageButton
@onready var next_button: TextureButton = $CenterContainer/BookRoot/NextPageButton
@onready var page_label: Label = $CenterContainer/BookRoot/PageLabel
@onready var close_button: TextureButton = $CenterContainer/BookRoot/CloseButton
@onready var footer_hint_label: Label = $CenterContainer/BookRoot/FooterHintLabel

var _active_tab_id: StringName = &"fish"
var _page_indices: Dictionary = {
	&"fish": 0,
	&"monsters": 0,
	&"mutations": 0,
	&"calamities": 0,
}
var _page_totals: Dictionary = {
	&"fish": 1,
	&"monsters": 1,
	&"mutations": 1,
	&"calamities": 1,
}
var _tab_widgets: Dictionary = {}
var _page_controllers: Dictionary = {}
var _shortcut_blocker: Callable = Callable()
var _open_tween: Tween = null
var _page_tween: Tween = null
var _suppress_record_refresh: bool = false


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = MenuThemeScript.get_theme()
	_setup_textures()
	_build_tab_buttons()
	_setup_page_controllers()
	_connect_signals()
	_refresh_footer_hint()
	_refresh_tab_visuals()
	_refresh_active_spread()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_book"):
		if visible:
			close()
			get_viewport().set_input_as_handled()
			return
		if not _is_shortcut_blocked():
			open()
			get_viewport().set_input_as_handled()
			return

	if not visible:
		return

	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key_ev := event as InputEventKey
		match key_ev.physical_keycode:
			KEY_1:
				select_tab(&"fish")
				get_viewport().set_input_as_handled()
				return
			KEY_2:
				select_tab(&"monsters")
				get_viewport().set_input_as_handled()
				return
			KEY_3:
				select_tab(&"mutations")
				get_viewport().set_input_as_handled()
				return
			KEY_4:
				select_tab(&"calamities")
				get_viewport().set_input_as_handled()
				return
			KEY_LEFT, KEY_A:
				_turn_page(-1)
				get_viewport().set_input_as_handled()
				return
			KEY_RIGHT, KEY_D:
				_turn_page(1)
				get_viewport().set_input_as_handled()
				return


func set_shortcut_blocker(blocker: Callable) -> void:
	_shortcut_blocker = blocker


func is_open() -> bool:
	return visible


func open(initial_tab: StringName = &"") -> void:
	if initial_tab != &"" and _has_tab(initial_tab):
		_active_tab_id = initial_tab
	var was_open := visible
	visible = true
	_refresh_tab_visuals()
	_refresh_unread_badges()
	_refresh_active_spread()
	_mark_active_tab_seen()
	if not was_open:
		_play_sfx(&"book_open")
		_play_open_animation()
		visibility_toggled.emit(true)


func close() -> void:
	if not visible:
		return
	visible = false
	_play_sfx(&"book_close")
	visibility_toggled.emit(false)


func toggle(tab_id: StringName = &"") -> void:
	if visible and (tab_id == &"" or tab_id == _active_tab_id):
		close()
	else:
		open(tab_id)


func select_tab(tab_id: StringName) -> void:
	if not _has_tab(tab_id):
		return
	if _active_tab_id == tab_id and visible:
		return
	_active_tab_id = tab_id
	_play_sfx(&"book_tab_switch")
	_refresh_tab_visuals()
	_refresh_active_spread()
	_mark_active_tab_seen()
	tab_changed.emit(_active_tab_id)


func register_page_controller(tab_id: StringName, controller: Node) -> void:
	if not _has_tab(tab_id) or not is_instance_valid(controller):
		return
	_page_controllers[tab_id] = controller
	if visible and _active_tab_id == tab_id:
		_refresh_active_spread()


func set_page_pagination(tab_id: StringName, current_page: int, total_pages: int) -> void:
	var clamped_total: int = maxi(1, total_pages)
	var clamped_page: int = clampi(current_page, 0, clamped_total - 1)
	_page_totals[tab_id] = clamped_total
	_page_indices[tab_id] = clamped_page
	if tab_id == _active_tab_id:
		_update_pagination_controls()


func get_left_page_area() -> Control:
	return left_page_area


func get_right_page_area() -> Control:
	return right_page_area


func _setup_page_controllers() -> void:
	var fish_page := BookFishPageScript.new()
	fish_page.name = "BookFishPage"
	add_child(fish_page)
	fish_page.setup(self, left_page_area, right_page_area)
	register_page_controller(&"fish", fish_page)

	var monsters_page := BookMonstersPageScript.new()
	monsters_page.name = "BookMonstersPage"
	add_child(monsters_page)
	monsters_page.setup(self, left_page_area, right_page_area)
	register_page_controller(&"monsters", monsters_page)

	var mutations_page := BookMutationsPageScript.new()
	mutations_page.name = "BookMutationsPage"
	add_child(mutations_page)
	mutations_page.setup(self, left_page_area, right_page_area)
	register_page_controller(&"mutations", mutations_page)

	var calamities_page := BookCalamitiesPageScript.new()
	calamities_page.name = "BookCalamitiesPage"
	add_child(calamities_page)
	calamities_page.setup(self, left_page_area, right_page_area)
	register_page_controller(&"calamities", calamities_page)


func _setup_textures() -> void:
	var ornaments_tex := load_book_texture(PATH_ORNAMENTS)
	book_spread.texture = load_book_texture(PATH_SPREAD)
	calamity_overlay.texture = load_book_texture(PATH_CALAMITY_OVERLAY)
	calamity_overlay.visible = false

	prev_button.texture_normal = _slice_atlas(ornaments_tex, Rect2(96, 32, 16, 16))
	prev_button.texture_hover = _slice_atlas(ornaments_tex, Rect2(128, 32, 16, 16))
	prev_button.texture_pressed = prev_button.texture_hover

	next_button.texture_normal = _slice_atlas(ornaments_tex, Rect2(112, 32, 16, 16))
	next_button.texture_hover = _slice_atlas(ornaments_tex, Rect2(144, 32, 16, 16))
	next_button.texture_pressed = next_button.texture_hover

	close_button.texture_normal = _slice_atlas(ornaments_tex, Rect2(160, 0, 16, 16))
	close_button.texture_hover = _slice_atlas(ornaments_tex, Rect2(176, 0, 16, 16))
	close_button.texture_pressed = close_button.texture_hover


func _build_tab_buttons() -> void:
	for child in tab_row.get_children():
		child.queue_free()
	_tab_widgets.clear()

	var tabs_tex := load_book_texture(PATH_TABS)
	var ornaments_tex := load_book_texture(PATH_ORNAMENTS)

	for def in TAB_DEFS:
		var tab_id: StringName = def["id"]
		var col: int = int(def["col"])
		var tex_inactive := _slice_atlas(tabs_tex, Rect2(col * 64, 0, 64, 24))
		var tex_active := _slice_atlas(tabs_tex, Rect2(col * 64, 24, 64, 24))

		var btn := Button.new()
		btn.name = "Tab_%s" % String(tab_id)
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(236, 72)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.flat = true
		btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.pressed.connect(select_tab.bind(tab_id))

		var bg := TextureRect.new()
		bg.name = "RibbonTex"
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.texture = tex_inactive
		btn.add_child(bg)

		var lbl := Label.new()
		lbl.name = "TitleLabel"
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.offset_left = 54.0
		lbl.offset_top = 8.0
		lbl.offset_right = -10.0
		lbl.offset_bottom = -4.0
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = String(def["title"])
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.06, 0.95))
		lbl.add_theme_constant_override("outline_size", 4)
		btn.add_child(lbl)

		var pip := TextureRect.new()
		pip.name = "UnreadPip"
		pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pip.texture = _slice_atlas(ornaments_tex, Rect2(128, 0, 16, 16))
		pip.position = Vector2(204, 2)
		pip.size = Vector2(28, 28)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.visible = false
		btn.add_child(pip)

		tab_row.add_child(btn)
		_tab_widgets[tab_id] = {
			"button": btn,
			"bg": bg,
			"label": lbl,
			"pip": pip,
			"tex_inactive": tex_inactive,
			"tex_active": tex_active,
		}


func _connect_signals() -> void:
	prev_button.pressed.connect(_turn_page.bind(-1))
	next_button.pressed.connect(_turn_page.bind(1))
	close_button.pressed.connect(close)
	backdrop.gui_input.connect(_on_backdrop_gui_input)

	var rm := get_node_or_null("/root/RecordsManager")
	if is_instance_valid(rm):
		if rm.has_signal(&"record_discovered") and not rm.record_discovered.is_connected(_on_record_changed):
			rm.record_discovered.connect(_on_record_changed)
		if rm.has_signal(&"record_updated") and not rm.record_updated.is_connected(_on_record_changed):
			rm.record_updated.connect(_on_record_changed)
	var sm := get_node_or_null("/root/SettingsManager")
	if is_instance_valid(sm) and sm.has_signal(&"controls_changed") and not sm.controls_changed.is_connected(_refresh_footer_hint):
		sm.controls_changed.connect(_refresh_footer_hint)


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close()


func _on_record_changed(_cat: StringName, _id: StringName, _data: Dictionary) -> void:
	if _suppress_record_refresh:
		return
	_refresh_unread_badges()
	if visible:
		_refresh_active_spread()


func _refresh_tab_visuals() -> void:
	calamity_overlay.visible = (_active_tab_id == &"calamities")
	for tab_id in _tab_widgets.keys():
		var w: Dictionary = _tab_widgets[tab_id] as Dictionary
		var is_active: bool = (tab_id == _active_tab_id)
		var bg := w["bg"] as TextureRect
		var lbl := w["label"] as Label
		if is_instance_valid(bg):
			bg.texture = w["tex_active"] if is_active else w["tex_inactive"]
			bg.position.y = -4.0 if is_active else 4.0
		if is_instance_valid(lbl):
			lbl.position.y = 4.0 if is_active else 12.0
			lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78, 1.0) if is_active else Color(0.84, 0.84, 0.88, 0.92))


func _refresh_unread_badges() -> void:
	var rm := get_node_or_null("/root/RecordsManager")
	for tab_id in _tab_widgets.keys():
		var w: Dictionary = _tab_widgets[tab_id] as Dictionary
		var pip := w.get("pip") as TextureRect
		if is_instance_valid(pip):
			pip.visible = is_instance_valid(rm) and rm.has_method("has_unread") and bool(rm.has_unread(tab_id))


func _mark_active_tab_seen() -> void:
	var rm := get_node_or_null("/root/RecordsManager")
	if is_instance_valid(rm) and rm.has_method("mark_category_seen"):
		_suppress_record_refresh = true
		rm.mark_category_seen(_active_tab_id)
		_suppress_record_refresh = false
	_refresh_unread_badges()


func _refresh_active_spread() -> void:
	for tab_id in _page_controllers.keys():
		var ctrl: Node = _page_controllers[tab_id] as Node
		if is_instance_valid(ctrl):
			if ctrl.has_method("set_page_visible"):
				ctrl.call("set_page_visible", false)
			elif ctrl is CanvasItem:
				(ctrl as CanvasItem).visible = false

	var active_ctrl: Node = _page_controllers.get(_active_tab_id, null) as Node
	var rm := get_node_or_null("/root/RecordsManager")
	var discovered_count: int = int(rm.get_discovered_count(_active_tab_id)) if is_instance_valid(rm) and rm.has_method("get_discovered_count") else 0

	if is_instance_valid(active_ctrl) and discovered_count > 0:
		empty_left_box.visible = false
		empty_right_box.visible = false
		if active_ctrl.has_method("set_page_visible"):
			active_ctrl.call("set_page_visible", true)
		elif active_ctrl is CanvasItem:
			(active_ctrl as CanvasItem).visible = true
		if active_ctrl.has_method("refresh_spread"):
			active_ctrl.call("refresh_spread", int(_page_indices.get(_active_tab_id, 0)))
	else:
		empty_left_box.visible = true
		empty_right_box.visible = true
		_populate_empty_state(_active_tab_id, discovered_count)
		set_page_pagination(_active_tab_id, 0, 1)

	_update_pagination_controls()


func _populate_empty_state(tab_id: StringName, discovered_count: int) -> void:
	var def := _get_tab_def(tab_id)
	var title_text: String = String(def.get("empty_title", "No Entries Yet"))
	var hint_text: String = String(def.get("empty_hint", "Explore the world to fill these pages."))
	var section_title: String = String(def.get("title", "Compendium"))
	var is_calamity := (tab_id == &"calamities")

	empty_left_title.text = section_title.to_upper()
	empty_left_title.add_theme_color_override("font_color", INK_CRIMSON if is_calamity else INK_DARK)
	empty_left_count.text = "Recorded: %d" % discovered_count
	empty_left_count.add_theme_color_override("font_color", INK_CRIMSON if is_calamity else INK_MUTED)

	empty_right_title.text = title_text
	empty_right_title.add_theme_color_override("font_color", INK_CRIMSON if is_calamity else INK_DARK)
	empty_right_hint.text = hint_text
	empty_right_hint.add_theme_color_override("font_color", INK_MUTED)


func _turn_page(delta: int) -> void:
	var total: int = int(_page_totals.get(_active_tab_id, 1))
	var current: int = int(_page_indices.get(_active_tab_id, 0))
	var next_idx: int = clampi(current + delta, 0, maxi(0, total - 1))
	if next_idx == current:
		return
	_page_indices[_active_tab_id] = next_idx
	_play_sfx(&"book_page_flip")
	_refresh_active_spread()
	_play_page_fade()
	page_changed.emit(_active_tab_id, next_idx)


func _update_pagination_controls() -> void:
	var total: int = maxi(1, int(_page_totals.get(_active_tab_id, 1)))
	var current: int = clampi(int(_page_indices.get(_active_tab_id, 0)), 0, total - 1)
	page_label.text = "Spread %d / %d" % [current + 1, total]
	prev_button.disabled = (current <= 0)
	prev_button.modulate.a = 0.35 if prev_button.disabled else 1.0
	next_button.disabled = (current >= total - 1)
	next_button.modulate.a = 0.35 if next_button.disabled else 1.0


func _refresh_footer_hint() -> void:
	var key_text := "B"
	var sm := get_node_or_null("/root/SettingsManager")
	if is_instance_valid(sm) and sm.has_method("get_action_key_label"):
		key_text = String(sm.get_action_key_label(&"toggle_book"))
	footer_hint_label.text = "[1-4] Switch Section   •   [A/D] or Arrows: Turn Page   •   [%s / Esc] Close" % key_text


func _play_open_animation() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	book_root.pivot_offset = book_root.size * 0.5
	book_root.scale = Vector2(0.92, 0.92)
	book_root.modulate.a = 0.0
	_open_tween = create_tween()
	_open_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_open_tween.set_parallel(true)
	_open_tween.tween_property(book_root, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(book_root, "modulate:a", 1.0, 0.14)


func _play_page_fade() -> void:
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	left_page_area.modulate.a = 0.4
	right_page_area.modulate.a = 0.4
	_page_tween = create_tween()
	_page_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_page_tween.set_parallel(true)
	_page_tween.tween_property(left_page_area, "modulate:a", 1.0, 0.12)
	_page_tween.tween_property(right_page_area, "modulate:a", 1.0, 0.12)


func _play_sfx(sfx_id: StringName) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(sfx_id)


func _is_shortcut_blocked() -> bool:
	if _shortcut_blocker.is_valid():
		return bool(_shortcut_blocker.call())
	return false


func _has_tab(tab_id: StringName) -> bool:
	for def in TAB_DEFS:
		if def["id"] == tab_id:
			return true
	return false


func _get_tab_def(tab_id: StringName) -> Dictionary:
	for def in TAB_DEFS:
		if def["id"] == tab_id:
			return def
	return {}


static func load_book_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(path)
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[path] = tex
	return tex


static func _slice_atlas(tex: Texture2D, region: Rect2) -> AtlasTexture:
	if tex == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = region
	return atlas
