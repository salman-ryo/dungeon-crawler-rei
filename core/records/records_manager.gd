extends Node
## Global RecordsManager autoload tracking discovered entries across compendium categories
## (fish, monsters, etc.), catch/kill counts, and personal-best records.
## Persisted via SaveManager save slots.

signal record_discovered(category: StringName, entry_id: StringName, entry_data: Dictionary)
signal record_updated(category: StringName, entry_id: StringName, entry_data: Dictionary)

const CATEGORY_FISH: StringName = &"fish"
const CATEGORY_MONSTERS: StringName = &"monsters"

const FishDataScript = preload("res://items/fish_data.gd")

## Nested dictionary: String(category) -> { String(entry_id) -> Dictionary }
var _records: Dictionary = {}


func _ready() -> void:
	_ensure_category(CATEGORY_FISH)
	_ensure_category(CATEGORY_MONSTERS)


func record_fish_catch(fish: FishDataScript, size_cm: float) -> Dictionary:
	if fish == null or fish.id == &"":
		return {
			"is_new_species": false,
			"is_new_size_record": false,
			"count": 0,
			"best_size_cm": size_cm,
			"previous_best_cm": 0.0,
		}

	var cat_dict: Dictionary = _ensure_category(CATEGORY_FISH)
	var key := String(fish.id)
	var is_new_species: bool = not cat_dict.has(key)
	var entry: Dictionary = cat_dict.get(key, {}).duplicate(true)

	var prev_best: float = float(entry.get("best_size_cm", 0.0))
	var prev_count: int = int(entry.get("count", 0))
	var rounded_size: float = snappedf(size_cm, 0.1)
	var is_new_size_record: bool = is_new_species or (rounded_size > prev_best)

	entry["id"] = key
	entry["display_name"] = fish.display_name
	entry["count"] = prev_count + 1
	entry["best_size_cm"] = maxf(prev_best, rounded_size)
	entry["last_size_cm"] = rounded_size
	if not entry.has("first_size_cm"):
		entry["first_size_cm"] = rounded_size
	if not entry.has("first_discovered_unix"):
		entry["first_discovered_unix"] = int(Time.get_unix_time_from_system())

	cat_dict[key] = entry

	if is_new_species:
		record_discovered.emit(CATEGORY_FISH, fish.id, entry.duplicate(true))
	else:
		record_updated.emit(CATEGORY_FISH, fish.id, entry.duplicate(true))

	return {
		"is_new_species": is_new_species,
		"is_new_size_record": is_new_size_record,
		"count": int(entry["count"]),
		"best_size_cm": float(entry["best_size_cm"]),
		"previous_best_cm": prev_best,
	}


func has_caught_fish(fish_id: StringName) -> bool:
	return has_record(CATEGORY_FISH, fish_id)


func get_fish_record(fish_id: StringName) -> Dictionary:
	return get_record(CATEGORY_FISH, fish_id)


## Generic discovery/increment API for future compendium pages (monsters, items, etc.).
func record_discovery(category: StringName, entry_id: StringName, meta: Dictionary = {}) -> bool:
	if category == &"" or entry_id == &"":
		return false
	var cat_dict: Dictionary = _ensure_category(category)
	var key := String(entry_id)
	var is_new: bool = not cat_dict.has(key)
	var entry: Dictionary = cat_dict.get(key, {}).duplicate(true)
	entry["id"] = key
	entry["count"] = int(entry.get("count", 0)) + 1
	if not entry.has("first_discovered_unix"):
		entry["first_discovered_unix"] = int(Time.get_unix_time_from_system())
	for mk in meta.keys():
		entry[mk] = meta[mk]
	cat_dict[key] = entry

	if is_new:
		record_discovered.emit(category, entry_id, entry.duplicate(true))
	else:
		record_updated.emit(category, entry_id, entry.duplicate(true))
	return is_new


func has_record(category: StringName, entry_id: StringName) -> bool:
	var cat_key := String(category)
	if not _records.has(cat_key):
		return false
	return (_records[cat_key] as Dictionary).has(String(entry_id))


func get_record(category: StringName, entry_id: StringName) -> Dictionary:
	var cat_key := String(category)
	if not _records.has(cat_key):
		return {}
	var cat_dict := _records[cat_key] as Dictionary
	var key := String(entry_id)
	if not cat_dict.has(key):
		return {}
	return (cat_dict[key] as Dictionary).duplicate(true)


func get_all_records(category: StringName) -> Dictionary:
	var cat_key := String(category)
	if not _records.has(cat_key):
		return {}
	return (_records[cat_key] as Dictionary).duplicate(true)


func get_discovered_count(category: StringName) -> int:
	var cat_key := String(category)
	if not _records.has(cat_key):
		return 0
	return (_records[cat_key] as Dictionary).size()


func reset_records() -> void:
	_records.clear()
	_ensure_category(CATEGORY_FISH)
	_ensure_category(CATEGORY_MONSTERS)


func export_save_data() -> Dictionary:
	return _records.duplicate(true)


func import_save_data(data: Variant) -> void:
	_records.clear()
	if data is Dictionary:
		for cat_key in (data as Dictionary).keys():
			var val: Variant = (data as Dictionary)[cat_key]
			if val is Dictionary:
				_records[String(cat_key)] = (val as Dictionary).duplicate(true)
	_ensure_category(CATEGORY_FISH)
	_ensure_category(CATEGORY_MONSTERS)


func _ensure_category(category: StringName) -> Dictionary:
	var cat_key := String(category)
	if not _records.has(cat_key) or not (_records[cat_key] is Dictionary):
		_records[cat_key] = {}
	return _records[cat_key] as Dictionary
