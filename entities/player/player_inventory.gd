extends Node
class_name PlayerInventory
## Fixed-slot player inventory supporting item stacking, swapping, and equipping to PlayerEquipment.

const ItemData = preload("res://items/item_data.gd")
const BaitData = preload("res://items/bait_data.gd")
const FishData = preload("res://items/fish_data.gd")
const PlayerEquipment = preload("res://entities/player/player_equipment.gd")
const StatsComponent = preload("res://components/stats_component.gd")

const QUICK_POTION_SLOT_COUNT: int = 2

signal inventory_changed
signal weight_changed(current_weight: float, max_weight: float)
signal bait_changed(bait_id: StringName)
signal quick_potions_changed

@export var max_slots: int = 16

var equipped_bait_id: StringName = &""
var quick_potion_ids: Array[StringName] = [&"", &""]
var _slots: Array[Dictionary] = []
var _equipment: PlayerEquipment = null
var _stats: StatsComponent = null


func _ready() -> void:
	_ensure_slot_capacity()
	if not inventory_changed.is_connected(_emit_weight_changed):
		inventory_changed.connect(_emit_weight_changed)


func setup(equipment_node: PlayerEquipment, stats_node: StatsComponent = null) -> void:
	_equipment = equipment_node
	_stats = stats_node
	if is_instance_valid(_equipment) and not _equipment.equipment_changed.is_connected(_on_equipment_or_stats_changed):
		_equipment.equipment_changed.connect(_on_equipment_or_stats_changed)
	if is_instance_valid(_stats) and not _stats.stats_changed.is_connected(_emit_weight_changed):
		_stats.stats_changed.connect(_emit_weight_changed)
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


func can_accept_item(item: ItemData, _quantity: int = 1) -> bool:
	if item == null:
		return false
	_ensure_slot_capacity()
	var stack_cap: int = maxi(1, item.max_stack)
	if stack_cap > 1:
		for slot_data in _slots:
			var slot_item: ItemData = slot_data.get("item", null) as ItemData
			if _can_stack_together(slot_item, item) and int(slot_data.get("quantity", 0)) < stack_cap:
				return true
	for slot_data in _slots:
		if slot_data.get("item", null) == null:
			return true
	return false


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
			if _can_stack_together(slot_item, item):
				var current_qty: int = int(slot_data.get("quantity", 0))
				if current_qty < stack_cap:
					var add_now: int = mini(remaining, stack_cap - current_qty)
					slot_data["quantity"] = current_qty + add_now
					remaining -= add_now
					if remaining <= 0:
						inventory_changed.emit()
						_notify_quest_item_collected(item, quantity)
						_try_auto_assign_quick_potion(item)
						return 0

	for i in range(_slots.size()):
		if _slots[i].get("item", null) == null:
			var add_now: int = mini(remaining, stack_cap)
			_slots[i] = {"item": item, "quantity": add_now}
			remaining -= add_now
			if remaining <= 0:
				inventory_changed.emit()
				_notify_quest_item_collected(item, quantity)
				_try_auto_assign_quick_potion(item)
				return 0

	if remaining != quantity:
		inventory_changed.emit()
		_notify_quest_item_collected(item, quantity - remaining)
		_try_auto_assign_quick_potion(item)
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
	# Dual Wield: if a 1H weapon is already in Main-Hand and Dual Wield is unlocked,
	# equipping another 1H weapon puts it in the Off-Hand slot automatically.
	if item.slot == ItemData.EquipSlot.WEAPON and item is WeaponData and (item as WeaponData).is_one_handed:
		var owner_node := _equipment.get_parent()
		var skills_node = owner_node.get("skills") if is_instance_valid(owner_node) else null
		var has_dw: bool = is_instance_valid(skills_node) and skills_node.has_method("is_unlocked") and skills_node.is_unlocked(&"dual_wield")
		if has_dw and current_equipped != null and current_equipped is WeaponData and (current_equipped as WeaponData).is_one_handed and not _equipment.has_shield_equipped() and _equipment.get_offhand_weapon() == null:
			var prev_off: WeaponData = _equipment.equip_offhand(item as WeaponData)
			if prev_off != null:
				_slots[slot_index] = {"item": prev_off, "quantity": 1}
			else:
				_slots[slot_index] = {"item": null, "quantity": 0}
			inventory_changed.emit()
			return true

	if current_equipped == item:
		return false

	# Mutual exclusivity swap: equipping a Shield over an off-hand weapon returns the off-hand weapon to bag.
	var displaced_offhand: ItemData = null
	if item.slot == ItemData.EquipSlot.SHIELD and _equipment.get_offhand_weapon() != null:
		displaced_offhand = _equipment.equip_offhand(null)

	var previous_item: ItemData = _equipment.equip(item)
	var return_item: ItemData = previous_item if previous_item != null else displaced_offhand
	if return_item != null:
		_slots[slot_index] = {"item": return_item, "quantity": 1}
	else:
		_slots[slot_index] = {"item": null, "quantity": 0}

	inventory_changed.emit()
	return true


