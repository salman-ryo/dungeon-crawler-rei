extends Control
class_name BookUI

const UINav = preload("res://ui/common/ui_nav.gd")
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
var _slide_tween: Tween = null
var _page_tween: Tween = null
var _suppress_record_refresh: bool = false
var _is_closing: bool = false

var _book_stage: Control = null
var _left_half: Control = null
var _right_half: Control = null
var _left_spread_tex: TextureRect = null
var _right_spread_tex: TextureRect = null
var _left_calamity_tex: TextureRect = null
var _right_calamity_tex: TextureRect = null
var _cover_leaf: Control = null
var _page_flip_leaf: Control = null
var _page_flip_tex_rect: TextureRect = null
var _page_flip_shadow: ColorRect = null
var _flip_parchment_left: Texture2D = null
var _flip_parchment_right: Texture2D = null
var _flip_calamity_left: Texture2D = null
var _flip_calamity_right: Texture2D = null
static var _cover_tex_cache: Texture2D = null


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = MenuThemeScript.get_theme()
	_setup_textures()
	_setup_book_animation_rig()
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

	if UINav.is_cancel(event):
		close()
		get_viewport().set_input_as_handled()
		return

	if UINav.is_tab_prev(event):
		_cycle_tab(-1)
		get_viewport().set_input_as_handled()
		return
	if UINav.is_tab_next(event):
		_cycle_tab(1)
		get_viewport().set_input_as_handled()
		return

	if UINav.is_nav_left(event):
		_turn_page(-1)
		get_viewport().set_input_as_handled()
		return
	if UINav.is_nav_right(event):
		_turn_page(1)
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


func _cycle_tab(step: int) -> void:
	var order: Array[StringName] = [&"fish", &"monsters", &"mutations", &"calamities"]
	var idx: int = order.find(_active_tab_id)
	if idx < 0:
		idx = 0
	var next_idx: int = (idx + step + order.size()) % order.size()
	select_tab(order[next_idx])


func set_shortcut_blocker(blocker: Callable) -> void:
	_shortcut_blocker = blocker


func is_open() -> bool:
	return visible and not _is_closing


func open(initial_tab: StringName = &"") -> void:
	if initial_tab != &"" and _has_tab(initial_tab):
		_active_tab_id = initial_tab
	var was_effectively_open: bool = visible and not _is_closing
	_is_closing = false
	visible = true
	_refresh_tab_visuals()
	_refresh_unread_badges()
	_refresh_active_spread()
	_mark_active_tab_seen()
	if not was_effectively_open:
		_play_sfx(&"book_open")
		_play_open_animation()
		visibility_toggled.emit(true)


func close() -> void:
	if not visible or _is_closing:
		return
	_is_closing = true
	_play_sfx(&"book_close")
	visibility_toggled.emit(false)
	_play_close_animation()


func toggle(tab_id: StringName = &"") -> void:
	if is_open() and (tab_id == &"" or tab_id == _active_tab_id):
		close()
	else:
		open(tab_id)


