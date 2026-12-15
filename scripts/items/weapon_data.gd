@tool
extends "res://scripts/items/item_data.gd"
class_name WeaponData
## Equippable weapon resource with sprite/region visuals, weapon type, and combo pattern.

const AttackStep = preload("res://scripts/items/attack_step_data.gd")
const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")

enum WeaponType {
	SWORD,
	AXE,
	FALCHION,
	SPEAR,
	UNARMED,
}

@export var weapon_type: WeaponType = WeaponType.SWORD
@export var is_one_handed: bool = true
@export var weapon_texture: Texture2D
@export var weapon_region_rect: Rect2 = Rect2(0, 0, 0, 0)
@export var attack_duration: float = 0.16
@export var attack_cooldown: float = 0.28
@export var swing_arc: float = 2.7
@export var combo_steps: Array[AttackStep] = []
@export_group("Elemental")
@export var attack_element: ElementType.Element = ElementType.Element.PHYSICAL
@export var elemental_bonus_damage: int = 0
@export var on_hit_procs: Array[StatusProcData] = []


func _init() -> void:
	slot = EquipSlot.WEAPON


func get_combo_steps() -> Array[AttackStep]:
	if not combo_steps.is_empty():
		return combo_steps
	if weapon_type == WeaponType.SWORD or weapon_type == WeaponType.FALCHION:
		return build_default_sword_combo()
	if weapon_type == WeaponType.UNARMED:
		return build_unarmed_combo()
	return [
		AttackStep.create_step(AttackStep.MotionType.SLASH_CW, attack_duration, attack_cooldown, swing_arc)
	]


static func build_default_sword_combo() -> Array[AttackStep]:
	return [
		AttackStep.create_step(AttackStep.MotionType.SLASH_CW, 0.22, 0.04, 2.5),
		AttackStep.create_step(AttackStep.MotionType.SLASH_CCW, 0.22, 0.20, 2.5),
		AttackStep.create_step(AttackStep.MotionType.SLASH_CW, 0.18, 0.05, 2.7),
		AttackStep.create_step(AttackStep.MotionType.SLASH_CCW, 0.18, 0.24, 2.7),
		AttackStep.create_step(AttackStep.MotionType.THRUST, 0.3, 0.32, 0.0, 14.0, 240.0, 0.12, 1.5, 2.2, 0.45),
	]


static func build_unarmed_combo() -> Array[AttackStep]:
	return [
		AttackStep.create_step(AttackStep.MotionType.THRUST, 0.12, 0.14, 0.0, 8.0, 0.0, 0.0, 0.45, 0.4, 0.4),
		AttackStep.create_step(AttackStep.MotionType.THRUST, 0.13, 0.22, 0.0, 10.0, 60.0, 0.06, 0.6, 0.6, 0.4),
	]
