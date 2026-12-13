@tool
extends "res://scripts/items/item_data.gd"
class_name WeaponData
## Equippable weapon resource with sprite/region visuals and swing timings.

@export var weapon_texture: Texture2D
@export var weapon_region_rect: Rect2 = Rect2(0, 0, 0, 0)
@export var attack_duration: float = 0.16
@export var attack_cooldown: float = 0.28
@export var swing_arc: float = 2.7


func _init() -> void:
	slot = EquipSlot.WEAPON
