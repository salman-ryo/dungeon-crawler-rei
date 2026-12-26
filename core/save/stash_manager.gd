extends Node
## Global StashManager autoload holding the player's safe Town Chest inventory.
## Items stored here survive dungeon deaths and are serialized by SaveManager.

const ItemDataScript = preload("res://items/item_data.gd")
const WeaponDataScript = preload("res://items/weapon_data.gd")
const PlayerInventoryScript = preload("res://entities/player/player_inventory.gd")

const SLOTS_PER_PAGE: int = 48
const INITIAL_UNLOCKED_PER_PAGE: int = 24 # Half unlocked initially; other half paid with gold later.
const MAX_PAGES: int = 4
const DEFAULT_UNLOCKED_SLOTS: int = 24
const MAX_SLOTS: int = SLOTS_PER_PAGE * MAX_PAGES
const UPGRADE_STEP: int = 8
## Temporary testing flag: unlocks multiple stash pages immediately so test gear fits cleanly.
const DEV_UNLOCK_ALL_PAGES: bool = true

signal stash_changed
signal capacity_changed(unlocked_slots: int, max_slots: int)

var unlocked_slots: int = DEFAULT_UNLOCKED_SLOTS
var unlocked_pages: int = 1
var page_unlocked_slots: Array[int] = [INITIAL_UNLOCKED_PER_PAGE, 0, 0, 0]
var _slots: Array[Dictionary] = []


func _ready() -> void:
	if DEV_UNLOCK_ALL_PAGES:
		unlocked_pages = MAX_PAGES
		page_unlocked_slots = [SLOTS_PER_PAGE, SLOTS_PER_PAGE, SLOTS_PER_PAGE, SLOTS_PER_PAGE]
		unlocked_slots = MAX_SLOTS
	_ensure_slot_capacity()


func get_slots() -> Array[Dictionary]:
	_ensure_slot_capacity()
	return _slots


func get_slot(index: int) -> Dictionary:
	_ensure_slot_capacity()
	if index < 0 or index >= _slots.size():
		return {"item": null, "quantity": 0}
	return _slots[index]


func is_slot_unlocked(index: int) -> bool:
	if index < 0 or index >= MAX_SLOTS:
		return false
	var page: int = index / SLOTS_PER_PAGE
	var local_idx: int = index % SLOTS_PER_PAGE
	if page < 0 or page >= page_unlocked_slots.size():
		return false
	return page < unlocked_pages and local_idx < page_unlocked_slots[page]


func is_page_unlocked(page_index: int) -> bool:
	return page_index >= 0 and page_index < unlocked_pages


func get_page_slot_range(page_index: int) -> Vector2i:
	var start: int = clampi(page_index, 0, MAX_PAGES - 1) * SLOTS_PER_PAGE
	return Vector2i(start, start + SLOTS_PER_PAGE)


func get_page_unlocked_count(page_index: int) -> int:
	if page_index < 0 or page_index >= page_unlocked_slots.size():
		return 0
	return page_unlocked_slots[page_index]


func get_page_used_count(page_index: int) -> int:
	_ensure_slot_capacity()
	var rng: Vector2i = get_page_slot_range(page_index)
	var count: int = 0
	for i in range(rng.x, rng.y):
		if i < _slots.size() and _slots[i].get("item", null) != null:
			count += 1
	return count


func get_slot_unlock_cost(page_index: int) -> int:
	return 250 * (page_index + 1)


func get_next_page_unlock_cost() -> int:
	return 500 * maxi(1, unlocked_pages)


func unlock_page_slots(page_index: int, gold_source: Node = null) -> bool:
	if not is_page_unlocked(page_index):
		return false
	if page_unlocked_slots[page_index] >= SLOTS_PER_PAGE:
		return false
	var cost: int = get_slot_unlock_cost(page_index)
	if is_instance_valid(gold_source) and gold_source.has_method("spend_gold"):
		if not gold_source.spend_gold(cost):
			return false
	page_unlocked_slots[page_index] = SLOTS_PER_PAGE
	_recalc_total_unlocked()
	capacity_changed.emit(unlocked_slots, MAX_SLOTS)
	stash_changed.emit()
	return true


