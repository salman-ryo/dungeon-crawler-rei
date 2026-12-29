extends Control
class_name StashUI

const UINav = preload("res://ui/common/ui_nav.gd")
## Modern side-by-side Town Stash Chest UI (Player Bag <-> Safe Chest).
## Supports one-click transfer (right-click / double-click / Shift+click),
## drag-and-drop, smart stacking, Quick Stack, Deposit All, sorting, and filters.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UiIconsScript = preload("res://ui/common/ui_icons.gd")
const StashSlotScript = preload("res://ui/modals/stash_slot.gd")
const QuantityPickerUIScript = preload("res://ui/modals/quantity_picker_ui.gd")
const ItemDataScript = preload("res://items/item_data.gd")
const PlayerScript = preload("res://entities/player/player.gd")

signal visibility_toggled(is_open: bool)
signal closed

@onready var main_panel: PanelContainer = $MainPanel
@onready var close_button: Button = $MainPanel/Margin/RootVBox/Header/CloseButton
@onready var toast_label: Label = $MainPanel/Margin/RootVBox/Footer/ToastLabel

@onready var bag_count_label: Label = $MainPanel/Margin/RootVBox/Body/BagColumn/BagHeader/BagCountLabel
@onready var bag_weight_label: Label = $MainPanel/Margin/RootVBox/Body/BagColumn/BagHeader/BagWeightLabel
@onready var bag_grid: GridContainer = $MainPanel/Margin/RootVBox/Body/BagColumn/BagScroll/BagGrid
@onready var gold_label: Label = $MainPanel/Margin/RootVBox/Body/BagColumn/BagFooter/GoldLabel

@onready var quick_stack_button: Button = $MainPanel/Margin/RootVBox/Body/CenterActions/QuickStackButton
@onready var deposit_all_button: Button = $MainPanel/Margin/RootVBox/Body/CenterActions/DepositAllButton
@onready var sort_chest_button: Button = $MainPanel/Margin/RootVBox/Body/CenterActions/SortChestButton

@onready var chest_count_label: Label = $MainPanel/Margin/RootVBox/Body/ChestColumn/ChestHeader/ChestCountLabel
@onready var filter_bar: HBoxContainer = $MainPanel/Margin/RootVBox/Body/ChestColumn/FilterBar
@onready var chest_grid: GridContainer = $MainPanel/Margin/RootVBox/Body/ChestColumn/ChestScroll/ChestGrid

@onready var hover_card: PanelContainer = $HoverCard
@onready var hover_title: Label = $HoverCard/Margin/VBox/TitleLabel
@onready var hover_meta: Label = $HoverCard/Margin/VBox/MetaRow/MetaLabel
@onready var hover_price_icon: TextureRect = $HoverCard/Margin/VBox/MetaRow/PriceIcon
@onready var hover_price_value: Label = $HoverCard/Margin/VBox/MetaRow/PriceValue
@onready var hover_desc: Label = $HoverCard/Margin/VBox/DescLabel
@onready var hover_hint: Label = $HoverCard/Margin/VBox/HintLabel

var _player: PlayerScript = null
var _bag_slots: Array[Button] = []
var _chest_slots: Array[Button] = []
var _active_filter: StringName = &"all"
var _filter_buttons: Dictionary = {}
var _active_page: int = 0
var _page_buttons: Array[Button] = []
var _toast_timer: float = 0.0
var _hovered_slot: Button = null
var _quantity_picker: QuantityPickerUIScript = null


func _ready() -> void:
	add_to_group("stash_ui")
	visible = false
	theme = MenuThemeScript.get_theme()
	_apply_styles()

	close_button.pressed.connect(close)
	quick_stack_button.pressed.connect(_on_quick_stack_pressed)
	deposit_all_button.pressed.connect(_on_deposit_all_pressed)
	sort_chest_button.pressed.connect(_on_sort_chest_pressed)

	_build_filter_buttons()
	_build_slot_grids()

	if is_instance_valid(StashManager):
		StashManager.stash_changed.connect(_refresh_all)
		StashManager.capacity_changed.connect(func(_u: int, _m: int) -> void: _refresh_all())

	hover_card.visible = false
	hover_price_icon.texture = UiIconsScript.get_icon(&"gold")
	toast_label.text = "R-Click: Move All  •  Shift+Click / Drag Stack: Split Amount"
	_quantity_picker = QuantityPickerUIScript.new()
	add_child(_quantity_picker)