func equip_offhand_from_slot(slot_index: int) -> bool:
	_ensure_slot_capacity()
	if not is_instance_valid(_equipment) or slot_index < 0 or slot_index >= _slots.size():
		return false
	var slot_data: Dictionary = _slots[slot_index]
	var item: ItemData = slot_data.get("item", null) as ItemData
	if item == null or not (item is WeaponData) or not (item as WeaponData).is_one_handed:
		return false
	# Capture any equipped Shield before equip_offhand clears it so it swaps safely back to the bag.
	var prev_shield: ItemData = _equipment.get_equipped_shield()
	var prev_off: WeaponData = _equipment.equip_offhand(item as WeaponData)
	var return_item: ItemData = prev_off if prev_off != null else prev_shield
	if return_item != null:
		_slots[slot_index] = {"item": return_item, "quantity": 1}
	else:
		_slots[slot_index] = {"item": null, "quantity": 0}
	inventory_changed.emit()
	return true


func unequip_to_bag(equip_slot: ItemData.EquipSlot) -> bool:
	_ensure_slot_capacity()
	if not is_instance_valid(_equipment):
		return false

	var equipped_item: ItemData = _equipment.get_equipped(equip_slot)
	if equipped_item == null and equip_slot == ItemData.EquipSlot.SHIELD and _equipment.get_offhand_weapon() != null:
		var off_w: WeaponData = _equipment.get_offhand_weapon()
		if add_item(off_w, 1) > 0:
			return false
		_equipment.equip_offhand(null)
		inventory_changed.emit()
		return true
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


func find_first_slot_by_id(item_id: StringName) -> int:
	if item_id == &"":
		return -1
	_ensure_slot_capacity()
	for i in range(_slots.size()):
		var it: ItemData = _slots[i].get("item", null) as ItemData
		if it != null and it.id == item_id and int(_slots[i].get("quantity", 0)) > 0:
			return i
	return -1


func get_quick_potion_id(quick_index: int) -> StringName:
	if quick_index < 0 or quick_index >= QUICK_POTION_SLOT_COUNT:
		return &""
	return quick_potion_ids[quick_index]


func set_quick_potion(quick_index: int, item_id: StringName) -> void:
	if quick_index < 0 or quick_index >= QUICK_POTION_SLOT_COUNT:
		return
	while quick_potion_ids.size() < QUICK_POTION_SLOT_COUNT:
		quick_potion_ids.append(&"")
	if item_id != &"":
		for i in range(QUICK_POTION_SLOT_COUNT):
			if i != quick_index and quick_potion_ids[i] == item_id:
				quick_potion_ids[i] = &""
	quick_potion_ids[quick_index] = item_id
	quick_potions_changed.emit()


func get_quick_potion_item(quick_index: int) -> ItemData:
	var item_id: StringName = get_quick_potion_id(quick_index)
	if item_id == &"":
		return null
	var idx: int = find_first_slot_by_id(item_id)
	if idx >= 0:
		return _slots[idx].get("item", null) as ItemData
	var qm := get_node_or_null("/root/QuestManager")
	if is_instance_valid(qm) and qm.has_method("find_item_by_id"):
		return qm.call("find_item_by_id", item_id) as ItemData
	return null


func get_quick_potion_count(quick_index: int) -> int:
	var item_id: StringName = get_quick_potion_id(quick_index)
	if item_id == &"":
		return 0
	return get_item_count(item_id)