func unlock_next_page(gold_source: Node = null) -> bool:
	if unlocked_pages >= MAX_PAGES:
		return false
	var cost: int = get_next_page_unlock_cost()
	if is_instance_valid(gold_source) and gold_source.has_method("spend_gold"):
		if not gold_source.spend_gold(cost):
			return false
	page_unlocked_slots[unlocked_pages] = INITIAL_UNLOCKED_PER_PAGE
	unlocked_pages += 1
	_recalc_total_unlocked()
	capacity_changed.emit(unlocked_slots, MAX_SLOTS)
	stash_changed.emit()
	return true


func _recalc_total_unlocked() -> void:
	var total: int = 0
	for p in range(mini(unlocked_pages, page_unlocked_slots.size())):
		total += page_unlocked_slots[p]
	unlocked_slots = clampi(total, 0, MAX_SLOTS)


func get_used_slot_count() -> int:
	_ensure_slot_capacity()
	var count: int = 0
	for i in range(unlocked_slots):
		if _slots[i].get("item", null) != null:
			count += 1
	return count


func get_max_slots() -> int:
	return MAX_SLOTS


func unlock_more_slots(amount: int = UPGRADE_STEP) -> int:
	var prev: int = unlocked_slots
	unlocked_slots = clampi(unlocked_slots + maxi(0, amount), DEFAULT_UNLOCKED_SLOTS, MAX_SLOTS)
	if unlocked_slots != prev:
		capacity_changed.emit(unlocked_slots, MAX_SLOTS)
		stash_changed.emit()
	return unlocked_slots - prev


func add_item(item: ItemDataScript, quantity: int = 1) -> int:
	if item == null or quantity <= 0:
		return quantity

	_ensure_slot_capacity()
	var remaining: int = quantity
	var stack_cap: int = maxi(1, item.max_stack)

	if stack_cap > 1:
		for i in range(unlocked_slots):
			var slot_data: Dictionary = _slots[i]
			if slot_data.get("item", null) == item:
				var current_qty: int = int(slot_data.get("quantity", 0))
				if current_qty < stack_cap:
					var add_now: int = mini(remaining, stack_cap - current_qty)
					slot_data["quantity"] = current_qty + add_now
					remaining -= add_now
					if remaining <= 0:
						stash_changed.emit()
						return 0

	for i in range(unlocked_slots):
		if _slots[i].get("item", null) == null:
			var add_now: int = mini(remaining, stack_cap)
			_slots[i] = {"item": item, "quantity": add_now}
			remaining -= add_now
			if remaining <= 0:
				stash_changed.emit()
				return 0

	if remaining != quantity:
		stash_changed.emit()
	return remaining


func remove_item(slot_index: int, quantity: int = 1) -> bool:
	_ensure_slot_capacity()
	if not is_slot_unlocked(slot_index) or quantity <= 0:
		return false
	var slot_data: Dictionary = _slots[slot_index]
	if slot_data.get("item", null) == null:
		return false

	var next_qty: int = int(slot_data.get("quantity", 0)) - quantity
	if next_qty <= 0:
		_slots[slot_index] = {"item": null, "quantity": 0}
	else:
		slot_data["quantity"] = next_qty
	stash_changed.emit()
	return true


