extends Control
class_name InventoryTab
## Clean ARPG Paperdoll + 16-slot Bag tab for PlayerMenuUI.
## Features floating hover tooltip cards, [E] / double-click / right-click quick equip,
## drag-and-drop equipping & swapping, and pulsing glow on matching equipment slots when holding/dragging.

const PlayerScript = preload("res://entities/player/player.gd")
const WeaponData = preload("res://items/weapon_data.gd")
const FishData = preload("res://items/fish_data.gd")
const BaitData = preload("res://items/bait_data.gd")
const RarityConfig = preload("res://items/rarity_config.gd")
const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const InventorySlotScript = preload("res://ui/tabs/inventory_slot.gd")
const UiIconsScript = preload("res://ui/common/ui_icons.gd")
const ScrollCueScript = preload("res://ui/common/scroll_cue.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const QuantityPickerUIScript = preload("res://ui/modals/quantity_picker_ui.gd")
const ItemDropScene = preload("res://items/item_drop.tscn")

@onready var weapon_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/WeaponSlot
@onready var armor_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/ArmorSlot
@onready var accessory_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/AccessorySlot

@onready var helmet_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/HelmetSlot
@onready var gloves_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/GlovesSlot
@onready var shield_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/ShieldSlot
@onready var necklace_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/NecklaceSlot
@onready var boots_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/BootsSlot
@onready var belt_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/BeltSlot

@onready var atk_icon: TextureRect = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/AtkGroup/AtkIcon
@onready var atk_value: Label = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/AtkGroup/AtkValue
@onready var def_icon: TextureRect = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/DefGroup/DefIcon
@onready var def_value: Label = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/DefGroup/DefValue
@onready var spd_icon: TextureRect = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/SpdGroup/SpdIcon
@onready var spd_value: Label = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/SpdGroup/SpdValue
@onready var crit_icon: TextureRect = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/CritGroup/CritIcon
@onready var crit_value: Label = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/CritGroup/CritValue

@onready var resource_row: HBoxContainer = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow
@onready var bag_count_label: Label = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/BagCountLabel
@onready var bag_scroll: ScrollContainer = $Body/RightCol/BagPanel/BagMargin/BagScroll
@onready var bag_grid: GridContainer = $Body/RightCol/BagPanel/BagMargin/BagScroll/BagGrid

@onready var gold_icon: TextureRect = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/GoldGroup/GoldIcon
@onready var gold_value: Label = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/GoldGroup/GoldValue
@onready var weight_group: HBoxContainer = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/WeightGroup
@onready var weight_icon: TextureRect = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/WeightGroup/WeightIcon
@onready var weight_value: Label = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/WeightGroup/WeightValue

@onready var hover_card: PanelContainer = $HoverCard
@onready var hover_title: Label = $HoverCard/HoverMargin/HoverVBox/HoverTitle
@onready var hover_slot: Label = $HoverCard/HoverMargin/HoverVBox/HoverSlot
@onready var hover_desc: Label = $HoverCard/HoverMargin/HoverVBox/HoverDesc
@onready var hover_meta_row: HBoxContainer = $HoverCard/HoverMargin/HoverVBox/HoverMetaRow
@onready var hover_meta: Label = $HoverCard/HoverMargin/HoverVBox/HoverMetaRow/HoverMeta
@onready var hover_price_icon: TextureRect = $HoverCard/HoverMargin/HoverVBox/HoverMetaRow/HoverPriceIcon
@onready var hover_price_value: Label = $HoverCard/HoverMargin/HoverVBox/HoverMetaRow/HoverPriceValue
@onready var hover_hint: Label = $HoverCard/HoverMargin/HoverVBox/HoverHint

var _player: PlayerScript = null
var _inventory: PlayerInventory = null
var _equipment: PlayerEquipment = null
var _stats: StatsComponent = null
var _progression: PlayerProgression = null

var _bag_slots: Array[Button] = []
var _quick_potion_slots: Array[Button] = []
var _equip_slot_map: Dictionary = {}
var _selected_bag_index: int = -1
var _selected_equip_slot: int = ItemData.EquipSlot.NONE
var _hovered_slot: Button = null
var _is_dragging: bool = false
var _active_filter: StringName = &"all"
var _filter_buttons: Dictionary = {}
var _use_button: Button = null
var _drop_button: Button = null
var _quantity_picker: QuantityPickerUIScript = null


func _ready() -> void:
	hover_card.visible = false

	atk_icon.texture = UiIconsScript.get_icon(&"atk")
	def_icon.texture = UiIconsScript.get_icon(&"def")
	spd_icon.texture = UiIconsScript.get_icon(&"spd")
	crit_icon.texture = UiIconsScript.get_icon(&"crit")
	gold_icon.texture = UiIconsScript.get_icon(&"gold")
	hover_price_icon.texture = UiIconsScript.get_icon(&"gold")
	weight_icon.texture = UiIconsScript.get_icon(&"weight")
	ScrollCueScript.attach_inline(resource_row, bag_scroll)

	_setup_equip_slot(weapon_slot_btn, ItemData.EquipSlot.WEAPON, "WPN", false)
	_setup_equip_slot(armor_slot_btn, ItemData.EquipSlot.ARMOR, "ARM", false)
	_setup_equip_slot(accessory_slot_btn, ItemData.EquipSlot.ACCESSORY, "ACC", false)
	_setup_equip_slot(shield_slot_btn, ItemData.EquipSlot.SHIELD, "SHD", false)

	_setup_placeholder_slot(helmet_slot_btn, "HLM", "Helmet", "Headgear slot (coming soon) for helmets and hoods.")
	_setup_placeholder_slot(gloves_slot_btn, "GLV", "Gloves", "Handgear slot (coming soon) for gauntlets and gloves.")
	_setup_placeholder_slot(necklace_slot_btn, "NCK", "Necklace", "Neck accessory slot (coming soon) for amulets and charms.")
	_setup_placeholder_slot(boots_slot_btn, "BTS", "Boots", "Footwear slot (coming soon) for boots and greaves.")
	_setup_placeholder_slot(belt_slot_btn, "BLT", "Belt", "Waist slot (coming soon) for belts and sashes.")

	_build_filter_bar()
	_build_quick_potion_bar()
	_build_bag_grid()
	_build_bag_action_bar()
	_ensure_quantity_picker()


func on_tab_selected() -> void:
	call_deferred("focus_first")


func focus_first() -> void:
	UINav.focus_first(_bag_slots)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if is_instance_valid(_quantity_picker) and _quantity_picker.visible:
		return
	if UINav.is_secondary(event):
		if _trigger_selected_equip_action():
			get_viewport().set_input_as_handled()
			return
	if UINav.is_drop(event):
		if _selected_bag_index >= 0:
			_request_drop_bag_slot(_selected_bag_index)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"quick_potion_1"):
		if _try_assign_hovered_or_selected_quick_potion(0):
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"quick_potion_2"):
		if _try_assign_hovered_or_selected_quick_potion(1):
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_visible_in_tree():
			var flags_node := get_node_or_null("/root/StoryFlags")
			if is_instance_valid(flags_node) and bool(flags_node.has_flag(&"received_starter_gear")):
				flags_node.set_flag(&"bag_tutorial_opened", true)
			if is_instance_valid(PromptManager):
				PromptManager.hide_control_hint(&"bag_tutorial")
			call_deferred("_sync_equip_tutorial_highlight")
		else:
			_hide_hover_card()
			_clear_all_glows()
			if is_instance_valid(PromptManager):
				PromptManager.clear_ui_highlight(&"equip_tutorial")


