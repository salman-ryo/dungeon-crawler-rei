extends CanvasLayer
class_name GemAltarUI
## Side-by-side Elemental Altar UI (Arcuz 2 Circular Altar <-> Live Player Inventory).
## Supports BOTH drag-and-drop and double-click / right-click / Shift+click
## for combining gems (3 -> 1) and imbuing weapons (Main-Hand, Off-Hand, and Bag).

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const GemAltarSlotScript = preload("res://ui/modals/gem_altar_slot.gd")
const GemAltarRingScript = preload("res://ui/modals/gem_altar_ring.gd")
const ItemDataScript = preload("res://items/item_data.gd")
const WeaponDataScript = preload("res://items/weapon_data.gd")
const GemDataScript = preload("res://items/gem_data.gd")
const ElementTypeScript = preload("res://combat/element_type.gd")
const StatusProcDataScript = preload("res://combat/status_proc_data.gd")

signal closed

enum Mode {
	COMBINE,
	IMBUE,
}

@onready var main_panel: PanelContainer = $Root/MainPanel
@onready var lbl_gold: Label = $Root/MainPanel/Margin/RootVBox/Header/GoldLabel
@onready var btn_close: Button = $Root/MainPanel/Margin/RootVBox/Header/BtnClose
@onready var btn_tab_combine: Button = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/ModeBar/BtnCombineMode
@onready var btn_tab_imbue: Button = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/ModeBar/BtnImbueMode

@onready var view_combine: Control = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView
@onready var combine_ring: GemAltarRingScript = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView/AltarStage/Ring
@onready var slot_in_0: GemAltarSlotScript = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView/AltarStage/SlotIn0
@onready var slot_in_1: GemAltarSlotScript = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView/AltarStage/SlotIn1
@onready var slot_in_2: GemAltarSlotScript = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView/AltarStage/SlotIn2
@onready var slot_out: GemAltarSlotScript = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView/AltarStage/SlotOut
@onready var lbl_combine_info: Label = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView/Footer/InfoLabel
@onready var lbl_combine_cost: Label = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView/Footer/CostLabel
@onready var btn_do_combine: Button = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/CombineView/Footer/BtnDoCombine

@onready var view_imbue: Control = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/ImbueView
@onready var imbue_ring: GemAltarRingScript = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/ImbueView/ImbueStage/Ring
@onready var imbue_weapon_slot: GemAltarSlotScript = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/ImbueView/ImbueStage/WeaponSlot
@onready var imbue_gem_slot: GemAltarSlotScript = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/ImbueView/ImbueStage/GemSlot
@onready var lbl_imbue_info: Label = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/ImbueView/Footer/InfoLabel
@onready var lbl_imbue_cost: Label = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/ImbueView/Footer/CostLabel
@onready var btn_do_imbue: Button = $Root/MainPanel/Margin/RootVBox/Body/AltarColumn/AltarViews/ImbueView/Footer/BtnDoImbue

@onready var eq_main_slot: GemAltarSlotScript = $Root/MainPanel/Margin/RootVBox/Body/BagColumn/EquipRow/EqMainSlot
@onready var eq_off_slot: GemAltarSlotScript = $Root/MainPanel/Margin/RootVBox/Body/BagColumn/EquipRow/EqOffSlot
@onready var bag_count_label: Label = $Root/MainPanel/Margin/RootVBox/Body/BagColumn/BagHeader/BagCountLabel
@onready var bag_grid: GridContainer = $Root/MainPanel/Margin/RootVBox/Body/BagColumn/BagScroll/BagGrid

@onready var lbl_feedback: Label = $Root/MainPanel/Margin/RootVBox/FeedbackLabel
@onready var warning_overlay: Control = $Root/WarningOverlay
@onready var lbl_warning_text: Label = $Root/WarningOverlay/Card/Margin/VBox/WarningLabel
@onready var btn_warn_confirm: Button = $Root/WarningOverlay/Card/Margin/VBox/Buttons/BtnConfirm
@onready var btn_warn_cancel: Button = $Root/WarningOverlay/Card/Margin/VBox/Buttons/BtnCancel

