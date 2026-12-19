@tool
extends Resource
class_name LootEntry
## Single entry in a LootTable — used either inside the weighted rarity pool
## or as an independent percentile roll (e.g. 100% quest/key drop on a boss).

const ItemData = preload("res://items/item_data.gd")

@export var item: ItemData
## Used when placed in `guaranteed_or_bonus_entries` (0.0 to 100.0%).
@export_range(0.0, 100.0, 0.1) var drop_chance_percent: float = 100.0
## Relative selection weight inside its rarity bucket in `pool_entries`.
@export_range(0.0, 100.0, 0.1) var weight: float = 1.0
@export var min_quantity: int = 1
@export var max_quantity: int = 1
## When true, dropped equipment receives random bonus affixes via ItemRoller.
@export var roll_affixes: bool = true


func roll_quantity(rng: RandomNumberGenerator) -> int:
	var lo: int = maxi(1, min_quantity)
	var hi: int = maxi(lo, max_quantity)
	return rng.randi_range(lo, hi)
