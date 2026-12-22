extends RefCounted
class_name FloorZoneConfig
## Zone-agnostic loader and validator for external dungeon floor JSON configs.
## Parses tileset metadata, excluded coordinates, room/depth rules, and themed
## tile pools with directional sockets and placement constraints.

const DIRS := ["N", "E", "S", "W"]

var zone_id: String = ""
var tileset_path: String = ""
var source_id: int = 0
var excluded_coords: Dictionary = {} # Vector2i -> true
var room_rules: Dictionary = {}
var themes: Dictionary = {} # theme_name -> Dictionary


static func load_from_json(path: String) -> FloorZoneConfig:
	var cfg := FloorZoneConfig.new()
	if not cfg.load_file(path):
		return null
	return cfg


func load_file(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		push_error("FloorZoneConfig: JSON file not found at '%s'." % path)
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("FloorZoneConfig: Failed to open '%s'." % path)
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("FloorZoneConfig: Invalid JSON root object in '%s'." % path)
		return false

	var data: Dictionary = parsed as Dictionary
	zone_id = String(data.get("zone_id", ""))
	if zone_id.is_empty():
		push_error("FloorZoneConfig: Missing 'zone_id' in '%s'." % path)
		return false

	tileset_path = String(data.get("tileset_path", ""))
	source_id = int(data.get("source_id", 0))

	excluded_coords.clear()
	var raw_excluded: Variant = data.get("excluded_coords", [])
	if raw_excluded is Array:
		for item in raw_excluded:
			var vec: Vector2i = _parse_vec2i(item)
			if vec.x >= 0 and vec.y >= 0:
				excluded_coords[vec] = true

	var raw_rules: Variant = data.get("room_rules", {})
	room_rules = raw_rules.duplicate(true) if raw_rules is Dictionary else {}

	themes.clear()
	var raw_themes: Variant = data.get("themes", {})
	if not (raw_themes is Dictionary) or (raw_themes as Dictionary).is_empty():
		push_error("FloorZoneConfig: Missing or empty 'themes' in '%s'." % path)
		return false

	for theme_key in (raw_themes as Dictionary).keys():
		var theme_name: String = String(theme_key)
		var raw_theme: Variant = (raw_themes as Dictionary)[theme_key]
		if not (raw_theme is Dictionary):
			push_error("FloorZoneConfig: Theme '%s' in '%s' must be a Dictionary." % [theme_name, path])
			return false
		var parsed_theme: Dictionary = _parse_theme(theme_name, raw_theme as Dictionary, path)
		if parsed_theme.is_empty():
			return false
		themes[theme_name] = parsed_theme

	return true


func get_theme(theme_name: String) -> Dictionary:
	return themes.get(theme_name, {}) as Dictionary


func _parse_theme(theme_name: String, raw_theme: Dictionary, path: String) -> Dictionary:
	var base_tile_id: String = String(raw_theme.get("base_tile_id", ""))
	if base_tile_id.is_empty():
		push_error("FloorZoneConfig: Theme '%s' in '%s' is missing 'base_tile_id'." % [theme_name, path])
		return {}

	var raw_tiles: Variant = raw_theme.get("tiles", [])
	if not (raw_tiles is Array):
		push_error("FloorZoneConfig: Theme '%s' in '%s' has invalid 'tiles' array." % [theme_name, path])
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
			push_error("FloorZoneConfig: Invalid tile entry in theme '%s' of '%s'." % [theme_name, path])
			continue

		if excluded_coords.has(coords):
			if tid == base_tile_id:
				push_error("FloorZoneConfig: Base tile '%s' in theme '%s' ('%s') is in excluded_coords." % [tid, theme_name, path])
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
			"weight": maxi(0, int(t.get("weight", 1))),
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
		push_error("FloorZoneConfig: Theme '%s' in '%s' references missing base_tile_id '%s'." % [theme_name, path, base_tile_id])
		return {}

	var raw_path_rules: Variant = raw_theme.get("path_rules", {})
	var path_rules: Dictionary = raw_path_rules.duplicate(true) if raw_path_rules is Dictionary else {}

	return {
		"base_tile_id": base_tile_id,
		"base_tile": base_tile,
		"tiles": normalized_tiles,
		"tiles_by_id": tiles_by_id,
		"path_rules": path_rules,
	}


static func _parse_vec2i(raw: Variant) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array and (raw as Array).size() >= 2:
		var arr := raw as Array
		return Vector2i(int(arr[0]), int(arr[1]))
	return Vector2i(-1, -1)
