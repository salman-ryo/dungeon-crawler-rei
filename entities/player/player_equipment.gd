extends Node
class_name PlayerEquipment
## Manages equipped items per slot and syncs their StatModifiers with StatsComponent.

const StatsComponent = preload("res://components/stats_component.gd")
const ItemData = preload("res://items/item_data.gd")
const WeaponData = preload("res://items/weapon_data.gd")
const ShieldData = preload("res://items/shield_data.gd")

signal equipment_changed(slot: ItemData.EquipSlot, new_item: ItemData, old_item: ItemData)

var _stats: StatsComponent
var _equipped: Dictionary = {}
var _offhand_weapon: WeaponData = null


func setup(stats_component: StatsComponent) -> void:
	_stats = stats_component
	for slot in _equipped.keys():
		var item: ItemData = _equipped[slot] as ItemData
		if item != null and _stats != null:
			_stats.set_modifiers(_slot_source_key(slot), item.get_all_modifiers())
	if _offhand_weapon != null and _stats != null:
		_stats.set_modifiers(&"equip_offhand", _offhand_weapon.get_all_modifiers())


func equip(item: ItemData) -> ItemData:
	if item == null or item.slot == ItemData.EquipSlot.NONE:
		return null

	var slot: ItemData.EquipSlot = item.slot
	var previous_item: ItemData = _equipped.get(slot, null) as ItemData
	if previous_item == item:
		return null

	# Mutual exclusivity: equipping a Shield clears any off-hand weapon.
	if slot == ItemData.EquipSlot.SHIELD and _offhand_weapon != null:
		equip_offhand(null)

	_equipped[slot] = item
	if _stats != null:
		_stats.set_modifiers(_slot_source_key(slot), item.get_all_modifiers())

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


func get_equipped_shield() -> ShieldData:
	return get_equipped(ItemData.EquipSlot.SHIELD) as ShieldData


func has_shield_equipped() -> bool:
	return get_equipped_shield() != null and _offhand_weapon == null


func equip_offhand(weapon: WeaponData) -> WeaponData:
	if weapon != null and _equipped.has(ItemData.EquipSlot.SHIELD):
		unequip(ItemData.EquipSlot.SHIELD)
	var prev: WeaponData = _offhand_weapon
	_offhand_weapon = weapon
	if _stats != null:
		if weapon != null:
			_stats.set_modifiers(&"equip_offhand", weapon.get_all_modifiers())
		else:
			_stats.clear_modifiers(&"equip_offhand")
	equipment_changed.emit(ItemData.EquipSlot.SHIELD, weapon, prev)
	return prev


func get_offhand_weapon() -> WeaponData:
	return _offhand_weapon


func is_dual_wielding() -> bool:
	return get_equipped_weapon() != null and _offhand_weapon != null


func get_active_set_bonus_skills() -> Array[StringName]:
	var result: Array[StringName] = []
	var set_counts: Dictionary = {}
	for slot in _equipped.keys():
		var item: ItemData = _equipped[slot] as ItemData
		if item != null and item.set_id != &"":
			set_counts[item.set_id] = int(set_counts.get(item.set_id, 0)) + 1

	# Full matching set (e.g. >= 2 pieces: armor + accessory/weapon) activates set bonus skills.
	if int(set_counts.get(&"poison_set", 0)) >= 2:
		result.append(&"poison_orbs")
	if int(set_counts.get(&"storm_set", 0)) >= 2:
		result.append(&"chain_lightning")
	return result


func _slot_source_key(slot: ItemData.EquipSlot) -> StringName:
	match slot:
		ItemData.EquipSlot.WEAPON:
			return &"equip_weapon"
		ItemData.EquipSlot.ARMOR:
			return &"equip_armor"
		ItemData.EquipSlot.ACCESSORY:
			return &"equip_accessory"
		ItemData.EquipSlot.SHIELD:
			return &"equip_shield"
	return &"equip_other"


func export_save_data() -> Dictionary:
	var equipped_data: Dictionary = {}
	for slot in _equipped.keys():
		var item: ItemData = _equipped[slot] as ItemData
		if item != null:
			var entry: Dictionary = {
				"item_id": String(item.id),
				"path": item.resource_path,
			}
			if item is WeaponData:
				var imbue_dict: Dictionary = (item as WeaponData).export_imbue_data()
				if not imbue_dict.is_empty():
					entry["imbue"] = imbue_dict
			equipped_data[str(int(slot))] = entry
	var offhand_data: Dictionary = {}
	if _offhand_weapon != null:
		offhand_data = {
			"item_id": String(_offhand_weapon.id),
			"path": _offhand_weapon.resource_path,
		}
		var off_imbue: Dictionary = _offhand_weapon.export_imbue_data()
		if not off_imbue.is_empty():
			offhand_data["imbue"] = off_imbue
	return {
		"equipped": equipped_data,
		"offhand": offhand_data,
	}


func import_save_data(data: Dictionary) -> void:
	var qm := get_node_or_null("/root/QuestManager")
	var slots_to_clear: Array[int] = [
		ItemData.EquipSlot.WEAPON,
		ItemData.EquipSlot.ARMOR,
		ItemData.EquipSlot.ACCESSORY,
		ItemData.EquipSlot.SHIELD,
	]
	for slot in slots_to_clear:
		if _equipped.has(slot):
			unequip(slot as ItemData.EquipSlot)
	if _offhand_weapon != null:
		equip_offhand(null)

	var eq_dict: Dictionary = data.get("equipped", {})
	for slot_key in eq_dict.keys():
		var entry: Dictionary = eq_dict[slot_key]
		var item: ItemData = _resolve_saved_item(entry, qm)
		if item != null:
			equip(item)

	var offhand_dict: Dictionary = data.get("offhand", {})
	if not offhand_dict.is_empty():
		var off_item: WeaponData = _resolve_saved_item(offhand_dict, qm) as WeaponData
		if off_item != null:
			equip_offhand(off_item)


func _resolve_saved_item(entry: Dictionary, qm: Node) -> ItemData:
	var base: ItemData = null
	var path_str: String = String(entry.get("path", ""))
	if not path_str.is_empty() and ResourceLoader.exists(path_str):
		base = load(path_str) as ItemData
	if base == null:
		var item_id := StringName(String(entry.get("item_id", "")))
		if item_id != &"" and is_instance_valid(qm) and qm.has_method("find_item_by_id"):
			base = qm.find_item_by_id(item_id) as ItemData
	if base != null and base is WeaponData and entry.has("imbue"):
		var imbue_dict: Dictionary = entry.get("imbue", {})
		if not imbue_dict.is_empty():
			var copy: WeaponData = base.duplicate(true) as WeaponData
			copy.resource_path = base.resource_path
			copy.apply_imbue_data(imbue_dict)
			return copy
	return base