func _setup_equip_slot(btn: Button, slot_enum: int, tag: String, is_placeholder: bool) -> void:
	btn.call("setup_slot", self, true, slot_enum, tag, is_placeholder)
	btn.pressed.connect(_on_equip_slot_pressed.bind(slot_enum))
	_equip_slot_map[slot_enum] = btn


func _setup_placeholder_slot(btn: Button, tag: String, title: String, desc: String) -> void:
	btn.call("setup_slot", self, true, ItemData.EquipSlot.NONE, tag, true)
	btn.set("placeholder_name", title)
	btn.set("placeholder_desc", desc)


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_inventory = _player.inventory
	_equipment = _player.equipment
	_stats = _player.stats
	_progression = _player.progression

	if is_instance_valid(_inventory) and not _inventory.inventory_changed.is_connected(_on_data_changed):
		_inventory.inventory_changed.connect(_on_data_changed)
	if is_instance_valid(_equipment) and not _equipment.equipment_changed.is_connected(_on_equipment_changed):
		_equipment.equipment_changed.connect(_on_equipment_changed)
	if is_instance_valid(_stats) and not _stats.stats_changed.is_connected(_on_data_changed):
		_stats.stats_changed.connect(_on_data_changed)
	if is_instance_valid(_inventory) and not _inventory.bait_changed.is_connected(_on_bait_changed):
		_inventory.bait_changed.connect(_on_bait_changed)
	if is_instance_valid(_inventory) and not _inventory.quick_potions_changed.is_connected(_on_data_changed):
		_inventory.quick_potions_changed.connect(_on_data_changed)
	if is_instance_valid(_progression) and not _progression.gold_changed.is_connected(_on_gold_changed):
		_progression.gold_changed.connect(_on_gold_changed)

	refresh()


func refresh() -> void:
	if not is_instance_valid(_player):
		return
	_refresh_equipment_slots()
	_refresh_quick_potion_slots()
	_refresh_equip_summary()
	_refresh_bag_grid()
	_refresh_bag_action_bar()
	if is_instance_valid(_hovered_slot) and not _is_dragging:
		_show_hover_card_for_slot(_hovered_slot)
	if is_visible_in_tree():
		call_deferred("_sync_equip_tutorial_highlight")


func _build_filter_bar() -> void:
	var right_col := get_node_or_null("Body/RightCol") as VBoxContainer
	var bag_panel := get_node_or_null("Body/RightCol/BagPanel")
	if right_col == null or bag_panel == null:
		return
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 3)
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
		btn.add_theme_font_size_override("font_size", 22)
		btn.custom_minimum_size = Vector2(48, 34)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_set_filter.bind(fid))
		bar.add_child(btn)
		_filter_buttons[fid] = btn
	right_col.add_child(bar)
	right_col.move_child(bar, bag_panel.get_index())
	_refresh_filter_styles()


func _set_filter(fid: StringName) -> void:
	_active_filter = fid
	_refresh_filter_styles()
	_refresh_bag_grid()
	if is_visible_in_tree():
		call_deferred("_sync_equip_tutorial_highlight")


func _refresh_filter_styles() -> void:
	var menu_theme := preload("res://ui/common/player_menu_theme.gd")
	for fid in _filter_buttons.keys():
		var btn: Button = _filter_buttons[fid] as Button
		if not is_instance_valid(btn):
			continue
		var active: bool = (fid == _active_filter)
		btn.add_theme_color_override("font_color", menu_theme.COLOR_ACCENT_GOLD if active else menu_theme.COLOR_TEXT_SECONDARY)
		btn.add_theme_stylebox_override("normal", menu_theme.make_button_style(
			Color(0.18, 0.21, 0.31, 1.0) if active else Color(0.10, 0.11, 0.16, 1.0),
			menu_theme.COLOR_ACCENT_GOLD if active else Color(0.28, 0.31, 0.42, 1.0),
			3, 1, 1
		))


func _build_bag_grid() -> void:
	for child in bag_grid.get_children():
		child.queue_free()
	_bag_slots.clear()

	var slot_count: int = _inventory.max_slots if is_instance_valid(_inventory) else 16
	for i in range(slot_count):
		var btn: Button = InventorySlotScript.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 108)
		btn.call("setup_slot", self, false, i, "", false)
		btn.pressed.connect(_on_bag_slot_pressed.bind(i))
		btn.focus_entered.connect(_on_bag_slot_focused.bind(i))
		bag_grid.add_child(btn)
		_bag_slots.append(btn)

	_wire_inventory_focus()


func _on_bag_slot_focused(index: int) -> void:
	_selected_bag_index = index
	_selected_equip_slot = ItemData.EquipSlot.NONE
	_refresh_bag_action_bar()


