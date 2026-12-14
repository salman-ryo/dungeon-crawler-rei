extends Control
class_name InventoryUI
## Toggleable pixel-art Character, Equipment, Attributes, and Inventory UI for 639x270 viewport.

const PlayerScript = preload("res://scripts/player/player.gd")
const PlayerProgression = preload("res://scripts/player/player_progression.gd")
const PlayerInventory = preload("res://scripts/player/player_inventory.gd")
const PlayerEquipment = preload("res://scripts/player/player_equipment.gd")
const StatsComponent = preload("res://scripts/components/stats_component.gd")
const ItemData = preload("res://scripts/items/item_data.gd")

signal visibility_toggled(is_open: bool)

@onready var header_prog_label: Label = $Panel/Margin/RootVBox/Header/ProgSummaryLabel
@onready var close_button: Button = $Panel/Margin/RootVBox/Header/CloseButton

@onready var weapon_slot_btn: Button = $Panel/Margin/RootVBox/Body/LeftCol/EquipRow/WeaponSlot
@onready var armor_slot_btn: Button = $Panel/Margin/RootVBox/Body/LeftCol/EquipRow/ArmorSlot
@onready var accessory_slot_btn: Button = $Panel/Margin/RootVBox/Body/LeftCol/EquipRow/AccessorySlot

@onready var ap_label: Label = $Panel/Margin/RootVBox/Body/LeftCol/PointsRow/APLabel
@onready var sp_label: Label = $Panel/Margin/RootVBox/Body/LeftCol/PointsRow/SPLabel
@onready var attributes_box: VBoxContainer = $Panel/Margin/RootVBox/Body/LeftCol/AttributesBox
@onready var derived_stats_label: Label = $Panel/Margin/RootVBox/Body/LeftCol/DerivedStatsLabel

@onready var bag_grid: GridContainer = $Panel/Margin/RootVBox/Body/RightCol/BagGrid
@onready var details_title: Label = $Panel/Margin/RootVBox/Body/RightCol/DetailsPanel/DetailsMargin/DetailsVBox/DetailsTop/DetailsTitle
@onready var details_action_btn: Button = $Panel/Margin/RootVBox/Body/RightCol/DetailsPanel/DetailsMargin/DetailsVBox/DetailsTop/ActionButton
@onready var details_desc: Label = $Panel/Margin/RootVBox/Body/RightCol/DetailsPanel/DetailsMargin/DetailsVBox/DetailsDesc

var _player: PlayerScript = null
var _progression: PlayerProgression = null
var _inventory: PlayerInventory = null
var _equipment: PlayerEquipment = null
var _stats: StatsComponent = null

var _attr_rows: Dictionary = {}
var _bag_buttons: Array[Button] = []
var _selected_bag_index: int = -1
var _selected_equip_slot: ItemData.EquipSlot = ItemData.EquipSlot.NONE


func _ready() -> void:
	visible = false
	close_button.pressed.connect(close)
	details_action_btn.pressed.connect(_on_details_action_pressed)

	weapon_slot_btn.pressed.connect(_on_equip_slot_pressed.bind(ItemData.EquipSlot.WEAPON))
	armor_slot_btn.pressed.connect(_on_equip_slot_pressed.bind(ItemData.EquipSlot.ARMOR))
	accessory_slot_btn.pressed.connect(_on_equip_slot_pressed.bind(ItemData.EquipSlot.ACCESSORY))

	_build_attribute_rows()
	_build_bag_grid()


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_progression = _player.progression
	_inventory = _player.inventory
	_equipment = _player.equipment
	_stats = _player.stats

	if is_instance_valid(_progression):
		_progression.exp_changed.connect(_on_progression_changed)
		_progression.level_up.connect(_on_level_up)
		_progression.skill_points_changed.connect(_on_points_changed)
		_progression.attribute_points_changed.connect(_on_points_changed)
		_progression.attributes_changed.connect(refresh)

	if is_instance_valid(_inventory):
		_inventory.inventory_changed.connect(refresh)

	if is_instance_valid(_equipment):
		_equipment.equipment_changed.connect(_on_equipment_changed)

	if is_instance_valid(_stats):
		_stats.stats_changed.connect(refresh)

	refresh()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	if visible:
		return
	visible = true
	refresh()
	visibility_toggled.emit(true)


func close() -> void:
	if not visible:
		return
	visible = false
	visibility_toggled.emit(false)


func refresh() -> void:
	if not is_instance_valid(_player):
		return
	_refresh_progression_and_stats()
	_refresh_equipment_slots()
	_refresh_bag_grid()
	_refresh_details()