func swap_slots(from_index: int, to_index: int) -> void:
	_ensure_slot_capacity()
	if not is_slot_unlocked(from_index) or not is_slot_unlocked(to_index) or from_index == to_index:
		return

	var a: Dictionary = _slots[from_index]
	var b: Dictionary = _slots[to_index]
	var item_a: ItemDataScript = a.get("item", null) as ItemDataScript
	var item_b: ItemDataScript = b.get("item", null) as ItemDataScript

	# Merge stacks when dragging identical stackable items together.
	if item_a != null and item_a == item_b and item_a.max_stack > 1:
		var qty_a: int = int(a.get("quantity", 0))
		var qty_b: int = int(b.get("quantity", 0))
		var space: int = item_a.max_stack - qty_b
		if space > 0:
			var move_qty: int = mini(qty_a, space)
			b["quantity"] = qty_b + move_qty
			if qty_a - move_qty <= 0:
				_slots[from_index] = {"item": null, "quantity": 0}
			else:
				a["quantity"] = qty_a - move_qty
			stash_changed.emit()
			return

	_slots[from_index] = b
	_slots[to_index] = a
	stash_changed.emit()


## Transfers a bag slot into the chest (smart-stacking first, then first empty unlocked slot).
## Returns the number of items moved.
func transfer_from_bag(inv: PlayerInventoryScript, bag_index: int, target_stash_index: int = -1, amount: int = -1) -> int:
	if not is_instance_valid(inv):
		return 0
	var bag_slot: Dictionary = inv.get_slot(bag_index)
	var item: ItemDataScript = bag_slot.get("item", null) as ItemDataScript
	var qty: int = int(bag_slot.get("quantity", 0))
	if item == null or qty <= 0:
		return 0

	var move_amount: int = qty if amount <= 0 else clampi(amount, 1, qty)
	_ensure_slot_capacity()

	# Specific target slot requested (e.g., drag-and-drop onto a chest cell).
	if target_stash_index >= 0:
		if not is_slot_unlocked(target_stash_index):
			return 0
		var dest: Dictionary = _slots[target_stash_index]
		var dest_item: ItemDataScript = dest.get("item", null) as ItemDataScript
		var dest_qty: int = int(dest.get("quantity", 0))
		if dest_item == null:
			_slots[target_stash_index] = {"item": item, "quantity": move_amount}
			inv.remove_item(bag_index, move_amount)
			stash_changed.emit()
			return move_amount
		elif (dest_item == item or (dest_item.id != &"" and dest_item.id == item.id and item.get_effective_category() != ItemDataScript.ItemCategory.EQUIPMENT)) and item.max_stack > 1 and dest_qty < item.max_stack:
			var move_qty: int = mini(move_amount, item.max_stack - dest_qty)
			dest["quantity"] = dest_qty + move_qty
			inv.remove_item(bag_index, move_qty)
			stash_changed.emit()
			return move_qty
		elif move_amount == qty:
			# Swap the two slots directly when moving the entire stack.
			_slots[target_stash_index] = {"item": item, "quantity": qty}
			inv._slots[bag_index] = {"item": dest_item, "quantity": dest_qty}
			inv.inventory_changed.emit()
			stash_changed.emit()
			return qty

	var leftover: int = add_item(item, move_amount)
	var moved: int = move_amount - leftover
	if moved > 0:
		inv.remove_item(bag_index, moved)
	return moved