@onready var hover_card: PanelContainer = $Root/HoverCard
@onready var hover_title: Label = $Root/HoverCard/Margin/VBox/TitleLabel
@onready var hover_meta: Label = $Root/HoverCard/Margin/VBox/MetaLabel
@onready var hover_desc: Label = $Root/HoverCard/Margin/VBox/DescLabel
@onready var hover_hint: Label = $Root/HoverCard/Margin/VBox/HintLabel

var _mode: Mode = Mode.COMBINE
var _bag_slots: Array[GemAltarSlotScript] = []
var _combine_slots: Array[GemAltarSlotScript] = []
var _combine_gem: GemDataScript = null
var _combine_filled: int = 0
var _selected_weapon_entry: Dictionary = {}
var _selected_imbue_gem: GemDataScript = null
var _feedback_timer: float = 0.0
var _hovered_slot: GemAltarSlotScript = null
var _bound_player: Node = null


func _ready() -> void:
	add_to_group("gem_altar_ui")
	visible = false
	$Root.theme = MenuThemeScript.get_theme()
	main_panel.add_theme_stylebox_override("panel", MenuThemeScript.make_panel_style(
		MenuThemeScript.COLOR_PANEL_BG, MenuThemeScript.COLOR_PANEL_BORDER, 1, 3
	))
	hover_card.add_theme_stylebox_override("panel", MenuThemeScript.make_panel_style(
		Color(0.06, 0.07, 0.11, 0.98), MenuThemeScript.COLOR_ACCENT_GOLD_DIM, 1, 2
	))
	hover_card.visible = false
	warning_overlay.visible = false

	btn_close.pressed.connect(close)
	btn_tab_combine.pressed.connect(func() -> void: _set_mode(Mode.COMBINE))
	btn_tab_imbue.pressed.connect(func() -> void: _set_mode(Mode.IMBUE))
	btn_do_combine.pressed.connect(_on_combine_pressed)
	btn_do_imbue.pressed.connect(_on_imbue_pressed)
	btn_warn_confirm.pressed.connect(_confirm_overwrite_imbue)
	btn_warn_cancel.pressed.connect(func() -> void: warning_overlay.visible = false)

	_combine_slots = [slot_in_0, slot_in_1, slot_in_2]
	for i in range(3):
		_combine_slots[i].setup_slot(self, GemAltarSlotScript.SlotRole.COMBINE_IN, i, "GEM")
	slot_out.setup_slot(self, GemAltarSlotScript.SlotRole.COMBINE_OUT, -1, "OUT")
	imbue_weapon_slot.setup_slot(self, GemAltarSlotScript.SlotRole.IMBUE_WEAPON, -1, "WPN")
	imbue_gem_slot.setup_slot(self, GemAltarSlotScript.SlotRole.IMBUE_GEM, -1, "GEM")
	eq_main_slot.setup_slot(self, GemAltarSlotScript.SlotRole.EQUIPPED_MAIN, -1, "MAIN")
	eq_off_slot.setup_slot(self, GemAltarSlotScript.SlotRole.EQUIPPED_OFFHAND, -1, "OFF")
	imbue_ring.is_imbue_mode = true

	_ensure_bag_grid(16)
	_set_feedback("Drag or double-click gems/weapons from your bag")


func _process(delta: float) -> void:
	if not visible:
		return
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			lbl_feedback.text = "Drag or double-click gems/weapons from your bag"
			lbl_feedback.add_theme_color_override("font_color", Color(0.75, 0.78, 0.88))
	if hover_card.visible:
		_position_hover_card()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if UINav.is_cancel(event):
		get_viewport().set_input_as_handled()
		if warning_overlay.visible:
			warning_overlay.visible = false
			UINav.focus_first(_bag_slots)
		else:
			close()
		return
	if warning_overlay.visible:
		return
	if UINav.is_tab_prev(event) or UINav.is_tab_next(event):
		_set_mode(Mode.IMBUE if _mode == Mode.COMBINE else Mode.COMBINE)
		get_viewport().set_input_as_handled()
		return