func _build_attribute_rows() -> void:
	for child in attributes_box.get_children():
		child.queue_free()
	_attr_rows.clear()

	for attr in PlayerProgression.Attribute.values():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)

		var name_lbl := Label.new()
		name_lbl.custom_minimum_size = Vector2(54, 0)
		name_lbl.add_theme_font_size_override("font_size", 9)
		name_lbl.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
		row.add_child(name_lbl)

		var hint_lbl := Label.new()
		hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint_lbl.add_theme_font_size_override("font_size", 7)
		hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		hint_lbl.text = PlayerProgression.get_attribute_hint(attr)
		row.add_child(hint_lbl)

		var add_btn := Button.new()
		add_btn.text = "+"
		add_btn.focus_mode = Control.FOCUS_NONE
		add_btn.custom_minimum_size = Vector2(20, 16)
		add_btn.add_theme_font_size_override("font_size", 9)
		add_btn.pressed.connect(_on_add_attribute_pressed.bind(attr))
		row.add_child(add_btn)

		attributes_box.add_child(row)
		_attr_rows[attr] = {"name": name_lbl, "button": add_btn}


func _build_bag_grid() -> void:
	for child in bag_grid.get_children():
		child.queue_free()
	_bag_buttons.clear()

	var slot_count: int = _inventory.max_slots if is_instance_valid(_inventory) else 16
	for i in range(slot_count):
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(46, 28)
		btn.clip_text = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.expand_icon = true
		btn.add_theme_font_size_override("font_size", 7)
		btn.pressed.connect(_on_bag_slot_pressed.bind(i))
		bag_grid.add_child(btn)
		_bag_buttons.append(btn)


func _refresh_progression_and_stats() -> void:
	if is_instance_valid(_progression):
		var exp_left: int = maxi(0, _progression.exp_to_next_level - _progression.current_exp)
		header_prog_label.text = "LV %d  |  Next LV: %d EXP" % [
			_progression.level,
			exp_left,
		]
		ap_label.text = "AP: %d" % _progression.attribute_points
		ap_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.88, 0.35) if _progression.attribute_points > 0 else Color(0.75, 0.75, 0.78)
		)
		sp_label.text = "SP: %d (Skill Tree)" % _progression.skill_points

		for attr in PlayerProgression.Attribute.values():
			if _attr_rows.has(attr):
				var entry: Dictionary = _attr_rows[attr]
				var lbl: Label = entry["name"] as Label
				var btn: Button = entry["button"] as Button
				lbl.text = "%s: %d" % [PlayerProgression.get_attribute_label(attr), _progression.get_attribute(attr)]
				btn.disabled = (_progression.attribute_points <= 0)

	if is_instance_valid(_stats):
		var crit_pct: int = int(roundf(_stats.get_crit_chance() * 100.0))
		derived_stats_label.text = "HP %d/%d  ATK %d  DEF %d\nSPD %d  ASPD %.2fx  CRIT %d%%" % [
			_player.hp,
			_stats.get_max_hp(),
			_stats.get_attack_damage(),
			_stats.get_defense(),
			int(roundf(_stats.get_move_speed())),
			_stats.get_attack_speed(),
			crit_pct,
		]


func _refresh_equipment_slots() -> void:
	if not is_instance_valid(_equipment):
		return
	_update_equip_button(weapon_slot_btn, "WPN", ItemData.EquipSlot.WEAPON)
	_update_equip_button(armor_slot_btn, "ARM", ItemData.EquipSlot.ARMOR)
	_update_equip_button(accessory_slot_btn, "ACC", ItemData.EquipSlot.ACCESSORY)


func _update_equip_button(btn: Button, tag: String, slot: ItemData.EquipSlot) -> void:
	var item: ItemData = _equipment.get_equipped(slot)
	var is_selected: bool = (_selected_equip_slot == slot)
	if item != null:
		var display_icon := item.get_display_icon()
		btn.icon = display_icon
		btn.text = "" if display_icon != null else item.display_name.left(5)
		btn.tooltip_text = "%s: %s (Click to inspect / Unequip)" % [tag, item.display_name]
		btn.modulate = _rarity_color(item.rarity) if not is_selected else Color(1.25, 1.25, 1.0)
	else:
		btn.icon = null
		btn.text = tag
		btn.tooltip_text = "%s Slot (Empty)" % tag
		btn.modulate = Color(0.7, 0.7, 0.75)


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
	details_desc.text = item.description if not item.description.is_empty() else "No description."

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


func _on_add_attribute_pressed(attr: PlayerProgression.Attribute) -> void:
	if is_instance_valid(_progression):
		_progression.allocate_attribute(attr)


func _on_bag_slot_pressed(index: int) -> void:
	if not is_instance_valid(_inventory):
		return
	var slot_data: Dictionary = _inventory.get_slot(index)
	var item: ItemData = slot_data.get("item", null) as ItemData

	# Clicking an already-selected equippable bag item equips it immediately.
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
	if _selected_equip_slot == slot and _equipment.get_equipped(slot) != null:
		if is_instance_valid(_inventory) and _inventory.unequip_to_bag(slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			refresh()
			return

	_selected_equip_slot = slot
	_selected_bag_index = -1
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


func _on_progression_changed(_exp: int, _next_exp: int) -> void:
	if visible:
		refresh()


func _on_level_up(_new_level: int, _sp_gained: int, _ap_gained: int) -> void:
	if visible:
		refresh()


func _on_points_changed(_points: int) -> void:
	if visible:
		refresh()


func _on_equipment_changed(_slot: ItemData.EquipSlot, _new_item: ItemData, _old_item: ItemData) -> void:
	if visible:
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
