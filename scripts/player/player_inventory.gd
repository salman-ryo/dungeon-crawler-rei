extends Node
class_name PlayerInventory
## Fixed-slot player inventory supporting item stacking, swapping, and equipping to PlayerEquipment.

const ItemData = preload("res://scripts/items/item_data.gd")
const PlayerEquipment = preload("res://scripts/player/player_equipment.gd")

signal inventory_changed

@export var max_slots: int = 16

var _slots: Array[Dictionary] = []
var _equipment: PlayerEquipment = null


func _ready() -> void:
	_ensure_slot_capacity()


func setup(equipment_node: PlayerEquipment) -> void:
	_equipment = equipment_node
	_ensure_slot_capacity()
	inventory_changed.emit()


func get_slots() -> Array[Dictionary]:
	_ensure_slot_capacity()
	return _slots


func get_slot(index: int) -> Dictionary:
	_ensure_slot_capacity()
	if index < 0 or index >= _slots.size():
		return {"item": null, "quantity": 0}
	return _slots[index]


func add_item(item: ItemData, quantity: int = 1) -> int:
	if item == null or quantity <= 0:
		return quantity

	_ensure_slot_capacity()
	var remaining: int = quantity
	var stack_cap: int = maxi(1, item.max_stack)

	if stack_cap > 1:
		for i in range(_slots.size()):
			var slot_data: Dictionary = _slots[i]
			var slot_item: ItemData = slot_data.get("item", null) as ItemData
			if slot_item == item:
				var current_qty: int = int(slot_data.get("quantity", 0))
				if current_qty < stack_cap:
					var add_now: int = mini(remaining, stack_cap - current_qty)
					slot_data["quantity"] = current_qty + add_now
					remaining -= add_now
					if remaining <= 0:
						inventory_changed.emit()
						_notify_quest_item_collected(item, quantity)
						return 0

	for i in range(_slots.size()):
		if _slots[i].get("item", null) == null:
			var add_now: int = mini(remaining, stack_cap)
			_slots[i] = {"item": item, "quantity": add_now}
			remaining -= add_now
			if remaining <= 0:
				inventory_changed.emit()
				_notify_quest_item_collected(item, quantity)
				return 0

	if remaining != quantity:
		inventory_changed.emit()
		_notify_quest_item_collected(item, quantity - remaining)
	return remaining


func remove_item(slot_index: int, quantity: int = 1) -> bool:
	_ensure_slot_capacity()
	if slot_index < 0 or slot_index >= _slots.size() or quantity <= 0:
		return false
	var slot_data: Dictionary = _slots[slot_index]
	if slot_data.get("item", null) == null:
		return false

	var current_qty: int = int(slot_data.get("quantity", 0))
	var next_qty: int = current_qty - quantity
	if next_qty <= 0:
		_slots[slot_index] = {"item": null, "quantity": 0}
	else:
		slot_data["quantity"] = next_qty
	inventory_changed.emit()
	return true


func swap_slots(from_index: int, to_index: int) -> void:
	_ensure_slot_capacity()
	if from_index < 0 or from_index >= _slots.size():
		return
	if to_index < 0 or to_index >= _slots.size() or from_index == to_index:
		return

	var tmp: Dictionary = _slots[from_index]
	_slots[from_index] = _slots[to_index]
	_slots[to_index] = tmp
	inventory_changed.emit()


func equip_from_slot(slot_index: int) -> bool:
	_ensure_slot_capacity()
	if not is_instance_valid(_equipment) or slot_index < 0 or slot_index >= _slots.size():
		return false

	var slot_data: Dictionary = _slots[slot_index]
	var item: ItemData = slot_data.get("item", null) as ItemData
	if item == null or item.slot == ItemData.EquipSlot.NONE:
		return false

	var current_equipped: ItemData = _equipment.get_equipped(item.slot)
	if current_equipped == item:
		return false

	var previous_item: ItemData = _equipment.equip(item)
	if previous_item != null:
		_slots[slot_index] = {"item": previous_item, "quantity": 1}
	else:
		_slots[slot_index] = {"item": null, "quantity": 0}

	inventory_changed.emit()
	return true


func unequip_to_bag(equip_slot: ItemData.EquipSlot) -> bool:
	_ensure_slot_capacity()
	if not is_instance_valid(_equipment):
		return false

	var equipped_item: ItemData = _equipment.get_equipped(equip_slot)
	if equipped_item == null:
		return false

	var empty_idx: int = _find_first_empty_slot()
	if empty_idx == -1:
		return false

	var removed: ItemData = _equipment.unequip(equip_slot)
	if removed == null:
		return false

	_slots[empty_idx] = {"item": removed, "quantity": 1}
	inventory_changed.emit()
	return true


func has_empty_slot() -> bool:
	return _find_first_empty_slot() != -1


func get_item_count(item_id: StringName) -> int:
	if item_id == &"":
		return 0
	_ensure_slot_capacity()
	var total: int = 0
	for slot_data in _slots:
		var item: ItemData = slot_data.get("item", null) as ItemData
		if item != null and item.id == item_id:
			total += int(slot_data.get("quantity", 0))
	return total


func consume_item(item_id: StringName, count: int = 1) -> bool:
	if item_id == &"" or count <= 0:
		return false
	if get_item_count(item_id) < count:
		return false
	var remaining: int = count
	for i in range(_slots.size()):
		var slot_data: Dictionary = _slots[i]
		var item: ItemData = slot_data.get("item", null) as ItemData
		if item == null or item.id != item_id:
			continue
		var qty: int = int(slot_data.get("quantity", 0))
		var take: int = mini(remaining, qty)
		var next_qty: int = qty - take
		if next_qty <= 0:
			_slots[i] = {"item": null, "quantity": 0}
		else:
			slot_data["quantity"] = next_qty
		remaining -= take
		if remaining <= 0:
			break
	inventory_changed.emit()
	return true


func _find_first_empty_slot() -> int:
	_ensure_slot_capacity()
	for i in range(_slots.size()):
		if _slots[i].get("item", null) == null:
			return i
	return -1


func _ensure_slot_capacity() -> void:
	var target_size: int = maxi(1, max_slots)
	while _slots.size() < target_size:
		_slots.append({"item": null, "quantity": 0})
	if _slots.size() > target_size:
		_slots.resize(target_size)


func _notify_quest_item_collected(item: ItemData, count: int) -> void:
	if item == null or item.id == &"" or count <= 0:
		return
	var qm := get_node_or_null("/root/QuestManager")
	if is_instance_valid(qm) and qm.has_method("report_item_collected"):
		qm.report_item_collected(item.id, count)