func open() -> void:
	_bind_player_signals()
	visible = true
	warning_overlay.visible = false
	hover_card.visible = false
	_hovered_slot = null
	_combine_gem = null
	_combine_filled = 0
	_selected_weapon_entry = {}
	_selected_imbue_gem = null
	AudioManager.play_sfx(&"altar_open")
	_set_mode(_mode)
	_refresh_all()
	call_deferred("_focus_default_slot")


func _focus_default_slot() -> void:
	if not visible:
		return
	if not UINav.focus_first(_bag_slots):
		UINav.focus_first([eq_main_slot, eq_off_slot, btn_do_combine, btn_do_imbue])


func close() -> void:
	if not visible:
		return
	visible = false
	warning_overlay.visible = false
	hover_card.visible = false
	_hovered_slot = null
	closed.emit()


func _bind_player_signals() -> void:
	var p := _get_player()
	if p == _bound_player:
		return
	if is_instance_valid(_bound_player):
		var old_inv := _bound_player.get("inventory") as Node
		if is_instance_valid(old_inv) and old_inv.has_signal("inventory_changed") and old_inv.inventory_changed.is_connected(_refresh_all):
			old_inv.inventory_changed.disconnect(_refresh_all)
		var old_eq := _bound_player.get("equipment") as Node
		if is_instance_valid(old_eq) and old_eq.has_signal("equipment_changed") and old_eq.equipment_changed.is_connected(_on_equipment_changed):
			old_eq.equipment_changed.disconnect(_on_equipment_changed)
		var old_prog := _bound_player.get("progression") as Node
		if is_instance_valid(old_prog) and old_prog.has_signal("gold_changed") and old_prog.gold_changed.is_connected(_on_gold_changed):
			old_prog.gold_changed.disconnect(_on_gold_changed)

	_bound_player = p
	if is_instance_valid(_bound_player):
		var inv := _bound_player.get("inventory") as Node
		if is_instance_valid(inv) and inv.has_signal("inventory_changed"):
			inv.inventory_changed.connect(_refresh_all)
		var eq := _bound_player.get("equipment") as Node
		if is_instance_valid(eq) and eq.has_signal("equipment_changed"):
			eq.equipment_changed.connect(_on_equipment_changed)
		var prog := _bound_player.get("progression") as Node
		if is_instance_valid(prog) and prog.has_signal("gold_changed"):
			prog.gold_changed.connect(_on_gold_changed)


func _on_equipment_changed(_slot: int, _new_item: ItemDataScript, _old_item: ItemDataScript) -> void:
	if visible:
		_refresh_all()


func _on_gold_changed(_gold: int) -> void:
	if visible:
		_refresh_gold()
		_refresh_altar()


func _set_mode(mode: Mode) -> void:
	_mode = mode
	view_combine.visible = (mode == Mode.COMBINE)
	view_imbue.visible = (mode == Mode.IMBUE)
	btn_tab_combine.modulate = Color(1.0, 0.92, 0.55) if mode == Mode.COMBINE else Color(0.68, 0.72, 0.84)
	btn_tab_imbue.modulate = Color(1.0, 0.92, 0.55) if mode == Mode.IMBUE else Color(0.68, 0.72, 0.84)
	_refresh_all()


func _ensure_bag_grid(count: int) -> void:
	var added := false
	while _bag_slots.size() < count:
		var s := GemAltarSlotScript.new()
		s.custom_minimum_size = Vector2(88, 88)
		bag_grid.add_child(s)
		s.setup_slot(self, GemAltarSlotScript.SlotRole.BAG, _bag_slots.size(), "")
		_bag_slots.append(s)
		added = true
	if added:
		_wire_altar_focus()


func _wire_altar_focus() -> void:
	var bag_cols: int = maxi(1, bag_grid.columns)
	UINav.wire_grid(_bag_slots, bag_cols, false, false)
	UINav.wire_horizontal_list([eq_main_slot, eq_off_slot], false)
	if not _bag_slots.is_empty():
		eq_main_slot.focus_neighbor_bottom = _bag_slots[0].get_path()
		eq_off_slot.focus_neighbor_bottom = _bag_slots[mini(1, _bag_slots.size() - 1)].get_path()
		_bag_slots[0].focus_neighbor_top = eq_main_slot.get_path()
		if _bag_slots.size() > 1:
			_bag_slots[1].focus_neighbor_top = eq_off_slot.get_path()
		var rows := ceili(float(_bag_slots.size()) / float(bag_cols))
		for r in range(rows):
			var right_idx := mini((r + 1) * bag_cols - 1, _bag_slots.size() - 1)
			var target_btn: Control = btn_do_combine if _mode == Mode.COMBINE else btn_do_imbue
			if is_instance_valid(target_btn):
				_bag_slots[right_idx].focus_neighbor_right = target_btn.get_path()