func _wire_inventory_focus() -> void:
	var cols: int = maxi(1, bag_grid.columns)
	UINav.wire_grid(_bag_slots, cols, false, false)
	UINav.connect_scroll_on_focus(bag_scroll, _bag_slots)

	var filter_list: Array[Control] = []
	for k in [&"all", &"gear", &"consumable", &"mats", &"key"]:
		if _filter_buttons.has(k):
			filter_list.append(_filter_buttons[k] as Control)
	UINav.wire_horizontal_list(filter_list, true)

	if not filter_list.is_empty() and not _bag_slots.is_empty():
		for i in range(mini(cols, _bag_slots.size())):
			_bag_slots[i].focus_neighbor_top = filter_list[mini(i, filter_list.size() - 1)].get_path()
		for fb in filter_list:
			fb.focus_neighbor_bottom = _bag_slots[0].get_path()

	if is_instance_valid(_use_button) and is_instance_valid(_drop_button):
		UINav.wire_horizontal_list([_use_button, _drop_button], true)
		if not _bag_slots.is_empty():
			var last_row_start := maxi(0, _bag_slots.size() - cols)
			for i in range(last_row_start, _bag_slots.size()):
				_bag_slots[i].focus_neighbor_bottom = _use_button.get_path()
			_use_button.focus_neighbor_top = _bag_slots[last_row_start].get_path()
			_drop_button.focus_neighbor_top = _bag_slots[_bag_slots.size() - 1].get_path()

	var equip_btns: Array[Control] = []
	for btn_var in [weapon_slot_btn, armor_slot_btn, accessory_slot_btn, shield_slot_btn]:
		var eb := btn_var as Control
		if is_instance_valid(eb):
			equip_btns.append(eb)
	UINav.wire_vertical_list(equip_btns, false)
	if not _bag_slots.is_empty():
		for eb in equip_btns:
			eb.focus_neighbor_right = _bag_slots[0].get_path()
		for r in range(0, _bag_slots.size(), cols):
			if not equip_btns.is_empty():
				_bag_slots[r].focus_neighbor_left = equip_btns[0].get_path()


func _has_fishing_rod_equipped() -> bool:
	if not is_instance_valid(_equipment):
		return false
	var wpn := _equipment.get_equipped_weapon()
	return wpn != null and wpn.weapon_type == WeaponData.WeaponType.FISHING_ROD


func _refresh_equipment_slots() -> void:
	if not is_instance_valid(_equipment):
		return
	for slot_enum in _equip_slot_map.keys():
		var btn: Button = _equip_slot_map[slot_enum] as Button
		var item: ItemData = _equipment.get_equipped(slot_enum)
		var is_sel: bool = (_selected_equip_slot == slot_enum)
		var rc: Color = item.get_display_color() if item != null else Color.WHITE
		btn.call("set_slot_content", item, 1 if item != null else 0, is_sel, rc)

	# When a Fishing Rod is equipped, turn the off-hand slot into a live BAIT slot.
	# Otherwise show the equipped Shield or Dual-Wield Off-Hand Weapon.
	if is_instance_valid(shield_slot_btn):
		if _has_fishing_rod_equipped() and is_instance_valid(_inventory):
			shield_slot_btn.set("is_bait_slot", true)
			shield_slot_btn.set("is_placeholder", false)
			shield_slot_btn.set("empty_tag", "BAIT")
			var bait: BaitData = _inventory.get_equipped_bait_item()
			var b_qty: int = _inventory.get_equipped_bait_count() if bait != null else 0
			var b_col: Color = bait.get_display_color() if bait != null else Color.WHITE
			shield_slot_btn.call("set_slot_content", bait, b_qty, false, b_col)
		else:
			shield_slot_btn.set("is_bait_slot", false)
			shield_slot_btn.set("is_placeholder", false)
			shield_slot_btn.set("empty_tag", "SHD")
			var off_item: ItemData = _equipment.get_equipped_shield()
			if off_item == null:
				off_item = _equipment.get_offhand_weapon()
			var is_sel: bool = (_selected_equip_slot == ItemData.EquipSlot.SHIELD)
			var o_col: Color = off_item.get_display_color() if off_item != null else Color.WHITE
			shield_slot_btn.call("set_slot_content", off_item, 1 if off_item != null else 0, is_sel, o_col)


func _refresh_equip_summary() -> void:
	if is_instance_valid(_stats):
		atk_value.text = "%d" % _stats.get_attack_damage()
		def_value.text = "%d" % _stats.get_defense()
		spd_value.text = "%d" % int(roundf(_stats.get_move_speed()))
		crit_value.text = "%d%%" % int(roundf(_stats.get_crit_chance() * 100.0))

	if is_instance_valid(_progression):
		gold_value.text = "%d" % _progression.gold
	else:
		gold_value.text = "0"

	if is_instance_valid(_inventory):
		var cur_wt: float = _inventory.get_total_weight()
		var max_wt: float = _inventory.get_max_weight()
		var pct: int = int(roundf(_inventory.get_weight_ratio() * 100.0))
		var cur_str: String = ("%d" % int(roundf(cur_wt))) if is_equal_approx(cur_wt, roundf(cur_wt)) else ("%.1f" % cur_wt)
		var max_str: String = ("%d" % int(roundf(max_wt))) if is_equal_approx(max_wt, roundf(max_wt)) else ("%.1f" % max_wt)
		weight_value.text = "%s / %s kg" % [cur_str, max_str]
		if _inventory.is_overweight():
			var spd_pct: int = int(roundf(_inventory.get_weight_move_speed_multiplier() * 100.0))
			weight_value.add_theme_color_override("font_color", Color(1.0, 0.44, 0.44))
			weight_group.tooltip_text = "Overweight! (%d%% move speed)" % spd_pct
		elif pct >= 86:
			weight_value.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
			weight_group.tooltip_text = "Carry Weight (%d%%)" % pct
		else:
			weight_value.add_theme_color_override("font_color", Color(0.8, 0.86, 0.94))
			weight_group.tooltip_text = "Carry Weight (%d%%)" % pct
	else:
		weight_value.text = "0 / 0 kg"


func _refresh_bag_grid() -> void:
	if not is_instance_valid(_inventory):
		return
	var slots: Array[Dictionary] = _inventory.get_slots()
	if slots.size() != _bag_slots.size():
		_build_bag_grid()

	var used_count: int = 0
	var eq_bait_id: StringName = _inventory.equipped_bait_id
	var qp0: StringName = _inventory.get_quick_potion_id(0)
	var qp1: StringName = _inventory.get_quick_potion_id(1)
	for i in range(_bag_slots.size()):
		var btn: Button = _bag_slots[i]
		var slot_data: Dictionary = slots[i] if i < slots.size() else {"item": null, "quantity": 0}
		var item: ItemData = slot_data.get("item", null) as ItemData
		var qty: int = int(slot_data.get("quantity", 0))
		if item != null:
			used_count += 1
		var is_sel: bool = (i == _selected_bag_index)
		var rc: Color = item.get_display_color() if item != null else Color.WHITE
		btn.call("set_slot_content", item, qty, is_sel, rc)
		if item is BaitData and eq_bait_id != &"" and item.id == eq_bait_id:
			btn.call("set_custom_badge", "EQP", Color(1.0, 0.88, 0.35, 1.0))
		elif item != null and qp0 != &"" and item.id == qp0:
			btn.call("set_custom_badge", "P1", Color(0.98, 0.84, 0.42, 1.0))
		elif item != null and qp1 != &"" and item.id == qp1:
			btn.call("set_custom_badge", "P2", Color(0.55, 0.86, 1.0, 1.0))
		var dimmed: bool = (item != null and is_instance_valid(StashManager) and not StashManager.matches_filter(item, _active_filter))
		btn.modulate = Color(1, 1, 1, 0.30 if dimmed else 1.0)

	bag_count_label.text = "%d / %d" % [used_count, _bag_slots.size()]


