@tool
extends "res://items/item_data.gd"
class_name ShieldData
## Equippable off-hand shield resource enabling frontal Block and timed Parry.

@export_range(0.0, 1.0, 0.05) var block_damage_reduction: float = 0.70
@export var block_angle_deg: float = 65.0
@export var parry_window_ms: float = 150.0
@export var parry_heal_flat: int = 3
@export_range(0.0, 0.5, 0.01) var parry_heal_pct_max_hp: float = 0.05
@export var parry_stagger_duration: float = 0.65
@export var shield_texture: Texture2D
@export var shield_region_rect: Rect2 = Rect2(0, 0, 0, 0)


func _init() -> void:
	slot = EquipSlot.SHIELD
	category = ItemCategory.EQUIPMENT


func get_parry_heal_amount(max_hp: int) -> int:
	return maxi(1, parry_heal_flat + int(roundf(float(maxi(1, max_hp)) * parry_heal_pct_max_hp)))
