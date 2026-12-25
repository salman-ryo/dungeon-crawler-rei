@tool
extends "res://items/item_data.gd"
class_name FishData
## Catchable fish item that can be eaten as a consumable (HP/MP restore) or sold for gold.
## Also stores fishing minigame difficulty, relative catch weight, and flavor size range.

@export_group("Fishing")
## Min and max display length in centimeters rolled when caught.
@export var size_range_cm: Vector2 = Vector2(12.0, 28.0)
## Difficulty from 0.2 (easy) to 0.95 (master). Controls sweet-spot width, needle speed, and hits needed.
@export_range(0.15, 0.98, 0.01) var catch_difficulty: float = 0.30
## Relative spawn weight inside a FishingSpot pool (higher = more common).
@export_range(0.1, 100.0, 0.1) var catch_weight: float = 20.0
## Number of successful needle strikes needed inside the sweet spot to reel this fish in.
@export_range(1, 4, 1) var required_hits: int = 1

@export_group("Habitat & Conditions")
## Minimum dungeon floor required (0 = Town or any floor; 1+ = Dungeon Floor N or deeper).
@export var min_dungeon_floor: int = 0
## Optional maximum dungeon floor (0 = no upper floor cap).
@export var max_dungeon_floor: int = 0
## Optional zone IDs where this fish can appear (empty = all zones, e.g. ["cavern"], ["town"]).
@export var allowed_zone_ids: PackedStringArray = PackedStringArray()
## Minimum connected pond tile count required to hook this fish (0 = any fishable water).
@export var min_pond_cells: int = 0
## Weather IDs ("clear", "overcast", "rain", "storm", "mist") that boost or gate this fish.
@export var preferred_weather: PackedStringArray = PackedStringArray()
## When true, this fish can ONLY be caught during one of `preferred_weather`.
@export var weather_exclusive: bool = false
## Extra weight multiplier per floor deeper than `min_dungeon_floor` (e.g. 0.25 = +25% per deeper floor).
@export var deep_floor_weight_bonus: float = 0.0


func _init() -> void:
	category = ItemCategory.CONSUMABLE
	slot = EquipSlot.NONE
	max_stack = 20
	weight = 0.4


func roll_size_cm() -> float:
	var lo: float = minf(size_range_cm.x, size_range_cm.y)
	var hi: float = maxf(size_range_cm.x, size_range_cm.y)
	return snappedf(randf_range(lo, hi), 0.1)


func get_difficulty_label() -> String:
	if catch_difficulty < 0.36:
		return "Easy"
	if catch_difficulty < 0.56:
		return "Medium"
	if catch_difficulty < 0.74:
		return "Tricky"
	if catch_difficulty < 0.88:
		return "Hard"
	return "Legendary"
