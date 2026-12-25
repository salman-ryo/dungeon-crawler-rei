@tool
extends "res://items/item_data.gd"
class_name WeaponData
## Equippable weapon resource with sprite/region visuals, weapon type, and combo pattern.

const AttackStep = preload("res://items/attack_step_data.gd")
const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")

enum WeaponType {
	SWORD,
	AXE,
	FALCHION,
	SPEAR,
	UNARMED,
	GREATSWORD,
	FISHING_ROD,
}

@export var weapon_type: WeaponType = WeaponType.SWORD
@export var is_one_handed: bool = true
@export var weapon_texture: Texture2D
@export var weapon_region_rect: Rect2 = Rect2(0, 0, 0, 0)
@export var attack_duration: float = 0.16
@export var attack_cooldown: float = 0.28
@export var swing_arc: float = 2.7
@export var weapon_damage: int = 0
@export var combo_steps: Array[AttackStep] = []
@export_group("Elemental")
@export var attack_element: ElementType.Element = ElementType.Element.PHYSICAL
@export var elemental_bonus_damage: int = 0
@export var on_hit_procs: Array[StatusProcData] = []
## 0 = not gem-imbued (may still have innate attack_element), 1 = Small, 2 = Medium, 3 = Large.
@export var imbued_gem_tier: int = 0
@export var imbued_element: ElementType.Element = ElementType.Element.PHYSICAL
@export_group("Fishing Rod")
@export_range(1, 4, 1) var rod_tier: int = 1
@export var max_cast_distance: float = 60.0
@export var rod_rarity_bonus: float = 0.0
@export var rod_bite_speed_mult: float = 1.0
@export var rod_zone_bonus: float = 0.0
@export var rod_color: Color = Color(0.76, 0.50, 0.25, 1.0)


func has_active_element() -> bool:
	return attack_element != ElementType.Element.PHYSICAL or imbued_gem_tier > 0


func get_display_element() -> ElementType.Element:
	if imbued_gem_tier > 0 and imbued_element != ElementType.Element.PHYSICAL:
		return imbued_element
	return attack_element


func get_vfx_tier() -> int:
	if imbued_gem_tier > 0:
		return clampi(imbued_gem_tier, 1, 3)
	if attack_element != ElementType.Element.PHYSICAL:
		return 1
	return 0


func get_formatted_name() -> String:
	var base: String = display_name if not display_name.is_empty() else "Weapon"
	if imbued_gem_tier > 0 and attack_element != ElementType.Element.PHYSICAL:
		var roman: String = ["", "I", "II", "III"][clampi(imbued_gem_tier, 1, 3)]
		return "%s [%s %s]" % [base, ElementType.get_label(attack_element), roman]
	return base


func duplicate_for_imbue(gem: Resource) -> Resource:
	var copy: WeaponData = duplicate(true) as WeaponData
	if copy == null or gem == null:
		return null
	copy.resource_path = resource_path
	copy.apply_imbue_from_gem(gem)
	return copy


func apply_imbue_from_gem(gem: Resource) -> void:
	if gem == null:
		return
	var elem: ElementType.Element = gem.get("element") as ElementType.Element
	var tier: int = int(gem.get("gem_tier"))
	var bonus_dmg: int = int(gem.get("bonus_elemental_damage"))
	var proc: StatusProcData = gem.get("status_proc") as StatusProcData
	attack_element = elem
	imbued_element = elem
	imbued_gem_tier = clampi(tier, 1, 3)
	elemental_bonus_damage = maxi(0, bonus_dmg)
	on_hit_procs = []
	if proc != null:
		on_hit_procs.append(proc.duplicate(true) as StatusProcData)


func export_imbue_data() -> Dictionary:
	if imbued_gem_tier <= 0:
		return {}
	var data: Dictionary = {
		"element": int(attack_element),
		"gem_tier": imbued_gem_tier,
		"bonus_damage": elemental_bonus_damage,
	}
	if not on_hit_procs.is_empty() and on_hit_procs[0] != null:
		var p: StatusProcData = on_hit_procs[0]
		data["proc_type"] = int(p.status_type)
		data["proc_chance"] = p.chance
		data["proc_potency"] = p.potency
		data["proc_duration"] = p.duration
	return data