func bind_player(player_node: PlayerScript) -> void:
	if is_instance_valid(_player) and is_instance_valid(_player.inventory):
		if _player.inventory.inventory_changed.is_connected(_refresh_all):
			_player.inventory.inventory_changed.disconnect(_refresh_all)
	if is_instance_valid(_player) and is_instance_valid(_player.progression):
		if _player.progression.gold_changed.is_connected(_on_gold_changed):
			_player.progression.gold_changed.disconnect(_on_gold_changed)

	_player = player_node
	if is_instance_valid(_player):
		if is_instance_valid(_player.inventory):
			_player.inventory.inventory_changed.connect(_refresh_all)
		if is_instance_valid(_player.progression):
			_player.progression.gold_changed.connect(_on_gold_changed)
	_refresh_all()


func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	visible = true
	hover_card.visible = false
	_hovered_slot = null
	_refresh_all()
	visibility_toggled.emit(true)


func close() -> void:
	if not visible:
		return
	visible = false
	hover_card.visible = false
	_hovered_slot = null
	visibility_toggled.emit(false)
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.text = "R-Click: Move All  •  Shift+Click / Drag Stack: Split Amount"
	if hover_card.visible:
		_position_hover_card()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if is_instance_valid(_quantity_picker) and _quantity_picker.visible:
		return
	if UINav.is_cancel(event):
		close()
		get_viewport().set_input_as_handled()
		return
	if UINav.is_tab_prev(event):
		var max_p: int = StashManager.MAX_PAGES if is_instance_valid(StashManager) else 4
		_set_page((_active_page - 1 + max_p) % max_p)
		get_viewport().set_input_as_handled()
		return
	if UINav.is_tab_next(event):
		var max_p: int = StashManager.MAX_PAGES if is_instance_valid(StashManager) else 4
		_set_page((_active_page + 1) % max_p)
		get_viewport().set_input_as_handled()
		return
	if UINav.is_secondary(event) or UINav.is_confirm(event):
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and focused is StashSlotScript:
			_on_slot_quick_transfer(focused as Button)
			get_viewport().set_input_as_handled()
			return


func _apply_styles() -> void:
	main_panel.add_theme_stylebox_override("panel", MenuThemeScript.make_panel_style(
		MenuThemeScript.COLOR_PANEL_BG,
		MenuThemeScript.COLOR_PANEL_BORDER,
		1, 3
	))
	hover_card.add_theme_stylebox_override("panel", MenuThemeScript.make_panel_style(
		Color(0.06, 0.07, 0.11, 0.98),
		MenuThemeScript.COLOR_ACCENT_GOLD_DIM,
		1, 2
	))


func _build_filter_buttons() -> void:
	var defs := [
		{"id": &"all", "label": "All"},
		{"id": &"gear", "label": "Gear"},
		{"id": &"consumable", "label": "Use"},
		{"id": &"mats", "label": "Mats"},
		{"id": &"key", "label": "Key"},
	]
	for d in defs:
		var fid: StringName = d["id"]
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_ALL
		btn.text = String(d["label"])
		btn.add_theme_font_size_override("font_size", 16)
		btn.custom_minimum_size = Vector2(26, 14)
		btn.pressed.connect(_set_filter.bind(fid))
		filter_bar.add_child(btn)
		_filter_buttons[fid] = btn
	_build_page_buttons()
	_refresh_filter_styles()


func _build_page_buttons() -> void:
	_page_buttons.clear()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_bar.add_child(spacer)
	var max_pages: int = StashManager.MAX_PAGES if is_instance_valid(StashManager) else 4
	for p in range(max_pages):
		var pbtn := Button.new()
		pbtn.text = "P%d" % (p + 1)
		pbtn.focus_mode = Control.FOCUS_ALL
		pbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pbtn.add_theme_font_size_override("font_size", 16)
		pbtn.custom_minimum_size = Vector2(20, 14)
		pbtn.pressed.connect(_set_page.bind(p))
		filter_bar.add_child(pbtn)
		_page_buttons.append(pbtn)