func _get_player() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group("player") if tree != null else null


func _get_inventory() -> Node:
	var p := _get_player()
	return p.get("inventory") if is_instance_valid(p) else null


func _get_equipment() -> Node:
	var p := _get_player()
	return p.get("equipment") if is_instance_valid(p) else null


func _get_progression() -> Node:
	var p := _get_player()
	return p.get("progression") if is_instance_valid(p) else null


func _set_feedback(msg: String, color: Color = Color(0.95, 0.92, 0.75)) -> void:
	lbl_feedback.text = msg
	lbl_feedback.add_theme_color_override("font_color", color)
	_feedback_timer = 2.6


func _refresh_gold() -> void:
	var prog := _get_progression()
	var g: int = int(prog.get("gold")) if is_instance_valid(prog) else 0
	lbl_gold.text = "Gold: %dg" % g


func _refresh_all() -> void:
	_refresh_gold()
	_refresh_inventory_panel()
	_refresh_altar()


func _refresh_inventory_panel() -> void:
	var eq := _get_equipment()
	if is_instance_valid(eq):
		var main_w: WeaponDataScript = eq.get_equipped_weapon() as WeaponDataScript
		var main_col: Color = ElementTypeScript.get_color(main_w.get_display_element()) if (main_w != null and main_w.has_active_element()) else Color(0.55, 0.62, 0.78)
		eq_main_slot.set_content(main_w, 1, main_col, _mode == Mode.COMBINE, "EQ" if main_w != null else "")

		var off_w: WeaponDataScript = eq.get_offhand_weapon() as WeaponDataScript
		var off_col: Color = ElementTypeScript.get_color(off_w.get_display_element()) if (off_w != null and off_w.has_active_element()) else Color(0.55, 0.62, 0.78)
		eq_off_slot.set_content(off_w, 1, off_col, _mode == Mode.COMBINE, "OFF" if off_w != null else "")

	var inv := _get_inventory()
	if not is_instance_valid(inv):
		return
	var slots: Array = inv.get_slots()
	_ensure_bag_grid(slots.size())
	var used: int = 0
	for i in range(slots.size()):
		var sd: Dictionary = slots[i]
		var item: ItemDataScript = sd.get("item", null) as ItemDataScript
		var qty: int = int(sd.get("quantity", 0))
		if item != null and qty > 0:
			used += 1
		var dimmed: bool = false
		var col: Color = Color(0.28, 0.32, 0.44)
		var badge: String = ""
		if item != null:
			col = item.get_display_color()
			if item is GemDataScript:
				var g: GemDataScript = item as GemDataScript
				col = g.get_element_color()
				dimmed = (_mode == Mode.COMBINE and not g.can_combine())
			elif item is WeaponDataScript:
				var w: WeaponDataScript = item as WeaponDataScript
				if w.has_active_element():
					col = ElementTypeScript.get_color(w.get_display_element())
					badge = ElementTypeScript.get_short_tag(w.get_display_element()).left(3)
				dimmed = (_mode == Mode.COMBINE)
			else:
				dimmed = true
		_bag_slots[i].set_content(item, qty, col, dimmed, badge)
	bag_count_label.text = "%d/%d" % [used, slots.size()]


func _refresh_altar() -> void:
	if _mode == Mode.COMBINE:
		_refresh_combine_altar()
	else:
		_refresh_imbue_altar()


