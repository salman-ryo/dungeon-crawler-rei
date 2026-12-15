@tool
extends Resource
class_name EncounterSlot
## A single enemy slot inside an EncounterGroupData pack.

enum RoleTag {
	FRONTLINE,
	SWARMER,
	RANGED,
	ELEMENTAL_THREAT,
	MINI_BOSS,
}

@export var enemy_scene: PackedScene = null
@export var role_tag: RoleTag = RoleTag.SWARMER
@export var min_count: int = 1
@export var max_count: int = 2
@export var forced_tier: int = -1 # -1 = roll by floor depth, 0..3 = EnemyVariantData.Tier
