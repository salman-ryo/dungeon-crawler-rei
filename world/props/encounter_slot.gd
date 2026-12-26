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
## Optional spawn ring distance from pack center in tiles (-1 derives from role_tag).
@export var spawn_distance_min_tiles: int = -1
@export var spawn_distance_max_tiles: int = -1


func get_spawn_ring_tiles() -> Vector2i:
	if spawn_distance_min_tiles >= 0 and spawn_distance_max_tiles >= spawn_distance_min_tiles:
		return Vector2i(spawn_distance_min_tiles, spawn_distance_max_tiles)
	match role_tag:
		RoleTag.FRONTLINE, RoleTag.MINI_BOSS:
			return Vector2i(0, 2)
		RoleTag.ELEMENTAL_THREAT:
			return Vector2i(1, 3)
		RoleTag.SWARMER:
			return Vector2i(2, 4)
		RoleTag.RANGED:
			return Vector2i(3, 5)
	return Vector2i(1, 3)