## Transfers a chest slot into the player's bag (smart-stacking first).
## Returns the number of items moved.
func transfer_to_bag(inv: PlayerInventoryScript, stash_index: int, target_bag_index: int = -1, amount: int = -1) -> int:
	if not is_instance_valid(inv) or not is_slot_unlocked(stash_index):
		return 0
	var src: Dictionary = _slots[stash_index]
	var item: ItemDataScript = src.get("item", null) as ItemDataScript
	var qty: int = int(src.get("quantity", 0))
	if item == null or qty <= 0:
		return 0

	var move_amount: int = qty if amount <= 0 else clampi(amount, 1, qty)

	if target_bag_index >= 0 and target_bag_index < inv.max_slots:
		var bag_slot: Dictionary = inv.get_slot(target_bag_index)
		var bag_item: ItemDataScript = bag_slot.get("item", null) as ItemDataScript
		var bag_qty: int = int(bag_slot.get("quantity", 0))
		if bag_item == null:
			inv._slots[target_bag_index] = {"item": item, "quantity": move_amount}
			remove_item(stash_index, move_amount)
			inv.inventory_changed.emit()
			return move_amount
		elif (bag_item == item or (bag_item.id != &"" and bag_item.id == item.id and item.get_effective_category() != ItemDataScript.ItemCategory.EQUIPMENT)) and item.max_stack > 1 and bag_qty < item.max_stack:
			var move_qty: int = mini(move_amount, item.max_stack - bag_qty)
			bag_slot["quantity"] = bag_qty + move_qty
			remove_item(stash_index, move_qty)
			inv.inventory_changed.emit()
			return move_qty
		elif move_amount == qty:
			inv._slots[target_bag_index] = {"item": item, "quantity": qty}
			_slots[stash_index] = {"item": bag_item, "quantity": bag_qty}
			inv.inventory_changed.emit()
			stash_changed.emit()
			return qty

	var leftover: int = inv.add_item(item, move_amount)
	var moved: int = move_amount - leftover
	if moved > 0:
		remove_item(stash_index, moved)
	return moved


## Terraria/Stardew-style Quick Stack: deposits bag items that already exist in the chest.
## Returns total quantity of items moved.
func quick_stack_from(inv: PlayerInventoryScript) -> int:
	if not is_instance_valid(inv):
		return 0
	_ensure_slot_capacity()
	var stash_items: Dictionary = {}
	for i in range(unlocked_slots):
		var it: ItemDataScript = _slots[i].get("item", null) as ItemDataScript
		if it != null:
			stash_items[it] = true
	if stash_items.is_empty():
		return 0

	var total_moved: int = 0
	var bag_slots: Array[Dictionary] = inv.get_slots()
	for b_idx in range(bag_slots.size()):
		var b_item: ItemDataScript = bag_slots[b_idx].get("item", null) as ItemDataScript
		if b_item != null and stash_items.has(b_item):
			total_moved += transfer_from_bag(inv, b_idx)
	return total_moved


## Deposits as many non-protected (non-quest, non-key) bag items as fit in the chest.
## Returns total quantity moved.
func deposit_all_from(inv: PlayerInventoryScript) -> int:
	if not is_instance_valid(inv):
		return 0
	var total_moved: int = 0
	var bag_slots: Array[Dictionary] = inv.get_slots()
	for b_idx in range(bag_slots.size()):
		var b_item: ItemDataScript = bag_slots[b_idx].get("item", null) as ItemDataScript
		if b_item != null and not b_item.is_protected_item():
			total_moved += transfer_from_bag(inv, b_idx)
	return total_moved


## Compacts & sorts unlocked chest slots by category, rarity (desc), set flag, then name.
func sort_items() -> void:
	_ensure_slot_capacity()
	var items: Array[Dictionary] = []
	for i in range(unlocked_slots):
		var it: ItemDataScript = _slots[i].get("item", null) as ItemDataScript
		var qty: int = int(_slots[i].get("quantity", 0))
		if it != null and qty > 0:
			items.append({"item": it, "quantity": qty})

	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ia: ItemDataScript = a["item"] as ItemDataScript
		var ib: ItemDataScript = b["item"] as ItemDataScript
		var ca: int = _get_sort_category(ia)
		var cb: int = _get_sort_category(ib)
		if ca != cb:
			return ca < cb
		if ia.rarity != ib.rarity:
			return ia.rarity > ib.rarity
		if ia.is_set_item() != ib.is_set_item():
			return ia.is_set_item()
		return ia.display_name < ib.display_name
	)

	for i in range(unlocked_slots):
		if i < items.size():
			_slots[i] = items[i]
		else:
			_slots[i] = {"item": null, "quantity": 0}
	stash_changed.emit()