func _trigger_selected_equip_action() -> bool:
	if not is_instance_valid(_inventory):
		return false
	if _selected_bag_index >= 0:
		var slot_data: Dictionary = _inventory.get_slot(_selected_bag_index)
		var item: ItemData = slot_data.get("item", null) as ItemData
		if item != null and item.slot != ItemData.EquipSlot.NONE:
			if _inventory.equip_from_slot(_selected_bag_index):
				_selected_bag_index = -1
				_selected_equip_slot = ItemData.EquipSlot.NONE
				_hide_hover_card()
				refresh()
				return true
		elif item != null and item is BaitData:
			_toggle_equip_bait(item as BaitData)
			return true
		elif item != null and item.is_usable_consumable():
			if _consume_bag_slot(_selected_bag_index, item):
				return true
	elif _selected_equip_slot != ItemData.EquipSlot.NONE:
		if _inventory.unequip_to_bag(_selected_equip_slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			_hide_hover_card()
			refresh()
			return true
	return false


func _on_bag_slot_pressed(index: int) -> void:
	_selected_bag_index = index
	_selected_equip_slot = ItemData.EquipSlot.NONE
	refresh()


func _on_equip_slot_pressed(slot_enum: int) -> void:
	if slot_enum == ItemData.EquipSlot.SHIELD and bool(shield_slot_btn.get("is_bait_slot")) and is_instance_valid(_inventory):
		_inventory.cycle_equipped_bait(1)
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"consume_fish", {"volume_db": -12.0, "pitch_min": 1.25, "pitch_max": 1.35})
		refresh()
		return
	_selected_equip_slot = slot_enum
	_selected_bag_index = -1
	refresh()


func _on_slot_quick_action(slot_btn: Button) -> void:
	if not is_instance_valid(_inventory):
		return
	if bool(slot_btn.get("is_quick_potion_slot")):
		var qp_idx: int = int(slot_btn.get("quick_potion_index"))
		_inventory.set_quick_potion(qp_idx, &"")
		_hide_hover_card()
		refresh()
		return
	if bool(slot_btn.get("is_bait_slot")):
		_inventory.set_equipped_bait(&"")
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"consume_fish", {"volume_db": -12.0, "pitch_min": 1.05, "pitch_max": 1.15})
		refresh()
		return
	var is_equip: bool = bool(slot_btn.get("is_equip_slot"))
	if is_equip:
		var eq_slot: int = int(slot_btn.get("equip_slot"))
		if eq_slot != ItemData.EquipSlot.NONE and _inventory.unequip_to_bag(eq_slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			_hide_hover_card()
			refresh()
	else:
		var idx: int = int(slot_btn.get("bag_index"))
		var slot_data: Dictionary = _inventory.get_slot(idx)
		var item: ItemData = slot_data.get("item", null) as ItemData
		if item != null and item.slot != ItemData.EquipSlot.NONE:
			if _inventory.equip_from_slot(idx):
				_selected_bag_index = -1
				_selected_equip_slot = ItemData.EquipSlot.NONE
				_hide_hover_card()
				refresh()
		elif item != null and item is BaitData:
			_toggle_equip_bait(item as BaitData)
		elif item != null and item.is_usable_consumable():
			_consume_bag_slot(idx, item)


func _toggle_equip_bait(bait: BaitData) -> void:
	if not is_instance_valid(_inventory) or bait == null:
		return
	if _inventory.equipped_bait_id == bait.id:
		_inventory.set_equipped_bait(&"")
	else:
		_inventory.set_equipped_bait(bait.id)
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"consume_fish", {"volume_db": -12.0, "pitch_min": 1.25, "pitch_max": 1.35})
	refresh()


func _build_bag_action_bar() -> void:
	var right_col := get_node_or_null("Body/RightCol") as VBoxContainer
	if right_col == null:
		return
	var menu_theme := preload("res://ui/common/player_menu_theme.gd")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	_use_button = Button.new()
	_use_button.text = "Use"
	_use_button.custom_minimum_size = Vector2(0, 40)
	_use_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_use_button.add_theme_font_size_override("font_size", 20)
	menu_theme.apply_selectable_button_styles(_use_button, 16, 6)
	_use_button.pressed.connect(_on_use_button_pressed)
	row.add_child(_use_button)

	_drop_button = Button.new()
	_drop_button.text = "Drop (or Drag Out)"
	_drop_button.custom_minimum_size = Vector2(0, 40)
	_drop_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drop_button.add_theme_font_size_override("font_size", 20)
	menu_theme.apply_selectable_button_styles(_drop_button, 16, 6)
	_drop_button.set_drag_forwarding(Callable(), _can_drop_on_drop_zone, _on_drop_on_drop_zone)
	_drop_button.pressed.connect(_on_drop_button_pressed)
	row.add_child(_drop_button)

	right_col.add_child(row)
	_wire_inventory_focus()


func _ensure_quantity_picker() -> void:
	if is_instance_valid(_quantity_picker):
		return
	var host: Node = get_tree().current_scene.get_node_or_null("UI") if get_tree() != null and is_instance_valid(get_tree().current_scene) else self
	if not is_instance_valid(host):
		host = self
	_quantity_picker = QuantityPickerUIScript.new()
	host.add_child(_quantity_picker)


func _refresh_bag_action_bar() -> void:
	if not is_instance_valid(_use_button) or not is_instance_valid(_drop_button):
		return
	var item: ItemData = null
	if is_instance_valid(_inventory) and _selected_bag_index >= 0:
		item = _inventory.get_slot(_selected_bag_index).get("item", null) as ItemData
	_use_button.disabled = (item == null or not item.is_usable_consumable())
	_drop_button.disabled = (item == null or item.is_protected_item())
	if item != null and item.is_protected_item():
		_drop_button.tooltip_text = "Quest and Key items cannot be dropped."
	else:
		_drop_button.tooltip_text = "Drop selected item onto the ground (Del) or drag any bag item here."


func _on_use_button_pressed() -> void:
	if not is_instance_valid(_inventory) or _selected_bag_index < 0:
		return
	var item: ItemData = _inventory.get_slot(_selected_bag_index).get("item", null) as ItemData
	if item != null and item.is_usable_consumable():
		_consume_bag_slot(_selected_bag_index, item)


