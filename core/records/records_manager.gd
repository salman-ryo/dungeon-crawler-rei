extends Node
## Global RecordsManager autoload tracking discovered entries across compendium categories
## (fish, monsters, etc.), catch/kill counts, and personal-best records.
## Persisted via SaveManager save slots.

signal record_discovered(category: StringName, entry_id: StringName, entry_data: Dictionary)
signal record_updated(category: StringName, entry_id: StringName, entry_data: Dictionary)

const CATEGORY_FISH: StringName = &"fish"
const CATEGORY_MONSTERS: StringName = &"monsters"
const CATEGORY_MUTATIONS: StringName = &"mutations"
const CATEGORY_CALAMITIES: StringName = &"calamities"

const FishDataScript = preload("res://items/fish_data.gd")
const BestiaryRegistryScript = preload("res://core/records/bestiary_registry.gd")
const EnemyVariantDataScript = preload("res://entities/enemies/enemy_variant_data.gd")
const ElementTypeScript = preload("res://combat/element_type.gd")

const ALL_CATEGORIES: Array[StringName] = [
	CATEGORY_FISH,
	CATEGORY_MONSTERS,
	CATEGORY_MUTATIONS,
	CATEGORY_CALAMITIES,
]

## Nested dictionary: String(category) -> { String(entry_id) -> Dictionary }
var _records: Dictionary = {}


func _ready() -> void:
	_ensure_all_categories()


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
	if is_new_species:
		entry["unread"] = true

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
	if is_new:
		entry["unread"] = true
	for mk in meta.keys():
		entry[mk] = meta[mk]
	cat_dict[key] = entry

	if is_new:
		record_discovered.emit(category, entry_id, entry.duplicate(true))
	else:
		record_updated.emit(category, entry_id, entry.duplicate(true))
	return is_new


## Records a defeated enemy into Monsters, Mutations (Elites/Variants/Mini-Bosses),
## and/or Calamities (Bosses). Returns {"new_entries": Array[Dictionary]}.
func record_enemy_defeat(enemy: Node) -> Dictionary:
	var new_entries: Array[Dictionary] = []
	if not is_instance_valid(enemy):
		return {"new_entries": new_entries}

	var enemy_id: StringName = enemy.get_enemy_id() if enemy.has_method("get_enemy_id") else StringName(enemy.name.to_snake_case())
	if enemy_id == &"tutorial_slime" and not enemy.scene_file_path.is_empty():
		enemy_id = StringName(enemy.scene_file_path.get_file().get_basename())
	if enemy_id == &"":
		return {"new_entries": new_entries}

	var now_unix: int = int(Time.get_unix_time_from_system())
	var is_boss: bool = enemy.is_in_group("bosses")
	var variant: EnemyVariantDataScript = enemy.get("variant_data") as EnemyVariantDataScript
	var has_mutation: bool = (variant != null and variant.tier != EnemyVariantDataScript.Tier.NORMAL)
	var hp_val: int = int(enemy.get("max_hp")) if "max_hp" in enemy else 60
	var atk_val: int = maxi(int(enemy.get("contact_damage")), int(enemy.get("projectile_damage"))) if ("contact_damage" in enemy and "projectile_damage" in enemy) else 10

	if is_boss:
		var cal_entry_data := BestiaryRegistryScript.resolve_entry(CATEGORY_CALAMITIES, enemy_id, {
			"display_name": String(enemy_id).capitalize(),
			"max_hp": hp_val,
			"attack": atk_val,
		})
		var is_new_cal := record_discovery(CATEGORY_CALAMITIES, enemy_id, {
			"display_name": cal_entry_data.display_name,
			"epithet": cal_entry_data.epithet,
			"last_defeated_unix": now_unix,
			"max_hp_seen": hp_val,
		})
		if is_new_cal:
			new_entries.append({
				"category": CATEGORY_CALAMITIES,
				"id": enemy_id,
				"display_name": cal_entry_data.display_name,
				"subtitle": "Calamity Recorded in Compendium",
			})
	elif enemy_id == &"orc" and not has_mutation:
		var orc_mut_id := &"orc_miniboss"
		var orc_data := BestiaryRegistryScript.resolve_entry(CATEGORY_MUTATIONS, orc_mut_id)
		var is_new_orc := record_discovery(CATEGORY_MUTATIONS, orc_mut_id, {
			"display_name": orc_data.display_name,
			"tier": int(EnemyVariantDataScript.Tier.MINI_BOSS),
			"last_defeated_unix": now_unix,
		})
		if is_new_orc:
			new_entries.append({
				"category": CATEGORY_MUTATIONS,
				"id": orc_mut_id,
				"display_name": orc_data.display_name,
				"subtitle": "Mutation Recorded in Compendium",
			})
	else:
		var mon_data := BestiaryRegistryScript.resolve_entry(CATEGORY_MONSTERS, enemy_id, {
			"display_name": String(enemy_id).capitalize(),
			"max_hp": hp_val,
			"attack": atk_val,
		})
		var is_new_mon := record_discovery(CATEGORY_MONSTERS, enemy_id, {
			"display_name": mon_data.display_name,
			"family": mon_data.family,
			"last_defeated_unix": now_unix,
		})
		if is_new_mon:
			new_entries.append({
				"category": CATEGORY_MONSTERS,
				"id": enemy_id,
				"display_name": mon_data.display_name,
				"subtitle": "Monster Recorded in Compendium",
			})

	if has_mutation:
		var mut_id: StringName = BestiaryRegistryScript.build_mutation_id(variant)
		if mut_id != &"":
			var mut_data := BestiaryRegistryScript.resolve_entry(CATEGORY_MUTATIONS, mut_id)
			var existing := get_record(CATEGORY_MUTATIONS, mut_id)

			var hosts: Array = []
			if existing.get("hosts") is Array:
				hosts = (existing["hosts"] as Array).duplicate()
			var host_key := String(enemy_id)
			if not (host_key in hosts):
				hosts.append(host_key)

			var extras_list: Array = []
			if existing.get("extras") is Array:
				extras_list = (existing["extras"] as Array).duplicate()
			var enemy_extras: Variant = enemy.get("unlocked_extras")
			if enemy_extras is Array:
				for ex in (enemy_extras as Array):
					var ex_str := String(ex)
					if not ex_str.is_empty() and not (ex_str in extras_list):
						extras_list.append(ex_str)

			var elem_id: int = int(ElementTypeScript.Element.PHYSICAL)
			if variant.elemental_profile != null:
				elem_id = int(variant.elemental_profile.innate_attack_element)

			var is_new_mut := record_discovery(CATEGORY_MUTATIONS, mut_id, {
				"display_name": mut_data.display_name,
				"variant_id": String(variant.variant_id),
				"tier": int(variant.tier),
				"element": elem_id,
				"hp_mult": variant.hp_multiplier,
				"damage_mult": variant.damage_multiplier,
				"speed_mult": variant.speed_multiplier,
				"super_armor": variant.grant_super_armor,
				"extras": extras_list,
				"hosts": hosts,
				"last_defeated_unix": now_unix,
			})
			if is_new_mut:
				new_entries.append({
					"category": CATEGORY_MUTATIONS,
					"id": mut_id,
					"display_name": mut_data.display_name,
					"subtitle": "Mutation Recorded in Compendium",
				})

	return {"new_entries": new_entries}