func _set_page(page_idx: int) -> void:
	_active_page = clampi(page_idx, 0, (StashManager.MAX_PAGES - 1) if is_instance_valid(StashManager) else 3)
	_build_slot_grids()
	_refresh_filter_styles()
	_refresh_all()


func _set_filter(fid: StringName) -> void:
	_active_filter = fid
	_refresh_filter_styles()
	_refresh_all()


func _refresh_filter_styles() -> void:
	for fid in _filter_buttons.keys():
		var btn: Button = _filter_buttons[fid] as Button
		if not is_instance_valid(btn):
			continue
		var active: bool = (fid == _active_filter)
		btn.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD if active else MenuThemeScript.COLOR_TEXT_SECONDARY)
		btn.add_theme_stylebox_override("normal", MenuThemeScript.make_button_style(
			Color(0.18, 0.21, 0.31, 1.0) if active else Color(0.1, 0.11, 0.16, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD if active else Color(0.28, 0.31, 0.42, 1.0),
			4, 1, 1
		))
	for p in range(_page_buttons.size()):
		var pbtn: Button = _page_buttons[p]
		if not is_instance_valid(pbtn):
			continue
		var p_active: bool = (p == _active_page)
		var p_unlocked: bool = is_instance_valid(StashManager) and StashManager.is_page_unlocked(p)
		pbtn.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD if p_active else (MenuThemeScript.COLOR_TEXT_SECONDARY if p_unlocked else Color(0.45, 0.45, 0.52, 1.0)))
		pbtn.add_theme_stylebox_override("normal", MenuThemeScript.make_button_style(
			Color(0.20, 0.22, 0.34, 1.0) if p_active else Color(0.08, 0.09, 0.13, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD if p_active else Color(0.26, 0.29, 0.40, 1.0),
			4, 1, 1
		))


func _build_slot_grids() -> void:
	for c in bag_grid.get_children():
		c.queue_free()
	for c in chest_grid.get_children():
		c.queue_free()
	_bag_slots.clear()
	_chest_slots.clear()

	for i in range(16):
		var slot := StashSlotScript.new()
		slot.setup_slot(self, StashSlotScript.ContainerKind.BAG, i)
		bag_grid.add_child(slot)
		_bag_slots.append(slot)

	var per_page: int = StashManager.SLOTS_PER_PAGE if is_instance_valid(StashManager) else 48
	var start_idx: int = _active_page * per_page
	for i in range(per_page):
		var slot := StashSlotScript.new()
		slot.setup_slot(self, StashSlotScript.ContainerKind.CHEST, start_idx + i)
		chest_grid.add_child(slot)
		_chest_slots.append(slot)

	_wire_stash_focus()


func _wire_stash_focus() -> void:
	var bag_cols: int = maxi(1, bag_grid.columns)
	var chest_cols: int = maxi(1, chest_grid.columns)
	UINav.wire_grid(_bag_slots, bag_cols, false, false)
	UINav.wire_grid(_chest_slots, chest_cols, false, false)

	var top_bar_btns: Array[Control] = []
	for fid in [&"all", &"gear", &"consumable", &"mats", &"key"]:
		if _filter_buttons.has(fid):
			top_bar_btns.append(_filter_buttons[fid] as Control)
	for pbtn in _page_buttons:
		top_bar_btns.append(pbtn)
	UINav.wire_horizontal_list(top_bar_btns, true)

	if not _bag_slots.is_empty() and not _chest_slots.is_empty():
		var bag_rows := ceili(float(_bag_slots.size()) / float(bag_cols))
		var chest_rows := ceili(float(_chest_slots.size()) / float(chest_cols))
		for r in range(bag_rows):
			var right_idx := mini((r + 1) * bag_cols - 1, _bag_slots.size() - 1)
			var target_chest_row := mini(r, chest_rows - 1)
			_bag_slots[right_idx].focus_neighbor_right = _chest_slots[target_chest_row * chest_cols].get_path()
		for r in range(chest_rows):
			var left_idx := r * chest_cols
			var target_bag_row := mini(r, bag_rows - 1)
			var target_bag_idx := mini((target_bag_row + 1) * bag_cols - 1, _bag_slots.size() - 1)
			_chest_slots[left_idx].focus_neighbor_left = _bag_slots[target_bag_idx].get_path()

	if not top_bar_btns.is_empty() and not _chest_slots.is_empty():
		for i in range(mini(chest_cols, _chest_slots.size())):
			_chest_slots[i].focus_neighbor_top = top_bar_btns[mini(i, top_bar_btns.size() - 1)].get_path()
		for tb in top_bar_btns:
			tb.focus_neighbor_bottom = _chest_slots[0].get_path()

	if visible:
		UINav.focus_first(_bag_slots)


func _refresh_all() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_player.inventory):
		return
	if not is_instance_valid(StashManager):
		return

	var inv := _player.inventory
	var bag_used: int = 0
	for i in range(_bag_slots.size()):
		var data: Dictionary = inv.get_slot(i)
		var item: ItemDataScript = data.get("item", null) as ItemDataScript
		var qty: int = int(data.get("quantity", 0))
		if item != null:
			bag_used += 1
		var rarity_color: Color = _get_rarity_color(item)
		_bag_slots[i].call("set_slot_content", item, qty, rarity_color, false)

	bag_count_label.text = "%d/%d" % [bag_used, inv.max_slots]
	var cur_wt: float = inv.get_total_weight()
	var max_wt: float = inv.get_max_weight()
	bag_weight_label.text = "%.1f/%.0fkg" % [cur_wt, max_wt]
	if cur_wt > max_wt:
		bag_weight_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36, 1.0))
	elif cur_wt >= max_wt * 0.86:
		bag_weight_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34, 1.0))
	else:
		bag_weight_label.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_SECONDARY)

	if is_instance_valid(_player.progression):
		_on_gold_changed(_player.progression.gold)

	var page_used: int = StashManager.get_page_used_count(_active_page)
	var page_unlocked: int = StashManager.get_page_unlocked_count(_active_page)
	chest_count_label.text = "P%d: %d/%d (%d total)" % [_active_page + 1, page_used, page_unlocked, StashManager.unlocked_slots]

	var start_idx: int = _active_page * StashManager.SLOTS_PER_PAGE
	for i in range(_chest_slots.size()):
		var slot := _chest_slots[i]
		var global_idx: int = start_idx + i
		if not StashManager.is_slot_unlocked(global_idx):
			slot.call("set_locked_state", true)
			continue
		var data: Dictionary = StashManager.get_slot(global_idx)
		var item: ItemDataScript = data.get("item", null) as ItemDataScript
		var qty: int = int(data.get("quantity", 0))
		var dimmed: bool = (item != null and not StashManager.matches_filter(item, _active_filter))
		slot.call("set_slot_content", item, qty, _get_rarity_color(item), dimmed)

	if is_instance_valid(_hovered_slot) and _hovered_slot.get("current_item") == null:
		hover_card.visible = false
		_hovered_slot = null