func apply_imbue_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	var tier: int = int(data.get("gem_tier", 0))
	if tier <= 0:
		return
	var elem: ElementType.Element = int(data.get("element", 0)) as ElementType.Element
	attack_element = elem
	imbued_element = elem
	imbued_gem_tier = clampi(tier, 1, 3)
	elemental_bonus_damage = maxi(0, int(data.get("bonus_damage", 0)))
	on_hit_procs = []
	if data.has("proc_type"):
		var proc := StatusProcData.create_proc(
			int(data.get("proc_type", 0)) as StatusProcData.StatusType,
			float(data.get("proc_chance", 0.2)),
			float(data.get("proc_potency", 4.0)),
			float(data.get("proc_duration", 3.0))
		)
		on_hit_procs.append(proc)


func _init() -> void:
	slot = EquipSlot.WEAPON


func get_combo_steps() -> Array[AttackStep]:
	if not combo_steps.is_empty():
		return combo_steps
	if weapon_type == WeaponType.FALCHION:
		return build_default_blade_combo()
	if weapon_type == WeaponType.SWORD:
		return build_default_sword_combo()
	if weapon_type == WeaponType.AXE:
		return build_default_axe_combo()
	if weapon_type == WeaponType.GREATSWORD:
		return build_default_greatsword_combo()
	if weapon_type == WeaponType.UNARMED:
		return build_unarmed_combo()
	return [
		AttackStep.create_step(AttackStep.MotionType.SLASH_CW, attack_duration, attack_cooldown, swing_arc)
	]


func get_class_profile() -> Dictionary:
	return get_weapon_class_profile(weapon_type)


static func get_weapon_class_profile(wtype: WeaponType) -> Dictionary:
	match wtype:
		WeaponType.FALCHION:
			return {
				"speed_mult": 1.4,
				"damage_mult": 0.75,
				"armor_damage_mult": 0.6,
				"startup": 0.070,
				"active": 0.090,
				"recovery": 0.110,
				"hit_arc_deg": 75.0,
				"hit_radius": 40.0,
				"knockback_mult": 0.75,
				"hit_stop": 0.020,
				"screen_shake": 0.0,
			}
		WeaponType.AXE:
			return {
				"speed_mult": 0.65,
				"damage_mult": 1.5,
				"armor_damage_mult": 2.0,
				"startup": 0.200,
				"active": 0.140,
				"recovery": 0.260,
				"hit_arc_deg": 160.0,
				"hit_radius": 60.0,
				"knockback_mult": 1.85,
				"hit_stop": 0.075,
				"screen_shake": 2.2,
			}
		WeaponType.SWORD:
			return {
				"speed_mult": 1.0,
				"damage_mult": 1.0,
				"armor_damage_mult": 1.0,
				"startup": 0.110,
				"active": 0.120,
				"recovery": 0.160,
				"hit_arc_deg": 110.0,
				"hit_radius": 52.0,
				"knockback_mult": 1.15,
				"hit_stop": 0.040,
				"screen_shake": 0.0,
			}
	return {
		"speed_mult": 1.0,
		"damage_mult": 1.0,
		"armor_damage_mult": 1.0,
		"startup": 0.09,
		"active": 0.10,
		"recovery": 0.14,
		"hit_arc_deg": 90.0,
		"hit_radius": 42.0,
		"knockback_mult": 0.9,
		"hit_stop": 0.03,
		"screen_shake": 0.0,
	}


static func build_default_blade_combo() -> Array[AttackStep]:
	# Blade / Falchion:
	# 0-2 Base 3-hit combo -> 3 Unlocked by falchion_flurry -> 4 Unlocked by falchion_final_blow (Crescent Flurry).
	return [
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CW, 0.070, 0.090, 0.110, 75.0, 40.0, 0.75, 0.6, 0.70, 0.020, 0.0, 1, 0.0, 0.0, 0.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CCW, 0.070, 0.090, 0.110, 75.0, 40.0, 0.75, 0.6, 0.70, 0.020, 0.0, 1, 0.0, 0.0, 0.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CW, 0.068, 0.095, 0.105, 85.0, 44.0, 0.90, 0.6, 0.85, 0.022, 0.0, 1, 0.0, 0.0, 4.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CCW, 0.065, 0.100, 0.100, 90.0, 46.0, 1.10, 0.7, 0.95, 0.025, 0.0, 1, 0.0, 0.0, 8.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CW, 0.065, 0.175, 0.095, 100.0, 48.0, 0.65, 0.65, 0.90, 0.020, 0.6, 2, 0.050, 0.0, 8.0),
	]


