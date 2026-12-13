extends Node
class_name PlayerEquipment
## Manages equipped items per slot and syncs their StatModifiers with StatsComponent.

const StatsComponent = preload("res://scripts/components/stats_component.gd")
const ItemData = preload("res://scripts/items/item_data.gd")
const WeaponData = preload("res://scripts/items/weapon_data.gd")

signal equipment_changed(slot: ItemData.EquipSlot, new_item: ItemData, old_item: ItemData)

var _stats: StatsComponent
var _equipped: Dictionary = {}


func setup(stats_component: StatsComponent) -> void:
	_stats = stats_component
	for slot in _equipped.keys():
		var item: ItemData = _equipped[slot] as ItemData
		if item != null and _stats != null:
			_stats.set_modifiers(_slot_source_key(slot), item.stat_modifiers)


func equip(item: ItemData) -> ItemData:
	if item == null or item.slot == ItemData.EquipSlot.NONE:
		return null

	var slot: ItemData.EquipSlot = item.slot
	var previous_item: ItemData = _equipped.get(slot, null) as ItemData
	if previous_item == item:
		return null

	_equipped[slot] = item
	if _stats != null:
		_stats.set_modifiers(_slot_source_key(slot), item.stat_modifiers)

	equipment_changed.emit(slot, item, previous_item)
	return previous_item


func unequip(slot: ItemData.EquipSlot) -> ItemData:
	if not _equipped.has(slot):
		return null

	var previous_item: ItemData = _equipped[slot] as ItemData
	_equipped.erase(slot)
	if _stats != null:
		_stats.clear_modifiers(_slot_source_key(slot))

	equipment_changed.emit(slot, null, previous_item)
	return previous_item


func get_equipped(slot: ItemData.EquipSlot) -> ItemData:
	return _equipped.get(slot, null) as ItemData


func get_equipped_weapon() -> WeaponData:
	return get_equipped(ItemData.EquipSlot.WEAPON) as WeaponData


func _slot_source_key(slot: ItemData.EquipSlot) -> StringName:
	match slot:
		ItemData.EquipSlot.WEAPON:
			return &"equip_weapon"
		ItemData.EquipSlot.ARMOR:
			return &"equip_armor"
		ItemData.EquipSlot.ACCESSORY:
			return &"equip_accessory"
	return &"equip_other"
