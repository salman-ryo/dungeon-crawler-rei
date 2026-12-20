@tool
extends "res://items/item_data.gd"
class_name BaitData
## Fishing bait consumed on each cast to speed up bites, widen the catch zone, and boost rare fish odds.

@export_group("Bait")
## Multiplier applied to bite wait time (lower = faster bites, e.g. 0.75 = 25% faster).
@export_range(0.3, 1.5, 0.05) var bite_speed_mult: float = 0.85
## Boosts weights of Uncommon/Rare/Epic/Legendary fish (0.0 = none, 0.75 = strong boost).
@export_range(0.0, 2.0, 0.05) var rarity_boost: float = 0.0
## Extra width added to the emerald sweet-spot catch zone (0.04 = +4% of bar width).
@export_range(0.0, 0.25, 0.01) var zone_bonus: float = 0.0


func _init() -> void:
	category = ItemCategory.CONSUMABLE
	slot = EquipSlot.NONE
	max_stack = 50
	weight = 0.05
