@tool
extends Resource
class_name LootTable
## Two-stage percentile ARPG loot table editable directly in the Godot Inspector.
## Stage 1: Roll overall `drop_chance_percent` (for `min_rolls..max_rolls` attempts).
## Stage 2: Roll rarity tier percentages (auto-normalized if sum != 100%), then pick an item.
## Independent `guaranteed_or_bonus_entries` always roll their own 0-100% chance separately.

const ItemData = preload("res://items/item_data.gd")
const LootEntry = preload("res://loot/loot_entry.gd")

@export var table_id: StringName = &""

@export_group("Stage 1: Drop Chance")
@export_range(0.0, 100.0, 0.1) var drop_chance_percent: float = 35.0
@export var min_rolls: int = 1
@export var max_rolls: int = 1

@export_group("Stage 2: Rarity Tier %")
@export_range(0.0, 100.0, 0.1) var common_percent: float = 60.0
@export_range(0.0, 100.0, 0.1) var uncommon_percent: float = 25.0
@export_range(0.0, 100.0, 0.1) var rare_percent: float = 10.0
@export_range(0.0, 100.0, 0.1) var epic_percent: float = 4.0
@export_range(0.0, 100.0, 0.1) var legendary_percent: float = 1.0

@export_group("Item Pools")
@export var pool_entries: Array[LootEntry] = []

@export_group("Specific / Guaranteed Drops")
@export var guaranteed_or_bonus_entries: Array[LootEntry] = []


func get_rarity_percents() -> Dictionary:
	return {
		ItemData.Rarity.COMMON: maxf(0.0, common_percent),
		ItemData.Rarity.UNCOMMON: maxf(0.0, uncommon_percent),
		ItemData.Rarity.RARE: maxf(0.0, rare_percent),
		ItemData.Rarity.EPIC: maxf(0.0, epic_percent),
		ItemData.Rarity.LEGENDARY: maxf(0.0, legendary_percent),
	}


func get_rarity_total_percent() -> float:
	var pcts := get_rarity_percents()
	var total: float = 0.0
	for v in pcts.values():
		total += float(v)
	return total


func roll_rarity(rng: RandomNumberGenerator) -> int:
	var pcts := get_rarity_percents()
	var total: float = 0.0
	for v in pcts.values():
		total += float(v)
	if total <= 0.0:
		return int(ItemData.Rarity.COMMON)

	var roll: float = rng.randf() * total
	var acc: float = 0.0
	var order: Array[int] = [
		int(ItemData.Rarity.COMMON),
		int(ItemData.Rarity.UNCOMMON),
		int(ItemData.Rarity.RARE),
		int(ItemData.Rarity.EPIC),
		int(ItemData.Rarity.LEGENDARY),
	]
	for r in order:
		acc += float(pcts.get(r, 0.0))
		if roll <= acc:
			return r
	return int(ItemData.Rarity.COMMON)


func pick_entry_for_rarity(rarity: int, rng: RandomNumberGenerator) -> LootEntry:
	var candidates: Array[LootEntry] = []
	var total_weight: float = 0.0
	for entry in pool_entries:
		if entry == null or entry.item == null or entry.weight <= 0.0:
			continue
		if int(entry.item.rarity) == rarity:
			candidates.append(entry)
			total_weight += entry.weight

	# Graceful fallback: if no items exist in the rolled tier, pick the closest lower populated tier.
	if candidates.is_empty():
		var fallback_r: int = rarity - 1
		while fallback_r >= 0 and candidates.is_empty():
			for entry in pool_entries:
				if entry == null or entry.item == null or entry.weight <= 0.0:
					continue
				if int(entry.item.rarity) == fallback_r:
					candidates.append(entry)
					total_weight += entry.weight
			fallback_r -= 1

	# Final fallback: any valid entry in the pool.
	if candidates.is_empty():
		for entry in pool_entries:
			if entry != null and entry.item != null and entry.weight > 0.0:
				candidates.append(entry)
				total_weight += entry.weight

	if candidates.is_empty() or total_weight <= 0.0:
		return null

	var roll: float = rng.randf() * total_weight
	var acc: float = 0.0
	for entry in candidates:
		acc += entry.weight
		if roll <= acc:
			return entry
	return candidates[candidates.size() - 1]


## Picks an item entry matching the target chest rarity.
## If no item exists at that exact rarity, falls back to the nearest populated tier
## (searching lower tiers first, then higher tiers) so chests are never empty.
func pick_entry_for_chest_rarity(chest_rarity: int, rng: RandomNumberGenerator) -> LootEntry:
	var target_r: int = clampi(chest_rarity, int(ItemData.Rarity.COMMON), int(ItemData.Rarity.LEGENDARY))
	var exact: LootEntry = _pick_weighted_at_exact_rarity(target_r, rng)
	if exact != null:
		return exact

	for dist in range(1, 5):
		var lower_r: int = target_r - dist
		if lower_r >= int(ItemData.Rarity.COMMON):
			var lower_pick := _pick_weighted_at_exact_rarity(lower_r, rng)
			if lower_pick != null:
				return lower_pick
		var higher_r: int = target_r + dist
		if higher_r <= int(ItemData.Rarity.LEGENDARY):
			var higher_pick := _pick_weighted_at_exact_rarity(higher_r, rng)
			if higher_pick != null:
				return higher_pick

	return pick_entry_for_rarity(target_r, rng)


func _pick_weighted_at_exact_rarity(rarity: int, rng: RandomNumberGenerator) -> LootEntry:
	var candidates: Array[LootEntry] = []
	var total_weight: float = 0.0
	for entry in pool_entries:
		if entry == null or entry.item == null or entry.weight <= 0.0:
			continue
		if int(entry.item.rarity) == rarity:
			candidates.append(entry)
			total_weight += entry.weight
	if candidates.is_empty() or total_weight <= 0.0:
		return null
	var roll: float = rng.randf() * total_weight
	var acc: float = 0.0
	for entry in candidates:
		acc += entry.weight
		if roll <= acc:
			return entry
	return candidates[candidates.size() - 1]