func _on_gold_changed(amount: int) -> void:
	if is_instance_valid(gold_label):
		gold_label.text = "Gold: %d (carried, not stored)" % amount


func _on_slot_quick_transfer(slot: Button) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_player.inventory) or not is_instance_valid(StashManager):
		return
	hover_card.visible = false
	_hovered_slot = null
	var kind: int = int(slot.get("container_kind"))
	var idx: int = int(slot.get("slot_index"))
	var item: ItemDataScript = slot.get("current_item") as ItemDataScript
	var qty: int = int(slot.get("current_qty"))
	var want_split: bool = Input.is_key_pressed(KEY_SHIFT) and qty > 1 and item != null

	if kind == StashSlotScript.ContainerKind.BAG:
		if want_split:
			_quantity_picker.open_for_item("Store in Chest", item, qty, "Store", func(chosen: int) -> void:
				var moved: int = StashManager.transfer_from_bag(_player.inventory, idx, -1, chosen)
				_show_toast("Stored %d item(s) in chest" % moved if moved > 0 else "Chest is full!")
			)
			return
		var moved: int = StashManager.transfer_from_bag(_player.inventory, idx)
		_show_toast("Stored %d item(s) in chest" % moved if moved > 0 else "Chest is full!")
	else:
		if want_split:
			_quantity_picker.open_for_item("Move to Bag", item, qty, "Take", func(chosen: int) -> void:
				var moved: int = StashManager.transfer_to_bag(_player.inventory, idx, -1, chosen)
				_show_toast("Took %d item(s) from chest" % moved if moved > 0 else "Bag is full!")
			)
			return
		var moved: int = StashManager.transfer_to_bag(_player.inventory, idx)
		_show_toast("Took %d item(s) from chest" % moved if moved > 0 else "Bag is full!")


