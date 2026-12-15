@tool
extends Resource
class_name EncounterGroupData
## Data-driven enemy encounter group tagged by floor tier, biome, and mini-boss rules.

const EncounterSlot = preload("res://scripts/arena/encounter_slot.gd")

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
