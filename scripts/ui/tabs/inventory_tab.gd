extends Control
class_name InventoryTab
## Modern Arcuz 2–inspired Paperdoll Equipment + 16-slot Bag tab for PlayerMenuUI.

const PlayerScript = preload("res://scripts/player/player.gd")
const WeaponData = preload("res://scripts/items/weapon_data.gd")
const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")

@onready var weapon_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/WeaponSlot
@onready var armor_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/ArmorSlot
@onready var accessory_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/AccessorySlot

@onready var helmet_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/HelmetSlot
@onready var gloves_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/GlovesSlot
@onready var shield_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/ShieldSlot
@onready var necklace_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/NecklaceSlot
@onready var boots_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/BootsSlot
@onready var belt_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/BeltSlot

@onready var equip_summary_label: Label = $Body/LeftCol/EquipSummaryLabel

@onready var bag_grid: GridContainer = $Body/RightCol/BagGrid
@onready var details_title: Label = $Body/RightCol/DetailsPanel/DetailsMargin/DetailsVBox/DetailsTop/DetailsTitle
@onready var details_action_btn: Button = $Body/RightCol/DetailsPanel/DetailsMargin/DetailsVBox/DetailsTop/ActionButton
@onready var details_desc: Label = $Body/RightCol/DetailsPanel/DetailsMargin/DetailsVBox/DetailsDesc

var _player: PlayerScript = null
var _inventory: PlayerInventory = null
var _equipment: PlayerEquipment = null
var _stats: StatsComponent = null

var _bag_buttons: Array[Button] = []
var _selected_bag_index: int = -1
var _selected_equip_slot: ItemData.EquipSlot = ItemData.EquipSlot.NONE
var _selected_placeholder_name: String = ""
var _selected_placeholder_desc: String = ""

var _slot_styles: Dictionary = {}


func _ready() -> void:
	details_action_btn.pressed.connect(_on_details_action_pressed)

	_init_slot_style(accessory_slot_btn, false)
	_init_slot_style(weapon_slot_btn, false)
	_init_slot_style(armor_slot_btn, false)

	_init_slot_style(helmet_slot_btn, true)
	_init_slot_style(gloves_slot_btn, true)
	_init_slot_style(shield_slot_btn, true)
	_init_slot_style(necklace_slot_btn, true)
	_init_slot_style(boots_slot_btn, true)
	_init_slot_style(belt_slot_btn, true)

	weapon_slot_btn.pressed.connect(_on_equip_slot_pressed.bind(ItemData.EquipSlot.WEAPON))
	armor_slot_btn.pressed.connect(_on_equip_slot_pressed.bind(ItemData.EquipSlot.ARMOR))
	accessory_slot_btn.pressed.connect(_on_equip_slot_pressed.bind(ItemData.EquipSlot.ACCESSORY))

	helmet_slot_btn.pressed.connect(_on_placeholder_slot_pressed.bind("Helmet", "Headgear slot (coming soon) for helmets and hoods."))
	gloves_slot_btn.pressed.connect(_on_placeholder_slot_pressed.bind("Gloves", "Handgear slot (coming soon) for gauntlets and gloves."))
	shield_slot_btn.pressed.connect(_on_placeholder_slot_pressed.bind("Shield / Off-Hand", "Off-hand slot (coming soon) for shields or dual-wielding."))
	necklace_slot_btn.pressed.connect(_on_placeholder_slot_pressed.bind("Necklace", "Neck accessory slot (coming soon) for amulets and charms."))
	boots_slot_btn.pressed.connect(_on_placeholder_slot_pressed.bind("Boots", "Footwear slot (coming soon) for boots and greaves."))
	belt_slot_btn.pressed.connect(_on_placeholder_slot_pressed.bind("Belt", "Waist slot (coming soon) for belts and sashes."))

	_build_bag_grid()


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_inventory = _player.inventory
	_equipment = _player.equipment
	_stats = _player.stats

	if is_instance_valid(_inventory) and not _inventory.inventory_changed.is_connected(_on_data_changed):
		_inventory.inventory_changed.connect(_on_data_changed)
	if is_instance_valid(_equipment) and not _equipment.equipment_changed.is_connected(_on_equipment_changed):
		_equipment.equipment_changed.connect(_on_equipment_changed)
	if is_instance_valid(_stats) and not _stats.stats_changed.is_connected(_on_data_changed):
		_stats.stats_changed.connect(_on_data_changed)

	refresh()