func _try_auto_assign_quick_potion(item: ItemData) -> void:
	if item == null or item.id == &"" or not item.is_usable_consumable() or (item is FishData):
		return
	while quick_potion_ids.size() < QUICK_POTION_SLOT_COUNT:
		quick_potion_ids.append(&"")
	if item.id in quick_potion_ids:
		return
	var prefer_slot: int = 0 if (item.restore_hp > 0 or item.restore_hp_over_time > 0) else 1
	if quick_potion_ids[prefer_slot] == &"":
		set_quick_potion(prefer_slot, item.id)
	elif quick_potion_ids[1 - prefer_slot] == &"":
		set_quick_potion(1 - prefer_slot, item.id)


func _can_stack_together(a: ItemData, b: ItemData) -> bool:
	if a == null or b == null:
		return false
	if a == b:
		return true
	if a.id != &"" and a.id == b.id and a.get_effective_category() != ItemData.ItemCategory.EQUIPMENT:
		return true
	return false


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


func get_bag_weight() -> float:
	_ensure_slot_capacity()
	var total: float = 0.0
	for slot_data in _slots:
		var item: ItemData = slot_data.get("item", null) as ItemData
		if item != null:
			var qty: int = maxi(0, int(slot_data.get("quantity", 0)))
			total += item.get_unit_weight() * float(qty)
	return total


func get_equipped_weight() -> float:
	if not is_instance_valid(_equipment):
		return 0.0
	var total: float = 0.0
	for slot in [ItemData.EquipSlot.WEAPON, ItemData.EquipSlot.ARMOR, ItemData.EquipSlot.ACCESSORY]:
		var item: ItemData = _equipment.get_equipped(slot)
		if item != null:
			total += item.get_unit_weight()
	var offhand := _equipment.get_offhand_weapon()
	if offhand != null:
		total += offhand.get_unit_weight()
	return total


func get_total_weight() -> float:
	return get_bag_weight() + get_equipped_weight()


func get_max_weight() -> float:
	if is_instance_valid(_stats):
		return _stats.get_max_weight()
	return 50.0


func get_weight_ratio() -> float:
	return get_total_weight() / maxf(1.0, get_max_weight())


func is_overweight() -> bool:
	return get_total_weight() > get_max_weight()


func get_weight_move_speed_multiplier() -> float:
	var ratio: float = get_weight_ratio()
	if ratio <= 1.0:
		return 1.0
	var excess: float = ratio - 1.0
	return clampf(1.0 - excess, 0.25, 1.0)


func _on_equipment_or_stats_changed(_slot: ItemData.EquipSlot, _new_item: ItemData, _old_item: ItemData) -> void:
	_emit_weight_changed()


func set_equipped_bait(bait_id: StringName) -> void:
	if bait_id != &"" and get_item_count(bait_id) <= 0:
		bait_id = &""
	if equipped_bait_id == bait_id:
		return
	equipped_bait_id = bait_id
	bait_changed.emit(equipped_bait_id)


func get_equipped_bait_item() -> BaitData:
	if equipped_bait_id == &"":
		return null
	_ensure_slot_capacity()
	for slot_data in _slots:
		var item: Variant = slot_data.get("item", null)
		if item is BaitData and (item as BaitData).id == equipped_bait_id and int(slot_data.get("quantity", 0)) > 0:
			return item as BaitData
	equipped_bait_id = &""
	return null


func get_equipped_bait_count() -> int:
	if equipped_bait_id == &"":
		return 0
	return get_item_count(equipped_bait_id)


func get_available_baits() -> Array[Dictionary]:
	_ensure_slot_capacity()
	var seen: Dictionary = {}
	var out: Array[Dictionary] = []
	for slot_data in _slots:
		var item: Variant = slot_data.get("item", null)
		var qty: int = int(slot_data.get("quantity", 0))
		if item is BaitData and qty > 0:
			var b := item as BaitData
			if seen.has(b.id):
				var idx: int = int(seen[b.id])
				out[idx]["quantity"] = int(out[idx]["quantity"]) + qty
			else:
				seen[b.id] = out.size()
				out.append({"item": b, "quantity": qty})
	return out