func get_unread_count(category: StringName) -> int:
	var cat_key := String(category)
	if not _records.has(cat_key):
		return 0
	var count: int = 0
	var cat_dict := _records[cat_key] as Dictionary
	for k in cat_dict.keys():
		var entry: Variant = cat_dict[k]
		if entry is Dictionary and bool((entry as Dictionary).get("unread", false)):
			count += 1
	return count


func has_unread(category: StringName) -> bool:
	return get_unread_count(category) > 0


func mark_entry_seen(category: StringName, entry_id: StringName) -> void:
	var cat_key := String(category)
	var key := String(entry_id)
	if not _records.has(cat_key):
		return
	var cat_dict := _records[cat_key] as Dictionary
	if not cat_dict.has(key) or not (cat_dict[key] is Dictionary):
		return
	var entry := cat_dict[key] as Dictionary
	if bool(entry.get("unread", false)):
		entry["unread"] = false
		record_updated.emit(category, entry_id, entry.duplicate(true))


func mark_category_seen(category: StringName) -> void:
	var cat_key := String(category)
	if not _records.has(cat_key):
		return
	var cat_dict := _records[cat_key] as Dictionary
	for k in cat_dict.keys():
		if cat_dict[k] is Dictionary:
			var entry := cat_dict[k] as Dictionary
			if bool(entry.get("unread", false)):
				entry["unread"] = false
				record_updated.emit(category, StringName(k), entry.duplicate(true))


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
	_ensure_all_categories()


func export_save_data() -> Dictionary:
	return _records.duplicate(true)


func import_save_data(data: Variant) -> void:
	_records.clear()
	if data is Dictionary:
		for cat_key in (data as Dictionary).keys():
			var val: Variant = (data as Dictionary)[cat_key]
			if val is Dictionary:
				_records[String(cat_key)] = (val as Dictionary).duplicate(true)
	_ensure_all_categories()
	_migrate_legacy_records()


func _migrate_legacy_records() -> void:
	var monsters := _ensure_category(CATEGORY_MONSTERS)
	if monsters.has("tutorial_slime"):
		var legacy := monsters["tutorial_slime"] as Dictionary
		monsters.erase("tutorial_slime")
		var target_key := "slime_chromatic"
		if monsters.has(target_key) and monsters[target_key] is Dictionary:
			var existing := monsters[target_key] as Dictionary
			existing["count"] = int(existing.get("count", 0)) + int(legacy.get("count", 1))
			existing["display_name"] = "Chromatic Slime"
		else:
			legacy["id"] = target_key
			legacy["display_name"] = "Chromatic Slime"
			legacy["family"] = "Slime"
			monsters[target_key] = legacy


func _ensure_all_categories() -> void:
	for cat in ALL_CATEGORIES:
		_ensure_category(cat)


func _ensure_category(category: StringName) -> Dictionary:
	var cat_key := String(category)
	if not _records.has(cat_key) or not (_records[cat_key] is Dictionary):
		_records[cat_key] = {}
	return _records[cat_key] as Dictionary