func _refresh_combine_altar() -> void:
	var inv := _get_inventory()
	if _combine_gem != null and is_instance_valid(inv):
		var owned: int = inv.get_item_count(_combine_gem.id)
		_combine_filled = clampi(_combine_filled, 0, mini(3, owned))
		if _combine_filled == 0:
			_combine_gem = null

	if _combine_gem == null:
		for s in _combine_slots:
			s.set_content(null, 0, Color(0.35, 0.42, 0.58))
		slot_out.set_content(null, 0, Color(0.35, 0.42, 0.58))
		combine_ring.active_ratio = 0.0
		lbl_combine_info.text = "Drag or double-click 3 gems"
		lbl_combine_cost.text = "Cost: —"
		btn_do_combine.disabled = true
		return

	var elem_col := _combine_gem.get_element_color()
	for i in range(3):
		if i < _combine_filled:
			_combine_slots[i].set_content(_combine_gem, 1, elem_col)
		else:
			_combine_slots[i].set_content(null, 0, elem_col * Color(0.7, 0.7, 0.7, 0.75))

	var next_gem: GemDataScript = _combine_gem.next_tier_gem as GemDataScript
	slot_out.set_content(next_gem, 1, elem_col, _combine_filled < 3)
	combine_ring.accent_color = elem_col
	combine_ring.active_ratio = float(_combine_filled) / 3.0

	var prog := _get_progression()
	var gold: int = int(prog.get("gold")) if is_instance_valid(prog) else 0
	var cost: int = _combine_gem.combine_gold_cost
	var can_afford: bool = gold >= cost
	var ready: bool = (_combine_filled >= 3 and next_gem != null and can_afford)
	lbl_combine_info.text = "%s (%d/3)" % [next_gem.display_name if next_gem != null else "—", _combine_filled]
	lbl_combine_cost.text = "Cost: %dg" % cost
	lbl_combine_cost.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4) if can_afford else Color(1.0, 0.35, 0.35))
	btn_do_combine.disabled = not ready


func _refresh_imbue_altar() -> void:
	var sel_w: WeaponDataScript = _resolve_selected_weapon()
	var inv := _get_inventory()
	if _selected_imbue_gem != null and is_instance_valid(inv) and inv.get_item_count(_selected_imbue_gem.id) < 1:
		_selected_imbue_gem = null

	var w_col: Color = ElementTypeScript.get_color(sel_w.get_display_element()) if (sel_w != null and sel_w.has_active_element()) else Color(0.55, 0.65, 0.85)
	imbue_weapon_slot.set_content(sel_w, 1, w_col)
	var g_col: Color = _selected_imbue_gem.get_element_color() if _selected_imbue_gem != null else Color(0.45, 0.52, 0.68)
	imbue_gem_slot.set_content(_selected_imbue_gem, 1, g_col)

	if sel_w == null or _selected_imbue_gem == null:
		imbue_ring.active_ratio = 0.4 if (sel_w != null or _selected_imbue_gem != null) else 0.0
		lbl_imbue_info.text = "Drop Weapon + Gem"
		lbl_imbue_cost.text = "Cost: —"
		btn_do_imbue.disabled = true
		return

	imbue_ring.accent_color = g_col
	imbue_ring.active_ratio = 1.0
	var proc_txt: String = ""
	if _selected_imbue_gem.status_proc != null:
		var p: StatusProcDataScript = _selected_imbue_gem.status_proc
		proc_txt = " %d%% %s" % [int(roundf(p.chance * 100.0)), StatusProcDataScript.get_label(p.status_type)]
	var warn: String = " [REPLACE!]" if sel_w.has_active_element() else ""
	lbl_imbue_info.text = "+%d %s%s%s" % [
		_selected_imbue_gem.bonus_elemental_damage,
		ElementTypeScript.get_short_tag(_selected_imbue_gem.element),
		proc_txt,
		warn,
	]
	var prog := _get_progression()
	var gold: int = int(prog.get("gold")) if is_instance_valid(prog) else 0
	var cost: int = _selected_imbue_gem.imbue_gold_cost
	var can_afford: bool = gold >= cost
	lbl_imbue_cost.text = "Cost: %dg" % cost
	lbl_imbue_cost.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4) if can_afford else Color(1.0, 0.35, 0.35))
	btn_do_imbue.disabled = not can_afford


