extends RefCounted
## Registry of individual SFX entries with optional per-sound overrides.

const AudioDefaults = preload("res://core/audio/audio_defaults.gd")

const ENTRIES: Dictionary = {
	&"sword_swing": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_swing.wav",
		"category": AudioDefaults.SfxCategory.WEAPON_SWING,
	},
	&"sword_enemy_hit": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
	},
	&"player_dash": {
		"path": "res://assets/audio/sfx/player/dash.wav",
		"category": AudioDefaults.SfxCategory.PLAYER_MOVEMENT,
	},
	&"level_up": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
	},
	&"crit_hit": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"pitch_min": 1.25,
		"pitch_max": 1.4,
	},
	&"elemental_hit": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"pitch_min": 1.08,
		"pitch_max": 1.22,
	},
	&"status_proc": {
		"path": "res://assets/audio/sfx/player/dash.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"pitch_min": 1.2,
		"pitch_max": 1.35,
	},
	&"npc_talk": {
		"path": "res://assets/audio/sfx/npcs/default_voice.wav",
		"category": AudioDefaults.SfxCategory.NPC_VOICE,
	},
	&"npc_talk_female": {
		"path": "res://assets/audio/sfx/npcs/female_voice.wav",
		"category": AudioDefaults.SfxCategory.NPC_VOICE,
	},
	&"cat_god_meow": {
		"path": "res://assets/audio/sfx/npcs/cat_god/mystic_meow.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"pitch_min": 0.98,
		"pitch_max": 1.02,
	},
	&"gold_pickup": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -8.0,
		"pitch_min": 1.35,
		"pitch_max": 1.55,
	},
	&"loot_drop_common": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -12.0,
		"pitch_min": 0.90,
		"pitch_max": 0.96,
	},
	&"loot_drop_uncommon": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -10.0,
		"pitch_min": 1.00,
		"pitch_max": 1.06,
	},
	&"loot_drop_rare": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -7.0,
		"pitch_min": 1.12,
		"pitch_max": 1.18,
	},
	&"loot_drop_epic": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -5.0,
		"pitch_min": 1.24,
		"pitch_max": 1.30,
	},
	&"loot_drop_legendary": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -3.0,
		"pitch_min": 1.38,
		"pitch_max": 1.44,
	},
	&"altar_open": {
		"path": "res://assets/audio/sfx/npcs/cat_god/mystic_meow.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -8.0,
		"pitch_min": 1.05,
		"pitch_max": 1.12,
	},
	&"gem_combine": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -2.0,
		"pitch_min": 1.18,
		"pitch_max": 1.28,
	},
	&"weapon_imbue": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": 0.0,
		"pitch_min": 0.88,
		"pitch_max": 0.96,
	},
	&"altar_error": {
		"path": "res://assets/audio/sfx/player/dash.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -8.0,
		"pitch_min": 0.65,
		"pitch_max": 0.72,
	},
	&"fish_cast": {
		"path": "res://assets/audio/sfx/player/dash.wav",
		"category": AudioDefaults.SfxCategory.PLAYER_MOVEMENT,
		"volume_db": -6.0,
		"pitch_min": 0.82,
		"pitch_max": 0.94,
	},
	&"fish_bite": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -4.0,
		"pitch_min": 1.38,
		"pitch_max": 1.50,
	},
	&"fish_hit_zone": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -6.0,
		"pitch_min": 1.18,
		"pitch_max": 1.26,
	},
	&"fish_catch": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -2.0,
		"pitch_min": 1.05,
		"pitch_max": 1.12,
	},
	&"fish_catch_rare": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": 0.0,
		"pitch_min": 1.28,
		"pitch_max": 1.36,
	},
	&"fish_escape": {
		"path": "res://assets/audio/sfx/player/dash.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -6.0,
		"pitch_min": 0.58,
		"pitch_max": 0.68,
	},
	&"consume_fish": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -8.0,
		"pitch_min": 1.10,
		"pitch_max": 1.20,
	},
	&"pot_break": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"volume_db": -12.0,
		"pitch_min": 1.35,
		"pitch_max": 1.55,
	},
	&"crate_break": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"volume_db": -10.0,
		"pitch_min": 0.68,
		"pitch_max": 0.82,
	},
	&"teleport_spawn": {
		"path": "res://assets/audio/sfx/world/teleport_spawn.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"pitch_min": 0.97,
		"pitch_max": 1.03,
	},
	&"teleport_charge": {
		"path": "res://assets/audio/sfx/world/teleport_spawn.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -6.0,
		"pitch_min": 0.74,
		"pitch_max": 0.82,
	},
	&"teleport_arrive": {
		"path": "res://assets/audio/sfx/world/teleport_spawn.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -2.0,
		"pitch_min": 1.12,
		"pitch_max": 1.20,
	},
	&"chest_drop": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -12.0,
		"pitch_min": 0.56,
		"pitch_max": 0.68,
	},
	&"chest_open": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -5.0,
		"pitch_min": 1.02,
		"pitch_max": 1.12,
	},
	&"potion_drink": {
		"path": "res://assets/audio/sfx/player/level_up.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -6.0,
		"pitch_min": 1.14,
		"pitch_max": 1.24,
	},
	&"book_open": {
		"path": "res://assets/audio/sfx/ui/book_open.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -2.0,
		"pitch_min": 0.96,
		"pitch_max": 1.04,
	},
	&"book_close": {
		"path": "res://assets/audio/sfx/ui/book_close.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -2.0,
		"pitch_min": 0.95,
		"pitch_max": 1.03,
	},
	&"book_page_flip": {
		"path": "res://assets/audio/sfx/ui/book_page_flip.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -3.0,
		"pitch_min": 0.92,
		"pitch_max": 1.10,
	},
	&"book_tab_switch": {
		"path": "res://assets/audio/sfx/ui/book_page_flip.wav",
		"category": AudioDefaults.SfxCategory.UI,
		"volume_db": -4.0,
		"pitch_min": 1.15,
		"pitch_max": 1.26,
	},
	&"skill_singularity": {
		"path": "res://assets/audio/sfx/world/teleport_spawn.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"volume_db": -6.0,
		"pitch_min": 0.65,
		"pitch_max": 0.78,
	},
	&"skill_singularity_implode": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"volume_db": -6.0,
		"pitch_min": 0.55,
		"pitch_max": 0.68,
	},
	&"skill_meteor_impact": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"volume_db": -5.0,
		"pitch_min": 0.52,
		"pitch_max": 0.66,
	},
	&"skill_ice_shatter": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"volume_db": -6.0,
		"pitch_min": 1.35,
		"pitch_max": 1.55,
	},
	&"skill_chain_blast": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"volume_db": -8.0,
		"pitch_min": 1.10,
		"pitch_max": 1.28,
	},
	&"skill_dimension_slash": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_swing.wav",
		"category": AudioDefaults.SfxCategory.WEAPON_SWING,
		"volume_db": -1.0,
		"pitch_min": 1.28,
		"pitch_max": 1.50,
	},
	&"skill_dimension_shatter": {
		"path": "res://assets/audio/sfx/weapons/sword/sword_enemy_hit.wav",
		"category": AudioDefaults.SfxCategory.HIT_IMPACT,
		"volume_db": -4.0,
		"pitch_min": 0.72,
		"pitch_max": 0.86,
	},
}


static func get_resolved(id: StringName) -> Dictionary:
	if not ENTRIES.has(id):
		return {}
	var entry: Dictionary = ENTRIES[id]
	var category: int = int(entry.get("category", AudioDefaults.SfxCategory.UI))
	var resolved: Dictionary = (AudioDefaults.SFX_DEFAULTS.get(category, {}) as Dictionary).duplicate()
	for key in entry.keys():
		resolved[key] = entry[key]
	return resolved