func cycle_equipped_bait(step: int = 1) -> BaitData:
	var baits := get_available_baits()
	if baits.is_empty():
		set_equipped_bait(&"")
		return null
	# Order: [&"" (None), bait_0, bait_1, ...]
	var ids: Array[StringName] = [&""]
	for entry in baits:
		var b := entry["item"] as BaitData
		ids.append(b.id)
	var cur_idx: int = ids.find(equipped_bait_id)
	if cur_idx < 0:
		cur_idx = 0
	var next_idx: int = (cur_idx + step) % ids.size()
	if next_idx < 0:
		next_idx += ids.size()
	set_equipped_bait(ids[next_idx])
	return get_equipped_bait_item()


func consume_equipped_bait() -> BaitData:
	var bait := get_equipped_bait_item()
	if bait == null:
		return null
	if consume_item(bait.id, 1):
		if get_item_count(bait.id) <= 0:
			equipped_bait_id = &""
			bait_changed.emit(&"")
		return bait
	return null


func _emit_weight_changed() -> void:
	weight_changed.emit(get_total_weight(), get_max_weight())


func export_save_data() -> Dictionary:
	_ensure_slot_capacity()
	var serialized: Array[Dictionary] = []
	for i in range(_slots.size()):
		var slot_data: Dictionary = _slots[i]
		var item: ItemData = slot_data.get("item", null) as ItemData
		var qty: int = int(slot_data.get("quantity", 0))
		if item != null and qty > 0:
			var entry: Dictionary = {
				"index": i,
				"item_id": String(item.id),
				"path": item.resource_path,
				"quantity": qty,
			}
			if item.has_method("export_imbue_data"):
				var imbue_dict: Dictionary = item.export_imbue_data()
				if not imbue_dict.is_empty():
					entry["imbue"] = imbue_dict
			serialized.append(entry)
	var saved_qp: Array[String] = []
	for qp in quick_potion_ids:
		saved_qp.append(String(qp))
	return {
		"max_slots": max_slots,
		"equipped_bait_id": String(equipped_bait_id),
		"quick_potion_ids": saved_qp,
		"slots": serialized,
	}


func import_save_data(data: Dictionary) -> void:
	max_slots = maxi(1, int(data.get("max_slots", max_slots)))
	equipped_bait_id = StringName(String(data.get("equipped_bait_id", "")))
	quick_potion_ids = [&"", &""]
	var saved_qp: Variant = data.get("quick_potion_ids", [])
	if saved_qp is Array:
		for i in range(mini(QUICK_POTION_SLOT_COUNT, (saved_qp as Array).size())):
			quick_potion_ids[i] = StringName(String((saved_qp as Array)[i]))
	_slots.clear()
	_ensure_slot_capacity()

	var qm := get_node_or_null("/root/QuestManager")
	var saved_slots: Array = data.get("slots", [])
	for entry in saved_slots:
		if not (entry is Dictionary):
			continue
		var idx: int = int(entry.get("index", -1))
		var qty: int = int(entry.get("quantity", 0))
		if idx < 0 or idx >= max_slots or qty <= 0:
			continue
		var item: ItemData = null
		var path_str: String = String(entry.get("path", ""))
		if not path_str.is_empty() and ResourceLoader.exists(path_str):
			item = load(path_str) as ItemData
		if item == null and is_instance_valid(qm) and qm.has_method("find_item_by_id"):
			item = qm.find_item_by_id(StringName(String(entry.get("item_id", "")))) as ItemData
		if item != null and item.has_method("apply_imbue_data") and entry.has("imbue"):
			var imbue_dict: Dictionary = entry.get("imbue", {})
			if not imbue_dict.is_empty():
				var copy: ItemData = item.duplicate(true) as ItemData
				copy.resource_path = item.resource_path
				copy.apply_imbue_data(imbue_dict)
				item = copy
		if item != null:
			_slots[idx] = {"item": item, "quantity": qty}

	if equipped_bait_id != &"" and get_item_count(equipped_bait_id) <= 0:
		equipped_bait_id = &""
	bait_changed.emit(equipped_bait_id)
	quick_potions_changed.emit()
	inventory_changed.emit()