func _resolve_selected_weapon() -> WeaponDataScript:
	if _selected_weapon_entry.is_empty():
		return null
	var src: String = String(_selected_weapon_entry.get("source", ""))
	if src == "equipped":
		var eq := _get_equipment()
		return eq.get_equipped_weapon() as WeaponDataScript if is_instance_valid(eq) else null
	if src == "offhand":
		var eq := _get_equipment()
		return eq.get_offhand_weapon() as WeaponDataScript if is_instance_valid(eq) else null
	if src == "inventory":
		var inv := _get_inventory()
		var idx: int = int(_selected_weapon_entry.get("slot_index", -1))
		if is_instance_valid(inv) and idx >= 0:
			var slots: Array = inv.get_slots()
			if idx < slots.size():
				return slots[idx].get("item", null) as WeaponDataScript
	return null


# --- Drag & Drop + Double-Click Handlers ---

func _can_accept_drop(data: Dictionary, target: GemAltarSlotScript) -> bool:
	var item: ItemDataScript = data.get("item", null) as ItemDataScript
	if item == null:
		return false
	match target.role:
		GemAltarSlotScript.SlotRole.COMBINE_IN:
			if item is GemDataScript:
				var g: GemDataScript = item as GemDataScript
				return g.can_combine()
			return false
		GemAltarSlotScript.SlotRole.IMBUE_WEAPON:
			return item is WeaponDataScript
		GemAltarSlotScript.SlotRole.IMBUE_GEM:
			return item is GemDataScript
	return false


func _handle_slot_drop(data: Dictionary, target: GemAltarSlotScript) -> void:
	var item: ItemDataScript = data.get("item", null) as ItemDataScript
	var src_role: int = int(data.get("role", -1))
	var src_idx: int = int(data.get("slot_index", -1))
	if item == null:
		return

	match target.role:
		GemAltarSlotScript.SlotRole.COMBINE_IN:
			if item is GemDataScript:
				_assign_combine_gem(item as GemDataScript, false)
		GemAltarSlotScript.SlotRole.IMBUE_WEAPON:
			if item is WeaponDataScript:
				_assign_imbue_weapon(src_role, src_idx)
		GemAltarSlotScript.SlotRole.IMBUE_GEM:
			if item is GemDataScript:
				_selected_imbue_gem = item as GemDataScript
				_refresh_altar()


func _on_slot_quick_action(slot: GemAltarSlotScript) -> void:
	# Clicking/double-clicking an altar slot clears it
	if slot.role == GemAltarSlotScript.SlotRole.COMBINE_IN:
		if _combine_filled > 0:
			_combine_filled = maxi(0, _combine_filled - 1)
			if _combine_filled == 0:
				_combine_gem = null
			_refresh_altar()
		return
	if slot.role == GemAltarSlotScript.SlotRole.IMBUE_WEAPON:
		_selected_weapon_entry = {}
		_refresh_altar()
		return
	if slot.role == GemAltarSlotScript.SlotRole.IMBUE_GEM:
		_selected_imbue_gem = null
		_refresh_altar()
		return

	# Double-click / right-click from Bag or Equipped
	var item: ItemDataScript = slot.current_item
	if item == null:
		return
	if _mode == Mode.COMBINE:
		if item is GemDataScript:
			_assign_combine_gem(item as GemDataScript, true)
		else:
			AudioManager.play_sfx(&"altar_error")
			_set_feedback("Combine mode accepts Small/Medium gems", Color(1.0, 0.55, 0.35))
	else:
		if item is WeaponDataScript:
			_assign_imbue_weapon(int(slot.role), slot.slot_index)
		elif item is GemDataScript:
			_selected_imbue_gem = item as GemDataScript
			_refresh_altar()
		else:
			AudioManager.play_sfx(&"altar_error")
			_set_feedback("Drop a Weapon or Gem into the altar", Color(1.0, 0.55, 0.35))


func _assign_combine_gem(gem: GemDataScript, auto_fill_all: bool) -> void:
	if not gem.can_combine():
		AudioManager.play_sfx(&"altar_error")
		_set_feedback("Large gems are already max tier!", Color(1.0, 0.55, 0.35))
		return
	var inv := _get_inventory()
	var owned: int = inv.get_item_count(gem.id) if is_instance_valid(inv) else 0
	if owned <= 0:
		return
	if _combine_gem == null or _combine_gem.id != gem.id:
		_combine_gem = gem
		_combine_filled = mini(3, owned) if auto_fill_all else 1
	else:
		_combine_filled = mini(3, owned) if auto_fill_all else mini(mini(3, owned), _combine_filled + 1)
	_refresh_altar()


