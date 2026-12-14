extends RefCounted
## Registry of background music tracks with optional per-track overrides.

const AudioDefaults = preload("res://config/audio/audio_defaults.gd")

const ENTRIES: Dictionary = {
	&"village": {
		"path": "res://assets/audio/music/village/village_peaceful1.ogg",
		"category": AudioDefaults.MusicCategory.TOWN,
		"fade_in": 0.0,
	},
	&"dungeon": {
		"path": "res://assets/audio/music/dungeon/dungeon_bgm_1.ogg",
		"category": AudioDefaults.MusicCategory.DUNGEON,
	},
}


static func get_resolved(id: StringName) -> Dictionary:
	if not ENTRIES.has(id):
		return {}
	var entry: Dictionary = ENTRIES[id]
	var category: int = int(entry.get("category", AudioDefaults.MusicCategory.TOWN))
	var resolved: Dictionary = (AudioDefaults.MUSIC_DEFAULTS.get(category, {}) as Dictionary).duplicate()
	for key in entry.keys():
		resolved[key] = entry[key]
	return resolved