func select_tab(tab_id: StringName) -> void:
	if not _has_tab(tab_id):
		return
	if _active_tab_id == tab_id and is_open():
		return
	var old_col: int = int(_get_tab_def(_active_tab_id).get("col", 0))
	var new_col: int = int(_get_tab_def(tab_id).get("col", 0))
	_active_tab_id = tab_id
	_play_sfx(&"book_tab_switch")
	_refresh_tab_visuals()
	_refresh_active_spread()
	_mark_active_tab_seen()
	if is_open() and (_open_tween == null or not _open_tween.is_valid()):
		_play_page_flip(1 if new_col >= old_col else -1)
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
	var show_calamity: bool = (_active_tab_id == &"calamities")
	calamity_overlay.visible = false
	if is_instance_valid(_left_calamity_tex):
		_left_calamity_tex.visible = show_calamity
	if is_instance_valid(_right_calamity_tex):
		_right_calamity_tex.visible = show_calamity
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
	_play_page_flip(1 if delta > 0 else -1)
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
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	if is_instance_valid(_page_flip_leaf):
		_page_flip_leaf.visible = false

	# Start as a closed tome centered on screen, then swing open from the spine.
	backdrop.modulate.a = 0.0
	_book_stage.pivot_offset = Vector2(1080.0, 440.0)
	_book_stage.position = Vector2(-360.0, 42.0)
	_book_stage.scale = Vector2(0.86, 0.86)
	_book_stage.modulate.a = 0.0

	_cover_leaf.visible = true
	_cover_leaf.position = Vector2(720.0, 0.0)
	_cover_leaf.scale = Vector2.ONE
	_cover_leaf.modulate = Color.WHITE

	_left_half.visible = false
	_left_half.scale = Vector2(0.0, 1.0)
	_right_half.visible = true
	_right_half.scale = Vector2.ONE

	_set_chrome_opacity(0.0)
	tab_row.position.y = -42.0

	var ui_id: int = get_instance_id()
	_open_tween = create_tween()
	_open_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	# 1) Closed book appears cleanly on screen.
	_open_tween.set_parallel(true)
	_open_tween.tween_property(backdrop, "modulate:a", 1.0, 0.16)
	_open_tween.tween_property(_book_stage, "modulate:a", 1.0, 0.14)
	_open_tween.tween_property(_book_stage, "position:y", 0.0, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_book_stage, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Brief beat so the player clearly sees the closed book before it opens.
	_open_tween.set_parallel(false)
	_open_tween.tween_interval(0.11)

	# 2) Front cover lifts toward the spine while a parallel tween slides the book to full-spread center.
	_open_tween.tween_callback(func() -> void:
		var inst := instance_from_id(ui_id) as BookUI
		if not is_instance_valid(inst) or inst._is_closing:
			return
		inst._slide_tween = inst.create_tween()
		inst._slide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		inst._slide_tween.tween_property(inst._book_stage, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	)
	_open_tween.set_parallel(true)
	_open_tween.tween_property(_cover_leaf, "scale:x", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_open_tween.tween_property(_cover_leaf, "position:y", -8.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_cover_leaf, "modulate", Color(0.82, 0.76, 0.78, 1.0), 0.16)

	# 3) At spine midpoint, swap cover -> unfolding left page half.
	_open_tween.set_parallel(false)
	_open_tween.tween_callback(func() -> void:
		var inst := instance_from_id(ui_id) as BookUI
		if not is_instance_valid(inst) or inst._is_closing:
			return
		inst._cover_leaf.visible = false
		inst._left_half.visible = true
		inst._left_half.scale = Vector2(0.0, 1.0)
	)
	_open_tween.tween_property(_left_half, "scale:x", 1.0, 0.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 4) Ink content, tabs, buttons, and footer settle into place.
	_open_tween.set_parallel(true)
	_open_tween.tween_property(left_page_area, "modulate:a", 1.0, 0.15)
	_open_tween.tween_property(right_page_area, "modulate:a", 1.0, 0.15)
	_open_tween.tween_property(tab_row, "modulate:a", 1.0, 0.16)
	_open_tween.tween_property(tab_row, "position:y", -54.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(prev_button, "modulate:a", 0.35 if prev_button.disabled else 1.0, 0.14)
	_open_tween.tween_property(next_button, "modulate:a", 0.35 if next_button.disabled else 1.0, 0.14)
	_open_tween.tween_property(page_label, "modulate:a", 1.0, 0.14)
	_open_tween.tween_property(close_button, "modulate:a", 1.0, 0.14)
	_open_tween.tween_property(footer_hint_label, "modulate:a", 1.0, 0.14)


func _play_close_animation() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	if is_instance_valid(_page_flip_leaf):
		_page_flip_leaf.visible = false

	var ui_id: int = get_instance_id()
	_open_tween = create_tween()
	_open_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	# 1) Quickly fade page ink & tabs.
	_open_tween.set_parallel(true)
	_open_tween.tween_property(left_page_area, "modulate:a", 0.0, 0.08)
	_open_tween.tween_property(right_page_area, "modulate:a", 0.0, 0.08)
	_open_tween.tween_property(tab_row, "modulate:a", 0.0, 0.08)
	_open_tween.tween_property(prev_button, "modulate:a", 0.0, 0.08)
	_open_tween.tween_property(next_button, "modulate:a", 0.0, 0.08)
	_open_tween.tween_property(page_label, "modulate:a", 0.0, 0.08)
	_open_tween.tween_property(close_button, "modulate:a", 0.0, 0.08)
	_open_tween.tween_property(footer_hint_label, "modulate:a", 0.0, 0.08)

	# 2) Fold left half closed toward spine while sliding back to center.
	_open_tween.set_parallel(false)
	_open_tween.tween_callback(func() -> void:
		var inst := instance_from_id(ui_id) as BookUI
		if not is_instance_valid(inst) or not inst._is_closing:
			return
		inst._slide_tween = inst.create_tween()
		inst._slide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		inst._slide_tween.tween_property(inst._book_stage, "position:x", -360.0, 0.27).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	)
	_open_tween.tween_property(_left_half, "scale:x", 0.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# 3) Swap to closing cover leaf and snap shut.
	_open_tween.tween_callback(func() -> void:
		var inst := instance_from_id(ui_id) as BookUI
		if not is_instance_valid(inst) or not inst._is_closing:
			return
		inst._left_half.visible = false
		inst._cover_leaf.visible = true
		inst._cover_leaf.position = Vector2(720.0, -6.0)
		inst._cover_leaf.scale = Vector2(0.0, 1.0)
		inst._cover_leaf.modulate = Color(0.85, 0.80, 0.82, 1.0)
	)
	_open_tween.set_parallel(true)
	_open_tween.tween_property(_cover_leaf, "scale:x", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_cover_leaf, "position:y", 0.0, 0.14)
	_open_tween.tween_property(_cover_leaf, "modulate", Color.WHITE, 0.14)

	# 4) Fade closed book away.
	_open_tween.set_parallel(false)
	_open_tween.tween_interval(0.04)
	_open_tween.set_parallel(true)
	_open_tween.tween_property(_book_stage, "modulate:a", 0.0, 0.12)
	_open_tween.tween_property(_book_stage, "scale", Vector2(0.88, 0.88), 0.12)
	_open_tween.tween_property(backdrop, "modulate:a", 0.0, 0.12)
	_open_tween.set_parallel(false)
	_open_tween.tween_callback(func() -> void:
		var inst := instance_from_id(ui_id) as BookUI
		if not is_instance_valid(inst) or not inst._is_closing:
			return
		inst._is_closing = false
		inst.visible = false
		inst._book_stage.scale = Vector2.ONE
		inst._book_stage.position = Vector2.ZERO
		inst._book_stage.modulate.a = 1.0
		inst.backdrop.modulate.a = 1.0
	)


func _play_page_flip(direction: int) -> void:
	if not is_instance_valid(_page_flip_leaf):
		return
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()

	var is_calamity: bool = (_active_tab_id == &"calamities")
	var right_tex: Texture2D = _flip_calamity_right if is_calamity else _flip_parchment_right
	var left_tex: Texture2D = _flip_calamity_left if is_calamity else _flip_parchment_left
	var ui_id: int = get_instance_id()

	_page_flip_leaf.visible = true
	_page_flip_leaf.modulate = Color.WHITE
	_page_tween = create_tween()
	_page_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	if direction >= 0:
		# Turning forward: Right page lifts toward spine, then lands onto Left page.
		_configure_flip_sheet(true, right_tex)
		left_page_area.modulate.a = 0.25
		right_page_area.modulate.a = 1.0

		_page_tween.set_parallel(true)
		_page_tween.tween_property(_page_flip_leaf, "scale:x", 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_page_tween.tween_property(_page_flip_leaf, "position:y", -8.0, 0.10)
		_page_tween.tween_property(_page_flip_leaf, "modulate", Color(0.90, 0.85, 0.78, 1.0), 0.10)

		_page_tween.set_parallel(false)
		_page_tween.tween_callback(func() -> void:
			var inst := instance_from_id(ui_id) as BookUI
			if is_instance_valid(inst):
				inst._configure_flip_sheet(false, left_tex)
				inst._page_flip_leaf.scale.x = 0.0
				inst._page_flip_leaf.position.y = -8.0
		)
		_page_tween.set_parallel(true)
		_page_tween.tween_property(_page_flip_leaf, "scale:x", 1.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_page_tween.tween_property(_page_flip_leaf, "position:y", 0.0, 0.11)
		_page_tween.tween_property(_page_flip_leaf, "modulate", Color.WHITE, 0.11)
		_page_tween.tween_property(left_page_area, "modulate:a", 1.0, 0.13)
	else:
		# Turning backward: Left page lifts toward spine, then lands onto Right page.
		_configure_flip_sheet(false, left_tex)
		left_page_area.modulate.a = 1.0
		right_page_area.modulate.a = 0.25

		_page_tween.set_parallel(true)
		_page_tween.tween_property(_page_flip_leaf, "scale:x", 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_page_tween.tween_property(_page_flip_leaf, "position:y", -8.0, 0.10)
		_page_tween.tween_property(_page_flip_leaf, "modulate", Color(0.90, 0.85, 0.78, 1.0), 0.10)

		_page_tween.set_parallel(false)
		_page_tween.tween_callback(func() -> void:
			var inst := instance_from_id(ui_id) as BookUI
			if is_instance_valid(inst):
				inst._configure_flip_sheet(true, right_tex)
				inst._page_flip_leaf.scale.x = 0.0
				inst._page_flip_leaf.position.y = -8.0
		)
		_page_tween.set_parallel(true)
		_page_tween.tween_property(_page_flip_leaf, "scale:x", 1.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_page_tween.tween_property(_page_flip_leaf, "position:y", 0.0, 0.11)
		_page_tween.tween_property(_page_flip_leaf, "modulate", Color.WHITE, 0.11)
		_page_tween.tween_property(right_page_area, "modulate:a", 1.0, 0.13)

	_page_tween.set_parallel(false)
	_page_tween.tween_callback(func() -> void:
		var inst := instance_from_id(ui_id) as BookUI
		if is_instance_valid(inst) and is_instance_valid(inst._page_flip_leaf):
			inst._page_flip_leaf.visible = false
	)


func _configure_flip_sheet(on_right_side: bool, sheet_tex: Texture2D) -> void:
	if not is_instance_valid(_page_flip_leaf):
		return
	if on_right_side:
		_page_flip_leaf.position = Vector2(720.0, 0.0)
		_page_flip_leaf.pivot_offset = Vector2(0.0, 440.0)
		_page_flip_tex_rect.position = Vector2(16.0, 40.0)
		_page_flip_shadow.position = Vector2(16.0, 40.0)
	else:
		_page_flip_leaf.position = Vector2(0.0, 0.0)
		_page_flip_leaf.pivot_offset = Vector2(720.0, 440.0)
		_page_flip_tex_rect.position = Vector2(56.0, 40.0)
		_page_flip_shadow.position = Vector2(676.0, 40.0)
	_page_flip_tex_rect.texture = sheet_tex


func _set_chrome_opacity(alpha_val: float) -> void:
	left_page_area.modulate.a = alpha_val
	right_page_area.modulate.a = alpha_val
	tab_row.modulate.a = alpha_val
	prev_button.modulate.a = alpha_val * (0.35 if prev_button.disabled else 1.0)
	next_button.modulate.a = alpha_val * (0.35 if next_button.disabled else 1.0)
	page_label.modulate.a = alpha_val
	close_button.modulate.a = alpha_val
	footer_hint_label.modulate.a = alpha_val


func _setup_book_animation_rig() -> void:
	var spread_tex := load_book_texture(PATH_SPREAD)
	var cal_tex := load_book_texture(PATH_CALAMITY_OVERLAY)
	var ornaments_tex := load_book_texture(PATH_ORNAMENTS)

	book_spread.visible = false
	calamity_overlay.visible = false

	_book_stage = Control.new()
	_book_stage.name = "BookStage"
	_book_stage.size = Vector2(1440.0, 880.0)
	_book_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_root.add_child(_book_stage)

	_left_half = Control.new()
	_left_half.name = "LeftHalf"
	_left_half.position = Vector2(0.0, 0.0)
	_left_half.size = Vector2(720.0, 880.0)
	_left_half.pivot_offset = Vector2(720.0, 440.0)
	_left_half.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_stage.add_child(_left_half)

	_right_half = Control.new()
	_right_half.name = "RightHalf"
	_right_half.position = Vector2(720.0, 0.0)
	_right_half.size = Vector2(720.0, 880.0)
	_right_half.pivot_offset = Vector2(0.0, 440.0)
	_right_half.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_stage.add_child(_right_half)

	_left_spread_tex = _make_half_tex_rect("LeftSpreadTex", _slice_atlas(spread_tex, Rect2(0, 0, 180, 220)), true)
	_left_half.add_child(_left_spread_tex)
	_right_spread_tex = _make_half_tex_rect("RightSpreadTex", _slice_atlas(spread_tex, Rect2(180, 0, 180, 220)), true)
	_right_half.add_child(_right_spread_tex)

	_left_calamity_tex = _make_half_tex_rect("LeftCalamityTex", _slice_atlas(cal_tex, Rect2(0, 0, 180, 220)), false)
	_left_calamity_tex.visible = false
	_left_half.add_child(_left_calamity_tex)
	_right_calamity_tex = _make_half_tex_rect("RightCalamityTex", _slice_atlas(cal_tex, Rect2(180, 0, 180, 220)), false)
	_right_calamity_tex.visible = false
	_right_half.add_child(_right_calamity_tex)

	tab_row.reparent(_book_stage)
	footer_hint_label.reparent(_book_stage)
	left_page_area.reparent(_left_half)
	prev_button.reparent(_left_half)

	right_page_area.reparent(_right_half)
	next_button.reparent(_right_half)
	page_label.reparent(_right_half)
	close_button.reparent(_right_half)

	# Parchment-only slices for smooth paper-turn animation without moving the outer cover.
	_flip_parchment_left = _slice_atlas(spread_tex, Rect2(14, 10, 162, 198))
	_flip_parchment_right = _slice_atlas(spread_tex, Rect2(184, 10, 162, 198))
	_flip_calamity_left = _slice_atlas(cal_tex, Rect2(14, 10, 162, 198))
	_flip_calamity_right = _slice_atlas(cal_tex, Rect2(184, 10, 162, 198))

	_page_flip_leaf = Control.new()
	_page_flip_leaf.name = "PageFlipLeaf"
	_page_flip_leaf.size = Vector2(720.0, 880.0)
	_page_flip_leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_flip_leaf.z_index = 8
	_page_flip_leaf.visible = false
	_book_stage.add_child(_page_flip_leaf)

	_page_flip_tex_rect = TextureRect.new()
	_page_flip_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_page_flip_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_page_flip_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_page_flip_tex_rect.size = Vector2(648.0, 792.0)
	_page_flip_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_flip_leaf.add_child(_page_flip_tex_rect)

	_page_flip_shadow = ColorRect.new()
	_page_flip_shadow.size = Vector2(28.0, 792.0)
	_page_flip_shadow.color = Color(0.14, 0.08, 0.05, 0.22)
	_page_flip_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_flip_leaf.add_child(_page_flip_shadow)

	# Closed leather cover hinged along the spine (x = 720).
	_cover_leaf = Control.new()
	_cover_leaf.name = "CoverLeaf"
	_cover_leaf.position = Vector2(720.0, 0.0)
	_cover_leaf.size = Vector2(720.0, 880.0)
	_cover_leaf.pivot_offset = Vector2(0.0, 440.0)
	_cover_leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover_leaf.z_index = 12
	_cover_leaf.visible = false
	_book_stage.add_child(_cover_leaf)

	var cover_rect := TextureRect.new()
	cover_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cover_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover_rect.stretch_mode = TextureRect.STRETCH_SCALE
	cover_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover_rect.texture = _get_or_build_cover_texture(spread_tex)
	cover_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_cover_leaf.add_child(cover_rect)

	var emblem := TextureRect.new()
	emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.texture = _slice_atlas(ornaments_tex, Rect2(144, 0, 16, 16))
	emblem.position = Vector2(316.0, 232.0)
	emblem.size = Vector2(88.0, 88.0)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover_leaf.add_child(emblem)

	var cover_title := Label.new()
	cover_title.text = "COMPENDIUM"
	cover_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover_title.position = Vector2(100.0, 344.0)
	cover_title.size = Vector2(520.0, 64.0)
	cover_title.add_theme_font_size_override("font_size", 46)
	cover_title.add_theme_color_override("font_color", Color(0.95, 0.80, 0.40, 1.0))
	cover_title.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.09, 1.0))
	cover_title.add_theme_constant_override("outline_size", 6)
	cover_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover_leaf.add_child(cover_title)

	var cover_sub := Label.new()
	cover_sub.text = "Bestiary  •  Mutations  •  Calamities"
	cover_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover_sub.position = Vector2(110.0, 418.0)
	cover_sub.size = Vector2(500.0, 40.0)
	cover_sub.add_theme_font_size_override("font_size", 21)
	cover_sub.add_theme_color_override("font_color", Color(0.78, 0.68, 0.56, 0.92))
	cover_sub.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.08, 1.0))
	cover_sub.add_theme_constant_override("outline_size", 4)
	cover_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover_leaf.add_child(cover_sub)


func _make_half_tex_rect(node_name: String, tex: Texture2D, blocks_mouse: bool) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = node_name
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.texture = tex
	tr.mouse_filter = Control.MOUSE_FILTER_STOP if blocks_mouse else Control.MOUSE_FILTER_IGNORE
	return tr


static func _get_or_build_cover_texture(spread_tex: Texture2D) -> Texture2D:
	if _cover_tex_cache != null:
		return _cover_tex_cache
	if spread_tex == null:
		return null
	var src_img := spread_tex.get_image()
	if src_img == null or src_img.is_empty():
		return null
	var img := Image.create(180, 220, false, Image.FORMAT_RGBA8)
	img.blit_rect(src_img, Rect2i(180, 0, 180, 220), Vector2i.ZERO)

	var leather := Color8(32, 23, 44)
	var leather_hi := Color8(48, 34, 64)
	var leather_lo := Color8(20, 14, 28)
	var spine_col := Color8(24, 17, 34)
	var gold := Color8(206, 158, 62)
	var gold_hi := Color8(236, 198, 96)

	# Fill interior parchment area with rich leather cover.
	for y in range(10, 206):
		for x in range(8, 170):
			img.set_pixel(x, y, leather)

	# Spine binding along x = 0..11 + brass studs.
	for y in range(8, 209):
		for x in range(0, 12):
			img.set_pixel(x, y, spine_col)
		img.set_pixel(12, y, leather_lo)
		img.set_pixel(13, y, leather_hi)
	for sy in [36, 72, 108, 144, 180]:
		for dy in range(0, 2):
			for dx in range(0, 2):
				img.set_pixel(5 + dx, sy + dy, gold)

	# Inner bevel & ornate gold filigree frame.
	for x in range(18, 162):
		img.set_pixel(x, 18, leather_hi)
		img.set_pixel(x, 198, leather_lo)
		img.set_pixel(x, 24, gold)
		img.set_pixel(x, 192, gold)
	for y in range(18, 199):
		img.set_pixel(18, y, leather_hi)
		img.set_pixel(161, y, leather_lo)
		img.set_pixel(24, y, gold)
		img.set_pixel(155, y, gold)
	for corner in [Vector2i(24, 24), Vector2i(155, 24), Vector2i(24, 192), Vector2i(155, 192)]:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				img.set_pixel(corner.x + dx, corner.y + dy, gold_hi)

	# Brass clasp on the right edge.
	for y in range(100, 120):
		for x in range(168, 179):
			img.set_pixel(x, y, gold if y > 102 and y < 117 else leather_lo)
		img.set_pixel(172, y, gold_hi)

	_cover_tex_cache = ImageTexture.create_from_image(img)
	return _cover_tex_cache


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


static func get_book_icon_texture() -> Texture2D:
	const CACHE_KEY := "__book_icon_32"
	if _tex_cache.has(CACHE_KEY):
		return _tex_cache[CACHE_KEY] as Texture2D
	var ornaments_tex := load_book_texture(PATH_ORNAMENTS)
	var icon_tex := _slice_atlas(ornaments_tex, Rect2(96, 0, 32, 32))
	if icon_tex != null:
		_tex_cache[CACHE_KEY] = icon_tex
	return icon_tex


static func _slice_atlas(tex: Texture2D, region: Rect2) -> AtlasTexture:
	if tex == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = region
	return atlas
