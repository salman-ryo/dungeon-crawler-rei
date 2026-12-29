extends RefCounted
## Category-level audio defaults inherited by individual SFX and Music entries.

enum SfxCategory {
	WEAPON_SWING,
	HIT_IMPACT,
	ENEMY_HIT_PLAYER,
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
		"volume_db": -10.0,
		"pitch_min": 0.92,
		"pitch_max": 1.12,
		"bus": &"SFX",
	},
	SfxCategory.HIT_IMPACT: {
		"volume_db": -18.0,
		"pitch_min": 0.95,
		"pitch_max": 1.06,
		"bus": &"SFX",
	},
	SfxCategory.ENEMY_HIT_PLAYER: {
		"volume_db": -11.0,
		"pitch_min": 0.92,
		"pitch_max": 1.08,
		"bus": &"SFX",
		"cooldown_sec": 0.09,
		"max_concurrent": 2,
		"throttle_group": &"enemy_hit_player",
	},
	SfxCategory.PLAYER_MOVEMENT: {
		"volume_db": -4.0,
		"pitch_min": 0.95,
		"pitch_max": 1.05,
		"bus": &"SFX",
	},
	SfxCategory.UI: {
		"volume_db": -2.0,
		"pitch_min": 1.0,
		"pitch_max": 1.0,
		"bus": &"SFX",
	},
	SfxCategory.NPC_VOICE: {
		"volume_db": -10.0,
		"pitch_min": 0.92,
		"pitch_max": 1.12,
		"bus": &"SFX",
	},
}

const MUSIC_DEFAULTS: Dictionary = {
	MusicCategory.TOWN: {
		"volume_db": -8.0,
		"fade_in": 0.6,
		"fade_out": 0.25,
		"loop": true,
		"bus": &"Music",
	},
	MusicCategory.DUNGEON: {
		"volume_db": -8.0,
		"fade_in": 0.6,
		"fade_out": 0.25,
		"loop": true,
		"bus": &"Music",
	},
	MusicCategory.BOSS: {
		"volume_db": -6.0,
		"fade_in": 0.4,
		"fade_out": 0.3,
		"loop": true,
		"bus": &"Music",
	},
}