func _on_drop_button_pressed() -> void:
	if _selected_bag_index >= 0:
		_request_drop_bag_slot(_selected_bag_index)


func _can_drop_on_drop_zone(_at_pos: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var d := data as Dictionary
	if bool(d.get("from_equip", false)) or bool(d.get("from_bait", false)) or bool(d.get("from_quick_potion", false)):
		return false
	var idx: int = int(d.get("bag_index", -1))
	var item: ItemData = d.get("item", null) as ItemData
	return idx >= 0 and item != null and not item.is_protected_item()


func _on_drop_on_drop_zone(_at_pos: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var d := data as Dictionary
	var idx: int = int(d.get("bag_index", -1))
	if idx >= 0:
		_request_drop_bag_slot(idx)


func _on_bag_drag_dropped_outside(slot_btn: Button, mouse_pos: Vector2) -> void:
	var panel_rect := _get_menu_panel_rect()
	if panel_rect.has_area() and panel_rect.has_point(mouse_pos):
		return
	var idx: int = int(slot_btn.get("bag_index"))
	if idx >= 0:
		_request_drop_bag_slot(idx)


func _get_menu_panel_rect() -> Rect2:
	var node: Node = get_parent()
	while is_instance_valid(node):
		if node is PanelContainer:
			return (node as Control).get_global_rect()
		node = node.get_parent()
	return get_global_rect()


func _request_drop_bag_slot(slot_index: int) -> void:
	if not is_instance_valid(_inventory) or not is_instance_valid(_player):
		return
	var slot_data: Dictionary = _inventory.get_slot(slot_index)
	var item: ItemData = slot_data.get("item", null) as ItemData
	var qty: int = int(slot_data.get("quantity", 0))
	if item == null or qty <= 0:
		return
	if item.is_protected_item():
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"altar_error")
		return
	if qty <= 1:
		_execute_drop_bag_slot(slot_index, 1)
		return
	_ensure_quantity_picker()
	_quantity_picker.open_for_item(
		"Drop Item",
		item,
		qty,
		"Drop",
		func(chosen_qty: int) -> void:
			_execute_drop_bag_slot(slot_index, chosen_qty)
	)


func _execute_drop_bag_slot(slot_index: int, drop_qty: int) -> void:
	if not is_instance_valid(_inventory) or not is_instance_valid(_player):
		return
	var slot_data: Dictionary = _inventory.get_slot(slot_index)
	var item: ItemData = slot_data.get("item", null) as ItemData
	var current_qty: int = int(slot_data.get("quantity", 0))
	if item == null or current_qty <= 0 or item.is_protected_item():
		return

	var clamped_qty: int = clampi(drop_qty, 1, current_qty)
	var world_parent: Node = _resolve_drop_world_parent()
	if is_instance_valid(world_parent):
		var drop := ItemDropScene.instantiate() as Node2D
		if drop != null:
			drop.position = (world_parent as Node2D).to_local(_player.global_position) if world_parent is Node2D else _player.global_position
			if drop.has_method("setup"):
				drop.call("setup", item, clamped_qty)
			world_parent.call_deferred("add_child", drop)

	_inventory.remove_item(slot_index, clamped_qty)
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"chest_drop")

	if _inventory.get_slot(slot_index).get("item", null) == null and _selected_bag_index == slot_index:
		_selected_bag_index = -1
		_hide_hover_card()
	refresh()


func _resolve_drop_world_parent() -> Node:
	## Parents dropped items to the active room/zone (`CurrentRoom` child or `CurrentZone` child)
	## rather than persistent `WorldYSort` so ground drops do not follow the player across rooms, floors, or zones.
	var fallback: Node = _player.get_parent()
	if not is_instance_valid(fallback):
		return null
	var zone_container: Node = fallback.get_node_or_null("CurrentZone")
	if not is_instance_valid(zone_container) or zone_container.get_child_count() == 0:
		return fallback
	var active_zone: Node = zone_container.get_child(0)
	var room_container: Node = active_zone.get_node_or_null("CurrentRoom")
	if is_instance_valid(room_container) and room_container.get_child_count() > 0:
		var active_room: Node = room_container.get_child(0)
		var room_props: Node = active_room.get_node_or_null("Props")
		return room_props if is_instance_valid(room_props) else active_room
	var zone_props: Node = active_zone.get_node_or_null("Props")
	return zone_props if is_instance_valid(zone_props) else active_zone


func _consume_bag_slot(slot_index: int, item: ItemData) -> bool:
	if not is_instance_valid(_player) or not is_instance_valid(_inventory) or item == null:
		return false
	if not item.is_usable_consumable():
		return false
	var cons: Node = _player.get("consumables") as Node
	var consumed: bool = false
	if is_instance_valid(cons) and cons.has_method("consume_bag_slot"):
		consumed = bool(cons.call("consume_bag_slot", slot_index))
	if not consumed:
		return false
	var updated_slot: Dictionary = _inventory.get_slot(slot_index)
	if updated_slot.get("item", null) == null:
		_selected_bag_index = -1
		_hide_hover_card()
	refresh()
	if item.teleports_to_town:
		var walker: Node = get_parent()
		while is_instance_valid(walker):
			if walker.has_method("close"):
				walker.call("close")
				break
			walker = walker.get_parent()
	return true


func _build_quick_potion_bar() -> void:
	var left_col := get_node_or_null("Body/LeftCol") as VBoxContainer
	if left_col == null:
		return
	var menu_theme := preload("res://ui/common/player_menu_theme.gd")
	var strip := PanelContainer.new()
	strip.custom_minimum_size = Vector2(0, 74)
	strip.add_theme_stylebox_override("panel", menu_theme.make_panel_style(
		Color(0.06, 0.068, 0.105, 0.96),
		Color(0.24, 0.27, 0.38, 1.0),
		1, 2
	))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 6)
	strip.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(row)

	var lbl := Label.new()
	lbl.text = "Quick Potions"
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", menu_theme.COLOR_TEXT_SECONDARY)
	row.add_child(lbl)

	_quick_potion_slots.clear()
	for i in range(PlayerInventory.QUICK_POTION_SLOT_COUNT):
		var btn: Button = InventorySlotScript.new()
		btn.custom_minimum_size = Vector2(60, 60)
		btn.call("setup_slot", self, false, -1, "P%d" % (i + 1), false)
		btn.set("is_quick_potion_slot", true)
		btn.set("quick_potion_index", i)
		row.add_child(btn)
		_quick_potion_slots.append(btn)

	left_col.add_child(strip)