func refresh() -> void:
	if not is_instance_valid(_player):
		return
	_refresh_equipment_slots()
	_refresh_equip_summary()
	_refresh_bag_grid()
	_refresh_details()


func _init_slot_style(btn: Button, is_placeholder: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.14, 0.65 if is_placeholder else 0.88)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.24, 0.26, 0.35, 0.75) if is_placeholder else Color(0.38, 0.42, 0.56, 1.0)
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_right = 3
	style.corner_radius_bottom_left = 3
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	_slot_styles[btn] = style


func _build_bag_grid() -> void:
	for child in bag_grid.get_children():
		child.queue_free()
	_bag_buttons.clear()

	var slot_count: int = _inventory.max_slots if is_instance_valid(_inventory) else 16
	for i in range(slot_count):
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(56, 26)
		btn.clip_text = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.expand_icon = true
		btn.add_theme_font_size_override("font_size", 7)
		btn.pressed.connect(_on_bag_slot_pressed.bind(i))
		bag_grid.add_child(btn)
		_bag_buttons.append(btn)


func _refresh_equipment_slots() -> void:
	if not is_instance_valid(_equipment):
		return
	_update_equip_button(weapon_slot_btn, "WPN", ItemData.EquipSlot.WEAPON)
	_update_equip_button(armor_slot_btn, "ARM", ItemData.EquipSlot.ARMOR, true)
	_update_equip_button(accessory_slot_btn, "ACC", ItemData.EquipSlot.ACCESSORY)


func _update_equip_button(btn: Button, tag: String, slot: ItemData.EquipSlot, translucent_empty: bool = false) -> void:
	var item: ItemData = _equipment.get_equipped(slot)
	var is_selected: bool = (_selected_equip_slot == slot)
	var style: StyleBoxFlat = _slot_styles.get(btn, null) as StyleBoxFlat

	if item != null:
		var display_icon := item.get_display_icon()
		btn.icon = display_icon
		btn.text = "" if display_icon != null else item.display_name.left(4)
		btn.tooltip_text = "%s: %s (Click to inspect / 2x click to unequip)" % [tag, item.display_name]
		btn.modulate = Color(1.2, 1.2, 1.0) if is_selected else _rarity_color(item.rarity)
		if style != null:
			style.bg_color = Color(0.14, 0.16, 0.24, 0.94)
			style.border_color = Color(1.0, 0.88, 0.4, 1.0) if is_selected else _rarity_color(item.rarity)
	else:
		btn.icon = null
		btn.text = tag
		btn.tooltip_text = "%s Slot (Empty)" % tag
		btn.modulate = Color(0.95, 0.95, 1.05) if is_selected else Color(0.72, 0.76, 0.86)
		if style != null:
			style.bg_color = Color(0.09, 0.1, 0.15, 0.65 if translucent_empty else 0.88)
			style.border_color = Color(1.0, 0.88, 0.4, 1.0) if is_selected else Color(0.36, 0.4, 0.54, 0.9)


