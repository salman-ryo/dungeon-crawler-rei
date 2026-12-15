@tool
extends Resource
class_name EnemyVariantData
## Data-driven elemental/elite variant modifier applied to any base Enemy scene at spawn time.

const ElementalProfile = preload("res://scripts/combat/elemental_profile.gd")

@export var variant_id: StringName = &""
@export var prefix_name: String = ""
@export var tint_color: Color = Color.WHITE
@export var scale_multiplier: float = 1.0
@export var hp_multiplier: float = 1.0
@export var damage_multiplier: float = 1.0
@export var speed_multiplier: float = 1.0
@export var exp_multiplier: float = 1.0
@export var grant_super_armor: bool = false
@export var elemental_profile: ElementalProfile = null
