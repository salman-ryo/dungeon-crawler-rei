extends RefCounted
class_name ZoneConfig
## Central, zone-agnostic loader and validator for unified dungeon zone JSON configs.
## Separates layer settings (floor, decals, walls, water), theme progression rules
## (floor_orders, spread/cycle modes, repeat_floor_orders, special_rooms, depth_rules),
## and per-theme biome bundles (floor, decals, walls, water, props).

const DIRS := ["N", "E", "S", "W"]

var zone_id: String = ""
var tileset_path: String = ""
var layers: Dictionary = {} # layer_name -> { source_id, tileset_path, tile_size_cells, excluded_coords }
var theme_progression: Dictionary = {} # default_theme, repeat_floor_orders, special_rooms, portal_pad, floor_orders, depth_rules
var themes: Dictionary = {} # theme_name -> { "floor": ..., "decals": ..., "walls": ..., "water": ..., "props": ... }


static func load_from_json(path: String) -> ZoneConfig:
	var cfg := ZoneConfig.new()
	if not cfg.load_file(path):
		return null
	return cfg


func load_file(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		push_error("ZoneConfig: JSON file not found at '%s'." % path)
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("ZoneConfig: Failed to open '%s'." % path)
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("ZoneConfig: Invalid JSON root object in '%s'." % path)
		return false

	var data: Dictionary = parsed as Dictionary
	zone_id = String(data.get("zone_id", ""))
	if zone_id.is_empty():
		push_error("ZoneConfig: Missing 'zone_id' in '%s'." % path)
		return false

	tileset_path = String(data.get("tileset_path", ""))
	_parse_layers(data)
	_parse_theme_progression(data)

	themes.clear()
	var raw_themes: Variant = data.get("themes", {})
	if not (raw_themes is Dictionary) or (raw_themes as Dictionary).is_empty():
		push_error("ZoneConfig: Missing or empty 'themes' in '%s'." % path)
		return false

	var floor_layer_cfg: Dictionary = get_layer_config("floor")
	var floor_excluded: Dictionary = floor_layer_cfg.get("excluded_coords", {}) as Dictionary
	var walls_layer_cfg: Dictionary = get_layer_config("walls")
	var walls_excluded: Dictionary = walls_layer_cfg.get("excluded_coords", {}) as Dictionary
	var water_layer_cfg: Dictionary = get_layer_config("water")
	var water_excluded: Dictionary = water_layer_cfg.get("excluded_coords", {}) as Dictionary

	for theme_key in (raw_themes as Dictionary).keys():
		var theme_name: String = String(theme_key)
		var raw_theme: Variant = (raw_themes as Dictionary)[theme_key]
		if not (raw_theme is Dictionary):
			push_error("ZoneConfig: Theme '%s' in '%s' must be a Dictionary." % [theme_name, path])
			return false
		var parsed_theme: Dictionary = _parse_theme(theme_name, raw_theme as Dictionary, floor_excluded, walls_excluded, water_excluded, path)
		if parsed_theme.is_empty():
			return false
		themes[theme_name] = parsed_theme

	_validate_progression_references(path)
	return true


func get_layer_config(layer_name: String) -> Dictionary:
	return layers.get(layer_name, {
		"source_id": 0,
		"tileset_path": tileset_path,
		"tile_size_cells": Vector2i(2, 2),
		"excluded_coords": {},
	}) as Dictionary


func get_theme(theme_name: String) -> Dictionary:
	return themes.get(theme_name, {}) as Dictionary


func get_theme_layer(theme_name: String, layer_name: String) -> Dictionary:
	var theme: Dictionary = get_theme(theme_name)
	if theme.is_empty():
		return {}
	return theme.get(layer_name, {}) as Dictionary


func get_floor_theme(theme_name: String) -> Dictionary:
	return get_theme_layer(theme_name, "floor")


func get_walls_theme(theme_name: String) -> Dictionary:
	return get_theme_layer(theme_name, "walls")


func get_water_theme(theme_name: String) -> Dictionary:
	return get_theme_layer(theme_name, "water")


func get_props_theme(theme_name: String) -> Dictionary:
	return get_theme_layer(theme_name, "props")


func get_effective_walls_theme(theme_name: String) -> Dictionary:
	var fallback: Dictionary = _resolve_fallback_walls_theme()
	var direct: Dictionary = get_walls_theme(theme_name)
	if direct.is_empty():
		return fallback
	if not bool(direct.get("is_partial_override", false)):
		return direct
	if fallback.is_empty():
		return direct

	# Merge partial per-theme wall overrides (tileset_path, source_id, structures, landmarks, layout_rules)
	# onto the zone's shared fallback walls definition without forcing duplicate tile catalogs.
	var merged: Dictionary = fallback.duplicate(true)
	if not String(direct.get("tileset_path", "")).is_empty():
		merged["tileset_path"] = direct["tileset_path"]
	if int(direct.get("source_id", -1)) >= 0:
		merged["source_id"] = int(direct["source_id"])
	if direct.has("north_wall_height"):
		merged["north_wall_height"] = direct["north_wall_height"]
	if not (direct.get("structures", {}) as Dictionary).is_empty():
		merged["structures"] = (direct["structures"] as Dictionary).duplicate(true)
	if not String(direct.get("landmarks_texture", "")).is_empty():
		merged["landmarks_texture"] = direct["landmarks_texture"]
	if not (direct.get("landmarks", []) as Array).is_empty():
		merged["landmarks"] = (direct["landmarks"] as Array).duplicate(true)
	if not (direct.get("landmark_limits", {}) as Dictionary).is_empty():
		merged["landmark_limits"] = (direct["landmark_limits"] as Dictionary).duplicate(true)
	var direct_rules: Dictionary = direct.get("layout_rules", {}) as Dictionary
	if not direct_rules.is_empty():
		var base_rules: Dictionary = (merged.get("layout_rules", {}) as Dictionary).duplicate(true)
		for k in direct_rules.keys():
			base_rules[k] = direct_rules[k]
		merged["layout_rules"] = base_rules
	return merged


func _resolve_fallback_walls_theme() -> Dictionary:
	var walls_cfg: Dictionary = get_layer_config("walls")
	var fallback_name: String = String(walls_cfg.get("fallback_theme", ""))
	if not fallback_name.is_empty():
		var fb: Dictionary = get_walls_theme(fallback_name)
		if not fb.is_empty() and not bool(fb.get("is_partial_override", false)):
			return fb
	var default_name: String = String(theme_progression.get("default_theme", ""))
	if not default_name.is_empty():
		return get_walls_theme(default_name)
	return {}


func resolve_walls_layer_settings(theme_name: String) -> Dictionary:
	## Resolves TileSet and source_id for WallSolver, allowing any theme's `walls` block
	## to override the zone-level `layers.walls` settings while inheriting defaults cleanly.
	var base_cfg: Dictionary = get_layer_config("walls").duplicate(true)
	var walls_theme: Dictionary = get_effective_walls_theme(theme_name)
	if not walls_theme.is_empty():
		var theme_ts: String = String(walls_theme.get("tileset_path", ""))
		if not theme_ts.is_empty():
			base_cfg["tileset_path"] = theme_ts
		var theme_src: int = int(walls_theme.get("source_id", -1))
		if theme_src >= 0:
			base_cfg["source_id"] = theme_src
	return base_cfg


func get_effective_wall_layout_rules(theme_name: String) -> Dictionary:
	## Merges zone-level `layers.walls.layout_rules` with theme-level `walls.layout_rules`
	## (falling back to `layers.walls.fallback_theme` when a theme leaves `walls` empty).
	var merged: Dictionary = {}
	var layer_rules: Variant = get_layer_config("walls").get("layout_rules", {})
	if layer_rules is Dictionary:
		merged = (layer_rules as Dictionary).duplicate(true)
	var walls_theme: Dictionary = get_effective_walls_theme(theme_name)
	var theme_rules: Variant = walls_theme.get("layout_rules", {})
	if theme_rules is Dictionary:
		for k in (theme_rules as Dictionary).keys():
			merged[k] = (theme_rules as Dictionary)[k]
	return merged


func resolve_fallback_theme(room_type: String, depth: int, rng: RandomNumberGenerator) -> String:
	var special_rooms: Dictionary = theme_progression.get("special_rooms", {}) as Dictionary
	if special_rooms.has(room_type):
		var special_theme: String = String(special_rooms[room_type])
		if not special_theme.is_empty() and themes.has(special_theme):
			return special_theme

	var depth_rules: Array = theme_progression.get("depth_rules", []) as Array
	for raw_rule in depth_rules:
		if not (raw_rule is Dictionary):
			continue
		var rule: Dictionary = raw_rule as Dictionary
		var min_d: int = int(rule.get("min_depth", 1))
		var max_d: int = int(rule.get("max_depth", 999))
		if depth >= min_d and depth <= max_d:
			var candidates: Variant = rule.get("themes", [])
			if candidates is Array and not (candidates as Array).is_empty():
				var arr := candidates as Array
				var chosen: String = String(arr[rng.randi_range(0, arr.size() - 1)])
				if themes.has(chosen):
					return chosen

	return String(theme_progression.get("default_theme", ""))


func resolve_floor_room_themes(
	floor_number: int,
	ordered_nodes: Array,
	room_type_resolver: Callable,
	rng: RandomNumberGenerator
) -> Dictionary:
	## Resolves theme_id for every room node on a floor.
	## Returns Dictionary: grid_pos (Vector2i) -> theme_id (String).
	var result: Dictionary = {}
	var special_rooms: Dictionary = theme_progression.get("special_rooms", {}) as Dictionary
	var progression_nodes: Array = []

	for node in ordered_nodes:
		var room_key: String = String(room_type_resolver.call(node))
		if room_key == "special":
			# Handcrafted special rooms keep their own custom scene visuals.
			result[node.grid_pos] = ""
			continue
		if special_rooms.has(room_key):
			var st: String = String(special_rooms[room_key])
			if not st.is_empty() and themes.has(st):
				result[node.grid_pos] = st
				continue
		progression_nodes.append(node)

	var order_cfg: Dictionary = _pick_floor_order_for_depth(floor_number)
	if order_cfg.is_empty():
		for node in progression_nodes:
			var room_key: String = String(room_type_resolver.call(node))
			result[node.grid_pos] = resolve_fallback_theme(room_key, floor_number, rng)
		return result

	var mode: String = String(order_cfg.get("mode", "spread")).to_lower()
	var sequence: Array = order_cfg.get("sequence", []) as Array
	if sequence.is_empty():
		for node in progression_nodes:
			var room_key: String = String(room_type_resolver.call(node))
			result[node.grid_pos] = resolve_fallback_theme(room_key, floor_number, rng)
		return result

	var count: int = progression_nodes.size()
	if count == 0:
		return result

	if mode == "cycle":
		for i in range(count):
			var entry: Dictionary = sequence[i % sequence.size()] as Dictionary
			var t_name: String = String(entry.get("theme", ""))
			result[progression_nodes[i].grid_pos] = t_name if themes.has(t_name) else String(theme_progression.get("default_theme", ""))
		return result

	# Default: "spread" (weighted proportional transition across the ordered rooms).
	var total_weight: float = 0.0
	for raw_entry in sequence:
		var entry: Dictionary = raw_entry as Dictionary
		total_weight += maxf(0.0, float(entry.get("weight", 1.0)))

	if total_weight <= 0.0:
		for i in range(count):
			var bucket: int = mini(sequence.size() - 1, int(floor(float(i * sequence.size()) / float(count))))
			var entry: Dictionary = sequence[bucket] as Dictionary
			result[progression_nodes[i].grid_pos] = String(entry.get("theme", ""))
		return result

	var boundaries: Array[int] = []
	var cum_weight: float = 0.0
	for s_idx in range(sequence.size()):
		var entry: Dictionary = sequence[s_idx] as Dictionary
		cum_weight += maxf(0.0, float(entry.get("weight", 1.0)))
		if s_idx == sequence.size() - 1:
			boundaries.append(count)
		else:
			boundaries.append(clampi(int(roundf((cum_weight / total_weight) * float(count))), 0, count))

	var bucket_idx: int = 0
	for i in range(count):
		while bucket_idx < boundaries.size() - 1 and i >= boundaries[bucket_idx]:
			bucket_idx += 1
		var entry: Dictionary = sequence[bucket_idx] as Dictionary
		var t_name: String = String(entry.get("theme", ""))
		result[progression_nodes[i].grid_pos] = t_name if themes.has(t_name) else String(theme_progression.get("default_theme", ""))

	return result


func _pick_floor_order_for_depth(floor_number: int) -> Dictionary:
	var floor_orders: Array = theme_progression.get("floor_orders", []) as Array
	if floor_orders.is_empty():
		return {}
	var idx: int = maxi(0, floor_number - 1)
	if idx < floor_orders.size():
		return floor_orders[idx] as Dictionary
	if bool(theme_progression.get("repeat_floor_orders", false)):
		return floor_orders[idx % floor_orders.size()] as Dictionary
	return {}


func _parse_layers(data: Dictionary) -> void:
	layers.clear()
	var fallback_source_id: int = int(data.get("source_id", 0))
	var fallback_excluded: Dictionary = _parse_excluded_dict(data.get("excluded_coords", []))

	var raw_layers: Variant = data.get("layers", {})
	if raw_layers is Dictionary and not (raw_layers as Dictionary).is_empty():
		for key in (raw_layers as Dictionary).keys():
			var lname: String = String(key)
			var raw_l: Variant = (raw_layers as Dictionary)[key]
			if not (raw_l is Dictionary):
				continue
			var ldict: Dictionary = raw_l as Dictionary
			var tsize: Vector2i = _parse_vec2i(ldict.get("tile_size_cells", [2, 2]))
			if tsize.x <= 0 or tsize.y <= 0:
				tsize = Vector2i(2, 2)
			layers[lname] = {
				"source_id": int(ldict.get("source_id", fallback_source_id)),
				"tileset_path": String(ldict.get("tileset_path", tileset_path)),
				"fallback_theme": String(ldict.get("fallback_theme", "")),
				"tile_size_cells": tsize,
				"excluded_coords": _parse_excluded_dict(ldict.get("excluded_coords", [])),
				"layout_rules": (ldict.get("layout_rules", {}) as Dictionary).duplicate(true) if (ldict.get("layout_rules", {}) is Dictionary) else {},
			}

	if not layers.has("floor"):
		layers["floor"] = {
			"source_id": fallback_source_id,
			"tileset_path": tileset_path,
			"tile_size_cells": Vector2i(2, 2),
			"excluded_coords": fallback_excluded,
		}


func _parse_theme_progression(data: Dictionary) -> void:
	# Supports unified "theme_progression" block as well as legacy "room_rules".
	var raw_prog: Variant = data.get("theme_progression", data.get("room_rules", {}))
	var prog: Dictionary = raw_prog.duplicate(true) if raw_prog is Dictionary else {}

	var normalized_orders: Array[Dictionary] = []
	var raw_orders: Variant = prog.get("floor_orders", [])
	if raw_orders is Array:
		for raw_order in (raw_orders as Array):
			var order_dict: Dictionary = {}
			var seq_raw: Array = []
			if raw_order is Dictionary:
				var od := raw_order as Dictionary
				order_dict["mode"] = String(od.get("mode", "spread"))
				if od.get("sequence", []) is Array:
					seq_raw = od.get("sequence", []) as Array
			elif raw_order is Array:
				order_dict["mode"] = "spread"
				seq_raw = raw_order as Array

			var seq_norm: Array[Dictionary] = []
			for item in seq_raw:
				if item is String:
					seq_norm.append({"theme": String(item), "weight": 1.0})
				elif item is Dictionary:
					var idict := item as Dictionary
					seq_norm.append({
						"theme": String(idict.get("theme", "")),
						"weight": maxf(0.0, float(idict.get("weight", 1.0))),
					})
			order_dict["sequence"] = seq_norm
			normalized_orders.append(order_dict)

	prog["floor_orders"] = normalized_orders
	prog["repeat_floor_orders"] = bool(prog.get("repeat_floor_orders", false))
	theme_progression = prog


func _parse_theme(theme_name: String, raw_theme: Dictionary, floor_excluded: Dictionary, walls_excluded: Dictionary, water_excluded: Dictionary, path: String) -> Dictionary:
	# Supports both new nested `theme.floor` and legacy flat `theme.tiles`.
	var raw_floor: Dictionary = raw_theme.get("floor", {}) as Dictionary if raw_theme.get("floor") is Dictionary else raw_theme
	var parsed_floor: Dictionary = _parse_floor_section(theme_name, raw_floor, floor_excluded, path)
	if parsed_floor.is_empty():
		return {}

	var raw_walls: Variant = raw_theme.get("walls", {})
	var parsed_walls: Dictionary = _parse_walls_section(theme_name, raw_walls as Dictionary, walls_excluded, path) if (raw_walls is Dictionary and not (raw_walls as Dictionary).is_empty()) else {}

	var raw_water: Variant = raw_theme.get("water", {})
	var parsed_water: Dictionary = _parse_water_section(theme_name, raw_water as Dictionary, water_excluded, path) if (raw_water is Dictionary and not (raw_water as Dictionary).is_empty()) else {}

	var decals_cfg: Dictionary = (raw_theme.get("decals", {}) as Dictionary).duplicate(true) if raw_theme.get("decals") is Dictionary else {}
	var raw_props: Variant = raw_theme.get("props", {})
	var parsed_props: Dictionary = _parse_props_section(theme_name, raw_props as Dictionary, path) if (raw_props is Dictionary and not (raw_props as Dictionary).is_empty()) else {}

	return {
		"floor": parsed_floor,
		"decals": decals_cfg,
		"walls": parsed_walls,
		"water": parsed_water,
		"props": parsed_props,
	}


func _parse_props_section(theme_name: String, raw_props: Dictionary, path: String) -> Dictionary:
	if not bool(raw_props.get("enabled", true)):
		return {}
	var raw_items: Variant = raw_props.get("items", [])
	if not (raw_items is Array) or (raw_items as Array).is_empty():
		return {}

	var items_by_placement: Dictionary = {
		"floor": [],
		"wall_face": [],
		"water": [],
		"water_shore": [],
	}
	var valid_count: int = 0
	for raw_item in (raw_items as Array):
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = raw_item as Dictionary
		var pid: String = String(item.get("id", ""))
		var placement: String = String(item.get("placement", "floor"))
		var tex_path: String = String(item.get("texture", ""))
		var scene_path: String = String(item.get("scene", ""))
		if pid.is_empty() or not items_by_placement.has(placement):
			continue
		if tex_path.is_empty() and scene_path.is_empty():
			push_error("ZoneConfig: Prop '%s' in theme '%s' ('%s') requires 'texture' or 'scene'." % [pid, theme_name, path])
			continue

		var entry: Dictionary = {
			"id": pid,
			"placement": placement,
			"texture": tex_path,
			"region": _parse_rect2(item.get("region", [])),
			"scene": scene_path,
			"weight": maxf(0.0, float(item.get("weight", 1.0))),
			"collides": bool(item.get("collides", false)),
			"collision_size": _parse_vec2f(item.get("collision_size", [10, 6]), Vector2(10, 6)),
			"collision_offset": _parse_vec2f(item.get("collision_offset", [0, 1]), Vector2(0, 1)),
			"y_sorted": bool(item.get("y_sorted", placement != "wall_face" and placement != "water")),
			"z_index": int(item.get("z_index", -3 if placement == "wall_face" else (-7 if placement == "water" else 0))),
			"sprite_offset": _parse_vec2f(item.get("sprite_offset", [0, -5]), Vector2(0, -5)),
			"min_spacing": maxi(0, int(item.get("min_spacing", 1))),
			"cluster_chance": clampf(float(item.get("cluster_chance", 0.0)), 0.0, 1.0),
			"wall_adjacent_only": bool(item.get("wall_adjacent_only", false)),
			"forbid_wall_adjacent": bool(item.get("forbid_wall_adjacent", false)),
			"forbid_door_adjacent": bool(item.get("forbid_door_adjacent", true)),
			"destructible": bool(item.get("destructible", false)),
			"max_hp": maxi(0, int(item.get("max_hp", 0))),
			"loot_table_id": String(item.get("loot_table_id", "")),
			"break_sfx": String(item.get("break_sfx", "")),
			"hit_sfx": String(item.get("hit_sfx", "")),
		}
		(items_by_placement[placement] as Array).append(entry)
		valid_count += 1

	if valid_count == 0:
		return {}

	var allowed_types: Array[String] = []
	var raw_allowed: Variant = raw_props.get("allowed_room_types", ["combat", "treasure", "portal", "entrance", "boss"])
	if raw_allowed is Array:
		for rt in (raw_allowed as Array):
			allowed_types.append(String(rt))

	var default_counts: Dictionary = {
		"floor": Vector2i(4, 9),
		"wall_face": Vector2i(2, 5),
		"water": Vector2i(2, 5),
		"water_shore": Vector2i(2, 4),
	}
	var raw_counts: Variant = raw_props.get("counts", {})
	var parsed_counts: Dictionary = default_counts.duplicate()
	if raw_counts is Dictionary:
		for key in default_counts.keys():
			if (raw_counts as Dictionary).has(key):
				var v: Vector2i = _parse_vec2i((raw_counts as Dictionary)[key])
				if v.x >= 0 and v.y >= v.x:
					parsed_counts[key] = v

	return {
		"enabled": true,
		"allowed_room_types": allowed_types,
		"counts": parsed_counts,
		"items_by_placement": items_by_placement,
	}


func _parse_water_section(theme_name: String, raw_water: Dictionary, water_excluded: Dictionary, path: String) -> Dictionary:
	if not bool(raw_water.get("enabled", true)):
		return {}
	var raw_tiles: Variant = raw_water.get("tiles", [])
	if not (raw_tiles is Array) or (raw_tiles as Array).is_empty():
		push_error("ZoneConfig: Theme '%s' water section in '%s' has invalid or empty 'tiles' array." % [theme_name, path])
		return {}

	var tiles_by_mask: Dictionary = {} # int -> Array[Dictionary]
	var uses_blob_mask: bool = false
	var fallback_tile: Dictionary = {}

	for raw_tile in (raw_tiles as Array):
		if not (raw_tile is Dictionary):
			continue
		var t: Dictionary = raw_tile as Dictionary
		var tid: String = String(t.get("id", ""))
		var coords: Vector2i = _parse_vec2i(t.get("coords", [-1, -1]))
		var has_blob: bool = t.has("blob_mask")
		var mask_val: int = clampi(int(t.get("blob_mask", 0)), 0, 255) if has_blob else clampi(int(t.get("mask", 0)), 0, 15)
		if has_blob:
			uses_blob_mask = true
		if tid.is_empty() or coords.x < 0 or coords.y < 0 or water_excluded.has(coords):
			continue
		var entry: Dictionary = {
			"id": tid,
			"coords": coords,
			"mask": mask_val,
			"weight": maxf(0.0, float(t.get("weight", 1.0))),
		}
		if not tiles_by_mask.has(mask_val):
			tiles_by_mask[mask_val] = []
		(tiles_by_mask[mask_val] as Array).append(entry)
		if fallback_tile.is_empty() or mask_val == (255 if uses_blob_mask else 15):
			fallback_tile = entry

	if tiles_by_mask.is_empty():
		return {}

	var allowed_types: Array[String] = []
	var raw_allowed: Variant = raw_water.get("allowed_room_types", ["combat", "treasure"])
	if raw_allowed is Array:
		for rt in (raw_allowed as Array):
			allowed_types.append(String(rt))

	return {
		"enabled": true,
		"uses_blob_mask": uses_blob_mask,
		"room_chance": clampf(float(raw_water.get("room_chance", 0.08)), 0.0, 1.0),
		"min_cells": maxi(1, int(raw_water.get("min_cells", 8))),
		"max_cells": maxi(1, int(raw_water.get("max_cells", 18))),
		"wall_margin": maxi(1, int(raw_water.get("wall_margin", 3))),
		"allowed_room_types": allowed_types,
		"tiles_by_mask": tiles_by_mask,
		"fallback_tile": fallback_tile,
	}


func _parse_walls_section(theme_name: String, raw_walls: Dictionary, walls_excluded: Dictionary, path: String) -> Dictionary:
	var structures: Dictionary = {}
	var raw_structures: Variant = raw_walls.get("structures", {})
	if raw_structures is Dictionary:
		structures = (raw_structures as Dictionary).duplicate(true)

	var landmarks: Array = []
	var raw_landmarks: Variant = raw_walls.get("landmarks", [])
	if raw_landmarks is Array:
		landmarks = (raw_landmarks as Array).duplicate(true)

	var landmark_limits: Dictionary = {}
	var raw_limits: Variant = raw_walls.get("landmark_limits", {})
	if raw_limits is Dictionary:
		landmark_limits = (raw_limits as Dictionary).duplicate(true)

	var layout_rules: Dictionary = {}
	var raw_layout_rules: Variant = raw_walls.get("layout_rules", {})
	if raw_layout_rules is Dictionary:
		layout_rules = (raw_layout_rules as Dictionary).duplicate(true)

	var base_tile_id: String = String(raw_walls.get("base_tile_id", ""))
	var raw_tiles: Variant = raw_walls.get("tiles", [])
	var has_tile_defs: bool = not base_tile_id.is_empty() or (raw_tiles is Array and not (raw_tiles as Array).is_empty())
	if not has_tile_defs:
		var partial_ts: String = String(raw_walls.get("tileset_path", ""))
		var partial_src: int = int(raw_walls.get("source_id", -1))
		if (
			partial_ts.is_empty()
			and partial_src < 0
			and structures.is_empty()
			and landmarks.is_empty()
			and landmark_limits.is_empty()
			and layout_rules.is_empty()
			and String(raw_walls.get("landmarks_texture", "")).is_empty()
		):
			push_error("ZoneConfig: Theme '%s' walls section in '%s' is missing 'base_tile_id'." % [theme_name, path])
			return {}
		var partial_out: Dictionary = {
			"is_partial_override": true,
			"tileset_path": partial_ts,
			"source_id": partial_src,
			"structures": structures,
			"landmarks_texture": String(raw_walls.get("landmarks_texture", "")),
			"landmarks": landmarks,
			"landmark_limits": landmark_limits,
			"layout_rules": layout_rules,
		}
		if raw_walls.has("north_wall_height"):
			partial_out["north_wall_height"] = maxi(1, int(raw_walls.get("north_wall_height", 2)))
		return partial_out

	if base_tile_id.is_empty():
		push_error("ZoneConfig: Theme '%s' walls section in '%s' is missing 'base_tile_id'." % [theme_name, path])
		return {}

	if not (raw_tiles is Array):
		push_error("ZoneConfig: Theme '%s' walls section in '%s' has invalid 'tiles' array." % [theme_name, path])
		return {}

	var normalized_tiles: Array[Dictionary] = []
	var tiles_by_id: Dictionary = {}
	var tiles_by_role: Dictionary = {}
	var base_tile: Dictionary = {}

	for raw_tile in (raw_tiles as Array):
		if not (raw_tile is Dictionary):
			continue
		var t: Dictionary = raw_tile as Dictionary
		var tid: String = String(t.get("id", ""))
		var coords: Vector2i = _parse_vec2i(t.get("coords", [-1, -1]))
		var role: String = String(t.get("role", ""))
		if tid.is_empty() or role.is_empty() or coords.x < 0 or coords.y < 0:
			push_error("ZoneConfig: Invalid wall tile entry in theme '%s' of '%s'." % [theme_name, path])
			continue

		if walls_excluded.has(coords):
			if tid == base_tile_id:
				push_error("ZoneConfig: Wall base tile '%s' in theme '%s' ('%s') is in excluded_coords." % [tid, theme_name, path])
				return {}
			continue

		var entry: Dictionary = {
			"id": tid,
			"coords": coords,
			"role": role,
			"weight": maxf(0.0, float(t.get("weight", 1.0))),
			"allow_adjacent_same": bool(t.get("allow_adjacent_same", true)),
			"min_spacing": maxi(0, int(t.get("min_spacing", 0))),
			"forbid_door_adjacent": bool(t.get("forbid_door_adjacent", false)),
			"pair_with": String(t.get("pair_with", "")),
			"pair_upper": String(t.get("pair_upper", "")),
		}
		normalized_tiles.append(entry)
		tiles_by_id[tid] = entry
		if not tiles_by_role.has(role):
			tiles_by_role[role] = []
		(tiles_by_role[role] as Array).append(entry)
		if tid == base_tile_id:
			base_tile = entry

	if base_tile.is_empty():
		push_error("ZoneConfig: Theme '%s' walls in '%s' references missing base_tile_id '%s'." % [theme_name, path, base_tile_id])
		return {}

	return {
		"base_tile_id": base_tile_id,
		"base_tile": base_tile,
		"tileset_path": String(raw_walls.get("tileset_path", "")),
		"source_id": int(raw_walls.get("source_id", -1)),
		"north_wall_height": maxi(1, int(raw_walls.get("north_wall_height", 2))),
		"tiles": normalized_tiles,
		"tiles_by_id": tiles_by_id,
		"tiles_by_role": tiles_by_role,
		"structures": structures,
		"landmarks_texture": String(raw_walls.get("landmarks_texture", "")),
		"landmarks": landmarks,
		"landmark_limits": landmark_limits,
		"layout_rules": layout_rules,
	}


func _parse_floor_section(theme_name: String, raw_floor: Dictionary, floor_excluded: Dictionary, path: String) -> Dictionary:
	var base_tile_id: String = String(raw_floor.get("base_tile_id", ""))
	if base_tile_id.is_empty():
		push_error("ZoneConfig: Theme '%s' floor section in '%s' is missing 'base_tile_id'." % [theme_name, path])
		return {}

	var raw_tiles: Variant = raw_floor.get("tiles", [])
	if not (raw_tiles is Array):
		push_error("ZoneConfig: Theme '%s' floor section in '%s' has invalid 'tiles' array." % [theme_name, path])
		return {}

	var normalized_tiles: Array[Dictionary] = []
	var tiles_by_id: Dictionary = {}
	var base_tile: Dictionary = {}

	for raw_tile in (raw_tiles as Array):
		if not (raw_tile is Dictionary):
			continue
		var t: Dictionary = raw_tile as Dictionary
		var tid: String = String(t.get("id", ""))
		var coords: Vector2i = _parse_vec2i(t.get("coords", [-1, -1]))
		if tid.is_empty() or coords.x < 0 or coords.y < 0:
			push_error("ZoneConfig: Invalid floor tile entry in theme '%s' of '%s'." % [theme_name, path])
			continue

		if floor_excluded.has(coords):
			if tid == base_tile_id:
				push_error("ZoneConfig: Base tile '%s' in theme '%s' ('%s') is in excluded_coords." % [tid, theme_name, path])
				return {}
			continue

		var raw_sockets: Variant = t.get("sockets", {})
		var sockets: Dictionary = {}
		for d in DIRS:
			sockets[d] = String((raw_sockets as Dictionary).get(d, "")) if raw_sockets is Dictionary else ""

		var entry: Dictionary = {
			"id": tid,
			"coords": coords,
			"role": String(t.get("role", "variation")),
			"weight": maxf(0.0, float(t.get("weight", 1.0))),
			"sockets": sockets,
			"allow_adjacent_same": bool(t.get("allow_adjacent_same", true)),
			"wall_adjacent_only": bool(t.get("wall_adjacent_only", false)),
			"forbid_wall_adjacent": bool(t.get("forbid_wall_adjacent", false)),
		}
		normalized_tiles.append(entry)
		tiles_by_id[tid] = entry
		if tid == base_tile_id:
			base_tile = entry

	if base_tile.is_empty():
		push_error("ZoneConfig: Theme '%s' in '%s' references missing base_tile_id '%s'." % [theme_name, path, base_tile_id])
		return {}

	var raw_path_rules: Variant = raw_floor.get("path_rules", {})
	var path_rules: Dictionary = raw_path_rules.duplicate(true) if raw_path_rules is Dictionary else {}

	return {
		"base_tile_id": base_tile_id,
		"base_tile": base_tile,
		"tiles": normalized_tiles,
		"tiles_by_id": tiles_by_id,
		"path_rules": path_rules,
	}


func _validate_progression_references(path: String) -> void:
	var def_theme: String = String(theme_progression.get("default_theme", ""))
	if not def_theme.is_empty() and not themes.has(def_theme):
		push_error("ZoneConfig: default_theme '%s' not found in '%s'." % [def_theme, path])

	var walls_fb: String = String(get_layer_config("walls").get("fallback_theme", ""))
	if not walls_fb.is_empty() and not themes.has(walls_fb):
		push_error("ZoneConfig: layers.walls.fallback_theme '%s' not found in '%s'." % [walls_fb, path])

	var special_rooms: Dictionary = theme_progression.get("special_rooms", {}) as Dictionary
	for room_key in special_rooms.keys():
		var st: String = String(special_rooms[room_key])
		if not st.is_empty() and not themes.has(st):
			push_error("ZoneConfig: special_rooms['%s'] references unknown theme '%s' in '%s'." % [room_key, st, path])

	var floor_orders: Array = theme_progression.get("floor_orders", []) as Array
	for f_idx in range(floor_orders.size()):
		var order: Dictionary = floor_orders[f_idx] as Dictionary
		var seq: Array = order.get("sequence", []) as Array
		for entry in seq:
			var t_name: String = String((entry as Dictionary).get("theme", ""))
			if not themes.has(t_name):
				push_error("ZoneConfig: floor_orders[%d] references unknown theme '%s' in '%s'." % [f_idx, t_name, path])


static func _parse_excluded_dict(raw_excluded: Variant) -> Dictionary:
	var out: Dictionary = {}
	if raw_excluded is Array:
		for item in (raw_excluded as Array):
			var vec: Vector2i = _parse_vec2i(item)
			if vec.x >= 0 and vec.y >= 0:
				out[vec] = true
	return out


static func _parse_vec2i(raw: Variant) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array and (raw as Array).size() >= 2:
		var arr := raw as Array
		return Vector2i(int(arr[0]), int(arr[1]))
	return Vector2i(-1, -1)


static func _parse_vec2f(raw: Variant, default_val: Vector2) -> Vector2:
	if raw is Vector2:
		return raw as Vector2
	if raw is Array and (raw as Array).size() >= 2:
		var arr := raw as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return default_val


static func _parse_rect2(raw: Variant) -> Rect2:
	if raw is Rect2:
		return raw as Rect2
	if raw is Array and (raw as Array).size() >= 4:
		var arr := raw as Array
		return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
	return Rect2()