func _refresh_equip_summary() -> void:
	if not is_instance_valid(_stats):
		equip_summary_label.text = ""
		return
	var crit_pct: int = int(roundf(_stats.get_crit_chance() * 100.0))
	equip_summary_label.text = "ATK %d  |  DEF %d  |  SPD %d  |  CRIT %d%%" % [
		_stats.get_attack_damage(),
		_stats.get_defense(),
		int(roundf(_stats.get_move_speed())),
		crit_pct,
	]
	if is_instance_valid(_inventory):
		var cur_wt: float = _inventory.get_total_weight()
		var max_wt: float = _inventory.get_max_weight()
		var pct: int = int(roundf(_inventory.get_weight_ratio() * 100.0))
		if _inventory.is_overweight():
			var spd_pct: int = int(roundf(_inventory.get_weight_move_speed_multiplier() * 100.0))
			equip_summary_label.text += "\nWT: %.1f/%.1f (%d%%) OVERWEIGHT (%d%% SPD)" % [cur_wt, max_wt, pct, spd_pct]
			equip_summary_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
		elif pct >= 86:
			equip_summary_label.text += "\nWT: %.1f/%.1f (%d%%)" % [cur_wt, max_wt, pct]
			equip_summary_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		else:
			equip_summary_label.text += "\nWT: %.1f/%.1f (%d%%)" % [cur_wt, max_wt, pct]
			equip_summary_label.remove_theme_color_override("font_color")


func _refresh_bag_grid() -> void:
	if not is_instance_valid(_inventory):
		return
	var slots: Array[Dictionary] = _inventory.get_slots()
	if slots.size() != _bag_buttons.size():
		_build_bag_grid()

	for i in range(_bag_buttons.size()):
		var btn: Button = _bag_buttons[i]
		var slot_data: Dictionary = slots[i] if i < slots.size() else {"item": null, "quantity": 0}
		var item: ItemData = slot_data.get("item", null) as ItemData
		var qty: int = int(slot_data.get("quantity", 0))
		var is_selected: bool = (i == _selected_bag_index)

		if item != null:
			var display_icon := item.get_display_icon()
			btn.icon = display_icon
			btn.text = ("x%d" % qty) if qty > 1 else ("" if display_icon != null else item.display_name.left(4))
			btn.tooltip_text = item.display_name
			btn.modulate = Color(1.3, 1.25, 0.9) if is_selected else _rarity_color(item.rarity)
		else:
			btn.icon = null
			btn.text = ""
			btn.tooltip_text = "Empty Slot"
			btn.modulate = Color(1.15, 1.15, 1.25) if is_selected else Color(0.85, 0.85, 0.9)


func _refresh_details() -> void:
	if not _selected_placeholder_name.is_empty():
		details_title.text = "%s [Coming Soon]" % _selected_placeholder_name
		details_title.add_theme_color_override("font_color", Color(0.68, 0.74, 0.86))
		details_desc.text = _selected_placeholder_desc
		details_action_btn.visible = false
		return

	var item: ItemData = null
	var is_equipped_view: bool = false

	if _selected_bag_index >= 0 and is_instance_valid(_inventory):
		var slot_data: Dictionary = _inventory.get_slot(_selected_bag_index)
		item = slot_data.get("item", null) as ItemData
	elif _selected_equip_slot != ItemData.EquipSlot.NONE and is_instance_valid(_equipment):
		item = _equipment.get_equipped(_selected_equip_slot)
		is_equipped_view = true

	if item == null:
		details_title.text = "Select an item"
		details_title.add_theme_color_override("font_color", Color(0.8, 0.82, 0.88))
		details_desc.text = "Click a bag item to inspect/equip, or an equipped slot to unequip."
		details_action_btn.visible = false
		return

	details_title.text = "%s [%s]" % [item.display_name, _slot_label(item.slot)]
	details_title.add_theme_color_override("font_color", _rarity_color(item.rarity))
	var desc_text: String = item.description if not item.description.is_empty() else "No description."
	if item is WeaponData:
		var wpn := item as WeaponData
		if wpn.attack_element != ElementType.Element.PHYSICAL or wpn.elemental_bonus_damage > 0:
			desc_text += "\nElement: %s (+%d DMG)" % [ElementType.get_label(wpn.attack_element), wpn.elemental_bonus_damage]
		for proc in wpn.on_hit_procs:
			if proc != null and proc.status_type != StatusProcData.StatusType.NONE:
				desc_text += "\nOn Hit: %d%% %s (%.1fs)" % [int(roundf(proc.chance * 100.0)), StatusProcData.get_label(proc.status_type), proc.duration]
	var wt_str: String = "WT: %.1f" % item.get_unit_weight()
	var price_str: String = "Sell: %d G" % item.get_sell_price() if item.can_sell() else "Unsellable"
	desc_text += "\n%s  |  %s" % [wt_str, price_str]
	details_desc.text = desc_text

	if is_equipped_view:
		details_action_btn.visible = true
		details_action_btn.text = "Unequip"
		details_action_btn.disabled = is_instance_valid(_inventory) and not _inventory.has_empty_slot()
	elif item.slot != ItemData.EquipSlot.NONE:
		details_action_btn.visible = true
		details_action_btn.text = "Equip"
		details_action_btn.disabled = false
	else:
		details_action_btn.visible = false


