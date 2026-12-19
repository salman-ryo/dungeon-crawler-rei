@tool
extends "res://items/item_data.gd"
class_name GemData
## Elemental gem resource that can be combined (3 -> 1) into higher tiers
## and consumed to imbue weapons with elemental damage, status procs, and VFX.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")

enum GemTier {
	SMALL = 1,
	MEDIUM = 2,
	LARGE = 3,
}

@export_group("Gem")
@export var element: ElementType.Element = ElementType.Element.FIRE
@export var gem_tier: GemTier = GemTier.SMALL
@export var next_tier_gem: Resource = null
@export var combine_count: int = 3
@export var combine_gold_cost: int = 50
@export var imbue_gold_cost: int = 75
@export_group("Imbue Effect")
@export var bonus_elemental_damage: int = 4
@export var status_proc: StatusProcData = null
@export_range(1, 3, 1) var vfx_intensity: int = 1


func _init() -> void:
	category = ItemCategory.STONE
	slot = EquipSlot.NONE
	max_stack = 50
	weight = 0.05


func can_combine() -> bool:
	return next_tier_gem != null and combine_count > 1


func get_tier_number() -> int:
	return int(gem_tier)


func get_tier_label() -> String:
	match gem_tier:
		GemTier.SMALL:
			return "Small"
		GemTier.MEDIUM:
			return "Medium"
		GemTier.LARGE:
			return "Large"
	return "Small"


func get_tier_roman() -> String:
	match gem_tier:
		GemTier.SMALL:
			return "I"
		GemTier.MEDIUM:
			return "II"
		GemTier.LARGE:
			return "III"
	return "I"


func get_element_color() -> Color:
	return ElementType.get_color(element)


func get_corner_badge() -> String:
	return get_tier_roman()


func get_corner_badge_color() -> Color:
	return get_element_color()