func _handle_slot_drop(drag_data: Dictionary, target_slot: Button) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_player.inventory) or not is_instance_valid(StashManager):
		return
	var src_kind: int = int(drag_data.get("source_kind", -1))
	var src_idx: int = int(drag_data.get("slot_index", -1))
	var dst_kind: int = int(target_slot.get("container_kind"))
	var dst_idx: int = int(target_slot.get("slot_index"))

	if src_kind == StashSlotScript.ContainerKind.BAG and dst_kind == StashSlotScript.ContainerKind.BAG:
		_player.inventory.swap_slots(src_idx, dst_idx)
	elif src_kind == StashSlotScript.ContainerKind.CHEST and dst_kind == StashSlotScript.ContainerKind.CHEST:
		StashManager.swap_slots(src_idx, dst_idx)
	elif src_kind == StashSlotScript.ContainerKind.BAG and dst_kind == StashSlotScript.ContainerKind.CHEST:
		var src_slot := _player.inventory.get_slot(src_idx)
		var item := src_slot.get("item", null) as ItemDataScript
		var qty := int(src_slot.get("quantity", 0))
		var dst_item := target_slot.get("current_item") as ItemDataScript
		var can_split: bool = qty > 1 and item != null and (dst_item == null or (dst_item.id == item.id and item.max_stack > 1))
		if can_split:
			_quantity_picker.open_for_item("Store in Chest", item, qty, "Store", func(chosen: int) -> void:
				var moved: int = StashManager.transfer_from_bag(_player.inventory, src_idx, dst_idx, chosen)
				_show_toast("Stored %d item(s) in chest" % moved if moved > 0 else "Chest is full!")
			)
		else:
			StashManager.transfer_from_bag(_player.inventory, src_idx, dst_idx)
	elif src_kind == StashSlotScript.ContainerKind.CHEST and dst_kind == StashSlotScript.ContainerKind.BAG:
		var src_slot := StashManager.get_slot(src_idx)
		var item := src_slot.get("item", null) as ItemDataScript
		var qty := int(src_slot.get("quantity", 0))
		var dst_item := target_slot.get("current_item") as ItemDataScript
		var can_split: bool = qty > 1 and item != null and (dst_item == null or (dst_item.id == item.id and item.max_stack > 1))
		if can_split:
			_quantity_picker.open_for_item("Move to Bag", item, qty, "Take", func(chosen: int) -> void:
				var moved: int = StashManager.transfer_to_bag(_player.inventory, src_idx, dst_idx, chosen)
				_show_toast("Took %d item(s) from chest" % moved if moved > 0 else "Bag is full!")
			)
		else:
			StashManager.transfer_to_bag(_player.inventory, src_idx, dst_idx)


func _on_quick_stack_pressed() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_player.inventory) or not is_instance_valid(StashManager):
		return
	var moved: int = StashManager.quick_stack_from(_player.inventory)
	if moved > 0:
		_show_toast("Quick stacked %d item(s)" % moved)
	else:
		_show_toast("No matching items to stack")


func _on_deposit_all_pressed() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_player.inventory) or not is_instance_valid(StashManager):
		return
	var moved: int = StashManager.deposit_all_from(_player.inventory)
	if moved > 0:
		_show_toast("Deposited %d item(s)" % moved)
	else:
		_show_toast("Nothing to deposit (or chest full)")


