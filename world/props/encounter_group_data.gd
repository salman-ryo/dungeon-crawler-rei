@tool
extends Resource
class_name EncounterGroupData
## Data-driven enemy encounter group tagged by floor tier, biome, and mini-boss rules.

const EncounterSlot = preload("res://world/props/encounter_slot.gd")

enum MiniBossRule {
	NONE,
	CHANCE,
	GUARANTEED,
}

@export var group_id: StringName = &""
@export var min_floor: int = 1
@export var max_floor: int = 99
@export var biome_tags: Array[StringName] = []
@export var slots: Array[EncounterSlot] = []
@export var mini_boss_rule: MiniBossRule = MiniBossRule.CHANCE
@export var pack_archetype: StringName = &"balanced"
## Minimum tile distance between this pack's center and any other pack center in the same room.
@export_range(4, 24, 1) var min_pack_spacing_tiles: int = 11
## Minimum tile separation between individual monsters spawned in the same pack.
@export_range(1, 5, 1) var min_member_spacing_tiles: int = 2