static func _get_sort_category(item: ItemDataScript) -> int:
	if item is WeaponDataScript:
		return 0
	var eff: ItemDataScript.ItemCategory = item.get_effective_category()
	if eff == ItemDataScript.ItemCategory.EQUIPMENT:
		match item.slot:
			ItemDataScript.EquipSlot.WEAPON:
				return 0
			ItemDataScript.EquipSlot.ARMOR:
				return 1
			ItemDataScript.EquipSlot.ACCESSORY:
				return 2
		return 2
	match eff:
		ItemDataScript.ItemCategory.CONSUMABLE:
			return 3
		ItemDataScript.ItemCategory.STONE:
			return 4
		ItemDataScript.ItemCategory.MATERIAL:
			return 5
		ItemDataScript.ItemCategory.KEY:
			return 6
		ItemDataScript.ItemCategory.QUEST:
			return 7
	return 8


func matches_filter(item: ItemDataScript, filter: StringName) -> bool:
	if item == null:
		return true
	var eff: ItemDataScript.ItemCategory = item.get_effective_category()
	match filter:
		&"gear":
			return eff == ItemDataScript.ItemCategory.EQUIPMENT or item is WeaponDataScript
		&"consumable":
			return eff == ItemDataScript.ItemCategory.CONSUMABLE
		&"mats", &"material":
			return eff == ItemDataScript.ItemCategory.MATERIAL or eff == ItemDataScript.ItemCategory.STONE
		&"key":
			return eff == ItemDataScript.ItemCategory.QUEST or eff == ItemDataScript.ItemCategory.KEY
	return true


func clear_all() -> void:
	unlocked_slots = DEFAULT_UNLOCKED_SLOTS
	_slots.clear()
	_ensure_slot_capacity()
	capacity_changed.emit(unlocked_slots, MAX_SLOTS)
	stash_changed.emit()


func export_save_data() -> Dictionary:
	_ensure_slot_capacity()
	var serialized_slots: Array[Dictionary] = []
	for i in range(_slots.size()):
		var slot_data: Dictionary = _slots[i]
		var item: ItemDataScript = slot_data.get("item", null) as ItemDataScript
		var qty: int = int(slot_data.get("quantity", 0))
		if item != null and qty > 0:
			serialized_slots.append({
				"index": i,
				"item_id": String(item.id),
				"path": item.resource_path,
				"quantity": qty,
			})
	return {
		"unlocked_slots": unlocked_slots,
		"slots": serialized_slots,
	}


func import_save_data(data: Dictionary) -> void:
	unlocked_slots = clampi(int(data.get("unlocked_slots", DEFAULT_UNLOCKED_SLOTS)), DEFAULT_UNLOCKED_SLOTS, MAX_SLOTS)
	_slots.clear()
	_ensure_slot_capacity()

	var qm := get_node_or_null("/root/QuestManager")
	var saved_slots: Array = data.get("slots", [])
	for entry in saved_slots:
		if not (entry is Dictionary):
			continue
		var idx: int = int(entry.get("index", -1))
		var qty: int = int(entry.get("quantity", 0))
		if idx < 0 or idx >= MAX_SLOTS or qty <= 0:
			continue
		var item: ItemDataScript = null
		var path_str: String = String(entry.get("path", ""))
		if not path_str.is_empty() and ResourceLoader.exists(path_str):
			item = load(path_str) as ItemDataScript
		if item == null and is_instance_valid(qm) and qm.has_method("find_item_by_id"):
			item = qm.find_item_by_id(StringName(String(entry.get("item_id", ""))))
		if item != null:
			_slots[idx] = {"item": item, "quantity": qty}

	capacity_changed.emit(unlocked_slots, MAX_SLOTS)
	stash_changed.emit()


func _ensure_slot_capacity() -> void:
	while _slots.size() < MAX_SLOTS:
		_slots.append({"item": null, "quantity": 0})
	if _slots.size() > MAX_SLOTS:
		_slots.resize(MAX_SLOTS)