func _refresh_quick_potion_slots() -> void:
	if not is_instance_valid(_inventory):
		return
	for i in range(_quick_potion_slots.size()):
		var btn: Button = _quick_potion_slots[i]
		if not is_instance_valid(btn):
			continue
		var item: ItemData = _inventory.get_quick_potion_item(i)
		var qty: int = _inventory.get_quick_potion_count(i)
		var col: Color = item.get_display_color() if item != null else Color.WHITE
		btn.call("set_slot_content", item, qty, false, col)
		btn.modulate = Color(1, 1, 1, 0.45 if (item != null and qty <= 0) else 1.0)


func _try_assign_hovered_or_selected_quick_potion(qp_idx: int) -> bool:
	if not is_instance_valid(_inventory):
		return false
	var target_btn: Button = _hovered_slot
	var item: ItemData = target_btn.get("current_item") as ItemData if is_instance_valid(target_btn) else null
	if item == null and _selected_bag_index >= 0:
		item = _inventory.get_slot(_selected_bag_index).get("item", null) as ItemData
	if item == null or not item.is_usable_consumable():
		return false
	if _inventory.get_quick_potion_id(qp_idx) == item.id:
		_inventory.set_quick_potion(qp_idx, &"")
	else:
		_inventory.set_quick_potion(qp_idx, item.id)
	refresh()
	return true


func _on_slot_hold_started(slot_btn: Button) -> void:
	_clear_all_glows()
	var item: ItemData = slot_btn.get("current_item") as ItemData
	if item == null:
		return
	var is_equip: bool = bool(slot_btn.get("is_equip_slot"))
	var is_bait: bool = bool(slot_btn.get("is_bait_slot"))
	if is_equip or is_bait:
		# Highlight empty bag slots so the user knows where to drop to unequip.
		for b in _bag_slots:
			if b.get("current_item") == null:
				b.call("set_glow_active", true)
	elif item is BaitData and _has_fishing_rod_equipped() and is_instance_valid(shield_slot_btn):
		shield_slot_btn.call("set_glow_active", true)
	elif item.is_usable_consumable():
		for qp_btn in _quick_potion_slots:
			if is_instance_valid(qp_btn):
				qp_btn.call("set_glow_active", true)
	elif item.slot != ItemData.EquipSlot.NONE:
		_glow_matching_equip_slot(item.slot, item)


func _on_slot_hold_ended(_slot_btn: Button) -> void:
	if not _is_dragging:
		_clear_all_glows()


func _on_slot_drag_started(slot_btn: Button) -> void:
	_is_dragging = true
	_hide_hover_card()
	_on_slot_hold_started(slot_btn)


func _on_slot_drag_ended() -> void:
	_is_dragging = false
	_clear_all_glows()