func _assign_imbue_weapon(src_role: int, src_idx: int) -> void:
	if src_role == int(GemAltarSlotScript.SlotRole.EQUIPPED_MAIN):
		_selected_weapon_entry = {"source": "equipped", "slot_index": -1}
	elif src_role == int(GemAltarSlotScript.SlotRole.EQUIPPED_OFFHAND):
		_selected_weapon_entry = {"source": "offhand", "slot_index": -1}
	elif src_role == int(GemAltarSlotScript.SlotRole.BAG):
		_selected_weapon_entry = {"source": "inventory", "slot_index": src_idx}
	_refresh_altar()


# --- Actions ---

func _on_combine_pressed() -> void:
	if _combine_gem == null or not _combine_gem.can_combine() or _combine_filled < 3:
		return
	var inv := _get_inventory()
	var prog := _get_progression()
	if not is_instance_valid(inv) or not is_instance_valid(prog):
		return
	var next_gem: GemDataScript = _combine_gem.next_tier_gem as GemDataScript
	var cost: int = _combine_gem.combine_gold_cost
	if inv.get_item_count(_combine_gem.id) < _combine_gem.combine_count:
		AudioManager.play_sfx(&"altar_error")
		_set_feedback("Need 3 matching gems!", Color(1.0, 0.4, 0.4))
		return
	if not prog.spend_gold(cost, false):
		AudioManager.play_sfx(&"altar_error")
		_set_feedback("Not enough gold!", Color(1.0, 0.4, 0.4))
		return

	inv.consume_item(_combine_gem.id, _combine_gem.combine_count)
	var leftover: int = inv.add_item(next_gem, 1)
	if leftover > 0:
		inv.add_item(_combine_gem, _combine_gem.combine_count)
		prog.add_gold(cost)
		AudioManager.play_sfx(&"altar_error")
		_set_feedback("Inventory is full!", Color(1.0, 0.4, 0.4))
		return

	AudioManager.play_sfx(&"gem_combine")
	combine_ring.trigger_flash(next_gem.get_element_color())
	_set_feedback("Forged %s!" % next_gem.display_name, next_gem.get_element_color())
	var remaining: int = inv.get_item_count(_combine_gem.id)
	if remaining < 3:
		_combine_gem = null
		_combine_filled = 0
	else:
		_combine_filled = 3
	_refresh_all()


func _on_imbue_pressed() -> void:
	var sel_w := _resolve_selected_weapon()
	if sel_w == null or _selected_imbue_gem == null:
		return
	if sel_w.has_active_element():
		var prev_elem: String = ElementTypeScript.get_label(sel_w.get_display_element())
		var prev_tier: String = (" " + ["", "I", "II", "III"][sel_w.imbued_gem_tier]) if sel_w.imbued_gem_tier > 0 else " (innate)"
		lbl_warning_text.text = "%s already has %s%s.\nReplace it with %s?\n\nThe previous element will be lost." % [
			sel_w.display_name, prev_elem, prev_tier, _selected_imbue_gem.display_name,
		]
		warning_overlay.visible = true
		UINav.wire_horizontal_list([btn_warn_cancel, btn_warn_confirm], true)
		btn_warn_cancel.grab_focus()
		return
	_execute_imbue()


func _confirm_overwrite_imbue() -> void:
	warning_overlay.visible = false
	_execute_imbue()