func _on_sort_chest_pressed() -> void:
	if is_instance_valid(StashManager):
		StashManager.sort_items()
		_show_toast("Chest sorted")


func _show_toast(msg: String) -> void:
	toast_label.text = msg
	_toast_timer = 2.0


func _on_slot_hover_entered(slot: Button) -> void:
	_hovered_slot = slot
	if bool(slot.get("is_locked")):
		hover_title.text = "Locked Slot"
		hover_title.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD_DIM)
		hover_meta.text = "Upgrade Available Later"
		hover_price_icon.visible = false
		hover_price_value.visible = false
		hover_desc.text = "Spend gold in Oakhaven Village to unlock additional stash space in a future update."
		hover_hint.text = ""
		hover_card.visible = true
		_position_hover_card()
		return

	var item: ItemDataScript = slot.get("current_item") as ItemDataScript
	if item == null:
		hover_card.visible = false
		return
	var rarity_col: Color = _get_rarity_color(item)
	hover_title.text = item.display_name
	hover_title.add_theme_color_override("font_color", rarity_col)
	var kind_str: String = "Bag" if int(slot.get("container_kind")) == StashSlotScript.ContainerKind.BAG else "Chest"
	if item.can_sell():
		hover_meta.text = "%s • %s | Wt %.1fkg | Sell" % [item.get_display_tag(), item.get_category_name(), item.get_unit_weight()]
		hover_price_icon.visible = true
		hover_price_value.visible = true
		hover_price_value.text = "%d" % item.get_sell_price()
	else:
		hover_meta.text = "%s • %s | Wt %.1fkg | Protected" % [item.get_display_tag(), item.get_category_name(), item.get_unit_weight()]
		hover_price_icon.visible = false
		hover_price_value.visible = false
	var lines: Array[String] = []
	if not item.description.is_empty():
		lines.append(item.description)
	var rarity_cfg := preload("res://items/rarity_config.gd")
	for mod in item.stat_modifiers:
		var txt: String = rarity_cfg.format_modifier(mod)
		if not txt.is_empty():
			lines.append(txt)
	if not item.get_granted_skill_ids().is_empty():
		for sid in item.get_granted_skill_ids():
			lines.append("Skill: %s" % String(sid).replace("_", " ").capitalize())
	if item.get_effective_category() == ItemDataScript.ItemCategory.EQUIPMENT:
		if item.is_set_item():
			lines.append("Set Item: %s (Fixed Bonuses)" % String(item.set_id).replace("_", " ").capitalize())
		else:
			lines.append("Compose Slots: %d / %d" % [item.compose_slots_used, item.get_max_compose_slots()])
	if not item.bonus_affixes.is_empty():
		lines.append("Bonus Affixes:")
		for affix in item.bonus_affixes:
			if affix != null:
				lines.append(" • " + affix.get_display_text())
	hover_desc.text = "\n".join(lines) if not lines.is_empty() else "An adventurer's item."
	hover_hint.text = "Right-click: %s" % ("Store in Chest" if kind_str == "Bag" else "Move to Bag")
	hover_card.visible = true
	_position_hover_card()


func _on_slot_hover_exited(slot: Button) -> void:
	if _hovered_slot == slot:
		_hovered_slot = null
		hover_card.visible = false


func _position_hover_card() -> void:
	hover_card.reset_size()
	var vp: Vector2 = get_viewport_rect().size
	var mp: Vector2 = get_viewport().get_mouse_position()
	var card_size: Vector2 = hover_card.size
	var pos := mp + Vector2(12, 12)
	if pos.x + card_size.x > vp.x - 4:
		pos.x = mp.x - card_size.x - 10
	if pos.y + card_size.y > vp.y - 4:
		pos.y = mp.y - card_size.y - 10
	pos.x = clampf(pos.x, 4, vp.x - card_size.x - 4)
	pos.y = clampf(pos.y, 4, vp.y - card_size.y - 4)
	hover_card.position = pos


func _get_rarity_color(item: ItemDataScript) -> Color:
	if item == null:
		return MenuThemeScript.COLOR_TEXT_SECONDARY
	return item.get_display_color()
