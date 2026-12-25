extends RefCounted
## Registry of background music tracks with optional per-track overrides.

const AudioDefaults = preload("res://core/audio/audio_defaults.gd")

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
	&"npc_intro_default": {
		"path": "res://assets/audio/music/npcs/default_npc_intro.wav",
		"category": AudioDefaults.MusicCategory.TOWN,
		"fade_in": 0.35,
		"fade_out": 0.25,
	},
	&"npc_talk_bgm_default": {
		"path": "res://assets/audio/music/npcs/default_npc_talk.wav",
		"category": AudioDefaults.MusicCategory.TOWN,
		"fade_in": 0.35,
		"fade_out": 0.25,
	},
	&"kidnot_bgm": {
		"path": "res://assets/audio/music/npcs/kidnot_bgm.ogg",
		"category": AudioDefaults.MusicCategory.TOWN,
		"fade_in": 0.35,
		"fade_out": 0.25,
	},
	&"village_under_attack": {
		"path": "res://assets/audio/music/quests/village_under_attack.ogg",
		"category": AudioDefaults.MusicCategory.BOSS,
		"volume_db": -8.0,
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