func _execute_imbue() -> void:
	var sel_w := _resolve_selected_weapon()
	if sel_w == null or _selected_imbue_gem == null:
		return
	var inv := _get_inventory()
	var eq := _get_equipment()
	var prog := _get_progression()
	if not is_instance_valid(inv) or not is_instance_valid(eq) or not is_instance_valid(prog):
		return

	var cost: int = _selected_imbue_gem.imbue_gold_cost
	if inv.get_item_count(_selected_imbue_gem.id) < 1:
		AudioManager.play_sfx(&"altar_error")
		_set_feedback("Gem not found in bag!", Color(1.0, 0.4, 0.4))
		return
	if not prog.spend_gold(cost, false):
		AudioManager.play_sfx(&"altar_error")
		_set_feedback("Not enough gold!", Color(1.0, 0.4, 0.4))
		return

	var new_weapon: WeaponDataScript = sel_w.duplicate_for_imbue(_selected_imbue_gem) as WeaponDataScript
	var src: String = String(_selected_weapon_entry.get("source", ""))
	if src == "equipped":
		eq.equip(new_weapon)
	elif src == "offhand":
		eq.equip_offhand(new_weapon)
	elif src == "inventory":
		var idx: int = int(_selected_weapon_entry.get("slot_index", -1))
		var slots: Array = inv.get_slots()
		if idx >= 0 and idx < slots.size():
			slots[idx] = {"item": new_weapon, "quantity": 1}
			inv.inventory_changed.emit()

	var used_gem := _selected_imbue_gem
	inv.consume_item(used_gem.id, 1)
	if inv.get_item_count(used_gem.id) <= 0:
		_selected_imbue_gem = null

	AudioManager.play_sfx(&"weapon_imbue")
	imbue_ring.trigger_flash(used_gem.get_element_color())
	_set_feedback("Imbued %s!" % new_weapon.get_formatted_name(), used_gem.get_element_color())
	_refresh_all()


# --- Hover Tooltip ---

func _on_slot_hover_entered(slot: GemAltarSlotScript) -> void:
	_hovered_slot = slot
	var item: ItemDataScript = slot.current_item
	if item == null:
		hover_card.visible = false
		return
	hover_title.text = item.get_formatted_name() if item is WeaponDataScript else item.display_name
	var title_col: Color = item.get_display_color()
	if item is GemDataScript:
		title_col = (item as GemDataScript).get_element_color()
	elif item is WeaponDataScript and (item as WeaponDataScript).has_active_element():
		title_col = ElementTypeScript.get_color((item as WeaponDataScript).get_display_element())
	hover_title.add_theme_color_override("font_color", title_col)

	if item is GemDataScript:
		var g: GemDataScript = item as GemDataScript
		var proc_str: String = ""
		if g.status_proc != null:
			proc_str = " | %d%% %s" % [int(roundf(g.status_proc.chance * 100.0)), StatusProcDataScript.get_label(g.status_proc.status_type)]
		hover_meta.text = "%s Gem • +%d DMG%s" % [g.get_tier_label(), g.bonus_elemental_damage, proc_str]
	elif item is WeaponDataScript:
		var w: WeaponDataScript = item as WeaponDataScript
		var elem_str: String = ElementTypeScript.get_label(w.get_display_element()) if w.has_active_element() else "Physical"
		hover_meta.text = "Weapon • %s%s" % [elem_str, (" +%d" % w.elemental_bonus_damage if w.elemental_bonus_damage > 0 else "")]
	else:
		hover_meta.text = item.get_category_name()
	hover_desc.text = item.description
	if slot.role in [GemAltarSlotScript.SlotRole.COMBINE_IN, GemAltarSlotScript.SlotRole.IMBUE_WEAPON, GemAltarSlotScript.SlotRole.IMBUE_GEM]:
		hover_hint.text = "Right-click / Double-click to remove"
	else:
		hover_hint.text = "Drag or Double-click to place in altar"
	hover_card.visible = true
	_position_hover_card()


func _on_slot_hover_exited(slot: GemAltarSlotScript) -> void:
	if _hovered_slot == slot:
		_hovered_slot = null
		hover_card.visible = false


func _position_hover_card() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var mpos := get_viewport().get_mouse_position()
	var card_size := hover_card.size
	var x: float = mpos.x + 10.0
	var y: float = mpos.y + 10.0
	if x + card_size.x > vp_size.x - 4.0:
		x = mpos.x - card_size.x - 10.0
	if y + card_size.y > vp_size.y - 4.0:
		y = vp_size.y - card_size.y - 4.0
	hover_card.position = Vector2(maxf(4.0, x), maxf(4.0, y))