func _handle_slot_drop(data: Dictionary, target_btn: Button) -> void:
	_is_dragging = false
	_clear_all_glows()
	if not is_instance_valid(_inventory):
		return

	var from_equip: bool = bool(data.get("from_equip", false))
	var from_bait: bool = bool(data.get("from_bait", false))
	var from_qp: bool = bool(data.get("from_quick_potion", false))
	var target_is_equip: bool = bool(target_btn.get("is_equip_slot"))
	var target_is_bait: bool = bool(target_btn.get("is_bait_slot"))
	var target_is_qp: bool = bool(target_btn.get("is_quick_potion_slot"))

	if target_is_qp:
		var dragged: ItemData = data.get("item", null) as ItemData
		if dragged != null and dragged.is_usable_consumable():
			var qp_idx: int = int(target_btn.get("quick_potion_index"))
			_inventory.set_quick_potion(qp_idx, dragged.id)
			refresh()
		return
	elif from_qp:
		var src_qp_idx: int = int(data.get("quick_potion_index", -1))
		if src_qp_idx >= 0:
			_inventory.set_quick_potion(src_qp_idx, &"")
			refresh()
		return

	if target_is_bait:
		var dragged: ItemData = data.get("item", null) as ItemData
		if dragged is BaitData:
			_inventory.set_equipped_bait(dragged.id)
			if is_instance_valid(AudioManager):
				AudioManager.play_sfx(&"consume_fish", {"volume_db": -12.0, "pitch_min": 1.25, "pitch_max": 1.35})
			refresh()
		return
	elif from_bait and not target_is_equip:
		_inventory.set_equipped_bait(&"")
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"consume_fish", {"volume_db": -12.0, "pitch_min": 1.05, "pitch_max": 1.15})
		refresh()
		return

	if target_is_equip and not from_equip:
		var from_bag: int = int(data.get("bag_index", -1))
		var target_slot: int = int(target_btn.get("equip_slot"))
		var dragged_item: ItemData = data.get("item", null) as ItemData
		if from_bag >= 0:
			var equipped_ok: bool = false
			if (
				target_slot == ItemData.EquipSlot.SHIELD
				and dragged_item is WeaponData
				and (dragged_item as WeaponData).is_one_handed
				and _has_dual_wield_unlocked()
				and _inventory.has_method("equip_offhand_from_slot")
			):
				equipped_ok = _inventory.equip_offhand_from_slot(from_bag)
			else:
				equipped_ok = _inventory.equip_from_slot(from_bag)
			if equipped_ok:
				_selected_bag_index = -1
				_selected_equip_slot = ItemData.EquipSlot.NONE
				refresh()
	elif not target_is_equip and from_equip:
		var eq_slot: int = int(data.get("equip_slot", ItemData.EquipSlot.NONE))
		if _inventory.unequip_to_bag(eq_slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			refresh()
	elif not target_is_equip and not from_equip:
		var from_bag: int = int(data.get("bag_index", -1))
		var to_bag: int = int(target_btn.get("bag_index"))
		if from_bag >= 0 and to_bag >= 0 and from_bag != to_bag:
			_inventory.swap_slots(from_bag, to_bag)
			_selected_bag_index = to_bag
			refresh()


func _has_dual_wield_unlocked() -> bool:
	if not is_instance_valid(_player) or not is_instance_valid(_player.skills):
		return false
	return _player.skills.is_unlocked(&"dual_wield")


func _glow_matching_equip_slot(slot_enum: int, item: ItemData = null) -> void:
	var target: Button = _equip_slot_map.get(slot_enum, null) as Button
	if is_instance_valid(target):
		target.call("set_glow_active", true)
	if (
		slot_enum == ItemData.EquipSlot.WEAPON
		and item is WeaponData
		and (item as WeaponData).is_one_handed
		and _has_dual_wield_unlocked()
		and is_instance_valid(shield_slot_btn)
		and not bool(shield_slot_btn.get("is_bait_slot"))
	):
		shield_slot_btn.call("set_glow_active", true)


func _clear_all_glows() -> void:
	for btn in _equip_slot_map.values():
		if is_instance_valid(btn):
			btn.call("set_glow_active", false)
	for btn in _bag_slots:
		if is_instance_valid(btn):
			btn.call("set_glow_active", false)
	for btn in _quick_potion_slots:
		if is_instance_valid(btn):
			btn.call("set_glow_active", false)
	if is_instance_valid(shield_slot_btn):
		shield_slot_btn.call("set_glow_active", false)


func _on_slot_hover_entered(slot_btn: Button) -> void:
	_hovered_slot = slot_btn
	if _is_dragging:
		return
	_show_hover_card_for_slot(slot_btn)


func _on_slot_hover_exited(slot_btn: Button) -> void:
	if _hovered_slot == slot_btn:
		_hovered_slot = null
		_hide_hover_card()


func _show_hover_card_for_slot(slot_btn: Button) -> void:
	var is_placeholder: bool = bool(slot_btn.get("is_placeholder"))
	var item: ItemData = slot_btn.get("current_item") as ItemData

	if item == null:
		if bool(slot_btn.get("is_quick_potion_slot")):
			var qp_idx: int = int(slot_btn.get("quick_potion_index")) + 1
			hover_title.text = "Quick Potion Slot %d" % qp_idx
			hover_title.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
			hover_slot.text = "HUD Quick-Use • Key [%d]" % (4 + qp_idx)
			hover_desc.text = "Drag any potion or consumable here, or hover one in your bag and press [%d] to assign it." % (4 + qp_idx)
			hover_meta_row.visible = false
			hover_hint.visible = false
			hover_card.visible = true
			_position_hover_card(slot_btn)
		elif bool(slot_btn.get("is_bait_slot")):
			hover_title.text = "Fishing Bait"
			hover_title.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
			hover_slot.text = "Off-Hand • Active while Fishing Rod is equipped"
			hover_desc.text = "Drag any bait here, click to cycle, or double-click / right-click a bait in your bag to equip it."
			hover_meta_row.visible = false
			hover_hint.visible = false
			hover_card.visible = true
			_position_hover_card(slot_btn)
		elif is_placeholder:
			hover_title.text = String(slot_btn.get("placeholder_name"))
			hover_title.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9))
			hover_slot.text = "Equipment Slot • Coming Soon"
			hover_desc.text = String(slot_btn.get("placeholder_desc"))
			hover_meta_row.visible = false
			hover_hint.visible = false
			hover_card.visible = true
			_position_hover_card(slot_btn)
		else:
			_hide_hover_card()
		return

	var is_equip: bool = bool(slot_btn.get("is_equip_slot"))
	var rc: Color = item.get_display_color()
	hover_title.text = item.display_name
	hover_title.add_theme_color_override("font_color", rc)
	var cat_label: String = _slot_label(item.slot) if item.slot != ItemData.EquipSlot.NONE else item.get_category_name()
	hover_slot.text = "%s • %s" % [cat_label, item.get_display_tag()]

	var desc_lines: Array[String] = []
	if not item.description.is_empty():
		desc_lines.append(item.description)
	if item is WeaponData:
		var wpn := item as WeaponData
		if wpn.weapon_type == WeaponData.WeaponType.FISHING_ROD:
			desc_lines.append("Rod Tier %d  •  Max Cast: %d px" % [wpn.rod_tier, int(wpn.max_cast_distance)])
			if wpn.rod_rarity_bonus > 0.0:
				desc_lines.append("Rarity Bonus: +%d%%" % int(roundf(wpn.rod_rarity_bonus * 100.0)))
			var bite_faster: int = int(roundf((1.0 - wpn.rod_bite_speed_mult) * 100.0))
			if bite_faster > 0:
				desc_lines.append("Bite Speed: +%d%%" % bite_faster)
			if wpn.rod_zone_bonus > 0.0:
				desc_lines.append("Catch Zone: +%d%%" % int(roundf(wpn.rod_zone_bonus * 100.0)))
		if wpn.attack_element != ElementType.Element.PHYSICAL or wpn.elemental_bonus_damage > 0:
			desc_lines.append("Element: %s (+%d DMG)" % [ElementType.get_label(wpn.attack_element), wpn.elemental_bonus_damage])
		for proc in wpn.on_hit_procs:
			if proc != null and proc.status_type != StatusProcData.StatusType.NONE:
				desc_lines.append("On Hit: %d%% %s (%.1fs)" % [int(roundf(proc.chance * 100.0)), StatusProcData.get_label(proc.status_type), proc.duration])
	if item.is_usable_consumable():
		for line in item.get_consumable_summary_lines():
			desc_lines.append("Use: %s" % line)
	if item is FishData:
		var fish_item := item as FishData
		desc_lines.append("Catch Difficulty: %s" % fish_item.get_difficulty_label())
	if item is BaitData:
		var bait_item := item as BaitData
		var is_eq: bool = is_instance_valid(_inventory) and _inventory.equipped_bait_id == bait_item.id
		if is_eq:
			desc_lines.append("★ EQUIPPED ON ROD")
		var faster_pct: int = int(roundf((1.0 - bait_item.bite_speed_mult) * 100.0))
		if faster_pct > 0:
			desc_lines.append("Bait: %d%% faster bites" % faster_pct)
		if bait_item.rarity_boost > 0.0:
			desc_lines.append("Rarity Boost: +%d%%" % int(roundf(bait_item.rarity_boost * 100.0)))
		if bait_item.zone_bonus > 0.0:
			desc_lines.append("Catch Zone: +%d%%" % int(roundf(bait_item.zone_bonus * 100.0)))
	for mod in item.stat_modifiers:
		var mod_txt: String = RarityConfig.format_modifier(mod)
		if not mod_txt.is_empty():
			desc_lines.append(mod_txt)
	if not item.get_granted_skill_ids().is_empty():
		for sid in item.get_granted_skill_ids():
			desc_lines.append("Skill: %s" % String(sid).replace("_", " ").capitalize())
	if item.get_effective_category() == ItemData.ItemCategory.EQUIPMENT:
		if item.is_set_item():
			desc_lines.append("Set Item: %s (Fixed)" % String(item.set_id).replace("_", " ").capitalize())
		else:
			desc_lines.append("Compose Slots: %d / %d" % [item.compose_slots_used, item.get_max_compose_slots()])
	if not item.bonus_affixes.is_empty():
		desc_lines.append("Bonus Affixes:")
		for affix in item.bonus_affixes:
			if affix != null:
				desc_lines.append(" • " + affix.get_display_text())
	hover_desc.text = "\n".join(desc_lines) if not desc_lines.is_empty() else "No description."

	var wt_str: String = "WT: %.1f" % item.get_unit_weight()
	if item.can_sell():
		hover_meta.text = "%s  |  Sell:" % wt_str
		hover_price_icon.visible = true
		hover_price_value.visible = true
		hover_price_value.text = "%d" % item.get_sell_price()
	else:
		hover_meta.text = "%s  |  Unsellable" % wt_str
		hover_price_icon.visible = false
		hover_price_value.visible = false
	hover_meta_row.visible = true

	if is_equip:
		hover_hint.text = "R-Click / Drag to bag"
		hover_hint.visible = true
	elif item.slot != ItemData.EquipSlot.NONE:
		hover_hint.text = "R-Click / Drag to equip"
		hover_hint.visible = true
	elif item is BaitData:
		var is_eq_hint: bool = is_instance_valid(_inventory) and _inventory.equipped_bait_id == item.id
		hover_hint.text = "R-Click / Dbl-Click to unequip bait" if is_eq_hint else "R-Click / Dbl-Click to equip bait"
		hover_hint.visible = true
	elif bool(slot_btn.get("is_quick_potion_slot")):
		hover_hint.text = "R-Click / Drag to bag to unassign"
		hover_hint.visible = true
	elif item.is_usable_consumable():
		hover_hint.text = "R-Click / Dbl-Click to use  •  [5]/[6] Quick-Slot"
		hover_hint.visible = true
	else:
		hover_hint.visible = false

	hover_card.visible = true
	call_deferred("_position_hover_card", slot_btn)