static func build_default_sword_combo() -> Array[AttackStep]:
	# Sword (Arcuz 2 style 3 -> 4 -> 5 escalating combo):
	# 0: Forehand diagonal slash -> 1: Quick reverse backhand slash -> 2: Wide horizontal finisher cleave (light shake)
	# -> 3: Unlocked by sword_lunge (Piercing Lunge Thrust) -> 4: Unlocked by sword_final_blow (Super Thrust dash-through).
	return [
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CW, 0.095, 0.115, 0.150, 110.0, 52.0, 1.00, 1.0, 1.05, 0.035, 0.0, 1, 0.0, 0.0, 4.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CCW, 0.075, 0.105, 0.135, 120.0, 54.0, 1.05, 1.05, 1.00, 0.035, 0.0, 1, 0.0, 0.0, 7.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CW, 0.110, 0.125, 0.165, 135.0, 58.0, 1.22, 1.15, 1.45, 0.050, 1.6, 1, 0.0, 0.0, 12.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.THRUST, 0.115, 0.140, 0.175, 80.0, 68.0, 1.35, 1.35, 1.70, 0.065, 2.5, 1, 0.0, 0.0, 32.0, 24.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SUPER_THRUST, 0.120, 0.195, 0.180, 95.0, 38.0, 1.75, 1.60, 2.10, 0.070, 3.0, 1, 0.0, 0.0, 96.0, 28.0),
	]


static func build_default_axe_combo() -> Array[AttackStep]:
	# Axe (Arcuz 2 style 3 -> 4 -> 5 escalating combo):
	# 0-1: Heavy cleaves -> 2: Heavy Overhead Chop (solid base closer, light impact shake)
	# -> 3: Unlocked by axe_reaper (360° Reaper Spin Cleave) -> 4: Unlocked by axe_final_blow (Leap Slam 360° shockwave).
	return [
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CW, 0.200, 0.140, 0.260, 160.0, 60.0, 1.50, 2.0, 1.80, 0.075, 2.0, 1, 0.0, 0.0, 0.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SLASH_CCW, 0.195, 0.140, 0.255, 160.0, 60.0, 1.55, 2.0, 1.80, 0.075, 2.0, 1, 0.0, 0.0, 4.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.OVERHEAD_SLAM, 0.205, 0.150, 0.265, 115.0, 64.0, 1.70, 2.2, 2.10, 0.080, 2.2, 1, 0.0, 0.25, 12.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.SPIN_CLEAVE, 0.180, 0.185, 0.245, 360.0, 68.0, 1.80, 2.5, 2.35, 0.085, 2.8, 1, 0.0, 0.35, 16.0),
		AttackStep.create_arcuz_step(AttackStep.MotionType.JUMP_SLAM, 0.120, 0.280, 0.260, 360.0, 76.0, 2.10, 2.6, 2.80, 0.090, 3.6, 1, 0.0, 0.50, 28.0),
	]


static func build_default_greatsword_combo() -> Array[AttackStep]:
	return [
		AttackStep.create_step(AttackStep.MotionType.SLASH_CW, 0.34, 0.14, 3.0, 0.0, 0.0, 0.0, 1.65, 1.5, 0.70),
		AttackStep.create_step(AttackStep.MotionType.SLASH_CCW, 0.34, 0.16, 3.1, 0.0, 0.0, 0.0, 1.85, 1.7, 0.70),
		AttackStep.create_step(AttackStep.MotionType.SLASH_CW, 0.40, 0.32, 3.4, 0.0, 110.0, 0.12, 2.4, 2.3, 0.65),
	]


static func build_unarmed_combo() -> Array[AttackStep]:
	return [
		AttackStep.create_step(AttackStep.MotionType.THRUST, 0.12, 0.14, 0.0, 8.0, 0.0, 0.0, 0.45, 0.4, 0.4),
		AttackStep.create_step(AttackStep.MotionType.THRUST, 0.13, 0.22, 0.0, 10.0, 60.0, 0.06, 0.6, 0.6, 0.4),
	]
