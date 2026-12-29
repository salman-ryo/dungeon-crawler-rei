@tool
extends Resource
class_name EnemyVariantData
## Data-driven elemental/elite variant modifier applied to any base Enemy scene at spawn time.

const ElementalProfile = preload("res://combat/elemental_profile.gd")

enum Tier {
	NORMAL,
	ELEMENTAL_VARIANT,
	ELITE,
	MINI_BOSS,
}

@export var variant_id: StringName = &""
@export var prefix_name: String = ""
@export var tier: Tier = Tier.ELEMENTAL_VARIANT
@export var tint_color: Color = Color.WHITE
@export_range(0.0, 1.0, 0.05) var tint_strength: float = 0.45
@export var scale_multiplier: float = 1.0
@export var hp_multiplier: float = 1.0
@export var armor_multiplier: float = 1.0
@export var bonus_armor: int = 0
@export var damage_multiplier: float = 1.0
@export var speed_multiplier: float = 1.0
@export var exp_multiplier: float = 1.0
@export var gold_multiplier: float = 1.0
@export var grant_super_armor: bool = false
@export var elemental_profile: ElementalProfile = null
@export var unlocked_extras: Array[StringName] = []