func _on_bag_slot_pressed(index: int) -> void:
	if not is_instance_valid(_inventory):
		return
	var slot_data: Dictionary = _inventory.get_slot(index)
	var item: ItemData = slot_data.get("item", null) as ItemData

	_selected_placeholder_name = ""
	_selected_placeholder_desc = ""

	if _selected_bag_index == index and item != null and item.slot != ItemData.EquipSlot.NONE:
		_inventory.equip_from_slot(index)
		_selected_bag_index = -1
		_selected_equip_slot = ItemData.EquipSlot.NONE
		refresh()
		return

	_selected_bag_index = index
	_selected_equip_slot = ItemData.EquipSlot.NONE
	refresh()


func _on_equip_slot_pressed(slot: ItemData.EquipSlot) -> void:
	if not is_instance_valid(_equipment):
		return
	_selected_placeholder_name = ""
	_selected_placeholder_desc = ""

	if _selected_equip_slot == slot and _equipment.get_equipped(slot) != null:
		if is_instance_valid(_inventory) and _inventory.unequip_to_bag(slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			refresh()
			return

	_selected_equip_slot = slot
	_selected_bag_index = -1
	refresh()


func _on_placeholder_slot_pressed(slot_name: String, slot_desc: String) -> void:
	_selected_bag_index = -1
	_selected_equip_slot = ItemData.EquipSlot.NONE
	_selected_placeholder_name = slot_name
	_selected_placeholder_desc = slot_desc
	refresh()


func _on_details_action_pressed() -> void:
	if _selected_bag_index >= 0 and is_instance_valid(_inventory):
		if _inventory.equip_from_slot(_selected_bag_index):
			_selected_bag_index = -1
			_selected_equip_slot = ItemData.EquipSlot.NONE
			refresh()
	elif _selected_equip_slot != ItemData.EquipSlot.NONE and is_instance_valid(_inventory):
		if _inventory.unequip_to_bag(_selected_equip_slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			refresh()


func _on_data_changed() -> void:
	if is_visible_in_tree():
		refresh()


func _on_equipment_changed(_slot: ItemData.EquipSlot, _new_item: ItemData, _old_item: ItemData) -> void:
	if is_visible_in_tree():
		refresh()


static func _rarity_color(rarity: ItemData.Rarity) -> Color:
	match rarity:
		ItemData.Rarity.COMMON:
			return Color(0.95, 0.95, 0.98)
		ItemData.Rarity.UNCOMMON:
			return Color(0.45, 0.95, 0.55)
		ItemData.Rarity.RARE:
			return Color(0.45, 0.72, 1.0)
		ItemData.Rarity.EPIC:
			return Color(0.85, 0.48, 1.0)
	return Color.WHITE


static func _slot_label(slot: ItemData.EquipSlot) -> String:
	match slot:
		ItemData.EquipSlot.WEAPON:
			return "Weapon"
		ItemData.EquipSlot.ARMOR:
			return "Armor"
		ItemData.EquipSlot.ACCESSORY:
			return "Accessory"
	return "Item"