func _position_hover_card(slot_btn: Button) -> void:
	if not is_instance_valid(hover_card) or not hover_card.visible or not is_instance_valid(slot_btn):
		return
	hover_card.reset_size()
	var vp_size: Vector2 = get_viewport_rect().size
	var slot_rect: Rect2 = slot_btn.get_global_rect()
	var card_size: Vector2 = hover_card.size

	# Prefer right of the slot; flip left if it would clip off the right edge.
	var pos := Vector2(slot_rect.position.x + slot_rect.size.x + 6.0, slot_rect.position.y)
	if pos.x + card_size.x > vp_size.x - 6.0:
		pos.x = slot_rect.position.x - card_size.x - 6.0
	pos.x = clampf(pos.x, 6.0, maxf(6.0, vp_size.x - card_size.x - 6.0))
	pos.y = clampf(pos.y, 6.0, maxf(6.0, vp_size.y - card_size.y - 6.0))
	hover_card.global_position = pos.round()


func _hide_hover_card() -> void:
	if is_instance_valid(hover_card):
		hover_card.visible = false


func _on_data_changed() -> void:
	if is_visible_in_tree():
		refresh()


func _on_equipment_changed(_slot: ItemData.EquipSlot, new_item: ItemData, _old_item: ItemData) -> void:
	if new_item != null and _is_equip_tutorial_active():
		var is_rod: bool = new_item is WeaponData and (new_item as WeaponData).weapon_type == WeaponData.WeaponType.FISHING_ROD
		if not is_rod:
			_complete_equip_tutorial()
	if is_visible_in_tree():
		refresh()


func _is_equip_tutorial_active() -> bool:
	var dev_node := get_node_or_null("/root/DevTools")
	if is_instance_valid(dev_node) and dev_node.has_method("should_bypass_quest_gates") and bool(dev_node.should_bypass_quest_gates()):
		return false
	var flags_node := get_node_or_null("/root/StoryFlags")
	if not is_instance_valid(flags_node):
		return false
	return bool(flags_node.has_flag(&"received_starter_gear")) and not bool(flags_node.has_flag(&"opening_tutorial_done"))


func _sync_equip_tutorial_highlight() -> void:
	if not is_instance_valid(PromptManager):
		return
	if not is_visible_in_tree() or not _is_equip_tutorial_active() or not is_instance_valid(_inventory):
		PromptManager.clear_ui_highlight(&"equip_tutorial")
		return

	var target_bag_btn: Button = null
	var target_item: ItemData = null
	# Prioritize non-fishing combat weapons first, then armor/accessory/shield.
	for pass_idx in range(2):
		for btn in _bag_slots:
			if not is_instance_valid(btn):
				continue
			var item: ItemData = btn.get("current_item") as ItemData
			if item == null or item.slot == ItemData.EquipSlot.NONE:
				continue
			if item is WeaponData and (item as WeaponData).weapon_type == WeaponData.WeaponType.FISHING_ROD:
				continue
			if pass_idx == 0 and not (item is WeaponData):
				continue
			target_bag_btn = btn
			target_item = item
			break
		if target_bag_btn != null:
			break

	if target_bag_btn == null or target_item == null:
		_complete_equip_tutorial()
		return

	var target_equip_btn: Button = _equip_slot_map.get(target_item.slot, null) as Button
	if not is_instance_valid(target_equip_btn):
		return

	if _active_filter != &"all" and _active_filter != &"gear":
		_set_filter(&"all")
		return

	if is_instance_valid(bag_scroll):
		bag_scroll.ensure_control_visible(target_bag_btn)

	var item_badge: String = "WEAPON" if target_item is WeaponData else "GEAR"
	PromptManager.highlight_controls(
		&"equip_tutorial",
		[
			{"control": target_bag_btn, "badge": item_badge},
			{"control": target_equip_btn, "badge": "EQUIP HERE"},
		],
		"",
		{"blink": true, "show_arrow": true}
	)


func _complete_equip_tutorial() -> void:
	var flags_node := get_node_or_null("/root/StoryFlags")
	if is_instance_valid(flags_node):
		flags_node.set_flag(&"opening_tutorial_done", true)
	var qm := get_node_or_null("/root/QuestManager")
	if is_instance_valid(qm) and qm.has_method("report_object_interacted"):
		qm.report_object_interacted(&"equip_starter_gear")
	if is_instance_valid(PromptManager):
		PromptManager.clear_ui_highlight(&"equip_tutorial")
		PromptManager.hide_control_hint(&"bag_tutorial")


func _on_bait_changed(_bait_id: StringName) -> void:
	if is_visible_in_tree():
		refresh()


func _on_gold_changed(_amount: int) -> void:
	if is_visible_in_tree():
		_refresh_equip_summary()


static func _slot_label(slot: ItemData.EquipSlot) -> String:
	match slot:
		ItemData.EquipSlot.WEAPON:
			return "Weapon"
		ItemData.EquipSlot.ARMOR:
			return "Armor"
		ItemData.EquipSlot.ACCESSORY:
			return "Accessory"
	return "Item"
