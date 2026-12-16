extends RefCounted
## Category-level audio defaults inherited by individual SFX and Music entries.

enum SfxCategory {
	WEAPON_SWING,
	HIT_IMPACT,
	PLAYER_MOVEMENT,
	UI,
	NPC_VOICE,
}

enum MusicCategory {
	TOWN,
	DUNGEON,
	BOSS,
}

const SFX_DEFAULTS: Dictionary = {
	SfxCategory.WEAPON_SWING: {
		"volume_db": 0.0,
		"pitch_min": 0.92,
		"pitch_max": 1.12,
		"bus": &"Master",
	},
	SfxCategory.HIT_IMPACT: {
		"volume_db": -18.0,
		"pitch_min": 0.95,
		"pitch_max": 1.06,
		"bus": &"Master",
	},
	SfxCategory.PLAYER_MOVEMENT: {
		"volume_db": -4.0,
		"pitch_min": 0.95,
		"pitch_max": 1.05,
		"bus": &"Master",
	},
	SfxCategory.UI: {
		"volume_db": -2.0,
		"pitch_min": 1.0,
		"pitch_max": 1.0,
		"bus": &"Master",
	},
	SfxCategory.NPC_VOICE: {
		"volume_db": -10.0,
		"pitch_min": 0.92,
		"pitch_max": 1.12,
		"bus": &"Master",
	},
}

const MUSIC_DEFAULTS: Dictionary = {
	MusicCategory.TOWN: {
		"volume_db": -8.0,
		"fade_in": 0.6,
		"fade_out": 0.25,
		"loop": true,
		"bus": &"Master",
	},
	MusicCategory.DUNGEON: {
		"volume_db": -8.0,
		"fade_in": 0.6,
		"fade_out": 0.25,
		"loop": true,
		"bus": &"Master",
	},
	MusicCategory.BOSS: {
		"volume_db": -6.0,
		"fade_in": 0.4,
		"fade_out": 0.3,
		"loop": true,
		"bus": &"Master",
	},
}
